"""Standard MCP (Model Context Protocol, JSON-RPC 2.0 over stdio) Server for Overload Circuit / CircuitForge.

Connects external AI agents (Antigravity, Desktop GPT, Claude Desktop, Cursor, etc.) to the real
Godot 4.8 engine in a dynamically isolated, budget-monitored sandbox without coupling `chara/` to AI tooling.
"""
from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import forge
import sandbox

SERVER_NAME = "circuit-forge-mcp"
SERVER_VERSION = "1.0.0"
PROTOCOL_VERSION = "2024-11-05"

GODOT_CONSOLE = HERE.parent / "Godot_v4.8-stable_win64.exe" / "Godot_v4.8-stable_win64_console.exe"
CHARA_DIR = HERE.parent / "chara"
RUNNER_SCRIPT = HERE / "mcp_runner.gd"
HANDOFF_PATH = HERE.parent / "HANDOFF.md"

TOOLS: list[dict[str, Any]] = [
    {
        "name": "get_engine_schema",
        "description": "Query the live Godot 4.8 engine for weapon models, cores, flight/gun modules, power costs, max-3 module caps, DSL whitelist rules, and built-in presets.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "parse_module_prompt",
        "description": "Parse a natural-language Chinese/English module idea into a structured CircuitForge DSL spec using deterministic local rules (returns clarification choices if ambiguous).",
        "inputSchema": {
            "type": "object",
            "properties": {
                "prompt": {"type": "string", "description": "Module idea, e.g. '「星雨」分裂5发，60度，每发30%，索敌，4W'"},
                "followup": {"type": "string", "description": "Optional clarification answer to append"},
            },
            "required": ["prompt"],
            "additionalProperties": False,
        },
    },
    {
        "name": "validate_module_spec",
        "description": "Validate a custom module JSON spec against both the Python sandbox precheck and Godot's authoritative pattern.gd whitelist.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "spec": {"type": "object", "description": "Candidate module JSON: {name, watts, steps}"},
            },
            "required": ["spec"],
            "additionalProperties": False,
        },
    },
    {
        "name": "simulate_module",
        "description": "Execute a real 60 Hz headless Godot sandbox simulation (bench.gd + lab.gd + beam.gd) for a module spec and return damage, peak entities, fusions, resonances, budget telemetry, and 10-mode matrix.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "spec": {"type": "object", "description": "Validated module JSON: {name, watts, steps}"},
                "model": {"type": "integer", "enum": [0, 1], "description": "0=折线 (heavy), 1=星弧 (fast)"},
                "laser": {"type": "boolean", "description": "True to test in laser beam mode, false for projectile mode"},
                "patrol": {"type": "boolean", "description": "True for moving patrol targets, false for fixed triple targets"},
                "core": {"type": "integer", "enum": [0, 1, 2], "description": "0=标准 18W, 1=增压 24W, 2=轻量 14W"},
                "bonus_watts": {"type": "integer", "minimum": 0, "maximum": 12},
                "gun_parts": {"type": "array", "items": {"type": "string"}},
                "extra_chips": {"type": "array", "items": {"type": "string"}},
                "include_matrix": {"type": "boolean", "description": "Include 10-mode combo comparison matrix (default true)"},
            },
            "required": ["spec"],
            "additionalProperties": False,
        },
    },
    {
        "name": "optimize_loadout",
        "description": "Run Godot's Circuit.predict_best() optimizer to compute the highest-output legal weapon + circuit + blueprint build respecting power limits and max-3 module caps.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "model": {"type": "integer", "enum": [0, 1]},
                "core": {"type": "integer", "enum": [0, 1, 2]},
                "bonus_watts": {"type": "integer", "minimum": 0, "maximum": 12},
                "owned": {"type": "object", "description": "Optional inventory override map {module_name: count}"},
                "include_campaign_blueprints": {"type": "boolean"},
                "candidate_specs": {"type": "array", "items": {"type": "object"}},
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "save_sandbox_preset",
        "description": "Validate and persist a custom module preset inside the isolated CircuitForge/sandbox_presets/ directory (blocks path traversal and invalid specs).",
        "inputSchema": {
            "type": "object",
            "properties": {
                "preset_id": {"type": "string", "description": "Safe preset identifier (no slashes or ..)"},
                "category": {"type": "string", "enum": ["弹丸交互", "视觉拖尾", "弹道行为", "复合模块"]},
                "spec": {"type": "object"},
            },
            "required": ["preset_id", "spec"],
            "additionalProperties": False,
        },
    },
    {
        "name": "list_sandbox_presets",
        "description": "List all validated presets saved inside the isolated CircuitForge/sandbox_presets/ directory.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
]

RESOURCES: list[dict[str, Any]] = [
    {
        "uri": "overload://schema",
        "name": "Engine & DSL Schema",
        "description": "Live Godot weapon, module, power cost, max-3 cap, and DSL whitelist specification.",
        "mimeType": "application/json",
    },
    {
        "uri": "overload://presets/builtin",
        "name": "Built-in Linkage Presets",
        "description": "Curated built-in module presets and campaign experimental blueprints.",
        "mimeType": "application/json",
    },
    {
        "uri": "overload://handoff",
        "name": "Project Handoff Status",
        "description": "Current repository milestone log and verification state from HANDOFF.md.",
        "mimeType": "text/markdown",
    },
]


def run_godot_action(payload: dict[str, Any], timeout: float = sandbox.MAX_SIM_TIMEOUT_SEC) -> dict[str, Any]:
    """Execute a sandboxed headless Godot call and parse delimited JSON output."""
    if not GODOT_CONSOLE.exists():
        raise sandbox.SandboxError(f"未找到 Godot 控制台可执行文件：{GODOT_CONSOLE}")
    encoded = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    if len(encoded) > sandbox.MAX_JSON_BYTES * 2:
        raise sandbox.SandboxError("引擎请求体超出沙盒上限。")

    tmp_path: Path | None = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w", suffix=".json", prefix="mcp_req_", encoding="utf-8", delete=False
        ) as tf:
            tf.write(json.dumps(payload, ensure_ascii=False))
            tmp_path = Path(tf.name)

        cmd = [
            str(GODOT_CONSOLE),
            "--headless",
            "--path",
            str(CHARA_DIR),
            "--script",
            str(RUNNER_SCRIPT),
            "--",
            "--req",
            str(tmp_path),
        ]
        proc = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
            env=sandbox.sanitized_godot_env(),
        )
        stdout = proc.stdout[: sandbox.MAX_STDOUT_BYTES]
        begin = stdout.find("MCP_RESULT_BEGIN")
        end = stdout.find("MCP_RESULT_END")
        if begin < 0 or end < 0 or end <= begin:
            raise sandbox.SandboxError(f"引擎沙盒未返回合法结果（exit={proc.returncode}）。")
        raw_json = stdout[begin + len("MCP_RESULT_BEGIN") : end].strip()
        return json.loads(raw_json)
    except subprocess.TimeoutExpired as exc:
        raise sandbox.SandboxError(f"引擎沙盒执行超时（>{timeout:.0f}s），已自动熔断终止。") from exc
    finally:
        if tmp_path is not None:
            try:
                tmp_path.unlink(missing_ok=True)
            except OSError:
                pass


def call_tool(name: str, arguments: dict[str, Any]) -> dict[str, Any]:
    t0 = time.perf_counter()
    try:
        if not isinstance(arguments, dict):
            raise sandbox.SandboxError("工具参数必须为 JSON 对象。")

        if name == "get_engine_schema":
            data = run_godot_action({"action": "schema"})
        elif name == "parse_module_prompt":
            prompt = str(arguments.get("prompt", "")).strip()
            followup = str(arguments.get("followup", "")).strip()
            if not (1 <= len(prompt) <= sandbox.MAX_PROMPT_CHARS):
                raise sandbox.SandboxError("prompt 长度须在 1 至 800 字之间。")
            combined = prompt + ("\n" + followup if followup else "")
            q = forge.ask_first(combined)
            if q:
                data = {"ok": True, "needs_clarification": True, **q}
            else:
                spec = forge.local(combined)
                val = run_godot_action({"action": "validate", "spec": spec})
                data = {"ok": True, "needs_clarification": False, "spec": spec, "validation": val}
        elif name == "validate_module_spec":
            spec = arguments.get("spec")
            sandbox.precheck_spec(spec)
            data = run_godot_action({"action": "validate", "spec": spec})
        elif name == "simulate_module":
            spec = arguments.get("spec")
            sandbox.precheck_spec(spec)
            req = {
                "action": "simulate",
                "spec": spec,
                "model": int(arguments.get("model", 0)),
                "laser": bool(arguments.get("laser", False)),
                "patrol": bool(arguments.get("patrol", False)),
                "core": int(arguments.get("core", 0)),
                "bonus_watts": int(arguments.get("bonus_watts", 0)),
                "gun_parts": list(arguments.get("gun_parts", [])),
                "extra_chips": list(arguments.get("extra_chips", [])),
                "include_matrix": bool(arguments.get("include_matrix", True)),
            }
            data = run_godot_action(req)
        elif name == "optimize_loadout":
            req = {
                "action": "optimize",
                "model": int(arguments.get("model", 0)),
                "core": int(arguments.get("core", 0)),
                "bonus_watts": int(arguments.get("bonus_watts", 0)),
                "owned": arguments.get("owned", {}),
                "include_campaign_blueprints": bool(arguments.get("include_campaign_blueprints", True)),
                "candidate_specs": list(arguments.get("candidate_specs", [])),
            }
            for sp in req["candidate_specs"]:
                sandbox.precheck_spec(sp)
            data = run_godot_action(req)
        elif name == "save_sandbox_preset":
            pid = sandbox.sanitize_preset_id(arguments.get("preset_id", ""))
            category = str(arguments.get("category", "复合模块"))
            if category not in {"弹丸交互", "视觉拖尾", "弹道行为", "复合模块"}:
                raise sandbox.SandboxError("category 非法。")
            spec = arguments.get("spec")
            sandbox.precheck_spec(spec)
            val = run_godot_action({"action": "validate", "spec": spec})
            if not val.get("valid", False):
                raise sandbox.SandboxError(f"模块未通过引擎校验：{val.get('error', '')}")
            dest = sandbox.resolve_inside(sandbox.SANDBOX_PRESETS_DIR, f"{pid}.json")
            record = {"preset_id": pid, "category": category, "spec": spec, "saved_at": round(time.time(), 2)}
            dest.write_text(json.dumps(record, ensure_ascii=False, indent=2), encoding="utf-8")
            data = {"ok": True, "preset_id": pid, "path": str(dest), "category": category, "spec": spec}
        elif name == "list_sandbox_presets":
            sandbox.ensure_dirs()
            items = []
            for p in sorted(sandbox.SANDBOX_PRESETS_DIR.glob("*.json")):
                try:
                    obj = json.loads(p.read_text(encoding="utf-8"))
                    if isinstance(obj, dict) and "spec" in obj:
                        items.append(
                            {
                                "preset_id": p.stem,
                                "category": obj.get("category", ""),
                                "name": obj["spec"].get("name", ""),
                                "watts": obj["spec"].get("watts", 0),
                                "spec": obj["spec"],
                            }
                        )
                except (OSError, json.JSONDecodeError):
                    continue
            data = {"ok": True, "count": len(items), "presets": items}
        else:
            raise sandbox.SandboxError(f"未知工具：{name}")

        ms = (time.perf_counter() - t0) * 1000.0
        sandbox.audit_event(name, "ok" if data.get("ok", True) else "rejected", ms, {"keys": sorted(arguments.keys())})
        return {
            "content": [{"type": "text", "text": json.dumps(data, ensure_ascii=False, indent=2)}],
            "structuredContent": data,
            "isError": not bool(data.get("ok", True)),
        }
    except (sandbox.SandboxError, ValueError, TypeError) as exc:
        ms = (time.perf_counter() - t0) * 1000.0
        err_payload = {"ok": False, "error": str(exc)}
        sandbox.audit_event(name, "error", ms, {"error": str(exc)[:120]})
        return {
            "content": [{"type": "text", "text": json.dumps(err_payload, ensure_ascii=False)}],
            "structuredContent": err_payload,
            "isError": True,
        }


def read_resource(uri: str) -> dict[str, Any]:
    if uri == "overload://schema":
        data = run_godot_action({"action": "schema"})
        return {"contents": [{"uri": uri, "mimeType": "application/json", "text": json.dumps(data, ensure_ascii=False, indent=2)}]}
    if uri == "overload://presets/builtin":
        schema = run_godot_action({"action": "schema"})
        payload = {
            "builtin_presets": schema.get("builtin_presets", []),
            "campaign_blueprints": schema.get("campaign_blueprints", []),
        }
        return {"contents": [{"uri": uri, "mimeType": "application/json", "text": json.dumps(payload, ensure_ascii=False, indent=2)}]}
    if uri == "overload://handoff":
        text = HANDOFF_PATH.read_text(encoding="utf-8") if HANDOFF_PATH.exists() else "# HANDOFF.md not found"
        return {"contents": [{"uri": uri, "mimeType": "text/markdown", "text": text}]}
    raise KeyError(f"Unknown resource URI: {uri}")


def handle_rpc(msg: dict[str, Any]) -> dict[str, Any] | None:
    """Process one JSON-RPC 2.0 request and return the response dict (or None for notifications)."""
    method = msg.get("method")
    req_id = msg.get("id")
    params = msg.get("params") or {}

    if method == "notifications/initialized" or (req_id is None and str(method).startswith("notifications/")):
        return None
    if method == "initialize":
        client_ver = params.get("protocolVersion", PROTOCOL_VERSION)
        return {
            "jsonrpc": "2.0",
            "id": req_id,
            "result": {
                "protocolVersion": client_ver if isinstance(client_ver, str) else PROTOCOL_VERSION,
                "capabilities": {"tools": {"listChanged": False}, "resources": {"subscribe": False, "listChanged": False}},
                "serverInfo": {"name": SERVER_NAME, "version": SERVER_VERSION},
            },
        }
    if method == "ping":
        return {"jsonrpc": "2.0", "id": req_id, "result": {}}
    if method == "tools/list":
        return {"jsonrpc": "2.0", "id": req_id, "result": {"tools": TOOLS}}
    if method == "tools/call":
        tname = str(params.get("name", ""))
        targs = params.get("arguments") or {}
        return {"jsonrpc": "2.0", "id": req_id, "result": call_tool(tname, targs)}
    if method == "resources/list":
        return {"jsonrpc": "2.0", "id": req_id, "result": {"resources": RESOURCES}}
    if method == "resources/read":
        uri = str(params.get("uri", ""))
        try:
            return {"jsonrpc": "2.0", "id": req_id, "result": read_resource(uri)}
        except KeyError as exc:
            return {"jsonrpc": "2.0", "id": req_id, "error": {"code": -32602, "message": str(exc)}}
    return {
        "jsonrpc": "2.0",
        "id": req_id,
        "error": {"code": -32601, "message": f"Method not found: {method}"},
    }


def _read_message(stream: Any) -> tuple[dict[str, Any] | None, bool]:
    """Support both newline-delimited JSON (MCP 2024+ stdio) and Content-Length framing."""
    while True:
        line = stream.readline()
        if not line:
            return None, False
        stripped = line.strip()
        if not stripped:
            continue
        if stripped.lower().startswith(b"content-length:"):
            length = int(stripped.split(b":", 1)[1].strip())
            while True:
                hdr = stream.readline()
                if not hdr or hdr in (b"\r\n", b"\n"):
                    break
            body = stream.read(length)
            return json.loads(body.decode("utf-8")), True
        return json.loads(stripped.decode("utf-8")), False


def _write_message(stream: Any, payload: dict[str, Any], framed: bool) -> None:
    raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    if framed:
        stream.write(f"Content-Length: {len(raw)}\r\n\r\n".encode("ascii") + raw)
    else:
        stream.write(raw + b"\n")
    stream.flush()


def serve_stdio() -> int:
    stdin_buf = sys.stdin.buffer
    stdout_buf = sys.stdout.buffer
    while True:
        try:
            msg, framed = _read_message(stdin_buf)
        except json.JSONDecodeError as exc:
            _write_message(
                stdout_buf,
                {"jsonrpc": "2.0", "id": None, "error": {"code": -32700, "message": f"Parse error: {exc}"}},
                False,
            )
            continue
        if msg is None:
            return 0
        if not isinstance(msg, dict):
            continue
        resp = handle_rpc(msg)
        if resp is not None:
            _write_message(stdout_buf, resp, framed)


def main() -> int:
    if "--self-test" in sys.argv:
        init_res = handle_rpc({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
        schema_res = call_tool("get_engine_schema", {})
        ok = bool(init_res and not schema_res.get("isError"))
        print("MCP self-test:", "PASS" if ok else "FAIL")
        return 0 if ok else 1
    return serve_stdio()


if __name__ == "__main__":
    sys.exit(main())
