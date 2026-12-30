extends RefCounted
# 战役全场景键鼠输入分发、分层 Esc 控制与暂停/属性按钮几何（无状态委托模块）

const Circuit = preload("res://scripts/circuit.gd")
const Roster = preload("res://scripts/roster.gd")
const Profile = preload("res://scripts/profile.gd")
const Sfx = preload("res://scripts/sfx.gd")
const ShopRoom = preload("res://scripts/shop_room.gd")
const TutorialStage = preload("res://scripts/tutorial_stage.gd")
const Handbook = preload("res://scripts/handbook.gd")
const PanelScript = preload("res://scripts/panel.gd")
static func settings_menu_btn(host: Node2D, i: int) -> Rect2:
	if i == 1:
		return Rect2(468, 314, 166, 42)
	return Rect2(468, 260 + i * 54, 344, 42)

static func settings_handbook_btn(host: Node2D) -> Rect2:
	return Rect2(646, 314, 166, 42)

static func settings_handbook_stage(host: Node2D) -> Rect2:
	return Rect2(180, 122, 920, 464)

static func settings_handbook_back_btn(host: Node2D) -> Rect2:
	return Rect2(490, 598, 300, 38)

static func settings_pref_back_btn(host: Node2D) -> Rect2:
	return Rect2(490, 548, 300, 38)

static func settings_btn(host: Node2D, i: int) -> Rect2:
	if host.settings_page == 0:
		match i:
			0: return settings_menu_btn(host, 0)
			8: return settings_menu_btn(host, 2)
			9: return Rect2()
			10: return settings_menu_btn(host, 3)
	# 二级偏好设置页（分类清晰：画面与性能 / 音频与手感 / 辅助提示）
	match i:
		0: return settings_pref_back_btn(host)
		1: return Rect2(392, 206, 242, 36)
		3: return Rect2(646, 206, 242, 36)
		4: return Rect2(392, 252, 496, 36)
		5: return Rect2(392, 314, 158, 34)
		6: return Rect2(392, 356, 242, 34)
		2: return Rect2(392, 460, 242, 36)
		7: return Rect2(646, 460, 242, 36)
		8: return settings_menu_btn(host, 2)
		9: return settings_menu_btn(host, 3)
		10: return settings_menu_btn(host, 4)
	return settings_menu_btn(host, 0)

static func settings_combat_bgm_btn(host: Node2D) -> Rect2:
	return Rect2(561, 314, 158, 34)

static func settings_bgm_btn(host: Node2D) -> Rect2:
	return Rect2(730, 314, 158, 34)

static func settings_blast_shake_btn(host: Node2D) -> Rect2:
	return Rect2(646, 356, 242, 34)

static func settings_bgm_vol_btn(host: Node2D, is_plus: bool) -> Rect2:
	return Rect2(768 if is_plus else 392, 398, 120, 32)

static func _stats_click(host: Node2D, mp: Vector2) -> void:
	if host.stats_close_btn().has_point(mp) or (not host.tutorial_mode and not host.STATS_CARD.has_point(mp)):
		_show_stats(host, false)
		return
	if host.tutorial_mode and host.tutorial.stage == 3:
		return
	for i in 2:
		if host.stats_tab_btn(i).has_point(mp):
			host.stats_tab = i
			host.stats_buff_page = 0
			return
	if host.stats_tab == 1:
		for forward in [false, true]:
			if host.stats_buff_page_btn(forward).has_point(mp):
				host.stats_buff_page = clampi(host.stats_buff_page + (1 if forward else -1), 0, host._buff_pages() - 1)
				return

static func _mark_input_handled(host: Node2D) -> void:
	if host.get_viewport() != null:
		host.get_viewport().set_input_as_handled()

static func _show_stats(host: Node2D, open: bool) -> void:
	host.stats_open = open
	host.latch_fire_release()
	if open:
		host.stats_tab = 0
		host.stats_buff_page = 0
		if host.phase == "intermission" and is_instance_valid(host.panel_node):
			host.panel_node.cancel_drag()
		host.stop_beam()
		host.play_sfx("ui")
	if host.tutorial_mode and host.tutorial.stage == 3:
		if open:
			host.tutorial.inspected_stats = true
		else:
			host.tutorial.step(host, 0.0)

static func _handle_escape(host: Node2D) -> void:
	if host.tutorial_mode and host.tutorial.stage in [3, 4] and not host.stats_open and not host.nl_modal.is_open:
		return
	if host.tutorial_bench_locked():
		if is_instance_valid(host.panel_node) and host.panel_node.is_dragging():
			host.panel_node.cancel_drag()
			host.latch_fire_release()
		elif host.tutorial_spotlight_step() == 4 and host.board.can_fire():
			host.modify("play")
	elif is_instance_valid(host.nl_modal) and host.nl_modal.is_open:
		host.nl_modal.handle_escape()
	elif host.res_guide_open:
		host.res_guide_open = false
		host.latch_fire_release()
	elif host.stats_open:
		_show_stats(host, false)
	elif host.settings_open:
		host.pause_confirm = ""
		host.pause_confirm_t = 0.0
		if host.settings_page in [1, 2]:
			host.settings_page = 0
		else:
			host.settings_open = false
			host.latch_fire_release()
	elif host.phase == "intermission":
		if is_instance_valid(host.panel_node) and host.panel_node.is_dragging():
			host.panel_node.cancel_drag()
			host.latch_fire_release()
		elif host.inside:
			host.modify("back")
		elif host.return_to_hub or host.return_to_shop:
			if host.board.can_fire():
				host.modify("play")
			elif not host.overload_esc_warned:
				host.overload_esc_warned = true
				host.tip = "电力过载无法退出改装台：请拆下1枚芯片或按 Ctrl+Z 撤销（再按 Esc 打开设置）"
				host.play_sfx("deny", 1.0, 90)
			else:
				host.overload_esc_warned = false
				host.settings_page = 0
				host.settings_open = true
		else:
			host.settings_page = 0
			host.settings_open = true
	elif host.phase in ["combat", "hub", "shop", "reward", "victory", "defeat"]:
		host.stop_beam()
		host.settings_page = 0
		host.settings_open = true
	else:
		return
	_mark_input_handled(host)

static func handle_input(host: Node2D, event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_handle_escape(host)
		return
	# 教学台先于通用快捷键和按钮分发，避免选槽、撤销或打开弹窗等副作用。
	if host.tutorial_bench_locked() and event is InputEventKey:
		if event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_SPACE, KEY_TAB] and host.tutorial_spotlight_step() == 4:
			host.modify("play")
		return
	if is_instance_valid(host.nl_modal) and host.nl_modal.is_open:
		return
	# 教学判定使用事件发生时的坐标，快速拖动时按下与松开仍能命中各自的目标。
	var mp: Vector2 = Vector2.ZERO
	if event is InputEventMouseButton or (host.phase == "intermission" and event is InputEventMouseMotion):
		mp = host.get_canvas_transform().affine_inverse() * event.position
	if host.res_guide_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
			host.res_guide_page = 0 if event.keycode in [KEY_LEFT, KEY_A] else 1
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
			host.res_guide_open = false
			host.latch_fire_release()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if PanelScript.RES_CODEX_TAB_1.has_point(mp) or (host.res_guide_page > 0 and PanelScript.RES_CODEX_PREV.has_point(mp)):
				host.res_guide_page = 0
				host.play_sfx("ui", 1.02, 40)
				return
			if PanelScript.RES_CODEX_TAB_2.has_point(mp) or (host.res_guide_page < 1 and PanelScript.RES_CODEX_NEXT.has_point(mp)):
				host.res_guide_page = 1
				host.play_sfx("ui", 1.08, 40)
				return
			if PanelScript.RES_CODEX_CLOSE.has_point(mp) or not PanelScript.RES_CODEX_CARD.has_point(mp):
				host.res_guide_open = false
				host.latch_fire_release()
		return
	if host.stats_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_I:
			_show_stats(host, false)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_stats_click(host, mp)
		return
	if host.tutorial_mode and host.phase == "combat" and host.tutorial.stage == 3:
		var key_open: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_I
		var card_open: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and host._stats_entry_at(mp)
		if key_open or card_open:
			_show_stats(host, true)
		return
	if host.tutorial_mode and host.phase == "combat" and host.tutorial.stage == 4:
		var near_bench = TutorialStage.BENCH_RECT.grow(24).has_point(host.pilot)
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_N or (near_bench and event.keycode == KEY_F)):
			host.open_shop_forge()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and (TutorialStage.FORGE_CTA.has_point(mp) or TutorialStage.BENCH_RECT.has_point(mp)):
			host.open_shop_forge()
		return
	if host.settings_open:
		if host.settings_page == 2 and event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_LEFT, KEY_A]:
				host.handbook_cat = posmod(host.handbook_cat - 1, Handbook.CATEGORIES.size())
				host.handbook_topic = 0
				host.play_sfx("ui")
				return
			elif event.keycode in [KEY_RIGHT, KEY_D]:
				host.handbook_cat = posmod(host.handbook_cat + 1, Handbook.CATEGORIES.size())
				host.handbook_topic = 0
				host.play_sfx("ui")
				return
			elif event.keycode in [KEY_UP, KEY_W]:
				var tcnt: int = Handbook.CATEGORIES[host.handbook_cat].topics.size()
				host.handbook_topic = posmod(host.handbook_topic - 1, tcnt)
				host.play_sfx("ui")
				return
			elif event.keycode in [KEY_DOWN, KEY_S]:
				var tcnt: int = Handbook.CATEGORIES[host.handbook_cat].topics.size()
				host.handbook_topic = posmod(host.handbook_topic + 1, tcnt)
				host.play_sfx("ui")
				return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if host.settings_page == 0:
				if settings_menu_btn(host, 0).has_point(mp):
					host.settings_open = false
					host.pause_confirm = ""
					host.pause_confirm_t = 0.0
					host.latch_fire_release()
				elif settings_menu_btn(host, 1).has_point(mp):
					host.settings_page = 1
					host.pause_confirm = ""
					host.pause_confirm_t = 0.0
					host.play_sfx("ui")
				elif settings_handbook_btn(host).has_point(mp):
					host.settings_page = 2
					host.pause_confirm = ""
					host.pause_confirm_t = 0.0
					host.play_sfx("ui")
				elif settings_menu_btn(host, 2).has_point(mp):
					if host.pause_confirm != "restart":
						host.pause_confirm = "restart"
						host.pause_confirm_t = 2.8
						host.play_sfx("ui")
					else:
						host.pause_confirm = ""
						host.pause_confirm_t = 0.0
						host.settings_open = false
						if host.tutorial_mode:
							host.setup_tutorial()
						else:
							host.setup_run(Roster.CHARACTERS.find(host.char_data), int(host.diff_data.level))
				elif settings_menu_btn(host, 3).has_point(mp):
					if host.pause_confirm != "title":
						host.pause_confirm = "title"
						host.pause_confirm_t = 2.8
						host.play_sfx("ui")
					else:
						host.pause_confirm = ""
						host.pause_confirm_t = 0.0
						host.settings_open = false
						host.return_to_title.emit()
				else:
					host.pause_confirm = ""
					host.pause_confirm_t = 0.0
			elif host.settings_page == 2:
				if settings_handbook_back_btn(host).has_point(mp):
					host.settings_page = 0
					host.play_sfx("ui")
				else:
					var hit = Handbook.hit_test(settings_handbook_stage(host), host.handbook_cat, mp)
					if hit.kind == "cat":
						host.handbook_cat = int(hit.index)
						host.handbook_topic = 0
						host.play_sfx("ui")
					elif hit.kind == "topic":
						host.handbook_topic = int(hit.index)
						host.play_sfx("ui")
			else:
				if settings_pref_back_btn(host).has_point(mp):
					host.settings_page = 0
					host.play_sfx("ui")
				elif settings_btn(host, 1).has_point(mp):
					host.fullscreen = not host.fullscreen
					Profile.apply_display_mode(host.fullscreen)
					host._save_settings({"fullscreen": host.fullscreen})
				elif settings_btn(host, 2).has_point(mp):
					host.show_aim_guide = not host.show_aim_guide
					host._save_settings({"show_aim_guide": host.show_aim_guide})
				elif settings_btn(host, 3).has_point(mp):
					host.budget.cycle_tier()
					host.high_fx = host.budget.high_fx_enabled()
					host.beam.max_paths = host.budget.effective_max_paths()
					host._save_settings({"perf_tier": host.budget.tier_index})
				elif settings_btn(host, 4).has_point(mp):
					host._toggle_telemetry()
					host.play_sfx("ui")
				elif settings_btn(host, 5).has_point(mp):
					Sfx.muted = not Sfx.muted
					host._save_settings({"sfx_muted": Sfx.muted})
					if not Sfx.muted:
						host.play_sfx("ui")
				elif settings_combat_bgm_btn(host).has_point(mp):
					Sfx.combat_bgm_muted = not Sfx.combat_bgm_muted
					host._save_settings({"combat_bgm_muted": Sfx.combat_bgm_muted})
					if is_instance_valid(host.sfx):
						host.sfx.sync_bgm()
					host.play_sfx("ui")
				elif settings_bgm_btn(host).has_point(mp):
					host._save_settings(Sfx.cycle_bgm())
					if is_instance_valid(host.sfx):
						host.sfx.sync_bgm()
					host.play_sfx("ui")
				elif settings_bgm_vol_btn(host, false).has_point(mp) or settings_bgm_vol_btn(host, true).has_point(mp):
					var step_v = 0.2 if settings_bgm_vol_btn(host, true).has_point(mp) else -0.2
					var next_v = clampf(roundf((Sfx.bgm_level + step_v) * 5.0) / 5.0, 0.2, 1.0)
					host._save_settings({"bgm_volume": next_v, "combat_bgm_muted": false})
					Sfx.apply_audio_prefs({"bgm_volume": next_v, "bgm_muted": Sfx.bgm_muted, "combat_bgm_muted": false, "sfx_muted": Sfx.muted, "sfx_volume": Sfx.sfx_level, "bgm_track": Sfx.selected_bgm, "bgm_title_mode": Sfx.bgm_title_mode}, host.sfx)
					host.play_sfx("ui")
				elif settings_btn(host, 6).has_point(mp):
					host.shake_enabled = not host.shake_enabled
					if not host.shake_enabled:
						host.shake_trauma = 0.0
						host.hitstop_t = 0.0
					host._save_settings({"shake_enabled": host.shake_enabled})
					host.play_sfx("ui")
				elif settings_blast_shake_btn(host).has_point(mp):
					host.blast_shake_enabled = not host.blast_shake_enabled
					host._save_settings({"blast_shake_enabled": host.blast_shake_enabled})
					host.play_sfx("ui")
				elif settings_btn(host, 7).has_point(mp) and not host.tutorial_mode:
					host.guide_enabled = not host.guide_enabled
					host._save_settings({"guide_enabled": host.guide_enabled})
					if host.guide_enabled:
						host.guide_done = {"combat": false, "intermission": false, "gun": false}
						host.combat_guide_t = 0.0
					host.play_sfx("ui")
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			host._toggle_telemetry()
			return
		if event.keycode == KEY_I and host.phase in ["combat", "hub", "shop", "intermission"]:
			if not host.tutorial_allows_combat_action("stats"):
				return
			_show_stats(host, true)
			return
		if host.phase == "combat":
			match event.keycode:
				KEY_R, KEY_F:
					if event.keycode == KEY_F and not host.exit_gate.is_empty():
						host.try_interact_exit_gate()
					elif event.keycode == KEY_F and host.tutorial_mode and host.tutorial_allows_combat_action("open_bench") and TutorialStage.BENCH_RECT.grow(24.0).has_point(host.pilot):
						host._open_tutorial_bench()
					elif host.tutorial_allows_combat_action("reload"):
						host.start_reload()
				KEY_E: host.trigger_skill()
				KEY_SPACE, KEY_SHIFT:
					var mv = Vector2(
						int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
						int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
					)
					host.trigger_dash(mv)
				KEY_Q, KEY_TAB:
					if not host.tutorial_mode:
						host.announce("战斗回合中禁止改装，清空本波敌人后可自由改装！", 1.5)
					elif host.tutorial_allows_combat_action("open_bench"):
						host._open_tutorial_bench()
		elif host.phase in ["hub", "shop"]:
			match event.keycode:
				KEY_N: host.open_shop_forge()
				KEY_R: host.start_reload()
				KEY_F: host.interact_shop()
				KEY_E: host.trigger_skill()
				KEY_TAB, KEY_Q:
					if ShopRoom.is_near_workbench(host.pilot):
						host.return_to_shop = (host.phase == "shop")
						host.return_to_hub = (host.phase == "hub")
						host.enter_intermission()
					else:
						host.interact_ping_pos = ShopRoom.WORKBENCH_RECT.get_center()
						host.interact_ping_t = 1.1
						host.play_sfx("deny", 1.0, 90)
						host.announce("请先走到左侧「🔧 武器改装台」附近再进行改装！", 1.8)
				KEY_SPACE, KEY_SHIFT:
					var mv_s = Vector2(
						int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
						int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
					)
					if host.dash_cd <= 0.0 and host.dash_t <= 0.0:
						host.dash_dir = mv_s.normalized() if mv_s.length_squared() > 0.01 else host.aim.normalized()
						host.dash_t = 0.14
						host.dash_cd = 0.75
						host.play_sfx("dash")
		elif host.phase == "reward":
			match event.keycode:
				KEY_1: host.claim_reward(0)
				KEY_2: host.claim_reward(1)
				KEY_3: host.claim_reward(2)
		elif host.phase == "intermission":
			match event.keycode:
				KEY_Q: host.modify("back" if host.inside else "open")
				KEY_E:
					if not host.inside and not host.tutorial_bench_locked():
						host.trigger_skill()
				KEY_X, KEY_U:
					var act = "remove" if event.keycode == KEY_X else "upgrade"
					var hovered: String = host.panel_node.action_at(host.get_global_mouse_position())
					if hovered.begins_with("slot:"):
						var idx = int(hovered.get_slice(":", 1))
						if host.inside:
							host.selected_gun = idx
						elif idx > 0:
							host.selected = idx
					host.modify(act)
				KEY_R:
					var hov_r: String = host.panel_node.action_at(host.get_global_mouse_position()) if is_instance_valid(host.panel_node) else ""
					if host.inside or hov_r.begins_with("slot:"):
						if hov_r.begins_with("slot:") and not host.inside and hov_r != "slot:0":
							host.selected = int(hov_r.get_slice(":", 1))
						host.modify("rotate")
					else:
						host.start_reload()
				KEY_C: host.modify("core")
				KEY_G: host.modify("predict")
				KEY_H:
					host.res_guide_open = not host.res_guide_open
					host.latch_fire_release()
					host.play_sfx("ui")
				KEY_N:
					if not host.inside:
						host.open_shop_forge()
				KEY_Z:
					if Input.is_key_pressed(KEY_CTRL):
						host.undo_last_build()
				KEY_DELETE, KEY_BACKSPACE: host.modify("remove")
				KEY_SPACE, KEY_SHIFT:
					if not host.inside and not host.tutorial_bench_locked():
						var mv_b = Vector2(
							int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
							int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
						)
						if host.dash_cd <= 0.0 and host.dash_t <= 0.0:
							host.dash_dir = mv_b.normalized() if mv_b.length_squared() > 0.01 else host.aim.normalized()
							host.dash_t = 0.14
							host.dash_cd = 0.78
							host.play_sfx("dash")
				KEY_ENTER, KEY_TAB:
					if host.inside:
						host.modify("back")
					else:
						host.modify("play")
	if host.phase == "intermission" and is_instance_valid(host.panel_node):
		if event is InputEventMouseMotion:
			host.panel_node.update_drag(mp)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if host.panel_node.has_pointer():
				host.panel_node.end_pointer(mp)
				host.latch_fire_release()
				return
	if event is InputEventMouseButton and event.pressed:
		if host.tutorial_bench_locked():
			if event.button_index == MOUSE_BUTTON_LEFT:
				match host.tutorial_spotlight_step():
					1, 2:
						if is_instance_valid(host.panel_node) and host.panel_node.begin_pointer(mp):
							host.latch_fire_release()
					4:
						if host.next_wave_button().has_point(mp):
							host.modify("play")
			return
		if event.button_index == MOUSE_BUTTON_LEFT and host._stats_entry_at(mp):
			if not host.tutorial_allows_combat_action("stats"):
				return
			_show_stats(host, true)
			return
		if host.phase == "combat" and event.button_index == MOUSE_BUTTON_LEFT and not host.exit_gate.is_empty():
			if mp.distance_to(Vector2(host.exit_gate.p)) <= 64.0:
				host.latch_fire_release()
				host.try_interact_exit_gate()
				return
		if host.phase == "combat" and event.button_index == MOUSE_BUTTON_LEFT and host.tutorial_mode and host.tutorial_allows_combat_action("open_bench") and TutorialStage.BENCH_RECT.has_point(mp):
			if TutorialStage.BENCH_RECT.grow(36.0).has_point(host.pilot):
				host._open_tutorial_bench()
			return
		if host.phase in ["hub", "shop"] and event.button_index == MOUSE_BUTTON_LEFT:
			if host.try_room_click(mp):
				return
			return
		if host.phase in ["hub", "shop"] and event.button_index == MOUSE_BUTTON_RIGHT and host.FIELD.has_point(mp) and not ShopRoom.FOCUS_CARD_RECT.has_point(mp):
			host.trigger_skill()
			return
		if host.phase == "combat" and event.button_index == MOUSE_BUTTON_RIGHT and host.FIELD.has_point(mp):
			host.trigger_skill()
			return
		if host.guide_enabled and event.button_index == MOUSE_BUTTON_LEFT and host.guide_dismiss_btn().has_point(mp):
			if host.phase == "combat" and not host.guide_done.combat:
				host.guide_done.combat = true
				return
			elif host.phase == "intermission" and not host.inside and not host.guide_done.intermission:
				host.guide_done.intermission = true
				return
			elif host.phase == "intermission" and host.inside and not host.guide_done.gun:
				host.guide_done.gun = true
				return
		if host.phase == "reward" and event.button_index == MOUSE_BUTTON_LEFT:
			for i in host.reward_choices.size():
				if host.reward_card_rect(i).has_point(mp):
					host.claim_reward(i)
					return
		elif host.phase == "intermission":
			if event.button_index == MOUSE_BUTTON_RIGHT and not host.inside and host.TEST_BAY.has_point(mp) and not host.tutorial_bench_locked():
				host.trigger_skill()
				return
			if event.button_index == MOUSE_BUTTON_LEFT and not host.inside:
				if host.bench_target_count_rect().has_point(mp):
					host.bench_target_count = 3 if host.bench_target_count == 1 else (5 if host.bench_target_count == 3 else 1)
					host._rebuild_bench_dummies()
					host.latch_fire_release()
					host.play_sfx("ui")
					return
				if host.bench_target_move_rect().has_point(mp):
					host.bench_targets_move = not host.bench_targets_move
					host.latch_fire_release()
					host.play_sfx("ui")
					return
				if host.res_guide_btn().has_point(mp):
					host.res_guide_open = true
					host.latch_fire_release()
					host.play_sfx("ui")
					return
				if host.undo_btn().has_point(mp):
					host.undo_last_build()
					return
				if is_instance_valid(host.nl_modal) and host.intermission_forge_btn().has_point(mp):
					host.open_shop_forge()
					return
				if host.next_wave_button().has_point(mp):
					host.modify("play")
					return
				for i in Circuit.PREDICT_GOALS.size():
					if host.predict_goal_btn(i).has_point(mp):
						host.predict_goal_idx = i
						host.apply_predict_goal(String(Circuit.PREDICT_GOALS[i].id))
						return
			if event.button_index == MOUSE_BUTTON_LEFT and host.panel_node.begin_pointer(mp):
				host.latch_fire_release()
				return
			var action: String = host.panel_node.action_at(mp)
			if action != "":
				if event.button_index == MOUSE_BUTTON_RIGHT:
					if action.begins_with("slot:") and not host.inside and action != "slot:0":
						host.selected = int(action.get_slice(":", 1))
						host.modify("rotate")
					elif action.begins_with("slot:") and host.inside:
						host.selected_gun = int(action.get_slice(":", 1))
						host.modify("remove")
				elif event.button_index == MOUSE_BUTTON_LEFT:
					if action.begins_with("part:") and not host.inside and Input.is_key_pressed(KEY_SHIFT):
						var next_empty: int = host.board.grid.find("", 1)
						if next_empty >= 1:
							host.selected = next_empty
					host.modify(action)
		elif host.phase == "victory" and event.button_index == MOUSE_BUTTON_LEFT:
			if host.end_button(0).has_point(mp):
				host.enter_endless_mode()
			elif host.end_button(1).has_point(mp):
				host.setup_run(Roster.CHARACTERS.find(host.char_data), int(host.diff_data.level))
			elif host.end_button(2).has_point(mp):
				host.return_to_title.emit()
		elif host.phase == "defeat" and event.button_index == MOUSE_BUTTON_LEFT:
			if host.end_button(0).has_point(mp):
				host.setup_run(Roster.CHARACTERS.find(host.char_data), int(host.diff_data.level))
			elif host.end_button(1).has_point(mp):
				host.return_to_title.emit()
