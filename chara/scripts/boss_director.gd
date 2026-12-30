extends RefCounted
# 七大首领机动 AI、招式调度、三大铺屏泰坦失衡击破条与首领危害区（无状态委托模块）

const Display = preload("res://scripts/instruments.gd")
static func _clear_boss_effects(host: Node2D) -> void:
	host.boss_hazards.clear()
	host._lava_tick = 0.0
	host._frozen_t = 0.0
	for i in range(host.mirrors.size() - 1, -1, -1):
		if host.mirrors[i].has("ttl"):
			host.mirrors.remove_at(i)

static func _boss_dead(host: Node2D, e: Dictionary) -> void:
	_clear_boss_effects(host)
	for node in host.enemies:
		if node.get("owner_id", -1) == e.id:
			node.hp = 0.0
	for shot in host.enemy_shots:
		if shot.get("lava", false):
			shot.lava = false
	# 无尽模式每击破 1 位终极首领，自动授予独立乘区「无尽超限跃升」与 +2W 供电，支撑冲刺 W30-W40 高层！
	if host.endless_mode and host.is_boss_wave(host.wave) and host.phase == "combat":
		host.endless_overclock_stacks += 1
		host.endless_overclock_mult *= 1.18
		host.bonus_watts += 2
		host.board.bonus_watts = host.bonus_watts
		host.record_buff("endless_overclock", "无尽超限跃升", "无尽里程碑", Display.EF_YELLOW, {"endless_oc_pct": 18.0, "watts": 2})
		host.spawn_popup(host.pilot + Vector2(0, -34), "⚡ 无尽超限 ×1.18 独立伤 · +2W!", Display.EF_YELLOW, 15)
		host.announce("⚡ 无尽首领击破！获得独立超限增伤 ×1.18 与 +2W 供电（累计 ×%.2f）" % host.endless_overclock_mult, 2.8)

static func _prism_nodes(host: Node2D, e: Dictionary) -> Array:
	var nodes = []
	for node in host.enemies:
		if node.kind == "prism_node" and node.hp > 0 and node.owner_id == e.id:
			nodes.append(node)
	return nodes

static func _hive_guards(host: Node2D, e: Dictionary) -> Array:
	var guards = []
	for g in host.enemies:
		if g.kind == "hive_guard" and float(g.hp) > 0.0 and int(g.get("owner_id", -1)) == int(e.id):
			guards.append(g)
	return guards

static func _chrono_anchors(host: Node2D, e: Dictionary) -> Array:
	var anchors = []
	for a in host.enemies:
		if a.kind == "chrono_anchor" and float(a.hp) > 0.0 and int(a.get("owner_id", -1)) == int(e.id):
			anchors.append(a)
	return anchors

static func _titan_hull_rect(host: Node2D, e: Dictionary) -> Rect2:
	if String(e.get("kind", "")) != "boss" or not bool(e.get("titan", false)):
		return Rect2()
	match String(e.get("boss_id", "")):
		"hive_sovereign":
			return Rect2(float(e.p.x) - 34.0, host.FIELD.position.y + 22.0, 120.0, host.FIELD.size.y - 44.0)
		"starfall_seraph":
			return Rect2(host.FIELD.position.x + 84.0, host.FIELD.position.y + 66.0, host.FIELD.size.x - 168.0, 92.0)
		"chrono_monolith":
			return Rect2(float(e.p.x) - 34.0, host.FIELD.position.y + 26.0, 120.0, host.FIELD.size.y - 52.0)
	return Rect2()

static func _push_out_of_titan_hulls(host: Node2D, p: Vector2, rad: float) -> Vector2:
	var res = p
	for e in host.enemies:
		if float(e.hp) <= 0.0 or not bool(e.get("titan", false)):
			continue
		var hr = _titan_hull_rect(host, e)
		if hr.size.x <= 0.0:
			continue
		var closest = Vector2(clampf(res.x, hr.position.x, hr.end.x), clampf(res.y, hr.position.y, hr.end.y))
		var diff = res - closest
		var d2 = diff.length_squared()
		if d2 < rad * rad:
			if d2 > 0.0001:
				res = closest + diff.normalized() * rad
			else:
				if String(e.get("boss_id", "")) == "starfall_seraph":
					res.y = hr.end.y + rad
				else:
					res.x = hr.position.x - rad
	return res.clamp(host.FIELD.position + Vector2.ONE * rad, host.FIELD.end - Vector2.ONE * rad)

static func _hive_ports(host: Node2D, e: Dictionary) -> Array[Vector2]:
	var mid_y = host.FIELD.get_center().y
	var px = float(e.p.x) - 36.0
	return [Vector2(px, mid_y - 204.0), Vector2(px, mid_y - 92.0), Vector2(px, mid_y + 92.0), Vector2(px, mid_y + 204.0)]

static func _seraph_emitters(host: Node2D, e: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for pair in [[-360.0, 18.0], [-245.0, 28.0], [-130.0, 34.0], [130.0, 34.0], [245.0, 28.0], [360.0, 18.0]]:
		var gx = clampf(float(e.p.x) + float(pair[0]), host.FIELD.position.x + 68.0, host.FIELD.end.x - 68.0)
		out.append(Vector2(gx, float(e.p.y) + float(pair[1])))
	return out

static func _chrono_pylons(host: Node2D, e: Dictionary) -> Array[Vector2]:
	var mid_y = host.FIELD.get_center().y
	var px = float(e.p.x) - 24.0
	return [Vector2(px, mid_y - 196.0), Vector2(px, mid_y + 196.0)]

static func _add_titan_break(host: Node2D, e: Dictionary, amount: float, pop_pt := Vector2.ZERO) -> void:
	if not bool(e.get("titan", false)) or float(e.hp) <= 0.0 or amount <= 0.0:
		return
	if float(e.get("break_t", 0.0)) > 0.0 or float(e.get("break_immune_t", 0.0)) > 0.0:
		return
	var bmax: float = maxf(1.0, float(e.get("break_max", 100.0)))
	e.break_val = minf(bmax, float(e.get("break_val", 0.0)) + amount)
	if float(e.break_val) >= bmax - 0.001:
		_trigger_titan_break(host, e)

static func _trigger_titan_break(host: Node2D, e: Dictionary) -> void:
	var is_deep = int(e.get("mech_streak", 0)) >= 2
	var dur = 6.0 if is_deep else 4.5
	e.break_t = dur
	e.break_dur = dur
	e.break_val = float(e.get("break_max", 100.0))
	e.break_dmg_taken = 0.0
	e.break_rebooted = false
	e.break_deep = is_deep
	e.break_count = int(e.get("break_count", 0)) + 1
	e.mech_streak = 0
	e.telegraph = 0.0
	e.seraph_over_t = 0.0
	e.seraph_over_nodes = []
	# 击破瞬间清除高危激光预警，并消散机师贴脸敌弹、缓速近身弹幕，创造安全冲锋爆发窗
	for hi in range(host.boss_hazards.size() - 1, -1, -1):
		if String(host.boss_hazards[hi].get("kind", "")) in ["prism_fan", "molten_cross"]:
			host.boss_hazards.remove_at(hi)
	for si in range(host.enemy_shots.size() - 1, -1, -1):
		var d_p = host.pilot.distance_to(Vector2(host.enemy_shots[si].p))
		if d_p <= 115.0:
			host._hit_sparks(host.enemy_shots[si].p, 2)
			host.enemy_shots.remove_at(si)
		elif d_p <= 280.0:
			host.enemy_shots[si].v = Vector2(host.enemy_shots[si].v) * 0.45
	host.hitstop_t = maxf(host.hitstop_t, 0.075)
	host.add_blast_shake(0.28)
	_shock(host, e.p, 320.0, Display.EF_YELLOW)
	host.spawn_impact_slash(e.p, Display.EF_YELLOW, 88.0)
	var tag = "⚡ 深度击破 6.0s! +50%" if is_deep else "⚡ 过载击破 4.5s! +50%"
	host.spawn_popup(Vector2(minf(float(e.p.x), host.FIELD.end.x - 175.0), float(e.p.y) - 34.0), tag, Display.EF_YELLOW, 16)
	host.announce("✦ %s 进入%s（%.1f 秒停火 · 易伤 +50%%）！" % [String(e.boss_name), "「深度击破瘫痪」" if is_deep else "「过载击破瘫痪」", dur], 2.5)
	host.play_sfx("blast", 0.72, 90)
	host.play_sfx("fusion", 1.15, 90)

static func _seraph_spawn_over_nodes(host: Node2D, e: Dictionary) -> void:
	if float(e.get("break_t", 0.0)) > 0.0 or float(e.get("break_immune_t", 0.0)) > 0.0:
		return
	var pairs = [[0, 5], [1, 4], [2, 3]]
	var p_idx: int = int(e.get("seraph_over_pair", 0)) % pairs.size()
	e.seraph_over_pair = p_idx + 1
	var pair_a: Array = pairs[p_idx]
	var depth = mini(host.wave, host.campaign_max_waves())
	var endless_n = maxi(0, host.wave - depth)
	var diff_hp = lerpf(1.0, float(host.diff_data.enemy_hp_mult), host.diff_wave_ramp(host.wave))
	var node_hp = roundf(155.0 * diff_hp * (1.0 + maxf(0.0, float(depth - 4) * 0.14)) * pow(1.09, endless_n) * pow(1.18, float(host.endless_tier())))
	var nodes: Array = []
	var ems = _seraph_emitters(host, e)
	for raw_i in pair_a:
		var ni: int = int(raw_i)
		nodes.append({"idx": ni, "hp": node_hp, "max_hp": node_hp, "alive": true, "flash": 0.0})
		if ni >= 0 and ni < ems.size() and host.ripples.size() < host.budget.effective_max_ripples():
			host.ripples.append({"p": ems[ni], "life": 0.36, "max_life": 0.36, "radius": 44.0, "color": Display.EF_YELLOW})
	e.seraph_over_nodes = nodes
	e.seraph_over_t = 4.5
	host.play_sfx("ui", 1.28, 80)

static func _hit_seraph_over_node(host: Node2D, e: Dictionary, node: Dictionary, dmg: float, hit_pt: Vector2, src: String) -> void:
	if not bool(node.get("alive", false)) or dmg <= 0.0:
		return
	node.hp = maxf(0.0, float(node.hp) - dmg)
	node.flash = 0.08
	host.total_damage += dmg
	if src == "laser": host.laser_damage += dmg
	elif src == "skill": host.skill_damage += dmg
	else: host.proj_damage += dmg
	if dmg >= (4.0 if src == "laser" else 2.0):
		host.spawn_popup(hit_pt, "核−%.0f" % dmg, Display.EF_YELLOW, 12)
	if float(node.hp) <= 0.001:
		node.alive = false
		node.hp = 0.0
		_shock(host, hit_pt, 125.0, Display.EF_YELLOW)
		host.spawn_impact_slash(hit_pt, Display.EF_YELLOW, 38.0)
		host.play_sfx("blast", 1.15, 70)
		var alive_left = 0
		for nd in e.get("seraph_over_nodes", []):
			if bool(nd.get("alive", false)):
				alive_left += 1
		if alive_left == 0:
			e.mech_streak = int(e.get("mech_streak", 0)) + 1
			e.seraph_over_t = 0.0
			host.spawn_popup(hit_pt, "✦ 翼核双破 +30 失衡!", Display.EF_YELLOW, 14)
		else:
			host.spawn_popup(hit_pt, "✦ 翼核击爆 +30 失衡!", Display.GOLD, 13)
		_add_titan_break(host, e, 30.0, hit_pt)

static func _spawn_hive_guards(host: Node2D, e: Dictionary, want_add: int) -> void:
	var cur = _hive_guards(host, e).size()
	if cur > 0:
		e.mech_streak = 0
	var room = maxi(0, 4 - cur)
	var cnt = mini(want_add, room)
	if cnt <= 0:
		return
	var mid_y = host.FIELD.get_center().y
	for k in cnt:
		# 护卫直接从右侧母舰上下两座机库闸门弹射起飞！
		var side = -1.0 if ((cur + k) % 2 == 0) else 1.0
		var bay_p = Vector2(float(e.p.x) - 74.0, mid_y + side * (168.0 + float(k / 2) * 32.0))
		var pos = host.push_out_of_obstacles(bay_p, 22.0)
		var g = host.make_enemy("hive_guard", pos)
		g["owner_id"] = e.id
		host.enemies.append(g)
		if host.ripples.size() < host.budget.effective_max_ripples():
			host.ripples.append({"p": pos, "life": 0.34, "max_life": 0.34, "radius": 44.0, "color": Display.GOLD})
	host.announce("🐝 蜂巢母舰开启机库放出 %d 台蜂巢护卫！清光前母舰减伤 70%%！" % cnt, 2.2)
	host.play_sfx("skill_cast", 0.85, 120)

static func _spawn_chrono_anchors(host: Node2D, e: Dictionary) -> void:
	var cur = _chrono_anchors(host, e).size()
	if cur > 0:
		e.mech_streak = 0
	var need = maxi(0, 2 - cur)
	for k in need:
		var side = -1.0 if (cur + k) % 2 == 0 else 1.0
		var ap = host.push_out_of_obstacles(Vector2(float(e.p.x) - 210.0, host.FIELD.get_center().y + side * 158.0), 24.0)
		var anc = host.make_enemy("chrono_anchor", ap)
		anc["owner_id"] = e.id
		host.enemies.append(anc)
		if host.ripples.size() < host.budget.effective_max_ripples():
			host.ripples.append({"p": ap, "life": 0.36, "max_life": 0.36, "radius": 48.0, "color": Display.CYAN})

static func _restore_nodes(host: Node2D, e: Dictionary) -> void:
	var active = _prism_nodes(host, e)
	for i in range(active.size(), 2):
		var node = host.make_enemy("prism_node", e.p)
		node.owner_id = e.id
		node.orbit_angle = 0.0 if active.is_empty() else float(active[0].orbit_angle) + PI
		node.radius = 17.0
		node.hp = roundf(e.max_hp * 0.14)
		node.max_hp = node.hp
		node.p = host.push_out_of_obstacles(e.p + Vector2.from_angle(node.orbit_angle) * 98.0, node.radius)
		host.enemies.append(node)
		active.append(node)
	e.nodes_started = true
	e.node_cd = 0.0

static func _shock(host: Node2D, p: Vector2, radius: float, color: Color) -> void:
	host.budget.push_ripple(host.ripples, host.budget.effective_max_ripples(), {"p":p, "life":0.38, "max_life":0.38, "radius":radius, "color":color}, true)
	host.add_shake(0.18)

static func _phase_shift(host: Node2D, e: Dictionary) -> void:
	e.phase2 = true
	e.phase_invuln = 1.0
	e.shield_max = roundf(e.max_hp * (0.28 if host.endless_mode or host.diff_data.level >= 5 else 0.18))
	e.shield_hp = e.shield_max
	host.enemy_shots.clear()
	e.telegraph = 0.0
	e.fire_cd = 1.0
	_shock(host, e.p, 280.0, e.boss_accent)
	host.announce("主脑相位转场 · 1 秒无敌，过载盾启动！", 2.0)
	for i in 2:
		host.queue_portal("scout", host.free_spawn_pos(host.FIELD.get_center().x, host.FIELD.end.x - 90, 22.0), 0.9)

static func _break_armor(host: Node2D, e: Dictionary) -> void:
	e.armor_layers -= 1
	e.fire_boost = 1.0 + 0.12 * (e.armor_layers_max - e.armor_layers)
	e.armor_cd = 3.5 if e.armor_layers > 0 else 0.0
	_shock(host, e.p, 205.0, e.boss_accent)
	if host.pilot.distance_to(e.p) <= 205.0:
		host.pilot = host.push_out_of_obstacles(host.pilot + Vector2(e.p).direction_to(host.pilot) * 26.0, 18.0)

static func _cryo_hit(host: Node2D, e: Dictionary, dealt: float) -> void:
	while e.cryo_marks < 2 and e.hp <= e.max_hp * (0.70 if e.cryo_marks == 0 else 0.35):
		e.cryo_marks += 1
		_shock(host, e.p, 310.0, e.boss_accent)
		for side in [-1, 1]:
			var p: Vector2 = host.pilot + Vector2.from_angle(e.ai_t + e.cryo_marks * 1.5) * (side * 92.0)
			_zone(host, "cryo_zone", host.push_out_of_obstacles(p, 30.0), 84.0, 6.0)
	if e.charge_t > 0.0:
		e.charge_dmg += dealt
		if e.charge_dmg >= e.max_hp * 0.08:
			e.charge_t = 0.0
			e.vuln_t = 3.2
			host.spawn_popup(e.p, "✦ 冰冠打断 · 易伤 +25%!", Display.GOLD, 14)

static func _zone(host: Node2D, kind: String, p: Vector2, radius: float, ttl: float) -> void:
	host.boss_hazards.append({"kind":kind, "p":p, "radius":radius, "ttl":ttl})

static func _ice_speed(host: Node2D) -> float:
	if host._frozen_t > 0.0:
		return 0.65
	for h in host.boss_hazards:
		if h.kind == "cryo_zone" and host.pilot.distance_to(h.p) <= h.radius:
			return 0.65
	return 1.0

static func _rays(host: Node2D, kind: String, p: Vector2, angle: float, count: int, gap: float, warn: float, duration: float) -> void:
	var h = {"kind":kind, "p":p, "angle":angle, "count":count, "gap":gap, "warning":warn, "warn_max":maxf(0.05, warn),
		"ttl":warn + duration, "lines":[], "spin":0.65 if kind == "molten_cross" else 0.0}
	_trace_hazard(host, h)
	host.boss_hazards.append(h)

static func _trace_hazard(host: Node2D, h: Dictionary) -> void:
	h.lines.clear()
	for i in int(h.count):
		var offset: float = i if h.count == 4 else i - (h.count - 1) * 0.5
		var dir = Vector2.from_angle(h.angle + offset * h.gap)
		var end = host.raycast_arena(h.p, dir, 1500.0)
		var normal = Vector2.ZERO
		if h.kind in ["reflect_snipe", "prism_fan"]:
			if absf(end.x - host.FIELD.position.x) < 0.01 or absf(end.x - host.FIELD.end.x) < 0.01:
				normal = Vector2.RIGHT
			elif absf(end.y - host.FIELD.position.y) < 0.01 or absf(end.y - host.FIELD.end.y) < 0.01:
				normal = Vector2.DOWN
			for mirror in host.mirrors:
				var pt = Geometry2D.segment_intersects_segment(h.p, end, mirror.a, mirror.b)
				if pt != null:
					end = pt
					normal = mirror.n
		h.lines.append([h.p, end])
		if not normal.is_zero_approx():
			h.lines.append([end, host.raycast_arena(end, dir.bounce(normal), 1500.0)])

static func _advance_hazards(host: Node2D, dt: float) -> void:
	for i in range(host.mirrors.size() - 1, -1, -1):
		if host.mirrors[i].has("ttl"):
			host.mirrors[i].ttl -= dt
			if host.mirrors[i].ttl <= 0.0:
				host.mirrors.remove_at(i)
	host._frozen_t = maxf(0.0, host._frozen_t - dt)
	var lava_time = 0.0
	for i in range(host.boss_hazards.size() - 1, -1, -1):
		var h: Dictionary = host.boss_hazards[i]
		var step = minf(dt, h.ttl)
		h.ttl -= dt
		if h.kind == "lava_zone" and host.pilot.distance_to(h.p) <= h.radius:
			lava_time = maxf(lava_time, step)
		if h.has("lines"):
			var active = maxf(0.0, step - h.warning)
			h.warning = maxf(0.0, h.warning - dt)
			if active > 0.0:
				h.angle += h.spin * active
				_trace_hazard(host, h)
				for line in h.lines:
					if host.invuln > 0.0 or line[0] == line[1]:
						continue
					var near = Geometry2D.get_closest_point_to_segment(host.player_core_pos(), line[0], line[1])
					if host.player_core_pos().distance_to(near) <= host.CORE_HIT_RADIUS + 6.0:
						host.hurt_player(16.0 * host.eff_enemy_dmg_mult())
						if h.kind == "frost_fan":
							host._frozen_t = 1.2
		if h.ttl <= 0.000001:
			host.boss_hazards.remove_at(i)
	host._lava_tick = host._lava_tick + lava_time if lava_time > 0.0 else 0.0
	if host._lava_tick >= 0.999999:
		host._lava_tick -= 1.0
		if host.invuln <= 0.0:
			host.hurt_player(12.0)

static func _draw_boss_hazards(host: Node2D) -> void:
	for h in host.boss_hazards:
		if h.has("lines"):
			var is_warn: bool = float(h.warning) > 0.0
			var w_prog: float = 1.0 - clampf(float(h.warning) / maxf(0.05, float(h.get("warn_max", 0.85))), 0.0, 1.0)
			var pulse_w: float = lerpf(0.45, 0.96, w_prog) * (0.72 + 0.28 * absf(sin(host.elapsed * lerpf(16.0, 32.0, w_prog))))
			var hkind: String = String(h.get("kind", ""))
			var outer_c := Color("38C8FF") if hkind == "frost_fan" else (Color("9E5CFF") if hkind in ["prism_fan", "reflect_snipe"] else Color("FF4E1A"))
			var mid_c := Color("7EE8FF") if hkind == "frost_fan" else (Color("58E6FF") if hkind in ["prism_fan", "reflect_snipe"] else Color("FF6B2B"))
			var core_c := Color("F0FDFF") if hkind == "frost_fan" else (Color("F5FAFF") if hkind in ["prism_fan", "reflect_snipe"] else Color("FFF4D2"))
			for line in h.lines:
				var la: Vector2 = line[0]
				var lb: Vector2 = line[1]
				if is_warn:
					host.draw_line(la, lb, Color(outer_c, lerpf(0.16, 0.34, w_prog) * pulse_w), lerpf(14.0, 5.5, w_prog), true)
					host.draw_dashed_line(la, lb, Color(mid_c, lerpf(0.58, 0.98, w_prog)), lerpf(1.8, 3.0, w_prog), 10.0)
				else:
					host.draw_line(la, lb, Color(outer_c, 0.28), 24.0, true)
					host.draw_line(la, lb, Color(mid_c, 0.90), 10.5, true)
					host.draw_line(la, lb, Color(core_c, 0.96), 3.6, true)
					Display.glow(host, lb, 13.0, mid_c)
		else:
			var lava: bool = h.kind == "lava_zone"
			var col = Color("FF5C2E") if lava else Color("6ED4FF")
			var hr: float = float(h.radius)
			var hp_pos: Vector2 = h.p
			var pulse = 1.0 + 0.04 * sin(host.elapsed * 8.0 + hp_pos.x * 0.04)
			var dr = hr * pulse
			Display.glow(host, hp_pos, dr * 1.05, Color(col, 0.45))
			if lava:
				host.draw_circle(hp_pos, dr, Color("2E0C0A", 0.52))
				host.draw_circle(hp_pos, dr * 0.74, Color("FF4D1A", 0.22))
				host.draw_arc(hp_pos, dr, 0.0, TAU, 32, Color("FF6832", 0.85), 2.4, true)
				host.draw_arc(hp_pos, dr * 0.72, host.elapsed * 1.4, host.elapsed * 1.4 + TAU * 0.7, 24, Color("FFB84D", 0.65), 1.8, true)
				for bk in 4:
					var ba = host.elapsed * 0.9 + float(bk) * TAU * 0.25
					var bp = hp_pos + Vector2.from_angle(ba) * (dr * 0.46)
					host.draw_circle(bp, 4.0 + sin(host.elapsed * 9.0 + float(bk)) * 1.5, Color("FFA03A", 0.72))
			else:
				var hex = PackedVector2Array()
				for k in 6:
					hex.append(hp_pos + Vector2.from_angle(host.elapsed * 0.25 + float(k) * TAU / 6.0) * dr)
				host.draw_colored_polygon(hex, Color("0A263C", 0.46))
				hex.append(hex[0])
				host.draw_polyline(hex, Color("7AE2FF", 0.82), 2.2, true)
				for k in 3:
					var a = host.elapsed * 0.25 + float(k) * PI / 3.0
					var dv = Vector2.from_angle(a) * (dr * 0.84)
					host.draw_line(hp_pos - dv, hp_pos + dv, Color("9BEBFF", 0.28), 1.4, true)
				host.draw_arc(hp_pos, dr * 0.56, -host.elapsed * 1.1, -host.elapsed * 1.1 + TAU * 0.75, 22, Color("C6F6FF", 0.55), 1.5, true)

static func _boss_status(host: Node2D, e: Dictionary) -> String:
	if bool(e.get("titan", false)) and float(e.get("break_t", 0.0)) > 0.0:
		return ("⚡ 深度击破 %.1fs (+50%%)" if bool(e.get("break_deep", false)) else "⚡ 过载瘫痪 %.1fs (+50%%)") % float(e.break_t)
	if e.boss_id == "cryo_arbiter" and e.vuln_t > 0.0:
		return "易伤 +25%% %.1fs" % e.vuln_t
	match e.boss_id:
		"prism_weaver": return "折光节点 %d/2%s" % [_prism_nodes(host, e).size(), " · 易伤 +25%% %.1fs" % e.vuln_t if e.vuln_t > 0.0 else ""]
		"abyss_forge": return "装甲 %d/3 · 狂暴 +%d%%" % [e.armor_layers, roundi((e.fire_boost - 1.0) * 100)]
		"cryo_arbiter": return "冰冠 %.1fs · 集火打断" % e.charge_t if e.charge_t > 0 else "冰冠冷却 %.1fs" % e.charge_cd
		"hive_sovereign":
			var gn = _hive_guards(host, e).size()
			var bp = roundi(clampf(float(e.get("break_val", 0.0)) / maxf(1.0, float(e.get("break_max", 100.0))), 0.0, 1.0) * 100.0)
			return "护卫 −70%% (余%d) · 失衡 %d%%" % [gn, bp] if gn > 0 else "全额受击 · 失衡 %d%%" % bp
		"starfall_seraph":
			var bp_s = roundi(clampf(float(e.get("break_val", 0.0)) / maxf(1.0, float(e.get("break_max", 100.0))), 0.0, 1.0) * 100.0)
			if float(e.get("seraph_over_t", 0.0)) > 0.0:
				return "✦ 翼核过载 %.1fs · 失衡 %d%%" % [float(e.seraph_over_t), bp_s]
			return "%s · 失衡 %d%%" % ["星幕终章" if e.phase2 else "八重星幕", bp_s]
		"chrono_monolith":
			var cp = String(e.get("chrono_phase", "hyper"))
			var bp_c = roundi(clampf(float(e.get("break_val", 0.0)) / maxf(1.0, float(e.get("break_max", 100.0))), 0.0, 1.0) * 100.0)
			return ("⏳ 凝滞 %.1fs · 失衡 %d%%" if cp == "stasis" else "⚡ 极速 %.1fs · 失衡 %d%%") % [maxf(0.0, float(e.get("chrono_t", 0.0))), bp_c]
	if e.phase_invuln > 0.0:
		return "相位无敌"
	return "过载盾 %d" % ceili(e.shield_hp) if e.phase2 else "半血相位盾"

static func _advance_boss(host: Node2D, e: Dictionary, dt: float, fire_dt: float, dir: Vector2) -> void:
	e.vuln_t = maxf(0.0, e.vuln_t - dt)
	if e.has("hive_dr_pop_t"):
		e.hive_dr_pop_t = maxf(0.0, float(e.hive_dr_pop_t) - dt)
	# 巨型泰坦首领「失衡击破瘫痪」期间彻底停机（不移动、不攻击、不召唤、不推进相位）
	if bool(e.get("titan", false)):
		if float(e.get("break_immune_t", 0.0)) > 0.0:
			e.break_immune_t = maxf(0.0, float(e.break_immune_t) - dt)
		if float(e.get("break_t", 0.0)) > 0.0:
			e.break_t = maxf(0.0, float(e.break_t) - dt)
			if float(e.break_t) <= 0.0:
				e.break_val = 0.0
				e.break_max = minf(150.0, float(e.get("break_max", 100.0)) + 25.0)
				e.break_immune_t = 2.5
				e.break_dmg_taken = 0.0
				e.break_deep = false
				e.break_rebooted = false
				_shock(host, e.p, 175.0, e.boss_accent)
				host.play_sfx("skill_cast", 0.82, 80)
			return
	match e.boss_id:
		"overmind":
			if e.phase_invuln > 0.0:
				e.phase_invuln = maxf(0.0, e.phase_invuln - dt)
				return
			_overmind_attack(host, e, dt, fire_dt, dir)
			return
		"prism_weaver":
			_advance_weaver(host, e, dt)
		"abyss_forge":
			if e.armor_cd > 0.0:
				e.armor_cd = maxf(0.0, e.armor_cd - dt)
				if e.armor_cd <= 0.0 and e.armor_layers > 0:
					e.shield_hp = e.shield_max
		"cryo_arbiter":
			e.charge_cd -= dt
			if e.charge_t > 0.0:
				e.charge_t = maxf(0.0, e.charge_t - dt)
				if e.charge_t <= 0.0:
					for arm in 6:
						var axis = Vector2.from_angle(arm * TAU / 6.0)
						_fan(host, e.p, axis, 7, 0.12, 280.0, 14.0, {"style":"lance"})
				return
			if e.charge_cd <= 0.0:
				e.charge_cd = 10.0
				e.charge_t = 2.4
				e.charge_dmg = 0.0
				host.announce("聚能冰冠 · 2.4 秒内打掉 8% 生命打断星爆！", 2.4)
				return
		"hive_sovereign":
			e.hive_broken_t = maxf(0.0, float(e.get("hive_broken_t", 0.0)) - dt)
			e.hive_cd = float(e.get("hive_cd", 1.6)) - dt
			if float(e.hive_cd) <= 0.0:
				var want = 3 if (float(e.hp) <= float(e.max_hp) * 0.55 or int(host.diff_data.level) >= 4) else 2
				_spawn_hive_guards(host, e, want)
				e.hive_cd = 11.5
		"starfall_seraph":
			if not e.phase2 and float(e.hp) <= float(e.max_hp) * 0.5:
				e.phase2 = true
				e.fire_boost = 1.24
				_shock(host, e.p, 260.0, e.boss_accent)
				host.announce("✦ 星穹奏者进入「星幕终章」！八重弹幕全面提速！", 2.4)
			if float(e.get("seraph_over_t", 0.0)) > 0.0:
				e.seraph_over_t = maxf(0.0, float(e.seraph_over_t) - dt)
				for nd in e.get("seraph_over_nodes", []):
					if float(nd.get("flash", 0.0)) > 0.0:
						nd.flash = maxf(0.0, float(nd.flash) - dt)
				if float(e.seraph_over_t) <= 0.0:
					for nd in e.get("seraph_over_nodes", []):
						if bool(nd.get("alive", false)):
							e.mech_streak = 0
							break
					e.seraph_over_nodes = []
			else:
				e.seraph_over_cd = float(e.get("seraph_over_cd", 5.5)) - dt
				if float(e.seraph_over_cd) <= 0.0:
					_seraph_spawn_over_nodes(host, e)
					e.seraph_over_cd = 10.0
		"chrono_monolith":
			e.chrono_t = float(e.get("chrono_t", 8.0)) - dt
			if String(e.get("chrono_phase", "hyper")) == "hyper":
				e.fire_boost = 1.22
				e.chrono_anchors_cd = float(e.get("chrono_anchors_cd", 1.2)) - dt
				if float(e.chrono_anchors_cd) <= 0.0:
					_spawn_chrono_anchors(host, e)
					e.chrono_anchors_cd = 12.0
				if float(e.chrono_t) <= 0.0:
					e.chrono_phase = "stasis"
					e.chrono_t = 6.5
					e.fire_boost = 1.0
					# 凝滞反演：将场上全部敌弹冻结 0.85s 并齐齐转向玩家二次折射！
					for es in host.enemy_shots:
						if float(es.delay) <= 0.0:
							es["stasis_t"] = 0.85
							es["stasis_max_t"] = 0.85
							es["stasis_redirect"] = true
					_shock(host, e.p, 240.0, Display.EF_YELLOW)
					host.announce("⏳ 时律方碑启动「凝滞反演」！悬停敌弹即将转向齐射！", 2.2)
			else:
				if float(e.chrono_t) <= 0.0:
					e.chrono_phase = "hyper"
					e.chrono_t = 8.0
					_spawn_chrono_anchors(host, e)
					_shock(host, e.p, 200.0, Display.CYAN)
					host.announce("⚡ 时律方碑切回「极速相位」！击破时律锚点制造易伤！", 2.0)
	e.fire_cd -= fire_dt * host.eff_enemy_fire_mult() * e.fire_boost
	if e.fire_cd > 0.0:
		return
	var pat_mod = 8 if e.boss_id == "starfall_seraph" else 7
	var pat = _pick_boss_pattern(host, e, pat_mod, Vector2(e.p).distance_to(host.pilot))
	e.last_pat = pat
	e.pattern = int(e.pattern) + 1
	e.fire_cd = 1.62 if e.boss_id == "starfall_seraph" else 1.92
	var aim_lead = _lead_dir(host, e.p, dir, 270.0, 0.38)
	match e.boss_id:
		"prism_weaver": _weaver_attack(host, e, pat, aim_lead if pat in [1, 6] else dir)
		"abyss_forge": _forge_attack(host, e, pat, aim_lead if pat in [0, 5] else dir)
		"cryo_arbiter": _cryo_attack(host, e, pat, aim_lead if pat in [4, 6] else dir)
		"hive_sovereign": _hive_attack(host, e, pat, aim_lead if pat in [1, 6] else dir)
		"starfall_seraph": _seraph_attack(host, e, pat, aim_lead if pat in [3, 5] else dir)
		"chrono_monolith": _chrono_attack(host, e, pat, aim_lead if pat in [0, 4] else dir)

static func _lead_dir(host: Node2D, origin: Vector2, direct: Vector2, proj_speed: float, weight := 0.38) -> Vector2:
	if host.pilot_vel.length_squared() < 400.0 or proj_speed <= 1.0:
		return direct
	var t_est = clampf(origin.distance_to(host.pilot) / proj_speed, 0.12, 0.65)
	var predicted = host.pilot + host.pilot_vel * t_est * weight
	var d = origin.direction_to(predicted)
	return d if not d.is_zero_approx() else direct

static func _pick_boss_pattern(host: Node2D, e: Dictionary, pat_mod: int, dist: float) -> int:
	var last_p = int(e.get("last_pat", -1))
	var close_bias: Array = []
	var far_bias: Array = []
	match String(e.boss_id):
		"prism_weaver":
			close_bias = [2, 4, 5]
			far_bias = [0, 1, 6]
		"abyss_forge":
			close_bias = [1, 4, 6]
			far_bias = [0, 2, 5]
		"cryo_arbiter":
			close_bias = [0, 2, 3]
			far_bias = [1, 4, 5, 6]
		"hive_sovereign":
			close_bias = [0, 4, 5]
			far_bias = [1, 2, 3, 6]
		"starfall_seraph":
			close_bias = [0, 2, 4, 6]
			far_bias = [1, 3, 5, 7]
		"chrono_monolith":
			close_bias = [1, 2, 5]
			far_bias = [0, 3, 4, 6]
	var weights: Array[float] = []
	var total = 0.0
	for k in pat_mod:
		var w = 1.0
		if k == last_p:
			w = 0.0
		elif dist < 215.0 and k in close_bias:
			w = 2.4
		elif dist > 455.0 and k in far_bias:
			w = 2.3
		weights.append(w)
		total += w
	if total <= 0.0:
		return int(e.pattern) % pat_mod
	var roll = host.rng.randf() * total
	var acc = 0.0
	for k in pat_mod:
		acc += weights[k]
		if roll <= acc:
			return k
	return (last_p + 1) % pat_mod

static func _boss_desired_velocity(host: Node2D, e: Dictionary, dt: float, dir: Vector2, dist: float) -> Vector2:
	if bool(e.get("titan", false)) and float(e.get("break_t", 0.0)) > 0.0:
		return Vector2.ZERO
	var bid = String(e.get("boss_id", "overmind"))
	var spd = float(e.speed) * (1.22 if bool(e.phase2) else 1.0)
	var mid = host.FIELD.get_center()
	e.orbit_flip_cd = float(e.get("orbit_flip_cd", 4.2)) - dt
	if float(e.orbit_flip_cd) <= 0.0:
		e.orbit_dir = -float(e.get("orbit_dir", 1.0))
		e.orbit_flip_cd = host.rng.randf_range(3.6, 5.4)
	var odir = float(e.get("orbit_dir", 1.0))
	match bid:
		"overmind":
			# 主脑：以玩家为参照在中距离（300–410px）全场动态绕飞 + 贴脸战术滑步拉开
			var radial = -dir * 1.15 if dist < 245.0 else (dir * 0.75 if dist > 430.0 else Vector2.ZERO)
			var tangent = dir.orthogonal() * odir * 0.92
			var center_pull = (mid - Vector2(e.p)) * 0.0016
			return (radial + tangent + center_pull).normalized() * (spd * 1.18)
		"prism_weaver":
			# 织网者：拉扯风筝保持 360–490px 距离，横向移动寻找最佳棱镜折射角
			if float(e.tp_telegraph) > 0.0:
				return Vector2.ZERO
			var kite = -dir * 1.05 if dist < 350.0 else (dir * 0.55 if dist > 520.0 else Vector2.ZERO)
			var strafe = dir.orthogonal() * odir * 1.05
			var pull_c = (mid - Vector2(e.p)) * 0.0014
			return (kite + strafe + pull_c).normalized() * (spd * 1.24)
		"abyss_forge":
			# 深渊熔炉：重装压迫逼近 + 带 0.65s 橙红轨道预警的「熔核冲撞」（冲过留下熔岩尾迹 + 0.5s 喘息硬直）
			if float(e.get("rush_rec", 0.0)) > 0.0:
				e.rush_rec = maxf(0.0, float(e.rush_rec) - dt)
				return Vector2.ZERO
			if float(e.get("rush_t", 0.0)) > 0.0:
				e.rush_t = maxf(0.0, float(e.rush_t) - dt)
				e.rush_wake_t = float(e.get("rush_wake_t", 0.0)) - dt
				if float(e.rush_wake_t) <= 0.0:
					_zone(host, "lava_zone", e.p, 46.0, 3.0)
					e.rush_wake_t = 0.16
				if float(e.rush_t) <= 0.0:
					e.rush_rec = 0.50
					_ring(host, e.p, 10, 210.0, e.ai_t, {"style": "petal"})
					host.play_sfx("blast", 0.85, 80)
				return Vector2(e.rush_dir) * (spd * 3.85)
			if float(e.get("rush_warn", 0.0)) > 0.0:
				e.rush_warn = maxf(0.0, float(e.rush_warn) - dt)
				if float(e.rush_warn) <= 0.0:
					e.rush_t = 0.42
					e.rush_wake_t = 0.04
					host.play_sfx("skill_cast", 0.78, 80)
				return Vector2.ZERO
			e.rush_cd = float(e.get("rush_cd", 5.8)) - dt
			if float(e.rush_cd) <= 0.0 and dist > 180.0 and float(e.fire_cd) > 0.35:
				e.rush_dir = dir
				e.rush_target = host.push_out_of_obstacles(Vector2(e.p) + dir * minf(340.0, dist + 60.0), float(e.radius))
				e.rush_warn = 0.65
				e.rush_cd = 6.8 if int(e.armor_layers) <= 1 else 8.2
				return Vector2.ZERO
			var press = dir * 0.95 if dist > 280.0 else (-dir * 0.45 if dist < 175.0 else Vector2.ZERO)
			var flank = dir.orthogonal() * odir * 0.65
			return (press + flank).normalized() * (spd * 1.12)
		"cryo_arbiter":
			# 极寒裁决：聚能冰冠期间站定给玩家输出窗口；常规态在全场划出大弧度 8 字冰轨
			if float(e.charge_t) > 0.0:
				return Vector2.ZERO
			var liss = Vector2(mid.x + sin(e.ai_t * 0.62) * 285.0, mid.y + sin(e.ai_t * 1.24) * 185.0)
			return (liss - Vector2(e.p)).limit_length(spd * 1.22)
		"hive_sovereign":
			# 巨型轨道母舰巨壁：盘踞整个右侧边界，主炮核心随战况沉稳上下巡航
			var anchor_h = Vector2(host.FIELD.end.x - 102.0, clampf(lerpf(mid.y, host.pilot.y, 0.30), mid.y - 52.0, mid.y + 52.0))
			return (anchor_h - Vector2(e.p)).limit_length(spd * 0.92)
		"starfall_seraph":
			# 横跨顶部整屏的千像素天穹圣机：紧贴首领血条下方沿顶部天幕优雅左右巡航，令漫天羽翼弹幕角度流动变化
			var sx_range = 140.0 if bool(e.phase2) else 112.0
			var anchor_s = Vector2(mid.x + sin(e.ai_t * (0.68 if bool(e.phase2) else 0.48)) * sx_range, host.FIELD.position.y + 126.0)
			return (anchor_s - Vector2(e.p)).limit_length(spd * 1.35)
		"chrono_monolith":
			# 盘踞右侧整面天幕的巨型时轮方碑星盘：极速相位沿右侧星轨上下律动，凝滞相位定锚正中释放全屏折返
			var target_y = mid.y if String(e.get("chrono_phase", "hyper")) == "stasis" else (mid.y + sin(e.ai_t * 0.65) * 44.0)
			var anchor_c = Vector2(host.FIELD.end.x - 104.0, target_y)
			return (anchor_c - Vector2(e.p)).limit_length(spd * 1.05)
	var fallback_h = Vector2(mid.x + cos(e.ai_t * 0.8) * 240.0, mid.y + sin(e.ai_t * 1.1) * 165.0)
	return (fallback_h - Vector2(e.p)).limit_length(spd)

static func _overmind_attack(host: Node2D, e: Dictionary, dt: float, fire_dt: float, dir: Vector2) -> void:
	var b_rate = host.eff_enemy_fire_mult() * (1.28 if e.phase2 else 1.0)
	if e.telegraph > 0:
		e.telegraph -= dt
		if e.telegraph <= 0:
			for ang in [-0.30, 0.0, 0.30]:
				var d2: Vector2 = e.aim_dir.rotated(ang)
				for k in 4:
					host.spawn_enemy_bullet(e.p + d2 * (46 + k * 14), d2 * (350.0 + k * 45.0), 16.0, Display.IRIS, 6.2, {"style": "lance"})
			e.fire_cd = 1.35
	else:
		e.fire_cd -= fire_dt * b_rate
		if e.fire_cd <= 0:
			var pat_count = 8
			var pat: int = int(e.pattern) % pat_count
			e.pattern = int(e.pattern) + 1
			if pat == 0:
				# 花式 1：双螺旋星云弹幕（正反双旋向弧线弹流）
				var arms = 8 if e.phase2 else 6
				var offset_a: float = float(e.ai_t) * 1.25
				for k in arms:
					var d = Vector2.from_angle(offset_a + TAU * k / arms)
					host.spawn_enemy_bullet(e.p + d * 44, d * 205.0, 13.0, Display.CYAN, 5.5, {"turn_rate": 0.48, "style": "petal"})
					var d_rev = Vector2.from_angle(-offset_a + TAU * k / arms + 0.25)
					host.spawn_enemy_bullet(e.p + d_rev * 44, d_rev * 205.0, 13.0, Display.RED, 5.5, {"turn_rate": -0.48, "style": "petal"})
				e.fire_cd = 1.45
			elif pat == 1:
				# 花式 2：裂变子母星弹（3 枚金色巨球空中炸出 8 向星弹）
				for ang in [-0.34, 0.0, 0.34]:
					var d = dir.rotated(ang)
					host.spawn_enemy_bullet(e.p + d * 46, d * 210.0, 16.0, Display.GOLD, 10.5, {"split_t": 0.68, "split_n": 8, "style": "cluster"})
				e.fire_cd = 1.55
			elif pat == 2:
				# 花式 3：三叉预警过载光束齐射
				e.aim_dir = dir
				e.telegraph = 0.82
			elif pat == 3:
				# 花式 4：能量莲花瓣环（快慢交替环形花瓣弹幕）
				var petal_n = 16 if e.phase2 else 12
				var base_a: float = float(e.ai_t) * 0.9
				for k in petal_n:
					var d = Vector2.from_angle(base_a + TAU * k / petal_n)
					var fast = (k % 2 == 0)
					host.spawn_enemy_bullet(e.p + d * 44, d * (265.0 if fast else 165.0), 13.0, Color("FF6FA5") if fast else Display.IRIS, 6.5 if fast else 5.2, {"accel": 25.0 if not fast else 0.0, "style": "petal"})
				e.fire_cd = 1.4
			elif pat == 4:
				# 花式 5：交错网格弹墙（7 路快慢错落扇面波）
				for k in 7:
					var ang = (float(k) - 3.0) * 0.14
					var d = dir.rotated(ang)
					var spd = 290.0 if k % 2 == 0 else 195.0
					host.spawn_enemy_bullet(e.p + d * 44, d * spd, 14.0, Display.GOLD if k % 2 == 0 else Display.CYAN, 6.0, {"style": "lance" if k % 2 == 0 else "orb"})
				e.fire_cd = 1.35
			elif pat == 5:
				# 花式 6：过载追踪弧弹
				for ang in [-0.85, -0.35, 0.35, 0.85]:
					var d = dir.rotated(ang)
					host.spawn_enemy_bullet(e.p + d * 46, d * 235.0, 15.0, Color("FF4D88"), 7.0, {"homing_t": 0.78, "style": "homing"})
				e.fire_cd = 1.5
			elif pat == 6:
				_ring(host, e.p, 14, 172.0, e.ai_t)
				_ring(host, e.p, 14, 265.0, e.ai_t + PI / 14.0)
				e.fire_cd = 1.65
			else:
				_fan(host, e.p, dir.rotated(-0.10), 6, 0.16, 355.0, 14.0, {"style":"lance"})
				_fan(host, e.p, dir.rotated(0.10), 6, 0.16, 370.0, 14.0, {"style":"lance", "delay":0.32})
				e.fire_cd = 1.65

static func _fan(host: Node2D, p: Vector2, dir: Vector2, count: int, gap: float, speed: float, dmg: float, opts: Dictionary) -> void:
	var rad: float = 10.0 if opts.has("lava") else (9.5 if String(opts.get("style", "")) == "cluster" else 5.5)
	for i in count:
		var d = dir.rotated((i - (count - 1) * 0.5) * gap)
		host.spawn_enemy_bullet(p + d * 40.0, d * speed, dmg, Display.RED, rad, opts)

static func _ring(host: Node2D, p: Vector2, count: int, speed: float, offset: float, opts: Dictionary = {}) -> void:
	for i in count:
		var d = Vector2.from_angle(offset + i * TAU / count)
		host.spawn_enemy_bullet(p + d * 40.0, d * speed, 13.0, Display.RED, 5.5, opts)

static func _collapse(host: Node2D, count: int, offset: float, star := false) -> void:
	var center = host.player_core_pos()
	for i in count:
		var d = Vector2.from_angle(offset + i * TAU / count)
		var pos = center + d * (268.0 if not star or i % 2 == 0 else 165.0)
		if host.FIELD.has_point(pos):
			host.spawn_enemy_bullet(pos, -d * 164.0, 13.0, Display.RED, 6.0, {"style":"lance", "delay":0.45})

static func _start_fold(host: Node2D, e: Dictionary) -> void:
	var dest = host.free_spawn_pos(host.FIELD.position.x + 100.0, host.FIELD.end.x - 100.0, e.radius)
	if dest.distance_to(host.pilot) < 210.0:
		return
	e.tp_target = host.push_out_of_obstacles(dest, e.radius)
	e.tp_telegraph = 0.75
	e.tp_cd = 7.5

static func _advance_weaver(host: Node2D, e: Dictionary, dt: float) -> void:
	e.tp_cd -= dt
	if e.tp_telegraph > 0.0:
		e.tp_telegraph = maxf(0.0, e.tp_telegraph - dt)
		if e.tp_telegraph <= 0.0:
			# 玩家可在预警期间冲到落点，重新预警，绝不无提示改落点。
			if host.pilot.distance_to(e.tp_target) < 210.0:
				_start_fold(host, e)
			else:
				e.p = e.tp_target
				_ring(host, e.p, 12, 235.0, e.ai_t, {"style":"petal"})
	elif e.tp_cd <= 0.0:
		_start_fold(host, e)
	e.hazard_cd -= dt
	if e.hazard_cd <= 0.0:
		var center = host.push_out_of_obstacles(Vector2(e.p).lerp(host.pilot, 0.45), 55.0)
		var arm = Vector2.ONE * 40.0
		host.mirrors.append({"a":center - arm, "b":center + arm, "n":arm.orthogonal().normalized(), "ttl":8.0})
		e.hazard_cd = 12.0
	if not e.nodes_started:
		_restore_nodes(host, e)
	if _prism_nodes(host, e).size() < 2:
		if e.node_cd <= 0.0:
			e.node_cd = 13.0
		e.node_cd -= dt
		if e.node_cd <= 0.0:
			_restore_nodes(host, e)
	for node in _prism_nodes(host, e):
		node.orbit_angle += 1.1 * dt
		node.p = host.push_out_of_obstacles(e.p + Vector2.from_angle(node.orbit_angle) * 98.0, node.radius)

static func _weaver_attack(host: Node2D, e: Dictionary, pat: int, dir: Vector2) -> void:
	match pat:
		0:
			for side in [-1, 1]:
				var p: Vector2 = e.p + dir.orthogonal() * (side * 80.0)
				_rays(host, "prism_fan", p, dir.angle() + side * 0.24, 3, 0.20, 0.70, 0.30)
		1: _rays(host, "reflect_snipe", e.p, dir.angle(), 4, PI / 2.0, 0.9, 0.24)
		2: _collapse(host, 8, e.ai_t)
		3: _fan(host, e.p, dir, 5, 0.32, 148.0, 10.0, {"style":"cluster", "split_t":1.15, "split_n":6})
		4:
			for i in 3:
				_ring(host, e.p, 7, 192.0, e.ai_t + i * 0.23, {"style":"petal", "turn_rate":0.76, "delay":i * 0.18})
		5:
			if e.tp_telegraph <= 0.0:
				if e.tp_cd < 3.0:
					_start_fold(host, e)
				else:
					_ring(host, e.tp_target, 14, 245.0, e.ai_t, {"style":"petal", "delay":0.35})
		6:
			for i in 3:
				_fan(host, e.p, dir, 2, 0.62, 275.0, 14.0, {"style":"lance", "homing_t":0.72, "delay":i * 0.28})

static func _forge_attack(host: Node2D, e: Dictionary, pat: int, dir: Vector2) -> void:
	match pat:
		0:
			var travel = clampf((host.pilot.distance_to(e.p) - 40.0) / (205.0 * host.eff_enemy_speed_mult()), 0.3, 3.8)
			_fan(host, e.p, dir, 5, 0.22, 205.0, 16.0, {"lava":true, "life":travel})
		1:
			_rays(host, "molten_cross", e.p, dir.angle(), 4, PI / 2.0, 0.85, 1.8)
			e.fire_cd = 3.2
		2:
			for side in 2:
				for i in 10:
					if (i + side * 2) % 5 == 2:
						continue
					var p = Vector2(host.FIELD.position.x + 8.0 if side == 0 else host.FIELD.end.x - 8.0, host.FIELD.position.y + 32.0 + i * 62.0)
					host.spawn_enemy_bullet(p, Vector2.RIGHT * (180.0 if side == 0 else -180.0), 13.0, Display.RED, 7.0, {"delay":side * 0.70})
		3: _fan(host, e.p, dir, 7, 0.48, 206.0, 14.0, {"style":"homing", "turn_rate":0.64, "homing_t":1.25})
		4:
			for side in [-1, 1]:
				var drone = host.make_enemy("drone", e.p + dir.orthogonal() * (side * 65.0))
				# 首领已涨 50%，召唤物只涨 25%：原 1.2% × 1.25 / 1.50。
				drone.max_hp = roundf(maxf(27.5, e.max_hp * 0.010))
				drone.hp = drone.max_hp
				drone.speed = 194.0 * host.eff_enemy_speed_mult()
				drone.radius = 13.0
				drone.owner_id = e.id
				host.enemies.append(drone)
		5:
			for i in 3:
				_fan(host, e.p, dir.rotated((i - 1) * 0.06), 1, 0.0, 418.0, 19.0, {"style":"lance", "delay":i * 0.24})
		6: _ring(host, e.p, 18, 226.0, e.ai_t, {"accel":48.0, "style":"petal"})

static func _cryo_attack(host: Node2D, e: Dictionary, pat: int, dir: Vector2) -> void:
	match pat:
		0:
			for side in [-1, 1]:
				_ring(host, e.p, 10, 212.0, side * 0.16, {"style":"lance", "turn_rate":side * 0.42})
		1: _ring(host, e.p, 4, 244.0, dir.angle(), {"style":"homing", "homing_t":1.22})
		2: _collapse(host, 12, e.ai_t, true)
		3: _ring(host, e.p, 12, 236.0, e.ai_t, {"bounces":1, "style":"petal"})
		4: _rays(host, "frost_fan", e.p, dir.angle(), 5, 0.20, 0.85, 0.40)
		5:
			for i in 18:
				var p = Vector2(host.FIELD.position.x + 38.0 + 66.0 * i, host.FIELD.position.y + 10.0)
				host.spawn_enemy_bullet(p, Vector2.DOWN.rotated(host.rng.randf_range(-0.24, 0.24)) * 242.0, 11.0, Display.RED, 5.0, {"delay":host.rng.randf_range(0.0, 0.65)})
		6:
			for i in 9:
				var p: Vector2 = e.p + Vector2.from_angle(i * TAU / 9.0) * 112.0
				host.spawn_enemy_bullet(p, p.direction_to(host.pilot) * 320.0, 14.0, Display.RED, 5.5, {"style":"lance", "delay":0.44})

static func _hive_attack(host: Node2D, e: Dictionary, pat: int, dir: Vector2) -> void:
	var ports = _hive_ports(host, e)
	match pat:
		0:
			# 招式 1：全舷 4 座副炮交替横扫齐射（从整面右侧舰体依次倾泻，留出清晰上下走位缝隙）
			for pi in ports.size():
				var pp: Vector2 = ports[pi]
				_fan(host, pp, Vector2.LEFT, 3, 0.22, 215.0 + float(pi % 2) * 35.0, 12.0, {"style":"petal", "delay":float(pi) * 0.16})
		1:
			# 招式 2：上下机库双翼追猎蜂刺交叉压制
			for pp in [ports[0], ports[3]]:
				_fan(host, pp, pp.direction_to(host.pilot), 4, 0.18, 255.0, 13.0, {"style":"lance", "homing_t":0.42})
		2:
			# 招式 3：舰体 3 枚子母蜂巢核弹（滞空炸出 6 向蜂群）
			for pp in [ports[0], Vector2(e.p) + Vector2(-42.0, 0.0), ports[3]]:
				var dp: Vector2 = Vector2(pp).direction_to(host.pilot)
				host.spawn_enemy_bullet(pp, dp * 176.0, 14.0, Display.RED, 10.0, {"style":"cluster", "split_t":0.82, "split_n":6})
		3:
			# 招式 4：上下双联母舰主炮光束预警横扫
			_rays(host, "prism_fan", ports[1], PI, 2, 0.28, 0.80, 0.36)
			_rays(host, "prism_fan", ports[2], PI, 2, 0.28, 0.80, 0.36)
		4:
			# 招式 5：护卫协同齐射 + 中央反应堆扇形压制
			var gs = _hive_guards(host, e)
			for g in gs:
				var gd: Vector2 = Vector2(g.p).direction_to(host.pilot)
				_fan(host, g.p, gd, 3, 0.24, 235.0, 12.0, {"style":"lance"})
			_fan(host, Vector2(e.p) + Vector2(-36.0, 0.0), dir, 7, 0.17, 245.0, 13.0, {"style":"petal"})
		5:
			# 招式 6：蜂网围猎 + 舰体齐鸣
			_collapse(host, 8, e.ai_t)
			for pp in [ports[1], ports[2]]:
				_fan(host, pp, pp.direction_to(host.pilot), 3, 0.20, 230.0, 12.0, {"style":"petal", "delay":0.25})
		6:
			# 招式 7：阶梯宽幅高速光矛阵（4 炮位波浪连射）
			for wi in 2:
				for pi in ports.size():
					var pp: Vector2 = ports[pi]
					var dp = pp.direction_to(host.pilot)
					_fan(host, pp, dp, 2, 0.14, 260.0 + float(wi) * 45.0, 12.0, {"style":"lance", "delay":float(wi) * 0.28 + float(pi) * 0.06})

static func _seraph_attack(host: Node2D, e: Dictionary, pat: int, dir: Vector2) -> void:
	var finale: bool = bool(e.phase2)
	var emitters = _seraph_emitters(host, e)
	match pat:
		0:
			# 招式 1：双翼尖镜像反旋星云（左右 ±360px 翼尖同步绽放对称双螺旋！）
			var arms = 8 if finale else 6
			for step_i in 3:
				var base_a = float(e.ai_t) + float(step_i) * 0.26
				for side_i in 2:
					var origin: Vector2 = emitters[0] if side_i == 0 else emitters[5]
					var spin_s = 1.0 if side_i == 0 else -1.0
					for k in arms:
						var d = Vector2.from_angle(base_a * spin_s + TAU * float(k) / float(arms))
						host.spawn_enemy_bullet(origin, d * 192.0, 12.0, Display.RED, 5.2, {"style":"petal", "turn_rate":spin_s * 0.44, "delay":float(step_i) * 0.24})
		1:
			# 招式 2：六翼星瀑垂落（整屏 6 座羽翼发生器交替倾泻纵版星幕，自带清晰横移缝隙）
			var waves = 3 if finale else 2
			for w_i in waves:
				for ei in emitters.size():
					if (ei + w_i) % 3 == 1:
						continue
					var ep: Vector2 = emitters[ei]
					_fan(host, ep, Vector2.DOWN, 3, 0.20, 205.0 + float(w_i) * 28.0, 12.0, {"style":"petal", "delay":float(w_i) * 0.30})
		2:
			# 招式 3：天穹玫瑰百花雨（核心花瓣扇幕 + 双中翼弯弧包夹）
			var petals = 15 if finale else 11
			for k in petals:
				var ang = PI * 0.14 + float(k) * (PI * 0.72 / float(petals - 1))
				var d = Vector2.from_angle(ang)
				var spd_v = 168.0 + 82.0 * (0.5 + 0.5 * sin(float(k) * 3.0))
				host.spawn_enemy_bullet(Vector2(e.p) + d * 42.0, d * spd_v, 12.0, Display.RED, 5.6, {"style":"petal", "accel":20.0})
		3:
			# 招式 4：四翼星核连爆（4 座羽翼投下分裂星核，空中炸出流星雨）
			for ep in [emitters[0], emitters[2], emitters[3], emitters[5]]:
				var dp: Vector2 = Vector2(ep).direction_to(host.pilot)
				host.spawn_enemy_bullet(ep, dp * 205.0, 13.0, Display.RED, 9.2, {"style":"cluster", "split_t":0.68, "split_n":8 if finale else 6})
		4:
			# 招式 5：圣光天柱预警光束（中翼垂直垂落 3 道圣光柱，分割安全区）
			for ep in [emitters[1], Vector2(e.p) + Vector2(0.0, 32.0), emitters[4]]:
				_rays(host, "prism_fan", ep, PI * 0.5, 1, 0.0, 0.85, 0.42)
			_fan(host, Vector2(e.p) + Vector2(0.0, 36.0), dir, 5, 0.24, 215.0, 12.0, {"style":"petal", "delay":0.35})
		5:
			# 招式 6：六翼交叉光矛齐射（由外向内依次锁射机师）
			for pair_i in 3:
				for ep in [emitters[pair_i], emitters[5 - pair_i]]:
					var wd: Vector2 = Vector2(ep).direction_to(host.pilot)
					_fan(host, ep, wd, 2, 0.14, 305.0 + float(pair_i) * 24.0, 12.0, {"style":"lance", "delay":float(pair_i) * 0.22})
		6:
			# 招式 7：双层羽翼加速星环
			for r_i in 3:
				_ring(host, Vector2(e.p) + Vector2(0.0, 26.0), 14 if finale else 10, 135.0 + float(r_i) * 30.0, e.ai_t + float(r_i) * 0.24, {"style":"petal", "accel":62.0, "delay":float(r_i) * 0.26})
		7:
			# 招式 8：全翼浪潮弧线交响（从左翼扫向右翼的波浪弹帘）
			for ei in emitters.size():
				var ep: Vector2 = emitters[ei]
				var sweep = (float(ei) - 2.5) * 0.12
				_fan(host, ep, Vector2.DOWN.rotated(sweep), 3 if finale else 2, 0.18, 225.0, 12.0, {"style":"petal", "turn_rate":-0.22 if ei % 2 == 0 else 0.22, "delay":float(ei) * 0.11})

static func _chrono_attack(host: Node2D, e: Dictionary, pat: int, dir: Vector2) -> void:
	var in_stasis = String(e.get("chrono_phase", "hyper")) == "stasis"
	var pylons_c = _chrono_pylons(host, e)
	match pat:
		0:
			# 招式 1：十二时辰星盘辐射（右侧巨型表盘发出快慢双层时针弹幕）
			_ring(host, e.p, 12, 235.0, e.ai_t, {"style":"lance"})
			_ring(host, e.p, 12, 152.0, e.ai_t + PI / 12.0, {"style":"petal", "delay":0.28})
		1:
			# 招式 2：时停悬空转向阵列（上下方碑同步布阵，滞空后金线锁向急射）
			for cp in [pylons_c[0], Vector2(e.p), pylons_c[1]]:
				for k in 4:
					var ang = PI * 0.65 + float(k) * (PI * 0.70 / 3.0)
					var d = Vector2.from_angle(ang)
					host.spawn_enemy_bullet(cp + d * 28.0, d * 205.0, 13.0, Display.RED, 6.0, {"style":"lance", "stasis_t":0.72 if in_stasis else 0.48, "stasis_redirect":true})
		2:
			# 招式 3：上下沙漏方碑交叉弧流
			for idx_p in 2:
				var side = -1.0 if idx_p == 0 else 1.0
				var cp: Vector2 = pylons_c[idx_p]
				_fan(host, cp, cp.direction_to(host.pilot).rotated(side * -0.14), 5, 0.18, 245.0, 13.0, {"style":"petal", "turn_rate":side * 0.34})
		3:
			# 招式 4：巨型表盘旋转时针光柱扫描
			_rays(host, "molten_cross", e.p, dir.angle() + 0.35, 3, PI / 3.0, 0.85, 1.35)
		4:
			# 招式 5：全壁时空回弹波（碰壁反弹 1 次）
			for cp in [pylons_c[0], pylons_c[1]]:
				_fan(host, cp, Vector2.LEFT, 5, 0.24, 210.0, 12.0, {"bounces":1, "style":"petal"})
		5:
			# 招式 6：三点追踪裂隙弹
			for cp in [pylons_c[0], Vector2(e.p), pylons_c[1]]:
				_fan(host, cp, cp.direction_to(host.pilot), 2, 0.34, 228.0, 13.0, {"style":"homing", "homing_t":0.88})
		6:
			# 招式 7：时钟蓄速三连齐鸣
			for wi in 3:
				for cp in [pylons_c[0], Vector2(e.p), pylons_c[1]]:
					_fan(host, cp, cp.direction_to(host.pilot), 2, 0.16, 170.0, 12.0, {"style":"lance", "accel":90.0, "delay":float(wi) * 0.24})
