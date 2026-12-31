extends RefCounted
# 机师 A/B 主动技属性汇总、充能通知与技能释放/运行期推进（无状态委托模块）

const Circuit = preload("res://scripts/circuit.gd")
const Display = preload("res://scripts/instruments.gd")
const Sfx = preload("res://scripts/sfx.gd")
const ShopRoom = preload("res://scripts/shop_room.gd")
const TechTree = preload("res://scripts/tech_tree.gd")
static func weapon_skill_profile(host: Node2D) -> Dictionary:
	var rmod: Dictionary = host.resonance_mods()
	var ray_n: int = host.plan.rays.size() * (2 if host.plan.tone == "dual" else 1)
	var crit_p: float = float(host.plan.get("crit_chance", 0.0))
	var crit_avg: float = 1.0 + crit_p * 0.75
	var heavy_add = 0.0
	var split_mult = 1.0
	for st_item in host.plan.steps:
		if st_item is String:
			if st_item == "重弹":
				heavy_add += 3.0 * float(host.plan.get("ray_scale", 1.0))
			elif st_item == "分裂":
				split_mult *= 1.20
			elif st_item == "分裂Ⅱ":
				split_mult *= 1.40
		elif st_item is Dictionary and String(st_item.get("op", "")) == "split":
			split_mult *= maxf(1.0, float(int(st_item.get("count", 3))) * float(st_item.get("ratio", 0.4)))
	split_mult = minf(split_mult, 2.2)
	var eff_rate: float = maxf(0.5, host.fire_rate_bonus)
	var base_dps: float
	var ref_dps: float
	if host.plan.laser:
		base_dps = (float(host.plan.dps) + heavy_add * 1.6) * float(ray_n) * split_mult * crit_avg * eff_rate * float(rmod.dmg)
		ref_dps = 24.0
	else:
		var shot_d: float = (float(host.plan.damage) + heavy_add) * float(ray_n) * split_mult * crit_avg
		base_dps = (shot_d / maxf(0.12, float(host.plan.interval) / eff_rate)) * float(rmod.dmg)
		ref_dps = 35.0
	var ap: int = int(host.plan.get("armor_pierce", 0))
	var ch: int = int(host.plan.get("chain_lightning", 0))
	var bl: int = int(host.plan.blast)
	var rc: int = int(host.plan.get("ricochet", 0))
	var trait_bonus: float = 1.0 + 0.08 * float(mini(3, bl)) + 0.09 * float(mini(3, ch)) + (0.08 if bool(host.plan.armed) else 0.0) + 0.06 * float(mini(3, ap))
	var ratio: float = (base_dps / maxf(1.0, ref_dps)) * trait_bonus
	var counts: Dictionary = host.plan.get("stack_counts", {})
	var turn = mini(3, int(host.plan.get("turn_level", 0)))
	var upgraded_turns = int(host.plan.get("turn_boosted", 0))
	var seek = mini(2, int(host.plan.get("seek", 0)))
	var slow = mini(2, int(host.plan.get("slow_level", 0)))
	var splits = mini(2, int(counts.get("分裂", 0)))
	var turn_mult = Circuit.turn_base_damage_mult(turn, upgraded_turns)
	if host.plan.laser:
		ratio /= turn_mult # 光束 DPS 已乘偏折，技能统一在封顶前计算一次。
	var dmg_scale = snappedf(minf(1.85, pow(maxf(1.0, ratio), 0.42) * turn_mult), 0.01)
	var base_iv = 0.35 if host.board.model == 1 else 0.43
	var rate_scale = snappedf(clampf(eff_rate * base_iv / maxf(0.16, float(host.plan.interval)), 1.0, 1.45), 0.01)
	var base_range = (240.0 if host.board.model == 1 else Circuit.SPEED) * Circuit.LIFETIME * (Circuit.BEAM_SCALE if host.plan.laser else 1.0)
	var extra = maxf(0.0, float(host.plan.reach) / base_range - 1.0)
	var range_scale = snappedf(minf(1.48, 1.0 + 0.24 * extra + 0.06 * int(host.board.gun.has("高速"))
		+ 0.04 * int(counts.get("加速", 0)) + 0.05 * int(counts.get("延时", 0))), 0.01)
	crit_p = minf(0.25, crit_p * 0.65)
	ap = mini(3, ap)
	# 技能弹丸与斩击只继承武器纯数值加成（伤倍/频率/射程/弹数/暴击率/穿甲破防），严禁触发爆炸/链雷/反弹/减速/元素等芯片特效！
	var traits: Array[String] = []
	if crit_p > 0.0:
		traits.append("暴击%d%%" % roundi(crit_p * 100.0))
	if ap > 0:
		traits.append("穿甲%d" % ap)
	var sources: Array[String] = []
	var reach_parts: Array[String] = []
	var damage_parts: Array[String] = []
	for part in ["高速", "加速", "延时"]:
		if host.board.gun.has(part) or counts.has(part):
			reach_parts.append(part)
	if range_scale > 1.0:
		sources.append("%s → 射程 +%d%%" % ["/".join(reach_parts) if reach_parts else "武器射程", roundi((range_scale - 1.0) * 100)])
	for part in ["重弹", "分裂", "命散", "扇射", "并排", "慢射", "速射", "暴击", "穿甲", "链雷", "爆炸", "偏折"]:
		if host.board.gun.has(part) or counts.has(part):
			damage_parts.append(part)
	for resonance in host.plan.get("resonances", []):
		damage_parts.append(resonance.name)
	if dmg_scale > 1.0:
		sources.append("%s → 伤害 ×%.2f" % ["/".join(damage_parts) if damage_parts else "武器火力", dmg_scale])
	if rate_scale > 1.0:
		sources.append("%s → 频率 ×%.2f" % ["速射" if host.board.gun.has("速射") else "射速强化", rate_scale])
	if splits > 0 and host.char_data.id != "prism":
		sources.append("分裂 → %s +%d" % ["追猎针" if host.char_data.id == "vanguard" else "火花", splits])
	if not traits.is_empty():
		sources.append("数值继承 → " + "/".join(traits))
	var summary = {}
	for oc in [false, true]:
		summary["overcharge" if oc else "basic"] = _skill_tier(host, oc, host.effective_damage_mult() * dmg_scale, range_scale, splits)
	return {
		"range_scale":range_scale, "sources":sources, "skill_summary":summary,
		"slow_level":0, "seek_level":0, "turn_level":0, "turn_boosted":0, "split_bonus":splits,
		"dmg_scale": snappedf(dmg_scale, 0.01),
		"rate_scale": snappedf(rate_scale, 0.01),
		"crit_chance": crit_p,
		"armor_pierce": ap,
		"chain_lightning": 0,
		"blast": 0,
		"ricochet": 0,
		"traits_label": ((" · ".join(traits)) + "（仅数值加成 · 不触发特效）") if not traits.is_empty() else "纯武器数值加成（不触发芯片特效）"
	}

static func _skill_tier(host: Node2D, oc: bool, scale: float, reach: float, splits: int) -> Dictionary:
	var data = {}
	match host.char_data.id:
		"vanguard":
			data.count = 8 + splits if oc else 5 + mini(1, splits)
			data.damage = (13.0 if oc else 10.0) * scale
			data.range_px = 420.0 * reach
			data.size_text = "%d 枚追猎针" % data.count
		"prism":
			data.count = 2 if oc else 1
			data.damage = (11.5 if oc else 8.5) * scale
			data.range_px = 360.0 * reach
			data.aura = (62.0 if oc else 46.0) * lerpf(1.0, reach, 0.72)
			data.size_text = "%d 束 · 光环 %dpx" % [data.count, roundi(data.aura)]
		"striker":
			data.count = (7 if oc else 4) + splits
			data.damage = (52.0 if oc else 34.0) * scale
			data.step = 28.0 * lerpf(1.0, reach, 0.85)
			data.range_px = (9 if oc else 7) * data.step
			data.spark_damage = (10.0 if oc else 8.0) * scale
			data.spark_range = 180.0 * reach
			data.size_text = "火花 %d×%.1f / %dpx" % [data.count, data.spark_damage, roundi(data.spark_range)]
	data.text = "%.1f 伤 · %dpx · %s" % [data.damage, roundi(data.range_px), data.size_text]
	return data

static func _skill_shot(host: Node2D, sp: Dictionary, distance: float, life: float) -> Dictionary:
	# 技能弹丸仅继承数值属性（射程/穿甲/暴击率），绝不继承爆炸/链雷/反弹/元素/减速/偏折/武器外观等模块特效！
	return {"damage_src":"skill", "pure_skill":true, "shard":true, "life":life, "distance":distance,
		"armor_pierce":sp.armor_pierce, "crit_chance":sp.crit_chance}

static func active_skill_info(host: Node2D) -> Dictionary:
	var cid: String = String(host.char_data.get("id", "vanguard"))
	var br: String = String(host.tech_skill_branch.get(cid, "a"))
	var info: Dictionary = TechTree.SKILL_BRANCHES.get(cid, {}).get(br, {})
	if info.is_empty():
		return {"branch": "a", "name": String(host.char_data.get("skill_name", "主动技")), "role": "主动技", "short": "", "desc": String(host.char_data.get("skill_desc", ""))}
	var out = info.duplicate()
	out["branch"] = br
	return out

static func _skill_dome_bullet_mult(host: Node2D, pt: Vector2) -> float:
	for dm in host.skill_domes:
		if Vector2(dm.p).distance_to(pt) <= float(dm.radius):
			return 0.55
	return 1.0

static func advance_skill_effects(host: Node2D, dt: float) -> void:
	var in_safe = host.phase in ["hub", "shop"]
	var in_bench = host.phase == "intermission"
	# 1. 星织 B 分支「寒光折跃穹顶」：减速敌机 -42% + 易伤 + 周期破盾脉冲
	for i in range(host.skill_domes.size() - 1, -1, -1):
		var dm: Dictionary = host.skill_domes[i]
		dm.life = float(dm.life) - dt
		if float(dm.life) <= 0.0:
			host.skill_domes.remove_at(i)
			continue
		var dp: Vector2 = dm.p
		var dr: float = float(dm.radius)
		var dm_oc: bool = bool(dm.overcharged)
		dm.pulse_cd = float(dm.pulse_cd) - dt
		var do_pulse = float(dm.pulse_cd) <= 0.0
		if do_pulse:
			dm.pulse_cd = 0.46 if dm_oc else 0.60
			if host.ripples.size() < host.budget.effective_max_ripples():
				host.ripples.append({"p": dp, "life": 0.28, "max_life": 0.28, "radius": dr, "color": Display.EF_YELLOW if dm_oc else Display.CYAN})
			host.play_sfx("laser_hit", 1.15 if dm_oc else 1.02, 110)
		var sp: Dictionary = dm.profile
		if in_safe:
			if do_pulse and dp.distance_to(ShopRoom.DUMMY_POS) <= dr + ShopRoom.DUMMY_RADIUS:
				host.record_shop_dummy_hit(float(dm.dmg), ShopRoom.DUMMY_POS, true)
			continue
		for ei in range(host.enemies.size() - 1, -1, -1):
			var e_t: Dictionary = host.enemies[ei]
			if float(e_t.hp) <= 0.0:
				continue
			if dp.distance_to(Vector2(e_t.p)) <= dr + float(e_t.radius):
				host.apply_slow(e_t, 0.35, 0.58)
				e_t["vuln_t"] = maxf(float(e_t.get("vuln_t", 0.0)), 0.75)
				if do_pulse:
					var sh_m = 1.65 if (float(e_t.get("shield_hp", 0.0)) > 0.0 or e_t.has("shield_angle")) else 1.0
					host._damage_skill_target(ei, float(dm.dmg) * sh_m, dp, sp)
		if do_pulse and not in_bench:
			for pi in range(host.props.size() - 1, -1, -1):
				if dp.distance_to(Vector2(host.props[pi].p)) <= dr + float(host.props[pi].radius):
					host.damage_prop(pi, float(dm.dmg), host.props[pi].p, true)
	# 2. 绯刃 B 分支「绯月回旋斩」：原地清弹刃轮 + 多段环斩 + 击杀刷新冲刺与返还 1.5 格能量
	for i in range(host.skill_vortexes.size() - 1, -1, -1):
		var vx: Dictionary = host.skill_vortexes[i]
		vx.life = float(vx.life) - dt
		vx.angle = float(vx.angle) + dt * (11.5 if bool(vx.overcharged) else 9.5)
		var vr: float = float(vx.radius)
		if not host.enemy_shots.is_empty():
			for si in range(host.enemy_shots.size() - 1, -1, -1):
				if host.pilot.distance_to(Vector2(host.enemy_shots[si].p)) <= vr + float(host.enemy_shots[si].r):
					host._hit_sparks(host.enemy_shots[si].p, 2)
					host.enemy_shots.remove_at(si)
		vx.tick_cd = float(vx.tick_cd) - dt
		if float(vx.tick_cd) <= 0.0:
			vx.tick_cd = 0.22
			var sp_v: Dictionary = vx.profile
			if in_safe:
				if host.pilot.distance_to(ShopRoom.DUMMY_POS) <= vr + ShopRoom.DUMMY_RADIUS:
					host.record_shop_dummy_hit(float(vx.dmg), ShopRoom.DUMMY_POS, false)
			else:
				var kills_before = host.kills
				for ei in range(host.enemies.size() - 1, -1, -1):
					var ep: Vector2 = host.enemies[ei].p
					if float(host.enemies[ei].hp) > 0.0 and host.pilot.distance_to(ep) <= vr + float(host.enemies[ei].radius):
						host._damage_skill_target(ei, float(vx.dmg), host.pilot, sp_v, 0.55)
				if not bool(vx.refunded) and host.kills > kills_before:
					vx.refunded = true
					add_skill_energy(host, 1.2, true)
					host.dash_cd = 0.0
					host.spawn_popup(host.pilot, "✦ 绯月连斩 +1.2格 · 冲刺刷新!", Display.GOLD, 13)
				for pi in range(host.props.size() - 1, -1, -1):
					if host.pilot.distance_to(Vector2(host.props[pi].p)) <= vr + float(host.props[pi].radius):
						host.damage_prop(pi, float(vx.dmg), host.props[pi].p)
		if float(vx.life) <= 0.0:
			host.skill_vortexes.remove_at(i)

static func _notify_skill_ready(host: Node2D, tier := 2) -> void:
	host.skill_ready_tier = tier
	host.skill_ready_flash = 1.8 if tier >= 2 else 1.2
	host.play_sfx("buy", 1.38 if tier >= 2 else 1.12, 80)
	var color: Color = Display.GOLD if tier >= 2 else host.char_data.accent
	if host.ripples.size() < host.budget.effective_max_ripples():
		var life = 0.44 if tier >= 2 else 0.32
		host.ripples.append({"p": host.pilot, "life": life, "max_life": life, "radius": 58.0 if tier >= 2 else 42.0, "color": color})
	var pop_txt: String = "★ 满能超载 [E] (2/2)!" if tier >= 2 else "⚡ 技能可用 [E] (1/2)"
	host.spawn_popup(host.pilot + Vector2(0, -34), pop_txt, color, 13 if tier >= 2 else 12)

static func add_skill_energy(host: Node2D, delta: float, allow_notify := true) -> void:
	if delta <= 0.0:
		return
	var prev: float = host.skill_energy
	host.skill_energy = minf(host.SKILL_ENERGY_MAX, host.skill_energy + delta)
	if not allow_notify or host.phase != "combat":
		return
	# 一次充能跨过两档时只提示满能。
	if prev < host.SKILL_COST_OVERCHARGE - host.SKILL_EPSILON and host.skill_energy >= host.SKILL_COST_OVERCHARGE - host.SKILL_EPSILON:
		_notify_skill_ready(host, 2)
	elif prev < host.SKILL_COST_BASIC - host.SKILL_EPSILON and host.skill_energy >= host.SKILL_COST_BASIC - host.SKILL_EPSILON:
		_notify_skill_ready(host, 1)

static func trigger_skill(host: Node2D) -> bool:
	var in_safe = host.phase in ["hub", "shop"]
	var in_bench = host.phase == "intermission" and not host.inside
	if not (host.phase == "combat" or in_safe or in_bench) or (host.phase == "combat" and not host.tutorial_allows_combat_action("skill")) or host.skill_energy < host.SKILL_COST_BASIC - host.SKILL_EPSILON:
		return false
	var is_overcharged: bool = host.skill_energy >= host.SKILL_COST_OVERCHARGE - host.SKILL_EPSILON
	var cost: float = host.SKILL_COST_OVERCHARGE if is_overcharged else host.SKILL_COST_BASIC
	host.skill_energy = maxf(0.0, host.skill_energy - cost)
	host.skill_ready_flash = 0.0
	host.skill_ready_tier = 0
	host.last_skill_overcharged = is_overcharged
	if host.phase == "combat":
		host.skills_used += 1
		if is_overcharged:
			host.skill_overcharge_count += 1

	var cid: String = String(host.char_data.get("id", "vanguard"))
	var mastery: float = float(host.tech_skill_mastery.get(cid, 1.0))
	var sp: Dictionary = weapon_skill_profile(host)
	var s_dmg: float = float(sp.dmg_scale) * mastery
	var tier: Dictionary = sp.skill_summary.overcharge if is_overcharged else sp.skill_summary.basic
	var dir = host.aim.normalized()
	if dir.is_zero_approx():
		dir = Vector2.RIGHT
	if cid == "vanguard":
		var is_b_van = String(host.tech_skill_branch.get("vanguard", "a")) == "b"
		if is_b_van:
			# 零式 · B「离子力场盾」（清弹反制态：湮灭范围内敌弹 + 震退敌机 + 瞬回护甲 + 纯技能离子震荡波）
			var pulse_r = 165.0 if is_overcharged else 125.0
			var cleared = 0
			for si in range(host.enemy_shots.size() - 1, -1, -1):
				if host.pilot.distance_to(Vector2(host.enemy_shots[si].p)) <= pulse_r + float(host.enemy_shots[si].r):
					host._hit_sparks(host.enemy_shots[si].p, 2)
					host.enemy_shots.remove_at(si)
					cleared += 1
			var arm_gain = 16.0 if is_overcharged else 10.0
			host.player_armor = minf(host.player_max_armor, host.player_armor + arm_gain)
			var push_dmg: float = tier.damage * 1.85 * mastery
			if in_safe and host.pilot.distance_to(ShopRoom.DUMMY_POS) <= pulse_r + ShopRoom.DUMMY_RADIUS:
				var d_away: Vector2 = host.pilot.direction_to(ShopRoom.DUMMY_POS)
				if d_away.is_zero_approx():
					d_away = Vector2.LEFT
				host.shop_dummy_jolt = d_away * (16.0 if is_overcharged else 12.0)
				host.record_shop_dummy_hit(push_dmg, ShopRoom.DUMMY_POS, false)
			for ei in range(host.enemies.size() - 1, -1, -1):
				var ep: Vector2 = host.enemies[ei].p
				if float(host.enemies[ei].hp) > 0.0 and host.pilot.distance_to(ep) <= pulse_r + float(host.enemies[ei].radius):
					if String(host.enemies[ei].kind) not in ["boss", "commander", "chrono_anchor"]:
						var away = host.pilot.direction_to(ep)
						if away.is_zero_approx():
							away = Vector2.RIGHT
						host.apply_enemy_knockback(host.enemies[ei], away, 92.0 if is_overcharged else 68.0, 0.30 if is_overcharged else 0.28, Display.EF_YELLOW if is_overcharged else Display.CYAN)
					host._damage_skill_target(ei, push_dmg, host.pilot, sp, 0.70)
			var wave_n = 14 if is_overcharged else 8
			var wave_spec = _skill_shot(host, sp, (200.0 if is_overcharged else 155.0) * sp.range_scale, 0.44 * sp.range_scale)
			for k in wave_n:
				var wd = Vector2.from_angle(dir.angle() + TAU * float(k) / float(wave_n))
				host.launch(host.pilot + wd * 18.0, wd * 430.0, wave_spec, tier.damage * 0.85 * mastery)
			if host.ripples.size() < host.budget.effective_max_ripples():
				host.ripples.append({"p": host.pilot, "life": 0.40, "max_life": 0.40, "radius": pulse_r, "color": Display.EF_YELLOW if is_overcharged else Display.CYAN})
				host.ripples.append({"p": host.pilot, "life": 0.28, "max_life": 0.28, "radius": pulse_r * 0.65, "color": Display.MINT})
			host.play_sfx(Sfx.skill_sfx_for_hero(cid), 1.04 if is_overcharged else 1.0, 60)
			host.spawn_popup(host.pilot + Vector2(0, -18), "+%d 护甲 · 清弹 %d" % [roundi(arm_gain), cleared], Display.CYAN, 12)
			host.announce("✦ 离子力场盾%s！清弹 %d · 护甲 +%d · 震退反击！" % [" [2/2]" if is_overcharged else " [1/2]", cleared, roundi(arm_gain)], 1.6)
		else:
			# 零式 · A「相位过载」（机动爆发态：瞬满弹匣 + 射速/移速飙升 + 纯能量追猎针）
			host.ammo = host.plan.capacity
			host.reload_left = 0.0
			host.fuel_used = 0.0
			host.overdrive_t = minf(4.0, 3.2 + (s_dmg - 1.0) * 0.90) if is_overcharged else minf(2.8, 2.2 + (s_dmg - 1.0) * 0.70)
			var needle_spec = _skill_shot(host, sp, tier.range_px, 0.90 * sp.range_scale)
			needle_spec.seek = 1
			var total_needles: int = int(tier.count)
			var fans = 2 if is_overcharged else 1
			for fan in fans:
				var per_fan = ceili(float(total_needles - fan) / fans)
				var side = float(fan * 2 - 1) if is_overcharged else 0.0
				var origin = host.pilot + dir.orthogonal() * side * 8.0
				for k in per_fan:
					var needle_dir = dir.rotated((k - (per_fan - 1) * 0.5) * 0.20 - side * 0.055)
					host.launch(origin + needle_dir * 20.0, needle_dir * (420.0 / 0.90), needle_spec, tier.damage * mastery)
			if host.ripples.size() < host.budget.effective_max_ripples():
				host.ripples.append({"p": host.pilot, "life": 0.35, "max_life": 0.35, "radius": 86.0 if is_overcharged else 58.0,
					"color": Display.GOLD if is_overcharged else Display.MINT})
			host.play_sfx(Sfx.skill_sfx_for_hero(cid), 1.04 if is_overcharged else 1.0, 60)
			if is_overcharged:
				host.announce("★ 超载·相位风暴 [2/2]！%.1fs 极限爆发 · %d 发追猎针 ×%.2f 伤！" % [host.overdrive_t, total_needles, s_dmg], 1.7)
			else:
				host.announce("✦ 相位过载 [1/2]！%.1fs 速射爆发 · 武器赋能 ×%.2f 伤" % [host.overdrive_t, s_dmg], 1.7)
	elif cid == "prism":
		var is_b_prism = String(host.tech_skill_branch.get("prism", "a")) == "b"
		var deploy_p = host.push_out_of_obstacles(host.pilot + dir * (132.0 if is_b_prism else 108.0), 22.0)
		if is_b_prism:
			# 星织 · B「寒光折跃穹顶」（广域控场态：大范围减速敌机 -42%、缓速敌弹 -45%、易伤 + 周期破盾脉冲）
			var d_life = minf(6.2, 5.6 + (s_dmg - 1.0) * 0.6) if is_overcharged else minf(4.8, 4.2 + (s_dmg - 1.0) * 0.5)
			var d_rad = 132.0 if is_overcharged else 98.0
			host.skill_domes.append({"p": deploy_p, "radius": d_rad, "life": d_life, "max_life": d_life,
				"pulse_cd": 0.10, "overcharged": is_overcharged, "profile": sp, "dmg": tier.damage * 0.95 * mastery})
			if host.skill_domes.size() > 1:
				host.skill_domes.pop_front()
			if host.ripples.size() < host.budget.effective_max_ripples():
				host.ripples.append({"p": deploy_p, "life": 0.36, "max_life": 0.36, "radius": d_rad, "color": Display.EF_YELLOW if is_overcharged else Display.CYAN})
			host.play_sfx(Sfx.skill_sfx_for_hero(cid), 1.04 if is_overcharged else 1.0, 60)
			host.announce("❄ 寒光折跃穹顶%s！敌机 −42%% / 敌弹 −45%% 减速 + 周期破盾脉冲！" % (" [2/2]" if is_overcharged else " [1/2]"), 1.7)
		else:
			# 星织 · A「全息折光塔」（炮台增幅态：自动锁射光束 + 友方增伤光环）
			var py_life = minf(6.0, 5.0 + (s_dmg - 1.0) * 1.15) if is_overcharged else minf(4.6, 3.8 + (s_dmg - 1.0) * 0.90)
			host.pylons.append({"p": deploy_p, "life": py_life, "max_life": py_life,
				"range":tier.range_px, "buff_radius":tier.aura, "profile":sp, "mastery": mastery,
				"fire_cd": 0.10 if is_overcharged else 0.15, "overcharged": is_overcharged, "frost_breaker": false})
			if host.pylons.size() > 1:
				host.pylons.pop_front()
			if host.ripples.size() < host.budget.effective_max_ripples():
				host.ripples.append({"p": deploy_p, "life": 0.32, "max_life": 0.32, "radius": 72.0 if is_overcharged else 52.0,
					"color": Display.GOLD if is_overcharged else Display.IRIS})
			host.play_sfx(Sfx.skill_sfx_for_hero(cid), 1.04 if is_overcharged else 1.0, 60)
			if is_overcharged:
				host.announce("★ 超载·双束折光圣塔 [2/2]！双目标锁射 · 武器赋能 ×%.2f 伤！" % s_dmg, 1.7)
			else:
				host.announce("✦ 全息折光塔 [1/2]！武器赋能 ×%.2f 伤 · ×%.2f 频！" % [s_dmg, float(sp.rate_scale)], 1.7)
	else:
		var is_b_striker = String(host.tech_skill_branch.get("striker", "a")) == "b"
		if is_b_striker:
			# 绯刃 · B「绯月回旋斩」（原地清弹旋风：安全不撞弹幕 + 劈碎近身敌弹 + 多段环斩 + 击杀刷新冲刺与返能）
			var v_life = 1.30 if is_overcharged else 0.90
			var v_rad = 162.0 if is_overcharged else 124.0
			host.invuln = maxf(host.invuln, 0.55 if is_overcharged else 0.38)
			host.skill_vortexes.append({"radius": v_rad, "life": v_life, "max_life": v_life,
				"tick_cd": 0.0, "overcharged": is_overcharged, "profile": sp,
				"dmg": tier.damage * 0.48 * mastery, "angle": dir.angle(), "refunded": false})
			if host.skill_vortexes.size() > 1:
				host.skill_vortexes.pop_front()
			advance_skill_effects(host, 0.001)
			host.add_blast_shake(0.14)
			host.play_sfx(Sfx.skill_sfx_for_hero(cid), 1.05 if is_overcharged else 1.0, 60)
			if host.ripples.size() < host.budget.effective_max_ripples():
				host.ripples.append({"p": host.pilot, "life": 0.34, "max_life": 0.34, "radius": v_rad, "color": Display.EF_YELLOW if is_overcharged else Display.RED})
			host.announce("✦ 绯月回旋斩%s！原地清弹旋风 · 斩杀刷新冲刺并返能！" % (" [2/2]" if is_overcharged else " [1/2]"), 1.6)
		else:
			# 绯刃 · A「绯红闪刃」（高速无敌直线突进穿斩 + 落点纯技能火花环）
			var start_p = host.pilot
			var cur_p = host.pilot
			var steps = 9 if is_overcharged else 7
			for _step in steps:
				cur_p = host.push_out_of_obstacles(cur_p + dir * float(tier.step), 18.0)
				if _step % 2 == 0:
					host.dash_ghosts.append({"p": cur_p, "angle": dir.angle(), "life": 0.28, "max_life": 0.28})
			host.pilot = cur_p
			host.invuln = maxf(host.invuln, 0.44 if is_overcharged else 0.30)
			host.slash_trails.append({"a": start_p, "b": host.pilot, "life": 0.32, "max_life": 0.32, "overcharged": is_overcharged})
			var slash_dmg: float = tier.damage * mastery
			var corridor = 48.0 if is_overcharged else 38.0
			if in_safe:
				var cl_d = Geometry2D.get_closest_point_to_segment(ShopRoom.DUMMY_POS, start_p, host.pilot)
				if ShopRoom.DUMMY_POS.distance_to(cl_d) <= ShopRoom.DUMMY_RADIUS + corridor:
					host.record_shop_dummy_hit(slash_dmg, ShopRoom.DUMMY_POS, false)
			for ei in range(host.enemies.size() - 1, -1, -1):
				var ep: Vector2 = host.enemies[ei].p
				var closest = Geometry2D.get_closest_point_to_segment(ep, start_p, host.pilot)
				if ep.distance_to(closest) <= float(host.enemies[ei].radius) + corridor:
					host._damage_skill_target(ei, slash_dmg, start_p, sp, 0.65)
			for pi in range(host.props.size() - 1, -1, -1):
				var prp: Vector2 = host.props[pi].p
				var clp = Geometry2D.get_closest_point_to_segment(prp, start_p, host.pilot)
				if prp.distance_to(clp) <= float(host.props[pi].radius) + corridor:
					host.damage_prop(pi, slash_dmg, clp)
			var spark_spec = _skill_shot(host, sp, tier.spark_range, 0.65 * sp.range_scale)
			var spark_count: int = tier.count
			var spark_dmg: float = tier.spark_damage * mastery
			for k in spark_count:
				var ang = dir.angle() + TAU * float(k) / float(spark_count)
				host.launch(host.pilot, Vector2.from_angle(ang) * (Circuit.SPEED * 1.45), spark_spec, spark_dmg)
			host.add_blast_shake(0.16)
			host.play_sfx(Sfx.skill_sfx_for_hero(cid), 1.05 if is_overcharged else 1.0, 60)
			if is_overcharged:
				if host.ripples.size() < host.budget.effective_max_ripples():
					host.ripples.append({"p": host.pilot, "life": 0.32, "max_life": 0.32, "radius": 86.0, "color": Display.GOLD})
				host.announce("★ 超载·绯红极意闪刃 [2/2]！高伤长距斩击 ×%.2f 伤！" % s_dmg, 1.5)
			else:
				host.announce("✦ 绯红闪刃 [1/2]！武器赋能 ×%.2f 伤！" % s_dmg, 1.5)
	return true
