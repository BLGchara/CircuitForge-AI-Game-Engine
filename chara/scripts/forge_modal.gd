extends CanvasLayer

# 游戏内自然语言双审试制芯片交互弹窗（100% 纯 GDScript，零外部依赖，受 pattern.gd 白名单与事务回滚保护）
# 靶场和局外共用本地配方，只有黑市交易能把自制品加入战役库存。

const Display = preload("res://scripts/instruments.gd")
const NlForge = preload("res://scripts/nl_forge.gd")
const Pattern = preload("res://scripts/pattern.gd")
const Profile = preload("res://scripts/profile.gd")
const ApiAuditor = preload("res://scripts/api_auditor.gd")

var name_input := LineEdit.new()
var api_button: Button
var api_path := ApiAuditor.CONFIG_PATH
var api_only := false
var api_status := ApiAuditor.status_summary({})
var cfg := {}
var review := {}
var submitted := ""
var session_reviews := {}
var busy := false
var subdialog: Panel
var detail_lbl: Label
var handbook_lbl: Label
var glossary_index := 0
var glossary_btns: Array = []
var url_input: LineEdit
var model_input: LineEdit
var key_input: LineEdit
var test_btn: Button
var connection_lbl: Label
var test_state := ""
var provider := ""
var host: Node
var backdrop := ColorRect.new()
var card := Panel.new()
var input := LineEdit.new()
var preview_scroll: ScrollContainer
var preview_lbl: Label
var tune_panel := Panel.new()
var tune_scroll := ScrollContainer.new()
var tune_content := Control.new()
var tune_visual_btn: Button
var tune_rebalance_btn: Button
var working_spec: Dictionary = {}
var _rebuilding_sliders := false
var alternative_btn: Button
var status_lbl: Label
var forge_tab: Button
var library_tab: Button
var default_tab: Button
var warehouse_room := "player"
var default_library: Array = []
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
	if DisplayServer.get_name() == "headless":
		library_path = "user://smoke_v59_default_%d.json" % OS.get_process_id()
		api_path = "user://smoke_v59_config_%d.json" % OS.get_process_id()

func _box(bg: Color, border: Color, rad := 2, left_accent := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	if left_accent.a > 0.01:
		s.border_width_left = 3
		s.border_color = left_accent
	s.set_corner_radius_all(mini(rad, 2))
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
	var is_danger := (color == Display.RED)
	b.add_theme_color_override("font_color", Display.DIM if is_danger else Display.TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE if is_danger else Display.INK_DARK)
	b.add_theme_color_override("font_pressed_color", Color.WHITE if is_danger else Display.INK_DARK)
	b.add_theme_color_override("font_focus_color", Display.TEXT)
	b.add_theme_color_override("font_disabled_color", Display.DIM)
	var norm_box := _box(Color("1E1E20") if is_danger else Display.CARD, Color(1.0, 1.0, 1.0, 0.14), 2)
	if not is_danger and color != Display.DIM:
		norm_box.border_width_left = 3
		norm_box.border_color = Color(color, 0.78)
	var hov_bg := Display.RED if is_danger else Display.EF_YELLOW
	var prs_bg := Color("B83B44") if is_danger else Display.EF_YELLOW_PRESSED
	b.add_theme_stylebox_override("normal", norm_box)
	b.add_theme_stylebox_override("hover", _box(hov_bg, hov_bg, 2))
	b.add_theme_stylebox_override("pressed", _box(prs_bg, prs_bg, 2))
	b.add_theme_stylebox_override("focus", _box(Display.CARD, Display.EF_YELLOW, 2))
	b.add_theme_stylebox_override("disabled", _box(Display.SURFACE_SUB, Color(1.0, 1.0, 1.0, 0.08), 2))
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
	backdrop.color = Color("080808e8")
	backdrop.size = Vector2(1280, 720)
	add_child(backdrop)
	card.position = Vector2(140, 38)
	card.size = Vector2(1000, 644)
	var card_sb := _box(Display.PANEL, Color(1.0, 1.0, 1.0, 0.14), 2)
	card_sb.border_width_top = 3
	card_sb.border_color = Display.EF_YELLOW
	card.add_theme_stylebox_override("panel", card_sb)
	backdrop.add_child(card)
	default_tab = _button(card, "🏛 默认试制库（4）", Rect2(24, 20, 174, 40), Display.GOLD, show_default_library)
	library_tab = _button(card, "", Rect2(206, 20, 212, 40), Display.IRIS, show_library)
	forge_tab = _button(card, "✨ 现场打造试制", Rect2(426, 20, 152, 40), Display.MINT, show_forge)
	api_button = _button(card, "○ API 未配置", Rect2(586, 20, 134, 40), Display.DIM, show_api_config)
	page_title = _label(card, "", Rect2(726, 22, 130, 42), Display.GOLD, 13)
	page_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_button(card, "关闭  Esc", Rect2(862, 20, 114, 40), Display.DIM, close_modal)
	for container in [forge_page, lib_row]:
		container.position = Vector2(24, 80)
		container.size = Vector2(952, 478)
		card.add_child(container)
	status_lbl = _label(card, "", Rect2(24, 578, 450, 54), Display.MINT, 13)
	_field(forge_page, name_input, "自命名(选填)", Rect2(0, 0, 148, 46), 5)
	_field(forge_page, input, NlForge.EXAMPLES[4], Rect2(160, 0, 636, 46), 300)
	_button(forge_page, "📖 术语手册", Rect2(808, 0, 144, 46), Display.CYAN, show_glossary)
	for field in [name_input, input]:
		field.text_changed.connect(func(_t): refresh_parse())
	var captions := ["炎星爆裂", "折光绕柱", "星环雨", "紫晶融合", "五向环爆", "寒冰路径"]
	for i in captions.size():
		_button(forge_page, "模板 · " + captions[i], Rect2(i * 125, 60, 118, 38), Display.CYAN, _use_prompt.bind(NlForge.EXAMPLES[i]))
	_button(forge_page, "🤖 ECHO 灵感生成", Rect2(750, 60, 202, 38), Display.GOLD, _inspire)
	preview_lbl = _report_area(forge_page, Rect2(0, 106, 952, 342))
	preview_scroll = preview_lbl.get_parent() as ScrollContainer
	_build_tune_panel()
	alternative_btn = _button(forge_page, "✨ 采纳近似平替", Rect2(694, 452, 258, 38), Display.MINT, _adopt_alternative)
	alternative_btn.hide()
	auto_save.text = "购买时同步保存至局外仓库"
	auto_save.position = Vector2(0, 458)
	auto_save.add_theme_font_override("font", host.font)
	forge_page.add_child(auto_save)
	save_btn = _button(card, "保存到仓库", Rect2(478, 576, 226, 46), Display.GOLD, save_current_to_library)
	install_btn = _button(card, "", Rect2(716, 576, 260, 46), Display.MINT, _primary)

func _field(parent: Control, edit: LineEdit, hint: String, rect: Rect2, limit: int) -> void:
	edit.position = rect.position
	edit.size = rect.size
	edit.max_length = limit
	edit.placeholder_text = hint
	edit.add_theme_font_override("font", host.font)
	edit.add_theme_font_size_override("font_size", 15)
	edit.add_theme_color_override("font_color", Display.TEXT)
	edit.add_theme_stylebox_override("normal", _box(Display.FIELD, Color(1.0, 1.0, 1.0, 0.15), 2))
	edit.add_theme_stylebox_override("focus", _box(Display.FIELD, Display.EF_YELLOW, 2))
	parent.add_child(edit)

func _report_area(parent: Control, rect: Rect2) -> Label:
	var scroll := ScrollContainer.new()
	scroll.position = rect.position
	scroll.size = rect.size
	# B 润暗房护眼雾钛阅读视口，长时间看审核细则与配方零眩光
	scroll.add_theme_stylebox_override("panel", _box(Display.SURFACE_ELEV, Display.PORCELAIN_BORDER, 2))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var label := _label(scroll, "", Rect2(), Display.READ_BODY, 14)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_constant_override("line_spacing", 5)
	return label

func _build_tune_panel() -> void:
	tune_panel.position = Vector2(0, 294)
	tune_panel.size = Vector2(952, 154)
	var tp_sb := _box(Display.SURFACE_SUB, Color(1.0, 1.0, 1.0, 0.14), 2)
	tp_sb.border_width_top = 2
	tp_sb.border_color = Color(Display.EF_YELLOW, 0.72)
	tune_panel.add_theme_stylebox_override("panel", tp_sb)
	forge_page.add_child(tune_panel)
	_label(tune_panel, "🎛 实时参数微调 · 拖动滑条即刻 36 帧重测（纯外观 0W 免费）", Rect2(10, 4, 520, 22), Display.EF_YELLOW, 12)
	tune_visual_btn = _button(tune_panel, "✨ 定制弹幕外观 (0W)", Rect2(620, 3, 174, 24), Display.IRIS, toggle_visual_step)
	tune_visual_btn.add_theme_font_size_override("font_size", 11)
	tune_rebalance_btn = _button(tune_panel, "🤖 AI 自动调平", Rect2(802, 3, 140, 24), Display.GOLD, _trigger_rebalance)
	tune_rebalance_btn.add_theme_font_size_override("font_size", 11)
	tune_scroll.position = Vector2(6, 30)
	tune_scroll.size = Vector2(940, 118)
	tune_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tune_scroll.add_theme_stylebox_override("panel", _box(Display.FIELD, Color(1.0, 1.0, 1.0, 0.08), 2))
	tune_panel.add_child(tune_scroll)
	tune_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tune_scroll.add_child(tune_content)
	tune_panel.hide()

func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color("2A2A2E")
	track.set_corner_radius_all(2)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = Display.EF_YELLOW
	fill.set_corner_radius_all(2)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	var fill_hl := fill.duplicate()
	fill_hl.bg_color = Color("FFF066")
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hl)

func _param_step_size(key: String) -> float:
	if key in ["count", "cost", "angle", "degrees", "radius", "rpm", "amp"]:
		return 1.0
	if key in ["ratio", "power", "strength", "scale"]:
		return 0.05
	return 0.1

func _format_param_value(key: String, val: float, lo: float, hi: float) -> String:
	if key in ["ratio", "power", "strength"]:
		return "%d%% [%d–%d%%]" % [roundi(val * 100.0), roundi(lo * 100.0), roundi(hi * 100.0)]
	if key == "seconds":
		return "%.1fs [%.1f–%.1f]" % [val, lo, hi]
	if key in ["count", "cost"]:
		return "%d [%d–%d]" % [roundi(val), roundi(lo), roundi(hi)]
	if key in ["angle", "degrees"]:
		return "%d° [%d–%d]" % [roundi(val), roundi(lo), roundi(hi)]
	if key in ["radius", "rpm", "amp"]:
		return "%d [%d–%d]" % [roundi(val), roundi(lo), roundi(hi)]
	if key in ["factor", "gain", "range_scale", "scale"]:
		return "×%.2f [%.2f–%.2f]" % [val, lo, hi]
	return "%.1f [%.1f–%.1f]" % [val, lo, hi]

func _find_visual_step_idx(spec: Dictionary) -> int:
	var steps: Array = spec.get("steps", [])
	for i in steps.size():
		if steps[i] is Dictionary and String(steps[i].get("op", "")) == "visual":
			return i
	return -1

func _rebuild_tune_controls() -> void:
	_rebuilding_sliders = true
	for ch in tune_content.get_children():
		tune_content.remove_child(ch)
		ch.queue_free()
	var can_tune := not working_spec.is_empty() and working_spec.get("steps") is Array and not _teaching() and not busy
	tune_panel.visible = can_tune
	if is_instance_valid(preview_scroll):
		preview_scroll.size.y = 182.0 if can_tune else 342.0
	if not can_tune:
		_rebuilding_sliders = false
		return
	var vis_idx := _find_visual_step_idx(working_spec)
	var steps: Array = working_spec.steps
	var non_vis_count := 0
	for st in steps:
		if st is Dictionary and String(st.get("op", "")) != "visual":
			non_vis_count += 1
	tune_visual_btn.text = "✕ 移除外观 (0W)" if (vis_idx >= 0 and non_vis_count >= 1) else ("✦ 外观已启用 (0W)" if vis_idx >= 0 else "✨ 定制弹幕外观 (0W)")
	tune_visual_btn.disabled = (vis_idx >= 0 and non_vis_count == 0)
	tune_rebalance_btn.disabled = (review.get("audit_status", "") != "overpowered")
	var y_cursor := 6.0
	if vis_idx >= 0:
		var vs: Dictionary = steps[vis_idx]
		var vr: Dictionary = Pattern.RULES.visual
		var attrs := [["shape", "外形", 224.0], ["palette", "配色", 214.0], ["accent", "叠饰", 224.0], ["trail_fx", "尾迹", 224.0]]
		var vx := 8.0
		for info in attrs:
			var akey: String = info[0]
			var albl: String = info[1]
			var aw: float = info[2]
			var cur_name: String = str(vr[akey].get(vs.get(akey, ""), ""))
			var vb := _button(tune_content, "%s: %s ▸" % [albl, cur_name], Rect2(vx, y_cursor, aw, 26), Display.IRIS, cycle_visual_attr.bind(akey))
			vb.add_theme_font_size_override("font_size", 11)
			vx += aw + 6.0
		y_cursor += 32.0
	var slider_items: Array = []
	for si in steps.size():
		var st: Dictionary = steps[si]
		var op := String(st.get("op", ""))
		if not Pattern.RULES.has(op):
			continue
		var rules: Dictionary = Pattern.RULES[op]
		for key in rules:
			if rules[key] is Dictionary or not st.has(key):
				continue
			var span: Array = rules[key]
			slider_items.append({"si": si, "op": op, "key": key, "lo": float(span[0]), "hi": float(span[1]), "val": float(st[key])})
	if slider_items.is_empty():
		_label(tune_content, "当前配方仅含无参动作 · 可点右上角「✨ 定制弹幕外观 (0W)」自由换装，或直接装入试射。", Rect2(12, y_cursor + 8, 900, 26), Display.DIM, 12)
		y_cursor += 38.0
	else:
		var col_w := 452.0
		for idx in slider_items.size():
			var it: Dictionary = slider_items[idx]
			var col := idx % 2
			var row := idx / 2
			var rx := 8.0 + float(col) * (col_w + 10.0)
			var ry := y_cursor + float(row) * 30.0
			var title_s := "%s · %s" % [Pattern.TITLES.get(it.op, it.op), Pattern.PARAM_NAMES.get(it.key, it.key)]
			_label(tune_content, title_s, Rect2(rx, ry + 3, 134, 22), Display.EF_YELLOW if it.op == "visual" else Display.TEXT, 11)
			var sl := HSlider.new()
			sl.position = Vector2(rx + 136, ry + 5)
			sl.size = Vector2(182, 18)
			sl.min_value = it.lo
			sl.max_value = it.hi
			sl.step = _param_step_size(it.key)
			sl.value = it.val
			_style_slider(sl)
			tune_content.add_child(sl)
			var val_lbl := _label(tune_content, _format_param_value(it.key, it.val, it.lo, it.hi), Rect2(rx + 322, ry + 3, 128, 22), Display.EF_YELLOW, 11)
			sl.value_changed.connect(_on_slider_changed.bind(int(it.si), String(it.key), float(it.lo), float(it.hi), val_lbl))
		y_cursor += float(ceili(float(slider_items.size()) / 2.0)) * 30.0 + 6.0
	tune_content.custom_minimum_size = Vector2(924, maxf(108.0, y_cursor))
	_rebuilding_sliders = false

func _on_slider_changed(new_val: float, step_idx: int, key: String, lo: float, hi: float, val_lbl: Label) -> void:
	if _rebuilding_sliders or not _can_create():
		return
	var whole := key in ["count", "cost"]
	var v: Variant = clampi(roundi(new_val), roundi(lo), roundi(hi)) if whole else snappedf(clampf(new_val, lo, hi), 0.01)
	if is_instance_valid(val_lbl):
		val_lbl.text = _format_param_value(key, float(v), lo, hi)
	tune_param(step_idx, key, v, false)

func tune_param(step_idx: int, key: String, value: Variant, rebuild := true) -> bool:
	if not _can_create() or working_spec.is_empty() or not (working_spec.get("steps") is Array):
		return false
	if step_idx < 0 or step_idx >= working_spec.steps.size():
		return false
	var step: Dictionary = working_spec.steps[step_idx]
	var op := String(step.get("op", ""))
	if not Pattern.RULES.has(op) or not Pattern.RULES[op].has(key):
		return false
	var rule: Variant = Pattern.RULES[op][key]
	if rule is Dictionary:
		if not rule.has(str(value)):
			return false
		step[key] = str(value)
	else:
		var whole := key in ["count", "cost"]
		var lo := float(rule[0])
		var hi := float(rule[1])
		step[key] = clampi(roundi(float(value)), roundi(lo), roundi(hi)) if whole else snappedf(clampf(float(value), lo, hi), 0.01)
	_re_audit_working_spec(rebuild)
	return true

func cycle_visual_attr(attr: String) -> bool:
	if not _can_create() or working_spec.is_empty():
		return false
	var vi := _find_visual_step_idx(working_spec)
	if vi < 0 or not Pattern.RULES.visual.has(attr):
		return false
	var opts: Array = Pattern.RULES.visual[attr].keys()
	var cur := String(working_spec.steps[vi].get(attr, opts[0]))
	var nxt := String(opts[(opts.find(cur) + 1) % opts.size()])
	return tune_param(vi, attr, nxt, true)

func toggle_visual_step() -> bool:
	if not _can_create() or working_spec.is_empty() or not (working_spec.get("steps") is Array):
		return false
	var vi := _find_visual_step_idx(working_spec)
	if vi >= 0:
		if working_spec.steps.size() <= 1:
			return false
		working_spec.steps.remove_at(vi)
	else:
		working_spec.steps.append({"op":"visual","shape":"petal","accent":"none","palette":"sakura","trail_fx":"petals","scale":1.05,"spin":2.4})
	_re_audit_working_spec(true)
	return true

func _trigger_rebalance() -> void:
	if not _can_create() or working_spec.is_empty():
		return
	if review.get("audit_status") == "overpowered" and review.get("tuned_audit", {}).get("ok", false):
		review = review.tuned_audit
		working_spec = review.spec.duplicate(true)
		review.prompt = input.text.strip_edges()
		review.prompt_hash = NlForge.prompt_hash(review.spec.name, review.prompt)
		_render_review(true)

func _re_audit_working_spec(rebuild_sliders := true) -> void:
	var src := String(review.get("audit_source", "local"))
	var base_note := String(review.get("ai_note", ""))
	if "参数已手调" not in base_note:
		base_note = (base_note + " 参数已手调并经本机 36 帧实时重测。").strip_edges()
	var audited := NlForge.audit_spec(working_spec, _wave(), src, base_note)
	if audited.has("spec"):
		audited.prompt = input.text.strip_edges()
		audited.prompt_hash = NlForge.prompt_hash(audited.spec.name, audited.prompt)
		working_spec = audited.spec.duplicate(true)
	review = audited
	_render_review(rebuild_sliders)

func _teaching() -> bool:
	return mode == "shop" and host.tutorial_mode

func _wave() -> int:
	return maxi(3, host.wave) if mode == "shop" else 3

func _can_create() -> bool:
	return is_open and mode in ["lab","shop"] and forge_page.visible and not busy and not is_instance_valid(subdialog)

func _use_prompt(prompt: String) -> void:
	if _can_create():
		input.text = prompt
		refresh_parse()

func _inspire() -> void:
	if _can_create():
		synth_seq += 1
		var syn := NlForge.synthesize_for_board(host.board, synth_seq)
		if syn.ok:
			_use_prompt(syn.prompt)
			status_lbl.text = syn.rationale

func reload_api_config() -> void:
	cfg = ApiAuditor.load_config(api_path)
	_refresh_api_status()

func open_api_config_standalone() -> void:
	if is_open:
		return
	api_only = true
	mode = "api"
	is_open = true
	reload_api_config()
	show_api_config()
	visible = true

func open_modal(context := "lab") -> void:
	if is_open or context not in ["lab", "shop", "library"]:
		return
	if host.has_method("can_use_forge"):
		if context != "shop" or not host.can_use_forge():
			return
	elif context == "shop" or (context == "lab" and not host.has_method("install_lab_spec")):
		return
	mode = context
	card.show()
	is_open = true
	visible = true
	page = 0
	warehouse_room = "player"
	parsed_spec = {}
	working_spec = {}
	review = {}
	forge_tab.visible = mode != "library"
	api_button.visible = mode != "library" and not _teaching()
	if api_button.visible:
		reload_api_config()
	if mode != "library":
		host.stop_beam()
		if host.has_method("latch_fire_release"):
			host.latch_fire_release()
		elif "blocked_click" in host:
			host.blocked_click = true
		prev_editing = host.editing
		host.editing = true
	if _teaching():
		name_input.text = ""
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
	for pair in [[default_tab, Display.EF_YELLOW], [forge_tab, Display.EF_YELLOW], [library_tab, Display.EF_YELLOW]]:
		var btn: Button = pair[0]
		if btn == active_tab:
			var act_box := _box(Display.EF_YELLOW, Display.EF_YELLOW, 2)
			btn.add_theme_stylebox_override("disabled", act_box)
			btn.add_theme_color_override("font_disabled_color", Display.INK_DARK)
		else:
			btn.add_theme_stylebox_override("disabled", _box(Display.SURFACE_SUB, Color(1.0, 1.0, 1.0, 0.08), 2))
			btn.add_theme_color_override("font_disabled_color", Display.DIM)

func show_forge() -> void:
	if not is_open or mode == "library" or busy or is_instance_valid(subdialog):
		return
	lib_row.hide()
	forge_page.show()
	forge_tab.disabled = true
	library_tab.disabled = _teaching()
	default_tab.disabled = _teaching()
	_sync_tab_styles(forge_tab)
	auto_save.visible = mode == "shop"
	save_btn.visible = not _teaching()
	install_btn.visible = mode != "library"
	page_title.text = "🪙 %dG · ✦%d/6" % [host.credits, host.wildcard_cores] if mode == "shop" else "自由靶场 · 免费试射"
	refresh_parse()
	input.grab_focus()

func show_default_library() -> void:
	_show_warehouse("default", true)

func show_library(reload_saved := true) -> void:
	_show_warehouse("player", reload_saved)

func _show_warehouse(room: String, reload_saved: bool) -> void:
	if not is_open or _teaching() or busy or is_instance_valid(subdialog):
		return
	if warehouse_room != room:
		warehouse_room = room
		page = 0
	if room == "default" and default_library.is_empty():
		default_library = NlForge.default_library()
	input.release_focus()
	forge_page.hide()
	save_btn.hide()
	install_btn.hide()
	lib_row.show()
	default_tab.disabled = room == "default"
	library_tab.disabled = room == "player"
	forge_tab.disabled = mode == "library"
	_sync_tab_styles(default_tab if room == "default" else library_tab)
	pending_delete = ""
	refresh_library_ui(reload_saved)
	status_lbl.size.x = 625
	status_lbl.text = "只读仓库 · 前往「自由训练靶场」可打造、修改、删除或配置外接 API 审核。" if mode == "library" else "仓库跨局保存 · 仅过审配方可试射或购买。"
	if room == "default":
		status_lbl.text = "🔒 默认试制 · 不可删　不会占用自制仓库的 20 个位置。"
	status_lbl.add_theme_color_override("font_color", Display.DIM)

func _input(event: InputEvent) -> void:
	# 在 LineEdit 处理按键之前关闭弹窗，避免同一次 Esc 传到下层菜单。
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		handle_escape()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()

func handle_escape() -> void:
	if is_instance_valid(subdialog):
		_close_subdialog()
	else:
		close_modal()

func close_modal() -> void:
	if not is_open:
		return
	is_open = false
	_dispose_subdialog()
	if busy:
		busy = false
		for child in get_children():
			if child is HTTPRequest:
				child.cancel_request()
				child.queue_free()
	if is_instance_valid(input):
		input.release_focus()
	visible = false
	if api_only:
		api_only = false
		return
	if mode != "library":
		host.editing = prev_editing
		if host.has_method("latch_fire_release"):
			host.latch_fire_release()
		else:
			host.blocked_click = true

func _turn_page(offset: int) -> void:
	page += offset
	_show_warehouse(warehouse_room, false)

func _warehouse_items() -> Array:
	return default_library if warehouse_room == "default" else saved_library

func _sorted_library_view() -> Array:
	var items := _warehouse_items()
	if mode != "shop":
		return items
	var ranked: Array = []
	for idx in items.size():
		var item: Dictionary = items[idx]
		var usable := NlForge.is_entry_usable(item)
		var tier := 3
		var miss_n := 999
		var gold_gap := 99999
		var wc_used := 99
		var price := 9999
		if usable:
			var cs: Dictionary = host.blueprint_craft_status(item.spec)
			price = int(cs.get("price", 0))
			wc_used = int(cs.get("wildcards_total", 0))
			if bool(cs.get("already_owned", false)):
				tier = 2
				miss_n = 0
			elif bool(cs.get("ok", false)):
				tier = 0
				miss_n = 0
				gold_gap = 0
			else:
				tier = 1
				miss_n = int(cs.get("missing_count", 99))
				gold_gap = maxi(0, price - int(host.credits))
		ranked.append({"item": item, "tier": tier, "miss": miss_n, "gap": gold_gap, "wc": wc_used, "price": price, "idx": idx})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.tier != b.tier: return a.tier < b.tier
		if a.miss != b.miss: return a.miss < b.miss
		if a.gap != b.gap: return a.gap < b.gap
		if a.wc != b.wc: return a.wc < b.wc
		if a.price != b.price: return a.price < b.price
		return a.idx < b.idx
	)
	var out: Array = []
	for r in ranked:
		out.append(r.item)
	return out

func refresh_library_ui(reload_saved := true) -> void:
	if reload_saved:
		saved_library = NlForge.load_library(library_path)
		library_tab.text = "📦 自制仓库（%d/%d）" % [saved_library.size(), NlForge.MAX_SAVED]
		if host.has_method("refresh_blueprints"):
			host.refresh_blueprints(saved_library)
	if not lib_row.visible:
		return
	for ch in lib_row.get_children():
		lib_row.remove_child(ch)
		ch.queue_free()
	var view_list := _sorted_library_view()
	var pages := maxi(1, ceili(float(view_list.size()) / PAGE_SIZE))
	page = clampi(page, 0, pages - 1)
	page_title.text = ("%d/%d页 · %dG · ✦%d/6" % [page + 1, pages, host.credits, host.wildcard_cores]) if mode == "shop" else ("%d / %d 页" % [page + 1, pages])
	_button(lib_row, "◀ 上一页", Rect2(670, 496, 132, 44), Display.CYAN, _turn_page.bind(-1)).disabled = page == 0
	_button(lib_row, "下一页 ▶", Rect2(818, 496, 134, 44), Display.CYAN, _turn_page.bind(1)).disabled = page + 1 >= pages
	if view_list.is_empty():
		_label(lib_row, "自制仓库尚空（上限 20 枚）", Rect2(146, 108, 660, 36), Display.IRIS, 17)
		_label(lib_row, "「默认试制库」提供星环、霜痕、风铃与紫晶裂变。", Rect2(146, 154, 660, 36), Display.DIM, 13)
	for i in range(page * PAGE_SIZE, mini((page + 1) * PAGE_SIZE, view_list.size())):
		_draw_library_item(view_list[i], i % PAGE_SIZE)

func _badge(item: Dictionary) -> String:
	if item.get("is_default", false):
		return "🔒 默认试制 · 不可删"
	if item.audit_status == "unaudited":
		return "⏳ 未审核草稿"
	return "🌐 外接审核" if item.audit_source == "api" else "🛡 本地审核"

func _draw_library_item(item: Dictionary, index: int) -> void:
	var usable := NlForge.is_entry_usable(item)
	var d := NlForge.describe_spec(item.spec, _wave()) if usable else {}
	var tint := (Display.GOLD if d.single_use else Display.IRIS) if usable else Display.DIM
	var tile := Panel.new()
	tile.position = Vector2((index % 2) * 482, (index / 2) * 160)
	tile.size = Vector2(470, 148)
	tile.add_theme_stylebox_override("panel", _box(Display.FIELD, Color(tint, 0.6)))
	lib_row.add_child(tile)
	var title := "「%s」  %s" % [item.name, d.rarity if usable else "未审核 · 仅文本"]
	_label(tile, title, Rect2(10, 8, 285, 26), tint, 15)
	_label(tile, _badge(item), Rect2(320, 10, 146, 26), Display.MINT if usable else Display.DIM, 13)
	if usable:
		_label(tile, "定瓦 %dW  ·  %s" % [item.spec.watts, String(d.get("recipe_text", "%dG" % d.price))], Rect2(15, 35, 442, 22), Display.GOLD, 12)
	var summary := _label(tile, d.chain_text if usable else NlForge.sanitize_player_text(item.prompt), Rect2(15, 56 if usable else 42, 436, 40), Display.TEXT if usable else Display.DIM, 13)
	summary.max_lines_visible = 2
	summary.clip_text = true
	summary.tooltip_text = d.chain_text + "\n" + d.effect_text if usable else summary.text
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	if mode == "lab" and warehouse_room == "player":
		_button(tile, "载入编辑", Rect2(14, 100, 106, 34), Display.CYAN, _load_item.bind(item, false))
		_button(tile, "确认删除" if pending_delete == item.name else "删除", Rect2(130, 100, 98, 34), Display.RED, _delete_item.bind(item.name))
	else:
		_button(tile, "查看详情", Rect2(14, 100, 146, 34), Display.CYAN, show_details.bind(item))
	if mode == "library":
		return
	var caption := "装入试射" if usable else "未审核·不可试射"
	var blocked := not usable
	if mode == "shop":
		caption = "未审核·不可合成"
		if usable:
			var cs: Dictionary = host.blueprint_craft_status(item.spec)
			if bool(cs.already_owned):
				caption = "✓ 已持有（本局常驻）"
				blocked = true
			elif bool(cs.ok):
				var sub_n := int(cs.get("wildcards_for_mods", 0))
				caption = ("⚙ 合成（✦抵%d芯·%dG）" % [sub_n, d.price]) if sub_n > 0 else ("⚙ 合成 %dG" % d.price)
				blocked = false
			else:
				caption = "缺：" + String(cs.reason)
				blocked = true
			summary.tooltip_text += "\n合成材料：" + String(d.get("recipe_text", ""))
	var action := _button(tile, caption, Rect2(238, 100, 218, 34), Display.MINT, _load_item.bind(item, true))
	action.disabled = blocked

func _load_item(item: Dictionary, primary: bool) -> void:
	if not is_open or not lib_row.visible or is_instance_valid(subdialog) or _teaching() or item not in _warehouse_items():
		return
	if mode == "library" or (not primary and (mode == "shop" or warehouse_room == "default")):
		show_details(item)
		return
	if primary:
		if not NlForge.is_entry_usable(item):
			return
		if mode == "shop":
			if item.spec not in host.shop_blueprints:
				return
			var price: int = NlForge.evaluate_balance(item.spec, _wave()).price
			if not host.purchase_custom_blueprint(item.spec, price):
				return
		elif not host.install_lab_spec(item.spec):
			status_lbl.text = host.tip
			return
		close_modal()
	elif mode == "lab":
		input.text = item.prompt
		name_input.text = item.name
		show_forge()

func _delete_item(key: String) -> void:
	if warehouse_room != "player" or mode != "lab" or not is_open or not lib_row.visible or is_instance_valid(subdialog):
		return
	if pending_delete == key:
		NlForge.delete_blueprint(key, library_path, warehouse_room)
		pending_delete = ""
	else:
		pending_delete = key
	refresh_library_ui()

func _report(item: Dictionary) -> String:
	if item.audit_status == "unaudited":
		return "\n⏳ 未审核草稿　「%s」　未审核 · 仅文本\n\n未识别词　%s\n\n原始描述　%s" % [item.name, NlForge.sanitize_player_text("、".join(item.unknown_terms)), NlForge.sanitize_player_text(item.prompt)]
	var d := NlForge.describe_spec(item.spec, _wave())
	var r: Dictionary = item.audit_report
	var lines := PackedStringArray()
	lines.append("\n%s　「%s」　%s　·　创新 %s　·　%s" % [_badge(item), d.name, d.rarity, r.grade, d.usage])
	lines.append("动作链　" + d.chain_text)
	lines.append("效果　" + d.effect_text)
	lines.append("合成材料　" + String(d.get("recipe_text", "🪙 %dG" % d.price)))
	var pa_sum := String(d.get("purchase_audit", {}).get("summary", ""))
	if pa_sum != "":
		lines.append(pa_sum)
	lines.append("\n36 帧实射　单体 ×%.2f　群伤 ×%.2f　峰值 %d 颗　耗时 %.2f ms" % [r.single_ratio, r.aoe_ratio, r.peak_shots, r.sim_ms])
	lines.append("裸枪 → 试制　主靶 %.1f → %.1f　　三靶合计 %.1f → %.1f" % [r.base_single_dmg, r.mod_single_dmg, r.base_total_dmg, r.mod_total_dmg])
	if item.get("is_default", false):
		lines.append("默认功耗 %dW" % int(item.spec.watts))
	else:
		lines.append(NlForge.balance_summary(d))
	lines.append(d.balance_note)
	if item.get("ai_note", "") != "":
		lines.append("AI 说明　" + NlForge.sanitize_player_text(str(item.ai_note)))
	if item.has("prompt") and not item.has("ok"):
		lines.append("\n原始描述　" + NlForge.sanitize_player_text(str(item.prompt)))
	return "\n".join(lines)

func _signature() -> String:
	return NlForge.prompt_hash(NlForge.resolve_name(name_input.text, input.text), input.text)

func _matching_entry() -> Dictionary:
	var name := NlForge.resolve_name(name_input.text, input.text)
	for item in saved_library:
		if (name.is_empty() or name == item.name) and NlForge.prompt_hash(item.name, input.text) == item.prompt_hash:
			return item
	return {}

func refresh_parse() -> void:
	if not _can_create():
		return
	submitted = _signature()
	var existing := _matching_entry()
	if not _teaching() and NlForge.is_entry_usable(existing):
		review = NlForge.audit_spec(existing.spec, _wave(), existing.audit_source, existing.ai_note)
	elif not _teaching() and session_reviews.has(submitted):
		var prior: Dictionary = session_reviews[submitted]
		review = NlForge.audit_spec(prior.spec, _wave(), prior.audit_source, prior.ai_note)
	else:
		review = NlForge.parse(input.text, name_input.text, _wave())
	working_spec = review.spec.duplicate(true) if review.has("spec") and review.spec is Dictionary else {}
	_render_review(true)

func _adopt_alternative() -> void:
	if not _can_create() or submitted != _signature() or review.get("audit_status") != "needs_external":
		return
	if review.get("suggestions", []).is_empty():
		return
	var choice: Dictionary = review.suggestions[0]
	var prior: Dictionary = choice.audit
	if not NlForge.is_entry_usable(prior):
		return
	var checked := NlForge.audit_spec(prior.spec, _wave(), prior.audit_source, prior.ai_note)
	if not checked.ok:
		status_lbl.text = "这套平替暂时未通过复审，原提案已保留。"
		return
	name_input.text = checked.spec.name
	input.text = choice.prompt
	submitted = _signature()
	review = checked
	review.prompt_hash = NlForge.prompt_hash(checked.spec.name, input.text)
	working_spec = review.spec.duplicate(true)
	_render_review(true)

const BOUNDARY_GUIDE := "玩法 1–6 步 · 总分支 ≤ 12 · 同屏峰值 ≤ 48 颗 · 单体 ≤ ×3.10 · 群伤 ≤ ×3.60 · 附加状态 ≤ 3 种 · 纯外观 0W 免费"

func _render_review(rebuild_sliders := true) -> void:
	parsed_spec = {}
	pending_replace = ""
	status_lbl.size.x = 448
	status_lbl.add_theme_color_override("font_color", Display.GOLD)
	auto_save.visible = false
	save_btn.visible = false
	install_btn.visible = false
	alternative_btn.hide()
	if rebuild_sliders:
		preview_lbl.get_parent().scroll_vertical = 0
	var existing := _matching_entry()
	if review.audit_status == "needs_external":
		working_spec = {}
		preview_lbl.text = "\n💡 创意提案（需补全或外接审核）\n\n❌ 未通过原因　" + review.error + "\n📐 边界条件　" + BOUNDARY_GUIDE + "\n\n可保留原始描述为草稿（不可试射/合成），或提交外接审核（会发送名称与描述）。"
		if not review.get("suggestions", []).is_empty():
			var option: Dictionary = review.suggestions[0]
			preview_lbl.text += "\n\n✨ %s　%s\n替代配方　%s" % [option.label, option.reason, option.prompt]
			alternative_btn.visible = true
			alternative_btn.disabled = busy
		status_lbl.text = "已保存同名草稿，可修改或申请审核。" if not existing.is_empty() else "本地规则无法完整表达，请修改描述或申请审核。"
		save_btn.visible = not _teaching()
		save_btn.disabled = not existing.is_empty() or busy
		save_btn.text = "💡 保存创意提案草稿"
		install_btn.visible = not _teaching()
		install_btn.disabled = busy
		install_btn.text = "审核中…" if busy else "🌐 申请外接审核"
	elif review.audit_status == "overpowered":
		if working_spec.is_empty() and review.has("spec"):
			working_spec = review.spec.duplicate(true)
		preview_lbl.text = "\n⚠ 超出平衡边界　" + review.error + "\n📐 边界条件　" + BOUNDARY_GUIDE + _report(review) + "\n" + review.changes_text
		install_btn.visible = review.tuned_audit.ok
		install_btn.disabled = false
		install_btn.text = "🤖 采纳 AI 自动调平"
		if review.tuned_audit.ok:
			var tuned: Dictionary = review.tuned_audit
			preview_lbl.text += "\n调平后　单体 ×%.2f　群伤 ×%.2f　%d W　%d G" % [tuned.single_ratio, tuned.aoe_ratio, tuned.watts, tuned.price]
			status_lbl.text = "可拖动下方滑条手动降档，或点 AI 自动调平：" + NlForge.describe_spec(review.tuned_spec).chain_text
		else:
			status_lbl.text = "自动调平未收敛，请拖动下方滑条降低数量或伤害比例。"
	elif review.ok:
		review.prompt = input.text.strip_edges()
		review.prompt_hash = NlForge.prompt_hash(review.spec.name, review.prompt)
		if working_spec.is_empty():
			working_spec = review.spec.duplicate(true)
		if review.audit_source == "api" or not review.ai_note.is_empty():
			if session_reviews.size() >= 12 and not session_reviews.has(submitted):
				session_reviews.erase(session_reviews.keys()[0])
			session_reviews[submitted] = review.duplicate(true)
		parsed_spec = review.spec.duplicate(true)
		preview_lbl.text = _report(review)
		status_lbl.add_theme_color_override("font_color", Display.MINT)
		var saved: bool = NlForge.is_entry_usable(existing) and existing.spec_hash == review.spec_hash
		status_lbl.text = "同名同文已过审并保存，无需重复申请。" if saved else "已过审 · 可直接拖动下方滑条微调，或保存/装入。"
		save_btn.visible = not _teaching()
		save_btn.disabled = saved
		save_btn.text = "已保存" if saved else "保存到仓库"
		install_btn.visible = true
		install_btn.disabled = false
		install_btn.text = "装入试射"
		if mode == "shop":
			var conflict := saved_library.size() >= NlForge.MAX_SAVED or saved_library.any(func(item): return item.name == parsed_spec.name)
			auto_save.visible = not saved and not conflict
			if _teaching():
				auto_save.button_pressed = not conflict
			if conflict and not saved:
				status_lbl.text = "同名或满仓 · 本次仅合成入当前战役库存，仓库原件保留。"
			var cs: Dictionary = host.blueprint_craft_status(parsed_spec)
			if bool(cs.already_owned):
				status_lbl.text = "你已持有「%s」（本局常驻复用，无需重复合成）" % parsed_spec.name
				install_btn.disabled = true
				install_btn.text = "✓ 已持有（本局常驻）"
			elif bool(cs.ok):
				install_btn.disabled = false
				var sub_w := int(cs.get("wildcards_for_mods", 0))
				install_btn.text = ("⚙ 合成（✦抵%d芯·%dG）" % [sub_w, review.price]) if sub_w > 0 else ("⚙ 合成并入库（%d G）" % review.price)
				if sub_w > 0:
					status_lbl.text = "✦ 将自动使用 %d 枚万能核心抵扣缺失模块！" % sub_w
			else:
				install_btn.disabled = true
				install_btn.text = "缺：" + String(cs.reason)
				status_lbl.text = "合成需要：" + String(cs.recipe.summary)
	else:
		if not review.has("spec") and working_spec.is_empty():
			working_spec = {}
		preview_lbl.text = "\n❌ 未通过审核\n\n原因　" + review.error + "\n📐 边界条件　" + BOUNDARY_GUIDE
		status_lbl.text = "请调整参数或描述，保持在边界条件以内。"
	if rebuild_sliders:
		_rebuild_tune_controls()
	elif is_instance_valid(tune_rebalance_btn):
		tune_rebalance_btn.disabled = (review.get("audit_status", "") != "overpowered")

func _primary() -> void:
	if not _can_create() or submitted != _signature() or install_btn.disabled:
		return
	match review.audit_status:
		"needs_external": _request_audit()
		"overpowered":
			if review.tuned_audit.ok:
				review = review.tuned_audit
				working_spec = review.spec.duplicate(true)
				_render_review(true)
		"approved": apply_to_host()

func save_current_to_library() -> bool:
	if not _can_create() or submitted != _signature():
		return false
	var draft: bool = review.get("audit_status") == "needs_external"
	if not draft and (not NlForge.is_entry_usable(review) or parsed_spec != review.spec):
		return false
	if draft and _teaching():
		return false
	var name: String = NlForge.resolve_name(name_input.text, input.text, "未审稿") if draft else parsed_spec.name
	var replacing: String = saved_library[-1].name if saved_library.size() >= NlForge.MAX_SAVED else ""
	for item in saved_library:
		if item.name == name:
			if item.prompt_hash == NlForge.prompt_hash(name, input.text) and ((draft and item.audit_status == "unaudited") or (not draft and item.get("spec_hash") == review.spec_hash)):
				status_lbl.text = "同名同文已保存。"
				return true
			replacing = name
			break
	if replacing != "":
		if mode != "lab":
			status_lbl.text = "黑市不能覆盖仓库，请改名或前往靶场整理。"
			return false
		if pending_replace != replacing:
			pending_replace = replacing
			status_lbl.text = "将覆盖仓库中的「%s」。再次点击确认，或修改配方。" % replacing
			return false
	var res := NlForge.save_draft(name, input.text, review.unknown_terms, library_path) if draft else NlForge.save_blueprint(parsed_spec, input.text, library_path, review)
	if not res.ok:
		status_lbl.text = "保存失败：" + String(res.error)
		return false
	refresh_library_ui()
	_render_review()
	status_lbl.text = "★ 已将「%s」保存到局外仓库。" % name
	if not draft and DisplayServer.get_name() != "headless":
		Profile.unlock_achievement("blueprint_smith", host.profile_path)
	return true

func apply_to_host() -> bool:
	if not _can_create() or submitted != _signature() or not NlForge.is_entry_usable(review) or parsed_spec != review.spec:
		return false
	if mode == "shop":
		if not host.can_use_forge() or not bool(host.blueprint_craft_status(parsed_spec).ok):
			_render_review()
			return false
		if auto_save.visible and auto_save.button_pressed and not save_current_to_library():
			return false
		if not host.purchase_custom_blueprint(parsed_spec, review.price):
			return false
	elif not host.install_lab_spec(parsed_spec):
		status_lbl.text = host.tip
		status_lbl.add_theme_color_override("font_color", Display.RED)
		return false
	if DisplayServer.get_name() != "headless":
		Profile.unlock_achievement("blueprint_smith", host.profile_path)
	close_modal()
	return true

# 子视图独占焦点和鼠标，Esc 先返回上一层。
func _open_subdialog(title: String, back: String) -> void:
	card.hide()
	subdialog = Panel.new()
	subdialog.position = card.position
	subdialog.size = card.size
	var sub_sb := _box(Display.PANEL, Color(1.0, 1.0, 1.0, 0.14), 2)
	sub_sb.border_width_top = 3
	sub_sb.border_color = Display.EF_YELLOW
	subdialog.add_theme_stylebox_override("panel", sub_sb)
	backdrop.add_child(subdialog)
	_label(subdialog, title, Rect2(34, 25, 700, 42), Display.EF_YELLOW, 20)
	_button(subdialog, back, Rect2(806, 18, 166, 40), Display.DIM, _close_subdialog)

func _close_subdialog() -> void:
	if api_only:
		close_modal()
		return
	_dispose_subdialog()
	card.show()
	if forge_page.visible:
		input.grab_focus()

func _dispose_subdialog() -> void:
	if is_instance_valid(subdialog):
		subdialog.hide()
		subdialog.queue_free()
		subdialog = null

func show_details(item: Dictionary) -> void:
	if not is_open or not lib_row.visible or is_instance_valid(subdialog) or item not in _warehouse_items():
		return
	_open_subdialog("📦  试制详情    /    只读", "返回仓库")
	detail_lbl = _report_area(subdialog, Rect2(28, 84, 944, 530))
	detail_lbl.text = _report(item)

func show_glossary() -> void:
	if not _can_create():
		return
	_open_subdialog("📖  术语与格式手册", "返回打造   Esc")
	var intro := Panel.new()
	intro.position = Vector2(26, 76)
	intro.size = Vector2(948, 92)
	intro.add_theme_stylebox_override("panel", _box(Display.FIELD, Display.GRID))
	subdialog.add_child(intro)
	_label(intro, "玩家写　名称（可选）＋ 动作、数量、角度或倍率\n示例　子弹过去后原地变成五颗子弹向外射击", Rect2(18, 18, 460, 62), Display.TEXT)
	_label(intro, "AI 决定　翻译动作、实射调平、功耗与价格\n上限　6 步，分裂、环爆、星环与双发乘积 ≤ 12", Rect2(496, 18, 440, 62), Display.GOLD)
	glossary_btns.clear()
	for i in NlForge.GLOSSARY.size():
		var entry: Dictionary = NlForge.GLOSSARY[i]
		glossary_btns.append(_button(subdialog, entry.category + "   /   " + entry.name, Rect2(26, 176 + i * 22, 268, 21), Display.CYAN, _show_term.bind(i)))
	handbook_lbl = _label(subdialog, "", Rect2(340, 218, 602, 308), Display.TEXT, 16)
	_button(subdialog, "+ 插入到配方", Rect2(340, 539, 232, 48), Display.MINT, _insert_term)
	_show_term(glossary_index)

func _show_term(index: int) -> void:
	glossary_index = index
	for bi in glossary_btns.size():
		var b: Button = glossary_btns[bi]
		if not is_instance_valid(b):
			continue
		var act := bi == index
		b.add_theme_color_override("font_color", Display.INK_DARK if act else Display.TEXT)
		b.add_theme_stylebox_override("normal", _box(Display.EF_YELLOW if act else Color("1B1B1E"), Display.EF_YELLOW if act else Color(1.0, 1.0, 1.0, 0.12), 2))
	var term: Dictionary = NlForge.GLOSSARY[index]
	handbook_lbl.text = "%s　/　%s\n\n%s\n\n参数范围\n%s\n\n例句\n%s" % [term.category,term.name,term.summary,term.params,term.example]

func _insert_term() -> void:
	var snippet: String = NlForge.GLOSSARY[glossary_index].insert_snippet
	var text := input.text.strip_edges()
	var combined := text + ("，" if not text.is_empty() else "") + snippet
	if combined.length() > input.max_length:
		handbook_lbl.text = "配方已满，请先缩短描述。"
		return
	_close_subdialog()
	_use_prompt(combined)
	input.caret_column = input.text.length()

func _refresh_api_status() -> void:
	api_status = ApiAuditor.status_summary(cfg)
	api_button.text = api_status.text
	api_button.add_theme_color_override("font_color", api_status.color)
	api_button.add_theme_stylebox_override("normal", _box(Display.SURFACE_SUB, api_status.color, 2))

func show_api_config() -> void:
	if not is_open or mode == "library" or _teaching() or busy or is_instance_valid(subdialog):
		return
	_open_subdialog("🌐  外接 AI 审核配置", "取消   Esc")
	for i in ApiAuditor.PRESETS.size():
		_button(subdialog, ApiAuditor.PRESETS[i].name, Rect2(30 + i * 190, 88, 178, 40), Display.CYAN, _preset.bind(i))
	url_input = LineEdit.new()
	model_input = LineEdit.new()
	key_input = LineEdit.new()
	key_input.secret = true
	var names := ["Base URL", "Model", "API Key"]
	var hints := ["完整 /v1/chat/completions 地址", "模型名称", "仅保存在本机 · 本机 Ollama 可留空"]
	for i in 3:
		var field: LineEdit = [url_input, model_input, key_input][i]
		_label(subdialog, names[i], Rect2(36, 174 + i * 70, 134, 38), Display.TEXT, 16)
		_field(subdialog, field, hints[i], Rect2(176, 164 + i * 70, 788, 46), 1024)
		field.text_changed.connect(_config_changed)
	provider = str(cfg.get("provider", ""))
	url_input.text = str(cfg.get("url", ""))
	model_input.text = str(cfg.get("model", ""))
	key_input.text = str(cfg.get("api_key", ""))
	test_state = str(cfg.get("status", ""))
	test_btn = _button(subdialog, "⚡ 测试连接", Rect2(36, 382, 184, 46), Display.GOLD, _test_connection)
	connection_lbl = _label(subdialog, api_button.text, Rect2(246, 394, 712, 56), Display.TEXT)
	_label(subdialog, "默认离线。仅在点击测试或申请审核时请求接口，可能产生费用。\n申请审核会发送名称与描述。密钥以明文保存在本机，请确认地址可信。", Rect2(38, 476, 918, 68), Display.DIM)
	_button(subdialog, "保存并关闭", Rect2(734, 554, 228, 52), Display.MINT, _save_config)

func _config_changed(_text: String) -> void:
	test_state = ""
	connection_lbl.text = "配置已修改，请重新测试。"
	connection_lbl.add_theme_color_override("font_color", Display.DIM)

func _preset(index: int) -> void:
	var preset: Dictionary = ApiAuditor.PRESETS[index]
	if url_input.text != preset.url:
		key_input.clear()
	provider = preset.name
	url_input.text = preset.url
	model_input.text = preset.model
	_config_changed("")

func _read_config() -> Dictionary:
	return {"provider":provider, "url":url_input.text.strip_edges(), "model":model_input.text.strip_edges(),
		"api_key":key_input.text.strip_edges(), "status":test_state}

func _test_connection() -> void:
	if test_btn.disabled:
		return
	test_btn.disabled = true
	connection_lbl.text = "正在连接…"
	var snapshot := _read_config()
	ApiAuditor.run_connection_test(subdialog, snapshot, func(result):
		test_btn.disabled = false
		if _read_config() != snapshot:
			return
		test_state = "connected" if result.ok else "error"
		connection_lbl.text = result.message
		connection_lbl.add_theme_color_override("font_color", Display.MINT if result.ok else Display.RED)
	)

func _save_config() -> void:
	if test_btn.disabled:
		connection_lbl.text = "请等待测试完成。"
		return
	var updated := _read_config()
	var req := ApiAuditor.build_test_request(updated)
	if req.error != "" or not ApiAuditor.save_config(updated, api_path):
		connection_lbl.text = req.error if req.error != "" else "配置保存失败。"
		connection_lbl.add_theme_color_override("font_color", Display.RED)
		return
	cfg = updated
	_refresh_api_status()
	_close_subdialog()

func _show_audit_result(result: Dictionary) -> void:
	if result.ok or result.audit_status == "overpowered":
		review = result
		working_spec = review.spec.duplicate(true) if review.has("spec") else {}
		_render_review(true)
		return
	# 维持原始提案、原始未识别词和存草稿入口。失败响应不能覆盖已有的可用建议。
	if not result.get("suggestions", []).is_empty():
		review.suggestions = result.suggestions
	_render_review(true)
	var feedback := NlForge.sanitize_player_text(str(result.error))
	status_lbl.text = "可以采纳平替或保留原提案。" if alternative_btn.visible else "可以保存提案，继续修改或重新申请审核。"
	if result.get("suggestions", []).is_empty():
		preview_lbl.text += "\n\n❌ 外接审核反馈　" + feedback + "\n📐 边界参考　" + BOUNDARY_GUIDE

func _request_audit() -> void:
	if not _can_create() or _teaching() or review.get("audit_status") != "needs_external" or submitted != _signature():
		return
	if NlForge.is_entry_usable(_matching_entry()) or session_reviews.has(submitted):
		refresh_parse()
		return
	if ApiAuditor.build_test_request(cfg).error != "":
		show_api_config()
		return
	busy = true
	library_tab.disabled = true
	default_tab.disabled = true
	_render_review()
	var original := submitted
	ApiAuditor.run_external_audit(self, name_input.text, input.text, _wave(), cfg, func(result):
		busy = false
		if not is_open or mode == "library" or _teaching():
			return
		library_tab.disabled = false
		default_tab.disabled = false
		cfg.status = "error" if result.audit_status == "error" else "connected"
		_refresh_api_status()
		if original != _signature():
			refresh_parse()
			return
		_show_audit_result(result)
	)
