extends SceneTree
# Headless Godot engine bridge invoked by CircuitForge/mcp_server.py.
# Strictly lives in CircuitForge/; chara/ has zero dependency on this script.

const Circuit = preload("res://scripts/circuit.gd")
const Pattern = preload("res://scripts/pattern.gd")
const Fusion = preload("res://scripts/fusion.gd")
const Beam = preload("res://scripts/beam.gd")
const Roster = preload("res://scripts/roster.gd")

func emit_result(payload: Dictionary, code := 0) -> void:
	print("MCP_RESULT_BEGIN")
	print(JSON.stringify(payload, "", false))
	print("MCP_RESULT_END")
	quit(code)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var req_path := ""
	for i in args.size():
		if args[i] == "--req" and i + 1 < args.size():
			req_path = args[i + 1]
			break
	if req_path == "" or not FileAccess.file_exists(req_path):
		emit_result({"ok": false, "error": "Missing or unreadable --req payload file."}, 1)
		return
	var raw := FileAccess.get_file_as_string(req_path)
	var parsed = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		emit_result({"ok": false, "error": "Request payload must be a JSON object."}, 1)
		return
	var action: String = String(parsed.get("action", ""))
	var t0 := Time.get_ticks_usec()
	var res: Dictionary
	match action:
		"schema":
			res = handle_schema()
		"validate":
			res = handle_validate(parsed)
		"simulate":
			res = handle_simulate(parsed)
		"optimize":
			res = handle_optimize(parsed)
		"audit_modules":
			res = handle_audit_modules(parsed)
		"batch_simulate":
			res = handle_batch_simulate(parsed)
		_:
			res = {"ok": false, "error": "Unknown engine action: " + action}
	res["engine_ms"] = snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.01)
	emit_result(res, 0 if res.get("ok", false) else 0)

func handle_schema() -> Dictionary:
	var presets_script = load(OS.get_environment("FORGE_DIR") + "/presets.gd")
	var builtins := []
	if presets_script != null:
		for item in presets_script.builtins():
			builtins.append({
				"category": item.category,
				"name": item.spec.name,
				"watts": item.spec.watts,
				"spec": item.spec
			})
	var blueprints := []
	for bp in Roster.CUSTOM_BLUEPRINTS:
		blueprints.append({"name": bp.name, "watts": bp.watts, "desc": bp.desc, "spec": bp.spec})
	return {
		"ok": true,
		"engine": "Godot " + Engine.get_version_info().string,
		"game": "过载回路 / Overload Circuit",
		"limits": {
			"max_same_flight_module": Circuit.MAX_SAME_MODULE,
			"max_same_gun_module": 1,
			"max_custom_per_gun": 1,
			"max_split_depth": Beam.MAX_SPLIT_DEPTH,
			"max_beam_paths": Beam.MAX_PATHS,
			"max_beam_segments": Beam.MAX_SEGMENTS,
			"max_dsl_steps": Pattern.MAX_GAMEPLAY_STEPS,
			"max_dsl_gameplay_steps": Pattern.MAX_GAMEPLAY_STEPS,
			"max_dsl_visual_steps": Pattern.MAX_VISUAL_STEPS,
			"max_watts": Pattern.MAX_MODULE_WATTS,
			"max_distinct": Pattern.DISTINCT_LIMITS,
			"max_primitives": Pattern.MAX_PRIMITIVES,
			"max_dsl_branches": 12
		},
		"weapons": Circuit.GUN_NAMES,
		"cores": [
			{"id": 0, "name": Circuit.CORE_NAMES[0], "watts": Circuit.WATTS[0], "reload": Circuit.RELOAD[0]},
			{"id": 1, "name": Circuit.CORE_NAMES[1], "watts": Circuit.WATTS[1], "reload": Circuit.RELOAD[1]},
			{"id": 2, "name": Circuit.CORE_NAMES[2], "watts": Circuit.WATTS[2], "reload": Circuit.RELOAD[2]}
		],
		"gun_parts": Circuit.GUN_PARTS,
		"flight_parts": Circuit.FLIGHT_PARTS,
		"costs": Circuit.COST,
		"upgrade_extra_costs": Circuit.EXTRA,
		"dsl_rules": Pattern.RULES,
		"visual_primitives": {"rules":Pattern.PRIMITIVE_RULES,"tones":Pattern.PRIMITIVE_TONES,
			"optional":["mirror_y","rot"],"poly_vertices":[3,8],"label_max_length":8},
		"fusion_modes": Fusion.MODES,
		"fusion_scopes": Fusion.SCOPES,
		"fusion_tones": Fusion.TONES,
		"builtin_presets": builtins,
		"campaign_blueprints": blueprints
	}

func handle_validate(req: Dictionary) -> Dictionary:
	var spec = req.get("spec")
	var err := Pattern.validate(spec)
	var est_branches := 1
	var ops := []
	if err == "" and spec is Dictionary:
		for step in spec.steps:
			ops.append(step.op)
			if step.op == "trail" and step.tone == "dual":
				est_branches *= 2
			elif step.op in ["split", "orbit", "nova"]:
				est_branches *= int(step.count)
	return {
		"ok": true,
		"valid": err == "",
		"error": err,
		"estimated_branches": est_branches,
		"ops": ops,
		"watts": int(spec.get("watts", 0)) if spec is Dictionary else 0
	}

func handle_simulate(req: Dictionary) -> Dictionary:
	var bench = load(OS.get_environment("FORGE_DIR") + "/bench.gd")
	var spec = req.get("spec")
	var err := Pattern.validate(spec)
	if err != "":
		return {"ok": false, "error": "模块校验未通过：" + err}
	var model: int = clampi(int(req.get("model", 0)), 0, 1)
	var laser: bool = bool(req.get("laser", false))
	var patrol: bool = bool(req.get("patrol", false))
	var include_matrix: bool = bool(req.get("include_matrix", true))
	var extra_chips: Array = req.get("extra_chips", [])
	var gun_parts: Array = req.get("gun_parts", [])

	var board = bench.baseline(model, laser)
	board.core = clampi(int(req.get("core", 0)), 0, 2)
	board.bonus_watts = maxi(0, int(req.get("bonus_watts", 0)))
	for gp in gun_parts:
		if gp is String and gp in Circuit.GUN_PARTS and not board.gun.has(gp):
			board.owned[gp] = maxi(int(board.owned.get(gp, 0)), 1)
			var base_s := (Circuit.GUN_PARTS.find(gp) / 3) * 3
			var empty_s: int = board.gun.find("", base_s)
			if empty_s >= base_s and empty_s < base_s + 3:
				board.equip(true, empty_s, gp)
	var install_err: String = board.install(1, spec)
	if install_err != "":
		return {"ok": false, "error": "试装失败：" + install_err, "power": board.power(), "limit": board.limit()}
	var route := [2, 3, 7, 6, 5, 4, 8, 9, 10, 11]
	var r_i := 0
	for chip in extra_chips:
		if r_i >= route.size():
			break
		if chip is String and chip in Circuit.FLIGHT_PARTS:
			board.owned[chip] = maxi(int(board.owned.get(chip, 0)), Circuit.MAX_SAME_MODULE)
			if board.equip(false, route[r_i], chip):
				r_i += 1
	var plan: Dictionary = board.compile_plan()
	var sim_t0 := Time.get_ticks_usec()
	var sample: Dictionary = bench.run(board, false, patrol)
	var sim_ms := snappedf((Time.get_ticks_usec() - sim_t0) / 1000.0, 0.01)

	# Baseline comparison (bare gun without custom module)
	var base_board = bench.baseline(model, laser)
	base_board.core = board.core
	base_board.bonus_watts = board.bonus_watts
	var base_sample: Dictionary = bench.run(base_board, false, patrol)

	var res_names := []
	for r in plan.get("resonances", []):
		res_names.append(r.name)

	var warnings := []
	if plan.get("condensed", false):
		warnings.append("触发过载合束：超过 2 层分裂或分支上限，超额分支已自动浓缩为增伤。")
	if sim_ms > 250.0:
		warnings.append("沙盒单次试射耗时偏高（%.1f ms）。" % sim_ms)

	var out := {
		"ok": true,
		"model": Circuit.GUN_NAMES[model],
		"laser": laser,
		"patrol": patrol,
		"power": board.power(),
		"limit": board.limit(),
		"baseline_damage": snappedf(float(base_sample.damage), 0.01),
		"damage": snappedf(float(sample.damage), 0.01),
		"damage_delta": snappedf(float(sample.damage) - float(base_sample.damage), 0.01),
		"hits": int(sample.hits),
		"peak_entities": int(sample.peak),
		"fusions": int(sample.fusions),
		"reach": roundi(float(sample.reach)),
		"resonances": res_names,
		"condensed": bool(plan.get("condensed", false)),
		"budget": {
			"sim_ms": sim_ms,
			"peak_entities": int(sample.peak),
			"max_beam_paths": Beam.MAX_PATHS,
			"budget_ok": warnings.is_empty() or (sim_ms <= 250.0),
			"warnings": warnings
		}
	}
	if include_matrix:
		out["matrix"] = bench.compare(spec, model, patrol)
	return out

func handle_optimize(req: Dictionary) -> Dictionary:
	var model: int = clampi(int(req.get("model", 0)), 0, 1)
	var board := Circuit.new(model)
	board.core = clampi(int(req.get("core", 0)), 0, 2)
	board.bonus_watts = maxi(0, int(req.get("bonus_watts", 0)))
	var owned_override = req.get("owned", {})
	if owned_override is Dictionary:
		for k in owned_override:
			if k in Circuit.GUN_PARTS or k in Circuit.FLIGHT_PARTS:
				board.owned[k] = clampi(int(owned_override[k]), 0, 6)
	var extra_bps := []
	if bool(req.get("include_campaign_blueprints", true)):
		for bp in Roster.CUSTOM_BLUEPRINTS:
			extra_bps.append(bp.spec)
	var user_specs = req.get("candidate_specs", [])
	if user_specs is Array:
		for sp in user_specs:
			if sp is Dictionary and Pattern.validate(sp) == "":
				extra_bps.append(sp)
	var res: Dictionary = board.predict_best(extra_bps)
	var plan: Dictionary = board.compile_plan()
	var gun_installed := []
	for i in board.gun.size():
		if board.gun[i] != "":
			gun_installed.append(board.gun[i] + ("Ⅱ" if board.upgraded(true, i) else ""))
	var circuit_order := []
	for slot_idx in plan.path:
		if slot_idx == 0:
			continue
		var name_s: String = board.grid[slot_idx]
		if name_s == Circuit.CUSTOM:
			name_s = "试制:" + String(board.design.get("name", ""))
		elif board.upgraded(false, slot_idx):
			name_s += "Ⅱ"
		circuit_order.append(name_s)
	var res_names := []
	for r in plan.get("resonances", []):
		res_names.append(r.name)
	return {
		"ok": true,
		"model": Circuit.GUN_NAMES[model],
		"core": Circuit.CORE_NAMES[board.core],
		"score": snappedf(float(res.score), 0.01),
		"power": int(res.power),
		"limit": int(res.limit),
		"laser": bool(res.laser),
		"custom_blueprint": String(res.custom),
		"gun_parts": gun_installed,
		"circuit_order": circuit_order,
		"resonances": res_names,
		"condensed": bool(plan.get("condensed", false)),
		"reach": roundi(float(plan.reach)),
		"dps": snappedf(float(plan.dps), 0.01),
		"damage_per_shot": snappedf(float(plan.damage), 0.01)
	}

func handle_audit_modules(req: Dictionary) -> Dictionary:
	var bench = load(OS.get_environment("FORGE_DIR") + "/bench.gd")
	var model: int = clampi(int(req.get("model", 0)), 0, 1)
	var base_proj: Dictionary = bench.run(bench.baseline(model, false), false, false)
	var base_laser: Dictionary = bench.run(bench.baseline(model, true), false, false)
	var bp_dmg := maxf(1.0, float(base_proj.damage))
	var bl_dmg := maxf(1.0, float(base_laser.damage))

	var flight_rows: Array = []
	for fp in Circuit.FLIGHT_PARTS:
		var b_p = bench.baseline(model, false)
		b_p.owned[fp] = 1
		b_p.equip(false, 1, fp)
		var rp: Dictionary = bench.run(b_p, false, false)
		var b_l = bench.baseline(model, true)
		b_l.owned[fp] = 1
		b_l.equip(false, 1, fp)
		var rl: Dictionary = bench.run(b_l, false, false)
		var watts: int = int(Circuit.COST.get(fp, 1))
		var p_pct := snappedf((float(rp.damage) - bp_dmg) / bp_dmg * 100.0, 0.1)
		var l_pct := snappedf((float(rl.damage) - bl_dmg) / bl_dmg * 100.0, 0.1)
		# 命散为命中后扇形穿透破片模块：在标准纵深阵型（前排肉盾 + 后排输出）核验破片穿透收益
		if fp == "命散":
			var depth_targets := [Vector2(420, 361), Vector2(545, 361), Vector2(530, 255)]
			var base_sp: Dictionary = bench.run(bench.baseline(model, false), false, false, Vector2.RIGHT, depth_targets)
			var rp_sp: Dictionary = bench.run(b_p, false, false, Vector2.RIGHT, depth_targets)
			if float(base_sp.damage) > 0.5:
				p_pct = maxf(p_pct, snappedf((float(rp_sp.damage) - float(base_sp.damage)) / float(base_sp.damage) * 100.0, 0.1))
			var base_sl: Dictionary = bench.run(bench.baseline(model, true), false, false, Vector2.RIGHT, depth_targets)
			var rl_sp: Dictionary = bench.run(b_l, false, false, Vector2.RIGHT, depth_targets)
			if float(base_sl.damage) > 0.5:
				l_pct = maxf(l_pct, snappedf((float(rl_sp.damage) - float(base_sl.damage)) / float(base_sl.damage) * 100.0, 0.1))
		var best_pct := maxf(p_pct, l_pct)
		var flag := "OK"
		var op_cap := 85.0 if fp in ["爆炸", "命散"] else 55.0
		if best_pct > op_cap:
			flag = "OVERPOWERED"
		elif fp in ["分裂", "爆炸", "命散", "重弹", "加速"] and best_pct < 5.0:
			flag = "UNDERPOWERED"
		flight_rows.append({
			"name": fp, "watts": watts,
			"proj_dmg": snappedf(float(rp.damage), 0.1), "proj_pct": p_pct,
			"laser_dmg": snappedf(float(rl.damage), 0.1), "laser_pct": l_pct,
			"gain_per_watt": snappedf(best_pct / maxf(1.0, float(watts)), 0.1),
			"status": flag
		})

	var bp_rows: Array = []
	for bp in Roster.all_blueprints(true):
		var sp: Dictionary = bp.spec
		var bp_b = bench.baseline(model, false)
		bp_b.core = 1
		bp_b.install(1, sp)
		var r1: Dictionary = bench.run(bp_b, false, false)
		var bl_b = bench.baseline(model, true)
		bl_b.core = 1
		bl_b.install(1, sp)
		var r2: Dictionary = bench.run(bl_b, false, false)
		var w_bp: int = int(sp.watts)
		var max_d := maxf(float(r1.damage), float(r2.damage))
		bp_rows.append({
			"name": String(bp.name), "watts": w_bp,
			"proj_dmg": snappedf(float(r1.damage), 0.1),
			"laser_dmg": snappedf(float(r2.damage), 0.1),
			"dmg_per_watt": snappedf(max_d / maxf(1.0, float(w_bp)), 0.1),
			"peak_entities": maxi(int(r1.peak), int(r2.peak))
		})
	return {
		"ok": true,
		"model": Circuit.GUN_NAMES[model],
		"baseline_proj": snappedf(bp_dmg, 0.1),
		"baseline_laser": snappedf(bl_dmg, 0.1),
		"flight_modules": flight_rows,
		"blueprints": bp_rows
	}

func handle_batch_simulate(req: Dictionary) -> Dictionary:
	var bench = load(OS.get_environment("FORGE_DIR") + "/bench.gd")
	var specs: Array = req.get("specs", [])
	var model: int = clampi(int(req.get("model", 0)), 0, 1)
	var laser: bool = bool(req.get("laser", false))
	var patrol: bool = bool(req.get("patrol", false))
	var core: int = clampi(int(req.get("core", 1)), 0, 2)
	var base_b = bench.baseline(model, laser)
	base_b.core = core
	var base_s: Dictionary = bench.run(base_b, false, patrol)
	var base_dmg := maxf(1.0, float(base_s.damage))
	var out: Array = []
	for i in mini(specs.size(), 24):
		var sp = specs[i]
		var err := Pattern.validate(sp)
		if err != "":
			out.append({"index": i, "valid": false, "error": err, "damage": 0.0})
			continue
		var bd = bench.baseline(model, laser)
		bd.core = core
		var ierr: String = bd.install(1, sp)
		if ierr != "":
			out.append({"index": i, "valid": false, "error": ierr, "damage": 0.0})
			continue
		var t0 := Time.get_ticks_usec()
		var s: Dictionary = bench.run(bd, false, patrol)
		var ms := snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.01)
		out.append({
			"index": i, "valid": true,
			"damage": snappedf(float(s.damage), 0.1),
			"gain_pct": snappedf((float(s.damage) - base_dmg) / base_dmg * 100.0, 0.1),
			"watts": int(sp.watts),
			"peak": int(s.peak),
			"fusions": int(s.fusions),
			"sim_ms": ms
		})
	return {"ok": true, "baseline_damage": snappedf(base_dmg, 0.1), "results": out}
