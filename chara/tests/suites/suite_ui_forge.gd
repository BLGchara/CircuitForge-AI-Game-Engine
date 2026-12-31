extends RefCounted
# 主界面设置持久化、窗口校验、试制工坊、双审核 API 与 v0.57–v0.60 回归测试套件

const Circuit = preload("res://scripts/circuit.gd")
const OVER_WATTS := {"name":"满幅","watts":4,"steps":[
	{"op":"split","count":9,"angle":1,"ratio":1.0}, {"op":"damage","mult":3.0}
]}

static func _v510_check_settings(ctx: SceneTree, actual: Dictionary, expected: Dictionary, stage: String) -> void:
	for key in ctx.V510Prefs:
		ctx.check(actual.has(key) and actual[key] == expected[key], stage + " · " + key)

static func _v510_profile(ctx: SceneTree, path: String, backup: String) -> void:
	ctx.V510Profile.save_profile({}, path)
	ctx.V510Profile.save_settings({"show_telemetry": true}, path)
	ctx.check(ctx.V510Profile.load_profile(path).show_telemetry, "空 JSON 旧档可保存第一项偏好")
	var old = {
		"runs": 31, "victories": 7, "best_wave": 11, "best_dps": 89.5, "total_kills": 535,
		"best_grade": "S+", "forged_count": 6, "tutorial_done": true, "cheat_unlocked": false,
		"unlocked_modules": Circuit.STARTER_UNLOCKED + ["索敌"], "achievements": ["shop_vip", "first_boss"],
		"future_field": ["保留"]
	}
	var defaults = ctx.V510Profile.empty_data()
	ctx.check(ctx.V510Profile.SETTINGS_KEYS.size() == 14 and ctx.V510Prefs.has_all(ctx.V510Profile.SETTINGS_KEYS), "设置白名单仅包含指定十四项")
	ctx.check(ctx.V510Profile.save_profile(old, path), "创建无设置项的旧档")
	_v510_check_settings(ctx, ctx.V510Profile.load_profile(path), defaults, "旧档回填默认值")
	var patch = ctx.V510Prefs.duplicate()
	patch.merge({"runs": 0, "tutorial_done": false, "achievements": [], "cheat_unlocked": true, "unlocked_modules": [], "other": 42})
	var saved = ctx.V510Profile.save_settings(patch, path)
	ctx.check(saved.runs == 31 and not saved.cheat_unlocked and saved.tutorial_done and saved.achievements == old.achievements, "拒绝夹带进度和口令修改")
	_v510_check_settings(ctx, saved, ctx.V510Prefs, "保存返回值")
	_v510_check_settings(ctx, ctx.V510Profile.load_profile(path), ctx.V510Prefs, "十二项重新读盘")
	var reset = ctx.V510Profile.reset_settings_to_default(path)
	_v510_check_settings(ctx, reset, defaults, "默认设置返回值")
	_v510_check_settings(ctx, ctx.V510Profile.load_profile(path), defaults, "重置后读盘")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for key in old:
		ctx.check(raw.get(key) == old[key], "重置原样保留存盘字段 " + key)
	ctx.check(not raw.has("other"), "设置补丁拒绝非白名单字段")
	saved = ctx.V510Profile.save_settings({"perf_tier": 7, "bgm_volume": 99.0, "sfx_volume": -1.0}, path)
	ctx.check(saved.perf_tier == 2 and saved.bgm_volume == 1.0 and saved.sfx_volume == 0.2, "档位上限、音乐上限与音效下限")
	saved = ctx.V510Profile.save_settings({"perf_tier": -2, "bgm_volume": 0.0, "sfx_volume": 2.0}, path)
	ctx.check(saved.perf_tier == 0 and saved.bgm_volume == 0.2 and saved.sfx_volume == 1.0, "档位下限、音乐下限与音效上限")
	saved = ctx.V510Profile.save_settings({"bgm_volume": 0.38, "sfx_volume": 0.71, "perf_tier": null}, path)
	ctx.check(saved.bgm_volume == 0.4 and saved.sfx_volume == 0.8 and saved.perf_tier == 0, "非整档音量就近取档，非法类型不覆盖有效值")
	ctx.V510Profile.save_settings(ctx.V510Prefs, path)
	var fresh = ctx.V510Profile.switch_to_newcomer(path, backup)
	ctx.check(ctx.V510Profile.is_newcomer_state(fresh) and FileAccess.file_exists(backup), "新人体验档和原档备份独立")
	_v510_check_settings(ctx, fresh, ctx.V510Prefs, "切到新人")
	# 在新人档改动每一个偏好，确保恢复时不会从旧备份反向覆盖。
	var changed = ctx.V510Profile.reset_settings_to_default(path)
	var restored = ctx.V510Profile.restore_veteran_backup(path, backup)
	ctx.check(restored.restored and not FileAccess.file_exists(backup) and restored.profile.runs == 31 and restored.profile.unlocked_modules == old.unlocked_modules, "原档进度恢复")
	_v510_check_settings(ctx, ctx.V510Profile.load_profile(path), changed, "保留新人档最新设置")

static func _v510_audio(ctx: SceneTree) -> void:
	var audio = ctx.V510Audio.new()
	ctx.root.add_child(audio)
	# 无头音频池默认为空，补两个测试播放器以验证现有实例也收到音量更新。
	for i in 2:
		var player = AudioStreamPlayer.new()
		audio.add_child(player)
		audio.players.append(player)
	audio.bgm_player = AudioStreamPlayer.new()
	audio.add_child(audio.bgm_player)
	audio.set_bgm("title")
	for i in 5:
		var level = (i + 1) / 5.0
		var db = -20.0 + i * 4.5
		var music_db = -28.0 + i * 4.5
		ctx.V510Audio.apply_audio_prefs({"sfx_volume": level, "bgm_volume": level, "bgm_track": "main_3", "bgm_title_mode": "loop" if i % 2 == 0 else "sequence",
			"sfx_muted": i % 2 == 0, "bgm_muted": i % 2 == 1}, audio)
		ctx.check(ctx.V510Audio.muted == (i % 2 == 0) and ctx.V510Audio.bgm_muted == (i % 2 == 1) and ctx.V510Audio.selected_bgm == "main_3", "音效与音乐独立静音 %d" % i)
		ctx.check(ctx.V510Audio.sfx_level == level and is_equal_approx(ctx.V510Audio.volume_db, db) and is_equal_approx(audio.players[0].volume_db, db) and is_equal_approx(audio.players[1].volume_db, db), "音效池即时更新 %d" % i)
		ctx.check(ctx.V510Audio.bgm_level == level and is_equal_approx(ctx.V510Audio.bgm_volume_db, music_db) and is_equal_approx(audio.bgm_player.volume_db, music_db), "配乐播放器即时更新 %d" % i)
	# v0.94 专项校验：9 首情境 OGG + 3 角色技能 OGG + 分阶段切歌 + 主页轮播/单曲 + 暂停压低
	ctx.V510Audio.ensure_samples()
	ctx.V510Audio.ensure_bgm()
	for tid in ["main_1", "main_2", "main_3", "fight_1", "fight_2", "fight_3", "boss_1", "boss_2", "saferoom"]:
		var bi: Dictionary = ctx.V510Audio.bgm_info(tid)
		ctx.check(String(bi.get("source", "")) == "custom" and float(bi.get("duration_sec", 0.0)) > 120.0, "v0.94 外部配乐就绪 " + tid)
	for sid in ["skill_vanguard", "skill_prism", "skill_striker"]:
		var si: Dictionary = ctx.V510Audio.sample_info(sid)
		ctx.check(String(si.get("source", "")) == "custom" and float(si.get("duration_sec", 0.0)) > 0.5, "v0.94 角色专属技能音效就绪 " + sid)
	ctx.check(float(ctx.V510Audio.sample_info("skill_striker").get("duration_sec", 0.0)) <= 0.85, "v0.94 绯刃技能音效精准截取前半段（≤0.85s）")
	ctx.check(ctx.V510Audio.combat_track_for_wave(1, 8, false) == "fight_1" and ctx.V510Audio.combat_track_for_wave(2, 8, false) == "fight_1", "v0.94 前段战区不每回合切歌")
	ctx.check(ctx.V510Audio.combat_track_for_wave(3, 8, false) == "fight_2" and ctx.V510Audio.combat_track_for_wave(5, 8, false) == "fight_2", "v0.94 中段战区稳定保持 fight_2")
	ctx.check(ctx.V510Audio.combat_track_for_wave(6, 8, false) == "fight_3" and ctx.V510Audio.combat_track_for_wave(7, 8, false) == "fight_3", "v0.94 终段战区稳定保持 fight_3")
	ctx.check(ctx.V510Audio.combat_track_for_wave(1, 8, true) == "fight_1" and ctx.V510Audio.combat_track_for_wave(3, 8, true) == "fight_1" and ctx.V510Audio.combat_track_for_wave(4, 8, true) == "fight_2" and ctx.V510Audio.combat_track_for_wave(7, 8, true) == "fight_3", "v0.94 无尽模式每 3 波切换阶段曲")
	ctx.check(ctx.V510Audio.boss_track_for("hive_sovereign", 8, false) == "boss_1" and ctx.V510Audio.boss_track_for("starfall_seraph", 8, false) == "boss_2" and ctx.V510Audio.boss_track_for("commander", 4, true) == "boss_2", "v0.94 首领双曲按首领类型与中首领分流")
	audio.set_bgm_duck(true)
	ctx.check(is_equal_approx(audio._duck_target, -6.5), "v0.94 暂停与界面自动轻降背景音乐 -6.5dB")
	audio.set_bgm_duck(false)
	ctx.check(is_equal_approx(audio._duck_target, 0.0), "v0.94 关闭菜单恢复配乐音量")
	# 主界面配乐与战斗配乐完全独立静音验证
	ctx.V510Audio.apply_audio_prefs({"bgm_muted": true, "combat_bgm_muted": false, "bgm_track": "main_1"}, audio)
	audio.set_bgm("title")
	ctx.check(audio.active_bgm_id == "", "主页配乐静音时不播放主界面配乐")
	audio.set_bgm("fight_1")
	ctx.check(audio.active_bgm_id == "fight_1", "静音主界面配乐后，战斗配乐仍正常播放")
	ctx.V510Audio.apply_audio_prefs({"bgm_muted": false, "combat_bgm_muted": true, "bgm_track": "main_1"}, audio)
	audio.set_bgm("fight_2")
	ctx.check(audio.active_bgm_id == "", "静音战斗配乐时不播放战区曲")
	audio.set_bgm("saferoom")
	ctx.check(audio.active_bgm_id == "", "静音战斗配乐时不播放安全屋曲")
	audio.set_bgm("title")
	ctx.check(audio.active_bgm_id == "main_1", "静音战斗配乐不影响主界面主题配乐")
	ctx.V510Audio.apply_audio_prefs({"bgm_muted": false, "combat_bgm_muted": false, "bgm_track": "main_1"}, audio)
	audio.free()

static func _v510_item(ctx: SceneTree, game: Node2D, id: String) -> void:
	var tab: int = game.settings_tab_for_item(id)
	if tab >= 0 and game.settings_tab != tab:
		ctx._v53_click(game, game.settings_tab_rect(tab).get_center())
	ctx._v53_click(game, game.settings_item_rect(id).get_center())

static func _v510_layout(ctx: SceneTree, game: Node2D) -> void:
	ctx.check(game.SETTINGS_CARD == Rect2(128, 56, 1024, 608) and Rect2(0, 0, 1280, 720).encloses(game.SETTINGS_CARD), "设置外框单屏可见")
	var title_rects_locked = [
		game.title_btn(0), game.title_btn(1), game.title_btn(2), game.title_btn(3),
		game.tech_tree_btn(), game.handbook_btn(), game.tutorial_badge_btn(), game.newcomer_badge_btn(),
		game.bgm_badge_btn(), game.bgm_mode_btn(), game.library_button(), game.profile_badge_btn()
	]
	ctx.check(not game.studio_unlocked and game.title_btn(2).size.x == 324.0, "v1.0 主界面默认隐藏声画试听按钮，游戏设置铺满整行")
	for ti in title_rects_locked.size():
		ctx.check(Rect2(0, 0, 1280, 720).encloses(title_rects_locked[ti]), "默认标题控件在屏内 %d" % ti)
		for tj in range(ti + 1, title_rects_locked.size()):
			ctx.check(not title_rects_locked[ti].intersects(title_rects_locked[tj]), "默认标题控件无重叠 %d 与 %d" % [ti, tj])
	game.studio_unlocked = true
	var title_rects = [
		game.title_btn(0), game.title_btn(1), game.title_btn(2), game.title_btn(3),
		game.audio_studio_btn(), game.tech_tree_btn(), game.handbook_btn(), game.tutorial_badge_btn(), game.newcomer_badge_btn(),
		game.bgm_badge_btn(), game.bgm_mode_btn(), game.library_button(), game.profile_badge_btn()
	]
	for ti in title_rects.size():
		ctx.check(Rect2(0, 0, 1280, 720).encloses(title_rects[ti]), "标题控件在屏内 %d" % ti)
		for tj in range(ti + 1, title_rects.size()):
			ctx.check(not title_rects[ti].intersects(title_rects[tj]), "标题控件无重叠 %d 与 %d" % [ti, tj])
	game.studio_unlocked = false
	ctx.check(game.SETTINGS_ITEMS.size() == 24, "左导航设置页全部交互区域可定位")
	for ti in game.SETTINGS_TABS.size():
		var tr: Rect2 = game.settings_tab_rect(ti)
		ctx.check(game.SETTINGS_NAV_RECT.encloses(tr), "左导航标签在导航栏内 %d" % ti)
		var tab_rects: Array[Rect2] = []
		for id in game.SETTINGS_ITEMS:
			if game.settings_tab_for_item(id) not in [-1, ti]:
				continue
			var r: Rect2 = game.settings_item_rect(id)
			ctx.check(r.has_area() and game.SETTINGS_CARD.encloses(r), "设置按钮在外框内 " + id)
			for prev in tab_rects:
				ctx.check(not prev.intersects(r), "分页 %d 设置按钮无重叠 %s 与 %s" % [ti, id, prev])
			tab_rects.append(r)
	for track in ctx.V510Audio.BGM_TRACKS:
		ctx.check(game.font.get_string_size(track.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= 262, "曲目副标不遮挡箭头 " + track.name)

static func _v510_dialogs(ctx: SceneTree, game: Node2D, api: String) -> void:
	var modal: CanvasLayer = game.nl_modal
	var esc = InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	ctx.check("未配置" in modal.api_status.text, "独立的 API 配置初始为空")
	_v510_item(ctx, game, "api")
	ctx.check(modal.is_open and modal.api_only and modal.subdialog.is_visible_in_tree() and not modal.card.is_visible_in_tree() and not modal.save_current_to_library(), "只开放配置，不暴露或允许打造")
	modal.url_input.grab_focus()
	ctx.root.push_input(esc, true)
	ctx.check(not modal.is_open and not modal.api_only and not modal.visible and game.settings_open and not game.quit_prompt, "第一次 Esc 只关闭 API 子窗")
	ctx.root.push_input(esc, true)
	ctx.check(not game.settings_open and not game.quit_prompt, "第二次 Esc 关闭设置，未弹出退出确认")
	ctx._v53_click(game, game.title_btn(2).get_center())
	_v510_item(ctx, game, "api")
	modal._preset(4)
	_v59_buttons(ctx, modal.subdialog)["取消   Esc"].pressed.emit()
	ctx.check(not modal.is_open and not modal.api_only and game.settings_open and not FileAccess.file_exists(api), "取消独立配置不落盘")
	for state in ["error", "connected"]:
		_v510_item(ctx, game, "api")
		modal._preset(4)
		# 仅模拟连接结果，不发 HTTP 请求，不使用任何真实密钥。
		modal.test_state = state
		_v59_buttons(ctx, modal.subdialog)["保存并关闭"].pressed.emit()
		ctx.check(not modal.is_open and not modal.api_only and game.settings_open and ctx.V59Api.load_config(api).status == state, "保存独立配置并回到设置 " + state)
		ctx.check(("已连接" if state == "connected" else "异常") in modal.api_status.text, "API 状态即时刷新 " + state)
	_v510_item(ctx, game, "cheat")
	ctx.check(game.cheat_open and game.cheat_input == "chara" and is_instance_valid(game.cheat_edit) and game.cheat_edit.visible and game.cheat_edit.text == "chara" and not game.settings_open and not game.quit_prompt, "v1.0 从设置进入兑换码窗自动预填 chara")
	ctx._v53_key(game, KEY_ESCAPE)
	ctx.check(not game.cheat_open and not game.cheat_edit.visible, "v1.0 Esc 关闭兑换码窗并隐藏输入框")
	# 未兑换「音效」前，点击旧试听区与按 F8 均不打开声画试听台
	ctx._v53_key(game, KEY_F8)
	ctx.check(not game.studio_unlocked and not game.audio_studio.is_open, "v1.0 未输入音效兑换码时 F8 与主界面试听入口均隐藏锁定")
	# 兑换「音效」后本次进入显示试听按钮，且绝不持久化到存档（下次打开仍隐藏）
	game.open_cheat_dialog()
	ctx.check(game.activate_cheat_code("音效") and game.studio_unlocked and not game.cheat_open and not game.cheat_edit.visible, "v1.0 兑换码输入「音效」后当次激活主界面声画试听入口")
	ctx._v53_click(game, game.audio_studio_btn().get_center())
	ctx.check(game.audio_studio.is_open, "v1.0 激活后点击主界面声画试听按钮正常打开")
	game.audio_studio.close_studio()
	ctx.check(not ctx.V510Profile.load_profile(game.profile_path).has("studio_unlocked"), "v1.0 音效兑换码仅限本次会话生效，不写入持久存档")
	game.studio_unlocked = false
	ctx._v53_click(game, game.library_button().get_center())
	ctx.check(modal.is_open and modal.mode == "library" and modal.lib_row.is_visible_in_tree() and not modal.forge_page.visible, "独立配置关闭后正常打开只读仓库")
	modal.close_modal()
	ctx._v53_click(game, game.title_btn(2).get_center())
	_v510_item(ctx, game, "done")
	ctx.check(not game.settings_open and not game.quit_prompt, "完成返回标题")

static func _v510_modes(ctx: SceneTree, game: Node2D, path: String) -> void:
	ctx.V510Audio.apply_audio_prefs({})
	game.launch_campaign()
	var arena: Node2D = game.active_mode
	arena.set_physics_process(false)
	ctx.check(arena.profile_path == path and arena.fullscreen and not arena.show_aim_guide and arena.show_telemetry and arena.guide_enabled, "战役继承显示及操作偏好")
	ctx.check(arena.budget.tier_index == 0 and arena.beam.max_paths == 14 and not arena.high_fx, "战役启动即应用节能档与光路上限")
	ctx.check(not arena.shake_enabled and not arena.blast_shake_enabled, "战役继承两个抖动开关")
	arena.hurt_player(1.0)
	ctx.check(arena.shake_trauma == 0.0 and arena.hitstop_t == 0.0, "总震屏关闭时受击没有震屏和顿帧")
	ctx.check(ctx.V510Audio.muted and ctx.V510Audio.bgm_muted and ctx.V510Audio.selected_bgm == "main_2" and ctx.V510Audio.bgm_level == 0.4 and ctx.V510Audio.sfx_level == 1.0, "战役独立恢复音乐与音效")
	ctx._v53_key(arena, KEY_ESCAPE)
	ctx._v53_click(arena, arena.settings_menu_btn(1).get_center())
	for i in [1, 2, 3, 4, 5, 6, 7]:
		ctx._v53_click(arena, arena.settings_btn(i).get_center())
	ctx._v53_click(arena, arena.settings_blast_shake_btn().get_center())
	ctx._v53_click(arena, arena.settings_combat_bgm_btn().get_center())
	ctx._v53_click(arena, arena.settings_bgm_btn().get_center())
	ctx.check(not arena.fullscreen and arena.show_aim_guide and not arena.show_telemetry and not arena.guide_enabled, "暂停设置即时更新显示与辅助")
	ctx.check(arena.shake_enabled and arena.blast_shake_enabled and arena.high_fx and arena.beam.max_paths == 24, "暂停设置即时更新手感与预算")
	ctx.check(not ctx.V510Audio.muted and not ctx.V510Audio.bgm_muted and not ctx.V510Audio.combat_bgm_muted and ctx.V510Audio.selected_bgm == "main_1", "暂停设置恢复音乐与音效")
	_v510_check_settings(ctx, ctx.V510Profile.load_profile(path), ctx.V510Prefs, "无头战役禁止回写")
	arena.setup_tutorial()
	ctx.check(not arena.guide_enabled and not arena.show_aim_guide and arena.show_telemetry and arena.beam.max_paths == 14 and ctx.V510Audio.muted, "新手关继承偏好并屏蔽重复提示")
	arena.setup_run(1, 2, 510)
	ctx.check(arena.guide_enabled and not arena.tutorial_mode, "教程后重开战役恢复可选提示")
	game.show_title()
	ctx.V510Audio.apply_audio_prefs({})
	ctx._v53_click(game, game.title_btn(1).get_center())
	var training: Node2D = game.active_mode
	ctx.check(training.profile_path == path and training.budget.tier_index == 0 and training.beam.max_paths == 14, "靶场启动应用性能预算")
	ctx.check(not training.show_aim_guide and training.show_telemetry, "靶场继承瞄准线与遥测")
	ctx.check(ctx.V510Audio.muted and ctx.V510Audio.bgm_muted and ctx.V510Audio.selected_bgm == "main_2" and ctx.V510Audio.bgm_level == 0.4 and ctx.V510Audio.sfx_level == 1.0, "靶场独立恢复音乐与音效")
	_v510_check_settings(ctx, training.profile_data, ctx.V510Prefs, "靶场读取完整档案")
	ctx._v53_key(training, KEY_F3)
	ctx.check(not training.show_telemetry and not ctx.V510Profile.load_profile(path).show_telemetry, "靶场 F3 回写临时档案")
	var esc = InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	game._input(esc)
	var click = InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = game.lab_menu_btn(1).get_center()
	game._input(click)
	ctx.check(game.lab_menu and not game.profile_data.fullscreen and not ctx.V510Profile.load_profile(path).fullscreen, "靶场暂停菜单切换全屏并回写")
	click.position = game.lab_menu_btn(2).get_center()
	game._input(click)
	ctx.check(game.mode_name == "title" and not game.profile_data.show_telemetry and not game.profile_data.fullscreen, "返回主页同步靶场改动")

static func _v510_window(ctx: SceneTree) -> void:
	if DisplayServer.get_name() == "headless":
		ctx.quit(1)
		return
	ctx.root.gui_disable_input = true
	var prefix = "user://smoke_v510_window_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path = prefix + ".json"
	var game: Node2D = preload("res://scenes/main.tscn").instantiate()
	game.profile_path = path
	ctx.root.add_child(game)
	game.nl_modal.api_path = prefix + "_api.json"
	game.nl_modal.library_path = prefix + "_library.json"
	_v510_layout(ctx, game)
	await _v510_frame(ctx)
	ctx._v53_click(game, game.title_btn(2).get_center())
	_v510_item(ctx, game, "shake_enabled")
	await _v510_frame(ctx)
	_v510_item(ctx, game, "api")
	await _v510_frame(ctx)
	game.nl_modal.close_modal()
	var title_audio: Node = game.title_sfx
	var old_stream: AudioStream = title_audio.bgm_player.stream
	_v510_item(ctx, game, "track_next")
	_v510_item(ctx, game, "sfx_plus")
	_v510_item(ctx, game, "bgm_minus")
	ctx.check(title_audio.bgm_player.playing and title_audio.bgm_player.stream != old_stream, "实机换曲即时播放")
	ctx.check(is_equal_approx(title_audio.bgm_player.volume_db, -23.5) and is_equal_approx(title_audio.players[-1].volume_db, -2.0), "实机播放器音量即时同步")
	_v510_item(ctx, game, "fullscreen")
	await _v510_frame(ctx)
	ctx.check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN and ctx.V510Profile.load_profile(path).fullscreen, "主页切全屏与持久化")
	_v510_item(ctx, game, "reset")
	await _v510_frame(ctx)
	ctx.check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and not ctx.V510Profile.load_profile(path).fullscreen, "重置同步还原窗口模式")
	_v510_item(ctx, game, "done")
	game.launch_campaign()
	var arena: Node2D = game.active_mode
	arena.set_physics_process(false)
	ctx._v53_key(arena, KEY_ESCAPE)
	ctx._v53_click(arena, arena.settings_menu_btn(1).get_center())
	arena.skip_profile_save = true
	ctx._v53_click(arena, arena.settings_btn(4).get_center())
	ctx.check(arena.show_telemetry and not ctx.V510Profile.load_profile(path).show_telemetry, "禁写时仅改变战役运行状态")
	ctx._v53_click(arena, arena.settings_btn(4).get_center())
	arena.skip_profile_save = false
	for fullscreen in [true, false]:
		ctx._v53_click(arena, arena.settings_btn(1).get_center())
		await _v510_frame(ctx)
		ctx.check(arena.fullscreen == fullscreen and ctx.V510Profile.load_profile(path).fullscreen == fullscreen, "战役显示模式同步回写")
	for i in [2, 3, 4, 5, 6, 7]:
		ctx._v53_click(arena, arena.settings_btn(i).get_center())
	ctx._v53_click(arena, arena.settings_blast_shake_btn().get_center())
	ctx._v53_click(arena, arena.settings_bgm_btn().get_center())
	var saved = ctx.V510Profile.load_profile(path)
	ctx.check(saved.perf_tier == 2 and saved.show_telemetry and not saved.show_aim_guide, "实机战役保存画面与性能")
	ctx.check(saved.sfx_muted and saved.bgm_track == "main_2" and not saved.bgm_muted, "实机战役保存曲目和音效")
	ctx.check(not saved.shake_enabled and not saved.blast_shake_enabled and saved.guide_enabled, "实机战役保存震屏与辅助")
	for i in 2:
		ctx._v53_click(arena, arena.settings_bgm_btn().get_center())
	ctx.check(ctx.V510Profile.load_profile(path).bgm_muted and arena.sfx.bgm_player.playing, "实机静音主页配乐不中断当前战斗配乐")
	ctx._v53_click(arena, arena.settings_combat_bgm_btn().get_center())
	ctx.check(ctx.V510Profile.load_profile(path).combat_bgm_muted and not arena.sfx.bgm_player.playing, "实机静音战斗配乐立即停止局内配乐")
	ctx._v53_key(arena, KEY_ESCAPE)
	ctx._v53_key(arena, KEY_ESCAPE)
	ctx._v53_key(arena, KEY_F3)
	arena.wave = 3
	arena.enter_shop()
	arena.nl_modal.library_path = prefix + "_library.json"
	arena.nl_modal.api_path = prefix + "_api.json"
	arena.nl_modal.input.text = "分裂9发，1度，每发100%"
	arena.open_shop_forge()
	await _v510_frame(ctx)
	ctx.check(arena.nl_modal.auto_save.is_visible_in_tree() and "供电不足" in arena.nl_modal.supply_lbl.text and arena.nl_modal.watts_lbl.get_theme_color("font_color") == arena.nl_modal.Display.GOLD, "实机黑市核定功耗与同步保存同屏显示")
	_check_forge_layout(ctx, arena.nl_modal.forge_page, "黑市试制")
	arena.nl_modal.close_modal(true)
	game.show_title()
	ctx.check(not game.profile_data.show_telemetry and game.profile_data.bgm_muted and not game.title_sfx.bgm_player.playing, "返回标题读取战役最新音乐和 F3 设置")
	game.launch_lab()
	game.active_mode.set_physics_process(false)
	await _forge_window(ctx, game.active_mode.nl_modal, prefix)
	game.free()
	ctx.check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "清理窗口测试档案")
	# 节点释放后留出混音周期，等待音频线程回收切曲时已停止的播放实例。
	await ctx.create_timer(0.3).timeout
	print("Window checks: ",ctx.total,"   Failures: ",ctx.failed)
	ctx.quit(1 if ctx.failed else 0)

static func _check_forge_layout(ctx: SceneTree, parent: Control, area: String) -> void:
	var occupied := []
	var bounds := Rect2(Vector2.ZERO, parent.size)
	var errors := PackedStringArray()
	for c in parent.get_children():
		if not c is Control or not c.visible:
			continue
		var rect: Rect2 = c.get_rect()
		if not bounds.encloses(rect) or occupied.any(func(other): return rect.intersects(other)):
			errors.append(str(c.get("text"), " ", rect))
		occupied.append(rect)
	ctx.check(errors.is_empty(), area + " 控件在边界内且互不重叠 " + " / ".join(errors))

static func _forge_window(ctx: SceneTree, modal: CanvasLayer, prefix: String) -> void:
	const Display = preload("res://scripts/instruments.gd")
	modal.library_path = prefix + "_library.json"
	modal.api_path = prefix + "_api.json"
	modal.input.text = "拳头型子弹"
	modal.open_modal("lab")
	modal.core_sliders.spin.slider.value = 2.4
	await _v510_frame(ctx)
	var elapsed: float = modal.bullet_preview.elapsed
	var tex := Display.get_custom_visual_texture(modal.bullet_preview.visuals[0])
	ctx.check(tex.get_image().get_pixel(32, 32).a > 0.99, "实机回读铁拳纹理中心不透明")
	# 通过窗口的控件命中检测拖动，首帧插入动作后仍应持续接收拖拽事件。
	var slider: HSlider = modal.core_sliders.mult.slider
	var start := slider.get_global_rect().get_center()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = start
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.relative = Vector2(38, 0)
	motion.position = start + motion.relative
	ctx.root.gui_disable_input = false
	ctx.root.push_input(click, true)
	var pressed_watts: int = modal.review.watts
	ctx.root.push_input(motion, true)
	var release := click.duplicate() as InputEventMouseButton
	release.position = motion.position
	release.pressed = false
	ctx.root.push_input(release, true)
	ctx.root.gui_disable_input = true
	ctx.check(pressed_watts > 4 and modal.review.watts > pressed_watts and modal.working_spec.steps.size() == 2
		and modal.working_spec.steps[1].op == "damage" and modal.working_spec.steps[1].mult > 2.0, "窗口拖动伤害滑条连续定瓦且只新增一个动作")
	slider.value = 1.0
	for title in ["寒冰路径","牵引路径","雷电终点","分裂"]:
		modal.quick_add(title, false)
	await _v510_frame(ctx)
	await _v510_frame(ctx)
	ctx.check(modal.bullet_preview.elapsed > elapsed and modal.bullet_preview.is_visible_in_tree(), "实机预览持续推进动画")
	ctx.check(modal.docked_lab and modal.host.is_forge_docked() and modal.host.active_field() == modal.host.DOCK_FIELD, "实机靶场工坊停靠右侧并保留半高靶区")
	_check_forge_layout(ctx, modal.forge_page, "工坊页面")
	_check_forge_layout(ctx, modal.tune_panel, "固定参数栏")
	_check_forge_layout(ctx, modal.tune_content, "滚动效果栏")
	_check_forge_layout(ctx, modal.core_content, "五项核心滑条")
	modal._select_tab(true)
	await _v510_frame(ctx)
	_check_forge_layout(ctx, modal.forge_page, "工坊加积木页签")
	modal._select_tab(false)
	await _v510_frame(ctx)
	ctx.check(modal.tune_scroll.scroll_vertical > 0, "新增玩法后自动滚到末尾参数")
	# 实机验证分阶段模块化编辑视图与单模块微调卡布局零重叠
	modal.select_stage("flight")
	await _v510_frame(ctx)
	_check_forge_layout(ctx, modal.tune_panel, "阶段编辑参数栏")
	_check_forge_layout(ctx, modal.tune_content, "阶段编辑内容区")
	modal.select_step(2, false)
	await _v510_frame(ctx)
	_check_forge_layout(ctx, modal.tune_panel, "单模块微调参数栏")
	_check_forge_layout(ctx, modal.tune_content, "单模块微调内容区")
	modal.select_overview()
	await _v510_frame(ctx)
	modal.toggle_second_visual()
	await _v510_frame(ctx)
	_check_forge_layout(ctx, modal.tune_panel, "双阶段造型参数栏")
	_check_forge_layout(ctx, modal.tune_content, "双阶段造型滚动区")
	modal._use_prompt("伤害3倍，分裂9发，1度，每发100%，铁拳")
	await _v510_frame(ctx)
	_check_forge_layout(ctx, modal.forge_page, "超瓦试制")
	_check_forge_layout(ctx, modal.tune_panel, "超瓦参数栏")
	modal.close_modal(true)

static func _v510_frame(ctx: SceneTree) -> void:
	await ctx.process_frame
	await RenderingServer.frame_post_draw

static func _test_v510_title_settings_and_persistence(ctx: SceneTree) -> void:
	var prefix = "user://smoke_v510_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path = prefix + ".json"
	var backup = ctx.V510Profile.backup_for(path)
	var api = prefix + "_api.json"
	var library = prefix + "_store.json"
	_v510_profile(ctx, path, backup)
	_v510_audio(ctx)
	var game: Node2D = preload("res://scenes/main.tscn").instantiate()
	game.profile_path = path
	ctx.root.add_child(game)
	game.nl_modal.api_path = api
	game.nl_modal.library_path = library
	_v510_layout(ctx, game)
	ctx._v53_click(game, game.title_btn(2).get_center())
	ctx.check(game.settings_open and not game.quit_prompt and game.mode_name == "title", "第三个主按钮进入设置中心")
	await ctx.process_frame
	await ctx.process_frame
	ctx._v53_click(game, game.library_button().get_center())
	ctx.check(game.settings_open and not game.nl_modal.is_open, "设置遮罩阻止点击穿透到顶部仓库")
	for id in ["fullscreen", "show_telemetry", "show_aim_guide", "shake_enabled", "blast_shake_enabled", "guide_enabled"]:
		_v510_item(ctx, game, id)
		ctx.check(game.profile_data[id] == ctx.V510Prefs[id] and ctx.V510Profile.load_profile(path)[id] == ctx.V510Prefs[id], "主页点击并立即写入 " + id)
	for tier in [2, 0, 1, 2, 0]:
		_v510_item(ctx, game, "perf_tier")
		ctx.check(ctx.V510Profile.load_profile(path).perf_tier == tier, "性能档位循环到 %d" % tier)
	_v510_item(ctx, game, "track_prev")
	ctx.check(ctx.V510Audio.selected_bgm == "main_3", "首曲向左循环到末曲")
	_v510_item(ctx, game, "bgm_muted")
	ctx.check(ctx.V510Audio.bgm_muted, "配乐静音")
	_v510_item(ctx, game, "track_next")
	ctx.check(not ctx.V510Audio.bgm_muted and ctx.V510Audio.selected_bgm == "main_1", "静音时向右选曲恢复试听")
	_v510_item(ctx, game, "track_next")
	_v510_item(ctx, game, "bgm_title_mode")
	ctx.check(ctx.V510Audio.bgm_title_mode == "loop", "主页配乐播完模式切换为单曲循环")
	_v510_item(ctx, game, "bgm_muted")
	_v510_item(ctx, game, "combat_bgm_muted")
	ctx.check(ctx.V510Audio.combat_bgm_muted, "战斗与局内配乐独立静音")
	for id in ["bgm_plus", "bgm_minus", "bgm_minus"]:
		_v510_item(ctx, game, id)
	var before: int = game.title_sfx.play_count
	for id in ["sfx_minus", "sfx_plus", "sfx_plus"]:
		_v510_item(ctx, game, id)
	ctx.check(game.title_sfx.play_count == before + 3 and game.title_sfx.last_played.has("ui"), "快速调节音效每档即时试听")
	_v510_item(ctx, game, "sfx_muted")
	_v510_check_settings(ctx, ctx.V510Profile.load_profile(path), ctx.V510Prefs, "主页全部十四项落盘")
	_v510_item(ctx, game, "newcomer")
	ctx.check(ctx.V510Profile.is_newcomer_state(game.profile_data) and FileAccess.file_exists(backup), "设置页切换新人")
	_v510_check_settings(ctx, game.profile_data, ctx.V510Prefs, "设置页切档")
	_v510_item(ctx, game, "newcomer")
	ctx.check(game.profile_data.runs == 31 and not FileAccess.file_exists(backup), "设置页恢复原档")
	await ctx.process_frame
	_v510_dialogs(ctx, game, api)
	_v510_modes(ctx, game, path)
	ctx._v53_click(game, game.title_btn(2).get_center())
	_v510_item(ctx, game, "reset")
	_v510_check_settings(ctx, ctx.V510Profile.load_profile(path), ctx.V510Profile.empty_data(), "主页一键重置")
	ctx.check(game.profile_data.runs == 31 and game.profile_data.tutorial_done and game.profile_data.achievements.size() == 2 and "索敌" in game.profile_data.unlocked_modules, "主页恢复默认保留战绩和解锁进度")
	ctx.check(not ctx.V510Audio.muted and not ctx.V510Audio.bgm_muted and ctx.V510Audio.selected_bgm == "main_1" and ctx.V510Audio.bgm_title_mode == "sequence" and game.toast_timer > 0.0, "恢复默认即时生效并显示提示")
	_v510_item(ctx, game, "close")
	ctx.check(not game.settings_open, "右上角关闭设置")
	ctx._v53_click(game, game.bgm_mode_btn().get_center())
	ctx.check(ctx.V510Profile.load_profile(path).bgm_title_mode == "loop", "标题播完方式快捷按钮切换并落盘")
	ctx._v53_click(game, game.bgm_mode_btn().get_center())
	ctx.check(ctx.V510Profile.load_profile(path).bgm_title_mode == "sequence", "标题播完方式快捷按钮切回轮播")
	for i in 3:
		ctx._v53_click(game, game.bgm_badge_btn().get_center())
	ctx.check(ctx.V510Profile.load_profile(path).bgm_muted and ctx.V510Profile.load_profile(path).bgm_track == "main_3", "标题配乐快捷按钮保存静音与曲目")
	ctx._v53_click(game, game.title_btn(3).get_center())
	ctx.check(game.quit_prompt and not game.settings_open, "第四个主按钮打开退出确认")
	game.free()
	ctx.V510Audio.apply_audio_prefs(ctx.V510Profile.empty_data())
	for file in [path, backup, api, library]:
		if FileAccess.file_exists(file):
			ctx.check(DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) == OK, "清理 v5.10 独立测试文件")

static func test_v59(ctx: SceneTree) -> void:
	var a: Node2D = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	var training: Node2D = preload("res://scenes/lab.tscn").instantiate()
	ctx.root.add_child(training)
	training.set_physics_process(false)
	var path = "user://smoke_v59_store_%d.json" % OS.get_process_id()
	var api = "user://smoke_v59_api_%d.json" % OS.get_process_id()
	for modal in [a.nl_modal, training.nl_modal]:
		modal.library_path = path
		modal.api_path = api
	_test_v59_new_dsl_ops_and_physics(ctx, a, training)
	_test_v59_colloquial_and_unknown_terms(ctx)
	_test_v59_sandbox_audit_pricing_and_autobalance(ctx)
	_test_v59_warehouse_permissions_and_drafts(ctx, a, training, path)
	_test_v59_api_auditor_protocol_and_double_lock(ctx, api)
	_test_v59_glossary_and_modal_subdialogs(ctx, training)
	await _v59_local_http(ctx, training)
	_test_forge_controls(ctx, training)
	a.free()
	training.free()
	for file in [path, api]:
		if FileAccess.file_exists(file):
			ctx.check(DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) == OK, "清理临时仓库与配置")

static func _test_v59_new_dsl_ops_and_physics(ctx: SceneTree, a: Node2D, training: Node2D) -> void:
	var spec = {"name":"脉冲", "watts":6, "steps":[ctx.V59Nova, {"op":"bounce","count":1}, {"op":"pierce","count":1}]}
	ctx.check(ctx.V59Pattern.validate(spec) == "", "三原语可共同编译")
	for step in spec.steps:
		for count in [0, 1.5, 10 if step.op == "nova" else 5]:
			var invalid = spec.duplicate(true)
			invalid.steps = [step.duplicate()]
			invalid.steps[0].count = count
			ctx.check(ctx.V59Pattern.validate(invalid) != "", "新原语整数边界 " + step.op)
		var repeated = spec.duplicate(true)
		repeated.steps = [step.duplicate(),step.duplicate()]
		repeated.steps[0].count = 2
		repeated.steps[1].count = 2
		ctx.check("一次" in ctx.V59Pattern.validate(repeated), "单模块唯一 " + step.op)
	var wide = spec.duplicate(true)
	wide.steps.append({"op":"split","count":3,"angle":20,"ratio":0.1})
	ctx.check("12" in ctx.V59Pattern.validate(wide), "环爆参与分支乘积")
	wide.steps = [{"op":"nova","count":6,"ratio":0.2}]
	ctx.check(not ctx.V57Roster.is_single_use_blueprint(wide), "v7.0 取消单次限制：六向环爆为永久常驻")
	# 独立导出的游戏无需工作台；源码树中若有 Python 预检器则比对白名单。
	var workbench = OS.get_environment("FORGE_DIR")
	var sandbox_path = workbench.path_join("sandbox.py")
	if not workbench.is_empty() and FileAccess.file_exists(sandbox_path):
		var allowed = FileAccess.get_file_as_string(sandbox_path).get_slice("ALLOWED_OPS =", 1).get_slice(")", 0)
		for op in ctx.V59Pattern.RULES:
			ctx.check(("\"" + op + "\"") in allowed, "工作台同步动作 " + op)
	a.setup_run(0, 1, 5901)
	a.props.clear()
	a.obstacles.clear()
	a.mirrors.clear()
	var start = Vector2(240, 360)
	a.enemies = [a.make_enemy("warden", start), a.make_enemy("warden", start+Vector2(100,0))]
	training.reset_lab()
	training.targets = [start, start+Vector2(100,0), Vector2(560,520)]
	for world in [training,a]:
		world.board = Circuit.new()
		world.board.clear_layer(false)
		ctx.check(world.board.install(1, spec) == "", "组合试装")
		world.plan = world.board.compile_plan()
		ctx.check(world.plan.ricochet == 1 and world.plan.pierce == 1 and world.plan.nova == ctx.V59Nova, "弹射与穿透计数编译")
		world.launch(start, Vector2.RIGHT * 200, world.plan, 10.0)
		world.advance_shots(0.01)
		ctx.check(world.shots.size() == 1 and world.shots[0].pierce == 0, "穿透中途维持母弹")
		world.advance_shots(0.5)
		ctx.check(world.shots.size() == 5, "末次命中五向环爆")
		for i in world.shots.size():
			var child: Dictionary = world.shots[i]
			ctx.check(child.nova_child and child.nova.is_empty() and is_equal_approx(child.damage, 3.6) and child.ricochet == 1, "子弹继承属性并切断递归")
			ctx.check(is_equal_approx(Vector2(child.v).angle_to(world.shots[(i+1)%5].v), TAU/5.0), "360° 等角分布")
		for _remaining in world.shots.size():
			world.end_shot(0)
		ctx.check(world.shots.is_empty(), "子弹终结无二次环爆")
		world.launch(Vector2(world.FIELD.end.x-1,360),Vector2.RIGHT*200,world.plan)
		world.advance_shots(0.01)
		ctx.check(world.shots[0].v.x < 0 and world.shots[0].ricochet == 0, "墙面耗尽弹射计数")
		world.shots[0].life = 0.001
		world.advance_shots(0.01)
		ctx.check(world.shots.size() == 5, "到期环爆")
		world.shots.clear()
		world.board = Circuit.new(1)
		world.board.clear_layer(false)
		ctx.check(world.board.install(1,spec) == "", "激光试装")
		world.plan = world.board.compile_plan()
		world.pilot = Vector2(100, 360)
		world.aim = Vector2.RIGHT
		world.ammo = world.plan.capacity
		world.beam_time = 3.0
		world.sustain_beam(0.01)
		ctx.check(world.beam.contacts.size() == 2 and world.shots.size() == 5 and world.shots[0].shard and world.shots[0].v.length() > Circuit.SPEED, "穿透激光末端五向高速光碎针")
		world.sustain_beam(0.01)
		ctx.check(world.shots.size() == 5 and world.beam_nova_wait > 0, "激光终点冷却")
		world.shots.clear()
		world.stop_beam()
		world.pilot = Vector2(world.FIELD.end.x-50, 480)
		world.beam_time = 3.0
		world.sustain_beam(0.01)
		ctx.check(not world.beam.reflections.is_empty(), "自制弹射作用于激光")
		world.stop_beam()
	a.obstacles = [Rect2(268,360,20,40)]
	a.launch(Vector2(266,370), Vector2.RIGHT*200, a.plan)
	a.advance_shots(0.02)
	ctx.check(a.shots.size() == 1 and a.shots[0].v.x < 0, "实弹掩体折返")
	a.shots.clear()
	a.obstacles.clear()
	a.props.append({"id":-12,"p":start,"hp":100.0,"radius":10.0})
	a.launch(start, Vector2.RIGHT*200, {"nova":ctx.V59Nova,"star":true,"chain_lightning":1,"armor_pierce":1,"blast":1})
	a.advance_shots(0.01)
	ctx.check(a.shots.size() == 5 and a.props[0].hp < 100 and a.shots[0].star and a.shots[0].blast == 1 and a.shots[0].armor_pierce == 1 and a.shots[0].chain_lightning == 1, "道具命中环爆继承星形、爆炸、穿甲和链雷")
	a.props.clear()
	a.shots.clear()
	a.phase = "shop"
	a.launch(ctx.V57Shop.DUMMY_POS, Vector2.RIGHT*200, {"nova":ctx.V59Nova})
	a.advance_shots(0.01)
	ctx.check(a.shots.size() == 5 and a.shots[0].p.distance_to(ctx.V57Shop.DUMMY_POS) >= 4.0, "黑市沙袋接触点向外环爆且不立即撞毁")
	a.shots.clear()
	a.launch(Vector2(a.active_field().end.x-1,360), Vector2.RIGHT*200, {"nova":ctx.V59Nova})
	a.advance_shots(0.01)
	a.advance_shots(0.02)
	ctx.check(a.shots.size() == 5 and a.shots.all(func(s): return a.active_field().has_point(s.p)), "撞墙终结内缩环爆且 5 枚子弹全部存活散射")

static func _test_v59_colloquial_and_unknown_terms(ctx: SceneTree) -> void:
	var example = "子弹过去后原地变成五颗子弹向外射击"
	var parsed = ctx.V57Forge.parse(example, "风铃")
	ctx.check(parsed.ok and parsed.audit_status == "approved" and parsed.spec.name == "风铃" and parsed.spec.steps == [{"op":"wait"},ctx.V59Nova], "口语原话产生等待与五向环爆")
	ctx.check(ctx.V57Forge.parse("「黑洞」"+example, "  星\n河试验品六 ").spec.name == "星河试验品", "独立命名优先，剔除控制字符并截断")
	for text in ["飞过去","过去后","飞一段","停顿后","延迟","延时","等待"]:
		ctx.check(ctx.V57Forge.parse(text).spec.steps[0].op == "wait", "延时同义词 " + text)
	for text in ["原地停住","悬停","慢速"]:
		ctx.check(ctx.V57Forge.parse(text).spec.steps[0].factor == 0.4, "悬停同义词 " + text)
	for text in ["原地炸出五颗","环爆5颗","向外散射五发","变成五颗子弹向外射击","四面八方5发"]:
		ctx.check(ctx.V57Forge.parse(text).spec.steps[0] == ctx.V59Nova, "环爆同义词 " + text)
	for text in ["穿透三个","穿刺三次","穿透3次","反弹三次","弹射3次"]:
		var op = ctx.V57Forge.parse(text)
		ctx.check(op.ok and op.spec.steps[0].count == 3 and op.spec.steps[0].op == ("pierce" if text.begins_with("穿") else "bounce"), "同义词 " + text)
	ctx.check(ctx.V57Forge._normalize_cn_digits("一颗二发两枚三个四次五倍六度") == "1颗2发2枚3个4次5倍6度", "中文数字和单位")
	for term in ["冰冻","吸引","穿墙","附着","冻结","召唤","秒杀","无敌","隐身","传染","分身","时间倒流"]:
		var res = ctx.V57Forge.parse("分裂3发并且"+term+"敌人")
		ctx.check(not res.ok and res.audit_status == "needs_external" and term in res.error and res.unknown_terms is PackedStringArray, "未知词不能混入本地审核 " + term)
	for term in ["黑洞","回旋","闪电","雷电","毒雾","吸血"]:
		var res = ctx.V57Forge.parse("分裂3发并且永久"+term+"敌人")
		ctx.check(not res.ok and res.audit_status == "needs_external" and "永久" in res.unknown_terms, "已支持的能力也不允许永久生效 " + term)
	# 分散到四种模块，避免同款超出三枚后折算的万能核心先达到持有上限。
	var twelve = "等待偏折加速重弹".repeat(3)
	var full = ctx.V57Forge.parse(twelve)
	var excess = ctx.V57Forge.parse(twelve + "等待")
	ctx.check(full.ok and full.spec.steps.size() == 12 and not excess.ok and "最多 12 步" in excess.error, "允许十二步，第十三步不能静默截断")

static func _test_v59_sandbox_audit_pricing_and_autobalance(ctx: SceneTree) -> void:
	var before = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var base = ctx.V57Forge.parse("星形")
	var strong = ctx.V57Forge.parse("分裂三发，2度，每发95%")
	ctx.check(strong.ok and strong.frames == 36 and strong.base_single_dmg == 15 and strong.mod_single_dmg > 40 and strong.peak_shots == 3 and strong.sim_ms > 0, "三靶裸枪与试制实射")
	var sim = 2.0 + maxf(0.0, (strong.aoe_ratio - 1.0)*3.8 + (strong.single_ratio - 1.0)*1.6)
	var exp_w = clampi(maxi(int(strong.component_watts), roundi(strong.struct_score*0.4+sim*0.6)), 4, 64)
	ctx.check(strong.watts == exp_w and strong.price > base.price and not strong.single_use and not ctx.V57Roster.is_single_use_blueprint(strong.spec), "实射与组件定瓦公式（含引用模块功耗）且永久常驻")
	var dense = ctx.V57Forge.audit_spec(ctx.V59High)
	ctx.check(dense.ok and is_equal_approx(dense.single_ratio, 9.0) and dense.watts > 16 and dense.watts <= 64, "九倍单体伤害按连续功耗定价")
	var high = ctx.V57Forge.audit_spec(OVER_WATTS)
	ctx.check(not high.ok and high.audit_status == "overpowered" and high.unclamped_watts > 64 and high.watts == 64 and high.tuned_audit.ok, "真实超瓦方案给出调平复审")
	var tune = ctx.V57Forge.auto_balance_spec(OVER_WATTS)
	ctx.check(tune.ok and tune.audit.audit_status == "approved" and tune.audit.unclamped_watts <= 64 and tune.audit.peak_shots <= 48
		and tune.audit.grade in ["S","A","B"] and tune.spec.steps[0].count < 9 and tune.spec.steps[0].ratio < 1.0
		and tune.spec.steps[1].mult < 3.0 and tune.changes_text != "" and OVER_WATTS.steps[0].count == 9 and OVER_WATTS.steps[1].mult == 3.0, "迭代收敛且不修改原件")
	ctx.check(ctx.V57Forge.audit_spec({"steps":[]}).audit_status == "rejected", "无效 DSL 不进入实测")
	var cached = ctx.V57Forge.audit_spec(strong.spec, 9)
	ctx.check(cached.sim_ms == strong.sim_ms and cached.price > strong.price and cached.spec_hash.length() == 64, "实射缓存独立于波次与报价")
	cached.spec.steps[0].count = 2
	ctx.check(not ctx.V57Forge.is_entry_usable(cached) and ctx.V57Forge.audit_spec(strong.spec).spec_hash == strong.spec_hash, "哈希拦截合法范围内的改写，缓存无污染")
	var heavy_cheese = ctx.V57Forge.parse("红蓝融合，拖尾交叉，指定弹对，伤害2.8倍，射程4.5倍，爆炸，重弹")
	ctx.check(heavy_cheese.ok and heavy_cheese.watts >= 8 and "保底" in heavy_cheese.audit_report.breakdown, "低速未触靶高结构组合触发 85% 结构保底防压价")
	ctx.check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == before, "所有临时 Lab 立即释放")

static func _v59_buttons(ctx: SceneTree, control: Node) -> Dictionary:
	var buttons = {}
	for node in control.find_children("*","Button",true,false):
		buttons[node.text] = node
	return buttons

static func _test_v59_warehouse_permissions_and_drafts(ctx: SceneTree, a: Node2D, training: Node2D, path: String) -> void:
	var good = ctx.V57Forge.parse("「测试」反弹2次")
	ctx.check(ctx.V57Forge.save_blueprint(good.spec, good.prompt, path, good).ok, "保存审核元数据")
	var unknown = ctx.V57Forge.parse("分裂3发并且永久冰冻敌人")
	ctx.check(not ctx.V57Forge.save_blueprint(good.spec, "永久冰冻", path).ok and not ctx.V57Forge.save_blueprint(OVER_WATTS, "", path).ok, "存储层拒绝本地未知文本与超标件")
	ctx.check(ctx.V57Forge.save_draft("寒霜","分裂3发并且永久冰冻敌人", unknown.unknown_terms, path).ok, "保存文本草稿")
	var lib = ctx.V57Forge.load_library(path)
	ctx.check(lib.size() == 2 and lib[0].spec.is_empty() and lib[0].audit_source == "none" and not ctx.V57Forge.is_entry_usable(lib[0]) and ctx.V57Forge.is_entry_usable(lib[1]), "草稿与成品双态互斥")
	var forged: Dictionary = lib[1].duplicate(true)
	forged.spec.steps[0].count = 4
	var rewritten: Dictionary = lib[1].duplicate(true)
	rewritten.prompt = "任意修改"
	ctx.check(not ctx.V57Forge.is_entry_usable(rewritten), "原始提示词指纹也参与验证")
	var mixed = lib + [forged, rewritten, {"spec":good.spec, "audit_status":"unaudited"}]
	training.refresh_blueprints(mixed)
	a.refresh_blueprints(mixed)
	ctx.check(training.blueprints.size() == ctx.V57Roster.starter_blueprints().size()+1 and a.shop_blueprints.size() == training.blueprints.size() and a.blueprints.is_empty(), "过滤草稿与指纹不符者，不能免费入局")
	var modal: CanvasLayer = training.nl_modal
	modal.open_modal("library")
	var buttons = _v59_buttons(ctx, modal.lib_row)
	ctx.check(not modal.forge_tab.visible and not modal.api_button.visible and "只读仓库" in modal.status_lbl.text and not buttons.has("删除") and not buttons.has("载入编辑") and buttons.has("查看详情"), "局外只读卡片与顶栏")
	modal.show_forge()
	modal._delete_item("测试")
	modal._delete_item("测试")
	ctx.check(not modal.save_current_to_library() and modal.lib_row.visible and ctx.V57Forge.load_library(path).size() == 2, "隐藏按钮以外仍有权限校验")
	modal.show_details(modal.saved_library[1])
	ctx.check(modal.subdialog.find_children("*","LineEdit",true,false).is_empty() and "36 帧" in modal.detail_lbl.text and "反弹2次" in modal.detail_lbl.text and _v59_buttons(ctx, modal.subdialog).keys() == ["返回仓库"], "详情只读且含原始描述")
	modal.handle_escape()
	modal.show_details(modal.saved_library[0])
	ctx.check("冰冻" in modal.detail_lbl.text and "未审核" in modal.detail_lbl.text, "草稿详情显示未识别词")
	modal.close_modal()
	a.setup_run(0,1,5902)
	a.wave = 3
	a.enter_shop()
	a.credits = 1000
	a.open_shop_forge()
	var shop: CanvasLayer = a.nl_modal
	buttons = _v59_buttons(ctx, shop.lib_row)
	ctx.check(not buttons.has("载入编辑") and not buttons.has("删除") and buttons.has("查看详情") and buttons["未审核·不可合成"].disabled, "黑市草稿不可合成且无编辑")
	shop._load_item(shop.saved_library[0], true)
	ctx.check(a.blueprints.is_empty() and a.credits == 1000 and not a.purchase_custom_blueprint(OVER_WATTS, 6), "黑市拒绝草稿与超标件")
	shop.show_forge()
	shop._use_prompt("分裂9发，1度，每发100%")
	ctx.check(shop.review.ok and shop.review.watts > a.board.limit() - a.board.power() and "当前可用" in shop.supply_lbl.text
		and shop.watts_lbl.get_theme_color("font_color") == shop.Display.GOLD, "黑市合规但当前供电不足时标金")
	shop._use_prompt("分裂3发并且永久冰冻敌人")
	ctx.check(not shop.apply_to_host() and shop.install_btn.text == "申请外接审核", "未知意图禁止购买")
	shop.close_modal(true)
	modal.open_modal("lab")
	modal.show_library()
	buttons = _v59_buttons(ctx, modal.lib_row)
	ctx.check(buttons.has("载入编辑") and buttons.has("删除") and buttons["未审核·不可试射"].disabled, "靶场独占修改删除")
	modal._load_item(modal.saved_library[0],true)
	ctx.check(modal.is_open and modal.lib_row.visible, "草稿不能通过直接调用装入")
	modal._load_item(modal.saved_library[0],false)
	ctx.check(modal.name_input.text == "寒霜" and modal.save_btn.disabled and not modal.apply_to_host(), "草稿回填可改，重复保存禁用")
	modal._use_prompt("伤害3倍，分裂9发，1度，每发100%")
	ctx.check(not modal.apply_to_host() and "调平" in modal.install_btn.text, "调平前禁试射")
	modal._primary()
	ctx.check(modal.review.ok and not modal.save_current_to_library() and modal.save_current_to_library(), "采纳调平与二次确认覆盖")
	modal.show_library()
	ctx.check(ctx.V57Forge.is_entry_usable(modal.saved_library[0]), "草稿改写为已过审配方")
	modal._delete_item("寒霜")
	ctx.check(modal.saved_library.size() == 2, "删除确认第一步")
	modal._delete_item("寒霜")
	ctx.check(modal.saved_library.size() == 1, "确认后删除")
	modal.close_modal()

static func _v59_response(ctx: SceneTree, content: String) -> String:
	return JSON.stringify({"choices":[{"message":{"content":content}}]})

static func _test_v59_api_auditor_protocol_and_double_lock(ctx: SceneTree, path: String) -> void:
	ctx.check(ctx.V59Api.PRESETS.size() == 5, "内置五家预设")
	for preset in ctx.V59Api.PRESETS:
		var req = ctx.V59Api.build_test_request(preset)
		ctx.check(req.error.is_empty() == ("Ollama" in preset.name), "仅本机允许空密钥 " + preset.name)
	var cfg: Dictionary = ctx.V59Api.PRESETS[4].duplicate()
	ctx.check(ctx.V59Api.save_config(cfg,path) and ctx.V59Api.load_config(path) == cfg, "独立临时配置持久化")
	ctx.check(ctx.V59Api.build_test_request({"url":"file:///tmp","model":"test"}).error != "", "拒绝非 HTTP 地址")
	var req = ctx.V59Api.build_audit_request(cfg, "小雨", "穿刺")
	var body: Dictionary = JSON.parse_string(req.body)
	for op in ctx.V59Pattern.RULES:
		ctx.check(op in body.messages[0].content, "外接协议包含白名单 " + op)
	ctx.check("fallback_spec" in body.messages[0].content and "approved:false" in body.messages[0].content and "严禁英文" in body.messages[0].content, "外接审核必须附带中文说明与可玩替代")
	var ok = ctx.V59Api.parse_test_response(0,200,_v59_response(ctx, "OK"),37)
	ctx.check(ok.ok and ok.latency_ms == 37, "200 延迟反馈")
	for pair in [[401,"密钥"],[403,"密钥"],[404,"地址"],[429,"频控"],[503,"服务异常"]]:
		var err = ctx.V59Api.parse_test_response(0,pair[0],"",42)
		ctx.check(not err.ok and pair[1] in err.error, "HTTP 异常 " + str(pair[0]))
	ctx.check("超时" in ctx.V59Api.parse_test_response(HTTPRequest.RESULT_TIMEOUT,0,"",0).error and "网络" in ctx.V59Api.parse_test_response(HTTPRequest.RESULT_CANT_CONNECT,0,"",0).error,"超时与网络失败")
	var model = {"approved":true,"spec":{"name":"建议","watts":1,"steps":[ctx.V59Nova]},"rationale":"用环爆表现散射"}
	var response = _v59_response(ctx, "```json\n" + JSON.stringify(model) + "\n```")
	var verified = ctx.V59Api.parse_and_verify_audit_response(0,200,response,"小雨","散射",4)
	ctx.check(verified.ok and verified.audit_source == "api" and verified.spec.name == "小雨" and verified.spec.watts >= 4
		and verified.spec.watts == ctx.V57Forge.evaluate_balance(verified.spec).watts and verified.ai_note == model.rationale and verified.frames == 36, "外接代码围栏、命名和本地终审")
	model.spec.steps = [{"op":"not_allowed"}]
	ctx.check(ctx.V59Api.parse_and_verify_audit_response(0,200,_v59_response(ctx, JSON.stringify(model)),"","",3).audit_status == "rejected", "外接非法动作被本地拒绝")
	model.spec = OVER_WATTS
	var over = ctx.V59Api.parse_and_verify_audit_response(0,200,_v59_response(ctx, JSON.stringify(model)),"小雨","散射",4)
	ctx.check(not over.ok and over.audit_status == "overpowered" and over.tuned_audit.ok and over.tuned_audit.audit_source == "api", "外接超标调平并保留来源")
	model.approved = false
	ctx.check(ctx.V59Api.parse_and_verify_audit_response(0,200,_v59_response(ctx, JSON.stringify(model)),"","",3).reason == model.rationale, "尊重外接拒绝")
	for wrong in ["{", "[]", "{\"approved\":\"true\"}"]:
		ctx.check(not ctx.V59Api.parse_and_verify_audit_response(0,200,_v59_response(ctx, wrong),"","",3).ok,"畸形审核响应拒绝")

static func _v59_local_http(ctx: SceneTree, training: Node2D) -> void:
	var mock = TCPServer.new()
	var bound = mock.listen(0, "127.0.0.1")
	ctx.check(bound == OK, "回环模拟审核器可用")
	if bound != OK:
		return
	var modal: CanvasLayer = training.nl_modal
	modal.open_modal("lab")
	modal.cfg = {"url":"http://127.0.0.1:%d/v1/chat/completions" % mock.get_local_port(), "provider":"本机 Ollama", "model":"smoke"}
	modal.name_input.text = "冬雨"
	modal._use_prompt("命中敌人后冰冻")
	modal._primary()
	modal._primary()
	ctx.check(modal.busy and modal.install_btn.disabled and modal.find_children("*","HTTPRequest",true,false).size() == 1, "双击只发起一次外接审核")
	var peer: StreamPeerTCP
	var request = ""
	var sent = false
	var until = Time.get_ticks_msec() + 3000
	while modal.busy and Time.get_ticks_msec() < until:
		await ctx.process_frame
		if not peer and mock.is_connection_available():
			peer = mock.take_connection()
		if not peer or sent:
			continue
		peer.poll()
		if peer.get_available_bytes() > 0:
			request += peer.get_utf8_string(peer.get_available_bytes())
		if "description" in request:
			var data = {"approved":true,"spec":{"name":"建议","watts":1,"steps":[{"op":"speed","factor":0.4}]},"rationale":"用慢速近似表现，无法冻结目标。"}
			var json = _v59_response(ctx, JSON.stringify(data))
			var header = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % json.to_utf8_buffer().size()
			sent = peer.put_data((header+json).to_utf8_buffer()) == OK
	await ctx.process_frame
	ctx.check(sent and not modal.busy and modal.review.ok and modal.review.audit_source == "api" and modal.parsed_spec.name == "冬雨", "原生请求、外接解析和本地实射完整链路")
	ctx.check(modal.find_children("*","HTTPRequest",true,false).is_empty(), "成功请求自动释放")
	if not modal.busy and modal.review.ok:
		modal.show_library()
		modal.show_forge()
		ctx.check(modal.review.audit_source == "api" and modal.save_current_to_library(), "切页复用审核结果，不重复发单")
		var record: Dictionary = ctx.V57Forge.load_library(modal.library_path)[0]
		ctx.check(record.audit_source == "api" and record.spec.name == "冬雨" and "慢速" in record.ai_note and record.audit_report.frames == 36, "外接审核与说明持久化")
		ctx.check(modal.save_btn.disabled and "已" in modal.status_lbl.text, "同名同文防重复保存")
		await ctx.process_frame
		ctx.check(modal.report_text.length() > 60 and not modal.name_input.get_rect().intersects(modal.input.get_rect()) and not modal.bullet_preview.get_rect().intersects(modal.preview_lbl.get_rect()), "报告展开且输入框互不遮挡")
	if peer:
		peer.disconnect_from_host()
	var callbacks = []
	ctx.V59Api.run_connection_test(modal,modal.cfg,func(result): callbacks.append(result),0.05)
	until = Time.get_ticks_msec() + 1500
	while callbacks.is_empty() and Time.get_ticks_msec() < until:
		await ctx.process_frame
	await ctx.process_frame
	ctx.check(callbacks.size() == 1 and "超时" in callbacks[0].error and modal.find_children("*","HTTPRequest",true,false).is_empty(), "超时仅回调一次并清理请求")
	modal.close_modal(true)
	mock.stop()

static func _test_forge_controls(ctx: SceneTree, training: Node2D) -> void:
	var modal: CanvasLayer = training.nl_modal
	training.board = Circuit.new()
	training.board.unlimited = true
	modal.name_input.text = ""
	modal.input.text = "拳头型子弹"
	modal.open_modal("lab")
	var preview: Control = modal.bullet_preview
	ctx.check(modal.review.ok and preview.is_visible_in_tree() and preview.size == Vector2(180, 96)
		and preview.visuals[0].label == "铁拳" and not preview.get_rect().intersects(modal.preview_lbl.get_rect()), "打开工坊直接预览矢量铁拳")
	ctx.check(modal.input is TextEdit and modal.input.wrap_mode == TextEdit.LINE_WRAPPING_BOUNDARY and modal.input.size.y >= 50
		and modal.status_lbl.max_lines_visible >= 2 and modal.status_lbl.size.y >= 42, "工坊上下文字区升级为两行换行，长配方与长报错均不截断")
	var labels: Array = modal.tune_panel.find_children("*", "Label", true, false).map(func(l): return l.text)
	var buttons := _v59_buttons(ctx, modal.forge_page)
	ctx.check(modal.tune_panel.find_children("*", "HSlider", true, false).size() == 5 and "伤害倍率" in labels and "子弹尺寸" in labels, "纯外观也有五项手感滑条")
	# v0.97 无彩色 Emoji 审计：检查工坊界面所有 Label / Button 文本均不含杂乱彩色 Emoji
	var emoji_clean := true
	for ctrl in modal.find_children("*", "Control", true, false):
		if ctrl is Label or ctrl is Button:
			var tx: String = str(ctrl.get("text"))
			for bad_e in ["🏛","📦","✨","🎲","📋","📖","⚡","🎨","💾","💥","🌀","🔋","📐","🌐","🛡","⏳","🔒","🪙","🤖","⚠","❌","💡","⚙"]:
				if bad_e in tx:
					emoji_clean = false
	ctx.check(emoji_clean, "v0.97 试制工坊全界面清除彩色 Emoji，保持纯工业极简风格")
	ctx.check("战役 " in modal.craft_ref_lbl.text and "✦核心" in modal.craft_ref_lbl.text and "万能核心 ≤ 6" in modal.BOUNDARY_GUIDE, "v0.97 靶场同步显示战役合成售价参考与万能核心 6 枚上限提示")
	ctx.check("0W" not in str(buttons.keys()) + modal.watts_lbl.text + modal.BOUNDARY_GUIDE and "/ 64 W" in modal.watts_lbl.text
		and "无限电力" in modal.supply_lbl.text and modal.watts_lbl.get_theme_color("font_color") == modal.Display.MINT, "靶场实时功耗条与外观按钮无免费标记")
	# Endfield 大字号与一体化停靠布局检查（全工坊控件字号 ≥ 13px，无重叠）
	var min_font_ok := true
	for ctrl in modal.find_children("*", "Control", true, false):
		if ctrl is Label or ctrl is Button or ctrl is LineEdit or ctrl is CheckBox:
			if ctrl.has_theme_font_size_override("font_size") and ctrl.get_theme_font_size("font_size") < 13:
				min_font_ok = false
	ctx.check(min_font_ok, "试制工坊全控件遵循终末地可读大字号（≥13px）")
	var dock_rects: Array[Rect2] = [
		training.active_field(), training.lab_skill_rect(), training.lab_skill_branch_rect(),
		training.lab_resonance_rect(), modal.tune_panel.get_rect(), modal.card.get_rect()
	]
	var dock_clean: bool = training.is_forge_docked() and training.active_field() == training.DOCK_FIELD and not training.panel_node.visible
	for di in dock_rects.size():
		dock_clean = dock_clean and Rect2(0, 0, 1280, 720).encloses(dock_rects[di])
		for dj in range(di + 1, dock_rects.size()):
			dock_clean = dock_clean and not dock_rects[di].intersects(dock_rects[dj])
	ctx.check(dock_clean, "自由靶场停靠工坊：半高靶区 + 上移技能羁绊 + 底部滑条 + 右侧工坊零重叠")
	var core: Dictionary = modal.core_sliders
	for limits in [["mult",0.5,3.0,0.05], ["factor",0.25,3.0,0.05], ["cost",1,8,1], ["scale",0.75,1.55,0.05], ["spin",0,8,0.2]]:
		var control: HSlider = core[limits[0]].slider
		ctx.check(control.min_value == limits[1] and control.max_value == limits[2] and is_equal_approx(control.step, limits[3]), "核心参数范围与步长 " + limits[0])
	var initial: int = modal.review.watts
	core.mult.slider.value = 1.6
	core.mult.slider.value = 2.0
	ctx.check(modal.review.ok and modal.working_spec.steps.size() == 2 and modal.working_spec.steps[1] == {"op":"damage","mult":2.0}
		and modal.review.watts > initial and ("%d W" % modal.review.watts) in modal.watts_lbl.text, "连续拖动只插入一个伤害动作并实时定瓦")
	core.mult.slider.value = 1.0
	core.factor.slider.value = 1.5
	core.cost.slider.value = 3
	ctx.check(modal.review.ok and modal.working_spec.steps[1].mult == 1.0 and modal.working_spec.steps[2].factor == 1.5 and modal.working_spec.steps[3].cost == 3, "伤害回中、弹速与耗弹自动插入")
	initial = modal.review.watts
	core.scale.slider.value = 1.5
	core.spin.slider.value = 4.0
	ctx.check(preview.visuals[0].scale == 1.5 and preview.visuals[0].spin == 4.0 and modal.review.watts > initial, "尺寸与自转即时更新实弹预览和定瓦")
	buttons["+ 寒冰路径"].pressed.emit()
	ctx.check(modal.review.ok and modal.review.frames == 36 and modal.working_spec.steps[-1] == ctx.V60Ice
		and modal.selected_step_idx == modal.working_spec.steps.size() - 1
		and modal.tune_content.find_children("*", "HSlider", true, false).size() == 8
		and modal.tune_content.get_children().any(func(c): return c is Label and c.text == "寒冰路径 · 半径")
		and modal.quick_buttons["寒冰路径"].text == "✓ 寒冰路径 ×", "快捷玩法自动聚焦模块化微调卡并生成专属滑条与开关态")
	# 模块化微调：在单模块卡里直接切换触发阶段（沿途路径 -> 终点）和元素（寒冰 -> 雷电），芯片自动跨阶段迁移
	var mod_btns := _v59_buttons(ctx, modal.tune_content)
	ctx.check(mod_btns.has("终点") and mod_btns.has("雷电") and mod_btns.has("× 移除") and mod_btns.has("存库"), "单模块微调卡提供触发时机/元素切换、存模块库与独立移除按钮")
	ctx.check(modal._step_stage(modal.working_spec.steps[modal.selected_step_idx], modal.selected_step_idx) == "flight", "v0.97 寒冰路径（沿途路径）正确归入飞行阶段")
	mod_btns["终点"].pressed.emit()
	ctx.check(modal.review.ok and modal.working_spec.steps[modal.selected_step_idx].trigger == "end"
		and modal._step_stage(modal.working_spec.steps[modal.selected_step_idx], modal.selected_step_idx) == "end"
		and "寒冰终点" in modal.preview_lbl.text, "在单模块卡切换触发时机后芯片实时迁移至终点阶段并刷新流程摘要")
	_v59_buttons(ctx, modal.tune_content)["沿途路径"].pressed.emit()
	ctx.check(modal.review.ok and modal.working_spec.steps[modal.selected_step_idx].trigger == "trail", "单模块卡切回沿途路径")
	# 一键删除模块测试：快捷按钮二次点击移除 + 流程条 × 二次确认移除 + 单模块卡 × 移除 + 仅剩 1 步防清空
	modal.quick_buttons["寒冰路径"].pressed.emit()
	ctx.check(modal.review.ok and modal.working_spec.steps.all(func(s): return s.op != "zone")
		and modal.quick_buttons["寒冰路径"].text == "+ 寒冰路径", "快捷积木按钮再次点击直接卸下对应模块")
	modal.quick_buttons["寒冰路径"].pressed.emit()
	var chip_btns := _v59_buttons(ctx, modal.step_chips)
	ctx.check(chip_btns.has("寒冰路径") and chip_btns.has("总览") and chip_btns.has("飞行"), "四阶段流程条为阶段与每个模块生成可选中标签")
	# 流程条就地快速移除（需二次确认防误删）
	var ice_step_i: int = modal._step_index("zone")
	modal._request_chip_remove(ice_step_i)
	ctx.check(modal.pending_chip_remove_idx == ice_step_i and modal.working_spec.steps.any(func(s): return s.op == "zone")
		and _v59_buttons(ctx, modal.step_chips).has("确认×"), "v0.97 流程条首次点 × 进入红色「确认×」状态不直接误删")
	modal._request_chip_remove(ice_step_i)
	ctx.check(modal.review.ok and modal.working_spec.steps.all(func(s): return s.op != "zone") and modal.pending_chip_remove_idx == -1, "v0.97 流程条再次点「确认×」完成移除")
	modal.quick_buttons["寒冰路径"].pressed.emit()
	_v59_buttons(ctx, modal.tune_content)["× 移除"].pressed.emit()
	ctx.check(modal.review.ok and modal.working_spec.steps.all(func(s): return s.op != "zone"), "单模块微调卡点击 × 移除精准删掉当前模块")
	modal.quick_buttons["寒冰路径"].pressed.emit()
	modal.select_overview()
	var steps: Array = modal.working_spec.steps.duplicate(true)
	modal.name_input.text = "寒铁"
	modal.name_input.text_changed.emit(modal.name_input.text)
	ctx.check(modal.review.ok and modal.parsed_spec.name == "寒铁" and modal.parsed_spec.steps == steps, "改名后保留手调数值与新增路径")
	var prior: String = modal.review.spec_hash
	ctx.check(not modal.quick_add("寒冰路径") and modal.review.spec_hash == prior and modal.working_spec == modal.review.spec, "重复场域拒绝后保持有效配方")
	buttons["+ 启用分裂子造型"].pressed.emit()
	ctx.check(preview.visuals.size() == 2 and preview.visuals[1].shape == "ring" and modal.tune_content.find_children("*", "HSlider", true, false).size() == 10, "第二阶段造型加入环与独立尺寸自转")
	# v0.97 目录式选择：点外形按钮弹出包含内置几何/矢量原型/我的收藏的目录，点击「蝶翼」直接命中
	modal.visual_buttons.shape.pressed.emit()
	ctx.check(is_instance_valid(modal.subdialog) and _v59_buttons(ctx, modal.subdialog).has("蝶翼") and _v59_buttons(ctx, modal.subdialog).has("铁拳"), "v0.97 点击外形弹出完整目录而非盲目随机轮换")
	_v59_buttons(ctx, modal.subdialog)["蝶翼"].pressed.emit()
	ctx.check(not is_instance_valid(modal.subdialog) and preview.visuals[1].shape == "butterfly" and preview.visuals[0].label == "铁拳", "分裂子造型目录直选蝶翼不影响主弹")
	modal.second_visual_btn.pressed.emit()
	ctx.check(preview.visuals.size() == 1 and modal.cycle_visual_attr("shape") and preview.visuals[0].label == "猫爪", "移除子造型后主弹从铁拳切换猫爪")
	var seen := {}
	for i in 10 + ctx.V57Forge.CUSTOM_SHAPES.size():
		var vis: Dictionary = preview.visuals[0]
		seen[vis.get("label", vis.shape)] = true
		ctx.check(modal.review.ok and (vis.shape == "custom") == vis.has("primitives") and modal.cycle_visual_attr("shape"), "内置与矢量切换不残留图元 %d" % i)
	ctx.check(seen.size() == 10 + ctx.V57Forge.CUSTOM_SHAPES.size() and seen.has("petal") and seen.has("铁拳"), "外形轮换遍历全部内置和矢量原型")
	modal._use_prompt("星形")
	core.spin.slider.value = 2.0
	ctx.check(modal.working_spec.steps[-1].shape == "crystal" and preview.visuals[0].spin == 2.0, "无外观时调速自动添加棱晶")
	for title in ["寒冰路径","牵引路径","雷电终点","分裂","环爆","燃烧状态","破甲易伤","弹射","穿透","蛇形轨迹","浮游炮"]:
		ctx.check(buttons.has("+ " + title) and modal.quick_add(title) and modal.review.frames == 36 and modal.review.ok, "一键叠加并实射 " + title)
	prior = modal.review.spec_hash
	ctx.check(not core.mult.slider.editable and not modal.quick_add("分裂") and not modal.tune_param(5, "count", 5)
		and modal.review.spec_hash == prior and modal.review.spec == modal.working_spec, "满 12 步拒绝新动作与分支超限，保留已审核版本")
	var prompts := {}
	for i in 4:
		buttons["ECHO 创意随机"].pressed.emit()
		prompts[modal.input.text] = true
		ctx.check(ctx.V57Forge.parse(modal.input.text).ok and modal.review.ok and modal.review.frames == 36
			and not preview.visuals.is_empty() and modal.parsed_spec == modal.working_spec, "ECHO 创意生成联动预览与实射 %d" % i)
	ctx.check(prompts.size() == 4, "连续创意生成提供不同组合")
	# 模板目录直选测试
	buttons["模板目录 ▸"].pressed.emit()
	ctx.check(is_instance_valid(modal.subdialog) and _v59_buttons(ctx, modal.subdialog).size() >= ctx.V57Forge.EXAMPLES.size(), "v0.97 模板目录展示全部内置配方模板")
	modal._close_subdialog()
	# 停靠态超电试用确认：取消保留限电，确认切换无限电力并装入，随后拖动滑条实时同步且靶区可直接开火
	training.board.unlimited = false
	training.board.clear_layer(false)
	training.board.clear_layer(true)
	modal.name_input.text = "超电拳"
	modal._use_prompt("金色拳头，分裂5发，每发55%，伤害2.2倍，寒冰路径")
	ctx.check(modal.review.ok and training.projected_power(modal.parsed_spec) > training.board.limit() and "超出限电" in modal.supply_lbl.text, "停靠工坊准确标示超出限电")
	ctx.check(not modal.apply_to_host() and modal.pending_power_prompt and is_instance_valid(modal.subdialog) and not training.board.unlimited, "超电点击试用弹出切无限电力确认框")
	modal.cancel_unlimited_trial()
	ctx.check(not modal.pending_power_prompt and not is_instance_valid(modal.subdialog) and not training.board.unlimited, "取消超电弹窗保留原限电状态")
	modal.apply_to_host()
	ctx.check(modal.confirm_unlimited_trial() and training.board.unlimited and training.board.grid.has(Circuit.CUSTOM) and training.board.design == modal.parsed_spec and modal.is_open, "确认切换无限电力并原地停靠装入试用")
	core.mult.slider.value = 1.8
	ctx.check(is_equal_approx(training.board.design.steps.filter(func(s): return s.op == "damage")[0].mult, 1.8), "装入试用后拖动滑条实时同步至靶场武器")
	training.shots.clear()
	training.cooldown = 0.0
	var fire_click := InputEventMouseButton.new()
	fire_click.button_index = MOUSE_BUTTON_LEFT
	fire_click.pressed = true
	fire_click.position = training.active_field().get_center()
	ctx.check(training._dock_input(fire_click) and not training.shots.is_empty(), "停靠工坊打开时点击半高靶区直接开火试射")
	# 未保存退出提醒：继续编辑 / 不保存直接退出 / 保存并退出 / 无未保存改动直接退出
	ctx.check(modal.has_unsaved_changes(), "修改后存在未保存草稿标记")
	modal.close_modal()
	ctx.check(modal.is_open and modal.pending_exit_prompt and is_instance_valid(modal.subdialog), "有未保存改动退出时弹出保存提醒")
	_v59_buttons(ctx, modal.subdialog)["继续编辑"].pressed.emit()
	ctx.check(modal.is_open and not modal.pending_exit_prompt and not is_instance_valid(modal.subdialog), "点击继续编辑留在工坊")
	modal.close_modal()
	_v59_buttons(ctx, modal.subdialog)["不保存直接退出"].pressed.emit()
	ctx.check(not modal.is_open and not training.is_forge_docked() and training.active_field() == training.FIELD and training.panel_node.visible, "不保存直接退出恢复完整靶场与电路板")
	modal.open_modal("lab")
	modal.name_input.text = "存退芯"
	modal._use_prompt("重弹，寒冰路径")
	modal.close_modal()
	_v59_buttons(ctx, modal.subdialog)["保存并退出"].pressed.emit()
	ctx.check(not modal.is_open and ctx.V57Forge.load_library(modal.library_path).any(func(it): return it.name == "存退芯"), "点击保存并退出落盘仓库并关闭工坊")
	modal.open_modal("lab")
	ctx.check(not modal.has_unsaved_changes(), "无新改动重新打开不误报未保存")
	# v0.96 回归：点击输入框外部自动释放焦点 + 可重复飞行动作多次追加（双分裂） + 飞行时序重排（◀ 提前 / ▶ 延后） + 阶段面板编辑
	modal.input.grab_focus()
	ctx.check(modal.input.has_focus(), "v0.96 输入框获得焦点")
	var out_click := InputEventMouseButton.new()
	out_click.button_index = MOUSE_BUTTON_LEFT
	out_click.pressed = true
	out_click.position = Vector2(200, 200)
	modal._input(out_click)
	ctx.check(not modal.input.has_focus(), "v0.96 点击输入框外部后自动释放焦点，防止按键串入描述框")
	modal._use_prompt("拳头型子弹")
	modal.quick_buttons["先飞一段"].pressed.emit()
	modal.quick_buttons["分裂"].pressed.emit()
	modal.quick_buttons["分裂"].pressed.emit()
	var split_steps: Array = modal.working_spec.steps.filter(func(s): return s.op == "split")
	ctx.check(split_steps.size() == 2 and modal.quick_buttons["分裂"].text == "+ 分裂 · 2", "v0.96 可重复飞行积木连续点击可叠加双分裂而非误删旧模块")
	var fl_chips := _v59_buttons(ctx, modal.step_chips)
	ctx.check(fl_chips.has("延时") and fl_chips.has("分裂#1") and fl_chips.has("分裂#2"), "v0.96 重复飞行动作自动编号 分裂#1 / 分裂#2 并展示在飞行·按序阶段")
	# 选中分裂#1 点击 ◀ 提前，与前面的延时对调执行顺序
	var wait_i: int = modal._step_index("wait")
	var split1_i: int = modal._step_index("split", 0)
	ctx.check(wait_i < split1_i, "v0.96 初始顺序为先飞一段在前、分裂#1在后")
	modal.select_step(split1_i, false)
	_v59_buttons(ctx, modal.tune_content)["◀ 提前"].pressed.emit()
	ctx.check(modal._step_index("split", 0) < modal._step_index("wait") and modal.selected_step_idx == modal._step_index("split", 0), "v0.96 点 ◀ 提前实时调换飞行时序且焦点跟随移动")
	modal.select_stage("end")
	ctx.check(modal.selected_stage == "end" and _v59_buttons(ctx, modal.tune_content).has("+ 浮游炮"), "v0.96 点击阶段标签切换至该阶段专属添加与管理面板")
	# v0.97 独立「模块库」（上限 30）：保存自制外观与单段轨迹/场域，跨配方直接像预设一样复用，校验 30 上限与白名单
	var mpath: String = "user://smoke_v97_modlib_%d.json" % OS.get_process_id()
	if FileAccess.file_exists(mpath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(mpath))
	modal.module_library_path = mpath
	modal.module_library = []
	modal._use_prompt("暖金拳头，蛇形，寒冰路径")
	var vis_i: int = modal._step_index("visual")
	var mot_i: int = modal._step_index("motion")
	var ice_i2: int = modal._step_index("zone")
	ctx.check(modal._step_stage(modal.working_spec.steps[mot_i], mot_i) == "flight"
		and modal._step_stage(modal.working_spec.steps[ice_i2], ice_i2) == "flight", "v0.97 轨迹与沿途场域均归属飞行阶段")
	ctx.check(modal.save_step_to_module_library(vis_i, "专属铁拳") and modal.save_step_to_module_library(mot_i, "自调蛇形")
		and modal.save_step_to_module_library(ice_i2, "自调冰路") and modal.module_library.size() == 3, "v0.97 单独保存自制外观与玩法效果到模块库")
	# 切到全新配方，从「外形目录」直选收藏外观、从「飞行阶段面板」一键插入收藏玩法
	modal._use_prompt("星形")
	modal.core_sliders.spin.slider.value = 1.0
	modal.open_visual_picker("shape", 0)
	ctx.check(is_instance_valid(modal.subdialog) and _v59_buttons(ctx, modal.subdialog).has("✦ 专属铁拳"), "v0.97 收藏的自制外观自动出现在外形目录我的模块库分区")
	_v59_buttons(ctx, modal.subdialog)["✦ 专属铁拳"].pressed.emit()
	ctx.check(not is_instance_valid(modal.subdialog) and modal.working_spec.steps[modal._step_index("visual")].get("label", "") == "铁拳", "v0.97 外形目录一键应用收藏矢量外观")
	modal.select_stage("flight")
	var fl_stage_btns := _v59_buttons(ctx, modal.tune_content)
	ctx.check(fl_stage_btns.has("+ ✦自调蛇形") and fl_stage_btns.has("+ ✦自调冰路"), "v0.97 收藏的飞行模块自动归位到飞行阶段「我的收藏」栏")
	fl_stage_btns["+ ✦自调蛇形"].pressed.emit()
	ctx.check(modal.review.ok and modal.working_spec.steps.any(func(s): return s.op == "motion" and s.style == "wave"), "v0.97 阶段面板一键插入收藏模块并实时通过审核")
	# 30 上限与非法片段白名单拦截
	ctx.check(not ctx.V57Forge.save_module_snippet("非法", {"op": "eval_hack"}, mpath).ok, "v0.97 模块库拦截未注册非法动作")
	for k in 27:
		var ok_s: bool = ctx.V57Forge.save_module_snippet("藏品%d" % k, {"op": "turn", "degrees": 10 + k}, mpath).ok
		ctx.check(ok_s, "v0.97 模块库写入第 %d 枚" % (k + 4))
	var over_30: Dictionary = ctx.V57Forge.save_module_snippet("第31枚", {"op": "wait"}, mpath)
	ctx.check(not bool(over_30.ok) and "30" in String(over_30.error) and ctx.V57Forge.load_module_library(mpath).size() == 30, "v0.97 模块库严格强制 30 枚上限")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(mpath))
	modal.module_library = []
	# v0.98 回归：移除出膛星形 + 红蓝融合一键补齐 + 四阶段常驻我的收藏 + 多步阶段组合存库复用 + 自绘轨迹目录 + 局部 AI 定制
	ctx.check("星形" not in modal.STAGE_QUICK["muzzle"] and "红蓝融合" in modal.STAGE_QUICK["muzzle"] and "伤害增幅" in modal.STAGE_QUICK["muzzle"], "v0.98 出膛阶段快捷区已移除多余星形并换上实用出膛选项")
	modal._use_prompt("暖金拳头")
	modal.select_stage("muzzle")
	var muz_btns := _v59_buttons(ctx, modal.tune_content)
	ctx.check(not muz_btns.has("+ 星形") and muz_btns.has("+ 红蓝融合") and muz_btns.has("AI 定制") and muz_btns.has("存本阶段"), "v0.98 出膛阶段面板无星形且具备 AI 定制与存本阶段入口")
	ctx.check(modal.tune_content.find_children("*", "Label", true, false).any(func(l): return l.text == "我的收藏"), "v0.98 阶段面板零收藏时仍常驻展示「我的收藏」引导栏")
	muz_btns["+ 红蓝融合"].pressed.emit()
	ctx.check(modal.review.ok and modal.working_spec.steps.any(func(s): return s.op == "trail") and modal.working_spec.steps.any(func(s): return s.op == "fusion"), "v0.98 一键添加红蓝融合自动补齐红蓝光幕并原子过审")
	# 阶段组合模组打包存库 & 跨配方一键插入
	modal._use_prompt("暖金拳头，先飞一段，分裂3发，寒冰路径")
	modal.select_stage("flight")
	ctx.check(modal.save_stage_to_module_library("flight", "折跃冰路") and modal.module_library.size() == 1 and modal.module_library[0].category == "combo" and modal.module_library[0].steps.size() == 3, "v0.98 飞行阶段多步组合一键打包为单条 combo 模组存入模块库")
	modal._use_prompt("樱粉爱心")
	modal.select_stage("flight")
	var fl_combo_btns := _v59_buttons(ctx, modal.tune_content)
	ctx.check(fl_combo_btns.has("+ ✦折跃冰路(3步)"), "v0.98 飞行阶段「我的收藏」以步数徽章展示已打包组合模组")
	fl_combo_btns["+ ✦折跃冰路(3步)"].pressed.emit()
	ctx.check(modal.review.ok and modal.working_spec.steps.any(func(s): return s.op == "wait") and modal.working_spec.steps.any(func(s): return s.op == "split") and modal.working_spec.steps.any(func(s): return s.op == "zone"), "v0.98 一键插入 3 步飞行组合模组且保留原主弹爱心外形")
	# 轨迹目录选择器与 6 种自绘轨迹原型
	modal.quick_add("蛇形轨迹")
	var m_idx: int = modal._step_index("motion")
	modal.open_motion_picker(m_idx)
	var mp_btns := _v59_buttons(ctx, modal.subdialog)
	ctx.check(is_instance_valid(modal.subdialog) and mp_btns.has("AI 定制轨迹") and mp_btns.has("8字绕飞   ·   4航点") and mp_btns.has("急停突刺   ·   3航点"), "v0.98 轨迹选择目录展示基础样式、6 种自绘航点原型与 AI 定制入口")
	mp_btns["8字绕飞   ·   4航点"].pressed.emit()
	ctx.check(not is_instance_valid(modal.subdialog) and modal.review.ok and modal.working_spec.steps[modal._step_index("motion")].style == "custom" and modal.working_spec.steps[modal._step_index("motion")].label == "8字绕飞", "v0.98 轨迹目录直选 8 字绕飞自绘轨迹原型")
	ctx.check(modal.save_step_to_module_library(modal._step_index("motion"), "极速8字"), "v0.98 自绘轨迹支持独立存入模块库")
	modal.open_motion_picker(modal._step_index("motion"))
	ctx.check(_v59_buttons(ctx, modal.subdialog).has("✦ 极速8字"), "v0.98 收藏的自绘轨迹自动出现在轨迹目录我的模块库分区")
	modal._close_subdialog()
	# 局部 AI 定制：校验全部 6 个范围的 18 条快捷示例均能 100% 本地解析，并验证局部定制绝不覆盖其他阶段
	for sc_k in modal.STAGE_AI_HINTS:
		for ex_s in modal.STAGE_AI_HINTS[sc_k].examples:
			var sp_r: Dictionary = ctx.V57Forge.parse_stage_prompt(sc_k, ex_s)
			ctx.check(bool(sp_r.ok) and not (sp_r.steps as Array).is_empty(), "v0.98 局部 AI 快捷示例可本地解析 [%s] %s" % [sc_k, ex_s])
	modal._use_prompt("暖金拳头，终点雷池")
	modal.open_stage_ai_dialog("flight", -1)
	ctx.check(is_instance_valid(modal.subdialog) and is_instance_valid(modal.stage_ai_input), "v0.98 打开飞行阶段 AI 局部定制弹窗")
	modal.stage_ai_input.text = "心形回环，频率2.0"
	modal._run_stage_ai_local()
	ctx.check(not is_instance_valid(modal.subdialog) and modal.review.ok
		and modal.working_spec.steps.any(func(s): return s.op == "visual" and s.get("label", "") == "铁拳")
		and modal.working_spec.steps.any(func(s): return s.op == "zone" and s.trigger == "end")
		and modal.working_spec.steps.any(func(s): return s.op == "motion" and s.style == "custom" and s.label == "心形回环"),
		"v0.98 飞行阶段 AI 局部定制写入自绘轨迹的同时完整保留出膛铁拳与终点雷池")
	# 外接局部 AI JSON 解析验证（含自绘轨迹 waypoints 软钳制与非法越界拒绝）
	var ext_m_ok: Dictionary = ctx.V59Api.parse_stage_audit_response(0, 200, _v59_response(ctx, JSON.stringify({
		"approved": true,
		"steps": [{"op": "motion", "style": "custom", "label": "回旋双环", "amp": 36, "freq": 2.4, "waypoints": [[0.6, 0.9], [-0.4, -0.8], [0.5, -0.5]]}],
		"rationale": "以三航点构造紧凑双环绕飞"
	})), "motion")
	ctx.check(bool(ext_m_ok.ok) and ext_m_ok.steps.size() == 1 and ext_m_ok.steps[0].style == "custom" and ext_m_ok.steps[0].waypoints.size() == 3, "v0.98 外接局部 AI 自绘轨迹微DSL 解析并通过安全校验")
	var ext_m_bad: Dictionary = ctx.V59Api.parse_stage_audit_response(0, 200, _v59_response(ctx, JSON.stringify({
		"approved": true,
		"steps": [{"op": "motion", "style": "custom", "amp": 36, "freq": 2.4, "waypoints": [[9.9, 0.0], [0.0, 0.0]]}],
		"rationale": "越界航点"
	})), "motion")
	ctx.check(not bool(ext_m_bad.ok), "v0.98 外接局部 AI 越界航点被本地白名单拦截")
	if FileAccess.file_exists(mpath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(mpath))
	modal.module_library = []
	modal._use_prompt("星形")
	ctx.check(not modal.remove_step(0) and modal.working_spec.steps.size() == 1 and "至少保留" in modal.status_lbl.text, "仅剩单个动作时禁止清空并给出提示")
	modal.close_modal(true)
	modal.open_modal("lab")
	modal.close_modal()
	ctx.check(not modal.is_open, "无未保存改动时直接安静关闭")

static func _test_v59_glossary_and_modal_subdialogs(ctx: SceneTree, training: Node2D) -> void:
	var ops = {}
	for term in ctx.V57Forge.GLOSSARY:
		ops[term.op] = true
		ctx.check(term.has_all(["op","name","category","summary","params","example","insert_snippet"]) and ctx.V59Pattern.RULES.has(term.op), "术语字段 " + term.op)
		var parsed = ctx.V57Forge.parse(term.example)
		ctx.check(parsed.has("spec") and parsed.spec.steps.any(func(s):return s.op == term.op), "术语例句可编译 " + term.op)
	ctx.check(ops.size() == 21 and ops.has("damage") and ops.size() == ctx.V59Pattern.RULES.size(), "术语覆盖全部动作与伤害倍率")
	var modal: CanvasLayer = training.nl_modal
	modal.open_modal("lab")
	modal._use_prompt("星形")
	modal.show_glossary()
	_v59_buttons(ctx, modal.subdialog)["分裂与环爆   /   原地环爆"].pressed.emit()
	_v59_buttons(ctx, modal.subdialog)["+ 插入到配方"].pressed.emit()
	ctx.check("环爆5颗" in modal.input.text and modal.review.ok and not is_instance_valid(modal.subdialog), "点击术语插入配方")
	var esc = InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	modal.show_glossary()
	modal._input(esc)
	ctx.check(modal.is_open and not is_instance_valid(modal.subdialog), "Esc 只关闭手册")
	modal.show_api_config()
	modal._preset(4)
	ctx.check(modal.key_input.secret and "127.0.0.1" in modal.url_input.text and modal.name_input.max_length == 5, "API 预设、密钥遮挡与名称上限")
	modal._input(esc)
	ctx.check(modal.is_open and not is_instance_valid(modal.subdialog), "Esc 只关闭配置")
	modal._input(esc)
	ctx.check(modal.is_open and modal.pending_exit_prompt, "有未保存改动时末层 Esc 弹出保存提醒")
	modal._input(esc)
	ctx.check(modal.is_open and not modal.pending_exit_prompt, "再次 Esc 取消退出提醒")
	modal.close_modal(true)
	ctx.check(not modal.is_open, "末层 Esc 关闭工作坊")

static func _test_v60_wave1(ctx: SceneTree) -> void:
	var tmp = ProjectSettings.globalize_path("user://smoke_v60_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	ctx.check(DirAccess.make_dir_recursive_absolute(tmp) == OK, "创建独立音画测试目录")
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	ctx.root.add_child(arena)
	arena.set_physics_process(false)
	var training: Node2D = preload("res://scenes/lab.tscn").instantiate()
	ctx.root.add_child(training)
	training.set_physics_process(false)
	training.nl_modal.library_path = tmp.path_join("library.json")
	training.nl_modal.api_path = tmp.path_join("api.json")
	_test_v60_waves(ctx, arena)
	_test_v60_forge(ctx, training.nl_modal)
	_test_multi_zone_damage(ctx, arena, training)
	_test_v60_zones(ctx, arena, training)
	_test_v60_events(ctx, arena, training)
	_test_v60_fusion(ctx, arena, training)
	arena.free()
	training.free()
	_test_v60_media(ctx, tmp)
	ctx.check(DirAccess.remove_absolute(tmp) == OK, "临时目录清空，未写入存档或审核配置")

static func _test_v60_waves(ctx: SceneTree, a: Node2D) -> void:
	var origin = Vector2(300, 360)
	a.obstacles = [Rect2(400, 288, 30, 144)]
	for angle in [-0.3, 0.0, 0.3]:
		var dir = Vector2.RIGHT.rotated(angle)
		var end: Vector2 = a.enemy_telegraph_end(origin, dir, 880.0)
		ctx.check(is_equal_approx(end.x, 400.0) and end.is_equal_approx(a.raycast_arena(origin, dir, 880.0)), "三叉预警截断于掩体")
	ctx.check(a.enemy_telegraph_end(origin, Vector2.RIGHT, 720.0) == Vector2(400, 360), "狙击红线被掩体拦截")
	ctx.check(a.enemy_telegraph_end(origin, Vector2.UP, 720.0).y == a.FIELD.position.y, "预警不穿场地边界")
	ctx.check(a.enemy_telegraph_end(origin, Vector2.RIGHT, 55.0).x == 355.0, "近距离不越过最大射程")
	a.obstacles.clear()
	a.rng.seed = 6001
	for d in ctx.V57Roster.DIFFICULTIES:
		a.diff_data = d
		for w in range(1, 5):
			a.wave = w
			var ramps = [[1.0, 1.0, 1.0], [0.45, 0.70, 0.90], [0.45, 0.70, 0.90], [0.65, 0.82, 0.95], [0.82, 0.92, 1.0]]
			var ramp: float = 1.0 if w == 4 else ramps[d.level - 1][w - 1]
			ctx.check(is_equal_approx(a.diff_wave_ramp(w), ramp) and is_equal_approx(a.eff_enemy_dmg_mult(), lerpf(1, d.enemy_dmg_mult, ramp))
				and is_equal_approx(a.eff_enemy_fire_mult(), lerpf(1, d.enemy_fire_mult, ramp)) and is_equal_approx(a.eff_enemy_speed_mult(), lerpf(1, d.enemy_speed_mult, ramp)), "难度增量按波次渐进")
			ctx.check(a.make_enemy("scout", origin).hp == roundf(65 * lerpf(1, d.enemy_hp_mult, ramp) * (1 + (w - 1) * 0.14)), "基础耐久与波次成长独立")
			var warden = false
			var shielded = false
			var valid = true
			for attempt in 12:
				a.spawn_wave_enemies(w)
				var elites = 0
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
			ctx.check(valid and warden == (w == 4) and shielded == (w == 4), "传送门和增援池的护盾门槛 %d/%d" % [d.level, w])

static func _test_v60_forge(ctx: SceneTree, modal: CanvasLayer) -> void:
	for phrase in ["寒冰路径","冰霜路径","冰道","冰霜轨迹","留下寒冰","寒冰带","结冰路径","寒冰减速","冰霜减速"]:
		var parsed = ctx.V57Forge.parse(phrase)
		ctx.check(parsed.ok and parsed.spec.steps == [ctx.V60Ice] and parsed.frames == 36 and parsed.mod_total_dmg > parsed.base_total_dmg
			and is_equal_approx(parsed.min_slow_mult, 0.6), "寒冰路径实射增伤减速 " + phrase)
	var ice = ctx.V57Forge.parse("沿途留下寒冰路径，持续2.5秒，减速48％，穿透两次")
	ctx.check(ice.ok and ice.spec.steps.size() == 2 and ice.spec.steps[0].seconds == 2.5 and ice.spec.steps[0].power == 0.48
		and ice.spec.steps[1].op == "pierce" and "易伤18%" in ctx.V57Forge.describe_spec(ice.spec).effect_text, "减速百分比不误编译为弹速")
	var mixed = ctx.V57Forge.parse("持续三秒的寒冰减速45%，3颗小星星环绕，持续1.2秒，每颗10%")
	ctx.check(mixed.ok and mixed.spec.steps[0].seconds == 3.0 and mixed.spec.steps[0].power == 0.45
		and mixed.spec.steps[1].seconds == 1.2 and mixed.spec.steps[1].ratio == 0.1, "冰区和星焰各自读取时长和比例")
	for step in [ctx.V60Ice,ctx.V60Venom,ctx.V60Wave,ctx.V60Turret]:
		var limits: Dictionary = ctx.V59Pattern.RULES[step.op]
		ctx.check(ctx.V59Pattern.validate({"name":"复核","steps":[step,step],"watts":6}) != "", "事件不可重复 " + step.op)
		for key in limits:
			var invalid: Dictionary = step.duplicate()
			invalid[key] = "非法选项" if limits[key] is Dictionary else limits[key][1] + 0.01
			ctx.check(ctx.V59Pattern.validate({"name":"复核","steps":[invalid],"watts":6}) != "", "枚举及上限 " + key)
			if limits[key] is Array:
				invalid[key] = limits[key][0] - 0.01
				ctx.check(ctx.V59Pattern.validate({"name":"复核","steps":[invalid],"watts":6}) != "", "下限 " + key)
	var codes = "orbit/NOVA/split/trail/fusion/bounce/pierce/heavy/seek/blast/wait/speed/turn/ammo/star/watts/steps/ratio/count/angle/range_scale/slow_mult/op/spec/JSON"
	codes += "/zone/status/motion/utility/trigger/element/effect/boomerang/spiral/wave/confuse/leech/vuln/chill/poison/turret/convert_shots/void/volt/dot/pull/shock/amp/freq/power/kind/style/fallback_spec/strength"
	var clean = ctx.V57Forge.sanitize_player_text(codes)
	ctx.check("元素场域" in clean and "转化敌弹" in clean and "星焰燃烧" in clean and "射程倍率" in clean and "功耗" in clean and not ctx.V57Forge._regex_first("[a-zA-Z_]",clean), "字段代号全部译为中文")
	var model = {"approved":true, "spec":{"name":"霜花","watts":6,"steps":[ctx.V60Ice]}, "rationale":codes}
	for accepted in [true,false]:
		model.approved = accepted
		var reply = ctx.V59Api.parse_and_verify_audit_response(0,200,_v59_response(ctx, JSON.stringify(model)),"","冰道",3)
		ctx.check(reply.ok == accepted and (reply.ai_note == clean if accepted else reply.reason == clean and reply.error == clean), "外接说明和拒绝均清洗")
		if not accepted:
			ctx.check(reply.suggestions.size() == 1 and reply.suggestions[0].audit.frames == 36, "拒绝时也能接收常规配方字段作为近似建议")
	model.approved = true
	model.spec.steps = [ctx.V60Venom.duplicate()]
	model.spec.steps[0].strength = 0.7
	var soft = ctx.V59Api.parse_and_verify_audit_response(0,200,_v59_response(ctx, JSON.stringify(model)),"","",3)
	ctx.check(soft.ok and is_equal_approx(float(soft.spec.steps[0].strength), 0.5) and "强度" in soft.ai_note and not ctx.V57Forge._regex_first("[a-zA-Z_]", soft.ai_note), "外接数值微超限软钳制并输出中文说明不外泄字段")
	model.spec.steps = [ctx.V60Venom.duplicate()]
	model.spec.steps[0].kind = "illegal_kind"
	var bad = ctx.V59Api.parse_and_verify_audit_response(0,200,_v59_response(ctx, JSON.stringify(model)),"","",3)
	ctx.check(not bad.ok and "类型" in bad.error and bad.error == bad.reason and not ctx.V57Forge._regex_first("[a-zA-Z_]", bad.error), "返回白名单选项错误时不外泄字段")
	for text in ["寒冰路径","毒雾路径","毒雾轨迹","火焰路径","引力黑洞","雷池","回旋飞镖","蛇形弹","螺旋展开","召唤浮游炮","转化敌弹","混乱敌人","吸血","命中附加燃烧"]:
		var direct = ctx.V57Forge.parse(text)
		ctx.check(direct.ok and direct.audit_source == "local" and direct.frames == 36 and direct.spec.steps.size() == 1, "本地真执行 " + text)
	var unusual = ctx.V57Forge.parse("终点生成毒雾，牵引聚怪，半径70，持续3秒，威力25%，命中附加燃烧，强度40%，持续1.5秒")
	ctx.check(unusual.ok and unusual.spec.steps[0] == {"op":"zone","element":"poison","effect":"pull","trigger":"end","radius":70.0,"seconds":3.0,"power":0.25}
		and unusual.spec.steps[1] == {"op":"status","kind":"burn","strength":0.40,"seconds":1.5}, "元素、触发、效果与状态独立组合和取参")
	var poison = ctx.V57Forge.parse("毒雾轨迹")
	ctx.check(poison.spec.steps[0].trigger == "trail" and poison.spec.steps[0].effect == "dot"
		and poison.mod_total_dmg > poison.base_total_dmg and poison.min_slow_mult == 1.0, "毒雾路径实测持续伤害，不附送冰缓")
	var ice_fire = ctx.V57Forge.parse("寒冰路径和火焰路径")
	ctx.check(ice_fire.ok and ice_fire.spec.steps.size() == 2 and ice_fire.spec.steps[0] == ctx.V60Ice
		and ice_fire.spec.steps[1].element == "fire" and ice_fire.spec.steps[1].effect == "dot", "冰火路径可共存且各自保留效果")
	for idea in ["雾","寒冰路径和牵引路径和火焰路径和终点雷池","混乱敌人，寒缓，剧毒，命中附加燃烧"]:
		var proposal = ctx.V57Forge.parse(idea)
		ctx.check(not proposal.ok and proposal.audit_status == "needs_external" and not proposal.suggestions.is_empty(), "暂不可直接编译时保留审核与建议 " + idea)
		if "路径" in idea and not proposal.get("suggestions", []).is_empty():
			ctx.check(proposal.suggestions[0].audit.spec.steps[0] == ctx.V60Ice, "冲突场域优先保留玩家原意中的可行部分")
	var combined = ctx.V57Forge.parse("毒雾轨迹，混乱敌人，蛇形弹，召唤浮游炮")
	ctx.check(combined.ok and combined.spec.steps.map(func(s):return s.op) == ["zone","status","motion","utility"], "模板外四组正交动作组合")
	var turret = ctx.V57Forge.parse("召唤浮游炮")
	ctx.check(turret.mod_total_dmg > turret.base_total_dmg and turret.frames == 36, "浮游炮首轮实射有输出")
	for term in ["穿墙","召唤","传染","秒杀","冰冻","把首领变成青蛙跳出窗口"]:
		var result = ctx.V57Forge.parse("命中后" + term, "试验", 6)
		ctx.check(result.audit_status == "needs_external" and result.suggestions.size() in [1,2], "超出能力提供近似选项 " + term)
		for option in result.suggestions:
			ctx.check(option.audit.ok and option.audit.wave == 6 and option.reason.to_upper() == option.reason.to_lower()
				and ctx.V57Forge.parse(option.prompt,"试验",6).spec == option.audit.spec, "平替可复核 " + term)
	modal.open_modal("lab")
	modal.name_input.text = "冷星"
	modal._use_prompt("永久冰冻敌人")
	ctx.check(modal.alternative_btn.visible and modal.review.suggestions[0].reason in modal.preview_lbl.text, "弹窗明确平替差异")
	modal.alternative_btn.pressed.emit()
	ctx.check(modal.review.ok and modal.review.audit_source == "local" and modal.review.spec.name == "冷星" and "寒冰路径" in modal.input.text and not modal.alternative_btn.visible, "一键平替保留命名且通过本地终审")
	modal._use_prompt("让首领变成青蛙跳出窗口")
	var proposal = {"name":"涡流","steps":[ctx.V60Ice.duplicate(),ctx.V60Venom],"watts":2}
	proposal.steps[0].element = "void"
	proposal.steps[0].effect = "pull"
	proposal.steps[0].power = 0.26
	var reply_data = {"approved":false,"fallback_spec":proposal,"rationale":"无法改变外形，改用void和pull形成牵引并附加poison。"}
	var reply = ctx.V59Api.parse_and_verify_audit_response(0,200,_v59_response(ctx, JSON.stringify(reply_data)),"冷星",modal.input.text,3)
	ctx.check(not reply.ok and reply.audit_status == "needs_external" and reply.suggestions.size() == 1 and reply.suggestions[0].audit.frames == 36
		and reply.suggestions[0].audit.spec.watts == ctx.V57Forge.evaluate_balance(proposal, 3).watts and not ctx.V57Forge._regex_first("[A-Za-z_]",reply.reason), "外接建议独立终审与去代号")
	modal._show_audit_result(reply)
	ctx.check(modal.save_btn.visible and modal.save_btn.text == "保存创意提案草稿" and modal.alternative_btn.visible and not modal.apply_to_host(), "待确认建议无法直接使用且原案可保存")
	ctx.check(modal.save_current_to_library() and modal.saved_library[0].prompt == "让首领变成青蛙跳出窗口", "保留原始描述草稿")
	var approved_spec: Dictionary = reply.suggestions[0].audit.spec.duplicate(true)
	modal.alternative_btn.pressed.emit()
	ctx.check(modal.review.ok and modal.review.audit_source == "api" and modal.review.spec.name == "冷星"
		and ctx.V57Forge.is_entry_usable(modal.review), "一键采纳外接审核，保留自定义名称与有效签名")
	ctx.check(modal.review.get("spec", {}) == approved_spec and is_equal_approx(approved_spec.steps[0].power, 0.26)
		and approved_spec.steps[0].effect == "pull" and approved_spec.steps[1].kind == "poison", "精确使用终审后的外接参数，不重新猜测配方")
	reply_data.fallback_spec.steps = [{"op":"unregistered"}]
	var blocked = ctx.V59Api.parse_and_verify_audit_response(0,200,_v59_response(ctx, JSON.stringify(reply_data)),"","",3)
	ctx.check(not blocked.ok and blocked.suggestions.is_empty(), "非法平替不能绕过白名单")
	modal.close_modal(true)
	var legacy = {"name":"旧芯","watts":6,"steps":[{"op":"retired"}]}
	var saved = {"name":"旧芯","spec":legacy,"audit_status":"approved","prompt":"寒冰路径",
		"spec_hash":ctx.V57Forge.spec_hash(legacy),"prompt_hash":ctx.V57Forge.prompt_hash("旧芯","寒冰路径")}
	var tampered = saved.duplicate(true)
	tampered.prompt = "修改过的描述"
	ctx.check(ctx.V57Forge._write_library([saved, tampered],modal.library_path), "写入隔离的旧版测试配方")
	var drafts = ctx.V57Forge.load_library(modal.library_path)
	ctx.check(drafts.size() == 1 and drafts[0].spec.is_empty() and not ctx.V57Forge.is_entry_usable(drafts[0])
		and ctx.V57Forge.parse(drafts[0].prompt).ok, "退役动作仅保留可重新编译的原文，指纹失配拒收")
	ctx.check(DirAccess.remove_absolute(modal.library_path) == OK, "清理创意草稿")

static func _test_multi_zone_damage(ctx: SceneTree, arena: Node2D, lab: Node2D) -> void:
	var parsed = ctx.V57Forge.parse("沿途寒冰路径，沿途牵引路径，伤害1.6倍")
	ctx.check(parsed.ok and parsed.spec.steps.map(func(s): return s.op) == ["zone", "zone", "damage"]
		and parsed.spec.steps[0].effect == "slow" and parsed.spec.steps[1].effect == "pull"
		and is_equal_approx(parsed.spec.steps[2].mult, 1.6), "双路径与独立伤害倍率离线编译")
	var board := Circuit.new()
	board.clear_layer(false)
	board.clear_layer(true)
	var base_damage: float = board.compile_plan().damage
	ctx.check(board.install(1, parsed.spec) == "", "双路径试制件通过实际装配")
	var plan := board.compile_plan()
	ctx.check(plan.zones.size() == 2 and is_equal_approx(plan.damage, base_damage * 1.6), "双场域与伤害倍率进入开火快照")
	var point := Vector2(380, 360)
	arena.setup_run(0, 1, 6051)
	arena.props.clear()
	arena.obstacles.clear()
	arena.mirrors.clear()
	var control: Dictionary = parsed.spec.duplicate(true)
	control.steps.pop_back()
	ctx.check(board.install(1, control) == "", "双路径对照组仅移除伤害倍率")
	var unscaled := board.compile_plan()
	for world in [lab, arena]:
		var tag := "靶场" if world == lab else "战役"
		var hits := []
		# 首次覆盖会立刻跳伤。让两组命中前都在场域外，用同场域对照扣除共同的首跳。
		for shot_plan in [unscaled, plan]:
			world.shots.clear()
			world.events.reset()
			if world == lab:
				lab.reset_lab()
				lab.targets[0] = point
			else:
				arena.enemies = [arena.make_enemy("scout", point)]
			var before: float = lab.hp[0] if world == lab else arena.enemies[0].hp
			world.launch(point - Vector2(110, 0), Vector2(500, 0), shot_plan, shot_plan.damage)
			world.advance_shots(0.1)
			var effects: Array = world.events.zones.map(func(z): return z.effect)
			ctx.check("slow" in effects and "pull" in effects, tag + "同一发弹沿途同时铺设寒冰与牵引")
			world.advance_shots(0.1)
			var after: float = lab.hp[0] if world == lab else arena.enemies[0].hp
			hits.append(before - after)
		ctx.check(hits[0] >= base_damage and is_equal_approx(hits[1] - hits[0], base_damage * 0.6), tag + "双路径命中精确增加 60% 弹体伤害")
		world.events.reset()

static func _test_v60_zones(ctx: SceneTree, a: Node2D, t: Node2D) -> void:
	var p = Vector2(320,360)
	var events = Circuit.Events.new()
	var zones = events.zones
	events.spawn_zone(p, ctx.V60Ice)
	events.advance(t, 0.5)
	ctx.check(not events.spawn_zone(p + Vector2(28,0), ctx.V60Ice) and zones.size() == 1 and zones[0].life == 2.0, "同元素同效果相邻续时")
	var other = ctx.V60Ice.duplicate()
	other.element = "fire"
	ctx.check(events.spawn_zone(p, other), "不同元素独立存在")
	other.effect = "dot"
	ctx.check(events.spawn_zone(p, other), "同元素不同效果独立存在")
	for i in range(1,20):
		events.spawn_zone(p + Vector2(i * 42,0), ctx.V60Ice)
	ctx.check(zones.size() == 14 and zones[0].p == p + Vector2(252,0), "14块场域上限")
	events.advance(t, 2.1)
	ctx.check(zones.is_empty(), "过期冰面释放")
	a.setup_run(0, 1, 6002)
	a.props.clear()
	a.obstacles.clear()
	a.mirrors.clear()
	var e: Dictionary = a.make_enemy("bastion",p)
	a.enemies = [e]
	t.reset_lab()
	t.targets[0] = p
	for world in [a,t]:
		world.events.spawn_zone(p, ctx.V60Ice)
		world.events.spawn_zone(p + Vector2(42,0), ctx.V60Ice)
		world.advance_shots(0.01)
		var state: Dictionary = e if world == a else t.target_effects[0]
		ctx.check(state.chill_vuln_t > 0.0 and is_equal_approx(state.slow_mult, 0.6), "实战与靶场均触发寒冰减速易伤")
		var before: float = e.hp if world == a else t.hp[0]
		world.advance_shots(0.33)
		ctx.check((e.hp if world == a else t.hp[0]) == before, "相邻冰面不重复灼痛")
		world.advance_shots(0.02)
		var after: float = e.hp if world == a else t.hp[0]
		ctx.check(is_equal_approx(before - after, 2.8 * 0.4 * 1.5 * 1.18), "每0.35秒结算双层寒霜灼痛与易伤")
		if world == a:
			a.damage_enemy(0, 10, p)
		else:
			t.apply_damage(0, 10)
		ctx.check(is_equal_approx(after - (e.hp if world == a else t.hp[0]), 11.8), "低温易伤额外18%")
		world.events.zones.clear()
		world.advance_shots(0.15)
		ctx.check(state.chill_vuln_t == 0, "离开冰面易伤消退")
	a.enemies.clear()
	t.reset_lab()

	var probe = {}
	var stream = Circuit.Events.new()
	for kind in ["chill","burn","vuln"]:
		stream.inflict(a,probe,{"kind":kind,"strength":0.3,"seconds":1.0})
	var tick = stream.advance_target(probe,p,24.0,0.01)
	ctx.check(is_equal_approx(tick.damage,2.4) and is_equal_approx(probe.slow_mult,0.7)
		and is_equal_approx(Circuit.incoming_mult(probe),1.3), "燃烧跳伤、寒缓减速和易伤可分别结算")
	stream.inflict(a,probe,{"kind":"burn","strength":0.3,"seconds":1.0})
	ctx.check(stream.advance_target(probe,p,24.0,0.1).damage == 0.0, "重复命中不重置持续伤害时钟")
	stream.advance_target(probe,p,24.0,1.1)
	ctx.check(probe.ailments.is_empty() and Circuit.incoming_mult(probe) == 1.0, "状态结束不再增伤")

static func _test_v60_events(ctx: SceneTree, a: Node2D, t: Node2D) -> void:
	var p = Vector2(320,360)
	var target: Dictionary = a.make_enemy("bastion",p)
	a.enemies = [target]
	t.targets[0] = p
	for world in [a,t]:
		world.events.reset()
		var pull: Dictionary = ctx.V57Forge.parse("引力黑洞").spec.steps[0]
		world.events.spawn_zone(p + Vector2(32,0), pull)
		world.advance_shots(0.1)
		ctx.check((target.p.x if world == a else t.targets[0].x) > p.x, "牵引实际改变位置")
		world.events.reset()
		world.launch(p, Vector2.RIGHT*200, {"zone":ctx.V57Forge.parse("雷池").spec.steps[0], "status":ctx.V60Venom}, 2.0)
		world.advance_shots(0.01)
		var state: Dictionary = target if world == a else t.target_effects[0]
		ctx.check(state.ailments.has("poison") and world.events.zones.size() == 1 and world.events.zones[0].effect == "shock", "命中同时附加剧毒与感电场")
		world.events.reset()
		var before: float = target.hp if world == a else t.hp[0]
		world.advance_shots(0.31)
		ctx.check((target.hp if world == a else t.hp[0]) < before, "剧毒离开场域后仍跳伤")
		world.advance_shots(2.1)
		ctx.check(state.ailments.is_empty(), "状态到期")
		var terminal: Dictionary = ctx.V57Forge.parse("终点生成火焰路径").spec.steps[0]
		world.launch(p + Vector2(0,120), Vector2.RIGHT * 200, {"zone":terminal,"life":0.3})
		world.advance_shots(0.22)
		ctx.check(world.events.zones.is_empty(), "终点场域不提前生成")
		world.advance_shots(0.1)
		ctx.check(world.events.zones.size() == 1 and world.events.zones[0].effect == "dot", "终点触发火焰灼烧")
		world.events.reset()
		for i in 3:
			world.launch(p + Vector2(0,80+i*10), Vector2.RIGHT * 200, {"utility":ctx.V60Turret,"life":0.01})
			world.advance_shots(0.02)
		ctx.check(world.events.turrets.size() == 2 and world.events.turrets[0].p.y == p.y+90 and world.shots.any(func(b):return b.shard and b.utility.is_empty()), "浮游炮淘汰最早且无递归")
		world.events.advance(world, 3.2)
		ctx.check(world.events.turrets.is_empty(), "浮游炮定时消失")
		world.shots.clear()
	var confuse: Dictionary = ctx.V57Forge.parse("混乱敌人").spec.steps[0]
	a.events.inflict(a, target, confuse)
	var boss: Dictionary = a.make_enemy("boss", p)
	a.events.inflict(a, boss, confuse)
	ctx.check(target.ailments.has("confuse") and not boss.has("ailments"), "普通敌机混乱，首领免疫")
	var old: Vector2 = target.p
	a.advance_enemies(0.05)
	ctx.check(target.p != old, "混乱状态仍在移动")
	a.player_hp = a.player_max_hp - 10
	var hp0: float = a.player_hp
	var leech = {"op":"status","kind":"leech","seconds":1.0,"strength":0.5}
	for i in 4:
		a.damage_enemy(0, 1, target.p, "proj", 0, 0.0, {"status":leech})
	ctx.check(a.player_hp == hp0 + 2, "汲取同帧最多回复2点")
	a.advance_shots(0.79)
	a.events.inflict(a, target, leech)
	ctx.check(a.player_hp == hp0+2, "汲取冷却至少0.8秒")
	a.advance_shots(0.02)
	a.events.inflict(a, target, leech)
	ctx.check(a.player_hp == hp0+4, "冷却结束可再次回复")
	a.enemy_shots.clear()
	for i in 8:
		a.spawn_enemy_bullet(p+Vector2(0,i*5), Vector2.DOWN, 1, Color.RED)
	a.spawn_enemy_bullet(p+Vector2(120,0), Vector2.DOWN, 1, Color.RED)
	var convert: Dictionary = ctx.V57Forge.parse("转化敌弹").spec.steps[0]
	a.events.deploy(a,p,convert,10.0)
	ctx.check(a.enemy_shots.size() == 3 and a.shots.size() == 6 and a.shots[0].shard and a.enemy_shots[-1].p.x == 440, "只转化96像素内的6颗敌弹")
	t.events.deploy(t,p,convert,10.0)
	ctx.check(not t.ripples.is_empty() and t.ripples[-1].radius == 96.0, "无敌弹时发出轻型脉冲")
	t.reset_lab()
	t.targets = [p,Vector2(580,260),Vector2(580,460)]
	var origin = p - Vector2(80,0)
	var back: Dictionary = ctx.V57Forge.parse("回旋飞镖").spec.steps[0]
	t.launch(origin, Vector2.RIGHT * 200, {"motion":back}, 5.0)
	var turned = false
	for frame in 120:
		t.advance_shots(1.0/60.0)
		if not t.shots.is_empty() and t.shots[0].v.x < 0:
			turned = true
	ctx.check(turned and t.hp[0] == t.MAX_HP - 10.0, "飞镖折返二次命中同一目标")
	for style in ["wave","spiral"]:
		var motion = ctx.V60Wave.duplicate()
		motion.style = style
		t.launch(origin, Vector2.RIGHT * 200, {"motion":motion})
		t.advance_shots(0.12)
		ctx.check(absf(t.shots[0].p.y - origin.y) > 1.0, "真实横向运动 " + style)
		t.shots.clear()
	t.reset_lab()
	a.shots.clear()
	a.enemy_shots.clear()
	a.enemies.clear()
	a.events.reset()

static func _test_v60_fusion(ctx: SceneTree, a: Node2D, t: Node2D) -> void:
	var p = Vector2(200, 360)
	var hit = p + Vector2(84,0)
	for world in [a,t]:
		world.shots.clear()
		world.events.zones.clear()
		world.launch(p, Vector2(200,0), {"tone":"red","rule":ctx.V60Rule,"pair":9,"orbit":ctx.V60Ring,"nova":ctx.V59Nova,
			"star":true,"pierce":2,"heavy":true,"chain":1,"bounces":2}, 5.0)
		world.launch(p, Vector2(200,0), {"tone":"blue","pair":9,"zone":ctx.V60Ice,"status":ctx.V60Venom,"motion":ctx.V60Wave,"utility":ctx.V60Turret,"blast":1,"slow":2,
			"homing":true,"ricochet":2}, 5.0)
		for parent in world.shots:
			parent.trail.append(p - Vector2.RIGHT)
			parent.seen.append(0)
			parent.hit_wait[0] = 0.3
			parent.pierce_hits[0] = true
		preload("res://scripts/fusion.gd").resolve(world)
		var purple: Dictionary = world.shots[0]
		ctx.check(world.shots.size() == 1 and purple.tone == "purple" and purple.orbit == ctx.V60Ring and purple.zone == ctx.V60Ice and purple.status == ctx.V60Venom and purple.motion == ctx.V60Wave and purple.utility == ctx.V60Turret and purple.nova == ctx.V59Nova
			and purple.star and purple.heavy and purple.pierce == 2 and purple.bounces == 2 and purple.tracking and purple.chain_lightning == 1
			and purple.blast == 1 and purple.slow_level == 2 and purple.ricochet == 2, "红蓝双方非空属性完整传到紫弹")
		ctx.check(purple.seen.is_empty() and purple.hit_wait.is_empty() and purple.pierce_hits.is_empty(), "紫弹重置穿透和命中历史")
		purple.motion = {} # 单独复核直线距离与星焰碰撞。
		purple.utility = {}
		if world == a:
			a.enemies = [a.make_enemy("bastion", hit)]
		else:
			t.targets[0] = hit
		world.advance_shots(0.35)
		ctx.check(world.events.zones.size() == 2 and world.events.zones[0].p.is_equal_approx(p + Vector2(42,0))
			and world.shots.any(func(b):return b.get("burn_zone",false)), "紫弹穿透点留下星焰，沿途每42像素结冰")
		purple.p = p + Vector2(210,0)
		world.end_shot(world.shots.find(purple))
		ctx.check(world.shots.filter(func(b):return b.get("burn_zone",false)).size() == 2
			and world.shots.filter(func(b):return b.get("nova_child",false)).size() == 5, "紫弹终点星焰与环爆")
		world.shots.clear()
		world.events.zones.clear()
		var spec = {"name":"霜火","watts":6,"steps":[{"op":"trail","tone":"dual"},ctx.V60Rule,ctx.V60Ring,ctx.V60Ice]}
		world.board = Circuit.new(1)
		world.board.clear_layer(false)
		ctx.check(world.board.install(1, spec) == "", "融合霜火激光试装")
		world.plan = world.board.compile_plan()
		world.plan.focused = true
		world.aim = Vector2.RIGHT
		world.pilot = p
		world.ammo = world.plan.capacity
		world.beam_time = 5.0
		world.sustain_beam(0.01)
		ctx.check(world.plan.zone == ctx.V60Ice and not world.beam.fused_events.is_empty() and world.beam.paths.any(func(path):return path.tone == "purple")
			and not world.beam.contacts.is_empty() and not world.beam.tips.is_empty(), "融合紫束保留触点与末端")
		var points = preload("res://scripts/lab.gd").beam_orbit_points(world.beam)
		ctx.check(points.size() >= 2 and world.events.zones.size() >= 3 and world.events.beam_wait > 0, "紫束沿线均匀铺冰并冷却")
		for point in points:
			ctx.check(world.events.zones.any(func(z):return z.p.distance_to(point.p) <= 28.0)
				and world.shots.any(func(b):return b.get("burn_zone",false) and b.center.distance_to(point.p) <= b.radius), "紫束穿透与末端双区域触发")
		world.shots.clear()
		world.events.zones.clear()
		world.sustain_beam(0.01)
		ctx.check(world.shots.is_empty() and world.events.zones.is_empty(), "冰区与星焰不会逐帧刷屏")
		var contacts: PackedVector2Array = world.beam.zone_points("hit")
		var ends: PackedVector2Array = world.beam.zone_points("end")
		ctx.check(not contacts.is_empty() and not ends.is_empty()
			and contacts.size() <= world.beam.contacts.size() and ends.size() <= world.beam.tips.size(), "激光命中与终点各自筛选")
		for trigger in ["hit","end"]:
			world.events.reset()
			world.plan.zone = ctx.V60Ice.duplicate()
			world.plan.zone.trigger = trigger
			world.plan.utility = ctx.V60Turret
			world.plan.status = ctx.V60Venom
			world.plan.motion = ctx.V60Wave
			world.sustain_beam(0.01)
			var expected: PackedVector2Array = world.beam.zone_points(trigger)
			ctx.check(not expected.is_empty() and world.events.zones.map(func(z):return z.p) == Array(expected)
				and world.events.turrets.size() == 1, "紫束按触发条件布点，兼容摆动和装置 " + trigger)
			var state: Dictionary = a.enemies[0] if world == a else t.target_effects[0]
			ctx.check(state.get("ailments",{}).has("poison"), "激光施加剧毒")
		world.events.reset()

static func _v60_wav(ctx: SceneTree, path: String, rate: int, channels: int, bits: int) -> void:
	var bytes = PackedByteArray()
	bytes.resize(800 * channels * bits / 8)
	bytes.fill(128)
	var file = FileAccess.open(path, FileAccess.WRITE)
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

static func _v60_silence(ctx: SceneTree) -> PackedByteArray:
	var encoded = (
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

static func _test_v60_media(ctx: SceneTree, tmp: String) -> void:
	var sfx = tmp.path_join("sfx")
	var bgm = tmp.path_join("bgm")
	var secondary = tmp.path_join("secondary")
	for dir in [sfx, bgm, secondary]:
		ctx.check(DirAccess.make_dir_recursive_absolute(dir) == OK, "创建临时素材目录")
	var fx = sfx.path_join("shoot.wav")
	var song = bgm.path_join("main_1.wav")
	var lower = secondary.path_join("shoot.wav")
	_v60_wav(ctx, fx, 8000, 1, 8)
	_v60_wav(ctx, lower, 44100, 2, 16)
	_v60_wav(ctx, song, 16000, 2, 16)
	var roots = [tmp, {"sfx":secondary}]
	var audio = ctx.V510Audio.new()
	ctx.root.add_child(audio)
	var original_muted = ctx.V510Audio.muted
	var original_bgm_muted = ctx.V510Audio.bgm_muted
	var original_track = ctx.V510Audio.selected_bgm
	var original_mode = ctx.V510Audio.bgm_title_mode
	ctx.V510Audio.bgm_title_mode = "loop"
	if audio.headless:
		# 用无头音频驱动验证播放器切换，保持真实设备和用户音量设置不变。
		audio.headless = false
		audio.bgm_player = AudioStreamPlayer.new()
		audio.add_child(audio.bgm_player)
		var player = AudioStreamPlayer.new()
		audio.add_child(player)
		audio.players.append(player)
		ctx.V510Audio.muted = false
		ctx.V510Audio.bgm_muted = false
		ctx.V510Audio.selected_bgm = "main_1"
	audio.current_bgm = "title"
	audio.last_played.shoot = 12
	ctx.V510Audio.reload_custom_audio(audio, roots)
	var info = ctx.V510Audio.sample_info("shoot")
	var track = ctx.V510Audio.bgm_info("main_1")
	var wav: AudioStreamWAV = ctx.V510Audio._cache.shoot
	var music: AudioStreamWAV = ctx.V510Audio._bgm_cache.main_1
	ctx.check(info.source == "custom" and info.path == fx and is_equal_approx(info.duration_sec,0.1) and audio.last_played.is_empty(), "自定义根目录优先级与播放器刷新")
	ctx.check(wav.format == AudioStreamWAV.FORMAT_8_BITS and not wav.stereo and wav.data[0] == 0 and ctx.V510Audio.sample_bytes("shoot") == 800, "8位单声道偏移与扩展块跳过")
	ctx.check(track.source == "custom" and track.path == song and music.stereo and music.mix_rate == 16000 and music.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and music.loop_end == 800 and is_equal_approx(track.duration_sec, 0.05), "16位立体声配乐按帧循环")
	_v60_wav(ctx, fx, 32000, 2, 16)
	ctx.V510Audio.reload_custom_audio(audio, roots)
	ctx.check(ctx.V510Audio._cache.shoot.mix_rate == 32000 and ctx.V510Audio._cache.shoot != wav, "同路径替换立即生效")
	var ogg = _v60_silence(ctx)
	var ogg_fx = sfx.path_join("shoot.ogg")
	var ogg_bgm = bgm.path_join("main_1.ogg")
	for path in [ogg_fx,ogg_bgm]:
		var file = FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(ogg)
		file.close()
	ctx.V510Audio.reload_custom_audio(audio, roots)
	ctx.check(ctx.V510Audio.sample_info("shoot").path == ogg_fx and ctx.V510Audio._cache.shoot is AudioStreamOggVorbis
		and not ctx.V510Audio._cache.shoot.loop and ctx.V510Audio.sample_bytes("shoot") == ogg.size(), "同目录优先 Vorbis，音效不循环")
	ctx.check(ctx.V510Audio.bgm_info("main_1").path == ogg_bgm and ctx.V510Audio._bgm_cache.main_1 is AudioStreamOggVorbis
		and ctx.V510Audio._bgm_cache.main_1.loop and ctx.V510Audio._bgm_cache.starlight == ctx.V510Audio._bgm_cache.main_1, "Vorbis 配乐循环和兼容别名")
	if DisplayServer.get_name() == "headless":
		audio.play("shoot")
		ctx.check(audio.players[0].stream == ctx.V510Audio._cache.shoot and audio.bgm_player.stream == ctx.V510Audio._bgm_cache.main_1, "音效池与在播配乐同步切换 Vorbis")
	for path in [ogg_fx,ogg_bgm]:
		ctx.check(DirAccess.remove_absolute(path) == OK, "清理临时 Vorbis")
	var bad = FileAccess.open(fx, FileAccess.WRITE)
	bad.store_string("RIFF")
	bad.close()
	ctx.V510Audio.reload_custom_audio(audio, roots)
	ctx.check(ctx.V510Audio.sample_info("shoot").path == lower, "坏文件顺延至下一根目录")
	for path in [fx,song,lower]:
		ctx.check(DirAccess.remove_absolute(path) == OK, "移除测试音频")
	ctx.V510Audio.reload_custom_audio(audio, roots)
	ctx.check(ctx.V510Audio.sample_info("shoot").source == "builtin" and ctx.V510Audio.bgm_info("main_1").source == "builtin" and ctx.V510Audio.sample_bytes("graze") > 0, "删除自定义音频后回退且兼容擦弹音")
	var ids = {}
	for item in ctx.V510Audio.SFX_CATALOG:
		ids[item.id] = true
		ctx.check(item.has_all(["name","category","trigger","play_mode","rec_dur","min_gap_ms","pitch_range","anim_tag"])
			and ctx.V510Audio.sample_bytes(item.id) > 0 and ctx.V510Audio.sample_info(item.id).duration_sec > 0, "试听台目录与合成兜底 " + item.id)
	ctx.check(ids.size() == 29 and ctx.V510Audio.SFX_CATALOG.size() == 29, "29组音效无重复")
	if DisplayServer.get_name() == "headless":
		ctx.check(audio.players[0].stream == null and audio.bgm_player.stream == ctx.V510Audio._bgm_cache.main_1, "回退后播放器不保留旧资源")
	audio.set_bgm("")
	if is_instance_valid(audio.bgm_player):
		audio.bgm_player.stream = null
	ctx.V510Audio.muted = original_muted
	ctx.V510Audio.bgm_muted = original_bgm_muted
	ctx.V510Audio.selected_bgm = original_track
	ctx.V510Audio.bgm_title_mode = original_mode
	audio.free()
	ctx.V510Audio.reload_custom_audio()
	var data: Dictionary = ctx.V57Roster.CHARACTERS[0]
	var png = tmp.path_join(data.id + ".png")
	for size in [12,18]:
		var img = Image.create(size, 10, false, Image.FORMAT_RGBA8)
		img.fill(Color.AQUA)
		ctx.check(img.save_png(png) == OK, "生成临时机师贴图")
		ctx.V57Roster.reload_custom_sprites(tmp)
		ctx.check(ctx.V57Roster.get_sprite(data).get_width() == size, "同名机师贴图热重载")
	ctx.check(DirAccess.remove_absolute(png) == OK, "清理临时机师贴图")
	ctx.check(ctx.V57Roster.reload_custom_sprites(tmp)[data.id] == data.sprite_path and ctx.V57Roster.get_sprite(data) != null, "机师回退到原贴图")
	ctx.V57Roster.reload_custom_sprites()
	for dir in [sfx,bgm,secondary]:
		ctx.check(DirAccess.remove_absolute(dir) == OK, "清理临时素材目录")

static func _v57_buy_tutorial(ctx: SceneTree, a: Node2D) -> void:
	var modal: CanvasLayer = a.nl_modal
	modal.library_path = "user://smoke_v59_smoke_v57_tutorial_%d.json" % OS.get_process_id()
	ctx._v53_key(a, KEY_N)
	modal._use_prompt(modal.NlForge.EXAMPLES[0])
	ctx.check(modal.apply_to_host() and a.tutorial.stage == 5 and a.props.size() == 1 and a.enemies.size() == 3, "教学打造后进入晶簇演练")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(modal.library_path))

static func test_v57(ctx: SceneTree) -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	ctx.root.add_child(arena)
	arena.set_physics_process(false)
	var path = "user://smoke_v59_v57_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	arena.nl_modal.library_path = path
	_test_v57_cap_notices(ctx, arena)
	_test_v57_gun_limits(ctx)
	_test_v57_ai_balance_and_warehouse(ctx, path)
	_test_v57_shop_only_forge(ctx, arena)
	_test_v57_tier_waves_and_gold_odds(ctx, arena)
	_test_v57_skill_energy_rework(ctx, arena)
	_test_v57_tutorial_forge_step(ctx, arena)
	arena.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func _test_v57_cap_notices(ctx: SceneTree, a: Node2D) -> void:
	a.setup_run(0, 1, 5701)
	a.wave = 3
	a.enter_hub(true, false)
	var b: Circuit = a.board
	b.owned["加速"] = 3
	b.owned["首击"] = 1
	var full = ctx.V57Roster.reward_cap_notice(b, [], {"parts":["加速"]})
	ctx.check(full.warn and full.gold == 14 and full.badge == "已满上限·折现+14G" and "(3/3)" in full.detail, "满配弹道件折现预告")
	var item = {"kind":"gun_part", "part":"首击", "name":"首击", "price":35, "sold":false, "pos":a.pilot}
	var gun = ctx.V57Shop.item_cap_notice(b, [], item)
	ctx.check(gun.warn and gun.gold == 28 and "(1/1)" in gun.detail and "首击" in gun.detail, "枪械限一件预告")
	a.credits = 100
	a.shop_stock = [item]
	ctx.check(a.buy_shop_item(0) and a.credits == 93 and "+28G" in a.banner_text and "折算" in a.banner_text, "商品扣款后折现播报")
	b.owned["索敌"] = 2
	var pack = {"kind":"flight_pack", "parts":["索敌","索敌"], "title":"补给", "color":Color.WHITE}
	ctx.check(ctx.V57Roster.reward_cap_notice(b, [], pack).gold == 20, "同包预判第二枚溢出")
	a.reward_choices = [pack]
	a.reward_claimed = false
	a.claim_reward(0)
	ctx.check(a.credits == 113 and "+20G" in a.banner_text and b.owned["索敌"] == 3, "同包只折现一枚并播报")
	var bp: Dictionary = ctx.V57Roster.CUSTOM_BLUEPRINTS[0].spec
	var once: Dictionary = ctx.V57Roster.CUSTOM_BLUEPRINTS[3].spec
	a.grant_blueprint_or_gold(bp)
	var repeat = ctx.V57Shop.item_cap_notice(b, a.blueprints, {"spec":bp})
	ctx.check(repeat.warn and repeat.badge == "已持有" and "棱镜" in repeat.detail, "常驻制品同名已持有预告")
	a.grant_blueprint_or_gold(bp)
	ctx.check(a.blueprints.size() == 1 and a.credits == 113, "常驻制品重复不重复入库")
	a.grant_blueprint_or_gold(once)
	var stock = ctx.V57Roster.reward_cap_notice(b, a.blueprints, {"spec": once})
	ctx.check(stock.warn and stock.badge == "已持有" and stock.gold == 0, "紫晶裂变同为永久常驻，持有后无需重复合成")
	a.reward_claimed = false
	a.phase = "reward"
	a.reward_choices = [{"kind":"wildcard_core", "title":"✦ 万能核心", "wildcards":1, "bonus_gold":10, "color":Color("B38CFF")}]
	a.claim_reward(0)
	ctx.check(a.phase == "shop" and a.wildcard_cores == 1 and a.credits == 123, "战利品万能核心切场后准确入账")

static func _test_v57_gun_limits(ctx: SceneTree) -> void:
	var b = Circuit.new()
	b.unlimited = true
	b.clear_layer(false)
	for pair in Circuit.GUN_MUTEX:
		for direction in 2:
			b.clear_layer(true)
			var old: String = pair[direction]
			var part: String = pair[1 - direction]
			var from_slot = Circuit.GUN_PARTS.find(old)
			var to_slot = Circuit.GUN_PARTS.find(part)
			ctx.check(b.equip(true, from_slot, old) and not b.equip(true, to_slot, part) and "互斥" in b.reason, "互斥拦截 " + part)
			b.gun[to_slot] = part
			ctx.check("互斥" in b.verify_invariants(), "快照互斥检查 " + part)
			b.gun[to_slot] = ""
			ctx.check(b.smart_toggle_gun_part(part).action == "swapped" and not b.gun.has(old) and b.gun.has(part) and b.verify_invariants() == "", "点击替换 " + part)
			ctx.check(b.drop_shelf_part(true, old, from_slot).ok and not b.gun.has(part) and b.verify_invariants() == "", "拖入替换 " + old)
	b.clear_layer(true)
	for part in ["扩容", "快换", "收束", "穿透", "速射"]:
		ctx.check(b.smart_toggle_gun_part(part).ok, "合法装配 " + part)
	ctx.check(not b.equip(true, 5, "尾弹") and "弹匣" in b.reason, "每部位两件")
	ctx.check(not b.equip(true, 1, "并排") and "5/5" in b.reason, "全枪五件")
	ctx.check(b.equip(true, 6, "慢射") and b.move_or_swap_slot(true, 6, 8).ok and b.verify_invariants() == "", "满配仍能直接替换、同部位排序")
	b.gun[1] = "扇射"
	ctx.check("5/5" in b.verify_invariants(), "非法六件快照")
	b.gun[1] = ""
	b.gun[5] = "尾弹"
	ctx.check("弹匣" in b.verify_invariants(), "单部位三件快照")
	b.clear_layer(true)
	for part in ["首击", "扩容", "快换"]:
		b.smart_toggle_gun_part(part)
	var before = b.snapshot()
	ctx.check(not b.smart_toggle_gun_part("尾弹").ok and b.gun == before.gun and b.verify_invariants() == "", "跨部位互斥替换失败完整回滚")
	for i in 24:
		b.random_build(true)
		ctx.check(b.verify_invariants() == "" and b.gun_count() <= 5, "随机整枪合法 %d" % i)
	for style in ["burst","prism","barrage"]:
		b.apply_style(style)
		ctx.check(b.verify_invariants() == "", "流派装配合法 " + style)
	for goal in Circuit.PREDICT_GOALS:
		b.predict_best([], goal.id, true)
		ctx.check(b.verify_invariants() == "", "智能预测合法 " + goal.id)

static func _test_v57_ai_balance_and_warehouse(ctx: SceneTree, path: String) -> void:
	var low = ctx.V57Forge.parse("「微光」星形 1W")
	var mid = ctx.V57Forge.parse("「雨点」星形 分裂3发 48度 每发45% 索敌 爆炸 2W")
	var high = ctx.V57Forge.parse("「烈焰」红蓝融合 全局 伤害1.8倍 分裂5发 每发70% 爆炸 索敌 1W")
	var lo = ctx.V57Forge.evaluate_balance(low.spec)
	var md = ctx.V57Forge.evaluate_balance(mid.spec)
	var hi = ctx.V57Forge.evaluate_balance(high.spec)
	ctx.check(low.spec.watts == 4 and lo.price == 38 and "最低 4W" in low.summary, "低功耗输入按新合成定价公式校准")
	ctx.check(mid.spec.watts == md.watts and md.watts >= md.component_watts and hi.watts > 16 and hi.watts <= 64 and lo.price <= md.price and md.price < hi.price and ctx.V57Forge.evaluate_balance(mid.spec, 6).price > md.price, "AI 组件定瓦与波次、功耗单调递增")
	var desc = ctx.V57Forge.describe_spec(mid.spec)
	ctx.check(desc.chain_text == "星形 → 分裂3发(48°·45%) → 索敌Ⅱ → 爆炸" and "溅射" in desc.effect_text and desc.rarity == "✨ 紫色试制" and not desc.balance_note.is_empty(), "中文链路与实战详情可读")
	var all_ops = ""
	for prompt in ctx.V57Forge.EXAMPLES + ["等待 重弹 减速0.5倍"]:
		var parsed = ctx.V57Forge.parse(prompt)
		var view = ctx.V57Forge.describe_spec(parsed.spec)
		all_ops += view.chain_text + view.effect_text
	for word in ["红蓝融合","光幕","星形","耗弹","星焰燃烧","分裂","偏折","变速","索敌Ⅱ","爆炸","等待","重弹"]:
		ctx.check(word in all_ops, "动作说明 " + word)
	for i in 8:
		var syn = ctx.V57Forge.synthesize_for_board(Circuit.new(i % 2), i)
		ctx.check(syn.ok and syn.spec.watts >= 4 and syn.spec.watts <= 64 and syn.spec.watts == ctx.V57Forge.evaluate_balance(syn.spec).watts, "ECHO 定瓦 %d" % i)
	var legacy: Dictionary = mid.spec.duplicate(true)
	legacy.watts = 1
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify([legacy]))
	file.close()
	ctx.check(ctx.V57Forge.load_library(path)[0].spec.watts == md.watts and JSON.parse_string(FileAccess.get_file_as_string(path))[0].watts == 1, "兼容低瓦旧档且读取不覆盖文件")
	var game: Node2D = preload("res://scenes/main.tscn").instantiate()
	ctx.root.add_child(game)
	var modal: CanvasLayer = game.nl_modal
	modal.library_path = path
	for screen in ["title","setup"]:
		game.mode_name = screen
		ctx._v53_click(game, game.library_button().get_center())
		ctx.check(modal.is_open and modal.mode == "library" and modal.lib_row.visible and not modal.apply_to_host(), "局外仓库入口 " + screen)
		modal.close_modal()
	modal.open_modal("library")
	modal.show_forge()
	ctx.check(not modal.forge_page.visible and not modal.save_current_to_library(), "局外只读入口阻止直接调用打造")
	modal.close_modal()
	game.launch_lab()
	var training: Node2D = game.active_mode
	training.set_physics_process(false)
	modal = training.nl_modal
	modal.library_path = path
	modal.open_modal("lab")
	for i in 19:
		modal._use_prompt("「芯%d」星形 爆炸" % i)
		ctx.check(modal.save_current_to_library(), "仓库保存 %d" % i)
	modal._use_prompt("「新配方」重弹")
	ctx.check(not modal.save_current_to_library() and "雨点" in modal.status_lbl.text and ctx.V57Forge.load_library(path)[19].spec.name == "雨点", "满仓提示被替换配方，单击不会丢档")
	modal.show_library()
	ctx.check(modal.saved_library.size() == 20 and modal.lib_row.get_child_count() == 8, "仓库每页六卡与两翻页键")
	var cards = []
	for control in modal.lib_row.get_children():
		if control is Panel:
			for rect in cards:
				ctx.check(not control.get_rect().intersects(rect), "局外仓库卡片互不遮挡")
			cards.append(control.get_rect())
			for child in control.get_children():
				if child is Button:
					ctx.check(child.position.x + child.size.x <= control.size.x and child.position.y + child.size.y <= control.size.y, "仓库操作按钮在卡片内")
	ctx.check(cards.size() == 6, "仓库完整 2×3")
	modal._turn_page(1)
	ctx.check(modal.page == 1 and modal.lib_row.get_child_count() == 8, "第二页六卡")
	modal._load_item(modal.saved_library[19], false)
	ctx.check(modal.parsed_spec.name == "雨点" and desc.chain_text in modal.report_text, "无提示词的旧配方也能预览")
	modal.show_library()
	modal._delete_item("芯0")
	modal._delete_item("芯0")
	ctx.check(ctx.V57Forge.load_library(path).size() == 19, "删除后重新读取")
	modal.close_modal(true)
	training.board.clear_layer(false)
	training.board.unlimited = true
	training.refresh_blueprints(ctx.V57Forge.load_library(path))
	var panel: Node2D = training.get_node("CircuitPanel")
	var point: Vector2 = panel.blueprint_card(0).get_center()
	ctx.check(training.blueprints.size() == 23 and panel.warehouse_room == "default" and panel.blueprint_pages() == 2, "默认试制库 4 枚独立分 2 页")
	panel.begin_pointer(panel.warehouse_tab_rect("player").get_center())
	ctx.check(panel.warehouse_room == "player" and panel.blueprint_pages() == 7, "玩家自制库 19 枚独立分 7 页，与默认库互不冲突")
	panel.begin_pointer(panel.warehouse_tab_rect("default").get_center())
	ctx.check(panel.shelf(11).end.y < panel.blueprint_arrow(true).position.y and panel.blueprint_card(0).end.y < panel.button(0).position.y, "右侧仓库与货架、操作行分离")
	for spec in training.blueprints:
		var view = ctx.V57Forge.describe_spec(spec)
		var height: int = panel._description_lines(view.chain_text, 12).size() * 16 + panel._description_lines(view.effect_text, 11).size() * 15
		ctx.check(height <= 78, "动作链与实战说明保留熔毁提示空间 " + spec.name)
	ctx.check(panel.begin_pointer(point) and panel.end_pointer(point) and training.board.design.name == "星环", "右侧短击装入")
	panel.begin_pointer(panel.blueprint_arrow(true).get_center())
	panel.begin_pointer(point)
	panel.update_drag(point + Vector2(7, 0))
	ctx.check(panel.is_dragging(), "7px 触发拖放")
	panel.end_pointer(panel.cell(11))
	ctx.check(training.board.grid[11] == Circuit.CUSTOM and training.board.grid.count(Circuit.CUSTOM) == 1 and training.board.design.name == "紫晶裂变", "翻页拖入 11 号槽替换")
	training.modify("remove")
	ctx.check(not training.board.grid.has(Circuit.CUSTOM), "实验制品可拆卸")
	training.nl_modal.library_path = path
	training.nl_modal.open_modal()
	training.nl_modal.show_library()
	training.nl_modal._load_item(training.nl_modal.saved_library[0], true)
	ctx.check(not training.nl_modal.is_open and training.board.design.name == "芯18", "靶场免费装入本地配方")
	game.free()

static func _test_v57_shop_only_forge(ctx: SceneTree, a: Node2D) -> void:
	a.setup_run(0, 1, 5704)
	var modal: CanvasLayer = a.nl_modal
	var spec: Dictionary = ctx.V57Forge.parse("「银光」星形 索敌 1W").spec
	var price: int = ctx.V57Forge.evaluate_balance(spec).price
	a.wave = 2
	a.enter_hub(false, false)
	ctx._v53_key(a, KEY_N)
	ctx.check(not modal.is_open and "黑市" in a.banner_text and not a.purchase_custom_blueprint(spec, price), "普通安全屋不售自制品")
	a.execute_room_target({"kind":"workbench"})
	ctx._v53_click(a, a.intermission_forge_btn().get_center())
	modal.open_modal("lab")
	ctx.check(not modal.is_open and a.blueprints.is_empty() and not a.can_use_forge(), "常规改装台禁止免费制作")
	a.wave = 3
	a.enter_hub(true, false)
	a.credits = price - 1
	ctx._v53_key(a, KEY_N)
	modal.show_forge()
	modal._use_prompt("「银光」星形 索敌 1W")
	ctx.check(modal.is_open and modal.mode == "shop" and modal.install_btn.disabled and not modal.apply_to_host(), "余额不足拒绝购买")
	ctx.check(a.credits == price - 1 and a.blueprints.is_empty() and not a.purchase_custom_blueprint(spec, 1), "伪造报价不扣款、不入库")
	var cheap = spec.duplicate(true)
	cheap.watts = 1
	a.credits = price + 500
	a.board.owned["索敌"] = 1
	ctx.check(not a.purchase_custom_blueprint(cheap, price), "拒绝手改瓦数")
	modal.refresh_parse()
	ctx.check(modal.apply_to_host() and not modal.apply_to_host() and a.credits == 500 and int(a.board.owned.get("索敌", 0)) == 0 and a.blueprints == [spec] and not a.board.grid.has(Circuit.CUSTOM), "合成扣款与消耗引用模块一次，先入库后装配")
	ctx.check(not a.editing and a.require_fire_release, "合成退出后恢复安全屋并拦截残留左键")
	# v8.0：黑市实体试制制作台严格要求人物走近后点击或按 F 交互
	a.pilot = Vector2(720, 420)
	ctx._v53_click(a, ctx.V57Shop.FORGE_STATION_RECT.get_center())
	ctx.check(not modal.is_open and a.interact_ping_t > 0.0, "远处点击实体试制制作台提示走近交互")
	a.pilot = Vector2(210, 520)
	ctx._v53_click(a, ctx.V57Shop.FORGE_STATION_RECT.get_center())
	ctx.check(modal.is_open, "走近点击黑市实体试制制作台成功打开")
	modal.close_modal()
	a.execute_room_target({"kind":"workbench"})
	var panel: Node2D = a.panel_node
	ctx._v53_click(a, panel.blueprint_card(0).get_center())
	ctx.check(a.board.design == spec and a.board.grid.has(Circuit.CUSTOM), "本局仓库短击装入")
	ctx._v53_key(a, KEY_N)
	modal.show_library()
	var item: Dictionary = modal.saved_library[0]
	var item_rec: Dictionary = ctx.V57Forge.evaluate_balance(item.spec, 3).recipe
	for mk in item_rec.modules:
		a.board.owned[mk] = int(a.board.owned.get(mk, 0)) + int(item_rec.modules[mk])
	a.wildcard_cores += int(item_rec.wildcards)
	modal.refresh_library_ui(false)
	var old_credit: int = a.credits
	modal._load_item(item, true)
	ctx.check(not modal.is_open and a.editing and a.credits == old_credit - int(item_rec.price) and a.blueprints.size() == 2, "黑市改装台消耗材料合成局外配方并恢复试射舱")
	var point: Vector2 = panel.blueprint_card(1).get_center()
	ctx._v53_mouse(a, point, true)
	ctx._v53_drag_to(a, panel.cell(2))
	ctx._v53_mouse(a, panel.cell(2), false)
	ctx.check(a.board.grid[2] == Circuit.CUSTOM and a.board.design == item.spec and a.board.verify_invariants() == "", "商店入库后拖放可用")
	a.board.owned["索敌"] = 1
	ctx.check(not a.purchase_custom_blueprint(spec, price) and a.blueprints.size() == 2, "已持有同款试制拒绝重复扣材料合成")
	var high: Dictionary = ctx.V57Roster.CUSTOM_BLUEPRINTS[3].spec
	a.grant_blueprint_or_gold(high)
	ctx.check(panel.warehouse_room == "default" and panel.blueprint_page == 0, "新增默认试制自动切至默认库")
	a.grant_blueprint_or_gold(ctx.V57Roster.CUSTOM_BLUEPRINTS[4].spec)
	a.grant_blueprint_or_gold(ctx.V57Roster.CUSTOM_BLUEPRINTS[5].spec)
	ctx.check(panel.warehouse_room == "player" and panel.blueprint_page == 1, "新增自制试制自动切至自制库并定位到最新页")
	a.install_blueprint(2)
	ctx.check(a.armed_single_use_name() == "" and a.consume_single_use_blueprints().is_empty() and a.blueprints.count(high) == 1, "v7.0 紫晶裂变永久常驻，零熔毁消耗")
	a.start_wave(4)
	ctx.check(not a.can_use_forge() and not a.purchase_custom_blueprint(spec, price), "战斗不能沿用黑市权限")

static func _test_v57_tier_waves_and_gold_odds(ctx: SceneTree, a: Node2D) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 5705
	var bps = ctx.V57Roster.all_blueprints(true)
	var expected = {"棱镜":6,"星环":6,"极光折跃":8,"折光追击":8,"时空折跃":10,"超星棱镜":11,"紫晶裂变":10,"双星超新星":10}
	for bp in bps:
		ctx.check(bp.watts == expected[bp.name] and bp.spec.watts == bp.watts, "内外定瓦一致 " + bp.name)
		ctx.check(not ctx.V57Roster.is_single_use_blueprint(bp.spec), "永久常驻判定 " + bp.name)
	for wave in range(1, 9):
		for shop in [true, false]:
			var pool = ctx.V57Roster.available_blueprints_for_wave(wave, true, shop)
			var gold: bool = wave >= (6 if shop else 7)
			var purple: bool = wave >= (3 if shop else 4)
			var size: int = 8 if gold else (4 if purple else 0)
			var want_tier: int = 3 if gold else (2 if purple else 1)
			ctx.check(pool.size() == size and ctx.V57Roster.max_module_tier_for_wave(wave, shop) == want_tier, "黑市与常规池开放边界 %d / %s" % [wave, shop])
	# 方案 A：全奖励池与黑市严格统一「紫≥3黑市/4常规、金与史诗≥6黑市/7常规」，1–3波零紫零金零史诗！
	a.setup_run(0, 1, 5708)
	var seen_power_cell = false
	var seen_vamp_w4 = false
	var seen_overclock_w7 = false
	var overclock_hits = 0
	var armor_hits = 0
	for w_chk in range(1, 8):
		for t_i in 35:
			rng.seed = 5800 + w_chk * 100 + t_i
			var r_list: Array = ctx.V57Roster.build_rewards(a.board, rng, w_chk, true)
			for card in r_list:
				var r_str = String(card.get("rarity", ""))
				var k_str = String(card.get("kind", ""))
				if w_chk <= 3:
					ctx.check(not ("紫" in r_str) and not ("金" in r_str) and not ("史诗" in r_str) and k_str != "overclock" and k_str != "vamp_relic" and k_str != "blueprint" and card.color != Color("FFC262"), "第 %d 波奖励绝不出现紫/金/史诗 (%s)" % [w_chk, k_str])
				elif w_chk <= 6:
					ctx.check(not ("金" in r_str) and not ("史诗" in r_str) and k_str != "overclock" and not bool(card.get("single_use", false)) and card.color != Color("FFC262"), "第 %d 波奖励绝不出现金色/史诗 (%s)" % [w_chk, k_str])
				if k_str == "power_cell":
					seen_power_cell = true
				elif k_str == "vamp_relic" and w_chk >= 4:
					seen_vamp_w4 = true
				elif k_str == "overclock" and w_chk >= 7:
					seen_overclock_w7 = true
					overclock_hits += 1
				elif k_str == "armor_kit" and w_chk >= 7:
					armor_hits += 1
	ctx.check(seen_power_cell and seen_vamp_w4 and seen_overclock_w7, "便携储能电芯(W1–6)、紫色纳米汲取(W4+)、金色史诗反应堆超频(W7+)按波次开放")
	# 验证第 7 波反应堆超频按金色低权重刷新（远低于常规卡）
	overclock_hits = 0
	armor_hits = 0
	for t_g in 800:
		rng.seed = 7000 + t_g
		for card in ctx.V57Roster.build_rewards(a.board, rng, 7, true):
			if card.kind == "overclock":
				overclock_hits += 1
			elif card.kind == "armor_kit":
				armor_hits += 1
	ctx.check(overclock_hits > 0 and float(overclock_hits) / maxf(1.0, float(armor_hits)) < 0.60, "反应堆超频遵循金色低权重刷新 (%d vs %d)" % [overclock_hits, armor_hits])
	# 验证第 3 波黑市货架零金色卡片，且便携储能电芯可正常拾取生效
	var s3: Array = preload("res://scripts/shop_room.gd").generate_stock(a.board, rng, 3, true, 7)
	for it3 in s3:
		ctx.check(it3.color != Color("FFC262"), "第 3 波黑市货架不含金色外观卡片 (%s)" % String(it3.name))
	a.player_hp = 20.0
	var w_before: int = a.bonus_watts
	a.reward_choices = [{"kind":"power_cell","rarity":"精良","color":Color("4FEAC8"),"title":"便携储能电芯","watts":1,"heal":14.0}]
	a.reward_claimed = false
	a.phase = "hub"
	a.claim_reward(0)
	ctx.check(a.bonus_watts == w_before + 1 and a.board.bonus_watts == w_before + 1 and is_equal_approx(a.player_hp, 34.0), "便携储能电芯拾取正确增加 +1W 供电与 +14 生命")
	var gold_parts = 0
	var gold_bps = 0
	var sample = [bps[0], bps[3]]
	for i in 12000:
		gold_parts += int(ctx.V57Roster.pick_weighted_module(rng, ["索敌","分裂"]) == "分裂")
		gold_bps += int(ctx.V57Roster.pick_weighted_blueprint(rng, sample).name == "紫晶裂变")
	for n in [gold_parts, gold_bps]:
		var ratio = float(n) / float(12000 - n)
		ctx.check(absf(ratio - 0.35) < 0.03, "金紫等量候选实测比 %.4f" % ratio)
	a.setup_run(0, 1, 5705)
	for wave in [3, 4, 6, 7]:
		a.start_wave(wave)
		var found_bp = false
		var found_wc = false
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
		ctx.check(not found_bp and found_wc == (wave >= 4), "敌机零蓝图掉落、W4+ 掉落万能核心 W%d" % wave)
	ctx.check(a.wildcard_cores >= 1, "战场万能核心可拾取入库")

static func _test_v57_skill_energy_rework(ctx: SceneTree, a: Node2D) -> void:
	for pilot in 3:
		a.setup_run(pilot, 1, 5706)
		var base: float = a.char_data.skill_cd
		a.skill_cd_mult = 0.001
		ctx.check(is_equal_approx(a.skill_cooldown_max(), base / 3.0), "冷却极限为三倍 %d" % pilot)
		a.skill_energy = 0
		a._physics_process(0.02)
		ctx.check(is_equal_approx(a.skill_energy, 0.02 * 12.0 / base), "实测每帧自然充能 %d" % pilot)
		var pos = Vector2(450, 360)
		a.enemies = [a.make_enemy("scout", pos)]
		a.skill_energy = 0.5
		a.damage_enemy(0, 1.0, pos, "laser")
		ctx.check(a.skill_energy == 0.5, "非致死伤害零回能")
		a.damage_enemy(0, 9999.0, pos)
		ctx.check(a.skill_energy == 1.5, "击杀精确一格")

static func _test_v57_tutorial_forge_step(ctx: SceneTree, a: Node2D) -> void:
	a.setup_tutorial()
	a.tutorial._advance_to(a, 3)
	ctx._v53_key(a, KEY_I)
	ctx._v53_key(a, KEY_I)
	ctx.check(a.tutorial.stage == 4 and a.credits >= 100 and not a.tutorial.forged_blueprint, "教学第四阶段赠送体验金")
	for key in [KEY_TAB, KEY_Q, KEY_I, KEY_SPACE, KEY_E, KEY_ESCAPE, KEY_ENTER, KEY_R]:
		ctx._v53_key(a, key)
	ctx._v53_click(a, a.FIELD.get_center(), MOUSE_BUTTON_RIGHT)
	a.fire()
	a.tutorial.step(a, 0.1)
	ctx.check(a.shots.is_empty() and a.skills_used == 0 and a.tutorial.stage == 4 and not a.stats_open and not a.settings_open and a.props.is_empty(), "未购买前严格锁定实战与跳过")
	var modal: CanvasLayer = a.nl_modal
	ctx._v53_click(a, a.TutorialStage.FORGE_CTA.get_center())
	ctx.check(modal.is_open and modal.library_tab.disabled and not modal.apply_to_host(), "高亮入口仅允许亲手打造")
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(not modal.is_open and a.tutorial.stage == 4, "关闭工坊不跳步")
	a.pilot = a.TutorialStage.BENCH_RECT.get_center()
	a.tutorial.step(a, 0.01)
	ctx.check(modal.is_open and modal.mode == "shop", "走上教学台进入付费工坊")
	modal._inspire()
	var price: int = ctx.V57Forge.evaluate_balance(modal.parsed_spec).price
	var balance: int = a.credits
	ctx.check(modal.parsed_spec.watts == ctx.V57Forge.evaluate_balance(modal.parsed_spec).watts and "AI 定瓦" in modal.report_text and "合成成本" in modal.report_text and ("%d W" % modal.parsed_spec.watts) in modal.watts_lbl.text and str(price) in modal.install_btn.text, "教学 ECHO 显示定瓦与合成成本")
	ctx.check(modal.apply_to_host() and a.tutorial.forged_blueprint and a.tutorial.stage == 5 and a.credits == balance - price, "制作合成后推进到毕业演练")
	ctx.check(a.blueprints.size() == 1 and ctx.V57Forge.load_library(modal.library_path)[0].spec.name == a.blueprints[0].name and not a.can_use_forge(), "教学双仓入库且合成仅一次")
	a.damage_prop(0, 25.0, a.props[0].p)
	a.advance_props(0.45)
	a.advance_shots(0.01)
	a.tutorial.step(a, 0.01)
	ctx.check(a.tutorial.stage == 6 and a.enemies.is_empty(), "第六步引爆 TNT 毕业")
	a.setup_run(0, 1, 5707)
	ctx.check(a.blueprints.is_empty() and not a.board.grid.has(Circuit.CUSTOM) and a.credits < 100, "正式局库存与金币独立")

static func test_v58(ctx: SceneTree) -> void:
	var a = ctx.V58DrawProbe.new()
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	var training: Node2D = preload("res://scenes/lab.tscn").instantiate()
	ctx.root.add_child(training)
	training.set_physics_process(false)
	var path = "user://smoke_v59_v58_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	a.nl_modal.library_path = path
	training.nl_modal.library_path = path
	_test_v58_forge_tab_order_and_default(ctx, a, training)
	await _test_v58_star_pierce_and_visual_sync(ctx, a, training)
	await _test_v58_inspect_card(ctx, a, training)
	a.free()
	training.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func _test_v58_forge_tab_order_and_default(ctx: SceneTree, a: Node2D, training: Node2D) -> void:
	a.setup_run(0, 1, 5801)
	a.wave = 3
	a.enter_shop()
	var modal: CanvasLayer = a.nl_modal
	modal.saved_library = [{"old":true}]
	a.open_shop_forge()
	ctx.check(modal.default_tab.get_rect() == Rect2(24, 13, 164, 36) and modal.library_tab.get_rect() == Rect2(196, 13, 204, 36) and modal.forge_tab.get_rect() == Rect2(408, 13, 156, 36), "默认、自制与打造三页签精确坐标")
	ctx.check(modal.saved_library.is_empty() and modal.forge_page.visible and modal.forge_tab.disabled, "空黑市仓库忽略旧缓存并默认打造")
	modal._use_prompt("「飞星」星形 爆炸")
	ctx.check(modal.save_current_to_library(), "写入独立 v5.8 测试仓库")
	modal.close_modal()
	modal.saved_library.clear()
	ctx._v53_key(a, KEY_N)
	ctx.check(modal.lib_row.visible and modal.library_tab.disabled and not modal.forge_tab.disabled and "1/20" in modal.library_tab.text, "有库存的黑市默认打开仓库并高亮")
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(not modal.is_open and not a.editing, "Esc 还原黑市操作")
	training.nl_modal.open_modal("lab")
	ctx.check(training.nl_modal.forge_page.visible and training.nl_modal.saved_library.size() == 1, "靶场有库存仍默认打造")
	training.nl_modal.close_modal(true)
	training.nl_modal.open_modal("library")
	ctx.check(training.nl_modal.lib_row.visible, "局外直达仓库")
	training.nl_modal.close_modal(true)
	a.setup_tutorial()
	a.tutorial._advance_to(a, 4)
	a.open_shop_forge()
	modal.show_library()
	ctx.check(modal.is_open and modal.library_tab.disabled and modal.forge_page.visible and not modal.lib_row.visible, "教学有库存仍锁定打造")
	modal.close_modal(true)

static func _test_v58_star_pierce_and_visual_sync(ctx: SceneTree, a: Node2D, training: Node2D) -> void:
	var op: Dictionary = ctx.V57Roster.CUSTOM_BLUEPRINTS[1].spec.steps[2]
	var origin = Vector2(240, 360)
	var spec = {"star":true, "orbit":op, "pierce":1, "distance":500.0}
	a.setup_run(0, 1, 5802)
	for world in [a, training]:
		var is_arena: bool = world == a
		var tag = "战役" if is_arena else "靶场"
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
		ctx.check(world.shots.size() == 2 and world.shots[0].pierce == 0 and world.shots[1].center == Vector2(244, 360) and world.pending_burns.is_empty(), tag + "首次穿透即在接触点点燃且弹丸存活")
		world.advance_shots(0.5)
		ctx.check(world.shots.size() == 2 and world.shots[0].get("burn_zone", false) and world.shots[1].get("burn_zone", false) and world.shots[1].center == Vector2(444, 360), tag + "第二次命中弹丸消失，末端仍点燃")
		world.shots.clear()
		world.launch(origin, Vector2(400, 0), {"tone":"red", "orbit":op})
		world.advance_shots(0.01)
		ctx.check(world.shots.size() == 2 and world.shots[0].tone == "red", tag + "光幕穿透无次数限制")
		world.shots.clear()
		world.launch(Vector2(world.FIELD.end.x - 1, 360), Vector2(400, 0), spec)
		world.advance_shots(0.01)
		ctx.check(world.shots.size() == 1 and world.shots[0].get("burn_zone", false), tag + "场地边缘触发末端星环")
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
		ctx.check(world.beam.contacts.size() == 2 and world.shots.size() == 3 and world.beam_orbit_wait > 0.0, tag + "穿透激光同时点燃两个途经点和完整末端")
		var before: Array = world.shots.duplicate(true)
		world.sustain_beam(0.01)
		ctx.check(world.shots == before, tag + "各触点共享星环冷却")
		world.stop_beam()
		world.shots.clear()
	var trace = {"tips":[{"p":origin,"branch_id":1,"complete":true,"scale":1.0},{"p":Vector2.ZERO,"branch_id":2,"complete":false,"scale":1.0}], "contacts":[]}
	for id in [1, 1, 2, 2, 3, 4]:
		trace.contacts.append({"point":origin + Vector2(100 * (id - 1), 0),"target":id,"branch_id":id,"scale":1.0})
	var points: Array = training.beam_orbit_points(trace)
	var unique = {}
	for point in points:
		unique[point.p] = true
	ctx.check(points.size() == 3 and unique.size() == 3 and unique.has(origin) and not unique.has(Vector2.ZERO), "激光分支、末端与接触点去重，共享三点上限")
	trace.contacts = [
		{"point":origin, "target":1, "branch_id":1, "scale":1.0},
		{"point":origin + Vector2(20, 0), "target":1, "branch_id":2, "scale":1.0}
	]
	ctx.check(training.beam_orbit_points(trace).size() == 1, "终点与另一束光命中同一目标只落一个点")
	trace.tips.clear()
	ctx.check(training.beam_orbit_points(trace).size() == 1 and training.beam_orbit_points(trace, 2).is_empty(), "光头仍在延伸时计入穿透敌机并排除途经道具")
	a.setup_run(0, 1, 5812)
	a.obstacles.clear()
	a.mirrors.clear()
	a.enemies.clear()
	a.props = [{"kind":"capacitor", "hp":50.0, "max_hp":50.0, "flash":0.0, "p":origin, "radius":18.0}]
	a.launch(origin, Vector2.RIGHT * 200, spec)
	a.advance_shots(0.01)
	ctx.check(a.shots.size() == 2 and a.shots[0].pierce == 0 and a.props[0].hp < 50.0, "穿过道具留下星焰")
	for mode in ["combat", "hub", "shop", "intermission"]:
		if mode in ["hub", "shop"]:
			a.wave = 3
			a.enter_hub(mode == "shop", true)
			a.launch(ctx.V57Shop.DUMMY_POS, Vector2.RIGHT * 200, spec)
			a.advance_shots(0.01)
			a.advance_shots(0.01)
			ctx.check(a.shots.size() == 2 and a.shots[0].pierce == 0 and a.shots[1].merge_stacks == 1, mode + "沙袋连续帧不重复消耗穿透")
		elif mode == "intermission":
			a.execute_room_target({"kind":"workbench"})
		a.launch(Vector2(272, 190), Vector2.RIGHT * 300, spec)
		a.launch(Vector2(320, 190), Vector2.RIGHT * 300, {"shard":true})
		a.sparks.append({"p":Vector2(290,190), "v":Vector2.LEFT, "life":0.2})
		a.pylon_beams.append({"a":Vector2(270,180),"b":Vector2(300,180),"life":0.1,"max_life":0.1})
		a.queue_redraw()
		await ctx.process_frame
		await ctx.process_frame
		ctx.check(a.rendered.get(mode) == a.active_field() and a.rendered.has(mode + "_beams") and a.rendered.has(mode + "_sparks"), mode + "实际绘制进入共用弹丸、链雷、火花路径")
	for shop in [false, true]:
		a.enter_hub(shop, true)
		var stock: Array = a.shop_stock.duplicate(true)
		var rewards: Array = a.reward_choices.duplicate(true)
		a.execute_room_target({"kind":"workbench"})
		a.board.unlimited = true
		a.board.clear_layer(false)
		ctx.check(a.board.install(1, ctx.V57Roster.CUSTOM_BLUEPRINTS[1].spec) == "", "改装台装入星环")
		a.plan.star = false
		a.ammo = 0
		a.reload_left = 2.0
		a.beam_time = 0.8
		a.launch(origin, Vector2.RIGHT, spec)
		a.player_hp = 19.0
		a.player_armor = 0.0
		a.modify("play")
		ctx.check(a.player_hp == 19 and a.player_armor == a.player_max_armor, "改装台返回安全屋或黑市也只补甲")
		ctx.check(a.phase == ("shop" if shop else "hub") and a.plan == a.board.compile_plan() and a.plan.star and a.ammo == a.plan.capacity and a.reload_left == 0.0, "返回安全屋立即编译并装满新武器")
		ctx.check(a.shots.is_empty() and a.beam_time == 0.0 and a.fade_paths.is_empty() and a.sparks.is_empty() and a.pylon_beams.is_empty() and a.shop_stock == stock and a.reward_choices == rewards, "返回保留货物与奖励，不残留试射弹道和特效")

static func _v58_claim(ctx: SceneTree, a: Node2D, card: Dictionary) -> void:
	a.reward_choices = [card]
	a.reward_claimed = false
	a.claim_reward(0)

static func _test_v58_stats_buff_ledger_and_buttons(ctx: SceneTree, a: Node2D, cards: Dictionary) -> void:
	a.setup_run(0, 1, 5807)
	ctx.check(a.acquired_buffs.is_empty() and a.hp_dmg_per_10 == 0.0 and a.move_speed_mult == 1.0 and a.effective_armor_regen_delay() == 3.5 and a.player_armor == 37 and a.armor_regen_wait == 0, "新局重置所有强化与护甲等待")
	a.enter_hub(false, false)
	for i in 3:
		_v58_claim(ctx, a, cards.reward.overclock)
	var snapshot: Dictionary = a.get_player_stats_snapshot()
	var entry: Dictionary = snapshot.buff_entries[0]
	ctx.check(snapshot.buff_entries.size() == 1 and snapshot.buff_total_picks == 3 and entry.id == "overclock" and entry.count == 3 and entry.summary == "供电 +9W · 伤害 +30%", "超频三选精确合并 ×3 / +9W / +30%")
	entry.deltas.watts = 999
	ctx.check(a.acquired_buffs.overclock.deltas.watts == 9, "快照不泄露账本引用")
	for kind in ["power_cell","armor_kit","vamp_relic","capacitor","hp_to_dmg","endless_core","endless_reactor","gun_and_heal"]:
		_v58_claim(ctx, a, cards.reward[kind])
		ctx.check(a.acquired_buffs.has(kind), "战利品入账 " + kind)
	a.enter_shop()
	a.credits = 5000
	for kind in ["medkit","armor_dmg","watts","dmg","rate","cd","hp_to_dmg","blood_pact","endless_core","shield_cap"]:
		a.shop_stock = [cards.shop[kind].duplicate(true)]
		ctx.check(a.buy_shop_item(0) and a.acquired_buffs.has(kind), "黑市强化入账 " + kind)
	snapshot = a.get_player_stats_snapshot()
	ctx.check(snapshot.buff_entries.size() == 17 and snapshot.buff_total_picks == 21 and snapshot.buff_totals.hp_spent == 15 and snapshot.buff_totals.max_hp == -14 and snapshot.buff_totals.max_armor == 19, "跨来源合计 17 种 21 次并准确汇总双轨上限与血耗")
	ctx.check(snapshot.buff_totals.armor_delay_delta == -0.45 and is_equal_approx(snapshot.armor_regen_delay, 3.05) and "护甲上限 +6" in snapshot.buff_entries[-1].summary and "回甲等待 -0.45s" in snapshot.buff_entries[-1].summary, "护甲电容账本与回甲延迟")
	ctx.check(snapshot.buff_totals.heal_total == 166 and snapshot.buff_totals.move_pct == 4 and snapshot.buff_totals.lifesteal == 3 and is_equal_approx(snapshot.buff_totals.hp_dmg_per_10, 0.10), "卡面回血、速度、汲取、转伤系数累计")
	ctx.check(is_equal_approx(snapshot.buff_totals.dash_cd_pct, -35) and is_equal_approx(snapshot.buff_totals.skill_cd_pct, -20) and is_equal_approx(snapshot.buff_totals.rate_pct, 35), "冲刺、技能冷却与射速卡面百分点累计")
	ctx.check(a.hud_stats_pill_btn().position.x > 1006 and a.hud_stats_pill_btn().end.x < 1116 and a.intermission_stats_btn().end.x < a.intermission_forge_btn().position.x, "属性鼠标入口与金币、右上难度及制作台互不覆盖")
	for mode in ["combat", "hub", "shop", "intermission"]:
		if mode == "combat":
			a.start_wave(3)
		elif mode == "intermission":
			a.execute_room_target({"kind":"workbench"})
		else:
			a.enter_hub(mode == "shop", false)
		var before: Dictionary = a.board.snapshot()
		var button: Rect2 = a.intermission_stats_btn() if mode == "intermission" else a.hud_stats_pill_btn()
		ctx._v53_click(a, button.get_center())
		ctx.check(a.stats_open and a.stats_tab == 0 and a.stats_buff_page == 0, mode + "直点默认机师属性")
		await ctx.process_frame
		ctx._v53_click(a, a.stats_tab_btn(1).get_center())
		ctx._v53_click(a, Vector2(225, 340))
		ctx.check(a.stats_open and a.stats_tab == 1, mode + "切换 Buff，点面板内侧边缘不关闭")
		await ctx.process_frame
		ctx._v53_click(a, a.stats_buff_page_btn(true).get_center())
		ctx.check(a.stats_buff_page == 1, mode + "查看第二页")
		await ctx.process_frame
		ctx._v53_click(a, a.stats_buff_page_btn(true).get_center())
		ctx._v53_click(a, a.stats_buff_page_btn(true).get_center())
		ctx.check(a.stats_open and a.stats_buff_page == 2, mode + "第三页电容明细到顶")
		await ctx.process_frame
		ctx._v53_click(a, a.stats_buff_page_btn(false).get_center())
		ctx._v53_click(a, a.stats_buff_page_btn(false).get_center())
		ctx.check(a.stats_buff_page == 0, mode + "返回第一页")
		ctx._v53_click(a, a.stats_tab_btn(0).get_center())
		ctx.check(a.stats_tab == 0 and a.stats_open, mode + "切回属性")
		ctx._v53_click(a, Vector2(180, 80))
		ctx.check(not a.stats_open and a.phase == mode and a.board.snapshot() == before and a.require_fire_release, mode + "外部关闭保留构型且无走火")
		ctx._v53_key(a, KEY_I)
		ctx.check(a.stats_open and a.stats_tab == 0, mode + "键盘重新打开")
		ctx._v53_key(a, KEY_I)
		ctx.check(not a.stats_open and a.phase == mode, mode + "键盘原位关闭")
	a.modify("open")
	ctx._v53_click(a, a.intermission_stats_btn().get_center())
	ctx._v53_click(a, a.stats_close_btn().get_center())
	ctx.check(not a.stats_open and a.inside and a.editing and a.panel_node.visible, "内层查属性后保留整枪层")
	a.setup_tutorial()
	ctx.check(a.acquired_buffs.is_empty(), "教学清空强化记录")
	a.tutorial._advance_to(a, 2)
	a._open_tutorial_bench()
	ctx._v53_click(a, a.intermission_stats_btn().get_center())
	ctx._v53_key(a, KEY_I)
	ctx.check(a.tutorial_bench_locked() and not a.stats_open, "教学改装台屏蔽属性入口")
	a.setup_tutorial()
	a.tutorial._advance_to(a, 3)
	ctx._v53_click(a, a.hud_stats_pill_btn().get_center())
	ctx._v53_click(a, a.stats_tab_btn(1).get_center())
	ctx.check(a.stats_open and a.stats_tab == 0 and a.tutorial.inspected_stats, "教学 Stage 3 只读主动技页")
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(not a.stats_open and a.tutorial.stage == 4, "教学关闭属性后按原流程推进")

static func _test_v58_inspect_card(ctx: SceneTree, a: Node2D, training: Node2D) -> void:
	a.setup_run(0, 1, 5808)
	a.enter_intermission()
	for host in [a, training]:
		var panel: Node2D = host.panel_node if host == a else host.get_node("CircuitPanel")
		panel.visible = true
		var tag = "战役" if host == a else "靶场"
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
		ctx.check(info.part == "加速" and info.is_upgraded and info.watts == 3 and "Ⅱ级" in info.header and info.footer == host.tip and info.effect == Circuit.HELP["加速"], tag + "加速Ⅱ总功耗 3W，升级操作只占底栏")
		ctx.check("满叠" in info.status and "超音穿刺" in info.bonus and "速度 ×2" in info.bonus, tag + "升级与满叠专精并列")
		var hover: String = panel.action_at(panel.cell(2))
		info = panel.inspect_card_info(hover)
		ctx.check(info.slot == 2 and not info.is_upgraded and info.watts == 2 and info.effect == Circuit.HELP["加速"], tag + "悬停已装槽优先且不串用当前选中槽的升级")
		ctx.check(panel.inspect_card_info("slot:5").slot == 1, tag + "空槽悬停回退选中模块")
		info = panel.inspect_card_info("fpart:加速")
		ctx.check("满叠" in info.status and info.effect == Circuit.HELP["加速"], tag + "满叠货架保留原效果")
		host.board.reason = "升级还需 1 W。"
		host.board.owned["偏折"] = 0
		info = panel.inspect_card_info("fpart:偏折")
		ctx.check("绕盾" in info.effect and "破盾" in info.effect and info.footer == host.board.reason and info.status == "未获取", tag + "缺货及失败反馈均不覆盖偏折说明")
		host.board.set_unlocked_list(["加速"])
		info = panel.inspect_card_info("fpart:分裂")
		ctx.check("待解锁" in info.status and info.effect == Circuit.HELP["分裂"], tag + "锁定仍显示效果")
		host.board.set_unlocked_list([])
		host.board.reason = ""
		host.board.unlimited = false
		host.board.bonus_watts = -100
		info = panel.inspect_card_info("slot:1")
		ctx.check("过载" in info.footer and info.effect == Circuit.HELP["加速"], tag + "过载独立警告")
		host.board.bonus_watts = 0
		host.board.unlimited = true
		host.board.equip(false, 3, "")
		host.plan = host.board.compile_plan()
		ctx.check("×2" in panel.inspect_card_info("slot:2").bonus, tag + "二叠提示")
		host.board.owned["重弹"] = 0
		panel._refresh_res_hints()
		ctx.check(panel.inspect_card_info("fpart:重弹").status == "未获取", tag + "缺货时不虚报装入共振")
		host.board.owned["重弹"] = 1
		ctx.check("动能过载" in panel.inspect_card_info("fpart:重弹").bonus, tag + "拾取后电路不变也刷新货架共振预告")
		host.board.clear_layer(false)
		host.plan = host.board.compile_plan()
		ctx.check(panel.inspect_card_info("").header == "改装指引", tag + "空槽默认指引")
		host.blueprints = [ctx.V57Roster.CUSTOM_BLUEPRINTS[1].spec, ctx.V57Roster.CUSTOM_BLUEPRINTS[3].spec]
		host.board.equip(false, 1, "加速")
		ctx.check(host.board.install(2, host.blueprints[0]) == "", tag + "已接通试制槽")
		host.plan = host.board.compile_plan()
		info = panel.inspect_card_info("slot:2")
		ctx.check(info.part == Circuit.CUSTOM and info.spec == host.board.design and "燃烧区" in info.effect and info.watts == host.board.design.watts, tag + "悬停试制槽显示已安装设计")
		host.selected = 2
		info = panel.inspect_card_info("blueprint:1")
		ctx.check(info.spec == host.blueprints[1] and "永久" in info.bonus and "紫色试制" in info.status, tag + "仓库详情优先于已选试制槽")
		panel.queue_redraw()
		await ctx.process_frame
		host.board = Circuit.new(1)
		host.board.unlimited = true
		host.plan = host.board.compile_plan()
		info = panel.inspect_card_info("slot:1")
		ctx.check("激光" in info.effect and "340px" in info.effect and "460px" in info.effect and info.watts == 2, tag + "激光索敌附加专属机制")
		for inner in [false, true]:
			host.inside = inner
			if inner:
				host.board.equip(true, 3, "扩容")
				host.board.upgrade(true, 3)
				host.selected_gun = 3
				host.plan = host.board.compile_plan()
				info = panel.inspect_card_info("slot:3")
				ctx.check(info.is_upgraded and info.watts == 4 and info.effect == Circuit.HELP["扩容"] and "+12" in info.bonus, tag + "整枪扩容Ⅱ准确标记")
				info = panel.inspect_card_info("gpart:扩容")
				ctx.check("已装" in info.status and info.effect == Circuit.HELP["扩容"], tag + "已装整枪货架保留说明")
			var rect: Rect2 = panel.inspect_card_rect()
			var expected = Rect2(827, 580, 435, 130) if not inner else (Rect2(827, 536, 435, 166) if host == a else Rect2(827, 631, 435, 73))
			ctx.check(rect == expected, tag + "卡片坐标与高度")
			for part in panel.parts():
				info = panel.inspect_card_info(("gpart:" if inner else "fpart:") + part)
				var layout: Dictionary = panel.inspect_layout(info)
				var valid: bool = Circuit.HELP[part] in info.effect and "".join(layout.effect) == info.effect
				valid = valid and layout.top + (layout.effect.size() + layout.bonus.size()) * layout.step <= layout.bottom
				for line in layout.effect + layout.bonus:
					valid = valid and host.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, layout.size_px).x <= 407
				ctx.check(valid, tag + "说明完整并避开状态和反馈栏 " + part)
			panel.queue_redraw()
			await ctx.process_frame
