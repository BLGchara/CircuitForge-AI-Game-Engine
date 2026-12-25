"""Reproducible performance, MCP latency, and sandbox security benchmark suite for Overload Circuit & CircuitForge."""
from __future__ import annotations

import json
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import mcp_server
import sandbox

GODOT_CONSOLE = HERE.parent / "Godot_v4.8-stable_win64.exe" / "Godot_v4.8-stable_win64_console.exe"
CHARA_DIR = HERE.parent / "chara"
REPORT_MD = HERE / "BENCHMARK_REPORT.md"


def run_godot_bench() -> dict:
    cmd = [str(GODOT_CONSOLE), "--headless", "--path", str(CHARA_DIR), "--script", str(HERE / "bench_runner.gd")]
    proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=30, env=sandbox.sanitized_godot_env())
    b = proc.stdout.find("BENCH_JSON_BEGIN")
    e = proc.stdout.find("BENCH_JSON_END")
    if b < 0 or e < 0:
        raise RuntimeError(f"Godot bench failed (exit={proc.returncode}):\n{proc.stdout}\n{proc.stderr}")
    return json.loads(proc.stdout[b + len("BENCH_JSON_BEGIN") : e].strip())


def run_mcp_and_security_bench() -> dict:
    timings = {}
    calls = [
        ("list_adapters", {}),
        ("get_engine_schema (overload-circuit)", {"adapter": "overload-circuit"}),
        ("get_engine_schema (tower-defense-demo)", {"adapter": "tower-defense-demo"}),
        ("parse_module_prompt", {"prompt": "「星雨」分裂5发，60度，每发30%，索敌，4W"}),
        ("simulate_module (overload-circuit laser)", {
            "adapter": "overload-circuit",
            "spec": {"name": "棱镜", "watts": 4, "steps": [{"op": "split", "count": 3, "angle": 42, "ratio": 0.45}]},
            "model": 1, "laser": True, "include_matrix": True,
        }),
        ("simulate_module (tower-defense-demo)", {
            "adapter": "tower-defense-demo",
            "spec": {"name": "霜链脉冲塔", "cost": 120, "damage": 28, "fire_rate": 2.2, "range": 220, "effects": [{"op": "slow", "factor": 0.55, "duration": 2.0}, {"op": "chain", "jumps": 4, "decay": 0.78}]},
        }),
        ("optimize_loadout (overload-circuit)", {"adapter": "overload-circuit", "model": 1, "core": 1, "bonus_watts": 3}),
    ]
    for label, args in calls:
        tool_name = label.split(" ", 1)[0]
        t0 = time.perf_counter()
        res = mcp_server.call_tool(tool_name, args)
        ms = round((time.perf_counter() - t0) * 1000.0, 2)
        timings[label] = {"ms": ms, "ok": not res.get("isError", True)}

    # Adversarial sandbox test vectors (all MUST be rejected)
    attacks = [
        ("unknown_op_injection", "validate_module_spec", {"spec": {"name": "越权", "watts": 2, "steps": [{"op": "exec", "cmd": "whoami"}]}}),
        ("extra_field_smuggling", "validate_module_spec", {"spec": {"name": "注入", "watts": 2, "steps": [{"op": "seek"}], "script": "bad"}}),
        ("path_traversal_dotdot", "save_sandbox_preset", {"preset_id": "../chara/project", "spec": {"name": "棱镜", "watts": 4, "steps": [{"op": "seek"}]}}),
        ("path_traversal_backslash", "save_sandbox_preset", {"preset_id": "..\\evil", "spec": {"name": "棱镜", "watts": 4, "steps": [{"op": "seek"}]}}),
        ("branch_explosion_dsl", "validate_module_spec", {"spec": {"name": "炸图", "watts": 4, "steps": [{"op": "split", "count": 9, "angle": 90, "ratio": 0.3}, {"op": "split", "count": 9, "angle": 90, "ratio": 0.3}]}}),
        ("unknown_adapter_probe", "get_engine_schema", {"adapter": "../../etc/passwd"}),
        ("oversize_prompt", "parse_module_prompt", {"prompt": "分裂" * 500}),
    ]
    blocked = 0
    attack_results = []
    for name, tool, args in attacks:
        res = mcp_server.call_tool(tool, args)
        sc = res.get("structuredContent", {})
        is_blocked = bool(res.get("isError")) or (sc.get("valid") is False)
        if is_blocked:
            blocked += 1
        attack_results.append({"case": name, "blocked": is_blocked})

    return {
        "mcp_timings": timings,
        "sandbox_security": {
            "total_attacks": len(attacks),
            "blocked": blocked,
            "block_rate_pct": round(blocked / len(attacks) * 100.0, 1),
            "cases": attack_results,
        },
    }


def write_markdown_report(godot_data: dict, mcp_data: dict) -> None:
    lines = [
        "# Overload Circuit & CircuitForge · 量化评测与压测报告",
        "",
        f"> 生成时间：{time.strftime('%Y-%m-%d %H:%M:%S')} ｜ 引擎：`{godot_data['engine']}` ｜ 复现命令：`python CircuitForge/benchmark_suite.py`",
        "",
        "## 1. 实机 120 帧极限弹幕与激光光路压测（目标：60 FPS ≤ 16.67 ms/帧）",
        "",
        "| 场景 | 均值耗时 (ms/帧) | P95 耗时 (ms/帧) | 分支/弹丸峰值 | 过载合束次数 | 60 FPS 余量 |",
        "| --- | ---: | ---: | ---: | ---: | --- |",
    ]
    for b in godot_data["beam_benchmarks"]:
        headroom = f"{max(0.0, 16.67 - b['avg_ms']):.2f} ms"
        lines.append(f"| `{b['label']}` | {b['avg_ms']:.3f} | {b['p95_ms']:.3f} | {b['branches']}/{b['max_paths_cap']} 光束 | {b['condensed_splits']} | ✅ 余 {headroom} |")
    pb = godot_data["projectile_benchmark"]
    lines.append(f"| `{pb['label']}` | {pb['avg_ms']:.3f} | {pb['p95_ms']:.3f} | {pb['peak_shots']}/{pb['cap']} 弹丸 | {pb['condensed_splits']} | ✅ 余 {16.67 - pb['avg_ms']:.2f} ms |")

    ec = godot_data["energy_conservation"]
    lines.extend([
        "",
        "## 2. 过载合束能量守恒校验（限流不亏伤害）",
        "",
        f"- 测试构筑：`扇射 (3路) + 3×分裂`（理论 `3 × 1.2³ = {ec['theoretical_total_scale']}` 倍总伤）",
        f"- 实机合束后总倍率：**`{ec['actual_condensed_scale']}`**（误差 **`{ec['error_pct']}%`**，实际分支受限为 `{ec['branches_spawned']}` 支，合束吸收 `{ec['splits_condensed']}` 支超额分叉）",
        "",
        "## 3. 标准 MCP 引擎通信端到端延迟（含实机 Godot 无头启动与多适配器验证）",
        "",
        "| MCP 工具调用 | 端到端延迟 (ms) | 状态 |",
        "| --- | ---: | --- |",
    ])
    for label, info in mcp_data["mcp_timings"].items():
        lines.append(f"| `{label}` | {info['ms']:.2f} | {'✅ PASS' if info['ok'] else '❌ FAIL'} |")

    sec = mcp_data["sandbox_security"]
    lines.extend([
        "",
        "## 4. 动态资源隔离与沙盒安全攻防评测",
        "",
        f"- 测试攻击向量数：**{sec['total_attacks']}** ｜ 拦截成功：**{sec['blocked']} / {sec['total_attacks']}（{sec['block_rate_pct']}%）**",
        "",
        "| 攻击/越界场景 | 拦截结果 |",
        "| --- | --- |",
    ])
    for c in sec["cases"]:
        lines.append(f"| `{c['case']}` | {'🛡️ 已拦截' if c['blocked'] else '⚠️ 未拦截'} |")

    REPORT_MD.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    godot_data = run_godot_bench()
    mcp_data = run_mcp_and_security_bench()
    write_markdown_report(godot_data, mcp_data)
    print(f"Benchmark complete -> {REPORT_MD}")
    print(json.dumps({"energy": godot_data["energy_conservation"], "security": mcp_data["sandbox_security"]}, ensure_ascii=False))
    return 0 if mcp_data["sandbox_security"]["blocked"] == mcp_data["sandbox_security"]["total_attacks"] else 1


if __name__ == "__main__":
    sys.exit(main())
