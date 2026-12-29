extends CanvasLayer

# 赛博星图研发科技树控制台（3 条发光电路轨 × 12 节点 + 角色主动技 A/B 形态热切）
const Display = preload("res://scripts/instruments.gd")
const Profile = preload("res://scripts/profile.gd")
const TechTree = preload("res://scripts/tech_tree.gd")

const PANEL_RECT := Rect2(64, 38, 1152, 644)
const DETAIL_RECT := Rect2(842, 116, 352, 540)

var host: Node = null
var sfx_node: Node = null
var canvas := Node2D.new()
var font := SystemFont.new()
var is_open := false
var elapsed := 0.0
var selected_id := "arm_watts_1"
var profile_data := {}
var toast_text := ""
var toast_timer := 0.0
var unlock_flash := 0.0
var unlock_pos := Vector2.ZERO

func _ready() -> void:
	layer = 126
	visible = false
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Segoe UI"])
	add_child(canvas)
	canvas.draw.connect(_draw_tree)

func setup(owner_host: Node, audio_node: Node) -> void:
	host = owner_host
	sfx_node = audio_node

func _profile_path() -> String:
	return String(host.profile_path) if is_instance_valid(host) and "profile_path" in host else Profile.runtime_path()

func open_modal() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	profile_data = Profile.load_profile(_profile_path())
	canvas.queue_redraw()

func close_modal() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	if is_instance_valid(host):
		host.profile_data = Profile.load_profile(_profile_path())
		if host.has_method("queue_redraw"):
			host.queue_redraw()

func _process(dt: float) -> void:
	if not is_open:
		return
	elapsed += dt
	toast_timer = maxf(0.0, toast_timer - dt)
	unlock_flash = maxf(0.0, unlock_flash - dt)
	canvas.queue_redraw()

func _close_btn() -> Rect2:
	return Rect2(1118, 52, 76, 36)

func node_rect(branch_idx: int, tier_idx: int) -> Rect2:
	return Rect2(100 + tier_idx * 178, 152 + branch_idx * 172, 154, 108)

func _unlock_btn() -> Rect2:
	return Rect2(866, 580, 304, 52)

func _branch_switch_btn(char_id: String, key: String) -> Rect2:
	var bx := 866.0 if key == "a" else 1024.0
	return Rect2(bx, 472, 146, 50)

func _all_node_rects() -> Dictionary:
	var map := {}
	for bi in TechTree.BRANCHES.size():
		var br: Dictionary = TechTree.BRANCHES[bi]
		var nodes := TechTree.nodes_for_branch(String(br.id))
		for ti in nodes.size():
			map[String(nodes[ti].id)] = node_rect(bi, ti)
	return map

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_handle_click(event.position)

func _handle_click(mp: Vector2) -> void:
	if _close_btn().has_point(mp) or not PANEL_RECT.has_point(mp):
		close_modal()
		return
	var rects := _all_node_rects()
	for nid in rects:
		if rects[nid].has_point(mp):
			selected_id = nid
			if is_instance_valid(sfx_node):
				sfx_node.play("ui")
			return
	var nd := TechTree.get_node_def(selected_id)
	var unlock_b_cid := String(nd.get("effects", {}).get("unlock_branch", ""))
	if unlock_b_cid != "" and TechTree.is_unlocked(profile_data, selected_id):
		for key in ["a", "b"]:
			if _branch_switch_btn(unlock_b_cid, key).has_point(mp):
				var res := TechTree.set_skill_branch(unlock_b_cid, key, _profile_path())
				profile_data = res.profile
				if is_instance_valid(sfx_node):
					sfx_node.play("combo" if res.ok else "deny")
				var binfo: Dictionary = TechTree.SKILL_BRANCHES[unlock_b_cid][key]
				toast_text = "✦ 已切换主动技形态：「%s」" % binfo.name
				toast_timer = 2.6
				return
	if _unlock_btn().has_point(mp):
		var res := TechTree.unlock_node(selected_id, _profile_path())
		profile_data = res.profile
		if res.ok:
			unlock_flash = 0.65
			unlock_pos = rects.get(selected_id, PANEL_RECT).get_center()
			if is_instance_valid(sfx_node):
				sfx_node.play("tech_unlock", 1.0, 0)
			toast_text = "★ 研发成功：「%s」已永久生效！" % res.node.name
			toast_timer = 3.0
		else:
			if is_instance_valid(sfx_node):
				sfx_node.play("deny")
			toast_text = String(res.reason)
			toast_timer = 2.2

func _txt(pos: Vector2, s: String, sz: int, col: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	canvas.draw_string(font, pos, s, align, w, sz, col)

func _draw_wrapped(pos: Vector2, s: String, sz: int, col: Color, max_w: float, line_h := 20.0) -> void:
	var line := ""
	var y := pos.y
	for ch in s:
		if font.get_string_size(line + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
			_txt(Vector2(pos.x, y), line, sz, col)
			line = ch
			y += line_h
		else:
			line += ch
	if line != "":
		_txt(Vector2(pos.x, y), line, sz, col)

func _draw_tree() -> void:
	var mp := canvas.get_global_mouse_position()
	canvas.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.90))
	canvas.draw_rect(PANEL_RECT, Display.PANEL)
	canvas.draw_rect(PANEL_RECT, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	Display.tricolor_rule(canvas, Rect2(PANEL_RECT.position.x, PANEL_RECT.position.y, PANEL_RECT.size.x, 3))
	var head_r := Rect2(PANEL_RECT.position.x, PANEL_RECT.position.y + 3, PANEL_RECT.size.x, 59)
	canvas.draw_rect(head_r, Color("1C1C1E"))
	Display.stripe_band(canvas, head_r, Color(1.0, 1.0, 1.0, 0.045), 9.0)
	canvas.draw_line(Vector2(PANEL_RECT.position.x, PANEL_RECT.position.y + 62), Vector2(PANEL_RECT.end.x, PANEL_RECT.position.y + 62), Color(1.0, 1.0, 1.0, 0.14), 1.0)

	# 顶部标题与核心晶体余额
	canvas.draw_rect(Rect2(90, 56, 48, 22), Display.EF_YELLOW)
	_txt(Vector2(90, 72), "TECH", 11, Display.INK_DARK, 48, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(150, 76), "研发科技树   |   AIC SCHEMATIC", 20, Display.INK_SLATE)
	var shards := int(profile_data.get("core_shards", 0))
	var unlocked_n: int = profile_data.get("tech_nodes", []).size()
	var sp_r := Rect2(842, 52, 260, 36)
	canvas.draw_rect(sp_r, Display.CARD)
	canvas.draw_rect(sp_r, Color(Display.EF_YELLOW, 0.55), false, 1.0)
	canvas.draw_rect(Rect2(sp_r.position.x, sp_r.position.y, 3.0, sp_r.size.y), Display.EF_YELLOW)
	_txt(Vector2(sp_r.position.x, sp_r.position.y + 24), "◇ 核心晶体 %d   |   已研 %d / %d" % [shards, unlocked_n, TechTree.NODES.size()], 13, Display.EF_YELLOW, sp_r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var cr := _close_btn()
	var chov := cr.has_point(mp)
	var cr_fg := Display.ef_button(canvas, cr, chov, false, "danger", Display.RED, 5.0)
	_txt(Vector2(cr.position.x, cr.position.y + 23), "关闭 Esc", 12, cr_fg, cr.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	# 左侧三条终末地 AIC 正交科技轨（幽灵大层号 + 严格 90° 正交连线 + 十字锚点 + 单焦点暖黄瞄准框）
	var rects := _all_node_rects()
	for bi in TechTree.BRANCHES.size():
		var br: Dictionary = TechTree.BRANCHES[bi]
		var col: Color = br.color
		var rail_r := Rect2(86, 116 + bi * 172, 738, 158)
		canvas.draw_rect(rail_r, Color("141416") if bi % 2 == 0 else Color("18181A"))
		canvas.draw_line(Vector2(rail_r.position.x, rail_r.position.y), Vector2(rail_r.end.x, rail_r.position.y), Color(1.0, 1.0, 1.0, 0.12), 1.0)
		canvas.draw_rect(Rect2(rail_r.position.x, rail_r.position.y, 3.0, rail_r.size.y), col)
		# 超大低透明度幽灵轨道编号 (01 / 02 / 03)
		_txt(Vector2(rail_r.end.x - 104, rail_r.end.y - 18), "0%d" % (bi + 1), 64, Color(1.0, 1.0, 1.0, 0.045), 92, HORIZONTAL_ALIGNMENT_RIGHT)
		Display.crosshair_mark(canvas, Vector2(rail_r.end.x - 16, rail_r.position.y + 18), 4.5, Color(1.0, 1.0, 1.0, 0.22))
		_txt(Vector2(102, rail_r.position.y + 24), "%s   |   %s" % [br.name, br.sub], 13, Display.INK_SLATE)
		var nodes := TechTree.nodes_for_branch(String(br.id))
		for ti in nodes.size():
			var nd: Dictionary = nodes[ti]
			var dst_r: Rect2 = rects[String(nd.id)]
			var reqs: Array = nd.get("req", [])
			for rq in reqs:
				if rects.has(String(rq)):
					var src_r: Rect2 = rects[String(rq)]
					var a := Vector2(src_r.end.x, src_r.get_center().y)
					var b := Vector2(dst_r.position.x, dst_r.get_center().y)
					var mid_x := (a.x + b.x) * 0.5
					var both_on := TechTree.is_unlocked(profile_data, String(rq))
					var line_col := Display.EF_YELLOW if both_on else Color(1.0, 1.0, 1.0, 0.16)
					var ortho := PackedVector2Array([a, Vector2(mid_x, a.y), Vector2(mid_x, b.y), b])
					canvas.draw_polyline(ortho, line_col, 2.2 if both_on else 1.2, true)
					canvas.draw_rect(Rect2(a.x - 2, a.y - 2, 4, 4), line_col)
					canvas.draw_rect(Rect2(b.x - 2, b.y - 2, 4, 4), line_col)
					if both_on:
						var dot := a.lerp(b, fposmod(elapsed * 1.1 + ti * 0.25, 1.0))
						canvas.draw_rect(Rect2(dot.x - 2.5, dot.y - 2.5, 5.0, 5.0), Display.EF_YELLOW)
			var nid := String(nd.id)
			var done := TechTree.is_unlocked(profile_data, nid)
			var avail: bool = TechTree.can_unlock(profile_data, nid).ok
			var sel := nid == selected_id
			var hov := dst_r.has_point(mp)
			Display.ef_panel(canvas, dst_r, Display.EF_YELLOW if (sel or hov) else (col if done else Color(1.0, 1.0, 1.0, 0.18)), sel or hov, 44.0, Color("252318") if sel else (Color("242427") if hov else (Color("1F1F22") if done else Display.PANEL)), 6.0)
			if sel:
				Display.brackets(canvas, dst_r.grow(3.0), Display.EF_YELLOW, 9.0, 1.8)
			elif done or avail:
				canvas.draw_rect(Rect2(dst_r.position.x, dst_r.position.y, 3.0, dst_r.size.y), Display.EF_YELLOW if done else col)
			var badge_txt := "✓ 已研" if done else ("◇ %d" % int(nd.cost))
			var badge_col := Display.MINT if done else (Display.EF_YELLOW if (avail or sel or hov) else Display.DIM)
			_txt(Vector2(dst_r.position.x + 12, dst_r.position.y + 24), "T%d" % int(nd.tier), 11, Display.EF_YELLOW if (sel or hov) else col)
			_txt(Vector2(dst_r.end.x - 86, dst_r.position.y + 24), badge_txt, 11, badge_col, 76, HORIZONTAL_ALIGNMENT_RIGHT)
			_txt(Vector2(dst_r.position.x + 12, dst_r.position.y + 52), String(nd.name), 15, Display.EF_YELLOW if sel else (Display.INK_SLATE if (done or avail or hov) else Display.DIM))
			_txt(Vector2(dst_r.position.x + 12, dst_r.position.y + 78), String(nd.short), 11, Display.READ_BODY if (sel or done or hov) else Display.DIM, dst_r.size.x - 20)
			var ub := String(nd.get("effects", {}).get("unlock_branch", ""))
			if ub != "" and done:
				var cur_k := String(profile_data.get("skill_branch", {}).get(ub, "a"))
				_txt(Vector2(dst_r.position.x + 12, dst_r.position.y + 98), "当前：%s" % ("B 改型" if cur_k == "b" else "A 标准"), 10, Display.CHAMPAGNE_INK)

	if unlock_flash > 0.0:
		var prog := 1.0 - unlock_flash / 0.65
		canvas.draw_arc(unlock_pos, 24.0 + prog * 96.0, 0, TAU, 36, Color(Display.EF_YELLOW, 1.0 - prog), 3.0)

	# 右侧：终末地中性暗炭详情卡 + 暖黄研发主按钮
	var cur := TechTree.get_node_def(selected_id)
	var bcol := Display.CERULEAN
	for br in TechTree.BRANCHES:
		if String(br.id) == String(cur.get("branch", "")):
			bcol = br.color
	Display.ef_panel(canvas, DETAIL_RECT, bcol, false, 88.0, Display.SURFACE_ELEV)
	if not cur.is_empty():
		var done := TechTree.is_unlocked(profile_data, selected_id)
		var chk := TechTree.can_unlock(profile_data, selected_id)
		canvas.draw_rect(Rect2(866, 136, 98, 22), Display.EF_YELLOW)
		_txt(Vector2(866, 151), "T%d 研发节点" % int(cur.tier), 11, Display.INK_DARK, 98, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(Vector2(866, 196), String(cur.name), 22, Display.INK_SLATE)
		_txt(Vector2(866, 224), String(cur.short), 14, Display.CHAMPAGNE_INK)
		canvas.draw_line(Vector2(866, 242), Vector2(1170, 242), Display.BORDER_STRONG, 1.0)
		canvas.draw_rect(Rect2(866, 240, 5, 5), Display.EF_YELLOW)
		_draw_wrapped(Vector2(864, 270), String(cur.desc), 14, Display.READ_BODY, 312.0, 22.0)

		var status_y := 366.0
		_txt(Vector2(866, status_y), "研发花费：◇ %d 核心晶体" % int(cur.cost), 14, Display.EF_YELLOW)
		var st_txt := "状态：◆ 已完成研发并永久生效" if done else ("状态：可立即研发" if chk.ok else "状态：" + String(chk.reason))
		_txt(Vector2(866, status_y + 28), st_txt, 13, Display.MINT if done else (Display.CERULEAN if chk.ok else Display.RED))

		var ub := String(cur.get("effects", {}).get("unlock_branch", ""))
		if ub != "":
			_txt(Vector2(866, 456), "主动技形态切换（局外随时热切）：", 12, Display.INK_MUTED)
			var cur_k := String(profile_data.get("skill_branch", {}).get(ub, "a"))
			for key in ["a", "b"]:
				var binfo: Dictionary = TechTree.SKILL_BRANCHES[ub][key]
				var br_r := _branch_switch_btn(ub, key)
				var active: bool = cur_k == String(key) and (String(key) == "a" or done)
				var locked: bool = String(key) == "b" and not done
				var bhov := not locked and br_r.has_point(mp)
				if locked:
					canvas.draw_rect(br_r, Display.SURFACE_SUB)
					canvas.draw_rect(br_r, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
				else:
					Display.ef_button(canvas, br_r, bhov, active, "tab", Display.EF_YELLOW, 0.0)
				_txt(Vector2(br_r.position.x + 10, br_r.position.y + 20), ("A 标准" if key == "a" else "B 改型") + (" ✓" if active else ""), 11, Display.INK_DARK if active else (Display.INK_MUTED if locked else (Display.EF_YELLOW if bhov else Display.CHAMPAGNE_INK)))
				_txt(Vector2(br_r.position.x + 10, br_r.position.y + 39), String(binfo.name).split(" · ")[0], 12, Display.INK_DARK if active else (Display.INK_MUTED if locked else Display.INK_SLATE))

		var ubtn := _unlock_btn()
		var uhov := ubtn.has_point(mp)
		var ulabel := "✓  已研发激活" if done else ("◇  消耗 %d 晶体研发" % int(cur.cost) if chk.ok else String(chk.reason))
		if chk.ok:
			Display.solid_cta(canvas, ubtn, uhov, Display.EF_YELLOW)
			_txt(Vector2(ubtn.position.x + (5.0 if uhov else 0.0), ubtn.position.y + 32), ulabel, 15, Display.INK_DARK, ubtn.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			canvas.draw_rect(ubtn, Display.CHAMPAGNE_SOFT if done else Display.SURFACE_SUB)
			canvas.draw_rect(ubtn, Display.EF_YELLOW if done else Color(1.0, 1.0, 1.0, 0.12), false, 1.0)
			_txt(Vector2(ubtn.position.x, ubtn.position.y + 32), ulabel, 14, Display.CHAMPAGNE_INK if done else Display.INK_MUTED, ubtn.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	if toast_timer > 0.0:
		_txt(Vector2(86, 668), toast_text, 13, Display.EF_YELLOW, 738)
