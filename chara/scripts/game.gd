extends Node2D

const Display = preload("res://scripts/instruments.gd")
const Roster = preload("res://scripts/roster.gd")
const ArenaScript = preload("res://scripts/arena.gd")
const LabScene = preload("res://scenes/lab.tscn")

var font := SystemFont.new()
var elapsed := 0.0
var selected_char := 0
var selected_diff := 1 # 1..5
var active_mode: Node = null
var mode_name := "menu" # menu / campaign / lab

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title("过载回路 · OVERLOAD CIRCUIT")
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])

func char_rect(i: int) -> Rect2:
	return Rect2(56 + i * 230, 214, 214, 274)

func diff_rect(level: int) -> Rect2:
	return Rect2(772 + (level - 1) * 92, 214, 82, 54)

func start_btn() -> Rect2:
	return Rect2(772, 578, 286, 56)

func lab_btn() -> Rect2:
	return Rect2(1072, 578, 152, 56)

func launch_campaign() -> void:
	clear_active()
	var arena := Node2D.new()
	arena.set_script(ArenaScript)
	add_child(arena)
	arena.setup_run(selected_char, selected_diff)
	arena.return_to_title.connect(show_menu)
	active_mode = arena
	mode_name = "campaign"

func launch_lab() -> void:
	clear_active()
	var lab = LabScene.instantiate()
	add_child(lab)
	active_mode = lab
	mode_name = "lab"

func clear_active() -> void:
	if is_instance_valid(active_mode):
		remove_child(active_mode)
		active_mode.queue_free()
		active_mode = null

func show_menu() -> void:
	clear_active()
	mode_name = "menu"

func _unhandled_input(event: InputEvent) -> void:
	if mode_name == "lab":
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
			show_menu()
		return
	if mode_name != "menu":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				selected_diff = event.keycode - KEY_0
			KEY_A, KEY_LEFT:
				selected_char = (selected_char + Roster.CHARACTERS.size() - 1) % Roster.CHARACTERS.size()
			KEY_D, KEY_RIGHT:
				selected_char = (selected_char + 1) % Roster.CHARACTERS.size()
			KEY_ENTER, KEY_SPACE:
				launch_campaign()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp := get_global_mouse_position()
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
	if mode_name == "menu":
		queue_redraw()

func txt(p: Vector2, s: String, sz: int, col: Color, w := -1.0) -> void:
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_CENTER if w > 0 else HORIZONTAL_ALIGNMENT_LEFT, w, sz, col)

func _draw() -> void:
	if mode_name != "menu":
		return
	draw_rect(Rect2(0, 0, 1280, 720), Display.BASE)
	# 科幻斜纹与环境光背景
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
	txt(Vector2(114, 68), "过载回路   OVERLOAD CIRCUIT", 34, Display.TEXT)
	txt(Vector2(116, 98), "5 回合弹道构筑 Roguelite  ·  每回合战后 3 选 1 补给与双层电路改装", 15, Display.DIM)
	Display.pill(self, Rect2(1010, 44, 214, 34), Color("112031"), Color(Display.MINT, 0.45))
	txt(Vector2(1010, 66), "v1.0  ·  5-Wave Edition", 14, Display.MINT, 214)

	# 左侧：角色选择（预留二次元小人角色立绘槽位）
	draw_rect(Rect2(56, 166, 4, 22), Display.MINT)
	txt(Vector2(70, 184), "选择出战角色", 20, Display.TEXT)
	txt(Vector2(214, 184), "（已预留 2D 角色立绘/精灵替换接口）", 13, Display.DIM)
	var mp := get_global_mouse_position()
	for i in Roster.CHARACTERS.size():
		var ch: Dictionary = Roster.CHARACTERS[i]
		var r := char_rect(i)
		var sel := (i == selected_char)
		var hov := r.has_point(mp)
		var col: Color = ch.accent
		Display.rounded_box(self, r, Color("111E2D") if (sel or hov) else Display.PANEL, col if sel else (Color(col, 0.55) if hov else Display.BORDER), 10, 2.0 if sel else 1.2, true)
		if sel:
			Display.brackets(self, r, col, 12.0, 2.2)
		# 角色立绘/机体展示框
		var stage := Rect2(r.position.x + 14, r.position.y + 14, r.size.x - 28, 126)
		Display.rounded_box(self, stage, Display.FIELD, Color(col, 0.3), 8, 1.0)
		draw_circle(stage.get_center(), 46.0, Color(col, 0.09))
		Roster.draw_character(self, ch, stage.get_center(), -0.35 + sin(elapsed * 1.6 + i) * 0.12, int(ch.default_gun) == 1, elapsed, 1.55)
		Display.pill(self, Rect2(stage.position.x + 8, stage.position.y + 8, 76, 22), Color(col, 0.18), col)
		txt(Vector2(stage.position.x + 8, stage.position.y + 24), ch.role, 12, col, 76)
		txt(Vector2(r.position.x + 16, r.position.y + 166), ch.name, 19, Display.TEXT)
		txt(Vector2(r.position.x + 16, r.position.y + 192), "护甲 %d  ·  移速 %d" % [roundi(ch.max_hp), roundi(ch.move_speed)], 13, col)
		txt(Vector2(r.position.x + 16, r.position.y + 214), "供电 +%dW  ·  主手 %s" % [int(ch.bonus_watts), "星弧激光" if int(ch.default_gun) == 1 else "折线实弹"], 13, Display.DIM)
		txt(Vector2(r.position.x + 16, r.position.y + 238), "初始赠品：" + " / ".join(ch.starter_parts), 12, Display.GOLD)
		if sel:
			Display.pill(self, Rect2(r.end.x - 68, r.end.y - 30, 56, 20), Color(col, 0.22), col)
			txt(Vector2(r.end.x - 68, r.end.y - 15), "已选定", 11, col, 56)

	# 左下：选中角色详细说明卡
	var bio := Rect2(56, 512, 674, 122)
	Display.rounded_box(self, bio, Display.PANEL, Display.BORDER, 10, 1.2, true)
	txt(Vector2(76, 544), "%s   /   %s" % [cdata.name, cdata.codename], 18, cdata.accent)
	txt(Vector2(76, 574), cdata.desc, 14, Display.TEXT)
	txt(Vector2(76, 608), "规则：共 5 回合（第 5 回合多阶段 Boss），战斗中全屏无电路且不可改板，回合清空后 3 选 1 补给并整备。", 13, Display.DIM)

	# 右侧：难度选择 1–5（正向 + 负面词条）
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

	# 难度词条详情面板（正向提升 + 负面提升）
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

	# 底部双入口按钮
	var sb := start_btn()
	var sh := sb.has_point(mp)
	Display.rounded_box(self, sb, Display.MINT if sh else Color("185C53"), Display.MINT, 10, 1.6, true)
	txt(Vector2(sb.position.x, sb.position.y + 36), "开始 5 回合挑战  →", 19, Display.BASE if sh else Display.TEXT, sb.size.x)
	var lb := lab_btn()
	var lh := lb.has_point(mp)
	Display.rounded_box(self, lb, Color("1A2D40") if lh else Display.PANEL, Display.BLUE if lh else Display.BORDER, 10, 1.2)
	txt(Vector2(lb.position.x, lb.position.y + 35), "自由训练靶场", 15, Display.BLUE if lh else Display.TEXT, lb.size.x)
	txt(Vector2(56, 684), "键盘快捷键：A / D 切角色   ·   1–5 切难度   ·   Enter 立即出击   ·   训练靶场中按 F2 可返回主界面", 13, Display.DIM)
