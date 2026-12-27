extends Node2D

const Display = preload("res://scripts/instruments.gd")
const Roster = preload("res://scripts/roster.gd")
const Profile = preload("res://scripts/profile.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Circuit = preload("res://scripts/circuit.gd")
const ArenaScript = preload("res://scripts/arena.gd")
const LabScene = preload("res://scenes/lab.tscn")
const ForgeModal = preload("res://scripts/forge_modal.gd")
var nl_modal: CanvasLayer

var font := SystemFont.new()
var elapsed := 0.0
var selected_char := 0
var selected_diff := 1 # 1..5
var active_mode: Node = null
var mode_name := "title" # title / setup / campaign / lab
var quit_prompt := false
var profile_open := false
var cheat_open := false
var cheat_input := ""
var secret_buffer := ""
var toast_text := ""
var toast_timer := 0.0
var profile_data := {}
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
	profile_data = Profile.load_profile()
	Sfx.selected_bgm = String(profile_data.get("bgm_track", "starlight"))
	title_sfx = Sfx.new()
	add_child(title_sfx)
	title_sfx.set_bgm("title")
	for _i in 64:
		stars.append({
			"p": Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)),
			"s": rng.randf_range(12.0, 44.0),
			"r": rng.randf_range(0.9, 2.5),
			"a": rng.randf_range(0.18, 0.75)
		})

func show_toast(msg: String, dur := 3.2) -> void:
	toast_text = msg
	toast_timer = dur

func activate_cheat_code(code: String) -> bool:
	if code.strip_edges().to_lower() != Profile.CHEAT_CODE:
		if is_instance_valid(title_sfx):
			title_sfx.play("deny")
		show_toast("口令无效：请输入作弊码 chara 以解锁全部内容。", 2.4)
		return false
	profile_data = Profile.activate_cheat_chara()
	cheat_open = false
	cheat_input = ""
	if is_instance_valid(title_sfx):
		title_sfx.play("victory")
	show_toast("★ 作弊码「chara」已生效！全部 24 模块、8 蓝图、智能预测与成就已解锁！", 4.2)
	return true

func title_btn(i: int) -> Rect2:
	return Rect2(94, 412 + i * 68, 286, 52)

func quit_dialog_btn(i: int) -> Rect2:
	return Rect2(442 + i * 208, 412, 188, 46)

func profile_badge_btn() -> Rect2:
	return Rect2(1038, 38, 192, 38)

func tutorial_badge_btn() -> Rect2:
	return Rect2(884, 38, 142, 38)

func bgm_badge_btn() -> Rect2:
	return Rect2(642, 38, 230, 38)

func cheat_badge_btn() -> Rect2:
	return Rect2(526, 38, 104, 38)

func library_button() -> Rect2:
	return Rect2(534, 44, 128, 36) if mode_name == "setup" else Rect2(246, 38, 132, 38)

func draw_library_button(mp: Vector2) -> void:
	var r := library_button()
	Display.pill(self, r, Color("1E1632"), Display.GOLD if r.has_point(mp) else Display.IRIS)
	txt(r.position + Vector2(0, 24), "📦 试制仓库", 14, Display.TEXT, r.size.x)

func newcomer_badge_btn() -> Rect2:
	return Rect2(390, 38, 126, 38)

func setup_newcomer_btn() -> Rect2:
	return Rect2(674, 44, 126, 36)

func toggle_newcomer_mode() -> void:
	profile_data = Profile.load_profile()
	if Profile.has_veteran_backup():
		var res: Dictionary = Profile.restore_veteran_backup()
		profile_data = res.profile
		if is_instance_valid(title_sfx):
			title_sfx.play("victory")
		show_toast("↩ 已恢复原档（%d/%d 模块 · %d 项成就）！" % [profile_data.get("unlocked_modules", []).size(), Circuit.all_modules().size(), profile_data.get("achievements", []).size()], 3.6)
	elif Profile.is_newcomer_state(profile_data):
		if is_instance_valid(title_sfx):
			title_sfx.play("ui")
		show_toast("✦ 当前已是全新新人档（9 枚入门芯片），点「开始行动」将直接体验新兵实战引导！", 3.4)
	else:
		profile_data = Profile.switch_to_newcomer()
		if is_instance_valid(title_sfx):
			title_sfx.play("ui")
		show_toast("✦ 已切换至新人体验档（原档已自动备份）！现仅 9 枚入门芯片，随时可再点「↩ 恢复原档」还原。", 4.2)
	queue_redraw()

func draw_newcomer_button(r: Rect2, mp: Vector2) -> void:
	var hov := r.has_point(mp)
	var has_bak: bool = Profile.has_veteran_backup()
	var is_new: bool = not has_bak and Profile.is_newcomer_state(profile_data)
	var col: Color = Display.GOLD if has_bak else (Display.MINT if is_new else Color("7BE89A"))
	var label: String = "↩ 恢复原档" if has_bak else ("✦ 已是新人" if is_new else "✦ 切到新人")
	Display.rounded_box(self, r, Color(col, 0.24 if hov else 0.12), Color(col, 0.86 if hov else 0.52), 9, 1.35)
	txt(Vector2(r.position.x, r.position.y + r.size.y * 0.66), label, 12, col, r.size.x)

func cheat_dialog_btn(i: int) -> Rect2:
	return Rect2(452 + i * 198, 416, 178, 42)

func profile_close_btn() -> Rect2:
	return Rect2(546, 566, 188, 40)

func lab_menu_btn(i: int) -> Rect2:
	return Rect2(468, 276 + i * 58, 344, 46)

func back_title_btn() -> Rect2:
	return Rect2(1078, 44, 146, 36)

func char_rect(i: int) -> Rect2:
	return Rect2(56 + i * 230, 214, 214, 274)

func diff_rect(level: int) -> Rect2:
	return Rect2(772 + (level - 1) * 92, 214, 82, 54)

func start_btn() -> Rect2:
	return Rect2(772, 578, 286, 56)

func lab_btn() -> Rect2:
	return Rect2(1072, 578, 152, 56)

func launch_campaign() -> void:
	if is_instance_valid(title_sfx):
		title_sfx.set_bgm("")
	clear_active()
	var arena := Node2D.new()
	arena.set_script(ArenaScript)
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
	add_child(arena)
	arena.setup_tutorial()
	arena.tutorial_completed.connect(func():
		profile_data = Profile.load_profile()
		show_setup()
	)
	arena.return_to_setup.connect(show_setup)
	arena.return_to_title.connect(show_title)
	active_mode = arena
	mode_name = "tutorial"
	queue_redraw()

func enter_play_flow() -> void:
	profile_data = Profile.load_profile()
	if not bool(profile_data.get("tutorial_done", false)):
		launch_tutorial()
	else:
		show_setup()

func launch_lab() -> void:
	if is_instance_valid(title_sfx):
		title_sfx.set_bgm("")
	clear_active()
	var lab = LabScene.instantiate()
	add_child(lab)
	active_mode = lab
	mode_name = "lab"
	queue_redraw()

func clear_active() -> void:
	if is_instance_valid(active_mode):
		remove_child(active_mode)
		active_mode.queue_free()
		active_mode = null

func show_title() -> void:
	clear_active()
	quit_prompt = false
	profile_open = false
	cheat_open = false
	profile_data = Profile.load_profile()
	lab_menu = false
	mode_name = "title"
	if is_instance_valid(title_sfx):
		title_sfx.set_bgm("title")

func show_setup() -> void:
	clear_active()
	quit_prompt = false
	cheat_open = false
	profile_data = Profile.load_profile()
	lab_menu = false
	mode_name = "setup"
	if is_instance_valid(title_sfx):
		title_sfx.set_bgm("title")

func _input(event: InputEvent) -> void:
	if mode_name == "lab" and is_instance_valid(active_mode):
		if lab_menu:
			if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				lab_menu = false
				active_mode.set_physics_process(true)
			elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var mp := get_global_mouse_position()
				get_viewport().set_input_as_handled()
				if lab_menu_btn(0).has_point(mp):
					lab_menu = false
					active_mode.set_physics_process(true)
				elif lab_menu_btn(1).has_point(mp):
					var is_fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
				elif lab_menu_btn(2).has_point(mp):
					show_title()
			queue_redraw()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_F2:
				get_viewport().set_input_as_handled()
				show_title()
			elif (event.keycode == KEY_ESCAPE and not active_mode.inside and not active_mode.editing
					and not active_mode.res_guide_open
					and not (is_instance_valid(active_mode.nl_modal) and active_mode.nl_modal.is_open)
					and not (active_mode.has_node("CircuitPanel") and active_mode.get_node("CircuitPanel").is_dragging())):
				get_viewport().set_input_as_handled()
				active_mode.stop_beam()
				active_mode.set_physics_process(false)
				lab_menu = true
				queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if nl_modal.is_open:
		return
	if mode_name in ["title", "setup"] and not (quit_prompt or cheat_open or profile_open):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and library_button().has_point(event.position):
			nl_modal.open_modal("library")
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
				var mp_c := get_global_mouse_position()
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
			var mp := get_global_mouse_position()
			if newcomer_badge_btn().has_point(mp):
				toggle_newcomer_mode()
			elif cheat_badge_btn().has_point(mp):
				cheat_open = true
				cheat_input = ""
			elif bgm_badge_btn().has_point(mp):
				if Sfx.bgm_muted:
					Sfx.bgm_muted = false
					Sfx.selected_bgm = String(Sfx.BGM_TRACKS[0].id)
				else:
					if Sfx.selected_bgm == String(Sfx.BGM_TRACKS[-1].id):
						Sfx.bgm_muted = true
					else:
						Sfx.next_bgm_track()
				Profile.set_bgm_track(Sfx.selected_bgm)
				if is_instance_valid(title_sfx):
					title_sfx.set_bgm("title")
					title_sfx.play("ui")
				show_toast("♪ 轻柔配乐已切换为「%s」（主界面与战斗均保持轻缓舒缓）" % ("静音" if Sfx.bgm_muted else Sfx.track_label(Sfx.selected_bgm)), 2.4)
			elif profile_badge_btn().has_point(mp):
				profile_data = Profile.load_profile()
				profile_open = true
			elif tutorial_badge_btn().has_point(mp):
				launch_tutorial()
			elif title_btn(0).has_point(mp):
				enter_play_flow()
			elif title_btn(1).has_point(mp):
				launch_lab()
			elif title_btn(2).has_point(mp):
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
	# 不同于游戏内网格风格的深空霓虹星域封面视觉
	draw_rect(Rect2(0, 0, 1280, 720), Color("060711"))
	# 多层星云渐变光晕
	draw_circle(Vector2(880, 350), 460.0, Color("241242", 0.34))
	draw_circle(Vector2(920, 330), 290.0, Color("0F354C", 0.30))
	draw_circle(Vector2(240, 560), 340.0, Color("291124", 0.22))
	# 流动星尘与斜向极光线
	for s in stars:
		draw_circle(s.p, float(s.r), Color("D7E9FF", float(s.a)))
	for k in 5:
		var ox := 520.0 + k * 145.0 + sin(elapsed * 0.4 + k) * 28.0
		draw_line(Vector2(ox, 0), Vector2(ox - 240.0, 720), Color(Display.IRIS if k % 2 == 0 else Display.CYAN, 0.045), 18.0, true)

	# 右侧巨型全息三棱镜主视觉徽章（动态旋转 + 折射光束）
	var center := Vector2(886, 360)
	var spin := elapsed * 0.35
	draw_arc(center, 226.0, 0, TAU, 72, Color(Display.IRIS, 0.16), 1.5, true)
	draw_arc(center, 186.0, spin, spin + PI * 1.35, 56, Color(Display.MINT, 0.34), 2.4, true)
	draw_arc(center, 186.0, spin + PI * 1.55, spin + PI * 1.92, 24, Color(Display.GOLD, 0.42), 2.4, true)
	draw_arc(center, 134.0, -spin * 1.4, -spin * 1.4 + PI * 1.2, 48, Color(Display.CYAN, 0.40), 1.8, true)
	# 折射光束（入射白青光 -> 经中心棱镜折射出三道光谱射线）
	var entry := center + Vector2(-360, -14)
	draw_line(entry, center, Color(Display.CYAN, 0.14), 14.0, true)
	draw_line(entry, center, Color(Display.MINT, 0.78), 3.6, true)
	draw_line(entry, center, Color.WHITE, 1.4, true)
	var rays := [
		[-0.38, Display.BLUE, 310.0],
		[0.02, Display.MINT, 340.0],
		[0.40, Display.IRIS, 310.0]
	]
	for rd in rays:
		var ang: float = float(rd[0]) + sin(elapsed * 0.9) * 0.03
		var rcol: Color = rd[1]
		var tip := center + Vector2.from_angle(ang) * float(rd[2])
		draw_line(center, tip, Color(rcol, 0.12), 16.0, true)
		draw_line(center, tip, Color(rcol, 0.85), 3.8, true)
		draw_line(center, tip, Color.WHITE, 1.3, true)
		Display.glow(self, tip, 7.0, rcol)
	# 中心旋转晶体棱镜
	var tri := PackedVector2Array()
	for k in 3:
		tri.append(center + Vector2.from_angle(spin * 0.8 + k * TAU / 3.0) * 68.0)
	draw_colored_polygon(tri, Color("131D36", 0.9))
	var tri_line := tri.duplicate()
	tri_line.append(tri[0])
	draw_polyline(tri_line, Color("DCF9FF"), 2.4, true)
	Display.glow(self, center, 24.0, Display.CYAN)
	draw_circle(center, 9.0, Color.WHITE)
	# 环绕轨道小星体
	for k in 5:
		var a := elapsed * 0.85 + k * TAU / 5.0
		var sp := center + Vector2.from_angle(a) * 160.0
		Display.glow(self, sp, 5.5, Display.GOLD if k % 2 == 0 else Display.IRIS)
		draw_circle(sp, 3.5, Display.HOT if k % 2 == 0 else Color("E6D3FF"))

	# 左侧艺术排版标题区
	draw_line(Vector2(94, 148), Vector2(276, 148), Display.MINT, 2.2)
	txt(Vector2(94, 138), "PROJECT ECHO   //   EDITION 1.0", 13, Display.MINT)
	txt(Vector2(96, 232), "过载回路", 64, Color(Display.CYAN, 0.25))
	txt(Vector2(92, 228), "过载回路", 64, Display.TEXT)
	txt(Vector2(96, 268), "O V E R L O A D   C I R C U I T", 18, Display.IRIS)
	txt(Vector2(94, 320), "可视化子弹编程 · 回路共振 · 渐进肉鸽突围", 17, Display.TEXT)
	# 3 枚极简核心玩法循环徽章，让新人 1 秒看懂游戏最大亮点
	var loop_pills := [
		["① 编排子弹电路", Display.MINT],
		["② 激发回路共振", Display.GOLD],
		["③ 越打越爽突围", Display.CYAN]
	]
	var lx := 94.0
	for pi in loop_pills.size():
		var ptxt: String = loop_pills[pi][0]
		var pcol: Color = loop_pills[pi][1]
		var pw := 124.0
		Display.pill(self, Rect2(lx, 344, pw, 24), Color(pcol, 0.14), Color(pcol, 0.65))
		txt(Vector2(lx, 360), ptxt, 11, pcol, pw)
		lx += pw + 18.0
		if pi < 2:
			txt(Vector2(lx - 15.0, 360), "→", 12, Display.DIM)

	# 极简启动菜单按钮
	var need_tut := not bool(profile_data.get("tutorial_done", false))
	var labels := [
		["开始行动", "首次行动先完成实战新兵引导关" if need_tut else "选择角色与难度 · 7–12 回合挑战", true],
		["自由训练靶场", "无限制试枪与回路调试", false],
		["退出游戏", "关闭程序", false]
	]
	var mp := get_global_mouse_position()
	for i in 3:
		var r := title_btn(i)
		var hov := r.has_point(mp)
		var primary: bool = labels[i][2]
		var accent := Display.MINT if primary else (Display.BLUE if i == 1 else Display.DIM)
		var fill := Color(accent, 0.22 if hov else (0.12 if primary else 0.05))
		var bd := accent if (hov or primary) else Color("28384C")
		Display.rounded_box(self, r, fill, bd, 10, 1.8 if (hov or primary) else 1.0, hov or primary)
		if hov:
			draw_rect(Rect2(r.position.x + 2, r.position.y + 8, 4, r.size.y - 16), accent)
		txt(Vector2(r.position.x + 22, r.position.y + 24), labels[i][0], 19, Display.TEXT if (hov or primary) else Color("C8D8E8"))
		txt(Vector2(r.position.x + 22, r.position.y + 43), labels[i][1], 12, accent if hov else Display.DIM)

	txt(Vector2(94, 672), "Enter 快速开始   ·   Esc 退出   ·   右上角可一键切新人档 / 输作弊码 chara / 换轻柔配乐", 13, Color("667B91"))
	# 顶部功能胶囊：一键切新人档 + 作弊码入口 + 轻柔背景音乐选择器 + 新手引导关 + 战绩与成就
	draw_newcomer_button(newcomer_badge_btn(), mp)
	draw_library_button(mp)
	var cb_top := cheat_badge_btn()
	var cthov := cb_top.has_point(mp)
	var cheat_on := bool(profile_data.get("cheat_unlocked", false))
	var ccol := Display.MINT if cheat_on else Display.IRIS
	Display.rounded_box(self, cb_top, Color(ccol, 0.22 if cthov else 0.10), Color(ccol, 0.80 if cthov else 0.45), 9, 1.3)
	txt(Vector2(cb_top.position.x, cb_top.position.y + 25), "🔑 全解锁 ✓" if cheat_on else "🔑 作弊码", 12, ccol, cb_top.size.x)

	var bgb := bgm_badge_btn()
	var bghov := bgb.has_point(mp)
	var bgcol := Display.DIM if Sfx.bgm_muted else Display.MINT
	Display.rounded_box(self, bgb, Color(bgcol, 0.20 if bghov else 0.10), Color(bgcol, 0.80 if bghov else 0.45), 9, 1.3)
	var bg_name := "♪ 轻柔配乐：静音" if Sfx.bgm_muted else ("♪ 轻柔配乐：%s ▸" % Sfx.track_label(Sfx.selected_bgm))
	txt(Vector2(bgb.position.x, bgb.position.y + 25), bg_name, 12, bgcol, bgb.size.x)

	var tb := tutorial_badge_btn()
	var thov := tb.has_point(mp)
	Display.rounded_box(self, tb, Color(Display.CYAN, 0.22 if thov else 0.10), Color(Display.CYAN, 0.80 if thov else 0.45), 9, 1.3)
	txt(Vector2(tb.position.x, tb.position.y + 25), "🎓 新手引导关", 13, Display.CYAN, tb.size.x)
	var pb := profile_badge_btn()
	var phov := pb.has_point(mp)
	var achs_n: int = profile_data.get("achievements", []).size()
	Display.rounded_box(self, pb, Color(Display.GOLD, 0.20 if phov else 0.10), Color(Display.GOLD, 0.78 if phov else 0.45), 9, 1.3)
	txt(Vector2(pb.position.x, pb.position.y + 25), "🏆 战绩与成就  %d / %d" % [achs_n, Profile.ACHIEVEMENTS.size()], 13, Display.GOLD, pb.size.x)
	if toast_timer > 0.0:
		var tw := clampf(font.get_string_size(toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 44.0, 300.0, 740.0)
		var tr := Rect2(640.0 - tw * 0.5, 92.0, tw, 34.0)
		Display.pill(self, tr, Color("0A1B2A", 0.95), Color(Display.GOLD, 0.82))
		txt(Vector2(tr.position.x, tr.position.y + 22), toast_text, 13, Display.GOLD, tr.size.x)
	if cheat_open:
		draw_rect(Rect2(0, 0, 1280, 720), Color("04070F", 0.82))
		var cdlg := Rect2(416, 224, 448, 260)
		Display.rounded_box(self, cdlg, Display.PANEL, Color(Display.IRIS, 0.78), 14, 1.8, true)
		Display.brackets(self, cdlg, Display.IRIS, 14.0, 2.0)
		txt(Vector2(cdlg.position.x, 272), "🔑 输入开发口令 / 作弊码", 22, Display.IRIS, cdlg.size.x)
		txt(Vector2(cdlg.position.x, 304), "输入 chara 并回车，立即解锁全部 24 模块、蓝图与智能预测", 13, Display.DIM, cdlg.size.x)
		var ibox := Rect2(462, 330, 356, 46)
		Display.rounded_box(self, ibox, Display.FIELD, Display.MINT, 8, 1.5)
		var caret := "_" if int(elapsed * 2.5) % 2 == 0 else ""
		txt(Vector2(ibox.position.x + 16, ibox.position.y + 30), (cheat_input + caret) if cheat_input != "" else ("请直接键盘输入 chara" + caret), 16, Display.TEXT if cheat_input != "" else Display.DIM)
		var c_lbls := [["取消  (Esc)", Display.DIM, false], ["确认激活  (Enter)", Display.MINT, true]]
		for ci in 2:
			var r_c := cheat_dialog_btn(ci)
			var h_c := r_c.has_point(mp)
			var cc: Color = c_lbls[ci][1]
			var pr_c: bool = c_lbls[ci][2]
			Display.rounded_box(self, r_c, cc if (pr_c and h_c) else Color(cc, 0.22 if h_c else 0.10), cc, 8, 1.4)
			txt(Vector2(r_c.position.x, r_c.position.y + 27), c_lbls[ci][0], 14, Display.BASE if (pr_c and h_c) else (cc if h_c else Display.TEXT), r_c.size.x)
	if profile_open:
		draw_rect(Rect2(0, 0, 1280, 720), Color("04070F", 0.84))
		var pcard := Rect2(226, 68, 828, 578)
		Display.rounded_box(self, pcard, Display.PANEL, Color(Display.GOLD, 0.72), 14, 1.8, true)
		Display.brackets(self, pcard, Display.GOLD, 16.0, 2.0)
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
			Display.rounded_box(self, tile, Display.FIELD, Display.GRID, 8, 1.0)
			txt(Vector2(tile.position.x, tile.position.y + 21), kpis[k][0], 11, Display.DIM, tile.size.x)
			txt(Vector2(tile.position.x, tile.position.y + 44), kpis[k][1], 15, Display.TEXT, tile.size.x)
		var unlocked: Array = profile_data.get("achievements", [])
		for ai in Profile.ACHIEVEMENTS.size():
			var ach: Dictionary = Profile.ACHIEVEMENTS[ai]
			var ok: bool = String(ach.id) in unlocked
			var ar := Rect2(256 + (ai % 2) * 388, 196 + (ai / 2) * 58, 378, 50)
			var acol := Display.GOLD if ok else Display.BORDER
			Display.rounded_box(self, ar, Color(Display.GOLD, 0.12) if ok else Display.FIELD, acol, 7, 1.3 if ok else 1.0)
			txt(Vector2(ar.position.x + 12, ar.position.y + 21), ("★ " if ok else "○ ") + String(ach.name), 13, Display.GOLD if ok else Display.DIM)
			txt(Vector2(ar.position.x + 12, ar.position.y + 40), String(ach.desc), 11, Display.TEXT if ok else Color("6B7E92"))
		var perk_lines: Array = Profile.perk_summary_lines(profile_data)
		var pk_bar := Rect2(256, 498, 766, 54)
		Display.rounded_box(self, pk_bar, Color("0D1A28"), Color(Display.MINT, 0.55), 8, 1.1)
		txt(Vector2(pk_bar.position.x + 12, pk_bar.position.y + 20), "已激活局外成就加成：", 12, Display.MINT)
		var pk_txt := "   ｜   ".join(perk_lines) if not perk_lines.is_empty() else "达成「初破主脑 / 黑市常客 / 深渊征服者」可解锁隐藏蓝图、开局 +15G 与永久 +1W 供电！"
		txt(Vector2(pk_bar.position.x + 12, pk_bar.position.y + 41), pk_txt, 11, Display.GOLD if not perk_lines.is_empty() else Display.DIM)
		var cb := profile_close_btn()
		var chov := cb.has_point(mp)
		Display.rounded_box(self, cb, Display.MINT if chov else Color(Display.MINT, 0.16), Display.MINT, 8, 1.4)
		txt(Vector2(cb.position.x, cb.position.y + 26), "关闭  (Esc)", 14, Display.BASE if chov else Display.MINT, cb.size.x)
	if quit_prompt:
		draw_rect(Rect2(0, 0, 1280, 720), Color("04070F", 0.80))
		var dlg := Rect2(400, 240, 480, 256)
		Display.rounded_box(self, dlg, Display.PANEL, Color(Display.RED, 0.72), 14, 1.8, true)
		Display.brackets(self, dlg, Display.RED, 14.0, 2.0)
		txt(Vector2(dlg.position.x, 304), "确认退出游戏？", 26, Display.TEXT, dlg.size.x)
		txt(Vector2(dlg.position.x, 348), "点击「确认退出」或按 Enter 关闭程序，按 Esc 取消。", 14, Display.DIM, dlg.size.x)
		var q_labels := [["取消  (Esc)", Display.MINT, false], ["确认退出", Display.RED, true]]
		for i in 2:
			var r := quit_dialog_btn(i)
			var hov := r.has_point(mp)
			var col: Color = q_labels[i][1]
			var danger: bool = q_labels[i][2]
			Display.rounded_box(self, r, col if (danger and hov) else Color(col, 0.22 if hov else 0.10), col, 8, 1.5)
			txt(Vector2(r.position.x, r.position.y + 29), q_labels[i][0], 15, Display.BASE if (danger and hov) else (col if hov else Display.TEXT), r.size.x)

func draw_setup_screen() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Display.BASE)
	var cdata: Dictionary = Roster.CHARACTERS[selected_char]
	var ddata: Dictionary = Roster.DIFFICULTIES[selected_diff - 1]
	draw_circle(Vector2(360, 340), 340.0, Color(cdata.accent, 0.06))
	draw_circle(Vector2(980, 380), 300.0, Color(ddata.color, 0.06))
	for gx in range(0, 1280, 96):
		draw_line(Vector2(gx, 0), Vector2(gx, 720), Color(Display.GRID, 0.25), 1.0)
	for gy in range(0, 720, 96):
		draw_line(Vector2(0, gy), Vector2(1280, gy), Color(Display.GRID, 0.25), 1.0)
	# 顶部标题区
	draw_rect(Rect2(0, 0, 1280, 122), Color("0A121D", 0.92))
	draw_line(Vector2(0, 122), Vector2(1280, 122), Display.BORDER, 1.5)
	for i in 3:
		var x := 56 + i * 14
		draw_line(Vector2(x, 82), Vector2(x + 12, 34), Display.MINT if i < 2 else Display.CYAN, 7.0, true)
	txt(Vector2(114, 68), "出击整备   MISSION SETUP", 32, Display.TEXT)
	txt(Vector2(116, 98), "选定出战角色与难度词条 · 提示：按顺序组装子弹电路激发「回路共振」威力飙升！", 14, Display.DIM)
	var unl_cnt: int = profile_data.get("unlocked_modules", Circuit.STARTER_UNLOCKED).size()
	var mpill := Rect2(812, 44, 248, 36)
	Display.pill(self, mpill, Color("0F1D2C"), Color(Display.GOLD if unl_cnt >= 24 else Display.CYAN, 0.65))
	txt(Vector2(mpill.position.x, mpill.position.y + 23), "模块图鉴 %d / %d%s" % [unl_cnt, Circuit.all_modules().size(), " · 智能预测已开" if Profile.is_predict_unlocked(profile_data) else " · 14解锁预测"], 12, Display.GOLD if unl_cnt >= 24 else Display.CYAN, mpill.size.x)
	var mp := get_global_mouse_position()
	draw_newcomer_button(setup_newcomer_btn(), mp)
	draw_library_button(mp)
	var bt := back_title_btn()
	var bh := bt.has_point(mp)
	Display.rounded_box(self, bt, Color("1A2A3B") if bh else Display.PANEL, Display.MINT if bh else Display.BORDER, 8, 1.2)
	txt(Vector2(bt.position.x, bt.position.y + 24), "←  返回标题", 14, Display.MINT if bh else Display.TEXT, bt.size.x)

	# 左侧：角色选择
	draw_rect(Rect2(56, 166, 4, 22), Display.MINT)
	txt(Vector2(70, 184), "选择出战角色", 20, Display.TEXT)
	txt(Vector2(214, 184), "（2D 二次元 Q 版机师 · 实机同步立绘）", 13, Display.DIM)
	for i in Roster.CHARACTERS.size():
		var ch: Dictionary = Roster.CHARACTERS[i]
		var r := char_rect(i)
		var sel := (i == selected_char)
		var hov := r.has_point(mp)
		var col: Color = ch.accent
		Display.rounded_box(self, r, Color("111E2D") if (sel or hov) else Display.PANEL, col if sel else (Color(col, 0.55) if hov else Display.BORDER), 10, 2.0 if sel else 1.2, true)
		if sel:
			Display.brackets(self, r, col, 12.0, 2.2)
		var stage := Rect2(r.position.x + 14, r.position.y + 14, r.size.x - 28, 126)
		Display.rounded_box(self, stage, Display.FIELD, Color(col, 0.3), 8, 1.0)
		draw_circle(stage.get_center() + Vector2(0, 8), 52.0, Color(col, 0.10))
		Roster.draw_character(self, ch, stage.get_center() + Vector2(8, 8), 0.0, int(ch.default_gun) == 1, elapsed + i * 0.7, 1.62, 0.0, false, Color.WHITE, false)
		Display.pill(self, Rect2(stage.position.x + 8, stage.position.y + 8, 76, 22), Color(col, 0.18), col)
		txt(Vector2(stage.position.x + 8, stage.position.y + 24), ch.role, 12, col, 76)
		txt(Vector2(r.position.x + 16, r.position.y + 166), ch.name, 19, Display.TEXT)
		txt(Vector2(r.position.x + 16, r.position.y + 192), "护甲 %d  ·  移速 %d" % [roundi(ch.max_hp), roundi(ch.move_speed)], 13, col)
		txt(Vector2(r.position.x + 16, r.position.y + 214), "供电 +%dW  ·  %s" % [int(ch.bonus_watts), "星弧 · 专属激光" if bool(ch.get("laser_exclusive", false)) else "星弧 · 实弹"], 13, Display.CYAN if bool(ch.get("laser_exclusive", false)) else Display.DIM)
		txt(Vector2(r.position.x + 16, r.position.y + 236), "自带：" + "/".join(ch.get("starter_gun_parts", [])) + " · E技:" + String(ch.skill_name), 11, Display.GOLD)
		if sel:
			Display.pill(self, Rect2(r.end.x - 68, r.end.y - 30, 56, 20), Color(col, 0.22), col)
			txt(Vector2(r.end.x - 68, r.end.y - 15), "已选定", 11, col, 56)

	var bio := Rect2(56, 512, 674, 122)
	Display.rounded_box(self, bio, Display.PANEL, Display.BORDER, 10, 1.2, true)
	txt(Vector2(76, 542), "%s   /   %s" % [cdata.name, cdata.codename], 18, cdata.accent)
	txt(Vector2(76, 568), cdata.desc, 13, Display.TEXT)
	draw_string(font, Vector2(76, 594), "[E / 右键] 4段充能「%s」（自然满充 %.1fs · 击破加速）：%s" % [String(cdata.skill_name), float(cdata.skill_cd), String(cdata.skill_desc)], HORIZONTAL_ALIGNMENT_LEFT, bio.size.x - 36.0, 12, Display.CYAN)
	txt(Vector2(76, 618), "规则：当前难度共 %d 回合（终波主脑 Boss），每 3 波后进黑市安全屋，游戏中按 I 随时查看机师属性。" % int(ddata.max_waves), 12, Display.DIM)

	# 右侧：难度选择 1–5
	draw_rect(Rect2(772, 166, 4, 22), ddata.color)
	txt(Vector2(786, 184), "选择挑战难度（1 — 5）", 20, Display.TEXT)
	for lv in range(1, 6):
		var df: Dictionary = Roster.DIFFICULTIES[lv - 1]
		var r := diff_rect(lv)
		var sel := (lv == selected_diff)
		var hov := r.has_point(mp)
		var col: Color = df.color
		Display.rounded_box(self, r, Color(col, 0.22) if sel else (Color("152333") if hov else Display.PANEL), col if sel else Display.BORDER, 8, 1.8 if sel else 1.0, sel)
		txt(Vector2(r.position.x, r.position.y + 25), "难度 %d" % lv, 15, col if sel else Display.TEXT, r.size.x)
		txt(Vector2(r.position.x, r.position.y + 44), df.tag, 11, Display.TEXT if sel else Display.DIM, r.size.x)

	var dcard := Rect2(772, 286, 452, 272)
	Display.rounded_box(self, dcard, Display.PANEL, Color(ddata.color, 0.55), 10, 1.4, true)
	txt(Vector2(794, 322), ddata.name, 21, ddata.color)
	Display.pill(self, Rect2(1118, 299, 86, 26), Color(ddata.color, 0.18), ddata.color)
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
	Display.rounded_box(self, sb, Display.MINT if sh else Color("185C53"), Display.MINT, 10, 1.6, true)
	txt(Vector2(sb.position.x, sb.position.y + 36), "开始 %d 回合挑战  →" % int(ddata.max_waves), 19, Display.BASE if sh else Display.TEXT, sb.size.x)
	var lb := lab_btn()
	var lh := lb.has_point(mp)
	Display.rounded_box(self, lb, Color("1A2D40") if lh else Display.PANEL, Display.BLUE if lh else Display.BORDER, 10, 1.2)
	txt(Vector2(lb.position.x, lb.position.y + 35), "自由训练靶场", 15, Display.BLUE if lh else Display.TEXT, lb.size.x)
	txt(Vector2(56, 684), "快捷键：A / D 切角色   ·   1–5 切难度   ·   Enter 立即出击   ·   Esc 返回标题", 13, Display.DIM)
	if toast_timer > 0.0:
		var tw := clampf(font.get_string_size(toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 44.0, 300.0, 780.0)
		var tr := Rect2(640.0 - tw * 0.5, 128.0, tw, 34.0)
		Display.pill(self, tr, Color("0A1B2A", 0.96), Color(Display.GOLD, 0.85))
		txt(Vector2(tr.position.x, tr.position.y + 22), toast_text, 13, Display.GOLD, tr.size.x)

func draw_lab_overlay() -> void:
	if mode_name != "lab" or not lab_menu:
		return
	menu_draw.draw_rect(Rect2(0, 0, 1280, 720), Color("040810", 0.78))
	var card := Rect2(424, 200, 432, 276)
	Display.rounded_box(menu_draw, card, Display.PANEL, Color(Display.MINT, 0.65), 14, 1.8, true)
	Display.brackets(menu_draw, card, Display.MINT, 14.0, 2.0)
	menu_draw.draw_string(font, Vector2(card.position.x, 248), "训练靶场设置  /  已暂停", HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 22, Display.MINT)
	var is_fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	var opts := [["继续测试  (Esc)", Display.MINT, true], ["显示模式： " + ("全屏" if is_fs else "窗口"), Display.BLUE, false], ["返回主标题界面", Display.RED, false]]
	var mp := get_global_mouse_position()
	for i in opts.size():
		var r := lab_menu_btn(i)
		var hov := r.has_point(mp)
		var col: Color = opts[i][1]
		var prim: bool = opts[i][2]
		Display.rounded_box(menu_draw, r, col if (prim and hov) else Color(col, 0.22 if hov else 0.08), col, 8, 1.5)
		menu_draw.draw_string(font, Vector2(r.position.x, r.position.y + 29), opts[i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, Display.BASE if (prim and hov) else (col if hov else Display.TEXT))

func _draw() -> void:
	if mode_name == "title":
		draw_title_screen()
	elif mode_name == "setup":
		draw_setup_screen()
