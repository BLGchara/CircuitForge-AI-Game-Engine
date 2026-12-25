extends RefCounted

# 游戏内 AI 战术参谋（纯本地离线确定性智能推理，零外部依赖）：
# 根据即将到来的波次敌群/Boss 特性、地图掩体密度、玩家持有模块与试制蓝图，
# 结合事务安全不变量，给出波次特化的最优出装方案与可读战术解释。

const Circuit = preload("res://scripts/circuit.gd")
const Pattern = preload("res://scripts/pattern.gd")

static func wave_profile(next_wave: int) -> Dictionary:
	if next_wave >= 5:
		return {
			"kind": "boss",
			"title": "第 5 回合 · 主脑核心攻坚",
			"threat": "高血量单体 Boss + 6 套花式弹幕 + 四角柱掩体",
			"strategy": "建议强化单点持续输出与穿透/索敌绕柱能力，缩短换弹空窗稳过二阶段。"
		}
	if next_wave >= 3:
		return {
			"kind": "heavy",
			"title": "第 %d 回合 · 狙击重盾混编" % next_wave,
			"threat": "狙击棱镜预警 + 重盾子母弹 + 多掩体地形",
			"strategy": "建议「先分裂再索敌」自动分靶绕柱，或装配爆炸/激光穿透快速拆掉狙击与重盾。"
		}
	if next_wave == 2:
		return {
			"kind": "swarm",
			"title": "第 2 回合 · 侦察群与堡垒推进",
			"threat": "高机动侦察蜂围攻 + 堡垒正面压进",
			"strategy": "建议多发齐射或分裂连锁清场，搭配命散/爆炸快速压低敌群密度。"
		}
	return {
		"kind": "balanced",
		"title": "综合火力最优诊断",
		"threat": "多目标巡逻与持续输出场景",
		"strategy": "优先激活「回路共振」与实验性试制蓝图，最大化单位功耗出力。"
	}

static func score_for_wave(board: Circuit, profile_kind: String, hp_ratio: float) -> float:
	if board.verify_invariants() != "":
		return -1.0
	var base: float = board.evaluate_build_score()
	if base <= 0.0:
		return base
	var p: Dictionary = board.compile_plan()
	var mult := 1.0
	var has_seek := false
	var has_split := false
	for st in p.steps:
		if st is Dictionary:
			if st.op == "seek": has_seek = true
			elif st.op == "split": has_split = true
		elif st is String:
			if st in ["索敌", "索敌Ⅱ"]: has_seek = true
			elif st in ["分裂", "分裂Ⅱ"]: has_split = true
	match profile_kind:
		"boss":
			# Boss 战偏重单体持续火力、索敌绕柱、激光穿透与换弹流畅度
			if has_seek: mult += 0.14
			if p.laser: mult += 0.12
			if p.pierce > 0 or p.tone != "": mult += 0.08
			if float(p.reload) <= 1.25: mult += 0.06
			if p.get("focused", false): mult += 0.10
		"heavy":
			# 高压掩体波次偏重绕柱索敌、分裂分靶与爆炸破盾
			if has_split and has_seek: mult += 0.18
			if int(p.blast) > 0: mult += 0.12
			if p.pierce > 0 or p.laser: mult += 0.08
		"swarm":
			# 敌群清场偏重多路覆盖、命散、爆炸与分裂
			if has_split: mult += 0.12
			if p.armed: mult += 0.12
			if int(p.blast) > 0: mult += 0.10
			if p.rays.size() >= 3: mult += 0.08
	if hp_ratio < 0.45 and has_seek:
		# 低血量时优先索敌，让玩家专注躲弹幕走位
		mult += 0.10
	return base * mult

static func build_candidate(base_board: Circuit, g_order: Array, f_order: Array, custom_spec: Dictionary = {}) -> Circuit:
	var cand: Circuit = base_board.copy_board()
	cand.gun.fill("")
	cand.grid.fill("")
	cand.grid[0] = "枪械"
	cand.dirs = Circuit.INITIAL.duplicate()
	cand.boosted = [{}, {}]
	var route := [1, 2, 3, 7, 6, 5, 4, 8, 9, 10, 11]
	var slot_i := 0
	if not custom_spec.is_empty() and Pattern.validate(custom_spec) == "":
		if cand.install(route[slot_i], custom_spec) == "":
			slot_i += 1
	for gp in g_order:
		if cand.available(gp) > 0 and not cand.gun.has(gp):
			var base_s := (Circuit.GUN_PARTS.find(gp) / 3) * 3
			var empty_s: int = cand.gun.find("", base_s)
			if empty_s >= base_s and empty_s < base_s + 3:
				cand.equip(true, empty_s, gp)
	for fp in f_order:
		while slot_i < route.size() and cand.available(fp) > 0 and cand.grid.count(fp) < Circuit.MAX_SAME_MODULE:
			if not cand.equip(false, route[slot_i], fp):
				break
			slot_i += 1
	for up_part in ["分裂", "索敌", "加速"]:
		for s_idx in cand.grid.size():
			if cand.grid[s_idx] == up_part:
				cand.upgrade(false, s_idx)
	for s_idx in cand.gun.size():
		if cand.gun[s_idx] == "扩容":
			cand.upgrade(true, s_idx)
	return cand

static func format_summary(b: Circuit) -> String:
	var p: Dictionary = b.compile_plan()
	var head := "激光" if p.laser else "实弹"
	var g_tags := []
	for gp in ["扇射", "并排", "收束", "穿透", "速射", "慢射", "高速"]:
		if b.gun.has(gp):
			g_tags.append(gp)
	var f_tags := []
	for slot_idx in p.path:
		if slot_idx == 0:
			continue
		var nm: String = b.grid[slot_idx]
		if nm == Circuit.CUSTOM:
			nm = "「" + String(b.design.get("name", "试制")) + "」"
		elif b.upgraded(false, slot_idx):
			nm += "Ⅱ"
		f_tags.append(nm)
		if f_tags.size() >= 4:
			break
	var g_str := "+".join(g_tags.slice(0, 3)) if not g_tags.is_empty() else "基础枪管"
	var f_str := "→".join(f_tags) if not f_tags.is_empty() else "直出"
	var res_n: int = p.get("resonances", []).size()
	var res_str := (" · %d共振" % res_n) if res_n > 0 else ""
	return "%s(%s) | %s%s · %d/%dW" % [head, g_str, f_str, res_str, b.power(), b.limit()]

static func recommend(board: Circuit, next_wave: int, blueprints: Array = [], hp_ratio := 1.0) -> Dictionary:
	var prof := wave_profile(next_wave)
	var kind: String = prof.kind
	var cur_score := score_for_wave(board, kind, hp_ratio)
	var best_board: Circuit = board.copy_board()
	var best_score := cur_score

	var candidates: Array = []
	# 1. 全局理论高伤候选（含实验性蓝图）
	var pred_b: Circuit = board.copy_board()
	pred_b.predict_best(blueprints)
	candidates.append(pred_b)

	# 2. 波次特化模板候选（与已有蓝图组合评估）
	var specs: Array = [{}]
	if not board.design.is_empty() and Pattern.validate(board.design) == "":
		specs.append(board.design.duplicate(true))
	for bp in blueprints:
		if bp is Dictionary and Pattern.validate(bp) == "":
			specs.append(bp.duplicate(true))

	var g_templates := [
		["激光", "穿透", "扇射", "收束", "高速", "速射", "快换", "扩容", "尾弹", "首击"],
		["扇射", "并排", "收束", "速射", "穿透", "高速", "快换", "扩容", "尾弹", "首击"],
		["扇射", "慢射", "收束", "穿透", "高速", "首击", "尾弹", "扩容", "快换"]
	]
	var f_templates := [
		["分裂", "索敌", "加速", "爆炸", "重弹", "命散", "延时"],
		["分裂", "爆炸", "命散", "索敌", "加速", "重弹", "延时"],
		["加速", "爆炸", "重弹", "分裂", "索敌", "命散", "延时"]
	]
	for sp in specs:
		for gt in g_templates:
			for ft in f_templates:
				candidates.append(build_candidate(board, gt, ft, sp))

	for cand in candidates:
		var sc := score_for_wave(cand, kind, hp_ratio)
		if sc > best_score + 0.05:
			best_score = sc
			best_board = cand

	var lift_pct := 0
	if cur_score > 0.01:
		lift_pct = maxi(0, roundi((best_score - cur_score) / cur_score * 100.0))
	var bplan: Dictionary = best_board.compile_plan()
	var res_names := []
	for r in bplan.get("resonances", []):
		res_names.append(r.name)
	var custom_name := String(best_board.design.get("name", "")) if best_board.grid.has(Circuit.CUSTOM) else ""
	var strat: String = prof.strategy
	if hp_ratio < 0.45:
		strat = "护甲偏低：优先索敌/高爆发以减少暴露走位时间。" + strat
	elif custom_name != "":
		strat = "已自动纳入试制「%s」！" % custom_name + strat

	return {
		"wave_title": prof.title,
		"threat": prof.threat,
		"strategy": strat,
		"summary": format_summary(best_board),
		"current_score": snappedf(cur_score, 0.1),
		"best_score": snappedf(best_score, 0.1),
		"lift_pct": lift_pct,
		"power": best_board.power(),
		"limit": best_board.limit(),
		"resonances": res_names,
		"custom": custom_name,
		"snapshot": best_board.snapshot()
	}
