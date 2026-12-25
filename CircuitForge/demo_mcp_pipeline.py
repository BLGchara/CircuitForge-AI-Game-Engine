"""1-Click Live MCP End-to-End Demo Script for TapTap AI Game Engine Interviews.

Spawns `CircuitForge/mcp_server.py` over real JSON-RPC 2.0 stdio and runs 7 live stages:
  1. Protocol Handshake + Pluggable Multi-Project Adapter Discovery (`list_adapters`)
  2. Natural-Language Prompt -> Declarative DSL Compilation (`parse_module_prompt`)
  3. Live Sandbox Defense Demo (blocks code injection & path traversal)
  4. Real Godot 4.8 Headless A/B Sandbox Simulation (`diff_modules`)
  5. Constrained Loadout Optimization under Max-3 & Power Limits (`optimize_loadout`)
  6. Closed-Loop Evolutionary DSL Synthesizer (`evolve_module`, MCP Tool #11)
  7. Autonomous Headless AI Playtest Bot & Balance Telemetry (`run_balance_playtest`)

Usage:
  python F:/godot/CircuitForge/demo_mcp_pipeline.py
"""
from __future__ import annotations

import json
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
SERVER = HERE / "mcp_server.py"


class StdioMcpClient:
    def __init__(self) -> None:
        self._proc = subprocess.Popen(
            [sys.executable, str(SERVER)],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            bufsize=1,
        )
        self._next_id = 1

    def request(self, method: str, params: dict[str, Any] | None = None) -> tuple[dict[str, Any], float]:
        req_id = self._next_id
        self._next_id += 1
        msg = {"jsonrpc": "2.0", "id": req_id, "method": method, "params": params or {}}
        t0 = time.perf_counter()
        assert self._proc.stdin is not None and self._proc.stdout is not None
        self._proc.stdin.write(json.dumps(msg, ensure_ascii=False) + "\n")
        self._proc.stdin.flush()
        line = self._proc.stdout.readline()
        ms = (time.perf_counter() - t0) * 1000.0
        if not line:
            raise RuntimeError(f"MCP server closed unexpectedly: {self._proc.stderr.read() if self._proc.stderr else ''}")
        return json.loads(line), ms

    def notify(self, method: str) -> None:
        assert self._proc.stdin is not None
        self._proc.stdin.write(json.dumps({"jsonrpc": "2.0", "method": method}) + "\n")
        self._proc.stdin.flush()

    def call_tool(self, name: str, arguments: dict[str, Any]) -> tuple[dict[str, Any], float]:
        resp, ms = self.request("tools/call", {"name": name, "arguments": arguments})
        return resp["result"], ms

    def close(self) -> None:
        try:
            if self._proc.stdin:
                self._proc.stdin.close()
            self._proc.wait(timeout=5)
        except Exception:
            self._proc.kill()


def banner(step: int, title: str) -> None:
    print(f"\n[{step}/7] === {title} ===")


def main() -> int:
    t_start = time.perf_counter()
    print("===================================================================")
    print("  Overload Circuit x CircuitForge · Live AI Game Engine MCP Demo")
    print("===================================================================")
    client = StdioMcpClient()
    try:
        # 1. Handshake + multi-project adapter discovery
        banner(1, "MCP Handshake & Pluggable EngineAdapter Discovery")
        init_resp, ms1 = client.request("initialize", {"protocolVersion": "2024-11-05"})
        client.notify("notifications/initialized")
        tools_resp, _ = client.request("tools/list")
        adp_res, ms_adp = client.call_tool("list_adapters", {})
        info = init_resp["result"]["serverInfo"]
        adapters = adp_res["structuredContent"]["adapters"]
        print(f"  Server : {info['name']} v{info['version']} ({len(tools_resp['result']['tools'])} Tools, {ms1:.1f} ms)")
        for a in adapters:
            print(f"  Adapter: [{a['adapter_id']}] {a['display_name']} ({a['engine']})")

        # 2. NL -> DSL compilation
        banner(2, "Natural Language -> Whitelisted Declarative DSL")
        prompt = "「星雨」分裂5发，60度，每发30%，索敌，4W"
        parsed_res, ms2 = client.call_tool("parse_module_prompt", {"prompt": prompt})
        pdata = parsed_res["structuredContent"]
        spec_b = pdata["spec"]
        print(f"  Prompt : {prompt}")
        print(f"  DSL    : {json.dumps(spec_b, ensure_ascii=False)}")
        print(f"  Valid  : {pdata['validation']['valid']} (est_branches={pdata['validation']['estimated_branches']}, {ms2:.1f} ms)")

        # 3. Live security defense
        banner(3, "Live Sandbox Security Defense (Code Injection + Path Traversal)")
        atk1, _ = client.call_tool("validate_module_spec", {"spec": {"name": "注入", "watts": 2, "steps": [{"op": "exec", "cmd": "whoami"}]}})
        atk2, _ = client.call_tool("save_sandbox_preset", {"preset_id": "../../chara/hacked", "spec": spec_b})
        print(f"  Attack #1 (exec op)       -> blocked={atk1['isError']} | {atk1['structuredContent']['error']}")
        print(f"  Attack #2 (../ traversal) -> blocked={atk2['isError']} | {atk2['structuredContent']['error']}")
        assert atk1["isError"] and atk2["isError"], "Security defense check failed!"

        # 4. Real Godot 4.8 A/B sandbox comparison
        banner(4, "Godot 4.8 Headless 60Hz A/B Module Benchmark (diff_modules)")
        spec_a = {"name": "棱镜", "watts": 4, "steps": [{"op": "split", "count": 3, "angle": 42, "ratio": 0.45}]}
        diff_res, ms4 = client.call_tool("diff_modules", {"adapter": "overload-circuit", "spec_a": spec_a, "spec_b": spec_b, "laser": True})
        ddata = diff_res["structuredContent"]
        print(f"  Baseline A ({spec_a['name']}): damage={ddata['damage_a']} (peak={ddata['peak_a']}, sim={ddata['sim_ms_a']} ms)")
        print(f"  Candidate B ({spec_b['name']}): damage={ddata['damage_b']} (peak={ddata['peak_b']}, sim={ddata['sim_ms_b']} ms)")
        print(f"  Verdict : {ddata['verdict']} (roundtrip {ms4:.1f} ms)")

        # 5. Constrained loadout optimizer
        banner(5, "Constrained Loadout Optimization (Max-3 Module Cap + Power Limit)")
        opt_res, ms5 = client.call_tool("optimize_loadout", {"model": 1, "core": 1, "bonus_watts": 3, "owned": {"分裂": 6, "加速": 6}})
        odata = opt_res["structuredContent"]
        print(f"  Optimal : {odata['model']} ({odata['core']}) · {odata['power']}/{odata['limit']} W · score={odata['score']}")
        print(f"  Circuit : {' -> '.join(odata['circuit_order'])} | Resonances: {odata['resonances']} ({ms5:.1f} ms)")

        # 6. Closed-loop evolutionary DSL synthesizer
        banner(6, "Closed-Loop Evolutionary DSL Synthesizer (evolve_module, Tool #11)")
        evo_res, ms_evo = client.call_tool("evolve_module", {"goal": "high_dps", "model": 0, "laser": True, "generations": 2, "max_watts": 8, "seed": 2026})
        edata = evo_res["structuredContent"]
        bspec = edata["best_spec"]
        bmet = edata["best_metrics"]
        print(f"  Best   : {bspec['name']} ({bspec['watts']}W) | dmg={bmet['damage']} ({bmet['gain_pct']:+.1f}%) | fitness={edata['best_fitness']} | peak={bmet['peak']}")
        print(f"  Curve  : {' -> '.join(str(g['best_damage']) for g in edata['history'])} across {edata['generations']} real Godot gens ({ms_evo:.1f} ms)")

        # 7. Autonomous AI playtest bot
        banner(7, "Autonomous Headless AI Playtest Bot (run_balance_playtest)")
        pt_res, ms6 = client.call_tool("run_balance_playtest", {"char_index": 0, "difficulty": 1, "max_waves": 2, "seeds": 1})
        pt = pt_res["structuredContent"]
        r0 = pt["results"][0]
        print(f"  Bot Run : {r0['char_name']} @ {r0['diff_name']} | won={r0['won']} | wave={r0['wave_reached']}/{r0['max_waves']} | kills={r0['kills']} | DPS={r0['avg_dps']} | skills={r0['skills_used']}")
        print(f"  Insight : {pt['balance_findings'][0]} (wall {ms6:.1f} ms)")

        total_s = time.perf_counter() - t_start
        print(f"\nALL 7 LIVE MCP STAGES PASSED in {total_s:.2f}s!")
        return 0
    finally:
        client.close()


if __name__ == "__main__":
    raise SystemExit(main())
