"""Pluggable Engine Adapter layer for CircuitForge MCP Server.

Demonstrates how a single standardized MCP + Sandbox control plane can drive multiple heterogeneous
game projects (real Godot 4.8 Overload Circuit + a second deterministic Tower Defense demo adapter)
without hardcoding engine internals into the AI transport layer.
"""
from __future__ import annotations

import time
from abc import ABC, abstractmethod
from typing import Any, Callable

import sandbox


class EngineAdapter(ABC):
    adapter_id: str
    display_name: str
    engine: str
    capabilities: list[str]

    @abstractmethod
    def get_schema(self) -> dict[str, Any]:
        raise NotImplementedError

    @abstractmethod
    def validate_spec(self, spec: Any) -> dict[str, Any]:
        raise NotImplementedError

    @abstractmethod
    def simulate(self, spec: Any, options: dict[str, Any]) -> dict[str, Any]:
        raise NotImplementedError

    @abstractmethod
    def optimize(self, options: dict[str, Any]) -> dict[str, Any]:
        raise NotImplementedError

    def describe(self) -> dict[str, Any]:
        return {
            "adapter_id": self.adapter_id,
            "display_name": self.display_name,
            "engine": self.engine,
            "capabilities": list(self.capabilities),
        }


class OverloadCircuitAdapter(EngineAdapter):
    adapter_id = "overload-circuit"
    display_name = "《过载回路 / Overload Circuit》Godot 4.8 实机引擎"
    engine = "Godot 4.8 (Headless GDScript Sandbox)"
    capabilities = ["schema", "validate", "simulate", "optimize", "presets"]

    def __init__(self, godot_runner: Callable[[dict[str, Any]], dict[str, Any]]) -> None:
        self._run_godot = godot_runner

    def get_schema(self) -> dict[str, Any]:
        data = self._run_godot({"action": "schema"})
        data["adapter"] = self.adapter_id
        return data

    def validate_spec(self, spec: Any) -> dict[str, Any]:
        sandbox.precheck_spec(spec)
        data = self._run_godot({"action": "validate", "spec": spec})
        data["adapter"] = self.adapter_id
        return data

    def simulate(self, spec: Any, options: dict[str, Any]) -> dict[str, Any]:
        sandbox.precheck_spec(spec)
        req = {
            "action": "simulate",
            "spec": spec,
            "model": int(options.get("model", 0)),
            "laser": bool(options.get("laser", False)),
            "patrol": bool(options.get("patrol", False)),
            "core": int(options.get("core", 0)),
            "bonus_watts": int(options.get("bonus_watts", 0)),
            "gun_parts": list(options.get("gun_parts", [])),
            "extra_chips": list(options.get("extra_chips", [])),
            "include_matrix": bool(options.get("include_matrix", True)),
        }
        data = self._run_godot(req)
        data["adapter"] = self.adapter_id
        return data

    def optimize(self, options: dict[str, Any]) -> dict[str, Any]:
        candidate_specs = list(options.get("candidate_specs", []))
        for sp in candidate_specs:
            sandbox.precheck_spec(sp)
        req = {
            "action": "optimize",
            "model": int(options.get("model", 0)),
            "core": int(options.get("core", 0)),
            "bonus_watts": int(options.get("bonus_watts", 0)),
            "owned": options.get("owned", {}),
            "include_campaign_blueprints": bool(options.get("include_campaign_blueprints", True)),
            "candidate_specs": candidate_specs,
        }
        data = self._run_godot(req)
        data["adapter"] = self.adapter_id
        return data


class TowerDefenseDemoAdapter(EngineAdapter):
    """Second decoupled game-project adapter proving MCP toolchain cross-project reusability."""

    adapter_id = "tower-defense-demo"
    display_name = "棱镜防线 · 极简塔防验证适配器（Demo Project #2）"
    engine = "Deterministic Python 60-Tick Sandbox"
    capabilities = ["schema", "validate", "simulate", "optimize"]

    ALLOWED_EFFECTS = {
        "slow": {"factor": (0.3, 0.9), "duration": (0.5, 4.0)},
        "splash": {"radius": (20, 120), "ratio": (0.2, 0.8)},
        "chain": {"jumps": (2, 5), "decay": (0.5, 0.9)},
        "pierce": {"count": (1, 4)},
    }

    def get_schema(self) -> dict[str, Any]:
        return {
            "ok": True,
            "adapter": self.adapter_id,
            "engine": self.engine,
            "game": self.display_name,
            "limits": {"max_cost": 200, "max_effects": 3, "range": [80, 320], "fire_rate": [0.4, 4.0], "damage": [5, 80]},
            "allowed_effects": self.ALLOWED_EFFECTS,
        }

    def _validate_inner(self, spec: Any) -> str:
        if not isinstance(spec, dict):
            return "塔防配置必须为 JSON 对象。"
        required = {"name", "cost", "damage", "fire_rate", "range", "effects"}
        if set(spec.keys()) != required:
            return f"顶层字段必须严格为 {sorted(required)}。"
        name = spec["name"]
        if not isinstance(name, str) or not (1 <= len(name.strip()) <= 12):
            return "name 须为 1–12 字非空字符串。"
        if not isinstance(spec["cost"], int) or not (20 <= spec["cost"] <= 200):
            return "cost 须为 20–200 整数。"
        if not isinstance(spec["damage"], (int, float)) or not (5 <= spec["damage"] <= 80):
            return "damage 范围 5–80。"
        if not isinstance(spec["fire_rate"], (int, float)) or not (0.4 <= spec["fire_rate"] <= 4.0):
            return "fire_rate 范围 0.4–4.0。"
        if not isinstance(spec["range"], (int, float)) or not (80 <= spec["range"] <= 320):
            return "range 范围 80–320。"
        effects = spec["effects"]
        if not isinstance(effects, list) or len(effects) > 3:
            return "effects 最多包含 3 个注册词条。"
        seen_ops = set()
        for eff in effects:
            if not isinstance(eff, dict) or eff.get("op") not in self.ALLOWED_EFFECTS:
                return f"拒绝未注册塔防词条：{eff!r}"
            op = eff["op"]
            if op in seen_ops:
                return f"词条 {op} 不可重复。"
            seen_ops.add(op)
            rules = self.ALLOWED_EFFECTS[op]
            if set(eff.keys()) != set(rules.keys()) | {"op"}:
                return f"词条 {op} 参数字段不匹配。"
            for k, (lo, hi) in rules.items():
                v = eff[k]
                if not isinstance(v, (int, float)) or not (lo <= v <= hi):
                    return f"{op}.{k} 超出范围 [{lo}, {hi}]。"
        return ""

    def validate_spec(self, spec: Any) -> dict[str, Any]:
        err = self._validate_inner(spec)
        return {"ok": True, "adapter": self.adapter_id, "valid": err == "", "error": err}

    def simulate(self, spec: Any, options: dict[str, Any]) -> dict[str, Any]:
        err = self._validate_inner(spec)
        if err:
            return {"ok": False, "adapter": self.adapter_id, "error": err}
        t0 = time.perf_counter()
        wave_count = max(5, min(20, int(options.get("enemies", 12))))
        enemies = [{"pos": -i * 28.0, "hp": 110.0, "speed": 52.0, "slow_t": 0.0, "slow_f": 1.0} for i in range(wave_count)]
        turret_x = 180.0
        rng = float(spec["range"])
        base_dmg = float(spec["damage"])
        cd_period = 1.0 / float(spec["fire_rate"])
        effects = {e["op"]: e for e in spec["effects"]}
        cd = 0.0
        total_dmg = 0.0
        kills = 0
        leaks = 0
        dt = 0.1
        for _tick in range(240):
            cd = max(0.0, cd - dt)
            alive = [e for e in enemies if e["hp"] > 0 and e["pos"] < 420.0]
            if not alive:
                break
            for e in alive:
                if e["slow_t"] > 0:
                    e["slow_t"] -= dt
                    spd = e["speed"] * e["slow_f"]
                else:
                    spd = e["speed"]
                e["pos"] += spd * dt
                if e["pos"] >= 420.0:
                    leaks += 1
            in_range = [e for e in alive if e["pos"] < 420.0 and abs(e["pos"] - turret_x) <= rng]
            if cd <= 0.0 and in_range:
                cd = cd_period
                in_range.sort(key=lambda x: -x["pos"])
                hits = [in_range[0]]
                if "pierce" in effects:
                    hits = in_range[: 1 + int(effects["pierce"]["count"])]
                for target in hits:
                    dealt = min(target["hp"], base_dmg)
                    target["hp"] -= dealt
                    total_dmg += dealt
                    if target["hp"] <= 0:
                        kills += 1
                    if "slow" in effects:
                        target["slow_t"] = float(effects["slow"]["duration"])
                        target["slow_f"] = float(effects["slow"]["factor"])
                if "splash" in effects:
                    rad = float(effects["splash"]["radius"])
                    sdmg = base_dmg * float(effects["splash"]["ratio"])
                    origin_p = hits[0]["pos"]
                    for other in in_range[1:]:
                        if other["hp"] > 0 and abs(other["pos"] - origin_p) <= rad:
                            d2 = min(other["hp"], sdmg)
                            other["hp"] -= d2
                            total_dmg += d2
                            if other["hp"] <= 0:
                                kills += 1
                if "chain" in effects:
                    jumps = int(effects["chain"]["jumps"])
                    decay = float(effects["chain"]["decay"])
                    cdmg = base_dmg * decay
                    for other in in_range[1 : 1 + jumps]:
                        if other["hp"] > 0:
                            d3 = min(other["hp"], cdmg)
                            other["hp"] -= d3
                            total_dmg += d3
                            if other["hp"] <= 0:
                                kills += 1
                            cdmg *= decay
        sim_ms = round((time.perf_counter() - t0) * 1000.0, 2)
        return {
            "ok": True,
            "adapter": self.adapter_id,
            "damage": round(total_dmg, 2),
            "kills": kills,
            "leaks": leaks,
            "efficiency": round(total_dmg / max(1, int(spec["cost"])), 2),
            "budget": {"sim_ms": sim_ms, "budget_ok": sim_ms < 50.0, "warnings": []},
        }

    def optimize(self, options: dict[str, Any]) -> dict[str, Any]:
        budget_gold = max(40, min(200, int(options.get("budget", 140))))
        presets = [
            {"name": "霜链脉冲塔", "cost": min(budget_gold, 120), "damage": 28, "fire_rate": 2.2, "range": 220, "effects": [{"op": "slow", "factor": 0.55, "duration": 2.0}, {"op": "chain", "jumps": 4, "decay": 0.78}]},
            {"name": "重炮溅射塔", "cost": min(budget_gold, 135), "damage": 52, "fire_rate": 1.3, "range": 240, "effects": [{"op": "splash", "radius": 85, "ratio": 0.65}, {"op": "slow", "factor": 0.65, "duration": 1.5}]},
            {"name": "穿透激光塔", "cost": min(budget_gold, 110), "damage": 34, "fire_rate": 2.0, "range": 260, "effects": [{"op": "pierce", "count": 3}]},
        ]
        best = None
        best_res = None
        for sp in presets:
            r = self.simulate(sp, options)
            if best_res is None or r["kills"] > best_res["kills"] or (r["kills"] == best_res["kills"] and r["damage"] > best_res["damage"]):
                best, best_res = sp, r
        return {"ok": True, "adapter": self.adapter_id, "best_spec": best, "simulation": best_res}


def build_registry(godot_runner: Callable[[dict[str, Any]], dict[str, Any]]) -> dict[str, EngineAdapter]:
    items: list[EngineAdapter] = [
        OverloadCircuitAdapter(godot_runner),
        TowerDefenseDemoAdapter(),
    ]
    return {a.adapter_id: a for a in items}
