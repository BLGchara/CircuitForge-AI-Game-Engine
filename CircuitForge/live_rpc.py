"""Authenticated, serialized NDJSON calls to one local Godot SceneTree per client."""
from __future__ import annotations

import atexit
import json
import secrets
import socket
import subprocess
import tempfile
import threading
import time
from pathlib import Path

import sandbox

HERE = Path(__file__).resolve().parent
GODOT = HERE.parent / "Godot_v4.8-stable_win64.exe" / "Godot_v4.8-stable_win64.exe"
HOST = HERE / "live_engine_host.gd"
MAX_FRAME = 65536
STATELESS = frozenset({"schema", "validate", "simulate", "optimize", "audit_modules", "batch_simulate"})
RETRYABLE = STATELESS | {"ping", "get_live_state"}


class LiveRPCError(sandbox.SandboxError):
    """Transport/startup failure. Engine rejections travel as structured replies."""


def _encode(payload: dict) -> bytes:
    frame = json.dumps(payload, ensure_ascii=False, allow_nan=False, separators=(",", ":")).encode("utf-8")
    if len(frame) > MAX_FRAME:
        raise sandbox.SandboxError("Live RPC 帧超出 65536 字节。")
    return frame + b"\n"


class LiveEngineClient:
    def __init__(self, *, idle_timeout: int = 300):
        if type(idle_timeout) is not int or idle_timeout < 1:
            raise ValueError("idle_timeout must be a positive integer")
        self.idle_timeout = idle_timeout
        self._lock = threading.RLock()
        self._proc: subprocess.Popen | None = None
        self._job: sandbox.WindowsJobSandbox | None = None
        self._sock: socket.socket | None = None
        self._token = ""
        self.port = 0

    def _disconnect(self) -> None:
        if self._sock is not None:
            self._sock.close()
            self._sock = None

    def _exchange(self, frame: bytes, timeout: float) -> dict:
        sock = self._sock
        if sock is None:
            raise ConnectionError("Live RPC disconnected")
        deadline = time.monotonic() + timeout
        sock.settimeout(timeout)
        sock.sendall(frame)
        buf = bytearray()
        while True:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                raise TimeoutError("Live RPC timeout")
            sock.settimeout(remaining)
            chunk = sock.recv(16384)
            if not chunk:
                raise ConnectionError("Live RPC closed")
            buf.extend(chunk)
            if len(buf) > sandbox.MAX_STDOUT_BYTES:
                raise ConnectionError("Live RPC reply too large")
            if b"\n" in chunk:
                result = json.loads(buf)
                if not isinstance(result, dict) or type(result.get("ok")) is not bool:
                    raise ConnectionError("Malformed Live RPC reply")
                return result

    def _connect(self) -> None:
        self._sock = socket.create_connection(("127.0.0.1", self.port), timeout=3)
        self._sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        result = self._exchange(_encode({"op": "auth", "token": self._token}), 3)
        if not result.get("authenticated") or not result["ok"]:
            raise ConnectionError("Live RPC authentication failed")

    def _reap(self, proc: subprocess.Popen) -> None:
        # Idle expiry must return its slot even if no other RPC arrives.
        proc.wait()
        with self._lock:
            if self._proc is proc:
                self._dispose()

    def _dispose(self) -> None:
        self._disconnect()
        job, proc = self._job, self._proc
        self._job = self._proc = None
        self._token, self.port = "", 0
        if job is not None:
            try:
                with job:
                    if proc is not None and proc.poll() is None:
                        job.kill_tree(proc)
                        proc.wait(timeout=3)
            finally:
                sandbox.DEFAULT_SLOT_GUARD.release()

    @property
    def running(self) -> bool:
        with self._lock:
            if self._proc is not None and self._proc.poll() is not None:
                self._dispose()
            return self._proc is not None

    def _start(self) -> None:
        if not GODOT.is_file() or not HOST.is_file():
            raise LiveRPCError("未找到 Live RPC 主机或 Godot 可执行文件。")
        sandbox.DEFAULT_SLOT_GUARD.acquire()
        try:
            self._job = sandbox.WindowsJobSandbox()
        except BaseException:
            sandbox.DEFAULT_SLOT_GUARD.release()
            raise
        try:
            self._token = secrets.token_hex(32)
            with tempfile.TemporaryDirectory(prefix="forge_live_") as tmp:
                port_file = Path(tmp) / "port"
                cmd = [str(GODOT), "--headless", "--path", str(sandbox.CHARA_DIR),
                       "--script", HOST.as_posix(), "--", "--port", "0", "--port-file", port_file.as_posix(),
                       "--token", self._token, "--idle-timeout", str(self.idle_timeout)]
                self._proc = self._job.launch(cmd, env=sandbox.sanitized_godot_env(),
                                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                deadline = time.monotonic() + sandbox.MAX_SIM_TIMEOUT_SEC
                while time.monotonic() < deadline:
                    if self._proc.poll() is not None:
                        raise LiveRPCError(f"Live RPC 启动失败（exit={self._proc.returncode}）。")
                    try:
                        port = port_file.read_text(encoding="ascii").strip()
                    except (FileNotFoundError, PermissionError):
                        port = ""
                    if port.isdecimal() and 0 < int(port) <= 65535:
                        self.port = int(port)
                        break
                    time.sleep(0.01)
                else:
                    raise LiveRPCError("Live RPC 等待监听端口超时。")
                self._connect()
            threading.Thread(target=self._reap, args=(self._proc,), daemon=True, name="forge-reaper").start()
        except BaseException:
            self._dispose()
            raise

    def ensure_started(self) -> None:
        with self._lock:
            try:
                if not self.running:
                    self._start()
                elif self._sock is None:
                    self._connect()
            except (OSError, ValueError) as exc:
                self._disconnect()
                if isinstance(exc, sandbox.SandboxError):
                    raise
                raise LiveRPCError("Live RPC 连接失败。") from exc

    def call(self, payload: dict, timeout: float = 12.0, *, retry: bool | None = None) -> dict:
        if not isinstance(payload, dict) or timeout <= 0:
            raise sandbox.SandboxError("Live RPC 请求或超时参数无效。")
        action = payload.get("action", payload.get("op"))
        if not isinstance(action, str):
            raise sandbox.SandboxError("需要 Live RPC 动作名。")
        frame = _encode(payload)
        retryable = action in RETRYABLE if retry is None else retry
        with self._lock:
            for attempt in range(2):
                try:
                    self.ensure_started()
                    start = time.perf_counter()
                    result = self._exchange(frame, timeout)
                    result["rpc_ms"] = round((time.perf_counter() - start) * 1000, 3)
                    return result
                except (OSError, LiveRPCError, json.JSONDecodeError, UnicodeError) as exc:
                    self._disconnect()
                    if not retryable or attempt or isinstance(exc, TimeoutError):
                        raise LiveRPCError(f"Live RPC 调用中断（{action}），请核对引擎状态。") from exc
                    # Reconnect to the same board first. Only restart if the host disappeared.
                    if isinstance(exc, LiveRPCError) or not self.running:
                        self._dispose()

    def ping(self) -> dict:
        return self.call({"action": "ping"})

    def get_live_state(self) -> dict:
        return self.call({"action": "get_live_state"})

    def hot_patch(self, ops: list[dict], probe_sim: bool = True) -> dict:
        return self.call({"action": "hot_patch", "ops": ops, "probe_sim": probe_sim})

    def hot_rollback(self) -> dict:
        return self.call({"action": "hot_rollback"})

    def status(self) -> dict:
        with self._lock:
            if not self.running:
                return {"ok": True, "running": False, "sandbox": sandbox.get_sandbox_status()}
            ping = self.ping()
            state = self.get_live_state()
            # Keep the embedded snapshot comparable to patch and rollback snapshots.
            state.pop("engine_ms", None)
            state.pop("rpc_ms", None)
            return {**ping, "running": True, "port": self.port, "state": state,
                    "os_sandbox": self._job.query_accounting(), "sandbox": sandbox.get_sandbox_status()}

    def stop(self) -> None:
        with self._lock:
            try:
                if self.running:
                    if self._sock is None:
                        self._connect()
                    self._exchange(_encode({"action": "shutdown"}), 2)
                    self._proc.wait(timeout=3)
            except (OSError, ValueError, subprocess.TimeoutExpired):
                pass  # The job remains owned until forced cleanup below.
            finally:
                self._dispose()


_client = LiveEngineClient()


def get_live_client() -> LiveEngineClient:
    return _client


def shutdown_live_client() -> None:
    _client.stop()


atexit.register(shutdown_live_client)
