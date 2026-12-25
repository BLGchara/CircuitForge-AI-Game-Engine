extends SceneTree
# Automated Headless AI Balance Playtester Bot for Overload Circuit.
# Strictly lives in CircuitForge/; drives real arena.gd combat physics + ECHO Advisor intermission builds.

const ArenaScript = preload("res://scripts/arena.gd")
const Roster = preload("res://scripts/roster.gd")

func emit_result(payload: Dictionary, code := 0) -> void:
	print("PLAYTEST_RESULT_BEGIN")
	print(JSON.stringify(payload, "", false))
	print("PLAYTEST_RESULT_END")
	quit(code)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var req_path := ""
	for i in args.size():
		if args[i] == "--req" and i + 1 < args.size():
			req_path = args[i + 1]
			break
	if req_path == "" or not FileAccess.file_exists(req_path):
		emit_result({"ok": false, "error": "Missing --req json file."}, 1)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(req_path))
	if not (parsed is Dictionary):
		emit_result({"ok": false, "error": "Invalid JSON payload."}, 1)
		return
	var cases: Array = parsed.get("cases", [])
	var max_waves: int = clampi(int(parsed.get("max_waves", 5)), 1, 5)
	var wall_t0 := Time.get_ticks_usec()
	var results: Array = []
	for c in cases:
		if c is Dictionary:
			results.append(run_single_case(
				clampi(int(c.get("char_index", 0)), 0, Roster.CHARACTERS.size() - 1),
				clampi(int(c.get("difficulty", 1)), 1, 5),
				int(c.get("seed", 2026)),
				max_waves
			))
	var wall_ms := snappedf((Time.get_ticks_usec() - wall_t0) / 1000.0, 0.1)
	emit_result({"ok": true, "max_waves": max_waves, "wall_ms": wall_ms, "results": results}, 0)

func _choose_reward(arena) -> int:
	var best_i := 0
	var best_v := -1.0
	var hp_ratio: float = float(arena.player_hp) / maxf(1.0, float(arena.player_max_hp))
	for i in arena.reward_choices.size():
		var ch: Dictionary = arena.reward_choices[i]
		var kind: String = String(ch.get("kind", ""))
		var score := 1.0
		match kind:
			"blueprint": score = 5.0
			"overclock": score = 4.6
			"vamp_relic": score = 4.5 if hp_ratio < 0.85 else 3.8
			"capacitor": score = 4.2
			"armor_kit": score = 5.4 if hp_ratio < 0.55 else 2.6
			"gun_and_heal": score = 4.3 if hp_ratio < 0.65 else 3.1
			"flight_pack": score = 3.2
		if score > best_v:
			best_v = score
			best_i = i
	return best_i

func _choose_target(arena) -> Vector2:
	var pilot: Vector2 = arena.pilot
	# 1. Opportunistically detonate crystals when an enemy is within blast radius
	for pr in arena.props:
		if String(pr.kind) == "crystal":
			var pp: Vector2 = pr.p
			for e in arena.enemies:
				if float(e.hp) > 0.0 and Vector2(e.p).distance_to(pp) <= 165.0:
					return pp
		elif String(pr.kind) == "capacitor" and (float(arena.player_hp) < float(arena.player_max_hp) * 0.72 or float(arena.skill_cd) > 3.0):
			return Vector2(pr.p)
	# 2. Target highest-priority living enemy (closer + commander/boss/sniper bonus)
	var best_p := Vector2.ZERO
	var best_score := -INF
	for e in arena.enemies:
		if float(e.hp) <= 0.0:
			continue
		var ep: Vector2 = e.p
		var dist := maxf(40.0, pilot.distance_to(ep))
		var prio := 1.0
		var ek: String = String(e.kind)
		if ek == "sniper": prio = 1.45
		elif ek == "commander" or ek == "boss": prio = 1.35
		elif ek == "warden": prio = 1.15
		var s := prio * 1000.0 / dist
		if s > best_score:
			best_score = s
			best_p = ep
	return best_p

func _compute_move_and_dash(arena, target_p: Vector2) -> Dictionary:
	var pilot: Vector2 = arena.pilot
	var field: Rect2 = arena.FIELD
	var desired := Vector2.ZERO
	var urgent_dash := false
	var dash_v := Vector2.ZERO

	# 1. Bullet & Commander sweeping laser avoidance
	for s in arena.enemy_shots:
		var sp: Vector2 = s.p
		var sv: Vector2 = s.v
		var to_p := pilot - sp
		var d := to_p.length()
		if d < 145.0 and d > 0.01:
			var vel_n := sv.normalized()
			var closing := vel_n.dot(to_p / d)
			if closing > 0.15:
				var perp := vel_n.orthogonal()
				if perp.dot(to_p) < 0.0:
					perp = -perp
				var w := (145.0 - d) / 145.0
				desired += (perp * 1.4 + to_p.normalized() * 0.6) * (2.6 * w)
				if d < 56.0:
					urgent_dash = true
					dash_v = perp
	for e in arena.enemies:
		if String(e.kind) == "commander" and float(e.sweep_t) > 0.0:
			var sd := Vector2.from_angle(float(e.sweep_angle))
			var se: Vector2 = arena.raycast_arena(Vector2(e.p), sd, 920.0)
			var cl := Geometry2D.get_closest_point_to_segment(pilot, Vector2(e.p), se)
			if pilot.distance_to(cl) < 58.0:
				var away := (pilot - cl).normalized()
				if away.is_zero_approx():
					away = sd.orthogonal()
				desired += away * 3.5
				urgent_dash = true
				dash_v = away

	# 2. Kiting enemies at comfortable range + strafe orbit
	var nearest_e := Vector2.ZERO
	var near_d := INF
	for e in arena.enemies:
		if float(e.hp) <= 0.0:
			continue
		var d := pilot.distance_to(Vector2(e.p))
		if d < near_d:
			near_d = d
			nearest_e = Vector2(e.p)
	if near_d < INF:
		var to_e := (nearest_e - pilot).normalized()
		var pref_min := 215.0 if String(arena.char_data.id) == "striker" else 265.0
		var pref_max := 360.0 if bool(arena.plan.laser) else 440.0
		if near_d < pref_min:
			desired -= to_e * 1.65
		elif near_d > pref_max:
			desired += to_e * 0.95
		# Strafe gently perpendicular to target
		var strafe := to_e.orthogonal() * (1.0 if sin(float(arena.elapsed) * 0.85) >= 0.0 else -1.0)
		desired += strafe * 0.85

	# 3. Overcharge zone & pickup attraction when not in immediate danger
	if not urgent_dash:
		if not arena.sector_event.is_empty() and String(arena.sector_event.kind) == "overcharge":
			var zp: Vector2 = arena.sector_event.p
			if pilot.distance_to(zp) > 55.0 and pilot.distance_to(zp) < 340.0:
				desired += pilot.direction_to(zp) * 0.65
		for pk in arena.pickups:
			if float(pk.life) <= 0.0:
				desired += pilot.direction_to(Vector2(pk.p)) * 0.55
				break

	# 4. Arena border centering soft-force
	var margin := 88.0
	if pilot.x < field.position.x + margin: desired.x += 1.4
	if pilot.x > field.end.x - margin: desired.x -= 1.4
	if pilot.y < field.position.y + margin: desired.y += 1.4
	if pilot.y > field.end.y - margin: desired.y -= 1.4

	# Avoid getting stuck on obstacles
	for ob in arena.obstacles:
		var r: Rect2 = ob
		var oc: Vector2 = r.get_center()
		if pilot.distance_to(oc) < maxf(r.size.x, r.size.y) * 0.72 + 28.0:
			desired += (pilot - oc).normalized() * 1.2

	if target_p != Vector2.ZERO and desired.length_squared() < 0.01:
		desired = (target_p - pilot).orthogonal()
	return {"move": desired.normalized() if desired.length_squared() > 0.01 else Vector2.ZERO, "dash": urgent_dash, "dash_dir": dash_v}

func run_single_case(char_index: int, diff_level: int, seed_val: int, max_waves: int) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var arena := Node2D.new()
	arena.set_script(ArenaScript)
	arena.skip_profile_save = true
	arena.guide_enabled = false
	arena.bot_control = true
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.setup_run(char_index, diff_level, seed_val)

	var dt := 1.0 / 30.0
	var max_wave_time := 95.0
	var wave_splits: Array = []
	var won := false

	for _step in 18000:
		if arena.phase == "victory":
			won = true
			break
		if arena.phase == "defeat":
			won = false
			break
		if arena.phase == "reward":
			wave_splits.append({
				"wave": int(arena.wave),
				"time_s": snappedf(float(arena.wave_timer), 0.1),
				"hp_left": roundi(float(arena.player_hp)),
				"hp_pct": roundi(100.0 * float(arena.player_hp) / maxf(1.0, float(arena.player_max_hp)))
			})
			if int(arena.wave) >= max_waves:
				won = true
				arena.build_debrief(true)
				break
			arena.claim_reward(_choose_reward(arena))
			continue
		if arena.phase == "shop":
			# Buy affordable high-priority upgrades in the Soul Knight-style Shop Room
			for si in arena.shop_stock.size():
				var it: Dictionary = arena.shop_stock[si]
				if not bool(it.sold) and int(arena.credits) >= int(it.price):
					if String(it.kind) != "medkit" or float(arena.player_hp) < float(arena.player_max_hp) * 0.85:
						arena.buy_shop_item(si)
			arena.enter_intermission()
			continue
		if arena.phase == "intermission":
			# Use real ECHO AI Tactical Advisor to optimize weapon loadout between waves
			arena.refresh_advisor()
			arena.apply_advisor_plan()
			if not arena.board.can_fire():
				arena.board.apply_style("burst")
			arena.start_wave(int(arena.wave) + 1)
			continue
		if float(arena.wave_timer) > max_wave_time:
			arena.build_debrief(false)
			won = false
			break

		var tgt := _choose_target(arena)
		if tgt != Vector2.ZERO:
			arena.aim = arena.pilot.direction_to(tgt)
			arena.bot_fire = true
			if float(arena.skill_cd) <= 0.01 and not arena.enemies.is_empty():
				arena.trigger_skill()
		else:
			arena.bot_fire = false
		var mv: Dictionary = _compute_move_and_dash(arena, tgt)
		arena.bot_move = mv.move
		if bool(mv.dash) and float(arena.dash_cd) <= 0.01:
			arena.trigger_dash(mv.dash_dir)
		arena._physics_process(dt)

	if won and (wave_splits.is_empty() or int(wave_splits[-1].wave) != int(arena.wave)):
		wave_splits.append({
			"wave": int(arena.wave),
			"time_s": snappedf(float(arena.wave_timer), 0.1),
			"hp_left": roundi(float(arena.player_hp)),
			"hp_pct": roundi(100.0 * float(arena.player_hp) / maxf(1.0, float(arena.player_max_hp)))
		})
	var avg_dps := float(arena.total_damage) / maxf(1.0, float(arena.run_time))
	var res := {
		"char_index": char_index,
		"char_id": String(arena.char_data.id),
		"char_name": String(arena.char_data.name),
		"difficulty": diff_level,
		"diff_name": String(arena.diff_data.name),
		"seed": seed_val,
		"won": won,
		"wave_reached": int(arena.wave),
		"max_waves": max_waves,
		"run_time_s": snappedf(float(arena.run_time), 0.1),
		"hp_left": roundi(float(arena.player_hp)),
		"hp_max": roundi(float(arena.player_max_hp)),
		"hp_pct": roundi(100.0 * float(arena.player_hp) / maxf(1.0, float(arena.player_max_hp))),
		"kills": int(arena.kills),
		"total_damage": roundi(float(arena.total_damage)),
		"avg_dps": snappedf(avg_dps, 0.1),
		"skills_used": int(arena.skills_used),
		"dashes_used": int(arena.dashes_used),
		"grade": String(arena.debrief_report.get("grade", "B")),
		"wave_splits": wave_splits,
		"sim_wall_ms": snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1)
	}
	arena.queue_free()
	return res
