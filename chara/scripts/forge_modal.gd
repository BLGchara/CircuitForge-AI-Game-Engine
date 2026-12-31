extends CanvasLayer

# 游戏内自然语言双审试制芯片交互弹窗（100% 纯 GDScript，零外部依赖，受 pattern.gd 白名单与事务回滚保护）
# 靶场和局外共用本地配方，只有黑市交易能把自制品加入战役库存。

const Display = preload("res://scripts/instruments.gd")
const NlForge = preload("res://scripts/nl_forge.gd")
const Pattern = preload("res://scripts/pattern.gd")
const Profile = preload("res://scripts/profile.gd")
const ApiAuditor = preload("res://scripts/api_auditor.gd")

const DOCK_CARD := Rect2(808, 10, 460, 698)
const SLIDER_DOCK := Rect2(37, 430, 748, 278)
const MODAL_CARD := Rect2(140, 38, 1000, 644)

class BulletPreviewBox extends Control:
	var visuals: Array = []
	var star := false
	var laser_mode := false
	var elapsed := 0.0
	var font: Font

	func _init() -> void:
		name = "BulletPreviewBox"
		size = Vector2(180, 96)
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func update_steps(steps: Array, is_laser := false) -> void:
		visuals = steps.filter(func(s): return s.op == "visual")
		star = steps.any(func(s): return s.op == "star")
		laser_mode = is_laser
		queue_redraw()

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			elapsed += dt
			queue_redraw()

	func _draw() -> void:
		var stages := [{"shape":"star"}] if star and visuals.is_empty() else visuals
		Display.draw_stage_preview(self, Rect2(Vector2.ZERO, size), stages, elapsed, font, laser_mode)

class PromptBox extends TextEdit:
	var max_length := 300
	var caret_column: int:
		get: return get_caret_column()
		set(value): set_caret_column(value)

	func _init() -> void:
		wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		scroll_past_end_of_file = false
		scroll_smooth = true
		context_menu_enabled = true

	func sanitize_single_paragraph() -> void:
		var cleaned := text.replace("\r", "").replace("\n", " ")
		if cleaned.length() > max_length:
			cleaned = cleaned.left(max_length)
		if cleaned != text:
			var col := mini(get_caret_column(), cleaned.length())
			text = cleaned
			set_caret_line(0)
			set_caret_column(col)

const CORE_PARAMS := [
	["damage", "mult", "伤害倍率", 1.0],
	["speed", "factor", "弹速与射程", 1.0],
	["ammo", "cost", "单发耗弹", 1.0],
	["visual", "scale", "子弹尺寸", 1.0],
	["visual", "spin", "自转速度", 0.0]
]
const FLIGHT_OPS := ["wait", "speed", "turn", "heavy", "seek", "split"]
const REPEATABLE_QUICK := ["先飞一段", "分裂", "重弹", "偏折", "索敌"]
const OP_TO_QUICK := {"wait":"先飞一段", "split":"分裂", "heavy":"重弹", "turn":"偏折", "seek":"索敌"}
const STAGE_META := [
	["muzzle", "出膛", Color("54D0FF"), "主弹外观、伤害倍率、耗弹与红蓝光幕融合"],
	["flight", "飞行", Color("FFE600"), "按序飞行节点、轨迹、沿途路径、弹射与穿透"],
	["hit", "命中", Color("FF9248"), "命中点场域、范围爆炸与异常状态"],
	["end", "终点", Color("45E6B8"), "终点场域、环爆、星焰、浮游炮与分裂后子弹造型"]
]
const STAGE_QUICK := {
	"muzzle": ["伤害增幅", "红蓝光幕", "红蓝融合"],
	"flight": ["先飞一段", "分裂", "偏折", "重弹", "索敌", "寒冰路径", "牵引路径", "蛇形轨迹", "弹射", "穿透"],
	"hit": ["燃烧状态", "破甲易伤", "爆炸"],
	"end": ["雷电终点", "环爆", "浮游炮"]
}
const EXTRA_STAGE_BLOCKS := {
	"伤害增幅": {"op": "damage", "mult": 1.35},
	"红蓝光幕": {"op": "trail", "tone": "dual"},
	"红蓝融合": {"op": "fusion", "contact": "cross", "scope": "pair", "gain": 1.6, "range_scale": 3.2},
	"爆炸": {"op": "blast"}
}
const STAGE_AI_HINTS := {
	"muzzle": {"title": "出膛阶段", "desc": "只定制出膛造型、伤害/耗弹或光幕融合，不改动飞行/命中/终点。", "examples": ["暖金拳头主弹", "伤害1.4倍，红蓝光幕", "冰蓝飞刀，巨大"]},
	"flight": {"title": "飞行阶段", "desc": "只定制飞行轨迹（含自绘航点）、沿途路径、分裂、弹射或穿透。", "examples": ["8字绕飞轨迹", "先飞一段，分裂3发，寒冰路径", "Z字折刺轨迹，弹射2次，穿透2次"]},
	"hit": {"title": "命中阶段", "desc": "只定制命中点爆炸、命中场域或燃烧/破甲/中毒/混乱等状态。", "examples": ["命中爆炸，破甲易伤", "命中燃烧，中毒，持续3秒", "命中寒冰场域，半径55"]},
	"end": {"title": "终点阶段", "desc": "只定制终点场域、环爆、浮游炮或分裂后子弹造型。", "examples": ["终点雷池，环爆4颗", "部署浮游炮，持续3秒", "终点引力黑洞，环爆5颗"]},
	"visual": {"title": "矢量外形定制", "desc": "描述想要的弹体外形、配色与尾迹；本地未收录的创意可交外接 AI 矢量绘制。", "examples": ["暖金铁拳，星火尾迹", "月牙剑气，带光晕环，剑光带", "樱粉蝴蝶，花瓣尾迹"]},
	"motion": {"title": "自绘飞行轨迹", "desc": "描述想要的运动轨迹与幅度；本地支持 6 种原型，新奇路线可交外接 AI 生成航点。", "examples": ["8字绕飞，振幅34", "心形回环，频率2.0", "急停突刺，振幅40"]}
}
const STEP_NOTES := {
	"wait": "主弹先向前飞行约 0.14 秒，再执行后续飞行节点；点上方「◀ 提前 / ▶ 延后」调排程，或点「+ 再加」延长距离。",
	"heavy": "强化此后弹丸为重弹，可与分裂/延时组合调节重弹生效时机。",
	"seek": "赋予此后弹丸自动索敌拐弯能力，放在分裂之后可让子母弹各自追踪目标。",
	"star": "以星芒几何轮廓发射并提升弹幕视觉辨识度。",
	"blast": "命中目标时触发范围爆炸伤害。"
}
const QUICK_BLOCKS := {
	"先飞一段":{"op":"wait"},
	"分裂":{"op":"split","count":3,"angle":45,"ratio":0.42},
	"重弹":{"op":"heavy"},
	"偏折":{"op":"turn","degrees":22},
	"索敌":{"op":"seek"},
	"蛇形轨迹":{"op":"motion","style":"wave","amp":24,"freq":2.0},
	"弹射":{"op":"bounce","count":2},
	"穿透":{"op":"pierce","count":2},
	"寒冰路径":{"op":"zone","element":"ice","trigger":"trail","effect":"slow","radius":34,"seconds":2.0,"power":0.4},
	"牵引路径":{"op":"zone","element":"void","trigger":"trail","effect":"pull","radius":34,"seconds":2.0,"power":0.4},
	"燃烧状态":{"op":"status","kind":"burn","seconds":2.0,"strength":0.3},
	"破甲易伤":{"op":"status","kind":"vuln","seconds":2.0,"strength":0.3},
	"雷电终点":{"op":"zone","element":"volt","trigger":"end","effect":"shock","radius":60,"seconds":2.0,"power":0.4},
	"环爆":{"op":"nova","count":4,"ratio":0.36},
	"浮游炮":{"op":"utility","kind":"turret","seconds":3.0,"power":0.35}
}
const VISUAL_ATTRS := {"shape":"外形","palette":"配色","accent":"叠饰","trail_fx":"尾迹"}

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
var input := PromptBox.new()
var docked_lab := false
var _dirty_draft := false
var _live_trial := false
var pending_power_prompt := false
var pending_exit_prompt := false
var _pending_spec := {}
var _template_index := 0
var _second_tab := false
var back_btn: Button
var supply_lbl: Label
var craft_ref_lbl: Label
var tab_left: Button
var tab_right: Button
var main_stage_btn: Button
var shape_controls := Control.new()
var block_controls := Control.new()
var report_btn: Button
var module_lib_btn: Button
var save_visual_snippet_btn: Button
var report_text := ""
var core_content := Control.new()
var _entry_tween: Tween
var preview_lbl: Label
var watts_lbl: Label
var bullet_preview := BulletPreviewBox.new()
var tune_title: Label
var core_sliders := {}
var visual_buttons := {}
var layer_btn: Button
var second_visual_btn: Button
var editing_layer := 0
var selected_step_idx := -1
var selected_stage := ""
var pending_chip_remove_idx := -1
var pending_chip_remove_t := 0.0
var module_library_path := NlForge.MODULE_LIBRARY_PATH
var module_library: Array = []
var snippet_name_input: LineEdit
var pending_snippet_step_idx := -1
var pending_stage_save_id := ""
var stage_ai_scope := ""
var stage_ai_target_idx := -1
var stage_ai_input: LineEdit
var stage_ai_status: Label
var stage_ai_ext_btn: Button
var tune_panel := Panel.new()
var step_bar := ScrollContainer.new()
var step_chips := HBoxContainer.new()
var quick_buttons := {}
var tune_scroll := ScrollContainer.new()
var tune_content := Control.new()
var tune_visual_btn: Button
var tune_rebalance_btn: Button
var working_spec: Dictionary = {}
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
		module_library_path = "user://smoke_v97_modules_%d.json" % OS.get_process_id()

func _process(dt: float) -> void:
	if pending_chip_remove_idx >= 0:
		pending_chip_remove_t -= dt
		if pending_chip_remove_t <= 0.0:
			pending_chip_remove_idx = -1
			if is_open and _can_tune():
				_refresh_step_chips()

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
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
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
	l.position = rect.position
	l.add_theme_font_override("font", host.font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	# 固定参数栏使用单行；先给标签实际宽度，避免初次换行按零宽度撑高热区。
	if parent in [tune_panel, tune_content, core_content]:
		l.clip_text = true
		l.max_lines_visible = 1
	else:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size = rect.size
	l.text = caption
	parent.add_child(l)
	return l

func _place(node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size

func _accent(button: Button) -> Button:
	button.add_theme_color_override("font_color", Display.INK_DARK)
	button.add_theme_stylebox_override("normal", _box(Display.EF_YELLOW, Display.EF_YELLOW))
	button.add_theme_stylebox_override("hover", _box(Display.EF_YELLOW_HOVER, Display.EF_YELLOW_HOVER))
	button.add_theme_font_size_override("font_size", 14)
	return button

func _surface(panel: Panel, header: float) -> void:
	panel.add_theme_stylebox_override("panel", _box(Display.PANEL, Color(Color.WHITE, 0.16)))
	panel.draw.connect(func():
		panel.draw_rect(Rect2(1, 1, panel.size.x - 2, header), Display.SURFACE_SUB)
		Display.stripe_band(panel, Rect2(1, 1, panel.size.x - 2, header), Color(Color.WHITE, 0.052))
		panel.draw_rect(Rect2(1, 0, panel.size.x - 2, 1), Display.EF_YELLOW)
	)

func _ready() -> void:
	visible = false
	backdrop.size = Vector2(1280, 720)
	add_child(backdrop)
	_surface(card, 60.0)
	backdrop.add_child(card)
	back_btn = _button(card, "", Rect2(), Display.DIM, close_modal)
	default_tab = _button(card, "", Rect2(), Display.DIM, show_default_library)
	library_tab = _button(card, "", Rect2(), Display.DIM, show_library)
	forge_tab = _button(card, "", Rect2(), Display.DIM, show_forge)
	api_button = _button(card, "API", Rect2(), Display.DIM, show_api_config)
	page_title = _label(card, "", Rect2(), Display.GOLD, 13)
	page_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for container in [forge_page, lib_row]:
		card.add_child(container)
	status_lbl = _label(card, "", Rect2(), Display.MINT, 13)
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lbl.add_theme_constant_override("line_spacing", 3)
	status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_field(forge_page, name_input, "芯片名", Rect2(0, 0, 116, 54), 5)
	_prompt_field(forge_page, input, "一句话描述创意", Rect2(122, 0, 314, 54), 300)
	input.text_changed.connect(_on_prompt_changed)
	name_input.text_changed.connect(_on_name_changed)
	_accent(_button(forge_page, "ECHO 创意随机", Rect2(0, 62, 166, 32), Display.GOLD, _inspire))
	_button(forge_page, "模板目录 ▸", Rect2(174, 62, 146, 32), Display.DIM, open_template_picker)
	_button(forge_page, "术语手册", Rect2(328, 62, 108, 32), Display.DIM, show_glossary)
	watts_lbl = _label(forge_page, "", Rect2(0, 96, 436, 26), Display.MINT, 14)
	watts_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	watts_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	var bold := FontVariation.new()
	bold.base_font = host.font
	bold.variation_embolden = 0.45
	watts_lbl.add_theme_font_override("font", bold)
	supply_lbl = _label(forge_page, "", Rect2(4, 124, 326, 23), Display.READ_BODY, 13)
	supply_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	supply_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	supply_lbl.clip_text = true
	craft_ref_lbl = _label(forge_page, "", Rect2(4, 148, 326, 23), Display.DIM, 13)
	craft_ref_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	craft_ref_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	craft_ref_lbl.clip_text = true
	craft_ref_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tune_rebalance_btn = _button(forge_page, "AI 调平", Rect2(336, 126, 100, 32), Display.GOLD, _trigger_rebalance)
	bullet_preview.font = host.font
	forge_page.add_child(bullet_preview)
	preview_lbl = _label(forge_page, "", Rect2(), Display.READ_BODY, 13)
	preview_lbl.max_lines_visible = 3
	preview_lbl.clip_text = true
	preview_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	report_btn = _button(forge_page, "实射数据", Rect2(), Display.DIM, show_report)
	module_lib_btn = _button(forge_page, "模块库 0/30", Rect2(), Display.CYAN, open_module_library_picker)
	tab_left = _button(forge_page, "", Rect2(), Display.DIM, _select_tab.bind(false))
	tab_right = _button(forge_page, "", Rect2(), Display.DIM, _select_tab.bind(true))
	_build_tune_panel()
	alternative_btn = _button(forge_page, "采纳近似平替", Rect2(), Display.MINT, _adopt_alternative)
	alternative_btn.hide()
	auto_save.text = "购买时同步保存至局外仓库"
	auto_save.position = Vector2(516, 106)
	auto_save.size = Vector2(258, 34)
	auto_save.add_theme_font_override("font", host.font)
	auto_save.add_theme_font_size_override("font_size", 13)
	forge_page.add_child(auto_save)
	save_btn = _button(card, "保存到仓库", Rect2(), Display.DIM, save_current_to_library)
	save_btn.add_theme_font_size_override("font_size", 14)
	install_btn = _accent(_button(card, "", Rect2(), Display.MINT, _primary))
	_layout(false)

func _next_template() -> void:
	_template_index = (_template_index + 1) % NlForge.EXAMPLES.size()
	_use_prompt(NlForge.EXAMPLES[_template_index])

func _layout(docked: bool) -> void:
	docked_lab = docked
	_place(card, DOCK_CARD if docked else MODAL_CARD)
	_dim_background(not docked)
	back_btn.text = "← 返回电路板" if docked else "关闭  Esc"
	default_tab.text = "默认" if docked else "默认试制库（4）"
	forge_tab.text = "打造" if docked else "现场打造试制"
	var row := [[12, 116], [134, 78], [218, 78], [302, 78], [386, 62]] if docked else [[862, 114], [24, 164], [196, 204], [408, 156], [572, 144]]
	var nav := [back_btn, default_tab, library_tab, forge_tab, api_button]
	for i in row.size():
		_place(nav[i], Rect2(row[i][0], 13, row[i][1], 36))
	_place(page_title, Rect2(160, 596, 138, 38) if docked else Rect2(726, 10, 132, 44))
	page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(forge_page, Rect2(12, 60, 436, 520) if docked else Rect2(24, 66, 952, 498))
	_place(lib_row, Rect2(12, 64, 436, 574) if docked else Rect2(24, 76, 952, 550))
	status_lbl.max_lines_visible = 2 if docked else 3
	status_lbl.clip_text = true
	_place(status_lbl, Rect2(12, 586, 436, 46) if docked else Rect2(24, 572, 440, 54))
	_place(save_btn, Rect2(12, 640, 212, 44) if docked else Rect2(478, 576, 226, 44))
	_place(install_btn, Rect2(236, 640, 212, 44) if docked else Rect2(716, 576, 260, 44))
	var origin := Vector2(0, 174) if docked else Vector2(516, 0)
	bullet_preview.position = origin
	_place(preview_lbl, Rect2(origin + Vector2(188, 0), Vector2(248, 62)))
	_place(report_btn, Rect2(origin + Vector2(188, 66), Vector2(120, 30)))
	_place(module_lib_btn, Rect2(origin + Vector2(314, 66), Vector2(122, 30)))
	tab_left.text = "造型定制" if docked else "调数值"
	tab_right.text = "+ 添玩法积木" if docked else "造型与加积木"
	_place(tab_left, Rect2(0, 276, 212, 34) if docked else Rect2(0, 174, 470, 34))
	_place(tab_right, Rect2(224, 276, 212, 34) if docked else Rect2(482, 174, 470, 34))
	shape_controls.position = Vector2(0, 318) if docked else Vector2(14, 224)
	block_controls.position = Vector2(0, 318) if docked else Vector2(502, 224)
	_place(tune_panel, SLIDER_DOCK if docked else Rect2(164, 322, 952, 274))
	tune_title.size.x = tune_panel.size.x - 32
	_place(step_bar, Rect2(12, 34, tune_panel.size.x - 24, 40))
	_place(tune_scroll, Rect2(8, 76, tune_panel.size.x - 16, tune_panel.size.y - 82))
	_place(alternative_btn, Rect2(0, 322, 436, 42) if docked else Rect2(0, 232, 436, 42))
	_second_tab = false
	_layout_core()

func _dim_background(dim: bool) -> void:
	backdrop.color = Color("080808dc") if dim else Color.TRANSPARENT
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP if dim else Control.MOUSE_FILTER_IGNORE

func _prompt_field(parent: Control, edit: PromptBox, hint: String, rect: Rect2, limit: int) -> void:
	edit.position = rect.position
	edit.size = rect.size
	edit.max_length = limit
	edit.placeholder_text = hint
	edit.add_theme_font_override("font", host.font)
	edit.add_theme_font_size_override("font_size", 14)
	edit.add_theme_color_override("font_color", Display.TEXT)
	edit.add_theme_color_override("font_placeholder_color", Display.DIM)
	edit.add_theme_constant_override("line_spacing", 2)
	var norm := _box(Display.FIELD, Color(1.0, 1.0, 1.0, 0.15), 2)
	norm.content_margin_top = 4
	norm.content_margin_bottom = 4
	var foc := _box(Display.FIELD, Display.EF_YELLOW, 2)
	foc.content_margin_top = 4
	foc.content_margin_bottom = 4
	edit.add_theme_stylebox_override("normal", norm)
	edit.add_theme_stylebox_override("focus", foc)
	parent.add_child(edit)

func _on_prompt_changed() -> void:
	input.sanitize_single_paragraph()
	refresh_parse()

func _field(parent: Control, edit: LineEdit, hint: String, rect: Rect2, limit: int) -> void:
	edit.position = rect.position
	edit.size = rect.size
	edit.max_length = limit
	edit.placeholder_text = hint
	edit.add_theme_font_override("font", host.font)
	edit.add_theme_font_size_override("font_size", 14)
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
	_surface(tune_panel, 36.0)
	backdrop.add_child(tune_panel)
	tune_title = _label(tune_panel, "", Rect2(16, 6, 710, 24), Display.EF_YELLOW, 14)
	step_bar.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	step_bar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tune_panel.add_child(step_bar)
	step_chips.add_theme_constant_override("separation", 6)
	step_bar.add_child(step_chips)
	tune_scroll.position = Vector2(8, 78)
	tune_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tune_panel.add_child(tune_scroll)
	tune_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tune_scroll.add_child(tune_content)
	tune_content.add_child(core_content)
	# 固定控件不参与重建，拖动插入第一个动作时仍保持鼠标捕获。
	for param in CORE_PARAMS:
		var title := _label(core_content, param[2], Rect2(), Display.TEXT, 13)
		var value := _label(core_content, "", Rect2(), Display.EF_YELLOW, 13)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var slider := _slider(core_content, Rect2(), param[0], param[1])
		core_sliders[param[1]] = {"slider":slider, "label":value, "title":title}
		slider.value_changed.connect(_on_core_changed.bind(param[0], param[1]))
	shape_controls.size = Vector2(436, 166)
	block_controls.size = Vector2(436, 174)
	forge_page.add_child(shape_controls)
	forge_page.add_child(block_controls)
	main_stage_btn = _button(shape_controls, "主弹造型", Rect2(0, 0, 104, 34), Display.DIM, _select_stage.bind(0))
	layer_btn = _button(shape_controls, "分裂后子弹造型", Rect2(112, 0, 142, 34), Display.DIM, _select_stage.bind(1))
	second_visual_btn = _button(shape_controls, "", Rect2(262, 0, 174, 34), Display.DIM, toggle_second_visual)
	for i in VISUAL_ATTRS.size():
		var attr: String = VISUAL_ATTRS.keys()[i]
		var rect := Rect2(224 * (i % 2), 46 + 44 * (i / 2), 212, 36)
		visual_buttons[attr] = _button(shape_controls, "", rect, Display.DIM, open_visual_picker.bind(attr, -1))
	tune_visual_btn = _button(shape_controls, "", Rect2(0, 134, 212, 32), Display.DIM, toggle_visual_step)
	save_visual_snippet_btn = _button(shape_controls, "存入模块库", Rect2(224, 134, 212, 32), Display.CYAN, _prompt_save_current_visual)
	for i in QUICK_BLOCKS.size():
		var title: String = QUICK_BLOCKS.keys()[i]
		quick_buttons[title] = _button(block_controls, "+ " + title, Rect2(149 * (i % 3), 35 * (i / 3), 138, 30), Display.DIM, _toggle_quick_block.bind(title))
	tune_panel.hide()

func _layout_param(index: int, title: Label, slider: HSlider, value: Label) -> void:
	var pitch := 360 if docked_lab else 460
	var x := 6 + (index % 2) * pitch
	var y := 36 * (index / 2)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(title, Rect2(x, y, 128, 36))
	_place(slider, Rect2(x + 130, y + 4, pitch - 200, 28))
	_place(value, Rect2(x + pitch - 68, y, 54, 36))

func _layout_core() -> void:
	core_content.size = Vector2(714 if docked_lab else 914, 108)
	for i in CORE_PARAMS.size():
		var item: Dictionary = core_sliders[CORE_PARAMS[i][1]]
		_layout_param(i, item.title, item.slider, item.label)

func _select_tab(second: bool) -> void:
	_second_tab = second
	_refresh_sections()

func _refresh_sections() -> void:
	var available := _can_tune()
	var editing := available and _second_tab
	tab_left.visible = available
	tab_right.visible = available
	_mark_tab(tab_left, not _second_tab)
	_mark_tab(tab_right, _second_tab)
	shape_controls.visible = available and (not _second_tab if docked_lab else _second_tab)
	block_controls.visible = editing
	tune_panel.visible = available and (docked_lab or not _second_tab)
	if docked_lab and is_open and not is_instance_valid(subdialog) and not tune_panel.visible:
		# 未识别的提案及仓库页仍保留靶场下方说明区。
		tune_panel.show()
		tune_title.text = "配方待审核   /   修改描述后可调数值" if forge_page.visible else "试射参数   /   返回打造可继续编辑"
	step_bar.visible = available
	tune_scroll.visible = available

func _mark_tab(btn: Button, selected: bool) -> void:
	btn.disabled = selected
	var bg := Display.EF_YELLOW if selected else Display.SURFACE_SUB
	btn.add_theme_stylebox_override("disabled", _box(bg, bg))
	btn.add_theme_color_override("font_disabled_color", Display.INK_DARK if selected else Display.DIM)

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
	if key in ["mult", "factor", "scale", "ratio", "power", "strength"]:
		return 0.05
	return 0.2 if key == "spin" else 0.1

func _format_param_value(key: String, val: float) -> String:
	if key in ["ratio", "power", "strength"]:
		return "%d%%" % roundi(val * 100.0)
	if key == "seconds":
		return "%.1fs" % val
	if key in ["count", "cost", "radius", "rpm", "amp"]:
		return str(roundi(val))
	if key in ["angle", "degrees"]:
		return "%d°" % roundi(val)
	if key in ["factor", "gain", "range_scale", "scale", "mult"]:
		return "×%.2f" % val
	return "%.1f" % val

func _slider(parent: Control, rect: Rect2, op: String, key: String) -> HSlider:
	var span: Array = Pattern.RULES[op][key]
	var slider := HSlider.new()
	slider.position = rect.position
	slider.size = rect.size
	slider.min_value = span[0]
	slider.max_value = span[1]
	slider.step = _param_step_size(key)
	slider.scrollable = false
	slider.focus_mode = Control.FOCUS_NONE
	slider.tooltip_text = "%s　%s – %s" % [Pattern.PARAM_NAMES[key], _format_param_value(key, span[0]), _format_param_value(key, span[1])]
	_style_slider(slider)
	parent.add_child(slider)
	return slider

func _step_index(op: String, occurrence := 0) -> int:
	var steps: Array = working_spec.get("steps", [])
	for i in steps.size():
		if steps[i].op == op:
			if occurrence == 0:
				return i
			occurrence -= 1
	return -1

func _refresh_pinned_controls() -> void:
	var first := _step_index("visual")
	var second := _step_index("visual", 1)
	var layers := 2 if second >= 0 else (1 if first >= 0 else 0)
	var gameplay: int = working_spec.steps.size() - layers
	if selected_step_idx >= 0 and selected_step_idx < working_spec.steps.size():
		var sel_step: Dictionary = working_spec.steps[selected_step_idx]
		var sel_stage := _stage_info(_step_stage(sel_step, selected_step_idx))
		tune_title.text = "模块微调   /   %s · %s      玩法 %d/12   ·   造型 %d/2" % [sel_stage[1], _step_display_name(sel_step, selected_step_idx), gameplay, layers]
	elif selected_stage != "":
		tune_title.text = "阶段编辑   /   %s      玩法 %d/12   ·   造型 %d/2" % [_stage_info(selected_stage)[1], gameplay, layers]
	else:
		tune_title.text = "总览   /   36 帧实时试射      玩法 %d/12   ·   造型 %d/2" % [gameplay, layers]
	tune_rebalance_btn.disabled = not review.get("tuned_audit", {}).get("ok", false)
	for param in CORE_PARAMS:
		var idx := _step_index(param[0])
		var key: String = param[1]
		var item: Dictionary = core_sliders[key]
		var val: float = working_spec.steps[idx][key] if idx >= 0 else param[3]
		item.slider.set_value_no_signal(val)
		item.label.text = _format_param_value(key, val)
		item.slider.editable = idx >= 0 or param[0] == "visual" or gameplay < Pattern.MAX_GAMEPLAY_STEPS
	tune_visual_btn.text = "+ 启用主弹外观" if first < 0 else "× 移除主弹外观"
	tune_visual_btn.disabled = first >= 0 and (gameplay == 0 or second >= 0)
	second_visual_btn.text = "× 关闭子造型" if second >= 0 else "+ 启用分裂子造型"
	if second < 0:
		editing_layer = 0
	_mark_tab(main_stage_btn, editing_layer == 0)
	_mark_tab(layer_btn, editing_layer == 1)
	layer_btn.disabled = second < 0 or editing_layer == 1
	var selected := second if editing_layer == 1 else first
	if is_instance_valid(save_visual_snippet_btn):
		save_visual_snippet_btn.disabled = selected < 0
	if is_instance_valid(module_lib_btn):
		module_lib_btn.text = "模块库 %d/%d" % [module_library.size(), NlForge.MAX_MODULE_SNIPPETS]
	var vis: Dictionary = working_spec.steps[selected] if selected >= 0 else {}
	for attr in VISUAL_ATTRS:
		var option := str(Pattern.RULES.visual[attr].get(vis.get(attr, ""), "—"))
		if attr == "shape" and vis.get("shape") == "custom":
			option = vis.get("label", option)
		var btn: Button = visual_buttons[attr]
		btn.text = "%s：%s ▸" % [VISUAL_ATTRS[attr], option]
		btn.clip_text = true
		btn.tooltip_text = "点击打开「%s」选择目录" % VISUAL_ATTRS[attr]
		btn.disabled = first < 0
	_refresh_step_chips()

func _matching_quick_step(title: String) -> int:
	var tmpl := _quick_template(title)
	if tmpl.is_empty():
		return -1
	var steps: Array = working_spec.get("steps", [])
	for i in steps.size():
		var s: Dictionary = steps[i]
		if s.op != tmpl.op:
			continue
		match s.op:
			"zone":
				if s.element == tmpl.element and s.trigger == tmpl.trigger and s.effect == tmpl.effect:
					return i
			"status", "utility":
				if s.kind == tmpl.kind:
					return i
			"motion":
				if s.style == tmpl.style:
					return i
			_:
				return i
	return -1

func _matching_quick_count(title: String) -> int:
	var tmpl := _quick_template(title)
	if tmpl.is_empty():
		return 0
	var steps: Array = working_spec.get("steps", [])
	var cnt := 0
	for s in steps:
		if s.op != tmpl.op:
			continue
		match s.op:
			"zone":
				if s.element == tmpl.element and s.trigger == tmpl.trigger and s.effect == tmpl.effect:
					cnt += 1
			"status", "utility":
				if s.kind == tmpl.kind:
					cnt += 1
			"motion":
				if s.style == tmpl.style:
					cnt += 1
			_:
				cnt += 1
	return cnt

func _step_stage(step: Dictionary, si: int) -> String:
	return NlForge.step_stage_id(step, String(step.op) == "visual" and si != _step_index("visual"))

func _step_display_name(step: Dictionary, si: int) -> String:
	var op := String(step.op)
	if op == "visual":
		var is_primary := si == _step_index("visual")
		var shape_name := str(step.get("label", Pattern.RULES.visual.shape.get(step.get("shape", ""), "造型")))
		return ("主弹·" if is_primary else "子弹·") + shape_name
	var base := "延时" if op == "wait" else _effect_name(step)
	if op in FLIGHT_OPS:
		var steps: Array = working_spec.get("steps", [])
		var total := 0
		var ord_idx := 0
		for i in steps.size():
			if String(steps[i].op) == op:
				total += 1
				if i == si:
					ord_idx = total
		if total > 1:
			return "%s#%d" % [base, ord_idx]
	return base

func _stage_info(stage_id: String) -> Array:
	for st in STAGE_META:
		if st[0] == stage_id:
			return st
	return STAGE_META[0]

func _quick_stage_color(title: String) -> Color:
	for st in STAGE_META:
		if title in STAGE_QUICK[st[0]]:
			return st[2]
	return Display.DIM

func select_overview() -> void:
	pending_chip_remove_idx = -1
	selected_step_idx = -1
	selected_stage = ""
	tune_scroll.scroll_vertical = 0
	_rebuild_tune_controls()

func select_stage(stage_id: String) -> void:
	if not _can_tune():
		return
	pending_chip_remove_idx = -1
	if selected_step_idx < 0 and selected_stage == stage_id:
		select_overview()
		return
	selected_step_idx = -1
	selected_stage = stage_id
	tune_scroll.scroll_vertical = 0
	_rebuild_tune_controls()

func select_step(si: int, toggle_off := true) -> void:
	if not _can_tune():
		return
	pending_chip_remove_idx = -1
	if si < 0 or si >= working_spec.steps.size():
		select_overview()
		return
	if toggle_off and selected_step_idx == si:
		select_overview()
		return
	selected_step_idx = si
	selected_stage = ""
	if String(working_spec.steps[si].op) == "visual":
		editing_layer = 0 if si == _step_index("visual") else 1
	tune_scroll.scroll_vertical = 0
	_rebuild_tune_controls()

func _request_chip_remove(si: int) -> void:
	if not _can_tune() or si < 0 or si >= working_spec.steps.size():
		return
	if working_spec.steps.size() <= 1:
		status_lbl.text = "至少保留 1 个模块，可先新增其他积木再移除当前项。"
		status_lbl.add_theme_color_override("font_color", Display.GOLD)
		return
	if pending_chip_remove_idx == si:
		pending_chip_remove_idx = -1
		remove_step(si)
		return
	pending_chip_remove_idx = si
	pending_chip_remove_t = 3.0
	status_lbl.text = "再次点击「确认×」即可移除「%s」。" % _step_display_name(working_spec.steps[si], si)
	status_lbl.add_theme_color_override("font_color", Display.GOLD)
	_refresh_step_chips()

func _make_chip_del_btn(step: Dictionary, si: int) -> Button:
	var armed := pending_chip_remove_idx == si
	var b := Button.new()
	b.text = "确认×" if armed else "×"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46 if armed else 24, 26)
	b.add_theme_font_override("font", host.font)
	b.add_theme_font_size_override("font_size", 13)
	if armed:
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		var ab := _box(Display.RED, Display.RED, 2)
		ab.content_margin_left = 5
		ab.content_margin_right = 5
		b.add_theme_stylebox_override("normal", ab)
		b.add_theme_stylebox_override("hover", _box(Color("D94A54"), Color("D94A54"), 2))
		b.add_theme_stylebox_override("pressed", _box(Color("B83B44"), Color("B83B44"), 2))
		b.tooltip_text = "再次点击确认移除「%s」" % _step_display_name(step, si)
	else:
		b.add_theme_color_override("font_color", Display.DIM)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		var nb := _box(Display.SURFACE_SUB, Color(1.0, 1.0, 1.0, 0.14), 2)
		nb.content_margin_left = 5
		nb.content_margin_right = 5
		var hb := _box(Display.RED, Display.RED, 2)
		hb.content_margin_left = 5
		hb.content_margin_right = 5
		b.add_theme_stylebox_override("normal", nb)
		b.add_theme_stylebox_override("hover", hb)
		b.add_theme_stylebox_override("pressed", _box(Color("B83B44"), Color("B83B44"), 2))
		b.tooltip_text = "移除「%s」（需二次确认）" % _step_display_name(step, si)
	b.pressed.connect(_request_chip_remove.bind(si))
	return b

func duplicate_step(si: int) -> bool:
	if not _can_tune() or si < 0 or si >= working_spec.steps.size():
		return false
	var op := String(working_spec.steps[si].op)
	if not OP_TO_QUICK.has(op):
		return false
	return quick_add(OP_TO_QUICK[op])

func focus_child_visual() -> void:
	if not _can_tune():
		return
	var sec := _step_index("visual", 1)
	if sec < 0:
		if not toggle_second_visual():
			return
		sec = _step_index("visual", 1)
	if sec >= 0:
		select_step(sec, false)

func _on_enum_selected(si: int, key: String, opt_val: String) -> void:
	if not _can_tune() or si < 0 or si >= working_spec.steps.size():
		return
	selected_step_idx = si
	selected_stage = ""
	tune_param(si, key, opt_val, true)

func _step_brief(step: Dictionary, si: int) -> String:
	match String(step.op):
		"visual":
			var pal := str(Pattern.RULES.visual.palette.get(step.get("palette", ""), ""))
			return "%s · ×%.2f" % [pal, float(step.get("scale", 1.0))]
		"split": return "%d发 · %d° · %d%%" % [int(step.count), roundi(float(step.angle)), roundi(float(step.ratio) * 100.0)]
		"nova": return "%d发 · %d%%" % [int(step.count), roundi(float(step.ratio) * 100.0)]
		"orbit": return "%d颗 · 半径%d · %.1fs" % [int(step.count), roundi(float(step.radius)), float(step.seconds)]
		"zone": return "%s · %s · 半径%d" % [Pattern.RULES.zone.trigger[step.trigger], Pattern.RULES.zone.effect[step.effect], roundi(float(step.radius))]
		"status": return "%.1fs · %d%%" % [float(step.seconds), roundi(float(step.strength) * 100.0)]
		"motion":
			var mlbl := str(step.get("label", "自绘轨迹")) if String(step.style) == "custom" else str(Pattern.RULES.motion.style.get(step.style, "轨迹"))
			return "%s · 振幅%d" % [mlbl, roundi(float(step.amp))]
		"utility": return "%.1fs · %d%%" % [float(step.seconds), roundi(float(step.power) * 100.0)]
		"turn": return "偏折 %d°" % roundi(float(step.degrees))
		"bounce": return "%d 次弹射" % int(step.count)
		"pierce": return "%d 次穿透" % int(step.count)
		"damage": return "×%.2f 伤害" % float(step.mult)
		"speed": return "×%.2f 弹速" % float(step.factor)
		"ammo": return "耗弹 %d" % int(step.cost)
		"wait": return "先飞 0.14s"
		_: return _step_display_name(step, si)

func _stage_pill_btn(text: String, col: Color, active: bool, populated: bool, callback: Callable, tip: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 26)
	b.add_theme_font_override("font", host.font)
	b.add_theme_font_size_override("font_size", 13)
	b.tooltip_text = tip
	if active:
		b.add_theme_color_override("font_color", Display.INK_DARK)
		b.add_theme_color_override("font_hover_color", Display.INK_DARK)
		var ab := _box(col, col, 2)
		ab.content_margin_left = 8
		ab.content_margin_right = 8
		b.add_theme_stylebox_override("normal", ab)
		b.add_theme_stylebox_override("hover", ab)
		b.add_theme_stylebox_override("pressed", ab)
	else:
		b.add_theme_color_override("font_color", col if populated else Display.DIM)
		b.add_theme_color_override("font_hover_color", Display.INK_DARK)
		var nb := _box(Color(col, 0.14) if populated else Display.SURFACE_SUB, Color(col, 0.45) if populated else Color(1.0, 1.0, 1.0, 0.12), 2, col if populated else Color.TRANSPARENT)
		nb.content_margin_left = 7
		nb.content_margin_right = 7
		var hb := _box(col, col, 2)
		hb.content_margin_left = 7
		hb.content_margin_right = 7
		b.add_theme_stylebox_override("normal", nb)
		b.add_theme_stylebox_override("hover", hb)
		b.add_theme_stylebox_override("pressed", hb)
	b.pressed.connect(callback)
	return b

func _arrow_lbl(sym: String, col: Color) -> Label:
	var l := Label.new()
	l.text = sym
	l.add_theme_font_override("font", host.font)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", col)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(0, 26)
	return l

func _make_step_chip(step: Dictionary, si: int, selected: bool, stage_col: Color) -> Button:
	var label := _step_display_name(step, si)
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 26)
	b.add_theme_font_override("font", host.font)
	b.add_theme_font_size_override("font_size", 13)
	if selected:
		b.add_theme_color_override("font_color", Display.INK_DARK)
		b.add_theme_color_override("font_hover_color", Display.INK_DARK)
		b.add_theme_color_override("font_pressed_color", Display.INK_DARK)
		var sb := _box(Display.EF_YELLOW, Display.EF_YELLOW, 2)
		sb.content_margin_left = 9
		sb.content_margin_right = 9
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", _box(Display.EF_YELLOW_HOVER, Display.EF_YELLOW_HOVER, 2))
		b.add_theme_stylebox_override("pressed", _box(Display.EF_YELLOW_PRESSED, Display.EF_YELLOW_PRESSED, 2))
		b.tooltip_text = "正在微调「%s」· 再次点击返回总览" % label
	else:
		b.add_theme_color_override("font_color", Display.TEXT)
		b.add_theme_color_override("font_hover_color", Display.INK_DARK)
		b.add_theme_color_override("font_pressed_color", Display.INK_DARK)
		var norm := _box(Display.SURFACE_ELEV, Color(stage_col, 0.55), 2, stage_col)
		norm.content_margin_left = 8
		norm.content_margin_right = 8
		var hov := _box(Display.EF_YELLOW, Display.EF_YELLOW, 2)
		hov.content_margin_left = 8
		hov.content_margin_right = 8
		b.add_theme_stylebox_override("normal", norm)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", _box(Display.EF_YELLOW_PRESSED, Display.EF_YELLOW_PRESSED, 2))
		b.tooltip_text = "点击单独微调「%s」（支持切换触发、变体、顺序与数值）" % label
	b.pressed.connect(select_step.bind(si))
	return b

func _refresh_step_chips() -> void:
	for ch in step_chips.get_children():
		step_chips.remove_child(ch)
		ch.queue_free()
	var steps: Array = working_spec.get("steps", [])
	var buckets := {"muzzle":[], "flight":[], "hit":[], "end":[]}
	for si in steps.size():
		buckets[_step_stage(steps[si], si)].append(si)
	var is_overview := selected_step_idx < 0 and selected_stage == ""
	step_chips.add_child(_stage_pill_btn("总览", Display.EF_YELLOW, is_overview, true, select_overview, "显示全部核心参数与已装模块总览"))
	step_chips.add_child(_arrow_lbl("｜", Display.DIM))
	var focus_node: Control = null
	var can_rm_any := steps.size() > 1
	for sti in STAGE_META.size():
		var st: Array = STAGE_META[sti]
		var id: String = st[0]
		var scol: Color = st[2]
		var ids: Array = buckets[id]
		if sti > 0:
			step_chips.add_child(_arrow_lbl("➔", Display.DIM))
		var st_active := selected_step_idx < 0 and selected_stage == id
		var st_btn := _stage_pill_btn(st[1], scol, st_active, not ids.is_empty(), select_stage.bind(id), "筛选/编辑「%s」阶段模块" % st[1])
		step_chips.add_child(st_btn)
		if st_active:
			focus_node = st_btn
		var ordered_ids: Array = ids
		var companion_ids: Array = []
		if id == "flight":
			ordered_ids = []
			for si in ids:
				if String(steps[si].op) in FLIGHT_OPS:
					ordered_ids.append(si)
				else:
					companion_ids.append(si)
		for pos in ordered_ids.size():
			var si: int = ordered_ids[pos]
			var step: Dictionary = steps[si]
			if id == "flight" and pos > 0:
				step_chips.add_child(_arrow_lbl("→", Display.EF_YELLOW))
			var chip := _make_step_chip(step, si, si == selected_step_idx, scol)
			if can_rm_any:
				var grp := HBoxContainer.new()
				grp.add_theme_constant_override("separation", 1)
				grp.add_child(chip)
				grp.add_child(_make_chip_del_btn(step, si))
				step_chips.add_child(grp)
			else:
				step_chips.add_child(chip)
			if si == selected_step_idx or st_active or si == pending_chip_remove_idx:
				focus_node = chip
		if not companion_ids.is_empty():
			if not ordered_ids.is_empty():
				step_chips.add_child(_arrow_lbl("·", Display.DIM))
			for si in companion_ids:
				var step: Dictionary = steps[si]
				var chip := _make_step_chip(step, si, si == selected_step_idx, scol)
				if can_rm_any:
					var grp := HBoxContainer.new()
					grp.add_theme_constant_override("separation", 1)
					grp.add_child(chip)
					grp.add_child(_make_chip_del_btn(step, si))
					step_chips.add_child(grp)
				else:
					step_chips.add_child(chip)
				if si == selected_step_idx or st_active or si == pending_chip_remove_idx:
					focus_node = chip
	if focus_node != null:
		call_deferred("_ensure_chip_visible", focus_node)
	for title in quick_buttons:
		var qb: Button = quick_buttons[title]
		var is_rep: bool = title in REPEATABLE_QUICK
		var st_col := _quick_stage_color(title)
		if is_rep:
			var cnt := _matching_quick_count(title)
			qb.text = ("+ %s · %d" % [title, cnt]) if cnt > 0 else ("+ " + title)
			qb.tooltip_text = ("已装 %d 个，点击再追加「%s」并展开微调" % [cnt, title]) if cnt > 0 else ("点击追加「%s」（可多段叠加并调顺序）" % title)
			if cnt > 0:
				qb.add_theme_color_override("font_color", Display.EF_YELLOW)
				qb.add_theme_color_override("font_hover_color", Display.INK_DARK)
				qb.add_theme_stylebox_override("normal", _box(Color("222015"), Color(Display.EF_YELLOW, 0.72), 2, Display.EF_YELLOW))
				qb.add_theme_stylebox_override("hover", _box(Display.EF_YELLOW, Display.EF_YELLOW, 2))
			else:
				qb.add_theme_color_override("font_color", Display.TEXT)
				qb.add_theme_color_override("font_hover_color", Display.INK_DARK)
				qb.add_theme_stylebox_override("normal", _box(Display.CARD, Color(st_col, 0.50), 2, st_col))
				qb.add_theme_stylebox_override("hover", _box(Display.EF_YELLOW, Display.EF_YELLOW, 2))
		else:
			var active := _matching_quick_step(title) >= 0
			qb.text = ("✓ " + title + " ×") if active else ("+ " + title)
			qb.tooltip_text = ("已装入，点击移除「%s」；点流程条标签可单独微调" if active else "点击添加「%s」并展开微调") % title
			if active:
				qb.add_theme_color_override("font_color", Display.MINT)
				qb.add_theme_color_override("font_hover_color", Color.WHITE)
				qb.add_theme_stylebox_override("normal", _box(Color("162622"), Display.MINT, 2, Display.MINT))
				qb.add_theme_stylebox_override("hover", _box(Display.RED, Display.RED, 2))
			else:
				qb.add_theme_color_override("font_color", Display.TEXT)
				qb.add_theme_color_override("font_hover_color", Display.INK_DARK)
				qb.add_theme_stylebox_override("normal", _box(Display.CARD, Color(st_col, 0.50), 2, st_col))
				qb.add_theme_stylebox_override("hover", _box(Display.EF_YELLOW, Display.EF_YELLOW, 2))

func _ensure_chip_visible(node: Control) -> void:
	if is_instance_valid(node) and is_instance_valid(step_bar) and step_chips.is_ancestor_of(node):
		step_bar.ensure_control_visible(node)

func _toggle_quick_block(title: String) -> bool:
	if title in REPEATABLE_QUICK:
		return quick_add(title)
	var idx := _matching_quick_step(title)
	if idx >= 0:
		return remove_step(idx)
	return quick_add(title)

func move_step(step_idx: int, delta: int) -> bool:
	if not _can_tune() or step_idx < 0 or step_idx >= working_spec.steps.size() or delta == 0:
		return false
	var flight_indices: Array[int] = []
	for i in working_spec.steps.size():
		if String(working_spec.steps[i].op) in FLIGHT_OPS:
			flight_indices.append(i)
	var pos := flight_indices.find(step_idx)
	var target_pos := pos + delta
	if pos < 0 or target_pos < 0 or target_pos >= flight_indices.size():
		return false
	var candidate := working_spec.duplicate(true)
	var other_idx: int = flight_indices[target_pos]
	var tmp: Dictionary = candidate.steps[step_idx]
	candidate.steps[step_idx] = candidate.steps[other_idx]
	candidate.steps[other_idx] = tmp
	if selected_step_idx == step_idx:
		selected_step_idx = other_idx
	return _commit_edit(candidate, true)

func remove_step(step_idx: int) -> bool:
	if not _can_tune() or step_idx < 0 or step_idx >= working_spec.steps.size():
		return false
	if working_spec.steps.size() <= 1:
		status_lbl.text = "至少保留 1 个模块，可先新增其他积木再移除当前项。"
		status_lbl.add_theme_color_override("font_color", Display.GOLD)
		return false
	var old_stage := _step_stage(working_spec.steps[step_idx], step_idx)
	var candidate := working_spec.duplicate(true)
	candidate.steps.remove_at(step_idx)
	editing_layer = 0
	if selected_step_idx == step_idx:
		selected_step_idx = -1
		var still_has := false
		for ci in candidate.steps.size():
			if _step_stage(candidate.steps[ci], ci) == old_stage:
				still_has = true
				break
		selected_stage = old_stage if still_has else ""
	elif selected_step_idx > step_idx:
		selected_step_idx -= 1
	return _commit_edit(candidate, true)

func _flow_summary(steps: Array, verbose := false) -> String:
	var vis_list := steps.filter(func(s): return String(s.op) == "visual")
	var main_shape := ""
	var child_shape := ""
	if not vis_list.is_empty():
		main_shape = str(vis_list[0].get("label", Pattern.RULES.visual.shape.get(vis_list[0].get("shape", ""), "弹体")))
	if vis_list.size() >= 2:
		child_shape = str(vis_list[1].get("label", Pattern.RULES.visual.shape.get(vis_list[1].get("shape", ""), "子弹")))
	var muzzle := PackedStringArray()
	var flight := PackedStringArray()
	var hit := PackedStringArray()
	var finish := PackedStringArray()
	if main_shape != "":
		muzzle.append(main_shape)
	for si in steps.size():
		var s: Dictionary = steps[si]
		match String(s.op):
			"star": muzzle.append("星形")
			"trail": muzzle.append("光幕")
			"fusion": muzzle.append("融合")
			"motion":
				var mlbl: String = str(s.get("label", "自绘")) if String(s.style) == "custom" else str(Pattern.RULES.motion.style[s.style]).left(2)
				flight.append(mlbl)
			"bounce": flight.append("弹射%d" % int(s.count))
			"pierce": flight.append("穿透%d" % int(s.count))
			"wait": flight.append("先飞")
			"split":
				var tag := "分裂%d" % int(s.count)
				if child_shape != "":
					tag += "(%s)" % child_shape
				flight.append(tag)
			"turn": flight.append("偏折%d°" % roundi(float(s.degrees)))
			"heavy": flight.append("重弹")
			"seek": flight.append("索敌")
			"speed":
				if absf(float(s.factor) - 1.0) >= 0.05:
					flight.append("弹速×%.1f" % float(s.factor))
			"zone":
				var zname := _effect_name(s)
				if String(s.trigger) == "trail":
					flight.append(zname)
				elif String(s.trigger) == "end":
					finish.append(zname)
				else:
					hit.append(zname)
			"blast": hit.append("爆炸")
			"status": hit.append(Pattern.RULES.status.kind[s.kind])
			"nova":
				var ntag := "环爆%d" % int(s.count)
				if child_shape != "":
					ntag += "(%s)" % child_shape
				finish.append(ntag)
			"orbit": finish.append("环绕%d" % int(s.count))
			"utility":
				var utag: String = "浮游炮" if String(s.kind) == "turret" else "转敌弹"
				if String(s.kind) == "turret" and child_shape != "":
					utag += "(%s)" % child_shape
				finish.append(utag)
	if verbose:
		var segs := PackedStringArray()
		if not muzzle.is_empty():
			segs.append("出膛：" + "·".join(muzzle))
		if not flight.is_empty():
			segs.append("飞行(按序)：" + " → ".join(flight))
		if not hit.is_empty():
			segs.append("命中/沿途：" + " + ".join(hit))
		if not finish.is_empty():
			segs.append("终点/衍生：" + " + ".join(finish))
		return "  ｜  ".join(segs) if not segs.is_empty() else "标准单发直飞"
	var parts := PackedStringArray()
	if not muzzle.is_empty():
		parts.append("·".join(muzzle) + "出膛")
	if not flight.is_empty():
		parts.append("→".join(flight))
	if not hit.is_empty():
		parts.append("+".join(hit))
	if not finish.is_empty():
		parts.append("+".join(finish))
	return " → ".join(parts) if not parts.is_empty() else "标准直飞"

func _effect_name(step: Dictionary) -> String:
	match step.op:
		"zone":
			var element: String = "牵引" if step.effect == "pull" else Pattern.RULES.zone.element[step.element]
			return element + {"trail":"路径", "hit":"命中", "end":"终点"}[step.trigger]
		"motion":
			if String(step.style) == "custom" and str(step.get("label", "")) != "":
				return str(step.label)
			return Pattern.RULES.motion.style[step.style]
		"utility", "status": return Pattern.RULES[step.op].kind[step.kind]
		"visual": return "分裂子弹"
	return Pattern.TITLES[step.op]

func _rebuild_tune_controls() -> void:
	for ch in tune_content.get_children():
		if ch != core_content:
			tune_content.remove_child(ch)
			ch.queue_free()
	_refresh_sections()
	if not _can_tune():
		return
	var steps: Array = working_spec.get("steps", [])
	if selected_step_idx >= steps.size():
		selected_step_idx = -1
	_refresh_pinned_controls()
	var content_w := 714.0 if docked_lab else 914.0
	if selected_step_idx >= 0:
		core_content.visible = false
		_build_module_inspector(selected_step_idx, content_w)
		return
	if selected_stage != "":
		core_content.visible = false
		_build_stage_panel(selected_stage, content_w)
		return
	core_content.visible = true
	var index := 6
	for si in steps.size():
		var step: Dictionary = steps[si]
		if step.op in ["damage", "speed", "ammo", "visual"] and si == _step_index(step.op):
			continue
		var rules: Dictionary = Pattern.RULES[step.op]
		for key in rules:
			if rules[key] is Dictionary:
				continue
			var name_text: String = {"scale":"尺寸", "spin":"自转", "seconds":"时长", "count":"发数", "ratio":"比例"}.get(key, Pattern.PARAM_NAMES[key])
			var title := _label(tune_content, "%s · %s" % [_step_display_name(step, si), name_text], Rect2(), Display.READ_BODY, 13)
			var slider := _slider(tune_content, Rect2(), step.op, key)
			slider.value = step[key]
			var value_lbl := _label(tune_content, _format_param_value(key, step[key]), Rect2(), Display.EF_YELLOW, 13)
			value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_layout_param(index, title, slider, value_lbl)
			slider.value_changed.connect(_on_effect_changed.bind(si, key, slider, value_lbl))
			index += 1
	var h := maxf(108.0, float(ceili(index / 2.0) * 36))
	tune_content.custom_minimum_size = Vector2(content_w, h)
	tune_content.size = Vector2(content_w, h)

func _build_module_inspector(si: int, content_w: float) -> void:
	var steps: Array = working_spec.steps
	var step: Dictionary = steps[si]
	var st_id := _step_stage(step, si)
	var st_info := _stage_info(st_id)
	var scol: Color = st_info[2]
	var dname := _step_display_name(step, si)
	var rx := content_w - 6.0
	var gap := 5.0
	var back_ov := _button(tune_content, "← 总览", Rect2(rx - 68.0, 2, 68.0, 28), Display.DIM, select_overview)
	back_ov.tooltip_text = "返回核心与全部参数总览"
	rx -= 68.0 + gap
	var rm_btn := _button(tune_content, "× 移除", Rect2(rx - 60.0, 2, 60.0, 28), Display.RED, remove_step.bind(si))
	rm_btn.disabled = steps.size() <= 1
	rm_btn.tooltip_text = "移除「%s」" % dname if steps.size() > 1 else "至少保留 1 个模块"
	rx -= 60.0 + gap
	var sv_btn := _button(tune_content, "存库", Rect2(rx - 54.0, 2, 54.0, 28), Display.CYAN, prompt_save_snippet.bind(si))
	sv_btn.tooltip_text = "将「%s」单独保存到模块库（%d/%d）以便后续复用" % [dname, module_library.size(), NlForge.MAX_MODULE_SNIPPETS]
	rx -= 54.0 + gap
	if String(step.op) == "visual":
		var ai_v := _button(tune_content, "AI 定制", Rect2(rx - 72.0, 2, 72.0, 28), Display.EF_YELLOW, open_stage_ai_dialog.bind("visual", si))
		ai_v.tooltip_text = "用自然语言或外接 AI 重新定制此弹体外形"
		rx -= 72.0 + gap
	if String(step.op) in ["split", "nova", "utility"]:
		var cv_btn := _button(tune_content, "子造型", Rect2(rx - 64.0, 2, 64.0, 28), Display.MINT, focus_child_visual)
		cv_btn.tooltip_text = "编辑分裂/环爆/浮游炮衍生的第二阶段造型"
		rx -= 64.0 + gap
	if OP_TO_QUICK.has(String(step.op)):
		var dup_btn := _button(tune_content, "+ 再加", Rect2(rx - 60.0, 2, 60.0, 28), Display.EF_YELLOW, duplicate_step.bind(si))
		dup_btn.tooltip_text = "再追加一段「%s」" % OP_TO_QUICK[String(step.op)]
		rx -= 60.0 + gap
	if st_id == "flight" and String(step.op) in FLIGHT_OPS:
		var flight_ids: Array[int] = []
		for fi in steps.size():
			if String(steps[fi].op) in FLIGHT_OPS:
				flight_ids.append(fi)
		if flight_ids.size() >= 2:
			var fpos := flight_ids.find(si)
			var next_btn := _button(tune_content, "▶ 延后", Rect2(rx - 64.0, 2, 64.0, 28), Display.EF_YELLOW, move_step.bind(si, 1))
			next_btn.disabled = fpos >= flight_ids.size() - 1
			rx -= 64.0 + gap
			var prev_btn := _button(tune_content, "◀ 提前", Rect2(rx - 64.0, 2, 64.0, 28), Display.EF_YELLOW, move_step.bind(si, -1))
			prev_btn.disabled = fpos <= 0
			rx -= 64.0 + gap
	var hdr := _label(tune_content, "◆ %s  ·  %s" % [st_info[1], dname], Rect2(6, 2, maxf(120.0, rx - 10.0), 28), scol, 14)
	hdr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var cur_y := 34.0
	var has_controls := false
	if String(step.op) == "visual":
		has_controls = true
		var lidx := 0 if si == _step_index("visual") else 1
		var col_w := floorf((content_w - 22.0) * 0.5)
		for vi in VISUAL_ATTRS.size():
			var attr: String = VISUAL_ATTRS.keys()[vi]
			var option := str(Pattern.RULES.visual[attr].get(step.get(attr, ""), "—"))
			if attr == "shape" and step.get("shape") == "custom":
				option = str(step.get("label", option))
			var vx := 6.0 + float(vi % 2) * (col_w + 10.0)
			var vy := cur_y + float(vi / 2) * 32.0
			_button(tune_content, "%s：%s ▸" % [VISUAL_ATTRS[attr], option], Rect2(vx, vy, col_w, 26), scol, open_visual_picker.bind(attr, lidx))
		cur_y += 66.0
	elif String(step.op) == "motion":
		has_controls = true
		var mlbl := str(step.get("label", "自绘轨迹")) if String(step.style) == "custom" else str(Pattern.RULES.motion.style.get(step.style, "轨迹"))
		var wcnt := (step.get("waypoints", []) as Array).size() if String(step.style) == "custom" else 0
		var m_cap := "轨迹：%s（%d航点） ▸" % [mlbl, wcnt] if wcnt > 0 else "轨迹：%s（打开目录 / 自绘原型） ▸" % mlbl
		_button(tune_content, m_cap, Rect2(6, cur_y, content_w - 156.0, 28), scol, open_motion_picker.bind(si))
		_button(tune_content, "AI 定制轨迹", Rect2(content_w - 144.0, cur_y, 138.0, 28), Display.EF_YELLOW, open_stage_ai_dialog.bind("motion", si))
		cur_y += 34.0
	else:
		var rules: Dictionary = Pattern.RULES[step.op]
		for key in rules:
			if not (rules[key] is Dictionary):
				continue
			has_controls = true
			var row_lbl := _label(tune_content, Pattern.PARAM_NAMES.get(key, key), Rect2(6, cur_y, 76, 26), Display.DIM, 13)
			row_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var opts: Array = rules[key].keys()
			var n := opts.size()
			var avail := content_w - 92.0
			var opt_gap := 6.0
			var bw := floorf((avail - opt_gap * float(n - 1)) / float(n))
			for oi in n:
				var ok: String = str(opts[oi])
				var olbl: String = str(rules[key][ok])
				var ob := _button(tune_content, olbl, Rect2(86.0 + float(oi) * (bw + opt_gap), cur_y, bw, 26), scol, _on_enum_selected.bind(si, key, ok))
				if str(step.get(key, "")) == ok:
					ob.add_theme_color_override("font_color", Display.INK_DARK)
					ob.add_theme_color_override("font_hover_color", Display.INK_DARK)
					ob.add_theme_stylebox_override("normal", _box(Display.EF_YELLOW, Display.EF_YELLOW, 2))
					ob.add_theme_stylebox_override("hover", _box(Display.EF_YELLOW_HOVER, Display.EF_YELLOW_HOVER, 2))
			cur_y += 30.0
	var num_rules: Dictionary = Pattern.RULES[step.op]
	var sidx := 0
	var pitch := 360.0 if docked_lab else 460.0
	for key in num_rules:
		if num_rules[key] is Dictionary:
			continue
		has_controls = true
		var name_text: String = {"scale":"尺寸", "spin":"自转", "seconds":"时长", "count":"发数", "ratio":"比例"}.get(key, Pattern.PARAM_NAMES[key])
		var x := 6.0 + float(sidx % 2) * pitch
		var y := cur_y + float(sidx / 2) * 32.0
		var title := _label(tune_content, "%s · %s" % [dname, name_text], Rect2(x, y, 128, 32), Display.READ_BODY, 13)
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var slider := _slider(tune_content, Rect2(x + 130.0, y + 3.0, pitch - 200.0, 26.0), step.op, key)
		slider.value = step[key]
		var value_lbl := _label(tune_content, _format_param_value(key, step[key]), Rect2(x + pitch - 68.0, y, 54, 32), Display.EF_YELLOW, 13)
		value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slider.value_changed.connect(_on_effect_changed.bind(si, key, slider, value_lbl))
		sidx += 1
	if sidx > 0:
		cur_y += float(ceili(float(sidx) / 2.0) * 32)
	if not has_controls:
		var note := Label.new()
		note.position = Vector2(10, cur_y + 4)
		note.size = Vector2(content_w - 20.0, 68)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_font_override("font", host.font)
		note.add_theme_font_size_override("font_size", 13)
		note.add_theme_color_override("font_color", Display.READ_BODY)
		note.add_theme_constant_override("line_spacing", 4)
		note.text = STEP_NOTES.get(String(step.op), "此模块已激活，点上方「✕ 移除」可卸下。")
		tune_content.add_child(note)
		cur_y += 76.0
	var total_h := maxf(120.0, cur_y + 6.0)
	tune_content.custom_minimum_size = Vector2(content_w, total_h)
	tune_content.size = Vector2(content_w, total_h)

func _build_stage_panel(stage_id: String, content_w: float) -> void:
	var st_info := _stage_info(stage_id)
	var scol: Color = st_info[2]
	var steps: Array = working_spec.steps
	var ids: Array[int] = []
	for si in steps.size():
		if _step_stage(steps[si], si) == stage_id:
			ids.append(si)
	var rx := content_w - 6.0
	_button(tune_content, "← 总览", Rect2(rx - 68.0, 2, 68.0, 28), Display.DIM, select_overview)
	rx -= 73.0
	var save_stage_btn := _button(tune_content, "存本阶段", Rect2(rx - 78.0, 2, 78.0, 28), Display.CYAN, prompt_save_stage_combo.bind(stage_id))
	save_stage_btn.disabled = ids.is_empty()
	save_stage_btn.tooltip_text = "将本阶段全部 %d 个模块打包存为 1 条自制模组（模块库 %d/%d）" % [ids.size(), module_library.size(), NlForge.MAX_MODULE_SNIPPETS] if not ids.is_empty() else "本阶段暂无可打包保存的模块"
	rx -= 83.0
	var ai_stage_btn := _button(tune_content, "AI 定制", Rect2(rx - 76.0, 2, 76.0, 28), Display.EF_YELLOW, open_stage_ai_dialog.bind(stage_id, -1))
	ai_stage_btn.tooltip_text = "只针对「%s」阶段用本地规则或外接 AI 定制效果，不覆盖其他阶段" % st_info[1]
	rx -= 82.0
	var hdr := _label(tune_content, "◆ %s  ·  %s" % [st_info[1], st_info[3]], Rect2(6, 2, maxf(120.0, rx - 6.0), 28), scol, 13)
	hdr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var add_lbl := _label(tune_content, "本阶段可加", Rect2(6, 36, 78, 26), Display.DIM, 13)
	add_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var q_list: Array = STAGE_QUICK.get(stage_id, []).duplicate()
	var extra_visual := ""
	if stage_id == "muzzle" and _step_index("visual") < 0:
		extra_visual = "主弹造型"
	elif stage_id == "end" and _step_index("visual", 1) < 0:
		extra_visual = "子弹造型"
	var entries: Array = []
	for qtitle in q_list:
		entries.append({"kind": "quick", "title": qtitle})
	if extra_visual != "":
		entries.append({"kind": "visual", "title": extra_visual})
	var per_row := 5
	var avail := content_w - 94.0
	var q_gap := 6.0
	var rows := maxi(1, ceili(float(entries.size()) / float(per_row)))
	for ri in rows:
		var start_i := ri * per_row
		var end_i := mini(entries.size(), start_i + per_row)
		var row_cnt := end_i - start_i
		var q_w := floorf((avail - q_gap * float(maxi(0, row_cnt - 1))) / float(maxi(1, row_cnt)))
		var ry := 36.0 + float(ri) * 32.0
		for ci in row_cnt:
			var item: Dictionary = entries[start_i + ci]
			var bx := 88.0 + float(ci) * (q_w + q_gap)
			if item.kind == "visual":
				var cb: Callable = _add_primary_visual_and_focus if item.title == "主弹造型" else focus_child_visual
				_button(tune_content, "+ " + item.title, Rect2(bx, ry, q_w, 26), scol, cb)
			else:
				var qtitle: String = item.title
				var is_rep: bool = qtitle in REPEATABLE_QUICK
				var active: bool = (not is_rep) and (_matching_quick_step(qtitle) >= 0)
				var cap: String = ("✓ " + qtitle) if active else ("+ " + qtitle)
				var qb := _button(tune_content, cap, Rect2(bx, ry, q_w, 26), scol, _stage_add_or_focus.bind(qtitle))
				if active:
					qb.add_theme_color_override("font_color", Display.MINT)
					qb.add_theme_stylebox_override("normal", _box(Color("162622"), Display.MINT, 2, Display.MINT))
	var cur_y := 38.0 + float(rows) * 32.0
	# 四阶段常驻「我的收藏」栏：同时收录单步模块、自制外观与多步阶段组合模组
	var saved_for_stage: Array = []
	for sn in module_library:
		var cat: String = str(sn.get("category", "gameplay"))
		if (cat == "visual" and stage_id in ["muzzle", "end"]) or (cat in ["gameplay", "combo"] and str(sn.get("stage", "")) == stage_id):
			saved_for_stage.append(sn)
	var fav_lbl := _label(tune_content, "我的收藏", Rect2(6, cur_y, 78, 26), Display.CYAN, 13)
	fav_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if saved_for_stage.is_empty():
		var hint_lbl := _label(tune_content, "暂无本阶段收藏 · 配好后点「存本阶段」或单步「存库」即可复用", Rect2(88, cur_y, avail - 96.0, 26), Display.DIM, 13)
		hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_button(tune_content, "模块库 ▸", Rect2(content_w - 94.0, cur_y, 88.0, 26), Display.DIM, open_module_library_picker)
	else:
		var show_n := mini(4, saved_for_stage.size())
		var extra_more := saved_for_stage.size() > 4
		var cols := show_n + (1 if extra_more else 0)
		var fw := floorf((avail - q_gap * float(maxi(0, cols - 1))) / float(maxi(1, cols)))
		for fi in show_n:
			var sn: Dictionary = saved_for_stage[fi]
			var v_layer := 1 if (stage_id == "end" and sn.category == "visual") else (0 if sn.category == "visual" else -1)
			var scnt: int = (sn.get("steps", []) as Array).size()
			var cap_txt: String = ("+ ✦%s(%d步)" % [sn.name, scnt]) if scnt > 1 else ("+ ✦" + str(sn.name))
			var fb := _button(tune_content, cap_txt, Rect2(88.0 + float(fi) * (fw + q_gap), cur_y, fw, 26), Display.EF_YELLOW if scnt > 1 else Display.CYAN, apply_module_snippet.bind(sn, v_layer))
			fb.tooltip_text = "插入自存模组「%s」（含 %d 个步骤）" % [sn.name, maxi(1, scnt)]
		if extra_more:
			_button(tune_content, "全部(%d) ▸" % saved_for_stage.size(), Rect2(88.0 + float(show_n) * (fw + q_gap), cur_y, fw, 26), Display.DIM, open_module_library_picker)
	cur_y += 32.0
	if ids.is_empty():
		var empty_lbl := _label(tune_content, "当前阶段暂无模块，点击上方按钮或「AI 定制」即可直接加入并微调。", Rect2(10, cur_y + 4, content_w - 20.0, 28), Display.DIM, 13)
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cur_y += 38.0
	else:
		var can_rm := steps.size() > 1
		for si in ids:
			var step: Dictionary = steps[si]
			var row_txt := "%s   ·   %s" % [_step_display_name(step, si), _step_brief(step, si)]
			_button(tune_content, row_txt, Rect2(6, cur_y, content_w - 218.0, 28), scol, select_step.bind(si, false))
			_button(tune_content, "微调 ▸", Rect2(content_w - 206.0, cur_y, 68.0, 28), scol, select_step.bind(si, false))
			_button(tune_content, "存库", Rect2(content_w - 132.0, cur_y, 56.0, 28), Display.CYAN, prompt_save_snippet.bind(si))
			var rmb := _button(tune_content, "× 移除", Rect2(content_w - 70.0, cur_y, 64.0, 28), Display.RED, remove_step.bind(si))
			rmb.disabled = not can_rm
			cur_y += 34.0
	var total_h := maxf(120.0, cur_y + 6.0)
	tune_content.custom_minimum_size = Vector2(content_w, total_h)
	tune_content.size = Vector2(content_w, total_h)

func _stage_add_or_focus(title: String) -> void:
	if not (title in REPEATABLE_QUICK):
		var idx := _matching_quick_step(title)
		if idx >= 0:
			select_step(idx, false)
			return
	quick_add(title)

func _add_primary_visual_and_focus() -> void:
	if toggle_visual_step():
		var vi := _step_index("visual")
		if vi >= 0:
			select_step(vi, false)

func _on_core_changed(value: float, op: String, key: String) -> void:
	if not _can_tune():
		return
	var idx := _step_index(op)
	if idx >= 0:
		tune_param(idx, key, value, false)
	else:
		var step := _new_visual() if op == "visual" else {"op":op}
		step[key] = roundi(value) if key == "cost" else snappedf(value, 0.01)
		_append_step(step, false)

func _on_effect_changed(value: float, idx: int, key: String, slider: HSlider, label: Label) -> void:
	if not _can_tune():
		return
	if tune_param(idx, key, value, false):
		label.text = _format_param_value(key, value)
	else:
		slider.set_value_no_signal(working_spec.steps[idx][key])

func _can_tune() -> bool:
	return _can_create() and not _teaching() and not working_spec.is_empty()

func _new_visual() -> Dictionary:
	return {"op":"visual","shape":"crystal","accent":"none","palette":"ice","trail_fx":"none","scale":1.0,"spin":0.0}

func _append_step(step: Dictionary, rebuild := true) -> bool:
	var candidate := working_spec.duplicate(true)
	candidate.steps.append(step)
	return _commit_edit(candidate, rebuild)

# 终审通过或可调平时才替换。拒绝重复效果、超限分支或不可合成的材料需求时保留原件。
func _commit_edit(candidate: Dictionary, rebuild: bool) -> bool:
	var src := String(review.get("audit_source", "local"))
	var note := String(review.get("ai_note", ""))
	if "参数已手调" not in note:
		note = (note + " 参数已手调并经本机 36 帧实时重测。").strip_edges()
	var audited := NlForge.audit_spec(candidate, _wave(), src, note)
	if not audited.has("spec"):
		status_lbl.text = audited.error
		status_lbl.add_theme_color_override("font_color", Display.RED)
		_refresh_pinned_controls()
		return false
	audited.prompt = input.text.strip_edges()
	audited.prompt_hash = NlForge.prompt_hash(audited.spec.name, audited.prompt)
	working_spec = audited.spec.duplicate(true)
	_live_trial = _live_trial or _installed()
	review = audited
	_dirty_draft = true
	_render_review(rebuild)
	_sync_trial()
	return true

func _quick_template(title: String) -> Dictionary:
	if QUICK_BLOCKS.has(title):
		return QUICK_BLOCKS[title]
	return EXTRA_STAGE_BLOCKS.get(title, {})

func quick_add(title: String, auto_focus := true) -> bool:
	var tmpl := _quick_template(title)
	if not _can_tune() or tmpl.is_empty():
		return false
	pending_chip_remove_idx = -1
	var step: Dictionary = tmpl.duplicate(true)
	if title == "分裂":
		var cur_branches := 1
		for s in working_spec.get("steps", []):
			if String(s.op) in ["split", "nova", "orbit"]:
				cur_branches *= maxi(1, int(s.get("count", 1)))
		if cur_branches * int(step.count) > 12 and cur_branches * 2 <= 12:
			step["count"] = 2
	if title == "红蓝融合" and _step_index("trail") < 0:
		var cand := working_spec.duplicate(true)
		cand.steps.append({"op": "trail", "tone": "dual"})
		cand.steps.append(step)
		if not _commit_edit(cand, true):
			return false
	elif not _append_step(step):
		return false
	if auto_focus and not working_spec.get("steps", []).is_empty():
		select_step(working_spec.steps.size() - 1, false)
	else:
		_reveal_last_effect()
	return true

func _reveal_last_effect() -> void:
	if not docked_lab:
		_select_tab(false)
	var last := tune_content.get_child(-1) as Control
	await get_tree().process_frame
	if is_instance_valid(last) and last.get_parent() == tune_content:
		tune_scroll.ensure_control_visible(last)

func tune_param(step_idx: int, key: String, value: Variant, rebuild := true) -> bool:
	if not _can_tune() or step_idx < 0 or step_idx >= working_spec.steps.size():
		return false
	var candidate := working_spec.duplicate(true)
	var step: Dictionary = candidate.steps[step_idx]
	if not Pattern.RULES[step.op].has(key):
		return false
	var rule: Variant = Pattern.RULES[step.op][key]
	if step.op == "visual" and key == "shape" and NlForge.CUSTOM_SHAPES.has(value):
		var prototype: Dictionary = NlForge.CUSTOM_SHAPES[value]
		step.shape = "custom"
		step.label = prototype.label
		step.primitives = prototype.primitives.duplicate(true)
	elif step.op == "motion" and key == "style" and NlForge.CUSTOM_MOTIONS.has(value):
		var mproto: Dictionary = NlForge.CUSTOM_MOTIONS[value]
		step.style = "custom"
		step.label = mproto.label
		step.waypoints = mproto.waypoints.duplicate(true)
		step.amp = int(mproto.get("amp", step.get("amp", 28)))
		step.freq = float(mproto.get("freq", step.get("freq", 2.0)))
	elif rule is Dictionary:
		if not rule.has(str(value)):
			return false
		step[key] = str(value)
		if key == "shape" and value != "custom":
			step.erase("label")
			step.erase("primitives")
		if step.op == "motion" and key == "style" and str(value) != "custom":
			step.erase("label")
			step.erase("waypoints")
	else:
		var bounded := clampf(float(value), float(rule[0]), float(rule[1]))
		step[key] = roundi(bounded) if key in ["count", "cost"] else snappedf(bounded, 0.01)
	return _commit_edit(candidate, rebuild)

func _select_stage(index: int) -> void:
	if _can_tune() and _step_index("visual", index) >= 0:
		editing_layer = index
		_refresh_pinned_controls()

func _cycle_current_layer(attr: String) -> void:
	cycle_visual_attr(attr, editing_layer)

func cycle_visual_attr(attr: String, layer_index := 0) -> bool:
	if not _can_tune() or not VISUAL_ATTRS.has(attr):
		return false
	var vi := _step_index("visual", layer_index)
	if vi < 0:
		return false
	var opts: Array = Pattern.RULES.visual[attr].keys()
	var step: Dictionary = working_spec.steps[vi]
	var cur: String = step[attr]
	if attr == "shape":
		opts.erase("custom")
		opts.append_array(NlForge.CUSTOM_SHAPES.keys())
		if cur == "custom":
			for id in NlForge.CUSTOM_SHAPES:
				if NlForge.CUSTOM_SHAPES[id].label == step.get("label"):
					cur = id
					break
	return tune_param(vi, attr, opts[(opts.find(cur) + 1) % opts.size()])

func toggle_visual_step() -> bool:
	if not _can_tune():
		return false
	var vi := _step_index("visual")
	if vi < 0:
		return _append_step(_new_visual())
	if working_spec.steps.size() == 1 or _step_index("visual", 1) >= 0:
		return false
	var candidate := working_spec.duplicate(true)
	candidate.steps.remove_at(vi)
	return _commit_edit(candidate, true)

func toggle_second_visual() -> bool:
	if not _can_tune():
		return false
	var second := _step_index("visual", 1)
	if second >= 0:
		var candidate := working_spec.duplicate(true)
		candidate.steps.remove_at(second)
		return _commit_edit(candidate, true)
	editing_layer = 1
	var child_visual := {"op":"visual","shape":"ring","accent":"halo","palette":"gold","trail_fx":"none","scale":1.0,"spin":1.8}
	var updated := working_spec.duplicate(true)
	if _step_index("visual") < 0:
		updated.steps.append(_new_visual())
	updated.steps.append(child_visual)
	if not _commit_edit(updated, true):
		return false
	_reveal_last_effect()
	return true

func _trigger_rebalance() -> void:
	if not _can_create() or working_spec.is_empty():
		return
	if review.get("audit_status") == "overpowered" and review.get("tuned_audit", {}).get("ok", false):
		review = review.tuned_audit
		working_spec = review.spec.duplicate(true)
		selected_step_idx = -1
		selected_stage = ""
		review.prompt = input.text.strip_edges()
		review.prompt_hash = NlForge.prompt_hash(review.spec.name, review.prompt)
		_dirty_draft = true
		_render_review(true)
		_sync_trial()

func _on_name_changed(new_name: String) -> void:
	# 手调动作并不写回原文，改名时直接复审现有动作，避免重解析丢失滑条和快捷玩法。
	if not _can_tune() or review.get("prompt", "") != input.text.strip_edges():
		refresh_parse()
		return
	var candidate := working_spec.duplicate(true)
	candidate.name = NlForge.resolve_name(new_name, input.text, "自制芯")
	submitted = _signature()
	_commit_edit(candidate, false)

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
		var syn := NlForge.synthesize_for_board(host.board, synth_seq)
		synth_seq += 1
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
	_layout(false)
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
	_layout(context == "lab")
	_dirty_draft = false
	_live_trial = false
	pending_replace = ""
	card.show()
	is_open = true
	visible = true
	if docked_lab:
		host.sync_forge_layout()
		if is_instance_valid(_entry_tween):
			_entry_tween.kill()
		backdrop.modulate.a = 0.45
		_entry_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_entry_tween.tween_property(backdrop, "modulate:a", 1.0, 0.18)
	page = 0
	warehouse_room = "player"
	selected_step_idx = -1
	selected_stage = ""
	pending_chip_remove_idx = -1
	module_library = NlForge.load_module_library(module_library_path)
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
	tune_panel.hide()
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
	page_title.visible = not docked_lab
	_place(status_lbl, Rect2(12, 586, 436, 46) if docked_lab else Rect2(24, 572, 440, 54))
	forge_page.show()
	forge_tab.disabled = true
	library_tab.disabled = _teaching()
	default_tab.disabled = _teaching()
	_sync_tab_styles(forge_tab)
	auto_save.visible = mode == "shop"
	save_btn.visible = not _teaching()
	install_btn.visible = mode != "library"
	page_title.text = "%dG · ✦%d/6" % [host.credits, host.wildcard_cores] if mode == "shop" else "自由靶场 · 免费试射"
	if review.is_empty() or submitted != _signature():
		refresh_parse(false)
	else:
		_render_review()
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
	_refresh_sections()
	page_title.show()
	save_btn.hide()
	install_btn.hide()
	lib_row.show()
	default_tab.disabled = room == "default"
	library_tab.disabled = room == "player"
	forge_tab.disabled = mode == "library"
	_sync_tab_styles(default_tab if room == "default" else library_tab)
	pending_delete = ""
	refresh_library_ui(reload_saved)
	_place(status_lbl, Rect2(12, 646, 436, 34) if docked_lab else Rect2(24, 574, 620, 52))
	status_lbl.text = "只读仓库 · 前往「自由训练靶场」可打造、修改、删除或配置外接 API 审核。" if mode == "library" else "仓库跨局保存 · 仅过审配方可试射或购买。"
	if room == "default":
		status_lbl.text = "默认试制 · 不可删　不占用自制仓库的 20 个位置。"
	status_lbl.add_theme_color_override("font_color", Display.DIM)

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	# 点击任意输入框外部立即释放焦点，防止 WASD / E 等热键继续误输入到描述栏。
	if event is InputEventMouseButton and event.pressed:
		var vp := get_viewport()
		if vp != null:
			var focused := vp.gui_get_focus_owner()
			if focused != null and (focused is TextEdit or focused is LineEdit):
				var local_pos: Vector2 = focused.get_global_transform_with_canvas().affine_inverse() * event.position
				if not Rect2(Vector2.ZERO, focused.size).has_point(local_pos):
					vp.gui_release_focus()
	# 在输入框处理按键之前处理 Esc 关闭与回车防换行，避免同一次 Esc 传到下层菜单。
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			handle_escape()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and input.has_focus():
			input.release_focus()
			refresh_parse()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()

func handle_escape() -> void:
	if is_instance_valid(subdialog):
		_close_subdialog()
	else:
		close_modal()

func _already_saved() -> bool:
	if review.get("audit_status") == "needs_external":
		return _matching_entry().get("audit_status") == "unaudited"
	if not review.has("spec_hash"):
		return false
	return saved_library.any(func(item): return item.get("spec_hash") == review.spec_hash)

func has_unsaved_changes() -> bool:
	return is_open and forge_page.visible and not api_only and not _teaching() and _dirty_draft and not _already_saved()

func close_modal(force := false) -> void:
	if not is_open:
		return
	if not force and has_unsaved_changes():
		if not is_instance_valid(subdialog):
			_prompt_exit()
		return
	is_open = false
	_dirty_draft = false
	_live_trial = false
	if is_instance_valid(_entry_tween):
		_entry_tween.kill()
	backdrop.modulate.a = 1.0
	if docked_lab:
		docked_lab = false
		host.sync_forge_layout()
	_dispose_subdialog()
	if busy:
		busy = false
		for child in get_children():
			if child is HTTPRequest:
				child.cancel_request()
				child.queue_free()
	if is_instance_valid(input):
		input.release_focus()
		name_input.release_focus()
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
		library_tab.text = "仓库" if docked_lab else "自制仓库（%d/%d）" % [saved_library.size(), NlForge.MAX_SAVED]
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
	_button(lib_row, "◀ 上一页", Rect2(0, 530, 132, 40) if docked_lab else Rect2(670, 496, 132, 44), Display.CYAN, _turn_page.bind(-1)).disabled = page == 0
	_button(lib_row, "下一页 ▶", Rect2(304, 530, 132, 40) if docked_lab else Rect2(818, 496, 134, 44), Display.CYAN, _turn_page.bind(1)).disabled = page + 1 >= pages
	if view_list.is_empty():
		_label(lib_row, "自制仓库尚空（上限 20 枚）", Rect2(18, 108, 394, 36), Display.IRIS, 16)
		_label(lib_row, "「默认试制库」提供星环、霜痕、风铃与紫晶裂变。", Rect2(18, 154, 394, 36), Display.DIM, 13)
	for i in range(page * PAGE_SIZE, mini((page + 1) * PAGE_SIZE, view_list.size())):
		_draw_library_item(view_list[i], i % PAGE_SIZE)

func _badge(item: Dictionary) -> String:
	if item.get("is_default", false):
		return "默认试制 · 不可删"
	if item.audit_status == "unaudited":
		return "未审核草稿"
	return "外接审核" if item.audit_source == "api" else "本地审核"

func _draw_library_item(item: Dictionary, index: int) -> void:
	var usable := NlForge.is_entry_usable(item)
	var d := NlForge.describe_spec(item.spec, _wave()) if usable else {}
	var tint := (Display.GOLD if d.single_use else Display.IRIS) if usable else Display.DIM
	var tile := Panel.new()
	tile.position = Vector2((index % 2) * 482, (index / 2) * 160)
	tile.size = Vector2(470, 148)
	tile.add_theme_stylebox_override("panel", _box(Display.FIELD, Color(tint, 0.6)))
	lib_row.add_child(tile)
	if docked_lab:
		_place(tile, Rect2(0, index * 88, 436, 82))
		var watts := "    %d W" % int(item.spec.watts) if usable else ""
		var headline := _label(tile, "「%s」%s" % [item.name, watts], Rect2(10, 6, 240, 26), tint, 15)
		headline.tooltip_text = d.chain_text if usable else NlForge.sanitize_player_text(item.prompt)
		headline.mouse_filter = Control.MOUSE_FILTER_PASS
		_label(tile, _badge(item), Rect2(272, 8, 154, 24), Display.READ_BODY, 13)
		if warehouse_room == "player":
			_button(tile, "查看详情", Rect2(10, 38, 92, 34), Display.DIM, show_details.bind(item))
			_button(tile, "载入编辑", Rect2(108, 38, 94, 34), Display.DIM, _load_item.bind(item, false))
			_button(tile, "确认删除" if pending_delete == item.name else "删除", Rect2(208, 38, 82, 34), Display.RED, _delete_item.bind(item.name))
			_button(tile, "装入试射" if usable else "未审核·不可试射", Rect2(296, 38, 130, 34), Display.GOLD, _load_item.bind(item, true)).disabled = not usable
		else:
			_button(tile, "查看详情", Rect2(10, 38, 128, 34), Display.DIM, show_details.bind(item))
			_button(tile, "装入试射" if usable else "未审核·不可试射", Rect2(280, 38, 146, 34), Display.GOLD, _load_item.bind(item, true)).disabled = not usable
		return
	var title := "「%s」  %s" % [item.name, d.rarity if usable else "未审核 · 仅文本"]
	_label(tile, title, Rect2(10, 8, 285, 26), tint, 15)
	_label(tile, _badge(item), Rect2(320, 10, 146, 26), Display.MINT if usable else Display.DIM, 13)
	if usable:
		_label(tile, "定瓦 %dW  ·  %s" % [item.spec.watts, String(d.get("recipe_text", "%dG" % d.price))], Rect2(15, 34, 442, 22), Display.GOLD, 13)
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
				caption = "✓ 已持有"
				blocked = true
			elif bool(cs.ok):
				var sub_n := int(cs.get("wildcards_for_mods", 0))
				caption = ("合成 · ✦抵%d芯 · %dG" % [sub_n, d.price]) if sub_n > 0 else ("合成 %dG" % d.price)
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
		else:
			_request_trial(item.spec)
			return
		close_modal(true)
	elif mode == "lab":
		input.text = item.prompt
		name_input.text = item.name
		review = {}
		_dirty_draft = false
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
		return "\n未审核草稿　「%s」　未审核 · 仅文本\n\n未识别词　%s\n\n原始描述　%s" % [item.name, NlForge.sanitize_player_text("、".join(item.unknown_terms)), NlForge.sanitize_player_text(item.prompt)]
	var d := NlForge.describe_spec(item.spec, _wave())
	var r: Dictionary = item.audit_report
	var lines := PackedStringArray()
	lines.append("\n%s　「%s」　%s　·　创新 %s　·　%s" % [_badge(item), d.name, d.rarity, r.grade, d.usage])
	lines.append("执行流程　" + _flow_summary(item.spec.steps, true))
	lines.append("动作链　" + d.chain_text)
	lines.append("效果　" + d.effect_text)
	lines.append("合成材料　" + String(d.get("recipe_text", "%dG" % d.price)))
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

func refresh_parse(edited := true) -> void:
	if not _can_create():
		return
	if edited:
		_dirty_draft = not input.text.strip_edges().is_empty() or not name_input.text.strip_edges().is_empty()
	editing_layer = 0
	selected_step_idx = -1
	selected_stage = ""
	pending_chip_remove_idx = -1
	tune_scroll.scroll_vertical = 0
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
	_live_trial = _installed()
	if _already_saved():
		_dirty_draft = false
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
	_dirty_draft = true
	review = checked
	review.prompt_hash = NlForge.prompt_hash(checked.spec.name, input.text)
	working_spec = review.spec.duplicate(true)
	selected_step_idx = -1
	selected_stage = ""
	_render_review(true)

const BOUNDARY_GUIDE := "玩法 1–12 步 + 外观 0–2 阶段 · 同级效果 ≤ 3 · 总分支 ≤ 12 · 峰值 ≤ 48 颗 · 单模块 ≤ 64W · 万能核心 ≤ 6 枚（每 2 项特殊效果折 1 枚）"

func _installed() -> bool:
	return docked_lab and not parsed_spec.is_empty() and host.board.grid.has(host.Circuit.CUSTOM) and host.board.design == parsed_spec

func refresh_supply() -> void:
	if not forge_page.visible:
		return
	_live_trial = _installed()
	_refresh_preview()

func _refresh_preview() -> void:
	var is_laser := bool(host.plan.get("laser", false)) if "plan" in host and host.plan is Dictionary else false
	bullet_preview.update_steps(working_spec.get("steps", []), is_laser)
	var watts := int(review.get("unclamped_watts", review.get("watts", 0)))
	var limit: int = host.board.limit()
	var projected: int = host.projected_power(parsed_spec) if docked_lab and review.ok else host.board.power() + watts
	var color := Display.MINT
	if not review.ok:
		color = Display.RED
		supply_lbl.text = "超出单枚上限 · 请调低参数" if watts > Pattern.MAX_MODULE_WATTS else "通过审核后可以试用"
	elif host.board.unlimited:
		supply_lbl.text = "无限电力模式 · 畅玩 64 W"
	elif projected > limit:
		color = Display.GOLD
		supply_lbl.text = "超出限电 %d W · 试用可切无限" % limit if docked_lab else "当前可用 %d W · 供电不足" % maxi(0, limit - host.board.power())
	else:
		supply_lbl.text = "当前电力 %d W · 总计 %d W" % [limit, projected]
	var amount := "%d W" % watts if watts > 0 else "待核定"
	var ratios := "单体 ×%.2f    群伤 ×%.2f" % [review.single_ratio, review.aoe_ratio] if review.has("single_ratio") else "单体 —    群伤 —"
	watts_lbl.text = "功耗 %s / 64 W   ｜   %s" % [amount, ratios]
	watts_lbl.add_theme_color_override("font_color", color)
	watts_lbl.add_theme_stylebox_override("normal", _box(Color(color, 0.08), color, 2, color))
	watts_lbl.tooltip_text = BOUNDARY_GUIDE
	tune_rebalance_btn.visible = review.audit_status == "overpowered"
	tune_rebalance_btn.disabled = not review.get("tuned_audit", {}).get("ok", false)
	if is_instance_valid(craft_ref_lbl):
		craft_ref_lbl.size.x = 326.0 if tune_rebalance_btn.visible else 432.0
		if not working_spec.is_empty():
			var rec: Dictionary = review.get("recipe", NlForge.crafting_recipe(working_spec, _wave()))
			var wc: int = int(rec.get("wildcards", 0))
			var pr: int = int(rec.get("price", 0))
			var mod_parts := PackedStringArray()
			for mod_k in host.Circuit.FLIGHT_PARTS:
				var mcnt := int(rec.get("modules", {}).get(mod_k, 0))
				if mcnt > 0:
					mod_parts.append("%s×%d" % [mod_k, mcnt])
			var req_txt := (" · " + "+".join(mod_parts)) if not mod_parts.is_empty() else ""
			if wc > NlForge.WILDCARD_CORE_CAP:
				craft_ref_lbl.text = "✦万能核心 %d/%d 超上限（≤6 枚）· 请精简特殊模块" % [wc, NlForge.WILDCARD_CORE_CAP]
				craft_ref_lbl.add_theme_color_override("font_color", Display.RED)
			elif wc >= 5:
				craft_ref_lbl.text = "战役 %dG · ✦核心 %d/%d（接近上限）%s" % [pr, wc, NlForge.WILDCARD_CORE_CAP, req_txt]
				craft_ref_lbl.add_theme_color_override("font_color", Display.GOLD)
			else:
				craft_ref_lbl.text = "战役 %dG · ✦核心 %d/%d%s" % [pr, wc, NlForge.WILDCARD_CORE_CAP, req_txt]
				craft_ref_lbl.add_theme_color_override("font_color", Display.DIM)
			craft_ref_lbl.tooltip_text = "战役黑市合成条件（万能核心上限 6 枚）：" + String(rec.get("summary", ""))
		else:
			craft_ref_lbl.text = "万能核心上限 6 枚 · 特殊效果越多所需核心越多"
			craft_ref_lbl.add_theme_color_override("font_color", Display.DIM)
	report_btn.text = "实射数据" if review.has("audit_report") else "审核详情"
	if working_spec.is_empty():
		if alternative_btn.visible:
			preview_lbl.text = "%s\n平替：%s" % [review.get("error", "请输入配方"), review.suggestions[0].reason]
			alternative_btn.tooltip_text = review.suggestions[0].reason
		else:
			preview_lbl.text = review.get("error", "请输入配方")
	else:
		preview_lbl.text = "「%s」  %s · 峰值 %d 颗\n%s" % [
			working_spec.name, "已过审" if review.ok else "超出上限", review.peak_shots, _flow_summary(working_spec.steps)]

func show_report() -> void:
	if not _can_create():
		return
	_open_subdialog("实射数据与审核详情", "返回打造   Esc")
	detail_lbl = _report_area(subdialog, Rect2(28, 84, 944, 530))
	detail_lbl.text = report_text

func _render_review(rebuild_sliders := true) -> void:
	parsed_spec = {}
	pending_replace = ""
	status_lbl.add_theme_color_override("font_color", Display.GOLD)
	auto_save.visible = false
	save_btn.visible = false
	install_btn.visible = false
	alternative_btn.hide()
	var existing := _matching_entry()
	if review.audit_status == "needs_external":
		working_spec = {}
		report_text = "\n创意提案（需补全或外接审核）\n\n未通过原因　" + review.error + "\n边界条件　" + BOUNDARY_GUIDE + "\n\n可保留原始描述为草稿（不可试射/合成），或提交外接审核（会发送名称与描述）。"
		if not review.get("suggestions", []).is_empty():
			var option: Dictionary = review.suggestions[0]
			report_text += "\n\n◆ %s　%s\n替代配方　%s" % [option.label, option.reason, option.prompt]
			alternative_btn.visible = true
			alternative_btn.disabled = busy
		status_lbl.text = "已保存同名草稿，可修改或申请审核。" if not existing.is_empty() else "本地规则无法完整表达，请修改描述或申请审核。"
		save_btn.visible = not _teaching()
		save_btn.disabled = not existing.is_empty() or busy
		save_btn.text = "保存创意提案草稿"
		install_btn.visible = not _teaching()
		install_btn.disabled = busy
		install_btn.text = "审核中…" if busy else "申请外接审核"
	elif review.audit_status == "overpowered":
		if working_spec.is_empty() and review.has("spec"):
			working_spec = review.spec.duplicate(true)
		report_text = "超出平衡边界　" + review.error + "\n边界条件　" + BOUNDARY_GUIDE + _report(review) + "\n" + review.changes_text
		install_btn.visible = review.tuned_audit.ok
		install_btn.disabled = false
		install_btn.text = "采纳 AI 自动调平"
		if review.tuned_audit.ok:
			var tuned: Dictionary = review.tuned_audit
			report_text += "\n调平后　单体 ×%.2f　群伤 ×%.2f　%d W　%d G" % [tuned.single_ratio, tuned.aoe_ratio, tuned.watts, tuned.price]
			status_lbl.text = "可降低伤害或发数，也可采用 AI 调平建议。"
		else:
			status_lbl.text = "自动调平未收敛，请拖动下方滑条降低数量或伤害比例。"
	elif review.ok:
		review.prompt = input.text.strip_edges()
		review.prompt_hash = NlForge.prompt_hash(review.spec.name, review.prompt)
		if working_spec.is_empty():
			working_spec = review.spec.duplicate(true)
		if review.audit_source == "api" or (not review.ai_note.is_empty() and "参数已手调" not in String(review.ai_note)):
			if session_reviews.size() >= 12 and not session_reviews.has(submitted):
				session_reviews.erase(session_reviews.keys()[0])
			session_reviews[submitted] = review.duplicate(true)
		parsed_spec = review.spec.duplicate(true)
		report_text = _report(review).trim_prefix("\n")
		status_lbl.add_theme_color_override("font_color", Display.MINT)
		var saved := _already_saved()
		status_lbl.text = "配方已保存，可直接试用。" if saved else "已过审 · 装入后拖动滑条可实时试射。"
		save_btn.visible = not _teaching()
		save_btn.disabled = saved
		save_btn.text = "已保存" if saved else "保存到仓库"
		install_btn.visible = true
		install_btn.disabled = false
		install_btn.text = "装入试用"
		if mode == "shop":
			var conflict := saved_library.size() >= NlForge.MAX_SAVED or saved_library.any(func(item): return item.name == parsed_spec.name)
			auto_save.visible = not saved and not conflict
			if _teaching():
				auto_save.button_pressed = not conflict
			if conflict and not saved:
				status_lbl.text = "同名或满仓 · 本次仅合成入当前战役库存，仓库原件保留。"
			var cs: Dictionary = host.blueprint_craft_status(parsed_spec)
			if bool(cs.already_owned):
				status_lbl.text = "已持有「%s」，本局可直接复用" % parsed_spec.name
				install_btn.disabled = true
				install_btn.text = "✓ 已持有"
			elif bool(cs.ok):
				install_btn.disabled = false
				var sub_w := int(cs.get("wildcards_for_mods", 0))
				install_btn.text = ("合成 · ✦抵%d芯 · %dG" % [sub_w, review.price]) if sub_w > 0 else ("合成 %d G" % review.price)
				if sub_w > 0:
					status_lbl.text = "✦ 将自动使用 %d 枚万能核心抵扣缺失模块！" % sub_w
			else:
				install_btn.disabled = true
				install_btn.text = "缺：" + String(cs.reason)
				status_lbl.text = "合成需要：" + String(cs.recipe.summary)
	else:
		if not review.has("spec") and working_spec.is_empty():
			working_spec = {}
		report_text = "\n未通过审核\n\n原因　" + review.error + "\n边界条件　" + BOUNDARY_GUIDE
		status_lbl.text = review.error if ("万能核心" in String(review.error)) else "请调整参数或描述，保持在边界条件以内。"
	_refresh_preview()
	install_btn.tooltip_text = install_btn.text
	_live_trial = _live_trial or _installed()
	if rebuild_sliders:
		_rebuild_tune_controls()
	else:
		_refresh_pinned_controls()

func _primary() -> void:
	if not _can_create() or submitted != _signature() or install_btn.disabled:
		return
	match review.audit_status:
		"needs_external": _request_audit()
		"overpowered": _trigger_rebalance()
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
				_dirty_draft = false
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
	_dirty_draft = false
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
	else:
		return _request_trial(parsed_spec)
	if DisplayServer.get_name() != "headless":
		Profile.unlock_achievement("blueprint_smith", host.profile_path)
	close_modal(true)
	return true

func _sync_trial() -> void:
	if not docked_lab or not _live_trial or not review.ok or parsed_spec.is_empty():
		return
	if not host.board.unlimited and host.projected_power(parsed_spec) > host.board.limit():
		status_lbl.text = "超出当前限电 · 点右侧「装入试用」可切无限电力"
		status_lbl.add_theme_color_override("font_color", Display.GOLD)
	elif host.install_lab_spec(parsed_spec, true):
		status_lbl.text = "已同步至靶场 · 点击上方靶区试射"
	else:
		status_lbl.text = host.tip

func _request_trial(spec: Dictionary) -> bool:
	if not docked_lab or is_instance_valid(subdialog):
		return false
	var total: int = host.projected_power(spec)
	if not host.board.unlimited and total > host.board.limit():
		_pending_spec = spec.duplicate(true)
		pending_power_prompt = true
		_confirm_card("电力超出限额", "「%s」核定功耗 %d W，装入后总功耗 %d W（超出当前上限 %d W）。\n是否切换为【无限电力模式】立即试用？" % [
			spec.name, spec.watts, total, host.board.limit()])
		_accent(_button(subdialog, "切至无限电力并试用", Rect2(28, 158, 268, 42), Display.GOLD, confirm_unlimited_trial))
		_button(subdialog, "取消 · 继续微调功耗", Rect2(308, 158, 264, 42), Display.DIM, cancel_unlimited_trial).add_theme_font_size_override("font_size", 14)
		return false
	return _install_trial(spec, false)

func confirm_unlimited_trial() -> bool:
	if not pending_power_prompt or not docked_lab:
		return false
	var spec := _pending_spec
	_close_subdialog()
	return _install_trial(spec, true)

func cancel_unlimited_trial() -> void:
	if pending_power_prompt:
		_close_subdialog()

func _install_trial(spec: Dictionary, unlimited: bool) -> bool:
	if not host.install_lab_spec(spec, false, unlimited):
		status_lbl.text = host.tip
		status_lbl.add_theme_color_override("font_color", Display.RED)
		return false
	if DisplayServer.get_name() != "headless":
		Profile.unlock_achievement("blueprint_smith", host.profile_path)
	if lib_row.visible:
		close_modal(true)
	else:
		_live_trial = true
		get_viewport().gui_release_focus()
		_refresh_preview()
		status_lbl.text = ("无限电力 · " if unlimited else "") + "已装入「%s」 · 点击靶区试射，拖动滑条实时更新" % spec.name
		status_lbl.add_theme_color_override("font_color", Display.MINT)
	return true

func _prompt_exit() -> void:
	pending_exit_prompt = true
	var title := String(working_spec.get("name", NlForge.resolve_name(name_input.text, input.text, "未审稿")))
	_confirm_card("尚未保存试制配方", "当前试制配方「%s」尚未保存到自制仓库，退出前是否先保存？" % title)
	var save := _accent(_button(subdialog, "保存并退出", Rect2(28, 158, 174, 42), Display.GOLD, _save_and_exit))
	save.disabled = busy or review.audit_status not in ["approved", "needs_external"]
	_button(subdialog, "不保存直接退出", Rect2(212, 158, 176, 42), Display.DIM, close_modal.bind(true)).add_theme_font_size_override("font_size", 14)
	_button(subdialog, "继续编辑", Rect2(398, 158, 174, 42), Display.DIM, _close_subdialog).add_theme_font_size_override("font_size", 14)

func _save_and_exit() -> void:
	if not pending_exit_prompt:
		return
	_close_subdialog()
	if save_current_to_library():
		close_modal(true)

# 子视图独占焦点和鼠标，Esc 先返回上一层。
func _begin_dialog(rect: Rect2) -> void:
	get_viewport().gui_release_focus()
	if docked_lab:
		host.stop_beam()
		host.blocked_click = true
	_dim_background(true)
	card.hide()
	tune_panel.hide()
	subdialog = Panel.new()
	_place(subdialog, rect)
	_surface(subdialog, 60.0)
	backdrop.add_child(subdialog)

func _confirm_card(title: String, body: String) -> void:
	_begin_dialog(Rect2(340, 246, 600, 228))
	_label(subdialog, title, Rect2(28, 18, 544, 32), Display.EF_YELLOW, 16)
	var message := _label(subdialog, body, Rect2(28, 74, 544, 70), Display.TEXT, 14)
	message.add_theme_constant_override("line_spacing", 6)

func _open_subdialog(title: String, back: String) -> void:
	_begin_dialog(MODAL_CARD)
	_label(subdialog, title, Rect2(34, 18, 700, 36), Display.EF_YELLOW, 16)
	_button(subdialog, back, Rect2(806, 12, 166, 38), Display.DIM, _close_subdialog)

func _close_subdialog() -> void:
	if api_only:
		close_modal(true)
		return
	_dispose_subdialog()
	_dim_background(not docked_lab)
	card.show()
	_refresh_sections()
	if forge_page.visible and not docked_lab:
		input.grab_focus()

func _dispose_subdialog() -> void:
	pending_power_prompt = false
	pending_exit_prompt = false
	pending_snippet_step_idx = -1
	pending_stage_save_id = ""
	stage_ai_scope = ""
	stage_ai_target_idx = -1
	stage_ai_input = null
	stage_ai_status = null
	stage_ai_ext_btn = null
	_pending_spec = {}
	if is_instance_valid(subdialog):
		subdialog.hide()
		subdialog.queue_free()
		subdialog = null

func show_details(item: Dictionary) -> void:
	if not is_open or not lib_row.visible or is_instance_valid(subdialog) or item not in _warehouse_items():
		return
	_open_subdialog("试制详情    /    只读", "返回仓库")
	var preview := BulletPreviewBox.new()
	preview.font = host.font
	preview.position = Vector2(28, 84)
	preview.update_steps(item.spec.get("steps", []))
	subdialog.add_child(preview)
	detail_lbl = _report_area(subdialog, Rect2(228, 84, 744, 530))
	detail_lbl.text = _report(item)

func show_glossary() -> void:
	if not _can_create():
		return
	_open_subdialog("术语与格式手册", "返回打造   Esc")
	var intro := Panel.new()
	intro.position = Vector2(26, 76)
	intro.size = Vector2(948, 92)
	intro.add_theme_stylebox_override("panel", _box(Display.FIELD, Display.GRID))
	subdialog.add_child(intro)
	_label(intro, "玩家写　名称 ＋ 动作、数量、角度或倍率\n示例　子弹过去后原地变成五颗子弹向外射击", Rect2(18, 18, 460, 62), Display.TEXT)
	_label(intro, "AI 实射 36 帧核定功耗，单枚上限 64W\n玩法最多 12 步，主弹与子弹各 1 个造型，总分支 ≤ 12", Rect2(496, 18, 440, 62), Display.GOLD)
	glossary_btns.clear()
	var list := ScrollContainer.new()
	_place(list, Rect2(26, 182, 294, 430))
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	subdialog.add_child(list)
	var terms := VBoxContainer.new()
	list.add_child(terms)
	for i in NlForge.GLOSSARY.size():
		var entry: Dictionary = NlForge.GLOSSARY[i]
		var btn := _button(terms, entry.category + "   /   " + entry.name, Rect2(), Display.CYAN, _show_term.bind(i))
		btn.custom_minimum_size = Vector2(268, 34)
		glossary_btns.append(btn)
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
	api_button.text = "API" if docked_lab else api_status.text
	api_button.tooltip_text = api_status.text
	api_button.add_theme_color_override("font_color", api_status.color)
	api_button.add_theme_stylebox_override("normal", _box(Display.SURFACE_SUB, api_status.color, 2))

func show_api_config() -> void:
	if not is_open or mode == "library" or _teaching() or busy or is_instance_valid(subdialog):
		return
	_open_subdialog("外接 AI 审核配置", "取消   Esc")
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
	test_btn = _button(subdialog, "测试连接", Rect2(36, 382, 184, 46), Display.GOLD, _test_connection)
	connection_lbl = _label(subdialog, api_status.text, Rect2(246, 394, 712, 56), Display.TEXT)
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
		_dirty_draft = true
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
		report_text += "\n\n外接审核反馈　" + feedback + "\n边界参考　" + BOUNDARY_GUIDE

# ==============================================================================
# v0.97 选择目录浮层（外形 / 配色 / 叠饰 / 尾迹 / 内置模板）与独立模块库（上限 30）
# ==============================================================================
func _default_snippet_name(step: Dictionary, si: int) -> String:
	if String(step.op) == "visual":
		var pal := str(Pattern.RULES.visual.palette.get(step.get("palette", ""), ""))
		var sh := str(step.get("label", Pattern.RULES.visual.shape.get(step.get("shape", ""), "外观")))
		return NlForge.clean_snippet_name(pal + sh, "自制外观")
	return NlForge.clean_snippet_name(_step_display_name(step, si), "自存模块")

func _prompt_save_current_visual() -> void:
	var second := _step_index("visual", 1)
	var first := _step_index("visual")
	var vi := second if (editing_layer == 1 and second >= 0) else first
	if vi >= 0:
		prompt_save_snippet(vi)

func prompt_save_snippet(si: int) -> void:
	if not _can_tune() or si < 0 or si >= working_spec.steps.size():
		return
	pending_snippet_step_idx = si
	var step: Dictionary = working_spec.steps[si]
	var def_name := _default_snippet_name(step, si)
	_begin_dialog(Rect2(340, 224, 600, 256))
	_label(subdialog, "存入我的模块库   (%d / %d)" % [module_library.size(), NlForge.MAX_MODULE_SNIPPETS], Rect2(28, 18, 544, 30), Display.EF_YELLOW, 16)
	var role := "外观造型（下次可在「外形」目录直接选用）" if String(step.op) == "visual" else "单段模块（下次可在对应阶段面板直接插入）"
	_label(subdialog, "即将收藏「%s」 · %s" % [_step_display_name(step, si), role], Rect2(28, 72, 544, 34), Display.READ_BODY, 13)
	_label(subdialog, "模块名称", Rect2(28, 120, 88, 36), Display.DIM, 14).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	snippet_name_input = LineEdit.new()
	_field(subdialog, snippet_name_input, "最多 8 字", Rect2(120, 118, 452, 40), 8)
	snippet_name_input.text = def_name
	snippet_name_input.text_submitted.connect(func(_t): _confirm_save_snippet())
	snippet_name_input.grab_focus()
	snippet_name_input.select_all()
	_accent(_button(subdialog, "确认存入模块库", Rect2(28, 184, 260, 42), Display.GOLD, _confirm_save_snippet))
	_button(subdialog, "取消   Esc", Rect2(312, 184, 260, 42), Display.DIM, _close_subdialog).add_theme_font_size_override("font_size", 14)

func _confirm_save_snippet() -> void:
	if pending_snippet_step_idx < 0 or not is_instance_valid(snippet_name_input):
		return
	var title := snippet_name_input.text.strip_edges()
	var idx := pending_snippet_step_idx
	_close_subdialog()
	save_step_to_module_library(idx, title)

func prompt_save_stage_combo(stage_id: String) -> void:
	if not _can_tune():
		return
	var stage_steps: Array = []
	for si in working_spec.steps.size():
		if _step_stage(working_spec.steps[si], si) == stage_id:
			stage_steps.append(working_spec.steps[si])
	if stage_steps.is_empty():
		return
	if stage_steps.size() == 1:
		for si in working_spec.steps.size():
			if _step_stage(working_spec.steps[si], si) == stage_id:
				prompt_save_snippet(si)
				return
	pending_stage_save_id = stage_id
	var st_info := _stage_info(stage_id)
	var def_name := NlForge.clean_snippet_name(String(st_info[1]) + "组合", "阶段模组")
	_begin_dialog(Rect2(340, 214, 600, 272))
	_label(subdialog, "打包本阶段存入模块库   (%d / %d)" % [module_library.size(), NlForge.MAX_MODULE_SNIPPETS], Rect2(28, 18, 544, 30), Display.EF_YELLOW, 16)
	var chain_parts := PackedStringArray()
	for st in stage_steps:
		chain_parts.append(_effect_name(st))
	_label(subdialog, "「%s」共 %d 步：%s" % [st_info[1], stage_steps.size(), " → ".join(chain_parts)], Rect2(28, 72, 544, 42), Display.READ_BODY, 13)
	_label(subdialog, "模组名称", Rect2(28, 128, 88, 36), Display.DIM, 14).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	snippet_name_input = LineEdit.new()
	_field(subdialog, snippet_name_input, "最多 8 字", Rect2(120, 126, 452, 40), 8)
	snippet_name_input.text = def_name
	snippet_name_input.text_submitted.connect(func(_t): _confirm_save_stage_combo())
	snippet_name_input.grab_focus()
	snippet_name_input.select_all()
	_accent(_button(subdialog, "确认打包存入模块库", Rect2(28, 198, 260, 42), Display.GOLD, _confirm_save_stage_combo))
	_button(subdialog, "取消   Esc", Rect2(312, 198, 260, 42), Display.DIM, _close_subdialog).add_theme_font_size_override("font_size", 14)

func _confirm_save_stage_combo() -> void:
	if pending_stage_save_id.is_empty() or not is_instance_valid(snippet_name_input):
		return
	var title := snippet_name_input.text.strip_edges()
	var st_id := pending_stage_save_id
	_close_subdialog()
	save_stage_to_module_library(st_id, title)

func save_stage_to_module_library(stage_id: String, custom_title := "") -> bool:
	if working_spec.is_empty():
		return false
	var stage_steps: Array = []
	for si in working_spec.steps.size():
		if _step_stage(working_spec.steps[si], si) == stage_id:
			stage_steps.append(working_spec.steps[si].duplicate(true))
	if stage_steps.is_empty():
		return false
	var st_info := _stage_info(stage_id)
	var title := custom_title.strip_edges()
	if title.is_empty():
		title = String(st_info[1]) + "组合"
	var res: Dictionary = NlForge.save_stage_combo(title, stage_id, stage_steps, module_library_path)
	if not bool(res.get("ok", false)):
		status_lbl.text = String(res.get("error", "模块库保存失败"))
		status_lbl.add_theme_color_override("font_color", Display.RED)
		return false
	module_library = res.library
	status_lbl.text = "已打包「%s」（%d 步）存入模块库（%d/%d），后续可在「%s」阶段一键复用。" % [res.entry.name, stage_steps.size(), module_library.size(), NlForge.MAX_MODULE_SNIPPETS, st_info[1]]
	status_lbl.add_theme_color_override("font_color", Display.MINT)
	_refresh_pinned_controls()
	if selected_stage != "":
		_rebuild_tune_controls()
	return true

func save_step_to_module_library(si: int, custom_title := "") -> bool:
	if working_spec.is_empty() or si < 0 or si >= working_spec.steps.size():
		return false
	var step: Dictionary = working_spec.steps[si]
	var title := custom_title.strip_edges()
	if title.is_empty():
		title = _default_snippet_name(step, si)
	var res: Dictionary = NlForge.save_module_snippet(title, step, module_library_path)
	if not bool(res.get("ok", false)):
		status_lbl.text = String(res.get("error", "模块库保存失败"))
		status_lbl.add_theme_color_override("font_color", Display.RED)
		return false
	module_library = res.library
	status_lbl.text = "已将「%s」存入模块库（%d/%d），后续可直接作为预设调用。" % [res.entry.name, module_library.size(), NlForge.MAX_MODULE_SNIPPETS]
	status_lbl.add_theme_color_override("font_color", Display.MINT)
	_refresh_pinned_controls()
	if selected_stage != "":
		_rebuild_tune_controls()
	return true

func delete_module_snippet_by_id(snippet_id: String) -> void:
	module_library = NlForge.delete_module_snippet(snippet_id, module_library_path)
	_refresh_pinned_controls()
	if is_instance_valid(subdialog):
		_close_subdialog()
		open_module_library_picker()

func apply_stage_steps(scope: String, new_steps: Array, target_idx := -1) -> bool:
	if not _can_tune() or new_steps.is_empty():
		return false
	var candidate := working_spec.duplicate(true)
	var focus_idx := -1
	for raw_st in new_steps:
		if not (raw_st is Dictionary):
			continue
		var st: Dictionary = raw_st.duplicate(true)
		var op := String(st.get("op", ""))
		if op == "visual":
			var layer_i := 1 if (scope == "end" or (scope == "visual" and editing_layer == 1 and target_idx < 0)) else 0
			var vi := -1
			if target_idx >= 0 and target_idx < candidate.steps.size() and String(candidate.steps[target_idx].op) == "visual":
				vi = target_idx
				layer_i = 0 if vi == _step_index("visual") else 1
			else:
				var vis_count := 0
				for ci in candidate.steps.size():
					if String(candidate.steps[ci].op) == "visual":
						if vis_count == layer_i:
							vi = ci
							break
						vis_count += 1
			if vi >= 0:
				candidate.steps[vi] = st
				focus_idx = vi
			else:
				if layer_i == 1 and not candidate.steps.any(func(x): return String(x.op) == "visual"):
					candidate.steps.append(_new_visual())
				candidate.steps.append(st)
				focus_idx = candidate.steps.size() - 1
			editing_layer = layer_i
			continue
		if op == "motion":
			var mi := target_idx if (target_idx >= 0 and target_idx < candidate.steps.size() and String(candidate.steps[target_idx].op) == "motion") else -1
			if mi < 0:
				for ci in candidate.steps.size():
					if String(candidate.steps[ci].op) == "motion":
						mi = ci
						break
			if mi >= 0:
				candidate.steps[mi] = st
				focus_idx = mi
			else:
				candidate.steps.append(st)
				focus_idx = candidate.steps.size() - 1
			continue
		if op == "fusion" and not candidate.steps.any(func(x): return String(x.op) == "trail"):
			candidate.steps.append({"op": "trail", "tone": "dual"})
		if op in ["damage", "ammo", "trail", "fusion", "blast", "orbit", "bounce", "pierce", "nova"]:
			var rep_i := -1
			for ci in candidate.steps.size():
				if String(candidate.steps[ci].op) == op:
					rep_i = ci
					break
			if rep_i >= 0:
				candidate.steps[rep_i] = st
				focus_idx = rep_i
				continue
		if op == "split":
			var cur_branches := 1
			for s in candidate.steps:
				if String(s.op) in ["split", "nova", "orbit"]:
					cur_branches *= maxi(1, int(s.get("count", 1)))
			if cur_branches * int(st.get("count", 3)) > 12 and cur_branches * 2 <= 12:
				st["count"] = 2
		candidate.steps.append(st)
		focus_idx = candidate.steps.size() - 1
	if not _commit_edit(candidate, true):
		return false
	if new_steps.size() > 1 and scope in ["muzzle", "flight", "hit", "end"]:
		selected_step_idx = -1
		selected_stage = scope
		_rebuild_tune_controls()
	elif focus_idx >= 0 and focus_idx < working_spec.steps.size():
		select_step(focus_idx, false)
	return true

func apply_module_snippet(entry: Dictionary, target_visual_layer := -1) -> bool:
	if not _can_tune():
		return false
	var step_list: Array = []
	if entry.get("steps") is Array and not (entry.steps as Array).is_empty():
		step_list = (entry.steps as Array).duplicate(true)
	elif entry.get("step") is Dictionary and not (entry.step as Dictionary).is_empty():
		step_list = [(entry.step as Dictionary).duplicate(true)]
	if step_list.is_empty():
		return false
	if step_list.size() == 1 and String(step_list[0].op) == "visual":
		var layer_i := editing_layer if target_visual_layer < 0 else target_visual_layer
		var vi := _step_index("visual", layer_i)
		var candidate := working_spec.duplicate(true)
		if vi >= 0:
			candidate.steps[vi] = step_list[0]
		else:
			if layer_i == 1 and _step_index("visual") < 0:
				candidate.steps.append(_new_visual())
			candidate.steps.append(step_list[0])
			vi = candidate.steps.size() - 1
		if not _commit_edit(candidate, true):
			return false
		editing_layer = layer_i
		select_step(vi, false)
		return true
	var scope := String(entry.get("stage", NlForge.step_stage_id(step_list[0], false)))
	return apply_stage_steps(scope, step_list, -1)

func open_visual_picker(attr: String, layer_index := -1) -> void:
	if not _can_tune() or not VISUAL_ATTRS.has(attr):
		return
	var lidx := editing_layer if layer_index < 0 else layer_index
	var vi := _step_index("visual", lidx)
	if vi < 0:
		return
	var cur_step: Dictionary = working_spec.steps[vi]
	var stage_tag := "主弹造型" if lidx == 0 else "分裂后子弹造型"
	_open_subdialog("选择%s   /   %s" % [VISUAL_ATTRS[attr], stage_tag], "关闭   Esc")
	if attr == "shape":
		_accent(_button(subdialog, "AI 定制外形", Rect2(648, 12, 148, 38), Display.EF_YELLOW, func():
			_close_subdialog()
			open_stage_ai_dialog("visual", vi)
		))
	var scroll := ScrollContainer.new()
	_place(scroll, Rect2(26, 74, 948, 544))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	subdialog.add_child(scroll)
	var body := Control.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var cur_y := 6.0
	var cols := 4
	var bw := 222.0
	var bh := 38.0
	var gap := 10.0
	if attr == "shape":
		var cur_shape: String = str(cur_step.get("shape", ""))
		var cur_label: String = str(cur_step.get("label", ""))
		# 分区 1：内置几何（10 种）
		_label(body, "◆ 内置几何外形", Rect2(4, cur_y, 920, 26), Display.CYAN, 14)
		cur_y += 30.0
		var builtins: Array = Pattern.RULES.visual.shape.keys().filter(func(k): return k != "custom")
		for i in builtins.size():
			var k: String = str(builtins[i])
			var name_cn: String = str(Pattern.RULES.visual.shape[k])
			var b := _button(body, name_cn, Rect2(4.0 + float(i % cols) * (bw + gap), cur_y + float(i / cols) * (bh + 8.0), bw, bh), Display.CYAN, _pick_visual_option.bind(vi, "shape", k))
			if cur_shape == k:
				_accent(b)
		cur_y += float(ceili(float(builtins.size()) / float(cols))) * (bh + 8.0) + 12.0
		# 分区 2：安全矢量原型（12 种）
		_label(body, "◆ 矢量定制原型", Rect2(4, cur_y, 920, 26), Display.EF_YELLOW, 14)
		cur_y += 30.0
		var customs: Array = NlForge.CUSTOM_SHAPES.keys()
		for i in customs.size():
			var cid: String = str(customs[i])
			var clbl: String = str(NlForge.CUSTOM_SHAPES[cid].label)
			var b := _button(body, clbl, Rect2(4.0 + float(i % cols) * (bw + gap), cur_y + float(i / cols) * (bh + 8.0), bw, bh), Display.EF_YELLOW, _pick_visual_option.bind(vi, "shape", cid))
			if cur_shape == "custom" and cur_label == clbl:
				_accent(b)
		cur_y += float(ceili(float(customs.size()) / float(cols))) * (bh + 8.0) + 12.0
		# 分区 3：我的模块库（外观收藏）
		var saved_vis: Array = module_library.filter(func(sn): return sn.category == "visual")
		_label(body, "◆ 我的模块库 · 外观收藏（%d）" % saved_vis.size(), Rect2(4, cur_y, 920, 26), Display.MINT, 14)
		cur_y += 30.0
		if saved_vis.is_empty():
			_label(body, "暂无外观收藏。调好任意造型后点「存入模块库」，即可在此像预设一样一键选用。", Rect2(8, cur_y, 910, 28), Display.DIM, 13)
			cur_y += 36.0
		else:
			for i in saved_vis.size():
				var sn: Dictionary = saved_vis[i]
				var b := _button(body, "✦ " + sn.name, Rect2(4.0 + float(i % cols) * (bw + gap), cur_y + float(i / cols) * (bh + 8.0), bw, bh), Display.MINT, _pick_visual_snippet.bind(sn, lidx))
				b.tooltip_text = "应用收藏造型「%s」（含配色/叠饰/尾迹与图元）" % sn.name
			cur_y += float(ceili(float(saved_vis.size()) / float(cols))) * (bh + 8.0) + 10.0
	else:
		var opts: Dictionary = Pattern.RULES.visual[attr]
		var keys: Array = opts.keys()
		var cur_val: String = str(cur_step.get(attr, ""))
		var p_cols := 3 if attr == "palette" else 2
		var p_bw := 300.0 if p_cols == 3 else 455.0
		for i in keys.size():
			var k: String = str(keys[i])
			var name_cn: String = str(opts[k])
			var tint: Color = Display.VISUAL_PALETTES[k].main if (attr == "palette" and Display.VISUAL_PALETTES.has(k)) else Display.CYAN
			var b := _button(body, name_cn, Rect2(4.0 + float(i % p_cols) * (p_bw + 12.0), cur_y + float(i / p_cols) * (44.0 + 10.0), p_bw, 44.0), tint, _pick_visual_option.bind(vi, attr, k))
			if cur_val == k:
				_accent(b)
		cur_y += float(ceili(float(keys.size()) / float(p_cols))) * 54.0 + 12.0
	body.custom_minimum_size = Vector2(930, maxf(240.0, cur_y + 10.0))

func _pick_visual_option(vi: int, attr: String, value: String) -> void:
	_close_subdialog()
	tune_param(vi, attr, value, true)

func _pick_visual_snippet(entry: Dictionary, lidx: int) -> void:
	_close_subdialog()
	apply_module_snippet(entry, lidx)

func open_motion_picker(si: int) -> void:
	if not _can_tune() or si < 0 or si >= working_spec.steps.size() or String(working_spec.steps[si].op) != "motion":
		return
	var cur_step: Dictionary = working_spec.steps[si]
	var cur_style := String(cur_step.get("style", "wave"))
	var cur_label := String(cur_step.get("label", ""))
	_open_subdialog("选择飞行轨迹   /   基础样式与自绘航点微DSL", "关闭   Esc")
	_accent(_button(subdialog, "AI 定制轨迹", Rect2(648, 12, 148, 38), Display.EF_YELLOW, func():
		_close_subdialog()
		open_stage_ai_dialog("motion", si)
	))
	var scroll := ScrollContainer.new()
	_place(scroll, Rect2(26, 74, 948, 544))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	subdialog.add_child(scroll)
	var body := Control.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var cur_y := 6.0
	var cols := 3
	var bw := 300.0
	var bh := 42.0
	var gap := 12.0
	# 分区 1：内置周期轨迹
	_label(body, "◆ 基础轨迹样式", Rect2(4, cur_y, 920, 26), Display.CYAN, 14)
	cur_y += 30.0
	var builtins: Array = Pattern.RULES.motion.style.keys().filter(func(k): return k != "custom")
	for i in builtins.size():
		var k: String = str(builtins[i])
		var name_cn: String = str(Pattern.RULES.motion.style[k])
		var b := _button(body, name_cn, Rect2(4.0 + float(i % cols) * (bw + gap), cur_y + float(i / cols) * (bh + 10.0), bw, bh), Display.CYAN, _pick_motion_option.bind(si, k))
		if cur_style == k:
			_accent(b)
	cur_y += float(ceili(float(builtins.size()) / float(cols))) * (bh + 10.0) + 14.0
	# 分区 2：安全自绘航点轨迹原型（6 种）
	_label(body, "◆ 自绘轨迹微DSL原型（6 种 · 相对航点闭合循环）", Rect2(4, cur_y, 920, 26), Display.EF_YELLOW, 14)
	cur_y += 30.0
	var customs: Array = NlForge.CUSTOM_MOTIONS.keys()
	for i in customs.size():
		var cid: String = str(customs[i])
		var proto: Dictionary = NlForge.CUSTOM_MOTIONS[cid]
		var clbl: String = str(proto.label)
		var pts: int = (proto.waypoints as Array).size()
		var b := _button(body, "%s   ·   %d航点" % [clbl, pts], Rect2(4.0 + float(i % cols) * (bw + gap), cur_y + float(i / cols) * (bh + 10.0), bw, bh), Display.EF_YELLOW, _pick_motion_option.bind(si, cid))
		if cur_style == "custom" and cur_label == clbl:
			_accent(b)
	cur_y += float(ceili(float(customs.size()) / float(cols))) * (bh + 10.0) + 14.0
	# 分区 3：我的模块库 · 轨迹收藏
	var saved_m: Array = module_library.filter(func(sn): return sn.category == "gameplay" and sn.op == "motion")
	_label(body, "◆ 我的模块库 · 轨迹收藏（%d）" % saved_m.size(), Rect2(4, cur_y, 920, 26), Display.MINT, 14)
	cur_y += 30.0
	if saved_m.is_empty():
		_label(body, "暂无轨迹收藏。调好轨迹或用「AI 定制轨迹」生成后点「存库」，即可在此一键复用。", Rect2(8, cur_y, 910, 28), Display.DIM, 13)
		cur_y += 36.0
	else:
		for i in saved_m.size():
			var sn: Dictionary = saved_m[i]
			var b := _button(body, "✦ " + sn.name, Rect2(4.0 + float(i % cols) * (bw + gap), cur_y + float(i / cols) * (bh + 10.0), bw, bh), Display.MINT, _pick_motion_snippet.bind(sn, si))
			b.tooltip_text = "应用收藏轨迹「%s」（含振幅/频率与自定义航点）" % sn.name
		cur_y += float(ceili(float(saved_m.size()) / float(cols))) * (bh + 10.0) + 10.0
	body.custom_minimum_size = Vector2(930, maxf(240.0, cur_y + 10.0))

func _pick_motion_option(si: int, style_or_id: String) -> void:
	_close_subdialog()
	tune_param(si, "style", style_or_id, true)

func _pick_motion_snippet(entry: Dictionary, si: int) -> void:
	_close_subdialog()
	var st: Dictionary = (entry.get("step", {}) as Dictionary).duplicate(true)
	if not st.is_empty():
		apply_stage_steps("motion", [st], si)

func open_stage_ai_dialog(scope: String, target_idx := -1) -> void:
	if not _can_tune() or not STAGE_AI_HINTS.has(scope):
		return
	var meta: Dictionary = STAGE_AI_HINTS[scope]
	stage_ai_scope = scope
	stage_ai_target_idx = target_idx
	_begin_dialog(Rect2(200, 146, 880, 428))
	_label(subdialog, "AI 局部定制   /   %s" % meta.title, Rect2(28, 16, 650, 34), Display.EF_YELLOW, 16)
	_button(subdialog, "关闭   Esc", Rect2(716, 12, 136, 36), Display.DIM, _close_subdialog)
	_label(subdialog, String(meta.desc), Rect2(28, 72, 824, 28), Display.READ_BODY, 14)
	stage_ai_input = LineEdit.new()
	_field(subdialog, stage_ai_input, "输入你希望本阶段实现的效果（本地秒级解析，创意微DSL可交外接AI）", Rect2(28, 112, 824, 46), 160)
	stage_ai_input.text_submitted.connect(func(_t): _run_stage_ai_local())
	_label(subdialog, "快捷示例（点击填入）", Rect2(28, 174, 200, 24), Display.DIM, 13)
	var examples: Array = meta.examples
	var ew := floorf((824.0 - 20.0) / 3.0)
	for i in examples.size():
		var ex_txt := String(examples[i])
		_button(subdialog, ex_txt, Rect2(28.0 + float(i) * (ew + 10.0), 204, ew, 36), Display.CYAN, func():
			if is_instance_valid(stage_ai_input):
				stage_ai_input.text = ex_txt
		)
	_accent(_button(subdialog, "本地立即生成", Rect2(28, 266, 262, 44), Display.GOLD, _run_stage_ai_local))
	stage_ai_ext_btn = _button(subdialog, "外接 AI 定制", Rect2(306, 266, 262, 44), Display.CYAN, _run_stage_ai_external)
	stage_ai_ext_btn.add_theme_font_size_override("font_size", 14)
	_button(subdialog, "配置外接 API", Rect2(584, 266, 268, 44), Display.DIM, func():
		_close_subdialog()
		show_api_config()
	).add_theme_font_size_override("font_size", 14)
	stage_ai_status = _label(subdialog, "生成后仅更新当前「%s」，不会覆盖其他阶段；满意后可一键「存本阶段 / 存库」。" % meta.title, Rect2(28, 326, 824, 78), Display.DIM, 13)
	stage_ai_status.add_theme_constant_override("line_spacing", 4)
	stage_ai_input.grab_focus()

func _run_stage_ai_local() -> void:
	if not is_instance_valid(stage_ai_input) or stage_ai_scope.is_empty():
		return
	var prompt_txt := stage_ai_input.text.strip_edges()
	var res := NlForge.parse_stage_prompt(stage_ai_scope, prompt_txt)
	if not bool(res.get("ok", false)):
		if is_instance_valid(stage_ai_status):
			stage_ai_status.text = String(res.get("error", "本地未能解析"))
			stage_ai_status.add_theme_color_override("font_color", Display.GOLD if bool(res.get("needs_external", false)) else Display.RED)
		return
	var sc := stage_ai_scope
	var ti := stage_ai_target_idx
	_close_subdialog()
	if apply_stage_steps(sc, res.steps, ti):
		status_lbl.text = "已局部定制「%s」：%s" % [STAGE_AI_HINTS[sc].title, String(res.get("note", ""))]
		status_lbl.add_theme_color_override("font_color", Display.MINT)

func _run_stage_ai_external() -> void:
	if not is_instance_valid(stage_ai_input) or stage_ai_scope.is_empty() or busy:
		return
	var prompt_txt := stage_ai_input.text.strip_edges()
	if prompt_txt.is_empty():
		if is_instance_valid(stage_ai_status):
			stage_ai_status.text = "请先输入你想定制的创意描述。"
			stage_ai_status.add_theme_color_override("font_color", Display.RED)
		return
	if ApiAuditor.build_test_request(cfg).error != "":
		if is_instance_valid(stage_ai_status):
			stage_ai_status.text = "尚未配置外接 AI 接口，请先点右侧「配置外接 API」。"
			stage_ai_status.add_theme_color_override("font_color", Display.GOLD)
		return
	var sc := stage_ai_scope
	var ti := stage_ai_target_idx
	busy = true
	if is_instance_valid(stage_ai_ext_btn):
		stage_ai_ext_btn.disabled = true
		stage_ai_ext_btn.text = "外接 AI 生成中…"
	if is_instance_valid(stage_ai_status):
		stage_ai_status.text = "正在请求外接 AI 生成「%s」安全微DSL方案…" % STAGE_AI_HINTS[sc].title
		stage_ai_status.add_theme_color_override("font_color", Display.CYAN)
	ApiAuditor.run_stage_audit(subdialog, sc, prompt_txt, cfg, func(result):
		busy = false
		if not is_open:
			return
		if is_instance_valid(stage_ai_ext_btn):
			stage_ai_ext_btn.disabled = false
			stage_ai_ext_btn.text = "外接 AI 定制"
		if not bool(result.get("ok", false)):
			if is_instance_valid(stage_ai_status):
				stage_ai_status.text = "外接 AI 定制失败：" + String(result.get("error", "请稍后重试"))
				stage_ai_status.add_theme_color_override("font_color", Display.RED)
			return
		_close_subdialog()
		if apply_stage_steps(sc, result.steps, ti):
			var note_txt := String(result.get("note", ""))
			status_lbl.text = "外接 AI 已局部定制「%s」%s" % [STAGE_AI_HINTS[sc].title, ("：" + note_txt) if not note_txt.is_empty() else ""]
			status_lbl.add_theme_color_override("font_color", Display.MINT)
	)

func open_template_picker() -> void:
	if not _can_create():
		return
	_open_subdialog("选择内置配方模板", "关闭   Esc")
	var scroll := ScrollContainer.new()
	_place(scroll, Rect2(26, 74, 948, 544))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	subdialog.add_child(scroll)
	var body := Control.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var cur_y := 6.0
	for i in NlForge.EXAMPLES.size():
		var prompt: String = NlForge.EXAMPLES[i]
		var b := _button(body, "%02d   %s" % [i + 1, prompt], Rect2(4, cur_y, 922, 42), Display.EF_YELLOW if prompt == input.text.strip_edges() else Display.CYAN, _pick_template.bind(prompt))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if prompt == input.text.strip_edges():
			_accent(b)
		cur_y += 50.0
	body.custom_minimum_size = Vector2(930, cur_y + 8.0)

func _pick_template(prompt: String) -> void:
	_close_subdialog()
	_use_prompt(prompt)

func open_module_library_picker() -> void:
	if not _can_create():
		return
	module_library = NlForge.load_module_library(module_library_path)
	_open_subdialog("我的模块库   (%d / %d)   ·   单步、造型与阶段组合模组" % [module_library.size(), NlForge.MAX_MODULE_SNIPPETS], "返回打造   Esc")
	var scroll := ScrollContainer.new()
	_place(scroll, Rect2(26, 74, 948, 544))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	subdialog.add_child(scroll)
	var body := Control.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var cur_y := 8.0
	if module_library.is_empty():
		_label(body, "模块库尚空（上限 30 枚）。\n选中流程条中的任意模块点击「存库」，或在四阶段面板点击「存本阶段」，即可收藏单步或整段组合并随时复用。", Rect2(12, 24, 900, 72), Display.READ_BODY, 14)
		body.custom_minimum_size = Vector2(930, 140)
		return
	var groups := [
		["visual", "外观与矢量造型（同时自动出现在「外形」选择目录）", Display.MINT],
		["muzzle", "出膛阶段模组", Display.CYAN],
		["flight", "飞行阶段模组（含轨迹、沿途路径、分裂与阶段组合）", Display.EF_YELLOW],
		["hit", "命中阶段模组（爆炸、命中场域与异常状态）", Color("FF9248")],
		["end", "终点阶段模组（环爆、浮游炮与终点场域）", Display.MINT]
	]
	for g in groups:
		var gid: String = g[0]
		var gcol: Color = g[2]
		var list: Array = module_library.filter(func(sn):
			return sn.category == "visual" if gid == "visual" else (sn.category in ["gameplay", "combo"] and sn.stage == gid))
		if list.is_empty():
			continue
		_label(body, "◆ %s（%d）" % [g[1], list.size()], Rect2(4, cur_y, 920, 26), gcol, 14)
		cur_y += 30.0
		for sn in list:
			var ssteps: Array = sn.get("steps", [sn.step])
			var brief := ""
			if ssteps.size() > 1:
				var parts := PackedStringArray()
				for st in ssteps:
					parts.append(_effect_name(st))
				brief = "%d步组合：" % ssteps.size() + " → ".join(parts)
			else:
				brief = _step_brief(sn.step, 0)
			var row_btn := _button(body, "✦ %s   ·   %s" % [sn.name, brief], Rect2(4, cur_y, 706, 36), gcol, _pick_module_snippet.bind(sn))
			row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_button(body, "加入当前配方", Rect2(718, cur_y, 128, 36), Display.MINT, _pick_module_snippet.bind(sn))
			_button(body, "删除", Rect2(854, cur_y, 72, 36), Display.RED, delete_module_snippet_by_id.bind(sn.id))
			cur_y += 42.0
		cur_y += 10.0
	body.custom_minimum_size = Vector2(930, maxf(240.0, cur_y + 10.0))

func _pick_module_snippet(entry: Dictionary) -> void:
	_close_subdialog()
	apply_module_snippet(entry, -1)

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
