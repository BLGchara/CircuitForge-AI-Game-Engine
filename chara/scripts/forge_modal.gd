extends CanvasLayer

# 游戏内离线自然语言直造试制芯片交互弹窗（100% 纯 GDScript，零外部依赖，受 pattern.gd 白名单与事务回滚保护）

const Display = preload("res://scripts/instruments.gd")
const NlForge = preload("res://scripts/nl_forge.gd")
const Profile = preload("res://scripts/profile.gd")
const Circuit = preload("res://scripts/circuit.gd")

var host: Node
var backdrop := ColorRect.new()
var card := Panel.new()
var input := LineEdit.new()
var preview_lbl := Label.new()
var status_lbl := Label.new()
var install_btn := Button.new()
var parsed_spec: Dictionary = {}
var is_open := false

func _init(owner_node: Node) -> void:
	host = owner_node
	layer = 28

func _box(bg: Color, border: Color, rad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(rad)
	s.content_margin_left = 10
	s.content_margin_right = 10
	return s

func _ready() -> void:
	visible = false
	backdrop.color = Color("040811d8")
	backdrop.position = Vector2.ZERO
	backdrop.size = Vector2(1280, 720)
	add_child(backdrop)

	card.position = Vector2(236, 132)
	card.size = Vector2(808, 456)
	card.add_theme_stylebox_override("panel", _box(Display.PANEL, Color(Display.IRIS, 0.72), 12))
	backdrop.add_child(card)

	var title := Label.new()
	title.text = "✨ ECHO 离线试制工坊  ·  自然语言直造弹道芯片"
	title.position = Vector2(26, 20)
	title.add_theme_font_override("font", host.font)
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Display.IRIS)
	card.add_child(title)

	var close_b := Button.new()
	close_b.text = "关闭  Esc"
	close_b.position = Vector2(686, 18)
	close_b.size = Vector2(96, 32)
	close_b.add_theme_font_override("font", host.font)
	close_b.add_theme_font_size_override("font_size", 13)
	close_b.add_theme_stylebox_override("normal", _box(Display.FIELD, Display.BORDER, 6))
	close_b.pressed.connect(close_modal)
	card.add_child(close_b)

	var hint := Label.new()
	hint.text = "输入中文弹道创意（如分裂/偏折/加速/索敌/爆炸/星形/环绕/红蓝融合），经 pattern.gd 安全白名单即时编译："
	hint.position = Vector2(26, 62)
	hint.add_theme_font_override("font", host.font)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Display.DIM)
	card.add_child(hint)

	input.position = Vector2(26, 92)
	input.size = Vector2(756, 42)
	input.placeholder_text = NlForge.EXAMPLES[0]
	input.add_theme_font_override("font", host.font)
	input.add_theme_font_size_override("font_size", 15)
	input.add_theme_color_override("font_color", Display.TEXT)
	input.add_theme_stylebox_override("normal", _box(Display.FIELD, Display.BORDER, 8))
	input.add_theme_stylebox_override("focus", _box(Display.FIELD, Display.MINT, 8))
	input.text_changed.connect(func(_t): refresh_parse())
	card.add_child(input)

	var ex_names := ["模板：炎星爆裂", "模板：折光绕柱", "模板：星环雨", "模板：紫晶融合"]
	for i in 4:
		var eb := Button.new()
		eb.text = ex_names[i]
		eb.position = Vector2(26 + i * 192, 146)
		eb.size = Vector2(180, 32)
		eb.add_theme_font_override("font", host.font)
		eb.add_theme_font_size_override("font_size", 12)
		eb.add_theme_color_override("font_color", Display.CYAN)
		eb.add_theme_stylebox_override("normal", _box(Color("101D2D"), Color(Display.CYAN, 0.45), 6))
		var idx := i
		eb.pressed.connect(func():
			input.text = NlForge.EXAMPLES[idx]
			refresh_parse()
		)
		card.add_child(eb)

	var pbox := Panel.new()
	pbox.position = Vector2(26, 192)
	pbox.size = Vector2(756, 174)
	pbox.clip_contents = true
	pbox.add_theme_stylebox_override("panel", _box(Display.FIELD, Display.GRID, 8))
	card.add_child(pbox)

	preview_lbl.position = Vector2(16, 12)
	preview_lbl.size = Vector2(724, 150)
	preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_lbl.add_theme_font_override("font", host.font)
	preview_lbl.add_theme_font_size_override("font_size", 13)
	preview_lbl.add_theme_color_override("font_color", Display.TEXT)
	pbox.add_child(preview_lbl)

	status_lbl.position = Vector2(26, 378)
	status_lbl.size = Vector2(520, 48)
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lbl.add_theme_font_override("font", host.font)
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_color_override("font_color", Display.MINT)
	card.add_child(status_lbl)

	install_btn.text = "装入当前选中槽位并试射 →"
	install_btn.position = Vector2(562, 384)
	install_btn.size = Vector2(220, 44)
	install_btn.add_theme_font_override("font", host.font)
	install_btn.add_theme_font_size_override("font_size", 14)
	install_btn.add_theme_color_override("font_color", Display.BASE)
	install_btn.add_theme_stylebox_override("normal", _box(Display.MINT, Display.MINT, 8))
	install_btn.add_theme_stylebox_override("disabled", _box(Color("1A2634"), Display.BORDER, 8))
	install_btn.pressed.connect(apply_to_host)
	card.add_child(install_btn)

func open_modal() -> void:
	is_open = true
	visible = true
	host.stop_beam()
	host.editing = true
	if input.text.strip_edges() == "":
		input.text = NlForge.EXAMPLES[0]
	refresh_parse()
	input.grab_focus()

func close_modal() -> void:
	is_open = false
	visible = false
	host.editing = false

func refresh_parse() -> void:
	var res := NlForge.parse(input.text)
	if res.ok:
		parsed_spec = res.spec
		var step_lines := PackedStringArray()
		for si in parsed_spec.steps.size():
			step_lines.append("  %d. %s" % [si + 1, JSON.stringify(parsed_spec.steps[si], "", false)])
		preview_lbl.text = "编译结果：%s\n\n安全白名单 DSL（%dW · %d 步）：\n%s" % [
			String(res.summary), int(parsed_spec.watts), parsed_spec.steps.size(), "\n".join(step_lines)
		]
		status_lbl.text = "✓ 已通过 pattern.gd 沙盒白名单校验，可安全装入当前弹道槽位（自动支持 Ctrl+Z 回滚）。"
		status_lbl.add_theme_color_override("font_color", Display.MINT)
		install_btn.disabled = false
	else:
		parsed_spec = {}
		preview_lbl.text = "解析未通过：\n" + String(res.error)
		status_lbl.text = "请调整描述或点击上方内置模板快速体验。"
		status_lbl.add_theme_color_override("font_color", Display.GOLD)
		install_btn.disabled = true

func apply_to_host() -> bool:
	if parsed_spec.is_empty():
		return false
	var target_slot: int = host.board.grid.find(Circuit.CUSTOM)
	if target_slot < 1:
		target_slot = host.selected if host.selected >= 1 else 1
	var snap: Dictionary = host.board.snapshot()
	var err: String = host.board.install(target_slot, parsed_spec)
	if err != "":
		status_lbl.text = "安装被拦截：" + err + "（提示：可按 P 开启无限电力或换增压核心）"
		status_lbl.add_theme_color_override("font_color", Display.RED)
		return false
	host.undo_snapshot = snap
	host.plan = host.board.compile_plan()
	host.ammo = mini(host.ammo, host.plan.capacity)
	host.tip = "✨ 已将自制试制件「%s」装入第 %d 格！（Ctrl+Z 撤销）" % [String(parsed_spec.name), target_slot]
	if DisplayServer.get_name() != "headless":
		Profile.unlock_achievement("blueprint_smith")
	close_modal()
	return true
