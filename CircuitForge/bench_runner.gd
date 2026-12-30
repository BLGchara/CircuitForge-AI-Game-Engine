extends SceneTree
# Reproducible Godot 4.8 headless benchmark runner invoked by CircuitForge/benchmark_suite.py.

const Circuit = preload("res://scripts/circuit.gd")
const Beam = preload("res://scripts/beam.gd")
const Roster = preload("res://scripts/roster.gd")

func measure_beam(label: String, plan: Dictionary, targets: Array, hp: Array, obs: Array, frames := 120) -> Dictionary:
	var beam := Beam.new()
	var field := Rect2(26, 66, 1228, 628)
	var samples: Array[float] = []
	var max_segs := 0
	var max_paths := 0
	var condensed_total := 0
	for f in frames:
		var t0 := Time.get_ticks_usec()
		beam.trace(plan, Vector2(160, 360), Vector2.RIGHT.rotated(sin(f * 0.08) * 0.3), 0.1 + f * 0.02, targets, hp, field, false, 1.0 / 60.0, obs)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		samples.append(ms)
		max_segs = maxi(max_segs, beam.segments_used)
		max_paths = maxi(max_paths, beam.paths.size())
		condensed_total = maxi(condensed_total, beam.condensed_splits)
	samples.sort()
	var sum := 0.0
	for s in samples:
		sum += s
	var p95: float = samples[mini(samples.size() - 1, int(float(samples.size()) * 0.95))]
	return {
		"label": label,
		"frames": frames,
		"avg_ms": snappedf(sum / float(frames), 0.001),
		"p95_ms": snappedf(p95, 0.001),
		"branches": beam.branches,
		"max_paths_cap": Beam.MAX_PATHS,
		"max_segs": max_segs,
		"max_render_paths": max_paths,
		"condensed_splits": condensed_total
	}

func _init() -> void:
	var obs := [
		Rect2(340, 180, 56, 118), Rect2(340, 440, 56, 118),
		Rect2(880, 180, 56, 118), Rect2(880, 440, 56, 118)
	]
	var targets := []
	var hp := []
	for i in 8:
		targets.append(Vector2(650 + (i % 4) * 110, 200 + (i / 4) * 240))
		hp.append(100.0)

	var results := []

	# 1. Baseline single laser + seek
	var b0 := Circuit.new(1, 1); b0.unlimited = true
	b0.gun.fill("")
	b0.grid.fill(""); b0.grid[0] = "枪械"; b0.grid[1] = "索敌"
	results.append(measure_beam("laser_single_seek", b0.compile_plan(), targets, hp, obs))

	# 2. Extreme Fan+Row + 3xSplit (no seek)
	var b1 := Circuit.new(1, 1); b1.unlimited = true; b1.owned["分裂"] = 6
	b1.gun.fill(""); b1.gun[0] = "扇射"; b1.gun[1] = "并排"; b1.gun[10] = "穿透"
	b1.grid.fill(""); b1.grid[0] = "枪械"; b1.grid[1] = "分裂"; b1.grid[2] = "分裂"; b1.grid[3] = "分裂"
	b1.dirs = Circuit.INITIAL.duplicate()
	results.append(measure_beam("laser_fan_row_3xsplit", b1.compile_plan(), targets, hp, obs))

	# 3. Extreme Fan+Row + 3xSplit + Seek + 4 obstacles + 8 targets
	b1.owned["索敌"] = 4
	b1.grid[7] = "索敌"; b1.dirs[3] = 1
	results.append(measure_beam("laser_fan_row_3xsplit_seek_obs", b1.compile_plan(), targets, hp, obs))

	# 4. Extreme Fan+Row + 3xSplit + Seek + Fusion + 4 obstacles + 8 targets
	var fusion_spec: Dictionary = Roster.CUSTOM_BLUEPRINTS[3].spec
	b1.install(6, fusion_spec); b1.dirs[7] = 2
	results.append(measure_beam("laser_extreme_with_fusion", b1.compile_plan(), targets, hp, obs))

	# 5. Energy conservation check (3 rays * 3 splits => 3 * 1.2^3 = 5.184)
	var bc := Circuit.new(1, 1); bc.unlimited = true; bc.owned["分裂"] = 6
	bc.gun.fill(""); bc.gun[0] = "扇射"
	bc.grid.fill(""); bc.grid[0] = "枪械"; bc.grid[1] = "分裂"; bc.grid[2] = "分裂"; bc.grid[3] = "分裂"
	bc.dirs = Circuit.INITIAL.duplicate()
	var cbeam := Beam.new()
	cbeam.trace(bc.compile_plan(), Vector2(180, 360), Vector2.RIGHT, 1.5, [], [], Rect2(48, 126, 726, 470), true)
	var sum_scale := 0.0
	for td in cbeam.tips:
		sum_scale += float(td.scale)
	var conservation_err_pct := snappedf(absf(sum_scale - 5.184) / 5.184 * 100.0, 0.001)

	# 6. Extreme Projectile Storm
	var lab = load("res://scenes/lab.tscn").instantiate()
	root.add_child(lab)
	lab.simulation = true
	lab.board.unlimited = true
	lab.board.owned["分裂"] = 6; lab.board.owned["索敌"] = 4; lab.board.owned["命散"] = 2; lab.board.owned["爆炸"] = 2
	lab.board.gun.fill(""); lab.board.gun[0] = "扇射"; lab.board.gun[1] = "并排"; lab.board.gun[6] = "速射"
	lab.board.grid.fill(""); lab.board.grid[0] = "枪械"
	lab.board.grid[1] = "分裂"; lab.board.grid[2] = "分裂"; lab.board.grid[3] = "分裂"
	lab.board.grid[7] = "索敌"; lab.board.grid[6] = "命散"; lab.board.grid[5] = "爆炸"
	lab.board.dirs = Circuit.INITIAL.duplicate(); lab.board.dirs[3] = 1; lab.board.dirs[7] = 2; lab.board.dirs[6] = 2; lab.board.dirs[5] = 2
	lab.board.install(4, fusion_spec)
	lab.plan = lab.board.compile_plan()
	lab.reset_lab()
	var psamples: Array[float] = []
	var peak_shots := 0
	for f in 120:
		var t0 := Time.get_ticks_usec()
		lab.ammo = lab.plan.capacity
		lab.cooldown = 0.0
		if f % 6 == 0:
			lab.fire()
		lab.advance_shots(1.0 / 60.0)
		psamples.append((Time.get_ticks_usec() - t0) / 1000.0)
		peak_shots = maxi(peak_shots, lab.shots.size())
	psamples.sort()
	var psum := 0.0
	for s in psamples:
		psum += s
	var proj_res := {
		"label": "projectile_extreme_storm",
		"frames": 120,
		"avg_ms": snappedf(psum / 120.0, 0.001),
		"p95_ms": snappedf(psamples[114], 0.001),
		"peak_shots": peak_shots,
		"cap": lab.CAP,
		"condensed_splits": lab.condensed_splits
	}
	lab.free()

	# 7. Real Arena 240-shot High-Spec Storm (20 enemies + homing + red/blue fusion + spatial grid)
	var ArenaScript = load("res://scripts/arena.gd")
	var arena: Node2D = ArenaScript.new()
	arena.skip_profile_save = true
	arena.bot_control = true
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.setup_run(0, 3, 9500)
	arena.budget.set_tier(2)
	arena.board.unlimited = true
	arena.board.owned["分裂"] = 6; arena.board.owned["索敌"] = 4; arena.board.owned["命散"] = 2
	arena.board.gun.fill(""); arena.board.gun[0] = "扇射"; arena.board.gun[1] = "并排"; arena.board.gun[6] = "速射"
	arena.board.grid.fill(""); arena.board.grid[0] = "枪械"
	arena.board.grid[1] = "分裂"; arena.board.grid[2] = "分裂"; arena.board.grid[3] = "分裂"
	arena.board.grid[7] = "索敌"; arena.board.grid[6] = "命散"
	arena.board.dirs = Circuit.INITIAL.duplicate(); arena.board.dirs[3] = 1; arena.board.dirs[7] = 2; arena.board.dirs[6] = 2
	arena.board.install(5, fusion_spec)
	arena.plan = arena.board.compile_plan()
	arena.enemies.clear()
	for ei in 20:
		var en: Dictionary = arena.make_enemy("scout" if ei % 3 != 0 else "warden", Vector2(540 + (ei % 5) * 130, 140 + (ei / 5) * 135))
		en.hp = 999999.0; en.max_hp = 999999.0
		arena.enemies.append(en)
	arena.shots.clear()
	for sk in 240:
		var sp := Vector2(120 + (sk % 20) * 50, 110 + (sk / 20) * 45)
		var sv := Vector2.from_angle(float(sk) * 0.27) * 320.0
		var st := "red" if sk % 4 == 0 else ("blue" if sk % 4 == 1 else "")
		arena.launch(sp, sv, {
			"steps": arena.plan.steps, "tone": st, "pair": (sk / 4) + 1 if st != "" else 0,
			"rule": arena.plan.rule, "model": 0, "module_id": "bench", "shard": sk % 3 == 0,
			"seek": 2 if sk % 2 == 0 else 0, "ricochet": 1, "pierce": 3, "life": 4.0, "distance": 2000.0
		}, 12.0)
	var asamples: Array[float] = []
	var apeak := 0
	for af in 120:
		for sh in arena.shots:
			sh.life = 4.0; sh.remaining = 2000.0; sh.pierce = 3
		var at0 := Time.get_ticks_usec()
		arena.advance_shots(1.0 / 60.0)
		asamples.append((Time.get_ticks_usec() - at0) / 1000.0)
		apeak = maxi(apeak, arena.shots.size())
	asamples.sort()
	var asum := 0.0
	for av in asamples:
		asum += av
	var arena_res := {
		"label": "arena_240_bullet_storm",
		"frames": 120,
		"avg_ms": snappedf(asum / 120.0, 0.001),
		"p95_ms": snappedf(asamples[114], 0.001),
		"peak_shots": apeak,
		"cap": arena.budget.effective_max_shots(),
		"condensed_splits": arena.total_condensed,
		"fusions": arena.fusions
	}
	arena.free()

	print("BENCH_JSON_BEGIN")
	print(JSON.stringify({
		"engine": "Godot " + Engine.get_version_info().string,
		"beam_benchmarks": results,
		"projectile_benchmark": proj_res,
		"arena_240_benchmark": arena_res,
		"energy_conservation": {
			"theoretical_total_scale": 5.184,
			"actual_condensed_scale": snappedf(sum_scale, 0.0001),
			"error_pct": conservation_err_pct,
			"branches_spawned": cbeam.branches,
			"splits_condensed": cbeam.condensed_splits
		}
	}, "", false))
	print("BENCH_JSON_END")
	quit(0)
