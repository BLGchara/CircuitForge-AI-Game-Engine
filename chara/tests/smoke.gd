extends SceneTree

var failed := 0
var total := 0
var lab
const Circuit = preload("res://scripts/circuit.gd")
const SuiteCore = preload("res://tests/suites/suite_core.gd")
const SuiteMid = preload("res://tests/suites/suite_mid.gd")
const SuiteUiForge = preload("res://tests/suites/suite_ui_forge.gd")
const SuiteCombat = preload("res://tests/suites/suite_combat.gd")
const SuiteModern = preload("res://tests/suites/suite_modern.gd")

func check(condition: bool, message: String) -> void:
	total += 1
	if not condition:
		failed += 1
		printerr("FAIL ",message)

var _only_suites: PackedStringArray = PackedStringArray()

func _parse_only_args() -> PackedStringArray:
	var args := OS.get_cmdline_user_args()
	var out := PackedStringArray()
	for i in args.size():
		var a := str(args[i])
		var raw := ""
		if a == "--only" and i + 1 < args.size():
			raw = str(args[i + 1])
		elif a.begins_with("--only="):
			raw = a.substr(7)
		if raw != "":
			for part in raw.split(",", false):
				var k := part.strip_edges().to_lower()
				if k != "" and not out.has(k):
					out.append(k)
	return out

func _suite_enabled(name: String) -> bool:
	return _only_suites.is_empty() or _only_suites.has(name)

func _initialize() -> void:
	if "--v510-window" in OS.get_cmdline_user_args():
		call_deferred("_v510_window")
		return
	if "--v54-bench" in OS.get_cmdline_user_args():
		test_v54_laser()
		quit(1 if failed else 0)
		return
	_only_suites = _parse_only_args()
	if _suite_enabled("mid"):
		call_deferred("test_v53_strict_tutorial_lock")
		call_deferred("test_v52_four_segment_skill")
	call_deferred("run")

func run() -> void:
	lab = load("res://scenes/lab.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	if _suite_enabled("core"):
		var panel = lab.get_node("CircuitPanel")
		lab.modify(panel.action_at(panel.cell(0)))
		check(not lab.editing and lab.inside,"v8.0 靶场打开整枪层不暂停试射")
		lab.modify(panel.action_at(panel.cell(0)))
		lab.modify(panel.action_at(panel.shelf(0).get_center()))
		lab.modify("slot:1")
		lab.modify("part:收束")
		check(lab.plan.rays.size()==3 and is_equal_approx(lab.plan.rays[1].x,0.095),"先扇射后收束")
		lab.modify("slot:2")
		lab.modify("part:扇射")
		check(lab.board.gun[2]=="" and lab.board.available("扇射")==0,"枪械库存耗尽")
		lab.modify("back")
		check(not lab.inside and lab.board.grid.count("枪械")==1,"枪械只占一格")
		lab.modify("play")
		lab.fire()
		check(lab.shots.size()==3,"出膛弹数")
		lab.modify("pause")
		var old_position: Vector2 = lab.shots[0].p
		lab._physics_process(1.0/60)
		check(not lab.editing and lab.shots[0].p != old_position,"v8.0 靶场取消暂停，子弹持续实时飞行")
		test_board()
		test_flight()
		test_rewards()
		test_random()
		test_attributes()
		test_life_range()
		test_power()
		test_gun()
		test_beam()
		test_tracking()
		test_v46_proximity_homing()
		test_v47_multi_stack()
		test_campaign()
		test_v451_backup()
		test_v451_weapon_switch()
	if _suite_enabled("mid"):
		test_v51_ux_and_balance()
		test_v54_feedback()
		test_v54_optics()
		test_v54_laser()
		test_v54_burn()
		test_v55()
	if _suite_enabled("combat"):
		test_v56()
	if _suite_enabled("ui"):
		test_v57()
		await test_v58()
	if _suite_enabled("combat"):
		await _test_v61_dual_hp_armor()
	if _suite_enabled("ui"):
		await test_v59()
		_test_v60_wave1()
	if _suite_enabled("combat"):
		await _test_v62_wave3()
		await _test_v63_polish()
		await _test_v70_polish_and_economy()
		await _test_v80_milestone()
		await _test_v81_milestone()
		_test_v83_balance_dot_terrains()
	if _suite_enabled("modern"):
		await _test_v090_maps()
		await _test_v091()
		await _test_v092()
		await _test_v093()
		_test_v094_cap_fire_and_validation()
		await _test_v095_perf_and_modularization()
	# 给混音线程留出回收已停止的临时音流的时间。
	if _suite_enabled("ui"):
		await _test_v510_title_settings_and_persistence()
	print("Checks: ",total,"   Failures: ",failed)
	quit(1 if failed else 0)

const V510Profile = preload("res://scripts/profile.gd")
const V510Audio = preload("res://scripts/sfx.gd")
const V510Prefs := {
	"fullscreen": true, "perf_tier": 0, "show_telemetry": true,
	"bgm_track": "main_2", "bgm_title_mode": "loop", "bgm_muted": true, "combat_bgm_muted": true, "bgm_volume": 0.4,
	"sfx_muted": true, "sfx_volume": 1.0, "show_aim_guide": false,
	"shake_enabled": false, "blast_shake_enabled": false, "guide_enabled": true
}

func _v510_check_settings(actual: Dictionary, expected: Dictionary, stage: String) -> void:
	SuiteUiForge._v510_check_settings(self, actual, expected, stage)

func _v510_profile(path: String, backup: String) -> void:
	SuiteUiForge._v510_profile(self, path, backup)

func _v510_audio() -> void:
	SuiteUiForge._v510_audio(self)

func _v510_item(game: Node2D, id: String) -> void:
	SuiteUiForge._v510_item(self, game, id)

func _v510_layout(game: Node2D) -> void:
	SuiteUiForge._v510_layout(self, game)

func _v510_dialogs(game: Node2D, api: String) -> void:
	SuiteUiForge._v510_dialogs(self, game, api)

func _v510_modes(game: Node2D, path: String) -> void:
	SuiteUiForge._v510_modes(self, game, path)

# 独立窗口回归覆盖无头模式明确跳过的战役写盘分支。
func _v510_window() -> void:
	await SuiteUiForge._v510_window(self)

func _v510_frame() -> void:
	await SuiteUiForge._v510_frame(self)

func _test_v510_title_settings_and_persistence() -> void:
	await SuiteUiForge._test_v510_title_settings_and_persistence(self)

const V59Api = preload("res://scripts/api_auditor.gd")
const V59Pattern = preload("res://scripts/pattern.gd")
const V59Nova := {"op":"nova", "count":5, "ratio":0.36}
const V59High := {"name":"满幅", "watts":6, "steps":[{"op":"split", "count":9, "angle":2, "ratio":1.0}]}

func test_v59() -> void:
	await SuiteUiForge.test_v59(self)

func _test_v59_new_dsl_ops_and_physics(a: Node2D, training: Node2D) -> void:
	SuiteUiForge._test_v59_new_dsl_ops_and_physics(self, a, training)

func _test_v59_colloquial_and_unknown_terms() -> void:
	SuiteUiForge._test_v59_colloquial_and_unknown_terms(self)

func _test_v59_sandbox_audit_pricing_and_autobalance() -> void:
	SuiteUiForge._test_v59_sandbox_audit_pricing_and_autobalance(self)

func _v59_buttons(control: Node) -> Dictionary:
	return SuiteUiForge._v59_buttons(self, control)

func _test_v59_warehouse_permissions_and_drafts(a: Node2D, training: Node2D, path: String) -> void:
	SuiteUiForge._test_v59_warehouse_permissions_and_drafts(self, a, training, path)

func _v59_response(content: String) -> String:
	return SuiteUiForge._v59_response(self, content)

func _test_v59_api_auditor_protocol_and_double_lock(path: String) -> void:
	SuiteUiForge._test_v59_api_auditor_protocol_and_double_lock(self, path)

# 只在回环地址临时监听，用真实 HTTPRequest 验证一次回调、超时、释放与防连点。
func _v59_local_http(training: Node2D) -> void:
	await SuiteUiForge._v59_local_http(self, training)

func _test_v59_glossary_and_modal_subdialogs(training: Node2D) -> void:
	SuiteUiForge._test_v59_glossary_and_modal_subdialogs(self, training)

const V60Ice := {"op":"zone", "trigger":"trail", "element":"ice", "effect":"slow", "power":0.4, "radius":34, "seconds":2.0}
const V60Venom := {"op":"status", "kind":"poison", "seconds":2.0, "strength":0.35}
const V60Wave := {"op":"motion", "style":"wave", "amp":24, "freq":2.0}
const V60Turret := {"op":"utility", "kind":"turret", "seconds":3.0, "power":0.35}
const V60Ring := {"op":"orbit", "count":3, "radius":28, "rpm":60, "seconds":1.0, "ratio":0.1}
const V60Rule := {"op":"fusion", "scope":"pair", "contact":"body", "range_scale":1.0, "gain":1.0}

func _test_v60_wave1() -> void:
	SuiteUiForge._test_v60_wave1(self)

func _test_v60_waves(a: Node2D) -> void:
	SuiteUiForge._test_v60_waves(self, a)

func _test_v60_forge(modal: CanvasLayer) -> void:
	SuiteUiForge._test_v60_forge(self, modal)

func _test_v60_zones(a: Node2D, t: Node2D) -> void:
	SuiteUiForge._test_v60_zones(self, a, t)

func _test_v60_events(a: Node2D, t: Node2D) -> void:
	SuiteUiForge._test_v60_events(self, a, t)

func _test_v60_fusion(a: Node2D, t: Node2D) -> void:
	SuiteUiForge._test_v60_fusion(self, a, t)

# 带奇数 JUNK 块的短 PCM 样本。文件与合成缓存分开构造，以便验证声道、符号和帧数。
func _v60_wav(path: String, rate: int, channels: int, bits: int) -> void:
	SuiteUiForge._v60_wav(self, path, rate, channels, bits)

# 8 kHz 单声道、800 个零样本的 Vorbis 夹具。压缩后随测试携带，运行时不依赖编码器。
func _v60_silence() -> PackedByteArray:
	return SuiteUiForge._v60_silence(self)

func _test_v60_media(tmp: String) -> void:
	SuiteUiForge._test_v60_media(self, tmp)

func fresh() -> void:
	lab.board = Circuit.new()
	lab.stored.clear()
	lab.rewards = 0
	lab.plan = lab.board.compile_plan()
	lab.reset_lab()
	lab.aim = Vector2.RIGHT
	lab.modify("play")

func test_board() -> void:
	SuiteCore.test_board(self)

func frames(n: int) -> void:
	for i in n:
		lab.advance_weapon(1.0/60)
		lab.advance_shots(1.0/60)

func test_flight() -> void:
	SuiteCore.test_flight(self)

func test_rewards() -> void:
	SuiteCore.test_rewards(self)

func test_random() -> void:
	SuiteCore.test_random(self)

func test_attributes() -> void:
	SuiteCore.test_attributes(self)

func test_life_range() -> void:
	SuiteCore.test_life_range(self)

func test_power() -> void:
	SuiteCore.test_power(self)

func test_gun() -> void:
	SuiteCore.test_gun(self)

func hold_beam(n: int) -> void:
	SuiteCore.hold_beam(self, n)

func plain_laser() -> void:
	SuiteCore.plain_laser(self)

func test_beam() -> void:
	SuiteCore.test_beam(self)

func test_tracking() -> void:
	SuiteCore.test_tracking(self)

func test_v46_proximity_homing() -> void:
	SuiteCore.test_v46_proximity_homing(self)

func test_v46_beam_pull() -> void:
	SuiteCore.test_v46_beam_pull(self)

func _v47_board(part: String, copies: int, laser := false) -> Circuit:
	return SuiteCore._v47_board(self, part, copies, laser)

func test_v47_multi_stack() -> void:
	SuiteCore.test_v47_multi_stack(self)

func _test_v47_seek(arena: Node2D) -> void:
	SuiteCore._test_v47_seek(self, arena)

func _test_v47_shards(arena: Node2D) -> void:
	SuiteCore._test_v47_shards(self, arena)

func _test_v47_control(arena: Node2D) -> void:
	SuiteCore._test_v47_control(self, arena)

func _test_v47_bonuses(arena: Node2D) -> void:
	SuiteCore._test_v47_bonuses(self, arena)

func _test_v47_combined_beam(arena: Node2D) -> void:
	SuiteCore._test_v47_combined_beam(self, arena)

func test_campaign() -> void:
	SuiteCore.test_campaign(self)

# v4.5.1 专项回归：新人体验期间保留原档，切换模式隔离撤销与拖放。
func test_v451_backup() -> void:
	SuiteCore.test_v451_backup(self)

func test_v451_weapon_switch() -> void:
	SuiteCore.test_v451_weapon_switch(self)

func test_v51_ux_and_balance() -> void:
	SuiteMid.test_v51_ux_and_balance(self)

func _test_v51_lab_escape(esc: InputEventKey) -> void:
	SuiteMid._test_v51_lab_escape(self, esc)

func _test_v51_arena_escape(arena: Node2D, esc: InputEventKey) -> void:
	SuiteMid._test_v51_arena_escape(self, arena, esc)

func _test_v51_starters(arena: Node2D) -> void:
	SuiteMid._test_v51_starters(self, arena)

func _test_v51_drops(arena: Node2D) -> void:
	SuiteMid._test_v51_drops(self, arena)

func _test_v51_tutorial(arena: Node2D, esc: InputEventKey) -> void:
	SuiteMid._test_v51_tutorial(self, arena, esc)

func _test_v51_skill_ready(arena: Node2D) -> void:
	SuiteMid._test_v51_skill_ready(self, arena)

func test_v52_four_segment_skill() -> void:
	SuiteMid.test_v52_four_segment_skill(self)

func _test_v52_charge_sources(arena: Node2D) -> void:
	SuiteMid._test_v52_charge_sources(self, arena)

func _test_v52_vanguard(arena: Node2D) -> void:
	SuiteMid._test_v52_vanguard(self, arena)

func _test_v52_prism(arena: Node2D) -> void:
	SuiteMid._test_v52_prism(self, arena)

func _test_v52_striker(arena: Node2D) -> void:
	SuiteMid._test_v52_striker(self, arena)

func _v53_key(arena: Node2D, code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.ctrl_pressed = code == KEY_Z
	arena._unhandled_input(event)

func _v53_mouse(arena: Node2D, pos: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = arena.get_canvas_transform() * pos
	event.pressed = pressed
	event.button_index = button
	arena._unhandled_input(event)

func _v53_click(arena: Node2D, pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_v53_mouse(arena, pos, true, button)
	_v53_mouse(arena, pos, false, button)

func _v53_drag_to(arena: Node2D, pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = arena.get_canvas_transform() * pos
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	arena._unhandled_input(motion)

func _v53_hold_fire(arena: Node2D, pos: Vector2) -> void:
	# 无头窗口没有系统光标。注入实际按键状态，并把瞄准点对齐视口鼠标。
	var viewport: Viewport = arena.get_viewport()
	var original: Transform2D = viewport.canvas_transform
	arena._physics_process(0.0)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	viewport.canvas_transform = Transform2D(0.0, viewport.get_mouse_position() - pos)
	check(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not arena.require_fire_release and arena.get_global_mouse_position().is_equal_approx(pos), "教学试射模拟按住左键且光标命中测试位置")
	for tick in 3:
		arena._physics_process(1.0 / 60.0)
	viewport.canvas_transform = original
	var release: InputEventMouseButton = event.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()

func _v53_bench_state(arena: Node2D) -> Array:
	return SuiteMid._v53_bench_state(self, arena)

func _v53_check_bench_lock(arena: Node2D, step: int) -> void:
	SuiteMid._v53_check_bench_lock(self, arena, step)

func _v53_install_chip(arena: Node2D, part: String, slot: int, by_drag: bool) -> void:
	SuiteMid._v53_install_chip(self, arena, part, slot, by_drag)

func _v53_combat_controls(arena: Node2D, stage: int) -> void:
	SuiteMid._v53_combat_controls(self, arena, stage)

func test_v53_strict_tutorial_lock() -> void:
	SuiteMid.test_v53_strict_tutorial_lock(self)

# v5.4：固定枪口、三靶巡逻，独立计时满蓄光路，计时区间不含配装和断言。
func test_v54_laser() -> void:
	SuiteMid.test_v54_laser(self)

func test_v54_optics() -> void:
	SuiteMid.test_v54_optics(self)

func test_v54_feedback() -> void:
	SuiteMid.test_v54_feedback(self)

func test_v54_burn() -> void:
	SuiteMid.test_v54_burn(self)

# v5.5 · 星弧、光路隔离、战役节奏与技能上限
func test_v55() -> void:
	SuiteMid.test_v55(self)

func _test_v55_weapon(arena: Node2D) -> void:
	SuiteMid._test_v55_weapon(self, arena)

func _v55_straight_beam(arena: Node2D, context: String) -> void:
	SuiteMid._v55_straight_beam(self, arena, context)

func _test_v55_mirrors(arena: Node2D) -> void:
	SuiteMid._test_v55_mirrors(self, arena)

func _test_v55_schedule(arena: Node2D) -> void:
	SuiteMid._test_v55_schedule(self, arena)

func _test_v55_loot(arena: Node2D) -> void:
	SuiteMid._test_v55_loot(self, arena)

func _test_v55_skills(arena: Node2D) -> void:
	SuiteMid._test_v55_skills(self, arena)

func test_v56() -> void:
	SuiteCombat.test_v56(self)

func _v56_spawn(a: Node2D, id: String) -> Dictionary:
	a.setup_run(0, 1, 5601)
	a.campaign_boss_id = id
	a.start_wave(7)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	return a.enemies[0]

func _test_v56_bosses(a: Node2D) -> void:
	SuiteCombat._test_v56_bosses(self, a)

func _test_v56_endless_balance(a: Node2D) -> void:
	SuiteCombat._test_v56_endless_balance(self, a)

func _test_v56_skill_scaling(a: Node2D) -> void:
	SuiteCombat._test_v56_skill_scaling(self, a)

func _test_v56_burn_merge() -> void:
	SuiteCombat._test_v56_burn_merge(self)

func _test_v56_deflect_rework(a: Node2D) -> void:
	SuiteCombat._test_v56_deflect_rework(self, a)

func _test_v56_tutorial_stats_panel(a: Node2D) -> void:
	SuiteCombat._test_v56_tutorial_stats_panel(self, a)

func _v57_buy_tutorial(a: Node2D) -> void:
	SuiteUiForge._v57_buy_tutorial(self, a)

const V57Forge = preload("res://scripts/nl_forge.gd")
const V57Roster = preload("res://scripts/roster.gd")
const V57Shop = preload("res://scripts/shop_room.gd")

func test_v57() -> void:
	SuiteUiForge.test_v57(self)

func _test_v57_cap_notices(a: Node2D) -> void:
	SuiteUiForge._test_v57_cap_notices(self, a)

func _test_v57_gun_limits() -> void:
	SuiteUiForge._test_v57_gun_limits(self)

func _test_v57_ai_balance_and_warehouse(path: String) -> void:
	SuiteUiForge._test_v57_ai_balance_and_warehouse(self, path)

func _test_v57_shop_only_forge(a: Node2D) -> void:
	SuiteUiForge._test_v57_shop_only_forge(self, a)

func _test_v57_tier_waves_and_gold_odds(a: Node2D) -> void:
	SuiteUiForge._test_v57_tier_waves_and_gold_odds(self, a)

func _test_v57_skill_energy_rework(a: Node2D) -> void:
	SuiteUiForge._test_v57_skill_energy_rework(self, a)

func _test_v57_tutorial_forge_step(a: Node2D) -> void:
	SuiteUiForge._test_v57_tutorial_forge_step(self, a)

# 通过真实 CanvasItem 重绘验证各场景走同一绘制路径，同时保留原绘制逻辑。
class V58DrawProbe extends "res://scripts/arena.gd":
	var rendered: Dictionary = {}
	func _draw_player_shots(bounds_rect: Rect2, allow_lod: bool) -> void:
		rendered[phase] = bounds_rect
		super._draw_player_shots(bounds_rect, allow_lod)

	func _draw_pylon_beams() -> void:
		rendered[phase + "_beams"] = true
		super._draw_pylon_beams()

	func _draw_sparks() -> void:
		rendered[phase + "_sparks"] = true
		super._draw_sparks()

func test_v58() -> void:
	await SuiteUiForge.test_v58(self)

func _test_v58_forge_tab_order_and_default(a: Node2D, training: Node2D) -> void:
	SuiteUiForge._test_v58_forge_tab_order_and_default(self, a, training)

func _test_v58_star_pierce_and_visual_sync(a: Node2D, training: Node2D) -> void:
	await SuiteUiForge._test_v58_star_pierce_and_visual_sync(self, a, training)

func _v58_claim(a: Node2D, card: Dictionary) -> void:
	SuiteUiForge._v58_claim(self, a, card)

func _test_v61_dual_hp_armor() -> void:
	await SuiteCombat._test_v61_dual_hp_armor(self)

func _test_v61_hp_economy_and_mechanics(a: Node2D) -> Dictionary:
	return SuiteCombat._test_v61_hp_economy_and_mechanics(self, a)

func _test_v58_stats_buff_ledger_and_buttons(a: Node2D, cards: Dictionary) -> void:
	await SuiteUiForge._test_v58_stats_buff_ledger_and_buttons(self, a, cards)

func _test_v58_inspect_card(a: Node2D, training: Node2D) -> void:
	await SuiteUiForge._test_v58_inspect_card(self, a, training)

func _test_v62_wave3() -> void:
	await SuiteCombat._test_v62_wave3(self)

func _test_v63_polish() -> void:
	await SuiteCombat._test_v63_polish(self)

func _test_v70_polish_and_economy() -> void:
	await SuiteCombat._test_v70_polish_and_economy(self)

func _v81_board(parts: Array, laser := false) -> Circuit:
	return SuiteCombat._v81_board(self, parts, laser)

func _v81_dual_beams() -> void:
	SuiteCombat._v81_dual_beams(self)

func _v81_resonances(a: Node2D, t: Node2D) -> void:
	SuiteCombat._v81_resonances(self, a, t)

func _v81_dummy_and_mirror(a: Node2D) -> void:
	SuiteCombat._v81_dummy_and_mirror(self, a)

func _v81_warehouses(a: Node2D, t: Node2D) -> void:
	SuiteCombat._v81_warehouses(self, a, t)

func _v81_lab(t: Node2D) -> void:
	SuiteCombat._v81_lab(self, t)

func _test_v83_balance_dot_terrains() -> void:
	SuiteCombat._test_v83_balance_dot_terrains(self)

func _v83_dot(a: Node2D) -> void:
	SuiteCombat._v83_dot(self, a)

func _v83_terrains(a: Node2D) -> void:
	SuiteCombat._v83_terrains(self, a)

func _v83_pity(a: Node2D) -> void:
	SuiteCombat._v83_pity(self, a)

func _test_v81_milestone() -> void:
	await SuiteCombat._test_v81_milestone(self)

func _test_v80_milestone() -> void:
	await SuiteCombat._test_v80_milestone(self)

# v0.90 战区、地形与掩体反馈。通过真实重绘验证各主题与地形可组合，且不改变碰撞矩形。
func _test_v090_maps() -> void:
	await SuiteModern._test_v090_maps(self)

func _v090_cover_hits(a: Node2D) -> void:
	await SuiteModern._v090_cover_hits(self, a)

func _test_v091() -> void:
	SuiteModern._test_v091(self)

func _test_v092() -> void:
	await SuiteModern._test_v092(self)

func _test_v093() -> void:
	SuiteModern._test_v093(self)

func _test_v094_cap_fire_and_validation() -> void:
	SuiteModern._test_v094_cap_fire_and_validation(self)

func _test_v095_perf_and_modularization() -> void:
	await SuiteModern._test_v095_perf_and_modularization(self)
