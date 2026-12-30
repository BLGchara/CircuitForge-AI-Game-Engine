extends CanvasLayer

# 声画联动音效 & 角色试听工坊（纯程序化绘制，支持免重启热重载本地 WAV/OGG 音效、BGM 与 ComfyUI 角色图）
const Display = preload("res://scripts/instruments.gd")
const Roster = preload("res://scripts/roster.gd")
const Sfx = preload("res://scripts/sfx.gd")

const CATEGORIES := ["全部", "武器", "命中", "弹道", "机师", "环境", "界面", "补给", "结算", "配乐"]
const PAGE_SIZE := 10
const PANEL_RECT := Rect2(36, 28, 1208, 664)
const STAGE_RECT := Rect2(510, 206, 706, 304)

var host: Node = null
var sfx_node: Node = null
var canvas := Node2D.new()
var font := SystemFont.new()
var is_open := false

var category_idx := 0
var page := 0
var selected_idx := 0
var preview_char_idx := 0
var auto_repeat := false
var repeat_timer := 0.0
var elapsed := 0.0

var anim_tag := ""
var anim_t := 0.0
var anim_dur := 0.65
var active_bgm_preview := ""
var toast_text := ""
var toast_timer := 0.0
var custom_char_sources := {}

func _ready() -> void:
	layer = 128
	visible = false
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Segoe UI"])
	add_child(canvas)
	canvas.draw.connect(_draw_studio)

func setup(owner_host: Node, audio_node: Node) -> void:
	host = owner_host
	sfx_node = audio_node

func open_studio() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	Sfx.ensure_samples()
	Sfx.ensure_bgm()
	custom_char_sources = Roster.reload_custom_sprites()
	auto_repeat = false
	repeat_timer = 0.0
	active_bgm_preview = ""
	_clamp_selection()
	canvas.queue_redraw()

func close_studio() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	auto_repeat = false
	if active_bgm_preview != "" and is_instance_valid(sfx_node):
		active_bgm_preview = ""
		sfx_node.set_bgm("title")
	if is_instance_valid(host) and host.has_method("queue_redraw"):
		host.queue_redraw()

func _all_entries() -> Array:
	var out := []
	var cat: String = CATEGORIES[category_idx]
	if cat != "配乐":
		for item in Sfx.SFX_CATALOG:
			if cat == "全部" or String(item.category) == cat:
				var e: Dictionary = item.duplicate()
				e["is_bgm"] = false
				out.append(e)
	if cat == "全部" or cat == "配乐":
		for t in Sfx.BGM_TRACKS:
			out.append({
				"id": t.id, "name": t.name, "category": "配乐",
				"trigger": t.desc, "play_mode": "无缝循环",
				"rec_dur": 12.0, "min_gap_ms": 0, "pitch_range": [1.0, 1.0],
				"anim_tag": "bgm", "is_bgm": true
			})
	return out

func _clamp_selection() -> void:
	var items := _all_entries()
	var total_pages := maxi(1, ceili(float(items.size()) / float(PAGE_SIZE)))
	page = clampi(page, 0, total_pages - 1)
	selected_idx = clampi(selected_idx, 0, maxi(0, items.size() - 1))

func current_entry() -> Dictionary:
	var items := _all_entries()
	if items.is_empty():
		return {}
	return items[clampi(selected_idx, 0, items.size() - 1)]

func trigger_preview(entry: Dictionary = {}) -> void:
	var item := current_entry() if entry.is_empty() else entry
	if item.is_empty():
		return
	anim_tag = String(item.get("anim_tag", "click"))
	anim_t = 0.0
	anim_dur = maxf(0.55, minf(1.25, float(item.get("rec_dur", 0.2)) + 0.45))
	if bool(item.get("is_bgm", false)):
		active_bgm_preview = String(item.id)
		Sfx.selected_bgm = active_bgm_preview
		Sfx.bgm_muted = false
		if is_instance_valid(sfx_node):
			sfx_node.set_bgm(active_bgm_preview)
		_show_toast("♪ 正在循环试听配乐「%s」（%s.ogg / .wav）" % [item.name, item.id], 2.6)
	else:
		var pr: Array = item.get("pitch_range", [1.0, 1.0])
		var pitch := randf_range(float(pr[0]), float(pr[1]))
		if is_instance_valid(sfx_node):
			sfx_node.play(String(item.id), pitch, 0)
	canvas.queue_redraw()

func reload_assets() -> Dictionary:
	var audio_res: Dictionary = Sfx.reload_custom_audio(sfx_node)
	custom_char_sources = Roster.reload_custom_sprites()
	var custom_sfx := 0
	for item in Sfx.SFX_CATALOG:
		if String(Sfx.sample_info(String(item.id)).get("source", "")) == "custom":
			custom_sfx += 1
	var custom_bgm := 0
	for t in Sfx.BGM_TRACKS:
		if String(Sfx.bgm_info(String(t.id)).get("source", "")) == "custom":
			custom_bgm += 1
	var custom_chars := 0
	for cid in custom_char_sources:
		if not String(custom_char_sources[cid]).begins_with("res://"):
			custom_chars += 1
	_show_toast("🔄 已热重载：自定义音效 %d/%d · 配乐 %d/%d · 角色图 %d/3" % [custom_sfx, Sfx.SFX_CATALOG.size(), custom_bgm, Sfx.BGM_TRACKS.size(), custom_chars], 3.4)
	canvas.queue_redraw()
	return {"audio": audio_res, "custom_sfx": custom_sfx, "custom_bgm": custom_bgm, "custom_chars": custom_chars}

func open_custom_folder() -> String:
	var dirs: Dictionary = Sfx.ensure_custom_dirs()
	var char_dir := ProjectSettings.globalize_path(Roster.USER_CHARS_DIR)
	DirAccess.make_dir_recursive_absolute(char_dir)
	var target := String(dirs.get("res_sfx", ""))
	if target == "" or not DirAccess.dir_exists_absolute(target):
		target = String(dirs.get("sfx", ""))
	var parent_dir := target.get_base_dir()
	if DisplayServer.get_name() != "headless" and parent_dir != "":
		OS.shell_open(parent_dir)
	_show_toast("📂 已打开音频目录：%s" % parent_dir, 3.6)
	canvas.queue_redraw()
	return parent_dir

func _show_toast(msg: String, dur := 2.8) -> void:
	toast_text = msg
	toast_timer = dur

func _process(dt: float) -> void:
	if not is_open:
		return
	elapsed += dt
	if anim_tag != "" and anim_t < anim_dur:
		anim_t = minf(anim_dur, anim_t + dt)
	if toast_timer > 0.0:
		toast_timer = maxf(0.0, toast_timer - dt)
	if auto_repeat:
		var item := current_entry()
		if not item.is_empty() and not bool(item.get("is_bgm", false)):
			repeat_timer -= dt
			if repeat_timer <= 0.0:
				trigger_preview(item)
				repeat_timer = maxf(0.45, float(item.get("rec_dur", 0.15)) + 0.42)
	canvas.queue_redraw()

func _close_btn() -> Rect2:
	return Rect2(1148, 42, 80, 36)

func _pack_btn() -> Rect2:
	return Rect2(834, 42, 302, 36)

func toggle_sfx_pack_preview() -> void:
	var next_p := Sfx.toggle_sfx_pack(sfx_node)
	if is_instance_valid(host) and host.has_method("_save_audio"):
		host._save_audio({"sfx_pack": next_p})
	_show_toast("🎛 已切换至「%s」——即时试听当前音效对比！" % ("✦ 新版科幻音效包 (CC0)" if next_p == "scifi" else "旧版程序化合成音"), 3.0)
	var cur := current_entry()
	if not cur.is_empty() and not bool(cur.get("is_bgm", false)):
		trigger_preview(cur)
	canvas.queue_redraw()

func _cat_btn(i: int) -> Rect2:
	var row := i / 5
	var col := i % 5
	return Rect2(56 + col * 86, 94 + row * 34, 80, 28)

func _item_btn(row: int) -> Rect2:
	return Rect2(56, 174 + row * 44, 428, 38)

func _page_btn(is_next: bool) -> Rect2:
	return Rect2(384 if is_next else 56, 628, 100, 34)

func _ctrl_btn(id: String) -> Rect2:
	match id:
		"play": return Rect2(510, 526, 206, 46)
		"repeat": return Rect2(728, 526, 152, 46)
		"stop_bgm": return Rect2(892, 526, 144, 46)
		"reload": return Rect2(510, 584, 294, 42)
		"folder": return Rect2(816, 584, 220, 42)
		"char_0": return Rect2(1050, 526, 166, 30)
		"char_1": return Rect2(1050, 562, 166, 30)
		"char_2": return Rect2(1050, 598, 166, 30)
	return Rect2()

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_studio()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE:
			trigger_preview()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F5:
			reload_assets()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB:
			toggle_sfx_pack_preview()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_UP or event.keycode == KEY_DOWN:
			var items := _all_entries()
			if not items.is_empty():
				selected_idx = posmod(selected_idx + (1 if event.keycode == KEY_DOWN else -1), items.size())
				page = selected_idx / PAGE_SIZE
				trigger_preview()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var mp: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			page = maxi(0, page - 1)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var total_pages := maxi(1, ceili(float(_all_entries().size()) / float(PAGE_SIZE)))
			page = mini(total_pages - 1, page + 1)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_handle_click(mp)

func _handle_click(mp: Vector2) -> void:
	if _close_btn().has_point(mp) or not PANEL_RECT.has_point(mp):
		close_studio()
		return
	if _pack_btn().has_point(mp):
		toggle_sfx_pack_preview()
		return
	for i in CATEGORIES.size():
		if _cat_btn(i).has_point(mp):
			category_idx = i
			page = 0
			selected_idx = 0
			_clamp_selection()
			canvas.queue_redraw()
			return
	var items := _all_entries()
	var start_i := page * PAGE_SIZE
	for row in PAGE_SIZE:
		var idx := start_i + row
		if idx >= items.size():
			break
		if _item_btn(row).has_point(mp):
			selected_idx = idx
			trigger_preview(items[idx])
			return
	var total_pages := maxi(1, ceili(float(items.size()) / float(PAGE_SIZE)))
	if _page_btn(false).has_point(mp) and page > 0:
		page -= 1
		return
	if _page_btn(true).has_point(mp) and page < total_pages - 1:
		page += 1
		return
	if _ctrl_btn("play").has_point(mp):
		trigger_preview()
		return
	if _ctrl_btn("repeat").has_point(mp):
		auto_repeat = not auto_repeat
		repeat_timer = 0.0
		if auto_repeat:
			trigger_preview()
		return
	if _ctrl_btn("stop_bgm").has_point(mp):
		active_bgm_preview = ""
		if is_instance_valid(sfx_node) and is_instance_valid(sfx_node.bgm_player):
			sfx_node.bgm_player.stop()
		_show_toast("⏹ 已停止当前配乐试听", 1.8)
		return
	if _ctrl_btn("reload").has_point(mp):
		reload_assets()
		return
	if _ctrl_btn("folder").has_point(mp):
		open_custom_folder()
		return
	for ci in 3:
		if _ctrl_btn("char_%d" % ci).has_point(mp):
			preview_char_idx = ci
			canvas.queue_redraw()
			return

func _txt(pos: Vector2, text: String, size: int, color: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if width > 0.0:
		canvas.draw_string(font, pos, text, align, width, size, color)
	else:
		canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw_studio() -> void:
	var mp := canvas.get_global_mouse_position()
	canvas.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.90))
	canvas.draw_rect(PANEL_RECT, Display.PANEL)
	canvas.draw_rect(PANEL_RECT, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	Display.tricolor_rule(canvas, Rect2(PANEL_RECT.position.x, PANEL_RECT.position.y, PANEL_RECT.size.x, 3))

	# 顶部标题
	canvas.draw_rect(Rect2(56, 48, 46, 22), Display.EF_YELLOW)
	_txt(Vector2(56, 64), "SFX", 11, Display.INK_DARK, 46, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(114, 67), "声画联动试听台", 21, Display.INK_SLATE)
	_txt(Vector2(276, 66), "放入 .ogg / .wav 热重载 · Tab 秒切新旧对比", 12, Display.DIM)
	var pr_btn := _pack_btn()
	var phov := pr_btn.has_point(mp)
	var is_scifi := Sfx.sfx_pack == "scifi"
	var pr_fg := Display.ef_button(canvas, pr_btn, phov, is_scifi, "primary" if is_scifi else "secondary", Display.EF_YELLOW if is_scifi else Display.CERULEAN, 5.0)
	var pr_txt := "音效包：✦ 新版科幻  ⇄  点切旧版" if is_scifi else "音效包：旧版合成  ⇄  点切新版科幻"
	_txt(Vector2(pr_btn.position.x, pr_btn.position.y + 24), pr_txt, 12, pr_fg, pr_btn.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var cr := _close_btn()
	var chov := cr.has_point(mp)
	var cr_fg := Display.ef_button(canvas, cr, chov, false, "danger", Display.RED, 5.0)
	_txt(Vector2(cr.position.x, cr.position.y + 24), "关闭", 13, cr_fg, cr.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	# 左侧分类标签（终末地暖黄选中 + 暗炭悬停 trace，绝不反白）
	for i in CATEGORIES.size():
		var r := _cat_btn(i)
		var sel := i == category_idx
		var hov := r.has_point(mp)
		var fg_c := Display.ef_button(canvas, r, hov, sel, "tab", Display.EF_YELLOW, 0.0)
		_txt(Vector2(r.position.x, r.position.y + 19), CATEGORIES[i], 12, fg_c, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	# 左侧音频条目列表（瑞士无竖框横线 + 悬停/选中左暖黄 trace）
	var items := _all_entries()
	var total_pages := maxi(1, ceili(float(items.size()) / float(PAGE_SIZE)))
	var start_i := page * PAGE_SIZE
	for row in PAGE_SIZE:
		var idx := start_i + row
		if idx >= items.size():
			break
		var it: Dictionary = items[idx]
		var r := _item_btn(row)
		var sel := idx == selected_idx
		var hov := r.has_point(mp)
		var info: Dictionary = Sfx.bgm_info(String(it.id)) if bool(it.is_bgm) else Sfx.sample_info(String(it.id))
		var src_tag := String(info.get("source", "builtin"))
		var is_custom := src_tag == "custom"
		var is_scifi_s := src_tag == "scifi"
		var accent := Display.MINT if is_custom else (Display.CHAMPAGNE if bool(it.is_bgm) else (Display.CYAN if is_scifi_s else Display.CERULEAN))
		var shift_r := Display.ef_list_row(canvas, r, hov, sel, Display.EF_YELLOW if sel else accent)
		if not sel and not hov:
			canvas.draw_rect(Rect2(r.position.x, r.position.y + 6, 2.5, r.size.y - 12), Color(accent, 0.72))
		_txt(Vector2(r.position.x + 12 + shift_r, r.position.y + 24), String(it.name), 14, Display.EF_YELLOW if sel else (Display.INK_SLATE if hov else Display.TEXT))
		_txt(Vector2(r.position.x + 118 + shift_r * 0.5, r.position.y + 23), "%s.ogg/.wav" % it.id, 11, Display.INK_MUTED if sel else Display.DIM)
		var dur := float(info.get("duration_sec", 0.0))
		_txt(Vector2(r.end.x - 146, r.position.y + 23), "%.2fs" % dur, 11, Display.INK_MUTED if sel else Display.DIM, 52, HORIZONTAL_ALIGNMENT_RIGHT)
		var tag_r := Rect2(r.end.x - 84, r.position.y + 8, 74, 22)
		canvas.draw_rect(tag_r, Display.CHAMPAGNE_SOFT if is_custom else (Color("15262A") if is_scifi_s else Display.SURFACE_SUB))
		canvas.draw_rect(tag_r, Display.EF_YELLOW if is_custom else (Color(Display.CYAN, 0.55) if is_scifi_s else Color(1.0, 1.0, 1.0, 0.12)), false, 1.0)
		var badge_txt := "◆ 自定义" if is_custom else ("✦ 科幻包" if is_scifi_s else "旧版合成")
		var badge_col := Display.CHAMPAGNE_INK if is_custom else (Display.CYAN if is_scifi_s else Display.INK_MUTED)
		_txt(Vector2(tag_r.position.x, tag_r.position.y + 15), badge_txt, 11, badge_col, tag_r.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	# 分页控制（暖黄悬停）
	var p_prev := _page_btn(false)
	var p_next := _page_btn(true)
	var pp_hov := page > 0 and p_prev.has_point(mp)
	var pn_hov := page < total_pages - 1 and p_next.has_point(mp)
	if page > 0:
		var pp_fg := Display.ef_button(canvas, p_prev, pp_hov, false, "secondary", Display.EF_YELLOW, 4.0)
		_txt(Vector2(p_prev.position.x, p_prev.position.y + 22), "◀ 上一页", 12, pp_fg, p_prev.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		canvas.draw_rect(p_prev, Display.SURFACE_SUB)
		canvas.draw_rect(p_prev, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		_txt(Vector2(p_prev.position.x, p_prev.position.y + 22), "◀ 上一页", 12, Display.DIM, p_prev.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if page < total_pages - 1:
		var pn_fg := Display.ef_button(canvas, p_next, pn_hov, false, "secondary", Display.EF_YELLOW, 4.0)
		_txt(Vector2(p_next.position.x, p_next.position.y + 22), "下一页 ▶", 12, pn_fg, p_next.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		canvas.draw_rect(p_next, Display.SURFACE_SUB)
		canvas.draw_rect(p_next, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		_txt(Vector2(p_next.position.x, p_next.position.y + 22), "下一页 ▶", 12, Display.DIM, p_next.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(160, 650), "第 %d / %d 页  |  共 %d 项" % [page + 1, total_pages, items.size()], 12, Display.DIM, 220, HORIZONTAL_ALIGNMENT_CENTER)

	# 右侧：终末地中性深炭音频参数卡
	var cur := current_entry()
	var meta_r := Rect2(510, 94, 706, 98)
	Display.ef_panel(canvas, meta_r, Display.EF_YELLOW, false, 88.0, Display.SURFACE_ELEV)
	if not cur.is_empty():
		var info: Dictionary = Sfx.bgm_info(String(cur.id)) if bool(cur.is_bgm) else Sfx.sample_info(String(cur.id))
		var folder_hint := "bgm/%s.ogg (或 .wav)" % cur.id if bool(cur.is_bgm) else "sfx/%s.ogg (或 .wav)" % cur.id
		_txt(Vector2(528, 120), "%s   [%s]" % [cur.name, folder_hint], 16, Display.INK_SLATE)
		_txt(Vector2(528, 144), "触发时机：%s   |   播放方式：%s   |   建议时长：%.2fs" % [cur.trigger, cur.play_mode, float(cur.rec_dur)], 13, Display.READ_BODY)
		var pr: Array = cur.pitch_range
		var cur_src := String(info.get("source", "builtin"))
		var src_str := ("当前使用自定义文件：%s" % String(info.path).get_file()) if cur_src == "custom" else ("当前使用新版科幻音效包（CC0 · 点右上或按 Tab 秒切旧版对比）" if cur_src == "scifi" else "当前使用旧版程序化合成音（点右上或按 Tab 秒切新版科幻对比）")
		_txt(Vector2(528, 168), "防爆音冷却：%d ms  |  音高浮动：%.2f–%.2f×  |  %s" % [int(cur.min_gap_ms), float(pr[0]), float(pr[1]), src_str], 12, Display.CHAMPAGNE_INK if cur_src == "custom" else (Display.CYAN if cur_src == "scifi" else Display.INK_MUTED))

	# 右侧中部：实机同步动画舞台
	_draw_stage(cur)

	# 右侧底栏控制按钮（全员暖黄悬停，停止配乐仅悬停显红）
	_draw_ctrl_btn("play", "▶ 声画试听  (Space)", Display.EF_YELLOW, mp, true)
	_draw_ctrl_btn("repeat", "自动连放：开" if auto_repeat else "自动连放：关", Display.EF_YELLOW if auto_repeat else Display.CERULEAN, mp, auto_repeat)
	_draw_ctrl_btn("stop_bgm", "停止配乐", Display.RED, mp, false)
	_draw_ctrl_btn("reload", "热重载本地音效 & 角色图 (F5)", Display.CERULEAN, mp, false)
	_draw_ctrl_btn("folder", "打开本地素材目录", Display.CHAMPAGNE, mp, false)

	for ci in 3:
		var cdata: Dictionary = Roster.CHARACTERS[ci]
		var is_sel := ci == preview_char_idx
		var r := _ctrl_btn("char_%d" % ci)
		var ch_hov := r.has_point(mp)
		var col: Color = cdata.accent
		var c_fg := Display.ef_button(canvas, r, ch_hov, is_sel, "tab", Display.EF_YELLOW, 0.0)
		if not is_sel and not ch_hov:
			canvas.draw_rect(Rect2(r.position.x, r.position.y, 2.8, r.size.y), col)
		var custom_mark := " ◆" if not String(custom_char_sources.get(cdata.id, "res://")).begins_with("res://") else ""
		_txt(Vector2(r.position.x, r.position.y + 20), String(cdata.name).split(" ")[0] + custom_mark, 12, c_fg, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	# 底部状态条
	var foot_msg := toast_text if toast_timer > 0.0 else "详见 chara/AUDIO_AND_ASSET_GUIDE.md  |  角色 PNG：user://custom_chars/{vanguard,prism,striker}.png"
	_txt(Vector2(510, 658), foot_msg, 12, Display.EF_YELLOW if toast_timer > 0.0 else Display.DIM, 706)

func _draw_ctrl_btn(id: String, caption: String, accent: Color, mp: Vector2, primary: bool) -> void:
	var r := _ctrl_btn(id)
	var hov := r.has_point(mp)
	var variant := "primary" if primary else ("danger" if accent == Display.RED else "secondary")
	var fg := Display.ef_button(canvas, r, hov, false, variant, accent, 5.0)
	_txt(Vector2(r.position.x + (5.0 if hov and variant != "danger" else 0.0), r.get_center().y + 5), caption, 13, fg, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_stage(cur: Dictionary) -> void:
	canvas.draw_rect(STAGE_RECT, Display.FIELD)
	canvas.draw_rect(STAGE_RECT, Display.BORDER, false, 1.2)
	Display.grid(canvas, STAGE_RECT.grow(-4), 40.0)
	var u := clampf(anim_t / maxf(0.01, anim_dur), 0.0, 1.0)
	var playing := anim_tag != "" and anim_t < anim_dur
	var pilot_p := Vector2(640, 366)
	var target_p := Vector2(1048, 366)
	var cdata: Dictionary = Roster.CHARACTERS[preview_char_idx]

	# 舞台标题角标
	_txt(Vector2(STAGE_RECT.position.x + 14, STAGE_RECT.position.y + 24), "LIVE STAGE  //  实机动画与音效同步预览", 12, Display.CHAMPAGNE)
	if playing:
		canvas.draw_rect(Rect2(STAGE_RECT.end.x - 118, STAGE_RECT.position.y + 8, 106, 22), Display.SOLAR)
		_txt(Vector2(STAGE_RECT.end.x - 118, STAGE_RECT.position.y + 23), "● 正在演绎", 11, Display.INK_DARK, 106, HORIZONTAL_ALIGNMENT_CENTER)

	# 冲刺残影
	var draw_pilot := pilot_p
	var recoil := 0.0
	var tint := Color.WHITE
	if playing and anim_tag == "dash":
		draw_pilot = pilot_p + Vector2(sin(u * PI) * 140.0, 0.0)
		for g in 4:
			var gp := pilot_p.lerp(draw_pilot, float(g) / 4.0)
			Roster.draw_character(canvas, cdata, gp, 0.0, false, elapsed, 1.15, 0.0, true, Color(cdata.accent, 0.16 + 0.12 * g), false)
	elif playing and anim_tag in ["muzzle", "muzzle_heavy"]:
		recoil = (1.0 - u) * (0.28 if anim_tag == "muzzle_heavy" else 0.22)
	elif playing and anim_tag == "hurt":
		tint = Color("FF7286") if int(u * 10) % 2 == 0 else Color.WHITE

	# 绘制角色小人（支持 ComfyUI 替换图实时预览）
	Roster.draw_character(canvas, cdata, draw_pilot, 0.0, anim_tag.begins_with("beam"), elapsed, 1.20, recoil, anim_tag == "dash" and playing, tint, true)

	# 标靶或炸药桶
	if anim_tag == "barrel":
		var bcol := Display.RED if not playing or u < 0.35 else Display.GOLD
		if not playing or u < 0.38:
			canvas.draw_circle(target_p, 24.0, Color(bcol, 0.24))
			Display.rounded_box(canvas, Rect2(target_p - Vector2(18, 22), Vector2(36, 44)), Color("6E1824"), bcol, 6, 2.0)
			_txt(Vector2(target_p.x - 18, target_p.y + 6), "TNT", 12, Display.GOLD, 36, HORIZONTAL_ALIGNMENT_CENTER)
			if playing:
				canvas.draw_arc(target_p, 32.0 + u * 60.0, 0, TAU, 32, Color(Display.RED, 0.85), 2.2)
		else:
			var bu := (u - 0.38) / 0.62
			canvas.draw_circle(target_p, 28.0 + bu * 116.0, Color("FF6B3D", (1.0 - bu) * 0.42))
			canvas.draw_arc(target_p, 28.0 + bu * 116.0, 0, TAU, 40, Color(Display.GOLD, 1.0 - bu), 4.0)
			canvas.draw_arc(target_p, 16.0 + bu * 72.0, 0, TAU, 32, Color.WHITE, 2.2 * (1.0 - bu))
	elif anim_tag != "bgm":
		# 全息标靶
		var t_alpha := (1.0 - u) if (playing and anim_tag == "shatter") else 1.0
		if t_alpha > 0.05:
			canvas.draw_circle(target_p, 26.0, Color(Display.RED, 0.16 * t_alpha))
			canvas.draw_arc(target_p, 24.0, 0, TAU, 28, Color(Display.RED, 0.80 * t_alpha), 2.2)
			canvas.draw_arc(target_p, 12.0, 0, TAU, 20, Color(Display.TEXT, 0.70 * t_alpha), 1.6)
			if anim_tag == "shield":
				canvas.draw_arc(target_p, 36.0, PI * 0.62, PI * 1.38, 22, Color(Display.CYAN, 0.92), 4.0)

	# 各类同步特效演绎
	if not playing:
		if active_bgm_preview != "" or bool(cur.get("is_bgm", false)):
			_draw_bgm_spectrum()
		return
	match anim_tag:
		"muzzle", "muzzle_heavy", "impact":
			var bp := (pilot_p + Vector2(32, 0)).lerp(target_p, clampf(u * 1.35, 0.0, 1.0))
			var rad := 9.0 if anim_tag == "muzzle_heavy" else 5.5
			canvas.draw_line(pilot_p + Vector2(32, 0), bp, Color(cdata.accent, 0.35), rad * 1.2)
			canvas.draw_circle(bp, rad, Color.WHITE)
			canvas.draw_circle(bp, rad * 1.9, Color(cdata.accent, 0.35))
			if u > 0.65:
				canvas.draw_arc(target_p, (u - 0.65) * 140.0, 0, TAU, 24, Display.GOLD, 2.2)
		"beam", "beam_spark", "beam_flare":
			var w := 12.0 if anim_tag == "beam_flare" else 7.5
			var col := Display.IRIS if anim_tag == "beam_flare" else Display.CYAN
			canvas.draw_line(pilot_p + Vector2(30, 0), target_p, Color(col, 0.28), w * 2.4)
			canvas.draw_line(pilot_p + Vector2(30, 0), target_p, col, w)
			canvas.draw_line(pilot_p + Vector2(30, 0), target_p, Color.WHITE, w * 0.42)
			canvas.draw_circle(target_p, 14.0 + sin(elapsed * 42.0) * 5.0, Color(col, 0.72))
		"split":
			var mid := pilot_p.lerp(target_p, 0.45)
			canvas.draw_line(pilot_p + Vector2(28, 0), mid, Color(Display.MINT, 0.7), 3.0)
			for ang in [-0.36, 0.0, 0.36]:
				var ep := mid + Vector2.from_angle(ang) * (u * 220.0)
				canvas.draw_line(mid, ep, Display.CYAN, 2.6)
				canvas.draw_circle(ep, 5.0, Color.WHITE)
		"fusion":
			var mid := pilot_p.lerp(target_p, 0.48)
			canvas.draw_line(pilot_p + Vector2(26, -18), mid, Color("FF5067"), 4.0)
			canvas.draw_line(pilot_p + Vector2(26, 18), mid, Color("55ADFF"), 4.0)
			if u > 0.25:
				var pu := (u - 0.25) / 0.75
				var ep := mid.lerp(target_p + Vector2(40, 0), pu)
				canvas.draw_line(mid, ep, Color("CA82FF", 0.38), 22.0)
				canvas.draw_line(mid, ep, Color("CA82FF"), 9.0)
				canvas.draw_line(mid, ep, Color.WHITE, 3.5)
				canvas.draw_arc(mid, 14.0 + pu * 36.0, 0, TAU, 24, Display.GOLD, 2.2)
		"shield":
			canvas.draw_arc(target_p - Vector2(18, 0), 20.0 + u * 52.0, PI * 0.6, PI * 1.4, 24, Color(Display.CYAN, 1.0 - u), 3.5)
		"shatter", "blast":
			var col := Display.GOLD if anim_tag == "blast" else Display.RED
			canvas.draw_circle(target_p, 16.0 + u * 96.0, Color(col, (1.0 - u) * 0.32))
			canvas.draw_arc(target_p, 16.0 + u * 96.0, 0, TAU, 36, Color(col, 1.0 - u), 3.5)
			for k in 8:
				var sp := target_p + Vector2.from_angle(k * TAU / 8.0 + 0.3) * (20.0 + u * 85.0)
				canvas.draw_circle(sp, 4.5 * (1.0 - u), Display.GOLD)
		"frost":
			for k in 5:
				var fp := (pilot_p + Vector2(56, 0)).lerp(target_p - Vector2(36, 0), float(k) / 4.0)
				if u >= float(k) * 0.14:
					Display.element_zone(canvas, fp, 32.0, 1.0 - u * 0.35, elapsed, "ice")
		"armor_break":
			canvas.draw_arc(pilot_p, 22.0 + u * 64.0, 0, TAU, 6, Color(Display.CYAN, 1.0 - u), 3.6)
			for k in 6:
				var sh := pilot_p + Vector2.from_angle(k * TAU / 6.0) * (18.0 + u * 72.0)
				canvas.draw_circle(sh, 5.0 * (1.0 - u), Color("8CF4FF", 1.0 - u))
		"armor_regen":
			canvas.draw_circle(pilot_p, 46.0 - u * 10.0, Color(Display.CYAN, (1.0 - u) * 0.25))
			canvas.draw_arc(pilot_p, 38.0, -PI * 0.5, -PI * 0.5 + TAU * u, 32, Display.MINT, 3.2)
		"skill":
			canvas.draw_circle(pilot_p, 20.0 + u * 120.0, Color(Display.GOLD, (1.0 - u) * 0.26))
			canvas.draw_arc(pilot_p, 20.0 + u * 120.0, 0, TAU, 40, Color(Display.GOLD, 1.0 - u), 3.6)
			canvas.draw_line(pilot_p + Vector2(20, 0), target_p, Color(Display.GOLD, 1.0 - u), 10.0)
		"magazine":
			canvas.draw_arc(pilot_p, 42.0, -PI * 0.5, -PI * 0.5 + TAU * u, 28, Display.GOLD, 3.0)
		"coin", "purchase":
			for k in 5:
				var cp := pilot_p.lerp(target_p, 0.4 + 0.12 * k) + Vector2(0, -absf(sin((u * 2.0 + k * 0.2) * PI)) * 55.0)
				canvas.draw_circle(cp, 8.0, Display.GOLD)
				canvas.draw_circle(cp, 4.0, Color.WHITE)
		"resonance", "unlock", "victory":
			var col := Display.GOLD if anim_tag == "victory" else Display.MINT
			for k in 10:
				var sp := STAGE_RECT.get_center() + Vector2.from_angle(k * TAU / 10.0 + u * 2.2) * (24.0 + u * 110.0)
				canvas.draw_circle(sp, 5.0 * (1.0 - u * 0.6), col)
			canvas.draw_arc(STAGE_RECT.get_center(), 24.0 + u * 96.0, 0, TAU, 36, Color(col, 1.0 - u), 2.8)
		"deny":
			canvas.draw_arc(STAGE_RECT.get_center(), 30.0 + u * 36.0, 0, TAU, 24, Color(Display.RED, 1.0 - u), 3.0)
		"click":
			canvas.draw_arc(STAGE_RECT.get_center(), 16.0 + u * 44.0, 0, TAU, 24, Color(Display.CYAN, 1.0 - u), 2.2)
		"bgm":
			_draw_bgm_spectrum()

func _draw_bgm_spectrum() -> void:
	var base_x := STAGE_RECT.position.x + 250.0
	var base_y := STAGE_RECT.end.y - 36.0
	for i in 22:
		var h := 14.0 + absf(sin(elapsed * 4.2 + i * 0.55)) * 58.0 + absf(cos(elapsed * 2.7 - i * 0.35)) * 22.0
		var col := Display.MINT.lerp(Display.CYAN, float(i) / 21.0)
		Display.rounded_box(canvas, Rect2(base_x + i * 18.0, base_y - h, 11.0, h), Color(col, 0.72), Color.TRANSPARENT, 3)
