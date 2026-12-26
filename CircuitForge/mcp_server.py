"""Standard MCP (Model Context Protocol, JSON-RPC 2.0 over stdio) Server for Overload Circuit / CircuitForge.

Connects external AI agents (Antigravity, Desktop GPT, Claude Desktop, Cursor, etc.) to the real
Godot 4.8 engine in a dynamically isolated, budget-monitored sandbox without coupling `chara/` to AI tooling.
"""
from __future__ import annotations

import json
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import adapter
import ai_evolver
import ai_playtester
import balance_auditor
import live_rpc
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
        "name": "list_adapters",
        "description": "List all registered Engine Adapters behind this MCP server (proving multi-project AI engine decoupling).",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "get_engine_schema",
        "description": "Query the selected engine adapter (default 'overload-circuit') for weapon/entity rules, limits, costs, and DSL whitelist.",
        "inputSchema": {
            "type": "object",
            "properties": {"adapter": {"type": "string", "description": "Adapter ID (default: 'overload-circuit')"}},
            "additionalProperties": False,
        },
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
        "description": "Validate a custom module/entity JSON spec against the selected engine adapter's authoritative sandbox whitelist.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "adapter": {"type": "string", "description": "Adapter ID (default: 'overload-circuit')"},
                "spec": {"type": "object", "description": "Candidate DSL JSON object"},
            },
            "required": ["spec"],
            "additionalProperties": False,
        },
    },
    {
        "name": "simulate_module",
        "description": "Execute a real sandboxed simulation via the selected engine adapter and return structured damage, efficiency, and execution budget telemetry.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "adapter": {"type": "string", "description": "Adapter ID (default: 'overload-circuit')"},
                "spec": {"type": "object", "description": "Validated DSL JSON"},
                "model": {"type": "integer", "enum": [0, 1], "description": "0=折线 (heavy), 1=星弧 (fast)"},
                "laser": {"type": "boolean", "description": "True to test in laser beam mode, false for projectile mode"},
                "patrol": {"type": "boolean", "description": "True for moving patrol targets, false for fixed triple targets"},
                "core": {"type": "integer", "enum": [0, 1, 2], "description": "0=标准 18W, 1=增压 24W, 2=轻量 14W"},
                "bonus_watts": {"type": "integer", "minimum": 0, "maximum": 12},
                "gun_parts": {"type": "array", "items": {"type": "string"}},
                "extra_chips": {"type": "array", "items": {"type": "string"}},
                "include_matrix": {"type": "boolean", "description": "Include 10-mode combo comparison matrix (default true)"},
                "enemies": {"type": "integer", "minimum": 5, "maximum": 20},
            },
            "required": ["spec"],
            "additionalProperties": False,
        },
    },
    {
        "name": "optimize_loadout",
        "description": "Run the selected engine adapter's optimizer under resource/sandbox constraints.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "adapter": {"type": "string", "description": "Adapter ID (default: 'overload-circuit')"},
                "model": {"type": "integer", "enum": [0, 1]},
                "core": {"type": "integer", "enum": [0, 1, 2]},
                "bonus_watts": {"type": "integer", "minimum": 0, "maximum": 12},
                "owned": {"type": "object", "description": "Optional inventory override map {module_name: count}"},
                "include_campaign_blueprints": {"type": "boolean"},
                "candidate_specs": {"type": "array", "items": {"type": "object"}},
                "budget": {"type": "integer", "minimum": 40, "maximum": 200},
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
    {
        "name": "diff_modules",
        "description": "Run an A/B head-to-head sandbox simulation comparing two module/entity specs under identical conditions and return structured delta metrics and winner verdict.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "adapter": {"type": "string", "description": "Adapter ID (default: 'overload-circuit')"},
                "spec_a": {"type": "object", "description": "Baseline candidate A"},
                "spec_b": {"type": "object", "description": "Challenger candidate B"},
                "model": {"type": "integer", "enum": [0, 1]},
                "laser": {"type": "boolean"},
                "patrol": {"type": "boolean"},
                "core": {"type": "integer", "enum": [0, 1, 2]},
                "bonus_watts": {"type": "integer", "minimum": 0, "maximum": 12},
            },
            "required": ["spec_a", "spec_b"],
            "additionalProperties": False,
        },
    },
    {
        "name": "run_balance_playtest",
        "description": "Launch an autonomous headless Godot AI playtest bot through real Overload Circuit campaign waves (combat dodging, tactical props, Wave 3 Commander, Wave 5 Boss, ECHO AI Advisor builds) and return structured balance telemetry.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "char_index": {"type": "integer", "minimum": 0, "maximum": 2, "description": "0=零式, 1=星织, 2=绯刃 (omit to test all 3)"},
                "difficulty": {"type": "integer", "minimum": 1, "maximum": 5, "description": "Difficulty tier 1..5 (default: 1)"},
                "max_waves": {"type": "integer", "minimum": 1, "maximum": 5, "description": "Waves to simulate per run (default: 3)"},
                "seeds": {"type": "integer", "minimum": 1, "maximum": 2, "description": "Deterministic seed runs per character (default: 1)"},
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "evolve_module",
        "description": "Run a closed-loop multi-generation evolutionary DSL search inside headless Godot 4.8 (`batch_simulate`) to synthesize a Pareto-optimal custom module for a design goal under power and entity budget limits.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "goal": {"type": "string", "enum": ["high_dps", "watt_efficient", "anti_cover"], "description": "Optimization goal (default: 'high_dps')"},
                "max_watts": {"type": "integer", "minimum": 3, "maximum": 14, "description": "Maximum allowed watt cost (default: 8)"},
                "model": {"type": "integer", "enum": [0, 1], "description": "0=折线, 1=星弧"},
                "laser": {"type": "boolean", "description": "Optimize for laser mode (default: true)"},
                "patrol": {"type": "boolean", "description": "Evaluate against moving patrol targets"},
                "generations": {"type": "integer", "minimum": 1, "maximum": 4, "description": "Evolution generations (default: 3)"},
                "seed": {"type": "integer", "description": "Deterministic evolution seed"},
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "audit_game_balance",
        "description": "Execute a full automated game balance audit combining single-module ROI, experimental blueprint efficiency, Wave 3 shop economy, and Dual-Persona (`human` vs `pro`) headless Godot playtesting.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "max_waves": {"type": "integer", "minimum": 1, "maximum": 5, "description": "Waves per playtest match (default: 3 for fast MCP response, up to 5)"},
                "quick": {"type": "boolean", "description": "True samples Diff 1/3/5 (default: true); false runs full Diff 1..5"},
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "live_engine_status",
        "description": "Inspect, start or stop the session's resident Godot engine and inspect its board and OS quotas.",
        "inputSchema": {
            "type": "object",
            "properties": {"action": {"type": "string", "enum": ["status", "start", "stop"], "default": "status"}},
            "additionalProperties": False,
        },
    },
    {
        "name": "live_hot_patch",
        "description": "Atomically edit the live board. Flight slots 1–11, gun slots 0–11. inside=true selects the gun. Optional probe runs a real simulation.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "ops": {"type": "array", "minItems": 1, "items": {
                    "type": "object", "required": ["op"], "additionalProperties": False,
                    "properties": {
                        "op": {"type": "string", "enum": ["set_weapon", "equip_flight", "equip_gun",
                                                            "upgrade", "move_or_swap", "install_custom", "clear_layer"]},
                        "model": {"type": "integer", "enum": [0, 1]}, "laser": {"type": "boolean"},
                        "core": {"type": "integer", "enum": [0, 1, 2]},
                        "bonus_watts": {"type": "integer", "minimum": 0, "maximum": 12},
                        "slot": {"type": "integer", "minimum": 0, "maximum": 11},
                        "from_slot": {"type": "integer", "minimum": 0, "maximum": 11},
                        "to_slot": {"type": "integer", "minimum": 0, "maximum": 11},
                        "part": {"type": "string"}, "inside": {"type": "boolean"}, "spec": {"type": "object"},
                    },
                }},
                "probe_sim": {"type": "boolean", "default": True},
            },
            "required": ["ops"], "additionalProperties": False,
        },
    },
    {
        "name": "live_hot_rollback",
        "description": "Restore the previous live board snapshot (up to 32 edits).",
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


def run_godot_action(payload: dict[str, Any], timeout: float = sandbox.MAX_SIM_TIMEOUT_SEC,
                     *, use_live: bool | None = None) -> dict[str, Any]:
    """Auto-reuse a live host for stateless work. Explicit False forces a cold run."""
    encoded = json.dumps(payload, ensure_ascii=False, allow_nan=False).encode("utf-8")
    if len(encoded) > sandbox.MAX_JSON_BYTES * 2:
        raise sandbox.SandboxError("引擎请求体超出沙盒上限。")
    action = payload.get("action")
    if not isinstance(action, str) or action not in live_rpc.STATELESS:
        return {"ok": False, "error": f"Unknown engine action: {action}"}
    client = live_rpc.get_live_client()
    if use_live is None:
        use_live = payload["use_live"] if "use_live" in payload else client.running
    if use_live:
        start = time.perf_counter()
        try:
            return client.call(payload, timeout=timeout)
        except (sandbox.SandboxError, OSError):
            sandbox.audit_event(action, "live_fallback", (time.perf_counter() - start) * 1000)
    if not GODOT_CONSOLE.exists():
        raise sandbox.SandboxError(f"未找到 Godot 控制台可执行文件：{GODOT_CONSOLE}")

    tmp_path: Path | None = None
    try:
        with tempfile.NamedTemporaryFile(suffix=".json", prefix="mcp_req_", delete=False) as tf:
            tmp_path = Path(tf.name)
            tf.write(encoded)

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
        proc = sandbox.run_sandboxed_process(cmd, timeout=timeout, env=sandbox.sanitized_godot_env())
        sandbox.audit_event(action, "ok" if proc["returncode"] == 0 else "error", proc["duration_ms"],
                            {"os_sandbox": proc["os_sandbox"], "returncode": proc["returncode"]})
        stdout = proc["stdout"]
        begin = stdout.find("MCP_RESULT_BEGIN")
        end = stdout.rfind("MCP_RESULT_END")
        if begin < 0 or end < 0 or end <= begin:
            raise sandbox.SandboxError(f"引擎沙盒未返回合法结果（exit={proc['returncode']}）。")
        raw_json = stdout[begin + len("MCP_RESULT_BEGIN") : end].strip()
        return json.loads(raw_json)
    finally:
        if tmp_path is not None:
            try:
                tmp_path.unlink(missing_ok=True)
            except OSError:
                pass


ADAPTER_REGISTRY: dict[str, adapter.EngineAdapter] = adapter.build_registry(run_godot_action)


def _select_adapter(arguments: dict[str, Any]) -> adapter.EngineAdapter:
    aid = str(arguments.get("adapter", "overload-circuit")).strip() or "overload-circuit"
    if aid not in ADAPTER_REGISTRY:
        raise sandbox.SandboxError(f"未知引擎适配器：{aid!r}，可选：{sorted(ADAPTER_REGISTRY.keys())}")
    return ADAPTER_REGISTRY[aid]


def call_tool(name: str, arguments: dict[str, Any]) -> dict[str, Any]:
    t0 = time.perf_counter()
    try:
        if not isinstance(arguments, dict):
            raise sandbox.SandboxError("工具参数必须为 JSON 对象。")

        if name == "live_engine_status":
            action = arguments.get("action", "status")
            if set(arguments) - {"action"} or action not in ("status", "start", "stop"):
                raise sandbox.SandboxError("action 仅允许 status、start 或 stop。")
            client = live_rpc.get_live_client()
            if action == "start":
                client.ensure_started()
            elif action == "stop":
                client.stop()
            data = client.status()
        elif name == "live_hot_patch":
            if set(arguments) - {"ops", "probe_sim"} or not isinstance(arguments.get("ops"), list):
                raise sandbox.SandboxError("需要热更新操作数组 ops。")
            data = live_rpc.get_live_client().hot_patch(arguments["ops"], arguments.get("probe_sim", True))
        elif name == "live_hot_rollback":
            if arguments:
                raise sandbox.SandboxError("热回滚无需参数。")
            data = live_rpc.get_live_client().hot_rollback()
        elif name == "list_adapters":
            data = {"ok": True, "adapters": [a.describe() for a in ADAPTER_REGISTRY.values()]}
        elif name == "get_engine_schema":
            data = _select_adapter(arguments).get_schema()
        elif name == "parse_module_prompt":
            # Only the legacy prompt bridge imports the vendored WebSocket server.
            import forge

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
            data = _select_adapter(arguments).validate_spec(arguments.get("spec"))
        elif name == "simulate_module":
            data = _select_adapter(arguments).simulate(arguments.get("spec"), arguments)
        elif name == "optimize_loadout":
            data = _select_adapter(arguments).optimize(arguments)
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
        elif name == "diff_modules":
            adp = _select_adapter(arguments)
            opts = dict(arguments)
            opts["include_matrix"] = False
            res_a = adp.simulate(arguments.get("spec_a"), opts)
            res_b = adp.simulate(arguments.get("spec_b"), opts)
            if not res_a.get("ok") or not res_b.get("ok"):
                raise sandbox.SandboxError(f"A/B 对比模拟失败：A={res_a.get('error', 'ok')}, B={res_b.get('error', 'ok')}")
            da = float(res_a.get("damage", 0.0))
            db = float(res_b.get("damage", 0.0))
            delta = round(db - da, 2)
            pct = round((delta / da) * 100.0, 1) if da > 0.01 else 0.0
            winner = "B" if delta > 0.05 else ("A" if delta < -0.05 else "TIE")
            data = {
                "ok": True,
                "adapter": adp.adapter_id,
                "winner": winner,
                "damage_a": da,
                "damage_b": db,
                "damage_delta": delta,
                "damage_pct_change": pct,
                "peak_a": int(res_a.get("peak_entities", res_a.get("kills", 0))),
                "peak_b": int(res_b.get("peak_entities", res_b.get("kills", 0))),
                "sim_ms_a": float(res_a.get("budget", {}).get("sim_ms", 0.0)),
                "sim_ms_b": float(res_b.get("budget", {}).get("sim_ms", 0.0)),
                "verdict": f"{winner} 胜出（伤害变化 {delta:+.2f} / {pct:+.1f}%）" if winner != "TIE" else "两者输出持平",
            }
        elif name == "run_balance_playtest":
            diff = int(arguments.get("difficulty", 1))
            max_waves = int(arguments.get("max_waves", 3))
            seeds = int(arguments.get("seeds", 1))
            if not (1 <= diff <= 5):
                raise sandbox.SandboxError("difficulty 须在 1–5 之间。")
            if not (1 <= max_waves <= 5):
                raise sandbox.SandboxError("max_waves 须在 1–5 之间。")
            if not (1 <= seeds <= 2):
                raise sandbox.SandboxError("seeds 须在 1–2 之间。")
            if "char_index" in arguments:
                ci = int(arguments["char_index"])
                if not (0 <= ci <= 2):
                    raise sandbox.SandboxError("char_index 须在 0–2 之间。")
                chars = [ci]
            else:
                chars = [0, 1, 2]
            cases = []
            for c_idx in chars:
                for s_i in range(seeds):
                    cases.append({"char_index": c_idx, "difficulty": diff, "seed": 202600 + c_idx * 100 + diff * 10 + s_i})
            if len(cases) > 6:
                raise sandbox.SandboxError("单次 MCP 自动试玩最多运行 6 局。")
            data = ai_playtester.run_playtest(cases, max_waves=max_waves, timeout=24.0)
        elif name == "evolve_module":
            data = ai_evolver.evolve_module(
                goal=str(arguments.get("goal", "high_dps")),
                max_watts=int(arguments.get("max_watts", 8)),
                model=int(arguments.get("model", 0)),
                laser=bool(arguments.get("laser", True)),
                patrol=bool(arguments.get("patrol", False)),
                generations=int(arguments.get("generations", 3)),
                seed=int(arguments.get("seed", 2026)),
            )
        elif name == "audit_game_balance":
            mw = int(arguments.get("max_waves", 3))
            if not (1 <= mw <= 5):
                raise sandbox.SandboxError("max_waves 须在 1–5 之间。")
            data = balance_auditor.run_full_audit(max_waves=mw, quick=bool(arguments.get("quick", True)))
        else:
            raise sandbox.SandboxError(f"未知工具：{name}")

        ms = (time.perf_counter() - t0) * 1000.0
        sandbox.audit_event(name, "ok" if data.get("ok", True) else "rejected", ms, {"keys": sorted(arguments.keys())})
        return {
            "content": [{"type": "text", "text": json.dumps(data, ensure_ascii=False, indent=2)}],
            "structuredContent": data,
            "isError": not bool(data.get("ok", True)),
        }
    except (ValueError, TypeError, OSError) as exc:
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
    try:
        if "--self-test" in sys.argv:
            init_res = handle_rpc({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
            schema_res = call_tool("get_engine_schema", {})
            ok = bool(init_res and not schema_res.get("isError"))
            print("MCP self-test:", "PASS" if ok else "FAIL")
            return 0 if ok else 1
        return serve_stdio()
    finally:
        live_rpc.shutdown_live_client()


if __name__ == "__main__":
    sys.exit(main())
