extends RefCounted

# 交互式基础模块实测沙盒：取消录制回放视频，直接用未改装裸枪实例实时瞄准、开火并切换激光/实体弹。
const I = preload("res://scripts/instruments.gd")
const Pattern = preload("res://scripts/pattern.gd")
const Fusion = preload("res://scripts/fusion.gd")
const Circuit = preload("res://scripts/circuit.gd")
const LabScene = preload("res://scenes/lab.tscn")
const AREA := Rect2(493, 125, 749, 268)
const DT := 1.0 / 60.0

var app
var model := 0 # 0: 折线, 1: 星弧 (未改装基础机型)
var laser := false # 是否启用激光
var patrol := false
var bare_only := false # true = 对照纯裸枪, false = 裸枪 + 试制件
var sim = null
var firing := false
var mouse_inside := false
var mouse_canvas := Vector2.ZERO
var zoom := 1.0
var offset := Vector2.ZERO
var live_damage := 0.0
var live_peak := 0
var live_hits := 0
var accum := 0.0
var sim_elapsed := 0.0
var enabled := false

var gun_btn: Button
var laser_btn: Button
var mode_btn: Button
var compare_btn: Button
var reset_btn: Button

func _init(host):
	app = host
	gun_btn = app.button("机型 · 折线", 594, 80, 124, 34, toggle_model)
	gun_btn.tooltip_text = "切换未改装的基础枪型（折线 / 星弧），不附带靶场里的其他改装件。"
	laser_btn = app.button("弹种 · 实体弹", 726, 80, 134, 34, toggle_laser)
	laser_btn.tooltip_text = "直接切换当前基础实测实例是否装配激光枪管。"
	mode_btn = app.button("固定靶", 868, 80, 102, 34, change_targets)
	mode_btn.tooltip_text = "切换静止三靶或巡逻三靶。"
	compare_btn = app.button("当前 · 试制", 978, 80, 132, 34, swap_bare)
	compare_btn.tooltip_text = "在「未改装裸枪 + 试制模块」与「纯裸枪」之间快速切换对比。"
	reset_btn = app.button("重置实测", 1118, 80, 124, 34, reset_sandbox)
	var canvas := Control.new()
	app.place(canvas, int(AREA.position.x), int(AREA.position.y), int(AREA.size.x), int(AREA.size.y))
	canvas.mouse_default_cursor_shape = Control.CURSOR_CROSS
	canvas.gui_input.connect(on_canvas_input)
	canvas.mouse_entered.connect(func(): mouse_inside = true)
	canvas.mouse_exited.connect(func():
		mouse_inside = false
		firing = false
		if is_instance_valid(sim):
			sim.stop_beam()
	)
	compute_viewport()

func compute_viewport() -> void:
	var bounds := Rect2(140, 195, 580, 330)
	zoom = minf(AREA.size.x / bounds.size.x, AREA.size.y / bounds.size.y) * 0.96
	offset = AREA.get_center() - bounds.get_center() * zoom

func pt(p: Vector2) -> Vector2:
	return p * zoom + offset

func world_pt(screen_p: Vector2) -> Vector2:
	return (screen_p - offset) / maxf(0.001, zoom)

func enable(on: bool) -> void:
	enabled = on
	for b in [gun_btn, laser_btn, mode_btn, compare_btn, reset_btn]:
		b.disabled = not on
	if not on:
		firing = false
		free_sim()

func free_sim() -> void:
	if is_instance_valid(sim):
		sim.free()
		sim = null

func baseline():
	return app.bench.baseline(model, laser)

func set_laser(on: bool) -> void:
	if laser == on:
		return
	laser = on
	laser_btn.text = "弹种 · 激光" if laser else "弹种 · 实体弹"
	app.evaluate()

func toggle_laser() -> void:
	set_laser(not laser)

func set_model(m: int) -> void:
	model = m % 2
	gun_btn.text = "机型 · 星弧" if model == 1 else "机型 · 折线"
	app.evaluate()

func toggle_model() -> void:
	set_model(1 - model)

func change_targets() -> void:
	patrol = not patrol
	mode_btn.text = "巡逻靶" if patrol else "固定靶"
	app.evaluate()

func swap_bare() -> void:
	bare_only = not bare_only
	compare_btn.text = "当前 · 纯裸枪" if bare_only else "当前 · 试制"
	reset_sandbox()

func configure() -> void:
	enable(true)
	reset_sandbox()

func reset_sandbox() -> void:
	free_sim()
	firing = false
	live_damage = 0.0
	live_peak = 0
	live_hits = 0
	sim_elapsed = 0.0
	accum = 0.0
	var board = baseline()
	if not bare_only and not app.draft.is_empty():
		var err: String = board.install(1, app.draft)
		if err != "":
			app.say(err, app.RED)
	sim = LabScene.instantiate()
	sim.board = board
	sim.plan = board.compile_plan()
	sim.reset_lab()
	sim.targets = sim.TARGETS.duplicate() if patrol else app.bench.TARGETS.duplicate()
	sim.simulation = true
	sim.aim = Vector2.RIGHT
	app.ui.queue_redraw()

func fire_once_for_test(frames := 30) -> void:
	if not is_instance_valid(sim):
		return
	for _i in frames:
		step_sim(DT, true)

func step_sim(dt: float, trigger: bool) -> void:
	if not is_instance_valid(sim):
		return
	sim_elapsed += dt
	sim.elapsed = sim_elapsed
	if patrol:
		sim.patrol_targets()
	for i in sim.targets.size():
		sim.flash[i] = maxf(0.0, sim.flash[i] - dt)
		if sim.reboot[i] > 0:
			sim.reboot[i] -= dt
			if sim.reboot[i] <= 0:
				sim.hp[i] = sim.MAX_HP
	var hp_before := 0.0
	for h in sim.hp:
		hp_before += h
	sim.advance_weapon(dt)
	if sim.plan.laser:
		if trigger and sim.cooldown <= 0 and sim.reload_left <= 0:
			sim.sustain_beam(dt)
		else:
			sim.stop_beam()
	elif trigger:
		sim.fire()
	sim.advance_shots(dt)
	var hp_after := 0.0
	for h in sim.hp:
		hp_after += h
	if hp_before > hp_after:
		live_damage += (hp_before - hp_after)
	live_hits = sim.hits
	var active_count: int = sim.shots.size() + (sim.beam.branches if sim.beam_time > 0 else 0)
	live_peak = maxi(live_peak, active_count)

func on_canvas_input(event: InputEvent) -> void:
	if not enabled or not is_instance_valid(sim):
		return
	if event is InputEventMouseMotion:
		mouse_canvas = event.position + AREA.position
		var w := world_pt(mouse_canvas)
		if sim.pilot.distance_to(w) > 4.0:
			sim.aim = sim.pilot.direction_to(w)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_canvas = event.position + AREA.position
		var w := world_pt(mouse_canvas)
		if sim.pilot.distance_to(w) > 4.0:
			sim.aim = sim.pilot.direction_to(w)
		firing = event.pressed
		if firing and not sim.plan.laser:
			sim.fire()
		elif not firing and sim.plan.laser:
			sim.stop_beam()

func tick(dt: float) -> void:
	if not enabled or not is_instance_valid(sim):
		return
	accum += minf(dt, 0.05)
	while accum >= DT:
		accum -= DT
		step_sim(DT, firing)
	app.ui.queue_redraw()

func draw_live_sandbox(c: Control) -> void:
	I.grid(c, AREA, 31)
	if not is_instance_valid(sim):
		app.txt(540, 255, app.install_error if app.install_error != "" else "选择模板或调整参数后即可直接在此开火实测", 16, I.GOLD, 660)
		return
	var pilot := pt(sim.pilot)
	var facing: Vector2 = sim.aim
	c.draw_dashed_line(pilot, pilot + facing * minf(135.0, zoom * 120.0), Color(I.MINT, 0.28), 1.2, 5.0)
	# 靶机与重启倒计时
	for j in sim.targets.size():
		var pos := pt(sim.targets[j])
		var r := 24.0 * zoom
		if sim.hp[j] <= 0:
			c.draw_arc(pos, r, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - sim.reboot[j] / 2.3), 28, I.CYAN, 2.2, true)
		else:
			I.target(c, pos, r, sim.hp[j], sim.flash[j] > 0, sim_elapsed)
			if sim.hp[j] < sim.MAX_HP:
				var dmg_x := minf(pos.x + r + 12, 1178.0)
				I.pill(c, Rect2(dmg_x - 6, pos.y - 20, 56, 20), Color("1B150E", 0.88), Color(I.GOLD, 0.45))
				app.txt(dmg_x, pos.y - 5, "−%.1f" % (sim.MAX_HP - sim.hp[j]), 12, I.GOLD)
	# 爆炸波
	for burst in sim.bursts:
		var rad: float = sim.BLAST_RADIUS * zoom * (1.0 - burst.time / 0.25)
		var v := pt(burst.p)
		if AREA.grow(-rad).has_point(v):
			c.draw_circle(v, maxf(2.0, rad), Color(I.GOLD, 0.78 * burst.time / 0.25), false, 2.0, true)
	# 激光光路（含模块节点与反射火花）
	I.beam(c, sim.beam.paths, sim.beam.contacts, sim.beam_width, sim.beam_time, offset, zoom, 1.0, sim.beam.reflections)
	# 实体弹与星环（高密弹幕自动切换单折线 LOD）
	var dense_shots: bool = sim.shots.size() > 24
	for b in sim.shots:
		if b.get("burn_zone", false):
			var zp := pt(b.center)
			if AREA.has_point(zp):
				I.burn_zone(c, zp, float(b.radius) * zoom, float(b.life) / maxf(0.01, float(b.max_life)), float(b.phase), sim_elapsed, int(b.get("count", 5)), int(b.get("merge_stacks", 1)), float(b.get("merge_flash", 0.0)))
			continue
		if not sim.FIELD.has_point(b.p):
			continue
		var p := pt(b.p)
		if not AREA.has_point(p):
			continue
		var vis: Dictionary = b.get("visual", {})
		var col: Color = Fusion.COLORS.get(b.tone, I.GOLD if b.star else I.MINT)
		if not vis.is_empty():
			col = I.visual_color(vis, col)
		var screen_trail := []
		if dense_shots:
			var tpts := PackedVector2Array()
			for tp in b.trail:
				var q := pt(tp)
				if AREA.has_point(q):
					tpts.append(q)
			tpts.append(p)
			if tpts.size() >= 2:
				c.draw_polyline(tpts, Color(col, 0.72), 3.0 if b.tone != "" else 2.2, false)
		else:
			var last := p
			for k in range(b.trail.size() - 1, -1, -1):
				var prev := pt(b.trail[k])
				if AREA.has_point(prev):
					screen_trail.append(prev)
				if AREA.has_point(prev) and AREA.has_point(last):
					var f := float(k + 1) / maxf(1.0, float(b.trail.size()))
					c.draw_line(prev, last, Color(col, 0.2 * f), f * (10.0 if b.tone != "" else 7.0), true)
					c.draw_line(prev, last, Color(col, 0.88 * f), 2.8 * f, true)
				last = prev
			screen_trail.reverse()
		if not vis.is_empty():
			var scaled_vis: Dictionary = vis.duplicate()
			scaled_vis["scale"] = clampf(float(vis.get("scale", 1.0)) * zoom, 0.75, 1.55)
			I.draw_custom_bullet(c, p, b.v, float(b.damage), scaled_vis, sim_elapsed, dense_shots, Vector2.ZERO, screen_trail)
		else:
			var rad := clampf(6.0 * zoom, 4.0, 7.5)
			if sim.shots.size() <= 44:
				I.glow(c, p, rad, col)
			if b.star:
				c.draw_colored_polygon(Pattern.star_points(p, rad * (1.35 if b.has("center") else 1.95), b.get("phase", sim_elapsed * 4.0)), col)
			else:
				c.draw_circle(p, rad * 0.82, col)
			c.draw_circle(p, rad * 0.36, Color.WHITE)
	# 发射机师（2D 二次元 Q 版小人）
	var Roster = preload("res://scripts/roster.gd")
	var ch: Dictionary = Roster.CHARACTERS[1 if model == 1 else 0]
	Roster.draw_character(c, ch, pilot, facing.angle(), laser, sim_elapsed, maxf(0.75, zoom * 0.92), sim.cooldown, false)
	# 实时准星
	if mouse_inside and AREA.has_point(mouse_canvas):
		c.draw_arc(mouse_canvas, 9.0, 0, TAU, 20, Color(I.MINT, 0.72), 1.2, true)
		c.draw_circle(mouse_canvas, 2.0, Color.WHITE)
	# 四角半透明实时 HUD 胶囊
	var tag: String = "未改装纯裸枪" if bare_only else ("未改装 + " + app.draft.get("name", "试制"))
	var tl_txt := tag + "  /  " + ("激光" if laser else "实体弹")
	var tl_w := clampf(app.lab.font.get_string_size(tl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 26.0, 148.0, 260.0)
	I.pill(c, Rect2(501, 132, tl_w, 24), Color("09131F", 0.88), Color(I.GOLD if bare_only else I.MINT, 0.45))
	app.txt(513, 149, tl_txt, 13, I.GOLD if bare_only else I.TEXT, 240)
	var tr_txt := ("蓄能 %3d%% · 弹 %02d/%02d" % [roundi(sim.beam_ratio * 100), sim.ammo, sim.plan.capacity]) if laser else ("装填中" if sim.reload_left > 0 else "弹匣 %02d/%02d · 在场 %02d" % [sim.ammo, sim.plan.capacity, sim.shots.size()])
	var tr_w := 168.0
	I.pill(c, Rect2(AREA.end.x - tr_w - 8, 132, tr_w, 24), Color("09131F", 0.88), Color(I.MINT, 0.4))
	app.txt(AREA.end.x - tr_w + 4, 149, tr_txt, 12, I.MINT)
	I.pill(c, Rect2(501, AREA.end.y - 30, 212, 22), Color("09131F", 0.84), I.GRID)
	app.txt(512, AREA.end.y - 14, "鼠标瞄准 · 按住左键实时开火测试", 12, I.DIM)
	I.pill(c, Rect2(AREA.end.x - 166, AREA.end.y - 31, 158, 24), Color("19150E", 0.88), Color(I.GOLD, 0.45))
	app.txt(AREA.end.x - 154, AREA.end.y - 14, "实测扣血 %6.1f" % live_damage, 13, I.GOLD)
	# 四枚核心指标卡片
	var cand_dmg: float = app.candidate.get("damage", 0.0)
	var orig_dmg: float = app.original.get("damage", 0.0)
	var delta_dmg: float = cand_dmg - orig_dmg
	var dmg_col := I.MINT if delta_dmg > 0.05 else (I.RED if delta_dmg < -0.05 else I.GOLD)
	var kpi_labels := ["基准总伤  裸枪 → 试制", "理论射程" if laser else "主弹射程", "实测峰值数量", "裸枪 + 模块功耗"]
	var kpi_vals := ["%.1f → %.1f" % [orig_dmg, cand_dmg], "%d px" % roundi(sim.plan.reach), "%d 支" % maxi(live_peak, app.candidate.get("peak", 0)), "%d / %d W" % [sim.board.power(), sim.board.limit()]]
	var kpi_cols := [dmg_col, I.CYAN, I.TEXT, I.GOLD]
	for k in 4:
		var tile := Rect2(493 + k * 189, 405, 180, 46)
		I.rounded_box(c, tile, Color("0D1724"), I.GRID, 7, 1.0, true)
		app.txt(tile.position.x + 12, tile.position.y + 17, kpi_labels[k], 12, I.DIM)
		app.txt(tile.position.x + 12, tile.position.y + 38, kpi_vals[k], 17, kpi_cols[k])

func paint() -> void:
	var c: Control = app.ui
	app.txt(495, 102, "裸枪实测", 18, I.TEXT)
	draw_live_sandbox(c)
	app.txt(495, 503, "组合试射", 18, I.TEXT)
	I.pill(c, Rect2(710, 484, 154, 24), Color("112031"), Color(I.BLUE, 0.38))
	c.draw_string(app.lab.font, Vector2(710, 501), Circuit.GUN_NAMES[model] + "  /  裸枪基准", HORIZONTAL_ALIGNMENT_CENTER, 154, 13, I.BLUE)
	app.txt(910, 503, "光路触发点" if laser else "动作执行序", 18, I.TEXT)
	if app.report.is_empty() or (app.refresh_at == 0 and (app.tested == "" or app.tested != app.editor.text)):
		return
	I.rounded_box(c, Rect2(491, 514, 372, 24), Color("0C1520"), I.GRID, 5, 1.0)
	for k in 4:
		app.txt([500, 582, 684, 798][k], 530, ["组合", "齐射一次", "激光 2 s", "峰值"][k], 13, I.DIM)
	var max_dmg := 1.0
	for row in app.report:
		if not row.has("error"):
			max_dmg = maxf(max_dmg, row.damage)
	for k in 5:
		var a: Dictionary = app.report[k * 2]
		var b: Dictionary = app.report[k * 2 + 1]
		var y := 561 + 29 * k
		if k % 2 == 1:
			c.draw_rect(Rect2(491, y - 19, 372, 27), Color("111D2B", 0.65))
		c.draw_line(Vector2(491, y - 20), Vector2(863, y - 20), Color(I.GRID, 0.6))
		app.txt(500, y, ("＋" if k else "") + a.mode, 14, I.TEXT)
		if not a.has("error"):
			c.draw_rect(Rect2(582, y - 13, clampf(a.damage / max_dmg * 76.0, 4.0, 76.0), 15), Color(I.BLUE, 0.14))
		app.txt(584, y, "超载" if a.has("error") else "%.1f" % a.damage, 14, I.GOLD if a.has("error") else I.BLUE)
		if not b.has("error"):
			c.draw_rect(Rect2(684, y - 13, clampf(b.damage / max_dmg * 76.0, 4.0, 76.0), 15), Color(I.MINT, 0.14))
		app.txt(686, y, "超载" if b.has("error") else "%.1f" % b.damage, 14, I.GOLD if b.has("error") else I.MINT)
		app.txt(804, y, str(maxi(a.get("peak", 0), b.get("peak", 0))), 14, I.TEXT)
	if app.candidate.is_empty():
		return
	var logs: Array = app.candidate.get("log", [])
	var n := mini(6, logs.size())
	if n == 0:
		app.txt(912, 555, "本次没有计时动作", 14, I.DIM)
	if n > 1:
		c.draw_line(Vector2(917, 534), Vector2(917, 534 + 25 * (n - 1)), Color("2E4C61"), 1.6)
	for k in n:
		var y := 534 + 25 * k
		c.draw_circle(Vector2(917, y), 3.8, I.MINT)
		app.txt(931, y + 5, logs[k], 13, I.TEXT, 304)
	if n <= 4 and is_instance_valid(sim):
		var stats := "光头 %d px/s  ·  满蓄 %.1f 伤害/秒" % [sim.plan.speed * Circuit.HEAD_SCALE, sim.plan.dps] if laser else "初速 %d px/s  ·  基伤 %d  ·  %s" % [sim.plan.speed, sim.plan.damage, ("巡逻" if patrol else "固定三靶")]
		I.pill(c, Rect2(908, 636, 334, 26), Color("0C1622"), I.GRID)
		app.txt(920, 654, stats, 13, I.BLUE)
	if n < 6:
		app.txt(912, 683, "实时手操沙盒  ·  未改装裸枪独立实例", 12, I.DIM)
