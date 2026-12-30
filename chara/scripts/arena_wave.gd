extends RefCounted
# 波次启动、10 种战术地形、9 种奇遇、敌机编队与战场机关道具逻辑（无状态委托模块）

const Display = preload("res://scripts/instruments.gd")
const Roster = preload("res://scripts/roster.gd")
const Sfx = preload("res://scripts/sfx.gd")
static func start_special_wave(host: Node2D, w: int, forced_id := "") -> void:
	host._forced_special_id = forced_id
	start_wave(host, w)
	host._forced_special_id = ""

static func _pick_special_stage(host: Node2D, w: int) -> Dictionary:
	if host._forced_special_id != "" and host.SPECIAL_STAGES.has(host._forced_special_id):
		return host.SPECIAL_STAGES[host._forced_special_id].duplicate()
	if host.tutorial_mode or w < 2 or host.is_boss_wave(w) or host.is_midboss_wave(w):
		return {}
	var ids = host.SPECIAL_STAGES.keys()
	ids.erase(host.last_special_id)
	if w < 4:
		ids.erase("titan_phalanx")
	var chosen: String = ids[host.rng.randi_range(0, ids.size() - 1)]
	return host.SPECIAL_STAGES[chosen].duplicate()

static func start_wave(host: Node2D, w: int) -> void:
	host.wave = w
	host._pity_settled = false
	host._refill_armor()
	host.wave_part_drops = 0
	host.tutorial_test_fired = false
	host.phase = "combat"
	host.inside = false
	host.editing = false
	host.return_to_shop = false
	host.return_to_hub = false
	host.latch_fire_release()
	if is_instance_valid(host.panel_node):
		host.panel_node.visible = false
	host.theme = Roster.theme_for_wave(host.wave, host.is_boss_wave(host.wave))
	host.pilot = Vector2(148, host.FIELD.get_center().y)
	host.aim = Vector2.RIGHT
	host.invuln = 0.9
	host.dash_cd = 0.0
	host.dash_t = 0.0
	host.dash_ghosts.clear()
	host.skill_energy = minf(host.SKILL_ENERGY_MAX, host.SKILL_COST_BASIC + host.tech_start_skill_energy)
	host.skill_ready_flash = 0.0
	host.skill_ready_tier = 0
	host.last_skill_overcharged = false
	host.overdrive_t = 0.0
	host.vortex_rebound_cd = 0.0
	host.siphon_oc_cd = 0.0
	host.leech_mod_cd = 0.0
	host.pylons.clear()
	host.pylon_beams.clear()
	host.slash_trails.clear()
	host.skill_domes.clear()
	host.skill_vortexes.clear()
	host._saved_bench_state = {}
	host.shake_trauma = 0.0
	host.hitstop_t = 0.0
	host.shots.clear()
	host.events.reset()
	host.dummy_effects.clear()
	host.enemy_shots.clear()
	host._clear_boss_effects()
	if host.is_boss_wave(w):
		host.last_boss_id = host.boss_id_for_wave(w)
	host.pending_spawns.clear()
	host.spawn_portals.clear()
	host.wave_timer = 0.0
	host.sparks.clear()
	host.ripples.clear()
	host.bursts.clear()
	host.popups.clear()
	host.impact_slashes.clear()
	host.pickups.clear()
	host.proc_wait.clear()
	host.stop_beam()
	host.beam.reset()
	host.fade_paths.clear()
	host.fade_t = 0.0
	host.plan = host.board.compile_plan()
	host.plan.capacity = int(host.plan.capacity) + host.tech_bonus_capacity
	host.ammo = host.plan.capacity
	host.fuel_used = 0.0
	host.reload_left = 0.0
	host.cooldown = 0.0
	host.special_stage = _pick_special_stage(host, host.wave)
	if not host.special_stage.is_empty():
		host.last_special_id = String(host.special_stage.id)
	host.special_timer = 4.5
	host.surge_free_ammo_t = 0.0
	host.grid_lasers.clear()
	host.exit_gate.clear()
	build_obstacles(host, host.wave)
	if host.is_boss_wave(host.wave):
		if host.last_boss_id == "starfall_seraph":
			host.pilot = Vector2(host.FIELD.get_center().x, host.FIELD.end.y - 96.0)
			host.aim = Vector2.UP
		elif host.last_boss_id in ["hive_sovereign", "chrono_monolith"]:
			host.pilot = Vector2(host.FIELD.position.x + 150.0, host.FIELD.get_center().y)
			host.aim = Vector2.RIGHT
	spawn_tactical_props(host, host.wave)
	setup_sector_event(host, host.wave)
	spawn_wave_enemies(host, host.wave)
	if String(host.special_stage.get("id", "")) == "bounty_blitz":
		for ci in 2:
			if not host.pending_spawns.is_empty():
				host.pending_spawns.pop_back()
			elif not host.spawn_portals.is_empty():
				host.spawn_portals.pop_back()
			var cp = free_spawn_pos(host, host.FIELD.get_center().x + 60.0, host.FIELD.end.x - 80.0, 26.0)
			host.enemies.append(make_enemy(host, "courier", cp))
	host.transition_t = 0.26
	var wave_head = ("无尽第 %d 回合" % host.wave) if host.endless_mode else ("第 %d / %d 回合" % [host.wave, host.campaign_max_waves()])
	if host.is_boss_wave(w):
		var archetype: Dictionary = Roster.BOSS_ARCHETYPES[host.last_boss_id]
		wave_head = "第 %d 回合 · %s" % [w, archetype.name]
	elif host.is_midboss_wave(w):
		wave_head = "第 %d 回合 · 指挥官遭遇战" % w
	elif not host.special_stage.is_empty():
		wave_head = "第 %d 回合 · ★ %s" % [w, String(host.special_stage.name)]
	if host._is_milestone():
		host.announce("⚠ 深渊跃迁 · 第 %d 阶" % host.endless_tier(), 2.8)
	else:
		host.announce(wave_head, 2.0)
	host.warden_blocks = 0
	host.combo_count = 0
	host.combo_timer = 0.0
	if is_instance_valid(host.sfx):
		if host.is_boss_wave(host.wave):
			host.sfx.set_bgm(Sfx.boss_track_for(host.last_boss_id, host.wave, false), 0.50)
		elif host.is_midboss_wave(host.wave):
			host.sfx.set_bgm(Sfx.boss_track_for("commander", host.wave, true), 0.50)
		else:
			host.sfx.set_bgm(Sfx.combat_track_for_wave(host.wave, host.campaign_max_waves(), host.endless_mode), 1.05)

static func spawn_mirrors(host: Node2D, w: int) -> void:
	host.mirrors.clear()
	var cx: float = host.FIELD.get_center().x
	var cy: float = host.FIELD.get_center().y
	if String(host.special_stage.get("id", "")) == "mirror_labyrinth":
		var lab_cands = [
			{"c": Vector2(cx - 210.0, cy - 180.0), "ang": PI * 0.25},
			{"c": Vector2(cx - 210.0, cy + 180.0), "ang": -PI * 0.25},
			{"c": Vector2(cx + 20.0, cy - 220.0), "ang": -PI * 0.22},
			{"c": Vector2(cx + 20.0, cy + 220.0), "ang": PI * 0.22},
			{"c": Vector2(cx + 250.0, cy - 140.0), "ang": PI * 0.28},
			{"c": Vector2(cx + 250.0, cy + 140.0), "ang": -PI * 0.28}
		]
		for cd in lab_cands:
			var cp: Vector2 = cd.c
			var dm = Vector2.from_angle(float(cd.ang))
			host.mirrors.append({"a": cp - dm * 46.0, "b": cp + dm * 46.0, "n": dm.orthogonal().normalized()})
		return
	if host.terrain_id == 2 and not host.is_boss_wave(w):
		for side in [-1, 1]:
			var cp = Vector2(cx + side * 280, cy - side * 110)
			var dm = Vector2.from_angle(side * PI * 0.25)
			host.mirrors.append({"a":cp - dm * 46.0, "b":cp + dm * 46.0, "n":dm.orthogonal()})
	if w < 2:
		return
	var len_h = 44.0
	var candidates = [
		{"c": Vector2(cx - 50.0, cy - 205.0), "ang": PI * 0.25},
		{"c": Vector2(cx - 50.0, cy + 205.0), "ang": -PI * 0.25}
	]
	if host.is_boss_wave(w):
		if host.boss_id_for_wave(w) == "starfall_seraph":
			candidates = [
				{"c": Vector2(cx - 385.0, cy + 20.0), "ang": -PI * 0.22},
				{"c": Vector2(cx + 385.0, cy + 20.0), "ang": PI * 0.22}
			]
		else:
			candidates = [
				{"c": Vector2(cx - 80.0, cy - 220.0), "ang": PI * 0.22},
				{"c": Vector2(cx - 80.0, cy + 220.0), "ang": -PI * 0.22}
			]
	var max_m = 1 if w == 2 else 2
	for i in mini(max_m, candidates.size()):
		var c_p: Vector2 = candidates[i].c
		var dir_m = Vector2.from_angle(float(candidates[i].ang))
		var a_p = c_p - dir_m * len_h
		var b_p = c_p + dir_m * len_h
		var blocked = false
		for ob in host.obstacles:
			if host._ray_rect_t(a_p, dir_m, ob.grow(14.0), len_h * 2.0) < len_h * 2.0:
				blocked = true
				break
		if not blocked:
			host.mirrors.append({"a": a_p, "b": b_p, "n": dir_m.orthogonal().normalized()})

static func _make_prop(host: Node2D, kind: String, pos: Vector2, idx_seed: int) -> Dictionary:
	var max_hp = 24.0 if kind == "barrel_tnt" else (22.0 if kind == "barrel_cryo" else (14.0 if kind == "energy_orb" else (30.0 if kind == "decoy_beacon" else (38.0 if kind == "crystal" else 34.0))))
	return {
		"id": -(host.wave * 100 + idx_seed + 1),
		"kind": kind,
		"p": pos,
		"hp": max_hp,
		"max_hp": max_hp,
		"radius": 19.0 if kind.begins_with("barrel_") else 18.0,
		"flash": 0.0,
		"fuse_t": 0.0,
		"fuse_max_t": 0.38,
		"active_t": 0.0
	}

static func spawn_tactical_props(host: Node2D, w: int) -> void:
	host.props.clear()
	var kinds: Array = []
	var sid = String(host.special_stage.get("id", ""))
	if sid == "powder_keg":
		kinds = ["barrel_tnt", "barrel_tnt", "barrel_tnt", "barrel_cryo", "barrel_tnt", "barrel_cryo", "barrel_tnt"]
	elif sid == "overclock_arena":
		kinds = ["energy_orb", "energy_orb", "energy_orb", "barrel_cryo"]
	elif sid == "titan_phalanx":
		kinds = ["barrel_tnt", "barrel_cryo", "barrel_tnt", "barrel_cryo", "barrel_tnt"]
	elif sid == "swarm_tide":
		kinds = ["barrel_tnt", "barrel_cryo", "capacitor"]
	elif w == 1:
		kinds = ["barrel_tnt", "barrel_tnt"]
	elif w == 2:
		kinds = ["barrel_tnt", "barrel_cryo", "capacitor"]
	else:
		kinds = ["barrel_tnt", "barrel_cryo", "decoy_beacon", "capacitor"]
	for i in kinds.size():
		var pos = free_spawn_pos(host, host.FIELD.position.x + 210.0, host.FIELD.end.x - 170.0, 42.0)
		for _retry in 3:
			var too_close = false
			for pr in host.props:
				if pos.distance_to(Vector2(pr.p)) < 96.0:
					too_close = true
					break
			if not too_close:
				break
			pos = free_spawn_pos(host, host.FIELD.position.x + 190.0, host.FIELD.end.x - 160.0, 38.0)
		host.props.append(_make_prop(host, String(kinds[i]), pos, i))

static func setup_sector_event(host: Node2D, w: int) -> void:
	host.in_overcharge_zone = false
	var kind = "overcharge" if (w % 2 == 1 or host.is_boss_wave(w)) else "bounty_beacon"
	var pos = free_spawn_pos(host, host.FIELD.position.x + 190.0, host.FIELD.end.x - 240.0, 86.0 if kind == "overcharge" else 56.0)
	if kind == "overcharge":
		var oc_dur = host.rng.randf_range(11.0, 16.0)
		var oc_cap = 6 if host.is_boss_wave(w) else 4
		host.sector_event = {"kind": "overcharge", "name": "过载充能圈", "p": pos, "radius": 82.0,
			"timer": oc_dur, "duration": oc_dur, "triggers_left": oc_cap, "max_triggers": oc_cap}
	else:
		var bc_cap = 4 if (host.is_midboss_wave(w) or host.is_boss_wave(w)) else 3
		var sr_lim = 28.0 if (host.is_midboss_wave(w) or host.is_boss_wave(w)) else (18.0 if w <= 4 else (20.0 if w <= 8 else 22.0))
		host.sector_event = {"kind": "bounty_beacon", "name": "信用信标×%d" % bc_cap, "p": pos, "radius": 52.0,
			"capture_req": 2.0, "capture_t": 0.0, "capturing": false, "reward": 10,
			"triggers_left": bc_cap, "max_triggers": bc_cap, "speedrun_limit": sr_lim}

static func build_obstacles(host: Node2D, w: int) -> void:
	host._detour_grid = null
	# setup_run 也经由 start_wave 重建场地，旧的掩体下标不再有效。
	host._clear_obstacle_hits()
	host.obstacles.clear()
	host.terrain_name = ""
	# 专属场地不改写上一个普通地形，避免回到普通场地时重抽同款。
	if String(host.special_stage.get("id", "")) == "mirror_labyrinth":
		host._cover(-86, 0, 48, 116)
		host._cover(119, 0, 48, 116)
	elif host.is_boss_wave(w):
		var bid = host.boss_id_for_wave(w)
		match bid:
			"hive_sovereign":
				# 专属地形「登舰甲板掩体」：左中交错防爆隔舱，留出右侧整面母舰巨壁与护卫空战走廊
				host._cover(-328, -138, 52, 114)
				host._cover(-328, 138, 52, 114)
				host._cover(-68, 0, 56, 132)
			"starfall_seraph":
				# 专属地形「星穹观星廊」：开阔纵版弹幕舞台 + 底部左右双矮庇护墩，顶部留给千像素炽天使巨翼
				host._cover(-285, 158, 84, 38)
				host._cover(285, 158, 84, 38)
			"chrono_monolith":
				# 专属地形「日晷回廊」：偏左环列四座日晷石柱，右侧整面盘踞巨型时轮方碑星盘
				host._cover(-300, -142, 52, 90)
				host._cover(-300, 142, 52, 90)
				host._cover(-24, -142, 52, 90)
				host._cover(-24, 142, 52, 90)
			_:
				for side in [-1, 1]:
					host._cover(-292, side * 131, 56, 118)
					host._cover(278, side * 131, 56, 118)
	else:
		var next = host.rng.randi_range(0, host.TERRAIN_NAMES.size() - (2 if host.terrain_id >= 0 else 1))
		if host.terrain_id >= 0 and next >= host.terrain_id:
			next += 1
		host.terrain_id = next
		host.terrain_name = host.TERRAIN_NAMES[host.terrain_id]
		_build_terrain(host)
	spawn_mirrors(host, w)

static func _build_terrain(host: Node2D) -> void:
	match host.terrain_id:
		0:
			for side in [-1, 1]:
				host._cover(-186, side * 112, 48, 126)
				host._cover(316, side * 149, 52, 92)
			host._cover(91, 0, 72, 128)
		1:
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					host._cover(sx * 234, sy * 183, 176, 42)
					host._cover(sx * 301, sy * 116, 42, 92)
		2:
			for side in [-1, 1]:
				for i in 4:
					host._cover(side * (320 - 160 * i), side * (200 - 62 * i), 68, 42)
		3:
			for side in [-1, 1]:
				host._cover(210 * side, 0, 152, 112)
				for sy in [-1, 1]:
					host._cover(210 * side, 77 * sy, 92, 42)
		4:
			host._cover(-324, -158, 54, 76)
			host._cover(-276, 96, 48, 94)
			host._cover(-141, -35, 62, 84)
			host._cover(-88, 177, 58, 50)
			host._cover(34, -169, 66, 58)
			host._cover(115, 54, 54, 86)
			host._cover(255, -88, 50, 96)
			host._cover(344, 149, 76, 62)
		5:
			for side in [-1, 1]:
				host._cover(side * 104, side * 100, 248, 44)
				host._cover(side * 250, side * 27, 44, 190)
				host._cover(side * 311, -side * 90, 166, 44)
				host._cover(-side * 42, side * 150, 44, 144)
		6:
			# Z、T、L 三组相邻方格按行列合并。
			host._cover(-288, -158, 112, 56)
			host._cover(-232, -102, 112, 56)
			host._cover(-70, 94, 168, 56)
			host._cover(-70, 150, 56, 56)
			host._cover(234, -40, 56, 168)
			host._cover(290, 16, 56, 56)
		7:
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					host._cover(sx * 142, sy * 192, 140, 40)
					host._cover(sx * 192, sy * 122, 40, 100)
		8:
			for i in 6:
				host._cover(-340 + 136 * i, 78 if i % 2 else -78, 32, 268)
		9:
			for side in [-1, 1]:
				host._cover(340 * side, 0, 56, 48)
				host._cover(0, 210 * side, 56, 48)
				for sy in [-1, 1]:
					host._cover(170 * side, 105 * sy, 56, 48)

static func free_spawn_pos(host: Node2D, min_x: float, max_x: float, radius: float) -> Vector2:
	var pad_y: float = maxf(52.0, radius + 26.0)
	var min_y: float = host.FIELD.position.y + pad_y
	var eff_max_x: float = max_x
	if host.is_boss_wave(host.wave):
		var t_bid = host.boss_id_for_wave(host.wave)
		if t_bid == "starfall_seraph":
			min_y = maxf(min_y, host.FIELD.position.y + 236.0 + radius)
		elif t_bid in ["hive_sovereign", "chrono_monolith"]:
			eff_max_x = minf(eff_max_x, host.FIELD.end.x - 196.0 - radius)
	eff_max_x = maxf(min_x + 40.0, eff_max_x)
	for _attempt in 40:
		var cand = Vector2(host.rng.randf_range(min_x, eff_max_x), host.rng.randf_range(min_y, host.FIELD.end.y - pad_y))
		var ok = cand.distance_to(host.pilot) > 220.0
		for ob in host.obstacles:
			if ob.grow(radius + 12.0).has_point(cand):
				ok = false
				break
		for e in host.enemies:
			if cand.distance_to(e.p) < radius + float(e.radius) + 28.0:
				ok = false
				break
		if ok:
			for pr in host.props:
				if cand.distance_to(Vector2(pr.p)) < radius + float(pr.radius) + 28.0:
					ok = false
					break
		if ok:
			return cand
	# 密集地形下随机采样可能耗尽，至少保证落点不在墙内。
	return host.push_out_of_obstacles(Vector2(max_x - 40.0, host.FIELD.get_center().y), radius)

static func make_enemy(host: Node2D, kind: String, pos: Vector2, elite_mod := "") -> Dictionary:
	var depth = mini(host.wave, host.campaign_max_waves())
	var endless_n = maxi(0, host.wave - depth)
	var difficulty_hp = lerpf(1.0, float(host.diff_data.enemy_hp_mult), host.diff_wave_ramp(host.wave))
	var hp_mult: float = difficulty_hp * (1.0 + (depth - 1) * 0.14) * pow(1.09, endless_n)
	var base_hp = 65.0
	var radius = 19.0
	var speed = 112.0
	var fire_cd = 1.4
	if kind == "bastion":
		base_hp = 135.0
		radius = 26.0
		speed = 58.0
		fire_cd = 1.9
	elif kind == "courier":
		base_hp = 90.0
		radius = 20.0
		speed = 158.0
		fire_cd = 99.0
		elite_mod = ""
	elif kind == "sniper":
		base_hp = 80.0
		radius = 21.0
		speed = 82.0
		fire_cd = 2.2
	elif kind == "warden":
		base_hp = 110.0
		radius = 24.0
		speed = 76.0
		fire_cd = 1.75
	elif kind == "commander":
		var cmd_tier = 1.0 + maxf(0.0, float(depth - 3) * 0.22)
		base_hp = 720.0 * difficulty_hp * cmd_tier * pow(1.10, endless_n)
		hp_mult = 1.0
		radius = 34.0
		speed = 112.0
		fire_cd = 1.50
		elite_mod = ""
	elif kind == "hive_guard":
		base_hp = 155.0 * difficulty_hp * (1.0 + maxf(0.0, float(depth - 4) * 0.14)) * pow(1.09, endless_n)
		hp_mult = 1.0
		radius = 20.0
		speed = 122.0
		fire_cd = 1.55
		elite_mod = ""
	elif kind == "chrono_anchor":
		base_hp = 190.0 * difficulty_hp * (1.0 + maxf(0.0, float(depth - 4) * 0.14)) * pow(1.09, endless_n)
		hp_mult = 1.0
		radius = 21.0
		speed = 0.0
		fire_cd = 99.0
		elite_mod = ""
	elif kind == "boss":
		var boss_tier = 1.0 + maxf(0.0, float(depth - 7) * 0.12)
		if host.wave < host.campaign_max_waves() and host.is_boss_wave(host.wave):
			boss_tier *= 0.72
		var b_id = host.boss_id_for_wave(host.wave)
		var b_meta: Dictionary = Roster.BOSS_ARCHETYPES[b_id]
		var titan_hp_mult = float(b_meta.get("hp_mult", 1.0))
		base_hp = 2175.0 * difficulty_hp * boss_tier * titan_hp_mult * pow(1.11, endless_n)
		hp_mult = 1.0
		radius = 60.0 if bool(b_meta.get("titan", false)) else 46.0
		speed = 74.0 if bool(b_meta.get("titan", false)) else 68.0
		fire_cd = 1.5
		elite_mod = ""
	if elite_mod != "":
		hp_mult *= 1.62
		if elite_mod == "swift":
			speed *= 1.35
			fire_cd *= 0.78
	var sid_e = String(host.special_stage.get("id", ""))
	if sid_e == "swarm_tide" and kind in ["scout", "sniper"]:
		hp_mult *= 0.44
		speed *= 1.12
	elif sid_e == "hyper_rush" and kind not in ["boss", "commander"]:
		speed *= 1.18
	var max_h = roundf(base_hp * hp_mult * pow(1.18, float(host.endless_tier())))
	var sh_max = roundf(max_h * 0.38) if elite_mod == "shielded" else 0.0
	if kind == "commander":
		sh_max = roundf(max_h * 0.15)
	var unit = {
		"id": host.rng.randi(),
		"kind": kind,
		"elite": elite_mod,
		"p": pos,
		"v": Vector2.ZERO,
		"hp": max_h,
		"max_hp": max_h,
		"shield_hp": sh_max,
		"shield_max": sh_max,
		"radius": radius + (3.0 if elite_mod != "" else 0.0),
		"speed": speed * host.eff_enemy_speed_mult(),
		"slow_t": 0.0, "slow_mult": 1.0,
		"stun_t": 0.0,
		"escape_t": 16.0 if kind == "courier" else 0.0,
		"flash": 0.0,
		"fire_cd": host.rng.randf_range(0.6, fire_cd),
		"ai_t": host.rng.randf_range(0.0, TAU),
		"telegraph": 0.0,
		"aim_dir": Vector2.LEFT,
		"pattern": 0,
		"phase2": false,
		"sweep_t": 0.0,
		"sweep_angle": PI,
		"sweep_dir": 1.0
	}
	if kind == "warden":
		unit.shield_angle = PI
	elif kind == "boss":
		var id = host.boss_id_for_wave(host.wave)
		var data: Dictionary = Roster.BOSS_ARCHETYPES[id]
		var layers = 3 if id == "abyss_forge" else 0
		unit.merge({"boss_id":id, "boss_name":data.name, "boss_codename":data.codename, "boss_accent":data.accent,
			"titan":bool(data.get("titan", false)),
			"phase_invuln":0.0, "vuln_t":0.0, "armor_layers":layers, "armor_layers_max":layers,
			"armor_cd":0.0, "fire_boost":1.0, "charge_t":0.0, "charge_dmg":0.0, "charge_cd":10.0,
			"tp_cd":7.5, "tp_telegraph":0.0, "tp_target":pos, "hazard_cd":3.0, "cryo_marks":0,
			"node_cd":0.0, "nodes_started":false,
			"hive_cd":1.6, "hive_broken_t":0.0,
			"chrono_phase":"hyper", "chrono_t":8.0, "chrono_anchors_cd":1.2,
			"last_pat":-1, "orbit_dir":1.0, "orbit_flip_cd":4.2,
			"rush_cd":5.8, "rush_warn":0.0, "rush_t":0.0, "rush_rec":0.0,
			"rush_dir":Vector2.LEFT, "rush_target":pos, "rush_wake_t":0.0,
			"anchor_idx":0, "anchor_cd":4.6,
			"blink_cd":4.5, "blink_warn":0.0, "blink_target":pos,
			"break_val":0.0, "break_max":100.0, "break_t":0.0, "break_dur":0.0,
			"break_immune_t":0.0, "break_dmg_taken":0.0, "break_count":0,
			"break_deep":false, "break_rebooted":false, "mech_streak":0,
			"seraph_over_cd":5.5, "seraph_over_t":0.0, "seraph_over_nodes":[], "seraph_over_pair":0})
		if layers > 0:
			unit.shield_max = roundf(max_h * 0.15)
			unit.shield_hp = unit.shield_max
	return unit

static func queue_portal(host: Node2D, kind: String, pos: Vector2, delay := 0.9, elite_mod := "") -> void:
	var col = Display.RED
	if kind == "bastion":
		col = Color("FF984F")
	elif kind == "sniper":
		col = Display.IRIS
	elif kind == "warden":
		col = Display.CYAN
	elif kind == "commander":
		col = Color("DA7BFF")
	elif kind == "boss":
		col = Color("C86BFF")
	if elite_mod != "":
		col = Display.GOLD
	host.spawn_portals.append({"kind": kind, "elite": elite_mod, "p": pos, "t": delay, "max_t": delay, "color": col})

static func spawn_wave_enemies(host: Node2D, w: int) -> void:
	host.enemies.clear()
	host.pending_spawns.clear()
	host.spawn_portals.clear()
	if host.is_boss_wave(w):
		var bid = host.boss_id_for_wave(w)
		var bpos = Vector2(host.FIELD.end.x - 210.0, host.FIELD.get_center().y)
		if bid == "starfall_seraph":
			bpos = Vector2(host.FIELD.get_center().x, host.FIELD.position.y + 126.0)
		elif bid in ["hive_sovereign", "chrono_monolith"]:
			bpos = Vector2(host.FIELD.end.x - 104.0, host.FIELD.get_center().y)
		queue_portal(host, "boss", bpos, 1.0)
		return
	var extra = int(host.diff_data.extra_enemies)
	var abyss = int(host.diff_data.level) >= 5
	if w <= 2 and not abyss:
		extra = 0 if w == 1 and int(host.diff_data.level) <= 3 else mini(1, extra)
	if host.is_midboss_wave(w):
		queue_portal(host, "commander", host.push_out_of_obstacles(Vector2(host.FIELD.end.x - 220, host.FIELD.get_center().y), 34.0), 0.95)
		var escorts = ["scout", "sniper", "bastion"] if w < 4 else ["scout", "warden", "sniper", "bastion"]
		var esc_n = mini(5, 2 + extra + int(abyss and w == 3))
		var escort_chance = host._extra_elite_chance(w, esc_n, int(esc_n > 2))
		for i in esc_n:
			var ek: String = escorts[i % escorts.size()]
			var mod = "swift" if i >= 2 and i == esc_n - 1 else ""
			if mod == "" and escort_chance > 0.0 and host.rng.randf() < escort_chance:
				mod = "swift"
			if i < 2:
				queue_portal(host, ek, free_spawn_pos(host, host.FIELD.get_center().x + 20, host.FIELD.end.x - 90, 28.0), 0.75 + i * 0.22, mod)
			else:
				host.pending_spawns.append({"kind": ek, "elite": mod, "at": 4.2 + float(i - 2) * 3.4})
		return
	var sid = String(host.special_stage.get("id", ""))
	if sid == "swarm_tide":
		var base_n = 5 + mini(w, 6) + extra
		var swarm_total = clampi(roundi(float(base_n) * 2.5), 14, 24)
		var vg_s = mini(swarm_total, 6)
		var swarm_chance = host._extra_elite_chance(w, swarm_total, 1)
		for i in swarm_total:
			var sk = "sniper" if (w >= 2 and i % 6 == 5) else "scout"
			var emod_s = "swift" if i == swarm_total - 1 or (swarm_chance > 0.0 and host.rng.randf() < swarm_chance) else ""
			if i < vg_s:
				var sp_p = free_spawn_pos(host, host.FIELD.get_center().x - 60, host.FIELD.end.x - 56, 22.0)
				queue_portal(host, sk, sp_p, 0.35 + float(i) * 0.10, emod_s)
			else:
				var batch_s = (i - vg_s) / 4
				host.pending_spawns.append({"kind": sk, "elite": emod_s, "at": 3.8 + float(batch_s) * 3.8 + float((i - vg_s) % 4) * 0.22})
		return
	if sid == "titan_phalanx":
		var ph_total = mini(11, 5 + mini(w, 4) + extra)
		var ph_pool = ["bastion", "warden", "bastion", "sniper", "warden"] if w >= 4 else ["bastion", "scout", "sniper"]
		var ph_chance = host._extra_elite_chance(w, ph_total, 2)
		var vg_p = mini(ph_total, 4)
		for i in ph_total:
			var pk: String = ph_pool[i % ph_pool.size()]
			var emod_p = "shielded" if w >= 4 and (i >= ph_total - 2 or (ph_chance > 0.0 and host.rng.randf() < ph_chance)) else ""
			if i < vg_p:
				queue_portal(host, pk, free_spawn_pos(host, host.FIELD.get_center().x - 20, host.FIELD.end.x - 68, 28.0), 0.50 + float(i) * 0.16, emod_p)
			else:
				var batch_p = (i - vg_p) / 3
				host.pending_spawns.append({"kind": pk, "elite": emod_p, "at": 4.8 + float(batch_p) * 4.8 + float((i - vg_p) % 3) * 0.35})
		return
	var total = mini(14, 5 + mini(w, 6) + extra)
	var kinds = ["scout", "bastion"]
	var elite_mods = ["swift", "splitter"]
	if w >= 2:
		kinds.append("sniper")
	if w >= 4:
		kinds.append("warden")
		elite_mods.append("shielded")
	var list = []
	for i in total:
		if i == 0:
			list.append("scout")
		elif i == 1:
			list.append("bastion")
		elif i == 2 and w >= 2:
			list.append("sniper")
		elif i == 3 and w >= 4:
			list.append("warden")
		else:
			list.append(kinds[host.rng.randi() % kinds.size()])
	var elite_slots = clampi(roundi(float(total) * 0.65), 3, total - 1) if sid == "elite_frenzy" else clampi(w - 1, 0, 2)
	var elite_chance = host._extra_elite_chance(w, total, elite_slots)
	var vanguard = mini(list.size(), 3 if w == 1 else 4)
	for i in list.size():
		var emod = ""
		if abyss and w == 1 and i == list.size() - 1:
			list[i] = "scout"
			emod = "swift"
		elif i >= list.size() - elite_slots or (elite_chance > 0.0 and host.rng.randf() < elite_chance):
			emod = elite_mods[host.rng.randi() % elite_mods.size()]
		if i < vanguard:
			var pos = free_spawn_pos(host, host.FIELD.get_center().x - 40, host.FIELD.end.x - 64, 28.0)
			queue_portal(host, list[i], pos, 0.45 + i * 0.16, emod)
		else:
			var batch = (i - vanguard) / 3
			host.pending_spawns.append({"kind": list[i], "elite": emod, "at": 4.6 + float(batch) * 5.0 + float((i - vanguard) % 3) * 0.35})

static func _detonate_barrel_tnt(host: Node2D, pp: Vector2) -> void:
	var blast_r = 148.0
	var dmg_e: float = 115.0 * host.effective_damage_mult()
	if host.bursts.size() < host.MAX_BURSTS:
		host.bursts.append({"p": pp, "time": 0.28})
	if host.ripples.size() < host.budget.effective_max_ripples():
		host.ripples.append({"p": pp, "life": 0.40, "max_life": 0.40, "radius": blast_r, "color": Display.HOT})
	host.play_sfx("barrel_boom", host.rng.randf_range(0.92, 1.08), 80)
	host.add_blast_shake(0.24)
	host.spawn_popup(pp, "💥 炸药桶轰爆!", Display.HOT, 15)
	# 对敌高伤 + 强力击退（撞墙/撞掩体触发额外撞墙伤 + 0.7s 眩晕！）
	for ei in range(host.enemies.size() - 1, -1, -1):
		var e: Dictionary = host.enemies[ei]
		if float(e.hp) <= 0.0:
			continue
		var dist = Vector2(e.p).distance_to(pp)
		if dist <= blast_r + float(e.radius):
			host.damage_enemy(ei, dmg_e, Vector2(e.p), "skill")
			if ei < host.enemies.size() and float(host.enemies[ei].hp) > 0.0 and String(host.enemies[ei].kind) not in ["boss", "prism_node"]:
				var kdir = pp.direction_to(Vector2(host.enemies[ei].p))
				if kdir.is_zero_approx():
					kdir = Vector2.RIGHT
				var cur_pos = Vector2(host.enemies[ei].p)
				var er: float = float(host.enemies[ei].radius)
				var slammed = false
				for _ks in 4:
					var step_raw = cur_pos + kdir * 18.5
					var step_clamped = host.push_out_of_obstacles(step_raw, er)
					cur_pos = step_clamped
					if step_raw.distance_to(step_clamped) > 4.0:
						slammed = true
						break
				host.enemies[ei].p = cur_pos
				if host.advancing_shots and not bool(host.enemies[ei].get("titan", false)):
					host._enemy_grid.insert(ei, cur_pos, er + 7.0)
				if slammed:
					host.enemies[ei]["stun_t"] = maxf(float(host.enemies[ei].get("stun_t", 0.0)), 0.70)
					host.damage_enemy(ei, 22.0 * host.effective_damage_mult(), cur_pos, "skill")
					host.spawn_popup(cur_pos + Vector2(0, -16), "💫 撞墙 +22!", Display.GOLD, 12)
	# 双刃剑：若玩家未无敌且站在爆炸圈内也会受伤！
	if host.invuln <= 0.0 and host.player_core_pos().distance_to(pp) <= blast_r + host.CORE_HIT_RADIUS:
		host.hurt_player(24.0 * host.eff_enemy_dmg_mult())
		host.spawn_popup(host.pilot + Vector2(0, -18), "⚠ 炸药波及!", Display.RED, 13)
	# 连锁引爆邻近炸药桶 / 液氮桶
	for pi in range(host.props.size() - 1, -1, -1):
		var op: Dictionary = host.props[pi]
		if Vector2(op.p).distance_to(pp) <= blast_r + float(op.radius):
			var okind = String(op.get("kind", ""))
			if okind == "barrel_tnt":
				if float(op.get("fuse_t", 0.0)) <= 0.0:
					op.hp = 0.0
					op.fuse_t = 0.14
					op["fuse_max_t"] = 0.14
			elif okind == "barrel_cryo":
				var cp: Vector2 = op.p
				host.props.remove_at(pi)
				_detonate_barrel_cryo(host, cp)
	var sp_n: int = mini(16, maxi(0, host.budget.effective_max_sparks() - host.sparks.size()))
	for _s in sp_n:
		host.sparks.append({"p": pp, "v": Vector2.RIGHT.rotated(host.rng.randf() * TAU) * host.rng.randf_range(90, 290), "life": host.rng.randf_range(0.18, 0.36)})

static func _detonate_barrel_cryo(host: Node2D, pp: Vector2) -> void:
	var cryo_r = 156.0
	if host.ripples.size() < host.budget.effective_max_ripples():
		host.ripples.append({"p": pp, "life": 0.42, "max_life": 0.42, "radius": cryo_r, "color": Color("80F2FF")})
	host.play_sfx("frost_trail", 0.92, 60)
	host.spawn_popup(pp, "❄ 液氮冰爆 · 清弹减速!", Color("80F2FF"), 14)
	# 清除范围内所有敌方弹幕
	for si in range(host.enemy_shots.size() - 1, -1, -1):
		if Vector2(host.enemy_shots[si].p).distance_to(pp) <= cryo_r:
			host.enemy_shots.remove_at(si)
	# 重度减速 + 易伤范围内全部敌机
	for e in host.enemies:
		if float(e.hp) > 0.0 and Vector2(e.p).distance_to(pp) <= cryo_r + float(e.radius):
			host.apply_slow(e, 3.5, 0.40)
			e["vuln_t"] = maxf(float(e.get("vuln_t", 0.0)), 3.5)

static func advance_props(host: Node2D, dt: float) -> void:
	for pi in range(host.props.size() - 1, -1, -1):
		if pi >= host.props.size():
			continue
		var pr: Dictionary = host.props[pi]
		pr["flash"] = maxf(0.0, float(pr.get("flash", 0.0)) - dt)
		var kind = String(pr.get("kind", ""))
		if kind == "barrel_tnt" and float(pr.get("fuse_t", 0.0)) > 0.0:
			pr.fuse_t = float(pr.fuse_t) - dt
			if float(pr.fuse_t) <= 0.0:
				var pp: Vector2 = pr.p
				host.props.remove_at(pi)
				_detonate_barrel_tnt(host, pp)
		elif kind == "energy_orb":
			if Vector2(pr.p).distance_to(host.pilot) <= float(pr.radius) + 22.0:
				var op_p: Vector2 = pr.p
				host.props.remove_at(pi)
				_trigger_energy_orb(host, op_p)
		elif kind == "decoy_beacon" and float(pr.get("active_t", 0.0)) > 0.0:
			pr.active_t = float(pr.active_t) - dt
			# 电磁诱饵微幅偏折 180px 内敌弹
			for s in host.enemy_shots:
				var d: float = Vector2(s.p).distance_to(Vector2(pr.p))
				if d > 12.0 and d <= 180.0:
					var pull_dir = Vector2(s.p).direction_to(Vector2(pr.p))
					s.v = (Vector2(s.v) + pull_dir * (190.0 * dt)).normalized() * Vector2(s.v).length()
			if float(pr.active_t) <= 0.0:
				host.props.remove_at(pi)

static func _advance_special_stage(host: Node2D, dt: float) -> void:
	var sid = String(host.special_stage.get("id", ""))
	if sid == "":
		return
	if sid == "powder_keg":
		host.special_timer -= dt
		if host.special_timer <= 0.0:
			host.special_timer = 7.0
			if host.props.size() < 10:
				for k in 2:
					if host.props.size() >= 10:
						break
					var kind = "barrel_tnt" if k == 0 else "barrel_cryo"
					var pos = free_spawn_pos(host, host.FIELD.position.x + 200.0, host.FIELD.end.x - 160.0, 42.0)
					host.props.append(_make_prop(host, kind, pos, host.props.size() + 30))
					if host.ripples.size() < host.budget.effective_max_ripples():
						host.ripples.append({"p": pos, "life": 0.30, "max_life": 0.30, "radius": 38.0, "color": Display.HOT if k == 0 else Color("80F2FF")})
	elif sid == "overclock_arena":
		host.special_timer -= dt
		if host.special_timer <= 0.0:
			host.special_timer = 6.5
			var orb_n = 0
			for pr in host.props:
				if String(pr.get("kind", "")) == "energy_orb":
					orb_n += 1
			if orb_n < 4:
				var opos = free_spawn_pos(host, host.FIELD.position.x + 220.0, host.FIELD.end.x - 180.0, 38.0)
				host.props.append(_make_prop(host, "energy_orb", opos, host.props.size() + 60))
				if host.ripples.size() < host.budget.effective_max_ripples():
					host.ripples.append({"p": opos, "life": 0.35, "max_life": 0.35, "radius": 44.0, "color": Display.MINT})
	elif sid == "laser_grid":
		host.special_timer -= dt
		if host.special_timer <= 0.0:
			host.special_timer = 5.5
			var horiz = (host.rng.randi() % 2 == 0)
			var pos_v = host.rng.randf_range(host.FIELD.position.y + 84.0, host.FIELD.end.y - 84.0) if horiz else host.rng.randf_range(host.FIELD.position.x + 140.0, host.FIELD.end.x - 140.0)
			host.grid_lasers.append({"horiz": horiz, "pos": pos_v, "half_w": 26.0, "warn_t": 1.4, "fire_t": 0.65, "hit_cd": 0.0})
		for gi in range(host.grid_lasers.size() - 1, -1, -1):
			var gl: Dictionary = host.grid_lasers[gi]
			if float(gl.warn_t) > 0.0:
				gl.warn_t = float(gl.warn_t) - dt
			else:
				gl.fire_t = float(gl.fire_t) - dt
				gl.hit_cd = maxf(0.0, float(gl.hit_cd) - dt)
				if float(gl.hit_cd) <= 0.0:
					gl.hit_cd = 0.24
					var cpos = host.player_core_pos()
					var p_hit: bool = (absf(cpos.y - float(gl.pos)) <= float(gl.half_w)) if bool(gl.horiz) else (absf(cpos.x - float(gl.pos)) <= float(gl.half_w))
					if p_hit and host.invuln <= 0.0:
						host.hurt_player(14.0 * host.eff_enemy_dmg_mult())
					for ei in range(host.enemies.size() - 1, -1, -1):
						if float(host.enemies[ei].hp) <= 0.0:
							continue
						var ep: Vector2 = host.enemies[ei].p
						var e_hit: bool = (absf(ep.y - float(gl.pos)) <= float(gl.half_w) + float(host.enemies[ei].radius)) if bool(gl.horiz) else (absf(ep.x - float(gl.pos)) <= float(gl.half_w) + float(host.enemies[ei].radius))
						if e_hit:
							host.damage_enemy(ei, 26.0, ep, "skill")
				if float(gl.fire_t) <= 0.0:
					host.grid_lasers.remove_at(gi)

static func _trigger_energy_orb(host: Node2D, pp: Vector2) -> void:
	host.surge_free_ammo_t = maxf(host.surge_free_ammo_t, 3.5)
	host.overdrive_t = maxf(host.overdrive_t, 3.5)
	host.ammo = host.plan.capacity
	host.fuel_used = 0.0
	host.reload_left = 0.0
	if host.ripples.size() < host.budget.effective_max_ripples():
		host.ripples.append({"p": pp, "life": 0.42, "max_life": 0.42, "radius": 110.0, "color": Display.MINT})
	host.spawn_impact_slash(pp, Display.GOLD, 32.0)
	host.play_sfx("fusion", 1.28, 60)
	host.spawn_popup(pp, "⚡ 超导狂潮 3.5s · 无限弹药!", Display.MINT, 14)

static func damage_prop(host: Node2D, index: int, amount: float, hit_pt: Vector2, is_laser := false, silent := false) -> void:
	if index < 0 or index >= host.props.size():
		return
	var pr: Dictionary = host.props[index]
	var pkind: String = String(pr.get("kind", ""))
	if pkind == "decoy_beacon":
		pr["flash"] = 0.10
		if float(pr.get("active_t", 0.0)) <= 0.0:
			pr["active_t"] = 4.5
			host.spawn_popup(Vector2(pr.p), "🧲 电磁诱饵启动!", Display.IRIS, 13)
			host.play_sfx("fusion", 1.24, 80)
			if host.ripples.size() < host.budget.effective_max_ripples():
				host.ripples.append({"p": pr.p, "life": 0.36, "max_life": 0.36, "radius": 120.0, "color": Display.IRIS})
		return
	if pkind == "barrel_tnt" and float(pr.get("fuse_t", 0.0)) > 0.0:
		return
	pr.hp = maxf(0.0, float(pr.hp) - amount)
	pr["flash"] = 0.08
	if float(pr.hp) > 0.001:
		if not silent:
			if is_laser:
				host.play_sfx("laser_hit_full" if host.beam_ratio >= 0.98 else "laser_hit", lerpf(0.95, 1.20, host.beam_ratio), 160)
			else:
				host.play_sfx("hit", 0.92, 95)
		return
	if pkind == "barrel_tnt":
		pr.fuse_t = 0.38
		pr["fuse_max_t"] = 0.38
		host.spawn_popup(Vector2(pr.p), "⚠ 即将引爆!", Display.RED, 13)
		host.play_sfx("deny", 1.35, 60)
		return
	var pp: Vector2 = pr.p
	host.props.remove_at(index)
	if pkind == "barrel_cryo":
		_detonate_barrel_cryo(host, pp)
		return
	if pkind == "energy_orb":
		_trigger_energy_orb(host, pp)
		return
	if pkind == "crystal":
		var blast_r = 168.0
		var blast_dmg: float = 72.0 * host.effective_damage_mult()
		if host.bursts.size() < host.MAX_BURSTS:
			host.bursts.append({"p": pp, "time": 0.25})
		if host.ripples.size() < host.budget.effective_max_ripples():
			host.ripples.append({"p": pp, "life": 0.36, "max_life": 0.36, "radius": blast_r, "color": Display.GOLD})
		for ei in range(host.enemies.size() - 1, -1, -1):
			if float(host.enemies[ei].hp) > 0.0 and Vector2(host.enemies[ei].p).distance_to(pp) <= blast_r + float(host.enemies[ei].radius):
				host.damage_enemy(ei, blast_dmg, Vector2(host.enemies[ei].p), "skill")
		host.spawn_popup(pp, "⚡ 晶簇引爆!", Display.GOLD, 14)
		host.add_blast_shake(0.18)
		host.play_sfx("blast", 0.92, 60)
	else:
		host.dash_cd = 0.0
		host.add_skill_energy(1.0, host.phase == "combat")
		if host.ripples.size() < host.budget.effective_max_ripples():
			host.ripples.append({"p": pp, "life": 0.32, "max_life": 0.32, "radius": 88.0, "color": Display.CYAN})
		host.spawn_popup(pp, "✦ 技能 +1格 · 冲刺刷新", Display.CYAN, 13)
		host.play_sfx("fusion", 1.15, 60)
	var sp_n: int = mini(12, maxi(0, host.budget.effective_max_sparks() - host.sparks.size()))
	for _s in sp_n:
		host.sparks.append({"p": hit_pt, "v": Vector2.RIGHT.rotated(host.rng.randf() * TAU) * host.rng.randf_range(70, 220), "life": host.rng.randf_range(0.14, 0.30)})
