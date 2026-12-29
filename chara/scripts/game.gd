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
const SandboxBudget = preload("res://scripts/sandbox_budget.gd")

# v6.1 二游赛博机能风 UI 重构：左导航式设置控制台（彻底替代旧 2×2 后台表单格）
const SETTINGS_CARD := Rect2(128, 56, 1024, 608)
const SETTINGS_NAV_RECT := Rect2(148, 124, 232, 464)
const SETTINGS_STAGE_RECT := Rect2(400, 124, 732, 464)
const SETTINGS_TABS := [
	{"id": 0, "code": "01", "title": "画面与性能", "sub": "显示 · 预算 · 遥测", "color": Display.CYAN},
	{"id": 1, "code": "02", "title": "音频与配乐", "sub": "轻柔曲目 · 独立音量", "color": Display.MINT},
	{"id": 2, "code": "03", "title": "手感与辅助", "sub": "瞄准 · 震屏 · 提示", "color": Display.BLUE},
	{"id": 3, "code": "04", "title": "档位与系统", "sub": "外接 API · 切档 · 重置", "color": Display.IRIS}
]
const SETTINGS_ITEM_TABS := {
	"close": -1, "done": -1, "studio": -1,
	"fullscreen": 0, "perf_tier": 0, "show_telemetry": 0,
	"track_prev": 1, "track_next": 1, "bgm_muted": 1, "bgm_minus": 1, "bgm_plus": 1,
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
	"track_prev": Rect2(742, 166, 40, 44),
	"track_next": Rect2(1052, 166, 40, 44),
	"bgm_muted": Rect2(424, 260, 684, 58),
	"bgm_minus": Rect2(742, 330, 38, 38),
	"bgm_plus": Rect2(1054, 330, 38, 38),
	"sfx_muted": Rect2(424, 396, 684, 58),
	"sfx_minus": Rect2(742, 466, 38, 38),
	"sfx_plus": Rect2(1054, 466, 38, 38),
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
var cheat_open := false
var cheat_input := ""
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
		DisplayServer.window_set_title("过载回路 · OVERLOAD CIRCUIT")
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	nl_modal = ForgeModal.new(self)
	add_child(nl_modal)
	menu_layer.layer = 25
	add_child(menu_layer)
	menu_layer.add_child(menu_draw)
	menu_draw.draw.connect(draw_lab_overlay)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	title_sfx = Sfx.new()
	add_child(title_sfx)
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
	profile_data = Profile.load_profile(profile_path)
	Sfx.apply_audio_prefs(profile_data, title_sfx)
	title_sfx.set_bgm("title")

func show_toast(msg: String, dur := 3.2) -> void:
	toast_text = msg
	toast_timer = dur

func activate_cheat_code(code: String) -> bool:
	if code.strip_edges().to_lower() != Profile.CHEAT_CODE:
		if is_instance_valid(title_sfx):
			title_sfx.play("deny")
		show_toast("口令无效：请输入作弊码 chara 以解锁全部内容。", 2.4)
		return false
	profile_data = Profile.activate_cheat_chara(profile_path)
	cheat_open = false
	cheat_input = ""
	if is_instance_valid(title_sfx):
		title_sfx.play("victory")
	show_toast("★ 作弊码「chara」已生效！全部 24 模块、8 蓝图、智能预测与成就已解锁！", 4.2)
	return true

# 主标题非对称战术按钮几何（0: 开始行动大按钮 / 1: 自由靶场 / 2: 游戏设置 / 3: 退出游戏）
func title_btn(i: int) -> Rect2:
	match i:
		0: return Rect2(74, 342, 368, 68)
		1: return Rect2(74, 424, 178, 56)
		2: return Rect2(74, 492, 178, 56)
		_: return Rect2(328, 564, 114, 38)

func audio_studio_btn() -> Rect2:
	return Rect2(264, 424, 178, 56)

func tech_tree_btn() -> Rect2:
	return Rect2(264, 492, 178, 56)

func tutorial_badge_btn() -> Rect2:
	return Rect2(536, 28, 132, 38)

func newcomer_badge_btn() -> Rect2:
	return Rect2(74, 564, 126, 38)

func cheat_badge_btn() -> Rect2:
	return Rect2(210, 564, 108, 38)

func title_pilot_nav_btn(dir: int) -> Rect2:
	return Rect2(604, 562, 38, 42) if dir < 0 else Rect2(1118, 562, 38, 42)

# 顶部精简三枚玻璃胶囊（配乐 / 仓库 / 成就）
func bgm_badge_btn() -> Rect2:
	return Rect2(680, 28, 222, 38)

func library_button() -> Rect2:
	return Rect2(534, 44, 128, 36) if mode_name == "setup" else Rect2(914, 28, 134, 38)

func profile_badge_btn() -> Rect2:
	return Rect2(1060, 28, 168, 38)

func settings_tab_rect(i: int) -> Rect2:
	return Rect2(160, 144 + i * 74, 208, 62)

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
	Display.chamfer_box(self, r, Color(col, 0.24 if hov else 0.11), Color(col, 0.88 if hov else 0.48), 7.0, 1.3)
	txt(Vector2(r.position.x, r.position.y + r.size.y * 0.65), status.text, 12, col, r.size.x)

func draw_library_button(mp: Vector2) -> void:
	var r := library_button()
	var hov := r.has_point(mp)
	Display.chamfer_box(self, r, Color("1E1634") if hov else Color("16122A", 0.92), Display.GOLD if hov else Color(Display.IRIS, 0.75), 7.0, 1.3)
	txt(r.position + Vector2(0, 24), "📦 试制仓库", 13, Display.TEXT, r.size.x)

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

func diff_rect(lv: int) -> Rect2:
	return Rect2(772 + (lv - 1) * 92, 206, 84, 64)

func start_btn() -> Rect2:
	return Rect2(772, 576, 288, 58)

func lab_btn() -> Rect2:
	return Rect2(1074, 576, 150, 58)

func clear_active() -> void:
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
	Sfx.apply_audio_prefs(profile_data, title_sfx)

func _settings_click(pos: Vector2) -> void:
	# 1. 全局控件（关闭 / 完成 / 试听台快捷入口）与左侧导航栏
	if settings_item_rect("close").has_point(pos) or settings_item_rect("done").has_point(pos):
		settings_open = false
		title_sfx.play("ui")
		return
	if settings_item_rect("studio").has_point(pos):
		audio_studio.open_studio()
		title_sfx.play("ui")
		return
	for ti in SETTINGS_TABS.size():
		if settings_tab_rect(ti).has_point(pos):
			settings_tab = ti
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
			"bgm_muted", "sfx_muted":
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
				settings_open = false
				cheat_input = ""
				cheat_open = true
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
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			settings_open = false
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_settings_click(event.position)
		return
	if mode_name in ["title", "setup"] and not (quit_prompt or cheat_open or profile_open):
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
			audio_studio.open_studio()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
			tech_modal.open_modal()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and library_button().has_point(event.position):
			nl_modal.open_modal("library")
			return
		if mode_name == "title" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and audio_studio_btn().has_point(event.position):
			audio_studio.open_studio()
			return
		if mode_name == "title" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and tech_tree_btn().has_point(event.position):
			tech_modal.open_modal()
			return
	if mode_name == "lab":
		return
	if mode_name == "title":
		if cheat_open:
			if event is InputEventKey and event.pressed and not event.echo:
				if event.keycode == KEY_ESCAPE:
					cheat_open = false
				elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
					activate_cheat_code(cheat_input)
				elif event.keycode == KEY_BACKSPACE:
					if cheat_input.length() > 0:
						cheat_input = cheat_input.substr(0, cheat_input.length() - 1)
				elif event.unicode >= 32 and event.unicode < 127 and cheat_input.length() < 16:
					cheat_input += char(event.unicode)
			elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var mp_c: Vector2 = event.position
				if cheat_dialog_btn(0).has_point(mp_c):
					cheat_open = false
				elif cheat_dialog_btn(1).has_point(mp_c):
					activate_cheat_code(cheat_input)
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
			if title_pilot_nav_btn(-1).has_point(mp):
				selected_char = (selected_char + Roster.CHARACTERS.size() - 1) % Roster.CHARACTERS.size()
				title_sfx.play("ui")
			elif title_pilot_nav_btn(1).has_point(mp):
				selected_char = (selected_char + 1) % Roster.CHARACTERS.size()
				title_sfx.play("ui")
			elif newcomer_badge_btn().has_point(mp):
				toggle_newcomer_mode()
			elif cheat_badge_btn().has_point(mp):
				cheat_open = true
				cheat_input = ""
			elif bgm_badge_btn().has_point(mp):
				_save_audio(Sfx.cycle_bgm())
				title_sfx.play("ui")
				show_toast("♪ 轻柔配乐已切换为「%s」（主界面与战斗均保持轻缓舒缓）" % ("静音" if Sfx.bgm_muted else Sfx.track_label(Sfx.selected_bgm)), 2.4)
			elif profile_badge_btn().has_point(mp):
				profile_data = Profile.load_profile(profile_path)
				profile_open = true
			elif tutorial_badge_btn().has_point(mp):
				launch_tutorial()
			elif title_btn(0).has_point(mp):
				enter_play_flow()
			elif title_btn(1).has_point(mp):
				launch_lab()
			elif title_btn(2).has_point(mp):
				toast_timer = 0.0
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
			KEY_ENTER, KEY_SPACE:
				launch_campaign()
			KEY_ESCAPE:
				show_title()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp := get_global_mouse_position()
		if setup_newcomer_btn().has_point(mp):
			toggle_newcomer_mode()
			return
		if back_title_btn().has_point(mp):
			show_title()
			return
		for i in Roster.CHARACTERS.size():
			if char_rect(i).has_point(mp):
				selected_char = i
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
	var cdata: Dictionary = Roster.CHARACTERS[selected_char]
	var c_acc: Color = cdata.accent
	var c_sec: Color = cdata.secondary
	var mp := get_global_mouse_position()

	# 深空赛博分层画布（随展示机师色调动态呼吸）
	draw_rect(Rect2(0, 0, 1280, 720), Color("050812"))
	draw_circle(Vector2(880, 355), 450.0, Color(c_acc, 0.10))
	draw_circle(Vector2(920, 330), 260.0, Color(c_sec, 0.08))
	draw_circle(Vector2(210, 560), 320.0, Color("1A1032", 0.30))
	Display.diagonal_bg(self, Rect2(0, 0, 1280, 720), 42.0, Color(c_acc, 0.024))
	for s in stars:
		draw_circle(s.p, float(s.r), Color("D7E9FF", float(s.a)))
	# 右侧建筑斜光柱
	for k in 4:
		var ox := 540.0 + k * 170.0 + sin(elapsed * 0.35 + k) * 24.0
		draw_line(Vector2(ox, 0), Vector2(ox - 230.0, 720), Color(c_acc if k % 2 == 0 else Display.IRIS, 0.042), 22.0, true)

	# 右侧交互式二游机师全息展台（角色立绘 + 棱镜光环 + 双轨血甲档案卡 + 左右切换预览）
	var stage_c := Vector2(880, 342)
	var spin := elapsed * 0.32
	draw_arc(stage_c, 212.0, 0, TAU, 72, Color(c_acc, 0.16), 1.4, true)
	draw_arc(stage_c, 180.0, spin, spin + PI * 1.25, 56, Color(c_acc, 0.42), 2.4, true)
	draw_arc(stage_c, 180.0, spin + PI * 1.45, spin + PI * 1.85, 24, Color(c_sec, 0.46), 2.2, true)
	draw_arc(stage_c, 136.0, -spin * 1.3, -spin * 1.3 + PI * 1.15, 44, Color(Display.CYAN, 0.36), 1.6, true)
	# 背景折射光谱
	for rd in [[-0.42, c_acc, 248.0], [0.04, Display.MINT, 276.0], [0.46, Display.IRIS, 240.0]]:
		var ang: float = float(rd[0]) + sin(elapsed * 0.8) * 0.025
		var tip := stage_c + Vector2.from_angle(ang) * float(rd[2])
		draw_line(stage_c, tip, Color(rd[1], 0.11), 16.0, true)
		draw_line(stage_c, tip, Color(rd[1], 0.60), 2.2, true)
	# 全息六边底座与角色展示
	draw_set_transform(stage_c + Vector2(0, 92), 0.0, Vector2(1.0, 0.30))
	draw_circle(Vector2.ZERO, 128.0, Color(c_acc, 0.16))
	draw_arc(Vector2.ZERO, 128.0, 0, TAU, 48, Color(c_acc, 0.72), 2.4, true)
	draw_arc(Vector2.ZERO, 88.0, 0, TAU, 36, Color(Color.WHITE, 0.42), 1.4, true)
	draw_set_transform(Vector2.ZERO)
	Roster.draw_character(self, cdata, stage_c + Vector2(0, 6), 0.0, bool(cdata.get("laser_exclusive", false)), elapsed, 2.55, 0.0, false, Color.WHITE, false)
	for k in 5:
		var a := elapsed * 0.75 + k * TAU / 5.0
		var sp := stage_c + Vector2.from_angle(a) * 164.0
		Display.glow(self, sp, 5.5, c_sec if k % 2 == 0 else c_acc)
		draw_circle(sp, 3.0, Color.WHITE)

	# 展台下方机师双轨档案卡 + 切换箭头
	var pcard := Rect2(654, 524, 452, 114)
	Display.chamfer_box(self, pcard, Color("0A1220", 0.88), Color(c_acc, 0.62), 12.0, 1.4, c_acc)
	Display.pill(self, Rect2(674, 538, 92, 22), Color(c_acc, 0.20), c_acc)
	txt(Vector2(674, 553), String(cdata.role), 11, c_acc, 92)
	txt(Vector2(778, 556), "%s   //   %s" % [cdata.name, cdata.codename], 16, Display.TEXT)
	txt(Vector2(674, 582), "生命 HP %d" % roundi(cdata.max_hp), 12, Color("FF8A9A"))
	Display.segmented_bar(self, Rect2(754, 572, 116, 10), float(cdata.max_hp) / 70.0, Display.RED, Color("160D17"), 6)
	txt(Vector2(886, 582), "自动护甲 %d" % roundi(cdata.max_armor), 12, Display.CYAN)
	Display.segmented_bar(self, Rect2(968, 572, 118, 10), float(cdata.max_armor) / 75.0, Display.CYAN, Color("0A1B29"), 6)
	var wep_tag := "✦ 专属光学激光" if bool(cdata.get("laser_exclusive", false)) else "✦ 星弧突击实弹"
	txt(Vector2(674, 616), "%s   ·   主动技：%s   ·   供电 +%dW" % [wep_tag, cdata.skill_name, int(cdata.bonus_watts)], 12, Display.GOLD)
	for dir in [-1, 1]:
		var nr := title_pilot_nav_btn(dir)
		var nh := nr.has_point(mp)
		Display.chamfer_box(self, nr, Color(c_acc, 0.28 if nh else 0.10), Color(c_acc, 0.88 if nh else 0.42), 7.0, 1.3)
		txt(Vector2(nr.position.x, nr.position.y + 27), "◀" if dir < 0 else "▶", 16, Display.TEXT if nh else c_acc, nr.size.x)

	# 左侧编辑级主标题与指令区
	draw_rect(Rect2(74, 108, 46, 4), Display.MINT)
	draw_rect(Rect2(126, 108, 18, 4), Display.IRIS)
	txt(Vector2(154, 114), "PROJECT ECHO  //  v6.2", 12, Display.MINT)
	txt(Vector2(78, 198), "过载回路", 64, Color(c_acc, 0.22))
	txt(Vector2(74, 194), "过载回路", 64, Display.TEXT)
	txt(Vector2(76, 232), "O V E R L O A D    C I R C U I T", 16, Display.IRIS)
	txt(Vector2(74, 272), "可视化弹道编程  ·  AI 微指令沙盒  ·  肉鸽突围", 15, Color("C2D6EA"))
	var loop_pills := [["① 编排电路", Display.MINT], ["② 回路共振", Display.GOLD], ["③ 护甲博弈", Display.CYAN]]
	for pi in loop_pills.size():
		var pr := Rect2(74 + pi * 124, 292, 114, 24)
		var pcol: Color = loop_pills[pi][1]
		Display.chamfer_box(self, pr, Color(pcol, 0.12), Color(pcol, 0.55), 5.0, 1.0)
		txt(Vector2(pr.position.x, pr.position.y + 16), loop_pills[pi][0], 11, pcol, pr.size.x)

	# 主按钮 0：大号斜切主 CTA「开始行动」
	var need_tut := not bool(profile_data.get("tutorial_done", false))
	var b0 := title_btn(0)
	var h0 := b0.has_point(mp)
	Display.chamfer_box(self, b0, Color("145850") if h0 else Color("0E3436", 0.94), Display.MINT, 14.0, 2.0, Display.MINT)
	Display.diagonal_bg(self, b0.grow(-4), 18.0, Color(Display.MINT, 0.08 if h0 else 0.04))
	txt(Vector2(b0.position.x + 24, b0.position.y + 32), "▶  开始行动", 23, Display.TEXT)
	txt(Vector2(b0.position.x + 26, b0.position.y + 54), "首次行动将进入新兵实战引导关" if need_tut else "选择机师与难度 · 7–12 波肉鸽挑战", 12, Display.MINT)

	# 2×2 赛博机能战术宫格（靶场 / 声画试听 / 游戏设置 / 研发科技树）
	var shards_n := int(profile_data.get("core_shards", 0))
	var tech_n: int = profile_data.get("tech_nodes", []).size()
	var tiles := [
		[title_btn(1), "🎯  自由靶场", "无限制试枪调试", Display.BLUE],
		[audio_studio_btn(), "🎧  声画试听", "热重载音效/角色图", Display.CYAN],
		[title_btn(2), "⚙  游戏设置", "画面/音频/手感/API", Display.MINT],
		[tech_tree_btn(), "🔬  研发科技树", "✦ %d 晶体 · %d/12" % [shards_n, tech_n], Display.IRIS]
	]
	for t in tiles:
		var r: Rect2 = t[0]
		var col: Color = t[3]
		var hov := r.has_point(mp)
		Display.chamfer_box(self, r, Color(col, 0.22 if hov else 0.09), Color(col, 0.92 if hov else 0.45), 9.0, 1.4 if hov else 1.1, col if hov else Color.TRANSPARENT)
		txt(Vector2(r.position.x + 16, r.position.y + 25), t[1], 15, Display.TEXT)
		txt(Vector2(r.position.x + 16, r.position.y + 44), t[2], 11, col if hov else Display.DIM)

	# 左下角极简工具条（切新人 / 口令 / 退出）
	draw_newcomer_button(newcomer_badge_btn(), mp)
	var cb_r := cheat_badge_btn()
	var chov := cb_r.has_point(mp)
	var cheat_on := bool(profile_data.get("cheat_unlocked", false))
	var ccol := Display.MINT if cheat_on else Display.IRIS
	Display.chamfer_box(self, cb_r, Color(ccol, 0.22 if chov else 0.09), Color(ccol, 0.82 if chov else 0.42), 7.0, 1.2)
	txt(Vector2(cb_r.position.x, cb_r.position.y + 24), "🔑 全解锁 ✓" if cheat_on else "🔑 口令", 12, ccol, cb_r.size.x)
	var b3 := title_btn(3)
	var h3 := b3.has_point(mp)
	Display.chamfer_box(self, b3, Color(Display.RED, 0.24 if h3 else 0.07), Color(Display.RED if h3 else Display.DIM, 0.72 if h3 else 0.35), 7.0, 1.2)
	txt(Vector2(b3.position.x, b3.position.y + 24), "✕  退出游戏", 12, Display.RED if h3 else Display.DIM, b3.size.x)

	# 顶部右上极简 4 枚玻璃胶囊（引导关 / 配乐 / 仓库 / 成就）
	var tb := tutorial_badge_btn()
	var thov := tb.has_point(mp)
	Display.chamfer_box(self, tb, Color(Display.CYAN, 0.22 if thov else 0.09), Color(Display.CYAN, 0.85 if thov else 0.44), 7.0, 1.2)
	txt(Vector2(tb.position.x, tb.position.y + 24), "🎓 新兵引导", 13, Display.CYAN, tb.size.x)
	var bgb := bgm_badge_btn()
	var bghov := bgb.has_point(mp)
	var bgcol := Display.DIM if Sfx.bgm_muted else Display.MINT
	Display.chamfer_box(self, bgb, Color(bgcol, 0.18 if bghov else 0.09), Color(bgcol, 0.80 if bghov else 0.44), 7.0, 1.2)
	var bg_name := "♪ 配乐：静音" if Sfx.bgm_muted else ("♪ %s  ▸" % Sfx.track_label(Sfx.selected_bgm))
	txt(Vector2(bgb.position.x, bgb.position.y + 24), bg_name, 13, bgcol, bgb.size.x)
	draw_library_button(mp)
	var pb := profile_badge_btn()
	var phov := pb.has_point(mp)
	var achs_n: int = profile_data.get("achievements", []).size()
	Display.chamfer_box(self, pb, Color(Display.GOLD, 0.22 if phov else 0.10), Color(Display.GOLD, 0.84 if phov else 0.46), 7.0, 1.2)
	txt(Vector2(pb.position.x, pb.position.y + 24), "🏆 成就 %d / %d" % [achs_n, Profile.ACHIEVEMENTS.size()], 13, Display.GOLD, pb.size.x)

	txt(Vector2(74, 678), "Enter 开始行动   ·   F7 科技树   ·   F8 试听台   ·   Esc 退出   ·   键盘直输 chara 全解锁", 12, Color("667B91"))

	if settings_open:
		_draw_settings(mp)
		return
	if toast_timer > 0.0:
		var tw := clampf(font.get_string_size(toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 44.0, 300.0, 740.0)
		var tr := Rect2(640.0 - tw * 0.5, 84.0, tw, 34.0)
		Display.chamfer_box(self, tr, Color("0A1B2A", 0.96), Color(Display.GOLD, 0.88), 8.0, 1.4)
		txt(Vector2(tr.position.x, tr.position.y + 22), toast_text, 13, Display.GOLD, tr.size.x)
	if cheat_open:
		_draw_cheat_dialog(mp)
	if profile_open:
		_draw_profile_dialog(mp)
	if quit_prompt:
		_draw_quit_dialog(mp)

func _draw_cheat_dialog(mp: Vector2) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("04070F", 0.84))
	var cdlg := Rect2(416, 224, 448, 260)
	Display.chamfer_box(self, cdlg, Display.PANEL, Color(Display.IRIS, 0.82), 14.0, 1.8, Display.IRIS)
	txt(Vector2(cdlg.position.x, 272), "🔑  输入开发口令 / 作弊码", 22, Display.IRIS, cdlg.size.x)
	txt(Vector2(cdlg.position.x, 304), "输入 chara 并回车，立即解锁全部 24 模块、蓝图与智能预测", 13, Display.DIM, cdlg.size.x)
	var ibox := Rect2(462, 330, 356, 46)
	Display.chamfer_box(self, ibox, Display.FIELD, Display.MINT, 8.0, 1.5)
	var caret := "_" if int(elapsed * 2.5) % 2 == 0 else ""
	txt(Vector2(ibox.position.x + 16, ibox.position.y + 30), (cheat_input + caret) if cheat_input != "" else ("请直接键盘输入 chara" + caret), 16, Display.TEXT if cheat_input != "" else Display.DIM)
	var c_lbls := [["取消  (Esc)", Display.DIM, false], ["确认激活  (Enter)", Display.MINT, true]]
	for ci in 2:
		var r_c := cheat_dialog_btn(ci)
		var h_c := r_c.has_point(mp)
		var cc: Color = c_lbls[ci][1]
		var pr_c: bool = c_lbls[ci][2]
		Display.chamfer_box(self, r_c, cc if (pr_c and h_c) else Color(cc, 0.22 if h_c else 0.10), cc, 8.0, 1.4)
		txt(Vector2(r_c.position.x, r_c.position.y + 27), c_lbls[ci][0], 14, Display.BASE if (pr_c and h_c) else (cc if h_c else Display.TEXT), r_c.size.x)

func _draw_profile_dialog(mp: Vector2) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("04070F", 0.86))
	var pcard := Rect2(226, 68, 828, 578)
	Display.chamfer_box(self, pcard, Display.PANEL, Color(Display.GOLD, 0.78), 16.0, 1.8, Display.GOLD)
	txt(Vector2(pcard.position.x, 108), "指挥官生涯战绩  &  战术成就", 23, Display.GOLD, pcard.size.x)
	var unl_n: int = profile_data.get("unlocked_modules", []).size()
	var kpis := [
		["行动 / 通关", "%d / %d" % [int(profile_data.get("runs", 0)), int(profile_data.get("victories", 0))]],
		["模块图鉴解锁", "%d / %d%s" % [unl_n, Circuit.all_modules().size(), " ✓" if Profile.is_predict_unlocked(profile_data) else ""]],
		["最高实战 DPS", "%.1f /s" % float(profile_data.get("best_dps", 0.0))],
		["击破 / 最佳评级", "%d · %s" % [int(profile_data.get("total_kills", 0)), String(profile_data.get("best_grade", "-")) if String(profile_data.get("best_grade", "")) != "" else "-"]]
	]
	for k in 4:
		var tile := Rect2(256 + k * 194, 124, 182, 58)
		Display.chamfer_box(self, tile, Display.FIELD, Display.GRID, 8.0, 1.0)
		txt(Vector2(tile.position.x, tile.position.y + 21), kpis[k][0], 11, Display.DIM, tile.size.x)
		txt(Vector2(tile.position.x, tile.position.y + 44), kpis[k][1], 15, Display.TEXT, tile.size.x)
	var unlocked: Array = profile_data.get("achievements", [])
	for ai in Profile.ACHIEVEMENTS.size():
		var ach: Dictionary = Profile.ACHIEVEMENTS[ai]
		var ok: bool = String(ach.id) in unlocked
		var ar := Rect2(256 + (ai % 2) * 388, 196 + (ai / 2) * 58, 378, 50)
		var acol := Display.GOLD if ok else Display.BORDER
		Display.chamfer_box(self, ar, Color(Display.GOLD, 0.12) if ok else Display.FIELD, acol, 7.0, 1.3 if ok else 1.0)
		txt(Vector2(ar.position.x + 12, ar.position.y + 21), ("★ " if ok else "○ ") + String(ach.name), 13, Display.GOLD if ok else Display.DIM)
		txt(Vector2(ar.position.x + 12, ar.position.y + 40), String(ach.desc), 11, Display.TEXT if ok else Color("6B7E92"))
	var perk_lines: Array = Profile.perk_summary_lines(profile_data)
	var pk_bar := Rect2(256, 498, 766, 54)
	Display.chamfer_box(self, pk_bar, Color("0D1A28"), Color(Display.MINT, 0.55), 8.0, 1.1)
	txt(Vector2(pk_bar.position.x + 12, pk_bar.position.y + 20), "已激活局外成就加成：", 12, Display.MINT)
	var pk_txt := "   ｜   ".join(perk_lines) if not perk_lines.is_empty() else "达成「初破主脑 / 黑市常客 / 深渊征服者」可解锁隐藏蓝图、开局 +15G 与永久 +1W 供电！"
	txt(Vector2(pk_bar.position.x + 12, pk_bar.position.y + 41), pk_txt, 11, Display.GOLD if not perk_lines.is_empty() else Display.DIM)
	var cb := profile_close_btn()
	var chov := cb.has_point(mp)
	Display.chamfer_box(self, cb, Display.MINT if chov else Color(Display.MINT, 0.16), Display.MINT, 8.0, 1.4)
	txt(Vector2(cb.position.x, cb.position.y + 26), "关闭  (Esc)", 14, Display.BASE if chov else Display.MINT, cb.size.x)

func _draw_quit_dialog(mp: Vector2) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("04070F", 0.82))
	var dlg := Rect2(400, 240, 480, 256)
	Display.chamfer_box(self, dlg, Display.PANEL, Color(Display.RED, 0.78), 14.0, 1.8, Display.RED)
	txt(Vector2(dlg.position.x, 304), "确认退出游戏？", 26, Display.TEXT, dlg.size.x)
	txt(Vector2(dlg.position.x, 348), "点击「确认退出」或按 Enter 关闭程序，按 Esc 取消。", 14, Display.DIM, dlg.size.x)
	var q_labels := [["取消  (Esc)", Display.MINT, false], ["确认退出", Display.RED, true]]
	for i in 2:
		var r := quit_dialog_btn(i)
		var hov := r.has_point(mp)
		var col: Color = q_labels[i][1]
		var danger: bool = q_labels[i][2]
		Display.chamfer_box(self, r, col if (danger and hov) else Color(col, 0.22 if hov else 0.10), col, 8.0, 1.5)
		txt(Vector2(r.position.x, r.position.y + 29), q_labels[i][0], 15, Display.BASE if (danger and hov) else (col if hov else Display.TEXT), r.size.x)

# ============ 全新左导航式设置控制台（Gemini 视觉重构） ============

func _settings_btn(id: String, caption: String, accent: Color, mp: Vector2, primary := false) -> void:
	var r := settings_item_rect(id)
	var hover := r.has_point(mp)
	var fill := accent if (primary and hover) else Color(accent, 0.28 if (hover or primary) else 0.10)
	Display.chamfer_box(self, r, fill, accent if (hover or primary) else Color(accent, 0.48), 8.0, 1.3)
	txt(Vector2(r.position.x, r.get_center().y + 6), caption, 15, Display.BASE if (primary and hover) else (Display.TEXT if primary else accent), r.size.x)

func _settings_card(id: String, title: String, desc: String, value: String, accent: Color, mp: Vector2, switch_state := -1) -> void:
	var r := settings_item_rect(id)
	var hover := r.has_point(mp)
	var subdued: bool = id == "blast_shake_enabled" and not profile_data.shake_enabled
	var fill := Color(accent, 0.14) if hover else Color("0C1625", 0.96)
	var bd := Color(accent, 0.82) if hover else Color(accent, 0.28)
	Display.chamfer_box(self, r, fill, bd, 10.0, 1.4 if hover else 1.1, accent if hover else Color.TRANSPARENT)
	var cy := r.get_center().y
	if desc != "":
		txt(Vector2(r.position.x + 20, cy - 4), title, 16, Display.DIM if subdued else Display.TEXT)
		txt(Vector2(r.position.x + 20, cy + 19), desc, 12, Color("7B91A8") if subdued else Display.DIM)
	else:
		txt(Vector2(r.position.x + 20, cy + 6), title, 16, Display.DIM if subdued else Display.TEXT)
	var right := r.end.x - 20
	if switch_state >= 0:
		var on := switch_state == 1
		var tint := accent if on else Display.DIM
		Display.pill(self, Rect2(right - 46, cy - 12, 46, 24), Color(tint, 0.26 if on else 0.10), Color(tint, 0.85))
		draw_circle(Vector2(right - 12 if on else right - 34, cy), 7.5, tint if on else Color("7A8EA4"))
		right -= 58
	else:
		var tag_w := clampf(font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.0, 88.0, 220.0)
		var tag_r := Rect2(right - tag_w, cy - 15, tag_w, 30)
		Display.chamfer_box(self, tag_r, Color(accent, 0.18 if hover else 0.10), Color(accent, 0.72), 7.0, 1.2)
		txt(Vector2(tag_r.position.x, cy + 5), value, 13, accent, tag_r.size.x)
		return
	draw_string(font, Vector2(right - 180, cy + 5), value, HORIZONTAL_ALIGNMENT_RIGHT, 180, 13, accent if switch_state == 1 else Display.DIM)

func _settings_wave_volume(bus: String, label: String, mp: Vector2) -> void:
	var minus := bus + "_minus"
	var plus := bus + "_plus"
	var rm := settings_item_rect(minus)
	var cy := rm.get_center().y
	var steps := roundi(float(profile_data[bus + "_volume"]) * 5.0)
	var muted_bus := bool(profile_data[bus + "_muted"])
	var col := Display.DIM if muted_bus else Display.MINT
	var row_r := Rect2(424, rm.position.y - 6, 684, 50)
	Display.chamfer_box(self, row_r, Color("0A1320", 0.92), Color(col, 0.24), 8.0, 1.0)
	txt(Vector2(444, cy + 5), label, 14, Display.TEXT)
	txt(Vector2(548, cy + 5), "已静音" if muted_bus else "%d%%" % (steps * 20), 14, col)
	_settings_btn(minus, "−", Display.DIM if steps == 1 else Display.MINT, mp)
	_settings_btn(plus, "+", Display.DIM if steps == 5 else Display.MINT, mp)
	for i in 5:
		var bh := 12.0 + float(i) * 4.0
		var cell := Rect2(792 + 40 * i, cy + 12.0 - bh, 32, bh)
		var active := i < steps
		var hov := Rect2(792 + 40 * i, cy - 15, 32, 30).has_point(mp)
		Display.chamfer_box(self, cell, col if active else (Color(col, 0.30) if hov else Color("162436")), Color(col, 0.85) if (active or hov) else Color.TRANSPARENT, 3.0, 1.0)

func _draw_settings(mp: Vector2) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("030711", 0.91))
	Display.chamfer_box(self, SETTINGS_CARD, Color("08101D", 0.98), Color(Display.CYAN, 0.62), 16.0, 1.8, Display.CYAN)
	Display.diagonal_bg(self, Rect2(SETTINGS_CARD.position, Vector2(SETTINGS_CARD.size.x, 56)), 24.0, Color(Display.CYAN, 0.03))
	txt(Vector2(154, 98), "⚙  系统与游戏设置", 23, Display.TEXT)
	txt(Vector2(382, 97), "SYSTEM CONSOLE   //   12 项跨模式自动存盘", 12, Display.CYAN)
	_settings_btn("close", "✕", Display.DIM, mp)

	# 左侧竖向导航栏
	Display.chamfer_box(self, SETTINGS_NAV_RECT, Color("0B1422", 0.96), Color(Display.GRID, 0.90), 12.0, 1.1)
	for ti in SETTINGS_TABS.size():
		var tab: Dictionary = SETTINGS_TABS[ti]
		var tr := settings_tab_rect(ti)
		var sel := ti == settings_tab
		var hov := tr.has_point(mp)
		var col: Color = tab.color
		Display.chamfer_box(self, tr, Color(col, 0.24 if sel else (0.11 if hov else 0.03)), Color(col, 0.92 if sel else (0.45 if hov else 0.16)), 9.0, 1.5 if sel else 1.0, col if sel else Color.TRANSPARENT)
		txt(Vector2(tr.position.x + 16, tr.position.y + 26), "%s  %s" % [tab.code, tab.title], 15, Display.TEXT if sel else (col if hov else Color("B6C9DC")))
		txt(Vector2(tr.position.x + 16, tr.position.y + 47), String(tab.sub), 11, col if sel else Display.DIM)
	_settings_btn("studio", "🎧  声画联动试听台", Display.CYAN, mp, false)

	# 右侧宽敞配置舞台
	var active_tab: Dictionary = SETTINGS_TABS[settings_tab]
	var tcol: Color = active_tab.color
	Display.chamfer_box(self, SETTINGS_STAGE_RECT, Color("0A1220", 0.94), Color(tcol, 0.36), 12.0, 1.2)
	var p := profile_data

	if settings_tab == 0:
		var tier: Dictionary = SandboxBudget.TIERS[int(p.perf_tier)]
		_settings_card("fullscreen", "显示模式", "切换全屏沉浸模式或 1280×720 标准窗口", "全屏模式" if p.fullscreen else "窗口模式", Display.CYAN, mp)
		_settings_card("perf_tier", "沙盒性能预算档位", "决定同屏最大激光分支、弹幕上限与高特效开关（点击轮换）", "%s · %s" % [tier.name, tier.desc], Display.CYAN, mp)
		# 在性能卡底部绘制 3 档视觉指示条
		var pr := settings_item_rect("perf_tier")
		for k in 3:
			var seg := Rect2(pr.position.x + 20 + k * 96, pr.end.y - 16, 86, 6)
			draw_rect(seg, Display.CYAN if k <= int(p.perf_tier) else Color("1A2A3B"))
		_settings_card("show_telemetry", "沙盒性能遥测 HUD (F3)", "战斗与靶场右上角显示帧耗时、弹丸/分支负载与熔断状态", "开启" if p.show_telemetry else "关闭", Display.CYAN, mp, int(p.show_telemetry))

	elif settings_tab == 1:
		# 配乐大卡 + 迷你实时声波可视化
		var track: Dictionary = Sfx.BGM_TRACKS[Sfx.track_index()]
		var tcard := Rect2(424, 148, 684, 96)
		Display.chamfer_box(self, tcard, Color("0C1826", 0.96), Color(Display.MINT, 0.45), 10.0, 1.3, Display.MINT)
		txt(Vector2(444, 178), "轻柔配乐曲目", 16, Display.TEXT)
		txt(Vector2(444, 202), "主界面、战斗与安全屋均保持舒缓柔和流动", 12, Display.DIM)
		# 迷你动画均衡器
		for bi in 10:
			var bh := 4.0 if p.bgm_muted else (6.0 + absf(sin(elapsed * 4.5 + bi * 0.7)) * 16.0)
			draw_rect(Rect2(444 + bi * 9, 232 - bh, 5, bh), Display.DIM if p.bgm_muted else Display.MINT)
		_settings_btn("track_prev", "◀", Display.MINT, mp)
		txt(Vector2(786, 184), track.name, 16, Display.MINT, 262)
		txt(Vector2(786, 206), track.desc, 11, Display.DIM, 262)
		_settings_btn("track_next", "▶", Display.MINT, mp)
		_settings_card("bgm_muted", "背景音乐开关", "", "静音" if p.bgm_muted else "开启", Display.MINT, mp, int(not p.bgm_muted))
		_settings_wave_volume("bgm", "配乐音量", mp)
		_settings_card("sfx_muted", "程序化 / 自定义打击音效", "", "静音" if p.sfx_muted else "开启", Display.MINT, mp, int(not p.sfx_muted))
		_settings_wave_volume("sfx", "音效音量", mp)

	elif settings_tab == 2:
		_settings_card("show_aim_guide", "战术瞄准引导线", "在实战与靶场中显示角色至准星的辅助瞄准虚线", "开启" if p.show_aim_guide else "关闭", Display.BLUE, mp, int(p.show_aim_guide))
		_settings_card("shake_enabled", "总震屏与击破顿帧", "关闭后彻底取消受击/击破镜头震动与打击微顿帧", "开启" if p.shake_enabled else "关闭", Display.BLUE, mp, int(p.shake_enabled))
		var b_desc := "柔化爆炸连爆抖动；关闭后仅保留普通命中反馈" if p.shake_enabled else "当前受「总震屏」关闭影响，已自动停震"
		_settings_card("blast_shake_enabled", "爆炸范围抖动", b_desc, "开启" if p.blast_shake_enabled else "关闭", Display.BLUE if p.shake_enabled else Display.DIM, mp, int(p.blast_shake_enabled))
		_settings_card("guide_enabled", "正式局操作提示条", "新手引导关使用专属步进引导，此开关仅控制正式战役提示条", "开启" if p.guide_enabled else "仅新手关", Display.BLUE, mp, int(p.guide_enabled))

	else:
		var status: Dictionary = nl_modal.api_status
		_settings_card("api", "外接 AI 审核 API 配置", "接入 OpenAI 兼容接口后可审核并合成模板以外的新奇弹道", String(status.text).replace("API ", ""), status.color, mp)
		_settings_card("newcomer", "新人体验档一键切换", "临时切换至 9 芯片初始档案体验新手流程，原档自动备份随时还原", _newcomer_status().text, Display.IRIS, mp)
		_settings_card("cheat", "开发口令 / 作弊码", "输入 chara 一键解锁全部 24 模块、传说蓝图、成就与智能预测", "✓ 已全解锁" if p.cheat_unlocked else "输入口令", Display.IRIS, mp)
		_settings_card("reset", "恢复默认设置", "仅重置以上 12 项系统设置，战绩、成就、模块与自制仓库 100% 保留", "重置 12 项", Display.GOLD, mp)

	# 底部状态条与完成返回按钮
	if toast_timer > 0.0:
		txt(Vector2(154, 632), toast_text, 13, Display.GOLD, 740)
	else:
		txt(Vector2(154, 632), "✓ 所有设置即时生效并自动写入本机档案   ·   Esc 返回主标题", 13, Display.MINT)
	_settings_btn("done", "✓  完成返回 (Esc)", Display.MINT, mp, true)

func draw_setup_screen() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Display.BASE)
	var cdata: Dictionary = Roster.CHARACTERS[selected_char]
	var ddata: Dictionary = Roster.DIFFICULTIES[selected_diff - 1]
	draw_circle(Vector2(360, 340), 340.0, Color(cdata.accent, 0.07))
	draw_circle(Vector2(980, 380), 300.0, Color(ddata.color, 0.07))
	Display.diagonal_bg(self, Rect2(0, 0, 1280, 720), 48.0, Color(cdata.accent, 0.02))
	# 顶部标题区
	draw_rect(Rect2(0, 0, 1280, 122), Color("09101C", 0.95))
	draw_line(Vector2(0, 122), Vector2(1280, 122), Color(cdata.accent, 0.42), 1.5)
	for i in 3:
		var x := 56 + i * 14
		draw_line(Vector2(x, 82), Vector2(x + 12, 34), Display.MINT if i < 2 else Display.CYAN, 7.0, true)
	txt(Vector2(114, 66), "出击整备  //  MISSION SETUP", 24, Display.TEXT)
	txt(Vector2(116, 98), "红血靠模块回复 · 青色护甲脱战 3.5 秒自动回满 · 组装子弹电路激发回路共振！", 14, Display.DIM)
	var unl_cnt: int = profile_data.get("unlocked_modules", Circuit.STARTER_UNLOCKED).size()
	var mpill := Rect2(812, 44, 248, 36)
	Display.chamfer_box(self, mpill, Color("0F1D2C"), Color(Display.GOLD if unl_cnt >= 24 else Display.CYAN, 0.65), 7.0, 1.2)
	txt(Vector2(mpill.position.x, mpill.position.y + 23), "模块图鉴 %d / %d%s" % [unl_cnt, Circuit.all_modules().size(), " · 智能预测已开" if Profile.is_predict_unlocked(profile_data) else " · 14解锁预测"], 12, Display.GOLD if unl_cnt >= 24 else Display.CYAN, mpill.size.x)
	var mp := get_global_mouse_position()
	draw_newcomer_button(setup_newcomer_btn(), mp)
	draw_library_button(mp)
	var bt := back_title_btn()
	var bh := bt.has_point(mp)
	Display.chamfer_box(self, bt, Color("1A2A3B") if bh else Display.PANEL, Display.MINT if bh else Display.BORDER, 8.0, 1.2)
	txt(Vector2(bt.position.x, bt.position.y + 24), "←  返回标题", 14, Display.MINT if bh else Display.TEXT, bt.size.x)

	# 左侧：角色选择（全面接入双轨红血 + 自动护甲可视化条！）
	draw_rect(Rect2(56, 166, 4, 22), Display.MINT)
	txt(Vector2(70, 184), "选择出战机师", 20, Display.TEXT)
	txt(Vector2(214, 184), "（生命 HP + 脱战自动回甲 SHIELD 双轨体制）", 13, Display.DIM)
	for i in Roster.CHARACTERS.size():
		var ch: Dictionary = Roster.CHARACTERS[i]
		var r := char_rect(i)
		var sel := (i == selected_char)
		var hov := r.has_point(mp)
		var col: Color = ch.accent
		Display.chamfer_box(self, r, Color("101D2D") if (sel or hov) else Color("0A1220", 0.96), col if sel else (Color(col, 0.55) if hov else Display.BORDER), 12.0, 2.0 if sel else 1.2, col if sel else Color.TRANSPARENT)
		var stage := Rect2(r.position.x + 14, r.position.y + 14, r.size.x - 28, 120)
		Display.chamfer_box(self, stage, Display.FIELD, Color(col, 0.30), 8.0, 1.0)
		draw_circle(stage.get_center() + Vector2(0, 6), 50.0, Color(col, 0.11))
		Roster.draw_character(self, ch, stage.get_center() + Vector2(6, 6), 0.0, int(ch.default_gun) == 1, elapsed + i * 0.7, 1.56, 0.0, false, Color.WHITE, false)
		Display.pill(self, Rect2(stage.position.x + 8, stage.position.y + 8, 76, 20), Color(col, 0.18), col)
		txt(Vector2(stage.position.x + 8, stage.position.y + 22), ch.role, 11, col, 76)
		txt(Vector2(r.position.x + 16, r.position.y + 158), ch.name, 18, Display.TEXT)
		txt(Vector2(r.position.x + 16, r.position.y + 180), "生命 %d" % roundi(ch.max_hp), 12, Color("FF8A9A"))
		Display.segmented_bar(self, Rect2(r.position.x + 68, r.position.y + 171, 128, 8), float(ch.max_hp) / 65.0, Display.RED, Color("180E16"), 5)
		txt(Vector2(r.position.x + 16, r.position.y + 200), "护甲 %d" % roundi(ch.max_armor), 12, Display.CYAN)
		Display.segmented_bar(self, Rect2(r.position.x + 68, r.position.y + 191, 128, 8), float(ch.max_armor) / 70.0, Display.CYAN, Color("0A1B29"), 5)
		txt(Vector2(r.position.x + 16, r.position.y + 224), "移速 %d · +%dW · %s" % [roundi(ch.move_speed), int(ch.bonus_watts), "专属激光" if bool(ch.get("laser_exclusive", false)) else "星弧实弹"], 12, Display.CYAN if bool(ch.get("laser_exclusive", false)) else Display.DIM)
		txt(Vector2(r.position.x + 16, r.position.y + 246), "自带：" + "/".join(ch.get("starter_gun_parts", [])) + " · 技:" + String(ch.skill_name), 11, Display.GOLD)
		if sel:
			Display.chamfer_box(self, Rect2(r.end.x - 68, r.end.y - 28, 56, 20), Color(col, 0.24), col, 5.0, 1.1)
			txt(Vector2(r.end.x - 68, r.end.y - 14), "已选定", 11, col, 56)

	var bio := Rect2(56, 512, 674, 122)
	Display.chamfer_box(self, bio, Color("0B1422", 0.96), Color(cdata.accent, 0.42), 12.0, 1.3, cdata.accent)
	txt(Vector2(76, 542), "%s   /   %s" % [cdata.name, cdata.codename], 18, cdata.accent)
	txt(Vector2(76, 568), cdata.desc, 13, Display.TEXT)
	draw_string(font, Vector2(76, 594), "[E / 右键] 4段充能「%s」（自然满充 %.1fs · 击破+1格）：%s" % [String(cdata.skill_name), float(cdata.skill_cd), String(cdata.skill_desc)], HORIZONTAL_ALIGNMENT_LEFT, bio.size.x - 36.0, 12, Display.CYAN)
	txt(Vector2(76, 618), "规则：当前难度共 %d 回合，每 3 波后进黑市安全屋，游戏中按 I 或点击左上角随时查属性。" % int(ddata.max_waves), 12, Display.DIM)

	# 右侧：难度选择 1–5
	draw_rect(Rect2(772, 166, 4, 22), ddata.color)
	txt(Vector2(786, 184), "选择挑战难度（1 — 5）", 20, Display.TEXT)
	for lv in range(1, 6):
		var df: Dictionary = Roster.DIFFICULTIES[lv - 1]
		var r := diff_rect(lv)
		var sel := (lv == selected_diff)
		var hov := r.has_point(mp)
		var col: Color = df.color
		Display.chamfer_box(self, r, Color(col, 0.24) if sel else (Color("152333") if hov else Color("0A1220")), col if sel else Display.BORDER, 8.0, 1.8 if sel else 1.0, col if sel else Color.TRANSPARENT)
		txt(Vector2(r.position.x, r.position.y + 25), "难度 %d" % lv, 15, col if sel else Display.TEXT, r.size.x)
		txt(Vector2(r.position.x, r.position.y + 44), df.tag, 11, Display.TEXT if sel else Display.DIM, r.size.x)

	var dcard := Rect2(772, 286, 452, 272)
	Display.chamfer_box(self, dcard, Color("0B1422", 0.96), Color(ddata.color, 0.58), 12.0, 1.4, ddata.color)
	txt(Vector2(794, 322), ddata.name, 21, ddata.color)
	Display.chamfer_box(self, Rect2(1118, 299, 86, 26), Color(ddata.color, 0.18), ddata.color, 6.0, 1.1)
	txt(Vector2(1118, 317), ddata.tag, 12, ddata.color, 86)
	draw_line(Vector2(794, 340), Vector2(1204, 340), Display.GRID, 1.0)
	txt(Vector2(794, 368), "▲  正向提升（我方增益与补给）", 14, Display.MINT)
	var py := 394
	for p_item in ddata.pros:
		txt(Vector2(806, py), "+  " + p_item, 14, Display.TEXT)
		py += 24
	txt(Vector2(794, 474), "▼  负面提升（敌方强化与压力）", 14, Display.RED)
	var cy := 500
	for c_item in ddata.cons:
		txt(Vector2(806, cy), "−  " + c_item, 14, Color("FFB3BE"))
		cy += 24

	var sb := start_btn()
	var sh := sb.has_point(mp)
	Display.chamfer_box(self, sb, Display.MINT if sh else Color("145850"), Display.MINT, 12.0, 1.8, Display.MINT)
	txt(Vector2(sb.position.x, sb.position.y + 36), "▶  开始 %d 回合挑战" % int(ddata.max_waves), 19, Display.BASE if sh else Display.TEXT, sb.size.x)
	var lb := lab_btn()
	var lh := lb.has_point(mp)
	Display.chamfer_box(self, lb, Color("1A2D40") if lh else Color("0B1422"), Display.BLUE if lh else Display.BORDER, 10.0, 1.2)
	txt(Vector2(lb.position.x, lb.position.y + 35), "自由训练靶场", 15, Display.BLUE if lh else Display.TEXT, lb.size.x)
	txt(Vector2(56, 684), "快捷键：A / D 切角色   ·   1–5 切难度   ·   Enter 立即出击   ·   Esc 返回标题", 13, Display.DIM)
	if toast_timer > 0.0:
		var tw := clampf(font.get_string_size(toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 44.0, 300.0, 780.0)
		var tr := Rect2(640.0 - tw * 0.5, 128.0, tw, 34.0)
		Display.chamfer_box(self, tr, Color("0A1B2A", 0.96), Color(Display.GOLD, 0.85), 8.0, 1.3)
		txt(Vector2(tr.position.x, tr.position.y + 22), toast_text, 13, Display.GOLD, tr.size.x)

func draw_lab_overlay() -> void:
	if mode_name != "lab" or not lab_menu:
		return
	menu_draw.draw_rect(Rect2(0, 0, 1280, 720), Color("040810", 0.80))
	var card := Rect2(424, 200, 432, 276)
	Display.chamfer_box(menu_draw, card, Display.PANEL, Color(Display.MINT, 0.72), 14.0, 1.8, Display.MINT)
	menu_draw.draw_string(font, Vector2(card.position.x, 248), "训练靶场设置  /  已暂停", HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 22, Display.MINT)
	var is_fs := bool(profile_data.fullscreen)
	var opts := [["继续测试  (Esc)", Display.MINT, true], ["显示模式： " + ("全屏" if is_fs else "窗口"), Display.BLUE, false], ["返回主标题界面", Display.RED, false]]
	var mp := get_global_mouse_position()
	for i in opts.size():
		var r := lab_menu_btn(i)
		var hov := r.has_point(mp)
		var col: Color = opts[i][1]
		var primary: bool = opts[i][2]
		Display.chamfer_box(menu_draw, r, col if (primary and hov) else Color(col, 0.22 if hov else 0.10), col, 8.0, 1.4)
		menu_draw.draw_string(font, Vector2(r.position.x, r.position.y + 28), opts[i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, Display.BASE if (primary and hov) else (col if hov else Display.TEXT))

func _draw() -> void:
	if mode_name == "title":
		draw_title_screen()
	elif mode_name == "setup":
		draw_setup_screen()
