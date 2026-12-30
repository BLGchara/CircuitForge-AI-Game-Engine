extends RefCounted

# Curated headless DSL preset catalog shared by MCP schema discovery and verify.gd.
const Fusion = preload("res://scripts/fusion.gd")
const CATEGORIES := ["弹丸交互", "视觉拖尾", "弹道行为", "复合模块"]

static func builtins() -> Array:
	var rows := []
	rows.append({"category": CATEGORIES[0], "path": "", "spec": {"name": "紫晶裂变", "watts": 8, "steps": [
		{"op": "trail", "tone": "dual"}, {"op": "fusion", "contact": "cross", "scope": "pair", "gain": 1.6, "range_scale": 3.5}, {"op": "blast"}]}})
	rows.append({"category": CATEGORIES[3], "path": "", "spec": {"name": "双星超新星", "watts": 7, "steps": [
		{"op": "star"}, {"op": "trail", "tone": "dual"}, {"op": "fusion", "contact": "touch", "scope": "pair", "gain": 1.8, "range_scale": 3.5},
		{"op": "orbit", "count": 4, "radius": 56, "rpm": 120, "seconds": 1.1, "ratio": 0.35}]}})
	rows.append({"category": CATEGORIES[2], "path": "", "spec": {"name": "极光折跃", "watts": 5, "steps": [
		{"op": "speed", "factor": 1.6}, {"op": "turn", "degrees": -18}, {"op": "seek"}, {"op": "blast"}]}})
	rows.append({"category": CATEGORIES[3], "path": "", "spec": {"name": "星环棱镜", "watts": 7, "steps": [
		{"op": "star"}, {"op": "ammo", "cost": 2}, {"op": "split", "count": 3, "angle": 44, "ratio": 0.45},
		{"op": "orbit", "count": 4, "radius": 62, "rpm": 110, "seconds": 1.2, "ratio": 0.35}]}})
	rows.append({"category": CATEGORIES[2], "path": "", "spec": {"name": "折光追击", "watts": 6, "steps": [
		{"op": "split", "count": 3, "angle": 50, "ratio": 0.45}, {"op": "seek"}]}})
	rows.append({"category": CATEGORIES[1], "path": "", "spec": {"name": "折射光幕", "watts": 6, "steps": [
		{"op": "trail", "tone": "blue"}, {"op": "turn", "degrees": -24}, {"op": "speed", "factor": 1.4}, {"op": "seek"}]}})
	rows.append({"category": CATEGORIES[3], "path": "", "spec": {"name": "聚星爆裂", "watts": 7, "steps": [
		{"op": "star"}, {"op": "speed", "factor": 1.45}, {"op": "seek"}, {"op": "blast"},
		{"op": "orbit", "count": 5, "radius": 68, "rpm": 120, "seconds": 1.1, "ratio": 0.35}]}})
	rows.append({"category": CATEGORIES[2], "path": "", "spec": {"name": "棱镜", "watts": 4, "steps": [
		{"op": "split", "count": 3, "angle": 42, "ratio": 0.45}]}})
	for mode in Fusion.MODES:
		rows.append({"category": CATEGORIES[0], "path": "", "spec": {"name": Fusion.MODES[mode], "watts": 6, "steps": [
			{"op": "trail", "tone": "dual"}, {"op": "fusion", "contact": mode, "scope": "module", "gain": 1.5, "range_scale": 3}]}})
	for tone in Fusion.TONES:
		rows.append({"category": CATEGORIES[1], "path": "", "spec": {"name": "双光幕" if tone == "dual" else Fusion.TONES[tone] + "光幕", "watts": 2, "steps": [{"op": "trail", "tone": tone}]}})
	rows.append({"category": CATEGORIES[2], "path": "", "spec": {"name": "星雨", "watts": 4, "steps": [{"op": "split", "count": 5, "angle": 60, "ratio": 0.3}, {"op": "seek"}]}})
	rows.append({"category": CATEGORIES[3], "path": "", "spec": {"name": "星环", "watts": 4, "steps": [{"op": "star"}, {"op": "ammo", "cost": 2}, {"op": "orbit", "count": 5, "radius": 52, "rpm": 90, "seconds": 1.2, "ratio": 0.3}]}})
	return rows
