"""Closed-Loop Evolutionary AI Module Designer for CircuitForge.

Evolves whitelisted CircuitForge DSL specs across multiple generations inside the real
headless Godot 4.8 physics engine (`mcp_runner.gd --action batch_simulate`), optimizing a
Pareto fitness objective: Damage Gain × Watt Efficiency × Performance Budget Safety.
"""
from __future__ import annotations

import copy
import random
import time
from typing import Any

import mcp_server
import sandbox

GOALS: dict[str, dict[str, Any]] = {
    "high_dps": {
        "label": "极限综合输出",
        "weights": {"dmg": 1.0, "eff": 0.35, "budget": 0.25},
        "seeds": [
            {"name": "裂光芯", "watts": 5, "steps": [{"op": "split", "count": 3, "angle": 42, "ratio": 0.45}, {"op": "seek"}]},
            {"name": "炎星爆", "watts": 6, "steps": [{"op": "star"}, {"op": "split", "count": 3, "angle": 48, "ratio": 0.45}, {"op": "blast"}]},
            {"name": "紫晶核", "watts": 7, "steps": [{"op": "trail", "tone": "dual"}, {"op": "fusion", "contact": "cross", "scope": "pair", "gain": 1.7, "range_scale": 3.5}, {"op": "blast"}]},
            {"name": "双星环", "watts": 6, "steps": [{"op": "star"}, {"op": "orbit", "count": 5, "radius": 58, "rpm": 110, "seconds": 1.2, "ratio": 0.36}]},
        ],
    },
    "watt_efficient": {
        "label": "低功耗高性价比",
        "weights": {"dmg": 0.65, "eff": 1.15, "budget": 0.30},
        "seeds": [
            {"name": "轻棱镜", "watts": 4, "steps": [{"op": "split", "count": 3, "angle": 36, "ratio": 0.45}]},
            {"name": "疾风追", "watts": 4, "steps": [{"op": "speed", "factor": 1.5}, {"op": "seek"}, {"op": "blast"}]},
            {"name": "微星环", "watts": 4, "steps": [{"op": "star"}, {"op": "orbit", "count": 4, "radius": 52, "rpm": 110, "seconds": 1.1, "ratio": 0.36}]},
            {"name": "重爆芯", "watts": 4, "steps": [{"op": "heavy"}, {"op": "blast"}, {"op": "seek"}]},
        ],
    },
    "anti_cover": {
        "label": "绕柱破盾专精",
        "weights": {"dmg": 0.85, "eff": 0.45, "budget": 0.25},
        "seeds": [
            {"name": "折光刃", "watts": 5, "steps": [{"op": "speed", "factor": 1.5}, {"op": "turn", "degrees": -20}, {"op": "seek"}, {"op": "blast"}]},
            {"name": "绕柱星", "watts": 6, "steps": [{"op": "turn", "degrees": 22}, {"op": "split", "count": 3, "angle": 46, "ratio": 0.45}, {"op": "seek"}]},
            {"name": "紫光绕", "watts": 7, "steps": [{"op": "trail", "tone": "dual"}, {"op": "fusion", "contact": "touch", "scope": "pair", "gain": 1.8, "range_scale": 3.8}, {"op": "seek"}]},
            {"name": "星环破", "watts": 6, "steps": [{"op": "star"}, {"op": "turn", "degrees": -16}, {"op": "orbit", "count": 5, "radius": 62, "rpm": 120, "seconds": 1.3, "ratio": 0.36}]},
        ],
    },
}


def _estimate_branches(steps: list[dict[str, Any]]) -> int:
    b = 1
    for st in steps:
        op = st.get("op")
        if op == "trail" and st.get("tone") == "dual":
            b *= 2
        elif op in ("split", "orbit", "nova"):
            b *= int(st.get("count", 1))
    return b


def _mutate_spec(parent: dict[str, Any], rng: random.Random, max_watts: int, gen: int) -> dict[str, Any]:
    cand = copy.deepcopy(parent)
    steps: list[dict[str, Any]] = cand["steps"]
    action = rng.choice(["tweak_param", "add_step", "swap_order", "tune_watts"])
    if action == "tweak_param" and steps:
        st = rng.choice(steps)
        op = st["op"]
        if op == "split":
            st["count"] = max(2, min(6, int(st["count"]) + rng.choice([-1, 0, 1])))
            st["angle"] = max(16, min(90, int(st["angle"]) + rng.choice([-12, -6, 6, 12])))
            st["ratio"] = round(max(0.25, min(0.65, float(st["ratio"]) + rng.choice([-0.06, 0.05, 0.08]))), 2)
        elif op == "speed":
            st["factor"] = round(max(0.6, min(2.4, float(st["factor"]) + rng.choice([-0.2, 0.2, 0.3]))), 2)
        elif op == "turn":
            st["degrees"] = max(-60, min(60, int(st["degrees"]) + rng.choice([-12, -6, 6, 12])))
        elif op == "orbit":
            st["count"] = max(3, min(7, int(st["count"]) + rng.choice([-1, 1])))
            st["radius"] = max(36, min(84, int(st["radius"]) + rng.choice([-8, 8])))
            st["ratio"] = round(max(0.24, min(0.55, float(st["ratio"]) + rng.choice([-0.04, 0.06]))), 2)
        elif op == "nova":
            st["count"] = max(2, min(6, int(st["count"]) + rng.choice([-1, 0, 1])))
            st["ratio"] = round(max(0.20, min(0.60, float(st["ratio"]) + rng.choice([-0.05, 0.05]))), 2)
        elif op == "fusion":
            st["gain"] = round(max(1.2, min(2.6, float(st["gain"]) + rng.choice([-0.15, 0.2, 0.3]))), 2)
            st["contact"] = rng.choice(["cross", "touch", "body"])
    elif action == "add_step" and len(steps) < 5:
        existing_ops = {s["op"] for s in steps}
        add_pool = []
        if "seek" not in existing_ops:
            add_pool.append({"op": "seek"})
        if "blast" not in existing_ops:
            add_pool.append({"op": "blast"})
        if "heavy" not in existing_ops:
            add_pool.append({"op": "heavy"})
        if "speed" not in existing_ops:
            add_pool.append({"op": "speed", "factor": rng.choice([1.4, 1.6, 1.8])})
        if "turn" not in existing_ops:
            add_pool.append({"op": "turn", "degrees": rng.choice([-18, 18, -24, 24])})
        if add_pool:
            steps.append(rng.choice(add_pool))
    elif action == "swap_order" and len(steps) >= 2:
        i = rng.randrange(len(steps) - 1)
        if steps[i]["op"] not in ("trail", "fusion") and steps[i + 1]["op"] not in ("trail", "fusion"):
            steps[i], steps[i + 1] = steps[i + 1], steps[i]
    elif action == "tune_watts":
        cand["watts"] = max(3, min(max_watts, int(cand["watts"]) + rng.choice([-1, 0, 1])))

    # Enforce DSL branch <= 12 and watts <= max_watts
    while _estimate_branches(steps) > 12 and len(steps) > 1:
        trimmed = False
        for idx in range(len(steps) - 1, -1, -1):
            if steps[idx]["op"] in ("split", "orbit", "nova"):
                if int(steps[idx]["count"]) > 2:
                    steps[idx]["count"] = int(steps[idx]["count"]) - 1
                else:
                    steps.pop(idx)
                trimmed = True
                break
        if not trimmed:
            break
    cand["watts"] = max(2, min(max_watts, max(int(cand["watts"]), 2 + len(steps))))
    base_nm = str(parent.get("name", "进化芯"))[:3]
    cand["name"] = f"{base_nm}G{gen}"[:5]
    return cand


def _fitness(row: dict[str, Any], weights: dict[str, float]) -> float:
    if not row.get("valid"):
        return -1.0
    dmg = float(row.get("damage", 0.0))
    watts = max(1.0, float(row.get("watts", 6)))
    peak = float(row.get("peak", 1))
    sim_ms = float(row.get("sim_ms", 10.0))
    eff = dmg / watts
    budget_pen = 1.0
    if peak > 18:
        budget_pen -= (peak - 18) * 0.04
    if sim_ms > 80.0:
        budget_pen -= 0.15
    return round((dmg * weights["dmg"] + eff * 6.0 * weights["eff"]) * max(0.4, budget_pen), 2)


def evolve_module(
    goal: str = "high_dps",
    max_watts: int = 8,
    model: int = 0,
    laser: bool = True,
    patrol: bool = False,
    generations: int = 3,
    seed: int = 2026,
) -> dict[str, Any]:
    t0 = time.perf_counter()
    if goal not in GOALS:
        raise sandbox.SandboxError(f"未知优化目标：{goal!r}，可选：{sorted(GOALS.keys())}")
    max_watts = max(3, min(14, int(max_watts)))
    generations = max(1, min(4, int(generations)))
    cfg = GOALS[goal]
    weights = cfg["weights"]
    rng = random.Random(int(seed))

    population: list[dict[str, Any]] = []
    for sp in cfg["seeds"]:
        c = copy.deepcopy(sp)
        c["watts"] = min(max_watts, int(c["watts"]))
        population.append(c)

    history: list[dict[str, Any]] = []
    best_overall: dict[str, Any] | None = None
    baseline_dmg = 0.0

    for gen in range(generations):
        # Expand population to 8 candidates via mutation
        batch = list(population)
        while len(batch) < 8:
            parent = rng.choice(population[: max(2, len(population))])
            batch.append(_mutate_spec(parent, rng, max_watts, gen + 1))

        sim = mcp_server.run_godot_action({
            "action": "batch_simulate",
            "specs": batch,
            "model": int(model),
            "laser": bool(laser),
            "patrol": bool(patrol),
            "core": 1,
        })
        if not sim.get("ok"):
            raise sandbox.SandboxError(f"进化沙盒评估失败：{sim.get('error', '')}")
        baseline_dmg = float(sim.get("baseline_damage", 0.0))
        scored = []
        for idx, r in enumerate(sim.get("results", [])):
            fit = _fitness(r, weights)
            scored.append((fit, batch[idx], r))
        scored.sort(key=lambda x: -x[0])

        top_fit, top_spec, top_metrics = scored[0]
        history.append({
            "generation": gen,
            "best_name": top_spec["name"],
            "best_fitness": top_fit,
            "best_damage": top_metrics.get("damage", 0.0),
            "gain_pct": top_metrics.get("gain_pct", 0.0),
            "watts": top_spec["watts"],
            "peak_entities": top_metrics.get("peak", 0),
        })
        if best_overall is None or top_fit > best_overall["fitness"]:
            best_overall = {"fitness": top_fit, "spec": copy.deepcopy(top_spec), "metrics": top_metrics}
        # Keep top 3 elites for next generation
        population = [copy.deepcopy(x[1]) for x in scored[:3] if x[0] > 0]
        if not population:
            population = [copy.deepcopy(cfg["seeds"][0])]

    assert best_overall is not None
    wall_ms = round((time.perf_counter() - t0) * 1000.0, 1)
    first_fit = history[0]["best_fitness"]
    final_fit = best_overall["fitness"]
    evo_lift = round(100.0 * (final_fit - first_fit) / max(1.0, first_fit), 1)
    return {
        "ok": True,
        "goal": goal,
        "goal_label": cfg["label"],
        "model": "折线" if model == 0 else "星弧",
        "laser": bool(laser),
        "patrol": bool(patrol),
        "max_watts": max_watts,
        "generations": generations,
        "baseline_damage": baseline_dmg,
        "best_spec": best_overall["spec"],
        "best_metrics": best_overall["metrics"],
        "best_fitness": final_fit,
        "evolution_lift_pct": evo_lift,
        "history": history,
        "wall_ms": wall_ms,
        "summary": (
            f"历经 {generations} 代实机沙盒进化，产出「{best_overall['spec']['name']}」({best_overall['spec']['watts']}W)："
            f"输出 {best_overall['metrics']['damage']}（较裸枪 {best_overall['metrics']['gain_pct']:+.1f}%），适应度较初代提升 {evo_lift:+.1f}%。"
        ),
    }
