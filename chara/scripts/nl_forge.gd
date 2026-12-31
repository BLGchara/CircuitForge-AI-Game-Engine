extends RefCounted

# 游戏内离线自然语言直造试制芯片解析器（100% 纯 GDScript，零外部依赖，严格经 pattern.gd 白名单校验）
# 自制配方统一离线定瓦；战役中须在黑市以当前波次价格购买。

const Pattern = preload("res://scripts/pattern.gd")
const Roster = preload("res://scripts/roster.gd")
const Fusion = preload("res://scripts/fusion.gd")
const Circuit = preload("res://scripts/circuit.gd")

const LIBRARY_PATH := "user://custom_blueprints.json"
const MAX_SAVED := 20
const MODULE_LIBRARY_PATH := "user://custom_module_snippets.json"
const MAX_MODULE_SNIPPETS := 30
const WILDCARD_NAME := "万能核心"
const WILDCARD_CORE_CAP := 6
const WILDCARD_OVERFLOW_GOLD := 28

static func _step_module_name(step: Dictionary) -> String:
	match String(step.get("op", "")):
		"speed": return "减速" if float(step.get("factor", 1.0)) < 1.0 else "加速"
		"turn": return "偏折"
		"heavy": return "重弹"
		"wait": return "延时"
		"seek": return "索敌"
		"bounce": return "反弹"
		"pierce": return "穿甲"
		"blast": return "爆炸"
		"split": return "分裂"
		"status":
			match String(step.get("kind", "")):
				"chill": return "寒霜"
				"burn": return "灼烧"
				"leech": return "汲取"
		"zone":
			if String(step.get("effect", "")) == "pull":
				return "引力"
	return ""

# 分阶段判定命中，审核只按主弹与子弹中较大的尺寸计一次功耗。
static func _size_watts(steps: Array) -> int:
	var visuals := steps.filter(func(s): return s is Dictionary and s.get("op") == "visual")
	var scale := Circuit.visual_scale(visuals)
	return maxi(1, roundi((scale - 1.0) * 8.0)) if scale > 1.05 else (-1 if scale < 0.9 else 0)

# 计算试制芯片的真实合成配方与组件功耗：
# 1) 引用普通弹道模块的效果，累加对应模块真实功耗，并在购买时消耗对应模块；
# 2) 非普通模块独有效果（星环/元素场/环爆/状态/轨迹/装置/红蓝融合）由紫色「万能核心」替代（每枚替代 1–2 个独有效果，红蓝融合占 2 点权重）。
static func crafting_recipe(spec: Dictionary, wave := 3) -> Dictionary:
	var modules := {}
	var ref_watts := 0
	var unique_watts := 0
	var unique_weight := 0
	var unique_ops := PackedStringArray()
	var steps: Array = spec.get("steps", [])
	var has_fusion := false
	for st in steps:
		if st is Dictionary and String(st.get("op", "")) == "fusion":
			has_fusion = true
			break
	for st in steps:
		if not (st is Dictionary):
			continue
		var op := String(st.get("op", ""))
		var mod_name := _step_module_name(st)
		if mod_name != "":
			modules[mod_name] = int(modules.get(mod_name, 0)) + 1
			ref_watts += int(Circuit.COST.get(mod_name, 2))
			continue
		match op:
			"orbit":
				unique_weight += 1
				unique_watts += 3
				unique_ops.append("星焰燃烧")
			"zone":
				unique_weight += 1
				unique_watts += 3
				unique_ops.append("元素场域")
			"nova":
				unique_weight += 1
				unique_watts += 3
				unique_ops.append("原地环爆")
			"status":
				unique_weight += 1
				unique_watts += 2
				unique_ops.append("附加状态")
			"motion":
				unique_weight += 1
				unique_watts += 2
				unique_ops.append("特殊轨迹")
			"utility":
				unique_weight += 1
				unique_watts += 3
				unique_ops.append("战术装置")
			"fusion":
				unique_weight += 2
				unique_watts += 5
				unique_ops.append("红蓝融合")
			"trail":
				if not has_fusion:
					unique_weight += 1
					unique_watts += 2
					unique_ops.append("光幕")
				else:
					unique_watts += 1
			"star":
				unique_watts += 1
			"damage":
				var mult := float(st.mult)
				unique_watts += roundi((mult - 1.0) * 8.0)
				if mult > 1.0:
					unique_weight += 1
					unique_ops.append("威能倍率")
			"ammo":
				unique_watts -= mini(2, maxi(0, int(st.get("cost", 1)) - 1))
	var wildcards := ceili(float(unique_weight) / 2.0)
	var overflow_converted := 0
	for mod_k in modules.keys():
		var cnt_m := int(modules[mod_k])
		if cnt_m > Circuit.MAX_SAME_MODULE:
			var excess := cnt_m - Circuit.MAX_SAME_MODULE
			modules[mod_k] = Circuit.MAX_SAME_MODULE
			wildcards += excess
			overflow_converted += excess
	var size_watts := _size_watts(steps)
	unique_watts += size_watts
	var component_watts := maxi(0, ref_watts + unique_watts)
	var eff_watts := clampi(maxi(component_watts, int(spec.get("watts", 4))), 4, Pattern.MAX_MODULE_WATTS)
	var scale := 1.0 + maxf(0.0, float(wave - 3)) * 0.06
	var price := roundi((20.0 + float(eff_watts) * 4.5 + float(wildcards) * 8.0) * scale)
	var parts_arr := PackedStringArray()
	for mod_k in Circuit.FLIGHT_PARTS:
		var cnt := int(modules.get(mod_k, 0))
		if cnt > 0:
			parts_arr.append("%s×%d" % [mod_k, cnt])
	if wildcards > 0:
		parts_arr.append("✦%s×%d" % [WILDCARD_NAME, wildcards])
	var parts_text := " + ".join(parts_arr) if not parts_arr.is_empty() else "无前置模块"
	var summary := ("%s + %dG" % [parts_text, price]) if not parts_arr.is_empty() else ("%dG" % price)
	return {
		"modules": modules,
		"wildcards": wildcards,
		"overflow_converted": overflow_converted,
		"unique_weight": unique_weight,
		"unique_ops": unique_ops,
		"ref_watts": ref_watts,
		"unique_watts": unique_watts,
		"size_watts": size_watts,
		"component_watts": component_watts,
		"price": price,
		"parts_text": parts_text,
		"summary": summary
	}

# AI 购买条件合法性与可达性检测：校验模块上限、万能核心 6 枚持有上限与推荐开放波次。
static func audit_purchase_conditions(recipe: Dictionary, watts: int, _wave := 3) -> Dictionary:
	var notes := PackedStringArray()
	var ok := true
	var reason := ""
	var wc := int(recipe.get("wildcards", 0))
	var mod_total := 0
	for v in recipe.get("modules", {}).values():
		mod_total += int(v)
	if int(recipe.get("overflow_converted", 0)) > 0:
		notes.append("超上限同款模块已自动转 %d 枚万能核心" % int(recipe.overflow_converted))
	if wc > WILDCARD_CORE_CAP:
		ok = false
		reason = "所需万能核心 %d 枚（边界：持有上限 ≤ %d 枚），请精简独有效果" % [wc, WILDCARD_CORE_CAP]
		notes.append(reason)
	if watts < 1 or watts > Pattern.MAX_MODULE_WATTS:
		ok = false
		reason = "单模块功耗须为 1 至 64W"
		notes.append(reason)
	if mod_total + wc > 14:
		ok = false
		reason = "单次合成材料 %d 件（边界：最多 14 件），请精简配方步骤" % (mod_total + wc)
		notes.append(reason)
	var min_wave := 6 if (watts >= 20 or wc >= 3) else 3
	if ok:
		notes.append("条件可达 · 仅限制作台合成 · 万能核心可 1:1 抵扣任意缺失模块")
	return {
		"ok": ok, "min_wave": min_wave, "wildcards": wc, "module_count": mod_total,
		"reason": reason, "notes": notes,
		"summary": "AI 购买条件校验：" + ("通过（" + "；".join(notes) + "）" if ok else "未通过（" + reason + "）")
	}

const EXAMPLES := [
	"「炎星」星形，分裂3发，48度，每发45%，爆炸",
	"「折光」加速1.5倍，偏折-20度，索敌，爆炸",
	"「星环雨」星形，消耗2发，5颗小星星环绕，半径58，转速110，持续1.2秒",
	"「紫晶链」红蓝融合，拖尾交叉，指定弹对，伤害1.7倍，射程3.5倍",
	"飞过去后原地变成五颗子弹向外射击，索敌",
	"「霜痕」沿途留下寒冰路径，持续2秒，减速40%"
]

const GLOSSARY := [
	{"op":"star","name":"星形","category":"形态","summary":"将弹丸外形切换为星形。","params":"无参数","example":"星形子弹","insert_snippet":"星形"},
	{"op":"visual","name":"弹幕外观","category":"形态","summary":"第一个造型是主弹外观，第二个是分裂/环爆子弹外观。未指定子弹造型时继承主弹。尺寸分别影响命中范围，按较大尺寸定瓦。","params":"两阶段内置或矢量外形 · 10种配色 · 6种叠饰 · 5种尾迹 · 缩放 0.75–1.55","example":"金色铁拳，分裂3发后变成冰蓝飞剑","insert_snippet":"樱花瓣，樱粉"},
	{"op":"damage","name":"威能倍率","category":"形态","summary":"同时调整实弹伤害与激光每秒伤害。","params":"0.50–3.00 倍","example":"伤害1.8倍","insert_snippet":"伤害1.8倍"},
	{"op":"heavy","name":"重弹","category":"形态","summary":"提高单发伤害，降低弹速和射程。","params":"无参数","example":"重弹，加速1.5倍","insert_snippet":"重弹"},
	{"op":"speed","name":"变速","category":"轨迹","summary":"调节弹速与射程，悬停按慢速处理。","params":"倍率 0.25–3","example":"减速0.4倍","insert_snippet":"加速1.5倍"},
	{"op":"turn","name":"偏折","category":"轨迹","summary":"正角度顺时针，负角度逆时针。","params":"角度 −180–180°","example":"偏折-20度","insert_snippet":"偏折20度"},
	{"op":"seek","name":"索敌","category":"轨迹","summary":"转向附近目标并持续追踪。","params":"无参数","example":"飞过去后索敌","insert_snippet":"索敌"},
	{"op":"bounce","name":"自制弹射","category":"轨迹","summary":"在墙面或掩体上反射。","params":"1–4 次","example":"反弹两次","insert_snippet":"弹射2次"},
	{"op":"split","name":"分裂","category":"分裂与环爆","summary":"飞行途中展开扇形弹幕，360 度可环射。","params":"2–9 发 · 1–360° · 每发 5–100%","example":"分裂3发，48度，每发45%","insert_snippet":"分裂3发，48度，每发45%"},
	{"op":"nova","name":"原地环爆","category":"分裂与环爆","summary":"在弹丸终点向四周均匀放射，激光末端射出光碎针。","params":"2–9 颗 · 每颗 5–100% · 默认 36%","example":"子弹过去后原地变成五颗子弹向外射击","insert_snippet":"环爆5颗"},
	{"op":"orbit","name":"星焰燃烧","category":"命中与穿透","summary":"命中和终结时留下持续灼烧区。","params":"2–9 颗 · 半径 16–100 · 转速 15–180\n持续 0.3–2 秒 · 每颗 5–100%","example":"5颗小星星环绕，半径58，转速110，持续1.2秒","insert_snippet":"5颗小星星环绕"},
	{"op":"zone","name":"元素场域","category":"场域与状态","summary":"沿途、命中点或终点生成区域。元素决定外观，可搭配减速易伤、持续伤害、牵引或感电。","params":"半径20–88 · 0.8–3.5秒 · 10–55%","example":"终点生成引力黑洞，半径64，持续2秒","insert_snippet":"寒冰路径，持续2秒，减速40%"},
	{"op":"status","name":"附加状态","category":"场域与状态","summary":"命中附加寒缓、燃烧、剧毒、易伤、混乱或汲取。首领免疫混乱，汲取每次最多回复2点。","params":"1–4秒 · 强度10–50%","example":"命中附加剧毒，持续3秒","insert_snippet":"混乱敌人"},
	{"op":"motion","name":"特殊轨迹","category":"轨迹","summary":"实弹回旋、蛇行、螺旋或 6 种自绘航点轨迹（含 AI 局部自绘），激光轻微摆动。","params":"振幅12–72 · 频率1–6 · 航点 2–8 组","example":"蛇形弹，振幅24，频率2","insert_snippet":"回旋飞镖"},
	{"op":"utility","name":"战术装置","category":"装置","summary":"命中或终结时召唤浮游炮，或转化附近至多6颗敌弹。全场最多2座炮。","params":"持续1.5–4.5秒 · 威力20–60%","example":"召唤浮游炮，持续3秒，威力35%","insert_snippet":"转化敌弹"},
	{"op":"blast","name":"爆炸","category":"命中与穿透","summary":"命中时溅射附近的敌人。","params":"无参数","example":"命中敌人后爆炸","insert_snippet":"爆炸"},
	{"op":"pierce","name":"自制穿透","category":"命中与穿透","summary":"穿过目标继续飞行，也适用于激光。","params":"1–4 次","example":"穿刺三次","insert_snippet":"穿透2个"},
	{"op":"trail","name":"光幕","category":"红蓝融合","summary":"留下可反弹的光幕，红蓝双发计两支。","params":"红色 / 蓝色 / 紫色 / 红蓝双发","example":"蓝色光幕","insert_snippet":"红蓝双发"},
	{"op":"fusion","name":"红蓝融合","category":"红蓝融合","summary":"两色光幕相遇时融合成紫光，自动添加光幕。","params":"拖尾交叉 / 弹体相撞 / 触尾 · 指定弹对 / 同模块 / 同枪 / 世界\n伤害 1–3 倍 · 射程 1–5 倍","example":"红蓝融合，拖尾交叉，指定弹对，伤害1.7倍，射程3.5倍","insert_snippet":"红蓝融合"},
	{"op":"wait","name":"等待","category":"时序与代价","summary":"空过一个弹道步骤，延后执行后续动作。","params":"每步 0.2 秒","example":"等待，分裂3发","insert_snippet":"等待"},
	{"op":"ammo","name":"耗弹","category":"时序与代价","summary":"调整每次开火的弹药消耗。","params":"1–8 发","example":"每次消耗2发","insert_snippet":"消耗2发"}
]

# 仅评估白名单中的动作。命名和手写功耗不影响定价。
static func _struct_score(spec: Dictionary) -> float:
	var power_score := 2.0
	var damage_mult := 1.0
	var branches := 1
	for step in spec.get("steps", []):
		var delta := 0.0
		match step.op:
			"bounce", "pierce": delta = 1.0 + 0.6 * int(step.count)
			"split", "nova":
				var count := int(step.count)
				delta = 2.0 * count * float(step.ratio) + 0.05 * (branches * count - 1)
				branches *= count
			"fusion":
				delta = 3.5 + (0.8 if step.gain >= 1.7 else 0.0) + (0.6 if step.scope == "world" else 0.0)
			"trail":
				delta = 1.0 if step.tone == "dual" else 0.4
				if step.tone == "dual":
					branches *= 2
			"orbit":
				delta = 2.4 + (0.6 if step.count >= 5 or step.seconds >= 1.2 else 0.0)
				branches *= int(step.count)
			"zone": delta = 1.0 + float(step.radius) / 100.0 + step.seconds * step.power + (0.5 if step.trigger == "trail" else 0.0)
			"status": delta = 1.1 + step.seconds * step.strength + (0.8 if step.kind == "leech" else 0.0)
			"motion": delta = 1.5 if step.style == "boomerang" else 0.5 + step.amp * step.freq / 600.0
			"utility": delta = 1.5 + step.seconds * step.power * (2.0 if step.kind == "turret" else 1.2)
			"seek": delta = 1.6
			"blast": delta = 1.5
			"heavy": delta = 1.0
			"speed": delta = -0.3 if step.factor < 1.0 else 0.9 * (float(step.factor) - 1.0)
			"star": delta = 0.5
			"damage": damage_mult = float(step.mult)
			"turn": delta = 0.4
			"ammo": delta = -minf(1.2, 0.4 * float(step.cost - 1))
		power_score += delta
	return power_score * damage_mult + _size_watts(spec.steps)

# 只缓存与弹道相关的测量值。命名、来源、波次和外接说明不共享。
static var _measurements := {}
const CACHE_SIZE := 48

static func spec_hash(spec: Dictionary) -> String:
	# Godot JSON 读回数字为浮点，规范化后再散列，键序不影响结果。
	return JSON.stringify(JSON.parse_string(JSON.stringify(spec, "", true, true)), "", true, true).sha256_text()

static func prompt_hash(name: String, prompt: String) -> String:
	return JSON.stringify([name.strip_edges(), prompt.strip_edges()]).sha256_text()

static func _trial(script: Script, spec: Dictionary) -> Dictionary:
	var sim = script.new()
	sim.simulation = true
	sim.board.clear_layer(false)
	sim.board.clear_layer(true)
	sim.board.unlimited = true
	if not spec.is_empty() and sim.board.install(1, spec) != "":
		sim.free()
		return {}
	sim.plan = sim.board.compile_plan()
	# 枪口 (225,361)，主靶在第 33 帧接触。两侧靶覆盖扇射与末端溅射。
	sim.targets = [Vector2(358,361), Vector2(337,330), Vector2(337,392)]
	sim.hp = [10000.0, 10000.0, 10000.0]
	sim.fire()
	var peak: int = sim.shots.size()
	var min_slow_mult := 1.0
	for frame in 36:
		sim.advance_shots(1.0 / 60.0)
		peak = maxi(peak, sim.shots.size())
		for state in sim.target_effects.values():
			min_slow_mult = minf(min_slow_mult, state.slow_mult)
	var result := {"single": 10000.0 - sim.hp[0], "total": 30000.0 - sim.hp[0] - sim.hp[1] - sim.hp[2], "peak": peak, "min_slow_mult": min_slow_mult}
	sim.free()
	return result

static func _measure(spec: Dictionary) -> Dictionary:
	var key := spec_hash({"steps": spec.steps})
	if _measurements.has(key):
		var hit: Dictionary = _measurements[key]
		_measurements.erase(key)
		_measurements[key] = hit
		return hit.duplicate()
	# 延迟加载以避开 Lab → ForgeModal → NlForge 预加载环。实例始终留在场景树外。
	var script: Script = load("res://scripts/lab.gd")
	var start := Time.get_ticks_usec()
	var base := _trial(script, {})
	var mod := _trial(script, spec)
	if mod.is_empty() or base.total <= 0:
		return {}
	var data := {"frames": 36, "base_total_dmg": base.total, "mod_total_dmg": mod.total,
		"base_single_dmg": base.single, "mod_single_dmg": mod.single,
		"aoe_ratio": mod.total / maxf(1.0, base.total), "single_ratio": mod.single / maxf(1.0, base.single),
		"peak_shots": mod.peak, "min_slow_mult": mod.min_slow_mult, "sim_ms": (Time.get_ticks_usec() - start) / 1000.0}
	if _measurements.size() >= CACHE_SIZE:
		_measurements.erase(_measurements.keys()[0])
	_measurements[key] = data.duplicate()
	return data

static func evaluate_balance(spec: Dictionary, wave := 3) -> Dictionary:
	var err := Pattern.validate(spec)
	if err != "":
		return {"error": err}
	var data := _measure(spec)
	if data.is_empty():
		return {"error": "裸枪对照实射失败。"}
	var structure := _struct_score(spec)
	var size_watts := _size_watts(spec.steps)
	var sim_score := 2.0 + maxf(0.0, (data.aoe_ratio - 1.0) * 3.8 + (data.single_ratio - 1.0) * 1.6) + size_watts
	var raw_blend: float = structure * 0.4 + sim_score * 0.6
	var floor_score: float = structure * 0.85
	var floored: bool = data.mod_total_dmg <= 0.001 and raw_blend < floor_score
	var weighted := floor_score if floored else raw_blend
	var score := maxf(4.0 + size_watts, weighted)
	var base_recipe := crafting_recipe(spec, wave)
	var comp_watts: int = int(base_recipe.component_watts)
	var unclamped_watts := maxi(4, maxi(comp_watts, roundi(score)))
	var watts := clampi(unclamped_watts, 4, Pattern.MAX_MODULE_WATTS)
	var calibrated := spec.duplicate()
	calibrated.watts = watts
	var recipe := crafting_recipe(calibrated, wave)
	var scale := 1.0 + maxf(0.0, float(wave - 3)) * 0.06
	var price: int = int(recipe.price)
	var distinct := {}
	for step in spec.steps:
		if step.op != "visual":
			distinct[step.op] = true
	var grade := "S" if distinct.size() >= 5 else ("A" if distinct.size() >= 3 else "B")
	var comp_tag := "组件定瓦 %dW（引用 %dW + 独有 %dW）" % [comp_watts, int(recipe.ref_watts), int(recipe.unique_watts)]
	var purchase_audit := audit_purchase_conditions(recipe, watts, wave)
	var bd_note := ("%s · 结构 %.2f × 85%% 保底（36 帧未触靶防压价）＝ %.2f 分 · 波次 ×%.2f" % [comp_tag, structure, score, scale]) if floored else ("%s · 结构 %.2f × 40%% ＋ 实射 %.2f × 60%% ＝ %.2f 分 · 波次 ×%.2f" % [comp_tag, structure, sim_score, score, scale])
	if weighted < score:
		bd_note = "%s · 估值 %.2f · 基础功耗与尺寸保底 %.2f 分 · 波次 ×%.2f" % [comp_tag, weighted, score, scale]
	data.merge({"struct_score": structure, "sim_score": sim_score, "blended_score": score, "score": score,
		"watts": watts, "unclamped_watts": unclamped_watts, "component_watts": comp_watts, "recipe": recipe, "purchase_audit": purchase_audit,
		"price": price, "wave": wave, "innovation": grade, "grade": grade, "single_use": false, "breakdown": bd_note})
	return data

static func _review(spec: Dictionary, wave: int, source: String, note: String) -> Dictionary:
	var report := evaluate_balance(spec, wave)
	if report.has("error"):
		var err := sanitize_player_text(report.error)
		return {"ok": false, "audit_status": "rejected", "error": err, "reason": err}
	var pa: Dictionary = report.get("purchase_audit", {"ok": true, "reason": ""})
	if not bool(pa.get("ok", true)):
		var perr := sanitize_player_text(String(pa.get("reason", "购买条件未通过校验")))
		return {"ok": false, "audit_status": "rejected", "error": perr, "reason": perr, "purchase_audit": pa}
	var copy := spec.duplicate(true)
	copy.watts = report.watts
	var failures := PackedStringArray()
	if report.peak_shots > 48:
		failures.append("同屏峰值 %d 颗（上限 ≤ 48 颗）" % int(report.peak_shots))
	if report.sim_ms > 25.0:
		failures.append("沙盒耗时 %.1f ms（上限 ≤ 25.0 ms）" % float(report.sim_ms))
	if report.unclamped_watts > Pattern.MAX_MODULE_WATTS:
		failures.append("实测功耗 %dW（上限 64W）" % int(report.unclamped_watts))
	var over := not failures.is_empty()
	var reason := "、".join(failures) + "，可拖动下方滑条微调或点 AI 自动调平。" if over else ""
	var result := report.duplicate()
	result.merge({"ok": not over, "spec": copy, "spec_hash": spec_hash(copy), "audit_report": report,
		"audit_status": "overpowered" if over else "approved", "error": reason, "reason": reason,
		"audit_source": "api" if source == "api" else "local", "ai_note": sanitize_player_text(note)})
	if not over and report.aoe_ratio > 2.45 and copy.watts < 9:
		Roster.register_measured_rarity(copy)
	return result

static func audit_spec(spec: Dictionary, wave := 3, source := "local", ai_note := "") -> Dictionary:
	var result := _review(spec, wave, source, ai_note)
	if result.audit_status == "overpowered":
		var tuned := auto_balance_spec(spec, wave, source, ai_note)
		result.merge({"tuned_spec": tuned.spec, "tuned_audit": tuned.audit, "changes_text": tuned.changes_text})
	return result

static func auto_balance_spec(spec: Dictionary, wave := 3, source := "local", ai_note := "") -> Dictionary:
	var copy := spec.duplicate(true)
	var review := _review(copy, wave, source, ai_note)
	var changes := PackedStringArray()
	for i in 8:
		if review.audit_status != "overpowered":
			break
		var before := spec_hash(copy)
		var zone_count := 0
		var gameplay := 0
		for step in copy.steps:
			if step.op != "visual":
				gameplay += 1
			match step.op:
				"split", "nova", "orbit":
					step.ratio = maxf(0.05, float(step.ratio) * 0.72)
					step.count = maxi(2, int(step.count) - 1)
				"fusion":
					step.gain = maxf(1.0, float(step.gain) * 0.85)
				"damage":
					if step.mult > 1.0:
						step.mult = maxf(1.0, snappedf(float(step.mult) * 0.80, 0.01))
				"visual":
					if step.scale > 1.05:
						step.scale = maxf(1.0, snappedf(float(step.scale) - 0.15, 0.01))
				"zone":
					zone_count += 1
					step.radius = maxi(20, roundi(float(step.radius) * 0.85))
					step.power = maxf(0.10, snappedf(float(step.power) * 0.8, 0.01))
		if i >= 2 and zone_count > 1:
			for k in range(copy.steps.size()-1, -1, -1):
				if copy.steps[k].op == "zone":
					copy.steps.remove_at(k)
					break
		if before == spec_hash(copy) and gameplay < Pattern.MAX_GAMEPLAY_STEPS and not copy.steps.any(func(s): return s.op == "ammo"):
			copy.steps.append({"op":"ammo","cost":2})
		if before == spec_hash(copy):
			break
		var old: float = review.aoe_ratio
		review = _review(copy, wave, source, ai_note)
		if review.has("aoe_ratio"):
			changes.append("第%d轮 群伤 %.2f→%.2f 倍" % [i+1, old, review.aoe_ratio])
	var note := " · ".join(changes)
	if not changes.is_empty():
		review.ai_note = (sanitize_player_text(ai_note) + "　自动调平 " + note).strip_edges()
	return {"ok": review.ok, "spec": review.get("spec", copy), "audit": review, "changes_text": note}

static func describe_spec(spec: Dictionary, wave := 3) -> Dictionary:
	var balance := evaluate_balance(spec, wave)
	var single: bool = balance.single_use or Roster.is_single_use_blueprint(spec)
	var chain := PackedStringArray()
	var effects := PackedStringArray()
	var primary := true
	for step in spec.steps:
		var title := Pattern.title(step)
		match step.op:
			"split":
				title = "分裂%d发(%d°·%d%%)" % [step.count, step.angle, roundi(float(step.ratio) * 100)]
				effects.append("扇形分裂覆盖多目标")
			"nova":
				title = "原地环爆%d颗(%d%%)" % [step.count, roundi(step.ratio * 100)]
				effects.append("终点向四周均匀发射%d颗子弹" % step.count)
			"bounce", "pierce":
				title += "%d次" % step.count
				effects.append(("碰壁弹射" if step.op == "bounce" else "穿透目标") + "%d次" % step.count)
			"fusion":
				effects.append("%s红蓝光%s时融合，伤害×%s、射程×%s" % [Fusion.SCOPES[step.scope], Fusion.MODES[step.contact], step.gain, step.range_scale])
			"trail":
				title = Fusion.TONES[step.tone] + "光幕"
				effects.append("留下可反弹光幕")
			"orbit":
				effects.append("命中或终结留下星焰燃烧区，持续灼伤范围内敌人")
			"zone":
				var rules: Dictionary = Pattern.RULES.zone
				title = "%s·%s" % [rules.element[step.element], rules.trigger[step.trigger]]
				var effect: String = rules.effect[step.effect]
				if step.effect == "slow":
					effect = "减速%d%%，易伤18%%并持续受伤" % roundi(step.power * 100)
				else:
					effect += "，威力%d%%" % roundi(step.power * 100)
				effects.append("%s生成半径%s的%s场域，持续%s秒，%s" % [rules.trigger[step.trigger],step.radius,rules.element[step.element],step.seconds,effect])
			"status":
				title = Pattern.RULES.status.kind[step.kind]
				effects.append("命中后%s，强度%d%%，持续%s秒" % [title, roundi(step.strength * 100), step.seconds] if step.kind != "leech" else "命中汲取，每次最多回复2点，间隔至少0.8秒")
			"motion":
				title = str(step.get("label", Pattern.RULES.motion.style[step.style])) if step.style == "custom" else Pattern.RULES.motion.style[step.style]
				effects.append("%s，振幅%s，频率%s，激光轻微摆动" % [title, step.amp, step.freq])
			"utility":
				title = Pattern.RULES.utility.kind[step.kind]
				if step.kind == "turret":
					effects.append("命中或终点部署浮游炮，威力%d%%，持续%s秒，最多两座" % [roundi(step.power * 100), step.seconds])
				else:
					effects.append("转化周围96像素内至多6颗敌弹，反击弹威力%d%%，最多飞行%s秒" % [roundi(step.power * 100), step.seconds])
			"seek": effects.append("持续索敌追踪")
			"blast": effects.append("爆炸溅射周围敌机")
			"heavy": effects.append("重弹增伤降速")
			"speed":
				title = "变速×%s" % step.factor
				effects.append("调节弹速和射程")
			"star": effects.append("弹体变为星形")
			"visual":
				var vr: Dictionary = Pattern.RULES.visual
				var sh_n: String = str(step.get("label", vr.shape.get(step.shape, "定制弹")))
				var pa_n: String = str(vr.palette.get(step.palette, "樱粉"))
				var stage := "主弹外观" if primary else "分裂/环爆子弹外观"
				primary = false
				title = "%s·%s%s" % [stage, pa_n, sh_n]
				var vbits := PackedStringArray(["%s配色%s" % [pa_n, sh_n]])
				if String(step.accent) != "none":
					vbits.append("叠饰「%s」" % str(vr.accent.get(step.accent, "")))
				if String(step.trail_fx) != "none":
					vbits.append("尾迹「%s」" % str(vr.trail_fx.get(step.trail_fx, "")))
				effects.append(stage + "为" + "、".join(vbits) + "，缩放×%s" % step.scale)
			"damage":
				title = "威能×%s" % step.mult
				effects.append("实弹与激光伤害×%s" % step.mult)
			"turn":
				title = "偏折%d°" % step.degrees
				effects.append("偏折改变航向")
			"ammo":
				title = "耗弹%d发" % step.cost
				effects.append("每次射击消耗%d发" % step.cost)
			"wait": effects.append("延后执行后续动作")
		chain.append(title)
	# 已安装快照按其实际扣电显示，避免把官方固定功耗替换成新试制估价。
	return {"name": spec.name, "watts": int(spec.watts), "price": int(balance.price),
		"recipe": balance.recipe, "recipe_text": String(balance.recipe.summary),
		"purchase_audit": balance.get("purchase_audit", {}),
		"rarity": "✨ 紫色试制", "single_use": false,
		"chain_text": " → ".join(chain), "effect_text": "，".join(effects) + "。",
		"usage": "本局常驻 · 仅限制作台合成 · 永久复用",
		"balance_note": balance.breakdown}

static func balance_summary(balance: Dictionary) -> String:
	var rec_s := String(balance.get("recipe_text", balance.get("recipe", {}).get("summary", "🪙%dG" % int(balance.price))))
	return "AI 定瓦：%dW（含引用模块功耗，最低 4W）｜ 合成成本：%s" % [int(balance.watts), rec_s]

# 官方蓝图来自只读的内置资源，不创建玩家存档，也不占用 MAX_SAVED。
static func default_library() -> Array:
	var out: Array = []
	for bp in Roster.starter_blueprints():
		var spec: Dictionary = bp.spec
		var report := evaluate_balance(spec)
		var entry := {"name": bp.name, "prompt": bp.desc, "spec": spec, "audit_status": "approved",
			"audit_source": "default", "locked": true, "is_default": true, "audit_report": report,
			"spec_hash": spec_hash(spec), "prompt_hash": prompt_hash(bp.name, bp.desc)}
		for step in spec.steps:
			step.make_read_only()
		spec.steps.make_read_only()
		spec.make_read_only()
		report.make_read_only()
		entry.make_read_only()
		out.append(entry)
	out.make_read_only()
	return out

static func is_default_name(name_key: String) -> bool:
	return not Roster.starter_blueprint_meta(name_key).is_empty()

static func is_default_spec(spec: Dictionary) -> bool:
	var bp := Roster.starter_blueprint_meta(String(spec.get("name", "")))
	return not bp.is_empty() and spec == bp.spec

static func is_entry_usable(entry: Variant) -> bool:
	if not entry is Dictionary or entry.get("audit_status") != "approved" or Pattern.validate(entry.get("spec")) != "":
		return false
	if entry.has("spec_hash") and entry.spec_hash != spec_hash(entry.spec):
		return false
	if entry.has("name") and entry.name != entry.spec.name:
		return false
	return not entry.has("prompt_hash") or entry.prompt_hash == prompt_hash(entry.spec.name, str(entry.get("prompt", "")))

static func _entry(audit: Dictionary, prompt: String) -> Dictionary:
	return {"name": audit.spec.name, "spec": audit.spec.duplicate(true), "prompt": prompt,
		"audit_status": "approved", "audit_source": audit.audit_source, "audit_report": audit.audit_report,
		"ai_note": audit.ai_note, "spec_hash": audit.spec_hash, "prompt_hash": prompt_hash(audit.spec.name, prompt)}

static func _draft(name: String, prompt: String, terms: PackedStringArray) -> Dictionary:
	return {"name": name, "spec": {}, "prompt": prompt, "unknown_terms": terms,
		"audit_status": "unaudited", "audit_source": "none", "prompt_hash": prompt_hash(name, prompt)}

# 只恢复带完整原文和匹配指纹的旧版配方。失效的动作不能安装或自动执行。
static func _retired_recipe(item: Dictionary, spec: Variant, prompt: String) -> bool:
	if item.get("audit_status") != "approved" or prompt.is_empty() or prompt.length() > 300:
		return false
	if not spec is Dictionary or not spec.get("steps") is Array or not item.get("name") is String:
		return false
	if item.name != spec.get("name") or item.get("prompt_hash") != prompt_hash(item.name, prompt):
		return false
	return item.get("spec_hash") == spec_hash(spec) and spec.steps.any(
		func(s): return s is Dictionary and s.get("op") is String and not Pattern.RULES.has(s.op))

static func load_library(path := LIBRARY_PATH) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Array:
		return out
	for item in parser.data:
		if out.size() >= MAX_SAVED:
			break
		if not item is Dictionary or not item.get("prompt", "") is String:
			continue
		var prompt: String = item.get("prompt", "")
		if item.get("audit_status") == "unaudited":
			var terms: Variant = item.get("unknown_terms", [])
			if not terms is Array or not item.get("name") is String or prompt.is_empty():
				continue
			out.append(_draft(clean_name(item.name), prompt, PackedStringArray(terms)))
		else:
			var spec: Variant = item.get("spec", item)
			if Pattern.validate(spec) != "":
				if _retired_recipe(item, spec, prompt):
					out.append(_draft(clean_name(item.name), prompt, PackedStringArray(["旧版动作需重新审核"])))
				continue
			if (item.has("audit_status") or item.has("spec_hash") or item.has("prompt_hash")) and not is_entry_usable(item):
				continue
			var audit := _review(spec, 3, str(item.get("audit_source", "local")), str(item.get("ai_note", "")))
			if audit.ok:
				out.append(_entry(audit, prompt))
			else:
				# 旧版超标件只保留可读文本，避免在下一次保存时丢失无提示词的旧配方。
				var original: String = prompt if not prompt.is_empty() else describe_spec(spec).effect_text.left(300)
				out.append(_draft(spec.name, original, PackedStringArray([audit.error])))
	return out

static func _write_library(items: Array, path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(items, "  ", true, true))
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	return ok

static func _save(entry: Dictionary, path: String) -> Dictionary:
	var lib := load_library(path)
	var filtered := lib.filter(func(item): return item.name != entry.name)
	filtered.push_front(entry)
	filtered = filtered.slice(0, MAX_SAVED)
	if not _write_library(filtered, path):
		return {"ok": false, "error": "本地芯片库写入失败", "library": lib}
	return {"ok": true, "error": "", "library": filtered}

static func save_blueprint(spec: Dictionary, prompt_text := "", path := LIBRARY_PATH, audit_meta := {}) -> Dictionary:
	# 直接调用存储层也不能把无法翻译的文字贴到本地过审配方上。
	if prompt_text.length() > 300:
		return {"ok": false, "error": "描述最多 300 字。", "library": load_library(path)}
	if audit_meta.get("audit_source", "local") != "api" and not detect_unknown_terms(prompt_text).is_empty():
		return {"ok": false, "error": "含未识别词，请保存为未审核草稿。", "library": load_library(path)}
	var review := _review(spec, int(audit_meta.get("wave", 3)), str(audit_meta.get("audit_source", "local")), str(audit_meta.get("ai_note", "")))
	var wrong_prompt: bool = audit_meta.has("prompt_hash") and audit_meta.prompt_hash != prompt_hash(str(spec.get("name", "")), prompt_text)
	if wrong_prompt or not review.ok or (audit_meta.has("spec_hash") and review.spec_hash != audit_meta.spec_hash) or audit_meta.get("audit_status", "approved") != "approved":
		return {"ok": false, "error": review.error if not review.ok else "审核指纹或状态无效", "library": load_library(path)}
	return _save(_entry(review, prompt_text.strip_edges().left(300)), path)

static func save_draft(custom_name: String, prompt_text: String, unknown_terms, path := LIBRARY_PATH) -> Dictionary:
	var prompt := prompt_text.strip_edges()
	if prompt.is_empty() or prompt.length() > 300:
		return {"ok": false, "error": "请输入 1 至 300 字的草稿。"}
	return _save(_draft(resolve_name(custom_name, prompt, "未审稿"), prompt, PackedStringArray(unknown_terms)), path)

static func delete_blueprint(name_key: String, path := LIBRARY_PATH, room := "") -> Array:
	var lib := load_library(path)
	# 明确从自制页删除时允许处理与默认蓝图同名的玩家作品。
	if room == "default" or (room != "player" and is_default_name(name_key)):
		return lib
	var filtered := lib.filter(func(item): return item.name != name_key)
	if filtered.size() == lib.size():
		return lib
	return filtered if _write_library(filtered, path) else lib

# 全量 20 动作四阶段归属单一真相源（出膛 / 飞行 / 命中 / 终点）
static func step_stage_id(step: Dictionary, is_second_visual := false) -> String:
	var op := String(step.get("op", ""))
	if op == "visual":
		return "end" if is_second_visual else "muzzle"
	if op in ["wait", "speed", "turn", "heavy", "seek", "split", "motion", "bounce", "pierce"]:
		return "flight"
	if op == "zone":
		var trig := String(step.get("trigger", "trail"))
		if trig == "trail":
			return "flight"
		return "end" if trig == "end" else "hit"
	if op in ["blast", "status"]:
		return "hit"
	if op in ["nova", "orbit", "utility"]:
		return "end"
	return "muzzle"

static func clean_snippet_name(raw: String, fallback := "自存模块") -> String:
	var out := ""
	for c in raw.strip_edges():
		var code := c.unicode_at(0)
		if code >= 32 and (code < 127 or code > 159):
			out += c
			if out.length() >= 8:
				break
	out = out.strip_edges()
	return out if not out.is_empty() else fallback

static func validate_snippet_step(step: Variant) -> String:
	if not (step is Dictionary) or not (step.get("op") is String) or not Pattern.RULES.has(step.op):
		return "模块片段动作不在白名单内。"
	var probe_steps: Array = [{"op": "trail", "tone": "dual"}, step] if String(step.op) == "fusion" else [step]
	return Pattern.validate({"name": "片段芯", "watts": 4, "steps": probe_steps})

static func validate_snippet_steps(steps: Variant) -> String:
	if not (steps is Array) or steps.is_empty():
		return "模块模组至少需要 1 个动作。"
	var probe: Array = []
	var has_fusion := false
	var has_trail := false
	for st in steps:
		if not (st is Dictionary) or not (st.get("op") is String) or not Pattern.RULES.has(st.op):
			return "模组包含未在白名单内的动作。"
		if String(st.op) == "fusion":
			has_fusion = true
		elif String(st.op) == "trail":
			has_trail = true
		probe.append(st)
	if has_fusion and not has_trail:
		probe.push_front({"op": "trail", "tone": "dual"})
	return Pattern.validate({"name": "模组芯", "watts": 4, "steps": probe})

static func _snippet_id(category: String, title: String) -> String:
	return "%s:%s" % [category, title]

static func load_module_library(path := MODULE_LIBRARY_PATH) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not (parser.data is Array):
		return out
	var seen := {}
	for item in parser.data:
		if out.size() >= MAX_MODULE_SNIPPETS:
			break
		if not (item is Dictionary):
			continue
		var raw_steps: Array = []
		if item.get("steps") is Array and not (item.steps as Array).is_empty():
			raw_steps = (item.steps as Array).duplicate(true)
		elif item.get("step") is Dictionary:
			raw_steps = [(item.step as Dictionary).duplicate(true)]
		else:
			continue
		if validate_snippet_steps(raw_steps) != "":
			continue
		var first_step: Dictionary = raw_steps[0]
		var first_op := String(first_step.op)
		var is_combo := raw_steps.size() > 1
		var cat := "combo" if is_combo else ("visual" if first_op == "visual" else "gameplay")
		var st_id := str(item.get("stage", step_stage_id(first_step, false)))
		if st_id not in ["muzzle", "flight", "hit", "end"]:
			st_id = step_stage_id(first_step, false)
		var title := clean_snippet_name(str(item.get("name", "")), Pattern.TITLES.get(first_op, "自存模块"))
		var sid := _snippet_id(cat, title)
		if seen.has(sid):
			continue
		seen[sid] = true
		out.append({
			"id": sid,
			"name": title,
			"category": cat,
			"stage": st_id,
			"op": first_op,
			"step": first_step,
			"steps": raw_steps
		})
	return out

static func _write_snippet_entry(entry: Dictionary, path: String) -> Dictionary:
	var lib := load_module_library(path)
	var replaced := false
	for i in lib.size():
		if lib[i].id == entry.id:
			lib[i] = entry
			replaced = true
			break
	if not replaced:
		if lib.size() >= MAX_MODULE_SNIPPETS:
			return {"ok": false, "error": "模块库已满（上限 %d 枚），请先移除旧收藏。" % MAX_MODULE_SNIPPETS, "library": lib}
		lib.push_front(entry)
	if not _write_library(lib, path):
		return {"ok": false, "error": "本地模块库写入失败。", "library": load_module_library(path)}
	return {"ok": true, "error": "", "entry": entry, "replaced": replaced, "library": lib}

static func save_module_snippet(title: String, step: Dictionary, path := MODULE_LIBRARY_PATH) -> Dictionary:
	var err := validate_snippet_step(step)
	if err != "":
		return {"ok": false, "error": err, "library": load_module_library(path)}
	var clean_step := step.duplicate(true)
	var op := String(clean_step.op)
	var cat := "visual" if op == "visual" else "gameplay"
	var clean_title := clean_snippet_name(title, Pattern.TITLES.get(op, "自存模块"))
	if cat == "visual" and clean_step.get("shape") == "custom" and clean_step.get("label", "") == "":
		clean_step["label"] = clean_title
	if op == "motion" and clean_step.get("style") == "custom" and clean_step.get("label", "") == "":
		clean_step["label"] = clean_title
	var entry := {
		"id": _snippet_id(cat, clean_title),
		"name": clean_title,
		"category": cat,
		"stage": step_stage_id(clean_step, false),
		"op": op,
		"step": clean_step,
		"steps": [clean_step]
	}
	return _write_snippet_entry(entry, path)

static func save_stage_combo(title: String, stage_id: String, steps: Array, path := MODULE_LIBRARY_PATH) -> Dictionary:
	if steps.is_empty():
		return {"ok": false, "error": "当前阶段暂无可收藏的模块。", "library": load_module_library(path)}
	if steps.size() == 1:
		return save_module_snippet(title, steps[0], path)
	var err := validate_snippet_steps(steps)
	if err != "":
		return {"ok": false, "error": err, "library": load_module_library(path)}
	var clean_steps: Array = steps.duplicate(true)
	var st_id := stage_id if stage_id in ["muzzle", "flight", "hit", "end"] else step_stage_id(clean_steps[0], false)
	var clean_title := clean_snippet_name(title, "阶段模组")
	var entry := {
		"id": _snippet_id("combo", clean_title),
		"name": clean_title,
		"category": "combo",
		"stage": st_id,
		"op": String(clean_steps[0].op),
		"step": clean_steps[0],
		"steps": clean_steps
	}
	return _write_snippet_entry(entry, path)

static func parse_stage_prompt(stage_id: String, prompt_text: String) -> Dictionary:
	var raw := prompt_text.strip_edges()
	if raw.is_empty():
		return {"ok": false, "needs_external": false, "error": "请先输入你想定制的效果描述。", "steps": []}
	var parsed := parse(raw)
	if not parsed.has("spec") or not (parsed.spec is Dictionary):
		return {"ok": false, "needs_external": true, "error": "本地规则暂未完整识别，可点「外接 AI 定制」生成安全矢量/轨迹方案。", "steps": []}
	var raw_steps: Array = parsed.spec.steps.duplicate(true)
	var out: Array = []
	for st in raw_steps:
		if not (st is Dictionary):
			continue
		var op := String(st.op)
		if stage_id == "visual":
			if op == "visual":
				out.append(st)
				break
			continue
		if stage_id == "motion":
			if op == "motion":
				out.append(st)
				break
			continue
		if op == "zone":
			if stage_id == "flight" and String(st.trigger) != "trail":
				st.trigger = "trail"
				st.radius = mini(int(st.radius), 44)
			elif stage_id == "hit" and String(st.trigger) != "hit":
				st.trigger = "hit"
			elif stage_id == "end" and String(st.trigger) != "end":
				st.trigger = "end"
		var s_stage := step_stage_id(st, stage_id == "end" and op == "visual")
		if s_stage == stage_id or (stage_id == "end" and op == "visual"):
			out.append(st)
	if out.is_empty():
		return {"ok": false, "needs_external": true, "error": "描述内容与当前阶段不匹配，或需点「外接 AI 定制」生成新创意。", "steps": []}
	var verr := validate_snippet_steps(out)
	if verr != "":
		return {"ok": false, "needs_external": false, "error": verr, "steps": []}
	return {"ok": true, "needs_external": false, "steps": out, "note": "已由本地规则解析 %d 个模块" % out.size(), "source": "local"}

static func delete_module_snippet(snippet_id: String, path := MODULE_LIBRARY_PATH) -> Array:
	var lib := load_module_library(path)
	var filtered := lib.filter(func(item): return item.id != snippet_id and item.name != snippet_id)
	if filtered.size() == lib.size():
		return lib
	return filtered if _write_library(filtered, path) else lib

static func _regex_first(pattern_s: String, text: String) -> RegExMatch:
	var rx := RegEx.new()
	rx.compile(pattern_s)
	return rx.search(text)

static func _normalize_cn_digits(text: String) -> String:
	var map := {"一": "1", "二": "2", "两": "2", "三": "3", "四": "4", "五": "5", "六": "6", "七": "7", "八": "8", "九": "9"}
	var rx := RegEx.new()
	rx.compile("[一二两三四五六七八九](?=[发枚颗个次倍度秒])")
	var out := text
	var ms := rx.search_all(text)
	for i in range(ms.size() - 1, -1, -1):
		var m: RegExMatch = ms[i]
		var ch := m.get_string()
		out = out.substr(0, m.get_start()) + String(map.get(ch, ch)) + out.substr(m.get_end())
	return out

const NAME_RX := "[「『“《]([^」』”》]+)[」』”》]"
const WAIT_RX := "飞过去后?|过去后|飞一段|停顿后|延迟|延时|等待"
const NOVA_RX := "原地(?:变成|炸出)|环爆|向外散射|变成(?=\\s*\\d+\\s*颗(?:子弹)?向外射击)|四面八方(?=\\s*\\d+)"
const ACTION_RX := WAIT_RX + "|" + NOVA_RX + "|原地停住|悬停|慢速|弹射|反弹|穿透|穿刺|分裂|偏折|加速|减速|索敌|追踪|重弹|爆炸"
const UNSUPPORTED := "永久|吸引|穿墙|附着|追踪玩家|召唤|传导|冰冻|冻结|秒杀|无敌|隐身|传染|分身"
const ORBIT_RX := "环绕|星环|圆环|公转|小星星|燃烧|灼烧|火焰区"
const ZONE_RX := "(?:(?:沿途|沿路|飞行时|飞行中|路径上?|轨迹上?|在?命中点?|终点|末端)?(?:时|后)?(?:留下|铺设|形成|释放|生成|产生)?(?:寒冰|冰霜|冰道|结冰|火焰(?!区)|炽炎|毒雾|毒气|剧毒(?=场域|路径|轨迹|区域|池)|引力黑洞|黑洞|引力场|虚空引力|牵引(?=路径|轨迹|场域|区域|带)|雷池|雷电(?!弹)|闪电(?=路径|轨迹|场域|区域|池))(?:路径|轨迹|减速带?|带|场域|区域|池|圈)?|(?:沿途|沿路|飞行时|飞行中|路径上?|轨迹上?|在?命中点?|终点|末端)(?:时|后)?(?:留下|铺设|形成|释放|生成|产生)(?:元素)?(?:场域|区域|地带|领域|池|圈)|(?:留下|铺设|形成|释放|生成|产生)(?:元素)?(?:场域|区域|地带|领域))"
const STATUS_RX := "(?:命中后?)?(?:附加|施加|使)?(?:寒缓|点燃|灼伤|中毒|剧毒|破甲(?:易伤)?|(?<!减速)易伤|混乱|微量汲取|汲取|吸血)|(?:命中后?|附加|施加)燃烧"
const CUSTOM_MOTIONS := {
	"figure8": {"label": "8字绕飞", "aliases": ["8字", "八字", "∞"], "amp": 30, "freq": 2.2, "waypoints": [[0.4, 1.0], [0.0, 0.0], [-0.4, -1.0], [0.0, 0.0]]},
	"zigzag": {"label": "Z字折刺", "aliases": ["Z字", "z字", "折线", "闪电轨", "折刺"], "amp": 34, "freq": 2.8, "waypoints": [[0.2, 1.1], [-0.2, -1.1], [0.2, 1.1], [-0.1, -0.6]]},
	"flank_arc": {"label": "弧线绕后", "aliases": ["绕后", "大弧线", "侧翼弧", "弧线轨"], "amp": 42, "freq": 1.6, "waypoints": [[0.3, 1.25], [0.7, 0.8], [0.2, -0.2]]},
	"heart_loop": {"label": "心形回环", "aliases": ["心形轨", "爱心轨", "心形回环"], "amp": 32, "freq": 2.0, "waypoints": [[0.5, 1.1], [-0.3, 0.6], [-0.3, -0.6], [0.5, -1.1]]},
	"stall_burst": {"label": "急停突刺", "aliases": ["急停", "蓄力突刺", "滞空突刺", "突刺轨"], "amp": 38, "freq": 2.0, "waypoints": [[-0.85, 0.15], [-0.95, -0.15], [1.2, 0.0]]},
	"petal_orbit": {"label": "花瓣回旋", "aliases": ["花瓣轨", "花瓣回旋", "四叶轨"], "amp": 30, "freq": 2.4, "waypoints": [[0.8, 0.8], [-0.6, 1.0], [-0.8, -0.8], [0.6, -1.0]]}
}
const MOTION_RX := "回旋飞镖|回旋折返|回旋弹?|蛇形波浪|蛇形弹?|波浪弹?|螺旋展开|螺旋弹?|8字绕飞(?:轨迹)?|8字轨迹?|八字绕飞(?:轨迹)?|八字轨迹?|Z字折刺(?:轨迹)?|Z字轨迹?|z字折刺(?:轨迹)?|z字轨迹?|折线轨迹?|弧线绕后(?:轨迹)?|大弧线|绕后轨迹?|心形回环(?:轨迹)?|心形轨迹?|爱心轨迹?|急停突刺(?:轨迹)?|滞空突刺(?:轨迹)?|花瓣回旋(?:轨迹)?|花瓣轨迹?"
const UTILITY_RX := "(?:召唤|生成|部署)?(?:迷你)?浮游炮|(?:转化|转换|反制)(?:敌方弹幕|敌弹)"
const TIME_RX := "(?:持续(?:时间)?(?:为)?)?\\s*(\\d+(?:\\.\\d+)?)\\s*秒"
const POWER_RX := "(?:减速|降低移速|移动速度降低|移速降低|强度|威力|功率)(?:敌机|敌人|目标)?\\s*(?:为|至)?\\s*(\\d+(?:\\.\\d+)?)\\s*[%％]"
const DAMAGE_RX := "(?:伤害|威力|威能)(?:倍率)?(?:为|改为|改成)?\\s*(\\d+(?:\\.\\d+)?)\\s*[倍xX×]"
const DAMAGE_WORDS := [["超高伤|毁天灭地|极致伤害",2.2],["伤害猛一点|高伤|很痛|强力",1.6],["轻伤|省电一点",0.75]]
const SIZE_WORDS := [["超大|巨无霸",1.55],["大一点|巨大|巨型|大号|大(?=子弹|弹丸)",1.40],["小巧|迷你",0.80]]
const FILLER := "子弹造型|造型|后变成|后化作|叠加|叠在|叠一层|叠层|底层|上层|顶层|下层|外层|内层|子弹|弹丸|激光|射出|射击|发射|过去|飞|以后|之后|然后|并且|同时|自动|原地|变成|化作|成为|生成|产生|形成|留下|释放|外观|外形|样式|样子|风格|质感|色调|颜色|色彩|像|一样|一般|似的|向外|四周|四面八方|周围|敌人|敌机|目标|命中|到达|终点|造成|伤害|效果|每发|每颗|单颗|一次|每次|让|把|会|的|了|和|与|及"

static func _strip(pattern: String, text: String) -> String:
	var rx := RegEx.new()
	rx.compile(pattern)
	return rx.sub(text, " ", true)

static func clean_name(text: String) -> String:
	var name := ""
	for c in text:
		var code := c.unicode_at(0)
		if code >= 32 and (code < 127 or code >= 160):
			name += c
	return name.strip_edges().left(5)

static func resolve_name(custom: String, prompt: String, fallback := "") -> String:
	var name := clean_name(custom)
	if name.is_empty():
		var quoted := _regex_first(NAME_RX, prompt)
		if quoted != null:
			name = clean_name(quoted.get_string(1))
	return fallback if name.is_empty() else name

# 逐个取出事件及各自的参数，剩余文本仍交给基础动作解析和未知意图检查。
static func _event_step(token: String, group: String) -> Dictionary:
	match group:
		"zone":
			var element := ""
			if _regex_first("寒冰|冰霜|冰道|结冰", token): element = "ice"
			elif _regex_first("火焰|炽炎", token): element = "fire"
			elif "毒" in token: element = "poison"
			elif _regex_first("引力|黑洞|牵引", token): element = "void"
			elif _regex_first("雷|闪电", token): element = "volt"
			var trigger := "hit"
			if _regex_first("终点|末端", token): trigger = "end"
			elif "命中" not in token and _regex_first("路径|轨迹|沿途|沿路|飞行|冰道|减速|带|留下", token): trigger = "trail"
			var effect: String = {"ice":"slow","fire":"dot","poison":"dot","void":"pull","volt":"shock"}.get(element, "")
			return {"op":group,"element":element,"effect":effect,"trigger":trigger,
				"power":0.40,"radius":34 if trigger == "trail" else 60,"seconds":2.0,
				"_generic": element == "", "_sec_set": false, "_pow_set": false}
		"status":
			var kind := "chill"
			if "毒" in token: kind = "poison"
			elif _regex_first("点燃|灼伤|燃烧", token): kind = "burn"
			elif "易伤" in token or "破甲" in token: kind = "vuln"
			elif "混乱" in token: kind = "confuse"
			elif _regex_first("汲取|吸血", token): kind = "leech"
			return {"op":group,"kind":kind,"strength":0.30,"seconds":2.0, "_sec_set": false}
		"motion":
			for mk in CUSTOM_MOTIONS:
				var proto: Dictionary = CUSTOM_MOTIONS[mk]
				for al in proto.aliases:
					if str(al) in token:
						return {"op": "motion", "style": "custom", "label": proto.label, "amp": proto.amp, "freq": proto.freq, "waypoints": proto.waypoints.duplicate(true)}
			var style := "boomerang" if "回旋" in token else ("spiral" if "螺旋" in token else "wave")
			return {"op":group,"style":style,"amp":24,"freq":2.0}
	return {"op":group,"kind":"turret" if "炮" in token else "convert_shots","seconds":3.0,"power":0.35}

static func _extract_events(words: String) -> Dictionary:
	var wide := "范围大一点" in words
	var lasting := "持久一点" in words
	words = words.replace("范围大一点", "").replace("持久一点", "")
	var rx := RegEx.new()
	rx.compile("(?<zone>"+ZONE_RX+")|(?<status>"+STATUS_RX+")|(?<motion>"+MOTION_RX+")|(?<utility>"+UTILITY_RX+")")
	var markers := rx.search_all(words)
	var steps := []
	var notes := PackedStringArray()
	var shared_sec := -1.0
	var shared_slow := -1.0
	var rest := words.left(markers[0].get_start()) if not markers.is_empty() else words
	for i in markers.size():
		var marker: RegExMatch = markers[i]
		var token := marker.get_string()
		var group := ""
		for key in Pattern.EVENTS:
			if marker.get_string(key) != "":
				group = key
				break
		var step := _event_step(token, group)
		if group == "zone" and not steps.is_empty() and steps[-1].op == "zone" and step.trigger == "hit" and "命中" not in token:
			var joiner := words.substr(markers[i-1].get_end(), marker.get_start() - markers[i-1].get_end()).strip_edges()
			if joiner in ["和", "与", "及", "、"]:
				step.trigger = steps[-1].trigger
				if step.trigger == "trail":
					step.radius = 34
		var stop := markers[i+1].get_start() if i+1 < markers.size() else words.length()
		var args := words.substr(marker.get_end(), stop - marker.get_end())
		var next := _regex_first(ORBIT_RX + "|分裂|环爆|偏折|加速|索敌|穿透|重弹|融合", args)
		var suffix := ""
		if next:
			suffix = args.substr(next.get_start())
			args = args.left(next.get_start())
		if token.ends_with("减速") and _regex_first("^\\s*\\d+(?:\\.\\d+)?\\s*[%％]", args):
			args = "减速" + args
		# 若在非寒缓状态后写了「减速XX%」，归属至前置减速场域/寒缓而非误伤易伤强度
		if group == "status" and step.kind != "chill":
			var slow_m := _regex_first("(?:减速|降低移速|移动速度降低|移速降低)(?:敌机|敌人|目标)?\\s*(?:为|至)?\\s*(\\d+(?:\\.\\d+)?)\\s*[%％]", args)
			if slow_m:
				shared_slow = float(slow_m.get_string(1)) / 100.0
				args = args.erase(slow_m.get_start(), slow_m.get_end() - slow_m.get_start())
		var params := {"seconds":TIME_RX, "radius":"半径\\s*(\\d+)", "amp":"(?:振幅|幅度)\\s*(\\d+)", "freq":"频率\\s*(\\d+(?:\\.\\d+)?)", "power":POWER_RX, "strength":POWER_RX}
		for key in params:
			if not step.has(key):
				continue
			var value := _regex_first(params[key], args)
			if not value and key == "seconds" and i == 0 and not _regex_first(ORBIT_RX, rest):
				value = _regex_first(TIME_RX, rest)
				if value:
					rest = rest.erase(value.get_start(), value.get_end() - value.get_start())
			elif value:
				args = args.erase(value.get_start(), value.get_end() - value.get_start())
			if value:
				var limits: Array = Pattern.RULES[group][key]
				var raw_v := float(value.get_string(1)) / (100.0 if key in ["power","strength"] else 1.0)
				var clamped_v := clampf(raw_v, float(limits[0]), float(limits[1]))
				if absf(raw_v - clamped_v) > 0.005:
					notes.append("「%s · %s」已由 %s 自动调平至 %s（边界 %s 至 %s）" % [Pattern.TITLES[group], Pattern.PARAM_NAMES[key], str(snappedf(raw_v, 0.01)), str(snappedf(clamped_v, 0.01)), limits[0], limits[1]])
				step[key] = clamped_v
				if key == "seconds":
					step["_sec_set"] = true
					shared_sec = raw_v
				elif key == "power":
					step["_pow_set"] = true
		if group == "zone":
			for effect in Pattern.RULES.zone.effect.values():
				if effect in args:
					step.effect = Pattern.RULES.zone.effect.find_key(effect)
					args = args.replace(effect, "")
			args = _strip("减速(?=敌人|敌机|目标)|(?:敌人|敌机|目标)减速(?!\\s*\\d)", args)
		rest += " " + args + suffix
		steps.append(step)
	# 解析“总-分”泛型场域（如「子弹路径生成场域，寒缓，剧毒，易伤，持续4秒，减速40%，混乱敌人」）
	var status_indices: Array[int] = []
	for si in steps.size():
		if steps[si].op == "status":
			status_indices.append(si)
	for z in steps:
		if z.op != "zone":
			continue
		if bool(z.get("_generic", false)):
			var has_chill := status_indices.any(func(idx): return steps[idx].kind == "chill")
			var has_poison := status_indices.any(func(idx): return steps[idx].kind == "poison")
			var has_burn := status_indices.any(func(idx): return steps[idx].kind == "burn")
			if shared_slow > 0.0 or has_chill:
				z.element = "ice"
				z.effect = "slow"
			elif has_poison:
				z.element = "poison"
				z.effect = "dot"
			elif has_burn:
				z.element = "fire"
				z.effect = "dot"
			else:
				z.element = "ice"
				z.effect = "slow"
		if shared_slow > 0.0 and z.effect == "slow" and not bool(z.get("_pow_set", false)):
			var lim_p: Array = Pattern.RULES.zone.power
			var cp := clampf(shared_slow, float(lim_p[0]), float(lim_p[1]))
			if absf(shared_slow - cp) > 0.005:
				notes.append("「元素场域 · 威力」已由 %d%% 自动调平至 %d%%（边界 10%% 至 55%%）" % [roundi(shared_slow * 100.0), roundi(cp * 100.0)])
			z.power = cp
		if shared_sec > 0.0 and not bool(z.get("_sec_set", false)):
			var lim_s: Array = Pattern.RULES.zone.seconds
			var cs := clampf(shared_sec, float(lim_s[0]), float(lim_s[1]))
			if absf(shared_sec - cs) > 0.005:
				notes.append("「元素场域 · 持续时间」已由 %s 秒自动调平至 %s 秒（边界 %s 至 %s 秒）" % [str(snappedf(shared_sec, 0.01)), str(snappedf(cs, 0.01)), lim_s[0], lim_s[1]])
			z.seconds = cs
		# 若同时写了场域和超过 3 种附加状态，将已被场域本体覆盖的状态自动并入场域
		if status_indices.size() > Pattern.MAX_DISTINCT_STATUS:
			var covered := ""
			if z.element == "ice" and z.effect == "slow": covered = "chill"
			elif z.element == "fire" and z.effect == "dot": covered = "burn"
			elif z.element == "poison" and z.effect == "dot": covered = "poison"
			if covered != "":
				for k in range(steps.size() - 1, -1, -1):
					if steps[k].op == "status" and steps[k].kind == covered:
						steps[k]["_covered"] = true
						status_indices.erase(k)
						notes.append("「%s」已自动并入%s场域（单芯片附加状态上限 %d 种）" % [Pattern.RULES.status.kind[covered], Pattern.RULES.zone.element[z.element], Pattern.MAX_DISTINCT_STATUS])
						break
	# 将共享持续时间/减速强度同步给未显式标注参数的同类状态
	if shared_sec > 0.0:
		var lim_st: Array = Pattern.RULES.status.seconds
		for st in steps:
			if st.op == "status" and not bool(st.get("_sec_set", false)):
				st.seconds = clampf(shared_sec, float(lim_st[0]), float(lim_st[1]))
	if shared_slow > 0.0:
		var lim_str: Array = Pattern.RULES.status.strength
		for st in steps:
			if st.op == "status" and st.kind == "chill":
				st.strength = clampf(shared_slow, float(lim_str[0]), float(lim_str[1]))
	steps = steps.filter(func(s): return not s.get("_covered", false))
	for st in steps:
		if st.op == "zone":
			if wide:
				st.radius = minf(88.0, float(st.radius) * 1.35)
			if lasting:
				st.seconds = minf(3.5, float(st.seconds) + 1.0)
		st.erase("_generic")
		st.erase("_sec_set")
		st.erase("_pow_set")
	return {"steps":steps, "rest":rest, "notes":notes}

# 本段常量保留 JSON 格式，供离线工具只读共享图元数据。
const CUSTOM_SHAPES := {
	"fist":{"label":"铁拳","aliases":"拳头|铁拳|重拳|拳影","palette":"gold","primitives":[
		{"kind":"rect","tone":"dark","x":-8,"y":0,"w":6,"h":13},
		{"kind":"rect","tone":"rim","x":-9,"y":0,"w":2,"h":14},
		{"kind":"rect","tone":"main","x":0,"y":0,"w":13,"h":15},
		{"kind":"circle","tone":"rim","x":6.9,"y":2.1,"r":2.25,"mirror_y":true},
		{"kind":"circle","tone":"rim","x":6.1,"y":6.3,"r":2.25,"mirror_y":true},
		{"kind":"capsule","tone":"dark","x":-1,"y":-5.5,"len":7,"r":2.55,"rot":-0.54},
		{"kind":"capsule","tone":"core","x":-1,"y":-6.6,"len":7,"r":2.1,"rot":-0.54},
		{"kind":"capsule","tone":"rim","x":-1,"y":3.6,"len":5,"r":1}]},
	"paw":{"label":"猫爪","aliases":"猫爪|肉垫|爪印","palette":"sakura","primitives":[
		{"kind":"circle","tone":"main","x":0,"y":2.5,"r":5.6},
		{"kind":"circle","tone":"main","x":-4.2,"y":5,"r":4.4},
		{"kind":"circle","tone":"main","x":4.2,"y":5,"r":4.4},
		{"kind":"circle","tone":"rim","x":-9.3,"y":-2,"r":2.8},
		{"kind":"circle","tone":"rim","x":-3.5,"y":-7.2,"r":3.2},
		{"kind":"circle","tone":"rim","x":3.5,"y":-7.2,"r":3.2},
		{"kind":"circle","tone":"rim","x":9.3,"y":-2,"r":2.8},
		{"kind":"circle","tone":"core","x":-2.2,"y":1,"r":1.5}]},
	"heart":{"label":"爱心","aliases":"爱心|心形|桃心","palette":"sakura","primitives":[
		{"kind":"circle","tone":"main","x":-3.8,"y":-4.8,"r":5.9,"mirror_y":true},
		{"kind":"poly","tone":"main","pts":[[-7,-1],[0,-9.35],[12,0],[0,9.35],[-7,1]]},
		{"kind":"capsule","tone":"core","x":-5,"y":-7,"len":3,"r":1.2,"rot":-0.7}]},
	"bolt":{"label":"闪电","aliases":"闪电|雷霆|雷电弹","palette":"gold","primitives":[
		{"kind":"poly","tone":"main","pts":[[1,-12],[9,-12],[2,-2],[9,-2],[-7,12],[-2,2],[-9,2]]},
		{"kind":"poly","tone":"core","pts":[[3,-10],[-2,0],[4,0],[-4,7],[-1,1],[-6,1]]}]},
	"shield":{"label":"盾牌","aliases":"盾牌|圣盾|铁盾","palette":"ice","primitives":[
		{"kind":"poly","tone":"rim","pts":[[-10,-8],[0,-11],[10,-8],[9,3],[6,8],[0,12],[-6,8],[-9,3]]},
		{"kind":"poly","tone":"dark","pts":[[-8,-6],[0,-9],[8,-6],[7,3],[0,10],[-7,3]]},
		{"kind":"rect","tone":"main","x":0,"y":-2,"w":13,"h":3},
		{"kind":"rect","tone":"core","x":0,"y":-0.5,"w":3,"h":14}]},
	"gear":{"label":"齿轮","aliases":"齿轮|机轮","palette":"solar","primitives":[
		{"kind":"capsule","tone":"main","x":0,"y":0,"len":20,"r":2.3},
		{"kind":"capsule","tone":"main","x":0,"y":0,"len":20,"r":2.3,"rot":1.57},
		{"kind":"capsule","tone":"main","x":0,"y":0,"len":20,"r":2.3,"rot":0.785,"mirror_y":true},
		{"kind":"circle","tone":"rim","x":0,"y":0,"r":9.2},
		{"kind":"circle","tone":"dark","x":0,"y":0,"r":6.5},
		{"kind":"circle","tone":"main","x":0,"y":0,"r":4.1},
		{"kind":"circle","tone":"core","x":0,"y":0,"r":1.9}]},
	"rocket":{"label":"火箭","aliases":"火箭|导弹|飞弹","palette":"azure","primitives":[
		{"kind":"poly","tone":"rim","pts":[[-6,3],[-12,0],[-6,-3]]},
		{"kind":"circle","tone":"core","x":-9,"y":0,"r":1.65},
		{"kind":"poly","tone":"main","pts":[[-1,-3],[-9,-9],[-7,-3]],"mirror_y":true},
		{"kind":"rect","tone":"dark","x":-6.6,"y":0,"w":2.4,"h":8.2},
		{"kind":"rect","tone":"rim","x":-0.25,"y":0,"w":10.5,"h":8.8},
		{"kind":"poly","tone":"main","pts":[[5,-4.4],[12,0],[5,4.4]]},
		{"kind":"circle","tone":"dark","x":1,"y":0,"r":2.85},
		{"kind":"circle","tone":"core","x":1,"y":0,"r":1.7}]},
	"fan":{"label":"折扇","aliases":"折扇|铁扇|羽扇","palette":"amethyst","primitives":[
		{"kind":"poly","tone":"main","pts":[[-10,0],[2,-12],[8,-9],[11,-4],[11,4],[8,9],[2,12]]},
		{"kind":"capsule","tone":"rim","x":-3,"y":-5.6,"len":16,"r":1,"rot":-0.72,"mirror_y":true},
		{"kind":"capsule","tone":"rim","x":0,"y":-2.5,"len":18,"r":0.85,"rot":-0.3,"mirror_y":true},
		{"kind":"capsule","tone":"core","x":0,"y":0,"len":19,"r":0.85},
		{"kind":"circle","tone":"dark","x":-9,"y":0,"r":2.7},
		{"kind":"circle","tone":"core","x":-9,"y":0,"r":1.4}]},
	"cross":{"label":"十字星","aliases":"十字星|十字架|圣印","palette":"pearl","primitives":[
		{"kind":"rect","tone":"main","x":0,"y":0,"w":5.5,"h":20},
		{"kind":"rect","tone":"main","x":0,"y":-1,"w":20,"h":5.5},
		{"kind":"poly","tone":"dark","pts":[[0,-9],[2,-3],[8,-1],[2,1],[0,8],[-2,1],[-8,-1],[-2,-3]]},
		{"kind":"poly","tone":"core","pts":[[0,-6],[1,-2],[5,-1],[1,0],[0,5],[-1,0],[-5,-1],[-1,-2]]}]},
	"crown":{"label":"皇冠","aliases":"皇冠|王冠","palette":"gold","primitives":[
		{"kind":"poly","tone":"main","pts":[[-11,-7],[-5,0],[0,-10],[5,0],[11,-7],[8,7],[-8,7]]},
		{"kind":"rect","tone":"rim","x":0,"y":7,"w":17,"h":3},
		{"kind":"circle","tone":"core","x":-11,"y":-7,"r":1.7},
		{"kind":"circle","tone":"core","x":0,"y":-10,"r":2},
		{"kind":"circle","tone":"core","x":11,"y":-7,"r":1.7},
		{"kind":"circle","tone":"dark","x":0,"y":2,"r":2.8},
		{"kind":"circle","tone":"core","x":0,"y":2,"r":1.4}]},
	"fang":{"label":"狼牙","aliases":"骨刺|尖牙|狼牙","palette":"ice","primitives":[
		{"kind":"poly","tone":"main","pts":[[-11,-6],[-4,-2],[4,-1],[12,-6],[7,3],[-1,8],[-9,9],[-12,5]]},
		{"kind":"poly","tone":"core","pts":[[-8,6],[0,3],[6,0],[10,-4],[6,2],[0,6]]},
		{"kind":"capsule","tone":"rim","x":-10,"y":1,"len":9,"r":1.5,"rot":1.55}]},
	"key":{"label":"钥匙","aliases":"钥匙|秘钥|密钥","palette":"gold","primitives":[
		{"kind":"rect","tone":"main","x":2,"y":0,"w":19,"h":3.8},
		{"kind":"rect","tone":"rim","x":9,"y":3,"w":3,"h":7},
		{"kind":"rect","tone":"rim","x":4,"y":2.5,"w":2.8,"h":5},
		{"kind":"circle","tone":"rim","x":-6.3,"y":0,"r":6.4},
		{"kind":"circle","tone":"dark","x":-6.3,"y":0,"r":3.6},
		{"kind":"circle","tone":"core","x":-8,"y":-3.6,"r":1.15}]}
}

const VISUAL_SHAPES := [
	["petal", "樱花瓣|樱花|落樱|桃花瓣?|梅花瓣?|花瓣"],
	["crescent", "月牙剑气|月牙斩|剑气波?|弯月|月牙|半月|弦月"],
	["sword", "像剑一样|飞剑|光剑|长剑|灵剑|古剑|小剑|剑形"],
	["blade", "飞刀|苦无|匕首|刃波|利刃|刀刃|光刃|短刃"],
	["crystal", "菱晶|水晶|冰晶|棱晶|晶体"],
	["ring", "光轮|月轮|环刃|光环"],
	["butterfly", "蝴蝶|彩蝶|灵蝶|蝶翼"],
	["note", "八分音符|旋律弹|音符|乐符"],
	["shuriken", "风魔手里剑|手里剑|十字镖|飞镖"],
	["trident", "三叉戟|海神戟|长戟|枪戟"]
]
const VISUAL_PALETTES := [
	["sakura", "樱花粉|樱粉|粉红色?|粉白|桃粉|绯粉"],
	["jade", "青玉色?|翠玉|碧青|竹青|玉色|青色"],
	["ice", "冰蓝色?|霜蓝|雪蓝|天蓝|浅蓝"],
	["gold", "暖金色?|流金|鎏金|金黄色?|金色|金光"],
	["amethyst", "星紫色?|紫晶色?|紫罗兰|浅紫|紫色(?!(?:光幕|拖尾|双发|融合))"],
	["mint", "翠青色?|薄荷绿?|青绿色?|翠绿|碧绿|绿色"],
	["ink", "黑白水墨|水墨风?|水墨|玄墨|墨黑|墨色"],
	["solar", "琥珀色?|熔金色?|暖橙|橘金|橙金"],
	["azure", "湛蓝色?|星蓝|深蓝|电蓝|蔚蓝"],
	["pearl", "月白色?|珍珠白|银白色?|雪白|纯白|白色"]
]
const VISUAL_ACCENTS := [
	["crossguard", "带剑格|剑格|护手"],
	["halo", "带光晕环|光晕环|神圣光环|背环"],
	["aura_arc", "带剑气弧|剑气弧|斩击弧|刀光弧"],
	["core_star", "带星芒芯|星芒芯|星核"],
	["twin_wings", "带双翼|双翼|羽翼|光翼"]
]
const VISUAL_TRAILS := [
	["petals", "花瓣飘落|花瓣尾迹|樱瓣尾迹|飘瓣|落瓣|落花"],
	["sparks", "星火尾迹|星屑尾迹|火星尾迹|星火|星屑"],
	["mist", "水墨雾|雾韵尾迹|寒雾尾迹|云雾尾迹|雾韵"],
	["ribbon", "剑气拖尾|剑光带|流光带|光带尾迹|丝带尾迹"]
]

static func _extract_visual(words: String) -> Dictionary:
	# 按阶段分别识别配色、大小、叠饰和尾迹。保留分裂/环爆词及发数给动作解析器。
	var text := _strip("主弹(?:外观|造型)?|分裂/环爆子弹(?:外观|造型)", words)
	var boundary := _regex_first("分裂|环爆|叠加|子弹外观|子弹造型|→|➔", text)
	if boundary != null:
		var primary := _extract_stage(text.left(boundary.get_start()))
		var child := _extract_stage(text.substr(boundary.get_start()))
		if not primary.steps.is_empty() and not child.steps.is_empty():
			var merged_rest: String = primary.rest + child.rest
			for kw in ["分裂", "环爆"]:
				if merged_rest.count(kw) > 1:
					merged_rest = _strip(kw + "后(?:变成|变为|化作|化为|转为|切换为?|改为|呈)", merged_rest)
			return {"steps":primary.steps + child.steps, "step":primary.step, "rest":merged_rest}
	return _extract_stage(text)

static func _extract_stage(words: String) -> Dictionary:
	var rest := words
	var shapes := []
	var palettes := []
	var accent := "none"
	var trail_fx := "none"
	var size_override := 0.0
	for pair in SIZE_WORDS:
		if _regex_first(pair[0], rest):
			size_override = pair[1]
			rest = _strip(pair[0], rest)
	for pair in VISUAL_ACCENTS:
		if _regex_first(pair[1], rest):
			accent = pair[0]
			rest = _strip(pair[1], rest)
	for pair in VISUAL_TRAILS:
		if _regex_first(pair[1], rest):
			trail_fx = pair[0]
			rest = _strip(pair[1], rest)
	# 用一次有序扫描保留玩家写下的主弹、子弹及配色顺序。
	var tokens := VISUAL_SHAPES.duplicate()
	for key in CUSTOM_SHAPES:
		tokens.append([key, CUSTOM_SHAPES[key].aliases])
	var shape_count := tokens.size()
	tokens.append_array(VISUAL_PALETTES)
	var alternatives := PackedStringArray()
	for pair in tokens:
		alternatives.append("(" + pair[1] + ")")
	var rx := RegEx.new()
	rx.compile("|".join(alternatives))
	for m in rx.search_all(rest):
		for i in tokens.size():
			if m.get_string(i + 1) != "":
				if i < shape_count:
					shapes.append(tokens[i][0])
				else:
					palettes.append(tokens[i][0])
				break
	rest = rx.sub(rest, "", true)
	if "sword" in shapes and "crescent" in shapes and "剑气" in words and not _regex_first("叠|层", words):
		shapes.erase("crescent")
		accent = "aura_arc"
	if shapes.is_empty():
		if palettes.is_empty() and accent == "none" and trail_fx == "none" and size_override == 0.0:
			return {"steps":[], "step":{}, "rest":words}
		shapes.append("crystal" if size_override > 0.0 else "")
	var layers := []
	for i in shapes.size():
		var palette := "" if palettes.is_empty() else String(palettes[mini(i, palettes.size()-1)])
		layers.append(_visual_step(shapes[i], palette, accent if i == 0 else "none", trail_fx if i == 0 else "none", size_override))
	return {"steps":layers, "step":layers[0], "rest":rest}

static func _visual_step(shape: String, palette: String, accent: String, trail_fx: String, size_override: float) -> Dictionary:
	# 缺省维度按意象自动美学配对
	if shape == "":
		shape = "petal" if (palette == "sakura" or trail_fx == "petals") else ("sword" if trail_fx == "ribbon" else "crystal")
	var default_pal := {"petal":"sakura", "sword":"jade", "crescent":"jade", "blade":"azure", "crystal":"ice",
		"ring":"gold", "butterfly":"amethyst", "note":"gold", "shuriken":"azure", "trident":"gold"}
	if palette == "":
		palette = str(CUSTOM_SHAPES[shape].palette) if CUSTOM_SHAPES.has(shape) else str(default_pal.get(shape, "sakura"))
	if accent == "none":
		if shape == "sword": accent = "crossguard"
		elif shape == "crescent": accent = "aura_arc"
		elif shape == "trident": accent = "aura_arc"
		elif shape == "note": accent = "halo"
		elif shape == "shuriken": accent = "core_star"
	if trail_fx == "none":
		if shape in ["petal", "butterfly"]: trail_fx = "petals"
		elif shape in ["sword", "crescent", "blade", "trident"]: trail_fx = "ribbon"
		elif palette == "ink": trail_fx = "mist"
		else: trail_fx = "sparks"
	var scale := 1.15 if shape in ["sword", "crescent", "trident"] else (1.08 if shape in ["butterfly", "note"] else 1.04)
	var spin := 2.4 if shape == "petal" else (6.0 if shape == "shuriken" else (1.8 if shape == "ring" else (0.8 if shape == "note" else 0.0)))
	var step := {"op":"visual", "shape":shape, "accent":accent, "palette":palette, "trail_fx":trail_fx, "scale":scale, "spin":spin}
	if CUSTOM_SHAPES.has(shape):
		var prototype: Dictionary = CUSTOM_SHAPES[shape]
		step.shape = "custom"
		step.label = prototype.label
		step.primitives = prototype.primitives.duplicate(true)
		step.scale = 1.0
		if shape == "gear":
			step.spin = 3.0
	if size_override > 0.0:
		step.scale = size_override
	return step

static func _extract_damage(words: String) -> Dictionary:
	var mult := 0.0
	# 旧融合配方的“伤害”专指融合增益，避免基础伤害再乘一次。
	var fusion := _regex_first("融合|合体|红蓝合|合并成紫", words) != null
	var explicit := _regex_first(DAMAGE_RX, words)
	if explicit and not (fusion and explicit.get_string().begins_with("伤害")):
		mult = snappedf(clampf(float(explicit.get_string(1)), 0.5, 3.0), 0.01)
		words = words.erase(explicit.get_start(), explicit.get_end() - explicit.get_start())
	for pair in DAMAGE_WORDS:
		if _regex_first(pair[0], words):
			if mult == 0.0:
				mult = pair[1]
			words = _strip(pair[0], words)
	return {"mult":mult, "rest":words}

static func detect_unknown_terms(text: String) -> PackedStringArray:
	var ev := _extract_events(_normalize_cn_digits(_strip(NAME_RX, text)))
	var vis := _extract_visual(ev.rest)
	return _unknown_rest(_extract_damage(vis.rest).rest)

static func _unknown_rest(words: String) -> PackedStringArray:
	var terms := PackedStringArray()
	var rx := RegEx.new()
	rx.compile(UNSUPPORTED)
	for m in rx.search_all(words):
		if m.get_string() not in terms:
			terms.append(m.get_string())
	words = _strip(UNSUPPORTED, words)
	# 参数词只有在对应动作存在时才可消去，避免宽泛的 .* 吞掉额外意图。
	if _regex_first(ORBIT_RX, words):
		words = _strip("小星星|环绕|星环|圆环|公转|燃烧|灼烧|火焰区|半径(?:设为|为|是)?|转速|每分钟|持续", words)
	if _regex_first("融合|合体|红蓝合|合并成紫", words):
		words = _strip("红蓝融合|融合|合体|红蓝合|合并成紫|弹体触尾|触尾|弹体相撞|相撞|相碰|拖尾交叉|指定弹对|世界|全局|全场|同枪|同一把枪|同模块|同一模块|射程|倍率|改成|改为|[xX×]", words)
	words = _strip("星形|星型|五角星|星星弹|星状|(?:消耗|耗弹|扣除|扣|耗费)(?=\\s*\\d)|红蓝双发|(?:红蓝|[红蓝紫]色?)?(?:光幕|拖尾)", words)
	words = _strip(ACTION_RX, words)
	words = _strip("[-+]?\\d+(?:\\.\\d+)?\\s*(?:[发枚颗个次倍度°秒瓦Ww%％])?", words)
	words = _strip(FILLER, words)
	rx.compile("[\\p{L}\\p{M}]{2,}")
	for m in rx.search_all(words):
		if m.get_string() not in terms:
			terms.append(m.get_string())
	return terms

# 玩家可见的说明不回显模型标识符。逐词翻译，避免 op 破坏其他单词或组合字段。
const FIELD_NAMES := {
	"fallback_spec":"近似配方", "custom":"矢量定制", "label":"标签", "primitives":"图元", "mirror_y":"镜像", "waypoints":"航点",
	"ice":"寒冰", "fire":"炽炎", "poison":"剧毒", "void":"虚空引力", "volt":"雷电", "hit":"命中", "end":"终点",
	"dot":"持续灼毒", "pull":"牵引聚怪", "shock":"周期感电", "chill":"寒缓", "burn":"燃烧", "vuln":"破甲易伤",
	"confuse":"混乱", "leech":"微量汲取", "boomerang":"回旋折返", "wave":"蛇形波浪", "spiral":"螺旋展开",
	"turret":"迷你浮游炮", "convert_shots":"转化敌弹", "boss":"首领",
	"visual":"弹幕外观", "petal":"樱花瓣", "sword":"飞剑", "crescent":"月牙剑气", "blade":"利刃",
	"crystal":"棱晶", "ring":"光环", "butterfly":"蝶翼", "note":"音符", "shuriken":"手里剑", "trident":"三叉戟",
	"crossguard":"剑格", "halo":"光晕环", "aura_arc":"剑气弧", "core_star":"星芒芯", "twin_wings":"双翼",
	"sakura":"樱粉", "jade":"青玉", "gold":"暖金", "amethyst":"星紫", "mint":"翠青", "ink":"水墨",
	"solar":"琥珀", "azure":"湛蓝", "pearl":"月白", "petals":"飘瓣", "sparks":"星火", "mist":"雾韵",
	"ribbon":"剑光带", "none":"标准",
	"name":"名称", "watts":"功耗", "steps":"动作序列", "slow_mult":"移速倍率", "op":"动作",
	"spec":"配方", "json":"配方数据", "slow":"减速易伤",
	"dual":"红蓝双发", "red":"红色", "blue":"蓝色", "purple":"紫色", "cross":"拖尾交叉",
	"body":"弹体相撞", "touch":"弹体触尾", "world":"世界", "gun":"同枪", "module":"同模块",
	"pair":"指定弹对", "rationale":"说明", "approved":"审核结果", "true":"是", "false":"否",
	"ms":"毫秒", "http":"网络状态", "api":"外接接口", "ai":"智能助手", "error":"错误", "reason":"原因"
}

static func sanitize_player_text(text: String) -> String:
	var rx := RegEx.new()
	rx.compile("[a-zA-Z_][a-zA-Z_0-9]*")
	var cleaned := ""
	var start := 0
	for token in rx.search_all(text):
		var key := token.get_string().to_lower()
		cleaned += text.substr(start, token.get_start() - start)
		cleaned += str(Pattern.TITLES.get(key, Pattern.PARAM_NAMES.get(key, FIELD_NAMES.get(key, "特殊效果"))))
		start = token.get_end()
	return (cleaned + text.substr(start)).replace("`", "").strip_edges()

# 只为明确的能力差异提供可复现的替代描述。每条都重走本地校验和实射。
const ALTERNATIVES := [
	["吸引", "引力井", "黑洞会把附近敌机拉向中心，离开作用范围后牵引结束。", "引力黑洞"],
	["穿墙", "折返追击", "借墙面反弹后追踪目标，弹丸仍会被掩体挡住。", "反弹2次，索敌"],
	["召唤|分身", "浮游支援", "浮游炮会短暂协助射击，无法复制机师技能。", "召唤浮游炮"],
	["传染|附着", "毒云", "毒云可以同时伤害附近的敌机，无法向场外传播。", "命中生成毒雾"],
	["传导", "雷池", "命中点会周期性放电，无法在远处的敌机之间跳跃。", "雷池"],
	["秒杀", "重击", "用重弹提高单发伤害，仍要打空敌机的耐久。", "重弹，加速1.3倍"],
	["冰冻|冻结|时间倒流", "寒冰缓行", "寒冰能大幅减慢敌机并提高它受到的伤害，无法让时间停止或倒退。", "寒冰路径，持续3秒，减速55%"],
	["无敌|隐身|追踪玩家", "远程掩护", "让弹丸主动追踪敌机，机师仍需自行躲避攻击。", "索敌，穿透2个"]
]

static func suggest_alternatives(prompt: String, custom_name: String, unknown_terms: PackedStringArray, wave := 3) -> Array:
	var suggestions := []
	var terms := "、".join(unknown_terms)
	for option in ALTERNATIVES:
		if not _regex_first(option[0], terms):
			continue
		var name := resolve_name(custom_name, prompt, option[1])
		var replacement := str(option[3])
		var audit := _parse_local(replacement, name, wave)
		if audit.ok:
			suggestions.append({"label":option[1], "reason":option[2], "prompt":replacement, "audit":audit})
		if suggestions.size() >= 2:
			break
	# 若只有一部分能表达，优先试射玩家自己的那一段，并说明省略了其余要求。
	if suggestions.is_empty() and not terms.is_empty():
		var clauses := RegEx.new()
		clauses.compile("[，,。；;、]|并且|同时|和")
		var parts := clauses.sub(_strip(NAME_RX, prompt), "，", true).split("，", false)
		if parts.size() > 1:
			for part in parts.slice(0, 6):
				var fragment := part.strip_edges()
				if fragment != sanitize_player_text(fragment):
					continue
				var audit := _parse_local(fragment, resolve_name(custom_name, prompt), wave)
				if audit.ok:
					suggestions.append({"label":"保留部分效果","reason":"这套配方只保留下方能独立实现的效果。原提案仍可保存或提交外接审核。",
						"prompt":fragment,"audit":audit})
					break
	if suggestions.is_empty() and not terms.is_empty():
		var replacement := "蛇形弹，混乱敌人"
		var audit := _parse_local(replacement, resolve_name(custom_name, prompt, "迷踪"), wave)
		if audit.ok:
			suggestions.append({"label":"迷踪","reason":"暂时无法完整理解这个创意。可以先试试让子弹蛇行、命中后扰乱普通敌机方向，或提交外接审核。","prompt":replacement,"audit":audit})
	return suggestions

static func parse(prompt: String, custom_name := "", wave := 3) -> Dictionary:
	var result := _parse_local(prompt, custom_name, wave)
	if result.audit_status == "needs_external":
		result.suggestions = suggest_alternatives(prompt, custom_name, result.unknown_terms, wave)
	return result

# 建议也走相同的解析和物理终审，但不递归生成下一层建议。
static func _parse_local(prompt: String, custom_name: String, wave: int) -> Dictionary:
	var raw := prompt.strip_edges()
	if raw == "" or raw.length() > 300:
		return {"ok": false, "audit_status":"rejected", "error": "请输入 1 至 300 字的中文模块描述。"}
	var events := _extract_events(_normalize_cn_digits(_strip(NAME_RX, raw)))
	var vis := _extract_visual(events.rest)
	var damage := _extract_damage(vis.rest)
	var unknown := _unknown_rest(damage.rest)
	if not unknown.is_empty():
		return {"ok": false, "audit_status":"needs_external", "unknown_terms":unknown,
			"error":"本地暂时无法实现「%s」。可保存草稿或申请外接审核。" % sanitize_player_text("、".join(unknown))}
	var steps: Array = events.steps
	steps.append_array(vis.steps)
	if damage.mult > 0.0:
		steps.append({"op":"damage", "mult":damage.mult})
	var words: String = damage.rest

	if _regex_first("星形|星型|五角星|星星弹|星状", words) != null:
		steps.append({"op": "star"})

	var cost_m := _regex_first("(?:消耗|耗弹|扣除|扣|耗费)\\s*(\\d+)\\s*(?:发|枚|颗)?", words)
	if cost_m != null:
		steps.append({"op": "ammo", "cost": clampi(int(cost_m.get_string(1)), 1, 8)})

	if _regex_first(ORBIT_RX, words) != null:
		var cnt_m := _regex_first("(\\d+)\\s*[枚个颗发]\\s*(?:小?星|环绕|子弹)", words)
		var rad_m := _regex_first("半径\\s*(?:为|是|设为)?\\s*(\\d+)", words)
		var rpm_m := _regex_first("(?:转速(?:为)?|每分钟)\\s*(\\d+)", words)
		var sec_m := _regex_first("持续\\s*(\\d+(?:\\.\\d+)?)\\s*秒", words)
		var rat_m := _regex_first("(?:单颗|每颗|小星).*?(\\d+)\\s*[%％]", words)
		steps.append({
			"op": "orbit",
			"count": clampi(int(cnt_m.get_string(1)) if cnt_m != null else 5, 2, 9),
			"radius": clampi(int(rad_m.get_string(1)) if rad_m != null else 54, 16, 100),
			"rpm": clampi(int(rpm_m.get_string(1)) if rpm_m != null else 100, 15, 180),
			"seconds": clampf(float(sec_m.get_string(1)) if sec_m != null else 1.2, 0.3, 2.0),
			"ratio": clampf((float(rat_m.get_string(1)) / 100.0) if rat_m != null else 0.32, 0.05, 1.0)
		})

	if _regex_first("融合|合体|红蓝合|合并成紫", words) != null:
		var contact := "cross"
		if _regex_first("弹体触尾|触尾", words) != null:
			contact = "touch"
		elif _regex_first("弹体相撞|相撞|相碰", words) != null:
			contact = "body"
		var scope := "pair"
		if _regex_first("世界|全局|全场", words) != null:
			scope = "world"
		elif _regex_first("同枪|同一把枪", words) != null:
			scope = "gun"
		elif _regex_first("同模块|同一模块", words) != null:
			scope = "module"
		var gain_m := _regex_first("伤害(?:倍率)?(?:为|改成|改为)?\\s*(\\d+(?:\\.\\d+)?)\\s*[倍xX×]?", words)
		var rng_m := _regex_first("射程(?:倍率)?(?:为|改成|改为)?\\s*(\\d+(?:\\.\\d+)?)\\s*[倍xX×]?", words)
		steps.append({"op": "trail", "tone": "dual"})
		steps.append({
			"op": "fusion",
			"contact": contact,
			"scope": scope,
			"gain": clampf(float(gain_m.get_string(1)) if gain_m != null else 1.6, 1.0, 3.0),
			"range_scale": clampf(float(rng_m.get_string(1)) if rng_m != null else 3.2, 1.0, 5.0)
		})
	elif _regex_first("光幕|拖尾|红蓝双发", words) != null:
		var tone := "dual" if ("红" in words and "蓝" in words) else ("blue" if "蓝" in words else ("purple" if "紫" in words else "red"))
		steps.append({"op": "trail", "tone": tone})

	var op_rx := RegEx.new()
	op_rx.compile(ACTION_RX)
	for m in op_rx.search_all(words):
		var tok := m.get_string()
		var tail := words.substr(m.get_end())
		var n_m := _regex_first("^(?:成|为)?\\s*(\\d+)", tail)
		var n := int(n_m.get_string(1)) if n_m else 0
		if tok in ["弹射","反弹","穿透","穿刺"]:
			steps.append({"op": "bounce" if tok in ["弹射","反弹"] else "pierce", "count":clampi(n,1,4)})
		elif tok in ["原地停住","悬停","慢速"]:
			steps.append({"op":"speed","factor":0.4})
		elif tok == "分裂" or _regex_first("^("+NOVA_RX+")", words.substr(m.get_start())):
			var split := tok == "分裂"
			var next := op_rx.search(tail)
			var args := tail.left(next.get_start()) if next else tail
			var r_m := _regex_first("(\\d+(?:\\.\\d+)?)\\s*[%％]", args)
			var ratio := float(r_m.get_string(1)) / 100.0 if r_m else (0.42 if split else 0.36)
			var factor := _regex_first("(\\d+(?:\\.\\d+)?)\\s*倍", args)
			if not r_m and factor:
				ratio = float(factor.get_string(1))
			var step := {"op":"split" if split else "nova", "count":clampi(n if n_m else (3 if split else 5),2,9), "ratio":clampf(ratio,0.05,1.0)}
			if split:
				var a_m := _regex_first("(\\d+)\\s*[度°]", args)
				step.angle = clampi(int(a_m.get_string(1)), 1, 360) if a_m else (360 if _regex_first("向外|四周", args) else 45)
			steps.append(step)
		elif tok == "偏折":
			var d_m := _regex_first("^\\s*(-?\\d+)", tail)
			steps.append({"op": "turn", "degrees": clampi(int(d_m.get_string(1)) if d_m != null else 20, -180, 180)})
		elif tok == "加速" or tok == "减速":
			var f_m := _regex_first("^\\s*(\\d+(?:\\.\\d+)?)\\s*倍?", tail)
			var def_f := 1.5 if tok == "加速" else 0.7
			steps.append({"op": "speed", "factor": clampf(float(f_m.get_string(1)) if f_m != null else def_f, 0.25, 3.0)})
		elif tok == "爆炸":
			if not steps.any(func(s): return s.op == "blast"):
				steps.append({"op": "blast"})
		elif tok == "索敌" or tok == "追踪":
			steps.append({"op": "seek"})
		elif tok == "重弹":
			steps.append({"op": "heavy"})
		else:
			steps.append({"op":"wait"})
	if steps.is_empty():
		return {"ok":false, "audit_status":"needs_external", "unknown_terms":PackedStringArray([raw]),
			"error":"暂时无法把这个创意转成可试射的动作。可补充描述、保留草稿或申请外接审核。"}
	var fallback := "自制芯"
	for pair in [["fusion","紫晶芯"], ["orbit","星环芯"], ["zone","元素芯"], ["status","状态芯"], ["motion","轨迹芯"], ["utility","装置芯"], ["nova","环爆芯"], ["split","棱镜芯"], ["visual","外观芯"]]:
		if steps.any(func(s): return s.op == pair[0]):
			fallback = pair[1]
			break
	if fallback == "外观芯" and not vis.step.is_empty():
		var sh_key: String = str(vis.step.get("shape", ""))
		fallback = str({"petal":"落樱芯", "sword":"飞剑芯", "crescent":"剑气芯", "blade":"利刃芯",
			"crystal":"棱晶芯", "ring":"光轮芯", "butterfly":"灵蝶芯", "note":"律动芯",
			"shuriken":"星镖芯", "trident":"海戟芯"}.get(sh_key, "外观芯"))
	if vis.step.has("label") and fallback == "外观芯":
		fallback = vis.step.label + "芯"
	var name := resolve_name(custom_name, raw, fallback)
	var spec := {"name":name, "watts":6, "steps":steps}
	var constraint := Pattern.validate(spec)
	if constraint != "":
		return {"ok":false, "audit_status":"needs_external", "unknown_terms":PackedStringArray([constraint]),
			"error":constraint + " 可保留原文或申请外接审核来重组配方。"}
	var auto_note := "；".join(events.notes) if not events.notes.is_empty() else ""
	var audit := audit_spec(spec, wave, "local", auto_note)
	audit.prompt = raw
	audit.prompt_hash = prompt_hash(name, raw)
	if audit.ok:
		audit.summary = "「%s」 %s\n%s" % [name, describe_spec(audit.spec).chain_text, balance_summary(audit)]
	return audit

# 首轮为手调灵感，后续按点击序号轮换外观、场域、机制和倍率。激光优先光路与落点效果。
const CREATIVE_SHAPES := [
	"「破甲铁拳」金色拳头", "「绯樱猫爪」樱粉猫爪", "「天雷神盾」冰蓝盾牌", "「星虹折扇」星紫折扇",
	"「心跳」樱粉爱心", "「雷光」暖金闪电", "「夜巡」星紫齿轮", "「焰尾」琥珀火箭",
	"「星印」月白十字星", "「王权」金色皇冠", "「寒牙」冰蓝狼牙", "「秘门」青玉钥匙",
	"「花月」樱花瓣，环爆4颗后变成月牙", "「环剑」光环，分裂3发后变成飞剑", "「极光」蝶翼，环爆3颗后变成棱晶", "「逐浪」湛蓝三叉戟"
]
const CREATIVE_ZONES := ["寒冰路径","终点雷池","牵引路径","命中毒雾","终点引力黑洞","火焰路径","沿途寒冰路径和牵引路径"]
const CREATIVE_EXTRAS := ["蛇形，穿透2次","回旋折返","螺旋展开，索敌","分裂3发，40度，每发42%","环爆4颗","反弹2次","命中燃烧和破甲","转化敌弹"]
const CREATIVE_LASER := ["穿透2次","分裂3发，30度，每发42%","索敌，爆炸","命中寒缓和破甲","召唤浮游炮","环爆4颗","转化敌弹"]
const CREATIVE_DAMAGE := ["伤害1.5倍","强力","威力1.2倍","轻伤","高伤","威力1.1倍"]
const CREATIVE_PROMPTS := [
	"「破甲铁拳」金色拳头，沿途寒冰路径和牵引路径，伤害1.5倍",
	"「绯樱猫爪」樱粉猫爪，蛇形，穿透2次，命中燃烧和破甲",
	"「天雷神盾」冰蓝盾牌，原地环爆5颗，终点雷池和引力黑洞",
	"「星虹折扇」星紫折扇，红蓝融合，拖尾交叉，伤害1.6倍",
	"「心跳」樱粉爱心，命中汲取，回旋，伤害1.4倍",
	"「雷光」暖金闪电，穿透2次，终点雷池，威力1.4倍",
	"「夜巡」星紫齿轮，反弹2次，沿途寒冰路径，蛇形",
	"「焰尾」琥珀火箭，索敌，火焰路径，爆炸",
	"「星印」月白十字星，命中寒缓和破甲，威力1.3倍",
	"「王权」金色皇冠，召唤浮游炮，转化敌弹",
	"「寒牙」冰蓝狼牙，寒冰路径，范围大一点，穿透2次",
	"「秘门」青玉钥匙，牵引路径，终点雷池，伤害1.2倍",
	"「花月」樱花瓣，环爆4颗后变成月牙，螺旋展开，回旋，命中混乱",
	"「环剑」光环，分裂3发后变成飞剑，36度，每发42%，索敌",
	"「极光」蝶翼，环爆3颗后变成棱晶，蛇形，命中毒雾，持久一点",
	"「逐浪」湛蓝三叉戟，沿途寒冰路径，牵引路径，终点雷池"
]

static func _creative_prompt(index: int, laser: bool) -> String:
	if not laser and index < CREATIVE_PROMPTS.size():
		return CREATIVE_PROMPTS[index]
	var extras := CREATIVE_LASER if laser else CREATIVE_EXTRAS
	# 混合进位枚举整个组合空间，按造型错开其余三个维度。
	var shape_idx := index % CREATIVE_SHAPES.size()
	var cycle := floori(float(index) / CREATIVE_SHAPES.size())
	var zone: String = CREATIVE_ZONES[(shape_idx + cycle) % CREATIVE_ZONES.size()]
	cycle = floori(float(cycle) / CREATIVE_ZONES.size())
	var extra: String = extras[(shape_idx + cycle) % extras.size()]
	cycle = floori(float(cycle) / extras.size())
	var power: String = CREATIVE_DAMAGE[(shape_idx + cycle) % CREATIVE_DAMAGE.size()]
	var shape: String = CREATIVE_SHAPES[shape_idx]
	if "后变成" in shape:
		if laser:
			shape = shape.replace("分裂", "环爆")
		if "环爆" in extra or "分裂" in extra:
			extra = "索敌"
	return "%s，%s，%s，%s" % [shape, zone, extra, power]

static func synthesize_for_board(board, seed_i := 0) -> Dictionary:
	var is_laser := bool(board.compile_plan().laser)
	var old_custom_w: int = int(board.design.get("watts", 0)) if board.grid.has("试制") else 0
	var free_w := Pattern.MAX_MODULE_WATTS if board.unlimited else maxi(0, int(board.limit()) - int(board.power()) + old_custom_w)
	var index := absi(seed_i)
	var parsed := parse(_creative_prompt(index, is_laser))
	# 电量不足时保留本次造型，缩减机制，避免连续点击反复给出同一枚低瓦方案。
	if not parsed.ok or parsed.spec.watts > free_w:
		var shape: String = CREATIVE_SHAPES[index % CREATIVE_SHAPES.size()]
		if is_laser:
			shape = shape.replace("分裂", "环爆")
		var lean := parse(shape + ("，穿透1次" if is_laser else "，索敌") + ("，小巧" if free_w <= 4 else ""))
		if lean.ok and (not parsed.ok or lean.spec.watts < parsed.spec.watts):
			parsed = lean
	parsed["rationale"] = "ECHO 根据当前【%s · 可用 %dW】自动定制协同配方" % ["激光回路" if is_laser else "实弹回路", free_w]
	if parsed.ok and parsed.spec.steps.filter(func(step): return step.op == "visual").size() == 2:
		parsed.rationale += " · 主弹外观 → 分裂/环爆子弹外观"
	return parsed
