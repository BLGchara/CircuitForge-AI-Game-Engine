extends RefCounted

# 游戏内 AI 战术参谋（纯本地离线确定性智能推理，零外部依赖）：
# 根据即将到来的波次敌群/Boss 特性、地图掩体密度、玩家持有模块与试制蓝图，
# 结合事务安全不变量，给出波次特化的最优出装方案与可读战术解释。

const Circuit = preload("res://scripts/circuit.gd")
const Pattern = preload("res://scripts/pattern.gd")

const ShopRoom = preload("res://scripts/shop_room.gd")
const Roster = preload("res://scripts/roster.gd")

static func _is_boss_wave(wave: int, max_waves: int) -> bool:
	if wave > max_waves:
		return (wave - max_waves) % 5 == 0
	return Roster.is_campaign_boss_wave(wave, max_waves)

static func wave_profile(next_wave: int, max_waves := 7, boss_id := "overmind") -> Dictionary:
	if _is_boss_wave(next_wave, max_waves):
		var archetype: Dictionary = Roster.BOSS_ARCHETYPES.get(boss_id, Roster.BOSS_ARCHETYPES.overmind)
		return {
			"kind": "boss",
			"title": "第 %d 回合 · %s" % [next_wave, archetype.name],
			"threat": "%s · %s" % [archetype.name, archetype.tag],
			"strategy": archetype.strategy
		}
	if next_wave >= 3:
		return {
			"kind": "heavy",
			"title": "第 %d 回合 · 狙击重盾混编" % next_wave,
			"threat": "狙击棱镜预警 + 重盾子母弹 + 多掩体地形",
			"strategy": "建议「分裂 + 索敌」自动分靶绕柱，或装配爆炸/激光穿透快速拆掉狙击与重盾。"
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
	var has_seek := int(p.get("seek", 0)) > 0
	var has_split := false
	for st in p.steps:
		if st is Dictionary:
			if st.op == "seek": has_seek = true
			elif st.op == "split": has_split = true
		elif st is String:
			if st in ["索敌", "索敌Ⅱ"]: has_seek = true
			elif st in ["分裂", "分裂Ⅱ"]: has_split = true
	if profile_kind in ["boss", "heavy"]:
		mult += 0.08 * float(p.turn_level) + 0.04 * float(p.turn_boosted)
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
		# 生命与护甲的总耐久偏低时优先索敌，便于走位回甲。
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
		if cand.is_unlocked(gp) and cand.available(gp) > 0 and not cand.gun.has(gp):
			var base_s := (Circuit.GUN_PARTS.find(gp) / 3) * 3
			var empty_s: int = cand.gun.find("", base_s)
			if empty_s >= base_s and empty_s < base_s + 3:
				cand.equip(true, empty_s, gp)
	for fp in f_order:
		if not cand.is_unlocked(fp):
			continue
		while slot_i < route.size() and cand.available(fp) > 0 and cand.grid.count(fp) < Circuit.MAX_SAME_MODULE:
			if not cand.equip(false, route[slot_i], fp):
				break
			slot_i += 1
	for up_part in ["分裂", "链雷", "索敌", "反弹", "穿甲", "加速", "偏折"]:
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

static func recommend(board: Circuit, next_wave: int, blueprints: Array = [], hp_ratio := 1.0, max_waves := 7, boss_id := "overmind") -> Dictionary:
	var prof := wave_profile(next_wave, max_waves, boss_id)
	var kind: String = prof.kind
	var cur_score := score_for_wave(board, kind, hp_ratio)
	var best_board: Circuit = board.copy_board()
	var best_score := cur_score

	var candidates: Array = []
	# 1. 全局理论高伤候选（含实验性蓝图）
	var pred_b: Circuit = board.copy_board()
	pred_b.predict_best(blueprints, "burst", kind in ["boss", "heavy"])
	candidates.append(pred_b)

	# 2. 波次特化模板候选（与已有蓝图组合评估）
	var specs: Array = [{}]
	if not board.design.is_empty() and Pattern.validate(board.design) == "":
		specs.append(board.design.duplicate(true))
	for bp in blueprints:
		if bp is Dictionary and Pattern.validate(bp) == "":
			specs.append(bp.duplicate(true))

	var g_templates := [
		["穿透", "暴击", "扇射", "收束", "高速", "速射", "快换", "扩容", "尾弹", "首击"],
		["扇射", "并排", "收束", "速射", "暴击", "穿透", "高速", "快换", "扩容", "尾弹", "首击"],
		["扇射", "慢射", "收束", "暴击", "穿透", "高速", "首击", "尾弹", "扩容", "快换"]
	]
	var f_templates := [
		["分裂", "索敌", "链雷", "反弹", "穿甲", "加速", "爆炸", "重弹", "命散", "延时"],
		["分裂", "爆炸", "链雷", "命散", "穿甲", "索敌", "加速", "反弹", "重弹", "延时"],
		["加速", "爆炸", "穿甲", "重弹", "反弹", "分裂", "索敌", "链雷", "命散", "延时"]
	]
	if kind in ["boss", "heavy"]:
		f_templates.append(["偏折", "穿甲", "索敌", "分裂", "反弹", "加速"])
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
		strat = "总耐久偏低，优先索敌或高爆发，利用掩体争取回甲时间。" + strat
	elif custom_name != "":
		strat = "已自动纳入试制「%s」！" % custom_name + strat

	var rationale_parts: Array[String] = ["理论DPS(45%爆发+55%续航)"]
	if kind == "boss":
		rationale_parts.append("首领攻坚（偏折/穿甲/索敌）")
	elif kind == "heavy":
		rationale_parts.append("重盾权重(分裂索敌/穿甲爆炸)")
	elif kind == "swarm":
		rationale_parts.append("敌群权重(链雷/命散/范围爆)")
	if not res_names.is_empty():
		rationale_parts.append("触发「%s」" % "+".join(res_names.slice(0, 2)))
	if hp_ratio < 0.45:
		rationale_parts.append("低耐久+10%索敌")
	return {
		"wave_title": prof.title,
		"threat": prof.threat,
		"strategy": strat,
		"rationale": "依据：" + " × ".join(rationale_parts),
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

# 战后 AI 复盘分析报告：统计本局输出结构、沙盒执行效率，并生成 2 条可执行的下局构筑建议。
static func debrief(stats: Dictionary, board: Circuit, won: bool, wave: int, diff_level: int, max_waves := 7) -> Dictionary:
	var total_dmg: float = maxf(0.0, float(stats.get("total_damage", 0.0)))
	var run_t: float = maxf(1.0, float(stats.get("run_time", 1.0)))
	var avg_dps := total_dmg / run_t
	var l_dmg: float = float(stats.get("laser_damage", 0.0))
	var p_dmg: float = float(stats.get("proj_damage", 0.0))
	var s_dmg: float = float(stats.get("skill_damage", 0.0))
	var sum_src := maxf(1.0, l_dmg + p_dmg + s_dmg)
	var l_pct := roundi(l_dmg / sum_src * 100.0)
	var p_pct := roundi(p_dmg / sum_src * 100.0)
	var s_pct := maxi(0, 100 - l_pct - p_pct)

	var p: Dictionary = board.compile_plan()
	var res_n: int = p.get("resonances", []).size()
	var grade := "B"
	if won:
		if diff_level >= 4 or (diff_level >= 2 and avg_dps >= 32.0):
			grade = "S+"
		elif avg_dps >= 24.0 or res_n >= 2:
			grade = "S"
		else:
			grade = "A"
	elif wave >= 4:
		grade = "A"

	var insights: Array[String] = []
	if not won and _is_boss_wave(wave, max_waves):
		insights.append("首领弹幕密集，留好冲刺，利用掩体避开射线并抓住易伤窗口。")
	elif not won:
		insights.append("第 %d 回合失守：优先在整备页点击「4 目标智能预测」，并注意绕到棱镜护卫背后避开 60%% 减伤光盾。" % wave)
	else:
		insights.append("本局平均实战 DPS %.1f，成功突破 %d 档难度！下局可尝试更高难度或携带「双星超新星」冲击 S+。" % [avg_dps, diff_level])

	if res_n == 0:
		insights.append("电路尚未触发「回路共振」：搭配共生模块（如分裂+索敌、提速+爆炸）可额外获得 +22%~+48% 增伤。")
	elif int(stats.get("skills_used", 0)) < 2:
		insights.append("本局主动技使用偏少（%d 次）：战斗中多按 E / 右键释放角色专属技能，能显著拉高爆发与容错。" % int(stats.get("skills_used", 0)))
	elif int(stats.get("condensed", 0)) > 0:
		insights.append("触发过载合束 %d 次：超额分裂已自动浓缩为增伤并稳住帧率，实机模拟均值 %.2f ms/帧。" % [int(stats.get("condensed", 0)), float(stats.get("ema_ms", 0.0))])
	else:
		insights.append("已激活 %d 项回路共振，功耗利用 %d/%d W；可继续叠加同款模块（上限 3 枚）压榨极限伤害。" % [res_n, board.power(), board.limit()])

	return {
		"grade": grade,
		"avg_dps": snappedf(avg_dps, 0.1),
		"breakdown": "激光 %d%%  ·  实弹 %d%%  ·  主动技 %d%%  |  冲刺 %d 次 · 技能 %d 次" % [l_pct, p_pct, s_pct, int(stats.get("dashes_used", 0)), int(stats.get("skills_used", 0))],
		"sandbox_line": "沙盒均值 %.2f ms/帧 · 峰值 %.2f ms · 峰值弹/光 %d/%d · 熔断 %d 次" % [
			float(stats.get("ema_ms", 0.0)), float(stats.get("peak_ms", 0.0)),
			int(stats.get("peak_shots", 0)), int(stats.get("peak_beams", 0)), int(stats.get("throttle_trips", 0))
		],
		"insights": insights
	}

# 黑市商店 AI 导购参谋：结合当前持枪形态、库存共振缺口、血量与信用点，精准标注最具性价比的 1 件地面商品。
static func recommend_shop(board: Circuit, stock: Array, credits: int, hp_ratio: float, wave: int, blueprints: Array = [], current_hp := 0.0, current_armor := 0.0, max_hp := 0.0, wildcard_cores := 0) -> Dictionary:
	var best_idx := -1
	var best_score := -1.0
	var best_reason := ""
	var best_affordable := false
	var p: Dictionary = board.compile_plan()
	var has_split: bool = int(board.owned.get("分裂", 0)) > 0
	var has_seek: bool = int(board.owned.get("索敌", 0)) > 0
	var has_blast: bool = int(board.owned.get("爆炸", 0)) > 0
	var has_speed: bool = int(board.owned.get("加速", 0)) > 0
	for i in stock.size():
		var it: Dictionary = stock[i]
		if bool(it.get("sold", false)):
			continue
		if Roster.reward_cap_notice(board, blueprints, it, wildcard_cores).warn:
			continue
		if current_hp < ShopRoom.required_hp(it):
			continue
		if max_hp < ShopRoom.required_max_hp(it):
			continue
		var price: int = int(it.get("price", 999))
		var can_afford := credits >= price
		var k: String = String(it.get("kind", ""))
		if k == "blueprint" and it.has("recipe"):
			var rec_bp: Dictionary = it.recipe
			if wildcard_cores < int(rec_bp.get("wildcards", 0)):
				can_afford = false
			for mod_k in rec_bp.get("modules", {}):
				if int(board.owned.get(mod_k, 0)) < int(rec_bp.modules[mod_k]):
					can_afford = false
					break
		var score := 10.0
		var reason := "综合属性稳健提升。"
		match k:
			"wildcard_core":
				score = 84.0 if wildcard_cores < 3 else (58.0 if wildcard_cores < 6 else 10.0)
				reason = "紫色万能核心可替代 1–2 个独有效果，或 1:1 抵扣任意缺失普通模块（上限 6 枚）。"
			"hp_to_dmg":
				var after_dur := maxf(10.0, minf(current_hp, max_hp - 30.0)) + current_armor
				score = 90.0 if max_hp >= 75.0 else 58.0
				reason = "献祭 30 最大生命，每 10 总耐久 +5%% 伤害（上限 5 层），拿后预计增伤 %.1f%%。" % (after_dur * 0.5)
			"blood_pact":
				var remaining := current_hp - float(it.hp_cost)
				score = 74.0 if hp_ratio >= 0.85 and remaining >= max_hp * 0.5 else 18.0
				reason = "消耗 15 HP 换 +14%% 伤害、+1W，剩 %d HP。稳态需生命≥50%% 且护甲≥80%%。" % floori(remaining)
			"endless_core":
				score = 92.0
				reason = "持续提升伤害和生命上限，并立即回复 48 生命。"
			"armor_dmg":
				score = 88.0 if hp_ratio < 0.80 else 76.0
				reason = "最大护甲 +5，同时提升 8% 伤害。"
			"shield_cap":
				score = 88.0 if hp_ratio < 0.80 else 72.0
				reason = "最大护甲 +6，回甲等待缩短 0.45 秒，最短 1.6 秒。"
			"medkit":
				# 安全屋已经补甲，满甲可能掩盖生命缺口。
				if hp_ratio < 0.60 or current_hp < max_hp * 0.60:
					score = 96.0
					reason = "当前总耐久 %d%%，回复 22 生命，护甲上限 +4，伤害 +4%%。" % roundi(hp_ratio * 100.0)
				else:
					score = 26.0
					reason = "耐久充足，可先投资输出与电力强化。"
			"blueprint":
				score = 88.0 if can_afford and board.limit() >= 20 else 66.0
				reason = "材料齐备，合成后本局永久常驻复用！" if can_afford else "需先备齐对应普通模块或万能核心再合成。"
			"watts":
				var w_add := int(it.get("watts", 2))
				if w_add >= 6:
					score = 92.0
					reason = "金色稀品「纯电能」直接扩容 +%dW（当前 %d/%dW），轻松驾驭高瓦试制与重型回路！" % [w_add, board.power(), board.limit()]
				else:
					score = 82.0 if board.power() >= board.limit() - 2 else 68.0
					reason = "当前供电 %d/%dW，扩容 +%dW 能装入更多芯片！" % [board.power(), board.limit(), w_add]
			"dmg":
				score = 80.0
				reason = "星弧与主动技伤害 +%d%%。" % roundi(float(it.dmg_add) * 100.0)
			"rate":
				score = 78.0
				reason = "射速与激光蓄能速度 +%d%%，提高持续输出。" % roundi((float(it.rate_mult) - 1.0) * 100.0)
			"cd":
				score = 72.0
				reason = "同时缩短冲刺与主动技 15% 冷却，攻防循环更丝滑。"
			"flight_part":
				var fp: String = String(it.get("part", ""))
				var owned_n: int = int(board.owned.get(fp, 0))
				if owned_n >= Circuit.MAX_SAME_MODULE:
					score = 12.0
					reason = "该芯片库存已达单枪上限 3/3，不建议重复购入。"
				elif fp == "偏折" and wave >= 2:
					score = 86.0 if owned_n == 1 else 80.0
					reason = "偏折绕过正面盾，可与索敌合用。两枚常驻伤害 +18%，破盾 +55%。"
				elif fp == "分裂" and has_seek:
					score = 90.0
					reason = "与库存「索敌」直出【聚焦裂变 +28%】回路共振，强烈推荐！"
				elif fp == "索敌" and has_split:
					score = 89.0
					reason = "搭配现有「分裂」可立即激活【聚焦裂变 +28%】自动分靶绕柱！"
				elif fp == "爆炸" and has_speed:
					score = 84.0
					reason = "与「加速」触发【动能过载】爆裂范围 +35%、伤 +25%！"
				elif fp == "加速" and has_blast:
					score = 83.0
					reason = "与「爆炸」触发【动能过载】大幅提速并扩爆！"
				else:
					score = 62.0 - float(owned_n) * 10.0
					reason = "补齐弹道核心拼图「%s」，便于在左侧改装台搭出共振。" % fp
			"gun_part":
				var gp: String = String(it.get("part", ""))
				if int(board.owned.get(gp, 0)) >= 1:
					score = 18.0
					reason = "已持有该枪械配件，建议优先选购未解锁组件。"
				elif gp in ["暴击", "扇射", "穿透", "速射", "收束"]:
					score = 81.0
					reason = "核心整枪配件「%s」，可显著质变武器输出形态！" % gp
				else:
					score = 60.0
					reason = "新整枪配件「%s」，拓展星弧的改装选择。" % gp
		# 性价比微调 + 优先推荐当前买得起的商品
		var eff_score := score * (1.28 if can_afford else 0.52) - float(price) * 0.12 + float(wave) * 0.5
		if eff_score > best_score:
			best_score = eff_score
			best_idx = i
			best_reason = reason
			best_affordable = can_afford
	return {"index": best_idx, "reason": best_reason, "affordable": best_affordable}
