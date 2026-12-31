"""Dynamic resource isolation, path guard, payload validation, and audit logging for CircuitForge MCP."""
from __future__ import annotations

import ctypes
import json
import os
import re
import signal
import subprocess
import tempfile
import threading
import time
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parent
CHARA_DIR = REPO_ROOT / "chara"
# Optional isolated storage for self-checks (including child stdio servers).
_scratch = tempfile.TemporaryDirectory(prefix="forge_check_") if os.getenv("CIRCUITFORGE_EPHEMERAL") == "1" else None
_storage = Path(_scratch.name) if _scratch else HERE
SANDBOX_PRESETS_DIR = _storage / "sandbox_presets"
SANDBOX_LOGS_DIR = _storage / "sandbox_logs"
AUDIT_LOG_PATH = SANDBOX_LOGS_DIR / "mcp_audit.jsonl"

MAX_JSON_BYTES = 32768
MAX_PROMPT_CHARS = 800
MAX_SIM_TIMEOUT_SEC = 12.0
MAX_STDOUT_BYTES = 512 * 1024
MAX_AUDIT_LINES = 500
MAX_CONCURRENT_SANDBOXES = 4
DEFAULT_MEMORY_LIMIT_MB = 512
DEFAULT_MAX_PROCESSES = 4
MAX_GAMEPLAY_STEPS = 12
MAX_VISUAL_STEPS = 2
MAX_MODULE_WATTS = 64

SAFE_FILENAME_RE = re.compile(r"^[A-Za-z0-9_\-\u4e00-\u9fff]{1,32}$")
ALLOWED_OPS = frozenset(
    {"trail", "fusion", "star", "ammo", "visual", "orbit", "split", "turn", "speed", "seek", "blast", "wait", "heavy",
     "zone", "status", "motion", "utility", "nova", "bounce", "pierce", "damage"}
)


class SandboxError(ValueError):
    """Raised when a request violates CircuitForge sandbox boundaries."""


def ensure_dirs() -> None:
    SANDBOX_PRESETS_DIR.mkdir(parents=True, exist_ok=True)
    SANDBOX_LOGS_DIR.mkdir(parents=True, exist_ok=True)


def sanitize_preset_id(raw: str) -> str:
    if not isinstance(raw, str):
        raise SandboxError("预设标识必须为字符串。")
    cleaned = raw.strip()
    if not cleaned or "/" in cleaned or "\\" in cleaned or ".." in cleaned or "\x00" in cleaned:
        raise SandboxError("拒绝非法路径字符（禁止目录穿越或路径分隔符）。")
    if not SAFE_FILENAME_RE.match(cleaned):
        raise SandboxError("预设文件名仅允许 1–32 位中英文、数字、下划线或短横线。")
    return cleaned


def resolve_inside(root: Path, relative_name: str) -> Path:
    """Resolve a filename strictly inside `root`, rejecting traversal or symlink escape."""
    ensure_dirs()
    root_resolved = root.resolve()
    if "\x00" in relative_name or Path(relative_name).is_absolute():
        raise SandboxError("禁止访问沙盒外绝对路径。")
    candidate = (root_resolved / relative_name).resolve()
    try:
        candidate.relative_to(root_resolved)
    except ValueError as exc:
        raise SandboxError("路径越界：拒绝访问沙盒目录之外的文件。") from exc
    return candidate


_XY = {"x": (-12, 12), "y": (-12, 12)}
_PRIMITIVES = {
    "circle": {**_XY, "r": (0.8, 10)},
    "rect": {**_XY, "w": (1.2, 20), "h": (1.2, 20), "rot": (-3.15, 3.15)},
    "capsule": {**_XY, "len": (1.2, 20), "r": (0.8, 7), "rot": (-3.15, 3.15)},
    "poly": {"pts": (-12, 12)},
}
_SUBTYPES = {"zone": "effect", "motion": "style", "utility": "kind", "status": "kind"}


def _number(value: Any, lo: float, hi: float) -> bool:
    return type(value) in (int, float) and lo <= value <= hi


def _check_visual(step: dict) -> None:
    label = step.get("label", "")
    if not isinstance(label, str) or len(label) > 8 or re.search(r"[\x00-\x1f\x7f-\x9f]", label):
        raise SandboxError("外观标签最多 8 字，不能含控制字符。")
    if step.get("shape") != "custom" and "primitives" not in step:
        return
    parts = step.get("primitives")
    if not isinstance(parts, list) or not 1 <= len(parts) <= 8:
        raise SandboxError("矢量定制需要 1 至 8 个图元。")
    for part in parts:
        if not isinstance(part, dict) or not isinstance(part.get("kind"), str) or part["kind"] not in _PRIMITIVES:
            raise SandboxError("图元类型非法。")
        rules = _PRIMITIVES[part["kind"]]
        if set(part) - {"kind", "tone", "mirror_y"} - rules.keys():
            raise SandboxError("图元含未注册字段。")
        if part.get("tone") not in ("main", "rim", "core", "dark") or type(part.get("mirror_y", False)) is not bool:
            raise SandboxError("图元色槽或镜像标记非法。")
        for field, bounds in rules.items():
            value = part.get(field)
            if field == "rot" and field not in part:
                continue
            if field == "pts":
                if not isinstance(value, list) or not 3 <= len(value) <= 8 or not all(
                    isinstance(pt, list) and len(pt) == 2 and all(_number(c, *bounds) for c in pt)
                    for pt in value
                ):
                    raise SandboxError("多边形需要 3 至 8 对合法坐标。")
            elif not _number(value, *bounds):
                raise SandboxError(f"图元参数 {field} 缺失或越界。")


def _check_motion(step: dict) -> None:
    style = step.get("style")
    if style not in ("boomerang", "wave", "spiral", "custom"):
        raise SandboxError(f"轨迹类型不受支持：{style!r}。")
    label = step.get("label", "")
    if not isinstance(label, str) or len(label) > 8 or re.search(r"[\x00-\x1f\x7f-\x9f]", label):
        raise SandboxError("轨迹标签最多 8 字，不能含控制字符。")
    if style != "custom" and "waypoints" not in step:
        return
    if style != "custom":
        raise SandboxError("仅自绘轨迹允许附带航点列表。")
    wps = step.get("waypoints")
    if not isinstance(wps, list) or not 2 <= len(wps) <= 8:
        raise SandboxError("自绘轨迹需要 2 至 8 个相对航点。")
    for pt in wps:
        if not isinstance(pt, list) or len(pt) != 2 or not all(_number(c, -1.5, 1.5) for c in pt):
            raise SandboxError("轨迹航点须为一对 -1.5 至 1.5 的相对坐标。")


def precheck_spec(spec: Any) -> None:
    """Fast Python-side static guard before invoking Godot's authoritative Pattern.validate()."""
    if not isinstance(spec, dict):
        raise SandboxError("模块定义必须为 JSON 对象。")
    try:
        encoded = json.dumps(spec, ensure_ascii=False, allow_nan=False).encode("utf-8")
    except (TypeError, ValueError, RecursionError) as exc:
        raise SandboxError("模块必须为有限数值和合法 JSON 数据。") from exc
    if len(encoded) > MAX_JSON_BYTES:
        raise SandboxError(f"模块定义超出大小上限（{MAX_JSON_BYTES} 字节）。")
    if set(spec.keys()) != {"name", "watts", "steps"}:
        raise SandboxError("顶层字段仅允许 name、watts、steps。")
    watts = spec["watts"]
    if not _number(watts, 1, MAX_MODULE_WATTS) or int(watts) != watts:
        raise SandboxError("功耗须为 1 至 64 的整数。")
    seen = {op: set() for op in _SUBTYPES}
    unique = set()
    branches = 1
    steps = spec.get("steps")
    if not isinstance(steps, list) or len(steps) < 1:
        raise SandboxError("steps 至少需要 1 个动作。")
    if len(steps) > MAX_GAMEPLAY_STEPS + MAX_VISUAL_STEPS:
        raise SandboxError(
            f"steps 最多允许 {MAX_GAMEPLAY_STEPS} 个玩法动作与 {MAX_VISUAL_STEPS} 个外观动作（共 {MAX_GAMEPLAY_STEPS + MAX_VISUAL_STEPS} 步）。"
        )
    gameplay_steps = 0
    visual_steps = 0
    for idx, step in enumerate(steps):
        if not isinstance(step, dict):
            raise SandboxError(f"第 {idx + 1} 步动作格式非法。")
        op = step.get("op")
        if not isinstance(op, str) or op not in ALLOWED_OPS:
            raise SandboxError(f"拒绝未注册动作：{op!r}（严禁注入脚本或未知指令）。")
        if op == "visual":
            _check_visual(step)
            visual_steps += 1
        else:
            if op == "motion":
                _check_motion(step)
            gameplay_steps += 1
        if op in _SUBTYPES:
            subtype = step.get(_SUBTYPES[op])
            if not isinstance(subtype, str) or subtype in seen[op] or len(seen[op]) >= 3:
                raise SandboxError(f"{op} 最多允许 3 种不同效果，类型不可缺失或重复。")
            seen[op].add(subtype)
        if op in ("fusion", "trail", "star", "ammo", "orbit", "blast", "nova", "bounce", "pierce", "damage"):
            if op in unique:
                raise SandboxError(f"{op} 只能出现一次。")
            unique.add(op)
        if op == "damage" and (set(step) != {"op", "mult"} or not _number(step["mult"], 0.5, 3)):
            raise SandboxError("威能倍率须为 0.5 至 3。")
        if op in ("orbit", "split", "nova"):
            count = step.get("count")
            if not _number(count, 2, 9) or int(count) != count:
                raise SandboxError("分支数量须为 2 至 9 的整数。")
            branches *= int(count)
        elif op == "trail" and step.get("tone") == "dual":
            branches *= 2
        if branches > 12:
            raise SandboxError("单模块总分支最多 12 支。")
    if visual_steps > MAX_VISUAL_STEPS:
        raise SandboxError(f"visual 外观动作最多允许 {MAX_VISUAL_STEPS} 个。")
    if gameplay_steps > MAX_GAMEPLAY_STEPS:
        raise SandboxError(f"玩法动作最多 {MAX_GAMEPLAY_STEPS} 步（可额外附带 {MAX_VISUAL_STEPS} 个 visual 外观动作）。")


def sanitized_godot_env() -> dict[str, str]:
    """Strip model secrets from child engine process environment."""
    env = {
        k: v
        for k, v in os.environ.items()
        if not k.upper().startswith(("ANTHROPIC_", "OPENAI_", "GEMINI_", "DEEPSEEK_"))
        and not k.upper().endswith(("_API_KEY", "_TOKEN", "_SECRET", "_PASSWORD"))
        and k.upper() != "FORGE_SESSION"
    }
    env["FORGE_DIR"] = HERE.as_posix()
    return env


def audit_event(tool: str, status: str, duration_ms: float, detail: dict[str, Any] | None = None) -> None:
    """Append a bounded structured audit record to sandbox_logs/mcp_audit.jsonl."""
    try:
        ensure_dirs()
        record = {
            "ts": round(time.time(), 3),
            "tool": tool,
            "status": status,
            "duration_ms": round(duration_ms, 2),
            "detail": detail or {},
        }
        with AUDIT_LOG_PATH.open("a", encoding="utf-8") as fh:
            fh.write(json.dumps(record, ensure_ascii=False) + "\n")
        # Keep audit log bounded so long unattended runs never bloat disk.
        if AUDIT_LOG_PATH.stat().st_size > 256 * 1024:
            lines = AUDIT_LOG_PATH.read_text(encoding="utf-8", errors="replace").splitlines()
            AUDIT_LOG_PATH.write_text("\n".join(lines[-MAX_AUDIT_LINES:]) + "\n", encoding="utf-8")
    except OSError:
        pass


class SandboxSlotGuard:
    """One admission pool per Python host, shared by cold and resident engines."""

    def __init__(self, max_slots: int = MAX_CONCURRENT_SANDBOXES):
        if type(max_slots) is not int or max_slots < 1:
            raise ValueError("max_slots must be a positive integer")
        self.max_slots = max_slots
        self._available = threading.Condition(threading.Lock())
        self._active = self._peak = self._total = self._rejected = 0

    def acquire(self, timeout: float = 0.0) -> bool:
        with self._available:
            if not self._available.wait_for(lambda: self._active < self.max_slots, timeout):
                self._rejected += 1
                raise SandboxError(f"沙盒并发槽位已满（上限 {self.max_slots}）。")
            self._active += 1
            self._peak = max(self._peak, self._active)
            self._total += 1
            return True

    def release(self) -> None:
        with self._available:
            if not self._active:
                raise RuntimeError("未持有沙盒槽位。")
            self._active -= 1
            self._available.notify()

    def snapshot(self) -> dict:
        with self._available:
            return {"max_slots": self.max_slots, "active": self._active, "peak_active": self._peak,
                    "total_acquired": self._total, "rejected": self._rejected}


DEFAULT_SLOT_GUARD = SandboxSlotGuard()

# Win32 uses LLP64. Only SIZE_T / ULONG_PTR follow pointer width.
DWORD, LARGE_INTEGER, SIZE_T = ctypes.c_uint32, ctypes.c_int64, ctypes.c_size_t
HANDLE = ctypes.c_void_p
JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x2000
JOB_OBJECT_LIMIT_JOB_MEMORY = 0x0200
JOB_OBJECT_LIMIT_ACTIVE_PROCESS = 0x0008
JOB_FLAGS = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE | JOB_OBJECT_LIMIT_JOB_MEMORY | JOB_OBJECT_LIMIT_ACTIVE_PROCESS
JobObjectBasicAccountingInformation = 1
JobObjectExtendedLimitInformation = 9
PROCESS_SET_QUOTA, PROCESS_TERMINATE = 0x0100, 0x0001


class JOBOBJECT_BASIC_LIMIT_INFORMATION(ctypes.Structure):
    _fields_ = [
        ("PerProcessUserTimeLimit", LARGE_INTEGER), ("PerJobUserTimeLimit", LARGE_INTEGER),
        ("LimitFlags", DWORD), ("MinimumWorkingSetSize", SIZE_T), ("MaximumWorkingSetSize", SIZE_T),
        ("ActiveProcessLimit", DWORD), ("Affinity", SIZE_T), ("PriorityClass", DWORD),
        ("SchedulingClass", DWORD),
    ]


class IO_COUNTERS(ctypes.Structure):
    _fields_ = [(name, ctypes.c_uint64) for name in (
        "ReadOperationCount", "WriteOperationCount", "OtherOperationCount",
        "ReadTransferCount", "WriteTransferCount", "OtherTransferCount")]


class JOBOBJECT_EXTENDED_LIMIT_INFORMATION(ctypes.Structure):
    _fields_ = [
        ("BasicLimitInformation", JOBOBJECT_BASIC_LIMIT_INFORMATION), ("IoInfo", IO_COUNTERS),
        ("ProcessMemoryLimit", SIZE_T), ("JobMemoryLimit", SIZE_T),
        ("PeakProcessMemoryUsed", SIZE_T), ("PeakJobMemoryUsed", SIZE_T),
    ]


class JOBOBJECT_BASIC_ACCOUNTING_INFORMATION(ctypes.Structure):
    _fields_ = [
        ("TotalUserTime", LARGE_INTEGER), ("TotalKernelTime", LARGE_INTEGER),
        ("ThisPeriodTotalUserTime", LARGE_INTEGER), ("ThisPeriodTotalKernelTime", LARGE_INTEGER),
        ("TotalPageFaultCount", DWORD), ("TotalProcesses", DWORD), ("ActiveProcesses", DWORD),
        ("TotalTerminatedProcesses", DWORD),
    ]


if os.name == "nt":
    _kernel = ctypes.WinDLL("kernel32", use_last_error=True)

    def _bind(name, result, *args):
        fn = getattr(_kernel, name)
        fn.restype, fn.argtypes = result, args

    _bind("CreateJobObjectW", HANDLE, HANDLE, HANDLE, ctypes.c_wchar_p)
    _bind("SetInformationJobObject", ctypes.c_int, HANDLE, DWORD, HANDLE, DWORD)
    _bind("QueryInformationJobObject", ctypes.c_int, HANDLE, DWORD, HANDLE, DWORD, ctypes.POINTER(DWORD))
    _bind("AssignProcessToJobObject", ctypes.c_int, HANDLE, HANDLE)
    _bind("TerminateJobObject", ctypes.c_int, HANDLE, DWORD)
    _bind("OpenProcess", HANDLE, DWORD, ctypes.c_int, DWORD)
    _bind("CloseHandle", ctypes.c_int, HANDLE)

    class _ThreadEntry(ctypes.Structure):
        _fields_ = [(name, DWORD) for name in ("size", "usage", "tid", "pid", "base", "delta", "flags")]

    _bind("CreateToolhelp32Snapshot", HANDLE, DWORD, DWORD)
    _bind("Thread32First", ctypes.c_int, HANDLE, ctypes.POINTER(_ThreadEntry))
    _bind("Thread32Next", ctypes.c_int, HANDLE, ctypes.POINTER(_ThreadEntry))
    _bind("OpenThread", HANDLE, DWORD, ctypes.c_int, DWORD)
    _bind("ResumeThread", DWORD, HANDLE)


def _win_check(success, operation: str) -> None:
    if not success:
        raise SandboxError(f"{operation} 失败，WinError {ctypes.get_last_error()}。")


def _resume_child(pid: int) -> None:
    # Popen closes the primary thread handle. Reopen only our suspended child's
    # initial thread so even the console launcher cannot spawn before assignment.
    snapshot = _kernel.CreateToolhelp32Snapshot(0x4, 0)  # TH32CS_SNAPTHREAD
    _win_check(snapshot != HANDLE(-1).value, "CreateToolhelp32Snapshot")
    try:
        entry = _ThreadEntry(ctypes.sizeof(_ThreadEntry))
        found = _kernel.Thread32First(snapshot, ctypes.byref(entry))
        while found and entry.pid != pid:
            entry.size = ctypes.sizeof(entry)
            found = _kernel.Thread32Next(snapshot, ctypes.byref(entry))
        _win_check(found, "Thread32Next")
        thread = _kernel.OpenThread(0x2, False, entry.tid)  # THREAD_SUSPEND_RESUME
        _win_check(thread, "OpenThread")
        try:
            _win_check(_kernel.ResumeThread(thread) != 0xFFFFFFFF, "ResumeThread")
        finally:
            _kernel.CloseHandle(thread)
    finally:
        _kernel.CloseHandle(snapshot)


class WindowsJobSandbox:
    """Fail closed on Windows. Other systems expose explicit unenforced telemetry."""

    def __init__(self, memory_limit_mb: int = DEFAULT_MEMORY_LIMIT_MB, max_processes: int = DEFAULT_MAX_PROCESSES):
        if (type(memory_limit_mb) is not int or not 0 < memory_limit_mb <= SIZE_T(-1).value >> 20
                or type(max_processes) is not int or not 0 < max_processes <= 0xFFFFFFFF):
            raise SandboxError("沙盒内存或进程配额无效。")
        self.memory_limit_mb = memory_limit_mb
        self.max_processes = max_processes
        self._handle = None
        if os.name != "nt":
            return
        sizes = tuple(map(ctypes.sizeof, (JOBOBJECT_BASIC_LIMIT_INFORMATION, IO_COUNTERS,
                                         JOBOBJECT_EXTENDED_LIMIT_INFORMATION, JOBOBJECT_BASIC_ACCOUNTING_INFORMATION)))
        if sizes != ((64, 48, 144, 48) if ctypes.sizeof(HANDLE) == 8 else (48, 48, 112, 48)):
            raise SandboxError(f"Windows Job Object 结构体尺寸异常 {sizes}")
        limits = JOBOBJECT_EXTENDED_LIMIT_INFORMATION()
        limits.BasicLimitInformation.LimitFlags = JOB_FLAGS
        limits.BasicLimitInformation.ActiveProcessLimit = max_processes
        limits.JobMemoryLimit = memory_limit_mb << 20
        self._handle = _kernel.CreateJobObjectW(None, None, None)
        _win_check(self._handle, "CreateJobObjectW")
        try:
            _win_check(_kernel.SetInformationJobObject(self._handle, JobObjectExtendedLimitInformation,
                                                       ctypes.byref(limits), ctypes.sizeof(limits)), "SetInformationJobObject")
        except BaseException:
            self.close()
            raise

    @property
    def os_enforced(self) -> bool:
        return bool(self._handle)

    def attach_pid(self, pid: int) -> bool:
        if not self._handle:
            return False
        process = _kernel.OpenProcess(PROCESS_SET_QUOTA | PROCESS_TERMINATE, False, pid)
        _win_check(process, "OpenProcess")
        try:
            _win_check(_kernel.AssignProcessToJobObject(self._handle, process), "AssignProcessToJobObject")
            return True
        finally:
            _kernel.CloseHandle(process)

    def _query(self, kind, info) -> None:
        _win_check(_kernel.QueryInformationJobObject(self._handle, kind, ctypes.byref(info),
                                                     ctypes.sizeof(info), None), "QueryInformationJobObject")

    def query_accounting(self) -> dict:
        limits = JOBOBJECT_EXTENDED_LIMIT_INFORMATION()
        stats = JOBOBJECT_BASIC_ACCOUNTING_INFORMATION()
        if self._handle:
            self._query(JobObjectExtendedLimitInformation, limits)
            self._query(JobObjectBasicAccountingInformation, stats)
            basic = limits.BasicLimitInformation
            if (basic.LimitFlags & JOB_FLAGS != JOB_FLAGS or basic.ActiveProcessLimit != self.max_processes
                    or limits.JobMemoryLimit != self.memory_limit_mb << 20):
                raise SandboxError("Windows Job Object 配额回读不匹配。")
        return {"os_enforced": self.os_enforced, "memory_limit_mb": self.memory_limit_mb,
                "max_processes": self.max_processes, "peak_job_memory_mb": round(limits.PeakJobMemoryUsed / 2**20, 3),
                "user_time_ms": stats.TotalUserTime / 10000, "kernel_time_ms": stats.TotalKernelTime / 10000,
                "active_processes": stats.ActiveProcesses}

    def terminate(self, exit_code=1) -> None:
        if self._handle:
            _win_check(_kernel.TerminateJobObject(self._handle, exit_code), "TerminateJobObject")

    def close(self) -> None:
        if self._handle:
            _win_check(_kernel.CloseHandle(self._handle), "CloseHandle")
            self._handle = None

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()

    def launch(self, cmd, *, env, stdout, stderr) -> subprocess.Popen:
        flags = (0x4 | subprocess.CREATE_NO_WINDOW) if os.name == "nt" else 0  # CREATE_SUSPENDED
        proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=stdout, stderr=stderr, env=env,
                                creationflags=flags, start_new_session=os.name == "posix")
        try:
            attached = self.attach_pid(proc.pid)
            if os.name == "nt":
                if not attached:
                    raise SandboxError("无法挂载 Windows Job Object。")
                _resume_child(proc.pid)
            return proc
        except BaseException:
            proc.kill()
            proc.communicate()
            raise

    def kill_tree(self, proc: subprocess.Popen) -> None:
        if self._handle:
            self.terminate()
        elif os.name == "posix":
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
        else:
            proc.kill()


def run_sandboxed_process(cmd, *, timeout=MAX_SIM_TIMEOUT_SEC, env=None, max_memory_mb=DEFAULT_MEMORY_LIMIT_MB,
                          max_processes=DEFAULT_MAX_PROCESSES, max_stdout_bytes=MAX_STDOUT_BYTES, slot_guard=None):
    guard = slot_guard if slot_guard is not None else DEFAULT_SLOT_GUARD
    guard.acquire()
    start = time.perf_counter()
    try:
        with WindowsJobSandbox(max_memory_mb, max_processes) as job:
            proc = job.launch(cmd, env=env if env is not None else sanitized_godot_env(),
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            try:
                stdout, stderr = proc.communicate(timeout=timeout)
            except BaseException as exc:
                job.kill_tree(proc)
                proc.communicate()
                if isinstance(exc, subprocess.TimeoutExpired):
                    raise SandboxError(f"引擎沙盒执行超时（>{timeout:g}s），已终止进程树。") from exc
                raise
            if len(stdout) > max_stdout_bytes:
                raise SandboxError(f"沙盒标准输出超出 {max_stdout_bytes} 字节上限。")
            return {"returncode": proc.returncode, "stdout": stdout.decode("utf-8", "replace"),
                    "stderr": stderr.decode("utf-8", "replace"), "duration_ms": (time.perf_counter() - start) * 1000,
                    "os_sandbox": job.query_accounting()}
    finally:
        guard.release()


def get_sandbox_status() -> dict:
    return {"slots": DEFAULT_SLOT_GUARD.snapshot(), "platform": os.name, "windows_job_supported": os.name == "nt",
            "memory_limit_mb": DEFAULT_MEMORY_LIMIT_MB, "max_processes": DEFAULT_MAX_PROCESSES}
