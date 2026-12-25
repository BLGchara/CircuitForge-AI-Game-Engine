"""Unit & end-to-end integration tests for CircuitForge MCP Server + Sandbox isolation."""
import json
import subprocess
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import mcp_server
import sandbox


class McpServerTest(unittest.TestCase):
    def test_protocol_handshake_and_discovery(self):
        init = mcp_server.handle_rpc({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2024-11-05"}})
        self.assertEqual(init["result"]["serverInfo"]["name"], "circuit-forge-mcp")
        self.assertIsNone(mcp_server.handle_rpc({"jsonrpc": "2.0", "method": "notifications/initialized"}))

        tools = mcp_server.handle_rpc({"jsonrpc": "2.0", "id": 2, "method": "tools/list"})["result"]["tools"]
        names = {t["name"] for t in tools}
        self.assertTrue({"get_engine_schema", "parse_module_prompt", "validate_module_spec", "simulate_module", "optimize_loadout", "save_sandbox_preset", "list_sandbox_presets"}.issubset(names))

        resources = mcp_server.handle_rpc({"jsonrpc": "2.0", "id": 3, "method": "resources/list"})["result"]["resources"]
        uris = {r["uri"] for r in resources}
        self.assertEqual(uris, {"overload://schema", "overload://presets/builtin", "overload://handoff"})

        unknown = mcp_server.handle_rpc({"jsonrpc": "2.0", "id": 4, "method": "nonexistent/method"})
        self.assertEqual(unknown["error"]["code"], -32601)

    def test_engine_schema_and_resources(self):
        res = mcp_server.call_tool("get_engine_schema", {})
        self.assertFalse(res["isError"])
        data = res["structuredContent"]
        self.assertEqual(data["limits"]["max_same_flight_module"], 3)
        self.assertEqual(data["limits"]["max_split_depth"], 2)
        self.assertIn("分裂", data["flight_parts"])
        self.assertIn("链雷", data["flight_parts"])
        self.assertIn("反弹", data["flight_parts"])
        self.assertIn("穿甲", data["flight_parts"])
        self.assertIn("暴击", data["gun_parts"])
        self.assertNotIn("激光", data["gun_parts"])
        self.assertGreaterEqual(len(data["builtin_presets"]), 6)

        handoff = mcp_server.read_resource("overload://handoff")
        self.assertIn("HANDOFF", handoff["contents"][0]["text"])

    def test_parse_validate_and_simulate_e2e(self):
        clarify = mcp_server.call_tool("parse_module_prompt", {"prompt": "红蓝融合"})
        self.assertFalse(clarify["isError"])
        self.assertTrue(clarify["structuredContent"]["needs_clarification"])

        parsed = mcp_server.call_tool("parse_module_prompt", {"prompt": "「星雨」分裂5发，60度，每发30%，索敌，4W"})
        self.assertFalse(parsed["isError"])
        spec = parsed["structuredContent"]["spec"]
        self.assertTrue(parsed["structuredContent"]["validation"]["valid"])

        sim = mcp_server.call_tool("simulate_module", {"spec": spec, "model": 0, "laser": True, "include_matrix": True})
        self.assertFalse(sim["isError"])
        sdata = sim["structuredContent"]
        self.assertGreater(sdata["damage"], 0)
        self.assertEqual(len(sdata["matrix"]), 10)
        self.assertIn("budget", sdata)
        self.assertTrue(sdata["budget"]["budget_ok"])
        self.assertLessEqual(sdata["peak_entities"], 24)

    def test_optimize_loadout(self):
        res = mcp_server.call_tool("optimize_loadout", {"model": 1, "core": 1, "bonus_watts": 3, "owned": {"分裂": 6, "加速": 6}})
        self.assertFalse(res["isError"])
        data = res["structuredContent"]
        self.assertGreater(data["score"], 0)
        self.assertLessEqual(data["power"], data["limit"])
        # Verify max-3 module limit respected in MCP optimizer output
        split_count = sum(1 for item in data["circuit_order"] if item.startswith("分裂"))
        self.assertLessEqual(split_count, 3)

    def test_sandbox_isolation_and_security(self):
        # 1. Code/unknown op injection rejected before engine
        bad_op = mcp_server.call_tool("validate_module_spec", {"spec": {"name": "越权", "watts": 2, "steps": [{"op": "exec", "code": "rm -rf /"}]}})
        self.assertTrue(bad_op["isError"])
        self.assertIn("未注册动作", bad_op["structuredContent"]["error"])

        # 2. Path traversal blocked on preset write
        valid_spec = {"name": "测试棱", "watts": 4, "steps": [{"op": "split", "count": 3, "angle": 42, "ratio": 0.45}]}
        for evil_id in ("../chara/evil", "..\\evil", "a/b", ""):
            r = mcp_server.call_tool("save_sandbox_preset", {"preset_id": evil_id, "spec": valid_spec})
            self.assertTrue(r["isError"], f"Should reject evil preset_id: {evil_id!r}")

        # 3. Safe save + list + cleanup
        saved = mcp_server.call_tool("save_sandbox_preset", {"preset_id": "mcp_unit_test_tmp", "category": "弹道行为", "spec": valid_spec})
        self.assertFalse(saved["isError"])
        dest = Path(saved["structuredContent"]["path"])
        try:
            self.assertTrue(dest.exists())
            dest.resolve().relative_to(sandbox.SANDBOX_PRESETS_DIR.resolve())
            listed = mcp_server.call_tool("list_sandbox_presets", {})
            ids = {p["preset_id"] for p in listed["structuredContent"]["presets"]}
            self.assertIn("mcp_unit_test_tmp", ids)
        finally:
            dest.unlink(missing_ok=True)

    def test_stdio_subprocess_roundtrip(self):
        reqs = "\n".join([
            json.dumps({"jsonrpc": "2.0", "id": 10, "method": "initialize", "params": {"protocolVersion": "2024-11-05"}}),
            json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}),
            json.dumps({"jsonrpc": "2.0", "id": 11, "method": "ping"}),
            json.dumps({"jsonrpc": "2.0", "id": 12, "method": "tools/list"}),
        ]) + "\n"
        proc = subprocess.run(
            [sys.executable, str(HERE / "mcp_server.py")],
            input=reqs,
            capture_output=True,
            text=True,
            encoding="utf-8",
            timeout=10,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)
        lines = [json.loads(line) for line in proc.stdout.strip().splitlines() if line.strip()]
        self.assertEqual([m["id"] for m in lines], [10, 11, 12])
        self.assertEqual(lines[1]["result"], {})
        self.assertGreaterEqual(len(lines[2]["result"]["tools"]), 8)

    def test_universal_adapter_cross_project(self):
        listed = mcp_server.call_tool("list_adapters", {})
        self.assertFalse(listed["isError"])
        ids = {a["adapter_id"] for a in listed["structuredContent"]["adapters"]}
        self.assertEqual(ids, {"overload-circuit", "tower-defense-demo"})

        # Second heterogeneous project (Tower Defense) through exact same MCP tool interface
        td_schema = mcp_server.call_tool("get_engine_schema", {"adapter": "tower-defense-demo"})
        self.assertFalse(td_schema["isError"])
        self.assertIn("chain", td_schema["structuredContent"]["allowed_effects"])

        bad_td = mcp_server.call_tool("validate_module_spec", {"adapter": "tower-defense-demo", "spec": {"name": "非法", "cost": 100, "damage": 20, "fire_rate": 1.0, "range": 150, "effects": [{"op": "eval_script"}]}})
        self.assertFalse(bad_td["structuredContent"]["valid"])

        td_opt = mcp_server.call_tool("optimize_loadout", {"adapter": "tower-defense-demo", "budget": 140})
        self.assertFalse(td_opt["isError"])
        self.assertGreater(td_opt["structuredContent"]["simulation"]["kills"], 0)
        self.assertTrue(td_opt["structuredContent"]["simulation"]["budget"]["budget_ok"])

        unknown_adapter = mcp_server.call_tool("get_engine_schema", {"adapter": "does-not-exist"})
        self.assertTrue(unknown_adapter["isError"])

    def test_diff_modules_ab_benchmark(self):
        spec_a = {"name": "棱镜", "watts": 4, "steps": [{"op": "split", "count": 3, "angle": 42, "ratio": 0.45}]}
        spec_b = {"name": "折光追", "watts": 6, "steps": [{"op": "split", "count": 3, "angle": 48, "ratio": 0.45}, {"op": "seek"}]}
        diff_oc = mcp_server.call_tool("diff_modules", {"adapter": "overload-circuit", "spec_a": spec_a, "spec_b": spec_b, "laser": True})
        self.assertFalse(diff_oc["isError"])
        sc = diff_oc["structuredContent"]
        self.assertIn(sc["winner"], ("A", "B", "TIE"))
        self.assertGreater(sc["damage_b"], 0)

        td_a = {"name": "基础塔", "cost": 80, "damage": 20, "fire_rate": 1.2, "range": 180, "effects": []}
        td_b = {"name": "霜链塔", "cost": 120, "damage": 28, "fire_rate": 2.2, "range": 220, "effects": [{"op": "slow", "factor": 0.55, "duration": 2.0}, {"op": "chain", "jumps": 4, "decay": 0.78}]}
        diff_td = mcp_server.call_tool("diff_modules", {"adapter": "tower-defense-demo", "spec_a": td_a, "spec_b": td_b})
        self.assertFalse(diff_td["isError"])
        self.assertEqual(diff_td["structuredContent"]["winner"], "B")

    def test_ai_balance_playtest_tool(self):
        res = mcp_server.call_tool("run_balance_playtest", {"char_index": 0, "difficulty": 1, "max_waves": 2, "seeds": 1})
        self.assertFalse(res["isError"], res["structuredContent"])
        sc = res["structuredContent"]
        self.assertEqual(sc["runs"], 1)
        self.assertGreater(sc["avg_dps"], 5.0)
        r0 = sc["results"][0]
        self.assertGreaterEqual(r0["kills"], 3)
        self.assertGreaterEqual(r0["wave_reached"], 1)
        self.assertGreater(len(sc["balance_findings"]), 0)

    def test_evolve_module_closed_loop(self):
        res = mcp_server.call_tool("evolve_module", {"goal": "watt_efficient", "max_watts": 6, "model": 0, "laser": True, "generations": 2, "seed": 42})
        self.assertFalse(res["isError"], res["structuredContent"])
        sc = res["structuredContent"]
        self.assertEqual(len(sc["history"]), 2)
        self.assertLessEqual(sc["best_spec"]["watts"], 6)
        self.assertGreater(sc["best_metrics"]["damage"], 0)
        val = mcp_server.call_tool("validate_module_spec", {"spec": sc["best_spec"]})
        self.assertTrue(val["structuredContent"]["valid"])

    def test_audit_game_balance_tool(self):
        res = mcp_server.call_tool("audit_game_balance", {"max_waves": 2, "quick": True})
        self.assertFalse(res["isError"], res["structuredContent"])
        sc = res["structuredContent"]
        self.assertIn(sc["verdict"], ("HEALTHY", "NEEDS_TUNING", "IMBALANCED"))
        self.assertGreaterEqual(len(sc["module_audit_heavy"]["flight_modules"]), 9)
        self.assertEqual(len(sc["character_parity"]), 3)


if __name__ == "__main__":
    unittest.main()
