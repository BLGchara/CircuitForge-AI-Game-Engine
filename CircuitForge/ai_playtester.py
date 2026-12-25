"""Automated Headless AI Balance Playtester & Telemetry Report Generator.

Runs real Godot 4.8 headless campaign matches driven by an autonomous AI tactical bot
(kiting, bullet/laser dodging, prop detonation, active skills, and ECHO AI Advisor builds),
returning structured balance telemetry and writing `CircuitForge/BALANCE_REPORT.md`.
"""
from __future__ import annotations

import datetime as dt
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import sandbox

GODOT_CONSOLE = HERE.parent / "Godot_v4.8-stable_win64.exe" / "Godot_v4.8-stable_win64_console.exe"
CHARA_DIR = HERE.parent / "chara"
PLAYTEST_SCRIPT = HERE / "playtest_runner.gd"
REPORT_PATH = HERE / "BALANCE_REPORT.md"


def run_playtest(cases: list[dict[str, Any]], max_waves: int = 5, timeout: float = 45.0) -> dict[str, Any]:
    if not GODOT_CONSOLE.exists():
        raise sandbox.SandboxError(f"未找到 Godot 控制台可执行文件：{GODOT_CONSOLE}")
    payload = {"cases": cases, "max_waves": max(1, min(5, int(max_waves)))}
    tmp_path: Path | None = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w", suffix=".json", prefix="playtest_req_", encoding="utf-8", delete=False
        ) as tf:
            tf.write(json.dumps(payload, ensure_ascii=False))
            tmp_path = Path(tf.name)
        cmd = [
            str(GODOT_CONSOLE),
            "--headless",
            "--path",
            str(CHARA_DIR),
            "--script",
            str(PLAYTEST_SCRIPT),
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
        stdout = proc.stdout[: sandbox.MAX_STDOUT_BYTES * 2]
        begin = stdout.find("PLAYTEST_RESULT_BEGIN")
        end = stdout.find("PLAYTEST_RESULT_END")
        if begin < 0 or end < 0 or end <= begin:
            raise sandbox.SandboxError(f"AI 自动测试引擎未返回合法结果（exit={proc.returncode}）。")
        raw = json.loads(stdout[begin + len("PLAYTEST_RESULT_BEGIN") : end].strip())
        return summarize_results(raw)
    except subprocess.TimeoutExpired as exc:
        raise sandbox.SandboxError(f"AI 自动试玩超时（>{timeout:.0f}s），已自动熔断。") from exc
    finally:
        if tmp_path is not None:
            try:
                tmp_path.unlink(missing_ok=True)
            except OSError:
                pass


def summarize_results(raw: dict[str, Any]) -> dict[str, Any]:
    rows: list[dict[str, Any]] = list(raw.get("results", []))
    total = len(rows)
    wins = sum(1 for r in rows if r.get("won"))
    win_rate = round(100.0 * wins / max(1, total), 1)
    avg_wave = round(sum(float(r.get("wave_reached", 1)) for r in rows) / max(1, total), 2)
    avg_dps = round(sum(float(r.get("avg_dps", 0.0)) for r in rows) / max(1, total), 1)
    avg_time = round(sum(float(r.get("run_time_s", 0.0)) for r in rows) / max(1, total), 1)

    by_char: dict[str, list[dict[str, Any]]] = {}
    for r in rows:
        by_char.setdefault(str(r.get("char_name", "")), []).append(r)

    char_summary: list[dict[str, Any]] = []
    for cname, cr in by_char.items():
        cw = sum(1 for x in cr if x.get("won"))
        char_summary.append(
            {
                "char_name": cname,
                "runs": len(cr),
                "win_rate_pct": round(100.0 * cw / max(1, len(cr)), 1),
                "avg_wave": round(sum(float(x.get("wave_reached", 1)) for x in cr) / max(1, len(cr)), 2),
                "avg_dps": round(sum(float(x.get("avg_dps", 0.0)) for x in cr) / max(1, len(cr)), 1),
                "avg_skills": round(sum(float(x.get("skills_used", 0)) for x in cr) / max(1, len(cr)), 1),
            }
        )

    findings: list[str] = []
    if len(char_summary) >= 2:
        rates = [c["win_rate_pct"] for c in char_summary]
        dps_vals = [c["avg_dps"] for c in char_summary]
        spread = max(rates) - min(rates)
        top_dps = max(char_summary, key=lambda c: c["avg_dps"])
        low_dps = min(char_summary, key=lambda c: c["avg_dps"])
        dps_gap = round(100.0 * (top_dps["avg_dps"] - low_dps["avg_dps"]) / max(1.0, low_dps["avg_dps"]), 1)
        if spread <= 25.0:
            findings.append(f"三角色胜率极差 {spread:.1f}%（均衡达标），均伤梯度：{top_dps['char_name']} ({top_dps['avg_dps']} DPS) vs {low_dps['char_name']} ({low_dps['avg_dps']} DPS，相差 {dps_gap:.1f}%)。")
        else:
            top_c = max(char_summary, key=lambda c: c["win_rate_pct"])
            low_c = min(char_summary, key=lambda c: c["win_rate_pct"])
            findings.append(f"角色胜率出现分化：{top_c['char_name']} ({top_c['win_rate_pct']}%) 明显高于 {low_c['char_name']} ({low_c['win_rate_pct']}%)，建议微调基础护甲或主动技冷却。")
    d1 = [r for r in rows if int(r.get("difficulty", 1)) == 1]
    d5 = [r for r in rows if int(r.get("difficulty", 1)) == 5]
    if d1 and d5:
        d1_wr = 100.0 * sum(1 for x in d1 if x.get("won")) / len(d1)
        d5_wr = 100.0 * sum(1 for x in d5 if x.get("won")) / len(d5)
        d1_hp = sum(float(x.get("hp_pct", 0)) for x in d1) / len(d1)
        d5_hp = sum(float(x.get("hp_pct", 0)) for x in d5) / len(d5)
        d1_t = sum(float(x.get("run_time_s", 0)) for x in d1) / len(d1)
        d5_t = sum(float(x.get("run_time_s", 0)) for x in d5) / len(d5)
        if d5_wr >= 95.0 and d5_hp >= 75.0:
            findings.append(
                f"难度压力曲线（AI 最优配装+微操）：难度 I 均时 {d1_t:.1f}s / 残甲 {d1_hp:.0f}% → 难度 V 均时 {d5_t:.1f}s / 残甲 {d5_hp:.0f}%（胜率 {d5_wr:.0f}%，对极限 AI Bot 仍有进一步提高难度 V 弹速或 Boss 血量的调优空间）。"
            )
        else:
            findings.append(
                f"难度梯度表现健康：难度 I（胜率 {d1_wr:.0f}% / 残甲 {d1_hp:.0f}%）→ 难度 V（胜率 {d5_wr:.0f}% / 残甲 {d5_hp:.0f}%，均时 {d5_t:.1f}s）。"
            )
    if not findings:
        findings.append(f"本次 {total} 场自动试玩综合胜率 {win_rate:.1f}%，平均抵达第 {avg_wave:.2f} 波，均伤 {avg_dps:.1f} DPS。")

    return {
        "ok": True,
        "runs": total,
        "wins": wins,
        "win_rate_pct": win_rate,
        "avg_wave_reached": avg_wave,
        "avg_dps": avg_dps,
        "avg_run_time_s": avg_time,
        "max_waves": int(raw.get("max_waves", 5)),
        "wall_ms": float(raw.get("wall_ms", 0.0)),
        "character_summary": char_summary,
        "balance_findings": findings,
        "results": rows,
    }


def write_markdown_report(summary: dict[str, Any], path: Path = REPORT_PATH) -> None:
    now = dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    lines = [
        "# Overload Circuit · Automated AI Balance Playtest Report",
        "",
        f"> Generated by `python CircuitForge/ai_playtester.py` at `{now}`",
        f"> Real Godot 4.8 headless physics (`arena.gd` + Wave 3 Commander + Destructible Props + Wave 5 Boss + ECHO AI Advisor intermission optimization) · Total wall time: **{summary['wall_ms']:.1f} ms**",
        "",
        "## 1. Executive Summary",
        "",
        "| Metric | Value |",
        "|---|---|",
        f"| Total Automated Runs | `{summary['runs']}` (3 Characters × 5 Difficulties) |",
        f"| Overall Bot Win Rate | **`{summary['win_rate_pct']:.1f}%`** ({summary['wins']} / {summary['runs']}) |",
        f"| Average Wave Reached | `{summary['avg_wave_reached']:.2f} / {summary['max_waves']}` |",
        f"| Average Combat DPS | `{summary['avg_dps']:.1f}` |",
        f"| Average Run Duration (In-Game) | `{summary['avg_run_time_s']:.1f} s` |",
        "",
        "### Automated Balance Insights",
        "",
    ]
    for f in summary.get("balance_findings", []):
        lines.append(f"- {f}")

    lines += [
        "",
        "## 2. Character Balance Comparison",
        "",
        "| Character | Runs | Win Rate | Avg Wave | Avg DPS | Avg Active Skills |",
        "|---|---:|---:|---:|---:|---:|",
    ]
    for c in summary.get("character_summary", []):
        lines.append(
            f"| {c['char_name']} | {c['runs']} | **{c['win_rate_pct']:.1f}%** | {c['avg_wave']:.2f} | {c['avg_dps']:.1f} | {c['avg_skills']:.1f} |"
        )

    lines += [
        "",
        "## 3. Full 15-Match Telemetry Matrix",
        "",
        "| Character | Difficulty | Outcome | Wave | In-Game Time | HP Left | Kills | Avg DPS | Skills | Dashes | Grade | Wall ms |",
        "|---|---|---|---:|---:|---:|---:|---:|---:|---:|---|---:|",
    ]
    for r in summary.get("results", []):
        out_tag = "✅ WIN" if r["won"] else "❌ DEFEAT"
        lines.append(
            f"| {r['char_name']} | {r['diff_name']} | {out_tag} | {r['wave_reached']}/{r['max_waves']} | {r['run_time_s']:.1f}s | {r['hp_left']}/{r['hp_max']} ({r['hp_pct']}%) | {r['kills']} | {r['avg_dps']:.1f} | {r['skills_used']} | {r['dashes_used']} | {r['grade']} | {r['sim_wall_ms']:.0f} |"
        )

    lines += [
        "",
        "## 4. Reproducibility & MCP Integration",
        "",
        "- CLI reproduce: `python CircuitForge/ai_playtester.py`",
        "- Live AI Agent invocation: MCP Tool #10 `run_balance_playtest` in `CircuitForge/mcp_server.py`",
        "- Closed-Loop AI Game Engine Pipeline: **NL Prompt → DSL Compiler → Sandbox Validator → Physics Simulation → Autonomous AI Playtest Bot → Telemetry & Balance Feedback**.",
        "",
    ]
    path.write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    cases = []
    for char_i in range(3):
        for diff in range(1, 6):
            cases.append({"char_index": char_i, "difficulty": diff, "seed": 202600 + char_i * 10 + diff})
    summary = run_playtest(cases, max_waves=5, timeout=60.0)
    write_markdown_report(summary)
    print(f"Playtest report written -> {REPORT_PATH}")
    print(json.dumps({
        "runs": summary["runs"],
        "win_rate_pct": summary["win_rate_pct"],
        "avg_wave_reached": summary["avg_wave_reached"],
        "avg_dps": summary["avg_dps"],
        "wall_ms": summary["wall_ms"],
        "character_summary": summary["character_summary"],
    }, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
