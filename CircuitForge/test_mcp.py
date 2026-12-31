"""Unit & end-to-end integration tests for CircuitForge MCP Server + Sandbox isolation."""
import json
import os
import socket
import statistics
import subprocess
import sys
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import live_rpc
import mcp_server
import sandbox


class McpServerTest(unittest.TestCase):
    def test_protocol_handshake_and_discovery(self):
        init = mcp_server.handle_rpc({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2024-11-05"}})
        self.assertEqual(init["result"]["serverInfo"]["name"], "circuit-forge-mcp")
        self.assertIsNone(mcp_server.handle_rpc({"jsonrpc": "2.0", "method": "notifications/initialized"}))

        tools = mcp_server.handle_rpc({"jsonrpc": "2.0", "id": 2, "method": "tools/list"})["result"]["tools"]
        names = {t["name"] for t in tools}
        self.assertEqual(len(tools), 15)
        self.assertTrue({"live_engine_status", "live_hot_patch", "live_hot_rollback"} <= names)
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
        self.assertEqual(len(lines[2]["result"]["tools"]), 15)

    def test_os_sandbox_job_and_concurrency_guard(self):
        guard = sandbox.SandboxSlotGuard(max_slots=1)
        guard.acquire()
        try:
            with ThreadPoolExecutor(max_workers=2) as pool:
                for future in [pool.submit(guard.acquire, wait) for wait in (0, 0.02)]:
                    with self.assertRaisesRegex(sandbox.SandboxError, "沙盒并发槽位已满"):
                        future.result(timeout=1)
        finally:
            guard.release()
        self.assertEqual(guard.snapshot(), {"max_slots": 1, "active": 0, "peak_active": 1,
                                            "total_acquired": 1, "rejected": 2})
        command = [sys.executable, "-c", "print(len(bytearray(4 << 20)))"]
        result = sandbox.run_sandboxed_process(command, slot_guard=guard)
        self.assertEqual(result["returncode"], 0, result["stderr"])
        self.assertEqual(result["stdout"].strip(), str(4 << 20))
        stats = result["os_sandbox"]
        self.assertEqual(stats["os_enforced"], os.name == "nt")
        self.assertEqual((stats["memory_limit_mb"], stats["max_processes"]), (512, 4))
        if os.name == "nt":
            self.assertGreater(stats["peak_job_memory_mb"], 0)
            self.assertGreaterEqual(stats["user_time_ms"] + stats["kernel_time_ms"], 0)
        with self.assertRaisesRegex(sandbox.SandboxError, "标准输出"):
            sandbox.run_sandboxed_process(command, max_stdout_bytes=2, slot_guard=guard)
        with self.assertRaises(OSError):
            sandbox.run_sandboxed_process([str(HERE / "missing_engine.exe")], slot_guard=guard)
        tree = ("import subprocess,sys,time; "
                "subprocess.Popen([sys.executable,'-c','import time; time.sleep(20)']); time.sleep(20)")
        start = time.monotonic()
        with self.assertRaisesRegex(sandbox.SandboxError, "超时"):
            sandbox.run_sandboxed_process([sys.executable, "-c", tree], timeout=1, slot_guard=guard)
        self.assertLess(time.monotonic() - start, 8)
        self.assertEqual(guard.snapshot()["active"], 0)
        with sandbox.WindowsJobSandbox(128, 2) as job:
            self.assertEqual(job.os_enforced, os.name == "nt")
            if os.name == "nt":
                proc = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(20)"])
                try:
                    self.assertTrue(job.attach_pid(proc.pid))
                    self.assertEqual(job.query_accounting()["active_processes"], 1)
                    job.close()
                    # KILL_ON_JOB_CLOSE can report exit code 0 on Windows.
                    self.assertIsNotNone(proc.wait(timeout=3))
                finally:
                    if proc.poll() is None:
                        proc.kill()
                        proc.wait()

    def test_live_rpc_auth_latency_and_hot_rollback(self):
        client = live_rpc.get_live_client()
        status = "live_engine_status"
        self.assertFalse(mcp_server.call_tool(status, {})["structuredContent"]["running"])
        spec = {"name": "试制", "watts": 3, "steps": [{"op": "heavy"}]}
        request = {"action": "validate", "spec": spec}
        start = time.perf_counter()
        self.assertTrue(mcp_server.run_godot_action(request, use_live=False)["valid"])
        cold_ms = (time.perf_counter() - start) * 1000
        try:
            ready = mcp_server.call_tool(status, {"action": "start"})["structuredContent"]
            self.assertTrue(ready["ok"], ready)
            self.assertEqual(ready["os_sandbox"]["os_enforced"], os.name == "nt")
            proc = client._proc
            address = ("127.0.0.1", ready["port"])
            for frame in (b'{"op":"auth","token":"wrong"}\n', b'{"action":"shutdown"}\n',
                          b"x" * 65537, b"x" * 65537 + b"\n"):
                with socket.create_connection(address, timeout=3) as sock, sock.makefile("rb") as reader:
                    sock.sendall(frame)
                    self.assertEqual(json.loads(reader.readline()),
                                     {"ok": False, "error": "Unauthorized or frame too large"})
                    self.assertEqual(reader.read(1), b"")
            # Pipelined auth + split multibyte JSON + another complete request.
            with socket.create_connection(address, timeout=3) as sock, sock.makefile("rb") as reader:
                auth = json.dumps({"op": "auth", "token": client._token}).encode() + b"\n"
                raw = json.dumps(request, ensure_ascii=False).encode()
                cut = raw.index("试".encode()) + 1
                sock.sendall(auth + raw[:cut])
                self.assertTrue(json.loads(reader.readline())["authenticated"])
                sock.sendall(raw[cut:] + b'\n{"op":"ping"}\n')
                self.assertTrue(json.loads(reader.readline())["valid"])
                self.assertEqual(json.loads(reader.readline())["pid"], ready["pid"])
            for op in (client.ping, client.get_live_state):
                self.assertLess(statistics.median(op()["rpc_ms"] for _ in range(7)), cold_ms / 4)
            with ThreadPoolExecutor(max_workers=4) as pool:
                replies = list(pool.map(lambda _: client.ping(), range(16)))
                self.assertEqual({r["pid"] for r in replies}, {ready["pid"]})
                self.assertEqual(len({r["handled_requests"] for r in replies}), 16)
            self.assertFalse(client.call({"action": "simulate", "extra_chips": "bad"})["ok"])
            self.assertIn("rpc_ms", mcp_server.run_godot_action(request))
            with patch.object(client, "call", side_effect=live_rpc.LiveRPCError("disconnect")):
                fallback = mcp_server.run_godot_action(request, use_live=True)
                self.assertTrue(fallback["valid"])
                self.assertNotIn("rpc_ms", fallback)

            ops = [{"op": "set_weapon", "model": 1, "core": 1, "laser": True, "bonus_watts": 4},
                   {"op": "equip_flight", "slot": 1, "part": "分裂"},
                   {"op": "equip_gun", "slot": 0, "part": "扇射"},
                   {"op": "upgrade", "inside": False, "slot": 1},
                   {"op": "move_or_swap", "inside": False, "from_slot": 1, "to_slot": 2}]
            edited = mcp_server.call_tool("live_hot_patch", {"ops": ops})["structuredContent"]
            self.assertTrue(edited["ok"], edited)
            self.assertEqual(edited["live_rev"], 1)
            self.assertEqual(edited["state"]["gun"][0], "扇射")
            self.assertTrue(edited["state"]["boosted"][0]["2"])
            self.assertGreater(edited["probe_damage"], 0)
            self.assertGreater(edited["probe_peak"], 0)
            self.assertNotEqual(edited["before_dps"], edited["after_dps"])
            for bad in ({"op": "equip_flight", "slot": 7, "part": "链雷"}, {"op": "unknown"},
                        {"op": "install_custom", "slot": 1, "spec": {**spec, "steps": [{"op": "exec"}]}},
                        {"op": "upgrade", "inside": False, "slot": 12},
                        {"op": "move_or_swap", "inside": False, "from_slot": -1, "to_slot": -1}):
                batch = [{"op": "set_weapon", "core": 2, "bonus_watts": 0}, bad, {"op": "clear_layer", "inside": False}]
                rejected = mcp_server.call_tool("live_hot_patch", {"ops": batch})
                self.assertTrue(rejected["isError"])
                self.assertTrue(rejected["structuredContent"]["rolled_back"])
                self.assertEqual(rejected["structuredContent"]["state"], edited["state"])
            client._sock.shutdown(socket.SHUT_RDWR)
            self.assertEqual(client.ping()["live_rev"], 1)
            restored = mcp_server.call_tool("live_hot_rollback", {})["structuredContent"]
            self.assertTrue(restored["ok"], restored)
            self.assertLess(restored["rpc_ms"], cold_ms / 4)
            self.assertEqual(restored["state"], {**ready["state"], "live_rev": 2})
            self.assertFalse(client.hot_rollback()["ok"])
            custom = client.hot_patch([{"op": "clear_layer", "inside": False},
                                       {"op": "install_custom", "slot": 1, "spec": spec}], probe_sim=False)
            self.assertEqual(custom["state"]["design"], spec)
            self.assertNotIn("probe_damage", custom)
            for i in range(33):
                current = client.hot_patch([{"op": "set_weapon", "model": i % 2}], probe_sim=False)
            self.assertEqual(current["history_depth"], 32)
            self.assertEqual(client.ping()["pid"], ready["pid"])
            with patch.object(client, "_exchange", side_effect=ConnectionError) as exchange:
                with self.assertRaises(live_rpc.LiveRPCError):
                    client.hot_rollback()
                self.assertEqual(exchange.call_count, 1)
            self.assertFalse(mcp_server.call_tool(status, {"action": "stop"})["structuredContent"]["running"])
            self.assertIsNotNone(proc.poll())
        finally:
            live_rpc.shutdown_live_client()
        self.assertEqual(sandbox.DEFAULT_SLOT_GUARD.snapshot()["active"], 0)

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

    def test_custom_primitive_guard(self):
        circle = dict(kind="circle", tone="main", x=-12, y=12, r=10, mirror_y=True)
        poly = dict(kind="poly", tone="dark", pts=[[-12, 12], [0, 0], [8, 1]])
        vis = dict(op="visual", shape="custom", accent="none", palette="ice", trail_fx="mist",
                   spin=0, scale=1.55, label="雪爪")
        spec = dict(name="雪爪", watts=64, steps=[dict(vis, primitives=[
            circle, poly, dict(kind="rect", tone="rim", x=0, y=0, w=1.2, h=20, rot=3.15),
            dict(kind="capsule", tone="core", x=10, y=0, len=19, r=7, rot=-3.15),
        ])])
        sandbox.precheck_spec(spec)
        self.assertTrue(mcp_server.run_godot_action({"action": "validate", "spec": spec})["valid"])
        self.assertEqual(sandbox.MAX_JSON_BYTES, 32768)
        for parts in ([], [circle] * 9, [dict(circle, x=12.1)], [dict(circle, tone="#FF0011")],
                      [dict(poly, pts=[[0, 0]] * 9)], [dict(poly, pts=[[0, 1], [0, 2], ["5", 1]])],
                      [dict(poly, pts=[[0, 0]] * 2)], [dict(circle, mirror_y=1)], [dict(circle, extra=True)],
                      [dict(circle, kind="path")], [dict(circle, x=True)], [dict(circle, r=float("nan"))],
                      [dict(circle, x=float("inf"))], [dict(circle, r=0.79)],
                      [dict(kind="capsule", tone="core", x=0, y=0, len=10, r=7.1)],
                      [dict(kind="rect", tone="rim", x=0, y=0, w=1, h=5)]):
            with self.subTest(parts=parts), self.assertRaises(sandbox.SandboxError):
                sandbox.precheck_spec(dict(spec, steps=[dict(vis, primitives=parts)]))
        for bad in [vis, dict(vis, primitives=[circle], label="123456789"), dict(vis, primitives=[circle], label="a\n")]:
            with self.assertRaises(sandbox.SandboxError):
                sandbox.precheck_spec(dict(spec, steps=[bad]))

    def test_vector_prompt_and_multi_effects(self):
        import prompt_parser
        spec = prompt_parser.local("「重击」超大光环叠加金色拳头，沿途寒冰路径和牵引路径，终点雷池，蛇形和回旋，伤害1.8倍，64W")
        self.assertEqual(spec["watts"], 64)
        self.assertEqual([s["effect"] for s in spec["steps"] if s["op"] == "zone"], ["slow", "pull", "shock"])
        self.assertEqual([s["style"] for s in spec["steps"] if s["op"] == "motion"], ["wave", "boomerang"])
        self.assertEqual([s["shape"] for s in spec["steps"] if s["op"] == "visual"], ["ring", "custom"])
        self.assertIn({"op": "damage", "mult": 1.8}, spec["steps"])
        self.assertTrue(mcp_server.run_godot_action({"action": "validate", "spec": spec})["valid"])
        for recipe in prompt_parser._prototypes().values():
            result = prompt_parser.local(recipe["label"])
            self.assertEqual(result["steps"][0]["primitives"], recipe["primitives"])
        light = prompt_parser.local("迷你小猫爪，省电一点")
        self.assertEqual(light["steps"][0]["scale"], 0.8)
        self.assertIn({"op": "damage", "mult": 0.75}, light["steps"])
        for bad in ["伤害1.5倍，65W", "等待" * 13, "猫爪，爱心，钥匙", "沿途寒冰路径和命中寒冰"]:
            with self.assertRaises(ValueError):
                prompt_parser.local(bad)

    def test_visual_and_gameplay_step_limits_match_engine(self):
        visual = {
            "op": "visual",
            "shape": "sword",
            "accent": "aura_arc",
            "palette": "jade",
            "trail_fx": "ribbon",
            "scale": 1.1,
            "spin": 0.0,
        }
        gameplay_six = [
            {"op": "star"},
            {"op": "ammo", "cost": 2},
            {"op": "speed", "factor": 1.3},
            {"op": "turn", "degrees": 15},
            {"op": "seek"},
            {"op": "blast"},
        ]

        # 1) 6 gameplay + 1 visual (7 total) must pass both Python precheck and Godot validate/simulate
        six_plus_visual = {"name": "青莲七步", "watts": 6, "steps": [*gameplay_six, visual]}
        sandbox.precheck_spec(six_plus_visual)
        val = mcp_server.call_tool("validate_module_spec", {"spec": six_plus_visual})
        self.assertFalse(val["isError"], val["structuredContent"])
        self.assertTrue(val["structuredContent"]["valid"], val["structuredContent"])
        sim = mcp_server.call_tool(
            "simulate_module",
            {"spec": six_plus_visual, "model": 0, "laser": False, "include_matrix": False},
        )
        self.assertFalse(sim["isError"], sim["structuredContent"])
        self.assertGreater(sim["structuredContent"]["damage"], 0)

        # 2) Pure single visual chip (0 gameplay + 1 visual) must also pass both sides
        pure_visual = {"name": "纯外观", "watts": 1, "steps": [visual]}
        sandbox.precheck_spec(pure_visual)
        val_vis = mcp_server.call_tool("validate_module_spec", {"spec": pure_visual})
        self.assertFalse(val_vis["isError"], val_vis["structuredContent"])
        self.assertTrue(val_vis["structuredContent"]["valid"], val_vis["structuredContent"])

        zones = [
            dict(op="zone", element=element, effect=effect, trigger="trail", power=0.4, radius=34, seconds=2)
            for element, effect in (("ice", "slow"), ("void", "pull"), ("volt", "shock"))
        ]
        gameplay = [*gameplay_six, *zones, {"op": "damage", "mult": 1.8}, {"op": "heavy"}, {"op": "wait"}]
        full = dict(name="双层", watts=64, steps=[*gameplay, visual, visual])
        for good in (full, dict(full, steps=[visual, visual]), dict(full, steps=zones)):
            sandbox.precheck_spec(good)
            self.assertTrue(mcp_server.run_godot_action({"action": "validate", "spec": good})["valid"])
        for bad in (dict(full, watts=65), dict(full, watts=4.5), dict(full, steps=[]),
                    dict(full, steps=gameplay + [{"op": "wait"}]), dict(full, steps=[visual] * 3),
                    dict(full, steps=[zones[0], dict(zones[0], trigger="end")]),
                    dict(full, steps=[{"op": "damage", "mult": 3.01}]),
                    dict(full, steps=[{"op": "nova", "count": 7, "ratio": 0.25}, {"op": "trail", "tone": "dual"}])):
            with self.subTest(spec=bad):
                with self.assertRaises(sandbox.SandboxError):
                    sandbox.precheck_spec(bad)
                self.assertFalse(mcp_server.run_godot_action({"action": "validate", "spec": bad})["valid"])

        schema = mcp_server.call_tool("get_engine_schema", {})["structuredContent"]
        self.assertEqual(schema["limits"]["max_dsl_steps"], 12)
        self.assertEqual(schema["limits"]["max_dsl_gameplay_steps"], 12)
        self.assertEqual(schema["limits"]["max_dsl_visual_steps"], 2)
        self.assertEqual(schema["limits"]["max_watts"], 64)
        self.assertEqual(schema["dsl_rules"]["damage"]["mult"], [0.5, 3.0])
        nova_val = mcp_server.call_tool(
            "validate_module_spec",
            {"spec": {"name": "环爆", "watts": 5, "steps": [{"op": "nova", "count": 5, "ratio": 0.3}]}},
        )["structuredContent"]
        self.assertTrue(nova_val["valid"])
        self.assertEqual(nova_val["estimated_branches"], 5)

    def test_ai_evolver_handles_nova_branches(self):
        import random
        import ai_evolver

        self.assertEqual(
            ai_evolver._estimate_branches([{"op": "trail", "tone": "dual"}, {"op": "nova", "count": 5, "ratio": 0.3}]),
            10,
        )
        over_parent = {
            "name": "超环爆",
            "watts": 6,
            "steps": [
                {"op": "trail", "tone": "dual"},
                {"op": "nova", "count": 7, "ratio": 0.3},
                {"op": "split", "count": 3, "angle": 45, "ratio": 0.4},
            ],
        }
        rng = random.Random(2026)
        for gen in range(1, 25):
            child = ai_evolver._mutate_spec(over_parent, rng, max_watts=8, gen=gen)
            self.assertLessEqual(ai_evolver._estimate_branches(child["steps"]), 12)
            sandbox.precheck_spec(child)

    def test_prompt_parser_offline_and_clarification(self):
        import prompt_parser

        # Ambiguous fusion asks for trigger first, then scope
        q1 = prompt_parser.ask_first("红蓝融合")
        self.assertIsNotNone(q1)
        self.assertIn("融合", q1["question"])
        q2 = prompt_parser.ask_first("红蓝融合\n拖尾交叉")
        self.assertIsNotNone(q2)
        self.assertIn("生效", q2["question"])
        self.assertIsNone(prompt_parser.ask_first("红蓝融合\n拖尾交叉\n指定弹对"))

        # Complete offline parsing produces valid DSL spec
        spec = prompt_parser.local("「星环」星形子弹，消耗2发，5颗小星星环绕，半径68，转速90，4W")
        self.assertEqual(spec["name"], "星环")
        self.assertEqual(spec["watts"], 4)
        sandbox.precheck_spec(spec)

        # Unsupported arbitrary effect rejected
        with self.assertRaises(ValueError):
            prompt_parser.local("召唤闪电穿墙黑洞")

    def test_v098_custom_motion_sandbox_parity(self):
        # Valid custom trajectory micro-DSL passes Python sandbox precheck
        good = {
            "name": "绕飞芯",
            "watts": 6,
            "steps": [
                {
                    "op": "motion",
                    "style": "custom",
                    "label": "8字绕飞",
                    "amp": 30,
                    "freq": 2.2,
                    "waypoints": [[0.4, 1.0], [0.0, 0.0], [-0.4, -1.0], [0.0, 0.0]],
                }
            ],
        }
        sandbox.precheck_spec(good)

        # Missing waypoints on custom motion rejected
        with self.assertRaises(sandbox.SandboxError):
            sandbox.precheck_spec(
                {"name": "缺航点", "watts": 6, "steps": [{"op": "motion", "style": "custom", "amp": 30, "freq": 2.0}]}
            )

        # Out-of-bounds waypoint coordinate rejected
        with self.assertRaises(sandbox.SandboxError):
            sandbox.precheck_spec(
                {
                    "name": "越界",
                    "watts": 6,
                    "steps": [{"op": "motion", "style": "custom", "amp": 30, "freq": 2.0, "waypoints": [[2.5, 0.0], [0.0, 0.0]]}],
                }
            )

        # Waypoints attached to non-custom style rejected
        with self.assertRaises(sandbox.SandboxError):
            sandbox.precheck_spec(
                {
                    "name": "非法附带",
                    "watts": 6,
                    "steps": [{"op": "motion", "style": "wave", "amp": 24, "freq": 2.0, "waypoints": [[0.4, 0.4], [0.0, 0.0]]}],
                }
            )

        # Unknown motion style rejected
        with self.assertRaises(sandbox.SandboxError):
            sandbox.precheck_spec(
                {"name": "未知轨", "watts": 6, "steps": [{"op": "motion", "style": "teleport", "amp": 24, "freq": 2.0}]}
            )


if __name__ == "__main__":
    unittest.main()
