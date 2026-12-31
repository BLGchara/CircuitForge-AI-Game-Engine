extends Node2D

const Display = preload("res://scripts/instruments.gd")
const Roster = preload("res://scripts/roster.gd")
const Profile = preload("res://scripts/profile.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Circuit = preload("res://scripts/circuit.gd")
const ArenaScript = preload("res://scripts/arena.gd")
const LabScene = preload("res://scenes/lab.tscn")
const ForgeModal = preload("res://scripts/forge_modal.gd")
const AudioStudio = preload("res://scripts/audio_studio.gd")
const TechModal = preload("res://scripts/tech_modal.gd")
const TechTree = preload("res://scripts/tech_tree.gd")
const Handbook = preload("res://scripts/handbook.gd")
const SandboxBudget = preload("res://scripts/sandbox_budget.gd")

# v6.1 二游赛博机能风 UI 重构：左导航式设置控制台（彻底替代旧 2×2 后台表单格）
const SETTINGS_CARD := Rect2(128, 56, 1024, 608)
const SETTINGS_NAV_RECT := Rect2(148, 124, 232, 464)
const SETTINGS_STAGE_RECT := Rect2(400, 124, 732, 464)
const SETTINGS_TABS := [
	{"id": 0, "code": "01", "title": "画面与性能", "sub": "显示 · 预算 · 遥测", "color": Display.CYAN},
	{"id": 1, "code": "02", "title": "音频与配乐", "sub": "9 曲情境 · 独立音量", "color": Display.MINT},
	{"id": 2, "code": "03", "title": "手感与辅助", "sub": "瞄准 · 震屏 · 提示", "color": Display.BLUE},
	{"id": 3, "code": "04", "title": "档位与系统", "sub": "外接 API · 切档 · 重置", "color": Display.IRIS},
	{"id": 4, "code": "05", "title": "机制手册", "sub": "护甲 · 持续伤 · 成长", "color": Display.GOLD}
]
const SETTINGS_ITEM_TABS := {
	"close": -1, "done": -1, "studio": -1,
	"fullscreen": 0, "perf_tier": 0, "show_telemetry": 0,
	"track_prev": 1, "track_next": 1, "bgm_muted": 1, "bgm_title_mode": 1, "combat_bgm_muted": 1, "bgm_minus": 1, "bgm_plus": 1,
	"sfx_muted": 1, "sfx_minus": 1, "sfx_plus": 1,
	"show_aim_guide": 2, "shake_enabled": 2, "blast_shake_enabled": 2, "guide_enabled": 2,
	"api": 3, "newcomer": 3, "cheat": 3, "reset": 3
}
const SETTINGS_ITEMS := {
	"close": Rect2(1088, 72, 44, 36),
	"done": Rect2(920, 604, 212, 44),
	"studio": Rect2(160, 520, 208, 52),
	# Tab 0: 画面与性能
	"fullscreen": Rect2(424, 152, 684, 82),
	"perf_tier": Rect2(424, 250, 684, 96),
	"show_telemetry": Rect2(424, 362, 684, 82),
	# Tab 1: 音频与配乐
	"track_prev": Rect2(742, 154, 40, 42),
	"track_next": Rect2(1052, 154, 40, 42),
	"bgm_muted": Rect2(424, 232, 336, 54),
	"bgm_title_mode": Rect2(772, 232, 336, 54),
	"combat_bgm_muted": Rect2(424, 294, 336, 54),
	"sfx_muted": Rect2(772, 294, 336, 54),
	"bgm_minus": Rect2(742, 366, 38, 38),
	"bgm_plus": Rect2(1054, 366, 38, 38),
	"sfx_minus": Rect2(742, 426, 38, 38),
	"sfx_plus": Rect2(1054, 426, 38, 38),
	# Tab 2: 手感与辅助
	"show_aim_guide": Rect2(424, 150, 684, 82),
	"shake_enabled": Rect2(424, 246, 684, 82),
	"blast_shake_enabled": Rect2(424, 342, 684, 82),
	"guide_enabled": Rect2(424, 438, 684, 82),
	# Tab 3: 档位与系统
	"api": Rect2(424, 150, 684, 84),
	"newcomer": Rect2(424, 248, 684, 84),
	"cheat": Rect2(424, 346, 684, 84),
	"reset": Rect2(424, 444, 684, 84)
}

var nl_modal: CanvasLayer
var audio_studio: CanvasLayer
var tech_modal: CanvasLayer

var font := SystemFont.new()
var elapsed := 0.0
var selected_char := 0
var selected_diff := 1 # 1..5
var active_mode: Node = null
var mode_name := "title" # title / setup / campaign / lab
var quit_prompt := false
var profile_open := false
var settings_open := false
var settings_tab := 0
var handbook_cat := 0
var handbook_topic := 0
var cheat_open := false
var cheat_input := ""
var cheat_edit: LineEdit
var studio_unlocked := false
var secret_buffer := ""
var toast_text := ""
var toast_timer := 0.0
var profile_data := {}
var profile_path := Profile.runtime_path()
var lab_menu := false
var title_sfx: Node
var menu_layer := CanvasLayer.new()
var menu_draw := Node2D.new()
var stars: Array = []

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title("过载回路")
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	nl_modal = ForgeModal.new(self)
	add_child(nl_modal)
	menu_layer.layer = 25
	add_child(menu_layer)
	menu_layer.add_child(menu_draw)
	menu_draw.draw.connect(draw_lab_overlay)
	_build_cheat_edit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	title_sfx = Sfx.new()
	add_child(title_sfx)
	title_sfx.bgm_track_changed.connect(func(new_id: String):
		profile_data["bgm_track"] = new_id
		queue_redraw()
	)
	audio_studio = AudioStudio.new()
	audio_studio.setup(self, title_sfx)
	add_child(audio_studio)
	tech_modal = TechModal.new()
	tech_modal.setup(self, title_sfx)
	add_child(tech_modal)
	_resume_title()
	if profile_data.fullscreen:
		Profile.apply_display_mode(true)
	for _i in 72:
		stars.append({
			"p": Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)),
			"s": rng.randf_range(12.0, 44.0),
			"r": rng.randf_range(0.9, 2.5),
			"a": rng.randf_range(0.18, 0.75)
		})

func _resume_title() -> void:
	settings_open = false
	close_cheat_dialog()
	profile_data = Profile.load_profile(profile_path)
	Sfx.apply_audio_prefs(profile_data, title_sfx)
	title_sfx.set_bgm("title")

func show_toast(msg: String, dur := 3.2) -> void:
	toast_text = msg
	toast_timer = dur

func _build_cheat_edit() -> void:
	cheat_edit = LineEdit.new()
	cheat_edit.position = Vector2(462, 330)
	cheat_edit.size = Vector2(356, 46)
	cheat_edit.max_length = 16
	cheat_edit.placeholder_text = "输入兑换码"
	cheat_edit.visible = false
	cheat_edit.add_theme_font_override("font", font)
	cheat_edit.add_theme_font_size_override("font_size", 16)
	cheat_edit.add_theme_color_override("font_color", Display.INK_SLATE)
	cheat_edit.add_theme_color_override("font_placeholder_color", Display.INK_MUTED)
	cheat_edit.add_theme_color_override("caret_color", Display.EF_YELLOW)
	var norm := StyleBoxFlat.new()
	norm.bg_color = Display.BASE
	norm.border_color = Display.EF_YELLOW
	norm.set_border_width_all(1)
	norm.content_margin_left = 14
	norm.content_margin_right = 14
	var foc := norm.duplicate()
	foc.set_border_width_all(2)
	cheat_edit.add_theme_stylebox_override("normal", norm)
	cheat_edit.add_theme_stylebox_override("focus", foc)
	cheat_edit.text_changed.connect(func(t: String): cheat_input = t)
	cheat_edit.text_submitted.connect(func(t: String): activate_cheat_code(t))
	menu_layer.add_child(cheat_edit)

func open_cheat_dialog() -> void:
	settings_open = false
	cheat_input = Profile.CHEAT_CODE
	cheat_open = true
	if is_instance_valid(cheat_edit):
		cheat_edit.text = cheat_input
		cheat_edit.visible = true
		cheat_edit.grab_focus()
		cheat_edit.select_all()
	queue_redraw()

func close_cheat_dialog() -> void:
	cheat_open = false
	if is_instance_valid(cheat_edit):
		cheat_edit.release_focus()
		cheat_edit.visible = false
	queue_redraw()

func activate_cheat_code(code: String) -> bool:
	var cleaned := code.strip_edges()
	if cleaned == "音效":
		studio_unlocked = true
		close_cheat_dialog()
		if is_instance_valid(title_sfx):
			title_sfx.play("victory")
		show_toast("♪ 兑换码「音效」已生效！本次进入主界面已显示「声画试听」入口。", 3.8)
		return true
	if cleaned.to_lower() != Profile.CHEAT_CODE:
		if is_instance_valid(title_sfx):
			title_sfx.play("deny")
		show_toast("兑换码无效，请核对后重新输入。", 2.4)
		return false
	profile_data = Profile.activate_cheat_chara(profile_path)
	close_cheat_dialog()
	if is_instance_valid(title_sfx):
		title_sfx.play("victory")
	show_toast("★ 兑换码「chara」已生效！全部 28 模块、8 蓝图、智能预测与成就已解锁！", 4.2)
	return true

# 主标题极简按钮几何（0: 开始行动 / 1: 自由靶场 / 2: 游戏设置 / 3: 退出游戏）
func title_btn(i: int) -> Rect2:
	match i:
		0: return Rect2(92, 314, 324, 58)
		1: return Rect2(92, 388, 156, 46)
		2: return Rect2(260, 446, 156, 46) if studio_unlocked else Rect2(92, 446, 324, 46)
		_: return Rect2(260, 516, 156, 36)

func tech_tree_btn() -> Rect2:
	return Rect2(260, 388, 156, 46)

func audio_studio_btn() -> Rect2:
	return Rect2(92, 446, 156, 46)

func newcomer_badge_btn() -> Rect2:
	return Rect2(92, 516, 156, 36)

# 顶部右上极简 3 组功能键（机制图鉴 / 试制仓库 / 配乐切换+播完模式），成就与新兵引导收纳到底部遥测底栏
func handbook_btn() -> Rect2:
	return Rect2(812, 28, 96, 34)

func library_button() -> Rect2:
	return Rect2(934, 42, 128, 38) if mode_name == "setup" else Rect2(918, 28, 96, 34)

func bgm_badge_btn() -> Rect2:
	return Rect2(1024, 28, 152, 34)

func bgm_mode_btn() -> Rect2:
	return Rect2(1180, 28, 56, 34)

func profile_badge_btn() -> Rect2:
	return Rect2(268, 676, 114, 28)

func tutorial_badge_btn() -> Rect2:
	return Rect2(394, 676, 98, 28)

func settings_tab_rect(i: int) -> Rect2:
	return Rect2(160, 136 + i * 68, 208, 56)

func settings_tab_for_item(id: String) -> int:
	return int(SETTINGS_ITEM_TABS.get(id, -1))

func settings_item_rect(id: String) -> Rect2:
	return SETTINGS_ITEMS[id]

func quit_dialog_btn(i: int) -> Rect2:
	return Rect2(442 + i * 208, 412, 188, 46)

func setup_newcomer_btn() -> Rect2:
	return Rect2(674, 44, 126, 36)

func toggle_newcomer_mode() -> void:
	profile_data = Profile.load_profile(profile_path)
	var backup := Profile.backup_for(profile_path)
	if Profile.has_veteran_backup(backup):
		var res: Dictionary = Profile.restore_veteran_backup(profile_path, backup)
		profile_data = res.profile
		if is_instance_valid(title_sfx):
			title_sfx.play("victory")
		show_toast("↩ 已恢复原档（%d/%d 模块 · %d 项成就）！" % [profile_data.get("unlocked_modules", []).size(), Circuit.all_modules().size(), profile_data.get("achievements", []).size()], 3.6)
	elif Profile.is_newcomer_state(profile_data):
		if is_instance_valid(title_sfx):
			title_sfx.play("ui")
		show_toast("✦ 当前已是全新新人档（9 枚入门芯片），点「开始行动」将直接体验新兵实战引导！", 3.4)
	else:
		profile_data = Profile.switch_to_newcomer(profile_path, backup)
		if is_instance_valid(title_sfx):
			title_sfx.play("ui")
		show_toast("✦ 已切换至新人体验档（原档已自动备份）！现仅 9 枚入门芯片，随时可再点「↩ 恢复原档」还原。", 4.2)
	queue_redraw()

func _newcomer_status() -> Dictionary:
	if Profile.has_veteran_backup(Profile.backup_for(profile_path)):
		return {"text": "↩ 恢复原档", "color": Display.GOLD}
	if Profile.is_newcomer_state(profile_data):
		return {"text": "✦ 已是新人", "color": Display.MINT}
	return {"text": "✦ 切到新人", "color": Color("7BE89A")}

func draw_newcomer_button(r: Rect2, mp: Vector2) -> void:
	var hov := r.has_point(mp)
	var status := _newcomer_status()
	var col: Color = status.color
	var fg := Display.ef_button(self, r, hov, false, "secondary", col, 5.0)
	txt(Vector2(r.position.x + (5.0 if hov else 0.0), r.position.y + r.size.y * 0.65), status.text, 12, fg, r.size.x)

func draw_library_button(mp: Vector2) -> void:
	var r := library_button()
	var hov := r.has_point(mp)
	var fg := Display.ef_button(self, r, hov, false, "secondary", Display.EF_YELLOW, 5.0)
	txt(r.position + Vector2(4.0 if hov else 0.0, r.size.y * 0.65), "试制仓库", 12, fg, r.size.x)

func cheat_dialog_btn(i: int) -> Rect2:
	return Rect2(452 + i * 198, 416, 178, 42)

func profile_close_btn() -> Rect2:
	return Rect2(544, 578, 192, 42)

func lab_menu_btn(i: int) -> Rect2:
	return Rect2(484, 286 + i * 54, 312, 44)

func back_title_btn() -> Rect2:
	return Rect2(1078, 42, 146, 38)

func char_rect(i: int) -> Rect2:
	return Rect2(56 + i * 230, 206, 214, 286)

func setup_skill_branch_btn(idx: int) -> Rect2:
	return Rect2(68 + idx * 330, 558, 320, 114)

func _current_skill_branch(char_id: String) -> String:
	var br: Dictionary = profile_data.get("skill_branch", {})
	var k := String(br.get(char_id, "a"))
	return k if k in ["a", "b"] else "a"

func _set_setup_skill_branch(branch_key: String) -> void:
	var cid := String(Roster.CHARACTERS[selected_char].id)
	var res: Dictionary = TechTree.set_skill_branch(cid, branch_key, profile_path)
	if res.ok:
		profile_data = res.profile
		if is_instance_valid(title_sfx):
			title_sfx.play("ui", 1.12 if branch_key == "b" else 1.0, 40)
		var binfo: Dictionary = TechTree.SKILL_BRANCHES[cid][branch_key]
		show_toast("✦ 已切换 %s 主动技 → [%s] %s（%s）" % [Roster.CHARACTERS[selected_char].name, branch_key.to_upper(), binfo.name, binfo.role], 2.4)
		queue_redraw()

func diff_rect(lv: int) -> Rect2:
	return Rect2(772 + (lv - 1) * 92, 206, 84, 64)

func start_btn() -> Rect2:
	return Rect2(772, 576, 288, 58)

func lab_btn() -> Rect2:
	return Rect2(1074, 576, 150, 58)

func clear_active() -> void:
	close_cheat_dialog()
	if is_instance_valid(active_mode):
		active_mode.queue_free()
		active_mode = null
	if is_instance_valid(nl_modal) and nl_modal.is_open:
		nl_modal.close_modal()
	if is_instance_valid(audio_studio) and audio_studio.is_open:
		audio_studio.close_studio()
	if is_instance_valid(tech_modal) and tech_modal.is_open:
		tech_modal.close_modal()

func launch_campaign() -> void:
	if is_instance_valid(title_sfx):
		title_sfx.set_bgm("")
	clear_active()
	var arena := Node2D.new()
	arena.set_script(ArenaScript)
	arena.profile_path = profile_path
	add_child(arena)
	arena.setup_run(selected_char, selected_diff)
	arena.return_to_setup.connect(show_setup)
	arena.return_to_title.connect(show_title)
	active_mode = arena
	mode_name = "campaign"
	queue_redraw()

func launch_tutorial() -> void:
	if is_instance_valid(title_sfx):
		title_sfx.set_bgm("")
	clear_active()
	var arena := Node2D.new()
	arena.set_script(ArenaScript)
	arena.profile_path = profile_path
	add_child(arena)
	arena.setup_tutorial()
	arena.tutorial_completed.connect(show_setup)
	arena.return_to_setup.connect(show_setup)
	arena.return_to_title.connect(show_title)
	active_mode = arena
	mode_name = "campaign"
	queue_redraw()

func enter_play_flow() -> void:
	profile_data = Profile.load_profile(profile_path)
	if not bool(profile_data.get("tutorial_done", false)):
		launch_tutorial()
	else:
		show_setup()

func launch_lab() -> void:
	if is_instance_valid(title_sfx):
		title_sfx.set_bgm("")
	clear_active()
	var lab = LabScene.instantiate()
	lab.profile_path = profile_path
	add_child(lab)
	if lab.has_method("select_character"):
		lab.select_character(selected_char)
	active_mode = lab
	mode_name = "lab"
	lab_menu = false
	queue_redraw()

func show_title() -> void:
	clear_active()
	quit_prompt = false
	profile_open = false
	cheat_open = false
	lab_menu = false
	mode_name = "title"
	_resume_title()

func show_setup() -> void:
	clear_active()
	quit_prompt = false
	cheat_open = false
	lab_menu = false
	mode_name = "setup"
	_resume_title()

func _input(event: InputEvent) -> void:
	if cheat_open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_cheat_dialog()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if mode_name == "lab" and is_instance_valid(active_mode):
		if lab_menu:
			if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				lab_menu = false
				active_mode.set_physics_process(true)
			elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var mp: Vector2 = event.position
				get_viewport().set_input_as_handled()
				if lab_menu_btn(0).has_point(mp):
					lab_menu = false
					active_mode.set_physics_process(true)
				elif lab_menu_btn(1).has_point(mp):
					_toggle_fullscreen()
					active_mode.profile_data = profile_data
				elif lab_menu_btn(2).has_point(mp):
					show_title()
			queue_redraw()
			return
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			var modal = active_mode.get("nl_modal")
			if is_instance_valid(modal) and modal.is_open:
				return
			var panel = active_mode.get_node_or_null("CircuitPanel")
			if is_instance_valid(panel) and panel.has_pointer():
				return
			if bool(active_mode.get("res_guide_open")) or bool(active_mode.get("inside")) or bool(active_mode.get("editing")):
				return
			if active_mode.has_method("has_active_overlay") and active_mode.has_active_overlay():
				return
			get_viewport().set_input_as_handled()
			active_mode.set_physics_process(false)
			lab_menu = true
			queue_redraw()

func _toggle_fullscreen() -> void:
	profile_data = Profile.save_settings({"fullscreen": not profile_data.fullscreen}, profile_path)
	Profile.apply_display_mode(profile_data.fullscreen)

func _save_audio(patch: Dictionary) -> void:
	profile_data = Profile.save_settings(patch, profile_path)
	if is_instance_valid(title_sfx) and title_sfx.has_method("clear_bgm_duck"):
		title_sfx.clear_bgm_duck()
	Sfx.apply_audio_prefs(profile_data, title_sfx)

func _settings_click(pos: Vector2) -> void:
	# 1. 全局控件（关闭 / 完成 / 试听台快捷入口）与左侧导航栏
	if settings_item_rect("close").has_point(pos) or settings_item_rect("done").has_point(pos):
		settings_open = false
		title_sfx.play("ui")
		return
	if studio_unlocked and settings_item_rect("studio").has_point(pos):
		audio_studio.open_studio()
		title_sfx.play("ui")
		return
	for ti in SETTINGS_TABS.size():
		if settings_tab_rect(ti).has_point(pos):
			settings_tab = ti
			title_sfx.play("ui")
			return
	if settings_tab == 4:
		var hit := Handbook.hit_test(SETTINGS_STAGE_RECT, handbook_cat, pos)
		if hit.kind == "cat":
			handbook_cat = int(hit.index)
			handbook_topic = 0
			title_sfx.play("ui")
		elif hit.kind == "topic":
			handbook_topic = int(hit.index)
			title_sfx.play("ui")
		return
	# 2. Tab 1 支持直接点击 5 档音量可视化波段条
	if settings_tab == 1:
		for bus in ["bgm", "sfx"]:
			var my := settings_item_rect(bus + "_minus").get_center().y
			for step_i in 5:
				var cell := Rect2(792 + 40 * step_i, my - 15, 32, 30)
				if cell.has_point(pos):
					_save_audio({bus + "_volume": float(step_i + 1) * 0.2})
					if bus == "sfx":
						title_sfx.play("ui", 1.0, 0)
					return
	# 3. 当前分页内的设置项
	for id in SETTINGS_ITEMS:
		if settings_tab_for_item(id) != settings_tab:
			continue
		if not settings_item_rect(id).has_point(pos):
			continue
		match id:
			"fullscreen":
				_toggle_fullscreen()
				title_sfx.play("ui")
			"perf_tier":
				var tier := (int(profile_data.perf_tier) + 1) % SandboxBudget.TIERS.size()
				profile_data = Profile.save_settings({"perf_tier": tier}, profile_path)
				title_sfx.play("ui")
			"show_telemetry", "show_aim_guide", "shake_enabled", "blast_shake_enabled", "guide_enabled":
				profile_data = Profile.save_settings({id: not profile_data[id]}, profile_path)
				title_sfx.play("ui")
			"track_prev", "track_next":
				var track := Sfx.next_bgm_track(-1 if id == "track_prev" else 1)
				_save_audio({"bgm_track": track, "bgm_muted": false})
				title_sfx.play("ui")
			"bgm_title_mode":
				_save_audio(Sfx.toggle_title_bgm_mode())
				title_sfx.play("ui")
			"bgm_muted", "combat_bgm_muted", "sfx_muted":
				_save_audio({id: not profile_data[id]})
				if id == "sfx_muted" and not profile_data.sfx_muted:
					title_sfx.play("ui", 1.0, 0)
			"bgm_minus", "bgm_plus", "sfx_minus", "sfx_plus":
				var key: String = "sfx_volume" if id.begins_with("sfx") else "bgm_volume"
				var step := 0.2 if id.ends_with("plus") else -0.2
				_save_audio({key: float(profile_data[key]) + step})
				if key == "sfx_volume":
					title_sfx.play("ui", 1.0, 0)
			"api":
				nl_modal.open_api_config_standalone()
			"newcomer":
				toggle_newcomer_mode()
			"cheat":
				open_cheat_dialog()
			"reset":
				profile_data = Profile.reset_settings_to_default(profile_path)
				Profile.apply_display_mode(profile_data.fullscreen)
				Sfx.apply_audio_prefs(profile_data, title_sfx)
				title_sfx.play("ui")
				show_toast("✓ 已恢复默认设置，战绩、成就、模块与试制仓库均已保留。")
		return

func _unhandled_input(event: InputEvent) -> void:
	if nl_modal.is_open or (is_instance_valid(audio_studio) and audio_studio.is_open) or (is_instance_valid(tech_modal) and tech_modal.is_open):
		return
	if settings_open:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE:
				settings_open = false
			elif settings_tab == 4 and event.keycode in [KEY_LEFT, KEY_A]:
				handbook_cat = posmod(handbook_cat - 1, Handbook.CATEGORIES.size())
				handbook_topic = 0
				title_sfx.play("ui")
			elif settings_tab == 4 and event.keycode in [KEY_RIGHT, KEY_D]:
				handbook_cat = posmod(handbook_cat + 1, Handbook.CATEGORIES.size())
				handbook_topic = 0
				title_sfx.play("ui")
			elif settings_tab == 4 and event.keycode in [KEY_UP, KEY_W]:
				var tcnt: int = Handbook.CATEGORIES[handbook_cat].topics.size()
				handbook_topic = posmod(handbook_topic - 1, tcnt)
				title_sfx.play("ui")
			elif settings_tab == 4 and event.keycode in [KEY_DOWN, KEY_S]:
				var tcnt: int = Handbook.CATEGORIES[handbook_cat].topics.size()
				handbook_topic = posmod(handbook_topic + 1, tcnt)
				title_sfx.play("ui")
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_settings_click(event.position)
		return
	if mode_name in ["title", "setup"] and not (quit_prompt or cheat_open or profile_open):
		if studio_unlocked and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
			audio_studio.open_studio()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
			tech_modal.open_modal()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and library_button().has_point(event.position):
			nl_modal.open_modal("library")
			return
		if studio_unlocked and mode_name == "title" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and audio_studio_btn().has_point(event.position):
			audio_studio.open_studio()
			return
		if mode_name == "title" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and tech_tree_btn().has_point(event.position):
			tech_modal.open_modal()
			return
	if mode_name == "lab":
		return
	if mode_name == "title":
		if cheat_open:
			var edit_focused: bool = is_instance_valid(cheat_edit) and cheat_edit.has_focus()
			if event is InputEventKey and event.pressed and not event.echo:
				if event.keycode == KEY_ESCAPE:
					close_cheat_dialog()
				elif not edit_focused:
					if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
						activate_cheat_code(cheat_input)
					elif event.keycode == KEY_BACKSPACE:
						if cheat_input.length() > 0:
							cheat_input = cheat_input.substr(0, cheat_input.length() - 1)
							if is_instance_valid(cheat_edit):
								cheat_edit.text = cheat_input
					elif event.unicode >= 32 and cheat_input.length() < 16:
						cheat_input += char(event.unicode)
						if is_instance_valid(cheat_edit):
							cheat_edit.text = cheat_input
			elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var mp_c: Vector2 = event.position
				if cheat_dialog_btn(0).has_point(mp_c):
					close_cheat_dialog()
				elif cheat_dialog_btn(1).has_point(mp_c):
					activate_cheat_code(cheat_edit.text if is_instance_valid(cheat_edit) else cheat_input)
			return
		if profile_open:
			if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and profile_close_btn().has_point(get_global_mouse_position())):
				profile_open = false
			return
		if quit_prompt:
			if event is InputEventKey and event.pressed and not event.echo:
				if event.keycode == KEY_ESCAPE:
					quit_prompt = false
				elif event.keycode in [KEY_ENTER, KEY_SPACE]:
					get_tree().quit()
			elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var mp := get_global_mouse_position()
				if quit_dialog_btn(0).has_point(mp):
					quit_prompt = false
				elif quit_dialog_btn(1).has_point(mp):
					get_tree().quit()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.unicode >= 65 and event.unicode <= 122:
				secret_buffer = (secret_buffer + char(event.unicode).to_lower()).right(8)
				if secret_buffer.ends_with(Profile.CHEAT_CODE):
					secret_buffer = ""
					activate_cheat_code(Profile.CHEAT_CODE)
					return
			if event.keycode in [KEY_ENTER, KEY_SPACE]:
				enter_play_flow()
			elif event.keycode == KEY_ESCAPE:
				quit_prompt = true
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var mp: Vector2 = event.position
			if newcomer_badge_btn().has_point(mp):
				toggle_newcomer_mode()
			elif bgm_badge_btn().has_point(mp):
				_save_audio(Sfx.cycle_bgm())
				title_sfx.play("ui")
				show_toast("♪ 主页配乐已切换为「%s」" % ("静音" if Sfx.bgm_muted else Sfx.track_label(Sfx.selected_bgm)), 2.2)
			elif bgm_mode_btn().has_point(mp):
				_save_audio(Sfx.toggle_title_bgm_mode())
				title_sfx.play("ui")
				show_toast("♪ 主页配乐播完模式：%s" % ("单曲循环 ↻" if Sfx.bgm_title_mode == "loop" else "顺序轮播 ⇄"), 2.2)
			elif profile_badge_btn().has_point(mp):
				profile_data = Profile.load_profile(profile_path)
				profile_open = true
			elif handbook_btn().has_point(mp):
				toast_timer = 0.0
				settings_tab = 4
				settings_open = true
				title_sfx.play("ui")
			elif tutorial_badge_btn().has_point(mp):
				launch_tutorial()
			elif title_btn(0).has_point(mp):
				enter_play_flow()
			elif title_btn(1).has_point(mp):
				launch_lab()
			elif title_btn(2).has_point(mp):
				toast_timer = 0.0
				if settings_tab == 4:
					settings_tab = 0
				nl_modal.reload_api_config()
				settings_open = true
			elif title_btn(3).has_point(mp):
				quit_prompt = true
		return
	if mode_name != "setup":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.unicode >= 65 and event.unicode <= 122:
			secret_buffer = (secret_buffer + char(event.unicode).to_lower()).right(8)
			if secret_buffer.ends_with(Profile.CHEAT_CODE):
				secret_buffer = ""
				activate_cheat_code(Profile.CHEAT_CODE)
				return
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				selected_diff = event.keycode - KEY_0
			KEY_A, KEY_LEFT:
				selected_char = (selected_char + Roster.CHARACTERS.size() - 1) % Roster.CHARACTERS.size()
			KEY_D, KEY_RIGHT:
				selected_char = (selected_char + 1) % Roster.CHARACTERS.size()
			KEY_Q:
				var cur_cid := String(Roster.CHARACTERS[selected_char].id)
				_set_setup_skill_branch("b" if _current_skill_branch(cur_cid) == "a" else "a")
			KEY_ENTER, KEY_SPACE:
				launch_campaign()
			KEY_ESCAPE:
				show_title()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp := get_global_mouse_position()
		if back_title_btn().has_point(mp):
			show_title()
			return
		for i in Roster.CHARACTERS.size():
			if char_rect(i).has_point(mp):
				selected_char = i
				return
		for bi in 2:
			if setup_skill_branch_btn(bi).has_point(mp):
				_set_setup_skill_branch("a" if bi == 0 else "b")
				return
		for lv in range(1, 6):
			if diff_rect(lv).has_point(mp):
				selected_diff = lv
				return
		if start_btn().has_point(mp):
			launch_campaign()
		elif lab_btn().has_point(mp):
			launch_lab()

func _process(dt: float) -> void:
	elapsed += dt
	toast_timer = maxf(0.0, toast_timer - dt)
	if is_instance_valid(title_sfx) and title_sfx.has_method("set_bgm_duck"):
		var duck: bool = (settings_open and settings_tab != 1) or (is_instance_valid(nl_modal) and bool(nl_modal.get("is_open"))) or (is_instance_valid(tech_modal) and bool(tech_modal.get("is_open")))
		var studio_open: bool = is_instance_valid(audio_studio) and bool(audio_studio.get("is_open"))
		title_sfx.set_bgm_duck(duck and not studio_open)
	for s in stars:
		s.p.x -= float(s.s) * dt
		s.p.y += float(s.s) * 0.22 * dt
		if s.p.x < -10:
			s.p.x = 1290
		if s.p.y > 730:
			s.p.y = -10
	if mode_name in ["title", "setup"]:
		queue_redraw()
	if is_instance_valid(menu_draw):
		menu_draw.queue_redraw()

func txt(p: Vector2, s: String, sz: int, col: Color, w := -1.0) -> void:
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_CENTER if w > 0 else HORIZONTAL_ALIGNMENT_LEFT, w, sz, col)

func draw_title_screen() -> void:
	var mp := get_global_mouse_position()

	# 终末地纯中性深炭画布 + 角落不规则地质等高线（45–60% 干净呼吸留白，彻底告别密集方格网）
	draw_rect(Rect2(0, 0, 1280, 720), Display.BASE)
	Display.contours(self, Rect2(0, 78, 1280, 590), 2026, 1.15, true)
	for mx in [92.0, 496.0, 1236.0]:
		for my in [116.0, 624.0]:
			Display.crosshair_mark(self, Vector2(mx, my), 5.0, Color(1.0, 1.0, 1.0, 0.20))
	# 极淡深空微尘（克制留白）
	for s in stars:
		draw_circle(s.p, float(s.r) * 0.72, Color(1.0, 1.0, 1.0, float(s.a) * 0.24))

	# 顶部终末地深炭顶栏
	draw_rect(Rect2(0, 0, 1280, 78), Display.PANEL)
	draw_line(Vector2(0, 78), Vector2(1280, 78), Color(1.0, 1.0, 1.0, 0.14), 1.0)
	draw_rect(Rect2(92, 30, 64, 24), Display.EF_YELLOW)
	txt(Vector2(92, 47), "VER 1.0", 11, Display.INK_DARK, 64)
	txt(Vector2(170, 47), "OVERLOAD CIRCUIT   |   TACTICAL SANDBOX", 11, Display.DIM)

	# 右侧复合主视觉：精密光路标尺 × 暖金星轨与通透三棱镜 + 1px 工程引线锚点
	var center := Vector2(896, 376)
	var spin := elapsed * 0.28
	# 左侧信息区指向中心圆环的 1px 细引线与端点小方块
	draw_line(Vector2(492, 376), Vector2(656, 376), Color(1.0, 1.0, 1.0, 0.18), 1.0)
	draw_rect(Rect2(489, 373, 6, 6), Display.EF_YELLOW)
	draw_rect(Rect2(654, 373, 5, 5), Color(1.0, 1.0, 1.0, 0.45))
	draw_arc(center, 226.0, 0, TAU, 72, Color(1.0, 1.0, 1.0, 0.14), 1.0, true)
	draw_arc(center, 184.0, spin, spin + PI * 1.24, 56, Color(Display.EF_YELLOW, 0.54), 1.6, true)
	draw_arc(center, 184.0, spin + PI * 1.46, spin + PI * 1.88, 24, Color(1.0, 1.0, 1.0, 0.28), 1.2, true)
	draw_arc(center, 134.0, -spin * 1.15, -spin * 1.15 + PI * 1.10, 48, Color(Display.CERULEAN, 0.42), 1.3, true)
	# 倾斜暖金星轨椭圆
	var orb_pts := PackedVector2Array()
	for k in 65:
		var ang := float(k) * TAU / 64.0
		var ep := Vector2(cos(ang) * 244.0, sin(ang) * 72.0).rotated(-0.30)
		orb_pts.append(center + ep)
	draw_polyline(orb_pts, Color(Display.CHAMPAGNE, 0.36), 1.1, true)
	# 四向精密刻度线
	for d4 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(center + d4 * 214.0, center + d4 * 238.0, Display.EF_YELLOW, 1.6)
	# 入射光束 + 三色折射光束（暖黄 / 纯白 / 冰青）
	var entry := center + Vector2(-334.0, -10.0)
	draw_line(entry, center, Color(1.0, 1.0, 1.0, 0.12), 8.0, true)
	draw_line(entry, center, Color("EBEBEB"), 2.4, true)
	for rd in [[-0.36, Display.EF_YELLOW, 304.0], [0.02, Color("E8E8E8"), 326.0], [0.40, Display.CERULEAN, 294.0]]:
		var ang: float = float(rd[0]) + sin(elapsed * 0.72) * 0.020
		var tip := center + Vector2.from_angle(ang) * float(rd[2])
		draw_line(center, tip, Color(rd[1], 0.12), 8.5, true)
		draw_line(center, tip, rd[1], 2.5, true)
	# 深炭通透棱镜 + 暖黄外框 + 冰青内棱
	var tri := PackedVector2Array()
	var tri_in := PackedVector2Array()
	for k in 3:
		var a_tri := -PI * 0.5 + k * TAU / 3.0 + sin(elapsed * 0.42) * 0.05
		tri.append(center + Vector2.from_angle(a_tri) * 58.0)
		tri_in.append(center + Vector2.from_angle(a_tri) * 34.0)
	draw_colored_polygon(tri, Color("1F1F22", 0.94))
	draw_colored_polygon(tri_in, Color(Display.CERULEAN, 0.18))
	var tri_line := tri.duplicate(); tri_line.append(tri[0])
	draw_polyline(tri_line, Display.EF_YELLOW, 2.0, true)
	var tri_in_l := tri_in.duplicate(); tri_in_l.append(tri_in[0])
	draw_polyline(tri_in_l, Display.CERULEAN, 1.2, true)
	draw_circle(center, 6.0, Display.EF_YELLOW)
	draw_circle(center, 2.6, Display.INK_DARK)
	for k in 4:
		var a := elapsed * 0.65 + k * TAU / 4.0
		var sp := center + Vector2.from_angle(a) * 184.0
		Display.diamond(self, sp, 4.0 if k % 2 == 0 else 3.0, Display.EF_YELLOW if k % 2 == 0 else Color("D8D8D8"), true)
	var tag_opt := Rect2(center.x + 114.0, center.y - 196.0, 108.0, 22.0)
	draw_rect(tag_opt, Display.SURFACE_HEAD)
	draw_rect(tag_opt, Color(Display.EF_YELLOW, 0.65), false, 1.0)
	txt(Vector2(tag_opt.position.x, tag_opt.position.y + 15.0), "PRISM // 18W", 10, Display.CHAMPAGNE_INK, tag_opt.size.x)

	# 左侧建筑感标题区 + 终末地斜线纹带标题眉标
	Display.section_bar(self, font, 92.0, 444.0, 158.0, "战术终端", "COMMAND", Display.EF_YELLOW, 12)
	txt(Vector2(95, 232), "过载回路", 64, Color("1F1F22"))
	txt(Vector2(92, 228), "过载回路", 64, Display.INK_SLATE)
	txt(Vector2(95, 262), "O V E R L O A D    C I R C U I T", 13, Display.CHAMPAGNE_INK)

	# 主 CTA：终末地暖黄变形主按钮（悬停提亮暖黄 + 左竖条变三角 ▸，零反白）
	var need_tut := not bool(profile_data.get("tutorial_done", false))
	var b0 := title_btn(0)
	var h0 := b0.has_point(mp)
	Display.solid_cta(self, b0, h0, Display.EF_YELLOW)
	var shift0 := 6.0 if h0 else 0.0
	draw_rect(Rect2(b0.position.x + 26 + shift0, b0.position.y + 17, 26, 24), Display.INK_DARK)
	txt(Vector2(b0.position.x + 26 + shift0, b0.position.y + 34), "01", 12, Display.EF_YELLOW, 26)
	txt(Vector2(b0.position.x + 64 + shift0, b0.position.y + 37), "开始行动", 22, Display.INK_DARK)
	if need_tut:
		draw_rect(Rect2(b0.end.x - 86, b0.position.y + 18, 68, 22), Display.INK_DARK)
		txt(Vector2(b0.end.x - 86, b0.position.y + 33), "新兵引导", 11, Display.EF_YELLOW, 68)
	else:
		txt(Vector2(b0.end.x - 80, b0.position.y + 34), "DEPLOY ▸", 11, Display.INK_DARK, 64)

	# 2×2 哑光深炭功能格（单右下切角标识可点；悬停暖黄擦入 + 黑字 + 左三角 ▸，零反白）
	var tech_n: int = profile_data.get("tech_nodes", []).size()
	var tiles := [
		[title_btn(1), "自由靶场", "LAB", Display.CERULEAN],
		[tech_tree_btn(), "研发科技树", "%d/12" % tech_n, Display.EF_YELLOW]
	]
	if studio_unlocked:
		tiles.append([audio_studio_btn(), "声画试听", "SFX", Display.CHAMPAGNE])
	tiles.append([title_btn(2), "游戏设置", "CFG", Display.DIM])
	for t in tiles:
		var r: Rect2 = t[0]
		var code_tag: String = t[2]
		var col: Color = t[3]
		var hov := r.has_point(mp)
		var fg := Display.ef_button(self, r, hov, false, "secondary", col, 6.0)
		var sx := 12.0 if hov else 0.0
		txt(Vector2(r.position.x + 14 + sx, r.position.y + 29), t[1], 14, fg)
		txt(Vector2(r.end.x - 48, r.position.y + 28), code_tag, 10, Color("3A3820") if hov else (col if code_tag.contains("/") else Display.DIM), 36)

	# 底部双键（切新人 / 退出；退出仅在鼠标悬停时显红）
	draw_newcomer_button(newcomer_badge_btn(), mp)
	var b3 := title_btn(3)
	var h3 := b3.has_point(mp)
	var fg3 := Display.ef_button(self, b3, h3, false, "danger", Display.RED, 5.0)
	txt(Vector2(b3.position.x, b3.position.y + 23), "退出游戏", 12, fg3, b3.size.x)

	# 顶部右上极简 3 组工具键（机制图鉴 / 试制仓库 / 配乐切换 + 轮播单曲切换）
	var hb := handbook_btn()
	var hbhov := hb.has_point(mp)
	var hbfg := Display.ef_button(self, hb, hbhov, false, "secondary", Display.CERULEAN, 5.0)
	txt(Vector2(hb.position.x + (4.0 if hbhov else 0.0), hb.position.y + 22), "机制图鉴", 12, hbfg, hb.size.x)

	draw_library_button(mp)

	var bgb := bgm_badge_btn()
	var bghov := bgb.has_point(mp)
	var bgfg := Display.ef_button(self, bgb, bghov, false, "secondary", Display.CHAMPAGNE, 5.0)
	var bg_name := "♪ 静音" if Sfx.bgm_muted else ("♪ %s ▸" % Sfx.track_label(Sfx.selected_bgm))
	txt(Vector2(bgb.position.x + (4.0 if bghov else 0.0), bgb.position.y + 22), bg_name, 12, bgfg if (bghov or not Sfx.bgm_muted) else Display.DIM, bgb.size.x)

	var bmb := bgm_mode_btn()
	var bmhov := bmb.has_point(mp)
	var bm_loop := Sfx.bgm_title_mode == "loop"
	var bmfg := Display.ef_button(self, bmb, bmhov, false, "secondary", Display.EF_YELLOW if bm_loop else Display.DIM, 4.0)
	txt(Vector2(bmb.position.x, bmb.position.y + 22), "↻ 单曲" if bm_loop else "⇄ 轮播", 11, bmfg if (bmhov or bm_loop) else Color("C4C4C8"), bmb.size.x)

	# 底部极简瑞士标尺底条（成就与新兵引导优雅收纳于底栏，不挤占右上视觉空间）
	draw_line(Vector2(0, 668), Vector2(1280, 668), Color(1.0, 1.0, 1.0, 0.10), 1.0)
	var unl_cnt: int = profile_data.get("unlocked_modules", []).size()
	var achs_n: int = profile_data.get("achievements", []).size()
	txt(Vector2(92, 695), "MODULES %d/%d   |   TECH %d/12   |" % [unl_cnt, Circuit.all_modules().size(), tech_n], 10, Color("707074"))

	var pb := profile_badge_btn()
	var phov := pb.has_point(mp)
	if phov:
		draw_rect(pb, Color(Display.EF_YELLOW, 0.14))
		draw_line(Vector2(pb.position.x, pb.end.y - 1), Vector2(pb.end.x, pb.end.y - 1), Display.EF_YELLOW, 1.5)
	txt(Vector2(pb.position.x, pb.position.y + 19), "成就 %d / %d ▸" % [achs_n, Profile.ACHIEVEMENTS.size()], 11, Display.EF_YELLOW if phov else Display.CHAMPAGNE_INK, pb.size.x)

	var tb := tutorial_badge_btn()
	var thov := tb.has_point(mp)
	if thov:
		draw_rect(tb, Color(Display.EF_YELLOW, 0.14))
		draw_line(Vector2(tb.position.x, tb.end.y - 1), Vector2(tb.end.x, tb.end.y - 1), Display.EF_YELLOW, 1.5)
	txt(Vector2(tb.position.x, tb.position.y + 19), "新兵引导 ▸", 11, Display.EF_YELLOW if thov else Color("9A9A9E"), tb.size.x)

	txt(Vector2(1070, 695), "1280×720  |  60HZ", 10, Color("707074"), 166)

	if settings_open:
		_draw_settings(mp)
		return
	if toast_timer > 0.0:
		var tw := clampf(font.get_string_size(toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 44.0, 300.0, 740.0)
		var tr := Rect2(640.0 - tw * 0.5, 88.0, tw, 34.0)
		Display.ef_panel(self, tr, Display.EF_YELLOW, true, 64.0, Display.SURFACE_ELEV)
		txt(Vector2(tr.position.x, tr.position.y + 22), toast_text, 13, Display.INK_SLATE, tr.size.x)
	if cheat_open:
		_draw_cheat_dialog(mp)
	if profile_open:
		_draw_profile_dialog(mp)
	if quit_prompt:
		_draw_quit_dialog(mp)

func _draw_cheat_dialog(mp: Vector2) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.86))
	var cdlg := Rect2(416, 224, 448, 260)
	Display.ef_panel(self, cdlg, Display.EF_YELLOW, false, 92.0, Display.PANEL, 8.0)
	Display.section_bar(self, font, 444.0, 836.0, 268.0, "兑换码", "REDEEM CODE", Display.EF_YELLOW, 16)
	txt(Vector2(cdlg.position.x, 302), "已预填 chara（全解锁），回车兑换；亦可输入其他兑换码", 12, Display.DIM, cdlg.size.x)
	if not is_instance_valid(cheat_edit) or not cheat_edit.visible:
		var ibox := Rect2(462, 330, 356, 46)
		draw_rect(ibox, Display.BASE)
		draw_rect(ibox, Display.EF_YELLOW, false, 1.3)
		var caret := "_" if int(elapsed * 2.5) % 2 == 0 else ""
		txt(Vector2(ibox.position.x + 16, ibox.position.y + 30), (cheat_input + caret) if cheat_input != "" else ("输入兑换码" + caret), 16, Display.INK_SLATE if cheat_input != "" else Display.INK_MUTED)
	var c_lbls := [["取消  (Esc)", false], ["确认兑换  (Enter)", true]]
	for ci in 2:
		var r_c := cheat_dialog_btn(ci)
		var h_c := r_c.has_point(mp)
		var pr_c: bool = c_lbls[ci][1]
		var fg_c := Display.ef_button(self, r_c, h_c, false, "primary" if pr_c else "secondary", Display.EF_YELLOW, 6.0)
		txt(Vector2(r_c.position.x + (5.0 if h_c else 0.0), r_c.position.y + 27), c_lbls[ci][0], 14, fg_c, r_c.size.x)

func _draw_profile_dialog(mp: Vector2) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.88))
	var pcard := Rect2(226, 68, 828, 578)
	Display.ef_panel(self, pcard, Display.EF_YELLOW, false, 120.0, Display.PANEL, 10.0)
	Display.section_bar(self, font, 256.0, 1022.0, 106.0, "指挥官生涯战绩", "DOSSIER", Display.EF_YELLOW, 18)
	var unl_n: int = profile_data.get("unlocked_modules", []).size()
	var kpis := [
		["行动 / 通关", "%d / %d" % [int(profile_data.get("runs", 0)), int(profile_data.get("victories", 0))]],
		["模块图鉴解锁", "%d / %d%s" % [unl_n, Circuit.all_modules().size(), " ✓" if Profile.is_predict_unlocked(profile_data) else ""]],
		["最高实战 DPS", "%.1f /s" % float(profile_data.get("best_dps", 0.0))],
		["击破 / 最佳评级", "%d | %s" % [int(profile_data.get("total_kills", 0)), String(profile_data.get("best_grade", "-")) if String(profile_data.get("best_grade", "")) != "" else "-"]]
	]
	for k in 4:
		var tile := Rect2(256 + k * 194, 124, 182, 58)
		Display.ef_panel(self, tile, Display.CHAMPAGNE, false, 36.0, Display.SURFACE_ELEV)
		txt(Vector2(tile.position.x, tile.position.y + 21), kpis[k][0], 11, Display.INK_MUTED, tile.size.x)
		txt(Vector2(tile.position.x, tile.position.y + 44), kpis[k][1], 15, Display.INK_SLATE, tile.size.x)
	var unlocked: Array = profile_data.get("achievements", [])
	for ai in Profile.ACHIEVEMENTS.size():
		var ach: Dictionary = Profile.ACHIEVEMENTS[ai]
		var ok: bool = String(ach.id) in unlocked
		var ar := Rect2(256 + (ai % 2) * 388, 196 + (ai / 2) * 58, 378, 50)
		if ok:
			Display.ef_panel(self, ar, Display.EF_YELLOW, false, 48.0, Display.CHAMPAGNE_SOFT)
			draw_rect(Rect2(ar.position.x, ar.position.y, 3.0, ar.size.y), Display.EF_YELLOW)
			txt(Vector2(ar.position.x + 14, ar.position.y + 21), "◆ " + String(ach.name), 13, Display.CHAMPAGNE_INK)
			txt(Vector2(ar.position.x + 14, ar.position.y + 40), String(ach.desc), 11, Display.READ_BODY)
		else:
			draw_rect(ar, Display.SURFACE_SUB)
			draw_line(Vector2(ar.position.x, ar.end.y), Vector2(ar.end.x, ar.end.y), Color(1.0, 1.0, 1.0, 0.08), 1.0)
			txt(Vector2(ar.position.x + 14, ar.position.y + 21), "◇ " + String(ach.name), 13, Display.DIM)
			txt(Vector2(ar.position.x + 14, ar.position.y + 40), String(ach.desc), 11, Color("66666A"))
	var perk_lines: Array = Profile.perk_summary_lines(profile_data)
	var pk_bar := Rect2(256, 498, 766, 54)
	Display.ef_panel(self, pk_bar, Display.CERULEAN, false, 64.0, Display.SURFACE_ELEV)
	txt(Vector2(pk_bar.position.x + 14, pk_bar.position.y + 20), "已激活局外成就加成", 12, Display.CERULEAN)
	var pk_txt := "   |   ".join(perk_lines) if not perk_lines.is_empty() else "达成「初破主脑 / 黑市常客 / 深渊征服者」可解锁隐藏蓝图、开局 +15G 与永久 +1W 供电！"
	txt(Vector2(pk_bar.position.x + 14, pk_bar.position.y + 41), pk_txt, 11, Display.INK_SLATE if not perk_lines.is_empty() else Display.INK_MUTED)
	var cb := profile_close_btn()
	var chov := cb.has_point(mp)
	Display.solid_cta(self, cb, chov, Display.EF_YELLOW)
	txt(Vector2(cb.position.x + (5.0 if chov else 0.0), cb.position.y + 26), "关闭  (Esc)", 14, Display.INK_DARK, cb.size.x)

func _draw_quit_dialog(mp: Vector2) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.86))
	var dlg := Rect2(400, 260, 480, 224)
	Display.ef_panel(self, dlg, Display.EF_YELLOW, false, 96.0, Display.PANEL, 8.0)
	Display.section_bar(self, font, 434.0, 846.0, 316.0, "确认退出终端", "EXIT", Display.EF_YELLOW, 18)
	txt(Vector2(dlg.position.x, 360), "当前进度与自制试制仓库已自动保存至本机。", 12, Display.DIM, dlg.size.x)
	var q_labels := [["取消", false], ["确认退出", true]]
	for i in 2:
		var r := quit_dialog_btn(i)
		var hov := r.has_point(mp)
		var danger: bool = q_labels[i][1]
		var fg := Display.ef_button(self, r, hov, false, "danger" if danger else "secondary", Display.RED if danger else Display.EF_YELLOW, 6.0)
		txt(Vector2(r.position.x + (5.0 if hov and not danger else 0.0), r.position.y + 29), q_labels[i][0], 15, fg, r.size.x)

# ============ 终末地瑞士左导航系统设置控制台（无竖框列表线 + 暖黄悬停 trace） ============

func _settings_btn(id: String, caption: String, accent: Color, mp: Vector2, primary := false) -> void:
	var r := settings_item_rect(id)
	var hover := r.has_point(mp)
	if primary:
		Display.solid_cta(self, r, hover, Display.EF_YELLOW)
		txt(Vector2(r.position.x + (6.0 if hover else 0.0), r.get_center().y + 6), caption, 15, Display.INK_DARK, r.size.x)
	elif id == "close":
		var fg_x := Display.ef_button(self, r, hover, false, "danger", Display.RED, 0.0)
		txt(Vector2(r.position.x, r.get_center().y + 6), caption, 15, fg_x, r.size.x)
	elif id in ["track_prev", "track_next", "bgm_minus", "bgm_plus", "sfx_minus", "sfx_plus"]:
		var fg_s := Display.ef_button(self, r, hover, false, "secondary", Display.EF_YELLOW, 0.0)
		txt(Vector2(r.position.x, r.get_center().y + 6), caption, 15, fg_s, r.size.x)
	else:
		var fg_o := Display.ef_button(self, r, hover, false, "secondary", accent if id == "studio" else Display.EF_YELLOW, 5.0)
		txt(Vector2(r.position.x + (5.0 if hover else 0.0), r.get_center().y + 6), caption, 14, fg_o, r.size.x)

func _settings_card(id: String, title: String, desc: String, value: String, accent: Color, mp: Vector2, switch_state := -1) -> void:
	var r := settings_item_rect(id)
	var hover := r.has_point(mp)
	var subdued: bool = id == "blast_shake_enabled" and not profile_data.shake_enabled
	# 终末地无竖框瑞士列表行（仅底 1px 细线；悬停左侧落暖黄 3px trace + 内容微右移，彻底去框感）
	var shift := Display.ef_list_row(self, r, hover, false, Display.EF_YELLOW)
	var cy := r.get_center().y
	if desc != "":
		txt(Vector2(r.position.x + 18 + shift, cy - 4), title, 15, Display.INK_MUTED if subdued else (Display.EF_YELLOW if hover else Display.INK_SLATE))
		txt(Vector2(r.position.x + 18 + shift, cy + 18), desc, 12, Color("66666A") if subdued else Display.INK_MUTED)
	else:
		txt(Vector2(r.position.x + 18 + shift, cy + 6), title, 15, Display.INK_MUTED if subdued else (Display.EF_YELLOW if hover else Display.INK_SLATE))
	var right := r.end.x - 18
	if switch_state >= 0:
		var on := switch_state == 1
		var pill_r := Rect2(right - 46, cy - 11, 46, 22)
		draw_rect(pill_r, Display.EF_YELLOW if on else Color("2E2E32"))
		draw_rect(pill_r, Display.EF_YELLOW if (on or hover) else Color(1.0, 1.0, 1.0, 0.16), false, 1.0)
		draw_rect(Rect2(right - 20 if on else right - 43, cy - 8, 17, 16), Display.INK_DARK if on else Color("8C8C8E"))
		right -= 58
		draw_string(font, Vector2(right - 180, cy + 5), value, HORIZONTAL_ALIGNMENT_RIGHT, 180, 12, Display.EF_YELLOW if on else Display.INK_MUTED)
	else:
		var tag_w := clampf(font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 28.0, 92.0, 226.0)
		var tag_r := Rect2(right - tag_w, cy - 14, tag_w, 28)
		var fg_t := Display.ef_button(self, tag_r, hover, false, "secondary", accent, 4.0)
		txt(Vector2(tag_r.position.x, cy + 5), value, 12, fg_t, tag_r.size.x)

func _settings_wave_volume(bus: String, label: String, mp: Vector2) -> void:
	var minus := bus + "_minus"
	var plus := bus + "_plus"
	var rm := settings_item_rect(minus)
	var cy := rm.get_center().y
	var steps := roundi(float(profile_data[bus + "_volume"]) * 5.0)
	var muted_bus := (bool(profile_data.bgm_muted) and bool(profile_data.get("combat_bgm_muted", false))) if bus == "bgm" else bool(profile_data[bus + "_muted"])
	var col := Display.INK_MUTED if muted_bus else Display.EF_YELLOW
	var row_r := Rect2(424, rm.position.y - 6, 684, 50)
	Display.ef_list_row(self, row_r, row_r.has_point(mp), false, Display.EF_YELLOW)
	txt(Vector2(444, cy + 5), label, 14, Display.INK_SLATE)
	txt(Vector2(548, cy + 5), "已静音" if muted_bus else "%d%%" % (steps * 20), 14, col)
	_settings_btn(minus, "−", col, mp)
	_settings_btn(plus, "+", col, mp)
	for i in 5:
		var bh := 12.0 + float(i) * 4.0
		var cell := Rect2(792 + 40 * i, cy + 12.0 - bh, 32, bh)
		var active := i < steps
		var hov := Rect2(792 + 40 * i, cy - 15, 32, 30).has_point(mp)
		draw_rect(cell, col if active else (Color(Display.EF_YELLOW, 0.42) if hov else Color("2E2E32")))

func _draw_settings(mp: Vector2) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.90))
	draw_rect(SETTINGS_CARD, Display.PANEL)
	draw_rect(SETTINGS_CARD, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	var head_r := Rect2(SETTINGS_CARD.position.x + 1, SETTINGS_CARD.position.y + 1, SETTINGS_CARD.size.x - 2, 55)
	draw_rect(head_r, Color("1C1C1E"))
	Display.stripe_band(self, head_r, Color(1.0, 1.0, 1.0, 0.045), 9.0)
	draw_line(Vector2(SETTINGS_CARD.position.x, SETTINGS_CARD.position.y + 56), Vector2(SETTINGS_CARD.end.x, SETTINGS_CARD.position.y + 56), Color(1.0, 1.0, 1.0, 0.14), 1.0)
	draw_rect(Rect2(154, 72, 46, 22), Display.EF_YELLOW)
	txt(Vector2(154, 88), "CFG", 11, Display.INK_DARK, 46)
	txt(Vector2(212, 92), "系统设置   |   玩家机制手册", 19, Display.INK_SLATE)
	_settings_btn("close", "✕", Display.DIM, mp)

	# 左侧竖向导航栏（瑞士无框列表 + 选中态暖黄实心黑字 + 悬停左暖黄 trace，彻底消灭反白）
	draw_rect(SETTINGS_NAV_RECT, Color("141416"))
	draw_line(Vector2(SETTINGS_NAV_RECT.end.x, SETTINGS_NAV_RECT.position.y), Vector2(SETTINGS_NAV_RECT.end.x, SETTINGS_NAV_RECT.end.y), Color(1.0, 1.0, 1.0, 0.12), 1.0)
	for ti in SETTINGS_TABS.size():
		var tab: Dictionary = SETTINGS_TABS[ti]
		var tr := settings_tab_rect(ti)
		var sel := ti == settings_tab
		var hov := tr.has_point(mp)
		if sel:
			draw_rect(tr, Display.EF_YELLOW)
			Display.stripe_band(self, tr, Color(Display.INK_DARK, 0.07), 9.0)
			draw_rect(Rect2(tr.position.x, tr.position.y, 4.0, tr.size.y), Display.INK_DARK)
		else:
			Display.ef_list_row(self, tr, hov, false, Display.EF_YELLOW)
		var tx_off := 18.0 if (hov and not sel) else 14.0
		txt(Vector2(tr.position.x + tx_off, tr.position.y + 24), "%s  %s" % [tab.code, tab.title], 14, Display.INK_DARK if sel else (Display.EF_YELLOW if hov else Display.TEXT))
		txt(Vector2(tr.position.x + tx_off, tr.position.y + 44), String(tab.sub), 11, Color("3A3820") if sel else Display.DIM)
	if studio_unlocked:
		_settings_btn("studio", "声画联动试听台", Display.CHAMPAGNE, mp, false)

	# 右侧配置舞台
	if settings_tab == 4:
		draw_rect(SETTINGS_STAGE_RECT, Color("131315"))
		draw_rect(SETTINGS_STAGE_RECT, Color(1.0, 1.0, 1.0, 0.10), false, 1.0)
		Handbook.draw_stage(self, font, SETTINGS_STAGE_RECT, handbook_cat, handbook_topic, mp)
	else:
		draw_rect(SETTINGS_STAGE_RECT, Display.SURFACE_SUB)
		draw_rect(SETTINGS_STAGE_RECT, Color(1.0, 1.0, 1.0, 0.10), false, 1.0)
		draw_rect(Rect2(SETTINGS_STAGE_RECT.position.x, SETTINGS_STAGE_RECT.position.y, 110.0, 2.4), Display.EF_YELLOW)
	var p := profile_data

	if settings_tab == 0:
		var tier: Dictionary = SandboxBudget.TIERS[int(p.perf_tier)]
		_settings_card("fullscreen", "显示模式", "切换全屏沉浸模式或 1280×720 标准窗口", "全屏模式" if p.fullscreen else "窗口模式", Display.EF_YELLOW, mp)
		_settings_card("perf_tier", "沙盒性能预算档位", "决定同屏最大激光分支、弹幕上限与高特效开关", "%s | %s" % [tier.name, tier.desc], Display.EF_YELLOW, mp)
		var pr := settings_item_rect("perf_tier")
		for k in 3:
			var seg := Rect2(pr.position.x + 20 + k * 96, pr.end.y - 16, 86, 5)
			draw_rect(seg, Display.EF_YELLOW if k <= int(p.perf_tier) else Color("2E2E32"))
		_settings_card("show_telemetry", "沙盒性能遥测 HUD (F3)", "战斗与靶场右上角显示帧耗时、弹丸/分支负载与熔断状态", "开启" if p.show_telemetry else "关闭", Display.EF_YELLOW, mp, int(p.show_telemetry))

	elif settings_tab == 1:
		var track: Dictionary = Sfx.BGM_TRACKS[Sfx.track_index()]
		var tcard := Rect2(424, 138, 684, 84)
		Display.ef_panel(self, tcard, Display.EF_YELLOW, false, 72.0, Display.SURFACE_ELEV)
		txt(Vector2(444, 166), "主界面主题配乐", 16, Display.INK_SLATE)
		txt(Vector2(444, 188), "3 种风格可切 · 静音主页不影响战斗配乐", 12, Display.INK_MUTED)
		for bi in 10:
			var bh := 4.0 if p.bgm_muted else (5.0 + absf(sin(elapsed * 4.5 + bi * 0.7)) * 14.0)
			draw_rect(Rect2(444 + bi * 9, 214 - bh, 5, bh), Color("4A4A4E") if p.bgm_muted else Display.EF_YELLOW)
		_settings_btn("track_prev", "◀", Display.EF_YELLOW, mp)
		txt(Vector2(786, 172), track.name, 16, Display.INK_SLATE, 262)
		txt(Vector2(786, 193), track.desc, 11, Display.INK_MUTED, 262)
		_settings_btn("track_next", "▶", Display.EF_YELLOW, mp)
		_settings_card("bgm_muted", "主界面配乐", "", "静音" if p.bgm_muted else "开启", Display.EF_YELLOW, mp, int(not p.bgm_muted))
		var is_loop_mode := String(p.get("bgm_title_mode", "sequence")) == "loop"
		_settings_card("bgm_title_mode", "主页播完方式", "", "单曲循环 ↻" if is_loop_mode else "顺序轮播 ⇄", Display.EF_YELLOW, mp)
		var c_muted := bool(p.get("combat_bgm_muted", false))
		_settings_card("combat_bgm_muted", "战斗与局内配乐", "", "静音" if c_muted else "开启", Display.EF_YELLOW, mp, int(not c_muted))
		_settings_card("sfx_muted", "战斗与技能音效", "", "静音" if p.sfx_muted else "开启", Display.EF_YELLOW, mp, int(not p.sfx_muted))
		_settings_wave_volume("bgm", "配乐音量", mp)
		_settings_wave_volume("sfx", "音效音量", mp)
		var note_r := Rect2(424, 486, 684, 78)
		draw_rect(note_r, Color("141416"))
		draw_rect(note_r, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		draw_rect(Rect2(note_r.position.x, note_r.position.y, 3.0, note_r.size.y), Display.CHAMPAGNE)
		txt(Vector2(442, 512), "主页与战斗配乐完全独立：静音主界面配乐后，进入战区 / 首领 / 安全屋仍正常播放局内配乐", 12, Display.READ_BODY)
		txt(Vector2(442, 536), "战区前 / 中 / 终段自动演进，首领战快进高潮燃曲，进出安全屋平滑续播 · 暂停自动轻降音量", 12, Display.INK_MUTED)

	elif settings_tab == 2:
		_settings_card("show_aim_guide", "战术瞄准引导线", "在实战与靶场中显示角色至准星的辅助瞄准虚线", "开启" if p.show_aim_guide else "关闭", Display.EF_YELLOW, mp, int(p.show_aim_guide))
		_settings_card("shake_enabled", "总震屏与击破顿帧", "关闭后彻底取消受击/击破镜头震动与打击微顿帧", "开启" if p.shake_enabled else "关闭", Display.EF_YELLOW, mp, int(p.shake_enabled))
		var b_desc := "柔化爆炸连爆抖动；关闭后仅保留普通命中反馈" if p.shake_enabled else "当前受「总震屏」关闭影响，已自动停震"
		_settings_card("blast_shake_enabled", "爆炸范围抖动", b_desc, "开启" if p.blast_shake_enabled else "关闭", Display.EF_YELLOW, mp, int(p.blast_shake_enabled))
		_settings_card("guide_enabled", "正式局操作提示条", "新手引导关使用专属步进引导，此开关仅控制正式战役提示条", "开启" if p.guide_enabled else "仅新手关", Display.EF_YELLOW, mp, int(p.guide_enabled))

	elif settings_tab == 3:
		var status: Dictionary = nl_modal.api_status
		_settings_card("api", "外接 AI 审核 API 配置", "接入 OpenAI 兼容接口后可审核并合成模板以外的新奇弹道", String(status.text).replace("API ", ""), status.color, mp)
		_settings_card("newcomer", "新人体验档一键切换", "临时切换至 9 芯片初始档案体验新手流程，原档自动备份随时还原", _newcomer_status().text, Display.EF_YELLOW, mp)
		_settings_card("cheat", "兑换码", "预填 chara 一键解锁全部 28 模块、蓝图与智能预测，也支持其他兑换码", "✓ 已全解锁 · 兑换" if p.cheat_unlocked else "输入兑换码", Display.CHAMPAGNE, mp)
		_settings_card("reset", "恢复默认设置", "仅重置以上 14 项系统设置，战绩、成就、模块与自制仓库 100% 保留", "重置 14 项", Display.CHAMPAGNE, mp)

	if toast_timer > 0.0:
		txt(Vector2(154, 632), toast_text, 13, Display.EF_YELLOW, 740)
	_settings_btn("done", "✓  完成返回", Display.EF_YELLOW, mp, true)

func draw_setup_screen() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Display.BASE)
	var cdata: Dictionary = Roster.CHARACTERS[selected_char]
	var ddata: Dictionary = Roster.DIFFICULTIES[selected_diff - 1]
	# 角落极淡地质等高线 + 深炭顶栏（零均匀网格噪声）
	Display.contours(self, Rect2(0, 114, 1280, 606), 2031, 1.05, true)
	draw_rect(Rect2(0, 0, 1280, 114), Display.PANEL)
	draw_line(Vector2(0, 114), Vector2(1280, 114), Color(1.0, 1.0, 1.0, 0.14), 1.0)
	draw_rect(Rect2(56, 38, 6, 40), Display.EF_YELLOW)
	txt(Vector2(76, 62), "出击整备", 26, Display.INK_SLATE)
	txt(Vector2(76, 84), "DEPLOYMENT BRIEFING   |   PILOT & DIFFICULTY", 11, Display.DIM)
	var mp := get_global_mouse_position()
	draw_library_button(mp)
	var bt := back_title_btn()
	var bh := bt.has_point(mp)
	var btfg := Display.ef_button(self, bt, bh, false, "secondary", Display.EF_YELLOW, 5.0)
	txt(Vector2(bt.position.x + (5.0 if bh else 0.0), bt.position.y + 24), "←  返回标题", 13, btfg, bt.size.x)

	# 左侧：角色选择（斜线纹带标题 + 纯中性暗炭卡 + 仅当前唯一选定者套暖黄 [ ] 瞄准框！）
	Display.section_bar(self, font, 56.0, 730.0, 184.0, "选择出战机师", "OPERATORS", Display.EF_YELLOW, 16)
	for i in Roster.CHARACTERS.size():
		var ch: Dictionary = Roster.CHARACTERS[i]
		var r := char_rect(i)
		var sel := (i == selected_char)
		var hov := r.has_point(mp)
		var col: Color = ch.accent
		Display.ef_panel(self, r, Display.EF_YELLOW if (sel or hov) else col, sel or hov, 62.0, Color("222224") if sel else (Color("1D1D20") if hov else Display.PANEL), 8.0)
		if sel:
			Display.brackets(self, r.grow(4.0), Display.EF_YELLOW, 11.0, 2.0)
		# 上半部深邃展示舱
		var stage := Rect2(r.position.x + 10, r.position.y + 10, r.size.x - 20, 124)
		draw_rect(stage, Color("121214"))
		draw_rect(stage, Color(Display.EF_YELLOW, 0.36) if sel else Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		draw_arc(stage.get_center() + Vector2(0, 4), 48.0, 0, TAU, 36, Color(Display.EF_YELLOW if sel else Display.CHAMPAGNE, 0.38 if sel else 0.16), 1.2, true)
		Roster.draw_character(self, ch, stage.get_center() + Vector2(6, 6), 0.0, int(ch.default_gun) == 1, elapsed + i * 0.7, 1.56, 0.0, false, Color.WHITE, false)
		draw_rect(Rect2(stage.position.x + 8, stage.position.y + 8, 72, 20), Display.EF_YELLOW if sel else Color("242426"))
		txt(Vector2(stage.position.x + 8, stage.position.y + 22), ch.role, 10, Display.INK_DARK if sel else Display.READ_BODY, 72)
		# 下半部暗炭护眼数据区
		txt(Vector2(r.position.x + 14, r.position.y + 158), ch.name, 17, Display.EF_YELLOW if sel else Display.INK_SLATE)
		txt(Vector2(r.position.x + 14, r.position.y + 180), "生命 %d" % roundi(ch.max_hp), 11, Color("F0808C"))
		Display.segmented_bar(self, Rect2(r.position.x + 66, r.position.y + 172, 132, 7), float(ch.max_hp) / 65.0, Display.RED, Color("151517"), 5)
		txt(Vector2(r.position.x + 14, r.position.y + 200), "护甲 %d" % roundi(ch.max_armor), 11, Display.CYAN)
		Display.segmented_bar(self, Rect2(r.position.x + 66, r.position.y + 192, 132, 7), float(ch.max_armor) / 70.0, Display.CERULEAN, Color("151517"), 5)
		txt(Vector2(r.position.x + 14, r.position.y + 224), "移速 %d | +%dW | %s" % [roundi(ch.move_speed), int(ch.bonus_watts), "专属激光" if bool(ch.get("laser_exclusive", false)) else "星弧实弹"], 11, Display.CERULEAN if bool(ch.get("laser_exclusive", false)) else Display.READ_BODY)
		var ch_br := _current_skill_branch(String(ch.id))
		var ch_sk_name := String(TechTree.SKILL_BRANCHES.get(String(ch.id), {}).get(ch_br, {}).get("name", String(ch.skill_name)))
		txt(Vector2(r.position.x + 14, r.position.y + 246), "自带：" + "/".join(ch.get("starter_gun_parts", [])) + " | 技[%s]:%s" % [ch_br.to_upper(), ch_sk_name], 10, Display.CHAMPAGNE_INK)
		if sel:
			draw_rect(Rect2(r.end.x - 70, r.end.y - 26, 58, 20), Display.EF_YELLOW)
			txt(Vector2(r.end.x - 70, r.end.y - 12), "◆ 已选定", 10, Display.INK_DARK, 58)

	# 左下角：机师简报 + 终末地风格 A / B 双机制主动技切换面板
	var bio := Rect2(56, 506, 674, 178)
	Display.ef_panel(self, bio, cdata.accent, false, 84.0, Display.SURFACE_ELEV)
	txt(Vector2(72, 530), cdata.name, 16, Display.INK_SLATE)
	draw_string(font, Vector2(174, 530), String(cdata.desc), HORIZONTAL_ALIGNMENT_LEFT, 434.0, 11, Display.READ_BODY)
	txt(Vector2(614, 530), "主动技 [Q 切换]", 11, Display.EF_YELLOW, 108.0)
	draw_line(Vector2(68, 544), Vector2(718, 544), Color(1.0, 1.0, 1.0, 0.10), 1.0)
	var sel_cid := String(cdata.id)
	var active_br := _current_skill_branch(sel_cid)
	var br_keys := ["a", "b"]
	for bi in 2:
		var bk: String = br_keys[bi]
		var binfo: Dictionary = TechTree.SKILL_BRANCHES[sel_cid][bk]
		var br_r := setup_skill_branch_btn(bi)
		var is_act := (active_br == bk)
		var bhov := br_r.has_point(mp)
		var fill_c := Color("242217") if is_act else (Color("212124") if bhov else Color("17171A"))
		var bd_c := Display.EF_YELLOW if (is_act or bhov) else Color(1.0, 1.0, 1.0, 0.14)
		draw_rect(br_r, fill_c)
		draw_rect(br_r, bd_c, false, 1.6 if is_act else 1.0)
		draw_rect(Rect2(br_r.position.x, br_r.position.y, 4.0, br_r.size.y), Display.EF_YELLOW if is_act else (cdata.accent if bhov else Color("3A3A3E")))
		if is_act:
			Display.brackets(self, br_r.grow(2.5), Display.EF_YELLOW, 8.0, 1.6)
		# 标题行：A/B 编号 + 技能名 + 定位标签 + 已装配标记
		var badge_r := Rect2(br_r.position.x + 12, br_r.position.y + 10, 22, 18)
		draw_rect(badge_r, Display.EF_YELLOW if is_act else Color("28282C"))
		txt(Vector2(badge_r.position.x, badge_r.position.y + 13), bk.to_upper(), 11, Display.INK_DARK if is_act else Display.INK_SLATE, badge_r.size.x)
		txt(Vector2(br_r.position.x + 42, br_r.position.y + 24), String(binfo.name), 14, Display.EF_YELLOW if is_act else Display.INK_SLATE)
		var role_r := Rect2(br_r.end.x - 128, br_r.position.y + 10, 58, 18)
		draw_rect(role_r, Color(cdata.accent, 0.20) if is_act else Color("222226"))
		draw_rect(role_r, Color(cdata.accent, 0.65), false, 1.0)
		txt(Vector2(role_r.position.x, role_r.position.y + 13), String(binfo.role), 10, cdata.accent, role_r.size.x)
		var st_r := Rect2(br_r.end.x - 64, br_r.position.y + 10, 54, 18)
		draw_rect(st_r, Display.EF_YELLOW if is_act else Color("1F1F22"))
		txt(Vector2(st_r.position.x, st_r.position.y + 13), "◆ 装配" if is_act else "点击切换", 10, Display.INK_DARK if is_act else Display.DIM, st_r.size.x)
		# 短概要 + 自动换行两行详述
		draw_string(font, Vector2(br_r.position.x + 12, br_r.position.y + 46), String(binfo.short), HORIZONTAL_ALIGNMENT_LEFT, br_r.size.x - 22, 11, Display.CHAMPAGNE_INK if is_act else Display.READ_BODY)
		var desc_s := String(binfo.desc)
		var dl1 := ""
		var dl2 := ""
		for ch_c in desc_s:
			if dl2 == "" and font.get_string_size(dl1 + ch_c, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x <= br_r.size.x - 24.0:
				dl1 += ch_c
			else:
				dl2 += ch_c
		draw_string(font, Vector2(br_r.position.x + 12, br_r.position.y + 68), dl1, HORIZONTAL_ALIGNMENT_LEFT, br_r.size.x - 22, 10, Display.READ_BODY if is_act else Display.DIM)
		if dl2 != "":
			draw_string(font, Vector2(br_r.position.x + 12, br_r.position.y + 84), dl2, HORIZONTAL_ALIGNMENT_LEFT, br_r.size.x - 22, 10, Display.READ_BODY if is_act else Display.DIM)

	# 右侧：难度选择 1–5（斜线纹带标题 + 暖黄选中/悬停 + 齐平微斜纹顶栏简报卡）
	Display.section_bar(self, font, 772.0, 1224.0, 184.0, "选择挑战难度", "THREAT", Display.EF_YELLOW, 16)
	for lv in range(1, 6):
		var df: Dictionary = Roster.DIFFICULTIES[lv - 1]
		var r := diff_rect(lv)
		var sel := (lv == selected_diff)
		var hov := r.has_point(mp)
		var col: Color = df.color
		var fg_d := Display.ef_button(self, r, hov, sel, "tab", Display.EF_YELLOW, 0.0)
		if not sel and not hov:
			draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2.6), col)
		txt(Vector2(r.position.x, r.position.y + 26), "难度 %d" % lv, 14, fg_d if sel else (Display.EF_YELLOW if hov else Display.INK_SLATE), r.size.x)
		txt(Vector2(r.position.x, r.position.y + 45), "%d 波" % int(df.max_waves), 11, Color("3A3820") if sel else Display.DIM, r.size.x)

	var dcard := Rect2(772, 286, 452, 272)
	Display.porcelain_card(self, dcard, ddata.color, 52.0)
	txt(Vector2(794, 320), ddata.name, 19, Display.INK_SLATE)
	draw_rect(Rect2(1134, 300, 70, 24), Display.EF_YELLOW)
	txt(Vector2(1134, 317), "%d 波" % int(ddata.max_waves), 12, Display.INK_DARK, 70)
	txt(Vector2(794, 368), "▲  我方增益", 13, Display.MINT)
	var py := 394
	for p_item in ddata.pros:
		txt(Vector2(806, py), "+  " + p_item, 13, Display.READ_BODY)
		py += 24
	txt(Vector2(794, 474), "▼  敌方强化", 13, Color("F07A86"))
	var cy := 500
	for c_item in ddata.cons:
		txt(Vector2(806, cy), "−  " + c_item, 13, Color("E8B8C0"))
		cy += 24

	var sb := start_btn()
	var sh := sb.has_point(mp)
	Display.solid_cta(self, sb, sh, Display.EF_YELLOW)
	txt(Vector2(sb.position.x + (6.0 if sh else 0.0), sb.position.y + 36), "▶  开始 %d 回合挑战" % int(ddata.max_waves), 19, Display.INK_DARK, sb.size.x)
	var lb := lab_btn()
	var lh := lb.has_point(mp)
	var lbfg := Display.ef_button(self, lb, lh, false, "secondary", Display.EF_YELLOW, 6.0)
	txt(Vector2(lb.position.x + (5.0 if lh else 0.0), lb.position.y + 35), "自由靶场", 15, lbfg, lb.size.x)
	if toast_timer > 0.0:
		var tw := clampf(font.get_string_size(toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 44.0, 300.0, 780.0)
		var tr := Rect2(640.0 - tw * 0.5, 128.0, tw, 34.0)
		Display.ef_panel(self, tr, Display.EF_YELLOW, true, 64.0, Display.SURFACE_ELEV)
		txt(Vector2(tr.position.x, tr.position.y + 22), toast_text, 13, Display.INK_SLATE, tr.size.x)

func draw_lab_overlay() -> void:
	if mode_name != "lab" or not lab_menu:
		return
	menu_draw.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.84))
	var card := Rect2(424, 200, 432, 276)
	Display.ef_panel(menu_draw, card, Display.EF_YELLOW, false, 96.0, Display.PANEL, 8.0)
	Display.section_bar(menu_draw, font, 456.0, 824.0, 248.0, "训练靶场", "PAUSED", Display.EF_YELLOW, 18)
	var is_fs := bool(profile_data.fullscreen)
	var opts := [["继续测试  (Esc)", "primary", Display.EF_YELLOW], ["显示模式： " + ("全屏" if is_fs else "窗口"), "secondary", Display.CERULEAN], ["返回主标题界面", "danger", Display.RED]]
	var mp := get_global_mouse_position()
	for i in opts.size():
		var r := lab_menu_btn(i)
		var hov := r.has_point(mp)
		var fg := Display.ef_button(menu_draw, r, hov, false, opts[i][1], opts[i][2], 6.0)
		menu_draw.draw_string(font, Vector2(r.position.x + (5.0 if hov and opts[i][1] != "danger" else 0.0), r.position.y + 28), opts[i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, fg)

func _draw() -> void:
	if mode_name == "title":
		draw_title_screen()
	elif mode_name == "setup":
		draw_setup_screen()
