extends SceneTree

var failed := 0
var total := 0
var lab
const Circuit = preload("res://scripts/circuit.gd")

func check(condition: bool, message: String) -> void:
	total += 1
	if not condition:
		failed += 1
		printerr("FAIL ",message)

func _initialize() -> void:
	if "--v510-window" in OS.get_cmdline_user_args():
		call_deferred("_v510_window")
		return
	if "--v54-bench" in OS.get_cmdline_user_args():
		test_v54_laser()
		quit(1 if failed else 0)
		return
	call_deferred("test_v53_strict_tutorial_lock")
	call_deferred("test_v52_four_segment_skill")
	call_deferred("run")

func run() -> void:
	lab = load("res://scenes/lab.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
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
	test_v51_ux_and_balance()
	test_v54_feedback()
	test_v54_optics()
	test_v54_laser()
	test_v54_burn()
	test_v55()
	test_v56()
	test_v57()
	await test_v58()
	await _test_v61_dual_hp_armor()
	await test_v59()
	_test_v60_wave1()
	await _test_v62_wave3()
	await _test_v63_polish()
	await _test_v70_polish_and_economy()
	await _test_v80_milestone()
	await _test_v81_milestone()
	_test_v83_balance_dot_terrains()
	await _test_v090_maps()
	await _test_v091()
	await _test_v092()
	await _test_v093()
	_test_v094_cap_fire_and_validation()
	await _test_v095_perf_and_modularization()
	# 给混音线程留出回收已停止的临时音流的时间。
	await _test_v510_title_settings_and_persistence()
	print("Checks: ",total,"   Failures: ",failed)
	quit(1 if failed else 0)

const V510Profile = preload("res://scripts/profile.gd")
const V510Audio = preload("res://scripts/sfx.gd")
const V510Prefs := {
	"fullscreen": true, "perf_tier": 0, "show_telemetry": true,
	"bgm_track": "main_2", "bgm_title_mode": "loop", "bgm_muted": true, "bgm_volume": 0.4,
	"sfx_muted": true, "sfx_volume": 1.0, "show_aim_guide": false,
	"shake_enabled": false, "blast_shake_enabled": false, "guide_enabled": true
}

func _v510_check_settings(actual: Dictionary, expected: Dictionary, stage: String) -> void:
	for key in V510Prefs:
		check(actual.has(key) and actual[key] == expected[key], stage + " · " + key)

func _v510_profile(path: String, backup: String) -> void:
	V510Profile.save_profile({}, path)
	V510Profile.save_settings({"show_telemetry": true}, path)
	check(V510Profile.load_profile(path).show_telemetry, "空 JSON 旧档可保存第一项偏好")
	var old := {
		"runs": 31, "victories": 7, "best_wave": 11, "best_dps": 89.5, "total_kills": 535,
		"best_grade": "S+", "forged_count": 6, "tutorial_done": true, "cheat_unlocked": false,
		"unlocked_modules": Circuit.STARTER_UNLOCKED + ["索敌"], "achievements": ["shop_vip", "first_boss"],
		"future_field": ["保留"]
	}
	var defaults := V510Profile.empty_data()
	check(V510Profile.SETTINGS_KEYS.size() == 13 and V510Prefs.has_all(V510Profile.SETTINGS_KEYS), "设置白名单仅包含指定十三项")
	check(V510Profile.save_profile(old, path), "创建无设置项的旧档")
	_v510_check_settings(V510Profile.load_profile(path), defaults, "旧档回填默认值")
	var patch := V510Prefs.duplicate()
	patch.merge({"runs": 0, "tutorial_done": false, "achievements": [], "cheat_unlocked": true, "unlocked_modules": [], "other": 42})
	var saved := V510Profile.save_settings(patch, path)
	check(saved.runs == 31 and not saved.cheat_unlocked and saved.tutorial_done and saved.achievements == old.achievements, "拒绝夹带进度和口令修改")
	_v510_check_settings(saved, V510Prefs, "保存返回值")
	_v510_check_settings(V510Profile.load_profile(path), V510Prefs, "十二项重新读盘")
	var reset := V510Profile.reset_settings_to_default(path)
	_v510_check_settings(reset, defaults, "默认设置返回值")
	_v510_check_settings(V510Profile.load_profile(path), defaults, "重置后读盘")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for key in old:
		check(raw.get(key) == old[key], "重置原样保留存盘字段 " + key)
	check(not raw.has("other"), "设置补丁拒绝非白名单字段")
	saved = V510Profile.save_settings({"perf_tier": 7, "bgm_volume": 99.0, "sfx_volume": -1.0}, path)
	check(saved.perf_tier == 2 and saved.bgm_volume == 1.0 and saved.sfx_volume == 0.2, "档位上限、音乐上限与音效下限")
	saved = V510Profile.save_settings({"perf_tier": -2, "bgm_volume": 0.0, "sfx_volume": 2.0}, path)
	check(saved.perf_tier == 0 and saved.bgm_volume == 0.2 and saved.sfx_volume == 1.0, "档位下限、音乐下限与音效上限")
	saved = V510Profile.save_settings({"bgm_volume": 0.38, "sfx_volume": 0.71, "perf_tier": null}, path)
	check(saved.bgm_volume == 0.4 and saved.sfx_volume == 0.8 and saved.perf_tier == 0, "非整档音量就近取档，非法类型不覆盖有效值")
	V510Profile.save_settings(V510Prefs, path)
	var fresh := V510Profile.switch_to_newcomer(path, backup)
	check(V510Profile.is_newcomer_state(fresh) and FileAccess.file_exists(backup), "新人体验档和原档备份独立")
	_v510_check_settings(fresh, V510Prefs, "切到新人")
	# 在新人档改动每一个偏好，确保恢复时不会从旧备份反向覆盖。
	var changed := V510Profile.reset_settings_to_default(path)
	var restored := V510Profile.restore_veteran_backup(path, backup)
	check(restored.restored and not FileAccess.file_exists(backup) and restored.profile.runs == 31 and restored.profile.unlocked_modules == old.unlocked_modules, "原档进度恢复")
	_v510_check_settings(V510Profile.load_profile(path), changed, "保留新人档最新设置")

func _v510_audio() -> void:
	var audio := V510Audio.new()
	root.add_child(audio)
	# 无头音频池默认为空，补两个测试播放器以验证现有实例也收到音量更新。
	for i in 2:
		var player := AudioStreamPlayer.new()
		audio.add_child(player)
		audio.players.append(player)
	audio.bgm_player = AudioStreamPlayer.new()
	audio.add_child(audio.bgm_player)
	audio.set_bgm("title")
	for i in 5:
		var level := (i + 1) / 5.0
		var db := -20.0 + i * 4.5
		var music_db := -28.0 + i * 4.5
		V510Audio.apply_audio_prefs({"sfx_volume": level, "bgm_volume": level, "bgm_track": "main_3", "bgm_title_mode": "loop" if i % 2 == 0 else "sequence",
			"sfx_muted": i % 2 == 0, "bgm_muted": i % 2 == 1}, audio)
		check(V510Audio.muted == (i % 2 == 0) and V510Audio.bgm_muted == (i % 2 == 1) and V510Audio.selected_bgm == "main_3", "音效与音乐独立静音 %d" % i)
		check(V510Audio.sfx_level == level and is_equal_approx(V510Audio.volume_db, db) and is_equal_approx(audio.players[0].volume_db, db) and is_equal_approx(audio.players[1].volume_db, db), "音效池即时更新 %d" % i)
		check(V510Audio.bgm_level == level and is_equal_approx(V510Audio.bgm_volume_db, music_db) and is_equal_approx(audio.bgm_player.volume_db, music_db), "配乐播放器即时更新 %d" % i)
	# v0.94 专项校验：9 首情境 OGG + 3 角色技能 OGG + 分阶段切歌 + 主页轮播/单曲 + 暂停压低
	V510Audio.ensure_samples()
	V510Audio.ensure_bgm()
	for tid in ["main_1", "main_2", "main_3", "fight_1", "fight_2", "fight_3", "boss_1", "boss_2", "saferoom"]:
		var bi: Dictionary = V510Audio.bgm_info(tid)
		check(String(bi.get("source", "")) == "custom" and float(bi.get("duration_sec", 0.0)) > 120.0, "v0.94 外部配乐就绪 " + tid)
	for sid in ["skill_vanguard", "skill_prism", "skill_striker"]:
		var si: Dictionary = V510Audio.sample_info(sid)
		check(String(si.get("source", "")) == "custom" and float(si.get("duration_sec", 0.0)) > 0.5, "v0.94 角色专属技能音效就绪 " + sid)
	check(float(V510Audio.sample_info("skill_striker").get("duration_sec", 0.0)) <= 0.85, "v0.94 绯刃技能音效精准截取前半段（≤0.85s）")
	check(V510Audio.combat_track_for_wave(1, 8, false) == "fight_1" and V510Audio.combat_track_for_wave(2, 8, false) == "fight_1", "v0.94 前段战区不每回合切歌")
	check(V510Audio.combat_track_for_wave(3, 8, false) == "fight_2" and V510Audio.combat_track_for_wave(5, 8, false) == "fight_2", "v0.94 中段战区稳定保持 fight_2")
	check(V510Audio.combat_track_for_wave(6, 8, false) == "fight_3" and V510Audio.combat_track_for_wave(7, 8, false) == "fight_3", "v0.94 终段战区稳定保持 fight_3")
	check(V510Audio.combat_track_for_wave(1, 8, true) == "fight_1" and V510Audio.combat_track_for_wave(3, 8, true) == "fight_1" and V510Audio.combat_track_for_wave(4, 8, true) == "fight_2" and V510Audio.combat_track_for_wave(7, 8, true) == "fight_3", "v0.94 无尽模式每 3 波切换阶段曲")
	check(V510Audio.boss_track_for("hive_sovereign", 8, false) == "boss_1" and V510Audio.boss_track_for("starfall_seraph", 8, false) == "boss_2" and V510Audio.boss_track_for("commander", 4, true) == "boss_2", "v0.94 首领双曲按首领类型与中首领分流")
	audio.set_bgm_duck(true)
	check(is_equal_approx(audio._duck_target, -6.5), "v0.94 暂停与界面自动轻降背景音乐 -6.5dB")
	audio.set_bgm_duck(false)
	check(is_equal_approx(audio._duck_target, 0.0), "v0.94 关闭菜单恢复配乐音量")
	audio.free()

func _v510_item(game: Node2D, id: String) -> void:
	var tab: int = game.settings_tab_for_item(id)
	if tab >= 0 and game.settings_tab != tab:
		_v53_click(game, game.settings_tab_rect(tab).get_center())
	_v53_click(game, game.settings_item_rect(id).get_center())

func _v510_layout(game: Node2D) -> void:
	check(game.SETTINGS_CARD == Rect2(128, 56, 1024, 608) and Rect2(0, 0, 1280, 720).encloses(game.SETTINGS_CARD), "设置外框单屏可见")
	var title_rects := [
		game.title_btn(0), game.title_btn(1), game.title_btn(2), game.title_btn(3),
		game.audio_studio_btn(), game.tech_tree_btn(), game.handbook_btn(), game.tutorial_badge_btn(), game.newcomer_badge_btn(),
		game.bgm_badge_btn(), game.bgm_mode_btn(), game.library_button(), game.profile_badge_btn()
	]
	for ti in title_rects.size():
		check(Rect2(0, 0, 1280, 720).encloses(title_rects[ti]), "标题控件在屏内 %d" % ti)
		for tj in range(ti + 1, title_rects.size()):
			check(not title_rects[ti].intersects(title_rects[tj]), "标题控件无重叠 %d 与 %d" % [ti, tj])
	check(game.SETTINGS_ITEMS.size() == 23, "左导航设置页全部交互区域可定位")
	for ti in game.SETTINGS_TABS.size():
		var tr: Rect2 = game.settings_tab_rect(ti)
		check(game.SETTINGS_NAV_RECT.encloses(tr), "左导航标签在导航栏内 %d" % ti)
		var tab_rects: Array[Rect2] = []
		for id in game.SETTINGS_ITEMS:
			if game.settings_tab_for_item(id) not in [-1, ti]:
				continue
			var r: Rect2 = game.settings_item_rect(id)
			check(r.has_area() and game.SETTINGS_CARD.encloses(r), "设置按钮在外框内 " + id)
			for prev in tab_rects:
				check(not prev.intersects(r), "分页 %d 设置按钮无重叠 %s 与 %s" % [ti, id, prev])
			tab_rects.append(r)
	for track in V510Audio.BGM_TRACKS:
		check(game.font.get_string_size(track.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= 262, "曲目副标不遮挡箭头 " + track.name)

func _v510_dialogs(game: Node2D, api: String) -> void:
	var modal: CanvasLayer = game.nl_modal
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	check("未配置" in modal.api_status.text, "独立的 API 配置初始为空")
	_v510_item(game, "api")
	check(modal.is_open and modal.api_only and modal.subdialog.is_visible_in_tree() and not modal.card.is_visible_in_tree() and not modal.save_current_to_library(), "只开放配置，不暴露或允许打造")
	modal.url_input.grab_focus()
	root.push_input(esc, true)
	check(not modal.is_open and not modal.api_only and not modal.visible and game.settings_open and not game.quit_prompt, "第一次 Esc 只关闭 API 子窗")
	root.push_input(esc, true)
	check(not game.settings_open and not game.quit_prompt, "第二次 Esc 关闭设置，未弹出退出确认")
	_v53_click(game, game.title_btn(2).get_center())
	_v510_item(game, "api")
	modal._preset(4)
	_v59_buttons(modal.subdialog)["取消   Esc"].pressed.emit()
	check(not modal.is_open and not modal.api_only and game.settings_open and not FileAccess.file_exists(api), "取消独立配置不落盘")
	for state in ["error", "connected"]:
		_v510_item(game, "api")
		modal._preset(4)
		# 仅模拟连接结果，不发 HTTP 请求，不使用任何真实密钥。
		modal.test_state = state
		_v59_buttons(modal.subdialog)["保存并关闭"].pressed.emit()
		check(not modal.is_open and not modal.api_only and game.settings_open and V59Api.load_config(api).status == state, "保存独立配置并回到设置 " + state)
		check(("已连接" if state == "connected" else "异常") in modal.api_status.text, "API 状态即时刷新 " + state)
	_v510_item(game, "cheat")
	check(game.cheat_open and not game.settings_open and not game.quit_prompt, "从设置进入作弊码窗")
	_v53_key(game, KEY_ESCAPE)
	_v53_click(game, game.library_button().get_center())
	check(modal.is_open and modal.mode == "library" and modal.lib_row.is_visible_in_tree() and not modal.forge_page.visible, "独立配置关闭后正常打开只读仓库")
	modal.close_modal()
	_v53_click(game, game.title_btn(2).get_center())
	_v510_item(game, "done")
	check(not game.settings_open and not game.quit_prompt, "完成返回标题")

func _v510_modes(game: Node2D, path: String) -> void:
	V510Audio.apply_audio_prefs({})
	game.launch_campaign()
	var arena: Node2D = game.active_mode
	arena.set_physics_process(false)
	check(arena.profile_path == path and arena.fullscreen and not arena.show_aim_guide and arena.show_telemetry and arena.guide_enabled, "战役继承显示及操作偏好")
	check(arena.budget.tier_index == 0 and arena.beam.max_paths == 14 and not arena.high_fx, "战役启动即应用节能档与光路上限")
	check(not arena.shake_enabled and not arena.blast_shake_enabled, "战役继承两个抖动开关")
	arena.hurt_player(1.0)
	check(arena.shake_trauma == 0.0 and arena.hitstop_t == 0.0, "总震屏关闭时受击没有震屏和顿帧")
	check(V510Audio.muted and V510Audio.bgm_muted and V510Audio.selected_bgm == "main_2" and V510Audio.bgm_level == 0.4 and V510Audio.sfx_level == 1.0, "战役独立恢复音乐与音效")
	_v53_key(arena, KEY_ESCAPE)
	_v53_click(arena, arena.settings_menu_btn(1).get_center())
	for i in [1, 2, 3, 4, 5, 6, 7]:
		_v53_click(arena, arena.settings_btn(i).get_center())
	_v53_click(arena, arena.settings_blast_shake_btn().get_center())
	_v53_click(arena, arena.settings_bgm_btn().get_center())
	check(not arena.fullscreen and arena.show_aim_guide and not arena.show_telemetry and not arena.guide_enabled, "暂停设置即时更新显示与辅助")
	check(arena.shake_enabled and arena.blast_shake_enabled and arena.high_fx and arena.beam.max_paths == 24, "暂停设置即时更新手感与预算")
	check(not V510Audio.muted and not V510Audio.bgm_muted and V510Audio.selected_bgm == "main_1", "暂停设置恢复音乐与音效")
	_v510_check_settings(V510Profile.load_profile(path), V510Prefs, "无头战役禁止回写")
	arena.setup_tutorial()
	check(not arena.guide_enabled and not arena.show_aim_guide and arena.show_telemetry and arena.beam.max_paths == 14 and V510Audio.muted, "新手关继承偏好并屏蔽重复提示")
	arena.setup_run(1, 2, 510)
	check(arena.guide_enabled and not arena.tutorial_mode, "教程后重开战役恢复可选提示")
	game.show_title()
	V510Audio.apply_audio_prefs({})
	_v53_click(game, game.title_btn(1).get_center())
	var training: Node2D = game.active_mode
	check(training.profile_path == path and training.budget.tier_index == 0 and training.beam.max_paths == 14, "靶场启动应用性能预算")
	check(not training.show_aim_guide and training.show_telemetry, "靶场继承瞄准线与遥测")
	check(V510Audio.muted and V510Audio.bgm_muted and V510Audio.selected_bgm == "main_2" and V510Audio.bgm_level == 0.4 and V510Audio.sfx_level == 1.0, "靶场独立恢复音乐与音效")
	_v510_check_settings(training.profile_data, V510Prefs, "靶场读取完整档案")
	_v53_key(training, KEY_F3)
	check(not training.show_telemetry and not V510Profile.load_profile(path).show_telemetry, "靶场 F3 回写临时档案")
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	game._input(esc)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = game.lab_menu_btn(1).get_center()
	game._input(click)
	check(game.lab_menu and not game.profile_data.fullscreen and not V510Profile.load_profile(path).fullscreen, "靶场暂停菜单切换全屏并回写")
	click.position = game.lab_menu_btn(2).get_center()
	game._input(click)
	check(game.mode_name == "title" and not game.profile_data.show_telemetry and not game.profile_data.fullscreen, "返回主页同步靶场改动")

# 独立窗口回归覆盖无头模式明确跳过的战役写盘分支。
func _v510_window() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	root.gui_disable_input = true
	var prefix := "user://smoke_v510_window_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path := prefix + ".json"
	var game: Node2D = preload("res://scenes/main.tscn").instantiate()
	game.profile_path = path
	root.add_child(game)
	game.nl_modal.api_path = prefix + "_api.json"
	game.nl_modal.library_path = prefix + "_library.json"
	_v510_layout(game)
	await _v510_frame()
	_v53_click(game, game.title_btn(2).get_center())
	_v510_item(game, "shake_enabled")
	await _v510_frame()
	_v510_item(game, "api")
	await _v510_frame()
	game.nl_modal.close_modal()
	var title_audio: Node = game.title_sfx
	var old_stream: AudioStream = title_audio.bgm_player.stream
	_v510_item(game, "track_next")
	_v510_item(game, "sfx_plus")
	_v510_item(game, "bgm_minus")
	check(title_audio.bgm_player.playing and title_audio.bgm_player.stream != old_stream, "实机换曲即时播放")
	check(is_equal_approx(title_audio.bgm_player.volume_db, -23.5) and is_equal_approx(title_audio.players[-1].volume_db, -2.0), "实机播放器音量即时同步")
	_v510_item(game, "fullscreen")
	await _v510_frame()
	check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN and V510Profile.load_profile(path).fullscreen, "主页切全屏与持久化")
	_v510_item(game, "reset")
	await _v510_frame()
	check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and not V510Profile.load_profile(path).fullscreen, "重置同步还原窗口模式")
	_v510_item(game, "done")
	game.launch_campaign()
	var arena: Node2D = game.active_mode
	arena.set_physics_process(false)
	_v53_key(arena, KEY_ESCAPE)
	_v53_click(arena, arena.settings_menu_btn(1).get_center())
	arena.skip_profile_save = true
	_v53_click(arena, arena.settings_btn(4).get_center())
	check(arena.show_telemetry and not V510Profile.load_profile(path).show_telemetry, "禁写时仅改变战役运行状态")
	_v53_click(arena, arena.settings_btn(4).get_center())
	arena.skip_profile_save = false
	for fullscreen in [true, false]:
		_v53_click(arena, arena.settings_btn(1).get_center())
		await _v510_frame()
		check(arena.fullscreen == fullscreen and V510Profile.load_profile(path).fullscreen == fullscreen, "战役显示模式同步回写")
	for i in [2, 3, 4, 5, 6, 7]:
		_v53_click(arena, arena.settings_btn(i).get_center())
	_v53_click(arena, arena.settings_blast_shake_btn().get_center())
	_v53_click(arena, arena.settings_bgm_btn().get_center())
	var saved := V510Profile.load_profile(path)
	check(saved.perf_tier == 2 and saved.show_telemetry and not saved.show_aim_guide, "实机战役保存画面与性能")
	check(saved.sfx_muted and saved.bgm_track == "main_2" and not saved.bgm_muted, "实机战役保存曲目和音效")
	check(not saved.shake_enabled and not saved.blast_shake_enabled and saved.guide_enabled, "实机战役保存震屏与辅助")
	for i in 2:
		_v53_click(arena, arena.settings_bgm_btn().get_center())
	check(V510Profile.load_profile(path).bgm_muted and not arena.sfx.bgm_player.playing, "实机静音立即停止配乐")
	_v53_key(arena, KEY_ESCAPE)
	_v53_key(arena, KEY_ESCAPE)
	_v53_key(arena, KEY_F3)
	game.show_title()
	check(not game.profile_data.show_telemetry and game.profile_data.bgm_muted and not game.title_sfx.bgm_player.playing, "返回标题读取战役最新音乐和 F3 设置")
	game.free()
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "清理窗口测试档案")
	# 节点释放后留出混音周期，等待音频线程回收切曲时已停止的播放实例。
	await create_timer(0.3).timeout
	print("Window checks: ",total,"   Failures: ",failed)
	quit(1 if failed else 0)

func _v510_frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw

func _test_v510_title_settings_and_persistence() -> void:
	var prefix := "user://smoke_v510_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path := prefix + ".json"
	var backup := V510Profile.backup_for(path)
	var api := prefix + "_api.json"
	var library := prefix + "_store.json"
	_v510_profile(path, backup)
	_v510_audio()
	var game: Node2D = preload("res://scenes/main.tscn").instantiate()
	game.profile_path = path
	root.add_child(game)
	game.nl_modal.api_path = api
	game.nl_modal.library_path = library
	_v510_layout(game)
	_v53_click(game, game.title_btn(2).get_center())
	check(game.settings_open and not game.quit_prompt and game.mode_name == "title", "第三个主按钮进入设置中心")
	await process_frame
	await process_frame
	_v53_click(game, game.library_button().get_center())
	check(game.settings_open and not game.nl_modal.is_open, "设置遮罩阻止点击穿透到顶部仓库")
	for id in ["fullscreen", "show_telemetry", "show_aim_guide", "shake_enabled", "blast_shake_enabled", "guide_enabled"]:
		_v510_item(game, id)
		check(game.profile_data[id] == V510Prefs[id] and V510Profile.load_profile(path)[id] == V510Prefs[id], "主页点击并立即写入 " + id)
	for tier in [2, 0, 1, 2, 0]:
		_v510_item(game, "perf_tier")
		check(V510Profile.load_profile(path).perf_tier == tier, "性能档位循环到 %d" % tier)
	_v510_item(game, "track_prev")
	check(V510Audio.selected_bgm == "main_3", "首曲向左循环到末曲")
	_v510_item(game, "bgm_muted")
	check(V510Audio.bgm_muted, "配乐静音")
	_v510_item(game, "track_next")
	check(not V510Audio.bgm_muted and V510Audio.selected_bgm == "main_1", "静音时向右选曲恢复试听")
	_v510_item(game, "track_next")
	_v510_item(game, "bgm_title_mode")
	check(V510Audio.bgm_title_mode == "loop", "主页配乐播完模式切换为单曲循环")
	_v510_item(game, "bgm_muted")
	for id in ["bgm_plus", "bgm_minus", "bgm_minus"]:
		_v510_item(game, id)
	var before: int = game.title_sfx.play_count
	for id in ["sfx_minus", "sfx_plus", "sfx_plus"]:
		_v510_item(game, id)
	check(game.title_sfx.play_count == before + 3 and game.title_sfx.last_played.has("ui"), "快速调节音效每档即时试听")
	_v510_item(game, "sfx_muted")
	_v510_check_settings(V510Profile.load_profile(path), V510Prefs, "主页全部十三项落盘")
	_v510_item(game, "newcomer")
	check(V510Profile.is_newcomer_state(game.profile_data) and FileAccess.file_exists(backup), "设置页切换新人")
	_v510_check_settings(game.profile_data, V510Prefs, "设置页切档")
	_v510_item(game, "newcomer")
	check(game.profile_data.runs == 31 and not FileAccess.file_exists(backup), "设置页恢复原档")
	await process_frame
	_v510_dialogs(game, api)
	_v510_modes(game, path)
	_v53_click(game, game.title_btn(2).get_center())
	_v510_item(game, "reset")
	_v510_check_settings(V510Profile.load_profile(path), V510Profile.empty_data(), "主页一键重置")
	check(game.profile_data.runs == 31 and game.profile_data.tutorial_done and game.profile_data.achievements.size() == 2 and "索敌" in game.profile_data.unlocked_modules, "主页恢复默认保留战绩和解锁进度")
	check(not V510Audio.muted and not V510Audio.bgm_muted and V510Audio.selected_bgm == "main_1" and V510Audio.bgm_title_mode == "sequence" and game.toast_timer > 0.0, "恢复默认即时生效并显示提示")
	_v510_item(game, "close")
	check(not game.settings_open, "右上角关闭设置")
	_v53_click(game, game.bgm_mode_btn().get_center())
	check(V510Profile.load_profile(path).bgm_title_mode == "loop", "标题播完方式快捷按钮切换并落盘")
	_v53_click(game, game.bgm_mode_btn().get_center())
	check(V510Profile.load_profile(path).bgm_title_mode == "sequence", "标题播完方式快捷按钮切回轮播")
	for i in 3:
		_v53_click(game, game.bgm_badge_btn().get_center())
	check(V510Profile.load_profile(path).bgm_muted and V510Profile.load_profile(path).bgm_track == "main_3", "标题配乐快捷按钮保存静音与曲目")
	_v53_click(game, game.title_btn(3).get_center())
	check(game.quit_prompt and not game.settings_open, "第四个主按钮打开退出确认")
	game.free()
	V510Audio.apply_audio_prefs(V510Profile.empty_data())
	for file in [path, backup, api, library]:
		if FileAccess.file_exists(file):
			check(DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) == OK, "清理 v5.10 独立测试文件")

const V59Api = preload("res://scripts/api_auditor.gd")
const V59Pattern = preload("res://scripts/pattern.gd")
const V59Nova := {"op":"nova", "count":5, "ratio":0.36}
const V59High := {"name":"满幅", "watts":6, "steps":[{"op":"split", "count":9, "angle":2, "ratio":1.0}]}

func test_v59() -> void:
	var a: Node2D = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	root.add_child(a)
	a.set_physics_process(false)
	var training: Node2D = preload("res://scenes/lab.tscn").instantiate()
	root.add_child(training)
	training.set_physics_process(false)
	var path := "user://smoke_v59_store_%d.json" % OS.get_process_id()
	var api := "user://smoke_v59_api_%d.json" % OS.get_process_id()
	for modal in [a.nl_modal, training.nl_modal]:
		modal.library_path = path
		modal.api_path = api
	_test_v59_new_dsl_ops_and_physics(a, training)
	_test_v59_colloquial_and_unknown_terms()
	_test_v59_sandbox_audit_pricing_and_autobalance()
	_test_v59_warehouse_permissions_and_drafts(a, training, path)
	_test_v59_api_auditor_protocol_and_double_lock(api)
	_test_v59_glossary_and_modal_subdialogs(training)
	await _v59_local_http(training)
	a.free()
	training.free()
	for file in [path, api]:
		if FileAccess.file_exists(file):
			check(DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) == OK, "清理临时仓库与配置")

func _test_v59_new_dsl_ops_and_physics(a: Node2D, training: Node2D) -> void:
	var spec := {"name":"脉冲", "watts":6, "steps":[V59Nova, {"op":"bounce","count":1}, {"op":"pierce","count":1}]}
	check(V59Pattern.validate(spec) == "", "三原语可共同编译")
	for step in spec.steps:
		for count in [0, 1.5, 10 if step.op == "nova" else 5]:
			var invalid := spec.duplicate(true)
			invalid.steps = [step.duplicate()]
			invalid.steps[0].count = count
			check(V59Pattern.validate(invalid) != "", "新原语整数边界 " + step.op)
		var repeated := spec.duplicate(true)
		repeated.steps = [step.duplicate(),step.duplicate()]
		repeated.steps[0].count = 2
		repeated.steps[1].count = 2
		check("一次" in V59Pattern.validate(repeated), "单模块唯一 " + step.op)
	var wide := spec.duplicate(true)
	wide.steps.append({"op":"split","count":3,"angle":20,"ratio":0.1})
	check("12" in V59Pattern.validate(wide), "环爆参与分支乘积")
	wide.steps = [{"op":"nova","count":6,"ratio":0.2}]
	check(not V57Roster.is_single_use_blueprint(wide), "v7.0 取消单次限制：六向环爆为永久常驻")
	# 独立导出的游戏无需工作台；源码树中若有 Python 预检器则比对白名单。
	var workbench := OS.get_environment("FORGE_DIR")
	var sandbox_path := workbench.path_join("sandbox.py")
	if not workbench.is_empty() and FileAccess.file_exists(sandbox_path):
		var allowed := FileAccess.get_file_as_string(sandbox_path).get_slice("ALLOWED_OPS =", 1).get_slice(")", 0)
		for op in V59Pattern.RULES:
			check(("\"" + op + "\"") in allowed, "工作台同步动作 " + op)
	a.setup_run(0, 1, 5901)
	a.props.clear()
	a.obstacles.clear()
	a.mirrors.clear()
	var start := Vector2(240, 360)
	a.enemies = [a.make_enemy("warden", start), a.make_enemy("warden", start+Vector2(100,0))]
	training.reset_lab()
	training.targets = [start, start+Vector2(100,0), Vector2(560,520)]
	for world in [training,a]:
		world.board = Circuit.new()
		world.board.clear_layer(false)
		check(world.board.install(1, spec) == "", "组合试装")
		world.plan = world.board.compile_plan()
		check(world.plan.ricochet == 1 and world.plan.pierce == 1 and world.plan.nova == V59Nova, "弹射与穿透计数编译")
		world.launch(start, Vector2.RIGHT * 200, world.plan, 10.0)
		world.advance_shots(0.01)
		check(world.shots.size() == 1 and world.shots[0].pierce == 0, "穿透中途维持母弹")
		world.advance_shots(0.5)
		check(world.shots.size() == 5, "末次命中五向环爆")
		for i in world.shots.size():
			var child: Dictionary = world.shots[i]
			check(child.nova_child and child.nova.is_empty() and is_equal_approx(child.damage, 3.6) and child.ricochet == 1, "子弹继承属性并切断递归")
			check(is_equal_approx(Vector2(child.v).angle_to(world.shots[(i+1)%5].v), TAU/5.0), "360° 等角分布")
		for _remaining in world.shots.size():
			world.end_shot(0)
		check(world.shots.is_empty(), "子弹终结无二次环爆")
		world.launch(Vector2(world.FIELD.end.x-1,360),Vector2.RIGHT*200,world.plan)
		world.advance_shots(0.01)
		check(world.shots[0].v.x < 0 and world.shots[0].ricochet == 0, "墙面耗尽弹射计数")
		world.shots[0].life = 0.001
		world.advance_shots(0.01)
		check(world.shots.size() == 5, "到期环爆")
		world.shots.clear()
		world.board = Circuit.new(1)
		world.board.clear_layer(false)
		check(world.board.install(1,spec) == "", "激光试装")
		world.plan = world.board.compile_plan()
		world.pilot = Vector2(100, 360)
		world.aim = Vector2.RIGHT
		world.ammo = world.plan.capacity
		world.beam_time = 3.0
		world.sustain_beam(0.01)
		check(world.beam.contacts.size() == 2 and world.shots.size() == 5 and world.shots[0].shard and world.shots[0].v.length() > Circuit.SPEED, "穿透激光末端五向高速光碎针")
		world.sustain_beam(0.01)
		check(world.shots.size() == 5 and world.beam_nova_wait > 0, "激光终点冷却")
		world.shots.clear()
		world.stop_beam()
		world.pilot = Vector2(world.FIELD.end.x-50, 480)
		world.beam_time = 3.0
		world.sustain_beam(0.01)
		check(not world.beam.reflections.is_empty(), "自制弹射作用于激光")
		world.stop_beam()
	a.obstacles = [Rect2(268,360,20,40)]
	a.launch(Vector2(266,370), Vector2.RIGHT*200, a.plan)
	a.advance_shots(0.02)
	check(a.shots.size() == 1 and a.shots[0].v.x < 0, "实弹掩体折返")
	a.shots.clear()
	a.obstacles.clear()
	a.props.append({"id":-12,"p":start,"hp":100.0,"radius":10.0})
	a.launch(start, Vector2.RIGHT*200, {"nova":V59Nova,"star":true,"chain_lightning":1,"armor_pierce":1,"blast":1})
	a.advance_shots(0.01)
	check(a.shots.size() == 5 and a.props[0].hp < 100 and a.shots[0].star and a.shots[0].blast == 1 and a.shots[0].armor_pierce == 1 and a.shots[0].chain_lightning == 1, "道具命中环爆继承星形、爆炸、穿甲和链雷")
	a.props.clear()
	a.shots.clear()
	a.phase = "shop"
	a.launch(V57Shop.DUMMY_POS, Vector2.RIGHT*200, {"nova":V59Nova})
	a.advance_shots(0.01)
	check(a.shots.size() == 5 and a.shots[0].p.distance_to(V57Shop.DUMMY_POS) >= 4.0, "黑市沙袋接触点向外环爆且不立即撞毁")
	a.shots.clear()
	a.launch(Vector2(a.active_field().end.x-1,360), Vector2.RIGHT*200, {"nova":V59Nova})
	a.advance_shots(0.01)
	a.advance_shots(0.02)
	check(a.shots.size() == 5 and a.shots.all(func(s): return a.active_field().has_point(s.p)), "撞墙终结内缩环爆且 5 枚子弹全部存活散射")

func _test_v59_colloquial_and_unknown_terms() -> void:
	var example := "子弹过去后原地变成五颗子弹向外射击"
	var parsed := V57Forge.parse(example, "风铃")
	check(parsed.ok and parsed.audit_status == "approved" and parsed.spec.name == "风铃" and parsed.spec.steps == [{"op":"wait"},V59Nova], "口语原话产生等待与五向环爆")
	check(V57Forge.parse("「黑洞」"+example, "  星\n河试验品六 ").spec.name == "星河试验品", "独立命名优先，剔除控制字符并截断")
	for text in ["飞过去","过去后","飞一段","停顿后","延迟","延时","等待"]:
		check(V57Forge.parse(text).spec.steps[0].op == "wait", "延时同义词 " + text)
	for text in ["原地停住","悬停","慢速"]:
		check(V57Forge.parse(text).spec.steps[0].factor == 0.4, "悬停同义词 " + text)
	for text in ["原地炸出五颗","环爆5颗","向外散射五发","变成五颗子弹向外射击","四面八方5发"]:
		check(V57Forge.parse(text).spec.steps[0] == V59Nova, "环爆同义词 " + text)
	for text in ["穿透三个","穿刺三次","穿透3次","反弹三次","弹射3次"]:
		var op := V57Forge.parse(text)
		check(op.ok and op.spec.steps[0].count == 3 and op.spec.steps[0].op == ("pierce" if text.begins_with("穿") else "bounce"), "同义词 " + text)
	check(V57Forge._normalize_cn_digits("一颗二发两枚三个四次五倍六度") == "1颗2发2枚3个4次5倍6度", "中文数字和单位")
	for term in ["冰冻","吸引","穿墙","附着","冻结","召唤","秒杀","无敌","隐身","传染","分身","时间倒流"]:
		var res := V57Forge.parse("分裂3发并且"+term+"敌人")
		check(not res.ok and res.audit_status == "needs_external" and term in res.error and res.unknown_terms is PackedStringArray, "未知词不能混入本地审核 " + term)
	for term in ["黑洞","回旋","闪电","雷电","毒雾","吸血"]:
		var res := V57Forge.parse("分裂3发并且永久"+term+"敌人")
		check(not res.ok and res.audit_status == "needs_external" and "永久" in res.unknown_terms, "已支持的能力也不允许永久生效 " + term)
	check(not V57Forge.parse("等待等待等待等待等待等待等待").ok, "超过六步不能静默截断")

func _test_v59_sandbox_audit_pricing_and_autobalance() -> void:
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var base := V57Forge.parse("星形")
	var strong := V57Forge.parse("分裂三发，2度，每发95%")
	check(strong.ok and strong.frames == 36 and strong.base_single_dmg == 15 and strong.mod_single_dmg > 40 and strong.peak_shots == 3 and strong.sim_ms > 0, "三靶裸枪与试制实射")
	var sim := 2.0 + clampf((strong.aoe_ratio - 1.0)*3.8 + (strong.single_ratio - 1.0)*1.6,0,12)
	var exp_w := clampi(maxi(int(strong.component_watts), roundi(strong.struct_score*0.4+sim*0.6)), 6, 16)
	check(strong.watts == exp_w and strong.price > base.price and not strong.single_use and not V57Roster.is_single_use_blueprint(strong.spec), "实射与组件定瓦公式（含引用模块功耗）且永久常驻")
	var high := V57Forge.audit_spec(V59High)
	check(is_equal_approx(high.single_ratio,9.0) and V59High.steps[0].count == 9, "高强度样本实测为九倍，原配方不被改写")
	check(not high.ok and high.audit_status == "overpowered" and high.single_ratio > 3.1 and high.tuned_audit.ok, "超限方案给出调平复审")
	var tune := V57Forge.auto_balance_spec(V59High)
	check(tune.ok and tune.audit.grade in ["S","A","B"] and tune.spec.steps[0].count < 9 and tune.spec.steps[0].ratio < 1.0 and tune.changes_text != "", "迭代收敛且不修改原件")
	check(V57Forge.audit_spec({"steps":[]}).audit_status == "rejected", "无效 DSL 不进入实测")
	var cached := V57Forge.audit_spec(strong.spec, 9)
	check(cached.sim_ms == strong.sim_ms and cached.price > strong.price and cached.spec_hash.length() == 64, "实射缓存独立于波次与报价")
	cached.spec.steps[0].count = 2
	check(not V57Forge.is_entry_usable(cached) and V57Forge.audit_spec(strong.spec).spec_hash == strong.spec_hash, "哈希拦截合法范围内的改写，缓存无污染")
	var heavy_cheese := V57Forge.parse("红蓝融合，拖尾交叉，指定弹对，伤害2.8倍，射程4.5倍，爆炸，重弹")
	check(heavy_cheese.ok and heavy_cheese.watts >= 8 and "保底" in heavy_cheese.audit_report.breakdown, "低速未触靶高结构组合触发 85% 结构保底防压价")
	check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == before, "所有临时 Lab 立即释放")

func _v59_buttons(control: Node) -> Dictionary:
	var buttons := {}
	for node in control.find_children("*","Button",true,false):
		buttons[node.text] = node
	return buttons

func _test_v59_warehouse_permissions_and_drafts(a: Node2D, training: Node2D, path: String) -> void:
	var good := V57Forge.parse("「测试」反弹2次")
	check(V57Forge.save_blueprint(good.spec, good.prompt, path, good).ok, "保存审核元数据")
	var unknown := V57Forge.parse("分裂3发并且永久冰冻敌人")
	check(not V57Forge.save_blueprint(good.spec, "永久冰冻", path).ok and not V57Forge.save_blueprint(V59High, "", path).ok, "存储层拒绝本地未知文本与超标件")
	check(V57Forge.save_draft("寒霜","分裂3发并且永久冰冻敌人", unknown.unknown_terms, path).ok, "保存文本草稿")
	var lib := V57Forge.load_library(path)
	check(lib.size() == 2 and lib[0].spec.is_empty() and lib[0].audit_source == "none" and not V57Forge.is_entry_usable(lib[0]) and V57Forge.is_entry_usable(lib[1]), "草稿与成品双态互斥")
	var forged: Dictionary = lib[1].duplicate(true)
	forged.spec.steps[0].count = 4
	var rewritten: Dictionary = lib[1].duplicate(true)
	rewritten.prompt = "任意修改"
	check(not V57Forge.is_entry_usable(rewritten), "原始提示词指纹也参与验证")
	var mixed := lib + [forged, rewritten, {"spec":good.spec, "audit_status":"unaudited"}]
	training.refresh_blueprints(mixed)
	a.refresh_blueprints(mixed)
	check(training.blueprints.size() == V57Roster.starter_blueprints().size()+1 and a.shop_blueprints.size() == training.blueprints.size() and a.blueprints.is_empty(), "过滤草稿与指纹不符者，不能免费入局")
	var modal: CanvasLayer = training.nl_modal
	modal.open_modal("library")
	var buttons := _v59_buttons(modal.lib_row)
	check(not modal.forge_tab.visible and not modal.api_button.visible and "只读仓库" in modal.status_lbl.text and not buttons.has("删除") and not buttons.has("载入编辑") and buttons.has("查看详情"), "局外只读卡片与顶栏")
	modal.show_forge()
	modal._delete_item("测试")
	modal._delete_item("测试")
	check(not modal.save_current_to_library() and modal.lib_row.visible and V57Forge.load_library(path).size() == 2, "隐藏按钮以外仍有权限校验")
	modal.show_details(modal.saved_library[1])
	check(modal.subdialog.find_children("*","LineEdit",true,false).is_empty() and "36 帧" in modal.detail_lbl.text and "反弹2次" in modal.detail_lbl.text and _v59_buttons(modal.subdialog).keys() == ["返回仓库"], "详情只读且含原始描述")
	modal.handle_escape()
	modal.show_details(modal.saved_library[0])
	check("冰冻" in modal.detail_lbl.text and "未审核" in modal.detail_lbl.text, "草稿详情显示未识别词")
	modal.close_modal()
	a.setup_run(0,1,5902)
	a.wave = 3
	a.enter_shop()
	a.credits = 1000
	a.open_shop_forge()
	var shop: CanvasLayer = a.nl_modal
	buttons = _v59_buttons(shop.lib_row)
	check(not buttons.has("载入编辑") and not buttons.has("删除") and buttons.has("查看详情") and buttons["未审核·不可合成"].disabled, "黑市草稿不可合成且无编辑")
	shop._load_item(shop.saved_library[0], true)
	check(a.blueprints.is_empty() and a.credits == 1000 and not a.purchase_custom_blueprint(V59High, 6), "黑市拒绝草稿与超标件")
	shop.show_forge()
	shop._use_prompt("分裂3发并且永久冰冻敌人")
	check(not shop.apply_to_host() and shop.install_btn.text == "🌐 申请外接审核", "未知意图禁止购买")
	shop.close_modal()
	modal.open_modal("lab")
	modal.show_library()
	buttons = _v59_buttons(modal.lib_row)
	check(buttons.has("载入编辑") and buttons.has("删除") and buttons["未审核·不可试射"].disabled, "靶场独占修改删除")
	modal._load_item(modal.saved_library[0],true)
	check(modal.is_open and modal.lib_row.visible, "草稿不能通过直接调用装入")
	modal._load_item(modal.saved_library[0],false)
	check(modal.name_input.text == "寒霜" and modal.save_btn.disabled and not modal.apply_to_host(), "草稿回填可改，重复保存禁用")
	modal._use_prompt("分裂9发，2度，每发100%")
	check(not modal.apply_to_host() and "调平" in modal.install_btn.text, "调平前禁试射")
	modal._primary()
	check(modal.review.ok and not modal.save_current_to_library() and modal.save_current_to_library(), "采纳调平与二次确认覆盖")
	modal.show_library()
	check(V57Forge.is_entry_usable(modal.saved_library[0]), "草稿改写为已过审配方")
	modal._delete_item("寒霜")
	check(modal.saved_library.size() == 2, "删除确认第一步")
	modal._delete_item("寒霜")
	check(modal.saved_library.size() == 1, "确认后删除")
	modal.close_modal()

func _v59_response(content: String) -> String:
	return JSON.stringify({"choices":[{"message":{"content":content}}]})

func _test_v59_api_auditor_protocol_and_double_lock(path: String) -> void:
	check(V59Api.PRESETS.size() == 5, "内置五家预设")
	for preset in V59Api.PRESETS:
		var req := V59Api.build_test_request(preset)
		check(req.error.is_empty() == ("Ollama" in preset.name), "仅本机允许空密钥 " + preset.name)
	var cfg: Dictionary = V59Api.PRESETS[4].duplicate()
	check(V59Api.save_config(cfg,path) and V59Api.load_config(path) == cfg, "独立临时配置持久化")
	check(V59Api.build_test_request({"url":"file:///tmp","model":"test"}).error != "", "拒绝非 HTTP 地址")
	var req := V59Api.build_audit_request(cfg, "小雨", "穿刺")
	var body: Dictionary = JSON.parse_string(req.body)
	for op in V59Pattern.RULES:
		check(op in body.messages[0].content, "外接协议包含白名单 " + op)
	check("fallback_spec" in body.messages[0].content and "approved:false" in body.messages[0].content and "严禁英文" in body.messages[0].content, "外接审核必须附带中文说明与可玩替代")
	var ok := V59Api.parse_test_response(0,200,_v59_response("OK"),37)
	check(ok.ok and ok.latency_ms == 37, "200 延迟反馈")
	for pair in [[401,"密钥"],[403,"密钥"],[404,"地址"],[429,"频控"],[503,"服务异常"]]:
		var err := V59Api.parse_test_response(0,pair[0],"",42)
		check(not err.ok and pair[1] in err.error, "HTTP 异常 " + str(pair[0]))
	check("超时" in V59Api.parse_test_response(HTTPRequest.RESULT_TIMEOUT,0,"",0).error and "网络" in V59Api.parse_test_response(HTTPRequest.RESULT_CANT_CONNECT,0,"",0).error,"超时与网络失败")
	var model := {"approved":true,"spec":{"name":"建议","watts":1,"steps":[V59Nova]},"rationale":"用环爆表现散射"}
	var response := _v59_response("```json\n" + JSON.stringify(model) + "\n```")
	var verified := V59Api.parse_and_verify_audit_response(0,200,response,"小雨","散射",4)
	check(verified.ok and verified.audit_source == "api" and verified.spec.name == "小雨" and verified.spec.watts >= 6 and verified.ai_note == model.rationale and verified.frames == 36, "外接代码围栏、命名和本地终审")
	model.spec.steps = [{"op":"not_allowed"}]
	check(V59Api.parse_and_verify_audit_response(0,200,_v59_response(JSON.stringify(model)),"","",3).audit_status == "rejected", "外接非法动作被本地拒绝")
	model.spec = V59High
	var over := V59Api.parse_and_verify_audit_response(0,200,_v59_response(JSON.stringify(model)),"小雨","散射",4)
	check(not over.ok and over.audit_status == "overpowered" and over.tuned_audit.ok and over.tuned_audit.audit_source == "api", "外接超标调平并保留来源")
	model.approved = false
	check(V59Api.parse_and_verify_audit_response(0,200,_v59_response(JSON.stringify(model)),"","",3).reason == model.rationale, "尊重外接拒绝")
	for wrong in ["{", "[]", "{\"approved\":\"true\"}"]:
		check(not V59Api.parse_and_verify_audit_response(0,200,_v59_response(wrong),"","",3).ok,"畸形审核响应拒绝")

# 只在回环地址临时监听，用真实 HTTPRequest 验证一次回调、超时、释放与防连点。
func _v59_local_http(training: Node2D) -> void:
	var mock := TCPServer.new()
	var bound := mock.listen(0, "127.0.0.1")
	check(bound == OK, "回环模拟审核器可用")
	if bound != OK:
		return
	var modal: CanvasLayer = training.nl_modal
	modal.open_modal("lab")
	modal.cfg = {"url":"http://127.0.0.1:%d/v1/chat/completions" % mock.get_local_port(), "provider":"本机 Ollama", "model":"smoke"}
	modal.name_input.text = "冬雨"
	modal._use_prompt("命中敌人后冰冻")
	modal._primary()
	modal._primary()
	check(modal.busy and modal.install_btn.disabled and modal.find_children("*","HTTPRequest",true,false).size() == 1, "双击只发起一次外接审核")
	var peer: StreamPeerTCP
	var request := ""
	var sent := false
	var until := Time.get_ticks_msec() + 3000
	while modal.busy and Time.get_ticks_msec() < until:
		await process_frame
		if not peer and mock.is_connection_available():
			peer = mock.take_connection()
		if not peer or sent:
			continue
		peer.poll()
		if peer.get_available_bytes() > 0:
			request += peer.get_utf8_string(peer.get_available_bytes())
		if "description" in request:
			var data := {"approved":true,"spec":{"name":"建议","watts":1,"steps":[{"op":"speed","factor":0.4}]},"rationale":"用慢速近似表现，无法冻结目标。"}
			var json := _v59_response(JSON.stringify(data))
			var header := "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % json.to_utf8_buffer().size()
			sent = peer.put_data((header+json).to_utf8_buffer()) == OK
	await process_frame
	check(sent and not modal.busy and modal.review.ok and modal.review.audit_source == "api" and modal.parsed_spec.name == "冬雨", "原生请求、外接解析和本地实射完整链路")
	check(modal.find_children("*","HTTPRequest",true,false).is_empty(), "成功请求自动释放")
	if not modal.busy and modal.review.ok:
		modal.show_library()
		modal.show_forge()
		check(modal.review.audit_source == "api" and modal.save_current_to_library(), "切页复用审核结果，不重复发单")
		var record: Dictionary = V57Forge.load_library(modal.library_path)[0]
		check(record.audit_source == "api" and record.spec.name == "冬雨" and "慢速" in record.ai_note and record.audit_report.frames == 36, "外接审核与说明持久化")
		check(modal.save_btn.disabled and "已" in modal.status_lbl.text, "同名同文防重复保存")
		await process_frame
		check(modal.preview_lbl.size.x > 800 and modal.preview_lbl.size.y > 100 and not modal.name_input.get_rect().intersects(modal.input.get_rect()), "报告展开且输入框互不遮挡")
	if peer:
		peer.disconnect_from_host()
	var callbacks := []
	V59Api.run_connection_test(modal,modal.cfg,func(result): callbacks.append(result),0.05)
	until = Time.get_ticks_msec() + 1500
	while callbacks.is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	await process_frame
	check(callbacks.size() == 1 and "超时" in callbacks[0].error and modal.find_children("*","HTTPRequest",true,false).is_empty(), "超时仅回调一次并清理请求")
	modal.close_modal()
	mock.stop()

func _test_v59_glossary_and_modal_subdialogs(training: Node2D) -> void:
	var ops := {}
	for term in V57Forge.GLOSSARY:
		ops[term.op] = true
		check(term.has_all(["op","name","category","summary","params","example","insert_snippet"]) and V59Pattern.RULES.has(term.op), "术语字段 " + term.op)
		var parsed := V57Forge.parse(term.example)
		check(parsed.has("spec") and parsed.spec.steps.any(func(s):return s.op == term.op), "术语例句可编译 " + term.op)
	check(ops.size() == 20 and ops.size() == V59Pattern.RULES.size(), "术语覆盖全部动作")
	var modal: CanvasLayer = training.nl_modal
	modal.open_modal("lab")
	modal._use_prompt("星形")
	modal.show_glossary()
	_v59_buttons(modal.subdialog)["分裂与环爆   /   原地环爆"].pressed.emit()
	_v59_buttons(modal.subdialog)["+ 插入到配方"].pressed.emit()
	check("环爆5颗" in modal.input.text and modal.review.ok and not is_instance_valid(modal.subdialog), "点击术语插入配方")
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	modal.show_glossary()
	modal._input(esc)
	check(modal.is_open and not is_instance_valid(modal.subdialog), "Esc 只关闭手册")
	modal.show_api_config()
	modal._preset(4)
	check(modal.key_input.secret and "127.0.0.1" in modal.url_input.text and modal.name_input.max_length == 5, "API 预设、密钥遮挡与名称上限")
	modal._input(esc)
	check(modal.is_open and not is_instance_valid(modal.subdialog), "Esc 只关闭配置")
	modal._input(esc)
	check(not modal.is_open, "末层 Esc 关闭工作坊")

const V60Ice := {"op":"zone", "trigger":"trail", "element":"ice", "effect":"slow", "power":0.4, "radius":34, "seconds":2.0}
const V60Venom := {"op":"status", "kind":"poison", "seconds":2.0, "strength":0.35}
const V60Wave := {"op":"motion", "style":"wave", "amp":24, "freq":2.0}
const V60Turret := {"op":"utility", "kind":"turret", "seconds":3.0, "power":0.35}
const V60Ring := {"op":"orbit", "count":3, "radius":28, "rpm":60, "seconds":1.0, "ratio":0.1}
const V60Rule := {"op":"fusion", "scope":"pair", "contact":"body", "range_scale":1.0, "gain":1.0}

func _test_v60_wave1() -> void:
	var tmp := ProjectSettings.globalize_path("user://smoke_v60_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	check(DirAccess.make_dir_recursive_absolute(tmp) == OK, "创建独立音画测试目录")
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	root.add_child(arena)
	arena.set_physics_process(false)
	var training: Node2D = preload("res://scenes/lab.tscn").instantiate()
	root.add_child(training)
	training.set_physics_process(false)
	training.nl_modal.library_path = tmp.path_join("library.json")
	training.nl_modal.api_path = tmp.path_join("api.json")
	_test_v60_waves(arena)
	_test_v60_forge(training.nl_modal)
	_test_v60_zones(arena, training)
	_test_v60_events(arena, training)
	_test_v60_fusion(arena, training)
	arena.free()
	training.free()
	_test_v60_media(tmp)
	check(DirAccess.remove_absolute(tmp) == OK, "临时目录清空，未写入存档或审核配置")

func _test_v60_waves(a: Node2D) -> void:
	var origin := Vector2(300, 360)
	a.obstacles = [Rect2(400, 288, 30, 144)]
	for angle in [-0.3, 0.0, 0.3]:
		var dir := Vector2.RIGHT.rotated(angle)
		var end: Vector2 = a.enemy_telegraph_end(origin, dir, 880.0)
		check(is_equal_approx(end.x, 400.0) and end.is_equal_approx(a.raycast_arena(origin, dir, 880.0)), "三叉预警截断于掩体")
	check(a.enemy_telegraph_end(origin, Vector2.RIGHT, 720.0) == Vector2(400, 360), "狙击红线被掩体拦截")
	check(a.enemy_telegraph_end(origin, Vector2.UP, 720.0).y == a.FIELD.position.y, "预警不穿场地边界")
	check(a.enemy_telegraph_end(origin, Vector2.RIGHT, 55.0).x == 355.0, "近距离不越过最大射程")
	a.obstacles.clear()
	a.rng.seed = 6001
	for d in V57Roster.DIFFICULTIES:
		a.diff_data = d
		for w in range(1, 5):
			a.wave = w
			var ramps := [[1.0, 1.0, 1.0], [0.45, 0.70, 0.90], [0.45, 0.70, 0.90], [0.65, 0.82, 0.95], [0.82, 0.92, 1.0]]
			var ramp: float = 1.0 if w == 4 else ramps[d.level - 1][w - 1]
			check(is_equal_approx(a.diff_wave_ramp(w), ramp) and is_equal_approx(a.eff_enemy_dmg_mult(), lerpf(1, d.enemy_dmg_mult, ramp))
				and is_equal_approx(a.eff_enemy_fire_mult(), lerpf(1, d.enemy_fire_mult, ramp)) and is_equal_approx(a.eff_enemy_speed_mult(), lerpf(1, d.enemy_speed_mult, ramp)), "难度增量按波次渐进")
			check(a.make_enemy("scout", origin).hp == roundf(65 * lerpf(1, d.enemy_hp_mult, ramp) * (1 + (w - 1) * 0.14)), "基础耐久与波次成长独立")
			var warden := false
			var shielded := false
			var valid := true
			for attempt in 12:
				a.spawn_wave_enemies(w)
				var elites := 0
				for item in a.spawn_portals + a.pending_spawns:
					warden = warden or item.kind == "warden"
					shielded = shielded or item.elite == "shielded"
					if item.elite != "":
						elites += 1
					if w == 1:
						valid = valid and item.kind in ["scout", "bastion"] and (item.elite == "" or (d.level == 5 and item.kind == "scout" and item.elite == "swift"))
					elif w < 4:
						valid = valid and (item.kind in ["scout","bastion","sniper"] or (w == 3 and item.kind == "commander")) and item.elite in ["","swift","splitter"]
				valid = valid and (w > 2 or elites <= 1)
			check(valid and warden == (w == 4) and shielded == (w == 4), "传送门和增援池的护盾门槛 %d/%d" % [d.level, w])

func _test_v60_forge(modal: CanvasLayer) -> void:
	for phrase in ["寒冰路径","冰霜路径","冰道","冰霜轨迹","留下寒冰","寒冰带","结冰路径","寒冰减速","冰霜减速"]:
		var parsed := V57Forge.parse(phrase)
		check(parsed.ok and parsed.spec.steps == [V60Ice] and parsed.frames == 36 and parsed.mod_total_dmg > parsed.base_total_dmg
			and is_equal_approx(parsed.min_slow_mult, 0.6), "寒冰路径实射增伤减速 " + phrase)
	var ice := V57Forge.parse("沿途留下寒冰路径，持续2.5秒，减速48％，穿透两次")
	check(ice.ok and ice.spec.steps.size() == 2 and ice.spec.steps[0].seconds == 2.5 and ice.spec.steps[0].power == 0.48
		and ice.spec.steps[1].op == "pierce" and "易伤18%" in V57Forge.describe_spec(ice.spec).effect_text, "减速百分比不误编译为弹速")
	var mixed := V57Forge.parse("持续三秒的寒冰减速45%，3颗小星星环绕，持续1.2秒，每颗10%")
	check(mixed.ok and mixed.spec.steps[0].seconds == 3.0 and mixed.spec.steps[0].power == 0.45
		and mixed.spec.steps[1].seconds == 1.2 and mixed.spec.steps[1].ratio == 0.1, "冰区和星焰各自读取时长和比例")
	for step in [V60Ice,V60Venom,V60Wave,V60Turret]:
		var limits: Dictionary = V59Pattern.RULES[step.op]
		check(V59Pattern.validate({"name":"复核","steps":[step,step],"watts":6}) != "", "事件不可重复 " + step.op)
		for key in limits:
			var invalid: Dictionary = step.duplicate()
			invalid[key] = "非法选项" if limits[key] is Dictionary else limits[key][1] + 0.01
			check(V59Pattern.validate({"name":"复核","steps":[invalid],"watts":6}) != "", "枚举及上限 " + key)
			if limits[key] is Array:
				invalid[key] = limits[key][0] - 0.01
				check(V59Pattern.validate({"name":"复核","steps":[invalid],"watts":6}) != "", "下限 " + key)
	var codes := "orbit/NOVA/split/trail/fusion/bounce/pierce/heavy/seek/blast/wait/speed/turn/ammo/star/watts/steps/ratio/count/angle/range_scale/slow_mult/op/spec/JSON"
	codes += "/zone/status/motion/utility/trigger/element/effect/boomerang/spiral/wave/confuse/leech/vuln/chill/poison/turret/convert_shots/void/volt/dot/pull/shock/amp/freq/power/kind/style/fallback_spec/strength"
	var clean := V57Forge.sanitize_player_text(codes)
	check("元素场域" in clean and "转化敌弹" in clean and "星焰燃烧" in clean and "射程倍率" in clean and "功耗" in clean and not V57Forge._regex_first("[a-zA-Z_]",clean), "字段代号全部译为中文")
	var model := {"approved":true, "spec":{"name":"霜花","watts":6,"steps":[V60Ice]}, "rationale":codes}
	for accepted in [true,false]:
		model.approved = accepted
		var reply := V59Api.parse_and_verify_audit_response(0,200,_v59_response(JSON.stringify(model)),"","冰道",3)
		check(reply.ok == accepted and (reply.ai_note == clean if accepted else reply.reason == clean and reply.error == clean), "外接说明和拒绝均清洗")
		if not accepted:
			check(reply.suggestions.size() == 1 and reply.suggestions[0].audit.frames == 36, "拒绝时也能接收常规配方字段作为近似建议")
	model.approved = true
	model.spec.steps = [V60Venom.duplicate()]
	model.spec.steps[0].strength = 0.7
	var soft := V59Api.parse_and_verify_audit_response(0,200,_v59_response(JSON.stringify(model)),"","",3)
	check(soft.ok and is_equal_approx(float(soft.spec.steps[0].strength), 0.5) and "强度" in soft.ai_note and not V57Forge._regex_first("[a-zA-Z_]", soft.ai_note), "外接数值微超限软钳制并输出中文说明不外泄字段")
	model.spec.steps = [V60Venom.duplicate()]
	model.spec.steps[0].kind = "illegal_kind"
	var bad := V59Api.parse_and_verify_audit_response(0,200,_v59_response(JSON.stringify(model)),"","",3)
	check(not bad.ok and "类型" in bad.error and bad.error == bad.reason and not V57Forge._regex_first("[a-zA-Z_]", bad.error), "返回白名单选项错误时不外泄字段")
	for text in ["寒冰路径","毒雾路径","毒雾轨迹","火焰路径","引力黑洞","雷池","回旋飞镖","蛇形弹","螺旋展开","召唤浮游炮","转化敌弹","混乱敌人","吸血","命中附加燃烧"]:
		var direct := V57Forge.parse(text)
		check(direct.ok and direct.audit_source == "local" and direct.frames == 36 and direct.spec.steps.size() == 1, "本地真执行 " + text)
	var unusual := V57Forge.parse("终点生成毒雾，牵引聚怪，半径70，持续3秒，威力25%，命中附加燃烧，强度40%，持续1.5秒")
	check(unusual.ok and unusual.spec.steps[0] == {"op":"zone","element":"poison","effect":"pull","trigger":"end","radius":70.0,"seconds":3.0,"power":0.25}
		and unusual.spec.steps[1] == {"op":"status","kind":"burn","strength":0.40,"seconds":1.5}, "元素、触发、效果与状态独立组合和取参")
	var poison := V57Forge.parse("毒雾轨迹")
	check(poison.spec.steps[0].trigger == "trail" and poison.spec.steps[0].effect == "dot"
		and poison.mod_total_dmg > poison.base_total_dmg and poison.min_slow_mult == 1.0, "毒雾路径实测持续伤害，不附送冰缓")
	for idea in ["雾","寒冰路径和火焰路径","混乱敌人，寒缓，剧毒，命中附加燃烧"]:
		var proposal := V57Forge.parse(idea)
		check(not proposal.ok and proposal.audit_status == "needs_external" and not proposal.suggestions.is_empty(), "暂不可直接编译时保留审核与建议 " + idea)
		if "路径" in idea:
			check(proposal.suggestions[0].audit.spec.steps[0] == V60Ice, "冲突场域优先保留玩家原意中的可行部分")
	var combined := V57Forge.parse("毒雾轨迹，混乱敌人，蛇形弹，召唤浮游炮")
	check(combined.ok and combined.spec.steps.map(func(s):return s.op) == ["zone","status","motion","utility"], "模板外四组正交动作组合")
	var turret := V57Forge.parse("召唤浮游炮")
	check(turret.mod_total_dmg > turret.base_total_dmg and turret.frames == 36, "浮游炮首轮实射有输出")
	for term in ["穿墙","召唤","传染","秒杀","冰冻","把首领变成青蛙跳出窗口"]:
		var result := V57Forge.parse("命中后" + term, "试验", 6)
		check(result.audit_status == "needs_external" and result.suggestions.size() in [1,2], "超出能力提供近似选项 " + term)
		for option in result.suggestions:
			check(option.audit.ok and option.audit.wave == 6 and option.reason.to_upper() == option.reason.to_lower()
				and V57Forge.parse(option.prompt,"试验",6).spec == option.audit.spec, "平替可复核 " + term)
	modal.open_modal("lab")
	modal.name_input.text = "冷星"
	modal._use_prompt("永久冰冻敌人")
	check(modal.alternative_btn.visible and modal.review.suggestions[0].reason in modal.preview_lbl.text, "弹窗明确平替差异")
	modal.alternative_btn.pressed.emit()
	check(modal.review.ok and modal.review.audit_source == "local" and modal.review.spec.name == "冷星" and "寒冰路径" in modal.input.text and not modal.alternative_btn.visible, "一键平替保留命名且通过本地终审")
	modal._use_prompt("让首领变成青蛙跳出窗口")
	var proposal := {"name":"涡流","steps":[V60Ice.duplicate(),V60Venom],"watts":2}
	proposal.steps[0].element = "void"
	proposal.steps[0].effect = "pull"
	proposal.steps[0].power = 0.26
	var reply_data := {"approved":false,"fallback_spec":proposal,"rationale":"无法改变外形，改用void和pull形成牵引并附加poison。"}
	var reply := V59Api.parse_and_verify_audit_response(0,200,_v59_response(JSON.stringify(reply_data)),"冷星",modal.input.text,3)
	check(not reply.ok and reply.audit_status == "needs_external" and reply.suggestions.size() == 1 and reply.suggestions[0].audit.frames == 36
		and reply.suggestions[0].audit.spec.watts >= 6 and not V57Forge._regex_first("[A-Za-z_]",reply.reason), "外接建议独立终审与去代号")
	modal._show_audit_result(reply)
	check(modal.save_btn.visible and modal.save_btn.text == "💡 保存创意提案草稿" and modal.alternative_btn.visible and not modal.apply_to_host(), "待确认建议无法直接使用且原案可保存")
	check(modal.save_current_to_library() and modal.saved_library[0].prompt == "让首领变成青蛙跳出窗口", "保留原始描述草稿")
	var approved_spec: Dictionary = reply.suggestions[0].audit.spec.duplicate(true)
	modal.alternative_btn.pressed.emit()
	check(modal.review.ok and modal.review.audit_source == "api" and modal.review.spec.name == "冷星"
		and V57Forge.is_entry_usable(modal.review), "一键采纳外接审核，保留自定义名称与有效签名")
	check(modal.review.get("spec", {}) == approved_spec and is_equal_approx(approved_spec.steps[0].power, 0.26)
		and approved_spec.steps[0].effect == "pull" and approved_spec.steps[1].kind == "poison", "精确使用终审后的外接参数，不重新猜测配方")
	reply_data.fallback_spec.steps = [{"op":"unregistered"}]
	var blocked := V59Api.parse_and_verify_audit_response(0,200,_v59_response(JSON.stringify(reply_data)),"","",3)
	check(not blocked.ok and blocked.suggestions.is_empty(), "非法平替不能绕过白名单")
	modal.close_modal()
	var legacy := {"name":"旧芯","watts":6,"steps":[{"op":"retired"}]}
	var saved := {"name":"旧芯","spec":legacy,"audit_status":"approved","prompt":"寒冰路径",
		"spec_hash":V57Forge.spec_hash(legacy),"prompt_hash":V57Forge.prompt_hash("旧芯","寒冰路径")}
	var tampered := saved.duplicate(true)
	tampered.prompt = "修改过的描述"
	check(V57Forge._write_library([saved, tampered],modal.library_path), "写入隔离的旧版测试配方")
	var drafts := V57Forge.load_library(modal.library_path)
	check(drafts.size() == 1 and drafts[0].spec.is_empty() and not V57Forge.is_entry_usable(drafts[0])
		and V57Forge.parse(drafts[0].prompt).ok, "退役动作仅保留可重新编译的原文，指纹失配拒收")
	check(DirAccess.remove_absolute(modal.library_path) == OK, "清理创意草稿")

func _test_v60_zones(a: Node2D, t: Node2D) -> void:
	var p := Vector2(320,360)
	var events := Circuit.Events.new()
	var zones := events.zones
	events.spawn_zone(p, V60Ice)
	events.advance(t, 0.5)
	check(not events.spawn_zone(p + Vector2(28,0), V60Ice) and zones.size() == 1 and zones[0].life == 2.0, "同元素同效果相邻续时")
	var other := V60Ice.duplicate()
	other.element = "fire"
	check(events.spawn_zone(p, other), "不同元素独立存在")
	other.effect = "dot"
	check(events.spawn_zone(p, other), "同元素不同效果独立存在")
	for i in range(1,20):
		events.spawn_zone(p + Vector2(i * 42,0), V60Ice)
	check(zones.size() == 14 and zones[0].p == p + Vector2(252,0), "14块场域上限")
	events.advance(t, 2.1)
	check(zones.is_empty(), "过期冰面释放")
	a.setup_run(0, 1, 6002)
	a.props.clear()
	a.obstacles.clear()
	a.mirrors.clear()
	var e: Dictionary = a.make_enemy("bastion",p)
	a.enemies = [e]
	t.reset_lab()
	t.targets[0] = p
	for world in [a,t]:
		world.events.spawn_zone(p, V60Ice)
		world.events.spawn_zone(p + Vector2(42,0), V60Ice)
		world.advance_shots(0.01)
		var state: Dictionary = e if world == a else t.target_effects[0]
		check(state.chill_vuln_t > 0.0 and is_equal_approx(state.slow_mult, 0.6), "实战与靶场均触发寒冰减速易伤")
		var before: float = e.hp if world == a else t.hp[0]
		world.advance_shots(0.33)
		check((e.hp if world == a else t.hp[0]) == before, "相邻冰面不重复灼痛")
		world.advance_shots(0.02)
		var after: float = e.hp if world == a else t.hp[0]
		check(is_equal_approx(before - after, 2.8 * 0.4 * 1.5 * 1.18), "每0.35秒结算双层寒霜灼痛与易伤")
		if world == a:
			a.damage_enemy(0, 10, p)
		else:
			t.apply_damage(0, 10)
		check(is_equal_approx(after - (e.hp if world == a else t.hp[0]), 11.8), "低温易伤额外18%")
		world.events.zones.clear()
		world.advance_shots(0.15)
		check(state.chill_vuln_t == 0, "离开冰面易伤消退")
	a.enemies.clear()
	t.reset_lab()

	var probe := {}
	var stream := Circuit.Events.new()
	for kind in ["chill","burn","vuln"]:
		stream.inflict(a,probe,{"kind":kind,"strength":0.3,"seconds":1.0})
	var tick := stream.advance_target(probe,p,24.0,0.01)
	check(is_equal_approx(tick.damage,2.4) and is_equal_approx(probe.slow_mult,0.7)
		and is_equal_approx(Circuit.incoming_mult(probe),1.3), "燃烧跳伤、寒缓减速和易伤可分别结算")
	stream.inflict(a,probe,{"kind":"burn","strength":0.3,"seconds":1.0})
	check(stream.advance_target(probe,p,24.0,0.1).damage == 0.0, "重复命中不重置持续伤害时钟")
	stream.advance_target(probe,p,24.0,1.1)
	check(probe.ailments.is_empty() and Circuit.incoming_mult(probe) == 1.0, "状态结束不再增伤")

func _test_v60_events(a: Node2D, t: Node2D) -> void:
	var p := Vector2(320,360)
	var target: Dictionary = a.make_enemy("bastion",p)
	a.enemies = [target]
	t.targets[0] = p
	for world in [a,t]:
		world.events.reset()
		var pull: Dictionary = V57Forge.parse("引力黑洞").spec.steps[0]
		world.events.spawn_zone(p + Vector2(32,0), pull)
		world.advance_shots(0.1)
		check((target.p.x if world == a else t.targets[0].x) > p.x, "牵引实际改变位置")
		world.events.reset()
		world.launch(p, Vector2.RIGHT*200, {"zone":V57Forge.parse("雷池").spec.steps[0], "status":V60Venom}, 2.0)
		world.advance_shots(0.01)
		var state: Dictionary = target if world == a else t.target_effects[0]
		check(state.ailments.has("poison") and world.events.zones.size() == 1 and world.events.zones[0].effect == "shock", "命中同时附加剧毒与感电场")
		world.events.reset()
		var before: float = target.hp if world == a else t.hp[0]
		world.advance_shots(0.31)
		check((target.hp if world == a else t.hp[0]) < before, "剧毒离开场域后仍跳伤")
		world.advance_shots(2.1)
		check(state.ailments.is_empty(), "状态到期")
		var terminal: Dictionary = V57Forge.parse("终点生成火焰路径").spec.steps[0]
		world.launch(p + Vector2(0,120), Vector2.RIGHT * 200, {"zone":terminal,"life":0.3})
		world.advance_shots(0.22)
		check(world.events.zones.is_empty(), "终点场域不提前生成")
		world.advance_shots(0.1)
		check(world.events.zones.size() == 1 and world.events.zones[0].effect == "dot", "终点触发火焰灼烧")
		world.events.reset()
		for i in 3:
			world.launch(p + Vector2(0,80+i*10), Vector2.RIGHT * 200, {"utility":V60Turret,"life":0.01})
			world.advance_shots(0.02)
		check(world.events.turrets.size() == 2 and world.events.turrets[0].p.y == p.y+90 and world.shots.any(func(b):return b.shard and b.utility.is_empty()), "浮游炮淘汰最早且无递归")
		world.events.advance(world, 3.2)
		check(world.events.turrets.is_empty(), "浮游炮定时消失")
		world.shots.clear()
	var confuse: Dictionary = V57Forge.parse("混乱敌人").spec.steps[0]
	a.events.inflict(a, target, confuse)
	var boss: Dictionary = a.make_enemy("boss", p)
	a.events.inflict(a, boss, confuse)
	check(target.ailments.has("confuse") and not boss.has("ailments"), "普通敌机混乱，首领免疫")
	var old: Vector2 = target.p
	a.advance_enemies(0.05)
	check(target.p != old, "混乱状态仍在移动")
	a.player_hp = a.player_max_hp - 10
	var hp0: float = a.player_hp
	var leech := {"op":"status","kind":"leech","seconds":1.0,"strength":0.5}
	for i in 4:
		a.damage_enemy(0, 1, target.p, "proj", 0, 0.0, {"status":leech})
	check(a.player_hp == hp0 + 2, "汲取同帧最多回复2点")
	a.advance_shots(0.79)
	a.events.inflict(a, target, leech)
	check(a.player_hp == hp0+2, "汲取冷却至少0.8秒")
	a.advance_shots(0.02)
	a.events.inflict(a, target, leech)
	check(a.player_hp == hp0+4, "冷却结束可再次回复")
	a.enemy_shots.clear()
	for i in 8:
		a.spawn_enemy_bullet(p+Vector2(0,i*5), Vector2.DOWN, 1, Color.RED)
	a.spawn_enemy_bullet(p+Vector2(120,0), Vector2.DOWN, 1, Color.RED)
	var convert: Dictionary = V57Forge.parse("转化敌弹").spec.steps[0]
	a.events.deploy(a,p,convert,10.0)
	check(a.enemy_shots.size() == 3 and a.shots.size() == 6 and a.shots[0].shard and a.enemy_shots[-1].p.x == 440, "只转化96像素内的6颗敌弹")
	t.events.deploy(t,p,convert,10.0)
	check(not t.ripples.is_empty() and t.ripples[-1].radius == 96.0, "无敌弹时发出轻型脉冲")
	t.reset_lab()
	t.targets = [p,Vector2(580,260),Vector2(580,460)]
	var origin := p - Vector2(80,0)
	var back: Dictionary = V57Forge.parse("回旋飞镖").spec.steps[0]
	t.launch(origin, Vector2.RIGHT * 200, {"motion":back}, 5.0)
	var turned := false
	for frame in 120:
		t.advance_shots(1.0/60.0)
		if not t.shots.is_empty() and t.shots[0].v.x < 0:
			turned = true
	check(turned and t.hp[0] == t.MAX_HP - 10.0, "飞镖折返二次命中同一目标")
	for style in ["wave","spiral"]:
		var motion := V60Wave.duplicate()
		motion.style = style
		t.launch(origin, Vector2.RIGHT * 200, {"motion":motion})
		t.advance_shots(0.12)
		check(absf(t.shots[0].p.y - origin.y) > 1.0, "真实横向运动 " + style)
		t.shots.clear()
	t.reset_lab()
	a.shots.clear()
	a.enemy_shots.clear()
	a.enemies.clear()
	a.events.reset()

func _test_v60_fusion(a: Node2D, t: Node2D) -> void:
	var p := Vector2(200, 360)
	var hit := p + Vector2(84,0)
	for world in [a,t]:
		world.shots.clear()
		world.events.zones.clear()
		world.launch(p, Vector2(200,0), {"tone":"red","rule":V60Rule,"pair":9,"orbit":V60Ring,"nova":V59Nova,
			"star":true,"pierce":2,"heavy":true,"chain":1,"bounces":2}, 5.0)
		world.launch(p, Vector2(200,0), {"tone":"blue","pair":9,"zone":V60Ice,"status":V60Venom,"motion":V60Wave,"utility":V60Turret,"blast":1,"slow":2,
			"homing":true,"ricochet":2}, 5.0)
		for parent in world.shots:
			parent.trail.append(p - Vector2.RIGHT)
			parent.seen.append(0)
			parent.hit_wait[0] = 0.3
			parent.pierce_hits[0] = true
		preload("res://scripts/fusion.gd").resolve(world)
		var purple: Dictionary = world.shots[0]
		check(world.shots.size() == 1 and purple.tone == "purple" and purple.orbit == V60Ring and purple.zone == V60Ice and purple.status == V60Venom and purple.motion == V60Wave and purple.utility == V60Turret and purple.nova == V59Nova
			and purple.star and purple.heavy and purple.pierce == 2 and purple.bounces == 2 and purple.tracking and purple.chain_lightning == 1
			and purple.blast == 1 and purple.slow_level == 2 and purple.ricochet == 2, "红蓝双方非空属性完整传到紫弹")
		check(purple.seen.is_empty() and purple.hit_wait.is_empty() and purple.pierce_hits.is_empty(), "紫弹重置穿透和命中历史")
		purple.motion = {} # 单独复核直线距离与星焰碰撞。
		purple.utility = {}
		if world == a:
			a.enemies = [a.make_enemy("bastion", hit)]
		else:
			t.targets[0] = hit
		world.advance_shots(0.35)
		check(world.events.zones.size() == 2 and world.events.zones[0].p.is_equal_approx(p + Vector2(42,0))
			and world.shots.any(func(b):return b.get("burn_zone",false)), "紫弹穿透点留下星焰，沿途每42像素结冰")
		purple.p = p + Vector2(210,0)
		world.end_shot(world.shots.find(purple))
		check(world.shots.filter(func(b):return b.get("burn_zone",false)).size() == 2
			and world.shots.filter(func(b):return b.get("nova_child",false)).size() == 5, "紫弹终点星焰与环爆")
		world.shots.clear()
		world.events.zones.clear()
		var spec := {"name":"霜火","watts":6,"steps":[{"op":"trail","tone":"dual"},V60Rule,V60Ring,V60Ice]}
		world.board = Circuit.new(1)
		world.board.clear_layer(false)
		check(world.board.install(1, spec) == "", "融合霜火激光试装")
		world.plan = world.board.compile_plan()
		world.plan.focused = true
		world.aim = Vector2.RIGHT
		world.pilot = p
		world.ammo = world.plan.capacity
		world.beam_time = 5.0
		world.sustain_beam(0.01)
		check(world.plan.zone == V60Ice and not world.beam.fused_events.is_empty() and world.beam.paths.any(func(path):return path.tone == "purple")
			and not world.beam.contacts.is_empty() and not world.beam.tips.is_empty(), "融合紫束保留触点与末端")
		var points := preload("res://scripts/lab.gd").beam_orbit_points(world.beam)
		check(points.size() >= 2 and world.events.zones.size() >= 3 and world.events.beam_wait > 0, "紫束沿线均匀铺冰并冷却")
		for point in points:
			check(world.events.zones.any(func(z):return z.p.distance_to(point.p) <= 28.0)
				and world.shots.any(func(b):return b.get("burn_zone",false) and b.center.distance_to(point.p) <= b.radius), "紫束穿透与末端双区域触发")
		world.shots.clear()
		world.events.zones.clear()
		world.sustain_beam(0.01)
		check(world.shots.is_empty() and world.events.zones.is_empty(), "冰区与星焰不会逐帧刷屏")
		var contacts: PackedVector2Array = world.beam.zone_points("hit")
		var ends: PackedVector2Array = world.beam.zone_points("end")
		check(not contacts.is_empty() and not ends.is_empty()
			and contacts.size() <= world.beam.contacts.size() and ends.size() <= world.beam.tips.size(), "激光命中与终点各自筛选")
		for trigger in ["hit","end"]:
			world.events.reset()
			world.plan.zone = V60Ice.duplicate()
			world.plan.zone.trigger = trigger
			world.plan.utility = V60Turret
			world.plan.status = V60Venom
			world.plan.motion = V60Wave
			world.sustain_beam(0.01)
			var expected: PackedVector2Array = world.beam.zone_points(trigger)
			check(not expected.is_empty() and world.events.zones.map(func(z):return z.p) == Array(expected)
				and world.events.turrets.size() == 1, "紫束按触发条件布点，兼容摆动和装置 " + trigger)
			var state: Dictionary = a.enemies[0] if world == a else t.target_effects[0]
			check(state.get("ailments",{}).has("poison"), "激光施加剧毒")
		world.events.reset()

# 带奇数 JUNK 块的短 PCM 样本。文件与合成缓存分开构造，以便验证声道、符号和帧数。
func _v60_wav(path: String, rate: int, channels: int, bits: int) -> void:
	var bytes := PackedByteArray()
	bytes.resize(800 * channels * bits / 8)
	bytes.fill(128)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("RIFF")
	file.store_32(36 + 12 + bytes.size())
	file.store_string("WAVEJUNK")
	file.store_32(3)
	file.store_32(0)
	file.store_string("fmt ")
	file.store_32(16)
	file.store_16(1)
	file.store_16(channels)
	file.store_32(rate)
	file.store_32(rate * channels * bits / 8)
	file.store_16(channels * bits / 8)
	file.store_16(bits)
	file.store_string("data")
	file.store_32(bytes.size())
	file.store_buffer(bytes)
	file.close()

# 8 kHz 单声道、800 个零样本的 Vorbis 夹具。压缩后随测试携带，运行时不依赖编码器。
func _v60_silence() -> PackedByteArray:
	var encoded := (
		"eNq1Vn9QE9kdf+GHBIhMpJFGxGui5syC8VhO7gzTzkAQj2wQcSMaNuO0l5ATSPAHAW/0ygyVgB6Xsznc5PCKDj+yGRPYnKQmN4aW"
		+ "WjVRI5OhkQQremqnAhK93kx7tTN25vo26Gln+m/fzO5+v9/Pe99f7/u++3bs26cESeDF+OmLb+fK1gbWG6zDB1o0jUZGwCr9yRIy"
		+ "ULb0Pc3awawEr69kwecfg9GTmRXfvxze5CUdxRBSNR5s2LSjZZ/A0KjZnZAK5IKiQnRL4dvoOwJx9YEPBWhhoUjwge5DXYvA2KAz"
		+ "GIxIwnjqkpJsWfluFmOGg/OEolVKTMu24jiSukZbo35vjXZauk1Yz1WekK+iPtqRb1Vh11fgKqRijbJKKbfiNkhpecpKoTKG6gaN"
		+ "PEW3PF1k2O5uzVEsnNba0G1rtGECO6ONoXAejssHjfySD0T1vJJtgQXNLwtLrEMy8cS1r/HHkq4edc/vZ3KVcYmJr2j8I/t941Nv"
		+ "9C7WFOBrzWgw8Bel+NiUpTaRjtIUVsLnDAAu13AqdnYwQOky0AF4FYd41w7lvde7/mZSYkopYLZBfPKhuHedvLe+zqarszmO2M5d"
		+ "dL313L0p7n666M8ydY+mgOsA8LuFx7+WT1qUFvmbSO2klD34XZb0Ea8+ggf7NOadYYuSg6ai3VNIF3e6Wkpx1rLLK8/UhwWKny08"
		+ "0Mxv4eZ61oIT0Jq5zCwMWowcbJmw5aT8umBrWIqcIaswMX3BJk+XWGNr5/vJauxN6kIOftNOxmQFqQCkbIGPit3VPcoGQwBwOy14"
		+ "JXKV1FSjx0n8JHLNgk9KA30tZnRBsGsSvZ5nqkQCfGO1dE5Qz8mfyzNxipg9zIJPjmxQWJDUsYUFOtc3fkE1DjU0fiE+6jjnGhK7"
		+ "XI+OOB6fdriODjldDpff7XS5DUfONjLoWcTlgqze5Yr3uJpuOkbu+B67fE9Cnv3jntHZs66Qz+n37He5m8c9hrh746z/r0dci6cd"
		+ "8aOOx35X/I5n0e95CtkeV8GsIx7yxEM+OuRx6yE6NHLHDdc+DTFrR5874ou+xZDfHfJ8M+tzP/fQmeMLfp875HaPeEbjHkncZ5iV"
		+ "3fj7rujb22e+q7rVVjvjbY62NashW7x3j60i2qaLWtv2tunUzyC6fY9Vd6tWV2fV3Tus2/N5BZxca2uH6M8/b773TFc3036rrU1t"
		+ "1c3u0dU90+191lX3Vfs9Za363b17ZrbPRNvVM+3v+5rv/xiytX+OddXa2u7H2nV9bWcK/dAh35O4a2N8wh0PFsb9haP+5n+76cwr"
		+ "I/HgGBTenfh10+zEt4s+9Hf+/Xnj51f/4enz4JjT1fwb90jcURD3G+ITB+L+Q2bIujY+9y+GGPbb+MRbnOH4oj//pv/8Hc+XN/2b"
		+ "OOPu1VeaZi9/c8d/cNKzifPV3wqufZlZHvV1PYy2DY/MBg9kXom8e3gCgA5WGqzyH4VKX27xMiF7pZabHxSYuHiG0L4LXSbUZmHB"
		+ "PJKLyYVkBAL1sATzTnGxBic5hYkpqgZTDJIxvEnimCY4gxd4WCNNRogmxDeNG6Cqonk7XCGmLuzGGhFjFRYcsGfJ8il7BJPTurD8"
		+ "xsBwRFrptEdwudNbg+mhKgwboyJYMx3IxRol9ggBgWm8mfYS66Bxc9mN/lM4JndCG3P9ZFZJ/unOXgxxWnvx0b5TkTKxqNOMySlv"
		+ "L1awpKoLJ/R0tA9XFJO9UFUA2qC9ucqC4q4aPBOeGOiud7e+SeKrkekH7TmKfNSbo4XG+RCwZ6sRZyBH/SntVSkVxbZejYGO3sYk"
		+ "0hihxySxCG6mvX3qqosBlX65KKEKeoXRgRhBM8bzx6y9BLOCMBeTEQ2CeC2YAapSG4odNo1hLKrCP0GDKqPCGyWJTyCgKCgO8vX7"
		+ "ix/hAFzqSAalHem6gSmLFZTyAPgFR2sua+C1TEqRT/GwdIPImCVjI7pwGVtIhaVs6sK0NG2QJGUIQvHUYhEVIzbC/8AlFhBcWrb9"
		+ "4wArY3ldOtgK2aA4wDcFBRS/c4o/zIObTfGhKoqnDZdd5xvDZcgqSG0QmbgyhIIvMUXCHpSRBxufYYpU5UGHVrKWHNJw0G5BK16C"
		+ "rDBVYRuoz7KJTERnw3pEwUniY/rq7cp0uitWpBcFI5pt9FWVJh+AJ9ChJ5dk4s31ImBJA6WMB2HpPq4GtkfhZjYKOw+svn4mtpUQ"
		+ "SBOawtJ5WIyy+X4jV8Ye7IQviozAoE049liQcLKVAUgcdu/8gwCwz++sNx77bAC26yRwBJY4isFkUduQoMDOUzMB4020hiOD+6SC"
		+ "1U3FNE8E9mnC7D0MAUmQKGcAfZgBRotnGGDu7kcMYAxfBOBuaho4n7y64p0N/PT8l0FAxVqz9DipMaPz/eUYGuwzhpEgzKV0ngGg"
		+ "6wwAWQaQJqj5gU4LQ02VLTAsW9gKZTD2/xXEQyYIEscQCr7ODb+gkoTUS9n/+2X9bxEQ3M9IA9+nrd6nkpcU5C3fxOSBC38V/Ct8"
		+ "k5lJdjfKplqrMbmo2FwmpozZcFXnFNEETz2OrTKRmkyhlSQyYE/QI04viYuRQK4Cc1Kxovn19l5CQfv6pGmUPUY00QGuDBvzxnD9"
		+ "WBv829PeGNEssZOEXhKMaQwiykbonfC4VTm9OWoFI1PQgdsaeKpyM8GD/QdBR+X5Q91W+28v/+lBIpVCFkgpwmDimToS4j0o3AeG"
		+ "2oqhc0syE9wqpqxgRVkS1cjI8BIoq8HSmfjnEzKGShcuHQ8YHaReZEf0g4x6RZGvqOxErSYmL2lJLBMz5Zyg0kU/JFr4WspBRzLT"
		+ "qdctrB8OrTVsfng5mQuYq0hSFfgV69ixnewk0wp24orHBv8CoDKj48SJhjlOFjebl8PPzXtDsHY9eG2kJK6FKYLkV9dC5nbp/eeh"
		+ "8VQWMxLi/wBOGj/p"
	)
	return Marshalls.base64_to_raw(encoded).decompress(2678, FileAccess.COMPRESSION_DEFLATE)

func _test_v60_media(tmp: String) -> void:
	var sfx := tmp.path_join("sfx")
	var bgm := tmp.path_join("bgm")
	var secondary := tmp.path_join("secondary")
	for dir in [sfx, bgm, secondary]:
		check(DirAccess.make_dir_recursive_absolute(dir) == OK, "创建临时素材目录")
	var fx := sfx.path_join("shoot.wav")
	var song := bgm.path_join("main_1.wav")
	var lower := secondary.path_join("shoot.wav")
	_v60_wav(fx, 8000, 1, 8)
	_v60_wav(lower, 44100, 2, 16)
	_v60_wav(song, 16000, 2, 16)
	var roots := [tmp, {"sfx":secondary}]
	var audio := V510Audio.new()
	root.add_child(audio)
	var original_muted := V510Audio.muted
	var original_bgm_muted := V510Audio.bgm_muted
	var original_track := V510Audio.selected_bgm
	var original_mode := V510Audio.bgm_title_mode
	V510Audio.bgm_title_mode = "loop"
	if audio.headless:
		# 用无头音频驱动验证播放器切换，保持真实设备和用户音量设置不变。
		audio.headless = false
		audio.bgm_player = AudioStreamPlayer.new()
		audio.add_child(audio.bgm_player)
		var player := AudioStreamPlayer.new()
		audio.add_child(player)
		audio.players.append(player)
		V510Audio.muted = false
		V510Audio.bgm_muted = false
		V510Audio.selected_bgm = "main_1"
	audio.current_bgm = "title"
	audio.last_played.shoot = 12
	V510Audio.reload_custom_audio(audio, roots)
	var info := V510Audio.sample_info("shoot")
	var track := V510Audio.bgm_info("main_1")
	var wav: AudioStreamWAV = V510Audio._cache.shoot
	var music: AudioStreamWAV = V510Audio._bgm_cache.main_1
	check(info.source == "custom" and info.path == fx and is_equal_approx(info.duration_sec,0.1) and audio.last_played.is_empty(), "自定义根目录优先级与播放器刷新")
	check(wav.format == AudioStreamWAV.FORMAT_8_BITS and not wav.stereo and wav.data[0] == 0 and V510Audio.sample_bytes("shoot") == 800, "8位单声道偏移与扩展块跳过")
	check(track.source == "custom" and track.path == song and music.stereo and music.mix_rate == 16000 and music.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and music.loop_end == 800 and is_equal_approx(track.duration_sec, 0.05), "16位立体声配乐按帧循环")
	_v60_wav(fx, 32000, 2, 16)
	V510Audio.reload_custom_audio(audio, roots)
	check(V510Audio._cache.shoot.mix_rate == 32000 and V510Audio._cache.shoot != wav, "同路径替换立即生效")
	var ogg := _v60_silence()
	var ogg_fx := sfx.path_join("shoot.ogg")
	var ogg_bgm := bgm.path_join("main_1.ogg")
	for path in [ogg_fx,ogg_bgm]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(ogg)
		file.close()
	V510Audio.reload_custom_audio(audio, roots)
	check(V510Audio.sample_info("shoot").path == ogg_fx and V510Audio._cache.shoot is AudioStreamOggVorbis
		and not V510Audio._cache.shoot.loop and V510Audio.sample_bytes("shoot") == ogg.size(), "同目录优先 Vorbis，音效不循环")
	check(V510Audio.bgm_info("main_1").path == ogg_bgm and V510Audio._bgm_cache.main_1 is AudioStreamOggVorbis
		and V510Audio._bgm_cache.main_1.loop and V510Audio._bgm_cache.starlight == V510Audio._bgm_cache.main_1, "Vorbis 配乐循环和兼容别名")
	if DisplayServer.get_name() == "headless":
		audio.play("shoot")
		check(audio.players[0].stream == V510Audio._cache.shoot and audio.bgm_player.stream == V510Audio._bgm_cache.main_1, "音效池与在播配乐同步切换 Vorbis")
	for path in [ogg_fx,ogg_bgm]:
		check(DirAccess.remove_absolute(path) == OK, "清理临时 Vorbis")
	var bad := FileAccess.open(fx, FileAccess.WRITE)
	bad.store_string("RIFF")
	bad.close()
	V510Audio.reload_custom_audio(audio, roots)
	check(V510Audio.sample_info("shoot").path == lower, "坏文件顺延至下一根目录")
	for path in [fx,song,lower]:
		check(DirAccess.remove_absolute(path) == OK, "移除测试音频")
	V510Audio.reload_custom_audio(audio, roots)
	check(V510Audio.sample_info("shoot").source == "builtin" and V510Audio.bgm_info("main_1").source == "builtin" and V510Audio.sample_bytes("graze") > 0, "删除自定义音频后回退且兼容擦弹音")
	var ids := {}
	for item in V510Audio.SFX_CATALOG:
		ids[item.id] = true
		check(item.has_all(["name","category","trigger","play_mode","rec_dur","min_gap_ms","pitch_range","anim_tag"])
			and V510Audio.sample_bytes(item.id) > 0 and V510Audio.sample_info(item.id).duration_sec > 0, "试听台目录与合成兜底 " + item.id)
	check(ids.size() == 29 and V510Audio.SFX_CATALOG.size() == 29, "29组音效无重复")
	if DisplayServer.get_name() == "headless":
		check(audio.players[0].stream == null and audio.bgm_player.stream == V510Audio._bgm_cache.main_1, "回退后播放器不保留旧资源")
	audio.set_bgm("")
	if is_instance_valid(audio.bgm_player):
		audio.bgm_player.stream = null
	V510Audio.muted = original_muted
	V510Audio.bgm_muted = original_bgm_muted
	V510Audio.selected_bgm = original_track
	V510Audio.bgm_title_mode = original_mode
	audio.free()
	V510Audio.reload_custom_audio()
	var data: Dictionary = V57Roster.CHARACTERS[0]
	var png := tmp.path_join(data.id + ".png")
	for size in [12,18]:
		var img := Image.create(size, 10, false, Image.FORMAT_RGBA8)
		img.fill(Color.AQUA)
		check(img.save_png(png) == OK, "生成临时机师贴图")
		V57Roster.reload_custom_sprites(tmp)
		check(V57Roster.get_sprite(data).get_width() == size, "同名机师贴图热重载")
	check(DirAccess.remove_absolute(png) == OK, "清理临时机师贴图")
	check(V57Roster.reload_custom_sprites(tmp)[data.id] == data.sprite_path and V57Roster.get_sprite(data) != null, "机师回退到原贴图")
	V57Roster.reload_custom_sprites()
	for dir in [sfx,bgm,secondary]:
		check(DirAccess.remove_absolute(dir) == OK, "清理临时素材目录")

func fresh() -> void:
	lab.board = Circuit.new()
	lab.stored.clear()
	lab.rewards = 0
	lab.plan = lab.board.compile_plan()
	lab.reset_lab()
	lab.aim = Vector2.RIGHT
	lab.modify("play")

func test_board() -> void:
	var board = Circuit.new()
	check(not board.equip(false,0,"偏折") and not board.rotate_slot(0),"锁定枪械")
	check(not board.equip(true,0,"偏折") and not board.equip(false,4,"扇射"),"层间隔离")
	check(not board.equip(false,7,"加速"),"不能重复装备")
	check(board.equip(false,7,"命散") and board.rotate_slot(7),"命散允许转向")
	check(board.compile_plan().steps==["分裂","加速"] and board.compile_plan().armed and int(board.compile_plan().seek)==1,"顺序与属性分离")
	board.rotate_slot(1)
	check(board.compile_plan().steps==["分裂"] and board.compile_plan().idle==3,"跳过离线片段")
	board.rotate_slot(1)
	check(board.dirs[1]!=2,"不允许回到枪械")
	board = Circuit.new()
	board.dirs[2] = 2
	check(not board.valid_links(),"拒绝双向边")
	board = Circuit.new()
	board.dirs[3] = 2
	check(not board.valid_links(),"拒绝双输入")
	board = Circuit.new()
	board.equip(false,7,"重弹")
	board.equip(false,6,"偏折")
	board.dirs[6] = 3
	check(not board.valid_links(),"拒绝环路")
	board.equip(false,2,"")
	check(board.available("加速")==1,"卸下归还")

func frames(n: int) -> void:
	for i in n:
		lab.advance_weapon(1.0/60)
		lab.advance_shots(1.0/60)

func test_flight() -> void:
	fresh()
	lab.fire()
	lab.modify("slot:1")
	lab.modify("remove")
	check(lab.plan.steps.is_empty(),"断线")
	frames(11)
	check(lab.shots.size()==1 and lab.shots[0].v.length()==200,"慢速出膛")
	frames(1)
	check(lab.shots.size()==3 and lab.shots[1].index==1,"在途快照和分裂")
	for shot in lab.shots:
		check(is_equal_approx(shot.damage, 6.0 * 1.24), "分裂每支 6 点，保留发射时聚焦裂变 +24% 快照")
	frames(12)
	for shot in lab.shots:
		check(is_equal_approx(shot.v.length(),300) and shot.index==2,"分裂继承下游加速")
	frames(12)
	check(lab.shots.size()==3 and lab.shots[1].index==2 and int(lab.shots[1].seek)==1,"常驻索敌不占时序步")
	frames(54)
	check(lab.hits==3,"默认三发命中")
	fresh()
	lab.launch(lab.pilot,Vector2.RIGHT*200,{"steps":["重弹",{"op":"turn","degrees":20}]})
	frames(40)
	check(is_equal_approx(lab.shots[0].damage,18.0) and lab.shots[0].v.y>0,"重弹 +20% 增伤与试制 turn")
	fresh()
	# 将两侧副靶放在一级命散的新扇形射线上，确保破片确实发生二次命中。
	lab.targets[1] = lab.targets[0] + Vector2.from_angle(-0.52) * 120.0
	lab.targets[2] = lab.targets[0] + Vector2.from_angle(0.52) * 120.0
	lab.launch(lab.pilot,Vector2.RIGHT*200,{"armed":true})
	frames(100)
	check(lab.shots.size()==3 and lab.shots[0].source==0,"命散终点")
	frames(65)
	check(lab.hits == 3 and lab.shots.size() == 1 and not lab.shots[0].armed, "命散不递归")
	fresh()
	for i in (lab.CAP + 40):
		lab.launch(lab.pilot,Vector2.RIGHT*200,lab.plan)
	frames(21)
	check(lab.shots.size()==lab.CAP,"弹丸上限")

func test_rewards() -> void:
	fresh()
	for i in 5:
		lab.advance_weapon(0.5)
		lab.fire()
	frames(90)
	check(lab.destroyed==1 and lab.pickups.size()==1,"实际击破生成掉落")
	for i in 100:
		lab.collect_drops(1.0/60)
	check(lab.board.available("加速")==1 and lab.pickups.is_empty(),"拾取只结算一次")
	lab.modify("slot:1")
	lab.modify("part:加速")
	check(lab.board.grid.count("加速")==2 and lab.board.available("加速")==0,"两枚同类独立装配")
	lab.reset_lab()
	lab.fire()
	frames(40)
	check(is_equal_approx(lab.shots[0].v.length(),450),"两次加速叠乘")
	lab.modify("slot:3")
	lab.modify("part:加速")
	check(lab.board.grid.count("加速")==2,"禁止第三次占用")

func test_random() -> void:
	var board = Circuit.new()
	for n in 80:
		board.random_build(n%2==0)
		var allowed: bool = board.valid_links() and board.can_fire() and board.compile_plan().idle==0
		for key in board.owned:
			allowed = allowed and board.available(key)>=0
		allowed = allowed and not (board.gun.has("速射") and board.gun.has("慢射"))
		for i in board.gun.size():
			allowed = allowed and (board.gun[i]=="" or board.gun[i] in board.options(i))
		check(allowed,"随机装配始终合法")

func test_attributes() -> void:
	fresh()
	lab.board.equip(false,2,"延时")
	lab.board.equip(false,7,"命散")
	lab.modify("play")
	check(lab.plan.armed and int(lab.plan.seek)==1 and lab.plan.life==2.5 and lab.plan.steps==["分裂"],"出膛常驻属性（含索敌/延时/命散）不占时序")
	check(lab.plan.timing[7]==0 and lab.plan.timing[3]==0 and lab.plan.timing[1]==1,"时序与面板一致")
	lab.fire()
	frames(12)
	check(lab.shots.size()==3,"第 12 帧分裂")
	for b in lab.shots:
		check(b.armed and is_equal_approx(b.life,2.3) and is_equal_approx(b.remaining,460.0),"分裂继承属性、寿命和距离")
	lab.reset_lab()
	lab.pilot = Vector2(489,361)
	lab.fire()
	frames(4)
	check(lab.shots.size()==3 and lab.shots[0].source==0,"0.2 秒前命中也能触发末端命散")
	lab.board.rotate_slot(1)
	var off = lab.board.compile_plan()
	check(not off.armed and off.life==2.0,"离线属性不生效")

func test_life_range() -> void:
	fresh()
	lab.pilot = Vector2(75,180)
	lab.board.grid.fill("")
	lab.board.grid[0] = "枪械"
	lab.modify("play")
	lab.fire()
	frames(119)
	check(lab.shots.size()==1,"默认存活至 2 秒前")
	frames(1)
	check(lab.shots.is_empty(),"默认 2 秒终止")
	lab.modify("slot:1")
	lab.modify("part:延时")
	lab.fire()
	frames(149)
	check(lab.shots.size()==1,"延时存活至 2.5 秒前")
	frames(1)
	check(lab.shots.is_empty(),"延时后 2.5 秒终止")
	lab.board.owned["延时"] += 1
	lab.modify("slot:2")
	lab.modify("part:延时")
	check(lab.plan.life==3.0 and lab.plan.steps.is_empty(),"两枚延时叠加")
	lab.modify("remove")
	lab.modify("slot:1")
	lab.modify("part:重弹")
	check(is_equal_approx(lab.plan.reach,298.0),"重弹预览扣除 30 px")
	lab.fire()
	var shot = lab.shots[0]
	frames(12)
	check(is_equal_approx(shot.damage,18.0) and is_equal_approx(shot.v.length(),160.0),"重弹按时减速")
	frames(110)
	check(lab.shots.is_empty() and absf(shot.p.x-101-298)<0.01,"实际射程与预览一致")
	lab.board.owned["重弹"] += 1
	lab.modify("slot:2")
	lab.modify("part:重弹")
	lab.fire()
	shot = lab.shots[0]
	frames(120)
	check(is_equal_approx(shot.damage,21.0) and absf(shot.p.x-101-216.8)<0.01,"两枚重弹减速和距离叠加")

func test_power() -> void:
	fresh()
	lab.board.core = 2
	lab.board.equip(true,3,"扩容")
	lab.modify("open")
	lab.modify("slot:0")
	lab.modify("part:扇射")
	lab.modify("slot:1")
	lab.modify("part:收束")
	check(lab.board.power()==14 and lab.board.can_fire(),"两层合计恰好 14 W")
	lab.modify("part:并排")
	check(lab.board.gun[1]=="收束" and lab.board.available("并排")==1,"超限替换回滚")
	lab.modify("play")
	lab.modify("slot:7")
	lab.modify("part:重弹")
	check(lab.board.grid[7]=="" and lab.board.power()==14,"外层超限拒绝")
	lab.modify("power")
	lab.modify("part:重弹")
	check(lab.board.grid[7]=="重弹" and lab.board.power()==17,"无限模式可超预算")
	lab.modify("slot:6")
	lab.modify("part:重弹")
	check(lab.board.grid[6]=="","无限模式仍检查库存")
	lab.modify("power")
	lab.fire()
	check(lab.shots.is_empty() and not lab.board.can_fire(),"恢复正常供电后超载锁定")
	lab.modify("slot:7")
	lab.modify("remove")
	lab.fire()
	check(lab.shots.size()==3 and lab.board.can_fire(),"降至上限后恢复开火")

func test_gun() -> void:
	fresh()
	var panel = lab.get_node("CircuitPanel")
	lab.modify("open")
	lab.modify(panel.action_at(panel.core_box(1).get_center()))
	check(lab.board.limit()==24 and is_equal_approx(lab.plan.reload,2.4),"增压核心")
	lab.modify("core")
	check(lab.board.limit()==14 and is_equal_approx(lab.plan.reload,0.85),"轻量核心")
	lab.modify("core")
	lab.modify("slot:3")
	lab.modify("part:扩容")
	check(lab.plan.capacity==14 and lab.ammo==8,"扩容不白送备弹")
	lab.shortcut("upgrade",panel.cell(3))
	check(lab.plan.capacity==20 and lab.board.power()==12,"扩容升级")
	lab.modify("upgrade")
	lab.modify("power")
	lab.modify("slot:4")
	lab.modify("part:快换")
	lab.modify("slot:5")
	lab.modify("part:尾弹")
	check(not lab.plan.last and "最多安装 2 件" in lab.board.reason and is_equal_approx(lab.plan.reload,1.125),"弹匣限两件，拒绝第三件并保留快换")
	lab.board.owned["扩容"]+=1
	check(not lab.board.equip(true,4,"扩容") and lab.board.gun[4]=="快换","同款不能重复")
	check(not lab.board.equip(true,9,"速射"),"不能装错部位")
	lab.modify("slot:6")
	lab.modify("part:速射")
	lab.modify("slot:7")
	lab.modify("part:慢射")
	check(lab.board.gun[7]=="" and is_equal_approx(lab.plan.interval,0.344),"拒绝快慢叠加")
	lab.modify("slot:6")
	lab.modify("part:慢射")
	check(is_equal_approx(lab.plan.interval,0.559) and is_equal_approx(lab.plan.damage,23.0),"原槽可替换")
	lab.modify("slot:7")
	lab.modify("part:首击")
	lab.modify("slot:9")
	lab.modify("part:高速")
	lab.modify("play")
	lab.start_reload()
	lab.fire()
	check(lab.shots.is_empty(),"换弹时不能射击")
	lab.advance_weapon(1.2)
	lab.fire()
	lab.fire()
	check(lab.ammo==13 and lab.shots.size()==1 and is_equal_approx(lab.shots[0].damage,28.75 * 1.24) and lab.shots[0].v.length()==300,"聚焦裂变叠加首击、初速、冷却")
	lab.advance_weapon(0.8)
	check(lab.board.equip(true, 7, "") and lab.board.equip(true, 4, "尾弹"), "卸首击并用尾弹替换快换")
	lab.plan = lab.board.compile_plan()
	lab.ammo = 1
	lab.fire()
	check(is_equal_approx(lab.shots.back().damage,29.9 * 1.24) and lab.ammo==0 and lab.reload_left>0,"聚焦裂变叠加末发和自动装填")
	lab.advance_weapon(1.6)
	check(lab.ammo==14 and lab.reload_left==0,"换弹结束")
	lab.modify("open")
	lab.shortcut("remove",panel.cell(3))
	check(lab.plan.capacity==8 and lab.ammo==8 and lab.board.gun[3]=="","悬停快拆和裁剪容量")

func hold_beam(n: int) -> void:
	for i in n:
		lab.advance_weapon(1.0/60)
		lab.sustain_beam(1.0/60)

func plain_laser() -> void:
	fresh()
	lab.board.innate_laser = true
	lab.board.grid.fill("")
	lab.board.grid[0] = "枪械"
	lab.modify("play")

func test_beam() -> void:
	plain_laser()
	check(lab.plan.reach==300 and lab.plan.charge==1.2,"光头 250 px/s，基础射程 75%")
	hold_beam(36)
	check(absf(lab.beam.paths[0].points[-1].x-lab.pilot.x-150)<0.01,"从人物出发，0.6 秒推进 150 px")
	check(is_equal_approx(lab.beam_power,0.625) and is_equal_approx(lab.beam_width,5.75),"半蓄强度和束宽")
	hold_beam(264)
	check(lab.ammo==1 and lab.reload_left==0,"小弹匣持续至少 5 秒")
	hold_beam(12)
	check(lab.ammo==0 and lab.reload_left>0 and lab.beam.paths.is_empty(),"5.2 秒耗尽后装填")
	plain_laser()
	lab.targets = [Vector2(390,361),Vector2(330,361),Vector2(270,361)]
	hold_beam(36)
	check(lab.beam.paths[0].points[-1].x==246 and lab.hp[2]<75 and lab.hp[1]==75,"碰到最近靶机截断")
	var partial: float = lab.hp[2]
	hold_beam(36)
	check(lab.beam_power==1 and lab.beam_width==10 and lab.hp[2]<partial and lab.hp[1]==75,"受阻也能满蓄")
	partial = lab.hp[2]
	hold_beam(12)
	check(is_equal_approx(partial-lab.hp[2],6.0),"稳定每秒 30 点")
	lab.stop_beam()
	check(lab.beam.paths.is_empty() and lab.beam_ratio==0,"松开立即收束")
	hold_beam(33)
	check(lab.ammo==5,"松开保留上次零头耗弹")
	lab.board.equip(true,10,"穿透")
	lab.modify("play")
	hold_beam(72)
	check(lab.hp[1]<75 and lab.hp[0]==75,"激光只穿透一台")
	lab.board.innate_laser = false
	lab.modify("play")
	lab.reset_lab()
	lab.targets = [Vector2(430,361),Vector2(380,361),Vector2(340,361)]
	lab.fire()
	frames(60)
	check(lab.hp==[75.0,60.0,60.0],"实体弹穿透不重复结算")
	plain_laser()
	lab.board.equip(false,1,"索敌")
	lab.modify("play")
	lab.targets[0] = Vector2(430,285)
	hold_beam(1)
	var first_dir: Vector2 = lab.pilot.direction_to(lab.beam.paths[0].points[-1])
	check(first_dir.y < 0.0 and absf(first_dir.angle()) <= lab.beam.SEEK_SWEEP_RATE / 60.0 + 0.00001, "圈内侧靶首帧按扫射角速度牵引")
	hold_beam(64)
	var locked_tip: Vector2 = lab.beam.paths[-1].points[-1]
	check(int(lab.plan.seek)==2 and lab.plan.steps.is_empty() and lab.plan.timing[1]==0 and lab.hp[0]<75
		and absf(locked_tip.distance_to(lab.targets[0]) - 24.0) < 0.01, "常驻属性索敌激光平滑扫射锁定圈内目标")
	lab.targets[1] = Vector2(356,412)
	var before_tip: Vector2 = lab.beam.paths[-1].points[-1]
	hold_beam(1)
	var after_one: Vector2 = lab.beam.paths[-1].points[-1]
	check(lab.hp[1]==75 and after_one.y>before_tip.y,"切靶时激光平滑摆动而非一帧瞬移")
	hold_beam(14)
	check(lab.hp[1]<75,"快速扫射后精准命中新目标")
	plain_laser()
	lab.board.equip(false,1,"减速")
	lab.modify("play")
	check(is_equal_approx(lab.plan.reach,219),"减速保留前 30 px，仅缩短余下 270 px")
	hold_beam(36)
	check(absf(lab.beam.paths[-1].points[-1].x-lab.pilot.x-114.0)<0.2,"经过减速后光头实时放慢，不再先伸长再缩水")
	lab.board.equip(false,1,"偏折")
	lab.board.equip(false,2,"减速")
	lab.modify("play")
	check(is_equal_approx(lab.plan.reach,219),"偏折常驻，不延迟减速")
	plain_laser()
	lab.board.equip(false,1,"重弹")
	lab.modify("play")
	check(lab.plan.stages[0].length==30 and is_equal_approx(lab.plan.reach,216),"重弹仅缩短后段，额外扣 30 px")
	hold_beam(72)
	check(is_equal_approx(lab.beam.paths[-1].points[-1].x,415),"实际缩短与预览一致")
	plain_laser()
	lab.board.equip(false,1,"分裂")
	lab.modify("play")
	hold_beam(7)
	check(lab.beam.paths.size()==1,"到达分裂节点前保持单束")
	hold_beam(1)
	check(lab.beam.paths.size()==4 and is_equal_approx(lab.beam.paths[0].points[-1].x,229) and is_equal_approx(lab.beam.paths[1].scale,6.0/15),"经过 30 px 棱镜开始分三束")
	hold_beam(12)
	var center_len: float = lab.beam.paths[1].points[0].distance_to(lab.beam.paths[1].points[-1])
	var side_len: float = lab.beam.paths[2].points[0].distance_to(lab.beam.paths[2].points[-1])
	check(center_len<200 and side_len<200 and absf(side_len/center_len-1.3)<0.02,"分裂支路动态推进且为 1.3 倍速射")
	hold_beam(52)
	check(is_equal_approx(lab.beam.paths[1].points[-1].x,499),"满蓄时三支全部延展到位")
	plain_laser()
	lab.board.equip(false,1,"爆炸")
	lab.board.equip(false,2,"命散")
	lab.modify("play")
	lab.targets = [Vector2(300,361),Vector2(300,430),Vector2(461,361)]
	hold_beam(71)
	check(lab.hp[1]==75 and lab.shots.is_empty(),"预热不触发爆炸和命散")
	hold_beam(1)
	check(lab.shots.size()==3 and lab.shots[0].shard and is_equal_approx(lab.shots[0].v.length(),300.0) and is_equal_approx(lab.hp[1],72.03) and lab.hp[2]==75,"满蓄触发邻近溅射和高速光碎命散")
	hold_beam(26)
	check(lab.shots.size()==3,"命中效果限频")
	hold_beam(1)
	check(lab.shots.size()==6,"0.45 秒再触发")
	# 激光多分支智能分靶：分裂 → 索敌 自动将三支光束分配给三个不同目标
	plain_laser()
	lab.board.equip(false,1,"分裂")
	lab.board.equip(false,2,"索敌")
	lab.modify("play")
	lab.targets = [Vector2(420,255),Vector2(435,361),Vector2(420,467)]
	hold_beam(72)
	check(lab.hp[0]<75 and lab.hp[1]<75 and lab.hp[2]<75,"分裂→索敌三支光束智能分锁三个目标")
	# 激光模块节点标记校验（偏折/加速/重弹）
	plain_laser()
	lab.board.equip(false,1,"偏折")
	lab.board.equip(false,2,"加速")
	lab.board.equip(false,3,"重弹")
	lab.modify("play")
	hold_beam(72)
	var kinds := []
	for pth in lab.beam.paths:
		if pth.node_kind != "":
			kinds.append(pth.node_kind)
	check("turn" not in kinds and "speed_up" in kinds and "heavy" in kinds,"光束路径准确标记每个生效模块节点")
	# 平行红蓝激光（默认不自动融合）+ 反弹后合成超强紫光 (+35%) + 装「收束」直接出膛融合并继承下游分裂
	plain_laser()
	var fuse_spec := {"name":"紫光","watts":6,"steps":[{"op":"trail","tone":"dual"},{"op":"fusion","contact":"cross","scope":"pair","gain":1.5,"range_scale":3},{"op":"wait"}]}
	lab.board.install(1,fuse_spec)
	lab.modify("play")
	hold_beam(72)
	check(lab.beam.fused_events.is_empty(),"未装「收束」且直射平行红蓝光不自动合成紫光")
	# 斜射弹墙：红蓝平行光反弹后交叉合成「超强紫光」(super_fused == true)
	lab.reset_lab()
	lab.aim = Vector2(0.80, -0.60).normalized()
	hold_beam(72)
	var bank_scale: float = float(lab.beam.fused_events[0].scale) if not lab.beam.fused_events.is_empty() else 0.0
	var bank_super: bool = (not lab.beam.fused_events.is_empty()) and bool(lab.beam.fused_events[0].get("super_fused", false))
	check(bank_super and bank_scale > 0.0,"平行红蓝光经墙面反弹后交叉合成更强力的反弹超强紫光")
	# 装「收束」：直射出膛汇聚直融紫光并完整继承下游分裂芯片
	lab.aim = Vector2.RIGHT
	lab.board.equip(false,2,"分裂")
	lab.board.equip(true,0,"收束")
	lab.modify("play")
	lab.reset_lab()
	hold_beam(72)
	var focused_scale: float = float(lab.beam.fused_events[0].scale) if not lab.beam.fused_events.is_empty() else 99.0
	var focused_super: bool = (not lab.beam.fused_events.is_empty()) and bool(lab.beam.fused_events[0].get("super_fused", false))
	var purple_split := false
	for pth in lab.beam.paths:
		if pth.tone == "purple" and pth.split:
			purple_split = true
	check(not lab.beam.fused_events.is_empty() and not focused_super and bank_scale > focused_scale * 1.30,"装「收束」可出膛直接融合，且反弹合成紫光威力明显更强（+35%）")
	check(purple_split,"收束融合先于分裂发生时，紫光束完整继承下游分裂芯片")
	fresh()
	lab.targets[1] = Vector2(548,294)
	lab.strike(0,lab.targets[0],Vector2.RIGHT,15,false,1)
	check(is_equal_approx(lab.hp[0],56.7) and is_equal_approx(lab.hp[1],71.7) and lab.hp[2]==75.0,"实体弹爆炸 22% 平衡溅射")
	fresh()
	lab.modify("slot:1")
	lab.modify("upgrade")
	lab.fire()
	frames(12)
	check(lab.shots.size()==3 and is_equal_approx(lab.shots[0].damage,7.0 * 1.24) and is_equal_approx(lab.shots[2].damage,7.0 * 1.24) and lab.board.power()==10,"升级分裂、聚焦裂变与功耗")
	var panel = lab.get_node("CircuitPanel")
	lab.modify(panel.action_at(lab.weapon_button(1).get_center()))
	check(lab.board.model==1 and lab.plan.laser and lab.ammo==12 and lab.plan.speed==240 and lab.plan.damage==12,"星弧激光模式独立属性")
	hold_beam(39)
	lab.switch_weapon(0)
	check(lab.ammo==7 and lab.plan.steps[0]=="分裂Ⅱ" and lab.beam.paths.is_empty(),"切换模式保留弹药与改装")
	lab.switch_weapon(1)
	check(lab.ammo==11 and lab.plan.blast==1,"星弧弹药独立")
	check(panel.action_at(panel.shelf(8).get_center())=="fpart:爆炸","爆炸与电力按钮独立（12 模块 6×2 货架）")

func test_tracking() -> void:
	fresh()
	var panel = lab.get_node("CircuitPanel")
	lab.shortcut("upgrade",panel.cell(3))
	check(int(lab.plan.seek)==2 and lab.plan.timing[3]==0 and lab.board.power()==11,"升级常驻索敌为索敌Ⅱ")
	lab.shortcut("upgrade",panel.cell(2))
	check(lab.plan.steps[1]=="加速Ⅱ" and lab.plan.reach==720 and lab.board.power()==12,"升级加速")
	lab.shortcut("remove",panel.cell(2))
	check(not lab.board.upgraded(false,2) and lab.board.power()==9,"拆卸退还额外功耗")
	for level in [1, 2]:
		lab.reset_lab()
		var spec: Dictionary = {"steps": ["索敌Ⅱ" if level == 2 else "索敌"]}
		lab.launch(lab.pilot,Vector2.RIGHT*200,spec)
		frames(12)
		var b: Dictionary = lab.shots[0]
		check(b.seek == level and b.tracking == (level == 2), "定时索敌生效后保留对应等级 %d" % level)
		lab.targets[1] = Vector2(230,240)
		frames(1)
		check(b.homing_active and b.v.y < 0 and b.v.y > -55 and b.v.x > 0, "索敌 %d 级切靶首帧限速转向" % level)
		frames(3)
		check((b.v.y < -100) == (level == 2), "切靶四帧后Ⅱ级比Ⅰ级更快收口")
		frames(45)
		check(lab.hp[1] < 75, "定时索敌 %d 级持续牵引命中新靶" % level)

func test_v46_proximity_homing() -> void:
	check(Circuit.SEEK_RANGE_T1 == 220.0 and Circuit.SEEK_RANGE_T2 == 340.0, "Ⅰ / Ⅱ 级感知半径为 220 / 340px")
	var dt: float = 1.0 / 60.0
	var velocity: Vector2 = Vector2.RIGHT * 200.0
	for level in [1, 2]:
		fresh()
		lab.board.clear_layer(false)
		lab.board.equip(false, 1, "偏折")
		lab.board.equip(false, 2, "索敌")
		if level == 2:
			lab.board.upgrade(false, 2)
		lab.modify("play")
		var muzzle: Vector2 = lab.pilot + Vector2.RIGHT * 26.0
		lab.targets[0] = muzzle + Vector2.from_angle(-0.4) * 420.0
		lab.hp = [75.0, 0.0, 0.0]
		lab.fire()
		var shot: Dictionary = lab.shots[0]
		check(shot.seek == level and shot.v == velocity and not shot.homing_active and shot.homing_target_pos == Vector2.ZERO, "索敌 %d 级原向出膛" % level)
		frames(16)
		check(shot.index == 0 and shot.v == velocity and shot.p.y == muzzle.y and not shot.homing_active and shot.homing_strength == 0.0,
			"420px 外靶尚未入圈，索敌 %d 级经过偏折仍直飞" % level)

	# 斜距恰为 300px。以每帧推进前的弹心为准，逐帧核对入圈时刻。
	fresh()
	var target: Vector2 = lab.pilot + Vector2(240, -180)
	lab.targets[0] = target
	lab.launch(lab.pilot, velocity, {"seek": 1})
	var b: Dictionary = lab.shots[0]
	var straight: bool = true
	for _i in 60:
		if b.p.distance_to(target) <= 220.0:
			break
		frames(1)
		straight = straight and not b.homing_active and b.v == velocity
	var entry_dist: float = b.p.distance_to(target)
	check(straight and entry_dist <= 220.0 and entry_dist > 216.0, "Ⅰ级实弹接近 300px 侧前方靶时保持直飞直到入圈")
	frames(1)
	check(b.homing_active and b.homing_target_pos == target and is_equal_approx(b.homing_strength, 1.0 - entry_dist / 220.0)
		and b.v.y < 0.0 and b.v.y > -12.0, "入圈首帧轻微拉弧并写入目标与接近度")
	frames(10)
	check(b.v.y < -100.0 and is_equal_approx(b.v.length(), 200.0), "Ⅰ级持续拉弧且保持原速")
	frames(65)
	check(lab.hits == 1 and lab.hp[0] < 75 and lab.shots.is_empty(), "半路入圈的实弹弯折命中侧靶")

	for level in [1, 2]:
		var probe: Dictionary = {"p": lab.pilot, "v": velocity, "seen": [], "seek": level}
		lab.targets[0] = probe.p + Vector2(224, -168)
		lab.steer_toward_target(probe, dt)
		check(probe.homing_active == (level == 2) and (probe.v.y < 0.0) == (level == 2), "280px 侧靶仅在Ⅱ级范围内，当前 %d 级" % level)
		var radius: float = 340.0 if level == 2 else 220.0
		probe.p = Vector2(200, 200)
		lab.targets[0] = probe.p + Vector2.DOWN * radius
		probe.v = velocity
		lab.steer_toward_target(probe, dt)
		var edge_rate: float = probe.v.angle() / dt
		check(probe.homing_active and is_equal_approx(edge_rate, 6.0 if level == 2 else 3.2), "%d 级边界包含等号且角速度符合外缘值" % level)
		lab.targets[0] = probe.p + Vector2.DOWN * (radius * 0.5)
		probe.v = velocity
		lab.steer_toward_target(probe, dt)
		var mid_rate: float = probe.v.angle() / dt
		var expected_rate: float = 10.41471 if level == 2 else 5.67144
		check(mid_rate > edge_rate and absf(mid_rate - expected_rate) < 0.001 and is_equal_approx(probe.homing_strength, 0.5),
			"%d 级半径减半后转向吸力按幂曲线增强" % level)
		lab.targets[0] = probe.p + Vector2.RIGHT * (radius + 0.1)
		var previous: Vector2 = probe.v
		lab.steer_toward_target(probe, dt)
		check(not probe.homing_active and probe.homing_strength == 0.0 and probe.v == previous, "%d 级离圈清空牵引并沿切线直飞" % level)

	lab.targets[0] = lab.pilot + Vector2.LEFT * 100.0
	lab.launch(lab.pilot, velocity, {"seek": 2})
	var reverse: Dictionary = lab.shots[0]
	check(reverse.v == velocity and not reverse.homing_active, "背后有近靶时Ⅱ级实弹也沿原方向出膛")
	frames(1)
	check(reverse.homing_active and reverse.v.x > 0 and absf(reverse.v.angle()) <= 16.5 * dt, "背后近靶首帧只能限速牵引，不能掉头")
	lab.reset_lab()

	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	root.add_child(arena)
	arena.phase = "combat"
	var pos: Vector2 = Vector2(500, 350)
	arena.props = [{"id": -1, "hp": 10, "p": pos + Vector2.UP * 280.0}]
	arena.enemies = [{"id": 1, "hp": 10, "p": pos + Vector2.DOWN * 90.0}]
	arena.launch(pos, velocity, {"seek": 1, "steps": [{"op": "seek"}]})
	var round_b: Dictionary = arena.shots[0]
	arena.steer_toward_target(round_b, dt)
	check(round_b.homing_target_pos == arena.enemies[0].p and round_b.v.y > 0, "圈外道具不能抢占圈内敌机")
	arena.process_chip(round_b)
	check(round_b.seek == 2 and round_b.tracking and round_b.homing_target_pos == arena.props[0].p and round_b.v.y < 0 and round_b.v.x > 0,
		"试制 seek 立即升级Ⅱ级并限速拉向圈内优先道具")
	round_b.seen.append(-1)
	arena.enemies[0].hp = 0
	arena.steer_toward_target(round_b, dt)
	check(not round_b.homing_active and not arena.has_live_homing_target(round_b), "已穿透道具和阵亡敌机均不再参与锁定或阻止偏折")
	arena.free()
	test_v46_beam_pull()

func test_v46_beam_pull() -> void:
	var board: Circuit = Circuit.new(1, 1)
	board.clear_layer(false)
	board.equip(false, 1, "偏折")
	board.equip(false, 2, "加速")
	board.equip(false, 3, "索敌")
	board.equip(true, 10, "高速")
	var plan: Dictionary = board.compile_plan()
	var beam: RefCounted = preload("res://scripts/beam.gd").new()
	var area: Rect2 = Rect2(26, 66, 1228, 628)
	var origin: Vector2 = Vector2(480, 360)
	var behind: Vector2 = origin + Vector2.LEFT * 420.0
	beam.trace(plan, origin, Vector2.RIGHT, 2.0, [behind], [100.0], area, true)
	var straight: bool = true
	var previous: Vector2 = origin
	for path in beam.paths:
		for point in path.points:
			straight = straight and point.y == origin.y and point.x >= previous.x
			previous = point
	check(plan.seek == 2 and straight and is_equal_approx(previous.x - origin.x, plan.reach) and beam.pull_links.is_empty(),
		"星织激光背向远靶时全程直射，偏折不打偏且无牵引锚点")
	var target: Vector2 = origin + Vector2(610, -220)
	for _i in 12:
		beam.trace(plan, origin, Vector2.RIGHT, 2.0, [behind, target], [100.0, 100.0], area, false, 1.0 / 60.0, [], [], 1)
	check(beam.contacts.size() == 1 and beam.contacts[0].target == 1 and beam.pull_links.size() == 1,
		"激光越过圈外优先道具，半路入圈弯折命中并记录唯一锚点")
	if beam.pull_links.size() == 1:
		var link: Dictionary = beam.pull_links[0]
		var anchor: Vector2 = link.from
		var dist: float = anchor.distance_to(target)
		check(anchor.x > origin.x + 340.0 and anchor.y == origin.y and dist <= 340.0 and (anchor - Vector2.RIGHT * 14.0).distance_to(target) > 340.0,
			"星织光头在首个进入 340px 的步进点开始牵引")
		check(link.to == target and link.branch_id == 1 and link.tone == "" and is_equal_approx(link.strength, 1.0 - dist / 340.0),
			"牵引锚点记录正确的终点、分支、色调与接近度")
		var points: PackedVector2Array = beam.paths[-1].points
		var idx: int = points.find(anchor)
		check(idx > 0 and idx + 1 < points.size() and points[idx - 1].y == origin.y and points[idx + 1].y < origin.y,
			"入圈前的直线段和入圈后的首段弯折在锚点衔接")
	beam.trace(plan, origin, Vector2.RIGHT, 2.0, [behind], [100.0], area)
	check(beam.pull_links.is_empty(), "重新追迹后无残留牵引锚点")

	# 定时节点后的 280px 侧靶只在Ⅱ级感知圈内。
	plan.seek = 0
	plan.stages = [{"length": 14.0, "chip": "索敌"}, {"length": 14.0, "chip": ""}]
	var side: Vector2 = origin + Vector2(14, -280)
	beam.trace(plan, origin, Vector2.RIGHT, 2.0, [side], [100.0], area, true)
	check(beam.pull_links.is_empty() and beam.paths[-1].points[-1].y == origin.y, "定时Ⅰ级激光不锁 280px 侧靶")
	plan.stages[0].chip = "索敌Ⅱ"
	beam.trace(plan, origin, Vector2.RIGHT, 2.0, [side], [100.0], area, true)
	check(beam.pull_links.size() == 1 and beam.paths[-1].points[-1].y < origin.y, "定时Ⅱ级激光在节点后立即牵引")
	beam.reset()
	check(beam.pull_links.is_empty(), "收束重置清除牵引锚点")

	# 固定侧靶方向，取半径中点，直接从光路首段量取曲率（弧度 / px）。
	plan.stages = [{"length": 14.0, "chip": ""}]
	for level in [1, 2]:
		plan.seek = level
		var half_range: float = 170.0 if level == 2 else 110.0
		var expected_curve: float = 0.094244 if level == 2 else 0.070670
		beam.trace(plan, origin, Vector2.RIGHT, 2.0, [origin + Vector2.UP * half_range], [100.0], area, true)
		var delta: Vector2 = beam.paths[0].points[1] - origin
		check(absf(-delta.angle() / delta.length() - expected_curve) < 0.00001, "%d 级激光半径中点曲率符合幂曲线" % level)

	# 首帧扫射角有限，背向的圈边目标在第一步后即脱离感知圈。
	plan.seek = 2
	plan.stages[0].length = 42.0
	beam.trace(plan, origin, Vector2.RIGHT, 2.0, [origin + Vector2(-330, -10)], [100.0], area)
	var path_pts: PackedVector2Array = beam.paths[0].points
	check(beam.pull_links.size() == 1 and int(beam.claimed_targets.get(0, -1)) == 0
		and path_pts.size() == 2 and path_pts[-1].is_equal_approx(origin + Vector2.RIGHT.rotated(-beam.SEEK_SWEEP_RATE / 60.0) * 42.0),
		"光头离圈释放已有锁定和分靶占用，沿切线直射并合并共线顶点")

	# 主束已锁定后分裂，中央束沿用原 ID，两个侧枝各自建立锚点。
	plan.stages = [{"length": 28.0, "chip": "分裂"}, {"length": 100.0, "chip": ""}]
	beam.trace(plan, origin, Vector2.RIGHT, 2.0, [origin + Vector2(200, 20)], [100.0], area, true)
	var ids: Array = []
	for link in beam.pull_links:
		ids.append(link.branch_id)
	ids.sort()
	check(ids == [1, 2, 3], "分裂后同一分支只留一个牵引锚点")
	var cut: Vector2 = beam.raw_paths[0].points[1]
	beam.truncate_branch(1, 0, 0, cut, beam.raw_paths[0].times[1])
	check(beam.pull_links.is_empty(), "融合裁剪清除主束及被裁剪子分支的全部牵引锚点")

func _v47_board(part: String, copies: int, laser := false) -> Circuit:
	var board: Circuit = Circuit.new(0, int(laser))
	board.clear_layer(false)
	board.owned[part] = 3
	for slot in range(1, copies + 1):
		board.equip(false, slot, part)
	return board

func test_v47_multi_stack() -> void:
	var names: Array = ["超音穿刺", "相位回旋", "泰坦重锤", "蓄势增幅", "时滞重击", "磁暴锁链",
		"永动跳弹", "裂盾重穿", "核融爆心", "星爆破片", "裂变超频", "高压感电",
		"绝对零度", "烈焰炼狱", "猩红虹吸", "奇点坍缩"]
	check(Circuit.GUN_PARTS.size() == 12 and Circuit.GUN_PARTS.all(func(p): return Circuit.module_collect_cap(p) == 1),
		"12 款枪械件库存均上限 1")
	check(Circuit.FLIGHT_PARTS.size() == 16 and Circuit.STACK_MASTERIES.size() == 16, "16 款弹道芯片均有专精")
	for i in Circuit.FLIGHT_PARTS.size():
		var part: String = Circuit.FLIGHT_PARTS[i]
		check(Circuit.module_collect_cap(part) == 3 and not Circuit.is_non_stackable_flight(part)
			and Circuit.PREDICT_MAX_COPY[part] == 2, part + "可收集 3 枚、预测最多 2 枚")
		var board: Circuit = _v47_board(part, 3)
		var full: Dictionary = board.compile_plan()
		check(full.stack_counts.get(part) == 3 and full.masteries.size() == 1 and full.masteries[0].part == part
			and full.masteries[0].name == names[i] and full.masteries[0].color is Color
			and not full.masteries[0].short.is_empty(), part + "三枚连通生成唯一专精")
		board.grid[2] = ""
		var broken: Dictionary = board.compile_plan()
		check(broken.stack_counts.get(part) == 1 and broken.masteries.is_empty(), part + "断路后清除专精")
	for part in ["索敌", "命散"]:
		var s1: float = _v47_board(part, 1).evaluate_build_score()
		var s2: float = _v47_board(part, 2).evaluate_build_score()
		var s3: float = _v47_board(part, 3).evaluate_build_score()
		check(s3 > s2 and s2 > s1 and s3 - s2 < s2 - s1, part + "堆叠评分递增且边际收益递减")
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	root.add_child(arena)
	arena.setup_run(0, 1, 4700)
	arena.phase = "combat"
	arena.props.clear()
	arena.obstacles.clear()
	arena.mirrors.clear()
	arena.enemies.clear()
	arena.pilot = Vector2(150, 350)
	fresh()
	_test_v47_seek(arena)
	_test_v47_shards(arena)
	_test_v47_control(arena)
	_test_v47_bonuses(arena)
	_test_v47_combined_beam(arena)
	arena.free()
	fresh()

func _test_v47_seek(arena: Node2D) -> void:
	var origin: Vector2 = Vector2(350, 350)
	var velocity: Vector2 = Vector2.RIGHT * 200.0
	for level in [1, 2, 3]:
		var plan: Dictionary = _v47_board("索敌", level).compile_plan()
		var mult: float = [1.0, 1.12, 1.24][level - 1]
		check(plan.seek == level and Circuit.seek_range(level) == [220.0, 340.0, 460.0][level - 1]
			and Circuit.seek_damage_mult(level) == mult, "索敌 %d 阶半径与倍率" % level)
		lab.reset_lab()
		lab.targets[0] = origin + Vector2(25, 0)
		lab.launch(origin, velocity, plan, 10.0)
		frames(1)
		check(is_equal_approx(lab.hp[0], 75.0 - 10.0 * mult), "索敌 %d 阶锁定实弹伤害" % level)
	var upgraded: Circuit = _v47_board("索敌", 1)
	check(upgraded.upgrade(false, 1) and upgraded.compile_plan().seek == 2, "实弹单枚索敌Ⅱ折算二阶")
	upgraded.equip(false, 2, "索敌")
	var combo: Dictionary = upgraded.compile_plan()
	check(combo.seek == 3 and combo.stack_counts["索敌"] == 2 and combo.masteries[0].name == "磁暴锁链",
		"两枚含升级触发磁暴锁链，枚数保持 2")
	check(Circuit.shot_seek_level({"tracking": true, "seek": 1}) == 2
		and Circuit.shot_seek_level({"tracking": true, "seek": 4}) == 3, "tracking 保底二阶、封顶三阶")
	var probe: Dictionary = {"v": velocity}
	Circuit.steer_shot(probe, Circuit.homing_hit(origin, origin + Vector2.UP * 230), 3, 0.01)
	check(is_equal_approx(-probe.v.angle() / 0.01, lerpf(8.5, 22.0, pow(0.5, 1.15))), "三阶实弹牵引角速度")
	var target: Vector2 = origin + Vector2(4, 200)
	arena.enemies = [arena.make_enemy("scout", origin + Vector2(25, 0)), arena.make_enemy("scout", target)]
	combo.pierce = 1
	arena.launch(origin, velocity, combo, 10.0)
	var shot: Dictionary = arena.shots[0]
	var hp0: float = arena.enemies[0].hp
	arena.advance_shots(0.02)
	check(shot.pierce == 0 and shot.seen.size() == 1 and shot.v.is_equal_approx(Vector2.DOWN * 200.0)
		and shot.homing_target_pos == target and is_equal_approx(hp0 - arena.enemies[0].hp, 12.4), "穿透当帧转锁侧方次靶")
	arena.shots.clear()
	arena.enemies.clear()
	lab.reset_lab()
	lab.targets = [origin + Vector2(25, 0), target, origin + Vector2(480, 0)]
	lab.launch(origin, velocity, combo, 10.0)
	shot = lab.shots[0]
	lab.advance_shots(0.02)
	check(shot.v.is_equal_approx(Vector2.DOWN * 200.0) and shot.homing_active, "靶场穿透当帧转锁")
	lab.hp[1] = 0.0
	lab.retarget(shot)
	check(not shot.homing_active and shot.v.is_equal_approx(Vector2.DOWN * 200.0), "转锁跳过阵亡、已命中及 460px 以外目标")
	lab.shots.clear()
	var beam: RefCounted = preload("res://scripts/beam.gd").new()
	for n in [1, 2]:
		var laser: Dictionary = _v47_board("索敌", n, true).compile_plan()
		check(laser.seek == n + 1 and laser.masteries.size() == n - 1, "星织 %d 枚索敌额外提升一阶" % n)
		beam.trace(laser, origin, Vector2.RIGHT, 2.0, [origin + Vector2.UP * 400], [75], arena.FIELD, true)
		check(beam.pull_links.size() == n - 1 and (n == 1 or beam.pull_links[0].seek_level == 3),
			"星织 %d 枚索敌对 400px 侧靶牵引元数据" % n)
		laser.pierce = 1
		beam.reset()
		var pts: Array = [origin + Vector2(80, 0), origin + Vector2(62, 128)]
		beam.trace(laser, origin, Vector2.RIGHT, 2.0, pts, [75, 75], arena.FIELD)
		check(not beam.contacts.is_empty() and is_equal_approx(beam.contacts[0].scale, 1.12 if n == 1 else 1.24),
			"星织锁定增伤 %d 阶" % laser.seek)
		if n == 2:
			check(beam.contacts.size() == 2 and beam.contacts[1].target == 1, "磁暴锁链激光穿透首帧折向侧靶")
			laser.stages = [{"length": 5.0, "chip": ""}]
			beam.trace(laser, origin, Vector2.RIGHT, 2.0, [origin + Vector2.UP * 230], [75], arena.FIELD, true)
			var delta: Vector2 = beam.paths[0].points[1] - origin
			check(absf(-delta.angle() / 5.0 - lerpf(0.042, 0.215, pow(0.5, 1.15))) < 0.00001, "三阶激光半径中点曲率")

func _test_v47_shards(arena: Node2D) -> void:
	var pos: Vector2 = Vector2(440, 350)
	for level in [1, 2, 3]:
		var spec: Dictionary = _v47_board("命散", level).compile_plan()
		spec.seek = 1
		spec.chain_lightning = 2
		var angles: Array = [-0.52, 0.0, 0.52] if level == 1 else [-0.85, -0.42, 0.0, 0.42, 0.85]
		if level == 3:
			angles.clear()
			for k in 7:
				angles.append(k * TAU / 7.0)
		var ratio: float = [0.45, 0.48, 0.50][level - 1]
		arena.enemies = [arena.make_enemy("scout", pos)]
		lab.reset_lab()
		lab.targets[0] = pos
		for scene in [arena, lab]:
			scene.shots.clear()
			scene.launch(pos - Vector2(23, 0), Vector2.RIGHT * 200, spec, 10.0)
			scene.advance_shots(0.01)
			var ok: bool = spec.armed and spec.armed_level == level and scene.shots.size() == angles.size()
			for k in mini(scene.shots.size(), angles.size()):
				var shard: Dictionary = scene.shots[k]
				ok = ok and shard.v.normalized().is_equal_approx(Vector2.from_angle(angles[k])) \
					and is_equal_approx(shard.damage, ratio * 10.0) and shard.seek == int(level > 1) \
					and shard.chain_lightning == int(level > 1) and shard.blast == int(level == 3) \
					and not shard.armed and shard.armed_level == 0
			check(ok, "%s命散 %d 阶数量、方向、倍率、继承与递归保护" % ["靶场" if scene == lab else "战役", level])
			scene.shots.clear()
	arena.enemies.clear()
	# 真实满蓄激光触发后，让一枚星爆破片撞上第二靶，不能生成下一代。
	plain_laser()
	lab.board = _v47_board("命散", 3, true)
	lab.plan = lab.board.compile_plan()
	lab.targets = [lab.pilot + Vector2(80, 0), lab.pilot + Vector2(140, 0), Vector2(720, 250)]
	hold_beam(72)
	check(lab.shots.size() == 7 and lab.shots[0].shard and lab.shots[0].v.length() == 300.0, "满蓄激光产生 7 枚高速破片")
	frames(9)
	check(lab.hp[1] < 75.0 and lab.shots.size() == 6 and not lab.bursts.is_empty(), "星爆破片命中产生小溅射且无递归")

func _test_v47_control(arena: Node2D) -> void:
	var pos: Vector2 = Vector2(600, 350)
	var velocity: Vector2 = Vector2.RIGHT * 200.0
	for level in [2, 3]:
		var slow: Dictionary = _v47_board("减速", level).compile_plan()
		var e: Dictionary = arena.make_enemy("bastion", pos)
		e.fire_cd = 2.0
		var normal: Dictionary = e.duplicate()
		arena.enemies = [e]
		arena.launch(pos, velocity, slow, 10.0)
		arena.advance_shots(0.01)
		var mult: float = 0.60 if level == 3 else 0.75
		check(e.slow_t == (2.2 if level == 3 else 1.6) and e.slow_mult == mult
			and is_equal_approx(normal.hp - e.hp, 10.0), "减速 %d 阶首次命中施加迟缓" % level)
		arena.launch(pos, velocity, slow, 10.0)
		arena.advance_shots(0.01)
		check(is_equal_approx(normal.hp - e.hp, 22.5 if level == 3 else 20.0), "减速 %d 阶对已迟缓目标伤害" % level)
		arena.enemies.append(normal)
		arena.advance_enemies(0.1)
		check(absf(pos.distance_to(e.p) - pos.distance_to(normal.p) * mult) < 0.001
			and is_equal_approx(2.0 - e.fire_cd, (2.0 - normal.fire_cd) * mult), "减速 %d 阶降低实测位移与开火频率" % level)
		e.slow_t = 0.01
		arena.advance_enemies(0.02)
		check(e.slow_t == 0.0 and e.slow_mult == 1.0, "减速 %d 阶迟缓到期恢复" % level)
	var turn: Dictionary = _v47_board("偏折", 3).compile_plan()
	var target: Dictionary = arena.make_enemy("scout", pos - Vector2(52, 0))
	arena.enemies = [target]
	arena.launch(pos, velocity, turn, 10.0)
	var b: Dictionary = arena.shots[0]
	b.life = 0.01
	b.seen.append(target.id)
	arena.advance_shots(0.02)
	check(b.boomerang_done and b.seen.is_empty() and b.v == -velocity and b.life == 0.55 and b.remaining == 180.0,
		"三偏折寿命终点只折返一次并重置射程与命中记录")
	arena.advance_shots(0.18)
	check(is_equal_approx(target.hp, target.max_hp - 12.6) and arena.shots.is_empty(), "折返弹命中身后敌机并消耗")
	arena.launch(target.p, velocity, turn, 10.0)
	arena.advance_shots(0.01)
	check(arena.shots.is_empty(), "三偏折碰撞销毁不触发折返")
	arena.enemies.clear()
	lab.reset_lab()
	lab.hp.fill(0.0)
	lab.launch(pos, velocity, turn, 10.0)
	b = lab.shots[0]
	check(not b.turned and is_equal_approx(Circuit.shot_impact_damage(b), 12.6), "三偏折直射常驻 26% 增伤")
	b.remaining = 1.0
	lab.advance_shots(0.01)
	check(b.boomerang_done and b.v.x < 0.0, "靶场射程耗尽也可折返")
	frames(35)
	check(lab.shots.is_empty(), "折返到期不再折返")
	var laser: Dictionary = _v47_board("偏折", 3, true).compile_plan()
	check(is_equal_approx(laser.dps, 30.0 * 1.26), "三偏折光束增伤 26%")

func _test_v47_bonuses(arena: Node2D) -> void:
	var pos: Vector2 = Vector2(510, 350)
	var velocity: Vector2 = Vector2.RIGHT * 200.0
	var blast: Dictionary = _v47_board("爆炸", 3).compile_plan()
	arena.plan = blast
	var e: Dictionary = arena.make_enemy("scout", pos)
	var near: Dictionary = arena.make_enemy("scout", pos + Vector2(arena.BLAST_RADIUS * 1.25 + e.radius, 0))
	var far: Dictionary = arena.make_enemy("scout", near.p + Vector2.RIGHT)
	arena.enemies = [e, near, far]
	arena.on_hit(0, Vector2.RIGHT, 10.0, false, 2)
	check(near.hp == near.max_hp, "两枚爆炸维持基础半径")
	arena.launch(pos, velocity, blast, 10.0)
	arena.advance_shots(0.01)
	check(near.hp < near.max_hp and far.hp == far.max_hp, "核融爆心溅射半径边界 ×1.25")
	for n in [2, 3]:
		var ap: Circuit = _v47_board("穿甲", n)
		if n == 2:
			ap.upgrade(false, 1)
		var spec: Dictionary = ap.compile_plan()
		e = arena.make_enemy("scout", pos, "shielded")
		e.shield_hp = 40.0
		arena.enemies = [e]
		arena.launch(pos, velocity, spec, 10.0)
		arena.advance_shots(0.01)
		check(e.shield_hp == (20.0 if n == 3 else 25.0) and e.hp == e.max_hp, "穿甲 %d 枚按实际连通数量破盾" % n)
		arena.shots.clear() # 穿透弹仍在场，切换靶机前清场。
		e = arena.make_enemy("warden", pos)
		arena.enemies = [e]
		arena.launch(pos - Vector2(25, 0), velocity, spec, 10.0)
		arena.advance_shots(0.01)
		check(is_equal_approx(e.max_hp - e.hp, 8.5 if n == 3 else 7.0), "穿甲 %d 枚正面护卫盾保留伤害" % n)
		arena.shots.clear()
		var chain: Circuit = _v47_board("链雷", n)
		if n == 2:
			chain.upgrade(false, 1)
		near = arena.make_enemy("scout", pos + Vector2(205, 0))
		arena.enemies = [arena.make_enemy("scout", pos), near]
		arena.launch(pos, velocity, chain.compile_plan(), 10.0)
		arena.advance_shots(0.01)
		if n == 3:
			check(near.hp == near.max_hp - 5.5 and near.slow_t == 0.6 and near.slow_mult == 0.55, "高压感电 205px 边界链跃与迟缓")
			arena.plan = chain.compile_plan()
			near.p.x += 1.0
			arena.on_hit(0, Vector2.RIGHT, 10.0, false, 0, false, 3)
			check(near.hp == near.max_hp - 5.5, "206px 已超出链跃距离")
			near.p.x -= 1.0
			arena.on_hit(0, Vector2.RIGHT, 10.0, false, 0, false, 3)
			check(near.hp == near.max_hp - 11.0, "旧 on_hit 调用沿用当前主路链雷枚数")
			arena.plan = spec
			e = arena.make_enemy("scout", pos, "shielded")
			e.shield_hp = 5.0
			arena.enemies = [e]
			arena.damage_enemy(0, 10.0, pos, "proj", 3)
			check(e.shield_hp == 0.0 and e.hp == e.max_hp - 7.5, "满穿甲破盾后剩余伤害还原至正常倍率")
		else:
			check(near.hp == near.max_hp and near.slow_t == 0.0, "两枚链雷升级三跳不会提前触发专精")
	e = arena.make_enemy("warden", pos)
	arena.enemies = [e]
	arena.launch(pos + Vector2(25, 0), -velocity, _v47_board("偏折", 2).compile_plan(), 10.0)
	arena.advance_shots(0.01)
	check(is_equal_approx(e.max_hp - e.hp, 11.8 * 1.28), "二偏折绕开正面盾侧击增伤")
	var fast: Dictionary = _v47_board("加速", 3).compile_plan()
	arena.launch(pos + Vector2(25, 0), -velocity, fast, 10.0)
	arena.advance_shots(0.01)
	check(fast.pierce == 1 and is_equal_approx(e.max_hp - e.hp, 11.8 * 1.28 + 11.5), "超音穿刺额外穿透与撞击增伤")
	arena.shots.clear()
	var heavy: Dictionary = _v47_board("重弹", 3).compile_plan()
	for kind in ["scout", "bastion", "commander", "boss"]:
		e = arena.make_enemy(kind, pos, "swift" if kind == "scout" else "")
		arena.enemies = [e]
		arena.launch(pos, velocity, heavy, 10.0)
		arena.advance_shots(0.01)
		check(is_equal_approx(e.max_hp - e.hp + e.shield_max - e.shield_hp, 11.8), "泰坦重锤增伤 " + kind)
	arena.enemies.clear()
	var delay: Dictionary = _v47_board("延时", 3).compile_plan()
	arena.launch(pos, velocity, delay, 10.0)
	var b: Dictionary = arena.shots[0]
	for i in 4:
		if i > 0:
			for _f in 30:
				arena.advance_shots(1.0 / 60.0)
		check(is_equal_approx(Circuit.shot_impact_damage(b), [10.0, 11.0, 12.0, 12.5][i]), "蓄势增幅第 %d 个半秒" % i)
	arena.shots.clear()
	var laser: Dictionary = _v47_board("延时", 3, true).compile_plan()
	check(Circuit.beam_dps(laser, 0.979) == laser.dps and is_equal_approx(Circuit.beam_dps(laser, 0.98), laser.dps * 1.18),
		"延时光束 98% 蓄能阈值增伤")
	var bounce: Dictionary = _v47_board("反弹", 3).compile_plan()
	arena.plan = bounce
	arena.ammo = bounce.capacity - 2
	arena.obstacles = [Rect2(pos + Vector2(1, -20), Vector2(20, 40))]
	for _i in 2:
		arena.launch(pos, velocity, bounce)
	arena.advance_shots(0.02)
	check(arena.ammo == bounce.capacity - 1 and arena.ammo_bounce_cd == 0.25, "同帧撞掩体只回一发弹药")
	arena.advance_weapon(0.25)
	arena.launch(Vector2(arena.FIELD.end.x - 1, 350), velocity, bounce)
	arena.advance_shots(0.02)
	check(arena.ammo == bounce.capacity, "冷却后撞墙恢复弹药至弹匣上限")

func _test_v47_combined_beam(arena: Node2D) -> void:
	arena.shots.clear()
	arena.obstacles.clear()
	arena.board = _v47_board("减速", 3, true)
	arena.board.owned["索敌"] = 2
	arena.board.owned["延时"] = 3
	for slot in [7, 6]:
		arena.board.equip(false, slot, "索敌")
	for slot in [5, 4, 8]:
		arena.board.equip(false, slot, "延时")
	arena.plan = arena.board.compile_plan()
	check(arena.plan.masteries.size() == 3 and arena.plan.seek == 3 and arena.plan.slow_level == 3,
		"同一条主路同时编译时滞重击、磁暴锁链和蓄势增幅")
	var e: Dictionary = arena.make_enemy("scout", arena.pilot + Vector2(110, 0))
	arena.enemies = [e]
	arena.aim = Vector2.RIGHT
	arena.beam_time = arena.plan.charge
	arena.damage_mult = 1.0
	var tick: float = float(arena.plan.dps) * 1.08 * 1.18 * 1.24 * 0.05
	arena.sustain_beam(0.05)
	check(is_equal_approx(e.max_hp - e.hp, tick) and e.slow_mult == 0.60, "满蓄首帧锁定增伤并施加深霜")
	arena.sustain_beam(0.05)
	check(is_equal_approx(e.max_hp - e.hp, tick * 2.25), "持续光束第二帧叠乘时滞重击且不重复放大基础伤害")

func test_campaign() -> void:
	var Roster = preload("res://scripts/roster.gd")
	check(Roster.CHARACTERS.size()==3,"三位初始角色配置")
	check(Roster.DIFFICULTIES.size()==5,"五档难度配置")
	for d in Roster.DIFFICULTIES:
		check(d.pros.size()>0 and d.cons.size()>0,"每档难度同时具备正向与负面词条")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	check(game.mode_name=="title","初始启动进入独立封面标题界面")
	# 标题页按 Esc 弹出退出确认而不是直接退出
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	game._unhandled_input(esc)
	check(game.quit_prompt and game.mode_name=="title","标题页按 Esc 弹出退出确认")
	game._unhandled_input(esc)
	check(not game.quit_prompt,"再按 Esc 关闭退出确认")
	game.show_setup()
	check(game.mode_name=="setup","从标题界面进入角色与难度整备界面")
	game.selected_char = 1
	game.selected_diff = 3
	game.launch_campaign()
	var arena = game.active_mode
	arena.set_physics_process(false)
	# 游戏战斗内按 Esc 调出设置菜单并暂停，不会直接退出
	arena._unhandled_input(esc)
	check(arena.settings_open and arena.phase=="combat","战斗中按 Esc 调出设置菜单而非直接退出")
	arena._unhandled_input(esc)
	check(not arena.settings_open and arena.phase=="combat","再按 Esc 关闭设置菜单恢复战斗")
	check(arena.phase=="combat" and arena.wave==1 and not arena.panel_node.visible,"战斗阶段界面干净且隐藏电路板")
	check(arena.obstacles.size()>=3 and arena.spawn_portals.size()>0 and arena.pending_spawns.size()>0,"敌人分批跃迁入场，不第一时间全部堆积")
	check(arena.remaining_enemy_count()>=4,"波次总敌人数统计含待增援单位")
	# 推进 1.2 秒等待前锋通过传送门入场
	for _f in 72:
		arena._physics_process(1.0/60.0)
	check(arena.enemies.size()>=2,"前锋经传送门完成实体化")
	# 战斗中按 R 换弹测试
	arena.ammo = 2
	arena.start_reload()
	check(arena.reload_left>0,"战斗中换弹正常触发")
	var old_grid: Array = arena.board.grid.duplicate()
	arena.modify("remove")
	check(arena.board.grid==old_grid,"战斗回合中禁止改装武器与电路")
	# 障碍物阻挡激光验证
	var ob: Rect2 = arena.obstacles[0]
	var blocked_beam = preload("res://scripts/beam.gd").new()
	var p := Vector2(ob.position.x - 40, ob.get_center().y)
	blocked_beam.trace(arena.board.compile_plan(), p, Vector2.RIGHT, 1.0, [], [], arena.FIELD, true, 1.0/60.0, [ob])
	check(blocked_beam.paths.size()>0 and blocked_beam.paths[0].points[-1].x <= ob.position.x + 0.5,"激光被障碍物正确截断")
	# 清空第一回合（含传送门与待增援）进入独立安全屋并投放地面 3 选 1 奖励
	arena.enemies.clear()
	arena.spawn_portals.clear()
	arena.pending_spawns.clear()
	arena._physics_process(1.0/60.0)
	arena.enter_exit_gate()
	check(arena.phase=="hub" and arena.reward_choices.size()==3 and not arena.reward_claimed,"回合结束进入安全屋并投放地面 3 选 1 奖励")
	arena.claim_reward(0)
	arena.enter_intermission()
	check(arena.phase=="intermission" and arena.panel_node.visible,"走近改装台后进入回合间改装界面并显示电路板")
	# 测试 AI 智能预测最大伤害装配（含枪械配件与弹道板）
	var bare_board = Circuit.new()
	bare_board.gun.fill("")
	bare_board.grid.fill("")
	bare_board.grid[0] = "枪械"
	var bare_score: float = bare_board.evaluate_build_score()
	var pred: Dictionary = bare_board.predict_best()
	check(bare_board.can_fire() and bare_board.valid_links() and pred.score>bare_score,"AI 智能预测装配合法且理论伤害显著提升")
	check(bare_board.gun.count("")<12 and bare_board.grid.count("")<11,"AI 智能预测同时装配枪械配件与弹道芯片")
	# 实验性模块也可被智能预测推荐并装配
	var exp_board = Circuit.new()
	exp_board.bonus_watts = 4
	var bp_specs := []
	for bp in Roster.CUSTOM_BLUEPRINTS:
		bp_specs.append(bp.spec)
	var exp_res: Dictionary = exp_board.predict_best(bp_specs)
	check(exp_res.custom != "" and exp_board.grid.has(Circuit.CUSTOM),"AI 智能预测能够主动推荐并装配实验性试制模块")
	# 测试回路共振（索敌为常驻属性后，分裂+索敌任意连通顺序均触发聚焦裂变）
	var r1 = Circuit.new()
	r1.grid.fill(""); r1.grid[0] = "枪械"
	r1.equip(false, 1, "分裂"); r1.equip(false, 2, "索敌")
	var has_cascade: bool = r1.compile_plan().resonances.any(func(x): return x.id == "cascade")
	var r2 = Circuit.new()
	r2.grid.fill(""); r2.grid[0] = "枪械"
	r2.equip(false, 1, "索敌"); r2.equip(false, 2, "分裂")
	var rev_cascade: bool = r2.compile_plan().resonances.any(func(x): return x.id == "cascade")
	check(has_cascade and rev_cascade,"索敌改为常驻属性后，分裂与索敌任意顺序连通均激活「聚焦裂变」")
	# 测试空槽自动续接（减少手动旋转）
	var ac = Circuit.new()
	ac.grid.fill(""); ac.grid[0] = "枪械"; ac.dirs = Circuit.INITIAL.duplicate()
	ac.equip(false, 1, "分裂")
	ac.dirs[1] = 0 # 原本指向 2
	ac.equip(false, 5, "加速") # 5 位于 1 正下方，自动转向连通
	check(5 in ac.compile_plan().path,"空槽相邻末端安装自动续接线路")
	# 测试三种一键流派构筑
	for st in ["burst", "prism", "barrage"]:
		var sb = Circuit.new()
		sb.apply_style(st)
		check(sb.can_fire() and sb.valid_links(),"一键流派合法: " + st)
	arena.modify("predict")
	check(arena.board.can_fire() and arena.board.valid_links(),"整备阶段点击智能预测保持合法配装")
	arena.modify("slot:1")
	arena.modify("remove")
	check(arena.board.grid[1]=="","回合间允许自由改装")
	arena.modify("play")
	check(arena.phase=="combat" and arena.wave==2 and not arena.panel_node.visible,"整备完成后进入下一回合")
	# 终波 Boss 战与二阶段花式弹幕验证（随当前难度扩容至对应最终波）
	arena.start_wave(arena.campaign_max_waves())
	for _f in 65:
		arena._physics_process(1.0/60.0)
	check(arena.enemies.size()==1 and arena.enemies[0].kind=="boss","最终回合 Boss 经传送门降临")
	# 测试裂变子母弹空中分裂
	arena.enemy_shots.clear()
	arena.props.clear()
	arena.spawn_enemy_bullet(Vector2(600, 360), Vector2.LEFT * 120.0, 12.0, Color.GOLD, 10.0, {"split_t": 0.1, "split_n": 8, "style": "cluster"})
	for _f in 10:
		arena.advance_enemy_shots(1.0/60.0)
	check(arena.enemy_shots.size()==8,"裂变子母弹定时爆裂成 8 方向花式散弹")
	arena.damage_enemy(0, arena.enemies[0].max_hp * 0.6, arena.enemies[0].p)
	arena.advance_enemies(1.0/60.0)
	check(arena.enemies[0].phase2 and arena.spawn_portals.size()==2,"Boss 半血进入二阶段并通过传送门召唤护卫")
	arena.enemies.clear()
	arena.spawn_portals.clear()
	arena.pending_spawns.clear()
	arena._physics_process(1.0/60.0)
	arena.enter_exit_gate()
	check(arena.phase=="victory","击败最终回合 Boss 触发通关结算")
	# 性能与玩法双控验证：超额分裂自动触发「过载合束」，控上限且能量守恒不亏伤害
	var c_board = Circuit.new(0, 1)
	c_board.unlimited = true
	c_board.owned["分裂"] = 6
	c_board.gun.fill("")
	c_board.gun[0] = "扇射"
	c_board.grid.fill("")
	c_board.grid[0] = "枪械"
	c_board.grid[1] = "分裂"
	c_board.grid[2] = "分裂"
	c_board.grid[3] = "分裂"
	c_board.dirs = Circuit.INITIAL.duplicate()
	var c_plan: Dictionary = c_board.compile_plan()
	check(c_plan.condensed and c_plan.split_depth == 3, "三层分裂计划自动标记过载合束状态")
	var c_beam = preload("res://scripts/beam.gd").new()
	c_beam.trace(c_plan, Vector2(180, 360), Vector2.RIGHT, 1.5, [], [], Rect2(48, 126, 726, 470), true)
	check(c_beam.branches <= c_beam.MAX_PATHS and c_beam.condensed_splits > 0, "激光超额分裂受限于分支上限并触发合束")
	var total_tip_scale := 0.0
	for td in c_beam.tips:
		total_tip_scale += float(td.scale)
	# 三路扇射 × 三层分裂 × 一次裂变超频，预算截断不得重复放大。
	check(is_equal_approx(total_tip_scale, 5.184 * 1.15), "激光过载合束总倍率含一次 +15%% (%.3f)" % total_tip_scale)
	# 实体弹 3 层分裂验证：第 3 层不生成 27 发细弹，而是维持 9 发并合束增伤
	var p_lab = load("res://scenes/lab.tscn").instantiate()
	root.add_child(p_lab)
	p_lab.simulation = true
	p_lab.board.unlimited = true
	p_lab.board.owned["分裂"] = 6
	p_lab.board.gun.fill("")
	p_lab.board.grid.fill("")
	p_lab.board.grid[0] = "枪械"
	p_lab.board.grid[1] = "分裂"
	p_lab.board.grid[2] = "分裂"
	p_lab.board.grid[3] = "分裂"
	p_lab.board.dirs = Circuit.INITIAL.duplicate()
	p_lab.plan = p_lab.board.compile_plan()
	p_lab.reset_lab()
	p_lab.hp.fill(0.0)
	p_lab.fire()
	for _f in 42: # 0.7s，足够触发 0.2s / 0.4s / 0.6s 三次分裂
		p_lab.advance_shots(1.0/60.0)
	var sum_dmg := 0.0
	for sh in p_lab.shots:
		sum_dmg += float(sh.damage)
	var expected_dmg: float = float(p_lab.plan.damage) * pow(1.2, 3.0) * 1.15
	check(p_lab.shots.size() == 9 and p_lab.condensed_splits > 0, "实体弹三层分裂上限 2 层保持 9 弹并触发合束 (实测 %d 弹)" % p_lab.shots.size())
	check(is_equal_approx(sum_dmg, expected_dmg), "实体弹合束含一次 +15%% (%.2f ≈ %.2f)" % [sum_dmg, expected_dmg])
	# 同模块最多添加 3 个限制验证（手动装配 / 智能预测 / 随机装配 / 一键流派均受约束）
	var m_board = Circuit.new()
	m_board.unlimited = true
	m_board.owned["加速"] = 6
	m_board.owned["分裂"] = 6
	m_board.grid.fill("")
	m_board.grid[0] = "枪械"
	m_board.dirs = Circuit.INITIAL.duplicate()
	check(m_board.equip(false, 1, "加速") and m_board.equip(false, 2, "加速") and m_board.equip(false, 3, "加速"), "同种模块允许最多安装 3 个")
	check(not m_board.equip(false, 7, "加速") and m_board.grid.count("加速") == 3 and m_board.reason != "", "第 4 个同种模块被拒绝且返回原因")
	check(m_board.equip(false, 1, "加速"), "覆盖已有同款槽位不误触发上限拦截")
	m_board.random_build(false)
	var rb_ok := true
	for fp in Circuit.FLIGHT_PARTS:
		if m_board.grid.count(fp) > Circuit.MAX_SAME_MODULE:
			rb_ok = false
	check(rb_ok, "随机装配严格遵守同模块最多 3 个上限")
	m_board.predict_best()
	var pb_ok := true
	for fp in Circuit.FLIGHT_PARTS:
		if m_board.grid.count(fp) > Circuit.MAX_SAME_MODULE:
			pb_ok = false
	check(pb_ok, "AI 智能预测严格遵守同模块最多 3 个上限")
	m_board.apply_style("burst")
	var st_ok := true
	for fp in Circuit.FLIGHT_PARTS:
		if m_board.grid.count(fp) > Circuit.MAX_SAME_MODULE:
			st_ok = false
	check(st_ok, "一键流派构筑严格遵守同模块最多 3 个上限")
	# 事务式快照、不变量校验自动回滚与沙盒性能预算熔断验证
	var tx_board = Circuit.new()
	var orig_grid: Array = tx_board.grid.duplicate()
	var bad_tx: Dictionary = tx_board.apply_transaction(func(bd):
		bd.grid[1] = "分裂"; bd.grid[2] = "分裂"; bd.grid[3] = "分裂"; bd.grid[7] = "分裂"
	)
	check(not bad_tx.ok and bad_tx.rolled_back and tx_board.grid == orig_grid, "非法批量写入触发事务自动回滚并还原原电路")
	var good_tx: Dictionary = tx_board.apply_transaction(func(bd):
		bd.equip(false, 1, "加速")
	)
	check(good_tx.ok and not good_tx.rolled_back, "合法事务通过全部不变量校验")
	tx_board.restore(good_tx.before)
	check(tx_board.grid == orig_grid, "事务快照支持一键撤销还原")
	var Budget = preload("res://scripts/sandbox_budget.gd")
	var sb = Budget.new()
	check(sb.effective_max_paths() == 24 and sb.effective_max_shots() == 160, "默认标准档性能预算正确")
	sb.set_tier(0)
	check(sb.effective_max_paths() == 14 and sb.effective_max_shots() == 96 and not sb.high_fx_enabled(), "节能档性能预算收紧")
	sb.set_tier(2)
	check(sb.effective_max_paths() == 32 and sb.effective_max_shots() == 240 and sb.high_fx_enabled(), "高配档性能预算放开至 240 发")
	sb.set_tier(1)
	for _k in 16:
		sb.record_frame(14.5, 60, 20, 4)
	check(sb.throttled and sb.throttle_trips == 1 and sb.effective_max_paths() < 24, "持续高耗时自动触发动态熔断降级保护 60 FPS")
	for _k in 45:
		sb.record_frame(2.0, 10, 4, 0)
	check(not sb.throttled and sb.effective_max_paths() == 24, "负载回落后自动解除熔断恢复标准预算")
	# 6 枚试制蓝图白名单校验 + 游戏内 AI 战术参谋推荐与事务应用/撤销验证
	var Pattern = preload("res://scripts/pattern.gd")
	var Advisor = preload("res://scripts/advisor.gd")
	check(Roster.CUSTOM_BLUEPRINTS.size() >= 6, "试制蓝图库已扩展至 6 枚联动模块")
	var all_bp_valid := true
	var all_bp_specs := []
	for bp in Roster.CUSTOM_BLUEPRINTS:
		if Pattern.validate(bp.spec) != "":
			all_bp_valid = false
		all_bp_specs.append(bp.spec)
	check(all_bp_valid, "全部 6 枚试制蓝图均通过 pattern.gd 白名单校验")
	var adv_board = Circuit.new(0)
	adv_board.bonus_watts = 4
	adv_board.gun.fill(""); adv_board.grid.fill(""); adv_board.grid[0] = "枪械"
	var boss_brief: Dictionary = Advisor.recommend(adv_board, 7, all_bp_specs, 0.35)
	check(boss_brief.best_score > boss_brief.current_score and boss_brief.lift_pct > 0, "AI 战术参谋针对第 7 回合 Boss 战输出正提升方案")
	var adv_tx: Dictionary = adv_board.apply_transaction(func(bd): bd.restore(boss_brief.snapshot))
	check(adv_tx.ok and adv_board.verify_invariants() == "", "AI 战术参谋推荐方案满足全部沙盒不变量（含同款≤3与功耗）")
	adv_board.restore(adv_tx.before)
	check(adv_board.gun.count("") == 12, "AI 战术参谋应用后支持一键事务回滚")
	# 第 1 波迭代验证：程序化科幻音效合成 + 相位冲刺无敌帧 + 震屏与击破顿帧
	var Sfx = preload("res://scripts/sfx.gd")
	var sfx_node = Sfx.new()
	root.add_child(sfx_node)
	check(Sfx.sample_names().size() >= 12 and Sfx.sample_bytes("shoot") > 500 and Sfx.sample_bytes("fusion") > 1000, "程序化音效库生成全部 12 组 PCM 波形")
	Sfx.muted = false
	sfx_node.play("shoot", 1.0, 0)
	check(sfx_node.play_count == 1, "音效播放器正常触发并记录播放")
	Sfx.muted = true
	sfx_node.play("kill", 1.0, 0)
	check(sfx_node.play_count == 1, "静音开关生效且不触发播放")
	Sfx.muted = false
	sfx_node.queue_free()
	var dash_arena = Node2D.new()
	dash_arena.set_script(preload("res://scripts/arena.gd"))
	root.add_child(dash_arena)
	dash_arena.set_physics_process(false)
	dash_arena.setup_run(2, 1, 777) # 绯刃·过载（冲刺冷却更快 1.2s）
	var p0: Vector2 = dash_arena.pilot
	check(dash_arena.trigger_dash(Vector2.RIGHT) and dash_arena.invuln >= 0.20 and dash_arena.dash_cd > 1.0, "相位冲刺触发并赋予无敌帧与冷却")
	check(not dash_arena.trigger_dash(Vector2.RIGHT), "冲刺冷却期间禁止连续触发")
	for _df in 9:
		dash_arena._physics_process(1.0 / 60.0)
	check(dash_arena.pilot.x > p0.x + 80.0 and dash_arena.dash_ghosts.size() > 0, "冲刺高速位移并生成相位残影")
	dash_arena.shake_enabled = true
	dash_arena.hurt_player(10.0)
	check(dash_arena.shake_trauma > 0.2 and dash_arena.hitstop_t > 0.02, "受击触发可控轻微震屏与顿帧反馈")
	# 2D 二次元机师小人精灵加载验证（全部 3 位角色透明 PNG 可用且为 256×256）
	var all_sprites_ok := true
	for ch in Roster.CHARACTERS:
		var tex: Texture2D = Roster.get_sprite(ch)
		if tex == null or tex.get_width() != 256 or tex.get_height() != 256:
			all_sprites_ok = false
	check(all_sprites_ok, "全部 3 位 2D 二次元角色精灵透明 PNG 加载正常 (256x256)")
	# 第 2 波迭代验证：新敌人「棱镜护卫」定向光盾减伤 + 精英强盾词条 + 战区过载充能圈
	dash_arena.start_wave(2)
	check(not dash_arena.sector_event.is_empty(), "波次生成动态战区事件")
	dash_arena.sector_event = {"kind": "overcharge", "name": "过载充能圈", "p": dash_arena.pilot, "radius": 82.0, "timer": 14.0}
	dash_arena.advance_sector_event(0.016)
	check(dash_arena.in_overcharge_zone, "角色进入过载充能圈激活 +25% 火力增益")
	dash_arena.enemies.clear()
	var warden: Dictionary = dash_arena.make_enemy("warden", Vector2(520, 360), "shielded")
	warden.shield_angle = PI # 正面朝左
	var sh0: float = float(warden.shield_hp)
	dash_arena.enemies.append(warden)
	check(sh0 > 0.0 and warden.elite == "shielded", "精英强盾棱镜护卫正确生成独立护盾层")
	var hp_before: float = float(warden.hp)
	dash_arena.damage_enemy(0, 20.0, Vector2(490, 360)) # 正面受击（减伤 60% = 8 点，先扣护盾）
	check(is_equal_approx(sh0 - float(warden.shield_hp), 8.0) and is_equal_approx(float(warden.hp), hp_before), "棱镜护卫正面光盾减伤 60% 且精英护盾优先吸收")
	warden.shield_hp = 0.0
	dash_arena.damage_enemy(0, 20.0, Vector2(550, 360)) # 背后侧击全额 20 点
	check(is_equal_approx(hp_before - float(warden.hp), 20.0), "绕后/侧击棱镜护卫不受光盾减伤触发全额伤害")
	# 第 3 波迭代验证：3 位角色差异化专属主动技（E / 右键）
	dash_arena.setup_run(0, 1, 101) # 零式·霓虹 -> 相位过载
	dash_arena.ammo = 1
	check(dash_arena.trigger_skill() and dash_arena.ammo == dash_arena.plan.capacity and dash_arena.overdrive_t >= 2.2 and dash_arena.overdrive_t <= 2.8, "零式主动技「相位过载」瞬满弹匣并激活 基础爆发")
	check(not dash_arena.trigger_skill(), "主动技冷却期间不可重复触发")
	dash_arena.setup_run(1, 1, 102) # 星织·棱镜 -> 全息折光塔
	dash_arena.enemies.clear()
	dash_arena.enemies.append(dash_arena.make_enemy("scout", dash_arena.pilot + Vector2(190, 0)))
	var sc_hp0: float = float(dash_arena.enemies[0].hp)
	check(dash_arena.trigger_skill() and dash_arena.pylons.size() == 1, "星织主动技「全息折光塔」成功部署棱镜塔")
	for _pf in 20:
		dash_arena.advance_pylons(1.0 / 60.0)
	check(float(dash_arena.enemies[0].hp) < sc_hp0 and not dash_arena.pylon_beams.is_empty(), "全息折光塔自动锁定敌机发射协同光束造成伤害")
	dash_arena.setup_run(2, 1, 103) # 绯刃·过载 -> 绯红闪刃
	dash_arena.obstacles.clear() # 此处测无障碍直线位移，单独验证地形通行。
	dash_arena.enemies.clear()
	dash_arena.enemies.append(dash_arena.make_enemy("bastion", dash_arena.pilot + Vector2(110, 0)))
	var ba_hp0: float = float(dash_arena.enemies[0].hp)
	var sp0: Vector2 = dash_arena.pilot
	check(dash_arena.trigger_skill() and dash_arena.pilot.x > sp0.x + 120.0 and float(dash_arena.enemies[0].hp) < ba_hp0 - 28.0, "绯刃主动技「绯红闪刃」无敌穿透重创敌机并位移")
	# 第 4 波迭代验证：战后 ECHO AI 复盘报告生成与伤害源分类统计
	dash_arena.build_debrief(true)
	check(dash_arena.skill_damage > 28.0 and dash_arena.debrief_report.has("grade") and dash_arena.debrief_report.insights.size() >= 2, "战后 ECHO AI 复盘报告正确汇总输出构成与 2 条改进建议")
	# 第 7 波迭代验证：5 款 2D 科幻机甲敌机与 Boss 精灵加载 + 战斗伤害飘字
	var enemy_tex_ok := true
	for ek in ["scout", "bastion", "sniper", "warden", "boss"]:
		var etex: Texture2D = Roster.get_enemy_sprite(ek)
		if etex == null or etex.get_width() < 256:
			enemy_tex_ok = false
	check(enemy_tex_ok, "全部 5 款 2D 敌机与 Boss 透明 PNG 精灵加载正常")
	check(dash_arena.popups.size() > 0, "战斗命中/技能伤害自动生成飘字反馈")
	# 第 8 波迭代验证：无尽过载模式（Wave 8+ 与每 5 波 Boss）+ 本地持久战绩与成就系统
	dash_arena.start_wave(7)
	dash_arena.enter_endless_mode()
	check(dash_arena.endless_mode and dash_arena.phase == "hub" and not dash_arena.reward_claimed and dash_arena.reward_choices.size() == 3, "通关后可无缝进入无尽过载模式并在安全屋铺放 3 选 1 补给")
	dash_arena.start_wave(8)
	check(dash_arena.wave == 8 and not dash_arena.is_boss_wave(8) and dash_arena.is_boss_wave(12), "标准难度无尽第 8 波开战，每 5 波安排主脑")
	var Profile = preload("res://scripts/profile.gd")
	var tmp_prof := "user://smoke_v59_smoke_profile_%d.json" % OS.get_process_id()
	var rec: Dictionary = Profile.record_run({"won": false, "wave": 12, "diff_level": 4, "avg_dps": 36.5, "kills": 30, "grade": "S+", "condensed": 6, "resonances": 3, "skills_used": 6, "dashes_used": 14}, tmp_prof)
	check(rec.newly_unlocked.size() == 7 and int(rec.profile.best_wave) == 12 and String(rec.profile.best_grade) == "S+", "本地战绩档案正确持久化并解锁 7 项实战成就")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_prof))
	# 第 9 波迭代验证：游戏内纯 GDScript 离线自然语言试制芯片工坊（零外部依赖 + 白名单安全校验）
	var NlForge = preload("res://scripts/nl_forge.gd")
	var ok_nl: Dictionary = NlForge.parse("「炎星」星形，分裂3发，48度，每发45%，爆炸，6W")
	check(ok_nl.ok and ok_nl.spec.name == "炎星" and ok_nl.spec.watts == NlForge.evaluate_balance(ok_nl.spec).watts and ok_nl.spec.steps.size() == 3, "离线自然语言工坊正确编译复杂试制芯片并通过白名单校验")
	var bad_nl: Dictionary = NlForge.parse("召唤黑洞穿墙秒杀全部敌人")
	check(not bad_nl.ok and bad_nl.error != "", "离线自然语言工坊拒绝未注册越权效果")
	var fuse_nl: Dictionary = NlForge.parse("「紫晶链」红蓝融合，拖尾交叉，指定弹对，伤害1.7倍，射程3.5倍，7W")
	print("v5.9 fusion ",fuse_nl.audit_status," ",fuse_nl.get("single_ratio",0), " ",fuse_nl.get("changes_text",""))
	check(fuse_nl.spec.steps[-1].op == "fusion" and fuse_nl.audit_status == "overpowered" and fuse_nl.tuned_audit.ok and is_equal_approx(fuse_nl.tuned_audit.single_ratio, 2.89), "离线自然语言工坊支持红蓝融合配方编译")
	# 第 11 波迭代验证：自定义试制芯片跨局持久化库（加载重验白名单防御篡改）+ 战役整备页离线工坊集成
	var tmp_lib := "user://smoke_v59_smoke_custom_bps_%d.json" % OS.get_process_id()
	var save_res: Dictionary = NlForge.save_blueprint(ok_nl.spec, ok_nl.prompt, tmp_lib)
	check(bool(save_res.ok) and NlForge.load_library(tmp_lib).size() == 1, "自定义试制芯片成功持久化到本地芯片库")
	var tamper := FileAccess.open(tmp_lib, FileAccess.WRITE)
	tamper.store_string(JSON.stringify([{"spec": ok_nl.spec, "prompt": "ok"}, {"spec": {"name": "非法", "watts": 2, "steps": [{"op": "exec_shell"}]}, "prompt": "bad"}]))
	tamper.close()
	var reloaded: Array = NlForge.load_library(tmp_lib)
	check(reloaded.size() == 1 and String(reloaded[0].spec.name) == "炎星", "本地芯片库读取时二次白名单校验自动剔除非法篡改条目")
	check(NlForge.delete_blueprint("炎星", tmp_lib).is_empty(), "本地芯片库支持按名称删除条目")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_lib))
	dash_arena.enter_intermission()
	dash_arena.board.bonus_watts = 6
	dash_arena.nl_modal.open_modal()
	check(not dash_arena.nl_modal.is_open and not dash_arena.nl_modal.apply_to_host(), "普通整备页禁止直接打造或装入免费自制品")
	# 第 12 波迭代验证：战区可破坏战术设施（晶簇范围引爆 / 电容柱刷新冷却）+ 第 3 回合重装棱镜指挥官中 Boss 与掩体阻挡扫射激光
	var cmd_tex: Texture2D = Roster.get_enemy_sprite("commander")
	check(cmd_tex != null and cmd_tex.get_width() >= 256, "第 3 回合指挥官中 Boss 2D 机甲透明 PNG 加载正常")
	dash_arena.start_wave(3)
	check(dash_arena.props.size() >= 2, "第 3 回合自动部署战区可破坏战术晶簇与电容柱")
	var has_cmd_portal := false
	for sp in dash_arena.spawn_portals:
		if String(sp.kind) == "commander":
			has_cmd_portal = true
	check(has_cmd_portal, "第 3 回合固定刷出重装棱镜指挥官中 Boss")
	# 测试晶簇引爆对附近敌机造成高额范围伤害 + 电容柱刷新冲刺与主动技冷却
	dash_arena.enemies.clear()
	dash_arena.enemies.append(dash_arena.make_enemy("bastion", Vector2(600, 360)))
	var b_hp0: float = float(dash_arena.enemies[0].hp)
	dash_arena.props = [
		{"kind": "crystal", "p": Vector2(640, 360), "hp": 10.0, "max_hp": 38.0, "radius": 18.0, "flash": 0.0},
		{"kind": "capacitor", "p": Vector2(400, 360), "hp": 10.0, "max_hp": 34.0, "radius": 18.0, "flash": 0.0}
	]
	dash_arena.damage_prop(0, 15.0, Vector2(640, 360))
	check(dash_arena.props.size() == 1 and float(dash_arena.enemies[0].hp) < b_hp0 - 50.0, "击破过载晶簇触发大范围连锁冲击波重创敌机")
	dash_arena.dash_cd = 1.2
	dash_arena.skill_energy = 1.25
	dash_arena.player_hp = 50.0
	dash_arena.damage_prop(0, 15.0, Vector2(400, 360))
	check(dash_arena.props.is_empty() and dash_arena.dash_cd <= 0.001 and dash_arena.skill_energy == 2.25 and dash_arena.player_hp == 50.0, "电容柱刷新冲刺，技能 +1 格，生命不变")
	# 测试指挥官扫射激光被掩体阻挡
	dash_arena.obstacles = [Rect2(500, 300, 60, 120)]
	var ray_stop: Vector2 = dash_arena.raycast_arena(Vector2(700, 360), Vector2.LEFT, 900.0)
	check(absf(ray_stop.x - 560.0) < 2.0, "重装棱镜指挥官扫射激光精准受掩体阻挡（可躲柱子规避）")
	# 第 15 波迭代验证：程序化循环合成 BGM + 击破连破加速系统
	check(Sfx.bgm_names().size() >= 2 and "combat" in Sfx.bgm_names() and "boss" in Sfx.bgm_names(), "程序化音频引擎生成 combat 与 boss 无缝循环合成 BGM")
	dash_arena.combo_count = 0
	dash_arena.enemies.clear()
	for _ci in 4:
		var m_sc: Dictionary = dash_arena.make_enemy("scout", Vector2(560, 360))
		m_sc.hp = 5.0
		dash_arena.enemies.append(m_sc)
	for ci in range(3, -1, -1):
		dash_arena.damage_enemy(ci, 20.0, Vector2(560, 360))
	check(dash_arena.combo_count == 4 and dash_arena.best_combo >= 4 and dash_arena.combo_timer > 3.5, "连续击破 4 台敌机累计连破并激活加速增幅状态")
	# 第 17–18 波迭代验证：新音效+BGM、胸口判定核心、专属武器、45° 光学折射镜、浮动金币、实体黑市商店+试枪沙袋、成就局外加成、强制新手引导关
	check(Sfx.sample_names().size() >= 19 and Sfx.sample_bytes("coin") > 500 and Sfx.sample_bytes("buy") > 800 and Sfx.sample_bytes("shield_block") > 500, "新增元气骑士/杀戮尖塔风全套打击、护盾、金币与购物音效")
	check("shop" in Sfx.bgm_names() and Sfx.bgm_names().size() >= 3, "合成 BGM 扩展为 combat / boss / shop 三套循环曲目")
	var merch_tex: Texture2D = Roster.get_merchant_sprite()
	check(merch_tex != null and merch_tex.get_width() == 256, "2D 二次元黑市商人透明 PNG 加载正常 (256x256)")
	# 胸口核心精准判定测试（未命中胸口 7.5px 核心不扣血，命中核心才扣血）
	dash_arena.start_wave(1)
	dash_arena.enemies.clear()
	dash_arena.enemy_shots.clear()
	dash_arena.invuln = 0.0
	var hp_g0: float = dash_arena.player_hp
	var armor_g0: float = dash_arena.player_armor
	var cpos_t: Vector2 = dash_arena.player_core_pos()
	dash_arena.spawn_enemy_bullet(cpos_t + Vector2(20.0, 0.0), Vector2(0.0, 10.0), 15.0, Color.RED, 5.0)
	dash_arena.advance_enemy_shots(0.016)
	check(dash_arena.player_hp == hp_g0 and dash_arena.player_armor == armor_g0, "未触及胸口核心源判定点（7.5px）的敌弹不会误扣耐久")
	dash_arena.spawn_enemy_bullet(cpos_t + Vector2(3.0, 0.0), Vector2.ZERO, 15.0, Color.RED, 5.0)
	dash_arena.advance_enemy_shots(0.016)
	check(dash_arena.player_hp == hp_g0 and dash_arena.player_armor < armor_g0 and dash_arena.hurt_flash == 0.0, "敌弹命中胸口核心源先扣甲，无红血警报")
	var dedicated: Circuit = dash_arena.board
	dash_arena.ammo = 2
	dash_arena.switch_weapon(1 - dedicated.model)
	check(dash_arena.quick_swap_t == 0.0 and dash_arena.board == dedicated, "战役固定星弧，不触发速切增幅")
	dash_arena.advance_weapon(6.0)
	check(dash_arena.stored.is_empty() and dash_arena.ammo == 2, "没有备用武器或后台换弹")
	# 45° 光学折射镜柱反射激光与实弹 (+15% 增伤)
	var m_beam = preload("res://scripts/beam.gd").new()
	var m_plan: Dictionary = Circuit.new(1).compile_plan()
	var test_mirror := [{"a": Vector2(400, 320), "b": Vector2(480, 400), "n": Vector2(-1, 1).normalized()}]
	m_beam.trace(m_plan, Vector2(240, 360), Vector2.RIGHT, 1.0, [], [], Rect2(26, 66, 1228, 628), true, 1.0 / 60.0, [], test_mirror)
	check(not m_beam.reflections.is_empty() and m_beam.paths[-1].scale > 1.10, "45° 光学折射镜精准反射普通激光并赋予 +15% 聚焦增伤")
	# 敌机浮动金币掉落验证
	var coin_vals := {}
	for _ck in 12:
		dash_arena.pickups.clear()
		dash_arena.spawn_coin_drop(dash_arena.make_enemy("bastion", Vector2(500, 360)))
		var sum_g := 0
		for pk in dash_arena.pickups:
			if String(pk.type) == "coin":
				sum_g += int(pk.amount)
		check(sum_g >= 6 and sum_g <= 10, "重盾堡垒掉落金币严格落在 6–10 G 平衡浮动区间")
		coin_vals[sum_g] = true
	check(coin_vals.size() >= 2, "击杀敌机掉落金币为浮动随机值而非固定值")
	# 元气骑士风实体整备安全屋 & 黑市商店（每波独立安全屋 + 每 3 回合升级黑市、地上 5 件商品、试枪沙袋实时 DPS、刷新货架、改装台往返）
	dash_arena.wave = 2
	dash_arena.phase = "reward"
	dash_arena.reward_claimed = false
	dash_arena.reward_choices = Roster.build_rewards(dash_arena.board, dash_arena.rng, 2)
	dash_arena.claim_reward(0)
	check(dash_arena.phase == "hub", "第 2 回合领奖后进入局间整备安全屋而非黑市")
	dash_arena.wave = 3
	dash_arena.credits = 150
	dash_arena.phase = "reward"
	dash_arena.reward_claimed = false
	dash_arena.reward_choices = Roster.build_rewards(dash_arena.board, dash_arena.rng, 3)
	dash_arena.claim_reward(0)
	check(dash_arena.phase == "shop" and dash_arena.shop_stock.size() == 5, "第 3 回合后正确进入实体黑市安全屋并铺陈 5 件地面商品")
	dash_arena.record_shop_dummy_hit(25.0, Vector2(181, 154))
	check(dash_arena.shop_dummy_total >= 25.0 and dash_arena.shop_dummy_flash > 0.0, "黑市商店内左上角全息试枪沙袋可受击并累计伤害")
	var c_before_buy: int = dash_arena.credits
	var p_cost0: int = int(dash_arena.shop_stock[0].price)
	check(dash_arena.buy_shop_item(0) and bool(dash_arena.shop_stock[0].sold) and dash_arena.credits == c_before_buy - p_cost0, "实体商店可成功扣费购买地面商品并标记售罄")
	var c_before_ref: int = dash_arena.credits
	check(dash_arena.refresh_shop_stock() and dash_arena.credits == c_before_ref - 8 and not bool(dash_arena.shop_stock[0].sold), "商店支持花费信用点刷新货架")
	dash_arena.return_to_shop = true
	dash_arena.enter_intermission()
	dash_arena.modify("play")
	check(dash_arena.phase == "shop", "商店内打开左侧武器改装台后可无损返回商店继续购物")
	# 局外成就解锁加成验证
	var perks_chk: Dictionary = Profile.active_perks({"achievements": ["first_boss", "shop_vip", "abyss_clear"]})
	check(int(perks_chk.bonus_gold) == 15 and int(perks_chk.bonus_watts) == 1 and bool(perks_chk.bonus_blueprints) and Roster.all_blueprints(true).size() == 8, "成就局外加成正确解锁 +15G、+1W 与 2 枚隐藏传说试制蓝图")
	# 强制新兵实战引导关测试（4 阶段通关解锁，无擦弹要求）
	dash_arena.skip_profile_save = true
	dash_arena.setup_tutorial()
	check(dash_arena.tutorial_mode and dash_arena.tutorial.stage == 0, "强制新兵引导关正确初始化第 1/6 阶段")
	dash_arena.tutorial.moved_dist = 120.0
	dash_arena.dashes_used = 1
	dash_arena.tutorial.step(dash_arena, 0.016)
	check(dash_arena.tutorial.stage == 1 and dash_arena.enemies.size() == 2, "完成走位与相位冲刺自动推进至引导 2/6")
	dash_arena.enemies.clear()
	dash_arena.skills_used = 1
	dash_arena.tutorial.step(dash_arena, 0.016)
	check(dash_arena.tutorial.stage == 2, "清空靶机与释放主动技自动推进至引导 3/6（改装台）")
	dash_arena.tutorial.modified_weapon = true
	dash_arena.tutorial.bench_open = false
	dash_arena.tutorial.step(dash_arena, 0.016)
	check(dash_arena.tutorial.stage == 3 and dash_arena.props.is_empty(), "改装后必须查看机师面板")
	_v53_key(dash_arena, KEY_I)
	_v53_key(dash_arena, KEY_ESCAPE)
	check(dash_arena.tutorial.stage == 4 and dash_arena.props.is_empty(), "查看后推进至制作台体验")
	_v57_buy_tutorial(dash_arena)
	dash_arena.props.clear()
	dash_arena.enemies.clear()
	dash_arena.tutorial.step(dash_arena, 0.016)
	check(dash_arena.tutorial.stage == 6, "清空毕业演练敌机完成全部新兵引导考核")
	# 第 19 波迭代验证：黑市 ECHO AI 导购推荐 + 工坊构筑感知灵感生成 + 护卫小队护航 AI + ECHO 实战提示
	var Adv = preload("res://scripts/advisor.gd")
	var Nlf = preload("res://scripts/nl_forge.gd")
	dash_arena.tutorial_mode = false
	dash_arena.wave = 3
	dash_arena.credits = 120
	dash_arena.enter_shop()
	check(int(dash_arena.shop_advisor.get("index", -1)) >= 0 and String(dash_arena.shop_advisor.get("reason", "")) != "", "黑市商店自动激活 ECHO AI 导购并给出具体理由")
	var rec_low: Dictionary = Adv.recommend_shop(dash_arena.board, dash_arena.shop_stock, 120, 0.35, 3)
	check(String(dash_arena.shop_stock[int(rec_low.index)].kind) == "medkit", "低耐久时 ECHO 导购优先推荐纳米急救试剂")
	var synth_bp: Dictionary = Nlf.synthesize_for_board(dash_arena.board, 2026)
	check(synth_bp.get("ok", false) and Pattern.validate(synth_bp.get("spec", {})) == "", "离线工坊 ECHO 灵感生成产出 100% 通过白名单校验的构筑适配芯片")
	# 棱镜护卫小队护航 AI：检测到附近狙击/指挥官时自动向其前方拦截位靠拢
	dash_arena.start_wave(3)
	dash_arena.obstacles.clear()
	dash_arena.enemies.clear()
	dash_arena.pilot = Vector2(200, 360)
	var sn_e: Dictionary = dash_arena.make_enemy("sniper", Vector2(780, 360))
	var wd_e: Dictionary = dash_arena.make_enemy("warden", Vector2(760, 500))
	dash_arena.enemies.append(sn_e)
	dash_arena.enemies.append(wd_e)
	var y_before_escort: float = float(dash_arena.enemies[1].p.y)
	for _ef in 30:
		dash_arena.advance_enemies(1.0 / 60.0)
	check(float(dash_arena.enemies[1].p.y) < y_before_escort - 10.0, "棱镜护卫小队 AI 主动移动至高价值狙击手前方卡位护航")
	# 第 20 波迭代验证（v3.4）：爆炸抖动限流与独立开关 + 激光角色专属化 + 24 模块三阶扩容 + 渐进解锁与智能预测门控 + chara 作弊码 + 4 首轻柔配乐
	check(not ("激光" in Circuit.GUN_PARTS) and "暴击" in Circuit.GUN_PARTS and Circuit.FLIGHT_PARTS.size() == 16 and Circuit.GUN_PARTS.size() == 12, "激光移出模块池，模块库扩容为 16 弹道 + 12 整枪共 28 枚")
	# 激光为星织专属。
	dash_arena.setup_run(0, 1)
	check(not dash_arena.plan.laser, "零式·霓虹默认实弹且无激光模块")
	dash_arena.switch_weapon(1)
	check(dash_arena.board.model == 0 and not dash_arena.plan.laser, "零式·霓虹固定使用星弧实弹")
	dash_arena.setup_run(1, 1)
	check(dash_arena.plan.laser, "星织·棱镜天生具备专属光学激光")
	# 爆炸抖动限流防叠加 & 独立关闭开关
	dash_arena.shake_enabled = true
	dash_arena.blast_shake_enabled = true
	dash_arena.shake_trauma = 0.0
	dash_arena.blast_shake_cd = 0.0
	for _bk in 12:
		dash_arena.add_blast_shake(0.10)
	check(dash_arena.shake_trauma <= 0.25 and dash_arena.blast_shake_cd > 0.10, "多弹同时爆炸抖动自动冷却限流并封顶，不剧烈叠加")
	dash_arena.shake_trauma = 0.0
	dash_arena.blast_shake_cd = 0.0
	dash_arena.blast_shake_enabled = false
	dash_arena.add_blast_shake(0.15)
	check(is_equal_approx(dash_arena.shake_trauma, 0.0), "独立关闭「爆炸抖动」后爆炸不再触发抖动")
	# 新模块机制：反弹、穿甲、链雷与新共振
	var nmod_b := Circuit.new(0, 0)
	nmod_b.grid.fill(""); nmod_b.grid[0] = "枪械"
	nmod_b.equip(false, 1, "反弹"); nmod_b.equip(false, 2, "引力"); nmod_b.equip(false, 3, "链雷")
	var nmod_p: Dictionary = nmod_b.compile_plan()
	check(int(nmod_p.ricochet) == 1 and int(nmod_p.chain_lightning) == 1 and nmod_p.resonances.any(func(x): return x.id == "vortex_rebound"), "新模块反弹+引力+链雷正确编译并激活「折射奇点」共振")
	# 链雷实战跃迁测试
	dash_arena.start_wave(2)
	dash_arena.enemies.clear()
	var ce1: Dictionary = dash_arena.make_enemy("scout", Vector2(500, 360))
	var ce2: Dictionary = dash_arena.make_enemy("scout", Vector2(590, 360))
	var hp2_before: float = float(ce2.hp)
	dash_arena.enemies.append(ce1); dash_arena.enemies.append(ce2)
	dash_arena.on_hit(0, Vector2.RIGHT, 20.0, false, 0, false, 1)
	check(float(dash_arena.enemies[1].hp) < hp2_before - 5.0, "链雷命中自动向 165px 内邻近敌机跃迁造成连锁伤害")
	# 渐进解锁与智能预测延迟开放 + chara 作弊码一键全解锁（写入独立临时路径避免污染用户存档）
	var tmp_prof_v34 := "user://smoke_v59_test_v34_profile_%d.json" % OS.get_process_id()
	if FileAccess.file_exists(tmp_prof_v34):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_prof_v34))
	var fresh_p: Dictionary = Profile.load_profile(tmp_prof_v34)
	check(fresh_p.unlocked_modules.size() == Circuit.STARTER_UNLOCKED.size() and not Profile.is_predict_unlocked(fresh_p), "新玩家初始开放 9 枚 T1 基础模块且智能预测暂未开放")
	dash_arena.apply_profile_progression(fresh_p)
	check(not dash_arena.board.equip(false, 1, "分裂") and not dash_arena.is_predict_unlocked(), "未解锁的 T3 模块与智能预测被正确锁定")
	var cheated_p: Dictionary = Profile.activate_cheat_chara(tmp_prof_v34)
	check(cheated_p.unlocked_modules.size() == 28 and Profile.is_predict_unlocked(cheated_p) and bool(cheated_p.tutorial_done) and bool(cheated_p.cheat_unlocked), "作弊码 chara 一键解锁全部 28 枚模块、智能预测、成就与教程")
	if FileAccess.file_exists(tmp_prof_v34):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_prof_v34))
	# 9 首情境配乐（3 主界面 + 3 战区 + 2 首领 + 1 安全屋）与旧曲名兼容校验
	check(Sfx.BGM_TRACKS.size() == 3 and Sfx.all_bgm_catalog().size() == 9 and "main_1" in Sfx.bgm_names() and "fight_1" in Sfx.bgm_names() and "boss_1" in Sfx.bgm_names() and "saferoom" in Sfx.bgm_names(), "v0.94 9 首情境配乐曲目全就绪")
	# 第 21 波新人体验优化验证（v3.5）：货架共振金光预检 + 引导关无空场补怪 + 教学高光分裂索敌试用
	var res_probe := Circuit.new(0, 0)
	res_probe.grid.fill(""); res_probe.grid[0] = "枪械"; res_probe.grid[1] = "分裂"
	check(res_probe.would_trigger_new_resonance(false, 2, "索敌") == "聚焦裂变", "货架共振预检精准识别「索敌」可立即触发「聚焦裂变」")
	dash_arena.setup_tutorial()
	dash_arena.tutorial.stage = 1
	dash_arena.enemies.clear()
	dash_arena.skills_used = 0
	dash_arena.tutorial.did_skill = false
	dash_arena.tutorial.step(dash_arena, 0.016)
	check(dash_arena.tutorial.skill_bonus_spawned and dash_arena.enemies.size() == 3, "引导 2/4 提前清空敌机未放技能时自动投放 3 台全息靶群，消除空场等待")
	dash_arena.enemies.clear()
	dash_arena.skills_used = 1
	dash_arena.tutorial.step(dash_arena, 0.016)
	check(dash_arena.tutorial.stage == 2 and dash_arena.board.available("分裂") >= 1 and dash_arena.board.available("索敌") >= 1 and dash_arena.selected == 2, "引导 3/6 自动提供「分裂+索敌」高光试装并预选空槽")
	# 第 22 波改装重心重构验证（v3.6）：整枪一键智能装卸、4 目标智能预测、靶场满配×3库存、整备实时试枪靶位
	var g_board := Circuit.new(0, 0)
	g_board.gun.fill("")
	check(g_board.smart_toggle_gun_part("暴击") and g_board.gun[9] == "暴击", "整枪一键装卸自动将「暴击」归入枪管·特效槽")
	check(g_board.smart_toggle_gun_part("速射") and g_board.gun[6] == "速射", "整枪一键装卸自动将「速射」归入顶针·节拍槽")
	check(g_board.smart_toggle_gun_part("慢射") and g_board.gun[6] == "慢射" and not ("速射" in g_board.gun), "整枪互斥件「慢射」一键无缝替换「速射」不报错")
	check(g_board.smart_toggle_gun_part("慢射") and g_board.gun[6] == "", "再次点击已装枪械件一键精准卸载")
	check(Circuit.PREDICT_GOALS.size() == 4, "智能预测支持 4 种战术目标（爆发/追猎/清场/续航）")
	var goal_ok := true
	var seek_has_seek := false
	var aoe_has_aoe := false
	for g_info in Circuit.PREDICT_GOALS:
		var gid: String = String(g_info.id)
		var gb := Circuit.new(0, 0)
		gb.bonus_watts = 6
		for fp in Circuit.FLIGHT_PARTS:
			gb.owned[fp] = 3
		for gp in Circuit.GUN_PARTS:
			gb.owned[gp] = 2
		gb.predict_best([], gid)
		if gb.verify_invariants() != "":
			goal_ok = false
		if gid == "seek" and ("索敌" in gb.grid or "反弹" in gb.grid):
			seek_has_seek = true
		if gid == "aoe" and ("爆炸" in gb.grid or "链雷" in gb.grid or "分裂" in gb.grid):
			aoe_has_aoe = true
	check(goal_ok and seek_has_seek and aoe_has_aoe, "4 目标智能预测均满足沙盒不变量且按目标差异化配装")
	p_lab.grant_lab_stock()
	var stock3_ok := true
	for fp in Circuit.FLIGHT_PARTS:
		if int(p_lab.board.owned.get(fp, 0)) != 3:
			stock3_ok = false
	for gp in Circuit.GUN_PARTS:
		if int(p_lab.board.owned.get(gp, 0)) != 2:
			stock3_ok = false
	check(stock3_ok, "训练靶场向玩家提供每个弹道模块 3 枚与每个枪械配件 2 枚")
	dash_arena.tutorial_mode = false
	dash_arena.return_to_tutorial = false
	dash_arena.return_to_shop = false
	dash_arena.predict_unlocked = true
	dash_arena.board.set_unlocked_list(Circuit.all_modules())
	var prev_total_dmg: float = dash_arena.total_damage
	var prev_kills: int = dash_arena.kills
	dash_arena.enter_intermission()
	check(dash_arena.enemies.size() == 3 and String(dash_arena.enemies[0].kind) == "dummy" and dash_arena.obstacles.size() == 1, "整备改装页自动部署 3 台全息标靶与掩体立柱供实时试枪")
	dash_arena.damage_enemy(0, 32.0, Vector2(492, 190))
	check(dash_arena.bench_hits.size() == 1 and dash_arena.enemies.size() == 3 and is_equal_approx(dash_arena.total_damage, prev_total_dmg) and dash_arena.kills == prev_kills, "整备靶位打靶实时记录 DPS 且不销毁标靶、不污染战役统计")
	dash_arena.apply_predict_goal("seek")
	check(dash_arena.current_predict_goal() == "seek" and not dash_arena.undo_snapshot.is_empty(), "整备页多目标智能预测一键切换「绕柱追猎」并保留事务撤销快照")
	# 第 23 波元气骑士风安全屋与紫晶单次限定验证（v3.7）：防进场误开火 + 严格靠近交互 + 地面 3 选 1 + 紫晶单次熔毁
	var ShopRoomRef = preload("res://scripts/shop_room.gd")
	dash_arena.setup_run(0, 1, 2027)
	check(dash_arena.require_fire_release, "进入战局默认开启松开左键门闩，彻底消除点击菜单按钮导致的进场误开火")
	dash_arena.wave = 1
	dash_arena.enemies.clear()
	dash_arena.pending_spawns.clear()
	dash_arena.spawn_portals.clear()
	dash_arena._physics_process(1.0 / 60.0)
	dash_arena.enter_exit_gate()
	check(dash_arena.phase == "hub" and not dash_arena.reward_claimed and dash_arena.reward_choices.size() == 3, "清空第 1 波后自动进入独立可走动整备安全屋并在地面投放 3 选 1 战利品底座")
	# 远处点击武器改装台与战利品必须被拦截并弹出指引，走近后才可交互！
	dash_arena.pilot = Vector2(920, 420)
	dash_arena.try_room_click(ShopRoomRef.WORKBENCH_RECT.get_center())
	check(dash_arena.phase == "hub" and dash_arena.interact_ping_t > 0.5, "人物远离武器改装台时点击不远程打开且触发高亮走近指引")
	dash_arena.try_room_click(ShopRoomRef.HUB_LOOT_SPOTS[0])
	check(not dash_arena.reward_claimed, "人物远离地面战利品底座时点击不可远程拾取")
	dash_arena.pilot = ShopRoomRef.HUB_LOOT_SPOTS[0] + Vector2(0, 32)
	dash_arena.try_room_click(ShopRoomRef.HUB_LOOT_SPOTS[0])
	check(dash_arena.reward_claimed and dash_arena.reward_choices.is_empty(), "人物走近战利品底座后点击顺利拾取并清空其余选项")
	dash_arena.pilot = Vector2(292, 390)
	dash_arena.try_room_click(ShopRoomRef.WORKBENCH_RECT.get_center())
	check(dash_arena.phase == "intermission" and dash_arena.return_to_hub, "人物走近武器改装台后点击成功打开改装界面并记录返回安全屋")
	dash_arena.modify("play")
	check(dash_arena.phase == "hub", "改装完成后一键无损返回整备安全屋")
	# 黑市商店同样严格要求靠近交互
	dash_arena.wave = 3
	dash_arena.credits = 200
	dash_arena.enter_hub(true, false)
	dash_arena.pilot = Vector2(980, 420)
	dash_arena.try_room_click(ShopRoomRef.ITEM_SPOTS[0])
	check(not bool(dash_arena.shop_stock[0].sold), "黑市商店远离商品时点击不可远程购买")
	dash_arena.pilot = ShopRoomRef.ITEM_SPOTS[0] + Vector2(0, 36)
	dash_arena.try_room_click(ShopRoomRef.ITEM_SPOTS[0])
	check(bool(dash_arena.shop_stock[0].sold), "黑市商店走近商品后点击成功购买")
	# v7.0 取消紫晶单次熔毁限制：紫晶裂变与常规蓝图均永久常驻复用
	var purple_bp: Dictionary = Roster.CUSTOM_BLUEPRINTS[3].spec.duplicate(true)
	var normal_bp: Dictionary = Roster.CUSTOM_BLUEPRINTS[0].spec.duplicate(true)
	check(not Roster.is_single_use_blueprint(purple_bp) and not Roster.is_single_use_blueprint(normal_bp), "v7.0 取消单次限制：紫晶裂变与常规蓝图均永久复用")
	dash_arena.board.bonus_watts = 10
	dash_arena.blueprints = [purple_bp.duplicate(true), normal_bp.duplicate(true)]
	dash_arena.enter_intermission()
	dash_arena.install_blueprint(0)
	check(dash_arena.armed_single_use_name() == "" and dash_arena.blueprints.size() == 2, "改装台装入紫晶裂变不再标为单次消耗")
	dash_arena.start_wave(2)
	dash_arena.enemies.clear()
	dash_arena.pending_spawns.clear()
	dash_arena.spawn_portals.clear()
	dash_arena._physics_process(1.0 / 60.0)
	dash_arena.enter_exit_gate()
	check(dash_arena.armed_single_use_name() == "" and dash_arena.board.grid.has(Circuit.CUSTOM) and dash_arena.blueprints.size() == 2, "紫晶裂变打完实战后永久保留不熔毁")
	# 第 24 波新手极简化改装验证（v3.8）：连续单点芯片自动串联 + 清空重搭撤销 + 战役右栏 3 键去重
	var auto_b := Circuit.new(0, 0)
	auto_b.bonus_watts = 6
	auto_b.clear_layer(false)
	for fp in Circuit.FLIGHT_PARTS:
		auto_b.owned[fp] = 3
	var s1: int = auto_b.smart_append_flight_part("分裂", 1)
	var s2: int = auto_b.smart_append_flight_part("索敌", s1)
	var s3: int = auto_b.smart_append_flight_part("加速", s2)
	var auto_p: Dictionary = auto_b.compile_plan()
	check(s1 == 1 and s2 == 2 and s3 == 3 and auto_p.resonances.any(func(r): return r.id == "cascade"), "新手连续单点弹道芯片无需手动选槽/旋转，自动沿 1→2→3 串联并触发共振")
	dash_arena.enter_intermission()
	dash_arena.modify("fpart:加速")
	check(dash_arena.panel_node.is_campaign_bench() and dash_arena.panel_node.actions().size() == 3 and not dash_arena.panel_node.actions().has("predict"), "战役整备页右栏精简为 3 键（升级/拆下/清空重搭），消除重复按钮与死电力按钮")
	dash_arena.modify("clear")
	check(dash_arena.board.grid.count("") == 11 and not dash_arena.undo_snapshot.is_empty(), "「清空重搭」一键清板并保留撤销快照")
	dash_arena.undo_last_build()
	check(dash_arena.board.grid.count("") < 11, "清空后点「↩ 撤销」无损还原原电路")
	# 第 25 波机师属性面板、枪械配件默认开局、难度波次扩容与商店 Bug 修复验证（v3.9）
	dash_arena.setup_run(0, 1, 2029) # 零式·霓虹, 难度 1 (7波)
	var gun_owned_0 := 0
	for gp in Circuit.GUN_PARTS:
		if int(dash_arena.board.owned.get(gp, 0)) > 0:
			gun_owned_0 += 1
	check(gun_owned_0 == 1 and int(dash_arena.board.owned.get("速射", 0)) == 1 and dash_arena.board.gun.has("速射"), "战役开局枪械配件仅含角色自带默认件「速射」，其余 11 件需局内获取")
	var st_snap: Dictionary = dash_arena.get_player_stats_snapshot()
	check(int(st_snap.owned_gun_parts) == 1 and int(st_snap.max_waves) == 7 and float(st_snap.eff_dps) > 10.0 and int(st_snap.damage_mult_pct) >= 100, "机师实时属性面板快照准确汇总护甲/倍率/DPS/已获取枪械件数")
	var key_i := InputEventKey.new()
	key_i.keycode = KEY_I
	key_i.pressed = true
	dash_arena._unhandled_input(key_i)
	check(dash_arena.stats_open, "按 I 键正确打开机师实时属性面板")
	dash_arena._unhandled_input(key_i)
	check(not dash_arena.stats_open, "再按 I 键关闭机师实时属性面板")
	# 五档战役长度
	var expected_waves := [7, 8, 9, 10, 12]
	var waves_ok := true
	for d_lv in range(1, 6):
		dash_arena.setup_run(1, d_lv, 2030 + d_lv)
		if dash_arena.campaign_max_waves() != expected_waves[d_lv - 1]:
			waves_ok = false
	check(waves_ok and dash_arena.is_boss_wave(6) and dash_arena.is_boss_wave(12) and dash_arena.is_midboss_wave(3) and not dash_arena.is_midboss_wave(6) and dash_arena.is_midboss_wave(9), "战役扩容为 7/8/9/10/12 波，先遣主脑优先于指挥官")
	# 商店 Bug 修复回归：点击底栏「[F / 点击] 购买」真实成交 + 单一最近焦点不串行 + 沙袋索敌 + 全齐枪械件不刷重复货
	dash_arena.wave = 3
	dash_arena.credits = 200
	dash_arena.enter_hub(true, false)
	dash_arena.pilot = ShopRoomRef.ITEM_SPOTS[1] + Vector2(0, 42)
	var near_chk: Dictionary = ShopRoomRef.nearest_interactable(dash_arena.pilot, dash_arena.shop_stock, dash_arena.shop_refresh_cost, true, dash_arena.reward_choices, dash_arena.reward_claimed)
	check(String(near_chk.get("kind", "")) == "item" and int(near_chk.get("index", -1)) == 1, "商店交互圈收紧后单一最近焦点精准锁定目标商品，不与相邻排冲突")
	dash_arena.try_room_click(ShopRoomRef.FOCUS_CTA_RECT.get_center())
	check(bool(dash_arena.shop_stock[1].sold), "点击商店底部浮窗「[F / 点击] 购买」按钮直接成交且不走火")
	var test_b := {"p": Vector2(400, 300), "v": Vector2.RIGHT * 200.0, "seen": []}
	dash_arena.retarget(test_b)
	check(test_b.v == Vector2.RIGHT * 200.0, "默认Ⅰ级 retarget 不锁定 220px 外的全息沙袋")
	test_b.p = ShopRoomRef.DUMMY_POS + Vector2(132, 176)
	dash_arena.retarget(test_b)
	check(test_b.v.normalized().dot(test_b.p.direction_to(ShopRoomRef.DUMMY_POS)) > 0.99, "安全屋/黑市在 220px 边界内精准导向全息沙袋")
	for gp in Circuit.GUN_PARTS:
		dash_arena.board.owned[gp] = 1
	var full_stock: Array = ShopRoomRef.generate_stock(dash_arena.board, dash_arena.rng, 3, false)
	check(String(full_stock[1].kind) == "dmg", "集齐全部枪械配件后黑市不再刷新重复配件，自动替换为伤害强化件")
	# 第 26 波智能推荐去重、羁绊图鉴进度与激光绕柱/近距/穿透链锁索敌验证（v4.0）
	var predict_caps_ok := true
	for g_info in Circuit.PREDICT_GOALS:
		var pb := Circuit.new(1, 1)
		pb.bonus_watts = 6
		for fp in Circuit.FLIGHT_PARTS:
			pb.owned[fp] = 3
		for gp in Circuit.GUN_PARTS:
			pb.owned[gp] = 2
		pb.predict_best([], String(g_info.id))
		for fp in Circuit.FLIGHT_PARTS:
			if pb.grid.count(fp) > 2:
				predict_caps_ok = false
	check(predict_caps_ok, "全部 4 目标智能预测每款弹道芯片最多推荐 2 枚")
	var pen_b := Circuit.new(0, 0)
	pen_b.owned["索敌"] = 3
	pen_b.clear_layer(false)
	pen_b.equip(false, 1, "索敌")
	var sc_one: float = pen_b.evaluate_build_score("seek")
	pen_b.equip(false, 2, "索敌")
	var sc_two: float = pen_b.evaluate_build_score("seek")
	check(sc_two > sc_one, "第二枚索敌提高追猎评分")
	# 羁绊配方图鉴与实时差 1 枚提示验证
	var prog_b := Circuit.new(0, 0)
	prog_b.owned["分裂"] = 2; prog_b.owned["索敌"] = 2
	prog_b.clear_layer(false)
	prog_b.equip(false, 1, "分裂")
	var pr1: Array = prog_b.resonance_progress()
	check(pr1.size() == 12 and bool(pr1[0].almost) and not bool(pr1[0].active) and String(pr1[0].need).contains("索敌"), "羁绊图鉴准确识别「聚焦裂变」差 1 枚索敌并提示库存状态")
	prog_b.clear_layer(false)
	prog_b.equip(false, 1, "索敌"); prog_b.equip(false, 2, "分裂")
	var pr_rev: Array = prog_b.resonance_progress()
	check(bool(pr_rev[0].active),"常驻属性索敌放前面同样直接激活「聚焦裂变」")
	dash_arena.enter_intermission()
	var key_h := InputEventKey.new()
	key_h.keycode = KEY_H
	key_h.pressed = true
	dash_arena._unhandled_input(key_h)
	check(dash_arena.res_guide_open, "整备页按 H 键顺利打开「羁绊配方图鉴」弹窗")
	dash_arena._unhandled_input(key_h)
	check(not dash_arena.res_guide_open, "再按 H 键关闭「羁绊配方图鉴」弹窗")
	# 激光索敌三大升级：智能绕柱避障、近距陡角防绕圈、穿透即时链锁多目标
	var BeamRef = preload("res://scripts/beam.gd")
	var lb_board := Circuit.new(1, 1)
	lb_board.clear_layer(false)
	lb_board.gun.fill("")
	lb_board.equip(false, 1, "索敌")
	lb_board.equip(true, 9, "穿透")
	lb_board.equip(true, 10, "高速")
	var lb_plan: Dictionary = lb_board.compile_plan()
	var beam_obs = BeamRef.new()
	var pillar := [Rect2(360, 315, 36, 90)]
	for _bf in 40:
		beam_obs.trace(lb_plan, Vector2(180, 360), Vector2.RIGHT, 1.4, [Vector2(540, 360)], [100.0], Rect2(26, 66, 1228, 628), false, 1.0 / 60.0, pillar)
	check(not beam_obs.contacts.is_empty() and int(beam_obs.contacts[0].target) == 0, "升级版激光索敌自动沿安全柱角绕过掩体并精准命中柱后敌机")
	var beam_close = BeamRef.new()
	for _cf in 35:
		beam_close.trace(lb_plan, Vector2(220, 360), Vector2.RIGHT, 1.2, [Vector2(310, 260)], [100.0], Rect2(26, 66, 1228, 628), false, 1.0 / 60.0)
	check(not beam_close.contacts.is_empty(), "升级版激光索敌近距陡角自适应收口，彻底告别贴脸绕圈脱靶")
	var beam_chain = BeamRef.new()
	for _chf in 45:
		beam_chain.trace(lb_plan, Vector2(180, 360), Vector2.RIGHT, 1.5, [Vector2(420, 330), Vector2(540, 415)], [100.0, 100.0], Rect2(26, 66, 1228, 628), false, 1.0 / 60.0)
	check(beam_chain.contacts.size() == 2, "穿透索敌激光命中首个目标后立即清锁，连续弧线链锁第 2 台敌机")
	# 第 27 波全模块满配自动转金币、激光专属灼烧命中音效与武器赋能主动技验证（v4.1）
	check(Circuit.module_collect_cap("索敌") == 3 and Circuit.module_collect_cap("命散") == 3 and Circuit.module_collect_cap("速射") == 1, "索敌、命散库存上限 3 枚，枪械件 1 枚")
	check(Circuit.module_gold_value("加速") == 14 and Circuit.module_gold_value("索敌") == 20 and Circuit.module_gold_value("分裂") == 28, "满配溢出折现按 T1/T2/T3 三档发放 14G/20G/28G")
	dash_arena.setup_run(0, 1, 2041)
	dash_arena.credits = 100
	dash_arena.board.owned["加速"] = 3
	dash_arena.board.owned["分裂"] = 3
	dash_arena.board.owned["索敌"] = 1
	for n in [2, 3]:
		var grant: Dictionary = dash_arena.grant_module_or_gold("索敌")
		check(not grant.converted and dash_arena.board.owned["索敌"] == n, "第 %d 枚索敌入库" % n)
	dash_arena.board.owned["速射"] = 1
	var c_acc: Dictionary = dash_arena.grant_module_or_gold("加速")
	var c_spl: Dictionary = dash_arena.grant_module_or_gold("分裂")
	var c_sek: Dictionary = dash_arena.grant_module_or_gold("索敌")
	var c_gun: Dictionary = dash_arena.grant_module_or_gold("速射")
	check(bool(c_acc.converted) and int(c_acc.gold) == 14 and int(dash_arena.board.owned["加速"]) == 3 and bool(c_spl.converted) and int(c_spl.gold) == 28 and bool(c_sek.converted) and int(c_sek.gold) == 20 and bool(c_gun.converted) and int(c_gun.gold) == 14 and dash_arena.credits == 176, "满配弹道模块(3枚)与枪械配件(1枚)再次获取均自动转化为金币且库存不溢出")
	# 实战掉落物拾取与波次奖励 3 选 1 均触发满配自动转金币
	dash_arena.pickups = [{"p": dash_arena.pilot, "life": 0.0, "type": "part", "kind": "分裂", "label": "分裂", "color": Color.GOLD}]
	var cr_before_drop: int = dash_arena.credits
	dash_arena.collect_drops(0.016)
	check(dash_arena.credits == cr_before_drop + 28 and int(dash_arena.board.owned["分裂"]) == 3, "实战拾取已满 3 枚的「分裂」掉落物自动转为 +28G")
	dash_arena.phase = "hub"
	dash_arena.reward_claimed = false
	dash_arena.reward_choices = [{"kind": "flight_pack", "title": "弹道芯片补给", "color": Color.CYAN, "parts": ["加速", "索敌"]}]
	var cr_before_rew: int = dash_arena.credits
	dash_arena.claim_reward(0)
	check(dash_arena.credits == cr_before_rew + 34 and int(dash_arena.board.owned["加速"]) == 3 and int(dash_arena.board.owned["索敌"]) == 3, "拾取波次 3 选 1 已满配芯片包自动折算为 14G+20G=+34G")
	# 重复常驻蓝图自动转 +36G，单次紫晶芯片仍允许携带多枚备用
	var reuse_bp: Dictionary = Roster.CUSTOM_BLUEPRINTS[0].spec
	var once_bp: Dictionary = Roster.CUSTOM_BLUEPRINTS[3].spec
	dash_arena.blueprints.clear()
	var bp1: Dictionary = dash_arena.grant_blueprint_or_gold(reuse_bp)
	var cr_bp0: int = dash_arena.credits
	var bp2: Dictionary = dash_arena.grant_blueprint_or_gold(reuse_bp)
	dash_arena.grant_blueprint_or_gold(once_bp)
	var bp_once2: Dictionary = dash_arena.grant_blueprint_or_gold(once_bp)
	check(not bool(bp1.converted) and bool(bp2.converted) and dash_arena.credits == cr_bp0 and bool(bp_once2.converted) and dash_arena.blueprints.size() == 2, "v7.0 试制芯片全部永久常驻，已持有蓝图不再重复入库")
	# 全弹道模块全满时黑市 Slot 1 自动转为射速强化件
	for fp in Circuit.FLIGHT_PARTS:
		dash_arena.board.owned[fp] = Circuit.module_collect_cap(fp)
	var max_fl_stock: Array = ShopRoomRef.generate_stock(dash_arena.board, dash_arena.rng, 3, false)
	check(String(max_fl_stock[0].kind) == "rate", "全部弹道模块达收集上限后黑市 1 号货位自动转为超频射速件")
	# 激光专属灼烧命中音效波形校验
	check("laser_hit" in Sfx.sample_names() and "laser_hit_full" in Sfx.sample_names() and Sfx.sample_bytes("laser_hit") > 500 and Sfx.sample_bytes("laser_hit_full") > 500, "程序化音效引擎新增专属高能激光灼烧命中音效 laser_hit / laser_hit_full")
	# 武器赋能主动技验证：改装后武器倍率与词条同步显著提升绯刃斩击与星织折光塔实战伤害
	dash_arena.setup_run(2, 1, 2042) # 绯刃 · 过载
	dash_arena.board.clear_layer(false)
	dash_arena.board.gun.fill("")
	dash_arena.plan = dash_arena.board.compile_plan()
	var sp_bare: Dictionary = dash_arena.weapon_skill_profile()
	dash_arena.start_wave(1)
	dash_arena.obstacles.clear()
	dash_arena.enemies = [dash_arena.make_enemy("boss", dash_arena.pilot + Vector2(120, 0))]
	var hp_bare0: float = float(dash_arena.enemies[0].hp)
	dash_arena.skill_cd = 0.0
	dash_arena.trigger_skill()
	var dealt_bare: float = hp_bare0 - float(dash_arena.enemies[0].hp)
	# 深度改装同一把武器（分裂+索敌+链雷+扇射+速射+暴击）
	dash_arena.setup_run(2, 1, 2042)
	for fp in Circuit.FLIGHT_PARTS:
		dash_arena.board.owned[fp] = 3
	for gp in Circuit.GUN_PARTS:
		dash_arena.board.owned[gp] = 1
	dash_arena.board.bonus_watts = 10
	dash_arena.board.clear_layer(false)
	dash_arena.board.gun.fill("")
	dash_arena.board.equip(false, 1, "分裂")
	dash_arena.board.equip(false, 2, "索敌")
	dash_arena.board.equip(false, 3, "链雷")
	dash_arena.board.equip(false, 4, "穿甲")
	dash_arena.board.smart_toggle_gun_part("扇射")
	dash_arena.board.smart_toggle_gun_part("速射")
	dash_arena.board.smart_toggle_gun_part("暴击")
	dash_arena.plan = dash_arena.board.compile_plan()
	var sp_mod: Dictionary = dash_arena.weapon_skill_profile()
	var snap_mod: Dictionary = dash_arena.get_player_stats_snapshot()
	dash_arena.start_wave(1)
	dash_arena.obstacles.clear()
	dash_arena.enemies = [dash_arena.make_enemy("boss", dash_arena.pilot + Vector2(120, 0)), dash_arena.make_enemy("scout", dash_arena.pilot + Vector2(170, 90))]
	var hp_mod0: float = float(dash_arena.enemies[0].hp)
	var sc_chain0: float = float(dash_arena.enemies[1].hp)
	dash_arena.skill_energy = 2.0
	dash_arena.trigger_skill()
	var dealt_mod: float = hp_mod0 - float(dash_arena.enemies[0].hp)
	check(float(sp_bare.dmg_scale) <= 1.02 and float(sp_mod.dmg_scale) > 1.0 and sp_mod.dmg_scale <= 1.85 and float(snap_mod.skill_dmg_scale) == float(sp_mod.dmg_scale) and dealt_mod > dealt_bare and float(dash_arena.enemies[1].hp) == sc_chain0, "改装武器强化主动技数值倍率与暴击/穿甲，技能攻击绝不触发链雷特效")
	# 星织·棱镜激光改装同样同步强化「全息折光塔」的伤害、攻速与链雷词条
	dash_arena.setup_run(1, 1, 2043)
	for fp in Circuit.FLIGHT_PARTS:
		dash_arena.board.owned[fp] = 3
	for gp in Circuit.GUN_PARTS:
		dash_arena.board.owned[gp] = 1
	dash_arena.board.bonus_watts = 10
	dash_arena.board.clear_layer(false)
	dash_arena.board.gun.fill("")
	dash_arena.board.equip(false, 1, "分裂")
	dash_arena.board.equip(false, 2, "索敌")
	dash_arena.board.equip(false, 3, "链雷")
	dash_arena.board.smart_toggle_gun_part("扇射")
	dash_arena.board.smart_toggle_gun_part("速射")
	dash_arena.plan = dash_arena.board.compile_plan()
	var sp_prism: Dictionary = dash_arena.weapon_skill_profile()
	dash_arena.start_wave(1)
	dash_arena.obstacles.clear()
	dash_arena.enemies = [dash_arena.make_enemy("boss", dash_arena.pilot + Vector2(180, 0)), dash_arena.make_enemy("scout", dash_arena.pilot + Vector2(230, 35))]
	var p_hp0: float = float(dash_arena.enemies[0].hp)
	var p_sc0: float = float(dash_arena.enemies[1].hp)
	dash_arena.skill_energy = 2.0
	dash_arena.trigger_skill()
	dash_arena.advance_pylons(0.20)
	check(float(sp_prism.dmg_scale) > 1.0 and sp_prism.dmg_scale <= 1.85 and float(sp_prism.rate_scale) >= 1.20 and (p_hp0 - float(dash_arena.enemies[0].hp)) > 11.0 and float(dash_arena.enemies[1].hp) == p_sc0, "星织·棱镜专属激光改装强化全息折光塔数值伤害与射速，且不触发链雷特效")
	# 第 28 波验证（v4.1.1）：实弹索敌、激光索敌（含穿透链锁）与折光塔均优先锁定场上道具（充能球/过载晶簇）
	dash_arena.setup_run(1, 1, 2044) # 星织·棱镜
	dash_arena.board.clear_layer(false)
	dash_arena.board.gun.fill("")
	dash_arena.board.owned["索敌"] = 1; dash_arena.board.owned["穿透"] = 1; dash_arena.board.owned["高速"] = 1
	dash_arena.board.equip(false, 1, "索敌")
	dash_arena.board.smart_toggle_gun_part("穿透")
	dash_arena.board.smart_toggle_gun_part("高速")
	dash_arena.plan = dash_arena.board.compile_plan()
	dash_arena.start_wave(2)
	dash_arena.obstacles.clear()
	dash_arena.pilot = Vector2(200, 360)
	dash_arena.aim = Vector2.RIGHT
	dash_arena.enemies = [dash_arena.make_enemy("scout", Vector2(360, 420))]
	dash_arena.props = [{"id": -777, "kind": "capacitor", "p": Vector2(440, 290), "hp": 34.0, "max_hp": 34.0, "radius": 18.0, "flash": 0.0}]
	# 1) 实弹索敌优先锁充能球，穿透记录 seen 后再转锁敌机
	var pb_prop := {"p": Vector2(240, 360), "v": Vector2.RIGHT * 240.0, "seen": []}
	dash_arena.retarget(pb_prop)
	var to_cap: Vector2 = Vector2(240, 360).direction_to(Vector2(440, 290))
	var to_en: Vector2 = Vector2(240, 360).direction_to(Vector2(360, 420))
	check(pb_prop.v.normalized().dot(to_cap) > 0.99, "实弹索敌在敌机更近时仍优先锁定场上充能球道具")
	pb_prop.seen.append(-777)
	dash_arena.retarget(pb_prop)
	check(pb_prop.v.normalized().dot(to_en) > 0.99, "穿透实弹击中充能球后自动转锁剩余敌机")
	# 2) 激光索敌优先弯向并命中充能球，且穿透激光紧接着链锁敌机
	var cap_hp0: float = float(dash_arena.props[0].hp)
	var en_hp0: float = float(dash_arena.enemies[0].hp)
	for _lf in 45:
		dash_arena.sustain_beam(1.0 / 60.0)
	check(dash_arena.props.is_empty() or float(dash_arena.props[0].hp) < cap_hp0, "索敌激光优先曲线锁定并持续灼烧场上充能球道具")
	check(float(dash_arena.enemies[0].hp) < en_hp0, "穿透索敌激光击中场上道具后无缝链锁后方敌机")
	# 3) 星织全息折光塔同样优先射击场上充能球/晶簇
	dash_arena.props = [{"id": -778, "kind": "crystal", "p": Vector2(380, 310), "hp": 38.0, "max_hp": 38.0, "radius": 18.0, "flash": 0.0}]
	dash_arena.enemies = [dash_arena.make_enemy("boss", Vector2(320, 360))]
	var cry_hp0: float = float(dash_arena.props[0].hp)
	var boss_p_hp0: float = float(dash_arena.enemies[0].hp)
	dash_arena.pylons = [{"p": Vector2(280, 360), "life": 5.0, "max_life": 5.0, "fire_cd": 0.05}]
	dash_arena.advance_pylons(0.10)
	check(float(dash_arena.props[0].hp) < cry_hp0 and is_equal_approx(float(dash_arena.enemies[0].hp), boss_p_hp0), "星织全息折光塔同样优先锁定场上战术道具而非近处敌机")
	# 常驻索敌与常驻偏折协同，普通目标仍按准星或索敌方向飞行。
	# 1) 实弹：同装「偏折 + 索敌」面对上方目标时，经过偏折节点不被顺时针打偏，依然锁向目标
	dash_arena.setup_run(0, 1, 2045)
	dash_arena.board.owned["偏折"] = 1; dash_arena.board.owned["索敌"] = 1
	dash_arena.board.clear_layer(false); dash_arena.board.gun.fill("")
	dash_arena.board.equip(false, 1, "偏折"); dash_arena.board.equip(false, 2, "索敌")
	dash_arena.plan = dash_arena.board.compile_plan()
	check(int(dash_arena.plan.seek) == 1 and dash_arena.plan.timing[2] == 0 and dash_arena.plan.steps.is_empty() and dash_arena.plan.timing[1] == 0, "实弹「索敌」为常驻属性（timing==0）且与偏折均不占时序步")
	dash_arena.start_wave(1)
	dash_arena.obstacles.clear(); dash_arena.props.clear()
	dash_arena.pilot = Vector2(200, 360); dash_arena.aim = Vector2.RIGHT
	dash_arena.enemies = [dash_arena.make_enemy("boss", Vector2(460, 260))]
	var eb_hp0: float = float(dash_arena.enemies[0].hp)
	dash_arena.fire()
	for _pf in 90:
		dash_arena.advance_shots(1.0 / 60.0)
	check(float(dash_arena.enemies[0].hp) < eb_hp0, "实弹同装偏折与索敌时，索敌逻辑大于偏折，精准命中上方敌机不被偏折打偏")
	# 2) 空场保持准星方向。
	dash_arena.enemies.clear(); dash_arena.shots.clear()
	dash_arena.cooldown = 0.0
	dash_arena.fire()
	for _ef2 in 16:
		dash_arena.advance_shots(1.0 / 60.0)
	check(not dash_arena.shots.is_empty() and dash_arena.shots[0].v.y == 0.0, "场上无任何索敌目标时，保持准星方向")
	# 3) 激光：同装「偏折 + 索敌」面对上方目标，索敌压过偏折平滑锁定并命中上方目标
	dash_arena.setup_run(1, 1, 2046)
	dash_arena.board.owned["偏折"] = 1; dash_arena.board.owned["索敌"] = 1
	dash_arena.board.clear_layer(false); dash_arena.board.gun.fill("")
	dash_arena.board.equip(false, 1, "偏折"); dash_arena.board.equip(false, 2, "索敌")
	dash_arena.plan = dash_arena.board.compile_plan()
	dash_arena.start_wave(1)
	dash_arena.obstacles.clear(); dash_arena.props.clear()
	dash_arena.pilot = Vector2(200, 360); dash_arena.aim = Vector2.RIGHT
	dash_arena.enemies = [dash_arena.make_enemy("boss", Vector2(440, 265))]
	var lb_hp0: float = float(dash_arena.enemies[0].hp)
	for _lf2 in 50:
		dash_arena.sustain_beam(1.0 / 60.0)
	check(int(dash_arena.plan.seek) == 2 and dash_arena.plan.timing[2] == 0 and float(dash_arena.enemies[0].hp) < lb_hp0, "激光同装偏折与索敌时，索敌作为常驻属性压过偏折，精准锁定并命中上方敌机")
	# 第 30 波验证（v4.3）：平行红蓝光默认态 + 反弹超强紫光（+35%）+ 收束直融紫光 + 高分支防吞 + 零假反射白圈
	var bp_purple: Dictionary = Roster.CUSTOM_BLUEPRINTS[3].spec # 紫晶裂变
	dash_arena.setup_run(1, 1, 2047)
	dash_arena.board.bonus_watts = 20
	for fp in Circuit.FLIGHT_PARTS: dash_arena.board.owned[fp] = 3
	for gp in Circuit.GUN_PARTS: dash_arena.board.owned[gp] = 1
	dash_arena.board.clear_layer(false); dash_arena.board.gun.fill("")
	dash_arena.board.equip(false, 1, "索敌")
	check(dash_arena.board.install(2, bp_purple) == "", "星织成功装入「索敌 + 紫晶裂变」")
	dash_arena.plan = dash_arena.board.compile_plan()
	dash_arena.start_wave(1)
	dash_arena.obstacles.clear(); dash_arena.props.clear()
	dash_arena.pilot = Vector2(200, 360)
	dash_arena.enemies = [dash_arena.make_enemy("boss", Vector2(520, 230)), dash_arena.make_enemy("boss", Vector2(520, 490))]
	# 1a) 无「收束」直射：平行红蓝双光不自动融合
	dash_arena.aim = Vector2.RIGHT
	for _pf_s in 50:
		dash_arena.sustain_beam(1.0 / 60.0)
	check(dash_arena.beam.fused_events.is_empty(), "无「收束」直射时射出平行红蓝光，不自动合成紫光")
	# 1b) 无「收束」斜射弹墙（或打 45° 折射镜）：反弹后交叉合成更强力的超强紫光 (+35%)，再由紫光束曲线连锁双目标！
	dash_arena.stop_beam()
	dash_arena.ammo = dash_arena.plan.capacity
	dash_arena.aim = Vector2(0.72, -0.69).normalized()
	var pf_hp0: float = float(dash_arena.enemies[0].hp)
	var pf_hp1: float = float(dash_arena.enemies[1].hp)
	for _pf_b in 70:
		dash_arena.sustain_beam(1.0 / 60.0)
	var has_bank_super := false
	for fev in dash_arena.beam.fused_events:
		if bool(fev.get("super_fused", false)):
			has_bank_super = true
	check(has_bank_super and float(dash_arena.enemies[0].hp) < pf_hp0 and float(dash_arena.enemies[1].hp) < pf_hp1, "无收束平行红蓝光借顶墙反弹合成超强紫光，且随后由索敌紫光束曲线连穿双目标")
	# 1c) 装「收束」直射：直接出膛收敛合成紫光并曲线锁敌双目标
	dash_arena.board.smart_toggle_gun_part("收束")
	dash_arena.plan = dash_arena.board.compile_plan()
	dash_arena.stop_beam()
	dash_arena.ammo = dash_arena.plan.capacity
	dash_arena.aim = Vector2.RIGHT
	var pf2_hp0: float = float(dash_arena.enemies[0].hp)
	var pf2_hp1: float = float(dash_arena.enemies[1].hp)
	for _pf_f in 60:
		dash_arena.sustain_beam(1.0 / 60.0)
	var has_purp_seek := false
	for pth in dash_arena.beam.paths:
		if pth.tone == "purple":
			has_purp_seek = true
	check(not dash_arena.beam.fused_events.is_empty() and has_purp_seek and float(dash_arena.enemies[0].hp) < pf2_hp0 and float(dash_arena.enemies[1].hp) < pf2_hp1, "装「收束」后红蓝直射即融为紫光束，再曲线连锁双目标")
	# 2) 高分支满载（扇射+收束+分裂+紫晶裂变）：branches 不再吞掉紫光束且零残留红蓝假反射白圈
	dash_arena.board.clear_layer(false); dash_arena.board.gun.fill("")
	dash_arena.board.equip(false, 1, "分裂")
	dash_arena.board.install(2, bp_purple)
	dash_arena.board.smart_toggle_gun_part("扇射")
	dash_arena.board.smart_toggle_gun_part("收束")
	dash_arena.plan = dash_arena.board.compile_plan()
	dash_arena.stop_beam()
	dash_arena.ammo = dash_arena.plan.capacity
	for _hf in 60:
		dash_arena.sustain_beam(1.0 / 60.0)
	var p_cnt_high := 0
	for pth in dash_arena.beam.paths:
		if pth.tone == "purple":
			p_cnt_high += 1
	var ghost_ref := false
	for rf in dash_arena.beam.reflections:
		if String(rf.get("tone", "")) in ["red", "blue"]:
			var rf_bid: int = int(rf.get("branch_id", -1))
			var alive_rf := false
			for rp in dash_arena.beam.raw_paths:
				if not rp.dropped and int(rp.branch_id) == rf_bid and float(rf.get("time", 0.0)) <= float(rp.times[-1]) + 0.001:
					alive_rf = true
					break
			if not alive_rf:
				ghost_ref = true
	check(dash_arena.beam.fused_events.size() == 3 and p_cnt_high >= 3 and not ghost_ref, "高分支扇射+收束+分裂下融合不再因 branches 触顶丢失紫光束，且零残留红蓝假反射白圈")
	# 3) 双星超新星（配收束 + 双分裂 + 索敌）：红蓝仅保留枪口 24px 汇聚短束（R=1, B=1），绝不泄漏残余红蓝分叉，且由紫光束完整继承双分裂并绽放环绕星！
	var bp_nova: Dictionary = Roster.CUSTOM_BLUEPRINTS[5].spec # 双星超新星
	dash_arena.board.clear_layer(false); dash_arena.board.gun.fill("")
	dash_arena.board.equip(false, 1, "索敌")
	dash_arena.board.equip(false, 2, "分裂")
	dash_arena.board.equip(false, 3, "重弹")
	dash_arena.board.equip(false, 7, "分裂")
	dash_arena.board.install(6, bp_nova)
	dash_arena.board.smart_toggle_gun_part("收束")
	dash_arena.plan = dash_arena.board.compile_plan()
	dash_arena.stop_beam()
	dash_arena.ammo = dash_arena.plan.capacity
	dash_arena.shots.clear()
	for _nf in 80:
		dash_arena.sustain_beam(1.0 / 60.0)
	var nova_r := 0; var nova_b := 0; var nova_psplit := 0
	for pth in dash_arena.beam.paths:
		if pth.tone == "red": nova_r += 1
		elif pth.tone == "blue": nova_b += 1
		elif pth.tone == "purple" and pth.split: nova_psplit += 1
	var has_burn_zone := false
	for s_z in dash_arena.shots:
		if bool(s_z.get("burn_zone", false)):
			has_burn_zone = true
			break
	check(not dash_arena.beam.fused_events.is_empty() and nova_r == 1 and nova_b == 1 and nova_psplit >= 4 and has_burn_zone, "收束+双星超新星+双分裂绝不泄漏红蓝散射残支，由紫光束完整继承全部分裂并点燃星焰燃烧区")

	# v4.4 专项回归：星环改版为持久星焰燃烧区（伤害平衡、持续时间延长至 2.2x+） + 一键切到新人 / 恢复原档
	var bp_star_ring: Dictionary = Roster.CUSTOM_BLUEPRINTS[1].spec # 星环
	dash_arena.board = Circuit.new(0, 0)
	dash_arena.board.gun.fill("")
	dash_arena.board.grid.fill("")
	dash_arena.board.grid[0] = "枪械"
	dash_arena.board.install(1, bp_star_ring)
	dash_arena.plan = dash_arena.board.compile_plan()
	dash_arena.phase = "combat"
	dash_arena.enemies.clear()
	dash_arena.shots.clear()
	dash_arena.props.clear()
	dash_arena.enemies.append({"id": 9901, "kind": "heavy", "elite": "", "p": Vector2(400, 360), "v": Vector2.ZERO, "hp": 120.0, "max_hp": 120.0, "shield_hp": 0.0, "shield_max": 0.0, "shield_angle": PI, "radius": 20.0, "speed": 0.0, "flash": 0.0, "fire_cd": 99.0, "ai_t": 0.0, "telegraph": 0.0, "aim_dir": Vector2.LEFT, "boss_phase": 1})
	dash_arena.enemies.append({"id": 9902, "kind": "scout", "elite": "", "p": Vector2(438, 360), "v": Vector2.ZERO, "hp": 120.0, "max_hp": 120.0, "shield_hp": 0.0, "shield_max": 0.0, "shield_angle": PI, "radius": 16.0, "speed": 0.0, "flash": 0.0, "fire_cd": 99.0, "ai_t": 0.0, "telegraph": 0.0, "aim_dir": Vector2.LEFT, "boss_phase": 1})
	dash_arena.spawn_orbit_ring(Vector2(400, 360), 15.0 * 0.30, bp_star_ring.steps[2])
	check(dash_arena.shots.size() == 1 and bool(dash_arena.shots[0].get("burn_zone", false)) and float(dash_arena.shots[0].max_life) >= 2.6, "星环在原位置生成星焰燃烧区且持续时间 >= 2.6s（显著久于原 1.2s）")
	for _bf in 120:
		dash_arena.advance_shots(1.0 / 60.0)
	check(dash_arena.shots.size() == 1 and bool(dash_arena.shots[0].get("burn_zone", false)), "星焰燃烧区在 2.0s 时依然持续灼烧")
	for _bf2 in 50:
		dash_arena.advance_shots(1.0 / 60.0)
	var burn_dmg_center: float = 120.0 - float(dash_arena.enemies[0].hp)
	var burn_dmg_edge: float = 120.0 - float(dash_arena.enemies[1].hp)
	check(dash_arena.shots.is_empty() and burn_dmg_center >= 26.0 and burn_dmg_center <= 36.0 and absf(burn_dmg_center - burn_dmg_edge) < 0.01, "星焰燃烧区总伤在 26~36 之间、覆盖区域中心与边缘并正常消散")

	# 一键切到新人 & 自动备份恢复原档（独立临时存档，绝不覆盖用户真实进度）
	var tmp_p := "user://smoke_v59_test_v44_profile_%d.json" % OS.get_process_id()
	var tmp_b := "user://smoke_v59_test_v44_backup_%d.json" % OS.get_process_id()
	var vet_p := Profile.activate_cheat_chara(tmp_p)
	Profile.set_bgm_track("rain", tmp_p)
	Profile.set_shake_prefs(true, false, tmp_p)
	check(not Profile.is_newcomer_state(vet_p) and vet_p.unlocked_modules.size() == Circuit.all_modules().size(), "测试老档已全解锁")
	var new_p := Profile.switch_to_newcomer(tmp_p, tmp_b)
	check(Profile.is_newcomer_state(new_p) and Profile.has_veteran_backup(tmp_b) and not bool(new_p.tutorial_done) and not bool(new_p.cheat_unlocked) and new_p.unlocked_modules.size() == Circuit.STARTER_UNLOCKED.size() and String(new_p.bgm_track) == "rain" and not bool(new_p.blast_shake_enabled), "一键切到新人重置为 9 枚入门芯片与未过引导状态、保留音乐/震动偏好并自动备份原档")
	var rest := Profile.restore_veteran_backup(tmp_p, tmp_b)
	check(bool(rest.restored) and not Profile.has_veteran_backup(tmp_b) and not Profile.is_newcomer_state(rest.profile) and rest.profile.unlocked_modules.size() == Circuit.all_modules().size() and bool(rest.profile.tutorial_done), "一键恢复原档完整还原全部模块与成就并清理临时备份")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_p))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_b))
	check(not game.newcomer_badge_btn().intersects(game.title_btn(3)) and not game.setup_newcomer_btn().intersects(Rect2(812, 44, 248, 36)), "标题页与出击整备页的「切到新人」按钮均与邻近控件零重叠")

	# v4.5 专项回归：电路板鼠标拖放交互（货架拖入/替换、槽位互换保留Ⅱ级、空槽拖移、拖出拆下、整枪同部位拖排、蓝图直拖）
	var drag_lab = load("res://scenes/lab.tscn").instantiate()
	drag_lab.simulation = true
	root.add_child(drag_lab)
	drag_lab.grant_lab_stock()
	drag_lab.board.clear_layer(false)
	drag_lab.board.clear_layer(true)
	drag_lab.plan = drag_lab.board.compile_plan()
	var dpanel = drag_lab.get_node("CircuitPanel")
	dpanel.visible = true
	# 1) 货架拖放到指定弹道槽（分裂 -> 槽 1，加速 -> 槽 2，重弹替换槽 2）
	var sh_split: Vector2 = dpanel.shelf(Circuit.FLIGHT_PARTS.find("分裂")).get_center()
	var sh_spd: Vector2 = dpanel.shelf(Circuit.FLIGHT_PARTS.find("加速")).get_center()
	var sh_hvy: Vector2 = dpanel.shelf(Circuit.FLIGHT_PARTS.find("重弹")).get_center()
	check(dpanel.begin_pointer(sh_split), "可从货架抓起「分裂」芯片")
	dpanel.update_drag(dpanel.cell(1))
	check(dpanel.is_dragging(), "拖动超过阈值进入 active 拖动状态")
	dpanel.end_pointer(dpanel.cell(1))
	check(drag_lab.board.grid[1] == "分裂" and not dpanel.is_dragging(), "货架拖放「分裂」直接装入第 1 格")
	dpanel.begin_pointer(sh_spd); dpanel.update_drag(dpanel.cell(2)); dpanel.end_pointer(dpanel.cell(2))
	check(drag_lab.board.grid[2] == "加速", "货架拖放「加速」装入第 2 格")
	dpanel.begin_pointer(sh_hvy); dpanel.update_drag(dpanel.cell(2)); dpanel.end_pointer(dpanel.cell(2))
	check(drag_lab.board.grid[2] == "重弹" and drag_lab.board.available("加速") == 3, "货架拖放「重弹」至已占格自动替换并退还旧芯片库存")
	# 2) 槽位互换（保留 Ⅱ 级升级状态）
	check(drag_lab.board.upgrade(false, 1) and drag_lab.board.upgraded(false, 1), "升级第 1 格「分裂」为 Ⅱ 级")
	check(dpanel.begin_pointer(dpanel.cell(1)), "可抓起板上已装槽位")
	dpanel.update_drag(dpanel.cell(2))
	dpanel.end_pointer(dpanel.cell(2))
	check(drag_lab.board.grid[1] == "重弹" and drag_lab.board.grid[2] == "分裂" and drag_lab.board.upgraded(false, 2) and not drag_lab.board.upgraded(false, 1), "板上拖动互换槽位完整保留各自 Ⅱ 级升级标记")
	# 3) 拖移到空槽 + 拖出电路板自动拆下
	dpanel.begin_pointer(dpanel.cell(2)); dpanel.update_drag(dpanel.cell(3)); dpanel.end_pointer(dpanel.cell(3))
	check(drag_lab.board.grid[3] == "分裂" and drag_lab.board.grid[2] == "" and drag_lab.board.upgraded(false, 3), "板上芯片可拖移至空槽并保留升级")
	dpanel.begin_pointer(dpanel.cell(3)); dpanel.update_drag(Vector2(900, 420)); dpanel.end_pointer(Vector2(900, 420))
	check(drag_lab.board.grid[3] == "" and drag_lab.board.available("分裂") == 3, "将板上芯片拖出电路板外自动卸下并返还库存")
	# 4) 短点击（位移 < 7px）仍保持单点自动串联
	dpanel.begin_pointer(sh_spd); dpanel.end_pointer(sh_spd + Vector2(2, 1))
	check(drag_lab.board.grid[2] == "加速", "短点击货架芯片仍自动串联上板不冲突")
	# 5) 蓝图拖放到指定槽位
	var bp_prism: Dictionary = Roster.CUSTOM_BLUEPRINTS[0].spec
	check(dpanel.begin_blueprint_pointer(Vector2(120, 536), 0, bp_prism), "可抓起试制蓝图卡")
	dpanel.update_drag(dpanel.cell(3))
	dpanel.end_pointer(dpanel.cell(3))
	check(drag_lab.board.grid[3] == Circuit.CUSTOM and String(drag_lab.board.design.name) == "棱镜", "蓝图卡可直接拖放到弹道板指定槽位")
	# 6) 整枪改装层拖动：同部位排序、跨部位拦截、速射/慢射无缝互斥拖换
	drag_lab.inside = true
	var sh_fan: Vector2 = dpanel.shelf(Circuit.GUN_PARTS.find("扇射")).get_center()
	var sh_foc: Vector2 = dpanel.shelf(Circuit.GUN_PARTS.find("收束")).get_center()
	var sh_fast: Vector2 = dpanel.shelf(Circuit.GUN_PARTS.find("速射")).get_center()
	var sh_slow: Vector2 = dpanel.shelf(Circuit.GUN_PARTS.find("慢射")).get_center()
	dpanel.begin_pointer(sh_fan); dpanel.update_drag(dpanel.cell(4)); dpanel.end_pointer(dpanel.cell(4))
	check(drag_lab.board.gun[4] == "", "整枪层跨部位拖放被安全拦截（枪口件不可拖入弹匣行）")
	dpanel.begin_pointer(sh_fan); dpanel.update_drag(dpanel.cell(0)); dpanel.end_pointer(dpanel.cell(0))
	dpanel.begin_pointer(sh_foc); dpanel.update_drag(dpanel.cell(1)); dpanel.end_pointer(dpanel.cell(1))
	check(drag_lab.board.gun[0] == "扇射" and drag_lab.board.gun[1] == "收束", "整枪货架件可拖入对应部位精确槽位")
	dpanel.begin_pointer(dpanel.cell(0)); dpanel.update_drag(dpanel.cell(1)); dpanel.end_pointer(dpanel.cell(1))
	check(drag_lab.board.gun[0] == "收束" and drag_lab.board.gun[1] == "扇射", "整枪同部位内可拖动互换顺序改变出膛阵形")
	dpanel.begin_pointer(sh_slow); dpanel.update_drag(dpanel.cell(6)); dpanel.end_pointer(dpanel.cell(6))
	dpanel.begin_pointer(sh_fast); dpanel.update_drag(dpanel.cell(7)); dpanel.end_pointer(dpanel.cell(7))
	check(drag_lab.board.gun[6] == "" and drag_lab.board.gun[7] == "速射", "整枪层拖入互斥件（速射/慢射）自动替换旧互斥件")
	drag_lab.queue_free()

	dash_arena.queue_free()
	p_lab.queue_free()
	game.queue_free()

# v4.5.1 专项回归：新人体验期间保留原档，切换模式隔离撤销与拖放。
func test_v451_backup() -> void:
	const Profile = preload("res://scripts/profile.gd")
	var path: String = "user://smoke_v59_test_v451_profile_%d.json" % OS.get_process_id()
	var backup: String = "user://smoke_v59_test_v451_backup_%d.json" % OS.get_process_id()
	var veteran: Dictionary = Profile.empty_data()
	veteran.runs = 7
	veteran.tutorial_done = true
	veteran.achievements = ["first_boss", "shop_vip"]
	veteran.unlocked_modules.append_array(Profile.WAVE_UNLOCK_GROUPS[1])
	check(Profile.save_profile(veteran, path), "创建独立的老玩家测试档")
	var newcomer: Dictionary = Profile.switch_to_newcomer(path, backup)
	check(Profile.is_newcomer_state(newcomer) and Profile.has_veteran_backup(backup), "首次切新人时备份原档")
	Profile.mark_tutorial_done(path)
	var graduated: Dictionary = Profile.load_profile(path)
	check(bool(graduated.tutorial_done) and not Profile.is_newcomer_state(graduated), "完成引导后新人档已产生进度")
	Profile.switch_to_newcomer(path, backup)
	check(int(Profile.load_profile(backup).runs) == veteran.runs, "完成引导后再次切新人不会覆盖原档备份")
	Profile.unlock_for_wave(2, path)
	Profile.record_run({"wave": 2}, path)
	Profile.switch_to_newcomer(path, backup)
	check(int(Profile.load_profile(backup).runs) == veteran.runs, "解锁模块并结算波次后仍保留最初的备份")
	var result: Dictionary = Profile.restore_veteran_backup(path, backup)
	var restored: Dictionary = Profile.load_profile(path)
	check(bool(result.restored) and not Profile.has_veteran_backup(backup), "恢复原档后清除备份")
	check(int(restored.runs) == veteran.runs and restored.achievements == veteran.achievements and restored.unlocked_modules == veteran.unlocked_modules, "从磁盘读回的局数、成就和解锁模块与原档一致")
	for file_path in [path, backup]:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))

func test_v451_weapon_switch() -> void:
	var bench: Node2D = preload("res://scenes/lab.tscn").instantiate()
	bench.simulation = true
	root.add_child(bench)
	var panel: Node2D = bench.get_node("CircuitPanel")
	var first: Circuit = bench.board
	check(first.equip(true, 0, "收束") and first.upgrade(false, 1), "星弧实弹模式带有整枪配件和已升级芯片")
	bench.plan = first.compile_plan()
	var before: Dictionary = first.snapshot()
	panel.begin_pointer(panel.cell(1))
	panel.update_drag(panel.cell(2))
	panel.end_pointer(panel.cell(2))
	var after: Dictionary = first.snapshot()
	check(bench.undo_snapshot == before and after.grid != before.grid, "星弧实弹模式拖换芯片生成改装前快照")
	bench.switch_weapon(0)
	check(bench.undo_snapshot == before, "重复选择当前模式保留撤销快照")
	bench.switch_weapon(1)
	var second: Dictionary = bench.board.snapshot()
	check(bench.undo_snapshot.is_empty(), "切到激光立即清空星弧实弹模式的撤销快照")
	bench.undo_last_build()
	check(bench.board.model == 1 and bench.board.innate_laser and bench.plan.laser, "切换模式后撤销仍保留星弧型号与天生激光")
	check(first.snapshot() == after and bench.board.snapshot() == second, "切换模式后撤销不改变两种模式的配置")
	bench.undo_snapshot = before
	bench.undo_last_build()
	check(bench.undo_snapshot.is_empty() and bench.tip.contains("跨模式") and bench.board.snapshot() == second, "靶场拒绝残留的跨模式快照并提示")

	bench.switch_weapon(0)
	panel.begin_pointer(panel.cell(1))
	panel.update_drag(panel.cell(2))
	check(panel.is_dragging(), "星弧实弹模式第 1 格芯片已拖过阈值")
	var stale_drag: Dictionary = panel.drag.duplicate()
	bench.switch_weapon(1)
	check(panel.drag.is_empty(), "靶场切换模式时立即取消拖动")
	panel.end_pointer(Vector2.ZERO)
	check(not panel.has_pointer() and first.snapshot() == after and bench.board.snapshot() == second, "切换模式后在板外松手不改变两套配置的芯片、配件或升级状态")
	panel.drag = stale_drag
	panel.end_pointer(Vector2.ZERO)
	check(not panel.has_pointer() and bench.board.snapshot() == second, "即使残留旧拖动，松手时也不能拆下另一模式的芯片")
	var blueprint: Dictionary = preload("res://scripts/roster.gd").CUSTOM_BLUEPRINTS[0].spec
	panel.begin_blueprint_pointer(Vector2.ZERO, 0, blueprint)
	panel.update_drag(panel.cell(1))
	check(panel.is_dragging(), "蓝图可在源板上正常拖动")
	bench.board = bench.board.copy_board()
	panel.update_drag(panel.cell(2))
	check(panel.drag.is_empty(), "同型号更换电路板后也会丢弃旧蓝图拖动")
	bench.queue_free()

	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	root.add_child(arena)
	arena.enter_intermission()
	arena.panel_node.begin_pointer(arena.panel_node.cell(1))
	check(arena.panel_node.has_pointer(), "战役改装台已按住芯片")
	arena.switch_weapon(1)
	check(arena.panel_node.has_pointer() and arena.stored.is_empty(), "战役忽略切换请求且保留芯片拖动")
	arena.panel_node.cancel_drag()
	var current: Dictionary = arena.board.snapshot()
	arena.undo_snapshot = second
	arena.undo_last_build()
	check(arena.undo_snapshot.is_empty() and arena.tip.contains("跨模式") and arena.board.snapshot() == current, "战役改装台拒绝残留的跨模式快照并提示")
	arena.queue_free()

func test_v51_ux_and_balance() -> void:
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	_test_v51_lab_escape(esc)
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	arena.bot_control = true
	root.add_child(arena)
	arena.set_physics_process(false)
	_test_v51_arena_escape(arena, esc)
	_test_v51_starters(arena)
	_test_v51_drops(arena)
	_test_v51_tutorial(arena, esc)
	_test_v51_skill_ready(arena)
	arena.queue_free()

func _test_v51_lab_escape(esc: InputEventKey) -> void:
	var game: Node2D = preload("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.launch_lab()
	var training: Node2D = game.active_mode
	var panel: Node2D = training.get_node("CircuitPanel")
	var modal: CanvasLayer = training.nl_modal
	modal.open_modal()
	check(modal.input.has_focus() and training.editing, "工坊打开时输入框持有焦点")
	esc.echo = true
	modal._input(esc)
	esc.echo = false
	check(modal.is_open, "Esc 长按重复事件不会误关工坊")
	modal._input(esc)
	check(not modal.is_open and not modal.input.has_focus() and not training.editing, "Esc 在输入框之前关闭工坊、释放焦点并恢复靶场")
	modal.open_modal()
	root.push_input(esc, true)
	check(not modal.is_open and not game.lab_menu, "真实视口分发一次 Esc 只关闭工坊，不穿透到暂停菜单")

	panel.begin_pointer(panel.cell(1))
	panel.update_drag(panel.cell(2))
	training.res_guide_open = true
	game._input(esc)
	check(not game.lab_menu and panel.is_dragging(), "靶场图鉴与拖动均优先于暂停菜单")
	training._unhandled_input(esc)
	check(not training.res_guide_open and panel.is_dragging(), "Esc 先关图鉴，保留下层拖动")
	training.blocked_click = false
	game._input(esc)
	check(not game.lab_menu, "未暂停时拖动芯片也不弹出菜单")
	training._unhandled_input(esc)
	check(not panel.has_pointer() and training.blocked_click, "靶场 Esc 取消拖动并拦截误射")
	training.res_guide_open = true
	game._input(esc)
	check(not game.lab_menu, "仅图鉴打开时也不弹出暂停菜单")
	training._unhandled_input(esc)
	training.modify("open")
	game._input(esc)
	training._unhandled_input(esc)
	check(not game.lab_menu and not training.inside and not training.editing, "靶场 Esc 从整枪层退到外层（且不触发暂停）")
	game._input(esc)
	check(game.lab_menu and not training.is_physics_processing(), "靶场外层空闲时 Esc 打开菜单并暂停模拟")
	game._input(esc)
	check(not game.lab_menu and training.is_physics_processing(), "再次 Esc 恢复靶场模拟")
	game.queue_free()

func _test_v51_arena_escape(arena: Node2D, esc: InputEventKey) -> void:
	arena.enter_hub(false, false)
	arena.execute_room_target({"kind": "workbench"})
	arena.modify("open")
	var panel: Node2D = arena.panel_node
	panel.begin_pointer(panel.cell(6))
	panel.update_drag(panel.cell(7))
	check(panel.is_dragging(), "改装台已拖动整枪配件")
	arena.settings_open = true
	arena.stats_open = true
	arena.res_guide_open = true
	arena.wave = 3
	arena.return_to_shop = true
	arena.nl_modal.open_modal("shop")
	check(arena.nl_modal.is_open, "黑市改装台打开工坊")
	arena.return_to_shop = false
	arena._unhandled_input(esc)
	check(not arena.nl_modal.is_open and arena.res_guide_open, "战役 Esc 优先关闭工坊")
	arena._unhandled_input(esc)
	check(not arena.res_guide_open and arena.stats_open, "战役 Esc 只关闭图鉴")
	arena._unhandled_input(esc)
	check(not arena.stats_open and arena.settings_open, "战役 Esc 只关闭属性面板")
	arena._unhandled_input(esc)
	check(not arena.settings_open and panel.is_dragging(), "战役 Esc 只关闭设置")
	arena.require_fire_release = false
	arena._unhandled_input(esc)
	check(not panel.has_pointer() and arena.require_fire_release and arena.inside and arena.phase == "intermission", "改装台 Esc 先取消拖动，保留整枪层并等待松开左键")
	arena._unhandled_input(esc)
	check(not arena.inside and arena.editing and not arena.settings_open, "改装台 Esc 返回外层电路板")
	arena._unhandled_input(esc)
	check(arena.phase == "hub" and not arena.settings_open and not panel.visible, "改装台 Esc 返回安全屋")
	arena.enter_hub(true, false)
	arena.execute_room_target({"kind": "workbench"})
	arena._unhandled_input(esc)
	check(arena.phase == "shop" and not arena.settings_open and not panel.visible, "改装台 Esc 返回黑市")

	arena.enter_hub(false, false)
	arena.execute_room_target({"kind": "workbench"})
	arena.undo_snapshot = arena.board.snapshot()
	arena.board.bonus_watts = -18
	arena._unhandled_input(esc)
	check(arena.overload_esc_warned and not arena.settings_open and arena.tip.contains("Ctrl+Z"), "过载时首次 Esc 提示如何撤销")
	arena._unhandled_input(esc)
	check(not arena.overload_esc_warned and arena.settings_open and arena.phase == "intermission", "过载时第二次 Esc 允许打开设置")
	arena._unhandled_input(esc)
	arena._unhandled_input(esc)
	arena.modify("slot:1")
	check(not arena.overload_esc_warned, "改装操作重置过载警告")
	arena._unhandled_input(esc)
	arena.undo_last_build()
	check(not arena.overload_esc_warned and arena.board.can_fire(), "撤销重置过载警告并恢复供电")
	arena._unhandled_input(esc)
	check(arena.phase == "hub", "解除过载后 Esc 可正常返回")
	arena.enter_intermission()
	arena._unhandled_input(esc)
	check(arena.settings_open and arena.phase == "intermission", "无返回目的地的波间整备按 Esc 打开设置")
	arena._unhandled_input(esc)
	for phase in ["combat", "hub", "shop", "reward", "victory", "defeat"]:
		arena.phase = phase
		arena.beam_time = 0.5
		arena._unhandled_input(esc)
		check(arena.settings_open and arena.beam_time == 0.0, "%s 按 Esc 停止光束并打开设置" % phase)
		arena._unhandled_input(esc)

func _test_v51_starters(arena: Node2D) -> void:
	const Roster = preload("res://scripts/roster.gd")
	const RATES := [0.18, 0.20, 0.22, 0.25, 0.28]
	const GOLD := [0, 12, 14, 18, 24]
	for i in Roster.DIFFICULTIES.size():
		var diff: Dictionary = Roster.DIFFICULTIES[i]
		check(is_equal_approx(diff.drop_chance, RATES[i]) and diff.start_gold_bonus == GOLD[i] and diff.extra_starter_chips == 0, "难度 %d 掉落率、开局金币与零额外芯片" % (i + 1))
		for char_index in Roster.CHARACTERS.size():
			arena.guide_enabled = true
			arena.setup_run(char_index, i + 1, 5100 + i * 3 + char_index)
			var label: String = "%s 难度 %d" % [arena.char_data.name, i + 1]
			var flight: Array = arena.char_data.starter_parts
			var gun: Array = arena.char_data.starter_gun_parts
			var expected: Dictionary = {}
			for part in Circuit.all_modules():
				expected[part] = flight.count(part) + gun.count(part)
			check(not arena.guide_enabled and arena.credits == 10 + GOLD[i] + (10 if diff.level == 5 else 0) and arena.stored.is_empty(), label + " 新局重置提示与金币，无备用武器")
			var first_model: int = arena.board.model
			if diff.level == 5:
				arena.apply_profile_progression({"cheat_unlocked": true, "unlocked_modules": Circuit.all_modules()})
			# 两种型号的切换请求都应保持当前配置。
			for model in [first_model, 1 - first_model]:
				arena.switch_weapon(model)
				var board: Circuit = arena.board
				var mounted: Array = board.gun.filter(func(p: String) -> bool: return p != "")
				var tag: String = "%s 请求型号 %d" % [label, model + 1]
				check(board.model == first_model and arena.stored.is_empty() and board.owned == expected and board.verify_invariants() == "", tag + " 严格只持有角色初始件且无幽灵芯片")
				check(board.grid.slice(1, 1 + flight.size()) == flight and board.grid.count("") == 11 - flight.size() and mounted == gun, tag + " 按角色顺序挂载弹道与整枪件")
			if diff.level == 5:
				check(arena.predict_unlocked and arena.board.owned == expected, label + " 全解锁只开放权限")
			else:
				arena.apply_profile_progression({"unlocked_modules": Circuit.STARTER_UNLOCKED})
				check(not arena.predict_unlocked and arena.board.owned == expected, label + " 新人档限制预测且不发放已解锁芯片")
			# 将已拾取的模块留在本局，下一次 setup_run 必须清空它。
			arena.grant_module_or_gold("爆炸")

func _test_v51_drops(arena: Node2D) -> void:
	arena.setup_run(0, 5, 5125)
	arena.rng.seed = 51
	var elite_misses := 0
	for i in 25:
		var elite: bool = i % 2 == 1
		var enemy: Dictionary = arena.make_enemy("scout", arena.pilot, "swift" if elite else "")
		var before: int = arena.pickups.size()
		arena.maybe_drop(enemy)
		if elite and arena.pickups.size() == before:
			elite_misses += 1
	var parts := 0
	var heals := 0
	var coins := 0
	var valid_coins := true
	for loot in arena.pickups:
		match loot.type:
			"part": parts += 1
			"heal": heals += 1
			"coin":
				coins += 1
				valid_coins = valid_coins and loot.amount >= 4 and loot.amount <= 7
	check(parts == 3 and arena.wave_part_drops == parts, "同波 25 台普通与精英敌机合计掉落三枚模块（v8.0 掉率与上限提升）")
	check(heals == 0 and coins > 0 and valid_coins and elite_misses > 0, "精英有概率空掉落，不再掉修复包，超额模块转为 4–7G")
	var count: int = arena.pickups.size()
	arena.maybe_drop(arena.make_enemy("boss", arena.pilot))
	check(arena.pickups.size() == count, "第1波主脑不额外掉落模块或修复包")
	arena.maybe_drop(arena.make_enemy("commander", arena.pilot))
	check(arena.wave_part_drops == 4 and arena.pickups.size() == count + 2 and arena.pickups[-2].type == "coin" and arena.pickups[-2].amount > 0 and arena.pickups[-1].kind in Circuit.FLIGHT_PARTS, "普通配额用尽后指挥官仍保底掉落金币与弹道芯片")
	arena.start_wave(2)
	check(arena.wave_part_drops == 0 and arena.pickups.is_empty(), "新波次重置掉落配额与拾取物")
	arena.maybe_drop(arena.make_enemy("commander", arena.pilot))
	check(arena.wave_part_drops == 1, "先击破指挥官也计入本波配额")

func _test_v51_tutorial(arena: Node2D, esc: InputEventKey) -> void:
	arena.setup_tutorial()
	check(arena.credits == 20 and arena.wave_part_drops == 0 and arena.tutorial_spotlight_step() == 0, "教学开局重置掉落计数且不显示改装指引")
	arena.apply_profile_progression({"unlocked_modules": Circuit.STARTER_UNLOCKED})
	arena.switch_weapon(1)
	arena.board.owned["重弹"] = 2
	arena.board.owned["扩容"] = 1
	arena.pickups.append({"type": "part", "kind": "重弹"})
	arena.tutorial._advance_to(arena, 2)
	arena.switch_weapon(0)
	check(arena.board.is_unlocked("分裂") and arena.board.is_unlocked("索敌") and not arena.unlocked_modules_cache.has("分裂"), "教学中忽略切换请求，仍可借用分裂索敌，不改变档案解锁池")
	var expected: Dictionary = {}
	for part in Circuit.all_modules():
		expected[part] = 1 if part in ["加速", "分裂", "索敌", "速射"] else 0
	check(arena.board.owned == expected and arena.pickups.is_empty(), "教学改装仅保留四枚指定组件，无重弹与延迟拾取")
	check(arena.selected == 2 and arena.board.grid[1] == "加速" and arena.board.gun.has("速射") and arena.board.available("分裂") == 1 and arena.board.available("索敌") == 1, "教学仅预装加速与速射，分裂索敌各一枚待装")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	arena._unhandled_input(tab)
	check(arena.tutorial_spotlight_step() == 1, "教学改装第一步提示安装分裂")
	arena.modify("open")
	check(not arena.inside and arena.tutorial_spotlight_step() == 1, "教学第一步禁止进入整枪内层")
	arena._unhandled_input(esc)
	arena.modify("fpart:分裂")
	check(arena.board.grid[2] == "分裂" and arena.tutorial_spotlight_step() == 2, "分裂装入第 2 格后提示索敌")
	arena.modify("fpart:索敌")
	check(arena.board.grid[3] == "索敌" and arena.plan.resonances.any(func(r): return r.id == "cascade") and arena.tutorial_spotlight_step() == 3, "索敌装入第 3 格后触发聚焦裂变并提示试射")
	arena.cooldown = 0.1
	arena.fire()
	check(not arena.tutorial_test_fired, "冷却中未发射不算完成试射")
	arena.cooldown = 0.0
	arena.fire()
	check(not arena.shots.is_empty() and arena.tutorial_spotlight_step() == 4, "实弹试射后提示返回")
	arena._unhandled_input(esc)
	check(arena.phase == "combat" and not arena.settings_open and not arena.tutorial.bench_open and arena.tutorial_spotlight_step() == 0, "教学改装台 Esc 恢复实战，关闭指引")
	arena.tutorial.step(arena, 0.016)
	check(arena.tutorial.stage == 3 and arena.props.is_empty(), "返回后进入面板教学")

	arena.setup_run(1, 1, 5151)
	arena.tutorial._advance_to(arena, 2)
	arena.return_to_tutorial = true
	arena.enter_intermission()
	arena.sustain_beam(0.02)
	check(not arena.tutorial_test_fired and arena.beam.paths.is_empty(), "教学装配完成前激光也不能提前试射")
	arena.modify("fpart:分裂")
	arena.modify("fpart:索敌")
	arena.sustain_beam(0.02)
	check(arena.tutorial_test_fired and not arena.beam.paths.is_empty(), "激光实际发射同样记录教学试射")
	arena.enter_intermission()
	check(not arena.tutorial_test_fired, "重新进入改装台清除上一次试射状态")

func _test_v51_skill_ready(arena: Node2D) -> void:
	arena.setup_run(0, 1, 5152)
	arena.skill_cd = 0.01
	arena._physics_process(0.02)
	check(arena.skill_cd == 0.0 and arena.skill_ready_flash > 1.5, "技能冷却归零触发就绪闪光")
	check(arena.popups.size() == 1 and arena.popups[0].text == "★ 满能超载 [E] (2/2)!" and arena.ripples.size() == 1, "满能超载触发提示与光环")
	arena._physics_process(0.02)
	check(is_equal_approx(arena.skill_ready_flash, 1.78) and arena.popups.size() == 1 and arena.ripples.size() == 1, "就绪状态自然衰减，不重复触发")
	check(arena.trigger_skill() and arena.skill_ready_flash == 0.0, "立即使用技能后结束就绪闪光")
	arena.skill_cd = 0.5
	arena.props = [{"kind": "capacitor", "p": arena.pilot, "hp": 1.0}]
	arena.damage_prop(0, 1.0, arena.pilot)
	check(arena.skill_cd == 0.0 and arena.skill_ready_flash > 1.5, "电容柱使冷却提前归零同样提示技能就绪")
	arena.start_wave(2)
	check(arena.skill_ready_flash == 0.0 and arena.popups.is_empty(), "新波次清除技能就绪提示")
	var ripple_cap: int = arena.budget.effective_max_ripples()
	for _i in ripple_cap:
		arena.ripples.append({"p": arena.pilot, "life": 0.5, "max_life": 0.5, "radius": 52.0, "color": arena.char_data.accent})
	arena.skill_cd = 0.01
	arena._physics_process(0.02)
	check(arena.ripples.size() == ripple_cap and arena.skill_ready_flash > 1.5, "光环预算用尽时仍提示就绪且不超额生成光环")

func test_v52_four_segment_skill() -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	arena.bot_control = true
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.setup_run(0, 1, 5200)
	# 延后敌机入场，单独测量自然回复。
	arena.pending_spawns.clear()
	arena.spawn_portals.clear()
	arena.queue_portal("scout", Vector2(900, 300), 30.0)
	var mx: float = arena.skill_cooldown_max()
	arena.skill_cd = mx * 0.75
	check(is_equal_approx(arena.skill_energy, 1.0) and is_equal_approx(arena.skill_cd, mx * 0.75), "写入旧冷却秒数同步换算为技能能量")
	arena.skill_energy = 2.65
	check(is_equal_approx(arena.skill_cd, mx * 1.35 / 4.0), "剩余小数能量同步换算为距满能秒数")
	arena.skill_cd = -1.0
	check(arena.skill_energy == 4.0 and arena.skill_cd == 0.0, "负冷却钳制为满能")
	arena.skill_cd = mx + 1.0
	check(arena.skill_energy == 0.0 and arena.skill_cd == mx, "超过最大冷却时能量归零")
	for segment in range(1, 5):
		for _tick in 16:
			arena._physics_process(mx / 64.0)
		check(is_equal_approx(arena.skill_energy, float(segment)), "自然回复精确到第 %d 段" % segment)
		if segment == 2:
			check(arena.skill_ready_tier == 1 and arena.skill_ready_flash > 1.0, "跨过 2 段触发基础技就绪")
			check(arena.popups.size() == 1 and arena.popups[0].text == "⚡ 技能可用 [E] (1/2)" and arena.ripples.size() == 1, "基础技仅提示一次")
		elif segment == 4:
			check(arena.skill_ready_tier == 2 and arena.skill_ready_flash > 1.5, "跨过 4 段触发超载就绪")
		else:
			check(arena.skill_ready_tier == 0 and arena.skill_ready_flash == 0.0, "第 %d 段不触发或保留就绪提示" % segment)
	_test_v52_charge_sources(arena)
	_test_v52_vanguard(arena)
	_test_v52_prism(arena)
	_test_v52_striker(arena)
	arena.queue_free()

func _test_v52_charge_sources(arena: Node2D) -> void:
	arena.setup_run(0, 1, 5201)
	var pos := Vector2(450, 360)
	arena.skill_energy = 0.0
	arena.enemies = [arena.make_enemy("boss", pos), arena.make_enemy("dummy", pos)]
	arena.damage_enemy(0, 13.0, pos, "proj")
	check(arena.skill_energy == 0.0, "实弹伤害不充能")
	arena.damage_enemy(0, 1.0, pos, "laser")
	check(arena.skill_energy == 0.0, "激光小额命中无充能")
	arena.damage_enemy(0, 90.0, pos, "laser")
	check(arena.skill_energy == 0.0, "高伤害命中不充能")
	arena.damage_enemy(0, 0.0, pos, "proj")
	arena.damage_enemy(1, 18.0, pos, "laser")
	arena.damage_enemy(0, 18.0, pos, "skill")
	arena.damage_enemy(0, 9999.0, pos, "skill")
	check(is_equal_approx(arena.skill_energy, 0.0), "零伤害、假人、技能命中与技能击杀均不充能")
	for kind in ["scout", "swift", "commander", "boss"]:
		var victim: Dictionary = arena.make_enemy("scout", pos, "swift") if kind == "swift" else arena.make_enemy(kind, pos)
		victim.hp = 9.0
		victim.phase2 = kind == "boss"
		arena.enemies = [victim]
		arena.skill_energy = 0.0
		arena.damage_enemy(0, 999.0, pos, "proj")
		arena.damage_enemy(0, 999.0, pos, "proj")
		check(arena.skill_energy == 1.0, "%s 击杀统一加一格，仅结算一次" % kind)
	arena.phase = "hub"
	arena.enemies = [arena.make_enemy("scout", pos)]
	arena.skill_energy = 2.0
	arena.damage_enemy(0, 999.0, pos, "laser")
	check(arena.skill_energy == 2.0 and arena.trigger_skill(), "v8.0 安全屋允许试放主动技，但击杀充能仅在战斗阶段生效")
	arena.phase = "victory"
	arena.skill_energy = 2.0
	check(not arena.trigger_skill() and arena.skill_energy == 2.0, "结算阶段禁止技能施放")
	arena.start_wave(1)
	arena.skill_energy = -1.0
	arena.add_skill_energy(-1.0)
	check(arena.skill_energy == 0.0, "能量不低于零")
	for tier in [1, 2]:
		arena.skill_energy = 2.0 * tier - 1.0
		arena.props = [{"kind": "capacitor", "p": pos, "hp": 1.0}]
		arena.damage_prop(0, 1.0, pos)
		var expected: float = 2.0 * tier
		check(is_equal_approx(arena.skill_energy, expected) and arena.skill_ready_tier == tier and arena.skill_ready_flash > 0.0, "电容柱补充 1 段，触发第 %d 档提示" % tier)
	arena.start_wave(1)
	arena.skill_energy = 3.7
	arena.props = [{"kind": "capacitor", "p": pos, "hp": 1.0}]
	arena.damage_prop(0, 1.0, pos)
	check(arena.skill_ready_tier == 2 and arena.popups.size() == 2 and arena.popups[0].text == "★ 满能超载 [E] (2/2)!", "溢出封顶，只产生满能提示及电容柱反馈")
	arena.skill_energy = 2.0
	arena.hurt_player(1.0)
	check(arena.echo_tips_shown.has("skill"), "基础技可用时受击即可触发 ECHO 提醒")

func _test_v52_vanguard(arena: Node2D) -> void:
	arena.setup_run(0, 1, 5202)
	arena.obstacles.clear()
	arena.skill_energy = 1.99
	check(not arena.trigger_skill() and is_equal_approx(arena.skill_energy, 1.99) and arena.skills_used == 0, "不足两段拒绝施放且不扣费")
	arena.add_skill_energy(0.66)
	var snap: Dictionary = arena.get_player_stats_snapshot()
	check(is_equal_approx(snap.skill_energy, 2.65) and snap.skill_segments == 2 and snap.skill_cd_s == 9.0, "属性快照同时保留小数能量、整段数与满充时间")
	arena.ammo = 0
	arena.reload_left = 0.5
	arena.fuel_used = 0.1
	arena.plan.chain_lightning = 1
	var scale: float = (arena.damage_mult + 0.08) * arena.weapon_skill_profile().dmg_scale
	check(arena.trigger_skill() and not arena.last_skill_overcharged and is_equal_approx(arena.skill_energy, 0.65), "2.65 段施放基础技保留 0.65 段")
	check(arena.skill_ready_tier == 0 and arena.skill_ready_flash == 0.0 and arena.skill_overcharge_count == 0, "基础技消除就绪提示且不计超载")
	check(arena.ammo == arena.plan.capacity and arena.reload_left == 0.0 and arena.fuel_used == 0.0, "零式基础技立即装满并清空换弹与燃料计时")
	var basic_time: float = arena.overdrive_t
	check(arena.shots.size() == 5 and is_equal_approx(arena.shots[0].damage, 10.0 * scale), "零式基础技发射 5 枚追猎针")
	arena.enemies = [arena.make_enemy("boss", arena.pilot + Vector2(40, 0)), arena.make_enemy("boss", arena.pilot + Vector2(160, 0))]
	arena.advance_shots(0.01)
	check(arena.shots.is_empty() and arena.enemies[0].hp < arena.enemies[0].max_hp and arena.enemies[1].hp == arena.enemies[1].max_hp and is_equal_approx(arena.skill_energy, 0.65), "追猎针命中不回充且绝不触发链雷特效")
	arena.skill_energy = 5.0
	check(arena.skill_energy == 4.0 and arena.trigger_skill() and arena.last_skill_overcharged and arena.skill_energy == 0.0, "能量上限 4 段，满能必定施放超载并耗尽")
	check(arena.skills_used == 2 and arena.skill_overcharge_count == 1 and arena.get_player_stats_snapshot().skill_overcharge_count == 1, "两次施放中仅超载计入快照的超载次数")
	check(arena.overdrive_t > basic_time and arena.shots.size() == 8 and is_equal_approx(arena.shots[0].damage, 13.0 * scale), "零式超载延长爆发并发射 8 枚强化追猎针")
	arena.start_wave(2)
	check(arena.skill_energy == 2.0 and arena.skill_ready_tier == 0 and not arena.last_skill_overcharged and arena.skill_overcharge_count == 1, "换波设为两段并清除上次档位，保留本局超载次数")

func _test_v52_prism(arena: Node2D) -> void:
	var basic_life := 0.0
	var basic_interval := 0.0
	for energy in [2.0, 4.0]:
		var oc: bool = energy == 4.0
		arena.setup_run(1, 1, 5203)
		arena.obstacles.clear()
		arena.skill_energy = energy
		check(arena.skill_overcharge_count == 0 and arena.trigger_skill() and arena.pylons.size() == 1, "新局重置超载次数，星织每次只部署一座塔")
		var py: Dictionary = arena.pylons[0]
		check(py.overcharged == oc and py.life == py.max_life and py.fire_cd == (0.10 if oc else 0.15), "折光塔记录档位、初始寿命与首发间隔")
		var sp: Dictionary = arena.weapon_skill_profile()
		var near: Dictionary = arena.make_enemy("boss", py.p + Vector2(70, 0))
		var far: Dictionary = arena.make_enemy("boss", py.p + Vector2(140, 0))
		arena.enemies = [far, near]
		arena.launch(py.p, Vector2.RIGHT, {}, 10.0)
		arena.launch(py.p + Vector2(54, 0), Vector2.RIGHT, {}, 10.0)
		arena.advance_pylons(0.16)
		var boost: float = minf(1.38, 1.26 + (sp.dmg_scale - 1.0) * 0.16) if oc else minf(1.28, 1.18 + (sp.dmg_scale - 1.0) * 0.14)
		check(is_equal_approx(arena.shots[0].damage, 10.0 * boost) and is_equal_approx(arena.shots[1].damage, 10.0 * boost if py.buff_radius >= 54.0 else 10.0), "折光塔按档位增幅，54px 处按当前射程结算")
		var dmg: float = (11.5 if oc else 8.5) * (arena.damage_mult + 0.08) * sp.dmg_scale
		check(is_equal_approx(near.max_hp - near.hp, dmg) and is_equal_approx(far.max_hp - far.hp, dmg if oc else 0.0), "单束命中最近敌人，双束各命中一名不同敌人")
		check(arena.pylon_beams.size() == (2 if oc else 1) and arena.pylon_beams[0].overcharged == oc and arena.skill_energy == 0.0, "光束标记施放档位且不回充")
		if not oc:
			basic_life = py.max_life
			basic_interval = py.fire_cd
		else:
			check(py.max_life > basic_life and py.fire_cd < basic_interval and arena.pylon_beams[1].overcharged, "超载折光塔寿命更长且射速更快")
	var tower: Dictionary = arena.pylons[0]
	arena.enemies.resize(1)
	arena.pylon_beams.clear()
	arena.advance_pylons(0.65)
	check(arena.pylon_beams.size() == 1, "场上仅一个目标时双束塔不重复命中")
	arena.pylon_beams.clear()
	var prop_pos: Vector2 = tower.p + Vector2(390, 0)
	arena.props = [{"kind": "crystal", "hp": 1.0, "p": prop_pos}]
	arena.advance_pylons(0.65)
	check(arena.props.is_empty() and arena.pylon_beams.size() == 2 and arena.pylon_beams[0].b == prop_pos and arena.pylon_beams[1].b == arena.enemies[0].p, "双束优先击碎远处道具，第二束锁定剩余敌机")

func _test_v52_striker(arena: Node2D) -> void:
	var basic_dmg := 0.0
	for energy in [2.0, 4.0]:
		var oc: bool = energy == 4.0
		arena.setup_run(2, 1, 5204)
		arena.obstacles.clear()
		arena.skill_energy = energy
		arena.invuln = 0.0
		var start: Vector2 = arena.pilot
		var target: Dictionary = arena.make_enemy("boss", start + Vector2(100, 0))
		var edge: Dictionary = arena.make_enemy("scout", start + Vector2(100, 62))
		arena.enemies = [target, edge]
		var scale: float = (arena.damage_mult + 0.08) * arena.weapon_skill_profile().dmg_scale
		check(arena.trigger_skill() and arena.slash_trails[0].overcharged == oc and arena.invuln == (0.44 if oc else 0.30), "绯刃按档位记录斩痕和无敌时间")
		check(start.distance_to(arena.pilot) == (252.0 if oc else 196.0) and (edge.hp < edge.max_hp) == oc, "绯刃位移由 196px 增至 252px，超载命中更宽范围")
		var dealt: float = target.max_hp - target.hp
		check(is_equal_approx(dealt, (52.0 if oc else 34.0) * scale) and dealt > basic_dmg, "绯刃斩击按档位与武器倍率增伤")
		if not oc:
			basic_dmg = dealt
		check(arena.shots.size() == (7 if oc else 4) and is_equal_approx(arena.shots[0].damage, (10.0 if oc else 8.0) * scale), "绯刃落点火花由 4 枚升级为 7 枚强化弹")
		var before: float = arena.skill_damage
		arena.enemies = [arena.make_enemy("boss", arena.pilot)]
		arena.advance_shots(0.01)
		check(arena.skill_damage > before and arena.proj_damage == 0.0 and arena.skill_energy == 0.0, "斩击、火花及其爆炸均计入技能伤害且不回充")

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
	return [
		arena.phase, arena.return_to_tutorial, arena.tutorial_spotlight_step(), arena.tutorial_test_fired,
		arena.tutorial.bench_open, arena.tutorial.modified_weapon, arena.inside, arena.settings_open,
		arena.res_guide_open, arena.stats_open, arena.nl_modal.is_open, arena.show_telemetry,
		arena.board.snapshot(), arena.board.owned.duplicate(), arena.board.reason, arena.undo_snapshot.duplicate(true),
		arena.selected, arena.selected_gun, arena.predict_goal_idx, arena.tip, arena.banner_text,
		arena.overload_esc_warned, arena.ammo, arena.shots.size(), arena.sfx.play_count, arena.panel_node.has_pointer()
	]

func _v53_check_bench_lock(arena: Node2D, step: int) -> void:
	var panel: Node2D = arena.panel_node
	var before: Array = _v53_bench_state(arena)
	var label: String = "教学工作台第 %d 步" % step
	check(arena.tutorial_bench_locked() and arena.tutorial_spotlight_step() == step and not arena.inside and not arena.settings_open and not arena.res_guide_open and not arena.nl_modal.is_open, label + "只显示外层电路")
	var allowed: String = ["", "fpart:分裂", "fpart:索敌", "", "play"][step]
	for action in ["fpart:分裂", "fpart:索敌", "fpart:加速", "part:分裂", "slot:0", "slot:4", "open", "clear", "remove", "upgrade", "rotate", "core", "predict", "play", "pause", "weapon:1"]:
		if action != allowed:
			arena.modify(action)
			check(_v53_bench_state(arena) == before, label + "静默拦截 " + action)
	var keys: Array[Key] = [KEY_I, KEY_1, KEY_2, KEY_Q, KEY_X, KEY_U, KEY_R, KEY_C, KEY_G, KEY_H, KEY_N, KEY_Z, KEY_DELETE, KEY_BACKSPACE, KEY_F3]
	if step < 4:
		keys.append_array([KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_TAB])
	for code in keys:
		_v53_key(arena, code)
		check(_v53_bench_state(arena) == before, label + "静默拦截按键 " + OS.get_keycode_string(code))
	var buttons: Array[Rect2] = [
		arena.res_guide_btn(), arena.undo_btn(), arena.intermission_forge_btn(), arena.predict_goal_btn(0),
		panel.blueprint_card(0), arena.weapon_button(1), panel.layer_tab(true), panel.layer_tab(false),
		panel.button(0), panel.button(1), panel.button(2), panel.cell_box(0), panel.cell_box(1), panel.cell_box(4)
	]
	if step < 4:
		buttons.append(arena.next_wave_button())
	for rect in buttons:
		_v53_click(arena, rect.get_center())
		check(_v53_bench_state(arena) == before, label + "静默拦截点击 " + str(rect.get_center()))
	_v53_click(arena, panel.cell(1), MOUSE_BUTTON_RIGHT)
	check(_v53_bench_state(arena) == before, label + "右键不选槽、不旋转")
	check(not panel.begin_blueprint_pointer(Vector2.ZERO, 0, arena.blueprints[0]), label + "禁拖蓝图")
	for i in Circuit.FLIGHT_PARTS.size():
		if "fpart:" + Circuit.FLIGHT_PARTS[i] != allowed:
			check(not panel.begin_pointer(panel.shelf(i).get_center()), label + "禁止拖动 " + Circuit.FLIGHT_PARTS[i])
	check(not panel.begin_pointer(panel.cell(1)) and not panel.begin_pointer(panel.cell(2)) and _v53_bench_state(arena) == before, label + "禁止拖出已装芯片或更改选中槽")

func _v53_install_chip(arena: Node2D, part: String, slot: int, by_drag: bool) -> void:
	var panel: Node2D = arena.panel_node
	var source: Vector2 = panel.shelf(Circuit.FLIGHT_PARTS.find(part)).get_center()
	var target: Vector2 = panel.cell(slot)
	check(arena.tutorial_expected_part() == part and arena.tutorial_expected_slot() == slot and not arena.tutorial_allows_bench_fire(), "高亮目标与试射锁一致 " + part)
	var before: Array = _v53_bench_state(arena)
	arena.fire()
	_v53_hold_fire(arena, arena.TEST_BAY.get_center())
	check(_v53_bench_state(arena) == before and arena.board.grid[slot] == "" and not arena.tutorial_test_fired, "装入前禁止试射 " + part)
	_v53_mouse(arena, source, true)
	_v53_drag_to(arena, panel.cell(4))
	check(panel.is_dragging() and panel.can_drop_on_slot(panel.drag, slot) and not panel.can_drop_on_slot(panel.drag, 4), "仅目标槽允许落下 " + part)
	check(not panel.can_drop_on_slot({"kind": "slot", "part": part}, slot) and not panel.can_drop_on_slot({"kind": "fpart", "part": "加速"}, slot), "目标槽拒绝非指定来源和芯片")
	_v53_mouse(arena, panel.cell(4), false)
	check(_v53_bench_state(arena) == before, "拖错到第 4 格保持原状 " + part)
	_v53_mouse(arena, source, true)
	_v53_drag_to(arena, target)
	_v53_key(arena, KEY_ESCAPE)
	_v53_mouse(arena, target, false)
	check(_v53_bench_state(arena) == before and arena.require_fire_release, "Esc 仅取消拖动，松开不安装 " + part)
	_v53_mouse(arena, source, true)
	_v53_mouse(arena, Vector2.ZERO, false)
	check(_v53_bench_state(arena) == before, "无移动事件的快速拖出不算点击 " + part)
	if by_drag:
		_v53_mouse(arena, source, true)
		_v53_drag_to(arena, target)
		_v53_mouse(arena, target, false)
	else:
		_v53_click(arena, source)
	check(arena.board.grid[slot] == part and arena.tutorial_spotlight_step() == slot and not panel.has_pointer(), "指定槽安装成功并推进一步 " + part)

func _v53_combat_controls(arena: Node2D, stage: int) -> void:
	var label: String = "教学战斗阶段 %d " % stage
	var banner: String = arena.banner_text
	var tip: String = arena.tip
	var allowed: bool = stage in [1, 5]
	check(arena.tutorial.stage == stage and arena.tutorial_allows_combat_action("shoot") == allowed and arena.tutorial_allows_combat_action("skill") == allowed and arena.tutorial_allows_combat_action("reload") == allowed, label + "射击、技能和换弹权限")
	check(not arena.tutorial_allows_combat_action("stats") and not arena.tutorial_allows_combat_action("weapon_switch") and arena.tutorial_allows_combat_action("open_bench") == (stage == 2), label + "统计、切枪和改装权限")
	_v53_key(arena, KEY_1)
	_v53_key(arena, KEY_2)
	_v53_key(arena, KEY_I)
	check(not arena.stats_open and arena.board.model == 0, label + "按键不能切枪或查属性")
	_v53_click(arena, arena.hud_stats_btn().get_center())
	if stage != 2:
		_v53_key(arena, KEY_Q)
		_v53_key(arena, KEY_TAB)
	check(not arena.stats_open and arena.phase == "combat" and arena.banner_text == banner and arena.tip == tip, label + "误触无弹窗和横幅")
	# 令武器可立即发射，避免上次开火的冷却掩盖输入错误。
	arena.cooldown = 0.0
	if allowed:
		var prior_ammo: int = arena.ammo
		_v53_hold_fire(arena, Vector2(980, 380))
		check(arena.ammo < prior_ammo and not arena.shots.is_empty(), label + "允许持续左键开火")
		_v53_key(arena, KEY_R if stage == 1 else KEY_F)
		check(arena.reload_left > 0.0, label + "开火后允许换弹")
	else:
		arena.skill_energy = 4.0
		arena.ammo -= 1
		var ammo: int = arena.ammo
		var used: int = arena.skills_used
		var count: int = arena.shots.size()
		check(not arena.trigger_skill(), label + "直接施放失败")
		_v53_key(arena, KEY_E)
		_v53_click(arena, arena.FIELD.get_center(), MOUSE_BUTTON_RIGHT)
		_v53_key(arena, KEY_R)
		_v53_key(arena, KEY_F)
		check(arena.skill_energy == 4.0 and arena.skills_used == used and arena.reload_left == 0.0 and arena.phase == "combat", label + "禁止施放、换弹和远处 F 开台")
		_v53_hold_fire(arena, arena.FIELD.get_center())
		check(arena.shots.size() == count and arena.ammo == ammo and arena.cooldown == 0.0, label + "持续按住左键不消耗弹药")
	_v53_key(arena, KEY_ESCAPE)
	check(arena.settings_open and arena.tutorial.stage == stage, label + "Esc 仍可暂停")
	_v53_click(arena, arena.settings_btn(9).get_center())
	check(arena.settings_open and arena.tutorial_mode, label + "设置不能跳到角色选择")
	_v53_key(arena, KEY_ESCAPE)
	check(not arena.settings_open and arena.tutorial.stage == stage, label + "Esc 恢复当前阶段")

func test_v53_strict_tutorial_lock() -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.setup_tutorial()
	check(arena.skills_used == 0 and arena.skill_energy == 2.0, "新兵开局两段能量且未施放")
	_v53_combat_controls(arena, 0)
	arena.skill_energy = 0.25
	arena.tutorial.moved_dist = 90.0
	_v53_key(arena, KEY_SPACE)
	arena.tutorial.step(arena, 0.016)
	check(arena.tutorial.stage == 1 and arena.skill_energy == 4.0 and arena.skill_ready_tier == 2 and is_equal_approx(arena.skill_ready_flash, 1.4), "阶段 1 强制充满并提示超载技")
	_v53_combat_controls(arena, 1)
	arena.enemies.clear()
	arena.tutorial.step(arena, 0.016)
	check(arena.tutorial.stage == 1 and not arena.tutorial.did_skill, "清场不能跳过首次技能教学")
	_v53_key(arena, KEY_E)
	check(arena.skills_used == 1 and arena.last_skill_overcharged, "E 成功释放零式满能超载")
	arena.enemies.clear()
	arena.shots.clear()
	arena.tutorial.step(arena, 0.016)
	arena.pilot = Vector2(120, 380)
	_v53_combat_controls(arena, 2)
	var bench: Rect2 = arena.TutorialStage.BENCH_RECT
	_v53_click(arena, bench.get_center())
	check(arena.phase == "combat" and not arena.tutorial.bench_open, "远处点教学台不能打开")
	_v53_key(arena, KEY_TAB)
	arena.blueprints.append(preload("res://scripts/roster.gd").CUSTOM_BLUEPRINTS[0].spec)
	_v53_check_bench_lock(arena, 1)
	_v53_install_chip(arena, "分裂", 2, true)
	_v53_check_bench_lock(arena, 2)
	_v53_install_chip(arena, "索敌", 3, false)
	check(arena.plan.resonances.any(func(r): return r.id == "cascade") and arena.tutorial_allows_bench_fire(), "分裂和索敌串联激活聚焦裂变并解锁试射")
	_v53_check_bench_lock(arena, 3)
	_v53_hold_fire(arena, arena.next_wave_button().get_center())
	check(not arena.tutorial_test_fired and arena.shots.is_empty(), "试射舱外按住左键不能推进")
	_v53_hold_fire(arena, arena.TEST_BAY.get_center())
	check(arena.tutorial_test_fired and not arena.shots.is_empty(), "试射舱内实际发射后才解锁返回")
	_v53_check_bench_lock(arena, 4)
	_v53_click(arena, arena.next_wave_button().get_center())
	check(arena.phase == "combat" and not arena.tutorial.bench_open and arena.tutorial.stage == 3 and arena.props.is_empty(), "点击返回进入强制面板教学")
	var snapshot: Dictionary = arena.get_player_stats_snapshot()
	check("分裂" in str(snapshot.skill_sources) and "不触发" in snapshot.skill_traits_label and "6 枚" in snapshot.skill_basic_text and "9 枚" in snapshot.skill_overcharge_text, "实际教学装配后显示两档追猎针与纯数值加成说明")
	_v53_key(arena, KEY_I)
	_v53_key(arena, KEY_I)
	_v57_buy_tutorial(arena)
	_v53_combat_controls(arena, 5)
	_v53_click(arena, arena.FIELD.get_center(), MOUSE_BUTTON_RIGHT)
	check(arena.skills_used == 2, "毕业演练可右键施放技能")
	_v53_key(arena, KEY_ESCAPE)
	_v53_click(arena, arena.settings_btn(8).get_center())
	check(arena.pause_confirm == "restart" and arena.tutorial.stage == 5, "首击重开先进入二次防误触确认")
	_v53_click(arena, arena.settings_btn(8).get_center())
	check(arena.tutorial_mode and arena.tutorial.stage == 0 and arena.skills_used == 0, "二次确认重开仍从新兵阶段 0 开始")
	for exit_key in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_TAB]:
		arena.setup_tutorial()
		arena.tutorial._advance_to(arena, 2)
		arena.pilot = bench.get_center()
		if exit_key == KEY_ESCAPE:
			arena.pilot.x = bench.position.x - 35.0
			_v53_click(arena, bench.get_center())
		else:
			_v53_key(arena, KEY_F if exit_key == KEY_ENTER else KEY_Q)
		check(arena.tutorial_spotlight_step() == 1, "近处点击、F 或 Q 可进入教学装配")
		var panel: Node2D = arena.panel_node
		_v53_click(arena, panel.shelf(Circuit.FLIGHT_PARTS.find("分裂")).get_center())
		_v53_mouse(arena, panel.shelf(Circuit.FLIGHT_PARTS.find("索敌")).get_center(), true)
		_v53_drag_to(arena, panel.cell(3))
		_v53_mouse(arena, panel.cell(3), false)
		arena.fire()
		_v53_key(arena, exit_key)
		check(arena.phase == "combat" and arena.tutorial.stage == 3 and not arena.settings_open and not arena.return_to_tutorial and arena.require_fire_release, "第 4 步可安全返回 " + OS.get_keycode_string(exit_key))
	arena.queue_free()

# v5.4：固定枪口、三靶巡逻，独立计时满蓄光路，计时区间不含配装和断言。
func test_v54_laser() -> void:
	var sim: Node2D = preload("res://scenes/lab.tscn").instantiate()
	sim.simulation = true
	var custom_bps: Array = []
	for bp in preload("res://scripts/roster.gd").CUSTOM_BLUEPRINTS:
		custom_bps.append(bp.spec)
	# v8.1 移除激光专属、跳弹追猎、雷暴链裂和任意双羁绊加成后，按相同库存与目标重测。
	var base_scores := {"aoe": 3554.698, "burst": 1391.057, "seek": 2531.321, "sustain": 984.440}
	var custom_scores := {"aoe": 20324.061, "burst": 9701.926, "seek": 13169.003, "sustain": 5373.351}
	for specs in [[], custom_bps]:
		for goal in ["aoe", "burst", "seek", "sustain"]:
			sim.board = Circuit.new(1)
			sim.grant_lab_stock()
			sim.board.unlimited = true
			var start: int = Time.get_ticks_usec()
			var result: Dictionary = sim.board.predict_best(specs, goal)
			var predict_ms: float = (Time.get_ticks_usec() - start) / 1000.0
			sim.plan = sim.board.compile_plan()
			sim.reset_lab()
			var label: String = "v5.4 %s / %s" % [goal, "base" if specs.is_empty() else result.custom]
			print("%s predict %.2fms score %.6f" % [label, predict_ms, result.score])
			var baseline: float = base_scores[goal] if specs.is_empty() else custom_scores[goal]
			check(sim.board.verify_invariants() == "" and is_equal_approx(result.score, sim.board.evaluate_build_score(goal))
				and result.score >= baseline, label + " 配装合法且评分不低于 v8.1 基线")
			if goal not in ["aoe", "burst"]:
				continue
			var beam: RefCounted = sim.beam
			var max_pts: int = 0
			var max_paths: int = 0
			var max_segments: int = 0
			var elapsed_us: int = 0
			var complete := true
			var valid_paths := true
			var total_pts := 0
			for frame in 60:
				sim.elapsed = float(frame) / 60.0
				sim.patrol_targets()
				start = Time.get_ticks_usec()
				beam.trace(sim.plan, sim.pilot, sim.aim, 3.0 + sim.elapsed, sim.targets, sim.hp, sim.FIELD, false, 1.0 / 60.0)
				elapsed_us += Time.get_ticks_usec() - start
				var pts: int = 0
				for path in beam.paths:
					pts += path.points.size()
				total_pts += pts
				complete = complete and pts > 0 and beam.branches <= beam.max_paths and not beam.contacts.is_empty()
				for raw in beam.raw_paths:
					valid_paths = valid_paths and raw.times.size() == raw.points.size() and raw.seg_bounced.size() + 1 == raw.points.size()
					valid_paths = valid_paths and raw.has_bounced == raw.seg_bounced.has(1)
				max_pts = maxi(max_pts, pts)
				max_paths = maxi(max_paths, beam.paths.size())
				max_segments = maxi(max_segments, beam.segments_used)
			print("%s trace %.3f ms/frame pts=%.1f peak=%d paths=%d segments=%d" % [label, elapsed_us / 60000.0, total_pts / 60.0, max_pts, max_paths, max_segments])
			check(complete and max_paths <= 96 and max_segments < beam.MAX_SEGMENTS, label + " 满蓄分支完整且未触及光段上限")
			check(valid_paths and max_pts <= 420, label + " 合并后时间、反弹标志与顶点数匹配")
			# 耗时受机器和后台负载影响，另以段数和顶点数作为确定性的工作量门槛。
			check(elapsed_us < 60 * 6500, label + " 三靶追迹均值低于旧基线下限 6.5ms")
			sim.reset_lab()
			sim.beam_time = 3.0
			var peak_zones := 0
			var sustain_us := 0
			var stable := true
			for frame in 60:
				sim.elapsed = float(frame) / 60.0
				sim.patrol_targets()
				sim.advance_weapon(1.0 / 60.0)
				start = Time.get_ticks_usec()
				sim.sustain_beam(1.0 / 60.0)
				sustain_us += Time.get_ticks_usec() - start
				sim.advance_shots(1.0 / 60.0)
				var zones := 0
				for shot in sim.shots:
					if shot.get("burn_zone", false):
						zones += 1
				peak_zones = maxi(peak_zones, zones)
				stable = stable and sim.beam_ratio == 1.0 and not beam.paths.is_empty() and beam.segments_used < beam.MAX_SEGMENTS
			print("%s sustain %.3f ms/frame peak zones=%d" % [label, sustain_us / 60000.0, peak_zones])
			check(stable and peak_zones <= 6 and (sim.plan.orbit.is_empty() or peak_zones > 0), label + " 持续开火 60 帧不超燃烧区上限")
	sim.free()

func test_v54_optics() -> void:
	var Beam = preload("res://scripts/beam.gd")
	var beam: RefCounted = Beam.new()
	var board := Circuit.new(1)
	board.clear_layer(false)
	board.unlimited = true
	var plan: Dictionary = board.compile_plan()
	plan.seek = 2
	plan.pierce = 2
	plan.stages = [{"length": 500.0, "speed": 240.0, "chip": ""}]
	var origin := Vector2(160, 360)
	var area := Rect2(48, 126, 726, 470)
	var far := origin + Vector2.RIGHT * 450.0
	beam.trace(plan, origin, Vector2.RIGHT, 3.0, [far], [0.0], area, true)
	check(beam.segments_used == 1 and beam.paths[0].points.size() == 2 and beam.pull_links.is_empty(),
		"无可用目标时一次走完直线")
	beam.trace(plan, origin, Vector2.RIGHT, 3.0, [far], [100.0], area, true)
	check(beam.pull_links.size() == 1 and beam.pull_links[0].from == origin + Vector2.RIGHT * 112.0
		and beam.contacts.size() == 1 and is_equal_approx(beam.contacts[0].time, 426.0 / 435.0)
		and is_equal_approx(beam.raw_paths[0].times[-1], 500.0 / 435.0), "跳过空段后入圈、命中与终点时刻精确")
	beam.trace(plan, origin, Vector2.RIGHT, 3.0, [Vector2(300, 360), Vector2(450, 260)], [100.0, 100.0], area, true)
	check(beam.contacts.size() == 2 and beam.contacts[0].target == 0 and beam.contacts[1].target == 1
		and beam.contacts[1].time > beam.contacts[0].time and beam.contacts[1].dir.y < 0.0, "直段穿透后重新锁定并转弯")

	var nova: Dictionary = preload("res://scripts/roster.gd").CUSTOM_BLUEPRINTS[5].spec
	board.install(1, nova)
	board.equip(true, 2, "收束")
	plan = board.compile_plan()
	beam.trace(plan, origin, Vector2.RIGHT, 3.0, [], [], area, true)
	var cold: RefCounted = Beam.new()
	for scenario in ["复用", "近靶", "掩体", "未满长", "增益改变", "转向"]:
		var aim: Vector2 = Vector2.RIGHT.rotated(0.3) if scenario == "转向" else Vector2.RIGHT
		var pos: Vector2 = origin + Vector2.RIGHT * 20.0 if scenario == "近靶" else far
		var blocks: Array = [Rect2(173, 320, 8, 80)] if scenario == "掩体" else []
		var duration: float = 0.02 if scenario == "未满长" else 3.0
		if scenario == "增益改变":
			plan.rule.gain = 1.5
		cold.reset()
		for solver in [beam, cold]:
			solver.trace(plan, origin, aim, duration, [pos], [100.0], area, false, 1.0 / 60.0, blocks)
		check(beam.paths == cold.paths and beam.contacts == cold.contacts and beam.tips == cold.tips
			and beam.fused_events == cold.fused_events and beam.reflections == cold.reflections
			and beam.segments_used == cold.segments_used and beam.branches == cold.branches,
			"收束枪口缓存与独立追迹一致 · " + scenario)

func test_v54_feedback() -> void:
	var Advisor = preload("res://scripts/advisor.gd")
	var sim: Node2D = preload("res://scenes/lab.tscn").instantiate()
	sim.simulation = true
	for wave in range(1, 5):
		var report: Dictionary = Advisor.debrief({}, sim.board, false, wave, 1)
		var hint: String = report.insights[0]
		var full_text: String = str(report)
		check(("第 %d 回合失守" % wave) in hint and "60% 减伤" in hint and "4 目标智能预测" in hint
			and "一键应用参谋" not in hint and "%d" not in full_text and "%s" not in full_text and "%f" not in full_text,
			"第 %d 回合复盘无残留占位符且指向当前预测按钮" % wave)
	check(sim.is_predict_unlocked() and sim.unlocked_module_count() == Circuit.all_modules().size(), "离线模拟开放全部模块")
	check(sim._panel_needs_redraw(0.0, false, false) and not sim._panel_needs_redraw(0.1, false, false)
		and sim._panel_needs_redraw(0.021, false, false), "闲置面板 0.12 秒刷新")
	sim.board.boosted[0][1] = true
	check(sim._panel_needs_redraw(0.0, false, false), "原地修改升级状态立即刷新面板")
	check(sim._panel_needs_redraw(0.0, true, false) and sim._panel_needs_redraw(0.0, true, false)
		and sim._panel_needs_redraw(0.0, false, false) and sim._panel_needs_redraw(0.0, false, true)
		and sim._panel_needs_redraw(0.0, false, true), "悬停、离开和拖动面板及时刷新")
	sim.free()

func test_v54_burn() -> void:
	var Roster = preload("res://scripts/roster.gd")
	var sim: Node2D = preload("res://scenes/lab.tscn").instantiate()
	sim.simulation = true
	for mode in ["星环", "双星平行", "双星收束"]:
		var bp: Dictionary = Roster.CUSTOM_BLUEPRINTS[1 if mode == "星环" else 5].spec
		sim.board = Circuit.new(1)
		sim.board.clear_layer(false)
		sim.board.unlimited = true
		check(sim.board.install(1, bp) == "", mode + " 安装")
		if mode == "双星收束":
			sim.board.equip(true, 2, "收束")
		sim.plan = sim.board.compile_plan()
		sim.reset_lab()
		sim.hp.fill(0.0)
		sim.beam_time = 3.0
		sim.sustain_beam(1.0 / 60.0)
		var parallel: bool = mode == "双星平行"
		check(sim.shots.size() == 1 and sim.beam.fused_events.size() == int(mode == "双星收束"), mode + " 激光末端点燃")
		if sim.shots.is_empty():
			continue
		var zone: Dictionary = sim.shots[0]
		var op: Dictionary = sim.plan.orbit
		var ticks: int = 11 if mode == "星环" else 10
		var scale: float = 3.6 if mode == "双星收束" else 1.0
		var expected: float = 24.0 * 0.72 * scale * 0.35 * float(op.count) * 1.35
		check(zone.tick_interval == 0.25 and zone.tick_cd == 0.0 and float(zone.damage) >= 2.0
			and is_equal_approx(zone.damage, expected / ticks * (1.60 if parallel else 1.0)), mode + " 每跳按满蓄末端威力结算")
		if parallel:
			check(zone.merge_stacks == 2, "双星平行落点合并")
			expected *= 1.60 * 12.0 / ticks
			ticks = 12
		sim.targets[0] = zone.center
		sim.hp[0] = 250.0
		for _frame in 180:
			sim.advance_shots(1.0 / 60.0)
		check(sim.shots.is_empty() and sim.hits == ticks and is_equal_approx(250.0 - sim.hp[0], expected), mode + " 单区跳数、总伤和消散")
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.enemies.clear()
	arena.enemies.append({"kind": "scout", "p": Vector2(320, 360), "hp": 100.0, "flash": 0.0})
	arena.popups.clear()
	arena.damage_enemy(0, 2.0, Vector2(320, 360))
	arena.damage_enemy(0, 1.99, Vector2(320, 360))
	arena.damage_enemy(0, 2.0, Vector2(320, 360), "laser")
	check(arena.popups.size() == 1 and arena.popups[0].text == "−2", "实战非激光伤害从 2.0 开始飘字，直射激光阈值不变")
	var orbit: Dictionary = Roster.CUSTOM_BLUEPRINTS[1].spec.steps[2]
	for world in [sim, arena]:
		var center := Vector2(320, 360)
		world.spawn_orbit_ring(center, 5.25, orbit)
		var zone: Dictionary = world.shots[0]
		var damage: float = zone.damage
		check(is_equal_approx(damage * 11.0, 35.4375), "实弹星环单区总伤")
		Circuit.advance_burn_zone(zone, 0.1)
		var cd: float = zone.tick_cd
		world.spawn_orbit_ring(center + Vector2.RIGHT * 24.0, 5.25, orbit)
		check(world.shots.size() == 1 and is_equal_approx(zone.life, 3.09) and zone.tick_cd == cd
			and is_equal_approx(zone.damage, damage * 1.60), "重叠后延长寿命和伤害，保留跳伤时钟")
		for _i in 5:
			world.spawn_orbit_ring(center, 5.25, orbit)
		world.spawn_orbit_ring(center, 1.0, orbit)
		check(world.shots.size() == 1 and is_equal_approx(zone.damage, damage * 2.80), "连续添焰有上限，弱焰不稀释强焰")
		for i in range(1, 7):
			world.spawn_orbit_ring(center + Vector2.RIGHT * 200.0 * i, 5.25, orbit)
		check(world.shots.size() == 6 and world.shots[0].center == center + Vector2.RIGHT * 200.0, "相距 200px 独立点燃，第七区替换最早一区")
	arena.free()
	sim.free()

# v5.5 · 星弧、光路隔离、战役节奏与技能上限
func test_v55() -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	root.add_child(arena)
	arena.set_physics_process(false)
	_test_v55_weapon(arena)
	_test_v55_mirrors(arena)
	_test_v55_schedule(arena)
	_test_v55_loot(arena)
	_test_v55_skills(arena)
	arena.free()

func _test_v55_weapon(arena: Node2D) -> void:
	check(arena.single_weapon_mode() and Circuit.GUN_NAMES == ["星弧", "星弧"], "战役统一星弧")
	for pilot in 3:
		arena.setup_run(pilot, 1, 5500 + pilot)
		var board: Circuit = arena.board
		check(board.model == int(pilot == 1) and arena.plan.laser == (pilot == 1), "只有星织配备激光")
		for phase in ["combat", "hub", "shop", "intermission"]:
			arena.phase = phase
			for model in 2:
				_v53_key(arena, KEY_1 if model == 0 else KEY_2)
				arena.switch_weapon(model)
				check(arena.board == board and arena.stored.is_empty() and arena.quick_swap_t == 0.0,
					"%s 机师 %d 忽略型号 %d" % [phase, pilot, model])
		for x in [125, 293]:
			check(not arena.panel_node.action_at(Vector2(x, 31)).begins_with("weapon:"), "战役旧页签没有切换热区")
		var pill: Rect2 = arena.weapon_button(board.model)
		var gap: float = arena.intermission_stats_btn().position.x - pill.end.x
		var stats_size: Vector2 = arena.font.get_string_size("HP 999/999  ·  甲 999/999  ·  弹匣 24/24", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		check(stats_size.x + 24 <= gap, "星弧与属性入口之间可容纳三位生命、护甲和两位弹匣")
	arena.start_wave(1)
	var rule := {"scope": "pair", "contact": "cross", "gain": 1.6, "range_scale": 3.5}
	for side in [-1, 1]:
		arena.launch(Vector2(200, 360 + side * 8), Vector2(200, -side * 100),
			{"tone": "red" if side < 0 else "blue", "pair": 1, "rule": rule})
	arena.advance_shots(0.1)
	check(arena.shots.size() == 1 and arena.shots[0].tone == "purple" and is_equal_approx(arena.shots[0].damage, 48.0),
		"单武器仍可依照弹对规则融合红蓝实弹")
	var bench: Node2D = preload("res://scenes/lab.tscn").instantiate()
	bench.simulation = true
	root.add_child(bench)
	var panel: Node2D = bench.get_node("CircuitPanel")
	for mode in [1, 0]:
		var action: String = panel.action_at(bench.weapon_button(mode).get_center())
		check(action == "weapon:%d" % mode, "自由靶场模式页签仍可点击")
		_v53_key(bench, KEY_2 if mode == 1 else KEY_1)
		check(bench.board.model == mode and bench.plan.laser == (mode == 1) and "星弧" in bench.tip, "按键切换星弧试射模式")
		bench.board.clear_layer(false)
		bench.board.clear_layer(true)
		var plan: Dictionary = bench.board.compile_plan()
		if mode == 1:
			check(plan.speed == 240 and plan.capacity == 12 and plan.reach == 360 and plan.dps == 24, "激光裸枪参数")
		else:
			check(plan.speed == 200 and plan.capacity == 8 and plan.base_reach == 300 and plan.damage == 15 and is_equal_approx(plan.interval, 0.43), "实弹裸枪参数")
	bench.free()

func _v55_straight_beam(arena: Node2D, context: String) -> void:
	arena.stop_beam()
	arena.pilot = Vector2(230, 108)
	arena.aim = Vector2.RIGHT
	arena.sustain_beam(0.8)
	var beam: RefCounted = arena.beam
	check(beam.reflections.is_empty() and beam.paths.size() == 1 and beam.paths[0].points.size() == 2
		and beam.paths[0].points[0] == arena.pilot and beam.paths[0].points[1].x > 368
		and is_equal_approx(beam.paths[0].points[1].y, 108.0), context + " 裸激光直穿试射镜原位置")

func _test_v55_mirrors(arena: Node2D) -> void:
	arena.setup_run(1, 1, 5510)
	arena.board.clear_layer(false)
	arena.board.clear_layer(true)
	for shop in [false, true]:
		arena.wave = 3 if shop else 1
		arena.enter_hub(shop, false)
		var room: String = arena.phase
		arena.execute_room_target({"kind": "workbench"})
		var mirror: Array = arena.mirrors.duplicate(true)
		arena.pilot = Vector2(230, 108)
		arena.sustain_beam(0.8)
		check(arena.phase == "intermission" and arena.beam.reflections.size() == 1
			and Vector2(arena.beam.reflections[0].p).is_equal_approx(Vector2(368, 108)), "试射舱内真实镜面仍可反射")
		arena.modify("play")
		check(arena.phase == room and arena.mirrors.is_empty() and arena.fade_paths.is_empty(), room + " 返回后清除镜面与光路余辉")
		_v55_straight_beam(arena, room)
		arena.mirrors = mirror
		_v55_straight_beam(arena, room + " 残留镜面防御")
		arena.launch(Vector2(358, 108), Vector2(200, 0), {})
		arena.advance_shots(0.10)
		check(arena.shots.size() == 1 and arena.shots[0].p == Vector2(378, 108) and arena.shots[0].v == Vector2(200, 0), room + " 实弹忽略残留镜面")
	arena.setup_tutorial()
	check(arena.mirrors.is_empty(), "重开战役清除镜面")
	arena.start_wave(2)
	arena.tutorial.reset(arena)
	check(arena.mirrors.is_empty(), "重置教学即使上一波有镜面也能清场")
	arena.tutorial._advance_to(arena, 2)
	arena._open_tutorial_bench()
	arena.modify("fpart:分裂")
	arena.modify("fpart:索敌")
	arena.fire()
	arena.modify("play")
	check(arena.phase == "combat" and arena.tutorial.stage == 3 and arena.mirrors.is_empty(), "完成教学改装后清除试射镜")
	_v53_key(arena, KEY_I)
	_v53_key(arena, KEY_I)
	_v57_buy_tutorial(arena)
	# 教学默认实弹，直接注入裸激光计划复测同一路径。
	var bare := Circuit.new(1)
	bare.clear_layer(false)
	arena.plan = bare.compile_plan()
	_v55_straight_beam(arena, "教学")
	var beam: RefCounted = arena.beam
	var origin := Vector2(160, 360)
	var wall := [Rect2(390, 300, 16, 120)]
	for blocks in [[], wall]:
		beam.trace(arena.plan, origin, Vector2.RIGHT, 2.0, [Vector2(302, 310)], [100], Rect2(80, 100, 360, 470), true, 0.016, blocks)
		var end_x := 440.0 if blocks.is_empty() else 390.0
		check(beam.reflections.is_empty() and beam.paths[0].points == PackedVector2Array([origin, Vector2(end_x, 360)]), "无镜面时裸激光遇边界或掩体只截断")
	var distant := [{"a": Vector2(410, 320), "b": Vector2(410, 400), "n": Vector2.LEFT}]
	var seek: Dictionary = bare.compile_plan()
	seek.seek = 1
	seek.pierce = 1
	beam.trace(seek, origin, Vector2.RIGHT, 2.0, [Vector2(260, 360), Vector2(320, 300)], [100, 100], arena.FIELD, true, 0.016, [], distant)
	check(beam.contacts.size() == 2 and beam.reflections.is_empty(), "穿透近靶后改锁侧靶，不在远镜前凭空反射")
	# 当前有镜面时求解器逐步推进。单测合并长段被近靶截短时的镜面标记。
	beam.ray_p = origin
	beam.ray_dir = Vector2.RIGHT
	beam.ray_targets.clear()
	beam.ray_targets.append(0)
	beam.ray_left = 2
	beam.seek_quantum = 14.0
	var clipped: float = beam.clip_surfaces(origin.x, origin.y, 1.0, 0.0, 360.0)
	check(beam.seg_hit_mirror and clipped == 250.0, "候选光段先与远镜相交")
	var shortened: float = beam.hit_targets(clipped, 300.0, 0.0, 1.0, 0.0, 1)
	check(shortened == 84.0 and beam.ray_left == 1 and not beam.seg_hit_mirror and beam.seg_wall_axis == -1, "截短到近靶所在步末后清除镜面与墙标记")
	for side in [-1.0, 1.0]:
		var direction := Vector2(1, side * 0.002).normalized()
		var grazing := [{"a": Vector2(200, 360), "b": Vector2(480, 360), "n": Vector2.UP}]
		beam.trace(arena.plan, Vector2(320, 360) - direction * 120.0, direction, 2.0, [], [], arena.FIELD, true, 0.016, [], grazing)
		check(beam.reflections.size() == 1 and (360.0 - beam.paths[0].points[-1].y) * side > 1.4, "双侧掠射只反射一次且法线推离镜面")

func _test_v55_schedule(arena: Node2D) -> void:
	const Advisor = preload("res://scripts/advisor.gd")
	const LENGTHS := [7, 8, 9, 10, 12]
	const BOSSES := [[7], [8], [9], [5, 10], [6, 12]]
	for i in LENGTHS.size():
		arena.setup_run(0, i + 1, 5520 + i)
		var last: int = LENGTHS[i]
		check(arena.campaign_max_waves() == last, "难度 %d 共 %d 波" % [i + 1, last])
		for w in range(1, last + 1):
			var boss: bool = w in BOSSES[i]
			var commander: bool = w % 3 == 0 and not boss
			var context := "难度 %d 第 %d 波" % [i + 1, w]
			arena.start_wave(w)
			check(arena.skill_energy == 2.0 and arena.is_boss_wave(w) == boss and arena.is_midboss_wave(w) == commander, context + " 开局两段，主脑与指挥官不重叠")
			var info: Dictionary = Advisor.wave_profile(w, last)
			var review: Dictionary = Advisor.debrief({}, arena.board, false, w, i + 1, last)
			check((info.kind == "boss") == boss and ("首领" in review.insights[0]) == boss, context + " 预告与复盘一致")
			if boss:
				var enemy: Dictionary = arena.make_enemy("boss", arena.pilot)
				var arch_m: float = float(V57Roster.BOSS_ARCHETYPES.get(enemy.boss_id, {}).get("hp_mult", 1.0))
				var hp: float = 2175.0 * arena.diff_data.enemy_hp_mult * (1.0 + maxi(0, w - 7) * 0.12) * (0.72 if w < last else 1.0) * arch_m
				check(arena.spawn_portals[0].kind == "boss" and enemy.hp == roundf(hp) and arena.sector_event.kind == "overcharge", context + " 主脑血量及充能圈")
			elif commander:
				check(arena.spawn_portals[0].kind == "commander", context + " 指挥官出场")
			else:
				var extra: int = arena.diff_data.extra_enemies
				if w == 1 and i < 4:
					extra = 1 if i == 3 else 0
				elif w == 2 and i < 4:
					extra = mini(1, extra)
				var sid_s := String(arena.special_stage.get("id", ""))
				if sid_s == "swarm_tide":
					check(arena.remaining_enemy_count() >= 14 and arena.remaining_enemy_count() <= 24, context + " 蜂群潮汐 2.5× 敌机数")
				elif sid_s == "titan_phalanx":
					check(arena.remaining_enemy_count() >= 5 and arena.remaining_enemy_count() <= 11, context + " 巨像盾阵敌机数")
				else:
					check(arena.remaining_enemy_count() == mini(14, 5 + mini(w, 6) + extra), context + " 常规敌机数封顶")
		arena.endless_mode = true
		for offset in range(1, 11):
			var w: int = last + offset
			check(arena.is_boss_wave(w) == (offset % 5 == 0) and (Advisor.wave_profile(w, last).kind == "boss") == arena.is_boss_wave(w), "无尽按各难度终波起每五波刷新主脑")
		arena.start_wave(last + 5)
		var endless_boss: Dictionary = arena.make_enemy("boss", arena.pilot)
		var e_arch_m: float = float(V57Roster.BOSS_ARCHETYPES.get(endless_boss.boss_id, {}).get("hp_mult", 1.0))
		check(endless_boss.hp == roundf(2175.0 * arena.diff_data.enemy_hp_mult * (1.0 + (last - 7) * 0.12) * pow(1.11, 5) * e_arch_m), "无尽首领耐久从终波起计算")
	const Profile = preload("res://scripts/profile.gd")
	var path := "user://smoke_v59_smoke_v55_%d.json" % OS.get_process_id()
	var loss: Dictionary = Profile.record_run({"wave": 10, "diff_level": 5}, path)
	check(loss.newly_unlocked.is_empty(), "深渊第十波失守不能误领主脑或无尽成就")
	var clear: Dictionary = Profile.record_run({"wave": 12, "diff_level": 5, "won": true}, path)
	check(clear.newly_unlocked.size() == 2 and not clear.profile.achievements.has("endless_push"), "通关只获得主脑与深渊成就")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _test_v55_loot(arena: Node2D) -> void:
	const Roster = preload("res://scripts/roster.gd")
	const Shop = preload("res://scripts/shop_room.gd")
	const Advisor = preload("res://scripts/advisor.gd")
	const BASIC := ["棱镜", "星环", "折光追击", "极光折跃"]
	arena.setup_run(0, 1, 5530)
	var board: Circuit = arena.board
	var rng: RandomNumberGenerator = arena.rng
	var rare_reward := false
	var rare_shop := false
	var t3_drop := false
	var t3_reward := false
	for w in range(1, 8):
		arena.start_wave(w)
		var tier: int = [1, 1, 1, 2, 2, 2, 3][w - 1]
		var shop_tier: int = [1, 1, 2, 2, 2, 3, 3][w - 1]
		check(Roster.max_module_tier_for_wave(w) == tier, "第 %d 波掉落等级上限" % w)
		for shop in [false, true]:
			var pool: Array = Roster.available_blueprints_for_wave(w, true, shop)
			if w < (3 if shop else 4):
				check(pool.is_empty(), "商店/战利品开放前拒绝试制蓝图")
			elif w < (6 if shop else 7):
				var names: Array = []
				for bp in pool:
					if bp.watts <= 8 and not Roster.is_single_use_blueprint(bp.spec):
						names.append(bp.name)
				check(pool.size() == 4 and names == BASIC, "过渡期只有四张可复用基础蓝图")
			else:
				check(pool == Roster.all_blueprints(true) and Roster.available_blueprints_for_wave(w, false, shop) == Roster.all_blueprints(false), "高阶蓝图按成就开放")
		for trial in range(1, 21):
			rng.seed = trial
			var context := "第 %d 波 种子 %d" % [w, trial]
			for part in Circuit.all_modules():
				board.owned[part] = 0
			var choices: Array = Roster.build_rewards(board, rng, w, true)
			var stock: Array = Shop.generate_stock(board, rng, w, true)
			var valid: bool = choices.size() == 3 and stock.size() == 5
			var offered := false
			for card in choices:
				for part in card.get("parts", []):
					valid = valid and Circuit.MODULE_TIER[part] <= tier
					if w == 7 and Circuit.MODULE_TIER[part] == 3:
						t3_reward = true
				valid = valid and card.kind != "blueprint"
				if card.kind == "wildcard_core":
					offered = true
					valid = valid and w >= 4
					if w == 7:
						rare_reward = true
			check(valid and (w != 4 or offered), context + " 奖励等级与万能核心门控（零蓝图免费掉落）")
			var fifth: Dictionary = stock[4]
			valid = Circuit.MODULE_TIER[stock[0].part] <= shop_tier and Circuit.MODULE_TIER[stock[1].part] <= shop_tier
			if w < 3:
				valid = valid and fifth.kind == "armor_dmg" and fifth.kind != stock[3].kind and fifth.price >= 32 and fifth.price <= 42
			else:
				# v8.0：黑市商摊严禁售卖试制蓝图（仅左下制作台开放），5 号货位改为售卖紫色万能核心
				valid = valid and fifth.kind == "wildcard_core" and int(fifth.get("wildcards", 0)) == 1
				if w == 6:
					rare_shop = true
			check(valid and fifth.pos == Shop.ITEM_SPOTS[4] and stock.all(func(it): return String(it.kind) != "blueprint"), context + " 商店货位与等级（严禁直售蓝图）")
			for at_cap in [false, true]:
				if at_cap:
					for part in Circuit.all_modules():
						if Circuit.MODULE_TIER[part] <= shop_tier:
							board.owned[part] = Circuit.module_collect_cap(part)
					stock = Shop.generate_stock(board, rng, w, true)
					valid = stock[0].kind == "rate" and stock[1].kind == "dmg"
					for card in Roster.build_rewards(board, rng, w, true):
						for part in card.get("parts", []):
							valid = valid and Circuit.MODULE_TIER[part] <= tier
					check(valid, context + " 当前等级全满只售属性强化，奖励不越级")
				arena.pickups.clear()
				arena.wave_part_drops = 0
				for j in 24:
					arena.maybe_drop({"kind": "scout", "elite": "swift" if j % 2 else "", "p": arena.pilot})
				arena.maybe_drop({"kind": "commander", "p": arena.pilot})
				valid = arena.wave_part_drops >= 1
				for loot in arena.pickups:
					valid = valid and loot.type in ["coin", "part", "wildcard"]
					if loot.type == "wildcard":
						valid = valid and w >= 3
					if loot.type == "part":
						valid = valid and Circuit.MODULE_TIER[loot.kind] <= tier
						if w == 7 and Circuit.MODULE_TIER[loot.kind] == 3:
							t3_drop = true
				check(valid, context + " 击杀掉落不越级，满配 %s" % str(at_cap))
	check(t3_drop and t3_reward and rare_reward and rare_shop, "第 7 波实掉 T3 与万能核心，第 6 波黑市出现高阶合成蓝图")
	arena.wave = 3
	arena.enter_hub(true, false)
	arena.credits = 100
	check(arena.refresh_shop_stock() and arena.shop_stock[4].kind == "wildcard_core" and arena.shop_stock.all(func(it): return String(it.kind) != "blueprint"), "首轮黑市刷新不售蓝图，5 号位售卖万能核心")
	arena.shop_stock = Shop.generate_stock(board, rng, 2)
	var core: Dictionary = arena.shop_stock[4]
	var rec: Dictionary = Advisor.recommend_shop(board, [core], arena.credits, 0.7, 3)
	check(rec.index == 0 and "护甲" in rec.reason and "8%" in rec.reason, "导购说明战术核心两种效果")
	var hp: float = arena.player_hp
	var armor: float = arena.player_max_armor
	var dmg: float = arena.damage_mult
	check(arena.buy_shop_item(4) and not arena.buy_shop_item(4) and arena.credits == 92 - core.price
		and arena.player_max_hp == hp and arena.player_hp == hp and arena.player_max_armor == armor + 5 and is_equal_approx(arena.damage_mult, dmg + 0.08), "复合护甲板仅扣款一次，最大护甲 +5、伤害 +8%，不改生命")

func _test_v55_skills(arena: Node2D) -> void:
	for pilot in 3:
		arena.setup_run(pilot, 5, 5540 + pilot)
		var board: Circuit = arena.board
		board.clear_layer(false)
		board.clear_layer(true)
		board.bonus_watts = 50
		for part in Circuit.all_modules():
			board.owned[part] = Circuit.module_collect_cap(part)
		board.grid = ["枪械", "分裂", "分裂", "穿甲", "穿甲", "穿甲", "链雷", "链雷", "爆炸", "爆炸", "反弹", "反弹"]
		for part in ["扇射", "收束", "暴击", "速射"]:
			board.smart_toggle_gun_part(part)
		arena.fire_rate_bonus = 2.0
		arena.start_wave(1)
		arena.obstacles.clear()
		var sp: Dictionary = arena.weapon_skill_profile()
		check(board.verify_invariants() == "" and arena.plan.path.size() == 12 and arena.plan.crit_chance == 0.25, "满板高射速构筑合法")
		check(sp.dmg_scale == 1.85 and sp.rate_scale == 1.45 and is_equal_approx(sp.crit_chance, 0.1625) and sp.blast == 0
			and sp.chain_lightning == 0 and sp.armor_pierce == 3 and sp.ricochet == 0 and "暴击16%" in sp.traits_label, "高输出武器仅继承封顶数值加成（零模块特效）且与属性面板一致")
		for energy in [2.0, 4.0]:
			var oc: bool = energy == 4.0
			arena.skill_energy = energy
			arena.shots.clear()
			check(arena.trigger_skill() and arena.last_skill_overcharged == oc, "按当前能量施放对应技能")
			if pilot == 0:
				var duration: float = 3.2 + 0.85 * 0.90 if oc else 2.2 + 0.85 * 0.70
				check(is_equal_approx(arena.overdrive_t, duration), "零式爆发持续时间")
			if pilot == 1:
				check(arena.pylons.size() == 1 and arena.pylons[0].overcharged == oc, "重复施放替换上一座折光塔")
				var tower: Dictionary = arena.pylons[0]
				var life: float = 5.0 + 0.85 * 1.15 if oc else 3.8 + 0.85 * 0.90
				check(is_equal_approx(tower.life, life), "折光塔实际持续时间符合上限")
				arena.enemies = [arena.make_enemy("boss", tower.p + Vector2(100, 0))]
				arena.advance_pylons(0.16)
				check(is_equal_approx(tower.fire_cd, (0.62 if oc else 0.72) / 1.45), "折光塔射速继承上限")
			else:
				var count: int = (10 if oc else 6) if pilot == 0 else (9 if oc else 6)
				var base: float = (13.0 if oc else 10.0) if pilot == 0 else (10.0 if oc else 8.0)
				var valid: bool = arena.shots.size() == count
				for shot in arena.shots:
					valid = valid and is_equal_approx(shot.damage, base * (arena.damage_mult + 0.08) * 1.85) and shot.blast == 0 and shot.chain_lightning == 0 and shot.ricochet == 0 and is_equal_approx(shot.crit_chance, 0.1625)
				check(valid, "追猎针与火花的数量、伤害和数值加成封顶且零特效触发")
	arena.setup_run(0, 1, 5544)
	arena.overdrive_t = 1.0
	arena.fire()
	check(is_equal_approx(arena.cooldown, arena.plan.interval / 1.22) and is_equal_approx(arena.shots[0].damage, arena.plan.damage * (arena.damage_mult + 0.08) * 1.15), "过载实弹伤害 +15%，射速 +22%")
	arena.setup_run(1, 1, 5545)
	arena.board.clear_layer(false)
	arena.board.clear_layer(true)
	arena.start_wave(1)
	arena.obstacles.clear()
	arena.enemies = [arena.make_enemy("boss", arena.pilot + Vector2(100, 0))]
	arena.overdrive_t = 2.0
	arena.sustain_beam(0.5)
	var ratio: float = 0.5 * 1.22 / arena.plan.charge
	var damage: float = Circuit.beam_dps(arena.plan, ratio) * (arena.damage_mult + 0.08) * 1.15 * lerpf(0.25, 1.0, ratio) * 0.5
	check(is_equal_approx(arena.beam_ratio, ratio) and is_equal_approx(arena.laser_damage, damage), "过载激光伤害 +15%，充能 +22%")

func test_v56() -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	root.add_child(arena)
	arena.set_physics_process(false)
	_test_v56_bosses(arena)
	_test_v56_endless_balance(arena)
	_test_v56_skill_scaling(arena)
	_test_v56_burn_merge()
	_test_v56_deflect_rework(arena)
	_test_v56_tutorial_stats_panel(arena)
	arena.free()

func _v56_spawn(a: Node2D, id: String) -> Dictionary:
	a.setup_run(0, 1, 5601)
	a.campaign_boss_id = id
	a.start_wave(7)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	return a.enemies[0]

func _test_v56_bosses(a: Node2D) -> void:
	const Roster = preload("res://scripts/roster.gd")
	var pos := Vector2(680, 380)
	for level in range(1, 4):
		a.setup_run(0, level, 56 + level)
		check(a.campaign_boss_id == "overmind" and a.vanguard_boss_id == "overmind", "普通战役固定主脑 %d" % level)
	a.setup_run(0, 1, 561)
	for w in [3, 6]:
		a.wave = w
		var cmd: Dictionary = a.make_enemy("commander", pos)
		check(cmd.max_hp == (720.0 if w == 3 else 1195.0) and cmd.shield_hp == roundf(cmd.max_hp * 0.15), "指挥官成长与外盾 %d" % w)
	for level in [4, 5]:
		var pairs := {}
		for seed_val in range(1, 17):
			a.setup_run(0, level, seed_val)
			var pair: Array = [a.campaign_boss_id, a.vanguard_boss_id]
			check(pair[0] != pair[1] and not "overmind" in pair and Roster.BOSS_ARCHETYPES.has(pair[0]) and Roster.BOSS_ARCHETYPES.has(pair[1]), "高难首领互斥 %d/%d" % [level, seed_val])
			pairs[str(pair)] = true
		check(pairs.size() >= 4, "高难种子可产生多种配对")
		for w in [5 if level == 4 else 6, a.campaign_max_waves()]:
			a.wave = w - 1
			a.refresh_advisor()
			a.start_wave(w)
			a.advance_spawns(1.1)
			var unit: Dictionary = a.enemies[0]
			check(unit.boss_name in a.advisor_brief.threat and unit.boss_id == a.last_boss_id and unit.boss_id == (a.campaign_boss_id if w == a.campaign_max_waves() else a.vanguard_boss_id), "预告与传送门实际首领一致")
	a.endless_mode = true
	var picked := {}
	for i in range(1, 56):
		var last: String = a.last_boss_id
		var w: int = a.campaign_max_waves() + 5 * i
		var preview: String = a.boss_id_for_wave(w)
		a.start_wave(w)
		check(preview == a.last_boss_id and last != preview, "无尽第 %d 次首领抽签不连重" % i)
		picked[preview] = true
	check(picked.size() == 7, "无尽首领全池可达（含 3 名大型机械泰坦首领）")
	for mode in ["normal", "endless", "abyss"]:
		var e := _v56_spawn(a, "overmind")
		if mode == "endless":
			a.endless_mode = true
		if mode == "abyss":
			a.diff_data = Roster.DIFFICULTIES[4]
		a.spawn_enemy_bullet(pos, Vector2.LEFT, 5, Color.RED)
		a.damage_enemy(0, 99999.0, e.p)
		var shield := roundf(2175.0 * (0.18 if mode == "normal" else 0.28))
		check(e.hp == 1087.5 and e.phase2 and e.phase_invuln == 1.0 and e.shield_hp == shield and a.enemy_shots.is_empty() and a.spawn_portals.size() == 2, "主脑锁血、清弹、护卫与过载盾 " + mode)
		a.advance_enemies(0.75)
		a.damage_enemy(0, 99999.0, e.p, "laser")
		check(e.hp == 1087.5 and e.shield_hp == shield and a.total_damage == 1087.5, "无敌不扣盾、不虚增伤害")
		a.advance_enemies(0.25)
		a.damage_enemy(0, 99999.0, e.p)
		check(e.hp == 0.0, "转场后不再锁血")
	var weaver := _v56_spawn(a, "prism_weaver")
	a._advance_weaver(weaver, 3.0)
	a._advance_hazards(8.0)
	check(a.mirrors.all(func(m): return not m.has("ttl")), "临时折射镜在 8 秒后到期")
	weaver = _v56_spawn(a, "prism_weaver")
	check(a.enemies.size() == 3 and a.enemies[1].kind == "prism_node" and a.enemies[1].hp == 305.0, "双节点随本体出场")
	a.damage_enemy(0, 100.0, pos)
	check(weaver.hp == 2103.0, "双节点减伤 28%")
	a.damage_enemy(1, 999.0, pos)
	a.damage_enemy(0, 100.0, pos)
	check(weaver.vuln_t == 4.0 and weaver.hp == 1995.5, "破节点后剩余减伤与易伤相乘")
	weaver.tp_cd = 0.01
	weaver.hazard_cd = 0.01
	a.advance_enemies(0.02)
	check(weaver.tp_telegraph == 0.75 and weaver.tp_target.distance_to(a.pilot) >= 210.0 and a.mirrors[-1].ttl == 8.0, "安全折跃提前预告与临时镜")
	a.pilot = weaver.tp_target
	a.advance_enemies(0.75)
	check(weaver.tp_telegraph == 0.75 and a.pilot.distance_to(weaver.tp_target) >= 210.0, "预警时冲到落点必须重新预警")
	var destination: Vector2 = weaver.tp_target
	a.advance_enemies(0.75)
	check(weaver.p.is_equal_approx(destination) and weaver.p.distance_to(a.pilot) >= 210.0 and weaver.tp_telegraph == 0.0, "织网者抵达预警点")
	a.advance_enemies(12.5)
	check(a._prism_nodes(weaver).size() == 2 and not a.mirrors[0].has("ttl"), "节点缺失约 13 秒后补足")
	a.damage_enemy(0, 99999.0, pos)
	a.advance_shots(0.01)
	check(a.enemies.is_empty() and a.mirrors.all(func(m): return not m.has("ttl")) and a.boss_hazards.is_empty(), "织网者无锁血，死亡清节点和临时镜")
	var forge := _v56_spawn(a, "abyss_forge")
	a.damage_enemy(0, 99999.0, pos)
	check(forge.hp == 0.0 and not forge.phase2, "熔炉满甲可被单发穿盾击杀")
	forge = _v56_spawn(a, "abyss_forge")
	check(forge.armor_layers == 3 and forge.shield_hp == roundf(2175.0 * 0.15), "三层熔炉外甲")
	for layer in [2, 1, 0]:
		var hp: float = forge.hp
		a.damage_enemy(0, forge.shield_hp + 10.0, pos)
		check(forge.hp == hp - 10.0 and forge.armor_layers == layer and is_equal_approx(forge.fire_boost, 1.0 + (3 - layer) * 0.12), "破盾溢出与永久狂暴")
		a.advance_enemies(3.0)
		check(forge.shield_hp == 0.0, "重装前裸核")
		a.advance_enemies(0.5)
		check((forge.shield_hp > 0) == (layer > 0), "仅有余甲时才重装")
	a.damage_enemy(0, 99999.0, pos)
	check(forge.hp == 0 and a.boss_hazards.is_empty(), "熔炉无锁血且死亡清场")
	forge = _v56_spawn(a, "abyss_forge")
	a._forge_attack(forge, 0, Vector2.LEFT)
	a.advance_enemy_shots(4.0)
	check(a.boss_hazards.size() == 5 and a.boss_hazards[0].kind == "lava_zone" and a.boss_hazards[0].ttl == 3.5, "重炮落地生成熔岩")
	a.pilot = a.boss_hazards[2].p
	a.invuln = 0.0
	var hp0: float = a.player_hp
	var armor0: float = a.player_armor
	a._advance_hazards(1.0)
	check(a.player_hp == hp0 and a.player_armor == armor0 - 12.0, "熔岩每秒伤害优先扣甲")
	a.obstacles = [Rect2(810, 240, 40, 300)]
	a._forge_attack(forge, 1, Vector2.LEFT)
	var cross: Dictionary = a.boss_hazards[-1]
	a._advance_hazards(0.85)
	check(cross.lines.size() == 4 and is_equal_approx(cross.ttl, 1.8) and is_equal_approx(cross.lines[0][1].x, 850.0), "十字熔柱预警结束并被掩体挡住")
	var old_angle: float = cross.angle
	a._advance_hazards(0.3)
	check(cross.angle > old_angle, "熔柱慢速旋转")
	a._advance_hazards(1.51)
	check(a.boss_hazards.is_empty(), "熔柱与熔岩自然到期")
	var cryo := _v56_spawn(a, "cryo_arbiter")
	a.damage_enemy(0, 1800.0, pos)
	check(cryo.hp == 375.0 and cryo.cryo_marks == 2 and a.boss_hazards.size() == 4, "单击跨双阈值完整触发冰域且不锁血")
	cryo = _v56_spawn(a, "cryo_arbiter")
	a.damage_enemy(0, 750.0, pos)
	check(cryo.hp == 1425.0 and cryo.cryo_marks == 1 and a.boss_hazards.size() == 2, "冰域首阈值")
	a.damage_enemy(0, 750.0, pos)
	check(cryo.hp == 675.0 and cryo.cryo_marks == 2 and a.boss_hazards.size() == 4 and a.boss_hazards[0].ttl == 6.0, "冰域第二阈值不停伤")
	a.pilot = a.boss_hazards[0].p
	check(a._ice_speed() == 0.65, "冰域限速")
	cryo.charge_cd = 0.01
	a.advance_enemies(0.02)
	a.damage_enemy(0, 173.0, pos)
	check(cryo.charge_t == 2.4 and cryo.vuln_t == 0.0, "聚能不足 8% 不打断")
	a.damage_enemy(0, 1.0, pos)
	a.damage_enemy(0, 8.0, pos)
	check(cryo.charge_t == 0 and cryo.vuln_t == 3.2 and cryo.hp == 491.0, "冰冠累计打断并实装增伤")
	cryo.charge_cd = 0.0
	a.advance_enemies(0.01)
	a.advance_enemies(2.4)
	check(a.enemy_shots.size() == 42, "未打断释放六芒星爆")
	a.damage_enemy(0, 99999.0, pos)
	check(cryo.hp == 0 and a.boss_hazards.is_empty(), "仲裁者无锁血且清理冰域")
	for id in Roster.BOSS_ARCHETYPES:
		for pattern in (8 if id == "overmind" else 7):
			var unit := _v56_spawn(a, id)
			unit.fire_cd = 0.0
			unit.pattern = pattern
			a.advance_enemies(0.016)
			check(unit.pattern == pattern + 1 and (unit.telegraph > 0 or unit.tp_telegraph > 0 or not a.enemy_shots.is_empty() or not a.boss_hazards.is_empty() or a.enemies[-1].kind == "drone"), "%s 招式 %d 产生实际威胁" % [id, pattern])

func _test_v56_endless_balance(a: Node2D) -> void:
	const Roster = preload("res://scripts/roster.gd")
	a.setup_run(0, 4, 5602)
	a.endless_mode = true
	for n in [1, 5, 12]:
		a.wave = 10 + n
		var pos := Vector2(490, 360)
		check(a.make_enemy("scout", pos).hp == roundf(65.0 * 1.78 * 2.26 * pow(1.09, n) * pow(1.18, n / 6)), "无尽普通敌机成长")
		check(a.make_enemy("commander", pos).hp == roundf(720.0 * 1.78 * 2.54 * pow(1.10, n) * pow(1.18, n / 6)), "无尽指挥官成长")
		check(a.make_enemy("boss", pos).hp == roundf(2175.0 * 1.78 * 1.36 * pow(1.11, n) * pow(1.18, n / 6)), "无尽首领成长")
	a.wave = 300
	check(a.eff_enemy_speed_mult() == 2.15 and a.eff_enemy_fire_mult() == 2.45 and a.eff_enemy_dmg_mult() == 2.80, "无尽速度、频率与伤害硬封顶")
	a.spawn_enemy_bullet(a.pilot, Vector2.LEFT * 100, 10.0, Color.RED)
	check(is_equal_approx(a.enemy_shots[0].v.length(), 215.0) and is_equal_approx(a.enemy_shots[0].dmg, 28.0), "高波次弹速与伤害只乘一次")
	a.wave = 11
	var growth := {}
	for i in 30:
		for it in Roster.build_rewards(a.board, a.rng, 10, false, 10):
			check(not it.kind.begins_with("endless_"), "战役内无无尽奖励")
		for it in Roster.build_rewards(a.board, a.rng, 11, false, 10):
			growth[it.kind] = it
	check(growth.has("endless_core") and growth.has("endless_reactor"), "无尽两种成长奖励可抽取")
	for part in Circuit.all_modules():
		a.board.owned[part] = Circuit.module_collect_cap(part)
	a.enter_shop()
	for _ek in 24:
		if a.shop_stock[3].kind == "endless_core":
			break
		a.credits = 1000
		a.refresh_shop_stock()
	a.credits = 1000
	a.damage_mult = 1.9
	a.player_hp = 20
	var max_hp: float = a.player_max_hp
	check(a.shop_stock[3].kind == "endless_core" and a.buy_shop_item(3) and a.player_hp == 68 and a.player_max_hp == max_hp + 18 and is_equal_approx(a.damage_mult, 1.99), "满配黑市可消费并实际获得无尽微核")
	a.damage_mult = 2.1
	a.refresh_shop_stock()
	for _ek2 in 24:
		if a.shop_stock[3].kind == "endless_core":
			break
		a.credits = 1000
		a.refresh_shop_stock()
	check(a.buy_shop_item(3) and is_equal_approx(a.damage_mult, 2.15), "刷新仍有成长项且伤害边际收敛")
	for rate in [1.0, 2.0]:
		var watts: int = a.board.limit()
		var cd: float = a.dash_cd_mult
		a.fire_rate_bonus = rate
		a.reward_claimed = false
		a.reward_choices = [growth.endless_reactor]
		a.claim_reward(0)
		check(a.board.limit() == watts + 2 and is_equal_approx(a.fire_rate_bonus, rate * (1.06 if rate < 1.9 else 1.03)) and is_equal_approx(a.dash_cd_mult, cd * 0.95), "反应炉实发供电、射速和冷却")

func _test_v56_skill_scaling(a: Node2D) -> void:
	for pilot in 3:
		a.setup_run(pilot, 1, 5603)
		var starter: Dictionary = a.weapon_skill_profile()
		check(starter.dmg_scale >= 1.0 and starter.dmg_scale <= 1.18, "初始主动技倍率 %d" % pilot)
		var b: Circuit = a.board
		b.unlimited = true
		b.grid = ["枪械","加速","分裂","分裂","延时","延时","索敌","减速","减速","偏折","偏折","偏折"]
		b.gun.fill("")
		b.gun[9] = "高速"
		b.upgrade(false, 1)
		b.upgrade(false, 9)
		b.upgrade(false, 10)
		a.start_wave(1)
		a.obstacles.clear()
		a.props.clear()
		var sp: Dictionary = a.weapon_skill_profile()
		check(sp.range_scale == 1.48 and sp.split_bonus == 2 and sp.turn_boosted == 0 and sp.turn_level == 0 and sp.slow_level == 0 and sp.seek_level == 0, "技能射程与数量封顶，不继承模块特效")
		check("射程" in str(sp.sources) and "聚焦裂变" in str(sp.sources) and sp.skill_summary.has("overcharge"), "来源覆盖射程与共振数值加成")
		for oc in [false, true]:
			var tier: Dictionary = sp.skill_summary.overcharge if oc else sp.skill_summary.basic
			a.pilot = Vector2(240, 300)
			a.shots.clear()
			a.enemies.clear()
			a.skill_energy = 4.0 if oc else 2.0
			check(a.trigger_skill(), "可施放强化技能")
			if pilot == 1:
				var tower: Dictionary = a.pylons[0]
				var far: Dictionary = a.make_enemy("scout", tower.p + Vector2.RIGHT * 540)
				a.enemies = [far]
				a.advance_pylons(0.2)
				check(far.hp == far.max_hp and is_equal_approx(tower.range, 360.0 * 1.48), "折光塔不会超射程锁定")
				far.p.x -= 40.0
				a.advance_pylons(0.2)
				check(far.slow_t == 0.0 and is_equal_approx(far.max_hp - far.hp, tier.damage) and is_equal_approx(tower.buff_radius, (62.0 if oc else 46.0) * lerpf(1.0, 1.48, 0.72)), "折光塔命中 500px 外目标仅结算数值伤与光环增幅，不触发减速特效")
			else:
				var shot: Dictionary = a.shots[0]
				var count: int = (10 if oc else 6) if pilot == 0 else (9 if oc else 6)
				check(a.shots.size() == count and tier.count == count and shot.turn_level == 0 and shot.slow_level == 0 and shot.blast == 0 and shot.chain_lightning == 0 and shot.seek == (1 if pilot == 0 else 0), "追猎针/火花仅吃数值加成，零模块特效")
				check(is_equal_approx(shot.remaining, (420 if pilot == 0 else 180) * 1.48) and shot.life * shot.v.length() >= shot.remaining - 0.001, "技能弹丸可飞完整射程")
				if pilot == 2:
					check(is_equal_approx(a.pilot.x - 240.0, (252 if oc else 196) * lerpf(1.0, 1.48, 0.85)) and shot.blast == 0, "实算突斩位移且火花不带爆炸特效")
	a.plan.crit_chance = 0.9
	check(a.weapon_skill_profile().crit_chance == 0.25, "极端暴击率封顶")

func _test_v56_burn_merge() -> void:
	var zones := []
	var op := {"radius":80.0, "seconds":1.2, "rpm":100, "count":5}
	for x in [0.0, 200.0, 100.0]:
		Circuit.spawn_burn_zone(zones, 2, Vector2(x, 0), 10.0, op)
	var z: Dictionary = zones[0]
	check(zones.size() == 1 and z.merge_stacks == 3 and z.p == z.center and z.center.is_equal_approx(Vector2(100, 0)), "满弹预算下链式吞并")
	check(is_equal_approx(z.radius, sqrt(80.0 * 80.0 * 1.88)) and is_equal_approx(z.damage, z.base_damage * 2.20) and z.merge_flash == 0.36, "合并面积、层数和闪光")
	for i in 120:
		Circuit.spawn_burn_zone(zones, 2, z.center, 20.0 if i == 1 else 1.0, op)
	check(zones.size() == 1 and z.radius == 132.0 and z.merge_stacks == 4 and is_equal_approx(z.damage, 20.0 * 5 * 1.35 / 11.0 * 2.80) and z.life == 4.6, "多次合并封顶且不复乘增伤")
	Circuit.advance_burn_zone(z, 0.4)
	check(z.merge_flash == 0.0 and z.max_life == 4.6, "融合脉冲到期")
	zones.clear()
	op.radius = 40.0
	for i in 20:
		Circuit.spawn_burn_zone(zones, 6, Vector2.ZERO, 5.0, op)
	check(is_equal_approx(zones[0].radius, 40.0 * 1.88), "小星环按初始半径封顶")

func _test_v56_deflect_rework(a: Node2D) -> void:
	a.setup_run(0, 1, 5605)
	a.obstacles.clear()
	a.props.clear()
	var pos := Vector2(540, 360)
	for level in range(1, 4):
		var b := _v47_board("偏折", level)
		b.unlimited = true
		var p := b.compile_plan()
		var base: float = [1.0, 1.0, 1.18, 1.26][level]
		var flank: float = [1.0, 1.14, 1.28, 1.40][level]
		var shield: float = [1.0, 1.10, 1.55, 2.0][level]
		check(p.steps.is_empty() and p.timing[level] == 0 and p.turn_level == level, "偏折常驻 %d" % level)
		for seek in [0, 2]:
			p.seek = seek
			var unit: Dictionary = a.make_enemy("warden", pos)
			a.enemies = [unit]
			a.shots.clear()
			a.launch(pos - Vector2(180, 0), Vector2.RIGHT * 240.0, p, 10.0)
			var shot: Dictionary = a.shots[0]
			var max_y := 0.0
			for i in 100:
				a.advance_shots(1.0 / 60.0)
				max_y = maxf(max_y, absf(shot.p.y - pos.y))
				if a.shots.is_empty():
					break
			check(shot.flanked_shield and max_y > 32.0 and a.warden_blocks == 0 and is_equal_approx(unit.max_hp - unit.hp, 10.0 * base * flank * Circuit.seek_damage_mult(seek)), "绕盾轨迹与实算侧击 %d/%d" % [level, seek])
		for i in range(1, level + 1):
			check(b.upgrade(false, i) == (i <= 2), "偏折Ⅱ最多两枚")
		p = b.compile_plan()
		var upgrades := mini(level, 2)
		var elite: Dictionary = a.make_enemy("scout", pos, "shielded")
		elite.shield_hp = 100.0
		a.enemies = [elite]
		a.launch(pos, Vector2.RIGHT * 200, p, 10.0)
		a.advance_shots(0.01)
		check(p.turn_boosted == upgrades and is_equal_approx(100.0 - elite.shield_hp, 10.0 * (base + 0.10 * upgrades) * (shield + 0.20 * upgrades)), "偏折Ⅱ稳定增伤与破盾 %d" % level)
	var combo := _v47_board("偏折", 2)
	combo.unlimited = true
	combo.equip(false, 3, "索敌")
	check(combo.evaluate_build_score("burst", true) > combo.evaluate_build_score(), "护盾波次提高偏折与索敌组合估值")
	var plan := _v47_board("偏折", 3, true).compile_plan()
	var warden: Dictionary = a.make_enemy("warden", pos)
	a.enemies = [warden]
	a.plan = plan
	a.pilot = pos - Vector2(180, 0)
	a.aim = Vector2.RIGHT
	a.sustain_beam(2.0)
	check(a.beam.contacts.size() == 1 and a.beam.contacts[0].flanked_shield and warden.hp < warden.max_hp and a.warden_blocks == 0, "激光绕盾逐段切入")
	a.beam.trace(plan, a.pilot, a.aim, 2.0, [pos], [100.0], a.FIELD, true, 0.01, [Rect2(446, 260, 16, 200)], [], 0, {0:warden})
	check(a.beam.contacts.is_empty(), "绕盾激光仍由掩体截断")
	plan.seek = 2
	a.beam.trace(plan, a.pilot, a.aim, 2.0, [pos], [100.0], a.FIELD, true, 0.01, [], [], 0, {0:warden})
	check(a.beam.contacts.size() == 1 and a.beam.contacts[0].flanked_shield, "激光索敌不会覆盖偏折侧切航点")
	var spec := _v47_board("偏折", 3).compile_plan()
	for src in ["proj", "laser", "skill"]:
		var shielded: Dictionary = a.make_enemy("scout", pos, "shielded")
		var near: Dictionary = a.make_enemy("scout", pos + Vector2(66, 0))
		var far: Dictionary = a.make_enemy("scout", pos + Vector2(72, 0))
		a.enemies = [shielded, near, far]
		shielded.shield_hp = 20.0
		a.damage_enemy(0, 10.0, pos, src, 0, 0.0, spec)
		a.damage_enemy(0, 1.0, pos, src, 0, 0.0, spec)
		if src == "skill":
			check(near.hp == near.max_hp and far.hp == far.max_hp, "skill 不触发偏折 68px 裂盾震荡模块特效")
		else:
			check(shielded.shield_hp == 0.0 and near.hp == near.max_hp - 18.0 and far.hp == far.max_hp, src + " 只触发一次 68px 裂盾震荡")
	a.enemies.clear()
	a.launch(pos, Vector2.RIGHT * 220, spec)
	var returning: Dictionary = a.shots[0]
	returning.remaining = 1.0
	a.advance_shots(0.01)
	check(returning.v.x < 0.0 and returning.boomerang_done and not Circuit.try_boomerang(returning), "满叠仅折返一次")
	var sim: Node2D = preload("res://scenes/lab.tscn").instantiate()
	sim.simulation = true
	sim.targets[0] = pos
	sim.hp = [75.0, 0.0, 0.0]
	sim.target_shields[0] = {"shield_angle":PI, "radius":18.0}
	sim.launch(pos - Vector2(180, 0), Vector2.RIGHT * 240, spec, 10.0)
	for i in 90:
		sim.advance_shots(1.0 / 60.0)
	check(is_equal_approx(sim.hp[0], 75.0 - 10.0 * 1.26 * 1.40), "靶场绕盾与实战倍率相同")
	sim.free()

func _test_v56_tutorial_stats_panel(a: Node2D) -> void:
	for close in ["key", "escape", "click"]:
		a.setup_tutorial()
		a.tutorial._advance_to(a, 2)
		a.tutorial.modified_weapon = true
		a.tutorial.step(a, 0.0)
		var start: Vector2 = a.pilot
		a.skill_energy = 4.0
		a.bot_control = true
		a.bot_fire = true
		a.bot_move = Vector2.RIGHT
		for code in [KEY_E, KEY_R, KEY_Q, KEY_2, KEY_TAB, KEY_SPACE, KEY_ESCAPE]:
			_v53_key(a, code)
		_v53_click(a, a.FIELD.get_center())
		_v53_click(a, a.FIELD.get_center(), MOUSE_BUTTON_RIGHT)
		a._physics_process(0.1)
		a.bot_control = false
		check(a.tutorial.stage == 3 and not a.tutorial.inspected_stats and not a.settings_open and a.shots.is_empty() and a.skills_used == 0 and a.pilot == start and a.phase == "combat", "第三阶段拦截乱点、冲刺、技能、开火与改装")
		if close == "click":
			_v53_click(a, a.hud_stats_btn().get_center())
		else:
			_v53_key(a, KEY_I)
		_v53_click(a, Vector2(12, 603))
		check(a.stats_open and a.tutorial.inspected_stats and a.tutorial.stage == 3, "面板打开后误点不能提前推进")
		var snap: Dictionary = a.get_player_stats_snapshot()
		for field in ["skill_name", "skill_range_scale", "skill_dmg_scale", "skill_rate_scale", "skill_sources", "skill_basic_text", "skill_overcharge_text", "skill_traits_label"]:
			check(snap.has(field) and not str(snap[field]).is_empty(), "主动技快照 " + field)
		if close == "click":
			_v53_click(a, a.stats_close_btn().get_center())
		else:
			_v53_key(a, KEY_I if close == "key" else KEY_ESCAPE)
		check(a.tutorial.stage == 4 and a.props.is_empty() and a.enemies.is_empty() and not a.stats_open and a.require_fire_release, "关闭面板进入制作台且锁住残留左键 " + close)
		_v57_buy_tutorial(a)
		a.damage_prop(0, 25.0, a.props[0].p)
		a.advance_props(0.45)
		a.advance_shots(0.01)
		a.tutorial.step(a, 0.01)
		check(a.tutorial.stage == 6 and a.enemies.is_empty(), "TNT 清场完成教学")

func _v57_buy_tutorial(a: Node2D) -> void:
	var modal: CanvasLayer = a.nl_modal
	modal.library_path = "user://smoke_v59_smoke_v57_tutorial_%d.json" % OS.get_process_id()
	_v53_key(a, KEY_N)
	modal._use_prompt(modal.NlForge.EXAMPLES[0])
	check(modal.apply_to_host() and a.tutorial.stage == 5 and a.props.size() == 1 and a.enemies.size() == 3, "教学打造后进入晶簇演练")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(modal.library_path))

const V57Forge = preload("res://scripts/nl_forge.gd")
const V57Roster = preload("res://scripts/roster.gd")
const V57Shop = preload("res://scripts/shop_room.gd")

func test_v57() -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	root.add_child(arena)
	arena.set_physics_process(false)
	var path := "user://smoke_v59_v57_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	arena.nl_modal.library_path = path
	_test_v57_cap_notices(arena)
	_test_v57_gun_limits()
	_test_v57_ai_balance_and_warehouse(path)
	_test_v57_shop_only_forge(arena)
	_test_v57_tier_waves_and_gold_odds(arena)
	_test_v57_skill_energy_rework(arena)
	_test_v57_tutorial_forge_step(arena)
	arena.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _test_v57_cap_notices(a: Node2D) -> void:
	a.setup_run(0, 1, 5701)
	a.wave = 3
	a.enter_hub(true, false)
	var b: Circuit = a.board
	b.owned["加速"] = 3
	b.owned["首击"] = 1
	var full := V57Roster.reward_cap_notice(b, [], {"parts":["加速"]})
	check(full.warn and full.gold == 14 and full.badge == "已满上限·折现+14G" and "(3/3)" in full.detail, "满配弹道件折现预告")
	var item := {"kind":"gun_part", "part":"首击", "name":"首击", "price":35, "sold":false, "pos":a.pilot}
	var gun := V57Shop.item_cap_notice(b, [], item)
	check(gun.warn and gun.gold == 28 and "(1/1)" in gun.detail and "首击" in gun.detail, "枪械限一件预告")
	a.credits = 100
	a.shop_stock = [item]
	check(a.buy_shop_item(0) and a.credits == 93 and "+28G" in a.banner_text and "折算" in a.banner_text, "商品扣款后折现播报")
	b.owned["索敌"] = 2
	var pack := {"kind":"flight_pack", "parts":["索敌","索敌"], "title":"补给", "color":Color.WHITE}
	check(V57Roster.reward_cap_notice(b, [], pack).gold == 20, "同包预判第二枚溢出")
	a.reward_choices = [pack]
	a.reward_claimed = false
	a.claim_reward(0)
	check(a.credits == 113 and "+20G" in a.banner_text and b.owned["索敌"] == 3, "同包只折现一枚并播报")
	var bp: Dictionary = V57Roster.CUSTOM_BLUEPRINTS[0].spec
	var once: Dictionary = V57Roster.CUSTOM_BLUEPRINTS[3].spec
	a.grant_blueprint_or_gold(bp)
	var repeat := V57Shop.item_cap_notice(b, a.blueprints, {"spec":bp})
	check(repeat.warn and repeat.badge == "已持有" and "棱镜" in repeat.detail, "常驻制品同名已持有预告")
	a.grant_blueprint_or_gold(bp)
	check(a.blueprints.size() == 1 and a.credits == 113, "常驻制品重复不重复入库")
	a.grant_blueprint_or_gold(once)
	var stock := V57Roster.reward_cap_notice(b, a.blueprints, {"spec": once})
	check(stock.warn and stock.badge == "已持有" and stock.gold == 0, "紫晶裂变同为永久常驻，持有后无需重复合成")
	a.reward_claimed = false
	a.phase = "reward"
	a.reward_choices = [{"kind":"wildcard_core", "title":"✦ 万能核心", "wildcards":1, "bonus_gold":10, "color":Color("B38CFF")}]
	a.claim_reward(0)
	check(a.phase == "shop" and a.wildcard_cores == 1 and a.credits == 123, "战利品万能核心切场后准确入账")

func _test_v57_gun_limits() -> void:
	var b := Circuit.new()
	b.unlimited = true
	b.clear_layer(false)
	for pair in Circuit.GUN_MUTEX:
		for direction in 2:
			b.clear_layer(true)
			var old: String = pair[direction]
			var part: String = pair[1 - direction]
			var from_slot := Circuit.GUN_PARTS.find(old)
			var to_slot := Circuit.GUN_PARTS.find(part)
			check(b.equip(true, from_slot, old) and not b.equip(true, to_slot, part) and "互斥" in b.reason, "互斥拦截 " + part)
			b.gun[to_slot] = part
			check("互斥" in b.verify_invariants(), "快照互斥检查 " + part)
			b.gun[to_slot] = ""
			check(b.smart_toggle_gun_part(part).action == "swapped" and not b.gun.has(old) and b.gun.has(part) and b.verify_invariants() == "", "点击替换 " + part)
			check(b.drop_shelf_part(true, old, from_slot).ok and not b.gun.has(part) and b.verify_invariants() == "", "拖入替换 " + old)
	b.clear_layer(true)
	for part in ["扩容", "快换", "收束", "穿透", "速射"]:
		check(b.smart_toggle_gun_part(part).ok, "合法装配 " + part)
	check(not b.equip(true, 5, "尾弹") and "弹匣" in b.reason, "每部位两件")
	check(not b.equip(true, 1, "并排") and "5/5" in b.reason, "全枪五件")
	check(b.equip(true, 6, "慢射") and b.move_or_swap_slot(true, 6, 8).ok and b.verify_invariants() == "", "满配仍能直接替换、同部位排序")
	b.gun[1] = "扇射"
	check("5/5" in b.verify_invariants(), "非法六件快照")
	b.gun[1] = ""
	b.gun[5] = "尾弹"
	check("弹匣" in b.verify_invariants(), "单部位三件快照")
	b.clear_layer(true)
	for part in ["首击", "扩容", "快换"]:
		b.smart_toggle_gun_part(part)
	var before := b.snapshot()
	check(not b.smart_toggle_gun_part("尾弹").ok and b.gun == before.gun and b.verify_invariants() == "", "跨部位互斥替换失败完整回滚")
	for i in 24:
		b.random_build(true)
		check(b.verify_invariants() == "" and b.gun_count() <= 5, "随机整枪合法 %d" % i)
	for style in ["burst","prism","barrage"]:
		b.apply_style(style)
		check(b.verify_invariants() == "", "流派装配合法 " + style)
	for goal in Circuit.PREDICT_GOALS:
		b.predict_best([], goal.id, true)
		check(b.verify_invariants() == "", "智能预测合法 " + goal.id)

func _test_v57_ai_balance_and_warehouse(path: String) -> void:
	var low := V57Forge.parse("「微光」星形 1W")
	var mid := V57Forge.parse("「雨点」星形 分裂3发 48度 每发45% 索敌 爆炸 2W")
	var high := V57Forge.parse("「烈焰」红蓝融合 全局 伤害1.8倍 分裂5发 每发70% 爆炸 索敌 1W")
	var lo := V57Forge.evaluate_balance(low.spec)
	var md := V57Forge.evaluate_balance(mid.spec)
	var hi := V57Forge.evaluate_balance(high.spec)
	check(low.spec.watts == 6 and lo.price == 47 and "最低 6W" in low.summary, "低功耗输入按新合成定价公式校准")
	check(mid.spec.watts == md.watts and md.watts >= md.component_watts and hi.watts <= 16 and lo.price <= md.price and md.price < hi.price and V57Forge.evaluate_balance(mid.spec, 6).price > md.price, "AI 组件定瓦与波次、功耗单调递增")
	var desc := V57Forge.describe_spec(mid.spec)
	check(desc.chain_text == "星形 → 分裂3发(48°·45%) → 索敌Ⅱ → 爆炸" and "溅射" in desc.effect_text and desc.rarity == "✨ 紫色试制" and not desc.balance_note.is_empty(), "中文链路与实战详情可读")
	var all_ops := ""
	for prompt in V57Forge.EXAMPLES + ["等待 重弹 减速0.5倍"]:
		var parsed := V57Forge.parse(prompt)
		var view := V57Forge.describe_spec(parsed.spec)
		all_ops += view.chain_text + view.effect_text
	for word in ["红蓝融合","光幕","星形","耗弹","星焰燃烧","分裂","偏折","变速","索敌Ⅱ","爆炸","等待","重弹"]:
		check(word in all_ops, "动作说明 " + word)
	for i in 8:
		var syn := V57Forge.synthesize_for_board(Circuit.new(i % 2), i)
		check(syn.ok and syn.spec.watts >= 6 and syn.spec.watts == V57Forge.evaluate_balance(syn.spec).watts, "ECHO 定瓦 %d" % i)
	var legacy: Dictionary = mid.spec.duplicate(true)
	legacy.watts = 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify([legacy]))
	file.close()
	check(V57Forge.load_library(path)[0].spec.watts == md.watts and JSON.parse_string(FileAccess.get_file_as_string(path))[0].watts == 1, "兼容低瓦旧档且读取不覆盖文件")
	var game: Node2D = preload("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var modal: CanvasLayer = game.nl_modal
	modal.library_path = path
	for screen in ["title","setup"]:
		game.mode_name = screen
		_v53_click(game, game.library_button().get_center())
		check(modal.is_open and modal.mode == "library" and modal.lib_row.visible and not modal.apply_to_host(), "局外仓库入口 " + screen)
		modal.close_modal()
	modal.open_modal("library")
	modal.show_forge()
	check(not modal.forge_page.visible and not modal.save_current_to_library(), "局外只读入口阻止直接调用打造")
	modal.close_modal()
	game.launch_lab()
	var training: Node2D = game.active_mode
	training.set_physics_process(false)
	modal = training.nl_modal
	modal.library_path = path
	modal.open_modal("lab")
	for i in 19:
		modal._use_prompt("「芯%d」星形 爆炸" % i)
		check(modal.save_current_to_library(), "仓库保存 %d" % i)
	modal._use_prompt("「新配方」重弹")
	check(not modal.save_current_to_library() and "雨点" in modal.status_lbl.text and V57Forge.load_library(path)[19].spec.name == "雨点", "满仓提示被替换配方，单击不会丢档")
	modal.show_library()
	check(modal.saved_library.size() == 20 and modal.lib_row.get_child_count() == 8, "仓库每页六卡与两翻页键")
	var cards := []
	for control in modal.lib_row.get_children():
		if control is Panel:
			for rect in cards:
				check(not control.get_rect().intersects(rect), "局外仓库卡片互不遮挡")
			cards.append(control.get_rect())
			for child in control.get_children():
				if child is Button:
					check(child.position.x + child.size.x <= control.size.x and child.position.y + child.size.y <= control.size.y, "仓库操作按钮在卡片内")
	check(cards.size() == 6, "仓库完整 2×3")
	modal._turn_page(1)
	check(modal.page == 1 and modal.lib_row.get_child_count() == 8, "第二页六卡")
	modal._load_item(modal.saved_library[19], false)
	check(modal.parsed_spec.name == "雨点" and desc.chain_text in modal.preview_lbl.text, "无提示词的旧配方也能预览")
	modal.show_library()
	modal._delete_item("芯0")
	modal._delete_item("芯0")
	check(V57Forge.load_library(path).size() == 19, "删除后重新读取")
	modal.close_modal()
	training.board.clear_layer(false)
	training.board.unlimited = true
	training.refresh_blueprints(V57Forge.load_library(path))
	var panel: Node2D = training.get_node("CircuitPanel")
	var point: Vector2 = panel.blueprint_card(0).get_center()
	check(training.blueprints.size() == 23 and panel.warehouse_room == "default" and panel.blueprint_pages() == 2, "默认试制库 4 枚独立分 2 页")
	panel.begin_pointer(panel.warehouse_tab_rect("player").get_center())
	check(panel.warehouse_room == "player" and panel.blueprint_pages() == 7, "玩家自制库 19 枚独立分 7 页，与默认库互不冲突")
	panel.begin_pointer(panel.warehouse_tab_rect("default").get_center())
	check(panel.shelf(11).end.y < panel.blueprint_arrow(true).position.y and panel.blueprint_card(0).end.y < panel.button(0).position.y, "右侧仓库与货架、操作行分离")
	for spec in training.blueprints:
		var view := V57Forge.describe_spec(spec)
		var height: int = panel._description_lines(view.chain_text, 12).size() * 16 + panel._description_lines(view.effect_text, 11).size() * 15
		check(height <= 78, "动作链与实战说明保留熔毁提示空间 " + spec.name)
	check(panel.begin_pointer(point) and panel.end_pointer(point) and training.board.design.name == "星环", "右侧短击装入")
	panel.begin_pointer(panel.blueprint_arrow(true).get_center())
	panel.begin_pointer(point)
	panel.update_drag(point + Vector2(7, 0))
	check(panel.is_dragging(), "7px 触发拖放")
	panel.end_pointer(panel.cell(11))
	check(training.board.grid[11] == Circuit.CUSTOM and training.board.grid.count(Circuit.CUSTOM) == 1 and training.board.design.name == "紫晶裂变", "翻页拖入 11 号槽替换")
	training.modify("remove")
	check(not training.board.grid.has(Circuit.CUSTOM), "实验制品可拆卸")
	training.nl_modal.library_path = path
	training.nl_modal.open_modal()
	training.nl_modal.show_library()
	training.nl_modal._load_item(training.nl_modal.saved_library[0], true)
	check(not training.nl_modal.is_open and training.board.design.name == "芯18", "靶场免费装入本地配方")
	game.free()

func _test_v57_shop_only_forge(a: Node2D) -> void:
	a.setup_run(0, 1, 5704)
	var modal: CanvasLayer = a.nl_modal
	var spec: Dictionary = V57Forge.parse("「银光」星形 索敌 1W").spec
	var price: int = V57Forge.evaluate_balance(spec).price
	a.wave = 2
	a.enter_hub(false, false)
	_v53_key(a, KEY_N)
	check(not modal.is_open and "黑市" in a.banner_text and not a.purchase_custom_blueprint(spec, price), "普通安全屋不售自制品")
	a.execute_room_target({"kind":"workbench"})
	_v53_click(a, a.intermission_forge_btn().get_center())
	modal.open_modal("lab")
	check(not modal.is_open and a.blueprints.is_empty() and not a.can_use_forge(), "常规改装台禁止免费制作")
	a.wave = 3
	a.enter_hub(true, false)
	a.credits = price - 1
	_v53_key(a, KEY_N)
	modal.show_forge()
	modal._use_prompt("「银光」星形 索敌 1W")
	check(modal.is_open and modal.mode == "shop" and modal.install_btn.disabled and not modal.apply_to_host(), "余额不足拒绝购买")
	check(a.credits == price - 1 and a.blueprints.is_empty() and not a.purchase_custom_blueprint(spec, 1), "伪造报价不扣款、不入库")
	var cheap := spec.duplicate(true)
	cheap.watts = 1
	a.credits = price + 500
	a.board.owned["索敌"] = 1
	check(not a.purchase_custom_blueprint(cheap, price), "拒绝手改瓦数")
	modal.refresh_parse()
	check(modal.apply_to_host() and not modal.apply_to_host() and a.credits == 500 and int(a.board.owned.get("索敌", 0)) == 0 and a.blueprints == [spec] and not a.board.grid.has(Circuit.CUSTOM), "合成扣款与消耗引用模块一次，先入库后装配")
	check(not a.editing and a.require_fire_release, "合成退出后恢复安全屋并拦截残留左键")
	# v8.0：黑市实体试制制作台严格要求人物走近后点击或按 F 交互
	a.pilot = Vector2(720, 420)
	_v53_click(a, V57Shop.FORGE_STATION_RECT.get_center())
	check(not modal.is_open and a.interact_ping_t > 0.0, "远处点击实体试制制作台提示走近交互")
	a.pilot = Vector2(210, 520)
	_v53_click(a, V57Shop.FORGE_STATION_RECT.get_center())
	check(modal.is_open, "走近点击黑市实体试制制作台成功打开")
	modal.close_modal()
	a.execute_room_target({"kind":"workbench"})
	var panel: Node2D = a.panel_node
	_v53_click(a, panel.blueprint_card(0).get_center())
	check(a.board.design == spec and a.board.grid.has(Circuit.CUSTOM), "本局仓库短击装入")
	_v53_key(a, KEY_N)
	modal.show_library()
	var item: Dictionary = modal.saved_library[0]
	var item_rec: Dictionary = V57Forge.evaluate_balance(item.spec, 3).recipe
	for mk in item_rec.modules:
		a.board.owned[mk] = int(a.board.owned.get(mk, 0)) + int(item_rec.modules[mk])
	a.wildcard_cores += int(item_rec.wildcards)
	modal.refresh_library_ui(false)
	var old_credit: int = a.credits
	modal._load_item(item, true)
	check(not modal.is_open and a.editing and a.credits == old_credit - int(item_rec.price) and a.blueprints.size() == 2, "黑市改装台消耗材料合成局外配方并恢复试射舱")
	var point: Vector2 = panel.blueprint_card(1).get_center()
	_v53_mouse(a, point, true)
	_v53_drag_to(a, panel.cell(2))
	_v53_mouse(a, panel.cell(2), false)
	check(a.board.grid[2] == Circuit.CUSTOM and a.board.design == item.spec and a.board.verify_invariants() == "", "商店入库后拖放可用")
	a.board.owned["索敌"] = 1
	check(not a.purchase_custom_blueprint(spec, price) and a.blueprints.size() == 2, "已持有同款试制拒绝重复扣材料合成")
	var high: Dictionary = V57Roster.CUSTOM_BLUEPRINTS[3].spec
	a.grant_blueprint_or_gold(high)
	check(panel.warehouse_room == "default" and panel.blueprint_page == 0, "新增默认试制自动切至默认库")
	a.grant_blueprint_or_gold(V57Roster.CUSTOM_BLUEPRINTS[4].spec)
	a.grant_blueprint_or_gold(V57Roster.CUSTOM_BLUEPRINTS[5].spec)
	check(panel.warehouse_room == "player" and panel.blueprint_page == 1, "新增自制试制自动切至自制库并定位到最新页")
	a.install_blueprint(2)
	check(a.armed_single_use_name() == "" and a.consume_single_use_blueprints().is_empty() and a.blueprints.count(high) == 1, "v7.0 紫晶裂变永久常驻，零熔毁消耗")
	a.start_wave(4)
	check(not a.can_use_forge() and not a.purchase_custom_blueprint(spec, price), "战斗不能沿用黑市权限")

func _test_v57_tier_waves_and_gold_odds(a: Node2D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5705
	var bps := V57Roster.all_blueprints(true)
	var expected := {"棱镜":6,"星环":6,"极光折跃":8,"折光追击":8,"时空折跃":10,"超星棱镜":11,"紫晶裂变":10,"双星超新星":10}
	for bp in bps:
		check(bp.watts == expected[bp.name] and bp.spec.watts == bp.watts, "内外定瓦一致 " + bp.name)
		check(not V57Roster.is_single_use_blueprint(bp.spec), "永久常驻判定 " + bp.name)
	for wave in range(1, 9):
		for shop in [true, false]:
			var pool := V57Roster.available_blueprints_for_wave(wave, true, shop)
			var gold: bool = wave >= (6 if shop else 7)
			var purple: bool = wave >= (3 if shop else 4)
			var size: int = 8 if gold else (4 if purple else 0)
			var want_tier: int = 3 if gold else (2 if purple else 1)
			check(pool.size() == size and V57Roster.max_module_tier_for_wave(wave, shop) == want_tier, "黑市与常规池开放边界 %d / %s" % [wave, shop])
	# 方案 A：全奖励池与黑市严格统一「紫≥3黑市/4常规、金与史诗≥6黑市/7常规」，1–3波零紫零金零史诗！
	a.setup_run(0, 1, 5708)
	var seen_power_cell := false
	var seen_vamp_w4 := false
	var seen_overclock_w7 := false
	var overclock_hits := 0
	var armor_hits := 0
	for w_chk in range(1, 8):
		for t_i in 35:
			rng.seed = 5800 + w_chk * 100 + t_i
			var r_list: Array = V57Roster.build_rewards(a.board, rng, w_chk, true)
			for card in r_list:
				var r_str := String(card.get("rarity", ""))
				var k_str := String(card.get("kind", ""))
				if w_chk <= 3:
					check(not ("紫" in r_str) and not ("金" in r_str) and not ("史诗" in r_str) and k_str != "overclock" and k_str != "vamp_relic" and k_str != "blueprint" and card.color != Color("FFC262"), "第 %d 波奖励绝不出现紫/金/史诗 (%s)" % [w_chk, k_str])
				elif w_chk <= 6:
					check(not ("金" in r_str) and not ("史诗" in r_str) and k_str != "overclock" and not bool(card.get("single_use", false)) and card.color != Color("FFC262"), "第 %d 波奖励绝不出现金色/史诗 (%s)" % [w_chk, k_str])
				if k_str == "power_cell":
					seen_power_cell = true
				elif k_str == "vamp_relic" and w_chk >= 4:
					seen_vamp_w4 = true
				elif k_str == "overclock" and w_chk >= 7:
					seen_overclock_w7 = true
					overclock_hits += 1
				elif k_str == "armor_kit" and w_chk >= 7:
					armor_hits += 1
	check(seen_power_cell and seen_vamp_w4 and seen_overclock_w7, "便携储能电芯(W1–6)、紫色纳米汲取(W4+)、金色史诗反应堆超频(W7+)按波次开放")
	# 验证第 7 波反应堆超频按金色低权重刷新（远低于常规卡）
	overclock_hits = 0
	armor_hits = 0
	for t_g in 800:
		rng.seed = 7000 + t_g
		for card in V57Roster.build_rewards(a.board, rng, 7, true):
			if card.kind == "overclock":
				overclock_hits += 1
			elif card.kind == "armor_kit":
				armor_hits += 1
	check(overclock_hits > 0 and float(overclock_hits) / maxf(1.0, float(armor_hits)) < 0.60, "反应堆超频遵循金色低权重刷新 (%d vs %d)" % [overclock_hits, armor_hits])
	# 验证第 3 波黑市货架零金色卡片，且便携储能电芯可正常拾取生效
	var s3: Array = preload("res://scripts/shop_room.gd").generate_stock(a.board, rng, 3, true, 7)
	for it3 in s3:
		check(it3.color != Color("FFC262"), "第 3 波黑市货架不含金色外观卡片 (%s)" % String(it3.name))
	a.player_hp = 20.0
	var w_before: int = a.bonus_watts
	a.reward_choices = [{"kind":"power_cell","rarity":"精良","color":Color("4FEAC8"),"title":"便携储能电芯","watts":1,"heal":14.0}]
	a.reward_claimed = false
	a.phase = "hub"
	a.claim_reward(0)
	check(a.bonus_watts == w_before + 1 and a.board.bonus_watts == w_before + 1 and is_equal_approx(a.player_hp, 34.0), "便携储能电芯拾取正确增加 +1W 供电与 +14 生命")
	var gold_parts := 0
	var gold_bps := 0
	var sample := [bps[0], bps[3]]
	for i in 12000:
		gold_parts += int(V57Roster.pick_weighted_module(rng, ["索敌","分裂"]) == "分裂")
		gold_bps += int(V57Roster.pick_weighted_blueprint(rng, sample).name == "紫晶裂变")
	for n in [gold_parts, gold_bps]:
		var ratio := float(n) / float(12000 - n)
		check(absf(ratio - 0.35) < 0.03, "金紫等量候选实测比 %.4f" % ratio)
	a.setup_run(0, 1, 5705)
	for wave in [3, 4, 6, 7]:
		a.start_wave(wave)
		var found_bp := false
		var found_wc := false
		for i in 400:
			a.wave_part_drops = 0
			a.maybe_drop({"kind":"scout", "elite":"swift", "p":a.pilot})
			if not a.pickups.is_empty():
				if a.pickups[-1].type == "blueprint":
					found_bp = true
				elif a.pickups[-1].type == "wildcard":
					found_wc = true
					if a.wildcard_cores == 0:
						a.collect_drops(0.5)
			a.pickups.clear()
		check(not found_bp and found_wc == (wave >= 4), "敌机零蓝图掉落、W4+ 掉落万能核心 W%d" % wave)
	check(a.wildcard_cores >= 1, "战场万能核心可拾取入库")

func _test_v57_skill_energy_rework(a: Node2D) -> void:
	for pilot in 3:
		a.setup_run(pilot, 1, 5706)
		var base: float = a.char_data.skill_cd
		a.skill_cd_mult = 0.001
		check(is_equal_approx(a.skill_cooldown_max(), base / 3.0), "冷却极限为三倍 %d" % pilot)
		a.skill_energy = 0
		a._physics_process(0.02)
		check(is_equal_approx(a.skill_energy, 0.02 * 12.0 / base), "实测每帧自然充能 %d" % pilot)
		var pos := Vector2(450, 360)
		a.enemies = [a.make_enemy("scout", pos)]
		a.skill_energy = 0.5
		a.damage_enemy(0, 1.0, pos, "laser")
		check(a.skill_energy == 0.5, "非致死伤害零回能")
		a.damage_enemy(0, 9999.0, pos)
		check(a.skill_energy == 1.5, "击杀精确一格")

func _test_v57_tutorial_forge_step(a: Node2D) -> void:
	a.setup_tutorial()
	a.tutorial._advance_to(a, 3)
	_v53_key(a, KEY_I)
	_v53_key(a, KEY_I)
	check(a.tutorial.stage == 4 and a.credits >= 100 and not a.tutorial.forged_blueprint, "教学第四阶段赠送体验金")
	for key in [KEY_TAB, KEY_Q, KEY_I, KEY_SPACE, KEY_E, KEY_ESCAPE, KEY_ENTER, KEY_R]:
		_v53_key(a, key)
	_v53_click(a, a.FIELD.get_center(), MOUSE_BUTTON_RIGHT)
	a.fire()
	a.tutorial.step(a, 0.1)
	check(a.shots.is_empty() and a.skills_used == 0 and a.tutorial.stage == 4 and not a.stats_open and not a.settings_open and a.props.is_empty(), "未购买前严格锁定实战与跳过")
	var modal: CanvasLayer = a.nl_modal
	_v53_click(a, a.TutorialStage.FORGE_CTA.get_center())
	check(modal.is_open and modal.library_tab.disabled and not modal.apply_to_host(), "高亮入口仅允许亲手打造")
	_v53_key(a, KEY_ESCAPE)
	check(not modal.is_open and a.tutorial.stage == 4, "关闭工坊不跳步")
	a.pilot = a.TutorialStage.BENCH_RECT.get_center()
	a.tutorial.step(a, 0.01)
	check(modal.is_open and modal.mode == "shop", "走上教学台进入付费工坊")
	modal._inspire()
	var price: int = V57Forge.evaluate_balance(modal.parsed_spec).price
	var balance: int = a.credits
	check(modal.parsed_spec.watts >= 6 and "AI 定瓦" in modal.preview_lbl.text and "合成成本" in modal.preview_lbl.text, "教学 ECHO 显示定瓦与合成成本")
	check(modal.apply_to_host() and a.tutorial.forged_blueprint and a.tutorial.stage == 5 and a.credits == balance - price, "制作合成后推进到毕业演练")
	check(a.blueprints.size() == 1 and V57Forge.load_library(modal.library_path)[0].spec.name == a.blueprints[0].name and not a.can_use_forge(), "教学双仓入库且合成仅一次")
	a.damage_prop(0, 25.0, a.props[0].p)
	a.advance_props(0.45)
	a.advance_shots(0.01)
	a.tutorial.step(a, 0.01)
	check(a.tutorial.stage == 6 and a.enemies.is_empty(), "第六步引爆 TNT 毕业")
	a.setup_run(0, 1, 5707)
	check(a.blueprints.is_empty() and not a.board.grid.has(Circuit.CUSTOM) and a.credits < 100, "正式局库存与金币独立")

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
	var a := V58DrawProbe.new()
	a.skip_profile_save = true
	root.add_child(a)
	a.set_physics_process(false)
	var training: Node2D = preload("res://scenes/lab.tscn").instantiate()
	root.add_child(training)
	training.set_physics_process(false)
	var path := "user://smoke_v59_v58_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	a.nl_modal.library_path = path
	training.nl_modal.library_path = path
	_test_v58_forge_tab_order_and_default(a, training)
	await _test_v58_star_pierce_and_visual_sync(a, training)
	await _test_v58_inspect_card(a, training)
	a.free()
	training.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _test_v58_forge_tab_order_and_default(a: Node2D, training: Node2D) -> void:
	a.setup_run(0, 1, 5801)
	a.wave = 3
	a.enter_shop()
	var modal: CanvasLayer = a.nl_modal
	modal.saved_library = [{"old":true}]
	a.open_shop_forge()
	check(modal.default_tab.get_rect() == Rect2(24, 20, 174, 40) and modal.library_tab.get_rect() == Rect2(206, 20, 212, 40) and modal.forge_tab.get_rect() == Rect2(426, 20, 152, 40), "默认、自制与打造三页签精确坐标")
	check(modal.saved_library.is_empty() and modal.forge_page.visible and modal.forge_tab.disabled, "空黑市仓库忽略旧缓存并默认打造")
	modal._use_prompt("「飞星」星形 爆炸")
	check(modal.save_current_to_library(), "写入独立 v5.8 测试仓库")
	modal.close_modal()
	modal.saved_library.clear()
	_v53_key(a, KEY_N)
	check(modal.lib_row.visible and modal.library_tab.disabled and not modal.forge_tab.disabled and "1/20" in modal.library_tab.text, "有库存的黑市默认打开仓库并高亮")
	_v53_key(a, KEY_ESCAPE)
	check(not modal.is_open and not a.editing, "Esc 还原黑市操作")
	training.nl_modal.open_modal("lab")
	check(training.nl_modal.forge_page.visible and training.nl_modal.saved_library.size() == 1, "靶场有库存仍默认打造")
	training.nl_modal.close_modal()
	training.nl_modal.open_modal("library")
	check(training.nl_modal.lib_row.visible, "局外直达仓库")
	training.nl_modal.close_modal()
	a.setup_tutorial()
	a.tutorial._advance_to(a, 4)
	a.open_shop_forge()
	modal.show_library()
	check(modal.is_open and modal.library_tab.disabled and modal.forge_page.visible and not modal.lib_row.visible, "教学有库存仍锁定打造")
	modal.close_modal()

func _test_v58_star_pierce_and_visual_sync(a: Node2D, training: Node2D) -> void:
	var op: Dictionary = V57Roster.CUSTOM_BLUEPRINTS[1].spec.steps[2]
	var origin := Vector2(240, 360)
	var spec := {"star":true, "orbit":op, "pierce":1, "distance":500.0}
	a.setup_run(0, 1, 5802)
	for world in [a, training]:
		var is_arena: bool = world == a
		var tag := "战役" if is_arena else "靶场"
		world.board = Circuit.new()
		world.board.clear_layer(false)
		world.plan = world.board.compile_plan()
		if is_arena:
			world.props.clear()
			world.mirrors.clear()
			world.obstacles.clear()
			world.enemies = [world.make_enemy("scout", origin), world.make_enemy("scout", origin + Vector2(200, 0))]
		else:
			world.reset_lab()
			world.targets = [origin, origin + Vector2(200, 0), Vector2(640, 520)]
		world.launch(origin, Vector2(400, 0), spec)
		world.advance_shots(0.01)
		check(world.shots.size() == 2 and world.shots[0].pierce == 0 and world.shots[1].center == Vector2(244, 360) and world.pending_burns.is_empty(), tag + "首次穿透即在接触点点燃且弹丸存活")
		world.advance_shots(0.5)
		check(world.shots.size() == 2 and world.shots[0].get("burn_zone", false) and world.shots[1].get("burn_zone", false) and world.shots[1].center == Vector2(444, 360), tag + "第二次命中弹丸消失，末端仍点燃")
		world.shots.clear()
		world.launch(origin, Vector2(400, 0), {"tone":"red", "orbit":op})
		world.advance_shots(0.01)
		check(world.shots.size() == 2 and world.shots[0].tone == "red", tag + "光幕穿透无次数限制")
		world.shots.clear()
		world.launch(Vector2(world.FIELD.end.x - 1, 360), Vector2(400, 0), spec)
		world.advance_shots(0.01)
		check(world.shots.size() == 1 and world.shots[0].get("burn_zone", false), tag + "场地边缘触发末端星环")
		world.shots.clear()
		world.board = Circuit.new(1)
		world.board.clear_layer(false)
		# 高速延长射程，使两个途经点与末端之间的距离大于燃烧区合并半径。
		world.board.equip(true, 9, "高速")
		world.plan = world.board.compile_plan()
		world.plan.orbit = op
		world.plan.pierce = 2
		world.pilot = Vector2(100, 360)
		world.aim = Vector2.RIGHT
		world.ammo = world.plan.capacity
		world.beam_time = 3.0
		world.sustain_beam(0.01)
		check(world.beam.contacts.size() == 2 and world.shots.size() == 3 and world.beam_orbit_wait > 0.0, tag + "穿透激光同时点燃两个途经点和完整末端")
		var before: Array = world.shots.duplicate(true)
		world.sustain_beam(0.01)
		check(world.shots == before, tag + "各触点共享星环冷却")
		world.stop_beam()
		world.shots.clear()
	var trace := {"tips":[{"p":origin,"branch_id":1,"complete":true,"scale":1.0},{"p":Vector2.ZERO,"branch_id":2,"complete":false,"scale":1.0}], "contacts":[]}
	for id in [1, 1, 2, 2, 3, 4]:
		trace.contacts.append({"point":origin + Vector2(100 * (id - 1), 0),"target":id,"branch_id":id,"scale":1.0})
	var points: Array = training.beam_orbit_points(trace)
	var unique := {}
	for point in points:
		unique[point.p] = true
	check(points.size() == 3 and unique.size() == 3 and unique.has(origin) and not unique.has(Vector2.ZERO), "激光分支、末端与接触点去重，共享三点上限")
	trace.contacts = [
		{"point":origin, "target":1, "branch_id":1, "scale":1.0},
		{"point":origin + Vector2(20, 0), "target":1, "branch_id":2, "scale":1.0}
	]
	check(training.beam_orbit_points(trace).size() == 1, "终点与另一束光命中同一目标只落一个点")
	trace.tips.clear()
	check(training.beam_orbit_points(trace).size() == 1 and training.beam_orbit_points(trace, 2).is_empty(), "光头仍在延伸时计入穿透敌机并排除途经道具")
	a.setup_run(0, 1, 5812)
	a.obstacles.clear()
	a.mirrors.clear()
	a.enemies.clear()
	a.props = [{"kind":"capacitor", "hp":50.0, "max_hp":50.0, "flash":0.0, "p":origin, "radius":18.0}]
	a.launch(origin, Vector2.RIGHT * 200, spec)
	a.advance_shots(0.01)
	check(a.shots.size() == 2 and a.shots[0].pierce == 0 and a.props[0].hp < 50.0, "穿过道具留下星焰")
	for mode in ["combat", "hub", "shop", "intermission"]:
		if mode in ["hub", "shop"]:
			a.wave = 3
			a.enter_hub(mode == "shop", true)
			a.launch(V57Shop.DUMMY_POS, Vector2.RIGHT * 200, spec)
			a.advance_shots(0.01)
			a.advance_shots(0.01)
			check(a.shots.size() == 2 and a.shots[0].pierce == 0 and a.shots[1].merge_stacks == 1, mode + "沙袋连续帧不重复消耗穿透")
		elif mode == "intermission":
			a.execute_room_target({"kind":"workbench"})
		a.launch(Vector2(272, 190), Vector2.RIGHT * 300, spec)
		a.launch(Vector2(320, 190), Vector2.RIGHT * 300, {"shard":true})
		a.sparks.append({"p":Vector2(290,190), "v":Vector2.LEFT, "life":0.2})
		a.pylon_beams.append({"a":Vector2(270,180),"b":Vector2(300,180),"life":0.1,"max_life":0.1})
		a.queue_redraw()
		await process_frame
		await process_frame
		check(a.rendered.get(mode) == a.active_field() and a.rendered.has(mode + "_beams") and a.rendered.has(mode + "_sparks"), mode + "实际绘制进入共用弹丸、链雷、火花路径")
	for shop in [false, true]:
		a.enter_hub(shop, true)
		var stock: Array = a.shop_stock.duplicate(true)
		var rewards: Array = a.reward_choices.duplicate(true)
		a.execute_room_target({"kind":"workbench"})
		a.board.unlimited = true
		a.board.clear_layer(false)
		check(a.board.install(1, V57Roster.CUSTOM_BLUEPRINTS[1].spec) == "", "改装台装入星环")
		a.plan.star = false
		a.ammo = 0
		a.reload_left = 2.0
		a.beam_time = 0.8
		a.launch(origin, Vector2.RIGHT, spec)
		a.player_hp = 19.0
		a.player_armor = 0.0
		a.modify("play")
		check(a.player_hp == 19 and a.player_armor == a.player_max_armor, "改装台返回安全屋或黑市也只补甲")
		check(a.phase == ("shop" if shop else "hub") and a.plan == a.board.compile_plan() and a.plan.star and a.ammo == a.plan.capacity and a.reload_left == 0.0, "返回安全屋立即编译并装满新武器")
		check(a.shots.is_empty() and a.beam_time == 0.0 and a.fade_paths.is_empty() and a.sparks.is_empty() and a.pylon_beams.is_empty() and a.shop_stock == stock and a.reward_choices == rewards, "返回保留货物与奖励，不残留试射弹道和特效")

func _v58_claim(a: Node2D, card: Dictionary) -> void:
	a.reward_choices = [card]
	a.reward_claimed = false
	a.claim_reward(0)

func _test_v61_dual_hp_armor() -> void:
	var a: Node2D = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	a.bot_control = true
	root.add_child(a)
	a.set_physics_process(false)
	var pilots := [["vanguard", 55.0, 32.0], ["prism", 45.0, 32.0], ["striker", 45.0, 25.0]]
	var bonuses := [[10.0, 5.0], [0.0, 0.0], [0.0, 0.0], [-5.0, 0.0], [-5.0, 0.0]]
	for i in pilots.size():
		var ch: Dictionary = V57Roster.CHARACTERS[i]
		check(ch.id == pilots[i][0] and ch.max_hp == pilots[i][1] and ch.max_armor == pilots[i][2], ch.id + " 基础生命与护甲")
		for j in bonuses.size():
			var diff: Dictionary = V57Roster.DIFFICULTIES[j]
			a.setup_run(i, j + 1, 6101)
			var st: Dictionary = a.get_player_stats_snapshot()
			check(diff.player_hp_bonus == bonuses[j][0] and diff.player_armor_bonus == bonuses[j][1]
				and st.hp == ch.max_hp + bonuses[j][0] and st.armor == ch.max_armor + bonuses[j][1]
				and st.hp == st.max_hp and st.armor == st.max_armor and st.hp_total_ratio == 1.0, "%s 难度 %d 双轨满值开局" % [ch.id, j + 1])
	check("开局额外生命 +10 / 护甲 +5" in V57Roster.DIFFICULTIES[0].pros, "演习难度准确说明双轨加成")
	a.setup_run(0, 2, 6102)
	a.shake_enabled = false
	a.skill_energy = a.SKILL_ENERGY_MAX # 避免第 4.5 秒的满能提示混入回甲音效计数。
	var muted_before: bool = V510Audio.muted
	V510Audio.muted = false
	# 留一个远期传送门阻止切场，不让敌弹、击杀和音效干扰逐帧计时。
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a.queue_portal("scout", Vector2(900, 350), 99.0, "")
	a.invuln = 0.0
	a.hurt_player(10.0)
	check(a.player_hp == 55 and a.player_armor == 22 and a.hurt_flash == 0 and a.armor_regen_wait == 3.5 and not a.armor_regening, "护甲优先吸收并开始等待")
	check(a.popups[-1].text == "-10 甲" and a.sfx.last_played.has("shield_block"), "青色护甲吸收飘字与轻反馈")
	a._physics_process(1.0)
	a.hurt_player(22.0)
	check(a.player_armor == 0 and a.player_hp == 55 and a.armor_break_flash == 0 and not a.sfx.last_played.has("armor_break"), "伤害恰等于护甲时全吸收，不触发溢出保护")
	a.stats_open = true
	a._physics_process(1.0)
	a.stats_open = false
	check(a.armor_regen_wait == 3.5, "属性面板暂停回甲计时")
	var count: int = a.sfx.play_count
	for frame in 209:
		a._physics_process(1.0 / 60.0)
	check(a.player_armor == 0 and not a.armor_regening and a.armor_regen_wait > 0.0 and not a.sfx.last_played.has("armor_regen"), "3.5 秒前不能回甲")
	a._physics_process(1.0 / 60.0)
	check(a.armor_regening and a.armor_regen_wait == 0.0 and a.sfx.play_count == count + 1 and a.sfx.last_played.has("armor_regen"), "恰好 3.5 秒进入回甲并播放一次音效")
	a.sfx.last_played.erase("armor_regen")
	for frame in 30:
		a._physics_process(1.0 / 60.0)
	var regen: Dictionary = a.get_player_stats_snapshot()
	check(is_equal_approx(regen.armor, 5.5) and regen.hp == 55 and regen.armor_regening and regen.armor_regen_wait == 0 and regen.armor_regen_delay == 3.5, "半秒平滑回甲 5.5 点，快照同步")
	check(a.sfx.play_count == count + 1 and not a.sfx.last_played.has("armor_regen"), "持续回甲不重复触发音效")
	a.hurt_player(1.0)
	check(not a.armor_regening and a.armor_regen_wait == 3.5 and is_equal_approx(a.player_armor, 4.5), "回甲中再次受伤立刻打断并重置等待")
	a._physics_process(0.75)
	count = a.sfx.play_count
	a.hurt_player(14.5)
	check(a.player_armor == 0 and is_equal_approx(a.player_hp, 50.0) and a.invuln == 0.65 and a.armor_break_flash == 0.55, "破甲只对 10 点溢出减半并获得 0.65 秒保护")
	check(a.sfx.play_count == count + 1 and a.sfx.last_played.has("armor_break") and a.popups[-1].text == "护甲破碎!", "破甲音效与碎盾提示各一次")
	await process_frame
	a._physics_process(0.60)
	a.spawn_enemy_bullet(a.player_core_pos(), Vector2.ZERO, 20.0, Color.RED)
	a.advance_enemy_shots(0.01)
	check(is_equal_approx(a.player_hp, 50.0) and is_equal_approx(a.armor_regen_wait, 2.90) and a.armor_break_flash == 0, "保护期真实敌弹不扣血、不刷新等待，破甲波纹按时消失")
	a._physics_process(0.06)
	# 难度 2 首波敌弹倍率为 1.045，令实算伤害恰好为 10。
	a.spawn_enemy_bullet(a.player_core_pos(), Vector2.ZERO, 10.0 / 1.045, Color.RED)
	check(is_equal_approx(a.enemy_shots[-1].dmg, 10.0), "受击测试使用已计入难度的实算伤害")
	a.advance_enemy_shots(0.01)
	check(is_equal_approx(a.player_hp, 40.0) and a.armor_regen_wait == 3.5 and a.hurt_flash > 0 and a.sfx.last_played.has("hurt"), "无甲受击全额扣血、红闪并重置等待")
	a._physics_process(4.0)
	check(is_equal_approx(a.player_armor, 5.5) and a.sfx.last_played.has("armor_regen"), "跨过等待终点仅按余下半秒回甲")
	a._physics_process(3.2)
	check(a.player_armor == 32 and not a.armor_regening and is_equal_approx(a.player_hp, 40.0) and is_equal_approx(a.hp_total_ratio(), 72.0 / 87.0), "回满封顶且不回血，总耐久比例准确")
	a.hurt_player(37.0)
	a.spawn_portals.clear()
	a._physics_process(0.01)
	check(a.phase == "combat" and not a.exit_gate.is_empty() and a.player_armor == 32 and is_equal_approx(a.player_hp, 37.5) and a.armor_regen_wait == 0.0 and a.armor_break_flash == 0.0, "破甲后清波先刷黑洞并只补甲清等待闪光")
	a.pilot = Vector2(a.exit_gate.p)
	check(a.enter_exit_gate() and a.phase == "hub", "走近黑洞交互后进入安全屋")
	a.player_armor = 1.0
	a.enter_shop()
	check(a.player_armor == 32 and is_equal_approx(a.player_hp, 37.5), "进入黑市只补甲")
	a.player_armor = 0.0
	a.start_wave(2)
	check(a.player_armor == 32 and is_equal_approx(a.player_hp, 37.5), "进入下一波只补甲")
	a.player_armor = 0.0
	a.hurt_player(37.49)
	check(a.phase == "combat" and a.player_hp > 0.001 and a._display_hp() == 1, "极低生命仍可存活")
	a.hurt_player(0.0095)
	check(a.phase == "defeat" and a.player_hp == 0 and a._display_hp() == 0, "生命达到容差才战败")
	a.setup_tutorial()
	a.hurt_player(9999.0)
	check(a.phase == "combat" and a.player_hp == a.player_max_hp * 0.5, "教学致命溢出仍有半血护航")
	V510Audio.muted = muted_before
	var cards := _test_v61_hp_economy_and_mechanics(a)
	await _test_v58_stats_buff_ledger_and_buttons(a, cards)
	a.free()

func _test_v61_hp_economy_and_mechanics(a: Node2D) -> Dictionary:
	var cards := {"reward":{}, "shop":{}}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5858
	for diff in V57Roster.DIFFICULTIES:
		a.setup_run(0, diff.level, 5803)
		a.player_hp = 41.0
		a.player_armor = 2.0
		a.enemies.clear()
		a.spawn_portals.clear()
		a.pending_spawns.clear()
		a._physics_process(0.01)
		check(a.phase == "combat" and not a.exit_gate.is_empty(), "难度 %d 清波生成中央跃迁黑洞" % diff.level)
		a.pilot = Vector2(a.exit_gate.p)
		a.enter_exit_gate()
		check(diff.wave_heal == 0.0 and "脱战自动回甲" in " ".join(diff.pros) and a.phase == "hub" and a.player_hp == 41.0 and a.player_armor == a.player_max_armor, "难度 %d 清波满甲不回血" % diff.level)
	a.player_armor = 0.0
	a.enter_endless_mode()
	check(a.player_hp == 41.0 and a.player_armor == a.player_max_armor, "进入无尽满甲不回血")
	a.setup_run(0, 1, 5804)
	a.start_wave(2)
	a.player_hp = 40.0
	a.pilot = Vector2(a.sector_event.p)
	a.advance_sector_event(1.9)
	check(a.sector_event.kind == "bounty_beacon" and a.pickups.is_empty(), "偶数波信用信标需站圈满 2.0 秒才产金")
	a.advance_sector_event(0.15)
	a.pilot = Vector2(a.sector_event.p)
	a.advance_sector_event(2.05)
	var gold: int = a.credits
	check(a.pickups.size() == 2 and a.pickups.all(func(it): return it.type == "coin" and it.amount == 10), "信用信标每次占点满 2 秒产一枚 10G")
	a.collect_drops(3.0)
	check(a.credits == gold + 20 and a.player_hp == 40.0, "信用信标金币实收且不回血")
	var cap_hits := 0
	for w in range(1, 9):
		var valid := true
		var reward_kinds := {}
		var shop_kinds := {}
		for _sample in 100:
			var rewards := V57Roster.build_rewards(a.board, rng, w, true, 7)
			var stock := V57Shop.generate_stock(a.board, rng, w, true, 7)
			valid = valid and rewards.size() == 3 and stock.size() == 5
			for card in rewards:
				cards.reward[card.kind] = card
				reward_kinds[card.kind] = true
				valid = valid and card.kind not in ["blood_pact", "shield_cap"]
				if w < 4:
					valid = valid and card.color not in [Color("B38CFF"), Color("FFC262")] and "紫" not in card.rarity and "金" not in card.rarity and "史诗" not in card.rarity
				elif w < 7:
					valid = valid and card.color != Color("FFC262") and "史诗" not in card.rarity
			for i in stock.size():
				var item: Dictionary = stock[i]
				cards.shop[item.kind] = item
				if item.kind == "shield_cap":
					cap_hits += 1
				if item.kind == "blood_pact":
					valid = valid and i == 3
				elif item.kind == "hp_to_dmg":
					valid = valid and i == 3 and w >= 4 and w <= 7
				elif item.kind == "shield_cap":
					valid = valid and i == 3 and w >= 3 and w <= 7
				if w < 3:
					valid = valid and item.color not in [Color("B38CFF"), Color("FFC262")]
				elif w < 6:
					valid = valid and item.color != Color("FFC262")
			shop_kinds[stock[3].kind] = true
		check(valid, "W%d 奖励与五件货架稀有度、血契来源和货位" % w)
		check(reward_kinds.has("hp_to_dmg") == (w >= 4) and reward_kinds.has("vamp_relic") == (w >= 4) and reward_kinds.has("power_cell") == (w <= 6), "W%d 紫色遗物及电芯刷新边界" % w)
		check(shop_kinds.has("blood_pact") and shop_kinds.has("hp_to_dmg") == (w >= 4 and w <= 7) and shop_kinds.has("endless_core") == (w == 8), "W%d 黑市第 4 格强化边界" % w)
	check(cap_hits > 0 and cap_hits < 75, "固定种子 500 次战役 W3+ 黑市仅第 4 格低概率出现相位护盾电容")
	var r: Dictionary = cards.reward
	var items: Dictionary = cards.shop
	check(r.hp_to_dmg.rarity == "紫色遗物" and r.hp_to_dmg.color == Color("B38CFF") and items.hp_to_dmg.color == r.hp_to_dmg.color and items.hp_to_dmg.price > 0, "泰坦血怒黑市与战利品品质一致")
	a.setup_run(0, 1, 5805)
	a.player_armor = 29.598
	var low: Dictionary = a.get_player_stats_snapshot()
	check(not low.steady_state_active and low.move_speed == 265 and low.damage_mult_pct == 115, "低于稳态容差不加成")
	a.player_armor = 29.599
	a.player_hp = 32.498
	check(not a.is_steady_state(), "护甲达标但生命低于 50% 容差无稳态")
	a.player_hp = 32.499
	check(a.is_steady_state() and is_equal_approx(a.effective_move_speed(), 278.25) and is_equal_approx(a.effective_damage_mult(), 1.23), "80% 容差内稳态同时强化输出与移速")
	a.player_hp = 65.0
	a.enter_hub(false, false)
	_v58_claim(a, r.hp_to_dmg)
	var st: Dictionary = a.get_player_stats_snapshot()
	check(a.player_max_hp == 35 and a.player_max_armor == 37 and a.player_hp == 35 and a.player_armor == 37 and is_equal_approx(st.hp_dmg_bonus_pct, 36.0) and st.damage_mult_pct == 159, "泰坦献祭 30 最大生命上限，当前总耐久 72 每10耐久+5%增伤 36%")
	check("现 +36%" in st.buff_entries[0].summary and is_equal_approx(st.hp_dmg_per_10, 0.05) and st.eff_dps > low.eff_dps, "快照与明细实时显示泰坦增伤")
	a.fire()
	check(a.shots.size() > 0 and is_equal_approx(a.shots[0].damage, a.plan.damage * a.effective_damage_mult()), "泰坦与稳态共同作用于发射伤害")
	var strong: float = a.weapon_skill_profile().skill_summary.basic.damage
	a.player_armor = 15.0
	check(is_equal_approx(a.effective_damage_mult(), 1.40) and is_equal_approx(a.weapon_skill_profile().skill_summary.basic.damage / strong, 1.40 / 1.59), "失甲失去稳态，主动技同步按当前总耐久转伤")
	a.player_hp = 25
	check(is_equal_approx(a.hp_to_dmg_bonus(), 0.20), "只损失生命也会降低泰坦增伤")
	a.enter_shop()
	a.credits = 999
	a.shop_stock = [items.hp_to_dmg.duplicate(true), items.medkit.duplicate(true)]
	check(not a.buy_shop_item(0) and a.acquired_buffs.hp_to_dmg.count == 1, "生命上限不足 40 时拒绝再买泰坦防止自爆")
	a.player_max_hp = 80.0
	a.refresh_shop_advisor()
	check(a.shop_advisor.index == 1 and "53%" in a.shop_advisor.reason, "满甲但生命低时按总耐久提示并推荐急救")
	check(a.buy_shop_item(0) and a.player_max_hp == 50 and a.player_max_armor == 37 and a.acquired_buffs.hp_to_dmg.count == 2, "跨奖励与黑市合并两层泰坦（每次 -30 上限）")
	check(a.buy_shop_item(1) and a.player_hp == 47 and a.player_max_hp == 50 and a.player_max_armor == 41 and is_equal_approx(a.damage_mult, 1.19), "黑市试剂回复 22 生命、护甲上限 +4、伤害 +4%")
	a.player_hp = 48
	check(is_equal_approx(a.hp_to_dmg_bonus(), 0.85) and "现 +85%" in a.get_buff_entries()[0].summary, "两层泰坦当前耐久 85 转伤 +85%")
	a.player_hp = 15
	_v58_claim(a, r.armor_kit)
	check(a.player_max_hp == 60 and a.player_max_armor == 45 and a.player_hp == 37 and is_equal_approx(a.effective_move_speed(), 265.0 * 1.04 * 1.05), "纳米生命修复 +10 生命上限、+4 护甲上限、回血 22 和移动 +4%（且触发稳态 +5%）")
	var watts: int = a.bonus_watts
	_v58_claim(a, r.power_cell)
	check(a.player_hp == 51 and a.board.bonus_watts == watts + 1, "电芯恢复 14 生命并供电")
	_v58_claim(a, r.gun_and_heal)
	check(a.player_hp == 60 and r.gun_and_heal.parts.size() == 1, "配件维护回血 12 且不超过上限")
	_v58_claim(a, r.vamp_relic)
	a.start_wave(4)
	a.player_hp = 55.0
	a.player_armor = 12.0
	a.enemies = [a.make_enemy("scout", a.pilot)]
	a.damage_enemy(0, 1000.0, a.pilot)
	check(a.player_hp == 58 and a.player_armor == 12 and is_equal_approx(a.dash_cd_mult, 0.85) and a.skill_cd_mult == 1.0, "汲取核心击杀回复 3 生命，仅冲刺冷却 ×0.85")
	a.player_hp = 59.0
	a.enemies = [a.make_enemy("scout", a.pilot)]
	a.damage_enemy(0, 1000.0, a.pilot)
	check(a.player_hp == 60 and a.player_armor == 12, "击杀回血封顶，溢出不转化为护甲")
	a.setup_run(0, 1, 5806)
	a.wave = 3
	a.enter_shop()
	a.shop_stock = [items.blood_pact.duplicate(true)]
	var pact: Dictionary = a.shop_stock[0]
	check(pact.price == 0 and pact.hp_cost == 15.0 and pact.min_hp_after == 10.0 and V57Shop.price_label(pact) == "♥ -15 HP", "血契金额与标签")
	a.credits = 0
	a.player_hp = 24.999
	check(a._display_hp() == 24, "血契门槛下不把生命显示为 25 HP")
	a.refresh_shop_advisor()
	check(a.shop_advisor.index == -1 and not a.buy_shop_item(0) and not pact.sold and a.player_hp == 24.999 and a.shop_buys == 0 and a.acquired_buffs.is_empty() and "25 HP" in a.shop_speech, "不足 25 HP 即使满甲也不推荐、不扣血、不记账")
	a.player_hp = 25.0
	a.refresh_shop_advisor()
	check(a.shop_advisor.index == 0 and a.shop_advisor.affordable and a.buy_shop_item(0) and not a.buy_shop_item(0), "25 HP 零金币可成交一次")
	check(a.player_hp == 10.0 and a.player_armor == 37 and a.credits == 0 and is_equal_approx(a.damage_mult, 1.29) and a.board.bonus_watts == 2 and a.acquired_buffs.blood_pact.deltas.hp_spent == 15, "血契保留 10 生命，护甲不动，实发 14% 伤害和 1W")
	a.credits = 5000
	for i in 5:
		a.shop_stock = [items.shield_cap.duplicate(true)]
		check(a.buy_shop_item(0) and a.player_max_armor == 37 + 6 * (i + 1) and a.player_hp == 10 and is_equal_approx(a.effective_armor_regen_delay(), maxf(1.6, 3.5 - 0.45 * (i + 1))), "电容叠加且回甲等待保底 1.6s 第 %d 层" % (i + 1))
	a.start_wave(4)
	a.hurt_player(1.0)
	check(a.armor_regen_wait == 1.6 and a.player_armor == 66, "实际受击采用缩短后的等待")
	return cards

func _test_v58_stats_buff_ledger_and_buttons(a: Node2D, cards: Dictionary) -> void:
	a.setup_run(0, 1, 5807)
	check(a.acquired_buffs.is_empty() and a.hp_dmg_per_10 == 0.0 and a.move_speed_mult == 1.0 and a.effective_armor_regen_delay() == 3.5 and a.player_armor == 37 and a.armor_regen_wait == 0, "新局重置所有强化与护甲等待")
	a.enter_hub(false, false)
	for i in 3:
		_v58_claim(a, cards.reward.overclock)
	var snapshot: Dictionary = a.get_player_stats_snapshot()
	var entry: Dictionary = snapshot.buff_entries[0]
	check(snapshot.buff_entries.size() == 1 and snapshot.buff_total_picks == 3 and entry.id == "overclock" and entry.count == 3 and entry.summary == "供电 +9W · 伤害 +30%", "超频三选精确合并 ×3 / +9W / +30%")
	entry.deltas.watts = 999
	check(a.acquired_buffs.overclock.deltas.watts == 9, "快照不泄露账本引用")
	for kind in ["power_cell","armor_kit","vamp_relic","capacitor","hp_to_dmg","endless_core","endless_reactor","gun_and_heal"]:
		_v58_claim(a, cards.reward[kind])
		check(a.acquired_buffs.has(kind), "战利品入账 " + kind)
	a.enter_shop()
	a.credits = 5000
	for kind in ["medkit","armor_dmg","watts","dmg","rate","cd","hp_to_dmg","blood_pact","endless_core","shield_cap"]:
		a.shop_stock = [cards.shop[kind].duplicate(true)]
		check(a.buy_shop_item(0) and a.acquired_buffs.has(kind), "黑市强化入账 " + kind)
	snapshot = a.get_player_stats_snapshot()
	check(snapshot.buff_entries.size() == 17 and snapshot.buff_total_picks == 21 and snapshot.buff_totals.hp_spent == 15 and snapshot.buff_totals.max_hp == -14 and snapshot.buff_totals.max_armor == 19, "跨来源合计 17 种 21 次并准确汇总双轨上限与血耗")
	check(snapshot.buff_totals.armor_delay_delta == -0.45 and is_equal_approx(snapshot.armor_regen_delay, 3.05) and "护甲上限 +6" in snapshot.buff_entries[-1].summary and "回甲等待 -0.45s" in snapshot.buff_entries[-1].summary, "护甲电容账本与回甲延迟")
	check(snapshot.buff_totals.heal_total == 166 and snapshot.buff_totals.move_pct == 4 and snapshot.buff_totals.lifesteal == 3 and is_equal_approx(snapshot.buff_totals.hp_dmg_per_10, 0.10), "卡面回血、速度、汲取、转伤系数累计")
	check(is_equal_approx(snapshot.buff_totals.dash_cd_pct, -35) and is_equal_approx(snapshot.buff_totals.skill_cd_pct, -20) and is_equal_approx(snapshot.buff_totals.rate_pct, 35), "冲刺、技能冷却与射速卡面百分点累计")
	check(a.hud_stats_pill_btn().position.x > 1006 and a.hud_stats_pill_btn().end.x < 1116 and a.intermission_stats_btn().end.x < a.intermission_forge_btn().position.x, "属性鼠标入口与金币、右上难度及制作台互不覆盖")
	for mode in ["combat", "hub", "shop", "intermission"]:
		if mode == "combat":
			a.start_wave(3)
		elif mode == "intermission":
			a.execute_room_target({"kind":"workbench"})
		else:
			a.enter_hub(mode == "shop", false)
		var before: Dictionary = a.board.snapshot()
		var button: Rect2 = a.intermission_stats_btn() if mode == "intermission" else a.hud_stats_pill_btn()
		_v53_click(a, button.get_center())
		check(a.stats_open and a.stats_tab == 0 and a.stats_buff_page == 0, mode + "直点默认机师属性")
		await process_frame
		_v53_click(a, a.stats_tab_btn(1).get_center())
		_v53_click(a, Vector2(225, 340))
		check(a.stats_open and a.stats_tab == 1, mode + "切换 Buff，点面板内侧边缘不关闭")
		await process_frame
		_v53_click(a, a.stats_buff_page_btn(true).get_center())
		check(a.stats_buff_page == 1, mode + "查看第二页")
		await process_frame
		_v53_click(a, a.stats_buff_page_btn(true).get_center())
		_v53_click(a, a.stats_buff_page_btn(true).get_center())
		check(a.stats_open and a.stats_buff_page == 2, mode + "第三页电容明细到顶")
		await process_frame
		_v53_click(a, a.stats_buff_page_btn(false).get_center())
		_v53_click(a, a.stats_buff_page_btn(false).get_center())
		check(a.stats_buff_page == 0, mode + "返回第一页")
		_v53_click(a, a.stats_tab_btn(0).get_center())
		check(a.stats_tab == 0 and a.stats_open, mode + "切回属性")
		_v53_click(a, Vector2(180, 80))
		check(not a.stats_open and a.phase == mode and a.board.snapshot() == before and a.require_fire_release, mode + "外部关闭保留构型且无走火")
		_v53_key(a, KEY_I)
		check(a.stats_open and a.stats_tab == 0, mode + "键盘重新打开")
		_v53_key(a, KEY_I)
		check(not a.stats_open and a.phase == mode, mode + "键盘原位关闭")
	a.modify("open")
	_v53_click(a, a.intermission_stats_btn().get_center())
	_v53_click(a, a.stats_close_btn().get_center())
	check(not a.stats_open and a.inside and a.editing and a.panel_node.visible, "内层查属性后保留整枪层")
	a.setup_tutorial()
	check(a.acquired_buffs.is_empty(), "教学清空强化记录")
	a.tutorial._advance_to(a, 2)
	a._open_tutorial_bench()
	_v53_click(a, a.intermission_stats_btn().get_center())
	_v53_key(a, KEY_I)
	check(a.tutorial_bench_locked() and not a.stats_open, "教学改装台屏蔽属性入口")
	a.setup_tutorial()
	a.tutorial._advance_to(a, 3)
	_v53_click(a, a.hud_stats_pill_btn().get_center())
	_v53_click(a, a.stats_tab_btn(1).get_center())
	check(a.stats_open and a.stats_tab == 0 and a.tutorial.inspected_stats, "教学 Stage 3 只读主动技页")
	_v53_key(a, KEY_ESCAPE)
	check(not a.stats_open and a.tutorial.stage == 4, "教学关闭属性后按原流程推进")

func _test_v58_inspect_card(a: Node2D, training: Node2D) -> void:
	a.setup_run(0, 1, 5808)
	a.enter_intermission()
	for host in [a, training]:
		var panel: Node2D = host.panel_node if host == a else host.get_node("CircuitPanel")
		panel.visible = true
		var tag := "战役" if host == a else "靶场"
		host.inside = false
		host.board = Circuit.new()
		host.board.unlimited = true
		host.board.clear_layer(false)
		host.board.owned["加速"] = 3
		for i in [1, 2, 3]:
			host.board.equip(false, i, "加速")
		host.selected = 1
		host.board.upgrade(false, 1)
		host.plan = host.board.compile_plan()
		host.tip = "已升级为 Ⅱ 级。"
		var info: Dictionary = panel.inspect_card_info("")
		check(info.part == "加速" and info.is_upgraded and info.watts == 3 and "Ⅱ级" in info.header and info.footer == host.tip and info.effect == Circuit.HELP["加速"], tag + "加速Ⅱ总功耗 3W，升级操作只占底栏")
		check("满叠" in info.status and "超音穿刺" in info.bonus and "速度 ×2" in info.bonus, tag + "升级与满叠专精并列")
		var hover: String = panel.action_at(panel.cell(2))
		info = panel.inspect_card_info(hover)
		check(info.slot == 2 and not info.is_upgraded and info.watts == 2 and info.effect == Circuit.HELP["加速"], tag + "悬停已装槽优先且不串用当前选中槽的升级")
		check(panel.inspect_card_info("slot:5").slot == 1, tag + "空槽悬停回退选中模块")
		info = panel.inspect_card_info("fpart:加速")
		check("满叠" in info.status and info.effect == Circuit.HELP["加速"], tag + "满叠货架保留原效果")
		host.board.reason = "升级还需 1 W。"
		host.board.owned["偏折"] = 0
		info = panel.inspect_card_info("fpart:偏折")
		check("绕盾" in info.effect and "破盾" in info.effect and info.footer == host.board.reason and info.status == "未获取", tag + "缺货及失败反馈均不覆盖偏折说明")
		host.board.set_unlocked_list(["加速"])
		info = panel.inspect_card_info("fpart:分裂")
		check("待解锁" in info.status and info.effect == Circuit.HELP["分裂"], tag + "锁定仍显示效果")
		host.board.set_unlocked_list([])
		host.board.reason = ""
		host.board.unlimited = false
		host.board.bonus_watts = -100
		info = panel.inspect_card_info("slot:1")
		check("过载" in info.footer and info.effect == Circuit.HELP["加速"], tag + "过载独立警告")
		host.board.bonus_watts = 0
		host.board.unlimited = true
		host.board.equip(false, 3, "")
		host.plan = host.board.compile_plan()
		check("×2" in panel.inspect_card_info("slot:2").bonus, tag + "二叠提示")
		host.board.owned["重弹"] = 0
		panel._refresh_res_hints()
		check(panel.inspect_card_info("fpart:重弹").status == "未获取", tag + "缺货时不虚报装入共振")
		host.board.owned["重弹"] = 1
		check("动能过载" in panel.inspect_card_info("fpart:重弹").bonus, tag + "拾取后电路不变也刷新货架共振预告")
		host.board.clear_layer(false)
		host.plan = host.board.compile_plan()
		check(panel.inspect_card_info("").header == "改装指引", tag + "空槽默认指引")
		host.blueprints = [V57Roster.CUSTOM_BLUEPRINTS[1].spec, V57Roster.CUSTOM_BLUEPRINTS[3].spec]
		host.board.equip(false, 1, "加速")
		check(host.board.install(2, host.blueprints[0]) == "", tag + "已接通试制槽")
		host.plan = host.board.compile_plan()
		info = panel.inspect_card_info("slot:2")
		check(info.part == Circuit.CUSTOM and info.spec == host.board.design and "燃烧区" in info.effect and info.watts == host.board.design.watts, tag + "悬停试制槽显示已安装设计")
		host.selected = 2
		info = panel.inspect_card_info("blueprint:1")
		check(info.spec == host.blueprints[1] and "永久" in info.bonus and "紫色试制" in info.status, tag + "仓库详情优先于已选试制槽")
		panel.queue_redraw()
		await process_frame
		host.board = Circuit.new(1)
		host.board.unlimited = true
		host.plan = host.board.compile_plan()
		info = panel.inspect_card_info("slot:1")
		check("激光" in info.effect and "340px" in info.effect and "460px" in info.effect and info.watts == 2, tag + "激光索敌附加专属机制")
		for inner in [false, true]:
			host.inside = inner
			if inner:
				host.board.equip(true, 3, "扩容")
				host.board.upgrade(true, 3)
				host.selected_gun = 3
				host.plan = host.board.compile_plan()
				info = panel.inspect_card_info("slot:3")
				check(info.is_upgraded and info.watts == 4 and info.effect == Circuit.HELP["扩容"] and "+12" in info.bonus, tag + "整枪扩容Ⅱ准确标记")
				info = panel.inspect_card_info("gpart:扩容")
				check("已装" in info.status and info.effect == Circuit.HELP["扩容"], tag + "已装整枪货架保留说明")
			var rect: Rect2 = panel.inspect_card_rect()
			var expected := Rect2(827, 580, 435, 130) if not inner else (Rect2(827, 536, 435, 166) if host == a else Rect2(827, 631, 435, 73))
			check(rect == expected, tag + "卡片坐标与高度")
			for part in panel.parts():
				info = panel.inspect_card_info(("gpart:" if inner else "fpart:") + part)
				var layout: Dictionary = panel.inspect_layout(info)
				var valid: bool = Circuit.HELP[part] in info.effect and "".join(layout.effect) == info.effect
				valid = valid and layout.top + (layout.effect.size() + layout.bonus.size()) * layout.step <= layout.bottom
				for line in layout.effect + layout.bonus:
					valid = valid and host.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, layout.size_px).x <= 407
				check(valid, tag + "说明完整并避开状态和反馈栏 " + part)
			panel.queue_redraw()
			await process_frame

func _test_v62_wave3() -> void:
	const TechTree = preload("res://scripts/tech_tree.gd")
	const Profile = preload("res://scripts/profile.gd")
	const ArenaScript = preload("res://scripts/arena.gd")

	# 1) 科技树 12 节点前置、扣晶、模块解锁、技能分支切换、chara 赠晶、save_settings 保护
	var tpath := "user://smoke_v62_tech_%d.json" % OS.get_process_id()
	var tbak := Profile.backup_for(tpath)
	if FileAccess.file_exists(tpath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tpath))
	var rec := Profile.record_run({"won": true, "wave": 7, "diff_level": 2, "avg_dps": 55.0, "kills": 20, "grade": "S", "special_clears": 2}, tpath)
	check(int(rec.get("shards_earned", 0)) >= 80 and int(Profile.load_profile(tpath).core_shards) == int(rec.shards_earned), "v6.2 战后结算发放核心晶体并持久化")
	check(not TechTree.can_unlock(Profile.load_profile(tpath), "arm_shop_free").ok, "v6.2 未解锁前置节点拦截")
	var u1 := TechTree.unlock_node("arm_watts_1", tpath)
	check(u1.ok and TechTree.is_unlocked(u1.profile, "arm_watts_1"), "v6.2 解锁武装 T1 供电 +1W")
	var p_cheat := Profile.activate_cheat_chara(tpath)
	check(int(p_cheat.core_shards) >= 999, "v6.2 chara 作弊码赠送 999 核心晶体")
	for nid in ["arm_shop_free", "arm_unlock_pack", "arm_watts_2", "def_armor_1", "def_regen_fast", "def_break_nova", "def_hp_1", "pilot_vanguard_mod", "pilot_prism_mod", "pilot_striker_mod", "pilot_skill_cap"]:
		var ur := TechTree.unlock_node(nid, tpath)
		check(ur.ok, "v6.2 解锁科技节点 " + nid)
	check(TechTree.set_skill_branch("vanguard", "b", tpath).ok, "v6.2 切换零式技能 B 分支")
	check(TechTree.set_skill_branch("prism", "b", tpath).ok, "v6.2 切换星织技能 B 分支")
	check(TechTree.set_skill_branch("striker", "b", tpath).ok, "v6.2 切换绯刃技能 B 分支")
	Profile.save_settings({"show_telemetry": true}, tpath)
	var after_set := Profile.load_profile(tpath)
	check(after_set.tech_nodes.size() == 12 and after_set.skill_branch.vanguard == "b", "v6.2 save_settings 绝不篡改科技树与晶体")
	var bonuses := TechTree.compute_bonuses(after_set)
	check(bonuses.bonus_watts == 2 and bonuses.bonus_capacity == 1 and bonuses.bonus_armor == 5.0 and bonuses.bonus_hp == 10.0 and bonuses.free_shop_refresh and bonuses.break_nova and bonuses.start_skill_energy == 1.0, "v6.2 全节点汇总属性精确")

	# 2) 局内接入科技树 + 破甲脉冲清弹 + 黑市首刷免费 + 3 机师 B 分支实战
	var a := Node2D.new()
	a.set_script(ArenaScript)
	a.skip_profile_save = true
	root.add_child(a)
	a.setup_run(0, 1, 6201)
	var base_w: int = int(a.bonus_watts)
	var base_arm: float = float(a.player_max_armor)
	var base_hp: float = float(a.player_max_hp)
	a.apply_tech_bonuses(after_set)
	check(a.bonus_watts == base_w + 2 and a.player_max_armor == base_arm + 5.0 and a.player_max_hp == base_hp + 10.0 and a.tech_break_nova and a.tech_free_shop_refresh, "v6.2 战役精确应用科技树加成")
	a.start_wave(1)
	check(a.skill_energy >= 3.0 - 0.01 and a.plan.capacity == a.board.compile_plan().capacity + 1, "v6.2 科技树开局 3/4 技能充能与弹匣 +1")
	# 破甲反击脉冲清 140px 敌弹
	a.player_armor = 10.0
	a.invuln = 0.0
	a.enemy_shots = [{"p": a.pilot + Vector2(60, 0), "v": Vector2.LEFT * 100.0, "dmg": 8.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.hurt_player(20.0)
	check(a.player_armor == 0.0 and a.enemy_shots.is_empty(), "v6.2 科技树破甲反击脉冲清除近身敌弹")
	# 黑市首刷免费
	a.wave = 3
	a.enter_hub(true, false)
	check(a.shop_refresh_cost == 0, "v6.2 科技树黑市首刷免费 0G")
	a.credits = 0
	check(a.refresh_shop_stock() and a.shop_refresh_cost == 8, "v6.2 零金币完成首刷后恢复 8G 阶梯起步")
	# 零式 B 分支：离子力场盾（清弹 + 回甲 + 径向纯技能冲击碎针）
	a.start_wave(2)
	a.shots.clear()
	a.player_armor = 10.0
	a.enemy_shots = [{"p": a.pilot + Vector2(60, 0), "v": Vector2.LEFT * 100.0, "dmg": 8.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.skill_energy = 2.0
	check(a.trigger_skill() and a.enemy_shots.is_empty() and a.player_armor > 10.0 and a.shots.size() >= 6 and bool(a.shots[0].get("pure_skill", false)) and a.shots[0].steps.is_empty(), "v6.2 零式 B 分支离子力场盾清弹回甲并发射纯技能冲击波")
	# 绯刃 B 分支：斩杀返还 1.5 格充能与冲刺刷新
	a.setup_run(2, 1, 6202)
	a.apply_tech_bonuses(after_set)
	a.start_wave(2)
	a.enemies = [a.make_enemy("scout", a.pilot + Vector2(80, 0))]
	a.enemies[0].hp = 5.0
	a.aim = Vector2.RIGHT
	a.dash_cd = 1.2
	a.skill_energy = 2.0
	check(a.trigger_skill() and a.skill_energy >= 1.15 and a.dash_cd == 0.0, "v6.2 绯刃 B 分支疾风连斩击杀返还充能并刷新冲刺")

	# 3) Bug #5 + #11：敌我双伤炸药桶（敌弹触发/双刃伤玩家/撞墙晕眩/连锁引爆）+ 液氮桶清弹减速 + 诱饵柱牵引
	a.setup_run(0, 1, 6203)
	a.start_wave(2)
	a.obstacles = [Rect2(600, 260, 60, 200)]
	a.enemies = [a.make_enemy("scout", Vector2(560, 360))]
	a.enemies[0].hp = 200.0
	a.pilot = Vector2(460, 360)
	a.invuln = 0.0
	a.player_armor = 65.0
	a.props = [a._make_prop("barrel_tnt", Vector2(510, 360), 1), a._make_prop("barrel_tnt", Vector2(510, 420), 2)]
	# 敌弹命中并引燃 1 号红桶
	a.enemy_shots = [{"p": Vector2(510, 360), "v": Vector2.LEFT * 120.0, "dmg": 30.0, "r": 6.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.advance_enemy_shots(0.01)
	check(a.enemy_shots.is_empty() and float(a.props[0].fuse_t) > 0.3, "v6.2 敌方弹幕可打爆红黑炸药桶并进入 0.38s 引信预警")
	a.advance_props(0.40)
	check(a.player_armor < 65.0 and float(a.enemies[0].hp) < 100.0 and float(a.enemies[0].stun_t) > 0.0, "v6.2 炸药桶引爆同时伤敌（含击退撞墙晕眩）与波及未无敌玩家")
	check(a.props.size() == 1 and float(a.props[0].fuse_t) > 0.0, "v6.2 邻近炸药桶触发连锁引信")
	# 液氮桶清弹 + 重度减速
	a.props = [a._make_prop("barrel_cryo", Vector2(500, 360), 3)]
	a.enemy_shots = [{"p": Vector2(540, 360), "v": Vector2.LEFT * 100.0, "dmg": 10.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.damage_prop(0, 50.0, Vector2(500, 360))
	check(a.enemy_shots.is_empty() and float(a.enemies[0].slow_t) >= 3.0 and float(a.enemies[0].vuln_t) >= 3.0, "v6.2 液氮寒霜桶引爆清除敌弹并施加重度减速与易伤")
	# 电磁诱饵柱启动牵引
	a.props = [a._make_prop("decoy_beacon", Vector2(400, 360), 4)]
	a.damage_prop(0, 10.0, Vector2(400, 360))
	check(float(a.props[0].active_t) >= 4.0, "v6.2 电磁诱饵柱击打激活 4.5s 牵引")

	# 4) Bug #6：全部 4 种趣味特殊关卡验证
	a.start_special_wave(2, "mirror_labyrinth")
	check(a.special_stage.id == "mirror_labyrinth" and a.mirrors.size() == 6, "v6.2 趣味关「棱镜迷宫」部署 6 面折射镜")
	a.start_special_wave(2, "powder_keg")
	check(a.special_stage.id == "powder_keg" and a.props.size() == 7, "v6.2 趣味关「爆破工坊」满场铺设 7 只爆炸/液氮桶")
	a.start_special_wave(2, "bounty_blitz")
	var couriers: Array = a.enemies.filter(func(e): return e.kind == "courier")
	check(a.special_stage.id == "bounty_blitz" and couriers.size() == 2, "v6.2 趣味关「赏金追猎」刷出 2 台黄金运输机")
	a.start_special_wave(2, "laser_grid")
	a.special_timer = 0.05
	a._advance_special_stage(0.1)
	check(a.special_stage.id == "laser_grid" and a.grid_lasers.size() == 1 and float(a.grid_lasers[0].warn_t) > 1.0, "v6.2 趣味关「过载光栅阵」生成带预警的扫描光栅")
	a.start_special_wave(2, "overclock_arena")
	var orbs: Array = a.props.filter(func(p): return String(p.get("kind", "")) == "energy_orb")
	check(a.special_stage.id == "overclock_arena" and orbs.size() == 3, "v6.6 第5种趣味关「超导过载场」开局部署 3 枚金色超导球")
	a.ammo = 2
	a.damage_prop(0, 30.0, Vector2(a.props[0].p))
	var full_ammo := int(a.ammo)
	a.cooldown = 0.0
	a.fire()
	check(a.surge_free_ammo_t >= 3.0 and a.ammo == full_ammo, "v6.6 击破超导球满弹并触发 3.5s 无限弹药超导狂潮")

	# 5) 科技树弹窗打开/解锁/Esc 关闭
	var g: Node2D = load("res://scenes/main.tscn").instantiate()
	g.profile_path = tpath
	root.add_child(g)
	g.tech_modal.open_modal()
	check(g.tech_modal.is_open and g.tech_modal.visible, "v6.2 主页研发科技树弹窗正常开启")
	g.tech_modal.close_modal()
	check(not g.tech_modal.is_open, "v6.2 科技树弹窗正常关闭")
	g.audio_studio.open_studio()
	check(g.audio_studio.is_open, "v6.2 声画试听台正常开启")
	g.audio_studio.close_studio()
	check(not g.audio_studio.is_open, "v6.2 声画试听台正常关闭")
	g.queue_free()
	a.queue_free()
	await process_frame
	for fp in [tpath, tbak]:
		if FileAccess.file_exists(fp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(fp))

func _test_v63_polish() -> void:
	const Roster = preload("res://scripts/roster.gd")
	const NlForge = preload("res://scripts/nl_forge.gd")
	const Beam = preload("res://scripts/beam.gd")
	const Pattern = preload("res://scripts/pattern.gd")
	const ArenaScript = preload("res://scripts/arena.gd")

	# 1) 4 枚差异化初始试制芯片 + 20 格自制仓库上限（不含 4 枚初始）
	var starters := Roster.starter_blueprints()
	check(starters.size() == 4, "v6.3 初始内置试制芯片精确为 4 枚")
	var starter_ops := {}
	for bp in starters:
		check(Pattern.validate(bp.spec) == "", "v6.3 初始试制通过白名单校验 " + String(bp.name))
		for st in bp.spec.steps:
			starter_ops[String(st.op)] = true
	check(starter_ops.has("orbit") and starter_ops.has("zone") and starter_ops.has("nova") and starter_ops.has("fusion"), "v6.3 4 枚初始试制覆盖火海/寒冰路径/环爆/紫光四种差异机制")
	check(NlForge.MAX_SAVED == 20, "v6.3 自制试制仓库上限扩展为 20 枚（不计 4 初始）")

	# 2) 激光紫色生成深度物理修复：顶墙/右墙/45°折射镜反弹后严格沿真实光学反射方向射出（绝不贴墙或贴镜侧滑！）+ 贴墙收束不哑火
	var b_board := Circuit.new(1)
	b_board.clear_layer(false)
	b_board.clear_layer(true)
	b_board.unlimited = true
	check(b_board.install(1, starters[3].spec) == "", "v6.3 装入紫晶裂变")
	var plan_par: Dictionary = b_board.compile_plan()
	var area := Rect2(26, 66, 1228, 628)
	var b := Beam.new()
	# 2a) 斜射右侧墙面：未修复前 da+db 会沿右墙竖直下滑，修复后应反射回场地左侧 (dir.x < -0.5)
	b.trace(plan_par, Vector2(400, 360), Vector2.from_angle(deg_to_rad(18.0)), 3.0, [], [], area, true)
	var p_right := b.paths.filter(func(p): return p.tone == "purple")
	var right_dir: Vector2 = (p_right[0].points[1] - p_right[0].points[0]).normalized() if not p_right.is_empty() else Vector2.ZERO
	check(not b.fused_events.is_empty() and bool(b.fused_events[0].super_fused) and right_dir.x < -0.5, "v6.3 右墙斜射反弹合成超强紫光精准反射回场内（不贴墙竖直滑行）")
	# 2b) 斜射顶墙：应斜向下反射回场内 (dir.y > 0.25)
	b.reset()
	b.trace(plan_par, Vector2(300, 260), Vector2.from_angle(deg_to_rad(-24.0)), 3.0, [], [], area, true)
	var p_top := b.paths.filter(func(p): return p.tone == "purple")
	var top_dir: Vector2 = (p_top[0].points[1] - p_top[0].points[0]).normalized() if not p_top.is_empty() else Vector2.ZERO
	check(not p_top.is_empty() and top_dir.y > 0.25, "v6.3 顶墙斜射反弹合成超强紫光精准向场内下折")
	# 2c) 水平直射 45° 折射镜：应以精确 90° 向下反射 (|dir.x| < 0.2, dir.y > 0.9)
	b.reset()
	var mirror45 := [{"a": Vector2(560, 290), "b": Vector2(660, 390), "n": Vector2(-1, 1).normalized()}]
	b.trace(plan_par, Vector2(240, 340), Vector2.RIGHT, 3.0, [], [], area, true, 1.0 / 60.0, [], mirror45)
	var p_mir := b.paths.filter(func(p): return p.tone == "purple")
	var mir_dir: Vector2 = (p_mir[0].points[1] - p_mir[0].points[0]).normalized() if not p_mir.is_empty() else Vector2.ZERO
	check(not p_mir.is_empty() and absf(mir_dir.x) < 0.2 and mir_dir.y > 0.9, "v6.3 45°折射镜反弹合成超强紫光以精确 90° 折向场内（绝不沿镜面45°侧滑）")
	# 2d) 贴掩体收束模式：依然稳定合成紫光，绝不出现 44px 红蓝断桩
	b_board.equip(true, 0, "收束")
	var plan_foc: Dictionary = b_board.compile_plan()
	b.reset()
	var tight_ob := [Rect2(240, 300, 20, 44)]
	b.trace(plan_foc, Vector2(236, 360), Vector2.RIGHT, 2.0, [], [], area, true, 1.0 / 60.0, tight_ob)
	check(not b.fused_events.is_empty() and b.paths.any(func(p): return p.tone == "purple"), "v6.3 贴近掩体边缘开启收束仍稳定合成紫光")
	# 2e) v6.8 扇射 + 紫晶裂变（未装收束）：相邻扇射光束的红光与蓝光在空中重合/交叉时，立刻在重合点融合成紫光！
	var fan_board := Circuit.new(1)
	fan_board.clear_layer(false)
	fan_board.clear_layer(true)
	fan_board.unlimited = true
	fan_board.owned["扇射"] = 1
	fan_board.equip(true, 0, "扇射")
	check(fan_board.install(1, starters[3].spec) == "", "v6.8 扇射+紫晶裂变装入")
	var plan_fan: Dictionary = fan_board.compile_plan()
	b.reset()
	b.trace(plan_fan, Vector2(180, 360), Vector2.from_angle(deg_to_rad(-14.0)), 2.5, [], [], area, true)
	var fan_purples := b.paths.filter(func(p): return p.tone == "purple")
	check(not b.fused_events.is_empty() and not fan_purples.is_empty(), "v6.8 扇射下未装收束的红蓝激光在空中交叉重合时即刻融合成紫光")

	# 3) 回合清空不瞬切，场地中央生成可交互「跃迁黑洞」：远处点/F拦截，靠近 F / 左键进入对应场景（安全屋/黑市/凯旋）
	var a := Node2D.new()
	a.set_script(ArenaScript)
	a.skip_profile_save = true
	root.add_child(a)
	a.setup_run(0, 1, 6301)
	a.start_wave(1)
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.02)
	check(a.phase == "combat" and not a.exit_gate.is_empty() and a.exit_gate.next_kind == "hub", "v6.3 第1波清场不瞬切，中央生成安全屋跃迁黑洞")
	a.pilot = Vector2(120, 360)
	check(not a.is_near_exit_gate() and not a.try_interact_exit_gate() and a.phase == "combat", "v6.3 远处交互黑洞被严格拦截")
	a.pilot = Vector2(a.exit_gate.p) + Vector2(-40, 0)
	_v53_key(a, KEY_F)
	check(a.phase == "hub" and a.exit_gate.is_empty(), "v6.3 走近黑洞按 F 顺利进入整备安全屋")
	# 第 3 波清场黑洞通向黑市，支持左键点击进入
	a.start_wave(3)
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.02)
	check(a.phase == "combat" and a.exit_gate.next_kind == "shop", "v6.3 第3波清场生成黑市跃迁黑洞")
	a.pilot = Vector2(a.exit_gate.p) + Vector2(36, 0)
	_v53_click(a, Vector2(a.exit_gate.p))
	check(a.phase == "shop" and a.exit_gate.is_empty(), "v6.3 走近左键点击黑洞进入黑市安全屋")
	# 终波清场黑洞通向凯旋结算
	a.start_wave(a.campaign_max_waves())
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.02)
	check(a.phase == "combat" and a.exit_gate.next_kind == "victory", "v6.3 终波Boss清场生成凯旋黑洞")
	a.pilot = Vector2(a.exit_gate.p)
	check(a.enter_exit_gate() and a.phase == "victory", "v6.3 进入凯旋黑洞触发通关结算")
	a.queue_free()
	await process_frame

func _test_v70_polish_and_economy() -> void:
	const Roster = preload("res://scripts/roster.gd")
	const NlForge = preload("res://scripts/nl_forge.gd")
	const ArenaScript = preload("res://scripts/arena.gd")

	# 1) 文本净化：Prism 简介去除开发日志式括号说明
	check(not ("激光已设为角色专属" in String(Roster.CHARACTERS[1].desc)), "v7.0 星织角色简介不含开发注解")

	# 2) TNT 与晶簇取舍：常规波次统一为 TNT 爆裂桶，不再生成冗余晶簇
	var a := Node2D.new()
	a.set_script(ArenaScript)
	a.skip_profile_save = true
	root.add_child(a)
	a.setup_run(0, 1, 7001)
	for w_chk in [1, 2, 3, 4]:
		a.start_wave(w_chk)
		check(a.props.all(func(pr): return String(pr.kind) != "crystal"), "v7.0 第 %d 波常规战区不再刷出冗余晶簇" % w_chk)

	# 3) 清场后信用信标立即停止并清除，绝不在跃迁黑洞旁继续倒计时或产金
	a.start_wave(2)
	check(a.sector_event.get("kind", "") == "bounty_beacon", "v7.0 第2波激活信用信标")
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.02)
	check(not a.exit_gate.is_empty() and a.sector_event.is_empty(), "v7.0 清场刷出跃迁黑洞同时清除信用信标")
	a.pickups.clear()
	a.advance_sector_event(20.0)
	check(a.pickups.is_empty() and a.sector_event.is_empty(), "v7.0 黑洞阶段推进 20 秒零信标产金复活")

	# 4) 环爆芯真实 360° 向外散射验证：击中敌机时 5 枚环爆子弹跳过已命中的原敌机并全部存活向外飞行！
	a.start_wave(1)
	a.obstacles.clear()
	a.mirrors.clear()
	a.props.clear()
	a.shots.clear()
	var tgt_p := Vector2(540, 360)
	a.enemies = [a.make_enemy("bastion", tgt_p)]
	a.enemies[0].hp = 9999.0
	a.enemies[0].max_hp = 9999.0
	a.launch(tgt_p - Vector2(18, 0), Vector2.RIGHT * 240.0, {"nova": {"op":"nova","count":5,"ratio":0.38}})
	a.advance_shots(0.08)
	check(a.shots.size() == 5, "v7.0 环爆芯击中敌机时瞬间炸出 5 枚环爆弹")
	a.advance_shots(0.18)
	check(a.shots.size() == 5 and a.shots.all(func(s): return Vector2(s.p).distance_to(tgt_p) > 28.0), "v7.0 环爆 5 枚子弹全部跳过原目标并向外扩散飞行")

	# 5) 试制芯片组件定瓦 + 紫色万能核心替代 1–2 个独有效果 + 消耗模块/万能核心/金币合成（含自动卸下溢出已装芯片）
	var r_std := NlForge.crafting_recipe({"name":"裂爆","watts":6,"steps":[{"op":"split","count":3,"angle":40,"ratio":0.4},{"op":"blast"},{"op":"seek"}]}, 3)
	check(r_std.modules.get("分裂", 0) == 1 and r_std.modules.get("爆炸", 0) == 1 and r_std.modules.get("索敌", 0) == 1 and r_std.wildcards == 0 and r_std.component_watts == 9, "v7.0 纯普通模块配方准确累加功耗 4+3+2=9W 且 0 万能核心")
	var eval_std := NlForge.evaluate_balance({"name":"裂爆","watts":6,"steps":[{"op":"split","count":3,"angle":40,"ratio":0.4},{"op":"blast"},{"op":"seek"}]}, 3)
	check(eval_std.watts >= 9, "v7.0 引用模块总功耗切实计入最终 AI 定瓦")
	var r_u1 := NlForge.crafting_recipe({"name":"冰环","watts":6,"steps":[{"op":"orbit","count":4,"radius":50,"rpm":90,"seconds":1.0,"ratio":0.3}]}, 3)
	var r_u2 := NlForge.crafting_recipe({"name":"毒环","watts":6,"steps":[{"op":"orbit","count":4,"radius":50,"rpm":90,"seconds":1.0,"ratio":0.3},{"op":"status","kind":"poison","seconds":2.0,"strength":0.25}]}, 3)
	var r_u3 := NlForge.crafting_recipe({"name":"三绝","watts":6,"steps":[{"op":"orbit","count":4,"radius":50,"rpm":90,"seconds":1.0,"ratio":0.3},{"op":"status","kind":"poison","seconds":2.0,"strength":0.25},{"op":"nova","count":4,"ratio":0.3}]}, 3)
	check(r_u1.wildcards == 1 and r_u2.wildcards == 1 and r_u3.wildcards == 2, "v7.0 每枚紫色万能核心替代 1–2 个独有效果（1→1枚，2→1枚，3→2枚）")

	# 6) 真实黑市合成扣除已装入电路板的模块（自动卸除溢出槽位）+ 扣除万能核心 + 永久常驻
	a.wave = 3
	a.enter_hub(true, false)
	a.credits = 500
	a.wildcard_cores = 1
	a.board.owned["穿甲"] = 1
	a.board.grid[1] = "穿甲"
	var frost_spec: Dictionary = Roster.STARTER_BLUEPRINTS[1].spec.duplicate(true) # 霜痕：zone(1万能) + pierce(穿甲×1)
	var frost_bal := NlForge.evaluate_balance(frost_spec, 3)
	frost_spec.watts = frost_bal.watts
	a.wildcard_cores = 0
	check(not a.blueprint_craft_status(frost_spec).ok and not a.purchase_custom_blueprint(frost_spec, frost_bal.price), "v7.0 缺少紫色万能核心时拒绝合成")
	a.wildcard_cores = 1
	check(a.blueprint_craft_status(frost_spec).ok and a.purchase_custom_blueprint(frost_spec, frost_bal.price), "v7.0 备齐穿甲+万能核心+金币成功合成霜痕")
	check(a.wildcard_cores == 0 and int(a.board.owned.get("穿甲", 0)) == 0 and not a.board.grid.has("穿甲") and a.blueprints.size() == 1, "v7.0 合成精准扣除万能核心与已装穿甲模块并自动同步电路板")
	a.queue_free()
	await process_frame

func _v81_board(parts: Array, laser := false) -> Circuit:
	var board := Circuit.new(int(laser))
	board.unlimited = true
	board.clear_layer(false)
	var slots := [1, 2, 3, 7, 6, 5, 4, 8, 9, 10, 11]
	for i in parts.size():
		var part = parts[i]
		if part is Dictionary:
			check(board.install(slots[i], part) == "", "v8.1 装入默认蓝图 " + part.name)
		else:
			board.owned[part] = 3
			check(board.equip(false, slots[i], part), "v8.1 串联 " + part)
	return board

func _v81_dual_beams() -> void:
	var beam := preload("res://scripts/beam.gd").new()
	var area := Rect2(0, 0, 1600, 1000)
	var origin := Vector2(230, 500)
	for config in [[1, false, false, 24], [2, false, false, 24], [2, true, false, 24],
			[2, true, false, 14], [2, false, true, 24], [2, true, true, 24]]:
		var board := _v81_board([V57Roster.STARTER_BLUEPRINTS[3].spec, "分裂"], true)
		if config[0] == 2:
			board.equip(false, 3, "分裂")
			board.upgrade(false, 2)
		if config[1]:
			board.equip(true, 0, "扇射")
		if config[2]:
			board.equip(true, 1, "收束")
		var p := board.compile_plan()
		beam.max_paths = config[3]
		beam.trace(p, origin, Vector2.RIGHT, 3.0, [], [], area, true)
		# 融合会裁掉部分支路。按追迹原始记录的根对与分支 ID 去重，不能以光段数代替。
		for pair in range(1, p.rays.size() + 1):
			var red := {}
			var blue := {}
			for path in beam.raw_paths:
				if path.pair == pair and path.tone == "red":
					red[path.branch_id] = true
				if path.pair == pair and path.tone == "blue":
					blue[path.branch_id] = true
			var expected := 1 if config[2] else (3 if config[0] == 1 else 9)
			var half := beam.max_paths >> 1
			expected = mini(expected, int(half / p.rays.size()) + int(pair <= half % p.rays.size()))
			check(red.size() == expected and blue.size() == expected, "v8.1 红蓝分支对称 %s 根%d 红%d 蓝%d" % [config, pair, red.size(), blue.size()])
		check(beam.branches <= beam.max_paths and beam.segments_used <= beam.MAX_SEGMENTS and beam.branch_cap == beam.max_paths and beam.seg_cap == beam.MAX_SEGMENTS, "v8.1 紫光恢复完整预算且总量受限")
		if config[2]:
			check(beam.paths.any(func(path): return path.tone == "purple" and path.split), "v8.1 收束在融合后分裂")
		var cold := preload("res://scripts/beam.gd").new()
		cold.max_paths = beam.max_paths
		for dir in [Vector2.RIGHT, Vector2.from_angle(0.15)]:
			cold.reset()
			for solver in [beam, cold]:
				solver.trace(p, origin, dir, 3.0, [origin + Vector2(10, 20)], [75.0], area, true)
			check(not beam.contacts.is_empty() and beam.contacts == cold.contacts and beam.paths == cold.paths and beam.fused_events == cold.fused_events, "v8.1 换靶和转向后交点复用与冷启动一致")
	# 专项验证：红蓝中央续束在远处融合时，按时间因果截断，绝不误杀早已分叉出去的同色兄弟光束！
	var diag_b := _v81_board(["分裂", "分裂", V57Roster.STARTER_BLUEPRINTS[3].spec], true)
	var diag_bm := preload("res://scripts/beam.gd").new()
	diag_bm.trace(diag_b.compile_plan(), Vector2(180, 260), Vector2(0.86, 0.50).normalized(), 0.85, [], [], Rect2(48, 126, 726, 470))
	var vis_r := 0
	var vis_bl := 0
	for vp in diag_bm.paths:
		if vp.tone == "red": vis_r += 1
		elif vp.tone == "blue": vis_bl += 1
	check(vis_r >= 10 and vis_bl >= 10 and abs(vis_r - vis_bl) <= 2, "v8.1 融合时间因果截断保留全部前置同色分支（可见红%d 蓝%d）" % [vis_r, vis_bl])

func _v81_resonances(a: Node2D, t: Node2D) -> void:
	var ice := _v81_board(["寒霜", "灼烧"])
	var guide := ice.resonance_progress()
	check(guide.filter(func(r): return r.tier == 1).size() == 8 and guide.filter(func(r): return r.tier == 2).size() == 4, "v8.1 图鉴 8 基础 + 4 高阶")
	check(guide[3].active and guide[3].id == "thermal_shock" and guide[8].almost and "焦土余烬" in guide[8].need and not guide[10].almost, "v8.1 高阶缺件只列缺失的基础羁绊")
	check(_v81_board(["减速", "链雷"]).compile_plan().resonances.is_empty(), "v8.1 减速不能代替寒霜")
	var cat := _v81_board(["寒霜", "灼烧", "爆炸"])
	var ids: Array = cat.compile_plan().resonances.map(func(r): return r.id)
	check(ids == ["thermal_shock", "scorch_earth", "elemental_cataclysm"] and cat.resonance_progress()[8].active, "v8.1 两个指定基础羁绊解锁极寒焚天")
	var thunder := _v81_board(["寒霜", "灼烧", "链雷"])
	var vortex := _v81_board(["引力", "反弹", "分裂", "索敌"])
	var charge := _v81_board(["汲取", "穿甲", "加速"])
	var barrage := _v81_board(["汲取", "命散"])
	barrage.equip(true, 6, "速射")
	check(charge.resonance_progress()[11].active and barrage.resonance_progress()[11].active, "v8.1 永动超频的动能和弹幕两种前置均可用")
	for world in [a, t]:
		world.res_guide_open = true
		_v53_key(world, KEY_RIGHT)
		check(world.res_guide_page == 1, "v8.1 图鉴方向键翻到高阶")
		_v53_key(world, KEY_A)
		check(world.res_guide_page == 0, "v8.1 图鉴 A 返回基础")
		world.res_guide_open = false
		world.board = vortex
		world.plan = vortex.compile_plan()
		world.ammo = 0
		world._trigger_vortex_rebound(Vector2(408, 320))
		check(world.resonance_mods().singularity_barrage and is_equal_approx(world.vortex_rebound_cd, 0.38) and world.ammo == 1 and is_equal_approx(world.events.zones[-1].radius, 78.3), "v8.1 奇点星爆漩涡扩大且回弹冷却减半")
		world.events.reset()
		world.board = thunder
		world.plan = thunder.compile_plan()
		check(world.resonance_mods().thunder_freeze and world.resonance_mods().chain_bonus == 2, "v8.1 绝零雷狱额外增加链跃")
	a.phase = "combat"
	a.props.clear()
	a.obstacles.clear()
	a.enemies = [a.make_enemy("scout", Vector2(500, 350)), a.make_enemy("scout", Vector2(550, 350))]
	a.enemies[1].slow_t = 1.0
	t.set_target_count(2)
	t._target_state(1).slow_t = 1.0
	a.on_hit(0, Vector2.RIGHT, 10.0, false, 0, false, 1)
	t.on_hit(0, Vector2.RIGHT, 10.0, false, 0, false, 0, 0, 1)
	check(is_equal_approx(a.enemies[1].stun_t, 0.95) and is_equal_approx(t.target_effects[1].stun_t, 0.95), "v8.1 战役与靶场冻晕均延长至 0.95 秒")
	a.enemies[0].hp = 500.0
	a.board = ice
	a.plan = ice.compile_plan()
	a.damage_enemy(0, 50.0, a.enemies[0].p, "proj", 0, 0.0, a.plan)
	check(is_equal_approx(a.enemies[0].hp, 441.0) and is_equal_approx(a.enemies[0].ailments.vuln.strength, 0.15), "v8.1 实战热震额外 18% 并施加易伤")
	a.damage_enemy(0, 20.0, a.enemies[0].p, "proj", 0, 0.0, a.plan)
	check(is_equal_approx(a.enemies[0].hp, 418.0), "v8.1 实战热震冷却中只结算易伤")
	a.advance_weapon(0.61)
	a.board = cat
	a.plan = cat.compile_plan()
	a.damage_enemy(0, 10.0, a.enemies[0].p, "proj", 0, 0.0, a.plan)
	check(a.events.zones.any(func(z): return z.element == "fire" and z.radius == 82.0 and is_equal_approx(z.power, 1.35) and is_equal_approx(z.life, 2.6)), "v8.1 极寒焚天在爆心留下强化火海")
	a.board = charge
	a.plan = charge.compile_plan()
	a.skill_energy = 0.0
	a.player_armor = 0.0
	a.damage_enemy(0, 1.0, a.enemies[0].p, "proj", 1, 0.0, a.plan)
	check(is_equal_approx(a.skill_energy, 0.45) and is_equal_approx(a.player_armor, 4.0), "v8.1 永动超频穿甲回复受上限限制")
	t.board = cat
	t.plan = cat.compile_plan()
	t.set_target_count(2)
	for j in 2:
		t.strike(j, t.targets[j], Vector2.RIGHT, 50.0, false, 0, t.plan)
		check(is_equal_approx(t.hp[j], t.MAX_HP - 59.0) and is_equal_approx(t.target_effects[j].ailments.vuln.life, 2.5), "v8.1 靶场每靶独立触发融爆及易伤")
	check(t.events.zones.size() == 2 and t.events.zones[0].radius == 82.0, "v8.1 靶场强化火海")
	t.board = barrage
	t.plan = barrage.compile_plan()
	t.ammo = 0
	t.start_reload()
	check(is_equal_approx(t.reload_duration, t.plan.reload * 0.75 * 0.85), "v8.1 连环弹幕与永动超频换弹叠乘")

func _v81_dummy_and_mirror(a: Node2D) -> void:
	var center: Vector2 = V57Shop.DUMMY_POS
	a.setup_run(0, 1, 8102)
	a.wave = 3
	a.enter_hub(false, false)
	a.board = _v81_board([V57Roster.STARTER_BLUEPRINTS[2].spec, "寒霜", "灼烧", "引力", "命散", "链雷"])
	a.plan = a.board.compile_plan()
	var shot: Dictionary = a.plan.duplicate()
	shot.frost_level = 3
	shot.burn_boosted = 1
	shot.gravity_level = 3
	shot.status = {"kind": "poison", "strength": 0.1, "seconds": 1.0}
	a.launch(center - Vector2(2, 0), Vector2.RIGHT * 200.0, shot, 50.0)
	a.advance_shots(0.01)
	check(a.dummy_effects.ailments.has_all(["chill", "burn", "vuln", "poison"]) and a.dummy_effects.slow_t > 0.0 and is_equal_approx(a.dummy_effects.ailments.burn.strength, 0.25 * 1.4), "v8.1 沙袋附着冰火、易伤与试制异常")
	check(a.proc_wait.has_all(["dummy_grav", "dummy_shock"]) and a.events.zones.any(func(z): return z.element == "void") and a.events.zones.any(func(z): return z.element == "ice") and a.events.zones.any(func(z): return z.element == "fire" and z.radius == 82.0), "v8.1 沙袋冰区、引力场、极寒焚天")
	check(a.shop_dummy_total > 59.0 and a.sparks.size() >= 5 and not a.pylon_beams.is_empty() and not a.bursts.is_empty() and a.ripples.any(func(r): return r.radius == 76.0), "v8.1 沙袋融爆、溅射、命中火花与链雷反馈")
	check(a.shots.size() == 8 and a.shots.all(func(b): return b.source == -999) and a.shots.filter(func(b): return b.nova_child).size() == 5, "v8.1 命散与风铃同时生成三枚碎片和五枚环爆弹")
	a.advance_shots(0.02)
	check(a.shots.size() == 8 and a.shots.all(func(b): return not a._homing_target(b, 999.0).found and b.p.distance_to(center) > 1.0), "v8.1 沙袋派生弹不回撞、不锁回")
	a.shots.clear()
	a.launch(center, Vector2.RIGHT * 200, {"pierce": 1, "seek": 3}, 6.0)
	a.advance_shots(0.01)
	check(a.shots.size() == 1 and "dummy" in a.shots[0].seen and not a._homing_target(a.shots[0], 999.0).found, "v8.1 三级穿透索敌不会重锁已命中沙袋")
	a.shots.clear()
	a.launch(center, Vector2.ZERO, {"star": true}, 8.0)
	a.shots[0].merge({"center": center, "phase": 0.0, "omega": 1.0, "radius": 10.0})
	var prev_total: float = a.shop_dummy_total
	a.advance_shots(0.01)
	check(a.shop_dummy_total > prev_total and "dummy" in a.shots[0].seen, "v8.1 环绕星命中沙袋")
	prev_total = a.shop_dummy_total
	a.advance_shots(0.01)
	check(is_equal_approx(a.shop_dummy_total, prev_total), "v8.1 同一环绕星不重复命中")
	a.shots.clear()
	a.phase = "shop"
	a.board = _v81_board([V57Roster.STARTER_BLUEPRINTS[2].spec, "寒霜", "灼烧", "命散"], true)
	a.plan = a.board.compile_plan()
	a.dummy_effects.clear()
	a.proc_wait.clear()
	a.pilot = center - Vector2(130, 0)
	a.aim = Vector2.RIGHT
	a.ammo = a.plan.capacity
	a.beam_time = 2.0
	a.sustain_beam(0.016)
	check(not a.beam.contacts.is_empty() and a.proc_wait.get("dummy", 0.0) == 0.45 and a.dummy_effects.get("ailments", {}).has_all(["burn", "chill"]), "v8.1 黑市激光附着元素并触发满蓄命散")
	check(a.shots.size() == 8 and a.shots.all(func(b): return b.source == -999 and b.shard) and a.shots.filter(func(b): return b.nova_child).size() == 5, "v8.1 黑市激光风铃五向环爆继承沙袋来源")
	a.sustain_beam(0.016)
	a.advance_shots(0.016)
	check(a.shots.size() == 8, "v8.1 激光命散和环爆遵守冷却且飞离沙袋")
	a.stop_beam()
	a.phase = "combat"
	a.obstacles.clear()
	a.enemy_shots.clear()
	a.sparks.clear()
	a.ripples.clear()
	var mid := Vector2(480, 360)
	var axis := Vector2(40, 40)
	a.mirrors = [{"a": mid - axis, "b": mid + axis, "n": axis.orthogonal().normalized()}]
	a.spawn_enemy_bullet(mid - Vector2(12, 0), Vector2.RIGHT * 200, 5.0, Color.RED)
	var bullet: Dictionary = a.enemy_shots[0]
	for attempt in 3:
		bullet.p = mid - Vector2(12, 0)
		bullet.v = Vector2.RIGHT * 200
		a.advance_enemy_shots(0.1)
		var expected := Vector2.DOWN if attempt < 2 else Vector2.RIGHT
		check(bullet.v.is_equal_approx(expected * 200) and bullet.get("mirror_bounces", 0) == mini(attempt + 1, 2), "v8.1 敌弹折射方向、速度及两次上限 %d" % attempt)
	check(a.ripples.size() == 2 and a.sparks.size() == 6, "v8.1 每次敌弹折射一圈三火花")

func _v81_warehouses(a: Node2D, t: Node2D) -> void:
	var path := "user://smoke_v81_%d.json" % Time.get_ticks_usec()
	var defaults := V57Forge.default_library()
	check(defaults.size() == 4 and defaults.is_read_only() and defaults.all(func(item): return item.is_default and item.locked and item.spec.is_read_only() and V57Forge.is_entry_usable(item)), "v8.1 默认库四枚独立只读蓝图")
	for item in defaults:
		check(V57Forge.is_default_name(item.name) and V57Forge.delete_blueprint(item.name, path).is_empty() and not FileAccess.file_exists(path), "v8.1 默认蓝图不可删除且不写玩家文件 " + item.name)
	for k in 20:
		var spec := {"name": "星环" if k == 0 else "自制%d" % k, "watts": 6, "steps": [{"op": "blast"}]}
		check(V57Forge.save_blueprint(spec, "", path).ok, "v8.1 保存独立自制芯片 %d" % k)
	var saved := V57Forge.load_library(path)
	t.refresh_blueprints(saved)
	check(saved.size() == 20 and t.default_blueprints.size() == 4 and t.player_blueprints.size() == 20 and t.blueprints.size() == 24 and V57Forge.default_library().size() == 4, "v8.1 玩家 20 枚与默认 4 枚互不占位")
	var modal: CanvasLayer = t.nl_modal
	modal.library_path = path
	modal.open_modal("lab")
	modal.default_tab.pressed.emit()
	var buttons := _v59_buttons(modal.lib_row)
	check(modal.warehouse_room == "default" and buttons.has_all(["查看详情", "装入试射"]) and not buttons.has("删除") and not buttons.has("载入编辑"), "v8.1 默认试制库无删除和编辑")
	modal._delete_item("星环")
	modal._delete_item("星环")
	check(V57Forge.load_library(path).size() == 20, "v8.1 默认页拒绝删除同名玩家作品")
	modal.show_details(modal.default_library[0])
	check("默认试制" in modal.detail_lbl.text, "v8.1 默认蓝图只读报告")
	modal.handle_escape()
	modal.library_tab.pressed.emit()
	check(modal.warehouse_room == "player" and modal._sorted_library_view().size() == 20 and _v59_buttons(modal.lib_row).has_all(["删除", "载入编辑", "装入试射"]), "v8.1 玩家仓库独立操作")
	modal._delete_item("星环")
	modal._delete_item("星环")
	check(V57Forge.load_library(path).size() == 19 and V57Forge.default_library()[0].name == "星环", "v8.1 玩家可删除同名作品而不影响默认库")
	modal.show_default_library()
	t.board = _v81_board([])
	t.plan = t.board.compile_plan()
	modal._load_item(modal.default_library[2], true)
	check(not modal.is_open and t.board.design.get("name") == "风铃", "v8.1 靶场默认蓝图装入试射")
	a.setup_run(0, 1, 8103)
	a.wave = 3
	a.enter_hub(true, false)
	a.nl_modal.library_path = path
	for item in defaults:
		a.credits = 1000
		a.wildcard_cores = 6
		a.open_shop_forge()
		a.nl_modal.show_default_library()
		var cs: Dictionary = a.blueprint_craft_status(item.spec)
		check(cs.ok and a.shop_blueprints.size() == 23 and item.spec in a.shop_blueprints, "v8.1 黑市双库可合成 " + item.name)
		a.nl_modal._load_item(a.nl_modal.default_library[defaults.find(item)], true)
		check(not a.nl_modal.is_open and a.credits == 1000 - cs.price and a.blueprint_craft_status(item.spec).already_owned and item.spec in a.blueprints, "v8.1 默认合成按配方扣费并禁止重复购买 " + item.name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _v81_lab(t: Node2D) -> void:
	t.board = _v81_board(["分裂", "索敌"])
	t.plan = t.board.compile_plan()
	t.reset_lab()
	t.fire()
	var boosted: float = t.shots[0].damage
	t.simulation = true
	t.reset_lab()
	t.fire()
	check(is_equal_approx(boosted, t.shots[0].damage * 1.24) and is_equal_approx(t.shots[0].damage, t.plan.damage), "v8.1 交互靶场吃聚焦裂变，模拟标定保持裸枪倍率")
	t.simulation = false
	t.reset_lab()
	t.set_targets_moving(false)
	for count in [1, 2, 3, 5]:
		t.set_target_count(count)
		t.elapsed += 0.5
		t.patrol_targets()
		check(t.targets.size() == count and t.target_dps.size() == count and t.target_hits.size() == count and t.hp.size() == count and t.proc_wait.size() == count, "v8.1 换靶所有数组同步 %d" % count)
		check(t.targets == t.target_bases and t.targets.all(func(p): return t.FIELD.has_point(p)), "v8.1 固定靶位不巡逻 %d" % count)
		t.apply_damage(count - 1, 7.5)
		t._physics_process(0.016)
		check(is_equal_approx(t.lab_dps, 3.0) and is_equal_approx(t.target_dps[count - 1], 3.0) and (count == 1 or t.target_dps[0] == 0.0), "v8.1 分靶与总 DPS 一致、记录不串靶")
	t.set_target_count(4)
	check(t.target_count == 5, "v8.1 非法人数不改变现有布局")
	for rect in [t.lab_target_count_rect(), t.lab_inf_hp_rect(), t.lab_move_rect()]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = t.get_canvas_transform() * rect.get_center()
		t._input(press)
		check(t.blocked_click, "v8.1 靶机按钮不触发射击")
	check(t.target_count == 1 and t.targets_infinite_hp and t.targets_moving, "v8.1 三个靶机控制按钮生效")
	t.toggle_targets_moving()
	t.apply_damage(0, 500.0)
	t._physics_process(0.016)
	check(t.hp[0] == t.MAX_HP and t.reboot[0] == 0.0 and t.destroyed == 0 and is_equal_approx(t.target_dps[0], 200.0) and is_equal_approx(t.lab_dps, 200.0), "v8.1 无限血不重启仍记录全部伤害")
	t._target_state(0).offset = Vector2(5, 0)
	t.patrol_targets()
	check(t.targets[0] == Vector2(581, 361), "v8.1 静止靶仍受引力偏移")
	t.elapsed += 2.51
	t._physics_process(0.016)
	check(t.lab_dps == 0.0 and t.target_dps[0] == 0.0, "v8.1 总计与分靶伤害同步过期")
	t.toggle_targets_infinite_hp()
	t.apply_damage(0, 100.0)
	check(t.hp[0] == 0.0 and t.reboot[0] > 0.0, "v8.1 关闭无限血恢复正常击破")
	t.board = _v81_board(["引力", "反弹", "分裂", "索敌"], true)
	t.plan = t.board.compile_plan()
	t.reset_lab()
	t.pilot = Vector2(t.FIELD.end.x - 16, 361)
	t.aim = Vector2.RIGHT
	t.ammo = 2
	t.sustain_beam(0.1)
	check(t.ammo == 3 and t.events.zones.any(func(z): return z.element == "void" and is_equal_approx(z.radius, 78.3)), "v8.1 激光反射触发奇点星爆")
	t.vortex_rebound_cd = 0.0
	t.sustain_beam(0.01)
	check(t.ammo == 3, "v8.1 同一个激光反射点不会逐帧重复回弹")
	t.board = _v81_board(["加速", "爆炸"], true)
	t.plan = t.board.compile_plan()
	t.plan.resonances.append({"charge_mult": 0.75})
	for raw in [false, true]:
		t.simulation = raw
		t.reset_lab()
		t.pilot = Vector2(476, 361)
		t.aim = Vector2.RIGHT
		t.proc_wait[0] = 0.45 # 单独核对持续伤害，不叠加满蓄溅射。
		t.beam_time = t.plan.charge * 0.75 - 0.01
		t.sustain_beam(0.01)
		var expected: float = Circuit.beam_dps(t.plan, t.beam_ratio) * t.beam_power * 0.01 * (1.0 if raw else 1.22)
		check(is_equal_approx(t.beam_ratio, 0.75 if raw else 1.0) and not t.beam.contacts.is_empty() and is_equal_approx(t.hp[0], t.MAX_HP - expected), "v8.1 靶场激光伤害与蓄能区分模拟和实射")
	t.simulation = false

func _test_v83_balance_dot_terrains() -> void:
	var a := preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	root.add_child(a)
	a.set_physics_process(false)
	for level in range(1, 6):
		a.setup_run(0, level, 8300 + level)
		if level == 5:
			check(a.diff_wave_ramp(1) == 0.82 and a.credits == 44, "v8.3 深渊起步 82% 和额外 10G")
		elif level == 4:
			check(a.diff_wave_ramp(1) == 0.65 and a.credits == 28, "v8.3 裂变起步 65%")
		for w in range(1, 4):
			for stage in [""] + a.SPECIAL_STAGES.keys():
				a.start_special_wave(w, stage)
				var all: Array = a.spawn_portals + a.pending_spawns + a.enemies
				check(all.all(func(e): return e.kind != "warden" and e.elite != "shielded"),
					"v8.3 全入口护盾门槛 %d/W%d/%s" % [level, w, stage])
				if level == 5 and w < 3:
					check(all.size() >= 7 + w and not a.pending_spawns.is_empty(), "v8.3 深渊增援分批 W%d/%s" % [w, stage])
	a.setup_run(0, 5, 8309)
	a.wave_timer = 12.0
	a.advance_spawns(1.1)
	check(a.enemies.size() == 3 and a.pending_spawns.size() == 5 and a.pending_spawns[-1].elite == "swift",
		"v8.3 深渊首波保留末批急速侦察蜂，同场至多 3 名")
	a.enemies.clear()
	a.advance_spawns(1.1)
	check(a.enemies.size() == 3 and a.pending_spawns.size() == 2 and a.enemies.all(func(e): return e.elite == ""), "v8.3 深渊中批按序补员")
	a.enemies.clear()
	a.advance_spawns(1.1)
	check(a.enemies.size() == 2 and a.enemies.any(func(e): return e.elite == "swift" and e.kind == "scout"), "v8.3 空出名额后末批可正常入场")
	a.setup_run(0, 1, 8310)
	var p := Vector2(640, 380)
	var bases := {"scout":65, "sniper":80, "warden":110, "bastion":135, "courier":90, "commander":720, "boss":2175}
	for kind in bases:
		check(a.make_enemy(kind, p).hp == bases[kind], "v8.3 标准基础血量 " + kind)
	check(a.make_enemy("scout", p, "swift").hp == roundf(65 * 1.62), "v8.3 精英倍率与整数化")
	a.endless_mode = true
	var last := a.campaign_max_waves()
	for n in 18:
		check(a.endless_tier(last + n) == n / 6, "v8.3 无尽分阶 +%d" % n)
	a.wave = last + 5
	var hp := float(a.make_enemy("scout", p).hp)
	var speed := a.eff_enemy_speed_mult()
	var rate := a.eff_enemy_fire_mult()
	var dmg := a.eff_enemy_dmg_mult()
	a.start_wave(last + 6)
	var growth := 1.0 - pow(0.95, 6)
	check(a.endless_tier() == 1 and a.make_enemy("scout", p).hp > hp and a.eff_enemy_speed_mult() > speed
		and a.eff_enemy_fire_mult() > rate and a.eff_enemy_dmg_mult() > dmg, "v8.3 跃迁四维成长")
	check(is_equal_approx(a.eff_enemy_speed_mult(), lerpf(1.0, 1.80, growth) * 1.04)
		and is_equal_approx(a.eff_enemy_fire_mult(), lerpf(1.0, 2.05, growth) * 1.04)
		and is_equal_approx(a.eff_enemy_dmg_mult(), lerpf(1.0, 2.20, growth) + 0.08)
		and is_equal_approx(a._extra_elite_chance(a.wave, 10, 2) * 0.8, 0.08), "v8.3 跃迁在无尽基础曲线上增加倍率与精英率")
	check("深渊跃迁 · 第 1 阶" in a.banner_text, "v8.3 里程碑播报")
	var gold := a.credits
	var extra := 15 if not a.special_stage.is_empty() else 0
	a._spawn_exit_gate()
	a._spawn_exit_gate()
	check(a.credits == gold + extra + 15 and a.milestone_shards == 12, "v8.3 清场奖励独立于奇遇且仅发一次")
	a.start_wave(last + 12)
	gold = a.credits
	extra = 15 if not a.special_stage.is_empty() else 0
	a._spawn_exit_gate()
	check(a.credits == gold + extra + 30 and a.milestone_shards == 36, "v8.3 二阶晶体与金币累加")
	a.build_debrief(false)
	check(a.last_shards_earned == a.TechTree.calc_run_shards({"diff_level":1, "wave":a.wave, "special_clears":a.special_clears}) + 36,
		"v8.3 结算含已发里程碑晶体")
	_v83_dot(a)
	_v83_terrains(a)
	_v83_pity(a)
	a.free()

func _v83_dot(a: Node2D) -> void:
	var p := Vector2(640, 380)
	var events := Circuit.Events.new()
	var expected := {"dot":28.0, "shock":12.0, "slow":8.0, "pull":4.125}
	var previous := INF
	for effect in expected:
		var tick: Array = Circuit.Events.TICKS[effect]
		var dps := float(tick[1]) / float(tick[0])
		check(is_equal_approx(dps, expected[effect]) and dps < previous, "v8.3 场域 DPS " + effect)
		previous = dps
	var rings := []
	var op: Dictionary = V57Roster.starter_blueprints()[0].spec.steps[2]
	var base := 15.0 * float(op.ratio) * int(op.count) * 1.35 / 11.0
	for i in 5:
		Circuit.spawn_burn_zone(rings, 6, p, 15.0 * float(op.ratio), op)
		check(rings.size() == 1 and rings[0].merge_stacks == mini(i + 1, 4)
			and is_equal_approx(rings[0].damage, base * [1.0, 1.6, 2.2, 2.8, 2.8][i]), "v8.3 星环吸收 %d" % (i + 1))
	var ring_dps := base / Circuit.BURN_INTERVAL
	check(ring_dps >= 12.0 and ring_dps <= 15.0 and absf(ring_dps - 8.0 * 0.25 * 1.75 / 0.30) < 1.5, "v8.3 标准单环与持续灼烧同档")
	var fire := {"effect":"dot", "element":"fire", "power":1.0, "radius":90.0, "seconds":3.0}
	for i in 4:
		var weight: float = [1.0, 1.5, 1.75, 1.75][i]
		events.spawn_zone(p + Vector2(i * 36 - 54, 0), fire)
		check(is_equal_approx(events.advance_target({}, p, 0.0, 0.01).damage, 8.4 * weight), "v8.3 火域衰减 %d" % (i + 1))
		for kind in ["burn", "poison"]:
			var afflicted := {}
			for j in i + 1:
				if j > 0:
					events.advance_target(afflicted, Vector2.ZERO, 0.0, 0.30)
				events.inflict(a, afflicted, {"kind":kind, "seconds":3.0, "strength":1.0})
			var hit := events.advance_target(afflicted, Vector2.ZERO, 0.0, 0.01)
			check(afflicted.ailments[kind].stacks.size() == mini(i + 1, 3)
				and is_equal_approx(hit.damage, weight * (8.0 if kind == "burn" else 6.8)), "v8.3 %s 叠层 %d" % [kind, i + 1])
	events.reset()
	var continuous := {}
	for frame in 30:
		events.apply_elements(a, continuous, p, {"burn_level":1})
		events.advance_target(continuous, p, 0.0, 1.0 / 60.0)
		if frame in [0, 13, 14, 27, 28]:
			check(continuous.ailments.burn.stacks.size() == 1 + frame / 14, "v8.3 激光叠层节流 %d 帧" % frame)
	var mixed := {}
	events.inflict(a, mixed, {"kind":"burn", "seconds":0.50, "strength":1.0})
	events.advance_target(mixed, p, 0.0, 0.22)
	events.inflict(a, mixed, {"kind":"burn", "seconds":2.0, "strength":0.4})
	var sum_hit := events.advance_target(mixed, p, 0.0, 0.40)
	check(is_equal_approx(sum_hit.damage, 8.0 * (1.2 + 0.4)) and mixed.ailments.burn.stacks.size() == 1
		and mixed.ailments.burn.strength == 0.4 and is_equal_approx(mixed.ailments.burn.life, 1.6), "v8.3 跨步到期按跳剔除、同步上层状态")
	var target := {}
	for i in 4:
		events.spawn_zone(p + Vector2(0, i * 36 - 54), {"effect":"slow", "element":"ice", "radius":90.0, "seconds":3.0, "power":[0.2, 0.4, 0.1, 0.3][i]})
	var ice := events.advance_target(target, p, 0.0, 0.01)
	check(is_equal_approx(ice.damage, 2.8 * (0.4 + 0.15 + 0.05)) and is_equal_approx(target.slow_mult, 0.6), "v8.3 取最强三域衰减，减速仅取最强")
	events.reset()
	events.spawn_void(p + Vector2(65, 0), 80.0, 2.0, 0.8, true)
	var strongest := events.advance_target({}, p, 0.0, 0.01)
	events.spawn_void(p - Vector2(65, 0), 80.0, 2.0, 0.5, true)
	var dual := events.advance_target({}, p, 0.0, 0.01)
	check(dual.shift.is_equal_approx(strongest.shift) and is_equal_approx(dual.damage, 1.65 * 1.05), "v8.3 双黑洞仅最强牵引")
	events.reset()
	target = {}
	events.inflict(a, target, {"kind":"burn", "seconds":3.0, "strength":0.6})
	events.spawn_zone(p, fire)
	events.spawn_zone(p, {"effect":"slow", "element":"ice", "power":0.4, "radius":60.0, "seconds":3.0})
	events.spawn_void(p, 60.0, 3.0, 0.8, true)
	var first := events.advance_target(target, p, 0.0, 0.01)
	check(is_equal_approx(first.damage, 8.0 * 0.6 + 8.4 + 2.8 * 0.4 + 1.65 * 0.8), "v8.3 异源四路全额相加")
	events.inflict(a, target, {"kind":"poison", "seconds":3.0, "strength":0.5})
	events.spawn_zone(p, {"effect":"shock", "element":"volt", "power":1.0, "radius":60.0, "seconds":3.0})
	var after := events.advance_target(target, p, 0.0, 0.90)
	check(is_equal_approx(after.damage, (8.0 * 0.6 + 8.4 + 6.8 * 0.5) * 3 + (2.8 * 0.4 + 1.65 * 0.8 + 5.4) * 2), "v8.3 六路独立计时与持续跳伤")

func _v83_terrains(a: Node2D) -> void:
	a.setup_run(0, 1, 8320)
	check(a.terrain_name != "" and not ("地形：" in a.banner_text), "v0.92 极简波次播报剔除冗余地形小字")
	var seen := {}
	var previous := int(a.terrain_id)
	var sequence := []
	var bounds: Rect2 = a.FIELD.grow_individual(-30, -26, -30, -26)
	for sample in 100:
		a.build_obstacles(4)
		var id := int(a.terrain_id)
		sequence.append(id)
		check(id >= 0 and id < 10 and id != previous, "v8.3 地形无连抽 %d" % sample)
		previous = id
		if seen.has(id):
			continue
		seen[id] = a.terrain_name
		var valid: bool = not a.obstacles.is_empty() and a.terrain_name == a.TERRAIN_NAMES[id]
		for i in a.obstacles.size():
			var ob: Rect2 = a.obstacles[i]
			valid = valid and bounds.encloses(ob) and ob.has_area() and a.FIELD.grow(-68).encloses(ob)
			for pos in [Vector2(210, 360), a.pilot]:
				valid = valid and pos.distance_to(pos.clamp(ob.position, ob.end)) >= 56.0
			for j in i:
				var other: Rect2 = a.obstacles[j]
				var gap := (ob.position - other.end).max(other.position - ob.end).max(Vector2.ZERO)
				# 零间距为同一组拼接墙体，其余间隙至少 68px。
				valid = valid and (gap.is_zero_approx() or gap.length() >= (72.0 if id == 8 else 68.0))
		check(valid, "v8.3 边界、出生点与安全通道 " + a.terrain_name)
		var path: PackedVector2Array = a._detour_path(Vector2(1160, 380))
		var reachable := not path.is_empty() and path[-1].distance_to(a.pilot) < 6.0
		for waypoint in path:
			for ob in a.obstacles:
				reachable = reachable and waypoint.distance_to(waypoint.clamp(ob.position, ob.end)) >= 29.0
		check(reachable, "v8.3 精英堡垒能绕掩体到出生区 " + a.terrain_name)
		if id == 2:
			check(a.mirrors.size() == 4 and a.mirrors.all(func(m): return is_equal_approx(absf(m.n.x), absf(m.n.y))), "v8.3 斜廊额外两面 45° 镜")
	check(seen.size() == 10, "v8.3 十个地形均可抽到")
	a.setup_run(0, 1, 8320)
	var repeat := []
	for i in sequence.size():
		a.build_obstacles(4)
		repeat.append(a.terrain_id)
	check(sequence == repeat, "v8.3 种子重放地形序列")
	a.start_special_wave(2, "mirror_labyrinth")
	check(a.obstacles.size() == 2 and a.mirrors.size() == 6 and a.terrain_name == "", "v8.3 迷宫独立布局")
	a.start_wave(7)
	check(a.obstacles.size() == 4 and a.mirrors.size() == 2 and a.terrain_name == "", "v8.3 首领独立布局")
	# 一枚敌弹命中液氮桶时，未推进的弹丸可被同步清除；幸存者只前进一次。
	a.obstacles.clear()
	a.mirrors.clear()
	var pos := Vector2(600, 300)
	a.props = [a._make_prop("barrel_cryo", pos, 0)]
	a.spawn_enemy_bullet(pos, Vector2.ZERO, 10.0, Color.RED)
	a.spawn_enemy_bullet(pos, Vector2.ZERO, 999.0, Color.RED)
	a.spawn_enemy_bullet(pos + Vector2(200, 0), Vector2.RIGHT * 100, 10.0, Color.RED)
	a.advance_enemy_shots(0.01)
	check(a.enemy_shots.size() == 1 and a.enemy_shots[0].p == Vector2(801, 300), "v8.3 液氮清弹不越界或重复推进")

func _v83_pity(a: Node2D) -> void:
	a.setup_run(0, 1, 8330)
	for w in [1, 2]:
		a.start_wave(w)
		a._spawn_exit_gate()
		a.enter_exit_gate()
		if w == 1:
			for i in a.reward_choices.size():
				if a.reward_choices[i].kind != "flight_pack":
					a.claim_reward(i)
					break
			check(a.build_pity_waves == 1, "v8.3 清场与领奖只计一次")
	var packs: Array = a.reward_choices.filter(func(c): return c.get("pity_guaranteed", false))
	check(a.build_pity_waves == 2 and a.reward_choices.size() == 3 and packs.size() == 1
		and packs[0].kind == "flight_pack" and "✦ 保底共振" in packs[0].subtitle
		and "重弹" in packs[0].parts and a.board.owned["重弹"] == 0, "v8.3 零库存预演加速+重弹，第二波保底共振")
	if not packs.is_empty():
		a.claim_reward(a.reward_choices.find(packs[0]))
		check(a.build_pity_waves == 0 and a.board.would_trigger_new_resonance(false, 2, "重弹") != "", "v8.3 领取共振包重置保底")
	a.start_wave(3)
	a.build_pity_waves = 1
	a.pickups = [{"type":"part", "kind":"灼烧"}]
	a._spawn_exit_gate()
	a.enter_exit_gate()
	check(a.build_pity_waves == 0, "v8.3 离场回收核心重置保底")
	a.build_pity_waves = 2
	a.shop_stock[0] = {"kind":"flight_part", "name":"穿甲", "part":"穿甲", "price":1, "sold":false, "pos":a.pilot}
	check(a.buy_shop_item(0) and a.build_pity_waves == 0, "v8.3 商店获得核心重置保底")
	a.build_pity_waves = 2
	a.board.owned["重弹"] = 3
	check(a.grant_module_or_gold("重弹").converted and a.build_pity_waves == 2, "v8.3 满配折金不清保底")
	var bare := Circuit.new()
	bare.grid.fill("")
	bare.grid[0] = "枪械"
	for w in [2, 4, 7]:
		var cards := V57Roster.build_rewards(bare, a.rng, w, false, 7, true)
		var pack: Dictionary = cards[0]
		var tier := int(Circuit.MODULE_TIER[pack.parts[0]])
		check(cards.size() == 3 and pack.pity_guaranteed and "✦ 保底核心" in pack.subtitle
			and tier <= V57Roster.max_module_tier_for_wave(w) and (w < 4 or tier >= 2)
			and (w != 4 or cards.any(func(c): return c.kind == "wildcard_core")), "v8.3 无可触发共振时按阶保底并保留万能核心 W%d" % w)
	for part in Circuit.FLIGHT_PARTS:
		bare.owned[part] = Circuit.module_collect_cap(part)
	var full_pack: Dictionary = V57Roster.build_rewards(bare, a.rng, 7, false, 7, true)[0]
	check(full_pack.get("pity_guaranteed", false) and "折现" in full_pack.subtitle
		and V57Roster.reward_cap_notice(bare, [], full_pack).gold > 0, "v8.3 满配核心包明确标注折现")
	a.setup_run(0, 1, 8331)
	check(a.build_pity_waves == 0 and a.milestone_shards == 0, "v8.3 新局重置保底与里程碑")
	# v0.84 / v0.90 三核心铁三角平衡 + 泰坦上限5扣30上限 + 血契固定左下10% + 冰火W2掉落 + 信标总量随机防赖皮 + 三栏机制手册
	var cb := Circuit.new(0, 0)
	cb.clear_layer(false); cb.clear_layer(true)
	cb.core = 0; var p_std := cb.compile_plan()
	cb.core = 1; var p_hv := cb.compile_plan()
	cb.core = 2; var p_lt := cb.compile_plan()
	check(cb.WATTS == [18, 24, 14] and p_hv.damage > p_std.damage and p_std.damage > p_lt.damage
		and p_hv.interval > p_std.interval and p_std.interval > p_lt.interval
		and p_hv.reload > p_std.reload and p_std.reload > p_lt.reload
		and (p_hv.damage / p_hv.interval) < (p_std.damage / p_std.interval)
		and (p_lt.damage / p_lt.interval) > (p_std.damage / p_std.interval), "v0.90 枪械三核心铁三角：增压裸爆发低于标准（换+6W上限），轻量高频持续反超")
	var cb_l := Circuit.new(1, 1)
	cb_l.clear_layer(false); cb_l.clear_layer(true)
	cb_l.core = 0; var lp_std := cb_l.compile_plan()
	cb_l.core = 1; var lp_hv := cb_l.compile_plan()
	cb_l.core = 2; var lp_lt := cb_l.compile_plan()
	check(lp_lt.dps > lp_std.dps and lp_std.dps > lp_hv.dps
		and lp_hv.charge > lp_std.charge and lp_std.charge > lp_lt.charge, "v0.90 激光响应三核心平衡：轻量快蓄高裸DPS，增压慢蓄低裸DPS换+6W大回路")

	# 冰火模块（寒霜/灼烧）第 2 回合起才掉落与进池
	var w1_board := Circuit.new(0, 0)
	for part in Circuit.FLIGHT_PARTS:
		w1_board.owned[part] = 0
	var w1_drop := V57Roster.module_pool(w1_board, Circuit.FLIGHT_PARTS, 1, V57Roster.ModuleSource.DROP, 1)
	var w1_rew := V57Roster.module_pool(w1_board, Circuit.FLIGHT_PARTS, 1, V57Roster.ModuleSource.REWARD, 1)
	var w1_shop := V57Roster.module_pool(w1_board, Circuit.FLIGHT_PARTS, 1, V57Roster.ModuleSource.SHOP, 1)
	var w2_drop := V57Roster.module_pool(w1_board, Circuit.FLIGHT_PARTS, 1, V57Roster.ModuleSource.DROP, 2)
	check(not ("寒霜" in w1_drop) and not ("灼烧" in w1_drop) and not ("寒霜" in w1_rew) and not ("灼烧" in w1_rew)
		and not ("寒霜" in w1_shop) and not ("灼烧" in w1_shop)
		and ("寒霜" in w2_drop) and ("灼烧" in w2_drop), "v8.4 寒霜与灼烧严格从第 2 回合起掉落与进商店/战利品池")

	# 泰坦血怒上限 5 层，每枚扣 30 最大生命上限
	a.setup_run(0, 1, 8401)
	a.player_max_hp = 200.0
	a.player_hp = 200.0
	a.enter_shop()
	a.credits = 9999
	for tk in 5:
		var t_it := V57Roster.titan_reactor()
		t_it.name = t_it.title; t_it.tag = t_it.rarity; t_it.price = 10; t_it.pos = a.pilot; t_it.sold = false
		a.shop_stock = [t_it]
		check(a.buy_shop_item(0) and a.titan_stack_count() == tk + 1 and is_equal_approx(a.player_max_hp, 200.0 - 30.0 * float(tk + 1)), "v8.4 泰坦血怒第 %d 层扣 30 最大生命上限" % (tk + 1))
	var t_extra := V57Roster.titan_reactor()
	t_extra.name = t_extra.title; t_extra.tag = t_extra.rarity; t_extra.price = 10; t_extra.pos = a.pilot; t_extra.sold = false
	a.shop_stock = [t_extra]
	check(not a.buy_shop_item(0) and a.titan_stack_count() == 5, "v8.4 泰坦血怒达到 5 层上限后拒绝继续购买")
	var rew_capped := V57Roster.build_rewards(a.board, a.rng, 5, false, 7, false, 5, 200.0)
	check(not rew_capped.any(func(c): return c.kind == "hp_to_dmg"), "v8.4 满 5 层泰坦血怒后战利品池不再刷新")

	# 黑市血契固定左下角摊位（ITEM_SPOTS[3]）且 10% 低概率刷新，否则正常售卖
	var pact_rng := RandomNumberGenerator.new()
	pact_rng.seed = 8402
	var pact_hits := 0
	var wrong_slot := false
	for sample in 1000:
		var st_s := V57Shop.build_stock(a.board, pact_rng, 3, false, 7, 0, 100.0)
		for si in st_s.size():
			if String(st_s[si].kind) == "blood_pact":
				if si != 3 or Vector2(st_s[si].pos) != V57Shop.ITEM_SPOTS[3]:
					wrong_slot = true
				pact_hits += 1
	check(not wrong_slot and pact_hits >= 65 and pact_hits <= 135, "v8.4 黑市血契固定左下角摊位且实测约 10%% 概率刷新（%d/1000）" % pact_hits)

	# 战斗信标总次数上限 + 站圈占点（2s 累计）
	a.setup_run(0, 1, 8403)
	a.start_wave(2)
	check(a.sector_event.kind == "bounty_beacon" and int(a.sector_event.triggers_left) == 3
		and is_equal_approx(float(a.sector_event.capture_req), 2.0), "v0.92 常规波信用信标上限 3 次且需 2.0s 占点")
	a.pickups.clear()
	for _step in 3:
		a.pilot = Vector2(a.sector_event.p)
		a.advance_sector_event(2.05)
	check(a.sector_event.is_empty() and a.pickups.size() == 3, "v8.4 信用信标产满 3 次后自动下线，彻底杜绝无限刷钱")
	a.start_wave(6)
	a.setup_sector_event(6)
	check(a.sector_event.kind == "bounty_beacon" and int(a.sector_event.triggers_left) == 4, "v8.4 指挥官波次信用信标上限 4 次")

	# v0.92 三栏玩家机制手册（8 大一级分类，含带立绘机师图鉴 + 敌机与 7 大首领图鉴）
	const V84Handbook = preload("res://scripts/handbook.gd")
	check(V84Handbook.CATEGORIES.size() == 8, "v0.92 三栏机制手册扩展至 8 大分类（含机师与敌机图鉴）")
	var has_internal_jargon := false
	var has_three_cores := false
	for cat in V84Handbook.CATEGORIES:
		for tp in cat.topics:
			var dump := String(tp.title) + String(tp.summary) + String(tp.tip) + str(tp.points)
			if "防卡手" in dump or "45/70/90" in dump or "微虚拟机" in dump:
				has_internal_jargon = true
			if "三种核心模式" in String(tp.title):
				has_three_cores = true
	check(not has_internal_jargon and has_three_cores, "v8.4 手册剔除 5.5 与内部术语，且详述枪械三种核心模式")
	a.settings_open = false
	a.settings_page = 0
	a.handbook_cat = 0
	a.handbook_topic = 0
	_v53_key(a, KEY_ESCAPE)
	check(a.settings_open and a.settings_page == 0, "v8.4 局内按 Esc 打开暂停菜单")
	check(not a.settings_menu_btn(1).intersects(a.settings_handbook_btn()), "v8.4 偏好设置与机制手册按钮左右并列零重叠")
	_v53_click(a, a.settings_handbook_btn().get_center())
	check(a.settings_open and a.settings_page == 2, "v8.4 局内点击机制手册进入三栏手册页")
	_v53_click(a, V84Handbook.cat_rect(a.settings_handbook_stage(), 2).get_center())
	check(a.handbook_cat == 2 and a.handbook_topic == 0, "v8.4 局内手册点击一级目录切换至「武器改装」")
	_v53_click(a, V84Handbook.topic_rect(a.settings_handbook_stage(), 2, 1).get_center())
	check(a.handbook_topic == 1, "v8.4 局内手册点击二级目录切换具体条目")
	_v53_key(a, KEY_DOWN)
	check(a.handbook_topic == 2, "v8.4 局内手册下方向键切换下一二级条目")
	_v53_key(a, KEY_RIGHT)
	check(a.handbook_cat == 3 and a.handbook_topic == 0, "v8.4 局内手册右方向键切换下一一级目录")
	_v53_key(a, KEY_ESCAPE)
	check(a.settings_open and a.settings_page == 0, "v8.4 局内机制手册按 Esc 返回暂停菜单")
	_v53_key(a, KEY_ESCAPE)
	check(not a.settings_open, "v8.4 暂停菜单按 Esc 关闭")
	var hg: Node2D = preload("res://scenes/main.tscn").instantiate()
	hg.profile_path = "user://v84_handbook_test.json"
	root.add_child(hg)
	hg.set_process(false)
	hg.settings_open = true
	check(hg.SETTINGS_TABS.size() == 5 and hg.SETTINGS_NAV_RECT.encloses(hg.settings_tab_rect(4)) and not hg.settings_tab_rect(4).intersects(hg.settings_item_rect("studio")), "v8.4 主设置新增第 5 栏机制手册且与试听台零重叠")
	_v53_click(hg, hg.settings_tab_rect(4).get_center())
	check(hg.settings_tab == 4, "v8.4 主设置点击切至第 5 栏机制手册")
	_v53_click(hg, V84Handbook.cat_rect(hg.SETTINGS_STAGE_RECT, 3).get_center())
	check(hg.handbook_cat == 3 and hg.handbook_topic == 0, "v8.4 主设置机制手册点击一级目录切换至「持续伤害」")
	_v53_click(hg, V84Handbook.topic_rect(hg.SETTINGS_STAGE_RECT, 3, 3).get_center())
	check(hg.handbook_topic == 3, "v8.4 主设置机制手册点击二级目录切换至「试制星环专属叠加」")
	_v53_key(hg, KEY_UP)
	check(hg.handbook_topic == 2, "v8.4 主设置机制手册上方向键切至上一二级条目")
	_v53_key(hg, KEY_ESCAPE)
	check(not hg.settings_open, "v8.4 主设置机制手册按 Esc 关闭设置")
	_v53_click(hg, hg.handbook_btn().get_center())
	check(hg.settings_open and hg.settings_tab == 4, "v8.4.1 主界面顶栏点击「机制介绍」直达三栏机制手册")
	_v53_key(hg, KEY_ESCAPE)
	_v53_click(hg, hg.title_btn(2).get_center())
	check(hg.settings_open and hg.settings_tab == 0, "v8.4.1 关闭直达手册后点「游戏设置」正常落回设置首栏")
	hg.queue_free()

	# v8.4.1 进场哒哒哒异常音效修复：敌机贴身蹭炸药桶静默磨损 + 敌机出生点避开道具
	a.start_wave(1)
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a.props = [a._make_prop("barrel_tnt", Vector2(760.0, 360.0), 0)]
	var tnt_e: Dictionary = a.make_enemy("scout", Vector2(764.0, 360.0))
	tnt_e.fire_cd = 99.0
	a.enemies = [tnt_e]
	var sfx_before := int(a.sfx.play_count)
	for _fr in 12:
		a.advance_enemies(0.05)
	check(float(a.props[0].hp) < float(a.props[0].max_hp) and int(a.sfx.play_count) == sfx_before, "v8.4.1 敌机擦碰炸药桶静默磨损不刷屏哒哒音效")
	var far_ok := true
	for _sp in 24:
		var cand: Vector2 = a.free_spawn_pos(640.0, 900.0, 22.0)
		if cand.distance_to(Vector2(a.props[0].p)) < 22.0 + float(a.props[0].radius) + 27.5:
			far_ok = false
			break
	check(far_ok, "v8.4.1 free_spawn_pos 采样自动避开场上道具，防止进场重合")

func _test_v81_milestone() -> void:
	_v81_dual_beams()
	var a: Node2D = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	var t: Node2D = preload("res://scenes/lab.tscn").instantiate()
	root.add_child(a)
	root.add_child(t)
	a.set_physics_process(false)
	t.set_physics_process(false)
	a.setup_run(0, 1, 8101)
	_v81_resonances(a, t)
	_v81_dummy_and_mirror(a)
	_v81_lab(t)
	_v81_warehouses(a, t)
	# UI 布局与交互验收：左下固定技能栏零重叠 + 双台间单一焦点 + 羁绊图鉴双页点击切换
	const V81Shop = preload("res://scripts/shop_room.gd")
	const V81Panel = preload("res://scripts/panel.gd")
	var skr: Rect2 = a.skill_hud_rect()
	check(skr.position.x < 100.0 and not skr.intersects(V81Shop.FORGE_STATION_RECT) and not skr.intersects(V81Shop.FOCUS_CARD_RECT), "v8.1 主动技条保持左下角且与制作台及底栏零重叠")
	var mid_near: Dictionary = V81Shop.nearest_interactable(Vector2(284, 396), [], 15, true, [], true)
	check(String(mid_near.get("kind", "")) in ["workbench", "forge_station"], "v8.1 站立于双台之间仅解算单一最近交互焦点")
	a.res_guide_open = true
	a.res_guide_page = 0
	_v53_click(a, V81Panel.RES_CODEX_TAB_2.get_center())
	check(a.res_guide_open and a.res_guide_page == 1, "v8.1 点击高阶羁绊页签切换至第 2 页")
	_v53_click(a, V81Panel.RES_CODEX_TAB_1.get_center())
	check(a.res_guide_open and a.res_guide_page == 0, "v8.1 点击基础羁绊页签切回第 1 页")
	a.res_guide_open = false
	# v8.2 专项回归：技能弹禁特效只吃数值加成 + 引力黑洞智能合并/上限2座/事件视界防抖/Boss抗性 + 敌方伤害提升
	a.setup_run(2, 1, 8201)
	a.board = _v81_board(["寒霜", "灼烧", "引力", "爆炸", "链雷", "命散", "反弹"])
	a.plan = a.board.compile_plan()
	a.start_wave(1)
	a.obstacles.clear(); a.props.clear()
	var sk_e1: Dictionary = a.make_enemy("boss", a.pilot + Vector2(90, 0))
	var sk_e2: Dictionary = a.make_enemy("boss", a.pilot + Vector2(150, 75))
	a.enemies = [sk_e1, sk_e2]
	a.bursts.clear(); a.pylon_beams.clear(); a.events.reset()
	a.skill_energy = 2.0
	check(a.trigger_skill(), "v8.2 满特效配装下释放绯刃主动技")
	for _sk in 8:
		a.advance_shots(0.02)
	check(sk_e1.hp < sk_e1.max_hp and sk_e1.get("ailments", {}).is_empty() and a.bursts.is_empty() and a.pylon_beams.is_empty() and a.events.zones.is_empty(), "v8.2 技能斩击与技能弹丸不触发冰/火/引力/爆炸/链雷/命散等任何模块特效")
	t.select_character(0)
	t.board = _v81_board(["寒霜", "灼烧", "引力", "爆炸", "链雷"])
	t.plan = t.board.compile_plan()
	t.reset_lab()
	t.set_target_count(2)
	t.skill_energy = 2.0
	t.aim = t.pilot.direction_to(t.targets[0])
	t.trigger_skill()
	check(t.shots.all(func(b): return b.damage_src == "skill" and b.blast == 0 and b.chain_lightning == 0), "v8.2 靶场技能弹丸同样零特效标记")
	# 引力黑洞优化：重叠吞并叠层、同屏最多2座不挤出火海/冰域、事件视界防抖、Boss 0.28x 抗拉
	a.events.reset()
	a.events.spawn_zone(Vector2(200, 200), {"element": "fire", "effect": "dot", "radius": 70.0, "seconds": 3.0, "power": 1.1})
	var ev_e1: Dictionary = a.make_enemy("scout", Vector2(400, 300))
	var ev_e2: Dictionary = a.make_enemy("scout", Vector2(450, 300))
	var ev_boss: Dictionary = a.make_enemy("boss", Vector2(450, 300))
	a.enemies = [ev_e1, ev_e2]
	var gspec := {"gravity_level": 2, "gravity_boosted": 0}
	a.events.apply_elements(a, ev_e1, Vector2(380, 300), gspec, a._gravity_anchor(ev_e1))
	check(a.events.zones.filter(func(z): return z.element == "void").size() == 1 and a.events.zones[-1].p.x > 405.0, "v8.2 引力黑洞锚定敌群质心而非碰撞边缘")
	a.events.advance(a, 0.40)
	a.events.apply_elements(a, ev_e2, Vector2(440, 300), gspec, a._gravity_anchor(ev_e2))
	var vzs: Array = a.events.zones.filter(func(z): return z.element == "void")
	check(vzs.size() == 1 and int(vzs[0].stacks) == 2 and float(vzs[0].radius) > 68.0 and float(vzs[0].life) <= 2.6, "v8.2 重叠引力黑洞冷却后自动吞并叠层并扩大半径")
	a.events.void_wait = 0.0
	a.events.spawn_void(Vector2(800, 300), 68.0, 1.5, 1.0, false)
	a.events.void_wait = 0.0
	a.events.spawn_void(Vector2(1000, 500), 68.0, 2.0, 1.0, false)
	check(a.events.zones.filter(func(z): return z.element == "void").size() == Circuit.MAX_VOID_ZONES and a.events.zones.any(func(z): return z.element == "fire"), "v8.2 同屏引力黑洞严格上限 2 座且绝不挤出火海/冰域")
	var pull_sc: Vector2 = a.events.advance_target(ev_e2, vzs[0].p + Vector2(50, 0), 19.0, 0.1).shift
	var pull_bs: Vector2 = a.events.advance_target(ev_boss, vzs[0].p + Vector2(50, 0), 46.0, 0.1).shift
	var pull_core: Vector2 = a.events.advance_target(ev_e2, vzs[0].p + Vector2(8, 0), 19.0, 0.1).shift
	check(pull_sc.length() > pull_bs.length() * 3.0 and pull_core.is_zero_approx(), "v8.2 Boss 具备重型抗拉且事件视界 14px 内平滑防抖")
	# 敌方伤害上调校验
	a.start_wave(1)
	a.enemy_shots.clear()
	var sc_u: Dictionary = a.make_enemy("scout", Vector2(600, 360))
	sc_u.fire_cd = 0.0
	a.enemies = [sc_u]
	a.advance_enemies(0.02)
	check(not a.enemy_shots.is_empty() and is_equal_approx(float(a.enemy_shots[0].dmg), 12.0), "v8.2 侦察蜂基础弹伤适度上调至 12")
	t.queue_free()
	a.queue_free()
	await process_frame

func _test_v80_milestone() -> void:
	const Shop = preload("res://scripts/shop_room.gd")
	const Roster = preload("res://scripts/roster.gd")
	const NlForge = preload("res://scripts/nl_forge.gd")
	const Display = preload("res://scripts/instruments.gd")

	# 1) 黑市对称居中对齐 + 实体试制制作台精灵 + 严禁黑市货架售卖试制蓝图
	check(is_equal_approx(Shop.MERCHANT_POS.x, 653.0) and is_equal_approx(Shop.FOCUS_CARD_RECT.get_center().x, 653.0), "v8.0 黑市商人与底部焦点卡严格居中对齐 cx=653")
	for spots in [Shop.HUB_LOOT_SPOTS, Shop.SHOP_LOOT_SPOTS]:
		check(is_equal_approx(spots[1].x, 653.0) and is_equal_approx(spots[1].x - spots[0].x, spots[2].x - spots[1].x), "v8.0 三联掉落舱居中对称对齐")
	check(is_equal_approx(Shop.ITEM_SPOTS[1].x, 653.0) and is_equal_approx(Shop.ITEM_SPOTS[4].x, 653.0) and is_equal_approx(Shop.ITEM_SPOTS[1].x - Shop.ITEM_SPOTS[0].x, Shop.ITEM_SPOTS[2].x - Shop.ITEM_SPOTS[1].x) and is_equal_approx(Shop.ITEM_SPOTS[4].x - Shop.ITEM_SPOTS[3].x, Shop.REFRESH_POS.x - Shop.ITEM_SPOTS[4].x), "v8.0 黑市 3x2 商品与刷新座严格居中对称")
	check(Roster.get_forge_station_sprite() != null, "v8.0 试制制作台专属 2D 全息晶簇立绘资源加载正常")

	# 2) 万能核心上限 6 溢出折现 + 1:1 灵活抵扣任意缺失模块 + AI 购买条件校验
	var a: Node2D = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	root.add_child(a)
	a.set_physics_process(false)
	a.setup_run(0, 1, 8001)
	a.wave = 3
	a.enter_hub(true, false)
	a.credits = 200
	a.wildcard_cores = 5
	var wc1: Dictionary = a.grant_wildcard_or_gold(2, a.pilot, false)
	check(a.wildcard_cores == NlForge.WILDCARD_CORE_CAP and wc1.added == 1 and wc1.overflow == 1 and wc1.gold == NlForge.WILDCARD_OVERFLOW_GOLD and a.credits == 200 + NlForge.WILDCARD_OVERFLOW_GOLD, "v8.0 万能核心上限 6，超出部分自动折现 +28G")
	# 缺普通模块时，多余万能核心 1:1 抵扣缺件完成合成
	var frost_spec: Dictionary = Roster.STARTER_BLUEPRINTS[1].spec.duplicate(true) # 需穿甲×1 + 1万能核心
	var frost_bal := NlForge.evaluate_balance(frost_spec, 3)
	frost_spec.watts = frost_bal.watts
	a.board.owned["穿甲"] = 0
	a.wildcard_cores = 2
	a.credits = 500
	var cs_sub: Dictionary = a.blueprint_craft_status(frost_spec, 3)
	check(cs_sub.ok and cs_sub.wildcards_unique == 1 and cs_sub.wildcards_for_mods == 1 and cs_sub.wildcards_total == 2, "v8.0 多余万能核心自动 1:1 抵扣缺失模块「穿甲」")
	check(a.purchase_custom_blueprint(frost_spec, frost_bal.price) and a.wildcard_cores == 0 and a.blueprints.size() == 1, "v8.0 扣抵万能核心成功合成试制芯片")
	# 黑市拒绝蓝图商品 + AI 购买条件校验拦截超上限配方
	a.shop_stock = [{"id":"bad_bp","kind":"blueprint","name":"非法","price":10,"sold":false,"pos":Shop.ITEM_SPOTS[4],"spec":frost_spec}]
	check(not a.buy_shop_item(0), "v8.0 黑市货架拒绝任何蓝图商品直购")
	var bad_audit := NlForge.audit_purchase_conditions({"modules":{}, "wildcards":7, "price":50}, 10, 3)
	check(not bad_audit.ok and "6" in String(bad_audit.reason), "v8.0 AI 购买条件校验拦截超出 6 枚万能核心上限的不可达配方")
	var std_burn := NlForge.crafting_recipe({"name":"灼烧试验","watts":6,"steps":[{"op":"status","kind":"burn","seconds":2.0,"strength":0.3},{"op":"status","kind":"chill","seconds":2.0,"strength":0.3},{"op":"zone","element":"void","effect":"pull","trigger":"end","radius":68,"seconds":1.2,"power":0.8}]}, 3)
	check(std_burn.modules.get("灼烧", 0) == 1 and std_burn.modules.get("寒霜", 0) == 1 and std_burn.modules.get("引力", 0) == 1 and std_burn.wildcards == 0, "v8.0 灼烧/寒霜/引力词条精准映射至新基础模块且不消耗万能核心")

	# 3) 安全屋试放主动技 + 制作台按可购买程度智能排序
	a.setup_run(1, 1, 8002) # 星织·棱镜
	a.wave = 3
	a.enter_hub(true, false)
	a.skill_energy = 4.0
	a.pilot = Vector2(260, 220)
	a.aim = a.pilot.direction_to(Shop.DUMMY_POS)
	check(a.trigger_skill() and a.pylons.size() == 1, "v8.0 整备/黑市安全屋可释放星织折光塔主动技")
	var modal: CanvasLayer = a.nl_modal
	modal.saved_library = [
		{"audit_status": "unaudited", "spec": {"name": "未审草稿", "watts": 6, "steps": [{"op": "blast"}]}},
		{"audit_status": "approved", "spec": Roster.STARTER_BLUEPRINTS[2].spec.duplicate(true)},
		{"audit_status": "approved", "spec": {"name": "极简爆弹", "watts": 6, "steps": [{"op": "blast"}]}}
	]
	a.board.owned["爆炸"] = 1
	a.credits = 500
	a.wildcard_cores = 0
	modal.mode = "shop"
	var sorted_lib: Array = modal._sorted_library_view()
	check(String(sorted_lib[0].spec.name) == "极简爆弹" and String(sorted_lib[-1].spec.name) == "未审草稿", "v8.0 黑市制作台列表按距可购买程度智能排序（可立即购买居首，未审草稿置底）")

	# 4) 2/3 反弹通用增伤 + 星环灼烧吃全倍率加成
	check(is_equal_approx(Circuit.ricochet_base_damage_mult(1), 1.0) and is_equal_approx(Circuit.ricochet_base_damage_mult(2), 1.10) and is_equal_approx(Circuit.ricochet_base_damage_mult(3), 1.20), "v8.0 反弹 ×2/+10%、×3/+20% 通用增伤")
	a.setup_run(0, 1, 8003)
	a.board.clear_layer(false)
	a.board.clear_layer(true)
	a.board.owned["反弹"] = 3
	a.board.equip(false, 1, "反弹")
	a.board.equip(false, 2, "反弹")
	a.board.install(3, Roster.CUSTOM_BLUEPRINTS[1].spec) # 星环
	a.plan = a.board.compile_plan()
	a.phase = "combat"
	a.damage_mult = 2.0
	a.in_overcharge_zone = false
	a.enemies.clear(); a.props.clear(); a.obstacles.clear(); a.shots.clear()
	a.cooldown = 0.0; a.ammo = a.plan.capacity
	a.fire()
	var base_b_dmg: float = float(a.shots[0].damage)
	a.end_shot(0)
	check(a.shots.size() == 1 and a.shots[0].get("burn_zone", false), "v8.0 星环实弹末端生成燃烧区")
	var dmg_2x: float = float(a.shots[0].damage)
	check(dmg_2x > base_b_dmg * 0.30 * 5.0 * 1.35 / 11.0 * 1.05, "v8.0 星环灼烧完整继承 2× 角色倍率与反弹 ×2 通用 1.10× 增伤")
	a.shots.clear()
	a.damage_mult = 1.0
	a.cooldown = 0.0; a.ammo = a.plan.capacity
	a.fire()
	a.end_shot(0)
	var dmg_1x: float = float(a.shots[0].damage)
	check(is_equal_approx(dmg_2x / dmg_1x, (2.0 + 0.08) / (1.0 + 0.08)), "v8.0 星环灼烧与角色倍率成严格正比")

	# 5) 4 枚新基础效果模块（寒霜/灼烧/汲取/引力）+ 4 组非纯增伤机制羁绊
	var rb := Circuit.new(0, 0)
	rb.unlimited = true
	rb.clear_layer(false); rb.clear_layer(true)
	rb.equip(false, 1, "寒霜"); rb.equip(false, 2, "链雷")
	check(rb.compile_plan().resonances.any(func(r): return r.id == "cryo_arc"), "v8.0 寒霜+链雷激活「超导冻雷」机制羁绊")
	rb.clear_layer(false); rb.equip(false, 1, "引力"); rb.equip(false, 2, "反弹")
	check(rb.compile_plan().resonances.any(func(r): return r.id == "vortex_rebound"), "v8.0 引力+反弹激活「折射奇点」机制羁绊")
	rb.clear_layer(false); rb.equip(false, 1, "灼烧"); rb.equip(false, 2, "爆炸")
	check(rb.compile_plan().resonances.any(func(r): return r.id == "scorch_earth"), "v8.0 灼烧+爆炸激活「焦土余烬」机制羁绊")
	rb.clear_layer(false); rb.equip(false, 1, "汲取"); rb.equip(false, 2, "穿甲")
	check(rb.compile_plan().resonances.any(func(r): return r.id == "siphon_overcharge"), "v8.0 汲取+穿甲激活「虹吸超频」机制羁绊")
	# 实战验证超导冻雷触发麻痹冻晕
	a.board = Circuit.new(0, 0); a.board.unlimited = true
	a.board.clear_layer(false); a.board.clear_layer(true)
	a.board.equip(false, 1, "寒霜"); a.board.equip(false, 2, "链雷")
	a.plan = a.board.compile_plan()
	a.enemies = [a.make_enemy("bastion", Vector2(460, 360)), a.make_enemy("bastion", Vector2(540, 360))]
	a.enemies[1].slow_t = 2.0
	a.on_hit(0, Vector2.RIGHT, 20.0, false, 0, false, 1)
	check(float(a.enemies[1].get("stun_t", 0.0)) >= 0.50, "v8.0 超导冻雷链跃命中寒缓敌机触发 0.55s 麻痹冻晕")

	# 6) 简化两级局内暂停菜单（一级 5 键暂停 → 二级分类偏好 → Esc 逐级返回）
	a.settings_open = false
	_v53_key(a, KEY_ESCAPE)
	check(a.settings_open and a.settings_page == 0, "v8.0 按 Esc 打开极简一级暂停菜单")
	_v53_click(a, a.settings_menu_btn(1).get_center())
	check(a.settings_open and a.settings_page == 1, "v8.0 点击偏好设置进入二级分类页")
	_v53_key(a, KEY_ESCAPE)
	check(a.settings_open and a.settings_page == 0, "v8.0 二级页按 Esc 返回一级暂停菜单")
	_v53_key(a, KEY_ESCAPE)
	check(not a.settings_open, "v8.0 一级页按 Esc 关闭暂停菜单")

	# 7) 4 个全新高爽感趣味关卡（蜂群潮汐 / 精英狂潮 / 极速过载 / 巨像盾阵）
	check(a.SPECIAL_STAGES.size() == 9, "v8.0 趣味关卡扩容至 9 种")
	a.start_special_wave(2, "swarm_tide")
	check(a.remaining_enemy_count() >= 14, "v8.0 蜂群潮汐生成 2.5× 密集蜂群")
	a.start_special_wave(2, "hyper_rush")
	check(a.dash_cooldown_max() < 0.90, "v8.0 极速过载冲刺冷却减半")
	a.start_special_wave(2, "titan_phalanx")
	check(a.props.size() == 5, "v8.0 巨像盾阵额外投放 5 枚战术炸药/液氮桶")
	a.start_special_wave(2, "elite_frenzy")
	var el_n := 0
	for sp in a.spawn_portals:
		if String(sp.get("elite", "")) != "": el_n += 1
	for ps in a.pending_spawns:
		if String(ps.get("elite", "")) != "": el_n += 1
	check(el_n >= 3, "v8.0 精英狂潮高密度刷新精英小队")

	# 8) 自由靶场升级：3 角色切换 + 主动技释放 + 无 Tab 暂停 + 16 模块 6×3 货架零重叠
	var tlab = load("res://scenes/lab.tscn").instantiate()
	root.add_child(tlab)
	tlab.set_physics_process(false)
	tlab.select_character(1)
	check(tlab.char_index == 1 and tlab.plan.laser and tlab.trigger_skill() and tlab.pylons.size() == 1, "v8.0 靶场切换星织·棱镜进入专属激光并释放折光塔")
	tlab.select_character(2)
	check(tlab.char_index == 2 and not tlab.plan.laser and tlab.trigger_skill() and tlab.slash_trails.size() == 1, "v8.0 靶场切换绯刃·过载并释放绯红闪刃")
	_v53_key(tlab, KEY_TAB)
	check(not tlab.editing, "v8.0 靶场按 Tab 不暂停")
	var tpanel = tlab.get_node("CircuitPanel")
	check(tpanel.shelf(15).end.y < tpanel.blueprint_arrow(false).position.y, "v8.0 16 模块 6×3 货架底边与下方实验制品仓库零重叠")
	tlab.queue_free()
	a.queue_free()
	await process_frame

# v0.90 战区、地形与掩体反馈。通过真实重绘验证各主题与地形可组合，且不改变碰撞矩形。
func _test_v090_maps() -> void:
	var a := preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	root.add_child(a)
	a.set_physics_process(false)
	a.bot_control = true
	a.setup_run(0, 1, 9001)
	var ids := ["cryo_basin", "ochre_foundry", "astral_sanctum"]
	var keys := ["id", "code", "name", "floor_a", "floor_b", "ambient", "plate_line", "conduit", "hazard",
		"wall_fill", "wall_side", "wall_top", "wall_edge", "wall_trim", "shadow", "accent_soft", "stencil"]
	check(V57Roster.MAP_THEMES.size() == 3 and a.TERRAIN_NAMES.size() == 10, "v0.90 三战区与十地形")
	var merged_counts := [5, 4, 8, 2, 8, 2, 3, 4, 6, 8]
	for i in ids.size():
		var w: int = [1, 3, 7][i]
		a.start_wave(w)
		var sector := V57Roster.theme_for_wave(w, a.is_boss_wave(w))
		check(sector.has_all(keys) and sector.id == ids[i] and sector.code == "0%d" % (i + 1)
			and a.theme == sector and not a.obstacles.is_empty(), "v0.90 波次色板与障碍物 " + ids[i])
		# 首领使用专属四柱，额外用圣殿色板逐一重绘普通地形，覆盖全部 30 种组合。
		for tid in 10:
			a.obstacles.clear()
			a.terrain_id = tid
			a.terrain_name = a.TERRAIN_NAMES[tid]
			a._build_terrain()
			a.spawn_mirrors(w)
			var layout := a.obstacles.duplicate()
			a.queue_redraw()
			await process_frame
			check(a.obstacles == layout and a._cover_layout == layout and a._cover_shapes.size() == merged_counts[tid]
				and a._cover_by_index.size() == layout.size() and a._cover_by_index.all(func(block): return block.has("roof")),
				"v0.90 拼接外轮廓且碰撞不变 " + sector.code + " " + a.terrain_name)
	# 两块仅部分相接，2px 的缝合并，3px 的间隙保持独立。
	a.obstacles = [Rect2(400, 300, 80, 40), Rect2(482, 310, 40, 80), Rect2(525, 310, 40, 80)]
	a._rebuild_cover_meshes()
	check(a._cover_shapes.size() == 2 and a._cover_by_index[0] == a._cover_by_index[1]
		and a.obstacles[0].end.x == 480 and a.obstacles[1].position.x == 482, "v0.90 邻边 2.5px 容差仅用于视觉拼接")
	check(a.SPECIAL_STAGES.size() == 9, "v0.90 九种奇遇地面标记")
	for stage in a.SPECIAL_STAGES:
		a.start_special_wave(2, stage)
		a.queue_redraw()
		await process_frame
		check(a.special_stage.id == stage and not a.obstacles.is_empty() and a._cover_layout == a.obstacles
			and a.theme == V57Roster.theme_for_wave(2), "v0.90 奇遇场地初始化 " + stage)
	await _v090_cover_hits(a)
	a.free()

func _v090_cover_hits(a: Node2D) -> void:
	a.setup_run(0, 1, 9010)
	var p := Vector2(480, 340)
	a.obstacles = [Rect2(480, 300, 48, 80)]
	a.mirrors.clear()
	a.props.clear()
	a.spawn_obstacle_hit(0, p, Color.PINK, Vector2.RIGHT)
	check(a.obstacle_hits.size() == 1 and a.obstacle_hits[0].ob == 0 and a.obstacle_hits[0].p == p
		and a.obstacle_hits[0].dir == Vector2.RIGHT and a.obstacle_hits[0].col == Color.PINK
		and a.obstacle_hits[0].life == 0.20 and a.obstacle_hits[0].max_life == 0.20
		and a.sparks.size() in [2, 3] and a.sparks[0].v.x < 0.0, "v0.90 掩体着弹坐标、方向、颜色与火花")
	for i in 40:
		a.spawn_obstacle_hit(0, p + Vector2(0, i), Color.SKY_BLUE)
	check(a.obstacle_hits.size() == a.MAX_OBSTACLE_HITS and a.MAX_OBSTACLE_HITS == 24
		and a.obstacle_hits[-1].p == p + Vector2(0, 39) and a.sparks.size() <= a.budget.effective_max_sparks(),
		"v0.90 保留最近 24 次命中且火花不超预算")
	a._physics_process(0.10)
	check(a.obstacle_hits.size() == 24 and is_equal_approx(a.obstacle_hits[0].life, 0.10), "v0.90 掩体高光寿命递减")
	a._physics_process(0.11)
	check(a.obstacle_hits.is_empty(), "v0.90 掩体高光在 0.20s 后消失")
	a.launch(p - Vector2(3, 0), Vector2(200, 0), {})
	a.advance_shots(0.04)
	check(a.shots.is_empty() and a.obstacle_hits.size() == 1 and a.obstacle_hits[0].p.is_equal_approx(p)
		and a.obstacle_hits[0].col == a.Display.MINT, "v0.90 玩家实弹终止时回溯至掩体边缘")
	a.launch(p - Vector2(3, 0), Vector2(200, 0), {"ricochet": 1})
	a.advance_shots(0.04)
	check(a.shots.size() == 1 and a.shots[0].v.x < 0 and a.obstacle_hits.size() == 2
		and a.obstacle_hits[-1].col == a.Display.CYAN, "v0.90 弹射保留反弹与青色闪光")
	a.spawn_enemy_bullet(p - Vector2(1, 0), Vector2(240, 0), 3.0, Color.RED)
	var enemy_color: Color = a.enemy_shots[-1].color
	a.advance_enemy_shots(0.04)
	check(a.enemy_shots.is_empty() and a.obstacle_hits.size() == 3 and a.obstacle_hits[-1].col == enemy_color
		and a.obstacle_hits[-1].p.is_equal_approx(p), "v0.90 敌弹命中使用实际威胁色")
	a.queue_redraw()
	await process_frame
	a.setup_run(1, 1, 9011)
	check(a.obstacle_hits.is_empty(), "v0.90 新局清除掩体命中")
	a.board.clear_layer(false)
	a.board.clear_layer(true)
	a.start_wave(1)
	a.obstacles = [Rect2(480, 300, 48, 80)]
	a.mirrors.clear()
	a.props.clear()
	a.pilot = p - Vector2(132, 0)
	a.aim = Vector2.RIGHT
	a.sustain_beam(0.8)
	a.sustain_beam(0.01)
	check(a.obstacle_hits.size() == 1 and a.obstacle_hits[0].p.is_equal_approx(p)
		and is_equal_approx(a._beam_ob_hit_cd, 0.07), "v0.90 持续光束只在掩体末端触发且节流")
	a.bot_fire = true
	a._physics_process(0.08)
	a.bot_fire = false
	check(a.obstacle_hits.size() == 2, "v0.90 持续照射在冷却结束后再次闪光")
	a.start_wave(2)
	check(a.obstacle_hits.is_empty() and a._beam_ob_hit_cd == 0.0, "v0.90 换波清除掩体命中与激光冷却")
	a.spawn_obstacle_hit(0, a.obstacles[0].position, Color.WHITE)
	a.enter_hub(false, false)
	check(a.obstacle_hits.is_empty(), "v0.90 进入安全屋清除掩体命中")

func _test_v091() -> void:
	const GameScript = preload("res://scripts/game.gd")
	const ArenaScript = preload("res://scripts/arena.gd")
	const Display = preload("res://scripts/instruments.gd")
	const TechTree = preload("res://scripts/tech_tree.gd")
	const Pattern = preload("res://scripts/pattern.gd")
	const NlForge = preload("res://scripts/nl_forge.gd")
	const ApiAuditor = preload("res://scripts/api_auditor.gd")
	const Circuit = preload("res://scripts/circuit.gd")

	# 1) 备战页左下角自由切换 A/B 技能（不依赖科技节点解锁）
	var g := GameScript.new()
	var ppath := "user://smoke_v091_profile_%d.json" % OS.get_process_id()
	g.profile_path = ppath
	root.add_child(g)
	g.mode_name = "setup"
	g.selected_char = 0
	var r_a: Rect2 = g.setup_skill_branch_btn(0)
	var r_b: Rect2 = g.setup_skill_branch_btn(1)
	check(r_a.size.x > 160.0 and r_b.size.x > 160.0 and not r_a.intersects(r_b), "v0.91 备战页左下角 A/B 技能切换卡互不重叠")
	check(String(TechTree.compute_bonuses(g.profile_data).skill_branch.get("vanguard", "a")) == "a", "v0.91 默认装配 A 技能")
	var sw_v := TechTree.set_skill_branch("vanguard", "b", ppath)
	var sw_p := TechTree.set_skill_branch("prism", "b", ppath)
	var sw_s := TechTree.set_skill_branch("striker", "b", ppath)
	check(bool(sw_v.ok) and String(sw_v.profile.skill_branch.vanguard) == "b", "v0.91 零科技点也可自由切换至 B 技能分支")
	check(bool(sw_p.ok) and bool(sw_s.ok) and String(sw_s.profile.skill_branch.prism) == "b" and String(sw_s.profile.skill_branch.striker) == "b", "v0.91 全三名机师均开放 A/B 自由切换")
	g.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ppath))

	# 2) 全六套 A/B 纯技能机制侧重（完全独立于武器子弹与芯片触发）
	var a := ArenaScript.new()
	a.skip_profile_save = true
	root.add_child(a)
	a.set_physics_process(false)
	a.bot_control = true
	# 2a) 零式 A vs B
	a.setup_run(0, 1, 9101)
	a.board.unlimited = true
	a.board.equip(false, 1, "分裂")
	a.board.equip(false, 2, "爆炸")
	a.plan = a.board.compile_plan()
	a.start_wave(2)
	a.tech_skill_branch["vanguard"] = "a"
	a.shots.clear()
	a.skill_energy = 2.0
	check(a.trigger_skill() and a.overdrive_t > 1.5 and a.shots.size() >= 5 and bool(a.shots[0].get("pure_skill", false)) and a.shots[0].steps.is_empty(), "v0.91 零式 A 相位过载纯技能针零子弹词条污染")
	a.tech_skill_branch["vanguard"] = "b"
	a.shots.clear()
	a.overdrive_t = 0.0
	a.player_armor = 6.0
	a.enemy_shots = [{"p": a.pilot + Vector2(72, 0), "v": Vector2.LEFT * 140.0, "dmg": 10.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.skill_energy = 2.0
	check(a.trigger_skill() and a.enemy_shots.is_empty() and a.player_armor > 6.0 and a.overdrive_t == 0.0 and a.shots.size() >= 6 and bool(a.shots[0].get("pure_skill", false)), "v0.91 零式 B 离子力场盾与 A 形成真实机制分野")
	# 2b) 棱镜 A vs B
	a.setup_run(1, 1, 9102)
	a.start_wave(2)
	a.tech_skill_branch["prism"] = "a"
	a.skill_energy = 2.0
	check(a.trigger_skill() and a.pylons.size() == 1 and a.skill_domes.is_empty(), "v0.91 棱镜 A 部署全息折光塔")
	a.tech_skill_branch["prism"] = "b"
	a.pylons.clear()
	a.aim = Vector2.RIGHT
	a.enemies = [a.make_enemy("shielder", a.pilot + Vector2(132, 0))]
	a.enemies[0].shield_hp = 50.0
	a.enemy_shots = [{"p": a.pilot + Vector2(132, 0), "v": Vector2.RIGHT * 200.0, "dmg": 10.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	var b_x0: float = float(a.enemy_shots[0].p.x)
	a.skill_energy = 2.0
	check(a.trigger_skill() and a.skill_domes.size() == 1 and a.pylons.is_empty(), "v0.91 棱镜 B 展开寒光折跃穹顶")
	a._physics_process(0.16)
	var b_travel: float = float(a.enemy_shots[0].p.x) - b_x0 if not a.enemy_shots.is_empty() else 999.0
	check(float(a.enemies[0].shield_hp) < 50.0 and b_travel < 24.0, "v0.91 寒光折跃穹顶减速敌弹并脉冲破盾")
	# 2c) 绯刃 A vs B
	a.setup_run(2, 1, 9103)
	a.start_wave(2)
	a.tech_skill_branch["striker"] = "a"
	var p0_a: Vector2 = a.pilot
	a.aim = Vector2.RIGHT
	a.skill_energy = 2.0
	check(a.trigger_skill() and a.pilot.distance_to(p0_a) > 60.0 and a.invuln >= 0.4, "v0.91 绯刃 A 线性瞬斩位移")
	a.tech_skill_branch["striker"] = "b"
	var p0_b: Vector2 = a.pilot
	a.enemies = [a.make_enemy("scout", p0_b + Vector2(50, 0))]
	a.enemies[0].hp = 4.0
	a.enemy_shots = [{"p": p0_b + Vector2(45, 0), "v": Vector2.LEFT * 120.0, "dmg": 8.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.dash_cd = 1.1
	a.skill_energy = 2.0
	check(a.trigger_skill() and a.pilot.distance_to(p0_b) < 0.5 and a.skill_vortexes.size() == 1 and a.enemy_shots.is_empty() and a.skill_energy >= 1.15 and a.dash_cd == 0.0, "v0.91 绯刃 B 原地绯月回旋斩削弹斩杀返能刷冲刺")

	# 3) 三名大型机械泰坦首领 + 加速指挥官
	a.setup_run(0, 4, 9104)
	a.wave = 3
	var fast_cmd: Dictionary = a.make_enemy("commander", a.FIELD.get_center())
	check(float(fast_cmd.speed) >= 110.0, "v0.91 战区指挥官移速提升至 112+")
	# 3a) 蜂巢母舰（护卫在场 70% 减伤，清完护卫恢复 100%）
	var hive := _v56_spawn(a, "hive_sovereign")
	check(float(hive.radius) == 60.0 and float(hive.max_hp) > 2900.0, "v0.91 蜂巢母舰为 60px 核心巨型高耐久泰坦首领")
	a._spawn_hive_guards(hive, 2)
	check(a._hive_guards(hive).size() == 2, "v0.91 蜂巢母舰召唤 2 架蜂巢护卫")
	var hp_before_dr: float = float(hive.hp)
	a.damage_enemy(0, 100.0, hive.p)
	check(is_equal_approx(hp_before_dr - float(hive.hp), 30.0), "v0.91 护卫在场时蜂巢母舰精确享受 70% 减伤")
	for gi in range(a.enemies.size() - 1, -1, -1):
		if a.enemies[gi].kind == "hive_guard":
			a.damage_enemy(gi, 99999.0, a.enemies[gi].p)
	check(a._hive_guards(hive).is_empty(), "v0.91 清空所有蜂巢护卫")
	var hp_after_clear: float = float(hive.hp)
	a.damage_enemy(0, 100.0, hive.p)
	check(is_equal_approx(hp_after_clear - float(hive.hp), 100.0), "v0.91 清完护卫后蜂巢母舰恢复 100% 正常伤害")
	# 3b) 星瀑炽天使（8 套花式几何弹幕 + 50% 终幕强化）
	var seraph := _v56_spawn(a, "starfall_seraph")
	check(float(seraph.radius) == 60.0 and float(seraph.max_hp) > 2800.0, "v0.91 星瀑炽天使 60px 核心高血量")
	var seraph_shots := 0
	for pat in 8:
		a.enemy_shots.clear()
		seraph.boss_pattern = pat
		seraph.hp = float(seraph.max_hp) * (0.45 if pat >= 4 else 0.90)
		a._seraph_attack(seraph, pat, Vector2.LEFT)
		seraph_shots += a.enemy_shots.size()
	check(seraph_shots >= 100, "v0.91 星瀑炽天使 8 套花式弹幕高频齐发")
	# 3c) 时律方尖碑（超频锚点破甲减速 + 停滞定格折返弹幕）
	var chrono := _v56_spawn(a, "chrono_monolith")
	check(float(chrono.radius) == 60.0 and float(chrono.max_hp) > 2800.0, "v0.91 时律方尖碑 60px 核心高血量")
	a._spawn_chrono_anchors(chrono)
	check(a._chrono_anchors(chrono).size() == 2, "v0.91 时律方尖碑部署时律锚点弱点")
	a.spawn_enemy_bullet(a.pilot + Vector2(180, 0), Vector2.LEFT * 200.0, 10.0, Display.RED)
	for ai in range(a.enemies.size() - 1, -1, -1):
		if a.enemies[ai].kind == "chrono_anchor":
			a.damage_enemy(ai, 99999.0, a.enemies[ai].p)
			break
	check(float(chrono.get("vuln_t", 0.0)) >= 3.0, "v0.91 击破时律锚点对首领施加易伤破防")
	chrono.chrono_phase = "hyper"
	chrono.chrono_t = 0.05
	a.enemy_shots = [{"p": Vector2(600, 260), "v": Vector2.UP * 180.0, "dmg": 10.0, "r": 5.0, "life": 4.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.advance_enemies(0.10)
	check(chrono.chrono_phase == "stasis" and float(a.enemy_shots[0].get("stasis_t", 0.0)) > 0.5, "v0.91 时律停滞阶段冻结在场敌弹")
	a.advance_enemy_shots(0.95)
	var redir_dir: Vector2 = Vector2(a.enemy_shots[0].v).normalized()
	var expect_dir: Vector2 = Vector2(a.enemy_shots[0].p).direction_to(a.pilot)
	check(redir_dir.dot(expect_dir) > 0.85, "v0.91 时律停滞解冻后敌弹朝机师位置折返急射")

	# 4) 改装间可走位·可闪避·可放技能迷你靶场 + 严防带能回战
	a.setup_run(0, 1, 9105)
	a.start_wave(2)
	a.enter_hub(false, false)
	a.skill_energy = 1.25
	a.enter_intermission()
	check(a.phase == "intermission" and a.active_field() == a.TEST_BAY, "v0.91 改装间激活可移动 TEST_BAY 靶场")
	var bp0: Vector2 = a.pilot
	a.bot_move = Vector2.RIGHT
	a._physics_process(0.12)
	a.bot_move = Vector2.ZERO
	check(a.pilot.x > bp0.x + 12.0, "v0.91 改装间靶场支持 WASD 自由走位")
	check(a.trigger_dash() and a.dash_t > 0.0, "v0.91 改装间靶场支持冲刺闪避")
	a.skill_energy = 4.0
	check(a.trigger_skill(), "v0.91 改装间靶场支持施放机师技能")
	a.bench_target_count = 5
	a.bench_targets_move = true
	a._rebuild_bench_dummies()
	check(a.enemies.size() == 5, "v0.91 改装间支持切换 1/3/5 靶机与巡逻开关")
	a._restore_pre_bench_state()
	check(is_equal_approx(a.skill_energy, 1.25), "v0.91 退出改装间精确还原进台前技能充能防白嫖")

	# 5) AI 试制工坊：0W 免费纯外观 IR + 多状态 + 泛型场域 + 软钳制 + 滑条实时微调
	var sakura := NlForge.parse("樱花子弹")
	check(sakura.ok and sakura.spec.steps.size() == 1 and sakura.spec.steps[0].op == "visual" and sakura.spec.steps[0].shape == "petal" and sakura.spec.steps[0].palette == "sakura", "v0.91 樱花子弹本地零门槛编译为 0W 视觉外观")
	var base_ps := NlForge.parse("穿透2个，索敌")
	var sword_ps := NlForge.parse("像剑一样的青色剑气，穿透2个，索敌")
	check(sword_ps.ok and sword_ps.spec.steps.any(func(s): return s.op == "visual" and s.shape == "sword" and s.palette == "jade" and s.accent == "aura_arc") and sword_ps.watts == base_ps.watts and sword_ps.price == base_ps.price and int(sword_ps.recipe.wildcards) == int(base_ps.recipe.wildcards), "v0.91 像剑一样的青色剑气外观严格 0W 免费零核心惩罚")
	var user_zone := NlForge.parse("子弹路径生成场域，寒缓，剧毒，易伤，持续4秒，减速40%，混乱敌人")
	check(user_zone.ok and user_zone.spec.steps.size() == 4 and user_zone.spec.steps[0].op == "zone" and is_equal_approx(float(user_zone.spec.steps[0].seconds), 3.5) and is_equal_approx(float(user_zone.spec.steps[0].power), 0.40) and "3.5" in user_zone.ai_note, "v0.91 泛型场域总-分语法与三状态组合本地完美过审并自动 4.0→3.5 软钳制")
	var api_clamp_resp := _v59_response(JSON.stringify({"approved":true,"spec":{"name":"霜径","watts":6,"steps":[{"op":"zone","trigger":"trail","element":"ice","effect":"slow","radius":36,"seconds":4.0,"power":0.40}]},"rationale":"沿途生成寒冰路径"}))
	var api_clamped := ApiAuditor.parse_and_verify_audit_response(0, 200, api_clamp_resp, "霜径", "寒冰路径持续4秒", 3)
	check(api_clamped.ok and is_equal_approx(float(api_clamped.spec.steps[0].seconds), 3.5) and "3.5" in api_clamped.ai_note, "v0.91 外接审核数值微超限 4.0→3.5 软钳制不冷漠拒单")
	# 滑条微调 + 外观切换 + 实时重测 + 保存校验
	var lab_scene = load("res://scenes/lab.tscn").instantiate()
	root.add_child(lab_scene)
	var fm: CanvasLayer = lab_scene.nl_modal
	var tmp_lib := "user://smoke_v091_lib_%d.json" % OS.get_process_id()
	fm.library_path = tmp_lib
	fm.open_modal("lab")
	fm._use_prompt("分裂3发，48度，每发45%")
	check(fm.tune_panel.visible and fm.review.ok, "v0.91 试制工坊展开实时参数微调面板")
	var w_before_vis: int = int(fm.review.watts)
	check(fm.toggle_visual_step() and int(fm.review.watts) == w_before_vis, "v0.91 一键附加弹幕外观不增加 1W 功耗")
	check(fm.cycle_visual_attr("shape") and fm.cycle_visual_attr("palette") and fm.review.ok, "v0.91 实时轮换外观外形与配色即时生效")
	check(fm.tune_param(0, "count", 9) and fm.tune_param(0, "angle", 2) and fm.tune_param(0, "ratio", 1.0) and fm.review.audit_status == "overpowered" and "上限" in fm.preview_lbl.text, "v0.91 滑条拉爆数值即时触发超标边界提示")
	fm._trigger_rebalance()
	check(fm.review.ok and fm.save_current_to_library(), "v0.91 一键 AI 自动调平并成功持久化至仓库")
	var saved_v091 := NlForge.load_library(tmp_lib)
	check(saved_v091.size() == 1 and NlForge.is_entry_usable(saved_v091[0]), "v0.91 滑条微调后蓝图指纹完整可用")
	fm.close_modal()
	lab_scene.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_lib))
	a.free()

func _test_v092() -> void:
	const ArenaScript = preload("res://scripts/arena.gd")
	const Handbook = preload("res://scripts/handbook.gd")
	var a := ArenaScript.new()
	a.skip_profile_save = true
	root.add_child(a)
	a.set_physics_process(false)
	a.bot_control = true

	# 1) 信用信标方案 A：离开暂停不清空进度 + 速通红线内剩余信标 +20% 增值自动结算 + 超时清场不白送
	a.setup_run(0, 1, 9201)
	a.start_wave(2)
	check(a.sector_event.kind == "bounty_beacon" and int(a.sector_event.triggers_left) == 3, "v0.92 偶数波生成 3 次占点信标")
	a.pilot = Vector2(a.sector_event.p) + Vector2(260, 0)
	a.advance_sector_event(5.0)
	check(is_equal_approx(float(a.sector_event.capture_t), 0.0) and a.pickups.is_empty(), "v0.92 站在圈外不自动倒计时产金")
	a.pilot = Vector2(a.sector_event.p)
	a.advance_sector_event(1.1)
	a.pilot = Vector2(a.sector_event.p) + Vector2(260, 0)
	a.advance_sector_event(2.0)
	check(is_equal_approx(float(a.sector_event.capture_t), 1.1) and not bool(a.sector_event.capturing), "v0.92 躲弹离开圆环进度暂停不清空")
	a.pilot = Vector2(a.sector_event.p)
	a.advance_sector_event(0.95)
	check(int(a.sector_event.triggers_left) == 2 and a.pickups.size() == 1 and int(a.pickups[0].amount) == 10, "v0.92 累计站圈 2.0s 产出 10G 并刷新下一枚")
	# 速通红线（10.0s <= 18.0s）清场：剩余 2 枚按 +20%（12G/枚）= +24G 结算！
	a.pickups.clear()
	a.special_stage.clear()
	a.wave_timer = 10.0
	var g_before_sr: int = a.credits
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.016)
	check(a.credits == g_before_sr + 24 and a.sector_event.is_empty() and "速通" in a.banner_text, "v0.92 速通清场将剩余 2 枚未结算信标按 +20% 增值结算 +24G")
	# 超出速通红线（25.0s > 18.0s）清场：不发放速通溢价
	a.start_wave(2)
	a.pickups.clear()
	a.special_stage.clear()
	a.wave_timer = 25.0
	var g_before_slow: int = a.credits
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.016)
	check(a.credits == g_before_slow and a.sector_event.is_empty(), "v0.92 超出速通线清场不白送速通溢价，鼓励前期主动占点")

	# 2) 极简新波次播报（不含地形/信标长串后缀）
	a.start_wave(4)
	check(not ("地形：" in a.banner_text) and not ("信用信标" in a.banner_text) and "第 4" in a.banner_text, "v0.92 新波次播报精炼去噪")

	# 3) 暂停菜单极简 4 键 + 移除「角色与难度」 + 危险键二次点击防误触确认
	a.setup_run(0, 1, 9202)
	a.start_wave(3)
	_v53_key(a, KEY_ESCAPE)
	check(a.settings_open and a.settings_page == 0 and a.settings_btn(9) == Rect2(), "v0.92 暂停菜单彻底移除易误触的「角色与难度」")
	# 首次点击「重新开始本局」仅武装确认，不销毁第 3 波进度
	_v53_click(a, a.settings_menu_btn(2).get_center())
	check(a.settings_open and a.pause_confirm == "restart" and a.wave == 3, "v0.92 首击重开武装防误触确认，保留本局进度")
	# 超时 3 秒自动取消确认
	a._physics_process(3.0)
	check(a.pause_confirm == "" and a.wave == 3, "v0.92 暂停确认超时自动归零")
	# 连续两次点击才真正重开至第 1 波
	_v53_click(a, a.settings_menu_btn(2).get_center())
	_v53_click(a, a.settings_menu_btn(2).get_center())
	check(not a.settings_open and a.wave == 1 and a.pause_confirm == "", "v0.92 二次点击确认后重开本局")
	# 首次点击「返回主标题」仅武装确认，不触发信号
	var returned_title := [false]
	a.return_to_title.connect(func(): returned_title[0] = true)
	_v53_key(a, KEY_ESCAPE)
	_v53_click(a, a.settings_menu_btn(3).get_center())
	check(a.settings_open and a.pause_confirm == "title" and not returned_title[0], "v0.92 首击返回主标题武装确认不误退")
	_v53_click(a, a.settings_menu_btn(3).get_center())
	check(not a.settings_open and returned_title[0], "v0.92 二次点击确认后安全返回主标题")

	# 4) 带立绘的「机师图鉴」与「敌机与 7 大首领图鉴」完整覆盖并可无错绘制
	check(Handbook.CATEGORIES.size() == 8 and Handbook.CATEGORIES[6].name == "机师图鉴" and Handbook.CATEGORIES[7].name == "敌机图鉴", "v0.92 手册新增 07 机师图鉴 与 08 敌机图鉴")
	check(Handbook.CATEGORIES[6].topics.size() == 3 and Handbook.CATEGORIES[7].topics.size() == 9, "v0.92 覆盖 3 名机师与常规敌机+指挥官+7 大首领")
	for ci in [6, 7]:
		for tp in Handbook.CATEGORIES[ci].topics:
			check(tp.has("portrait") and not Dictionary(tp.portrait).is_empty(), "v0.92 图鉴条目携带 2D 立绘引用 " + String(tp.title))
	a.settings_open = true
	a.settings_page = 2
	for ci in [6, 7]:
		a.handbook_cat = ci
		a.handbook_topic = 0 if ci == 6 else 6
		a.queue_redraw()
		await process_frame

	# 5) 七大首领差异化机动 AI、距离感知招式选池与熔核冲撞/相位闪现预警技能
	a.settings_open = false
	a.setup_run(0, 4, 9205)
	a.pilot = Vector2(360, 360)
	var b_forge := _v56_spawn(a, "abyss_forge")
	b_forge.p = Vector2(820, 360)
	var b_weaver := a.make_enemy("boss", Vector2(820, 360))
	b_weaver.boss_id = "prism_weaver"
	b_weaver.p = Vector2(560, 360)
	var v_forge: Vector2 = a._boss_desired_velocity(b_forge, 0.05, Vector2.LEFT, 460.0)
	var v_weaver: Vector2 = a._boss_desired_velocity(b_weaver, 0.05, Vector2.LEFT, 200.0)
	check(v_forge.x < -10.0 and v_weaver.x > 10.0, "v0.92 深渊熔炉主动压迫逼近，折光织网者贴脸主动风筝拉开")
	# 招式距离感知不连重
	b_forge.last_pat = 0
	var p_pick: int = a._pick_boss_pattern(b_forge, 7, 150.0)
	check(p_pick != 0 and p_pick >= 0 and p_pick < 7, "v0.92 首领招式按距离加权且绝不连续重复同招")
	# 深渊熔炉带 0.65s 预警轨道的熔核冲撞 + 熔岩尾迹
	b_forge.rush_cd = 0.01
	b_forge.fire_cd = 1.0
	a.boss_hazards.clear()
	a._boss_desired_velocity(b_forge, 0.05, Vector2.LEFT, 360.0)
	check(float(b_forge.rush_warn) > 0.5, "v0.92 深渊熔炉先进入 0.65s 冲撞预警轨道")
	a._boss_desired_velocity(b_forge, 0.70, Vector2.LEFT, 360.0)
	var rush_v: Vector2 = a._boss_desired_velocity(b_forge, 0.10, Vector2.LEFT, 300.0)
	check(rush_v.length() > float(b_forge.speed) * 2.5 and a.boss_hazards.any(func(h): return h.kind == "lava_zone"), "v0.92 预警结束后高速熔核冲撞并铺设熔岩尾迹")
	# 6) 三大铺屏巨型泰坦首领：专属战区地形 + 满屏舰体/翼展碰撞区 + 机师防穿模 + 核心 100% / 装甲翼体 80% 双区受击
	for pair in [["hive_sovereign", 3, "right"], ["starfall_seraph", 2, "top"], ["chrono_monolith", 4, "right"]]:
		var t_bid: String = String(pair[0])
		var want_obs: int = int(pair[1])
		var side_kind: String = String(pair[2])
		a.setup_run(0, 4, 9206)
		a.campaign_boss_id = t_bid
		a.start_wave(10)
		check(a.obstacles.size() == want_obs, "v0.92 巨型泰坦首领 %s 启用专属地形 (%d 掩体)" % [t_bid, want_obs])
		if side_kind == "top":
			check(a.pilot.y >= a.FIELD.end.y - 130.0 and absf(a.pilot.x - a.FIELD.get_center().x) < 20.0, "v0.92 星瀑炽天使纵版战区机师于底部正中出场仰攻")
		var tb := _v56_spawn(a, t_bid)
		tb.p = Vector2(a.FIELD.get_center().x, a.FIELD.position.y + 126.0) if side_kind == "top" else Vector2(a.FIELD.end.x - 104.0, a.FIELD.get_center().y)
		var hr: Rect2 = a._titan_hull_rect(tb)
		if side_kind == "top":
			check(hr.size.x >= 900.0 and hr.position.y >= 120.0, "v0.92 星瀑炽天使横跨顶部千像素翼展且避开顶栏血条")
		else:
			check(hr.size.y >= 500.0 and hr.end.x <= a.FIELD.end.x + 2.0, "v0.92 巨型泰坦 %s 竖贯右侧整面屏幕高度" % t_bid)
		var pushed: Vector2 = a._push_out_of_titan_hulls(hr.get_center(), 18.0)
		check(not hr.has_point(pushed), "v0.92 机师被安全推离巨型首领舰体不穿模 (%s)" % t_bid)
		# 双区弹丸受击：命中核心 100% 伤害 vs 命中远处翼展/舰体 80% 伤害
		a.shots.clear()
		var core_hp0: float = float(tb.hp)
		a.launch(tb.p, Vector2.RIGHT * 10.0, {}, 100.0)
		a.advance_shots(0.01)
		var core_dmg: float = core_hp0 - float(tb.hp)
		var hull_pt: Vector2 = Vector2(hr.position.x + 30.0, hr.get_center().y) if side_kind == "top" else Vector2(hr.get_center().x, hr.position.y + 28.0)
		var hull_hp0: float = float(tb.hp)
		a.launch(hull_pt, Vector2.RIGHT * 10.0, {}, 100.0)
		a.advance_shots(0.01)
		var hull_dmg: float = hull_hp0 - float(tb.hp)
		check(is_equal_approx(core_dmg, 100.0) and is_equal_approx(hull_dmg, 80.0), "v0.92 巨型首领 %s 双区命中精度：核心 100%% / 装甲舰体 80%%" % t_bid)
		# 验证三巨像专属地面与机体绘制全程无错
		a.queue_redraw()
		await process_frame
	# 验证激光照射星瀑炽天使远端翼展同样结算 80% 装甲伤害
	a.setup_run(1, 4, 9207)
	a.campaign_boss_id = "starfall_seraph"
	a.start_wave(10)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var ser_l: Dictionary = a.enemies[0]
	ser_l.p = Vector2(a.FIELD.get_center().x, a.FIELD.position.y + 126.0)
	var wing_l := Vector2(a._titan_hull_rect(ser_l).position.x + 48.0, a._titan_hull_rect(ser_l).get_center().y)
	a.pilot = wing_l + Vector2(0.0, 180.0)
	a.aim = Vector2.UP
	var l_hp0: float = float(ser_l.hp)
	for _bi in 20:
		a.sustain_beam(0.05)
	check(float(ser_l.hp) < l_hp0 and a.plan.laser, "v0.92 专属激光照射炽天使远端翼展同样有效造成 80% 伤害")
	a.free()

func _test_v093() -> void:
	const ArenaScript = preload("res://scripts/arena.gd")
	var a := ArenaScript.new()
	a.skip_profile_save = true
	root.add_child(a)
	a.set_physics_process(false)
	a.bot_control = true

	# 1) 时律方碑连续两轮全清双锚点 → 触发 6.0s 深度击破（停移动/停火/+50% 不与 vuln 叠乘/35% 单次承伤重启/恢复后上限 125 & 2.5s 免疫）
	a.setup_run(0, 4, 9301)
	a.campaign_boss_id = "chrono_monolith"
	a.start_wave(10)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var chrono: Dictionary = a.enemies[0]
	for round_i in 2:
		a._spawn_chrono_anchors(chrono)
		for ai in range(a.enemies.size() - 1, -1, -1):
			if a.enemies[ai].kind == "chrono_anchor":
				a.damage_enemy(ai, 99999.0, a.enemies[ai].p)
	check(float(chrono.break_t) >= 5.9 and bool(chrono.break_deep) and int(chrono.break_count) == 1, "v0.93 时律方碑连续两轮清双锚点触发 6.0s 深度击破瘫痪")
	check(a._boss_desired_velocity(chrono, 0.1, Vector2.LEFT, 320.0) == Vector2.ZERO, "v0.93 击破瘫痪期首领完全停止移动")
	var c_shots0: int = a.enemy_shots.size()
	chrono.fire_cd = 0.01
	a._advance_boss(chrono, 0.5, 0.5, Vector2.LEFT)
	check(a.enemy_shots.size() == c_shots0 and is_equal_approx(float(chrono.break_t), 5.5), "v0.93 击破瘫痪期首领完全停止攻击与召唤")
	# 击破 +50% 与 vuln +25% 取高值不叠乘
	chrono.vuln_t = 3.0
	var hp_b0: float = float(chrono.hp)
	a.damage_enemy(0, 100.0, chrono.p)
	check(is_equal_approx(hp_b0 - float(chrono.hp), 150.0), "v0.93 击破期全机体精确承受 +50% 易伤且不与小易伤叠乘")
	# 单次瘫痪承伤触及 35% MaxHP 提前触发 0.5s 紧急重启安全阀
	a.damage_enemy(0, float(chrono.max_hp) * 0.30, chrono.p)
	check(bool(chrono.break_rebooted) and float(chrono.break_t) <= 0.51, "v0.93 单次击破承伤达 35% MaxHP 触发过载保护紧急重启")
	# 恢复后抗性递进 100→125 且附带 2.5s 击破免疫
	a._advance_boss(chrono, 0.6, 0.6, Vector2.LEFT)
	check(float(chrono.break_t) == 0.0 and is_equal_approx(float(chrono.break_max), 125.0) and float(chrono.break_immune_t) >= 2.4, "v0.93 击破恢复后上限递进至 125 且获得 2.5s 免疫")

	# 2) 蜂巢母舰护卫全灭护盾崩解 +47 失衡，瘫痪期间无视 -70% 护卫减伤
	a.setup_run(0, 4, 9302)
	a.campaign_boss_id = "hive_sovereign"
	a.start_wave(10)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var hive: Dictionary = a.enemies[0]
	a._spawn_hive_guards(hive, 2)
	for gi in range(a.enemies.size() - 1, -1, -1):
		if a.enemies[gi].kind == "hive_guard":
			a.damage_enemy(gi, 99999.0, a.enemies[gi].p)
	check(is_equal_approx(float(hive.break_val), 69.0) and int(hive.mech_streak) == 1, "v0.93 蜂巢母舰清双护卫合计灌入 22+47=69 失衡并累积连破")
	a._spawn_hive_guards(hive, 1)
	a._trigger_titan_break(hive)
	var h_hp0: float = float(hive.hp)
	a.damage_enemy(0, 100.0, hive.p)
	check(is_equal_approx(h_hp0 - float(hive.hp), 150.0), "v0.93 母舰击破瘫痪期黄金护盾壁失效直接承受 +50% 易伤")

	# 3) 星穹炽天使（方案 A）过载翼核点射 + 核心 100% 削韧 vs 巨翼 20% 削韧 + A 分支技能 +35% 削韧
	a.setup_run(0, 4, 9303)
	a.campaign_boss_id = "starfall_seraph"
	a.start_wave(10)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var ser: Dictionary = a.enemies[0]
	a._seraph_spawn_over_nodes(ser)
	check(float(ser.seraph_over_t) >= 4.4 and ser.seraph_over_nodes.size() == 2, "v0.93 星穹炽天使点亮 2 座亮金过载翼核")
	var em0: Vector2 = a._seraph_emitters(ser)[int(ser.seraph_over_nodes[0].idx)]
	a.shots.clear()
	a.launch(em0, Vector2.UP * 10.0, {}, 9999.0)
	a.advance_shots(0.01)
	check(not bool(ser.seraph_over_nodes[0].alive) and is_equal_approx(float(ser.break_val), 30.0), "v0.93 点爆 1 座过载翼核立灌 +30 失衡")
	# 核心削韧 100% vs 翼展削韧 20%（精确 5 倍差距）
	ser.break_val = 0.0
	a.damage_enemy(0, 500.0, ser.p, "proj", 0, 0.0, {}, "core")
	var st_core: float = float(ser.break_val)
	ser.break_val = 0.0
	a.damage_enemy(0, 500.0, ser.p + Vector2(200, 0), "proj", 0, 0.0, {}, "hull")
	var st_hull: float = float(ser.break_val)
	check(st_core > 0.0 and is_equal_approx(st_core, st_hull * 5.0), "v0.93 核心削韧效率精确为远端巨翼的 5 倍（100% vs 20%）")
	# A 分支主动技额外 +35% 削韧
	ser.break_val = 0.0
	a.tech_skill_branch["vanguard"] = "a"
	a.damage_enemy(0, 500.0, ser.p, "skill", 0, 0.0, {}, "core")
	var st_sk_a: float = float(ser.break_val)
	ser.break_val = 0.0
	a.tech_skill_branch["vanguard"] = "b"
	a.damage_enemy(0, 500.0, ser.p, "skill", 0, 0.0, {}, "core")
	var st_sk_b: float = float(ser.break_val)
	check(is_equal_approx(st_sk_a, st_sk_b * 1.35), "v0.93 进攻型 A 分支技能对巨像失衡条精确享 +35% 额外削韧")

	# 4) 黑市刷新费阶梯递增（8 → 12 → 18 → 26）
	a.setup_run(0, 1, 9304)
	a.wave = 3
	a.enter_hub(true, false)
	a.credits = 200
	check(a.shop_refresh_cost == 8, "v0.93 黑市初始刷新费 8G")
	a.refresh_shop_stock()
	check(a.shop_refresh_cost == 12, "v0.93 第二次刷新升至 12G")
	a.refresh_shop_stock()
	check(a.shop_refresh_cost == 18, "v0.93 第三次刷新升至 18G")
	a.refresh_shop_stock()
	check(a.shop_refresh_cost == 26, "v0.93 第四次起按 +8G 递进防无脑刷空黑市")

	# 5) 无尽首领击破触发「无尽超限跃升」（独立全伤 ×1.18 + 2W 供电）
	a.setup_run(0, 5, 9305)
	a.endless_mode = true
	a.start_wave(17)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var dmg_before_oc: float = a.effective_damage_mult()
	var w_before_oc: int = a.bonus_watts
	a.damage_enemy(0, 999999.0, a.enemies[0].p)
	check(is_equal_approx(a.endless_overclock_mult, 1.18) and is_equal_approx(a.effective_damage_mult(), dmg_before_oc * 1.18) and a.bonus_watts == w_before_oc + 2, "v0.93 无尽首领击破自动触发独立超限增伤 ×1.18 与 +2W 供电")
	a.free()

func _test_v094_cap_fire_and_validation() -> void:
	const ArenaScript = preload("res://scripts/arena.gd")
	const LabScene = preload("res://scenes/lab.tscn")
	const PatternScript = preload("res://scripts/pattern.gd")

	# 1) Pattern.validate：确认 6 玩法 + 1 外观合法、7 玩法与 2 外观非法
	var vis := {"op": "visual", "shape": "sword", "accent": "aura_arc", "palette": "jade", "trail_fx": "ribbon", "scale": 1.1, "spin": 0.0}
	var six_ops := [
		{"op": "star"}, {"op": "ammo", "cost": 2}, {"op": "speed", "factor": 1.3},
		{"op": "turn", "degrees": 15}, {"op": "seek"}, {"op": "blast"}
	]
	check(PatternScript.validate({"name": "七步外观", "watts": 6, "steps": six_ops + [vis]}) == "", "v0.94 6玩法+1外观通过 Pattern.validate")
	check(PatternScript.validate({"name": "纯外观", "watts": 1, "steps": [vis]}) == "", "v0.94 单纯外观通过 Pattern.validate")
	check(PatternScript.validate({"name": "七玩法", "watts": 6, "steps": six_ops + [{"op": "heavy"}]}) != "", "v0.94 7玩法动作被 Pattern.validate 拒绝")
	check(PatternScript.validate({"name": "双外观", "watts": 2, "steps": [{"op": "seek"}, vis, vis]}) != "", "v0.94 2个外观动作被 Pattern.validate 拒绝")

	# 2) 满 84 发上限时主发优先挤出次生残弹 + 零出膛不扣弹药/不触发换弹/不播枪声（战役 & 靶场双端）
	var a := ArenaScript.new()
	a.skip_profile_save = true
	a.bot_control = true
	root.add_child(a)
	a.set_physics_process(false)
	var training := LabScene.instantiate()
	root.add_child(training)
	training.set_physics_process(false)

	var muted_before: bool = V510Audio.muted
	V510Audio.muted = false
	for world in [a, training]:
		var is_arena: bool = world == a
		var tag := "v0.94 战役" if is_arena else "v0.94 靶场"
		if is_arena:
			world.setup_run(0, 1, 9401)
			world.obstacles.clear()
			world.props.clear()
		else:
			world.simulation = false
			world.board = Circuit.new(0, 0)
			world.board.clear_layer(false)
			world.plan = world.board.compile_plan()
			world.reset_lab()
		world.budget.set_tier(1)
		var cap: int = world.budget.effective_max_shots()
		check(cap == 160, tag + " 标准预算上限 160 发")

		# 2a) 满 84 发混合池：3 枚保护弹（burn_zone / pure_skill / purple，life 极短 0.05s）+ 1 枚次生残弹（life 0.6s）+ 80 枚常规弹
		world.shots.clear()
		world.pilot = world.FIELD.get_center() if not is_arena else world.active_field().get_center()
		world.aim = Vector2.RIGHT
		world.cooldown = 0.0
		world.reload_left = 0.0
		world.ammo = world.plan.capacity
		world.shots.append({"p": world.pilot, "v": Vector2.ZERO, "burn_zone": true, "life": 0.05, "max_life": 2.0, "center": world.pilot, "radius": 40.0, "damage": 5.0, "phase": 0.0, "omega": 1.0, "count": 5, "tick_cd": 0.2, "tick_interval": 0.25, "remaining": 999.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "pure_skill": true, "shard": true, "life": 0.05, "remaining": 100.0, "damage": 20.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "tone": "purple", "life": 0.05, "remaining": 100.0, "damage": 30.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 0.20, "remaining": 100.0, "damage": 15.0, "flight_time": 1.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 0.60, "remaining": 100.0, "damage": 1234.0, "flight_time": 0.5, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 1})
		while world.shots.size() < cap:
			world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 1.50, "remaining": 300.0, "damage": 15.0, "flight_time": 0.3, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})

		# 非优先 launch 严守上限不挤出
		check(not world.launch(world.pilot, Vector2.RIGHT * 200.0, {}, 10.0) and world.shots.size() == cap, tag + " 常规 launch 达上限不挤出既有弹丸")

		var ammo0: int = world.ammo
		world.fire()
		var has_secondary: bool = world.shots.any(func(s): return is_equal_approx(float(s.get("damage", 0.0)), 1234.0))
		var has_burn: bool = world.shots.any(func(s): return bool(s.get("burn_zone", false)))
		var has_skill: bool = world.shots.any(func(s): return bool(s.get("pure_skill", false)))
		var has_purple: bool = world.shots.any(func(s): return String(s.get("tone", "")) == "purple")
		check(world.shots.size() == cap and world.ammo == ammo0 - world.plan.cost, tag + " 满上限开火优先挤出并正常出膛扣弹")
		check(not has_secondary and has_burn and has_skill and has_purple, tag + " 优先回收次生残弹，严守星焰/技能弹/紫弹保护")
		check(is_equal_approx(float(world.shots[-1].get("flight_time", -1.0)), 0.0) and world.cooldown > 0.06, tag + " 新主发弹丸确实生成于队尾且进入正常射击冷却")

		# 2b) 多射线齐射（扇射 3 弹）在仅剩 2 个可回收槽位时，后发射线绝不挤出同轮已生成弹丸
		world.board.owned["扇射"] = 1
		world.board.equip(true, 0, "扇射")
		world.plan = world.board.compile_plan()
		world.shots.clear()
		for _bi in (cap - 2):
			world.shots.append({"p": world.pilot, "v": Vector2.ZERO, "burn_zone": true, "life": 1.0, "max_life": 2.0, "center": world.pilot, "radius": 40.0, "damage": 5.0, "phase": 0.0, "omega": 1.0, "count": 5, "tick_cd": 0.2, "tick_interval": 0.25, "remaining": 999.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 0.40, "remaining": 100.0, "damage": 15.0, "flight_time": 0.8, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 0.80, "remaining": 100.0, "damage": 15.0, "flight_time": 0.4, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.cooldown = 0.0
		world.reload_left = 0.0
		world.ammo = world.plan.capacity
		world.fire()
		var fresh_count := 0
		var burn_count := 0
		for s in world.shots:
			if bool(s.get("burn_zone", false)):
				burn_count += 1
			elif is_equal_approx(float(s.get("flight_time", -1.0)), 0.0):
				fresh_count += 1
		check(world.shots.size() == cap and burn_count == cap - 2 and fresh_count == 2 and world.ammo == world.plan.capacity - world.plan.cost, tag + " 扇射多弹只占可用槽位且同轮齐射互不挤出")

		# 2c) 84 槽全部为保护弹（零可回收槽）→ 零出膛兜底：不扣弹药、不进换弹、不播枪声、只给 0.06s 重试冷却
		world.shots.clear()
		for _pi in cap:
			world.shots.append({"p": world.pilot, "v": Vector2.ZERO, "burn_zone": true, "life": 1.5, "max_life": 2.0, "center": world.pilot, "radius": 40.0, "damage": 5.0, "phase": 0.0, "omega": 1.0, "count": 5, "tick_cd": 0.2, "tick_interval": 0.25, "remaining": 999.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.cooldown = 0.0
		world.reload_left = 0.0
		world.ammo = world.plan.cost
		var sfx_before: int = world.sfx.play_count
		var pair_before: int = world.pair_id
		world.fire()
		check(world.shots.size() == cap and world.ammo == world.plan.cost and world.reload_left == 0.0, tag + " 零可回收槽时不空耗弹药、不误触发换弹")
		check(is_equal_approx(world.cooldown, 0.06) and world.sfx.play_count == sfx_before and world.pair_id == pair_before, tag + " 零出膛仅给 0.06s 重试冷却且不播空枪声")

		# 2d) 贴墙枪口越界导致零出膛 → 同样不空耗弹药、不播枪声
		world.shots.clear()
		var fld: Rect2 = world.active_field() if is_arena else world.FIELD
		world.pilot = Vector2(fld.end.x - 2.0, fld.get_center().y)
		world.aim = Vector2.RIGHT
		world.cooldown = 0.0
		world.reload_left = 0.0
		world.ammo = world.plan.cost
		sfx_before = world.sfx.play_count
		world.fire()
		check(world.shots.is_empty() and world.ammo == world.plan.cost and world.reload_left == 0.0 and is_equal_approx(world.cooldown, 0.06) and world.sfx.play_count == sfx_before, tag + " 贴墙枪口越界零出膛时不空耗弹药")

	V510Audio.muted = muted_before
	training.free()
	a.free()

func _test_v095_perf_and_modularization() -> void:
	const ArenaScript = preload("res://scripts/arena.gd")
	const LabScene = preload("res://scenes/lab.tscn")
	const DisplayScript = preload("res://scripts/instruments.gd")
	const PatternScript = preload("res://scripts/pattern.gd")

	# 1) SpatialGrid 80px 均匀网格插入、O(1) 桶查询与脏格清空
	var grid := Circuit.SpatialGrid.new()
	grid.insert(7, Vector2(200, 160), 22.0)
	grid.insert(9, Vector2(960, 520), 18.0)
	check(7 in grid.bucket(Vector2(215, 170)) and 9 not in grid.bucket(Vector2(215, 170)), "v0.95 SpatialGrid 精准命中所在格并隔离远距格")
	check(9 in grid.bucket(Vector2(960, 520)), "v0.95 SpatialGrid 命中远距目标格")
	grid.clear()
	check(grid.bucket(Vector2(215, 170)).is_empty() and grid.dirty.is_empty(), "v0.95 SpatialGrid 仅清理脏格且彻底归零")

	# 2) Display 预烘焙弹丸/星形贴图 + fast_star_points 顶点与 Pattern.star_points 精确一致
	var btex: ImageTexture = DisplayScript._ensure_bullet_tex()
	var stex: ImageTexture = DisplayScript._ensure_star_tex()
	check(btex != null and btex.get_width() == 32 and stex != null and stex.get_width() == 40, "v0.95 预烘焙圆弹与星弹 GPU 贴图就绪")
	var p_ref := PatternScript.star_points(Vector2(300, 200), 12.0, 1.37)
	var p_fast := DisplayScript.fast_star_points(Vector2(300, 200), 12.0, 1.37)
	var star_match := p_ref.size() == p_fast.size()
	for si in p_ref.size():
		if p_ref[si].distance_to(p_fast[si]) > 0.002:
			star_match = false
	check(star_match, "v0.95 fast_star_points 查表旋转与 Pattern.star_points 误差 < 0.002px")

	# 3) Fusion.resolve() 空间分桶与配对哈希：25 对（625 组合 > 旧 320 截断）全部精准融合零漏判
	var a := ArenaScript.new()
	a.skip_profile_save = true
	a.bot_control = true
	root.add_child(a)
	a.set_physics_process(false)
	a.setup_run(0, 1, 9501)
	a.budget.set_tier(2)
	check(a.budget.effective_max_shots() == 240, "v0.95 高配档支持 240 发同屏弹幕")
	a.shots.clear()
	a.fusions = 0
	var f_rule := {"contact": "body", "scope": "pair", "gain": 1.5, "range_scale": 3.0}
	for pk in range(1, 26):
		var fp := Vector2(180.0 + float(pk % 5) * 160.0, 180.0 + float(pk / 5) * 90.0)
		a.launch(fp, Vector2.RIGHT * 240.0, {"tone": "red", "pair": pk, "rule": f_rule}, 10.0)
		a.shots[-1].trail = [fp - Vector2(6, 0)]
		a.launch(fp + Vector2(2, 0), Vector2.LEFT * 240.0, {"tone": "blue", "pair": pk, "rule": f_rule}, 10.0)
		a.shots[-1].trail = [fp + Vector2(8, 0)]
	a.Fusion.resolve(a)
	check(a.fusions == 25 and a.shots.size() == 25 and a.shots[0].tone == "purple", "v0.95 25 对红蓝弹（625 组合）零漏判 100% 融合")

	# 4) 180 发混合弹幕（普通弹/星弹/自定义外观/拖尾）在战役与靶场双端高密合批绘制零报错
	var training := LabScene.instantiate()
	root.add_child(training)
	training.set_physics_process(false)
	training.simulation = false
	training.budget.set_tier(2)
	var vis := {"shape": "sword", "accent": "aura_arc", "palette": "jade", "trail_fx": "ribbon", "scale": 1.0, "spin": 0.0}
	for world in [a, training]:
		world.shots.clear()
		var fld: Rect2 = world.active_field() if world == a else world.FIELD
		for k in 180:
			var pt := Vector2(fld.position.x + 60.0 + float(k % 18) * 32.0, fld.position.y + 40.0 + float(k / 18) * 20.0)
			var spec := {"star": k % 5 == 0, "visual": vis if k % 7 == 0 else {}}
			world.launch(pt, Vector2.RIGHT * 260.0, spec, 14.0)
			world.shots[-1].trail = [pt - Vector2(18, 0), pt - Vector2(9, 0)]
		world.sparks.append({"p": fld.get_center(), "v": Vector2(40, -60), "life": 0.2})
		world.queue_redraw()
	await process_frame
	check(a.shots.size() == 180 and training.shots.size() == 180, "v0.95 战役与靶场 180 发高密混合弹幕合批渲染无错通过")
	training.free()
	a.free()
