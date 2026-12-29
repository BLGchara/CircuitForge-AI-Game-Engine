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
	canvas.draw_rect(Rect2(0, 0, 1280, 720), Color("030711", 0.91))
	Display.chamfer_box(canvas, PANEL_RECT, Color("070E1B", 0.98), Color(Display.IRIS, 0.65), 16.0, 1.8, Display.IRIS)
	Display.diagonal_bg(canvas, Rect2(PANEL_RECT.position, Vector2(PANEL_RECT.size.x, 62)), 24.0, Color(Display.IRIS, 0.032))

	# 顶部标题与核心晶体余额
	_txt(Vector2(92, 78), "🔬  局外研发科技树", 23, Display.TEXT)
	_txt(Vector2(308, 77), "R&D STAR-MAP  //  永久强化武装、护甲与机师主动技分支", 12, Display.IRIS)
	var shards := int(profile_data.get("core_shards", 0))
	var unlocked_n: int = profile_data.get("tech_nodes", []).size()
	var sp_r := Rect2(842, 52, 260, 36)
	Display.chamfer_box(canvas, sp_r, Color("1A1530"), Color(Display.GOLD, 0.78), 8.0, 1.3)
	_txt(Vector2(sp_r.position.x, sp_r.position.y + 24), "✦ 核心晶体 %d   ｜   已研 %d / %d" % [shards, unlocked_n, TechTree.NODES.size()], 13, Display.GOLD, sp_r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var cr := _close_btn()
	Display.chamfer_box(canvas, cr, Color(Display.RED, 0.25 if cr.has_point(mp) else 0.10), Color(Display.RED, 0.75), 7.0, 1.2)
	_txt(Vector2(cr.position.x, cr.position.y + 23), "关闭 Esc", 12, Display.TEXT, cr.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	# 左侧三条发光研发轨与节点连线
	var rects := _all_node_rects()
	for bi in TechTree.BRANCHES.size():
		var br: Dictionary = TechTree.BRANCHES[bi]
		var col: Color = br.color
		var rail_r := Rect2(86, 116 + bi * 172, 738, 158)
		Display.chamfer_box(canvas, rail_r, Color("0A1322", 0.94), Color(col, 0.30), 10.0, 1.1, col)
		_txt(Vector2(102, rail_r.position.y + 24), "%s   ·   %s" % [br.name, br.sub], 13, col)
		var nodes := TechTree.nodes_for_branch(String(br.id))
		# 节点前置连线（脉冲光点流动）
		for ti in nodes.size():
			var nd: Dictionary = nodes[ti]
			var dst_r: Rect2 = rects[String(nd.id)]
			var reqs: Array = nd.get("req", [])
			for rq in reqs:
				if rects.has(String(rq)):
					var src_r: Rect2 = rects[String(rq)]
					var a := Vector2(src_r.end.x, src_r.get_center().y)
					var b := Vector2(dst_r.position.x, dst_r.get_center().y)
					var both_on := TechTree.is_unlocked(profile_data, String(rq))
					canvas.draw_line(a, b, col if both_on else Color("253548"), 3.0 if both_on else 2.0, true)
					if both_on:
						var dot := a.lerp(b, fposmod(elapsed * 1.1 + ti * 0.25, 1.0))
						canvas.draw_circle(dot, 3.5, Color.WHITE)
			# 绘制节点卡片
			var nid := String(nd.id)
			var done := TechTree.is_unlocked(profile_data, nid)
			var avail: bool = TechTree.can_unlock(profile_data, nid).ok
			var sel := nid == selected_id
			var hov := dst_r.has_point(mp)
			var nfill := Color(col, 0.24 if done else (0.14 if (sel or hov) else 0.04))
			var nbd := Display.GOLD if sel else (col if (done or avail) else Color("2A3A4E"))
			Display.chamfer_box(canvas, dst_r, nfill, nbd, 9.0, 2.0 if sel else (1.5 if done else 1.0))
			var badge_txt := "✓ 已研发" if done else ("✦ %d 晶体" % int(nd.cost))
			var badge_col := Display.MINT if done else (Display.GOLD if avail else Display.DIM)
			_txt(Vector2(dst_r.position.x + 12, dst_r.position.y + 24), "T%d" % int(nd.tier), 11, col)
			_txt(Vector2(dst_r.end.x - 86, dst_r.position.y + 24), badge_txt, 11, badge_col, 76, HORIZONTAL_ALIGNMENT_RIGHT)
			_txt(Vector2(dst_r.position.x + 12, dst_r.position.y + 52), String(nd.name), 15, Display.TEXT if (done or avail or sel) else Display.DIM)
			_txt(Vector2(dst_r.position.x + 12, dst_r.position.y + 78), String(nd.short), 11, col if done else Color("A4B8CC"), dst_r.size.x - 20)
			var ub := String(nd.get("effects", {}).get("unlock_branch", ""))
			if ub != "" and done:
				var cur_k := String(profile_data.get("skill_branch", {}).get(ub, "a"))
				_txt(Vector2(dst_r.position.x + 12, dst_r.position.y + 98), "当前形态：%s" % ("B 改型" if cur_k == "b" else "A 标准"), 10, Display.GOLD)

	if unlock_flash > 0.0:
		var prog := 1.0 - unlock_flash / 0.65
		canvas.draw_arc(unlock_pos, 24.0 + prog * 96.0, 0, TAU, 36, Color(Display.GOLD, 1.0 - prog), 3.4)

	# 右侧节点详情与研发/技能分支切换面板
	var cur := TechTree.get_node_def(selected_id)
	var bcol := Display.IRIS
	for br in TechTree.BRANCHES:
		if String(br.id) == String(cur.get("branch", "")):
			bcol = br.color
	Display.chamfer_box(canvas, DETAIL_RECT, Color("0A1424", 0.96), Color(bcol, 0.55), 12.0, 1.4, bcol)
	if not cur.is_empty():
		var done := TechTree.is_unlocked(profile_data, selected_id)
		var chk := TechTree.can_unlock(profile_data, selected_id)
		Display.pill(canvas, Rect2(866, 136, 98, 24), Color(bcol, 0.20), bcol)
		_txt(Vector2(866, 152), "T%d 研发节点" % int(cur.tier), 12, bcol, 98, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(Vector2(866, 196), String(cur.name), 22, Display.TEXT)
		_txt(Vector2(866, 224), String(cur.short), 14, bcol)
		canvas.draw_line(Vector2(866, 242), Vector2(1170, 242), Display.GRID, 1.0)
		_draw_wrapped(Vector2(866, 270), String(cur.desc), 14, Display.TEXT, 302.0, 22.0)

		var status_y := 366.0
		_txt(Vector2(866, status_y), "研发花费：✦ %d 核心晶体" % int(cur.cost), 14, Display.GOLD)
		var st_txt := "状态：★ 已完成研发并永久生效" if done else ("状态：可立即研发" if chk.ok else "状态：" + String(chk.reason))
		_txt(Vector2(866, status_y + 28), st_txt, 13, Display.MINT if done else (Display.CYAN if chk.ok else Color("FF8A9A")))

		# 机师技能 A/B 形态切换器
		var ub := String(cur.get("effects", {}).get("unlock_branch", ""))
		if ub != "":
			_txt(Vector2(866, 456), "主动技形态切换（局外随时热切）：", 12, Display.IRIS)
			var cur_k := String(profile_data.get("skill_branch", {}).get(ub, "a"))
			for key in ["a", "b"]:
				var binfo: Dictionary = TechTree.SKILL_BRANCHES[ub][key]
				var br_r := _branch_switch_btn(ub, key)
				var active: bool = cur_k == String(key) and (String(key) == "a" or done)
				var locked: bool = String(key) == "b" and not done
				var col := Display.DIM if locked else (Display.GOLD if active else Display.CYAN)
				Display.chamfer_box(canvas, br_r, Color(col, 0.24 if active else 0.08), Color(col, 0.88 if active else 0.36), 7.0, 1.4 if active else 1.0)
				_txt(Vector2(br_r.position.x + 8, br_r.position.y + 20), ("A 标准" if key == "a" else "B 改型") + (" ✓" if active else ""), 11, col)
				_txt(Vector2(br_r.position.x + 8, br_r.position.y + 39), String(binfo.name).split(" · ")[0], 12, Display.TEXT if not locked else Display.DIM)

		# 底部研发按钮
		var ubtn := _unlock_btn()
		var uhov := ubtn.has_point(mp)
		var ucol := Display.MINT if done else (Display.GOLD if chk.ok else Display.DIM)
		var ulabel := "✓  已研发激活" if done else ("✦  消耗 %d 晶体研发" % int(cur.cost) if chk.ok else String(chk.reason))
		Display.chamfer_box(canvas, ubtn, ucol if (chk.ok and uhov) else Color(ucol, 0.24 if (chk.ok or done) else 0.08), ucol, 10.0, 1.6 if chk.ok else 1.1)
		_txt(Vector2(ubtn.position.x, ubtn.position.y + 32), ulabel, 15, Display.BASE if (chk.ok and uhov) else (Display.TEXT if (chk.ok or done) else Display.DIM), ubtn.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	if toast_timer > 0.0:
		_txt(Vector2(86, 668), toast_text, 13, Display.GOLD, 738)
	else:
		_txt(Vector2(86, 668), "每局战斗结算与趣味特殊波次均产出「✦ 核心晶体」，也可在主界面输入 chara 获赠 999 晶体体验全科技树。", 12, Display.DIM)
