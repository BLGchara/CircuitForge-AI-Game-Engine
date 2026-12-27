extends CanvasLayer

# 游戏内离线自然语言直造试制芯片交互弹窗（100% 纯 GDScript，零外部依赖，受 pattern.gd 白名单与事务回滚保护）
# 靶场和局外共用本地配方，只有黑市交易能把自制品加入战役库存。

const Display = preload("res://scripts/instruments.gd")
const NlForge = preload("res://scripts/nl_forge.gd")
const Profile = preload("res://scripts/profile.gd")
const Circuit = preload("res://scripts/circuit.gd")

var host: Node
var backdrop := ColorRect.new()
var card := Panel.new()
var input := LineEdit.new()
var preview_lbl: Label
var status_lbl: Label
var forge_tab: Button
var library_tab: Button
var forge_page := Control.new()
var lib_row := Control.new()
var auto_save := CheckBox.new()
var mode := "lab"
var library_path := NlForge.LIBRARY_PATH
var page := 0
var pending_delete := ""
var pending_replace := ""
var page_title: Label
const PAGE_SIZE := 6
var save_btn: Button
var install_btn: Button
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

func _button(parent: Control, caption: String, rect: Rect2, color: Color, callback: Callable) -> Button:
	var b := Button.new()
	b.position = rect.position
	b.size = rect.size
	b.text = caption
	b.add_theme_font_override("font", host.font)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", color)
	b.add_theme_stylebox_override("normal", _box(Color("101D2D"), Color(color, 0.55)))
	b.add_theme_stylebox_override("hover", _box(Color("20344B"), color))
	b.add_theme_stylebox_override("disabled", _box(Display.FIELD, Display.BORDER))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _label(parent: Control, caption: String, rect: Rect2, color: Color, size_px := 14) -> Label:
	var l := Label.new()
	l.text = caption
	l.position = rect.position
	l.size = rect.size
	l.add_theme_font_override("font", host.font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func _ready() -> void:
	visible = false
	backdrop.color = Color("040811df")
	backdrop.size = Vector2(1280, 720)
	add_child(backdrop)
	card.position = Vector2(140, 38)
	card.size = Vector2(1000, 644)
	card.add_theme_stylebox_override("panel", _box(Display.PANEL, Color(Display.IRIS, 0.72), 12))
	backdrop.add_child(card)
	library_tab = _button(card, "", Rect2(24, 20, 300, 40), Display.IRIS, show_library)
	forge_tab = _button(card, "✨ 现场打造试制", Rect2(336, 20, 200, 40), Display.MINT, show_forge)
	page_title = _label(card, "", Rect2(558, 30, 290, 28), Display.GOLD)
	_button(card, "关闭  Esc", Rect2(862, 20, 114, 40), Display.DIM, close_modal)
	for container in [forge_page, lib_row]:
		container.position = Vector2(24, 80)
		container.size = Vector2(952, 478)
		card.add_child(container)
	status_lbl = _label(card, "", Rect2(24, 582, 530, 54), Display.MINT, 13)
	_label(forge_page, "选择模板、点击 ECHO 灵感，或用中文描述弹道。用「」命名，最多 5 字、6 个动作。", Rect2(0, 4, 950, 30), Display.TEXT)
	input.position = Vector2(0, 42)
	input.size = Vector2(952, 48)
	input.max_length = 300
	input.placeholder_text = NlForge.EXAMPLES[0]
	input.add_theme_font_override("font", host.font)
	input.add_theme_font_size_override("font_size", 16)
	input.add_theme_color_override("font_color", Display.TEXT)
	input.add_theme_stylebox_override("normal", _box(Display.FIELD, Display.BORDER))
	input.add_theme_stylebox_override("focus", _box(Display.FIELD, Display.MINT))
	input.text_changed.connect(func(_t): refresh_parse())
	forge_page.add_child(input)
	var captions := ["炎星爆裂", "折光绕柱", "星环雨", "紫晶融合"]
	for i in captions.size():
		_button(forge_page, "模板 · " + captions[i], Rect2(i * 184, 106, 172, 38), Display.CYAN, _use_prompt.bind(NlForge.EXAMPLES[i]))
	_button(forge_page, "🤖 ECHO 灵感生成", Rect2(736, 106, 216, 38), Display.GOLD, _inspire)
	var pbox := Panel.new()
	pbox.position = Vector2(0, 166)
	pbox.size = Vector2(952, 296)
	pbox.add_theme_stylebox_override("panel", _box(Display.FIELD, Display.GRID))
	forge_page.add_child(pbox)
	preview_lbl = _label(pbox, "", Rect2(22, 18, 906, 260), Display.TEXT, 15)
	auto_save.text = "购买时同步保存到局外仓库（同名更新）"
	auto_save.position = Vector2(0, 466)
	auto_save.add_theme_font_override("font", host.font)
	forge_page.add_child(auto_save)
	save_btn = _button(card, "保存到仓库", Rect2(556, 576, 148, 46), Display.GOLD, save_current_to_library)
	install_btn = _button(card, "", Rect2(716, 576, 260, 46), Display.MINT, apply_to_host)

func _teaching() -> bool:
	return mode == "shop" and host.tutorial_mode

func _wave() -> int:
	return maxi(3, host.wave) if mode == "shop" else 3

func _use_prompt(prompt: String) -> void:
	input.text = prompt
	refresh_parse()

func _inspire() -> void:
	synth_seq += 1
	var board = Circuit.new() if mode == "library" else host.board
	var syn := NlForge.synthesize_for_board(board, synth_seq)
	if syn.ok:
		_use_prompt(syn.prompt)

func open_modal(context := "lab") -> void:
	if is_open or context not in ["lab", "shop", "library"]:
		return
	if host.has_method("can_use_forge"):
		if context != "shop" or not host.can_use_forge():
			return
	elif context == "shop" or (context == "lab" and not host.has_method("install_lab_spec")):
		return
	mode = context
	is_open = true
	visible = true
	page = 0
	if mode != "library":
		host.stop_beam()
		prev_editing = host.editing
		host.editing = true
	if _teaching():
		input.text = ""
	elif input.text.strip_edges().is_empty():
		input.text = NlForge.EXAMPLES[0]
	auto_save.button_pressed = _teaching()
	auto_save.disabled = _teaching()
	library_tab.disabled = _teaching()
	lib_row.hide()
	refresh_library_ui()
	if mode == "library" or (mode == "shop" and not _teaching() and not saved_library.is_empty()):
		show_library(false)
	else:
		show_forge()

func _sync_tab_styles(active_tab: Button) -> void:
	for pair in [[forge_tab, Display.MINT], [library_tab, Display.IRIS]]:
		var btn: Button = pair[0]
		var col: Color = pair[1]
		if btn == active_tab:
			var act_box := _box(Color(col, 0.22), col, 8)
			act_box.border_width_bottom = 3
			act_box.border_width_left = 2
			act_box.border_width_right = 2
			act_box.border_width_top = 2
			btn.add_theme_stylebox_override("disabled", act_box)
			btn.add_theme_color_override("font_disabled_color", Color.WHITE)
		else:
			btn.add_theme_stylebox_override("disabled", _box(Display.FIELD, Display.BORDER, 8))
			btn.add_theme_color_override("font_disabled_color", Display.DIM)

func show_forge() -> void:
	lib_row.hide()
	forge_page.show()
	forge_tab.disabled = true
	library_tab.disabled = _teaching()
	_sync_tab_styles(forge_tab)
	auto_save.visible = mode == "shop"
	save_btn.visible = not _teaching()
	install_btn.visible = mode != "library"
	page_title.text = "黑市余额  %d G" % host.credits if mode == "shop" else ("自由靶场 · 免费试射" if mode == "lab" else "局外配方 · 跨局保存")
	refresh_parse()
	input.grab_focus()

func show_library(reload_saved := true) -> void:
	if _teaching():
		return
	input.release_focus()
	forge_page.hide()
	save_btn.hide()
	install_btn.hide()
	lib_row.show()
	library_tab.disabled = true
	forge_tab.disabled = false
	_sync_tab_styles(library_tab)
	pending_delete = ""
	refresh_library_ui(reload_saved)
	status_lbl.text = "仓库跨局保存 · 战役需在第 3 波后的黑市购买入库。"
	status_lbl.add_theme_color_override("font_color", Display.DIM)

func _input(event: InputEvent) -> void:
	# 在 LineEdit 处理按键之前关闭弹窗，避免同一次 Esc 传到下层菜单。
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_modal()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()

func close_modal() -> void:
	if not is_open:
		return
	is_open = false
	if is_instance_valid(input):
		input.release_focus()
	visible = false
	if mode != "library":
		host.editing = prev_editing
		if host.has_method("latch_fire_release"):
			host.latch_fire_release()
		else:
			host.blocked_click = true

func _turn_page(offset: int) -> void:
	page += offset
	show_library()

func refresh_library_ui(reload_saved := true) -> void:
	if reload_saved:
		saved_library = NlForge.load_library(library_path)
		library_tab.text = "📦 我的实验制品仓库（%d / %d）" % [saved_library.size(), NlForge.MAX_SAVED]
		if host.has_method("refresh_blueprints"):
			host.refresh_blueprints(saved_library)
	if not lib_row.visible:
		return
	for ch in lib_row.get_children():
		lib_row.remove_child(ch)
		ch.queue_free()
	var pages := maxi(1, ceili(float(saved_library.size()) / PAGE_SIZE))
	page = clampi(page, 0, pages - 1)
	page_title.text = "第 %d / %d 页" % [page + 1, pages]
	if mode == "shop":
		page_title.text += "    余额 %d G" % host.credits
	_button(lib_row, "◀ 上一页", Rect2(670, 496, 132, 44), Display.CYAN, _turn_page.bind(-1)).disabled = page == 0
	_button(lib_row, "下一页 ▶", Rect2(818, 496, 134, 44), Display.CYAN, _turn_page.bind(1)).disabled = page + 1 >= pages
	if saved_library.is_empty():
		_label(lib_row, "还没有实验制品。点击「现场打造试制」，选择模板或输入创意并保存。", Rect2(146, 206, 750, 68), Display.IRIS, 18)
	for i in range(page * PAGE_SIZE, mini((page + 1) * PAGE_SIZE, saved_library.size())):
		_draw_library_item(saved_library[i], i % PAGE_SIZE)

func _draw_library_item(item: Dictionary, index: int) -> void:
	var d := NlForge.describe_spec(item.spec, _wave())
	var tint := Display.GOLD if d.single_use else Display.IRIS
	var tile := Panel.new()
	tile.position = Vector2((index % 2) * 482, (index / 2) * 160)
	tile.size = Vector2(470, 148)
	tile.add_theme_stylebox_override("panel", _box(Display.FIELD, Color(tint, 0.6)))
	lib_row.add_child(tile)
	_label(tile, "「%s」  %s" % [d.name, d.rarity], Rect2(10, 10, 226, 28), tint, 15)
	_label(tile, "AI 功耗 %dW  ·  AI 商店价 %dG" % [d.watts, d.price], Rect2(246, 12, 218, 24), Display.GOLD, 13)
	var summary := _label(tile, d.chain_text, Rect2(16, 44, 436, 48), Display.TEXT, 13)
	summary.max_lines_visible = 2
	summary.tooltip_text = d.chain_text + "\n" + d.effect_text
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	_button(tile, "载入编辑", Rect2(14, 100, 106, 34), Display.CYAN, _load_item.bind(item, false))
	_button(tile, "确认删除" if pending_delete == d.name else "删除", Rect2(130, 100, 98, 34), Display.RED, _delete_item.bind(d.name))
	var caption := "预览详情" if mode == "library" else "装入试射"
	if mode == "shop":
		caption = "🪙 购买 %dG" % d.price
		var notice: Dictionary = host.custom_cap_notice(item.spec)
		if notice.badge != "":
			caption += " · " + String(notice.badge)
			summary.tooltip_text += "\n" + String(notice.detail)
		if host.credits < d.price:
			caption = "需 %d G，当前 %d G" % [d.price, host.credits]
	var action := _button(tile, caption, Rect2(238, 100, 218, 34), Display.MINT, _load_item.bind(item, true))
	action.disabled = mode == "shop" and host.credits < d.price

func _load_item(item: Dictionary, primary: bool) -> void:
	input.text = item.prompt
	show_forge()
	# 老档可能没有可还原的提示词。预览与购买使用已校验的原配方。
	parsed_spec = item.spec.duplicate(true)
	_render_spec_preview()
	if primary and mode != "library":
		apply_to_host()

func _delete_item(key: String) -> void:
	if pending_delete == key:
		NlForge.delete_blueprint(key, library_path)
		pending_delete = ""
	else:
		pending_delete = key
	refresh_library_ui()

func _render_spec_preview() -> void:
	pending_replace = ""
	var d := NlForge.describe_spec(parsed_spec, _wave())
	preview_lbl.text = "「%s」   %s   ·   %s\n\n%s\n%s\n\n%s\n%s" % [
		d.name, d.rarity, d.usage, d.chain_text, d.effect_text, NlForge.balance_summary(d), d.balance_note]
	status_lbl.add_theme_color_override("font_color", Display.MINT)
	status_lbl.text = "已通过动作校验 · 保存会更新同名配方。"
	save_btn.disabled = false
	install_btn.disabled = false
	install_btn.text = "装入试射"
	if mode == "shop":
		var notice: Dictionary = host.custom_cap_notice(parsed_spec)
		status_lbl.text = notice.detail if notice.detail != "" else "购买后在改装台右侧装入，试射不消耗紫晶。"
		install_btn.text = "🪙 购买并入库（%d G）" % d.price
		if host.credits < d.price:
			install_btn.disabled = true
			install_btn.text = "需 %d G，当前 %d G" % [d.price, host.credits]

func refresh_parse() -> void:
	var res := NlForge.parse(input.text)
	if res.ok:
		parsed_spec = res.spec
		_render_spec_preview()
	else:
		parsed_spec = {}
		preview_lbl.text = "先选一个模板、点击 ECHO 灵感或输入描述，再查看功耗和估价。" if input.text.is_empty() else String(res.error)
		status_lbl.text = "完成打造后即可购买，教学会自动保存配方。" if _teaching() else "请调整描述或点击上方模板。"
		status_lbl.add_theme_color_override("font_color", Display.GOLD)
		save_btn.disabled = true
		install_btn.disabled = true
		install_btn.text = "🪙 购买并入库" if mode == "shop" else "装入试射"

func save_current_to_library() -> bool:
	if parsed_spec.is_empty():
		return false
	# 仓库按最近保存排序。第 13 张或同名改写前，明确告诉玩家将替换的配方。
	var replacing: String = saved_library[-1].spec.name if saved_library.size() >= NlForge.MAX_SAVED else ""
	for item in saved_library:
		if item.spec.name == parsed_spec.name:
			replacing = "" if item.spec == parsed_spec else String(item.spec.name)
			break
	if replacing != "" and pending_replace != replacing:
		pending_replace = replacing
		status_lbl.text = "将覆盖仓库中的「%s」。再次点击确认，或修改配方。" % replacing
		status_lbl.add_theme_color_override("font_color", Display.GOLD)
		return false
	pending_replace = ""
	var res := NlForge.save_blueprint(parsed_spec, input.text, library_path)
	if not res.ok:
		status_lbl.text = "保存失败：" + String(res.error)
		status_lbl.add_theme_color_override("font_color", Display.RED)
		return false
	refresh_library_ui()
	status_lbl.text = "★ 已将「%s」保存到局外仓库。" % parsed_spec.name
	if DisplayServer.get_name() != "headless":
		Profile.unlock_achievement("blueprint_smith")
	return true

func apply_to_host() -> bool:
	if not is_open or parsed_spec.is_empty() or mode == "library":
		return false
	if mode == "shop":
		var price: int = NlForge.evaluate_balance(parsed_spec, _wave()).price
		if not host.can_use_forge() or host.credits < price:
			_render_spec_preview()
			return false
		if (_teaching() or auto_save.button_pressed) and not save_current_to_library():
			return false
		if not host.purchase_custom_blueprint(parsed_spec, price):
			return false
	elif not host.install_lab_spec(parsed_spec):
		status_lbl.text = host.tip
		status_lbl.add_theme_color_override("font_color", Display.RED)
		return false
	if DisplayServer.get_name() != "headless":
		Profile.unlock_achievement("blueprint_smith")
	close_modal()
	return true
