extends CanvasLayer

# 游戏内离线自然语言直造试制芯片交互弹窗（100% 纯 GDScript，零外部依赖，受 pattern.gd 白名单与事务回滚保护）
# 支持训练靶场（lab.gd）与战役整备页（arena.gd）双场景，内置持久化「我的自制芯片库」(user://custom_blueprints.json)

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
var lib_header := Label.new()
var lib_row := Control.new()
var save_btn := Button.new()
var install_btn := Button.new()
var parsed_spec: Dictionary = {}
var saved_library: Array = []
var synth_seq := 0
var prev_editing := false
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

	card.position = Vector2(216, 94)
	card.size = Vector2(848, 532)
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
	close_b.position = Vector2(726, 18)
	close_b.size = Vector2(96, 32)
	close_b.add_theme_font_override("font", host.font)
	close_b.add_theme_font_size_override("font_size", 13)
	close_b.add_theme_stylebox_override("normal", _box(Display.FIELD, Display.BORDER, 6))
	close_b.pressed.connect(close_modal)
	card.add_child(close_b)

	var hint := Label.new()
	hint.text = "输入中文弹道创意（分裂/偏折/加速/索敌/爆炸/星形/环绕/红蓝融合），经 pattern.gd 安全白名单即时编译并可保存复用："
	hint.position = Vector2(26, 58)
	hint.add_theme_font_override("font", host.font)
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Display.DIM)
	card.add_child(hint)

	input.position = Vector2(26, 86)
	input.size = Vector2(796, 40)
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
		eb.position = Vector2(26 + i * 160, 136)
		eb.size = Vector2(150, 30)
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

	var ai_btn := Button.new()
	ai_btn.text = "🤖 ECHO 灵感生成"
	ai_btn.position = Vector2(26 + 4 * 160, 136)
	ai_btn.size = Vector2(156, 30)
	ai_btn.add_theme_font_override("font", host.font)
	ai_btn.add_theme_font_size_override("font_size", 12)
	ai_btn.add_theme_color_override("font_color", Display.GOLD)
	ai_btn.add_theme_stylebox_override("normal", _box(Color("221830"), Color(Display.GOLD, 0.78), 6))
	ai_btn.pressed.connect(func():
		synth_seq += 1
		var syn: Dictionary = NlForge.synthesize_for_board(host.board, synth_seq)
		if bool(syn.get("ok", false)):
			input.text = String(syn.prompt)
			refresh_parse()
			status_lbl.text = "🤖 " + String(syn.rationale) + "（可再点切换新创意）"
			status_lbl.add_theme_color_override("font_color", Display.GOLD)
	)
	card.add_child(ai_btn)

	var pbox := Panel.new()
	pbox.position = Vector2(26, 178)
	pbox.size = Vector2(796, 166)
	pbox.clip_contents = true
	pbox.add_theme_stylebox_override("panel", _box(Display.FIELD, Display.GRID, 8))
	card.add_child(pbox)

	preview_lbl.position = Vector2(16, 12)
	preview_lbl.size = Vector2(764, 142)
	preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_lbl.add_theme_font_override("font", host.font)
	preview_lbl.add_theme_font_size_override("font_size", 13)
	preview_lbl.add_theme_color_override("font_color", Display.TEXT)
	pbox.add_child(preview_lbl)

	lib_header.position = Vector2(26, 356)
	lib_header.add_theme_font_override("font", host.font)
	lib_header.add_theme_font_size_override("font_size", 12)
	lib_header.add_theme_color_override("font_color", Display.GOLD)
	card.add_child(lib_header)

	lib_row.position = Vector2(26, 378)
	lib_row.size = Vector2(796, 72)
	lib_row.clip_contents = true
	card.add_child(lib_row)

	status_lbl.position = Vector2(26, 462)
	status_lbl.size = Vector2(448, 52)
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lbl.add_theme_font_override("font", host.font)
	status_lbl.add_theme_font_size_override("font_size", 12)
	status_lbl.add_theme_color_override("font_color", Display.MINT)
	card.add_child(status_lbl)

	save_btn.text = "保存到芯片库"
	save_btn.position = Vector2(484, 466)
	save_btn.size = Vector2(126, 44)
	save_btn.add_theme_font_override("font", host.font)
	save_btn.add_theme_font_size_override("font_size", 13)
	save_btn.add_theme_color_override("font_color", Display.GOLD)
	save_btn.add_theme_stylebox_override("normal", _box(Color("221A0E"), Color(Display.GOLD, 0.72), 8))
	save_btn.add_theme_stylebox_override("disabled", _box(Color("1A2634"), Display.BORDER, 8))
	save_btn.pressed.connect(save_current_to_library)
	card.add_child(save_btn)

	install_btn.text = "装入选中槽位并试射 →"
	install_btn.position = Vector2(620, 466)
	install_btn.size = Vector2(202, 44)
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
	if host.has_method("stop_beam"):
		host.stop_beam()
	prev_editing = bool(host.editing)
	host.editing = true
	if input.text.strip_edges() == "":
		input.text = NlForge.EXAMPLES[0]
	refresh_library_ui()
	refresh_parse()
	input.grab_focus()

func _input(event: InputEvent) -> void:
	# 在 LineEdit 处理按键之前关闭弹窗，避免同一次 Esc 传到下层菜单。
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_modal()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()

func close_modal() -> void:
	is_open = false
	if is_instance_valid(input):
		input.release_focus()
	visible = false
	host.editing = prev_editing

func refresh_library_ui() -> void:
	saved_library = NlForge.load_library()
	lib_header.text = "我的本地自制芯片库（%d / %d · 跨局保存 · 点击快速载入）" % [saved_library.size(), NlForge.MAX_SAVED]
	for ch in lib_row.get_children():
		ch.queue_free()
	if saved_library.is_empty():
		var emp := Label.new()
		emp.text = "尚无已保存芯片 — 编译完成后点下方「保存到芯片库」，即可在靶场与战役整备页随时一键调用。"
		emp.position = Vector2(2, 10)
		emp.add_theme_font_override("font", host.font)
		emp.add_theme_font_size_override("font_size", 12)
		emp.add_theme_color_override("font_color", Display.DIM)
		lib_row.add_child(emp)
		return
	var shown := mini(saved_library.size(), 6)
	for i in shown:
		var item: Dictionary = saved_library[i]
		var sp: Dictionary = item.spec
		var col_i: int = i % 3
		var row_i: int = i / 3
		var x0: float = col_i * 268.0
		var y0: float = row_i * 36.0
		var lb := Button.new()
		lb.text = "「%s」 %dW · %d步" % [String(sp.name), int(sp.watts), sp.steps.size()]
		lb.position = Vector2(x0, y0)
		lb.size = Vector2(226, 30)
		lb.add_theme_font_override("font", host.font)
		lb.add_theme_font_size_override("font_size", 12)
		lb.add_theme_color_override("font_color", Display.TEXT)
		lb.add_theme_stylebox_override("normal", _box(Color("16122A"), Color(Display.IRIS, 0.55), 6))
		var cap_item: Dictionary = item
		lb.pressed.connect(func():
			var pr: String = String(cap_item.get("prompt", ""))
			if pr != "":
				input.text = pr
				refresh_parse()
			else:
				parsed_spec = cap_item.spec.duplicate(true)
				_render_spec_preview(parsed_spec, "已载入保存芯片「%s」" % String(parsed_spec.name))
		)
		lib_row.add_child(lb)

		var db := Button.new()
		db.text = "×"
		db.position = Vector2(x0 + 230.0, y0)
		db.size = Vector2(28, 30)
		db.add_theme_font_override("font", host.font)
		db.add_theme_font_size_override("font_size", 13)
		db.add_theme_color_override("font_color", Display.RED)
		db.add_theme_stylebox_override("normal", _box(Color("221018"), Color(Display.RED, 0.45), 6))
		var del_name: String = String(sp.name)
		db.pressed.connect(func():
			NlForge.delete_blueprint(del_name)
			refresh_library_ui()
			status_lbl.text = "已从本地芯片库移除「%s」。" % del_name
			status_lbl.add_theme_color_override("font_color", Display.DIM)
		)
		lib_row.add_child(db)

func _render_spec_preview(spec: Dictionary, summary_text: String) -> void:
	var step_lines := PackedStringArray()
	for si in spec.steps.size():
		step_lines.append("  %d. %s" % [si + 1, JSON.stringify(spec.steps[si], "", false)])
	preview_lbl.text = "编译结果：%s\n\n安全白名单 DSL（%dW · %d 步）：\n%s" % [
		summary_text, int(spec.watts), spec.steps.size(), "\n".join(step_lines)
	]
	status_lbl.text = "✓ 已通过 pattern.gd 沙盒白名单校验，可保存或安全装入当前弹道槽位（支持 Ctrl+Z 回滚）。"
	status_lbl.add_theme_color_override("font_color", Display.MINT)
	save_btn.disabled = false
	install_btn.disabled = false

func refresh_parse() -> void:
	var res := NlForge.parse(input.text)
	if res.ok:
		parsed_spec = res.spec
		_render_spec_preview(parsed_spec, String(res.summary))
	else:
		parsed_spec = {}
		preview_lbl.text = "解析未通过：\n" + String(res.error)
		status_lbl.text = "请调整描述或点击上方内置模板 / 芯片库快速体验。"
		status_lbl.add_theme_color_override("font_color", Display.GOLD)
		save_btn.disabled = true
		install_btn.disabled = true

func save_current_to_library() -> bool:
	if parsed_spec.is_empty():
		return false
	var res: Dictionary = NlForge.save_blueprint(parsed_spec, input.text)
	if not bool(res.ok):
		status_lbl.text = "保存失败：" + String(res.error)
		status_lbl.add_theme_color_override("font_color", Display.RED)
		return false
	refresh_library_ui()
	status_lbl.text = "★ 已将「%s」保存到本地自制芯片库（靶场与战役整备页通用）。" % String(parsed_spec.name)
	status_lbl.add_theme_color_override("font_color", Display.GOLD)
	if DisplayServer.get_name() != "headless":
		Profile.unlock_achievement("blueprint_smith")
	return true

func apply_to_host() -> bool:
	if parsed_spec.is_empty():
		return false
	var target_slot: int = host.board.grid.find(Circuit.CUSTOM)
	if target_slot < 1:
		target_slot = host.selected if host.selected >= 1 else 1
	var snap: Dictionary = host.board.snapshot()
	var err: String = host.board.install(target_slot, parsed_spec)
	if err != "":
		status_lbl.text = "安装被拦截：" + err + "（提示：可切换增压核心或在靶场按 P 开启无限电力）"
		status_lbl.add_theme_color_override("font_color", Display.RED)
		return false
	host.undo_snapshot = snap
	host.plan = host.board.compile_plan()
	host.ammo = mini(host.ammo, host.plan.capacity)
	if "blueprints" in host:
		var exists := false
		for bp in host.blueprints:
			if String(bp.get("name", "")) == String(parsed_spec.name):
				exists = true
				break
		if not exists:
			host.blueprints.append(parsed_spec.duplicate(true))
	if host.has_method("refresh_advisor"):
		host.refresh_advisor()
	host.tip = "✨ 已将自制试制件「%s」装入第 %d 格！（Ctrl+Z 撤销）" % [String(parsed_spec.name), target_slot]
	if DisplayServer.get_name() != "headless":
		Profile.unlock_achievement("blueprint_smith")
	close_modal()
	return true
