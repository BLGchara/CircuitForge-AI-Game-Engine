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
				max_waves,
				String(c.get("persona", "pro"))
			))
	var wall_ms := snappedf((Time.get_ticks_usec() - wall_t0) / 1000.0, 0.1)
	emit_result({"ok": true, "max_waves": max_waves, "wall_ms": wall_ms, "results": results}, 0)

func _choose_reward(arena) -> int:
	var best_i := 0
	var best_v := -1.0
	var hp_ratio: float = arena.hp_total_ratio()
	var low_hp: bool = arena.player_hp < arena.player_max_hp * 0.5
	for i in arena.reward_choices.size():
		var ch: Dictionary = arena.reward_choices[i]
		var kind: String = String(ch.get("kind", ""))
		var score := 1.0
		match kind:
			"blueprint": score = 5.0
			"wildcard_core": score = 4.4
			"overclock": score = 4.6
			"power_cell": score = 4.8 if hp_ratio < 0.65 else 3.7
			"hp_to_dmg": score = 5.1 if (hp_ratio >= 0.8 and float(arena.player_max_hp) >= 70.0) else 2.4
			"endless_core": score = 5.3 if hp_ratio < 0.8 else 4.4
			"endless_reactor": score = 4.5
			"vamp_relic": score = 5.2 if hp_ratio < 0.85 or low_hp else 3.8
			"capacitor": score = 4.2
			"armor_kit": score = 5.4 if hp_ratio < 0.55 or low_hp else 2.6
			"gun_and_heal": score = 4.3 if hp_ratio < 0.65 else 3.1
			"flight_pack": score = 3.2
		if score > best_v:
			best_v = score
			best_i = i
	return best_i

func _choose_shop(arena) -> void:
	# 以总耐久评估危险，急救和血契还需单独考虑无法自动恢复的生命。
	var indices: Array = range(arena.shop_stock.size())
	if arena.hp_total_ratio() < 0.8 or arena.player_hp < arena.player_max_hp * 0.6:
		indices.erase(2)
		indices.push_front(2)
	for si in indices:
		var it: Dictionary = arena.shop_stock[si]
		if bool(it.sold) or int(arena.credits) < int(it.price):
			continue
		if it.kind == "medkit" and arena.hp_total_ratio() >= 0.85:
			continue
		if it.kind == "blood_pact" and float(arena.player_hp) - float(it.hp_cost) < maxf(float(it.min_hp_after), float(arena.player_max_hp) * 0.65):
			continue
		if it.kind == "blueprint" and not bool(arena.blueprint_craft_status(it.spec).ok):
			continue
		arena.buy_shop_item(si)

func _has_los(arena, a_p: Vector2, b_p: Vector2) -> bool:
	var d := a_p.distance_to(b_p)
	if d <= 4.0:
		return true
	var end_p: Vector2 = arena.raycast_arena(a_p, (b_p - a_p) / d, d)
	return end_p.distance_squared_to(b_p) <= 16.0

func _choose_target(arena) -> Vector2:
	var pilot: Vector2 = arena.pilot
	# 1. Opportunistically detonate crystals / TNT barrels when an enemy is within blast radius, or grab visible energy orbs
	for pr in arena.props:
		var pk: String = String(pr.get("kind", ""))
		var pp: Vector2 = pr.p
		if not _has_los(arena, pilot, pp):
			continue
		if pk == "crystal" or (pk == "barrel_tnt" and not bool(pr.get("primed", false))):
			var br: float = float(pr.get("blast_r", 165.0))
			if pilot.distance_to(pp) > br + 12.0:
				for e in arena.enemies:
					if float(e.hp) > 0.0 and Vector2(e.p).distance_to(pp) <= br:
						return pp
		elif pk == "energy_orb" and float(arena.surge_free_ammo_t) <= 0.5 and pilot.distance_to(pp) < 420.0:
			return pp
		elif pk == "capacitor" and (float(arena.dash_cd) > 0.5 or float(arena.skill_energy) <= float(arena.SKILL_ENERGY_MAX) - 1.0) and pilot.distance_to(pp) < 420.0:
			return pp
	# 2. Target highest-priority living enemy (strongly prefer clear line-of-sight targets)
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
		if not _has_los(arena, pilot, ep):
			prio *= 0.25
		var s := prio * 1000.0 / dist
		if s > best_score:
			best_score = s
			best_p = ep
	return best_p

func _compute_move_and_dash(arena, target_p: Vector2, human_like := false) -> Dictionary:
	var pilot: Vector2 = arena.pilot
	var field: Rect2 = arena.FIELD
	var desired := Vector2.ZERO
	var urgent_dash := false
	var dash_v := Vector2.ZERO
	var dodge_r := 92.0 if human_like else 145.0
	var dash_r := 36.0 if human_like else 56.0
	var dodge_w := 1.45 if human_like else 2.6

	# 1. Bullet & Commander sweeping laser avoidance
	for s in arena.enemy_shots:
		var sp: Vector2 = s.p
		var sv: Vector2 = s.v
		var to_p := pilot - sp
		var d := to_p.length()
		if d < dodge_r and d > 0.01:
			var vel_n := sv.normalized()
			var closing := vel_n.dot(to_p / d)
			if closing > (0.35 if human_like else 0.15):
				var perp := vel_n.orthogonal()
				if perp.dot(to_p) < 0.0:
					perp = -perp
				var w := (dodge_r - d) / dodge_r
				desired += (perp * 1.4 + to_p.normalized() * 0.6) * (dodge_w * w)
				if d < dash_r:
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

	# Avoid primed TNT barrels & active laser-grid beams
	for pr in arena.props:
		if String(pr.get("kind", "")) == "barrel_tnt" and bool(pr.get("primed", false)):
			var bp: Vector2 = pr.p
			var br: float = float(pr.get("blast_r", 155.0)) + 18.0
			if pilot.distance_to(bp) < br:
				var away_t := (pilot - bp).normalized()
				if away_t.is_zero_approx():
					away_t = Vector2.UP
				desired += away_t * 3.4
				if pilot.distance_to(bp) < br * 0.78:
					urgent_dash = true
					dash_v = away_t
	for gl in arena.grid_lasers:
		if String(gl.get("state", "")) in ["warn", "fire"]:
			var cl_g := Geometry2D.get_closest_point_to_segment(pilot, Vector2(gl.a), Vector2(gl.b))
			if pilot.distance_to(cl_g) < 42.0:
				var away_g := (pilot - cl_g).normalized()
				if away_g.is_zero_approx():
					away_g = (Vector2(gl.b) - Vector2(gl.a)).orthogonal().normalized()
				desired += away_g * 3.2
				if String(gl.get("state", "")) == "fire":
					urgent_dash = true
					dash_v = away_g

	# Avoid getting stuck on obstacles
	for ob in arena.obstacles:
		var r: Rect2 = ob
		var oc: Vector2 = r.get_center()
		if pilot.distance_to(oc) < maxf(r.size.x, r.size.y) * 0.72 + 28.0:
			desired += (pilot - oc).normalized() * 1.2

	if target_p != Vector2.ZERO and desired.length_squared() < 0.01:
		desired = (target_p - pilot).orthogonal()
	return {"move": desired.normalized() if desired.length_squared() > 0.01 else Vector2.ZERO, "dash": urgent_dash, "dash_dir": dash_v}

func _steer_to_point(arena, goal: Vector2) -> Vector2:
	var pilot: Vector2 = arena.pilot
	var to_g: Vector2 = goal - pilot
	var dist := to_g.length()
	if dist <= 1.0:
		return Vector2.ZERO
	var dir := to_g / dist
	# Check if any obstacle blocks the segment pilot -> goal; if so, steer around its nearer corner.
	var best_block := Rect2()
	var best_d := INF
	for ob in arena.obstacles:
		var r: Rect2 = Rect2(ob).grow(22.0)
		var blocked := false
		for s in range(1, 9):
			var sample_p := pilot.lerp(goal, float(s) / 9.0)
			if r.has_point(sample_p):
				blocked = true
				break
		if blocked:
			var d_ob := pilot.distance_to(r.get_center())
			if d_ob < best_d:
				best_d = d_ob
				best_block = r
	if best_d < INF:
		var corners := [
			Vector2(best_block.position.x - 10.0, best_block.position.y - 10.0),
			Vector2(best_block.end.x + 10.0, best_block.position.y - 10.0),
			Vector2(best_block.position.x - 10.0, best_block.end.y + 10.0),
			Vector2(best_block.end.x + 10.0, best_block.end.y + 10.0),
		]
		var best_c: Vector2 = corners[0]
		var best_score := INF
		for c in corners:
			var cv: Vector2 = c
			var c_clamped: Vector2 = cv.clamp(arena.FIELD.position + Vector2(28, 28), arena.FIELD.end - Vector2(28, 28))
			# Prefer corners not directly across the obstacle from pilot
			var mid_clear := not best_block.grow(-6.0).has_point(pilot.lerp(c_clamped, 0.5))
			var sc := pilot.distance_to(c_clamped) + c_clamped.distance_to(goal) + (0.0 if mid_clear else 240.0)
			if sc < best_score:
				best_score = sc
				best_c = c_clamped
		return pilot.direction_to(best_c)
	return dir

# 旧报告按 hp_left/hp_max 展示总耐久，另保留两轨原值便于复盘。
func _durability(arena) -> Dictionary:
	return {
		"hp_left": roundi(arena.player_hp + arena.player_armor),
		"hp_max": roundi(arena.player_max_hp + arena.player_max_armor),
		"hp_pct": roundi(100.0 * arena.hp_total_ratio()),
		"hp": arena.player_hp, "max_hp": arena.player_max_hp,
		"armor": arena.player_armor, "max_armor": arena.player_max_armor
	}

func _wave_split(arena) -> Dictionary:
	var split := _durability(arena)
	split.wave = int(arena.wave)
	split.time_s = snappedf(float(arena.wave_timer), 0.1)
	return split

func run_single_case(char_index: int, diff_level: int, seed_val: int, max_waves: int, persona := "pro") -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var human_like := (persona == "human")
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
	var credits_at_shop := 0
	var react_timer := 0.0
	var cached_move := Vector2.ZERO
	var bot_rng := RandomNumberGenerator.new()
	bot_rng.seed = seed_val + 991

	var gate_walk_t := 0.0
	for _step in 18000:
		if arena.phase == "victory":
			won = true
			break
		if arena.phase == "defeat":
			won = false
			break
		if arena.phase == "combat" and not arena.exit_gate.is_empty():
			arena.bot_fire = false
			gate_walk_t += dt
			if arena.is_near_exit_gate() or gate_walk_t >= 6.0:
				gate_walk_t = 0.0
				arena.enter_exit_gate()
			else:
				arena.bot_move = _steer_to_point(arena, Vector2(arena.exit_gate.p))
				arena._physics_process(dt)
			continue
		gate_walk_t = 0.0
		if arena.phase in ["hub", "shop", "reward"]:
			wave_splits.append(_wave_split(arena))
			if int(arena.wave) >= max_waves:
				won = true
				arena.build_debrief(true)
				break
			if not bool(arena.reward_claimed) and not arena.reward_choices.is_empty():
				arena.claim_reward(_choose_reward(arena))
			if arena.phase == "shop":
				credits_at_shop = int(arena.credits)
				_choose_shop(arena)
			arena.enter_intermission()
			continue
		if arena.phase == "intermission":
			if human_like:
				# 拟人玩家使用基础流派构筑而非全空间穷举最优解
				var style_pick: String = ["burst", "prism", "barrage"][char_index % 3]
				arena.board.apply_style(style_pick)
			else:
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
			var aim_d: Vector2 = arena.pilot.direction_to(tgt)
			if human_like:
				aim_d = aim_d.rotated(bot_rng.randf_range(-0.11, 0.11))
			arena.aim = aim_d
			arena.bot_fire = true
			if float(arena.skill_energy) >= float(arena.SKILL_COST_BASIC) - 0.01 and not arena.enemies.is_empty():
				if not human_like or bot_rng.randf() < 0.14:
					arena.trigger_skill()
		else:
			arena.bot_fire = false
		if human_like:
			react_timer -= dt
			if react_timer <= 0.0:
				react_timer = 0.22
				var mv_h: Dictionary = _compute_move_and_dash(arena, tgt, true)
				cached_move = mv_h.move
				if bool(mv_h.dash) and float(arena.dash_cd) <= 0.01 and bot_rng.randf() < 0.65:
					arena.trigger_dash(mv_h.dash_dir)
			arena.bot_move = cached_move
		else:
			var mv: Dictionary = _compute_move_and_dash(arena, tgt, false)
			arena.bot_move = mv.move
			if bool(mv.dash) and float(arena.dash_cd) <= 0.01:
				arena.trigger_dash(mv.dash_dir)
		arena._physics_process(dt)

	if won and (wave_splits.is_empty() or int(wave_splits[-1].wave) != int(arena.wave)):
		wave_splits.append(_wave_split(arena))
	var avg_dps := float(arena.total_damage) / maxf(1.0, float(arena.run_time))
	var res := {
		"persona": persona,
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
		"kills": int(arena.kills),
		"total_damage": roundi(float(arena.total_damage)),
		"avg_dps": snappedf(avg_dps, 0.1),
		"skills_used": int(arena.skills_used),
		"dashes_used": int(arena.dashes_used),
		"credits_at_shop": credits_at_shop,
		"shop_buys": int(arena.shop_buys),
		"credits_end": int(arena.credits),
		"grade": String(arena.debrief_report.get("grade", "B")),
		"wave_splits": wave_splits,
		"sim_wall_ms": snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1)
	}
	res.merge(_durability(arena))
	arena.queue_free()
	return res
