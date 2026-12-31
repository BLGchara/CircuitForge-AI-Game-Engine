extends RefCounted
# 战区地图、三大铺屏巨像/敌机、弹幕、HUD 与全量弹窗绘制（无状态委托模块）

const Circuit = preload("res://scripts/circuit.gd")
const Beam = preload("res://scripts/beam.gd")
const Fusion = preload("res://scripts/fusion.gd")
const Pattern = preload("res://scripts/pattern.gd")
const Display = preload("res://scripts/instruments.gd")
const Roster = preload("res://scripts/roster.gd")
const Sfx = preload("res://scripts/sfx.gd")
const NlForge = preload("res://scripts/nl_forge.gd")
const ShopRoom = preload("res://scripts/shop_room.gd")
const Handbook = preload("res://scripts/handbook.gd")
static func _draw_exit_gate(host: Node2D) -> void:
	if host.exit_gate.is_empty():
		return
	var gp: Vector2 = host.exit_gate.p
	var col: Color = host.exit_gate.color
	var near = host.is_near_exit_gate()
	var scale_in = clampf(float(host.exit_gate.spawn_t) / 0.35, 0.25, 1.0)
	var r_outer = float(host.exit_gate.radius) * scale_in
	var r_core = 21.0 * scale_in * (1.0 + 0.06 * sin(host.elapsed * 6.0))
	# 引力透镜外晕 + 交互感知圈
	Display.glow(host, gp, r_outer * 1.9, col)
	if near:
		host.draw_circle(gp, float(host.exit_gate.interact_r), Color(col, 0.06))
		host.draw_arc(gp, float(host.exit_gate.interact_r), 0.0, TAU, 48, Color(col, 0.52), 1.6, true)
	else:
		host.draw_arc(gp, float(host.exit_gate.interact_r), host.elapsed * 0.4, host.elapsed * 0.4 + TAU * 0.85, 36, Color(col, 0.18), 1.2, true)
	# 双层反向旋转吸积盘与吸入引力星尘
	host.draw_arc(gp, r_outer * 1.18, host.elapsed * 2.4, host.elapsed * 2.4 + PI * 1.45, 32, Color(col, 0.72), 2.8, true)
	host.draw_arc(gp, r_outer * 0.88, -host.elapsed * 3.4, -host.elapsed * 3.4 + PI * 1.35, 28, Color(Display.CYAN, 0.78), 2.2, true)
	for k in 8:
		var phase_p = fmod(host.elapsed * 1.3 + float(k) / 8.0, 1.0)
		var ang = host.elapsed * 2.8 + float(k) * TAU / 8.0 + phase_p * 2.4
		var dist = lerpf(r_outer * 1.55, r_core * 0.9, phase_p)
		var pt = gp + Vector2.from_angle(ang) * dist
		host.draw_circle(pt, lerpf(3.2, 1.2, phase_p), Color(col if k % 2 == 0 else Display.CYAN, (1.0 - phase_p) * 0.85))
	# 深邃黑洞视界核心与光子环
	host.draw_circle(gp, r_core + 4.5, Color(col, 0.32))
	host.draw_circle(gp, r_core, Color("03040A", 0.98))
	host.draw_arc(gp, r_core + 1.2, 0.0, TAU, 32, Color("F6F2FF", 0.92), 2.0, true)
	if host.interact_ping_t > 0.0 and host.interact_ping_pos.distance_to(gp) < 20.0:
		var pr = lerpf(r_outer, float(host.exit_gate.interact_r), 1.0 - clampf(host.interact_ping_t / 1.1, 0.0, 1.0))
		host.draw_arc(gp, pr, 0.0, TAU, 36, Color(Display.GOLD, clampf(host.interact_ping_t, 0.0, 1.0)), 2.4, true)
	# 仅走近时在下方浮现极简 [F] 交互提示，远处彻底零文字干扰；外圈配终末地刻度线
	var ir = float(host.exit_gate.interact_r)
	for ti in 8:
		var ang = float(ti) * (TAU / 8.0) + host.elapsed * 0.18
		var v = Vector2.from_angle(ang)
		host.draw_line(gp + v * (ir - 5.0), gp + v * (ir + 3.0), Color(Display.EF_YELLOW if near else col, 0.65 if near else 0.30), 1.4, true)
	if near:
		var sub_w = 94.0
		var sr = Rect2(gp.x - sub_w * 0.5, gp.y + r_outer + 12.0, sub_w, 22.0)
		Display.solid_cta(host, sr, false, Display.EF_YELLOW)
		label(host, Vector2(sr.position.x, sr.position.y + 15.0), "[F] 进入", 11, Display.INK_DARK, sr.size.x)

static func label(host: Node2D, p: Vector2, value: String, size: int, color: Color, w := -1.0) -> void:
	host.draw_string(host.font, p, value, HORIZONTAL_ALIGNMENT_CENTER if w > 0 else HORIZONTAL_ALIGNMENT_LEFT, w, size, color)

static func _draw_static_map_layer(host: Node2D, c: CanvasItem, mid: Vector2) -> void:
	var sector_idx = int(host.theme.code) - 1
	c.draw_rect(host.FIELD, host.theme.floor_a)
	c.draw_texture_rect(Display._ensure_glow_tex(), host.FIELD, false, Color(host.theme.ambient, 0.92))
	_draw_sector_deck_to(host, c, mid)
	Display.contours(c, host.FIELD, 300 + sector_idx * 17, 0.92, false)
	# 巨型低对比环境编号水印 + 右下角清爽战区标识（避开左上状态栏与左下技能条）
	c.draw_string(host.font, mid + Vector2(-584, 218), host.theme.code, HORIZONTAL_ALIGNMENT_LEFT, -1, 206, Color(host.theme.stencil, 0.085))
	var sec_sub = "CRYO BASIN" if host.theme.id == "cryo_basin" else ("OCHRE FOUNDRY" if host.theme.id == "ochre_foundry" else "ASTRAL SANCTUM")
	var right_wall_titan = host.is_boss_wave(host.wave) and host.last_boss_id in ["hive_sovereign", "chrono_monolith"]
	var sec_x = (host.FIELD.end.x - 418.0) if right_wall_titan else (host.FIELD.end.x - 246.0)
	c.draw_string(host.font, Vector2(sec_x, host.FIELD.end.y - 36), "SEC-%s  //  %s" % [host.theme.code, sec_sub], HORIZONTAL_ALIGNMENT_RIGHT, 224, 12, Color(host.theme.stencil, 0.46))
	if not host.terrain_name.is_empty() and not host.tutorial_mode:
		_draw_terrain_landmarks_to(host, c, mid)
	if not host.special_stage.is_empty():
		_draw_special_stage_floor_to(host, c, mid)
	c.draw_rect(host.FIELD, Color(host.theme.wall_edge, 0.48), false, 1.6)
	Display.brackets(c, host.FIELD, host.theme.wall_edge, 14.0, 2.0)

static func _static_map_cache_key(host: Node2D, dpi := 1.0) -> String:
	var right_wall_titan = host.is_boss_wave(host.wave) and host.last_boss_id in ["hive_sovereign", "chrono_monolith"]
	return "%s|%s|%d|%s|%s|%s|%s|%d|%d" % [
		String(host.theme.id), String(host.theme.code), int(host.terrain_id), host.terrain_name,
		"1" if host.tutorial_mode else "0", "1" if right_wall_titan else "0",
		String(host.special_stage.get("id", "")), host.obstacles.hash(),
		roundi(clampf(dpi, 1.0, 2.0) * 100.0)
	]

static func draw_scifi_map(host: Node2D, shake_off := Vector2.ZERO) -> void:
	var mid = host.FIELD.get_center()
	if host._cover_layout != host.obstacles:
		_rebuild_cover_meshes(host)
	var use_cache := DisplayServer.get_name() != "headless" and host.is_inside_tree()
	if use_cache:
		var root_vp := host.get_viewport()
		var vp_scale := 1.0
		if root_vp != null:
			vp_scale = clampf(snappedf(root_vp.get_final_transform().get_scale().x, 0.25), 1.0, 2.0)
		var cache_key := _static_map_cache_key(host, vp_scale)
		var target_sz := Vector2i(maxi(1, roundi(host.FIELD.size.x * vp_scale)), maxi(1, roundi(host.FIELD.size.y * vp_scale)))
		if not is_instance_valid(host._map_vp):
			var vp := SubViewport.new()
			vp.size = target_sz
			vp.transparent_bg = false
			vp.disable_3d = true
			vp.gui_disable_input = true
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			var canvas := Node2D.new()
			vp.add_child(canvas)
			host.add_child(vp)
			host._map_vp = vp
			host._map_canvas = canvas
			canvas.draw.connect(func():
				if is_instance_valid(host) and is_instance_valid(vp):
					var sx := float(vp.size.x) / maxf(1.0, host.FIELD.size.x)
					var sy := float(vp.size.y) / maxf(1.0, host.FIELD.size.y)
					canvas.draw_set_transform(Vector2(-host.FIELD.position.x * sx, -host.FIELD.position.y * sy), 0.0, Vector2(sx, sy))
					_draw_static_map_layer(host, canvas, host.FIELD.get_center())
			)
		if host._map_cache_key != cache_key:
			if host._map_vp.size != target_sz:
				host._map_vp.size = target_sz
			host._map_cache_key = cache_key
			host._map_cache_frames = 0
			host._map_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			host._map_canvas.queue_redraw()
		if host._map_cache_frames >= 2:
			host.draw_texture_rect(host._map_vp.get_texture(), host.FIELD, false)
		else:
			host._map_cache_frames += 1
			_draw_static_map_layer(host, host, mid)
	else:
		_draw_static_map_layer(host, host, mid)
	_draw_sector_motifs(host, mid)
	if host.is_boss_wave(host.wave) and host.last_boss_id in ["hive_sovereign", "starfall_seraph", "chrono_monolith"]:
		_draw_titan_stage_floor(host, mid, host.last_boss_id)
	if host.high_fx:
		for m in host.motes:
			host.draw_circle(m.p, m.r, Color(host.theme.conduit, 0.24))
	_draw_cover(host)
	_draw_obstacle_hits(host)
	# 45° 光学反射镜柱（俯视风格化装甲反射晶阵）
	for m in host.mirrors:
		Roster.draw_mirror(host, m.a, m.b, host.elapsed, false, shake_off)

static func _draw_sector_deck(host: Node2D, mid: Vector2) -> void:
	_draw_sector_deck_to(host, host, mid)

static func _draw_sector_deck_to(host: Node2D, c: CanvasItem, mid: Vector2) -> void:
	match host.theme.id:
		"cryo_basin":
			# 错层冰川观测台地：锐角冷青切面阶地，视觉轻盈通透
			for side in [-1, 1]:
				var s = float(side)
				var shelf = PackedVector2Array([
					mid + Vector2(-594, -284) * s, mid + Vector2(-148, -284) * s,
					mid + Vector2(-72, -208) * s, mid + Vector2(-248, -32) * s,
					mid + Vector2(-438, -32) * s, mid + Vector2(-516, 46) * s,
					mid + Vector2(-594, 46) * s
				])
				c.draw_colored_polygon(shelf, Color(host.theme.floor_b, 0.92))
				var shelf_l = shelf.duplicate(); shelf_l.append(shelf[0])
				c.draw_polyline(shelf_l, Color(host.theme.plate_line, 0.88), 1.2)
				var terrace = PackedVector2Array([
					mid + Vector2(-594, 96) * s, mid + Vector2(-462, 96) * s,
					mid + Vector2(-334, 224) * s, mid + Vector2(-108, 224) * s,
					mid + Vector2(-46, 284) * s, mid + Vector2(-594, 284) * s
				])
				c.draw_colored_polygon(terrace, Color(host.theme.accent_soft, 0.30))
				var ter_l = terrace.duplicate(); ter_l.append(terrace[0])
				c.draw_polyline(ter_l, Color(host.theme.plate_line, 0.78), 1.0)
				for pt in [shelf[2], shelf[4], terrace[2]]:
					Display.crosshair_mark(c, pt, 5.0, Color(host.theme.stencil, 0.42))
		"ochre_foundry":
			# 重装工业熔炉双通道厂坪：粗犷矩形卸货区 + 中央脊梁压痕 + 温暖炉火余辉
			var spine = Rect2(mid.x - 588, mid.y - 48, 1176, 96)
			c.draw_rect(spine, Color(host.theme.floor_b, 0.90))
			c.draw_line(Vector2(spine.position.x, spine.position.y), Vector2(spine.end.x, spine.position.y), Color(host.theme.plate_line, 0.92), 1.4)
			c.draw_line(Vector2(spine.position.x, spine.end.y), Vector2(spine.end.x, spine.end.y), Color(host.theme.plate_line, 0.92), 1.4)
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					var bay = Rect2(mid + Vector2(sx * 246 - 178, sy * 176 - 86), Vector2(356, 172))
					c.draw_rect(bay, Color(host.theme.floor_b, 0.72))
					c.draw_rect(bay, Color(host.theme.plate_line, 0.82), false, 1.2)
					c.draw_rect(Rect2(bay.position.x, bay.position.y if sy < 0 else bay.end.y - 4.0, bay.size.x, 4.0), Color(host.theme.conduit, 0.24))
					Display.crosshair_mark(c, bay.get_center(), 6.0, Color(host.theme.stencil, 0.34))
			# 熔炉中心微暖底光
			c.draw_texture_rect(Display._ensure_glow_tex(), Rect2(mid - Vector2(320, 210), Vector2(640, 420)), false, Color(host.theme.conduit, 0.14))
		"astral_sanctum":
			# 仪式感八角星穹圣坛：中央双层阶梯八角台地 + 东西仪轨长廊
			for rad_i in [[348.0, 248.0, Color(host.theme.floor_b, 0.88), 0.92], [238.0, 170.0, Color(host.theme.accent_soft, 0.36), 0.78]]:
				var oct = PackedVector2Array()
				for k in 8:
					var a = PI * 0.125 + float(k) * PI * 0.25
					oct.append(mid + Vector2(cos(a) * float(rad_i[0]), sin(a) * float(rad_i[1])))
				c.draw_colored_polygon(oct, rad_i[2])
				var oct_l = oct.duplicate(); oct_l.append(oct[0])
				c.draw_polyline(oct_l, Color(host.theme.plate_line, float(rad_i[3])), 1.3, true)
			for side in [-1, 1]:
				var alcove = PackedVector2Array([
					mid + Vector2(592 * side, -162), mid + Vector2(416 * side, -162),
					mid + Vector2(376 * side, -110), mid + Vector2(376 * side, 110),
					mid + Vector2(416 * side, 162), mid + Vector2(592 * side, 162)
				])
				c.draw_colored_polygon(alcove, Color(host.theme.floor_b, 0.78))
				var al_l = alcove.duplicate(); al_l.append(alcove[0])
				c.draw_polyline(al_l, Color(host.theme.plate_line, 0.82), 1.1)
				Display.diamond(c, mid + Vector2(486 * side, 0), 9.0, Color(host.theme.wall_trim, 0.38), false)

static func _draw_sector_motifs(host: Node2D, mid: Vector2) -> void:
	var ink = Color(host.theme.stencil, 0.30)
	var lines = PackedVector2Array()
	match host.theme.id:
		"cryo_basin":
			for side in [-1, 1]:
				var start = mid + Vector2(-520, 278) * float(side)
				var run = Vector2(226, -556) * float(side)
				var axis = run.normalized()
				var normal = axis.orthogonal()
				host.draw_line(start, start + run, Color(host.theme.shadow, 0.24), 20.0)
				host.draw_line(start, start + run, Color(host.theme.accent_soft, 0.34), 14.0)
				for off in [-10, 10]:
					host.draw_line(start + normal * off, start + run + normal * off, Color(host.theme.conduit, 0.34), 1.2)
				for i in 7:
					var p = start + run * (0.02 + 0.96 * fposmod(i + host.elapsed * 0.21, 7.0) / 7.0)
					var wing = p - axis * 6.5
					lines.append_array(PackedVector2Array([wing - normal * 6.5, p, p, wing + normal * 6.5]))
				for i in range(-28, 29):
					var tick = mid + Vector2(i * 20, side * 307)
					lines.append(tick)
					lines.append(tick - Vector2(0, side * (13 if i % 5 == 0 else 5)))
			host.draw_multiline(lines, Color(host.theme.conduit, 0.38), 1.3)
			host.draw_arc(mid, 130, 0, TAU, 80, Color(host.theme.stencil, 0.22), 1.1, true)
			for q in 4:
				var a = q * PI * 0.5
				host.draw_arc(mid, 138, a - 0.30, a + 0.30, 14, ink, 1.8, true)
				host.draw_line(mid + Vector2.from_angle(a) * 118, mid + Vector2.from_angle(a) * 150, ink, 1.2)
		"ochre_foundry":
			for side in [-1, 1]:
				# 纯平低对比厂坪热流导向轨线（严禁黑框/亮壁色，彻底杜绝误判为实心墙体）
				var lane_x = mid.x + float(side) * 476.0
				host.draw_line(Vector2(lane_x, mid.y - 118.0), Vector2(lane_x, mid.y + 118.0), Color(host.theme.plate_line, 0.42), 1.2)
				host.draw_line(Vector2(lane_x + float(side) * 10.0, mid.y - 104.0), Vector2(lane_x + float(side) * 10.0, mid.y + 104.0), Color(host.theme.conduit, 0.20), 1.0)
				for y_t in range(-96, 100, 32):
					var tp = Vector2(lane_x, mid.y + float(y_t))
					host.draw_line(tp - Vector2(6.0, 0.0), tp + Vector2(6.0, 0.0), Color(host.theme.plate_line, 0.36), 1.0)
				var joint = mid + Vector2(0, 234 * side)
				host.draw_line(joint - Vector2(564, 0), joint + Vector2(564, 0), Color(host.theme.shadow, 0.36), 2.5)
				host.draw_line(joint - Vector2(564, 2), joint + Vector2(564, -2), Color(host.theme.plate_line, 0.55), 1.0)
				for i in range(-11, 12):
					var tip = mid + Vector2(i * 44, 288 * side)
					lines.append_array(PackedVector2Array([tip + Vector2(-14, side * 12), tip, tip, tip + Vector2(14, side * 12)]))
			host.draw_multiline(lines, Color(host.theme.hazard, 0.30), 4.0)
		"astral_sanctum":
			if host._astrolabe_orbits.is_empty():
				for tilt in [-0.35, 0.35]:
					var orbit = PackedVector2Array()
					for i in 97:
						var pt = Vector2.from_angle(i * TAU / 96.0) * Vector2(522, 192)
						orbit.append(mid + pt.rotated(tilt))
					host._astrolabe_orbits.append(orbit)
			for orbit in host._astrolabe_orbits:
				host.draw_polyline(orbit, Color(host.theme.wall_trim, 0.30), 1.4, true)
			for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var dist = 282.0 if dir.x == 0 else 566.0
				host.draw_line(mid + dir * 34, mid + dir * dist, ink, 1.2)
				for r in [dist - 20, 164]:
					Display.diamond(host, mid + dir * r, 7, Color(host.theme.wall_trim, 0.48), false)
			if host.is_boss_wave(host.wave):
				var pulse = 0.5 + 0.5 * sin(host.elapsed * 2.6)
				host.draw_arc(mid, 180 + 6 * pulse, 0, TAU, 88, Color(host.theme.conduit, 0.14 + 0.10 * pulse), 5.0, true)
				host.draw_arc(mid, 174, 0, TAU, 88, Color(host.theme.wall_trim, 0.32), 1.2, true)

static func _draw_terrain_landmarks(host: Node2D, mid: Vector2) -> void:
	_draw_terrain_landmarks_to(host, host, mid)

static func _draw_terrain_landmarks_to(host: Node2D, c: CanvasItem, mid: Vector2) -> void:
	var ink = Color(host.theme.stencil, 0.28)
	var accent = Color(host.theme.conduit, 0.34)
	var lines = PackedVector2Array()
	match host.terrain_id:
		0: # 双翼掩体堡
			for side in [-1, 1]:
				var lane = Rect2(mid + Vector2(-376, 112 * side - 23), Vector2(752, 46))
				c.draw_rect(lane, Color(host.theme.accent_soft, 0.25))
				c.draw_rect(lane, ink, false, 1.0)
				Display.brackets(c, lane, accent, 14, 2.0)
			Display.crosshair_mark(c, mid, 42, accent)
			Display.brackets(c, Rect2(mid - Vector2(18, 18), Vector2(36, 36)), ink, 7, 1.0)
		1: # 十字断墙街区
			for side in [-1, 1]:
				for gap in [51, 60]:
					var dx = Vector2(gap * side, 0)
					var dy = Vector2(0, gap * side)
					lines.append_array(PackedVector2Array([mid + dx - Vector2(0, 273), mid + dx + Vector2(0, 273),
						mid + dy - Vector2(524, 0), mid + dy + Vector2(524, 0)]))
			Display.brackets(c, Rect2(mid - Vector2(80, 80), Vector2(160, 160)), accent, 20, 2.2)
		2: # 斜向棱镜走廊，导轨与四级错位墙平行
			var slope = Vector2(520, 520 * 62.0 / 160.0)
			for side in [-1, 1]:
				var center = mid + Vector2(0, side * 24)
				c.draw_line(center - slope, center + slope, ink, 1.4, true)
				for i in range(-3, 4):
					var p = center + slope * (i * 0.25)
					lines.append(p)
					lines.append(p + Vector2(-3, 8) * side)
		3: # 双核环形岛
			for side in [-1, 1]:
				var center = mid + Vector2(210 * side, 0)
				c.draw_arc(center, 104, 0, TAU, 64, accent, 1.8, true)
				for q in 4:
					var a = q * PI / 2
					c.draw_arc(center, 116, a - 0.58, a + 0.58, 16, ink, 3.0, true)
		4: # 残垣散柱阵
			var centers = PackedVector2Array()
			for ob in host.obstacles:
				centers.append(ob.get_center())
				Display.brackets(c, ob.grow(11), accent, 10, 1.5)
			for i in range(1, centers.size()):
				lines.append(centers[i - 1])
				lines.append(centers[i])
				if i >= 2:
					lines.append(centers[i - 2])
					lines.append(centers[i])
		5: # 太极旋臂阵
			for side in [-1, 1]:
				var shift = Vector2(38 * side, 0)
				var start = 0.0 if side > 0 else PI
				c.draw_arc(mid + shift, 152, start, start + PI, 54, accent, 1.6, true)
				c.draw_arc(mid - shift, 228, start + PI, start + TAU, 68, ink, 1.6, true)
		6: # 断层的施工槽沿 Z / T / L 整体轮廓外扩
			for block in host._cover_shapes:
				c.draw_polyline(block.bay, ink, 6.0, true)
				c.draw_polyline(block.bay, Color(host.theme.shadow, 0.26), 3.0)
		7: # 回字核心井
			var well = PackedVector2Array()
			for i in 8:
				well.append(mid + Vector2.from_angle(PI / 8 + i * PI / 4) * 76)
			c.draw_colored_polygon(well, Color(host.theme.shadow, 0.26))
			well.append(well[0])
			c.draw_polyline(well, ink, 2.0, true)
			for x in range(-60, 61, 10):
				var h = minf(66, 96 - absf(x))
				lines.append(mid + Vector2(x, -h))
				lines.append(mid + Vector2(x, h))
			c.draw_arc(mid, 86, 0, TAU, 64, Color(host.theme.hazard, 0.24), 2.0, true)
		8: # 琴键韵律阵
			for i in 6:
				var x = mid.x - 340 + 136 * i
				var side = 1 if i % 2 else -1
				var key = Rect2(x - 29, mid.y - 211 + 43 * side, 58, 422)
				c.draw_rect(key, Color(host.theme.accent_soft, 0.26))
				c.draw_rect(key, ink, false, 1.0)
				for n in 3:
					var y = mid.y - side * (150 - 8 * n)
					lines.append(Vector2(x - 19, y))
					lines.append(Vector2(x + 19, y))
		9: # 星门菱阵
			var dx = Vector2(340, 0)
			var dy = Vector2(0, 210)
			c.draw_polyline(PackedVector2Array([mid + dx, mid + dy, mid - dx, mid - dy, mid + dx]), ink, 1.6, true)
			c.draw_rect(Rect2(mid - Vector2(170, 105), Vector2(340, 210)), ink, false, 1.6)
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					lines.append(mid)
					lines.append(mid + Vector2(sx * 170, sy * 105))
			Display.diamond(c, mid, 38, accent, false)
	if not lines.is_empty():
		c.draw_multiline(lines, ink, 1.0)

static func _draw_titan_stage_floor(host: Node2D, mid: Vector2, bid: String) -> void:
	match bid:
		"hive_sovereign":
			# 登舰甲板对接线 + 右侧巨舰警戒导轨 + 双机库起飞箭头走廊
			var dock_x = host.FIELD.end.x - 156.0
			host.draw_line(Vector2(dock_x, host.FIELD.position.y + 22.0), Vector2(dock_x, host.FIELD.end.y - 22.0), Color(Display.GOLD, 0.34), 1.6)
			host.draw_line(Vector2(dock_x - 10.0, host.FIELD.position.y + 34.0), Vector2(dock_x - 10.0, host.FIELD.end.y - 34.0), Color(Display.GOLD, 0.16), 1.0)
			Display.stripe_band(host, Rect2(dock_x + 2.0, host.FIELD.position.y + 26.0, 12.0, host.FIELD.size.y - 52.0), Color(Display.EF_YELLOW, 0.16), 14.0)
			for side_h in [-1, 1]:
				var lane_y = mid.y + float(side_h) * 175.0
				host.draw_rect(Rect2(host.FIELD.position.x + 76.0, lane_y - 24.0, dock_x - host.FIELD.position.x - 94.0, 48.0), Color(Display.GOLD, 0.045))
				host.draw_line(Vector2(host.FIELD.position.x + 76.0, lane_y - 24.0), Vector2(dock_x - 18.0, lane_y - 24.0), Color(Display.GOLD, 0.16), 1.0)
				host.draw_line(Vector2(host.FIELD.position.x + 76.0, lane_y + 24.0), Vector2(dock_x - 18.0, lane_y + 24.0), Color(Display.GOLD, 0.16), 1.0)
				for ci in 5:
					var cx = dock_x - 42.0 - fposmod(float(ci) * 116.0 + host.elapsed * 42.0, 560.0)
					if cx > host.FIELD.position.x + 96.0:
						host.draw_polyline(PackedVector2Array([Vector2(cx + 10.0, lane_y - 10.0), Vector2(cx, lane_y), Vector2(cx + 10.0, lane_y + 10.0)]), Color(Display.GOLD, 0.24), 1.5, true)
		"starfall_seraph":
			# 星穹观星廊：纵版弹幕圣域拱环 + 6 轨微光星瀑纵向引导线
			var apex = Vector2(mid.x, host.FIELD.position.y + 92.0)
			for rr in [210.0, 355.0, 505.0]:
				host.draw_arc(apex, float(rr), 0.14, PI - 0.14, 64, Color(Display.IRIS, 0.14 if float(rr) < 300.0 else 0.09), 1.4, true)
			for ox in [-360.0, -245.0, -130.0, 130.0, 245.0, 360.0]:
				var gx = mid.x + float(ox)
				host.draw_line(Vector2(gx, host.FIELD.position.y + 158.0), Vector2(gx, host.FIELD.end.y - 34.0), Color(Display.IRIS, 0.085), 1.0)
				Display.diamond(host, Vector2(gx, host.FIELD.end.y - 44.0), 4.5, Color(Display.GOLD, 0.22), false)
			# 底部机师圣域起跑刻度
			host.draw_arc(Vector2(mid.x, host.FIELD.end.y - 100.0), 44.0, 0.0, TAU, 36, Color(Display.GOLD, 0.18), 1.2, true)
		"chrono_monolith":
			# 日晷回廊：以右侧方碑星盘为圆心的巨幅半圆天文地坪刻度
			var dial_c = Vector2(host.FIELD.end.x - 104.0, mid.y)
			for rr in [248.0, 396.0, 552.0]:
				var a_span = 0.92 if float(rr) < 300.0 else 1.20
				host.draw_arc(dial_c, float(rr), PI - a_span, PI + a_span, 56, Color(Display.CYAN, 0.15 if float(rr) < 300.0 else 0.09), 1.3, true)
			for hk in range(-4, 5):
				var ha = PI + float(hk) * 0.25
				var p0 = dial_c + Vector2.from_angle(ha) * 190.0
				var p1 = dial_c + Vector2.from_angle(ha) * 545.0
				p1 = p1.clamp(host.FIELD.position + Vector2(24.0, 24.0), host.FIELD.end - Vector2(24.0, 24.0))
				host.draw_line(p0, p1, Color(Display.CYAN, 0.10), 1.0)
				Display.diamond(host, p0, 4.0, Color(Display.EF_YELLOW, 0.22), false)

static func _draw_special_stage_floor(host: Node2D, mid: Vector2) -> void:
	_draw_special_stage_floor_to(host, host, mid)

static func _draw_special_stage_floor_to(host: Node2D, c: CanvasItem, mid: Vector2) -> void:
	var ink = Color(host.theme.stencil, 0.24)
	var accent = Color(host.special_stage.get("color", host.theme.conduit), 0.19)
	for side in [-1, 1]:
		var p = mid + Vector2(side * 549, 0)
		match host.special_stage.id:
			"mirror_labyrinth":
				for offset in [-12, 0, 12]:
					var top = p + Vector2(offset, -58)
					c.draw_polyline(PackedVector2Array([top, p + Vector2(offset - side * 25, 0), top + Vector2(0, 116)]), accent, 2.0, true)
			"powder_keg", "blast_workshop":
				var box = Rect2(p - Vector2(24, 47), Vector2(48, 94))
				Display.stripe_band(c, box, accent, 9)
				Display.brackets(c, box.grow(5), ink, 11, 2.0)
			"bounty_blitz", "bounty_hunt":
				c.draw_arc(p, 27, 0, TAU, 32, accent, 2.0, true)
				Display.crosshair_mark(c, p, 36, ink)
				Display.diamond(c, p, 13, accent, false)
			"laser_grid":
				for n in range(-2, 3):
					c.draw_line(p + Vector2(-25, n * 14), p + Vector2(25, n * 14), accent, 1.6)
					c.draw_line(p + Vector2(n * 11, -32), p + Vector2(n * 11, 32), ink)
			"overclock_arena":
				for n in range(-3, 4):
					var half = Vector2(24 - 4 * absi(n), 0)
					var cc = p + Vector2(0, n * 12)
					c.draw_line(cc - half, cc + half, accent, 6.0)
			"swarm_tide":
				for d in [Vector2(0, -24), Vector2(-14, 0), Vector2(14, 0), Vector2(0, 24)]:
					c.draw_arc(p + d, 14, PI / 6, TAU + PI / 6, 7, ink, 1.4, true)
			"elite_frenzy":
				for n in range(-1, 2):
					var tip = p + Vector2(0, n * 16 - 7)
					c.draw_polyline(PackedVector2Array([tip + Vector2(-23, 14), tip, tip + Vector2(23, 14)]), accent, 5.0, true)
			"hyper_rush":
				for n in range(-2, 3):
					var cc = p + Vector2(0, 30 * n)
					c.draw_line(cc + Vector2(-18, 24), cc + Vector2(18, -24), accent, 3.0, true)
			"titan_phalanx":
				for n in range(-1, 2):
					var cc = p + Vector2(0, 47 * n)
					c.draw_polyline(PackedVector2Array([cc + Vector2(19, -18), cc + Vector2(19, 8), cc + Vector2(0, 18),
						cc + Vector2(-19, 8), cc + Vector2(-19, -18), cc + Vector2(19, -18)]), ink, 2.5, true)

static func _offset_outline(host: Node2D, poly: PackedVector2Array, distance: float) -> PackedVector2Array:
	var rings = Geometry2D.offset_polygon(poly, distance, Geometry2D.JOIN_MITER)
	if rings.is_empty():
		return PackedVector2Array()
	var ring: PackedVector2Array = rings[0]
	ring.append(ring[0])
	return ring

static func _rebuild_cover_meshes(host: Node2D) -> void:
	host._cover_layout = host.obstacles.duplicate()
	host._cover_shapes.clear()
	host._cover_by_index.clear()
	host._cover_by_index.resize(host.obstacles.size())
	host._cover_face_marks.clear()
	var outlines: Array[PackedVector2Array] = []
	for ob in host.obstacles:
		var r: Rect2 = ob
		# 仅吸附投影有重叠的邻边，保留 T / Z 型接缝两端外露的部分。
		for other in host.obstacles:
			var b: Rect2 = other
			if absf(r.end.x - b.position.x) < 2.5 and r.position.y < b.end.y and r.end.y > b.position.y:
				r.end.x = b.position.x
			if absf(r.end.y - b.position.y) < 2.5 and r.position.x < b.end.x and r.end.x > b.position.x:
				r.end.y = b.position.y
		var poly = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		for i in range(outlines.size() - 1, -1, -1):
			var union = Geometry2D.merge_polygons(poly, outlines[i])
			if union.size() == 1:
				poly = union[0]
				outlines.remove_at(i)
		outlines.append(poly)
	for base in outlines:
		if Geometry2D.is_polygon_clockwise(base):
			base.reverse()
		# 在屏幕坐标中，向左的横边为迎光台面下沿，抬升后露出 8px 前壁。
		var roof = base.duplicate()
		var lip = PackedVector2Array()
		for i in base.size():
			var j = (i + 1) % base.size()
			if base[i].x > base[j].x:
				roof[i].y = base[i].y - host.COVER_FACE
				roof[j].y = base[j].y - host.COVER_FACE
				var mark = minf(9.0, (base[i].x - base[j].x) * 0.18)
				var left = base[j] + Vector2(4, -4)
				var right = base[i] + Vector2(-4, -4)
				host._cover_face_marks.append_array(PackedVector2Array([left, left + Vector2(mark, 0), right, right - Vector2(mark, 0)]))
			elif base[i].x < base[j].x:
				lip.append(base[i] + Vector2(0, 2))
				lip.append(base[j] + Vector2(0, 2))
		var roof_fill = roof.duplicate()
		var crown_rings = Geometry2D.offset_polygon(roof_fill, -4.0, Geometry2D.JOIN_MITER)
		var crown_fill: PackedVector2Array = crown_rings[0] if not crown_rings.is_empty() else PackedVector2Array()
		var frame = _offset_outline(host, roof_fill, -8.0)
		var bay = _offset_outline(host, base, 16.0)
		base.append(base[0])
		roof.append(roof[0])
		host._cover_shapes.append({"base": base, "roof": roof, "roof_fill": roof_fill, "lip": lip, "crown_fill": crown_fill, "frame": frame, "bay": bay})
		for oi in host.obstacles.size():
			if Geometry2D.is_point_in_polygon(host.obstacles[oi].get_center(), base):
				host._cover_by_index[oi] = host._cover_shapes[-1]

static func _draw_cover(host: Node2D) -> void:
	# 所有投影先落地，避免后一块的阴影覆盖前一块的屋顶。
	for r in host.obstacles:
		host.draw_rect(Rect2(r.position + Vector2(7, 10), r.size), Color(host.theme.shadow, 0.60))
	for r in host.obstacles:
		host.draw_rect(r, host.theme.wall_side)
	if not host._cover_face_marks.is_empty():
		host.draw_multiline(host._cover_face_marks, Color(host.theme.wall_trim, 0.44), 1.5)
	for block in host._cover_shapes:
		host.draw_colored_polygon(block.roof_fill, host.theme.wall_fill)
		if not block.crown_fill.is_empty():
			host.draw_colored_polygon(block.crown_fill, host.theme.wall_top)
		host.draw_polyline(block.roof, Color(host.theme.wall_edge, 0.86), 1.5, true)
		match host.theme.id:
			"cryo_basin":
				host.draw_multiline(block.lip, Color(host.theme.wall_edge, 0.72), 2.2)
			"ochre_foundry":
				host.draw_multiline(block.lip, Color(host.theme.conduit, 0.82), 2.2)
			"astral_sanctum":
				if not block.frame.is_empty():
					host.draw_polyline(block.frame, Color(host.theme.wall_trim, 0.66), 1.3, true)
	# 构件内的细节保留拼装节奏，只有整体外轮廓发亮。
	for r in host.obstacles:
		var panel = Rect2(r.position + Vector2(8, 8), r.size - Vector2(16, 16 + host.COVER_FACE))
		if not panel.has_area():
			continue
		var c = panel.get_center()
		match host.theme.id:
			"cryo_basin":
				var louvers = PackedVector2Array()
				var horizontal = panel.size.x >= panel.size.y
				var axis = Vector2.RIGHT if horizontal else Vector2.DOWN
				var span = maxf(panel.size.x, panel.size.y)
				var across = minf(panel.size.x, panel.size.y)
				var n = clampi(int(across / 10.0), 1, 5)
				for i in n:
					var offset = (float(i + 1) / (n + 1) - 0.5) * across
					var p = c + axis.orthogonal() * offset
					louvers.append(p - axis * span * 0.44)
					louvers.append(p + axis * span * 0.44)
				host.draw_multiline(louvers, Color(host.theme.shadow, 0.42), 2.4)
				host.draw_multiline(louvers, Color(host.theme.wall_edge, 0.34), 1.0)
			"ochre_foundry":
				Display.stripe_band(host, panel, Color(host.theme.wall_trim, 0.28), 10.0)
				for sx in [-1, 1]:
					for sy in [-1, 1]:
						host.draw_circle(c + panel.size * Vector2(sx, sy) * 0.5, 1.9, Color(host.theme.hazard, 0.75))
			"astral_sanctum":
				var radius = minf(11.0, minf(panel.size.x, panel.size.y) * 0.38)
				Display.diamond(host, c, radius, host.theme.wall_trim, false)
				Display.diamond(host, c, radius * 0.42, host.theme.wall_edge)

static func _draw_obstacle_hits(host: Node2D) -> void:
	for h in host.obstacle_hits:
		if h.ob < 0 or h.ob >= host._cover_by_index.size():
			continue
		var p: Vector2 = h.p
		var col: Color = h.col
		var fade = clampf(float(h.life) / float(h.max_life), 0.0, 1.0)
		var block = host._cover_by_index[h.ob]
		# 将真实着弹点映射到外轮廓的同一段屋檐，在转角处裁短闪光。
		if not block.is_empty():
			var base: PackedVector2Array = block.base
			var roof: PackedVector2Array = block.roof
			var best = INF
			var edge = 0
			for i in range(base.size() - 1):
				var d = p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, base[i], base[i + 1]))
				if d < best:
					edge = i
					best = d
			var a = roof[edge]
			var b = roof[edge + 1]
			var center = Geometry2D.get_closest_point_to_segment(p, a, b)
			var delta = a.direction_to(b) * (12.0 + 14.0 * fade)
			var start = Geometry2D.get_closest_point_to_segment(center - delta, a, b)
			var end = Geometry2D.get_closest_point_to_segment(center + delta, a, b)
			host.draw_line(start, end, Color(col, 0.30 * fade), 6.0)
			host.draw_line(start, end, Color(col.lightened(0.45), fade), 2.0)
		# 细长的白热火星与圆形敌弹保持不同的轮廓。
		var back = Vector2.UP if h.dir.is_zero_approx() else -Vector2(h.dir).normalized()
		var wing = back.orthogonal() * (5.0 * fade)
		Display.glow(host, p, 10.0 * fade, Color(col, fade))
		host.draw_line(p - wing, p + wing, Color(col.lightened(0.55), fade), 2.0, true)
		host.draw_line(p - back * 2, p + back * (12 * fade), Color(1, 1, 1, fade), 1.6, true)

static func enemy_telegraph_end(host: Node2D, origin: Vector2, dir: Vector2, max_dist: float) -> Vector2:
	return host.raycast_arena(origin, dir, max_dist)

static func _draw_enemy_telegraph(host: Node2D, origin: Vector2, dir: Vector2, reach: float, boss: bool) -> void:
	var tip = enemy_telegraph_end(host, origin, dir, reach)
	var a = 0.35 + 0.45 * absf(sin(host.elapsed * (24.0 if boss else 26.0)))
	host.draw_line(origin, tip, Color(Display.IRIS if boss else Display.RED, a * 0.35), 7.0 if boss else 5.0, true)
	host.draw_line(origin, tip, Color(Display.RED, a), 2.0 if boss else 1.6, true)
	if origin.distance_to(tip) < reach - 0.01:
		Display.glow(host, tip, 8.0, Color("FF163E", a))
		host.draw_circle(tip, 2.6, Color("FF3251"))
		host.draw_circle(tip, 1.2, Color("FFE5EA"))

static func _draw_titan_colossus(host: Node2D, e: Dictionary, flash: bool) -> void:
	var bid = String(e.get("boss_id", ""))
	var p = Vector2(e.p)
	var hr = host._titan_hull_rect(e)
	if hr.size.x <= 0.0:
		return
	var mid = host.FIELD.get_center()
	var ph2 = bool(e.get("phase2", false))
	var is_broken = float(e.get("break_t", 0.0)) > 0.0
	var pulse = 0.5 + 0.5 * sin(host.elapsed * (12.0 if is_broken else (5.2 if ph2 else 2.8)))
	var hot_fire = (not is_broken) and float(e.get("fire_cd", 1.0)) < 0.42
	match bid:
		"hive_sovereign":
			# 1) 满屏高度右侧装甲轨道母舰主舰体（584px 高，阶梯重甲前缘 + 投影）
			var hull_dark = Color("3A3324") if flash else Color("16181E")
			var hull_mid = Color("594E35") if flash else Color("232732")
			var trim_col = Color("FFF0B8") if flash else (Display.HOT if ph2 else Display.GOLD)
			host.draw_rect(Rect2(hr.position.x - 16.0, hr.position.y + 8.0, 22.0, hr.size.y - 16.0), Color("05070B", 0.46))
			var body_poly = PackedVector2Array([
				Vector2(hr.end.x, hr.position.y),
				Vector2(hr.position.x + 18.0, hr.position.y),
				Vector2(hr.position.x, hr.position.y + 28.0),
				Vector2(hr.position.x + 8.0, mid.y - 134.0),
				Vector2(hr.position.x - 10.0, mid.y - 98.0),
				Vector2(hr.position.x - 10.0, mid.y + 98.0),
				Vector2(hr.position.x + 8.0, mid.y + 134.0),
				Vector2(hr.position.x, hr.end.y - 28.0),
				Vector2(hr.position.x + 18.0, hr.end.y),
				Vector2(hr.end.x, hr.end.y),
			])
			host.draw_colored_polygon(body_poly, hull_dark)
			var body_rim = body_poly.duplicate(); body_rim.append(body_poly[0])
			host.draw_polyline(body_rim, Color(trim_col, 0.78), 2.2, true)
			# 内层装甲肋板与能源龙骨
			host.draw_rect(Rect2(hr.position.x + 28.0, hr.position.y + 16.0, hr.size.x - 36.0, hr.size.y - 32.0), hull_mid)
			host.draw_rect(Rect2(hr.position.x + 28.0, hr.position.y + 16.0, hr.size.x - 36.0, hr.size.y - 32.0), Color(trim_col, 0.30), false, 1.2)
			for rib in range(-3, 4):
				var ry = mid.y + float(rib) * 76.0
				host.draw_line(Vector2(hr.position.x + 10.0, ry), Vector2(hr.end.x - 8.0, ry), Color("3E4452", 0.75), 1.6)
			host.draw_line(Vector2(p.x + 22.0, hr.position.y + 26.0), Vector2(p.x + 22.0, hr.end.y - 26.0), Color(trim_col, 0.28), 8.0)
			host.draw_line(Vector2(p.x + 22.0, hr.position.y + 26.0), Vector2(p.x + 22.0, hr.end.y - 26.0), Color(Display.EF_YELLOW, 0.72 + 0.24 * pulse), 2.2)
			# 2) 上下双凹陷护卫机库出击舱（动态琥珀金导引箭头）
			for sy in [-1, 1]:
				var by = mid.y + float(sy) * 175.0
				var bay_r = Rect2(hr.position.x + 4.0, by - 26.0, 42.0, 52.0)
				host.draw_rect(bay_r, Color("0A0C10"))
				host.draw_rect(bay_r, Color(Display.EF_YELLOW, 0.65), false, 1.6)
				for ck in 3:
					var cx = bay_r.end.x - 8.0 - fposmod(float(ck) * 12.0 + host.elapsed * 34.0, 34.0)
					host.draw_polyline(PackedVector2Array([Vector2(cx + 6.0, by - 9.0), Vector2(cx, by), Vector2(cx + 6.0, by + 9.0)]), Color(Display.EF_YELLOW, 0.75), 1.8, true)
			# 3) 四门舷侧联装炮台（射击前炽白蓄能预警）
			for pt in host._hive_ports(e):
				var tr = Rect2(pt.x - 10.0, pt.y - 11.0, 30.0, 22.0)
				host.draw_rect(tr, Color("1E222B"))
				host.draw_rect(tr, Color(trim_col, 0.85), false, 1.6)
				host.draw_rect(Rect2(pt.x - 18.0, pt.y - 5.0, 14.0, 10.0), Color("2D323E"))
				var mcol = Color("FFF6C8") if hot_fire else trim_col
				Display.glow(host, pt + Vector2(-14.0, 0.0), 14.0 if hot_fire else 9.0, mcol)
				host.draw_circle(pt + Vector2(-14.0, 0.0), 4.6 if hot_fire else 3.4, mcol)
				host.draw_circle(pt + Vector2(-14.0, 0.0), 2.0, Color.WHITE)
			# 4) 蜂巢护卫存活且未瘫痪时：整面满屏高度黄金六边形偏导力场壁（直观标识 -70% 减伤！）
			if not is_broken and not host._hive_guards(e).is_empty():
				var sx = hr.position.x - 18.0
				var shield_pts = PackedVector2Array()
				var steps = 18
				for si in range(steps + 1):
					var t = float(si) / float(steps)
					var sy_w = lerpf(hr.position.y - 8.0, hr.end.y + 8.0, t)
					var bow = sin(t * PI) * 18.0
					shield_pts.append(Vector2(sx - bow, sy_w))
				var fill_pts = shield_pts.duplicate()
				fill_pts.append(Vector2(hr.position.x + 12.0, hr.end.y + 8.0))
				fill_pts.append(Vector2(hr.position.x + 12.0, hr.position.y - 8.0))
				host.draw_colored_polygon(fill_pts, Color(Display.GOLD, 0.10 + 0.05 * pulse))
				host.draw_polyline(shield_pts, Color(Display.GOLD, 0.36), 9.0, true)
				host.draw_polyline(shield_pts, Color(Display.EF_YELLOW, 0.92), 2.6, true)
				for hi in 9:
					var ht = (float(hi) + 0.5) / 9.0
					var hy = lerpf(hr.position.y + 12.0, hr.end.y - 12.0, ht)
					var hx = sx - sin(ht * PI) * 18.0 + 4.0
					var cell = PackedVector2Array()
					for hk in 6:
						cell.append(Vector2(hx, hy) + Vector2.from_angle(float(hk) * TAU / 6.0) * 14.0)
					cell.append(cell[0])
					host.draw_polyline(cell, Color(Display.EF_YELLOW, 0.38 + 0.18 * pulse), 1.2, true)
			# 5) 中央 100% 弱点核心瞄准框
			Display.brackets(host, Rect2(p - Vector2(66.0, 66.0), Vector2(132.0, 132.0)), Color(Display.EF_YELLOW, 0.52 + 0.25 * pulse), 14.0, 2.0)

		"starfall_seraph":
			# 1) 横跨顶部整屏的千像素机械天使三层光翼 + 宏伟双星穹光环
			var wing_col = Color("FFD6FA") if flash else (Color("FF5AE0") if ph2 else Display.IRIS)
			var gold_col = Color("FFF4CC") if flash else Color("F5D26B")
			var spar_dark = Color("3A2C47") if flash else Color("181426")
			var spar_mid = Color("503C63") if flash else Color("29213D")
			var flap = 0.0 if is_broken else sin(host.elapsed * (3.4 if ph2 else 2.1)) * 7.0
			# 顶部宏大双星穹光环（轻透圣域光轨，不与密集弹幕争亮度）
			host.draw_arc(Vector2(p.x, p.y - 32.0), 252.0, 0.18, PI - 0.18, 64, Color(gold_col, 0.08 + 0.06 * pulse), 9.0, true)
			host.draw_arc(Vector2(p.x, p.y - 32.0), 252.0, 0.18, PI - 0.18, 64, Color(gold_col, 0.38), 1.8, true)
			host.draw_arc(Vector2(p.x, p.y - 32.0), 212.0, 0.24, PI - 0.24, 52, Color(wing_col, 0.28), 1.4, true)
			# 左右对称三层机械光羽阵（外主翼 485px / 中副翼 350px / 内圣翼 215px）
			for side_s in [-1, 1]:
				var s = float(side_s)
				# 外层巨型主翼
				var outer_w = PackedVector2Array([
					p + Vector2(s * 68.0, -34.0),
					p + Vector2(s * 245.0, -48.0 - flap * 0.4),
					p + Vector2(s * 486.0, -32.0 - flap),
					p + Vector2(s * 444.0, 12.0 - flap * 0.5),
					p + Vector2(s * 288.0, 18.0 + flap * 0.2),
					p + Vector2(s * 96.0, 6.0),
				])
				host.draw_colored_polygon(outer_w, spar_dark)
				var outer_l = outer_w.duplicate(); outer_l.append(outer_w[0])
				host.draw_polyline(outer_l, Color(gold_col, 0.85), 2.2, true)
				# 中层光能羽片阵列（5 片发光羽刃）
				for fk in 5:
					var ft = float(fk) / 4.0
					var fx = lerpf(118.0, 428.0, ft)
					var fy = lerpf(4.0, -10.0 - flap * 0.75, ft)
					var blade_len = lerpf(52.0, 34.0, ft)
					var blade = PackedVector2Array([
						p + Vector2(s * (fx - 18.0), fy - 12.0),
						p + Vector2(s * (fx + 26.0), fy - 18.0),
						p + Vector2(s * (fx + 14.0), fy + blade_len),
						p + Vector2(s * (fx - 16.0), fy + blade_len * 0.72),
					])
					host.draw_colored_polygon(blade, spar_mid)
					var bl_l = blade.duplicate(); bl_l.append(blade[0])
					host.draw_polyline(bl_l, Color(wing_col, 0.78), 1.6, true)
					host.draw_line(p + Vector2(s * (fx + 2.0), fy - 10.0), p + Vector2(s * (fx + 4.0), fy + blade_len * 0.82), Color(gold_col, 0.72), 1.5, true)
				# 内层华丽圣盾肩甲翼
				var inner_w = PackedVector2Array([
					p + Vector2(s * 46.0, -32.0),
					p + Vector2(s * 212.0, -18.0),
					p + Vector2(s * 184.0, 30.0),
					p + Vector2(s * 68.0, 34.0),
				])
				host.draw_colored_polygon(inner_w, Color("221B35") if not flash else Color("4E3E66"))
				var in_l = inner_w.duplicate(); in_l.append(inner_w[0])
				host.draw_polyline(in_l, Color(gold_col, 0.90), 2.0, true)
			# 2) 六座横铺翼尖发射晶核（清晰指示满屏弹幕发射源；亮金过载态可被集火点爆灌入 +30 失衡！）
			var s_ems_d = host._seraph_emitters(e)
			var ov_map: Dictionary = {}
			if float(e.get("seraph_over_t", 0.0)) > 0.0:
				for nd in e.get("seraph_over_nodes", []):
					if bool(nd.get("alive", false)):
						ov_map[int(nd.get("idx", -1))] = nd
			for em_i in s_ems_d.size():
				var em: Vector2 = s_ems_d[em_i]
				if ov_map.has(em_i):
					var nd_d: Dictionary = ov_map[em_i]
					var n_flash = float(nd_d.get("flash", 0.0)) > 0.0
					var n_hp_r = clampf(float(nd_d.hp) / maxf(1.0, float(nd_d.max_hp)), 0.0, 1.0)
					var ov_prog = clampf(float(e.seraph_over_t) / 4.5, 0.0, 1.0)
					var ocol = Color.WHITE if n_flash else Display.EF_YELLOW
					Display.glow(host, em, 28.0 + 6.0 * pulse, Display.EF_YELLOW)
					host.draw_circle(em, 18.0, Color(Display.EF_YELLOW, 0.22 + 0.12 * pulse))
					host.draw_arc(em, 22.0, -PI * 0.5, -PI * 0.5 + TAU * ov_prog, 24, Color(Display.GOLD, 0.90), 2.4, true)
					host.draw_arc(em, 16.0, -PI * 0.5, -PI * 0.5 + TAU * n_hp_r, 20, Color("FF5A7A"), 3.2, true)
					Display.brackets(host, Rect2(em - Vector2(24.0, 24.0), Vector2(48.0, 48.0)), Display.EF_YELLOW, 8.0, 2.0)
					host.draw_circle(em, 8.5, ocol)
					host.draw_circle(em, 4.0, Color.WHITE)
				else:
					var ecol = Color("4C4658") if is_broken else (Color("FFF2C4") if hot_fire else wing_col)
					Display.glow(host, em, 6.0 if is_broken else (16.0 if hot_fire else 11.0), ecol)
					host.draw_arc(em, 11.0, host.elapsed * 2.5, host.elapsed * 2.5 + TAU * 0.75, 16, Color(gold_col, 0.35 if is_broken else 1.0), 1.8, true)
					host.draw_circle(em, 3.2 if is_broken else (5.2 if hot_fire else 4.0), ecol)
					if not is_broken:
						host.draw_circle(em, 2.2, Color.WHITE)
			# 3) 中央圣核 100% 瞄准菱框
			Display.brackets(host, Rect2(p - Vector2(64.0, 64.0), Vector2(128.0, 128.0)), Color(gold_col, 0.56 + 0.24 * pulse), 13.0, 2.0)

		"chrono_monolith":
			# 1) 盘踞右侧整面天幕的 576px 时轮方尖碑巨壁 + 450px 巨型天文星盘钟面
			var is_stasis = is_broken or String(e.get("chrono_phase", "hyper")) == "stasis"
			var phase_col = Color("FFF4C8") if flash else (Color("707684") if is_broken else (Display.EF_YELLOW if is_stasis else Display.CYAN))
			var wall_dark = Color("2C3440") if flash else Color("11151D")
			var wall_mid = Color("424D5C") if flash else Color("1B2230")
			# 巨型 450px 直径天文钟盘（左侧半球完美嵌入战区内部，绝不溢出右屏边界！）
			var dial_r_outer = 224.0
			var dial_r_mid = 182.0
			var dial_r_inner = 134.0
			host.draw_arc(p, dial_r_outer, 1.12, TAU - 1.12, 64, Color(phase_col, 0.14 + 0.08 * pulse), 14.0, true)
			host.draw_arc(p, dial_r_outer, 1.12, TAU - 1.12, 64, Color(phase_col, 0.72), 2.4, true)
			host.draw_arc(p, dial_r_mid, 1.02, TAU - 1.02, 56, Color(phase_col, 0.42), 1.6, true)
			host.draw_arc(p, dial_r_inner, 0.86, TAU - 0.86, 44, Color(Display.EF_YELLOW if is_stasis else Color("8CF6FF"), 0.52), 1.8, true)
			# 旋转天文齿轮齿与 12 时辰刻度（凝滞态瞬间锁定！）
			var gear_spin = 0.0 if is_stasis else host.elapsed * (1.15 if ph2 else 0.72)
			for tk in 16:
				var ta = fposmod(gear_spin + float(tk) * TAU / 16.0, TAU)
				if ta >= 1.14 and ta <= TAU - 1.14:
					var d_vec = Vector2.from_angle(ta)
					var major = tk % 2 == 0
					host.draw_line(p + d_vec * (dial_r_mid + 4.0), p + d_vec * (dial_r_outer + (8.0 if major else 2.0)), Color(phase_col, 0.78 if major else 0.42), 2.8 if major else 1.5, true)
			# 巨型时钟指针（长分针 + 重时针，向战区左侧优雅扫掠，凝滞态定格泛金！）
			var min_a = PI + sin(host.elapsed * 0.85) * 0.82 if not is_stasis else PI - 0.36
			var hr_a = PI - cos(host.elapsed * 0.38) * 0.65 if not is_stasis else PI + 0.42
			var min_tip = (p + Vector2.from_angle(min_a) * 188.0).clamp(host.FIELD.position + Vector2(20, 20), host.FIELD.end - Vector2(12, 20))
			var hr_tip = (p + Vector2.from_angle(hr_a) * 132.0).clamp(host.FIELD.position + Vector2(20, 20), host.FIELD.end - Vector2(12, 20))
			host.draw_line(p, min_tip, Color(phase_col, 0.25), 8.0, true)
			host.draw_line(p, min_tip, Color(phase_col, 0.90), 2.6, true)
			host.draw_line(p, hr_tip, Color(Display.EF_YELLOW, 0.88), 4.0, true)
			Display.diamond(host, min_tip, 6.0, phase_col, true)
			# 2) 右侧 576px 竖贯黑曜石方尖碑主壁
			host.draw_rect(Rect2(hr.position.x - 14.0, hr.position.y + 10.0, 20.0, hr.size.y - 20.0), Color("04070D", 0.44))
			var mono_poly = PackedVector2Array([
				Vector2(hr.end.x, hr.position.y),
				Vector2(hr.position.x + 22.0, hr.position.y),
				Vector2(hr.position.x, hr.position.y + 38.0),
				Vector2(hr.position.x + 12.0, mid.y - 120.0),
				Vector2(hr.position.x - 6.0, mid.y),
				Vector2(hr.position.x + 12.0, mid.y + 120.0),
				Vector2(hr.position.x, hr.end.y - 38.0),
				Vector2(hr.position.x + 22.0, hr.end.y),
				Vector2(hr.end.x, hr.end.y),
			])
			host.draw_colored_polygon(mono_poly, wall_dark)
			var mono_rim = mono_poly.duplicate(); mono_rim.append(mono_poly[0])
			host.draw_polyline(mono_rim, Color(phase_col, 0.82), 2.2, true)
			host.draw_rect(Rect2(hr.position.x + 28.0, hr.position.y + 22.0, hr.size.x - 36.0, hr.size.y - 44.0), wall_mid)
			# 3) 上下两座棱晶方尖副塔（与主核双向时流导轨相连）
			for py in host._chrono_pylons(e):
				host.draw_line(p, py, Color(phase_col, 0.28), 7.0, true)
				host.draw_line(p, py, Color(phase_col, 0.82), 2.0, true)
				var pr = 22.0
				var ob = PackedVector2Array([py + Vector2(0, -pr * 1.25), py + Vector2(pr * 0.88, 0), py + Vector2(0, pr * 1.25), py + Vector2(-pr * 0.88, 0)])
				host.draw_colored_polygon(ob, Color("0F1B28"))
				var ob_l = ob.duplicate(); ob_l.append(ob[0])
				host.draw_polyline(ob_l, phase_col, 2.4, true)
				Display.glow(host, py, 16.0 if is_stasis else 10.0, phase_col)
				host.draw_circle(py, 5.0 if is_stasis else 3.8, Color.WHITE)
			# 4) 中央 100% 弱点核心瞄准框
			Display.brackets(host, Rect2(p - Vector2(66.0, 66.0), Vector2(132.0, 132.0)), Color(phase_col, 0.56 + 0.24 * pulse), 14.0, 2.0)
	# 通用瘫痪过载视觉：暴露核心电弧脉冲与 BREAK 金环
	if is_broken:
		host.draw_circle(p, 74.0, Color(Display.EF_YELLOW, 0.12 + 0.10 * pulse))
		host.draw_arc(p, 76.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(float(e.break_t) / maxf(0.1, float(e.break_dur)), 0.0, 1.0), 36, Display.EF_YELLOW, 4.0, true)
		for sk in 6:
			var sa = host.elapsed * 4.2 + float(sk) * TAU / 6.0
			var sp0 = p + Vector2.from_angle(sa) * 52.0
			var sp1 = p + Vector2.from_angle(sa + 0.18) * 68.0
			var sp2 = p + Vector2.from_angle(sa - 0.08) * 84.0
			host.draw_polyline(PackedVector2Array([sp0, sp1, sp2]), Color(Display.EF_YELLOW, 0.85), 2.0, true)

static func draw_enemy_unit(host: Node2D, e: Dictionary) -> void:
	var p: Vector2 = e.p
	var r: float = float(e.radius)
	var flash: bool = float(e.flash) > 0.0
	var ratio: float = clampf(float(e.hp) / maxf(1.0, float(e.max_hp)), 0.0, 1.0)
	var kt: float = float(e.get("knock_t", 0.0))
	if kt > 0.0:
		var kmax: float = maxf(0.01, float(e.get("knock_max_t", 0.24)))
		var kfrac: float = clampf(kt / kmax, 0.0, 1.0)
		var kcol: Color = e.get("knock_col", Display.CYAN)
		var ktrail: Array = e.get("knock_trail", [])
		if not ktrail.is_empty():
			var pts := PackedVector2Array()
			for tp in ktrail:
				pts.append(Vector2(tp))
			pts.append(p)
			if pts.size() >= 2:
				host.draw_polyline(pts, Color(kcol, 0.56 * kfrac), maxf(3.0, r * 0.42 * kfrac), true)
			for idx in ktrail.size():
				var tf: float = float(idx + 1) / float(ktrail.size() + 1)
				var ghost_p: Vector2 = Vector2(ktrail[idx])
				host.draw_circle(ghost_p, r * (0.64 + 0.26 * tf), Color(kcol, 0.26 * tf * kfrac))
				host.draw_arc(ghost_p, r * (0.76 + 0.24 * tf), 0.0, TAU, 18, Color(kcol, 0.52 * tf * kfrac), 1.8, true)
		var kv: Vector2 = e.get("knock_v", Vector2.ZERO)
		if kv.length_squared() > 1.0:
			var kdir: Vector2 = kv.normalized()
			var kperp: Vector2 = kdir.orthogonal()
			var kang: float = kdir.angle()
			host.draw_arc(p, r + 5.0 + 5.0 * kfrac, kang - 1.15, kang + 1.15, 16, Color(kcol, 0.88 * kfrac), 2.8, true)
			for si_k in [-1.0, 0.0, 1.0]:
				var slen: float = (34.0 if si_k == 0.0 else 24.0) * (0.45 + 0.55 * kfrac)
				var s_head: Vector2 = p - kdir * (r * 0.65) + kperp * (si_k * r * 0.55)
				host.draw_line(s_head, s_head - kdir * slen, Color(kcol, (0.78 if si_k == 0.0 else 0.52) * kfrac), 2.2 if si_k == 0.0 else 1.5, true)
	if e.kind == "sniper" and float(e.telegraph) > 0.0:
		_draw_enemy_telegraph(host, p, e.aim_dir, 720.0, false)
	if e.kind == "commander" and float(e.telegraph) > 0.0:
		var t_dir = Vector2.from_angle(float(e.sweep_angle))
		var t_end = host.raycast_arena(p, t_dir, 920.0)
		var a = 0.35 + 0.45 * absf(sin(host.elapsed * 26.0))
		host.draw_line(p, t_end, Color(Display.IRIS, a * 0.35), 8.0, true)
		host.draw_line(p, t_end, Color(Display.GOLD, a), 2.0, true)
		host.draw_arc(p, r + 24.0, float(e.sweep_angle), float(e.sweep_angle) + float(e.sweep_dir) * 0.96, 18, Color(Display.GOLD, a * 0.75), 2.0, true)
	if e.kind == "commander" and float(e.sweep_t) > 0.0:
		var s_dir = Vector2.from_angle(float(e.sweep_angle))
		var s_end = host.raycast_arena(p, s_dir, 920.0)
		host.draw_line(p, s_end, Color(Display.IRIS, 0.30), 22.0, true)
		host.draw_line(p, s_end, Color("FF5AE0", 0.90), 9.0, true)
		host.draw_line(p, s_end, Color.WHITE, 3.2, true)
		Display.glow(host, s_end, 14.0, Display.IRIS)
	if e.kind == "boss" and float(e.telegraph) > 0.0:
		for ang in [-0.30, 0.0, 0.30]:
			_draw_enemy_telegraph(host, p, e.aim_dir.rotated(ang), 880.0, true)
	if e.kind == "boss" and e.tp_telegraph > 0.0:
		var tprog = clampf(1.0 - float(e.tp_telegraph) / 0.75, 0.0, 1.0)
		var tr_r = lerpf(r * 1.65, r * 0.92, tprog)
		host.draw_circle(e.tp_target, r * 0.9, Color(e.boss_accent, 0.16 + 0.12 * tprog))
		host.draw_arc(e.tp_target, tr_r, host.elapsed * 4.0, host.elapsed * 4.0 + TAU * 0.78, 36, e.boss_accent, 2.4, true)
		host.draw_arc(e.tp_target, r * 0.62, -host.elapsed * 5.0, -host.elapsed * 5.0 + TAU * 0.65, 24, Color.WHITE, 1.4, true)
		host.draw_dashed_line(p, e.tp_target, Color(e.boss_accent, 0.48), 2.0, 9.0)
	if e.kind == "boss" and float(e.get("rush_warn", 0.0)) > 0.0:
		# 深渊熔炉「熔核冲撞」0.65s 橙红预警轨道（清晰躲避窗口）
		var rt: Vector2 = e.rush_target
		var rdir = p.direction_to(rt)
		var rside = rdir.orthogonal() * (r * 0.72)
		var rprog = clampf(1.0 - float(e.rush_warn) / 0.65, 0.0, 1.0)
		var lane = PackedVector2Array([p - rside, rt - rside, rt + rside, p + rside])
		host.draw_colored_polygon(lane, Color("FF5A2A", 0.12 + 0.14 * rprog))
		host.draw_dashed_line(p - rside, rt - rside, Color("FF7A32", 0.82), 2.0, 10.0)
		host.draw_dashed_line(p + rside, rt + rside, Color("FF7A32", 0.82), 2.0, 10.0)
		host.draw_arc(rt, lerpf(r * 1.35, r * 0.75, rprog), 0.0, TAU, 28, Color("FFB84D", 0.88), 2.2, true)
	if e.kind == "boss" and float(e.get("blink_warn", 0.0)) > 0.0:
		# 时律方碑「相位闪现」0.55s 青色菱形落点预警
		var bt: Vector2 = e.blink_target
		var bprog = clampf(1.0 - float(e.blink_warn) / 0.55, 0.0, 1.0)
		var bd_r = lerpf(r * 1.25, r * 0.72, bprog)
		var bdia = PackedVector2Array([bt + Vector2(0, -bd_r), bt + Vector2(bd_r * 0.85, 0), bt + Vector2(0, bd_r), bt + Vector2(-bd_r * 0.85, 0)])
		host.draw_colored_polygon(bdia, Color(Display.CYAN, 0.14 + 0.12 * bprog))
		bdia.append(bdia[0])
		host.draw_polyline(bdia, Display.CYAN, 2.2, true)
		host.draw_dashed_line(p, bt, Color(Display.CYAN, 0.45), 1.8, 8.0)
	if e.kind == "boss" and bool(e.get("titan", false)):
		_draw_titan_colossus(host, e, flash)
	if e.kind == "boss" and String(e.get("boss_id", "")) == "prism_weaver":
		# 棱镜织网者与伴生折光节点之间的青色减伤光链（直观告诉玩家先打节点破减伤！）
		for nd in host._prism_nodes(e):
			var np: Vector2 = nd.p
			host.draw_line(p, np, Color(Display.CYAN, 0.22), 7.5, true)
			host.draw_line(p, np, Color("A8FCFF", 0.82), 2.0, true)
			var mid_t = p.lerp(np, fposmod(host.elapsed * 1.6, 1.0))
			host.draw_circle(mid_t, 3.2, Color.WHITE)
	elif e.kind == "boss" and String(e.get("boss_id", "")) == "hive_sovereign":
		# 蜂巢母舰与蜂巢护卫之间的琥珀金减伤联结光链（护卫存活时右侧满屏偏导壁 -70% 伤）
		var hgs = host._hive_guards(e)
		for g in hgs:
			var gp: Vector2 = g.p
			host.draw_line(p, gp, Color(Display.GOLD, 0.24), 8.0, true)
			host.draw_line(p, gp, Color("FFE38A", 0.88), 2.2, true)
			var flow = gp.lerp(p, fposmod(host.elapsed * 1.8, 1.0))
			host.draw_circle(flow, 3.6, Color.WHITE)
	elif e.kind == "boss" and String(e.get("boss_id", "")) == "chrono_monolith":
		for anc in host._chrono_anchors(e):
			var ap: Vector2 = anc.p
			host.draw_line(p, ap, Color(Display.CYAN, 0.18), 6.0, true)
			host.draw_line(p, ap, Color("A8F8FF", 0.72), 1.6, true)
		var is_stasis = String(e.get("chrono_phase", "hyper")) == "stasis"
		var ccol = Display.EF_YELLOW if is_stasis else Display.CYAN
		host.draw_arc(p, r * 1.40, host.elapsed * (0.4 if is_stasis else 2.2), host.elapsed * (0.4 if is_stasis else 2.2) + TAU * 0.82, 36, Color(ccol, 0.75), 2.4, true)
	var col = Display.RED
	if e.kind == "bastion":
		col = Color("FF984F")
	elif e.kind == "sniper":
		col = Display.IRIS
	elif e.kind == "warden":
		col = Display.CYAN
	elif e.kind == "commander":
		col = Color("DA7BFF")
	elif e.kind == "boss":
		col = Color("FF4D88") if e.phase2 else e.boss_accent
	elif e.kind == "prism_node":
		col = Display.CYAN
	elif e.kind == "hive_guard":
		col = Display.GOLD
	elif e.kind == "chrono_anchor":
		col = Display.CYAN
	if flash:
		col = Display.TEXT
	Display.status_particles(host, p, r, e.get("ailments", {}), host.elapsed)
	var elite_tag = String(e.get("elite", ""))
	if elite_tag != "":
		host.draw_arc(p, r + 8.5, host.elapsed * 2.4, host.elapsed * 2.4 + TAU * 0.72, 24, Color(Display.GOLD, 0.78), 2.0, true)
	if float(e.get("slow_t", 0.0)) > 0.0:
		var deep_frost: bool = float(e.get("slow_mult", 1.0)) <= 0.65
		var fcol: Color = Color("8EE6FF") if deep_frost else Color("6BCBFF")
		host.draw_circle(p, r + 4.0, Color(fcol, 0.14 if deep_frost else 0.09))
		host.draw_arc(p, r + 5.0, -host.elapsed * 1.6, -host.elapsed * 1.6 + TAU * 0.85, 20, Color(fcol, 0.72), 1.8 if deep_frost else 1.3, true)
		for fk in 4:
			var fa = host.elapsed * 1.2 + float(fk) * PI * 0.5
			var fp0 = p + Vector2.from_angle(fa) * (r + 2.0)
			var fp1 = p + Vector2.from_angle(fa) * (r + 8.0)
			host.draw_line(fp0, fp1, Color(fcol, 0.75), 1.5, true)
	Display.glow(host, p, r * 0.95, col)
	var sprite_key = "boss_" + String(e.boss_id) if e.kind == "boss" else String(e.kind)
	var etex = Roster.get_enemy_sprite(sprite_key)
	if etex != null:
		var hover_y = sin(host.elapsed * (3.2 if e.kind == "boss" else 5.2) + float(e.id % 97)) * (4.0 if e.kind == "boss" else 2.2)
		var draw_p = p + Vector2(0.0, hover_y)
		var flip_x = -1.0 if (e.kind not in ["boss", "commander"] and host.pilot.x > p.x + 14.0) else 1.0
		var sz = (r * 2.55) if bool(e.get("titan", false)) else ((r * 3.15) if e.kind == "boss" else ((r * 2.95) if e.kind == "commander" else (r * 2.65)))
		var tint = Color(1.9, 1.9, 1.9, 1.0) if flash else (Color(1.15, 0.85, 1.05, 1.0) if (e.kind == "boss" and e.phase2) else Color.WHITE)
		# 悬停底部投影 + Boss 二阶段脉冲环
		host.draw_set_transform(p + Vector2(0.0, r * 0.92), 0.0, Vector2(1.0, 0.36))
		host.draw_circle(Vector2.ZERO, r * 0.95, Color("04070E", 0.52))
		host.draw_set_transform(Vector2.ZERO)
		if e.kind == "boss":
			var bid: String = String(e.get("boss_id", "overmind"))
			var spin = host.elapsed * (1.8 if e.phase2 else 0.95)
			host.draw_arc(draw_p, r * 1.18, spin, spin + TAU * 0.72, 32, Color(col, 0.52), 2.4, true)
			if e.phase2:
				host.draw_arc(draw_p, r * 1.34, -spin * 1.3, -spin * 1.3 + TAU * 0.55, 28, Color(Display.HOT, 0.60), 2.0, true)
			# 主脑核心：50% 锁血 1.0s 无敌相位屏障六边形
			if bid == "overmind" and float(e.get("phase_invuln", 0.0)) > 0.0:
				var inv_hex = PackedVector2Array()
				for hk in 6:
					inv_hex.append(draw_p + Vector2.from_angle(host.elapsed * 2.2 + float(hk) * TAU / 6.0) * (r * 1.48))
				host.draw_colored_polygon(inv_hex, Color(Display.GOLD, 0.14))
				inv_hex.append(inv_hex[0])
				host.draw_polyline(inv_hex, Display.GOLD, 3.0, true)
			# 深渊熔炉：物理呈现剩余 1..3 层可碎重甲盾片，破层重装期间绘制虚线充能环
			elif bid == "abyss_forge":
				var lay: int = int(e.get("armor_layers", 0))
				for li in lay:
					var base_a = host.elapsed * 1.1 + float(li) * TAU / 3.0
					var has_sh = float(e.get("shield_hp", 0.0)) > 0.0
					var acol = Color("FF9A3C") if has_sh else Color("FF6432", 0.45)
					host.draw_arc(draw_p, r * 1.32, base_a - 0.65, base_a + 0.65, 16, acol, 6.0 if has_sh else 2.5, true)
					host.draw_arc(draw_p, r * 1.37, base_a - 0.55, base_a + 0.55, 14, Color("FFE2A6", 0.85 if has_sh else 0.35), 1.8, true)
				if float(e.get("armor_cd", 0.0)) > 0.0 and lay > 0:
					host.draw_arc(draw_p, r * 1.44, -host.elapsed * 3.0, -host.elapsed * 3.0 + TAU * (1.0 - float(e.armor_cd) / 3.5), 24, Color("FFB84D", 0.78), 2.0, true)
			# 霜穹仲裁者：聚能冰冠蓄力六芒环与打断进度指示
			elif bid == "cryo_arbiter" and float(e.get("charge_t", 0.0)) > 0.0:
				var cprog = clampf(float(e.get("charge_dmg", 0.0)) / maxf(1.0, float(e.max_hp) * 0.08), 0.0, 1.0)
				host.draw_circle(draw_p, r * 1.46, Color("5AD4FF", 0.14))
				host.draw_arc(draw_p, r * 1.46, -PI * 0.5, -PI * 0.5 + TAU * cprog, 32, Display.GOLD, 4.2, true)
				for ck in 6:
					var ca = host.elapsed * 2.4 + float(ck) * TAU / 6.0
					var tip_c = draw_p + Vector2.from_angle(ca) * (r * 1.66)
					var base_c = draw_p + Vector2.from_angle(ca) * (r * 1.24)
					host.draw_line(base_c, tip_c, Color("B5F2FF", 0.92), 2.8, true)
			# 易伤窗口高亮光环（棱镜织网者破节点 / 霜穹打断冰冠 / 时律破锚点）
			if float(e.get("vuln_t", 0.0)) > 0.0:
				var vp = 0.55 + 0.45 * sin(host.elapsed * 14.0)
				host.draw_arc(draw_p, r * 1.42, 0.0, TAU, 32, Color("FF7298", 0.85 * vp), 3.0, true)
		host.draw_set_transform(draw_p, sin(host.elapsed * 2.8 + float(e.id % 31)) * 0.04, Vector2(flip_x, 1.0))
		host.draw_texture_rect(etex, Rect2(Vector2(-sz * 0.5, -sz * 0.5), Vector2(sz, sz)), false, tint)
		host.draw_set_transform(Vector2.ZERO)
		if e.kind == "warden":
			var sa: float = float(e.shield_angle)
			host.draw_arc(draw_p, r + 11.0, sa - 1.05, sa + 1.05, 22, Color(Display.CYAN, 0.92), 4.2, true)
			host.draw_arc(draw_p, r + 14.5, sa - 0.95, sa + 0.95, 18, Color(Color.WHITE, 0.65), 1.4, true)
	elif e.kind == "hive_guard":
		var hg_hex = PackedVector2Array()
		for k in 6:
			hg_hex.append(p + Vector2.from_angle(host.elapsed * 1.5 + float(k) * TAU / 6.0) * r)
		host.draw_colored_polygon(hg_hex, Color("2B220F") if not flash else Color.WHITE)
		var hg_o = hg_hex.duplicate(); hg_o.append(hg_hex[0])
		host.draw_polyline(hg_o, Display.EF_YELLOW, 2.4, true)
		host.draw_circle(p, r * 0.42, Display.GOLD)
		host.draw_circle(p, r * 0.18, Color.WHITE)
	elif e.kind == "chrono_anchor":
		var ca_dia = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.82, 0), p + Vector2(0, r), p + Vector2(-r * 0.82, 0)])
		host.draw_colored_polygon(ca_dia, Color("0F2430") if not flash else Color.WHITE)
		var ca_o = ca_dia.duplicate(); ca_o.append(ca_dia[0])
		host.draw_polyline(ca_o, Display.CYAN, 2.4, true)
		host.draw_arc(p, r * 1.25, host.elapsed * 3.0, host.elapsed * 3.0 + TAU * 0.72, 20, Color(Display.EF_YELLOW, 0.82), 1.6, true)
		host.draw_circle(p, 4.5, Color.WHITE)
	elif e.kind == "scout":
		var dir: Vector2 = (host.pilot - p).normalized()
		var pts = PackedVector2Array([p + dir * r, p + dir.rotated(2.2) * (r * 0.9), p - dir * (r * 0.45), p + dir.rotated(-2.2) * (r * 0.9)])
		host.draw_colored_polygon(pts, Color("201119"))
		var out = pts.duplicate()
		out.append(pts[0])
		host.draw_polyline(out, col, 2.2, true)
		host.draw_circle(p, 5.0, col)
	elif e.kind == "bastion":
		var oct = PackedVector2Array()
		for k in 8:
			oct.append(p + Vector2.from_angle(k * TAU / 8.0 + PI / 8.0) * r)
		host.draw_colored_polygon(oct, Color("241610"))
		oct.append(oct[0])
		host.draw_polyline(oct, col, 2.6, true)
		host.draw_arc(p, r * 0.62, 0, TAU, 24, Color(col, 0.7), 1.8, true)
		host.draw_circle(p, r * 0.26, col)
	elif e.kind == "prism_node":
		var spin_n = host.elapsed * 2.6 + float(e.id % 17)
		var dia = PackedVector2Array()
		for k in 4:
			dia.append(p + Vector2.from_angle(spin_n + float(k) * PI * 0.5) * (r * (1.15 if k % 2 == 0 else 0.88)))
		host.draw_colored_polygon(dia, Color("0A2D3E", 0.92))
		dia.append(dia[0])
		host.draw_polyline(dia, Color("90FAFF"), 2.4, true)
		host.draw_arc(p, r + 5.5, -spin_n, -spin_n + TAU * 0.72, 18, Color(Display.CYAN, 0.72), 1.6, true)
		host.draw_circle(p, 5.2, Color.WHITE)
	elif e.kind == "courier":
		# 黄金赏金运输机（带逃逸倒计时与金光拖尾）
		Display.glow(host, p, r * 1.4, Display.GOLD)
		var ship = PackedVector2Array([p + Vector2(r * 1.15, 0), p + Vector2(-r * 0.85, -r * 0.78), p + Vector2(-r * 0.45, 0), p + Vector2(-r * 0.85, r * 0.78)])
		host.draw_colored_polygon(ship, Color("3A280A") if not flash else Color.WHITE)
		ship.append(ship[0])
		host.draw_polyline(ship, Display.GOLD, 2.4, true)
		host.draw_circle(p, 5.5, Color("FFF4B8"))
		label(host, Vector2(p.x - 42, p.y + r + 13), "💰 赏金 %.0fs" % ceilf(float(e.get("escape_t", 0.0))), 10, Display.GOLD, 84)
	elif e.kind in ["sniper", "drone"]:
		var dia = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.85, 0), p + Vector2(0, r), p + Vector2(-r * 0.85, 0)])
		host.draw_colored_polygon(dia, Color("1F122B"))
		dia.append(dia[0])
		host.draw_polyline(dia, col, 2.2, true)
		host.draw_circle(p, 5.5, Display.HOT if float(e.get("telegraph", 0.0)) > 0 else col)
	elif e.kind == "warden":
		var hex = PackedVector2Array()
		for k in 6:
			hex.append(p + Vector2.from_angle(k * TAU / 6.0 + host.elapsed * 0.5) * r)
		host.draw_colored_polygon(hex, Color("0F2334"))
		hex.append(hex[0])
		host.draw_polyline(hex, col, 2.4, true)
		host.draw_circle(p, r * 0.36, col)
		host.draw_circle(p, r * 0.16, Color.WHITE)
		# 定向减伤光盾弧（清晰指示受保护面）
		var sa: float = float(e.shield_angle)
		host.draw_arc(p, r + 9.0, sa - 1.05, sa + 1.05, 22, Color(Display.CYAN, 0.90), 4.2, true)
		host.draw_arc(p, r + 12.5, sa - 0.95, sa + 0.95, 18, Color(Color.WHITE, 0.65), 1.4, true)
	elif e.kind == "boss":
		var spin = host.elapsed * (1.8 if e.phase2 else 0.95)
		host.draw_circle(p, r, Color("220E2E"))
		for k in 6:
			var a0 = spin + k * TAU / 6.0 + 0.08
			var a1 = spin + (k + 1) * TAU / 6.0 - 0.08
			host.draw_arc(p, r, a0, a1, 14, col, 4.0, true)
			var petal = p + Vector2.from_angle(spin + k * TAU / 6.0) * (r * 0.82)
			host.draw_circle(petal, 6.0, Display.HOT if e.phase2 else col)
		host.draw_arc(p, r * 0.64, -spin * 1.3, -spin * 1.3 + TAU * 0.75, 28, Display.CYAN, 2.4, true)
		host.draw_circle(p, r * 0.34, col)
		host.draw_circle(p, r * 0.16, Color.WHITE)
	if e.kind not in ["boss", "commander"]:
		var bw = r * 2.0
		var bar = Rect2(p.x - bw * 0.5, p.y - r - 10, bw, 4)
		host.draw_rect(bar, Color("2A1B22"))
		host.draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), col)
		if float(e.get("shield_max", 0.0)) > 0.0 and float(e.get("shield_hp", 0.0)) > 0.0:
			var sr = clampf(float(e.shield_hp) / float(e.shield_max), 0.0, 1.0)
			host.draw_rect(Rect2(bar.position.x, bar.position.y - 4.5, bw * sr, 3.0), Display.CYAN)
		if elite_tag != "":
			var etxt: String = String({"swift": "精英·急速", "shielded": "精英·强盾", "splitter": "精英·裂弹"}.get(elite_tag, "精英"))
			var ey_off = 12.0 if float(e.get("shield_max", 0.0)) > 0.0 else 7.0
			label(host, Vector2(p.x - 36, bar.position.y - ey_off), etxt, 10, Display.GOLD, 72)
		if float(e.get("stun_t", 0.0)) > 0.0:
			for sk in 3:
				var sa = host.elapsed * 7.5 + sk * TAU / 3.0
				host.draw_circle(p + Vector2(cos(sa) * 14.0, -r - 14.0 + sin(sa) * 4.5), 3.0, Display.GOLD)

static func _draw_stats_button(host: Node2D, box: Rect2) -> void:
	var enabled = not host.tutorial_bench_locked() and host.tutorial_allows_combat_action("stats")
	var hover = enabled and box.has_point(host.get_global_mouse_position())
	if enabled:
		var fg = Display.ef_button(host, box, hover, false, "secondary", Display.EF_YELLOW, 5.0)
		label(host, box.position + Vector2(3.0 if hover else 0.0, box.size.y * 0.5 + 5), "属性 I", 12, fg, box.size.x)
	else:
		host.draw_rect(box, Display.SURFACE_SUB)
		host.draw_rect(box, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		label(host, box.position + Vector2(0, box.size.y * 0.5 + 5), "属性 I", 12, Display.DIM, box.size.x)

static func _draw_vital_bar(host: Node2D, box: Rect2, value: float, maximum: float, threshold: float, color: Color, pulse := 0.0) -> void:
	Display.segmented_bar(host, box, value / maxf(1.0, maximum), color, Color("242426"), 8, threshold, pulse)

static func _draw_pilot_ammo_bar(host: Node2D) -> void:
	var ax = host.pilot.x - 24.0
	var ay = host.pilot.y + 26.5
	var aw = 48.0
	var ah = 5.5
	host.draw_rect(Rect2(ax - 1.5, ay - 1.0, aw + 3.0, ah + 2.0), Color("0C0C0E", 0.90))
	var reloading = host.reload_left > 0.0
	var m_prog: float = 1.0 - host.reload_left / maxf(0.01, host.reload_duration) if reloading else (host.ammo - host.fuel_used / Circuit.SECONDS_PER_ROUND) / maxf(1.0, float(host.plan.capacity))
	m_prog = clampf(m_prog, 0.0, 1.0)
	var low_ammo = (not reloading and m_prog <= 0.25 and host.surge_free_ammo_t <= 0.0)
	var col = Display.MINT if host.surge_free_ammo_t > 0.0 else (Display.CYAN if reloading else (Display.RED if (low_ammo and int(host.elapsed * 10.0) % 2 == 0) else (Color("A78BFA") if host.plan.laser else Display.GOLD)))
	var segs = 1 if (reloading or host.plan.laser) else mini(10, maxi(4, int(host.plan.capacity)))
	Display.segmented_bar(host, Rect2(ax, ay, aw, ah), 1.0 if host.surge_free_ammo_t > 0.0 else m_prog, col, Color("242426"), segs, -1.0, host.elapsed if reloading else 0.0)
	if reloading:
		label(host, Vector2(ax - 8.0, ay - 3.0), "%.1fs" % host.reload_left, 9, Display.CYAN, aw + 16.0)
	elif host.surge_free_ammo_t > 0.0:
		label(host, Vector2(ax - 8.0, ay - 3.0), "∞", 10, Display.MINT, aw + 16.0)

static func _skill_hover_lines(host: Node2D) -> Dictionary:
	var info = host.active_skill_info()
	return {"basic": "[%s] %s · %s" % [String(info.branch).to_upper(), String(info.role), String(info.short)], "oc": String(info.desc)}

static func _draw_skill_hover_tooltip(host: Node2D, sk_r: Rect2, sk_col: Color) -> void:
	var tip_r = Rect2(sk_r.position.x, sk_r.position.y - 88, 396, 80)
	Display.porcelain_card(host, tip_r, sk_col)
	var info = host.active_skill_info()
	var lines = _skill_hover_lines(host)
	label(host, Vector2(tip_r.position.x + 12, tip_r.position.y + 20), "E · [%s] %s（纯技能独立机制 · 右键/E 释放）" % [String(info.branch).to_upper(), String(info.name)], 11, Display.EF_YELLOW)
	host.draw_string(host.font, Vector2(tip_r.position.x + 12, tip_r.position.y + 42), String(lines.basic), HORIZONTAL_ALIGNMENT_LEFT, tip_r.size.x - 24, 11, Display.INK_SLATE)
	host.draw_string(host.font, Vector2(tip_r.position.x + 12, tip_r.position.y + 64), String(lines.oc), HORIZONTAL_ALIGNMENT_LEFT, tip_r.size.x - 24, 10, Display.READ_BODY)

static func draw_combat_hud(host: Node2D) -> void:
	# 终末地纯中性深炭极简双轨顶栏（1px 结构线 + 暖黄焦点）
	host.draw_rect(Rect2(0, 0, 1280, 56), Color("141416", 0.96))
	host.draw_line(Vector2(0, 56), Vector2(1280, 56), Color(1.0, 1.0, 1.0, 0.14), 1.0)
	# 左上角机师双轨生命/护甲战术槽（点击或按 I 打开机师实时属性面板）
	var st_r = host.hud_stats_btn()
	var st_hov = st_r.has_point(host.get_global_mouse_position())
	var pod_border: Color = Display.RED if host.armor_break_flash > 0.0 else (Display.EF_YELLOW if st_hov else Color(1.0, 1.0, 1.0, 0.14))
	Display.chamfer_box(host, st_r, Color("242426") if st_hov else Display.PANEL, pod_border, 0.0, 1.3 if st_hov else 1.0, Display.EF_YELLOW if st_hov else host.char_data.accent)
	# 迷你立绘头像框
	var port_r = Rect2(st_r.position.x + 8, st_r.position.y + 5, 34, 34)
	host.draw_rect(port_r, Color("101012"))
	host.draw_rect(port_r, Color(Display.EF_YELLOW if st_hov else Display.CHAMPAGNE, 0.65), false, 1.0)
	var ptex = Roster.get_sprite(host.char_data)
	if ptex != null:
		host.draw_texture_rect(ptex, port_r.grow(-2), false)
	else:
		host.draw_circle(port_r.get_center(), 8.0, host.char_data.accent)
	# 上轨：青色脱战自动回甲（满甲/回甲中/等待倒计时）
	var vbar_x = st_r.position.x + 48.0
	var vbar_w = 136.0
	var armor_col = Color("76FFEA") if host.armor_regening else Display.CYAN
	_draw_vital_bar(host, Rect2(vbar_x, st_r.position.y + 8, vbar_w, 10), host.player_armor, host.player_max_armor, 0.80, armor_col, host.elapsed if host.armor_regening else 0.0)
	label(host, Vector2(vbar_x + vbar_w + 6, st_r.position.y + 18), "甲 %d/%d" % [ceili(host.player_armor), roundi(host.player_max_armor)], 11, armor_col)
	# 下轨：猩红核心生命条
	_draw_vital_bar(host, Rect2(vbar_x, st_r.position.y + 25, vbar_w, 10), host.player_hp, host.player_max_hp, 0.50, Display.RED, 0.0)
	label(host, Vector2(vbar_x + vbar_w + 6, st_r.position.y + 35), "血 %d/%d" % [host._display_hp(), roundi(host.player_max_hp)], 11, Color("FF8A9A"))
	# 副状态微条（极简暗炭标签）
	var dash_ready = host.dash_cd <= 0.01
	if host.phase == "combat" and not host.tutorial_mode:
		var bx = 26.0
		var dpill = Rect2(bx, host.FIELD.position.y + 8.0, 74.0, 20.0)
		var dcol = Display.INK_SLATE if dash_ready else Display.DIM
		host.draw_rect(dpill, Color("171719", 0.92))
		host.draw_rect(dpill, Color(1.0, 1.0, 1.0, 0.13), false, 1.0)
		if dash_ready:
			host.draw_rect(Rect2(dpill.position.x, dpill.position.y, 2.5, dpill.size.y), Display.CYAN)
		label(host, Vector2(dpill.position.x, dpill.position.y + 14.0), "冲刺 ✓" if dash_ready else "冲刺 %.1fs" % host.dash_cd, 10, dcol, dpill.size.x)
		bx += dpill.size.x + 6.0
		if host.armor_regening or host.armor_regen_wait > 0.0:
			var rpill = Rect2(bx, host.FIELD.position.y + 8.0, 76.0, 20.0)
			host.draw_rect(rpill, Color("171719", 0.92))
			host.draw_rect(rpill, armor_col, false, 1.0)
			label(host, Vector2(rpill.position.x, rpill.position.y + 14.0), "◇ 回甲中" if host.armor_regening else "回甲 %.1fs" % host.armor_regen_wait, 10, armor_col, rpill.size.x)
			bx += rpill.size.x + 6.0
		if host.is_steady_state():
			var sp_r = Rect2(bx, host.FIELD.position.y + 8.0, 96.0, 20.0)
			host.draw_rect(sp_r, Color("171719", 0.92))
			host.draw_rect(Rect2(sp_r.position.x, sp_r.position.y, 2.5, sp_r.size.y), Display.MINT)
			host.draw_rect(sp_r, Color(1.0, 1.0, 1.0, 0.13), false, 1.0)
			label(host, Vector2(sp_r.position.x, sp_r.position.y + 14.0), "稳态 +8%伤", 10, Display.MINT, sp_r.size.x)
			bx += sp_r.size.x + 6.0
		if host.hp_dmg_per_10 > 0.0:
			var tp_txt = "血怒 +%s%%伤" % host._buff_number(host.hp_to_dmg_bonus() * 100.0)
			var tp_w = clampf(host.font.get_string_size(tp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 18.0, 92.0, 148.0)
			var tp_r = Rect2(bx, host.FIELD.position.y + 8.0, tp_w, 20.0)
			host.draw_rect(tp_r, Color("1C1822", 0.92))
			host.draw_rect(Rect2(tp_r.position.x, tp_r.position.y, 2.5, tp_r.size.y), Display.IRIS)
			host.draw_rect(tp_r, Color(1.0, 1.0, 1.0, 0.13), false, 1.0)
			label(host, Vector2(tp_r.position.x, tp_r.position.y + 14.0), tp_txt, 10, Display.IRIS, tp_r.size.x)
			bx += tp_r.size.x + 6.0
		if host.surge_free_ammo_t > 0.0:
			var sf_r = Rect2(bx, host.FIELD.position.y + 8.0, 104.0, 20.0)
			host.draw_rect(sf_r, Display.EF_YELLOW)
			label(host, Vector2(sf_r.position.x, sf_r.position.y + 14.0), "无限弹 %.1fs" % host.surge_free_ammo_t, 10, Display.INK_DARK, sf_r.size.x)
			bx += sf_r.size.x + 6.0
		if not host.special_stage.is_empty():
			var sid = String(host.special_stage.get("id", ""))
			var ss_col: Color = host.special_stage.color
			var ss_meta = ""
			if sid == "bounty_blitz":
				var rem_c = 0
				for en in host.enemies:
					if String(en.get("kind", "")) == "courier" and float(en.hp) > 0.0:
						rem_c += 1
				ss_meta = " | 剩 %d 台" % rem_c if rem_c > 0 else " | 已清空"
			elif sid == "mirror_labyrinth":
				ss_meta = " | 折射+40%"
			elif sid == "laser_grid":
				ss_meta = " | 充能×2"
			elif sid == "overclock_arena":
				ss_meta = " | 充能球无限弹"
			elif sid == "swarm_tide":
				ss_meta = " | 2.5×清屏回弹"
			elif sid == "elite_frenzy":
				ss_meta = " | 掉率×2"
			elif sid == "hyper_rush":
				ss_meta = " | 疾速充能×1.8"
			elif sid == "titan_phalanx":
				ss_meta = " | 盾阵破爆"
			var ss_txt = "◇ %s%s" % [String(host.special_stage.name), ss_meta]
			var ss_w = clampf(host.font.get_string_size(ss_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 28.0, 152.0, 260.0)
			var ss_y = host.FIELD.position.y + (60.0 if (host.combo_count >= 2 and host.combo_timer > 0.0) else 12.0)
			var ss_r = Rect2(host.FIELD.end.x - ss_w - 14.0, ss_y, ss_w, 26.0)
			Display.chamfer_box(host, ss_r, Color("171719", 0.94), Color(1.0, 1.0, 1.0, 0.14), 0.0, 1.0, ss_col)
			label(host, Vector2(ss_r.position.x + 8.0, ss_r.position.y + 17.5), ss_txt, 11, Display.INK_SLATE, ss_r.size.x - 14.0)
	# 中央波次进度面板 + 万能核心 + 信用点 + 属性 I + 右上角难度等级
	var w_accent: Color = Display.EF_YELLOW if (host.endless_mode or host.phase == "shop") else (Display.MINT if host.phase == "hub" else host.diff_data.color)
	var w_box = Rect2(492, 8, 256, 40)
	Display.ef_panel(host, w_box, w_accent, false, 72.0, Display.CARD)
	var wave_lbl = "黑市安全屋 | 第 %d 波后" % host.wave if host.phase == "shop" else ("整备安全屋 | 第 %d 波后" % host.wave if host.phase == "hub" else ("新兵实战引导" if host.tutorial_mode else (("无尽 WAVE %d | 敌%d" % [host.wave, host.remaining_enemy_count()]) if host.endless_mode else ("WAVE %d/%d | 余敌 %d" % [host.wave, host.campaign_max_waves(), host.remaining_enemy_count()]))))
	label(host, Vector2(492, 33), wave_lbl, 14, Display.EF_YELLOW if (host.endless_mode or host.phase == "shop") else Display.INK_SLATE, 256)
	# 紫色万能核心计数 + 信用点计数器
	if host.wildcard_cores > 0 or host.phase == "shop":
		var wc_r = Rect2(780, 10, 88, 36)
		host.draw_rect(wc_r, Color("1D1924"))
		host.draw_rect(wc_r, Color(Display.IRIS, 0.72), false, 1.0)
		label(host, Vector2(780, 33), "✦ %d/%d" % [host.wildcard_cores, NlForge.WILDCARD_CORE_CAP], 13, Display.IRIS, 88)
	var g_r = Rect2(878, 10, 128, 36)
	host.draw_rect(g_r, Display.CARD)
	host.draw_rect(g_r, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	host.draw_rect(Rect2(g_r.position.x, g_r.position.y, 3.0, g_r.size.y), Display.EF_YELLOW)
	label(host, Vector2(878, 33), "%d G" % host.credits, 14, Display.EF_YELLOW, 128)
	# 属性入口 + 最右上角高对比难度标签
	_draw_stats_button(host, host.hud_stats_pill_btn())
	var df_r = Rect2(1116, 10, 144, 36)
	host.draw_rect(df_r, Display.CARD)
	host.draw_rect(df_r, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	host.draw_rect(Rect2(df_r.position.x, df_r.position.y, 3.5, df_r.size.y), host.diff_data.color)
	label(host, Vector2(1116, 33), host.diff_data.name, 12, Display.INK_SLATE, 144)
	# 前后双格主动技充能条（终末地暗炭仪 + 暖黄满能标识，绝不反白）
	if host.phase in ["combat", "hub", "shop"]:
		var sk_r = host.skill_hud_rect()
		var sk_full = host.skill_energy >= host.SKILL_COST_OVERCHARGE - host.SKILL_EPSILON
		var sk_basic = host.skill_energy >= host.SKILL_COST_BASIC - host.SKILL_EPSILON
		var sk_active = host.overdrive_t > 0.0 or not host.pylons.is_empty() or not host.skill_domes.is_empty() or not host.skill_vortexes.is_empty()
		var sk_col: Color = Display.EF_YELLOW if (sk_full or (sk_active and host.last_skill_overcharged)) else (host.char_data.accent if (sk_basic or sk_active) else Display.DIM)
		host.draw_rect(sk_r, Color("161618", 0.96))
		host.draw_rect(sk_r, sk_col if (sk_full or sk_basic) else Color(1.0, 1.0, 1.0, 0.14), false, 1.4 if sk_full else 1.0)
		host.draw_rect(Rect2(sk_r.position.x, sk_r.position.y, 3.5, sk_r.size.y), sk_col)
		var sk_prog = clampf(host.skill_energy / host.SKILL_ENERGY_MAX, 0.0, 1.0)
		var med_c = Vector2(sk_r.position.x + 26.0, sk_r.position.y + 24.0)
		host.draw_circle(med_c, 16.5, Color("1E1E21"))
		host.draw_arc(med_c, 16.5, 0.0, TAU, 24, Display.GRID, 2.0, true)
		var p1 = minf(sk_prog, 0.5)
		if p1 > 0.001:
			host.draw_arc(med_c, 16.5, -PI * 0.5, -PI * 0.5 + TAU * p1, 20, host.char_data.accent, 2.4, true)
		if sk_prog > 0.501:
			host.draw_arc(med_c, 16.5, PI * 0.5, PI * 0.5 + TAU * (sk_prog - 0.5), 20, Display.EF_YELLOW, 2.6, true)
		Display.skill_icon(host, String(host.char_data.get("id", "vanguard")), med_c, 9.5, sk_col if (sk_full or sk_basic or sk_active) else Display.DIM, host.elapsed)
		var kcap = Rect2(sk_r.position.x + 50.0, sk_r.position.y + 6.0, 20.0, 17.0)
		host.draw_rect(kcap, sk_col if (sk_full or sk_basic) else Display.CARD)
		label(host, Vector2(kcap.position.x, kcap.position.y + 12.5), "E", 10, Display.INK_DARK if (sk_full or sk_basic) else Display.DIM, kcap.size.x)
		var sk_info_hud = host.active_skill_info()
		label(host, Vector2(sk_r.position.x + 76.0, sk_r.position.y + 19.0), "[%s] %s" % [String(sk_info_hud.branch).to_upper(), String(sk_info_hud.name)], 13, Display.INK_SLATE)
		var st_pill = Rect2(sk_r.end.x - 76.0, sk_r.position.y + 5.0, 66.0, 18.0)
		var st_str = "超载 2/2" if sk_full else ("可放 1/2" if sk_basic else ("激活中" if sk_active else "%.0f%%" % (sk_prog * 100.0)))
		host.draw_rect(st_pill, Display.EF_YELLOW if sk_full else (Color("2A2616") if sk_basic else Display.CARD))
		if sk_basic and not sk_full:
			host.draw_rect(st_pill, Display.EF_YELLOW, false, 1.0)
		label(host, Vector2(st_pill.position.x, st_pill.position.y + 13.0), st_str, 10, Display.INK_DARK if sk_full else (Display.EF_YELLOW if sk_basic else Display.DIM), st_pill.size.x)
		# 前后两格充能条
		var bar_x = sk_r.position.x + 50.0
		var bar_y = sk_r.position.y + 28.0
		var gap_mid = 8.0
		var cell_w = (sk_r.size.x - 60.0 - gap_mid) * 0.5
		var cell_h = 11.0
		for ci in 2:
			var cx = bar_x + float(ci) * (cell_w + gap_mid)
			var cr = Rect2(cx, bar_y, cell_w, cell_h)
			var cfill: float = clampf((host.skill_energy - float(ci) * 2.0) * 0.5, 0.0, 1.0)
			var ccol: Color = Display.EF_YELLOW if (ci == 1 or sk_full) else host.char_data.accent
			var is_lit = cfill >= 0.999
			host.draw_rect(cr, Color("242426"))
			if cfill > 0.01:
				var fw = cell_w * cfill
				host.draw_rect(Rect2(cx, bar_y, fw, cell_h), Color(ccol, 1.0 if is_lit else 0.78))
		var mid_x = bar_x + cell_w + gap_mid * 0.5
		host.draw_line(Vector2(mid_x, bar_y - 2.0), Vector2(mid_x, bar_y + cell_h + 2.0), Display.EF_YELLOW if sk_basic else Display.DIM, 1.5)
		if sk_r.has_point(host.get_global_mouse_position()):
			_draw_skill_hover_tooltip(host, sk_r, sk_col)
		# 右上角连破计数脉冲条
		if host.phase == "combat" and host.combo_count >= 2 and host.combo_timer > 0.0:
			var cb_r = Rect2(host.FIELD.end.x - 196, host.FIELD.position.y + 12, 182, 42)
			var hot = host.combo_count >= 4
			var cb_col = Display.EF_YELLOW if hot else Display.INK_SLATE
			Display.chamfer_box(host, cb_r, Color("171719", 0.95), Color(1.0, 1.0, 1.0, 0.14), 0.0, 1.0, cb_col)
			label(host, Vector2(cb_r.position.x + 12, cb_r.position.y + 22), "×%d COMBO" % host.combo_count, 14, cb_col)
			label(host, Vector2(cb_r.end.x - 74, cb_r.position.y + 22), "速射+12%" if hot else "连破中", 11, Display.EF_YELLOW if hot else Display.DIM, 64)
			var cb_bar = Rect2(cb_r.position.x + 12, cb_r.end.y - 8, cb_r.size.x - 24, 4.0)
			host.draw_rect(cb_bar, Display.GRID)
			host.draw_rect(Rect2(cb_bar.position, Vector2(cb_bar.size.x * clampf(host.combo_timer / 4.2, 0.0, 1.0), cb_bar.size.y)), cb_col)
	# Boss / 指挥官专属顶栏血条
	for e in host.enemies:
		if e.kind == "boss":
			var br = Rect2(298, 72, 684, 48)
			var bcol: Color = Color("FF4D78") if e.phase2 else e.boss_accent
			Display.chamfer_box(host, br, Color("161618", 0.96), Color(1.0, 1.0, 1.0, 0.15), 0.0, 1.2, bcol)
			label(host, Vector2(316, 93), "%s  |  %s" % [e.boss_codename, e.boss_name], 13, Display.INK_SLATE, 276)
			var st_txt = host._boss_status(e)
			var is_b_brk = bool(e.get("titan", false)) and float(e.get("break_t", 0.0)) > 0.0
			var st_col = Display.EF_YELLOW if (is_b_brk or float(e.get("charge_t", 0.0)) > 0.0 or float(e.get("phase_invuln", 0.0)) > 0.0 or float(e.get("vuln_t", 0.0)) > 0.0 or float(e.get("seraph_over_t", 0.0)) > 0.0) else Display.CHAMPAGNE_INK
			host.draw_rect(Rect2(598, 77, 214, 20), Color("2D2812") if is_b_brk else Color("222225"))
			label(host, Vector2(598, 91), st_txt, 11, st_col, 214)
			label(host, Vector2(822, 93), "%d / %d" % [ceili(e.hp), roundi(e.max_hp)], 13, Display.EF_YELLOW, 144)
			var fill_r = Rect2(316, 102, 648, 9)
			Display.segmented_bar(host, fill_r, clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0), bcol, Color("242426"), 20)
			if e.boss_id == "overmind" and not e.phase2:
				var hx = fill_r.position.x + fill_r.size.x * 0.5
				host.draw_line(Vector2(hx, fill_r.position.y - 2.0), Vector2(hx, fill_r.end.y + 2.0), Display.EF_YELLOW, 2.0)
			if bool(e.get("titan", false)):
				# 铺屏巨像专属失衡击破条（蓄满 100% 瘫痪停火 4.5s/6.0s，受击 +50%）
				var brk_r = Rect2(316, 114, 648, 4.5)
				host.draw_rect(brk_r, Color("1E1E22"))
				if is_b_brk:
					var rem_r = clampf(float(e.break_t) / maxf(0.1, float(e.break_dur)), 0.0, 1.0)
					host.draw_rect(Rect2(brk_r.position, Vector2(brk_r.size.x * rem_r, brk_r.size.y)), Display.EF_YELLOW)
				elif float(e.get("break_immune_t", 0.0)) > 0.0:
					host.draw_rect(Rect2(brk_r.position, Vector2(brk_r.size.x * clampf(float(e.break_immune_t) / 2.5, 0.0, 1.0), brk_r.size.y)), Color("5A5D66"))
				else:
					var b_ratio = clampf(float(e.get("break_val", 0.0)) / maxf(1.0, float(e.get("break_max", 100.0))), 0.0, 1.0)
					var b_col = Color("F5A623") if b_ratio < 0.78 else Display.EF_YELLOW
					host.draw_rect(Rect2(brk_r.position, Vector2(brk_r.size.x * b_ratio, brk_r.size.y)), b_col)
				for bk in range(1, 4):
					var bx = brk_r.position.x + brk_r.size.x * float(bk) * 0.25
					host.draw_line(Vector2(bx, brk_r.position.y), Vector2(bx, brk_r.end.y), Color("111113"), 1.2)
			else:
				var gauge = float(e.shield_hp) / maxf(1.0, float(e.shield_max))
				var gcol = Display.CYAN
				if float(e.get("charge_t", 0.0)) > 0.0:
					gauge = clampf(float(e.charge_dmg) / maxf(1.0, float(e.max_hp) * 0.08), 0.0, 1.0)
					gcol = Display.EF_YELLOW
				if gauge > 0.001 or float(e.get("charge_t", 0.0)) > 0.0:
					host.draw_rect(Rect2(316, 114, 648, 3.5), Display.GRID)
					host.draw_rect(Rect2(316, 114, 648.0 * clampf(gauge, 0.0, 1.0), 3.5), gcol)
		elif e.kind == "commander":
			var cr = Rect2(396, 74, 488, 36)
			Display.chamfer_box(host, cr, Color("161618", 0.95), Color(1.0, 1.0, 1.0, 0.14), 0.0, 1.1, Display.EF_YELLOW)
			label(host, Vector2(412, 92), "PRISM COMMANDER  |  重装棱镜指挥官", 12, Display.EF_YELLOW)
			label(host, Vector2(786, 92), "%d / %d" % [ceili(e.hp), roundi(e.max_hp)], 12, Display.INK_SLATE)
			var cfill = Rect2(412, 98, 456, 6)
			Display.segmented_bar(host, cfill, clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0), Display.IRIS, Color("242426"), 14)
			if e.shield_hp > 0:
				host.draw_rect(Rect2(412, 106, 456.0 * e.shield_hp / e.shield_max, 2.8), Display.CYAN)
	# 横幅提示（终末地暗炭页签提示条）
	if host.banner_timer > 0.0 and host.banner_text != "":
		var in_room = host.phase in ["hub", "shop"]
		var bw = clampf(host.font.get_string_size(host.banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13 if in_room else 14).x + 48.0, 280.0, 760.0)
		var by = 66.0 if in_room else (128.0 if (host.is_boss_wave(host.wave) or host.is_midboss_wave(host.wave)) else 98.0)
		var rect = Rect2(640.0 - bw * 0.5, by, bw, 32.0 if in_room else 34.0)
		Display.ef_panel(host, rect, Display.EF_YELLOW if in_room else Display.CERULEAN, true, 68.0, Display.SURFACE_ELEV)
		label(host, Vector2(rect.position.x, rect.position.y + (21 if in_room else 22)), host.banner_text, 13 if in_room else 14, Display.INK_SLATE, rect.size.x)

static func draw_reward_overlay(host: Node2D) -> void:
	host.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.88))
	Display.contours(host, Rect2(0, 0, 1280, 720), 2042, 0.75, true)
	Display.section_bar(host, host.font, 160.0, 1120.0, 114.0, "第 %d 回合清空  |  战利品 3 选 1" % host.wave, "SUPPLY DROP", Display.EF_YELLOW, 22)
	label(host, Vector2(160, 148), "选择一项战利品补给（1 / 2 / 3）", 14, Display.DIM)
	var mp = host.get_global_mouse_position()
	for i in host.reward_choices.size():
		var item: Dictionary = host.reward_choices[i]
		var r = host.reward_card_rect(i)
		var hov = r.has_point(mp)
		var col: Color = item.color
		Display.ef_panel(host, r, Display.EF_YELLOW if hov else col, hov, 74.0, Color("222225") if hov else Display.PANEL, 10.0)
		if hov:
			Display.brackets(host, r.grow(4.0), Display.EF_YELLOW, 12.0, 2.0)
		var rtag = Rect2(r.position.x + 20, r.position.y + 20, 72, 24)
		host.draw_rect(rtag, Display.EF_YELLOW if hov else Color("242427"))
		host.draw_rect(rtag, Display.EF_YELLOW if hov else col, false, 1.0)
		label(host, Vector2(rtag.position.x, rtag.position.y + 16), item.rarity, 12, Display.INK_DARK if hov else col, 72)
		label(host, Vector2(r.end.x - 52, r.position.y + 36), "键 %d" % (i + 1), 12, Display.EF_YELLOW if hov else Display.DIM)
		label(host, Vector2(r.position.x + 20, r.position.y + 84), item.title, 20, Display.EF_YELLOW if hov else Display.INK_SLATE)
		label(host, Vector2(r.position.x + 20, r.position.y + 116), item.subtitle, 14, col)
		host.draw_line(Vector2(r.position.x + 20, r.position.y + 136), Vector2(r.end.x - 20, r.position.y + 136), Color(1.0, 1.0, 1.0, 0.12), 1.0)
		var notice = Roster.reward_cap_notice(host.board, host.blueprints, item, host.wildcard_cores)
		if notice.badge != "":
			label(host, Vector2(r.position.x + 98, r.position.y + 36), notice.badge, 11, Display.EF_YELLOW)
		var desc: String = notice.detail if notice.detail != "" else item.desc
		var dy = r.position.y + 166
		var line_s = ""
		for ch in desc:
			line_s += ch
			if host.font.get_string_size(line_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > r.size.x - 44:
				label(host, Vector2(r.position.x + 20, dy), line_s, 14, Display.READ_BODY)
				dy += 24
				line_s = ""
		if line_s != "":
			label(host, Vector2(r.position.x + 20, dy), line_s, 14, Display.READ_BODY)
		var cta = Rect2(r.position.x + 24, r.end.y - 54, r.size.x - 48, 36)
		var fg_r = Display.ef_button(host, cta, hov, false, "primary" if hov else "secondary", Display.EF_YELLOW, 6.0)
		label(host, Vector2(cta.position.x + (5.0 if hov else 0.0), cta.position.y + 24), "选择此补给", 15, fg_r, cta.size.x)

static func draw_intermission_left(host: Node2D) -> void:
	host.draw_rect(Rect2(0, 0, 808, 720), Display.BASE)
	var mp = host.get_global_mouse_position()
	var box = host.weapon_button(host.board.model)
	host.draw_rect(box, Display.CARD)
	host.draw_rect(box, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	host.draw_rect(Rect2(box.position.x, box.position.y, 3.5, box.size.y), Display.EF_YELLOW if host.plan.laser else Display.MINT)
	label(host, box.position + Vector2(0, 22), "◇ 星弧 · 专属激光" if host.plan.laser else "◇ 星弧 · 突击实弹", 13, Display.INK_SLATE, box.size.x)
	_draw_stats_button(host, host.intermission_stats_btn())
	var stats_width: float = host.intermission_stats_btn().position.x - box.end.x
	label(host, Vector2(box.end.x, 36), "HP %d/%d  |  甲 %d/%d  |  弹匣 %02d/%02d" % [host._display_hp(), roundi(host.player_max_hp), ceili(host.player_armor), roundi(host.player_max_armor), host.ammo, host.plan.capacity], 12, Display.TEXT, stats_width)
	if not host.inside:
		var fb = host.intermission_forge_btn()
		var fhov = fb.has_point(mp)
		var opened = host.can_use_forge()
		if opened:
			var fg_f = Display.ef_button(host, fb, fhov, false, "secondary", Display.IRIS, 5.0)
			label(host, fb.position + Vector2(4.0 if fhov else 0.0, 22), "商店制作台 N", 12, fg_f, fb.size.x)
		else:
			host.draw_rect(fb, Display.SURFACE_SUB)
			host.draw_rect(fb, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
			label(host, fb.position + Vector2(0, 22), "🔒 商店开放制作台", 12, Display.DIM, fb.size.x)
	if host.inside:
		return
	# 核心区 1：超大「即时试射调试舱」（A 骨哑光钛灰框 + 精密光学网格）
	Display.chamfer_box(host, host.TEST_BAY, Display.FIELD, Display.SOLAR if host.TEST_BAY.has_point(mp) else Display.BORDER, 0.0, 1.4)
	Display.grid(host, host.TEST_BAY.grow(-2), 32)
	# 试射舱顶部状态标牌 + 迷你靶场控靶钮（靶机数 / 巡逻开关）
	var bay_tag = Rect2(host.TEST_BAY.position.x + 12, host.TEST_BAY.position.y + 10, 188, 24)
	host.draw_rect(bay_tag, Color("18181A", 0.94))
	host.draw_rect(bay_tag, Display.BORDER, false, 1.0)
	host.draw_rect(Rect2(bay_tag.position.x, bay_tag.position.y, 3.0, bay_tag.size.y), Display.SOLAR)
	label(host, Vector2(bay_tag.position.x, bay_tag.position.y + 16), "试射舱 · WASD/Space/E/左键", 10, Display.PORCELAIN, 188)
	var bc_r = host.bench_target_count_rect()
	var bc_hov = bc_r.has_point(mp)
	var bc_fg = Display.ef_button(host, bc_r, bc_hov, false, "secondary", Display.EF_YELLOW, 3.0)
	label(host, Vector2(bc_r.position.x, bc_r.position.y + 16), "靶机:%d" % host.bench_target_count, 10, bc_fg, bc_r.size.x)
	var bm_r = host.bench_target_move_rect()
	var bm_hov = bm_r.has_point(mp)
	var bm_fg = Display.ef_button(host, bm_r, bm_hov, host.bench_targets_move, "tab", Display.EF_YELLOW, 0.0)
	label(host, Vector2(bm_r.position.x, bm_r.position.y + 16), "巡逻:%s" % ("开" if host.bench_targets_move else "关"), 10, bm_fg, bm_r.size.x)
	var dps_col = Display.SOLAR if host.bench_dps > 1.0 else Display.DIM
	var dps_tag = Rect2(host.TEST_BAY.end.x - 166, host.TEST_BAY.position.y + 10, 154, 24)
	host.draw_rect(dps_tag, Color("18181A", 0.94))
	host.draw_rect(dps_tag, Display.BORDER, false, 1.0)
	host.draw_rect(Rect2(dps_tag.position.x, dps_tag.position.y, 3.0, dps_tag.size.y), dps_col)
	label(host, Vector2(dps_tag.position.x, dps_tag.position.y + 16), "实时 DPS  %.1f" % host.bench_dps, 12, dps_col, 154)
	# 试射舱内迷你战术掩体柱 + 45° 折射镜（方便立刻测试反弹/偏折/索敌绕柱与平行红蓝光反弹合成超强紫光！）
	for ob in host.obstacles:
		var obr: Rect2 = ob
		host.draw_rect(Rect2(obr.position + Vector2(4, 6), obr.size), Color("07080A", 0.55))
		host.draw_rect(obr, Color("1E2228"))
		var top_r = Rect2(obr.position, Vector2(obr.size.x, maxf(6.0, obr.size.y - 6.0)))
		host.draw_rect(top_r, Color("292E36"))
		host.draw_rect(top_r.grow(-3.0), Color("323842"))
		host.draw_rect(top_r, Color(Display.EF_YELLOW, 0.62), false, 1.3)
	for m in host.mirrors:
		Roster.draw_mirror(host, m.a, m.b, host.elapsed, true)
	# 空闲时叠加轻柔实时弹道预览（严格裁剪在 TEST_BAY 内，绝不溢出下方卡片）
	if host.shots.is_empty() and host.beam_time <= 0.0 and is_instance_valid(host.panel_node):
		if host.plan.laser:
			var prev_beam = Beam.new()
			prev_beam.trace(host.plan, host.pilot, host.aim, 1.0, [], [], host.TEST_BAY, true, 1.0 / 60.0, host.obstacles, host.mirrors)
			Display.beam(host, prev_beam.paths, [], 6.5, host.elapsed, Vector2.ZERO, 1.0, 0.42, prev_beam.reflections)
		else:
			host.panel_node.sketch_gun(host.plan)
			var sk_shift = host.pilot - Vector2(199, 361)
			for pair in host.panel_node.sketch:
				var p_a: Vector2 = pair[0] + sk_shift
				var p_b: Vector2 = pair[1] + sk_shift
				if host.TEST_BAY.has_point(p_a) and host.TEST_BAY.has_point(p_b):
					var scol: Color = Fusion.COLORS.get(pair[2], Display.GOLD if host.plan.star else Display.MINT)
					host.draw_line(p_a, p_b, Color(scol, 0.36), 2.0, true)
	# 全息测试靶机与事件场域
	Display.draw_events(host, host.events, host.elapsed)
	for dm in host.skill_domes:
		Display.draw_skill_dome(host, dm.p, float(dm.radius), float(dm.life) / maxf(0.01, float(dm.max_life)), host.elapsed, bool(dm.overcharged))
	for vx in host.skill_vortexes:
		Display.draw_skill_vortex(host, host.pilot, float(vx.radius), float(vx.angle), float(vx.life) / maxf(0.01, float(vx.max_life)), bool(vx.overcharged))
	for e in host.enemies:
		var ep: Vector2 = e.p
		var fl: bool = float(e.flash) > 0.0
		Display.status_particles(host, ep, float(e.radius), e.get("ailments", {}), host.elapsed)
		Display.target(host, ep, float(e.radius), 75.0, fl, host.elapsed)
	# 试射舱内的实时激光/实弹/爆炸/链雷/飘字/技能特效
	for py in host.pylons:
		Roster.draw_prism_pylon(host, py, host.elapsed)
	for sl in host.slash_trails:
		var sa_b: float = clampf(float(sl.life) / maxf(0.01, float(sl.max_life)), 0.0, 1.0)
		var sl_oc_b: bool = bool(sl.get("overcharged", false))
		host.draw_line(sl.a, sl.b, Color(Display.GOLD if sl_oc_b else Display.RED, sa_b * 0.36), (32.0 if sl_oc_b else 22.0) * sa_b, true)
		host.draw_line(sl.a, sl.b, Color(Display.RED if sl_oc_b else Display.GOLD, sa_b * 0.90), (11.0 if sl_oc_b else 6.5) * sa_b, true)
		host.draw_line(sl.a, sl.b, Color(1, 1, 1, sa_b), 2.8 * sa_b, true)
	for burst in host.bursts:
		var bt: float = float(burst.time) / 0.25
		host.draw_circle(burst.p, host.BLAST_RADIUS, Color(Display.GOLD, bt * 0.14))
		host.draw_arc(burst.p, host.BLAST_RADIUS * (1.0 - bt * bt), 0, TAU, 36, Color(Display.GOLD, bt * 0.85), 2.2, true)
	if host.fade_t > 0.0 and not host.fade_paths.is_empty():
		Display.beam(host, host.fade_paths, [], host.fade_width, host.elapsed, Vector2.ZERO, 1.0, host.fade_t / 0.16)
	Display.beam(host, host.beam.paths, host.beam.contacts, host.beam_width, host.beam_time, Vector2.ZERO, 1.0, 1.0, host.beam.reflections)
	Display.beam_pulls(host, host.beam.pull_links, host.elapsed)
	Display.homing_pulls(host, host.shots, host.TEST_BAY, host.elapsed)
	host._draw_pylon_beams()
	host._draw_player_shots(host.TEST_BAY, true)
	host._draw_sparks()
	for rip in host.ripples:
		var rf: float = 1.0 - float(rip.life) / float(rip.max_life)
		host.draw_arc(rip.p, lerpf(6.0, float(rip.radius), rf), 0, TAU, 20, Color(rip.color, (1.0 - rf) * 0.85), 1.8, true)
	for gh in host.dash_ghosts:
		var ga_b = clampf(float(gh.life) / maxf(0.01, float(gh.max_life)), 0.0, 1.0)
		Roster.draw_character(host, host.char_data, Vector2(gh.p), float(gh.angle), host.plan.laser, host.elapsed, 0.94, 0.0, false, Color(host.char_data.accent, ga_b * 0.45), false)
	if host.overdrive_t > 0.0:
		host.draw_arc(host.pilot, 32.0 + sin(host.elapsed * 14.0) * 2.2, host.elapsed * 3.0, host.elapsed * 3.0 + TAU * 0.8, 24, Color(Display.MINT, 0.72), 2.0, true)
	Roster.draw_character(host, host.char_data, host.pilot, host.aim.angle(), host.plan.laser, host.elapsed, 0.96, host.cooldown, host.pilot_moving, Color.WHITE, true)
	_draw_pilot_ammo_bar(host)
	var pb_x = host.pilot.x - 24.0
	var pb_y = host.pilot.y + 34.5
	var sk_full_b = host.skill_energy >= host.SKILL_COST_OVERCHARGE - host.SKILL_EPSILON
	host.draw_rect(Rect2(pb_x - 1.5, pb_y - 1.0, 51.0, 6.4), Color("0C0C0E", 0.86))
	for pci in 2:
		var pcx = pb_x + float(pci) * 26.0
		var pfill: float = clampf((host.skill_energy - float(pci) * 2.0) * 0.5, 0.0, 1.0)
		var pcol: Color = Display.EF_YELLOW if (pci == 1 or sk_full_b) else host.char_data.accent
		host.draw_rect(Rect2(pcx, pb_y, 22.0, 4.2), Color("242426"))
		if pfill > 0.01:
			host.draw_rect(Rect2(pcx, pb_y, 22.0 * pfill, 4.2), pcol)
	for pop in host.popups:
		var pa = clampf(float(pop.life) / maxf(0.01, float(pop.max_life)), 0.0, 1.0)
		host.draw_string(host.font, pop.p, String(pop.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(pop.get("size", 11)), Color(pop.color, pa))
	if host.TEST_BAY.has_point(mp):
		host.draw_arc(mp, 8.0, 0, TAU, 18, Color(host.char_data.accent, 0.72), 1.2, true)
		host.draw_circle(mp, 1.8, Color.WHITE)
	if host.return_to_tutorial:
		var tip_r = Rect2(host.TEST_BAY.position.x + 14, host.TEST_BAY.end.y - 30, host.TEST_BAY.size.x - 28, 22)
		Display.chamfer_box(host, tip_r, Color("20180C", 0.94), Color(Display.GOLD, 0.80), 6.0, 1.2, Display.GOLD)
		label(host, Vector2(tip_r.position.x, tip_r.position.y + 15), "① 点右侧闪金芯片装入电路 → ② 按住左键在这里当场试射！ → ③ 点底部绿色按钮返回清场！", 11, Display.GOLD, tip_r.size.x)

	# 核心区 2：A 骨哑光 4 目标智能预测 + 当前共振 + 撤销
	if host.advisor_brief.is_empty():
		host.refresh_advisor()
	var acard = Rect2(46, 340, 716, 144)
	Display.chamfer_box(host, acard, Display.PANEL, Display.BORDER, 0.0, 1.2, Display.CHAMPAGNE)
	var res_list: Array = host.plan.get("resonances", [])
	if res_list.is_empty():
		var alm_hint = "点右侧闪青「✦触发共振」或点右边看全部配方"
		for prog in host.board.resonance_progress():
			if bool(prog.almost):
				alm_hint = "◇ 差 1 枚凑「%s」：%s" % [String(prog.name), String(prog.need)]
				break
		label(host, Vector2(60, 366), alm_hint, 11, Display.PORCELAIN)
	else:
		var rx = 60.0
		for r in res_list.slice(0, 3):
			var bonus_pct = roundi(float(r.get("dmg_bonus", 0.0)) * 100.0)
			var txt_r = "◇ %s +%d%%" % [r.name, bonus_pct]
			var rw = float(host.font.get_string_size(txt_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) + 14.0
			if rx + rw > 534.0:
				break
			host.draw_rect(Rect2(rx, 350, rw, 22), Display.CARD)
			host.draw_rect(Rect2(rx, 350, rw, 22), r.color, false, 1.0)
			label(host, Vector2(rx, 365), txt_r, 11, r.color, rw)
			rx += rw + 6.0
	var rgbtn = host.res_guide_btn()
	var rghov = rgbtn.has_point(mp)
	var rgfg = Display.ef_button(host, rgbtn, rghov, false, "secondary", Display.CERULEAN, 5.0)
	label(host, Vector2(rgbtn.position.x + (3.0 if rghov else 0.0), rgbtn.position.y + 18), "羁绊 %d/%d" % [res_list.size(), Circuit.RESONANCE_RECIPES.size()], 11, rgfg, rgbtn.size.x)
	var ubtn = host.undo_btn()
	var has_undo = not host.undo_snapshot.is_empty()
	var uhov = has_undo and ubtn.has_point(mp)
	if has_undo:
		var ufg = Display.ef_button(host, ubtn, uhov, false, "secondary", Display.EF_YELLOW, 5.0)
		label(host, Vector2(ubtn.position.x + (3.0 if uhov else 0.0), ubtn.position.y + 18), "↩ 撤销", 12, ufg if uhov else Display.EF_YELLOW, ubtn.size.x)
	else:
		host.draw_rect(ubtn, Display.SURFACE_SUB)
		host.draw_rect(ubtn, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		label(host, Vector2(ubtn.position.x, ubtn.position.y + 18), "↩ 撤销", 12, Display.DIM, ubtn.size.x)
	# 4 种策略目标智能预测按钮（全员暖黄悬停，零反白）
	var adv_open = host.is_predict_unlocked()
	var rec_gi = host.recommended_goal_idx_for_wave(host.wave + 1)
	var g_cols = [Display.EF_YELLOW, Display.CYAN, Display.IRIS, Display.MINT]
	var g_subs = ["高伤暴击·分裂", "索敌反弹·穿甲", "链雷爆炸·命散", "快换扩容·速射"]
	for gi in Circuit.PREDICT_GOALS.size():
		var gd: Dictionary = Circuit.PREDICT_GOALS[gi]
		var gr = host.predict_goal_btn(gi)
		var gh = gr.has_point(mp) and adv_open
		var gcol: Color = g_cols[gi] if adv_open else Display.GRID
		var gsel = adv_open and (gi == host.predict_goal_idx)
		if adv_open:
			var gfg = Display.ef_button(host, gr, gh, false, "secondary", gcol, 5.0)
			if gsel and not gh:
				host.draw_rect(gr, Display.EF_YELLOW, false, 1.4)
			if gi == rec_gi:
				var rtag = Rect2(gr.end.x - 44, gr.position.y - 8, 42, 15)
				host.draw_rect(rtag, Display.EF_YELLOW)
				label(host, Vector2(rtag.position.x, rtag.position.y + 11), "推荐", 9, Display.INK_DARK, rtag.size.x)
			label(host, Vector2(gr.position.x, gr.position.y + 22), String(gd.label), 13, gfg, gr.size.x)
			label(host, Vector2(gr.position.x, gr.position.y + 41), g_subs[gi], 10, Color("3A3820") if gh else Display.DIM, gr.size.x)
		else:
			host.draw_rect(gr, Display.SURFACE_SUB)
			host.draw_rect(gr, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
			label(host, Vector2(gr.position.x, gr.position.y + 22), String(gd.label), 13, Display.DIM, gr.size.x)
			label(host, Vector2(gr.position.x, gr.position.y + 41), "解锁14模块开启", 10, Color("606064"), gr.size.x)
	var next_w_lbl = ("无尽第 %d 波" % (host.wave + 1)) if host.endless_mode else ("第 %d/%d 波" % [host.wave + 1, host.campaign_max_waves()])
	var rec_name: String = String(Circuit.PREDICT_GOALS[rec_gi].label)
	label(host, Vector2(60, 464), "下波预告（%s）：%s | 推荐「%s」" % [next_w_lbl, String(host.advisor_brief.get("threat", "常规敌群")), rec_name], 12, Display.CHAMPAGNE_INK)

	# 仅在触发状态提示或悬停锁定制作台时显示反馈卡，平时彻底留白
	var guide = ""
	if not host.can_use_forge() and (host.intermission_forge_btn().has_point(mp) or host.tip.begins_with("实验制品制作台")):
		guide = "制作台仅在每 3 波黑市安全屋开放"
	elif host.banner_timer > 0.0 and host.banner_text == host.tip and host.tip != "":
		guide = host.tip
	if guide != "":
		var tip_card = Rect2(46, 514, 716, 44)
		Display.ef_panel(host, tip_card, Display.EF_YELLOW, false, 64.0, Display.SURFACE_ELEV)
		label(host, tip_card.position + Vector2(0, 27), guide, 12, Display.CHAMPAGNE_INK, tip_card.size.x)
	# 底部主出击按钮（终末地暖黄主 CTA）
	var nb = host.next_wave_button()
	var can_go: bool = host.board.can_fire()
	var nhov = nb.has_point(mp) and can_go
	var tut_ready_go = host.return_to_tutorial and host.tutorial.modified_weapon and can_go
	var go_lbl = "返回黑市安全屋  ←" if host.return_to_shop else ("返回整备安全屋  ←" if host.return_to_hub else (("★ 改装完成！返回引导战区试射  ←" if tut_ready_go else "返回引导战区  ←") if host.return_to_tutorial else ("进入第 %d 回合  →" % (host.wave + 1))))
	if can_go:
		Display.solid_cta(host, nb, nhov or (tut_ready_go and int(host.elapsed * 4.0) % 2 == 0), Display.EF_YELLOW)
		label(host, Vector2(nb.position.x + (6.0 if nhov else 0.0), nb.position.y + 33), go_lbl, 15 if tut_ready_go else 17, Display.INK_DARK, nb.size.x)
	else:
		host.draw_rect(nb, Color("29181A"))
		host.draw_rect(nb, Display.RED, false, 1.4)
		label(host, Vector2(nb.position.x, nb.position.y + 33), "电力过载 · 请先减负", 16, Display.RED, nb.size.x)

static func draw_end_overlay(host: Node2D) -> void:
	host.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.90))
	var win = (host.phase == "victory")
	if host.debrief_report.is_empty():
		host.build_debrief(win)
	var accent = Display.EF_YELLOW if win else Display.RED
	var card = Rect2(226, 72, 828, 574)
	host.draw_rect(card, Display.PANEL)
	host.draw_rect(card, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	Display.stripe_band(host, Rect2(card.position.x + 1, card.position.y + 1, card.size.x - 2, 100), Color(1.0, 1.0, 1.0, 0.035), 9.0)
	# 顶部标题 + 六角评级徽章
	label(host, Vector2(card.position.x + 34, 126), "行动完成 | %s已摧毁" % Roster.BOSS_ARCHETYPES[host.campaign_boss_id].name if win else "机体过载", 26, accent)
	label(host, Vector2(card.position.x + 34, 156), "%s   |   %s   |   用时 %.1fs" % [host.char_data.name, host.diff_data.name, host.run_time], 13, Display.DIM)
	var grade: String = String(host.debrief_report.get("grade", "A"))
	var gcol = Display.EF_YELLOW if grade in ["S+", "S"] else (Display.CYAN if grade == "A" else Display.TEXT)
	var gc = Vector2(card.end.x - 74, 128)
	var ghex = PackedVector2Array()
	for k in 6:
		ghex.append(gc + Vector2.from_angle(host.elapsed * 0.45 + k * TAU / 6.0) * 34.0)
	host.draw_colored_polygon(ghex, Color("1A1A1D", 0.96))
	ghex.append(ghex[0])
	host.draw_polyline(ghex, gcol, 2.0, true)
	host.draw_arc(gc, 40.0, -host.elapsed * 0.9, -host.elapsed * 0.9 + TAU * 0.72, 24, Color(gcol, 0.55), 1.3, true)
	label(host, Vector2(gc.x - 28, gc.y + 10), grade, 26 if grade.length() <= 1 else 22, gcol, 56)

	# 4 枚终末地遥测看板
	var stats = [
		["抵达回合", "%d / %d" % [host.wave, host.campaign_max_waves()], Display.INK_SLATE],
		["总计击破", "%d 台" % host.kills, Display.CYAN],
		["实时均伤", "%.1f DPS" % float(host.debrief_report.get("avg_dps", 0.0)), Display.MINT],
		["核心晶体", "+✦ %d" % host.last_shards_earned, Display.EF_YELLOW]
	]
	for i in 4:
		var tile = Rect2(260 + i * 194, 182, 180, 74)
		var scol: Color = stats[i][2]
		Display.ef_panel(host, tile, scol, false, 44.0, Display.SURFACE_ELEV)
		label(host, Vector2(tile.position.x, tile.position.y + 24), stats[i][0], 11, Display.DIM, tile.size.x)
		label(host, Vector2(tile.position.x, tile.position.y + 54), stats[i][1], 18, scol, tile.size.x)

	# 可视化输出构成条（实弹 / 激光 / 主动技）+ ECHO AI 复盘卡片
	var dbox = Rect2(260, 272, 760, 276)
	Display.ef_panel(host, dbox, Display.EF_YELLOW, false, 88.0, Display.SURFACE_ELEV)
	Display.section_bar(host, host.font, 280.0, 1000.0, 302.0, "战后复盘与伤害构成", "ECHO DEBRIEF", Display.EF_YELLOW, 14)
	var tot_d = maxf(1.0, host.total_damage)
	var p_pct = clampf(host.proj_damage / tot_d, 0.0, 1.0)
	var l_pct = clampf(host.laser_damage / tot_d, 0.0, 1.0)
	var s_pct = clampf(host.skill_damage / tot_d, 0.0, 1.0)
	var bar_r = Rect2(280, 316, 720, 14)
	host.draw_rect(bar_r, Color("2A2A2D"))
	var bx = bar_r.position.x
	for seg in [[p_pct, Display.MINT], [l_pct, Display.CYAN], [s_pct, Display.IRIS]]:
		var sw = bar_r.size.x * float(seg[0])
		if sw > 1.0:
			host.draw_rect(Rect2(bx, bar_r.position.y, sw, bar_r.size.y), seg[1])
			bx += sw
	label(host, Vector2(280, 348), "■ 实弹 %d%%    ■ 激光 %d%%    ■ 主动技 %d%%    |    总伤 %.0f" % [roundi(p_pct * 100), roundi(l_pct * 100), roundi(s_pct * 100), host.total_damage], 12, Display.READ_BODY)
	label(host, Vector2(280, 372), "沙盒遥测：  " + String(host.debrief_report.get("sandbox_line", "")), 12, Display.DIM)
	host.draw_line(Vector2(280, 388), Vector2(1000, 388), Color(1.0, 1.0, 1.0, 0.12), 1.0)
	label(host, Vector2(280, 412), "AI 战术改进建议", 13, Display.EF_YELLOW)
	var iy = 440
	for ins in host.debrief_report.get("insights", []):
		label(host, Vector2(288, iy), "▸  " + String(ins), 13, Display.TEXT)
		iy += 28
	if not host.newly_unlocked_achs.is_empty():
		host.draw_rect(Rect2(280, 506, 720, 30), Display.CHAMPAGNE_SOFT)
		host.draw_rect(Rect2(280, 506, 3.0, 30), Display.EF_YELLOW)
		label(host, Vector2(292, 526), "◆ 本局新解锁成就：" + " / ".join(host.newly_unlocked_achs), 12, Display.CHAMPAGNE_INK)

	var mp = host.get_global_mouse_position()
	if win:
		var btns = [["进入无尽过载 (%d+) →" % (host.campaign_max_waves() + 1), "primary", Display.EF_YELLOW], ["再来一局", "secondary", Display.MINT], ["返回主界面", "secondary", Display.DIM]]
		for i in 3:
			var br = host.end_button(i)
			var hov = br.has_point(mp)
			var fg_e = Display.ef_button(host, br, hov, false, btns[i][1], btns[i][2], 6.0)
			label(host, Vector2(br.position.x + (5.0 if hov else 0.0), br.position.y + 29), btns[i][0], 15, fg_e, br.size.x)
	else:
		for i in 2:
			var br = host.end_button(i)
			var hov = br.has_point(mp)
			var primary = (i == 0)
			var fg_d = Display.ef_button(host, br, hov, false, "primary" if primary else "secondary", Display.EF_YELLOW, 6.0)
			label(host, Vector2(br.position.x + (5.0 if hov else 0.0), br.position.y + 30), "再来一局" if primary else "返回主界面", 16, fg_d, br.size.x)

static func draw_guide_bar(host: Node2D, c: CanvasItem) -> void:
	var msg = ""
	var step_tag = ""
	if host.phase == "combat" and not host.guide_done.combat:
		step_tag = "引导 1/3"
		msg = "WASD 移动走位 · 左键射击 · R 换弹 · 善用障碍掩体挡住敌人狙击线与弹幕"
	elif host.phase == "intermission" and not host.inside and not host.guide_done.intermission:
		step_tag = "引导 2/3"
		msg = "右侧改完芯片直接在左上试射舱按住左键试枪！下方 4 种智能预测一键换构筑，Q 改整枪"
	elif host.phase == "intermission" and host.inside and not host.guide_done.gun:
		step_tag = "引导 3/3"
		msg = "右侧 12 枚枪械件直接单点一键自动归位（再点卸下，速射/慢射互换），Q 返回弹道板"
	if msg == "":
		return
	var bar = host.guide_bar_rect()
	Display.ef_panel(c, bar, Display.EF_YELLOW, false, 78.0, Color("171719", 0.96), 6.0)
	var py = bar.position.y + (bar.size.y - 22) * 0.5
	c.draw_rect(Rect2(bar.position.x + 10, py, 74, 22), Display.EF_YELLOW)
	c.draw_string(host.font, Vector2(bar.position.x + 10, py + 16), step_tag, HORIZONTAL_ALIGNMENT_CENTER, 74, 12, Display.INK_DARK)
	c.draw_string(host.font, Vector2(bar.position.x + 94, py + 16), msg, HORIZONTAL_ALIGNMENT_LEFT, bar.size.x - 196, 12, Display.TEXT)
	var db = host.guide_dismiss_btn()
	var hov = db.has_point(host.get_global_mouse_position())
	var fg_db = Display.ef_button(c, db, hov, false, "secondary", Display.EF_YELLOW, 4.0)
	c.draw_string(host.font, Vector2(db.position.x, db.position.y + 18), "知道了", HORIZONTAL_ALIGNMENT_CENTER, db.size.x, 12, fg_db)

static func draw_stats_overlay(host: Node2D, c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.88))
	var card = host.STATS_CARD
	var st: Dictionary = host.get_player_stats_snapshot()
	var is_tut_s3: bool = host.tutorial_mode and host.tutorial.stage == 3
	if is_tut_s3:
		var tbar = Rect2(268, 16, 744, 36)
		Display.ef_panel(c, tbar, Display.EF_YELLOW, true, 88.0, Display.SURFACE_ELEV)
		c.draw_string(host.font, Vector2(tbar.position.x, tbar.position.y + 23), "引导 4/6：查看下方暖金「主动技实时解析」与芯片加成，随后按 I / Esc 或点关闭继续！", HORIZONTAL_ALIGNMENT_CENTER, tbar.size.x, 12, Display.INK_SLATE)
	c.draw_rect(card, Display.PANEL)
	c.draw_rect(card, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	var mp = host.get_global_mouse_position()
	var tabs = ["机师属性  &  主动技", "本局已选 Buff（%d 项）" % st.buff_entries.size()]
	for i in 2:
		var tab = host.stats_tab_btn(i)
		var active = i == host.stats_tab
		var locked = is_tut_s3 and i == 1
		var hov = not locked and tab.has_point(mp)
		var tfg = Display.ef_button(c, tab, hov, active, "tab", Display.EF_YELLOW, 0.0)
		c.draw_string(host.font, tab.position + Vector2(0, 22), ("🔒 " if locked else "") + tabs[i], HORIZONTAL_ALIGNMENT_CENTER, tab.size.x, 14, Display.DIM if locked else tfg)
	var wave_desc = ("无尽第 %d 波" % int(st.wave)) if host.endless_mode else ("第 %d / %d 波" % [int(st.wave), int(st.max_waves)])
	c.draw_string(host.font, Vector2(card.position.x, 126), "%s  ◇  %s  ◇  %s  ·  %d G  ·  万能核心 ×%d/%d" % [st.char_name, st.diff_name, wave_desc, int(st.credits), int(st.get("wildcard_cores", 0)), NlForge.WILDCARD_CORE_CAP], HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 12, Display.DIM)
	c.draw_line(Vector2(244, 140), Vector2(1036, 140), Display.BORDER, 1.0)
	var cb = host.stats_close_btn()
	var chov = cb.has_point(mp)
	Display.solid_cta(c, cb, chov, Display.SOLAR)
	c.draw_string(host.font, cb.position + Vector2(0, 25), "关闭面板  (I / Esc)", HORIZONTAL_ALIGNMENT_CENTER, cb.size.x, 14, Display.INK_DARK)
	if host.stats_tab == 1:
		_draw_buff_page(host, c, st)
		return
	# 左栏：B 润瓷白机师体能数据表
	var lbox = Rect2(244, 154, 386, 250)
	Display.porcelain_card(c, lbox, Display.CERULEAN, 36.0)
	c.draw_string(host.font, Vector2(lbox.position.x + 16, lbox.position.y + 24), "01  机师体能与局内增益", HORIZONTAL_ALIGNMENT_LEFT, 350, 13, Display.INK_SLATE)
	var regen_status = "回甲中" if st.armor_regening else ("剩 %.2fs" % st.armor_regen_wait if st.armor_regen_wait > 0 else "就绪")
	var left_rows = [
		["生命 / 护甲", "HP %d/%d  ·  甲 %d/%d" % [host._display_hp(), roundi(st.max_hp), ceili(st.armor), roundi(st.max_armor)], Display.INK_SLATE],
		["回甲等待", "%.2fs  ·  %s" % [st.armor_regen_delay, regen_status], Display.CERULEAN],
		["移动速度", "%d px/s" % roundi(float(st.move_speed)), Display.INK_SLATE],
		["满甲稳态", "激活 (+8%伤/+5%移速)" if st.steady_state_active else "需护甲≥80% 且生命≥50%", Display.MINT if st.steady_state_active else Display.INK_MUTED],
		["耐久转伤（泰坦血怒）", "+%s%% 伤害 (每10耐久+%s%%)" % [host._buff_number(st.hp_dmg_bonus_pct), host._buff_number(st.hp_dmg_per_10 * 100.0)] if st.hp_dmg_per_10 > 0 else "未获取", Display.IRIS if st.hp_dmg_per_10 > 0 else Display.INK_MUTED],
		["有效伤害倍率", "%d%%" % int(st.damage_mult_pct), Display.CHAMPAGNE_INK],
		["射速 / 蓄能倍率", "%d%%" % int(st.fire_rate_pct), Display.CERULEAN],
		["实际换弹用时", "%.2f s" % float(st.reload_s), Display.INK_SLATE],
		["相位冲刺冷却", "%.2f s" % float(st.dash_cd_s), Display.CERULEAN],
		["主动技双格充能", "%.1f/2格 · 满充%.1fs" % [float(st.get("skill_energy", 4.0)) * 0.5, float(st.skill_cd_s)], Display.CHAMPAGNE_INK if float(st.get("skill_energy", 0.0)) >= 3.99 else Display.IRIS],
		["击破回血（纳米汲取）", "+%.0f HP / 击破" % float(st.lifesteal) if float(st.lifesteal) > 0.0 else "未获取", Display.MINT if float(st.lifesteal) > 0.0 else Display.INK_MUTED],
		["额外核心供电", "+%d W（上限 %d W）" % [int(st.bonus_watts), int(st.limit)], Display.CHAMPAGNE_INK]
	]
	for ri in left_rows.size():
		var ry = lbox.position.y + 54 + ri * 17
		c.draw_string(host.font, Vector2(lbox.position.x + 16, ry), left_rows[ri][0], HORIZONTAL_ALIGNMENT_LEFT, 146, 12, Display.INK_MUTED)
		c.draw_string(host.font, Vector2(lbox.position.x + 158, ry), left_rows[ri][1], HORIZONTAL_ALIGNMENT_RIGHT, 204, 12, left_rows[ri][2])
	# 右栏：B 润护眼雾钛武器参数表
	var rbox = Rect2(650, 154, 386, 250)
	Display.porcelain_card(c, rbox, Display.CHAMPAGNE, 36.0)
	c.draw_string(host.font, Vector2(rbox.position.x + 16, rbox.position.y + 24), "02  当前武装：%s" % String(st.weapon_name), HORIZONTAL_ALIGNMENT_LEFT, 350, 13, Display.INK_SLATE)
	var right_rows = [
		["理论综合 DPS", "%.1f / s" % float(st.eff_dps), Display.CHAMPAGNE_INK],
		["单发伤 / 齐射数", ("持续光束" if host.plan.laser else "%.1f 伤 × %d 发" % [float(st.shot_dmg), int(st.rays)]), Display.MINT],
		["射击间隔 / 弹匣", "%.2f s  ·  %d 发" % [float(st.interval_s), int(st.capacity)], Display.INK_SLATE],
		["有效射程", "%d px" % int(st.reach_px), Display.CERULEAN],
		["核心供电", "%d / %d W（%s核心）" % [int(st.power), int(st.limit), String(st.core_name)], Display.MINT if int(st.power) <= int(st.limit) else Display.RED],
		["暴击率 / 穿透", "%d%% 暴击  ·  穿透 %d 次" % [int(st.crit_pct), int(st.pierce)], Display.CHAMPAGNE_INK if int(st.crit_pct) > 0 else Display.INK_MUTED],
		["战术特效", "偏折%d · 穿甲%d · 反弹%d · 链雷%d" % [int(host.plan.get("turn_level", 0)), int(st.armor_pierce), int(st.ricochet), int(st.chain_lightning)], Display.CERULEAN],
		["已获取枪械配件", "%d / %d 件（其余靠掉落/黑市）" % [int(st.owned_gun_parts), int(st.total_gun_parts)], Display.INK_SLATE]
	]
	for ri in right_rows.size():
		var ry = rbox.position.y + 58 + ri * 21
		c.draw_string(host.font, Vector2(rbox.position.x + 16, ry), right_rows[ri][0], HORIZONTAL_ALIGNMENT_LEFT, 145, 12, Display.INK_MUTED)
		c.draw_string(host.font, Vector2(rbox.position.x + 158, ry), right_rows[ri][1], HORIZONTAL_ALIGNMENT_RIGHT, 212, 12, right_rows[ri][2])
	var res_arr: Array = st.resonances
	var rnames: Array[String] = []
	for r in res_arr:
		rnames.append("◇" + String(r.name))
	_stats_line(host, c, rbox.position.x + 16, rbox.end.y - 14, 354, "激活共振：" + (" ".join(rnames) if not rnames.is_empty() else "无（改装串联共振可大幅增伤）"), Display.MINT if not rnames.is_empty() else Display.INK_MUTED, 11)
	# 下栏：B 润暖香槟护眼主动技实时解析卡
	var detail = Rect2(244, 416, 792, 182)
	if is_tut_s3:
		Display.brackets(c, detail.grow(5.0), Display.SOLAR, 14.0, 2.4)
	Display.porcelain_card(c, detail, Display.CHAMPAGNE, 44.0, Display.SURFACE_WARM)
	var ic_c = Vector2(detail.position.x + 28, detail.position.y + 22)
	c.draw_circle(ic_c, 13.0, Color(Display.CHAMPAGNE, 0.22))
	Display.skill_icon(c, String(host.char_data.get("id", "vanguard")), ic_c, 9.0, Display.CHAMPAGNE_INK, host.elapsed)
	_stats_line(host, c, detail.position.x + 50, detail.position.y + 28, 310, "主动技实时解析  ◇  %s" % String(st.skill_name), Display.INK_SLATE, 15)
	var pills = [
		["伤害 ×%.2f" % float(st.skill_dmg_scale), Display.CHAMPAGNE_INK, float(st.skill_dmg_scale) > 1.01],
		["射程 ×%.2f" % float(st.skill_range_scale), Display.CERULEAN, float(st.skill_range_scale) > 1.01],
		["频率 ×%.2f" % float(st.skill_rate_scale), Display.MINT, float(st.skill_rate_scale) > 1.01]
	]
	for pi in 3:
		var pr = Rect2(detail.end.x - 366.0 + float(pi) * 118.0, detail.position.y + 10.0, 108.0, 24.0)
		var active_p: bool = bool(pills[pi][2])
		c.draw_rect(pr, Display.SURFACE_ELEV if active_p else Display.SURFACE_SUB)
		c.draw_rect(pr, pills[pi][1] if active_p else Display.PORCELAIN_BORDER, false, 1.1)
		c.draw_string(host.font, Vector2(pr.position.x, pr.position.y + 16.5), String(pills[pi][0]), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 11, pills[pi][1] if active_p else Display.INK_MUTED)
	var bcard = Rect2(detail.position.x + 16, detail.position.y + 52, 372, 36)
	var ocard = Rect2(detail.position.x + 404, detail.position.y + 52, 372, 36)
	c.draw_rect(bcard, Display.SURFACE_SUB)
	c.draw_rect(bcard, Display.PORCELAIN_BORDER, false, 1.0)
	c.draw_rect(Rect2(bcard.position.x, bcard.position.y, 3.5, bcard.size.y), Display.CERULEAN)
	c.draw_rect(ocard, Color("2E291E"))
	c.draw_rect(ocard, Color(Display.CHAMPAGNE, 0.72), false, 1.1)
	c.draw_rect(Rect2(ocard.position.x, ocard.position.y, 3.5, ocard.size.y), Display.CHAMPAGNE)
	_stats_line(host, c, bcard.position.x + 12, bcard.position.y + 23, bcard.size.x - 24, "前格基础：" + String(st.skill_basic_text), Display.INK_SLATE, 12)
	_stats_line(host, c, ocard.position.x + 12, ocard.position.y + 23, ocard.size.x - 24, "双格超载：" + String(st.skill_overcharge_text), Display.CHAMPAGNE_INK, 12)
	_stats_line(host, c, detail.position.x + 18, detail.position.y + 110, 420, "继承词条：" + String(st.skill_traits_label), Display.IRIS, 12)
	_stats_line(host, c, detail.position.x + 450, detail.position.y + 110, 328, host.CHARGE_RULE, Display.CHAMPAGNE_INK, 11)
	var src_rows: Array[String] = ["", ""]
	for source in st.skill_sources:
		if String(source).begins_with("继承"):
			continue
		var ridx: int = 0 if src_rows[0].length() <= src_rows[1].length() else 1
		var prefix = "芯片加成：" if ridx == 0 else "协同来源："
		src_rows[ridx] += ("   ｜   " if src_rows[ridx] != "" else prefix) + String(source)
	if src_rows[0] == "":
		src_rows[0] = "芯片加成：尚未激活强化（装入加速/重弹/分裂/暴击/穿甲/速射/高速等均可实时强化技能，不触发芯片特效）"
	_stats_line(host, c, detail.position.x + 18, detail.position.y + 136, 756, src_rows[0], Display.READ_BODY, 12)
	if src_rows[1] != "":
		_stats_line(host, c, detail.position.x + 18, detail.position.y + 160, 756, src_rows[1], Display.MINT, 12)

static func _draw_buff_page(host: Node2D, c: CanvasItem, st: Dictionary) -> void:
	var entries: Array = st.buff_entries
	var sums: Dictionary = st.buff_totals
	var summary = "共 %d 次  |  供电 +%dW  |  伤害 +%s%%  |  生命上限 +%d  |  护甲上限 +%d  |  回甲等待 %ss  |  移速 +%s%%" % [
		st.buff_total_picks, int(sums.get("watts", 0)), host._buff_number(sums.get("dmg_pct", 0.0)),
		int(sums.get("max_hp", 0)), int(sums.get("max_armor", 0)), host._buff_number(sums.get("armor_delay_delta", 0.0)),
		host._buff_number(sums.get("move_pct", 0.0))]
	Display.ef_panel(c, Rect2(244, 152, 792, 36), Display.EF_YELLOW, false, 84.0, Display.SURFACE_ELEV)
	c.draw_string(host.font, Vector2(244, 175), summary, HORIZONTAL_ALIGNMENT_CENTER, 792, 13, Display.CHAMPAGNE_INK)
	if entries.is_empty():
		c.draw_string(host.font, Vector2(244, 372), "本局还没有选取强化", HORIZONTAL_ALIGNMENT_CENTER, 792, 19, Display.TEXT)
		c.draw_string(host.font, Vector2(244, 406), "领取战利品或购买黑市强化后，可在这里查看累计效果。", HORIZONTAL_ALIGNMENT_CENTER, 792, 14, Display.DIM)
		return
	var first = host.stats_buff_page * host.BUFF_PAGE_SIZE
	for i in mini(host.BUFF_PAGE_SIZE, entries.size() - first):
		var entry: Dictionary = entries[first + i]
		var box = Rect2(244 + (i % 2) * 406, 200 + (i / 2) * 95, 386, 85)
		var col: Color = entry.color
		Display.ef_panel(c, box, col, false, 56.0, Display.SURFACE_ELEV)
		_stats_line(host, c, box.position.x + 16, box.position.y + 30, 240, "%s ×%d" % [entry.title, entry.count], col, 16)
		var badge = Rect2(box.end.x - 116, box.position.y + 11, 102, 24)
		c.draw_rect(badge, Color("262629"))
		c.draw_rect(badge, Color(col, 0.65), false, 1.0)
		c.draw_string(host.font, badge.position + Vector2(0, 17), entry.rarity, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 11, col)
		_stats_line(host, c, box.position.x + 16, box.position.y + 62, 354, entry.summary, Display.READ_BODY, 13)
	var pages = host._buff_pages()
	c.draw_string(host.font, Vector2(244, 597), "卡面累计  |  实际倍率见机师属性     %d / %d" % [host.stats_buff_page + 1, pages], HORIZONTAL_ALIGNMENT_CENTER, 792, 11, Display.DIM)
	if pages > 1:
		for forward in [false, true]:
			var btn = host.stats_buff_page_btn(forward)
			var enabled = host.stats_buff_page < pages - 1 if forward else host.stats_buff_page > 0
			var hover = enabled and btn.has_point(host.get_global_mouse_position())
			if enabled:
				var fg_bp = Display.ef_button(c, btn, hover, false, "secondary", Display.EF_YELLOW, 5.0)
				c.draw_string(host.font, btn.position + Vector2(0, 24), "下一页 ▶" if forward else "◀ 上一页", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 13, fg_bp)
			else:
				c.draw_rect(btn, Display.SURFACE_SUB)
				c.draw_rect(btn, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
				c.draw_string(host.font, btn.position + Vector2(0, 24), "下一页 ▶" if forward else "◀ 上一页", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 13, Display.DIM)

static func _stats_line(host: Node2D, c: CanvasItem, x: float, y: float, width: float, value: String, col: Color, size := 13) -> void:
	while size > 9 and host.font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	c.draw_string(host.font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)

static func _draw_cutout_scrim(host: Node2D, c: CanvasItem, hole: Rect2, col: Color) -> void:
	var x0 = clampf(hole.position.x, 0.0, 1280.0)
	var y0 = clampf(hole.position.y, 0.0, 720.0)
	var x1 = clampf(hole.end.x, 0.0, 1280.0)
	var y1 = clampf(hole.end.y, 0.0, 720.0)
	if y0 > 0.0:
		c.draw_rect(Rect2(0.0, 0.0, 1280.0, y0), col)
	if y1 < 720.0:
		c.draw_rect(Rect2(0.0, y1, 1280.0, 720.0 - y1), col)
	if x0 > 0.0 and y1 > y0:
		c.draw_rect(Rect2(0.0, y0, x0, y1 - y0), col)
	if x1 < 1280.0 and y1 > y0:
		c.draw_rect(Rect2(x1, y0, 1280.0 - x1, y1 - y0), col)

static func _draw_spot_arrow(host: Node2D, c: CanvasItem, from_p: Vector2, to_p: Vector2, col: Color) -> void:
	var dir = from_p.direction_to(to_p)
	var bob = sin(host.elapsed * 7.0) * 5.0
	var tip = to_p - dir * (6.0 - bob)
	var start = from_p
	c.draw_dashed_line(start, tip - dir * 10.0, Color(col, 0.88), 2.6, 8.0)
	var side = dir.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([
		tip, tip - dir * 13.0 + side * 7.5, tip - dir * 13.0 - side * 7.5
	]), col)

static func draw_tutorial_spotlight(host: Node2D, c: CanvasItem) -> void:
	var step: int = host.tutorial_spotlight_step()
	if step <= 0 or not is_instance_valid(host.panel_node):
		return
	var scrim = Color("080808", 0.72)
	var pulse = 0.5 + 0.5 * sin(host.elapsed * 6.5)

	# 1. 局部镂空暗幕 + 目标高亮框
	if step == 1 or step == 2:
		var part_name = "分裂" if step == 1 else "索敌"
		var shelf_idx: int = Circuit.FLIGHT_PARTS.find(part_name)
		var chip_r: Rect2 = host.panel_node.shelf(shelf_idx).grow(5.0)
		var slot_idx = 2 if step == 1 else 3
		var slot_r: Rect2 = host.panel_node.cell_box(slot_idx).grow(5.0)
		# 压暗左栏 + 右栏上下无关区域，保持右侧弹道电路板与货架清晰聚焦
		c.draw_rect(Rect2(0.0, 56.0, 808.0, 664.0), scrim)
		c.draw_rect(Rect2(808.0, 0.0, 472.0, 56.0), Color("080808", 0.60))
		c.draw_rect(Rect2(808.0, 474.0, 472.0, 246.0), Color("080808", 0.64))
		# 局部暖黄聚光框：待装芯片 + 目标电路槽
		Display.rounded_box(c, chip_r.grow(3.0 * pulse), Color(Display.EF_YELLOW, 0.08 + 0.08 * pulse), Display.EF_YELLOW, 2, 2.2)
		Display.brackets(c, chip_r.grow(4.0), Display.EF_YELLOW, 9.0, 2.2)
		Display.rounded_box(c, slot_r, Color(Display.CERULEAN, 0.06 + 0.06 * pulse), Color(Display.CERULEAN, 0.90), 2, 1.8)
		Display.brackets(c, slot_r.grow(3.0), Display.CERULEAN, 8.0, 1.8)
		# 从货架芯片指向目标槽位的引导流光箭头
		_draw_spot_arrow(host, c, Vector2(chip_r.get_center().x, chip_r.position.y - 2.0), Vector2(slot_r.get_center().x, slot_r.end.y + 4.0), Display.EF_YELLOW)
		var tag_r = Rect2(slot_r.get_center().x - 42.0, slot_r.position.y - 22.0, 84.0, 18.0)
		Display.pill(c, tag_r, Color("1A1A1D", 0.96), Display.EF_YELLOW)
		c.draw_string(host.font, Vector2(tag_r.position.x, tag_r.position.y + 13.0), "自动接入第%d格" % slot_idx, HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 10, Display.EF_YELLOW)
		# 左侧大卡片：纯中性终末地暗炭说明卡 + 暖黄焦点
		var callout = Rect2(86.0, 196.0, 624.0, 174.0)
		Display.ef_panel(c, callout, Display.EF_YELLOW, true, 110.0, Color("171719", 0.97), 8.0)
		var ic_box = Rect2(callout.position.x + 22.0, callout.position.y + 24.0, 58.0, 58.0)
		c.draw_rect(ic_box, Color("222225"))
		c.draw_rect(ic_box, Display.EF_YELLOW, false, 1.2)
		Display.module_icon(c, part_name, ic_box.get_center(), 18.0, Display.EF_YELLOW)
		var title_s = "步骤 1 / 4  |  装入核心芯片「分裂」" if step == 1 else "步骤 2 / 4  |  装入「索敌」激发回路共振！"
		var body1 = "点击右侧高亮闪烁的「分裂」（或鼠标拖入第 2 格）——" if step == 1 else "继续点击右侧高亮的「索敌」（或拖入第 3 格）——"
		var body2 = "子弹飞行后会一分为三，立刻体验「给子弹写程序」的核心乐趣！" if step == 1 else "与「分裂」串联自动激活【✦聚焦裂变】，3 枚分裂弹全自动追踪敌机！"
		c.draw_string(host.font, Vector2(callout.position.x + 96.0, callout.position.y + 46.0), title_s, HORIZONTAL_ALIGNMENT_LEFT, 504.0, 19, Display.EF_YELLOW)
		c.draw_string(host.font, Vector2(callout.position.x + 96.0, callout.position.y + 74.0), body1, HORIZONTAL_ALIGNMENT_LEFT, 504.0, 13, Display.TEXT)
		c.draw_string(host.font, Vector2(callout.position.x + 24.0, callout.position.y + 114.0), body2, HORIZONTAL_ALIGNMENT_LEFT, 576.0, 13, Display.CYAN)
		c.draw_string(host.font, Vector2(callout.position.x + 24.0, callout.position.y + 148.0), "引导步进锁定：仅可操作高亮芯片，按步骤一步步完成（不可跳过）。", HORIZONTAL_ALIGNMENT_LEFT, 576.0, 12, Display.DIM)
		_draw_spot_arrow(host, c, Vector2(callout.end.x + 8.0, callout.get_center().y + 56.0), Vector2(chip_r.position.x - 8.0, chip_r.get_center().y), Display.EF_YELLOW)
	elif step == 3:
		var bay_hole = host.TEST_BAY.grow(5.0)
		_draw_cutout_scrim(host, c, bay_hole, scrim)
		Display.brackets(c, bay_hole.grow(5.0), Display.EF_YELLOW, 14.0, 2.2)
		var callout3 = Rect2(86.0, 366.0, 624.0, 130.0)
		Display.ef_panel(c, callout3, Display.EF_YELLOW, true, 110.0, Color("171719", 0.97), 8.0)
		c.draw_string(host.font, Vector2(callout3.position.x + 24.0, callout3.position.y + 38.0), "步骤 3 / 4  |  ✦【聚焦裂变】共振已激活！快试试手感！", HORIZONTAL_ALIGNMENT_LEFT, 576.0, 18, Display.EF_YELLOW)
		c.draw_string(host.font, Vector2(callout3.position.x + 24.0, callout3.position.y + 70.0), "把鼠标移进上方高亮的「即时试射调试舱」，按住鼠标左键开火——", HORIZONTAL_ALIGNMENT_LEFT, 576.0, 13, Display.TEXT)
		c.draw_string(host.font, Vector2(callout3.position.x + 24.0, callout3.position.y + 98.0), "亲眼看看原本的直线子弹，如何先加速、再一分为三并自动拐弯锁定标靶！（试射后解锁返回）", HORIZONTAL_ALIGNMENT_LEFT, 576.0, 12, Display.CHAMPAGNE_INK)
		_draw_spot_arrow(host, c, Vector2(callout3.get_center().x, callout3.position.y - 6.0), Vector2(host.TEST_BAY.get_center().x, host.TEST_BAY.end.y - 24.0), Display.EF_YELLOW)
	else:
		var nb_hole = host.next_wave_button().grow(7.0)
		_draw_cutout_scrim(host, c, nb_hole, scrim)
		Display.brackets(c, nb_hole.grow(5.0), Display.EF_YELLOW, 12.0, 2.2)
		var callout4 = Rect2(142.0, 444.0, 524.0, 118.0)
		Display.ef_panel(c, callout4, Display.EF_YELLOW, true, 96.0, Color("171719", 0.97), 8.0)
		c.draw_string(host.font, Vector2(callout4.position.x + 22.0, callout4.position.y + 38.0), "步骤 4 / 4  |  ★ 改装大成功！准备实战清场", HORIZONTAL_ALIGNMENT_LEFT, 480.0, 18, Display.EF_YELLOW)
		c.draw_string(host.font, Vector2(callout4.position.x + 22.0, callout4.position.y + 70.0), "点击下方高亮按钮（或按 Esc）立刻返回引导战区，", HORIZONTAL_ALIGNMENT_LEFT, 480.0, 13, Display.TEXT)
		c.draw_string(host.font, Vector2(callout4.position.x + 22.0, callout4.position.y + 96.0), "用刚编好程序的「分裂+索敌」一枪引爆 TNT 完成毕业！", HORIZONTAL_ALIGNMENT_LEFT, 480.0, 13, Display.CHAMPAGNE_INK)
		_draw_spot_arrow(host, c, Vector2(callout4.get_center().x, callout4.end.y + 4.0), Vector2(nb_hole.get_center().x, nb_hole.position.y - 6.0), Display.EF_YELLOW)

	# 2. 顶部全局 4 步路线图（纯中性暗炭 + 暖黄当前步块，100% 不透明防透底）
	var plan_bar = Rect2(44.0, 10.0, 732.0, 42.0)
	Display.ef_panel(c, plan_bar, Display.EF_YELLOW, false, 92.0, Color("151517", 1.0))
	c.draw_string(host.font, Vector2(plan_bar.position.x + 14.0, plan_bar.position.y + 26.0), "首次改装路线：", HORIZONTAL_ALIGNMENT_LEFT, 130.0, 13, Display.EF_YELLOW)
	var step_names = ["① 装「分裂」", "② 装「索敌」", "③ 左上试射", "④ 返回清场"]
	var sx = plan_bar.position.x + 136.0
	for si in 4:
		var snum = si + 1
		var done = step > snum
		var active = step == snum
		var sw = 130.0
		var sr = Rect2(sx, plan_bar.position.y + 8.0, sw, 26.0)
		c.draw_rect(sr, Display.EF_YELLOW if active else (Color("1C2824") if done else Color("1F1F22")))
		c.draw_rect(sr, Display.EF_YELLOW if active else (Display.MINT if done else Color(1.0, 1.0, 1.0, 0.12)), false, 1.0)
		var slbl: String = ("✓ " if done else "") + step_names[si]
		c.draw_string(host.font, Vector2(sr.position.x, sr.position.y + 18.0), slbl, HORIZONTAL_ALIGNMENT_CENTER, sw, 11, Display.INK_DARK if active else (Display.MINT if done else Display.DIM))
		sx += sw + 14.0
		if si < 3:
			c.draw_string(host.font, Vector2(sx - 12.0, plan_bar.position.y + 26.0), "→", HORIZONTAL_ALIGNMENT_LEFT, 14.0, 12, Display.DIM)

static func draw_settings_overlay(host: Node2D, c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.88))
	var mp = host.get_global_mouse_position()
	if host.settings_page == 0:
		var card = Rect2(436, 188, 408, 316)
		Display.ef_panel(c, card, Display.EF_YELLOW, false, 96.0, Display.PANEL, 8.0)
		Display.section_bar(c, host.font, 464.0, 816.0, 224.0, "行动暂停", "PAUSED", Display.EF_YELLOW, 18)
		var rs_arm = (host.pause_confirm == "restart")
		var ti_arm = (host.pause_confirm == "title")
		var menu_items = [
			["▶   继续游戏  (Esc)", "primary", Display.EF_YELLOW, false],
			["偏好设置 →", "secondary", Display.CERULEAN, false],
			["⚠ 再次点击确认重开本局" if rs_arm else ("重新开始新手引导" if host.tutorial_mode else "重新开始本局"), "danger" if rs_arm else "secondary", Display.RED if rs_arm else Display.CHAMPAGNE, rs_arm],
			["⚠ 再次点击确认放弃并返回主标题" if ti_arm else "返回主标题", "danger", Display.RED, ti_arm]
		]
		for i in menu_items.size():
			var r = host.settings_menu_btn(i)
			var hov = r.has_point(mp)
			var armed: bool = bool(menu_items[i][3])
			var fg_m = Display.ef_button(c, r, hov or armed, armed, menu_items[i][1], menu_items[i][2], 6.0)
			c.draw_string(host.font, Vector2(r.position.x + (5.0 if hov and menu_items[i][1] != "danger" else 0.0), r.position.y + 27), menu_items[i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14 if i == 0 else 13, fg_m)
		var hbr = host.settings_handbook_btn()
		var hbh = hbr.has_point(mp)
		var hbfg = Display.ef_button(c, hbr, hbh, false, "secondary", Display.EF_YELLOW, 5.0)
		c.draw_string(host.font, Vector2(hbr.position.x + (4.0 if hbh else 0.0), hbr.position.y + 27), "机制手册 →", HORIZONTAL_ALIGNMENT_CENTER, hbr.size.x, 13, hbfg)
		return
	if host.settings_page == 2:
		var card_h = Rect2(160, 68, 960, 584)
		c.draw_rect(card_h, Display.PANEL)
		c.draw_rect(card_h, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
		Display.section_bar(c, host.font, 188.0, 1092.0, 105.0, "玩家机制手册", "FIELD MANUAL", Display.EF_YELLOW, 18)
		var hstage = host.settings_handbook_stage()
		c.draw_rect(hstage, Color("131315"))
		c.draw_rect(hstage, Color(1.0, 1.0, 1.0, 0.10), false, 1.0)
		Handbook.draw_stage(c, host.font, hstage, host.handbook_cat, host.handbook_topic, mp)
		var hb_back = host.settings_handbook_back_btn()
		var hb_bh = hb_back.has_point(mp)
		Display.solid_cta(c, hb_back, hb_bh, Display.EF_YELLOW)
		c.draw_string(host.font, Vector2(hb_back.position.x + (5.0 if hb_bh else 0.0), hb_back.position.y + 24), "←  返回暂停菜单  (Esc)", HORIZONTAL_ALIGNMENT_CENTER, hb_back.size.x, 14, Display.INK_DARK)
		return
	# 二级偏好设置页（终末地暗炭面板 + 斜线纹带分组头 + 暖黄悬停）
	var card2 = Rect2(360, 114, 560, 492)
	Display.porcelain_card(c, card2, Display.EF_YELLOW, 52.0)
	c.draw_string(host.font, Vector2(card2.position.x, 148), "偏好设置  |  PREFERENCES", HORIZONTAL_ALIGNMENT_CENTER, card2.size.x, 18, Display.INK_SLATE)
	var cur_t: Dictionary = host.budget.current_tier()
	Display.section_bar(c, host.font, 394.0, 886.0, 196.0, "01 画面与性能", "DISPLAY", Display.EF_YELLOW, 12)
	Display.section_bar(c, host.font, 394.0, 886.0, 304.0, "02 音频与手感", "AUDIO & FEEL", Display.CHAMPAGNE, 12)
	Display.section_bar(c, host.font, 394.0, 886.0, 450.0, "03 辅助提示", "ASSIST", Display.DIM, 12)
	var pref_btns = [
		[host.settings_btn(1), "显示：" + ("全屏" if host.fullscreen else "窗口"), Display.EF_YELLOW],
		[host.settings_btn(3), "性能：" + String(cur_t.name), Display.EF_YELLOW],
		[host.settings_btn(4), "沙盒性能遥测 (F3)：" + ("开" if host.show_telemetry else "关"), Display.EF_YELLOW],
		[host.settings_btn(5), "战斗音效：" + ("静音" if Sfx.muted else "开"), Display.CHAMPAGNE],
		[host.settings_combat_bgm_btn(), "战斗配乐：" + ("静音" if Sfx.combat_bgm_muted else "开"), Display.CHAMPAGNE if not Sfx.combat_bgm_muted else Display.INK_MUTED],
		[host.settings_bgm_btn(), "主页：静音" if Sfx.bgm_muted else ("主页·" + Sfx.track_label(Sfx.selected_bgm)), Display.CHAMPAGNE if not Sfx.bgm_muted else Display.INK_MUTED],
		[host.settings_btn(6), "总震屏顿帧：" + ("开" if host.shake_enabled else "关"), Display.EF_YELLOW],
		[host.settings_blast_shake_btn(), "爆炸抖动：" + ("开" if host.blast_shake_enabled else "关"), Display.CHAMPAGNE if (host.shake_enabled and host.blast_shake_enabled) else Display.INK_MUTED],
		[host.settings_btn(2), "瞄准引导线：" + ("开" if host.show_aim_guide else "关"), Display.EF_YELLOW],
		[host.settings_btn(7), "提示条：" + ("引导关专属" if host.tutorial_mode else ("开" if host.guide_enabled else "关")), Display.INK_MUTED if host.tutorial_mode else Display.EF_YELLOW]
	]
	for pb in pref_btns:
		var r: Rect2 = pb[0]
		var hov = r.has_point(mp)
		var fg_p = Display.ef_button(c, r, hov, false, "secondary", pb[2], 5.0)
		var fs_p := 11 if r.size.x < 180.0 else 12
		c.draw_string(host.font, Vector2(r.position.x + (3.0 if hov else 0.0), r.position.y + r.size.y * 0.64), pb[1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs_p, fg_p)
	var bvm = host.settings_bgm_vol_btn(false)
	var bvp = host.settings_bgm_vol_btn(true)
	var bvm_h = bvm.has_point(mp)
	var bvp_h = bvp.has_point(mp)
	var bvm_fg = Display.ef_button(c, bvm, bvm_h, false, "secondary", Display.CHAMPAGNE, 4.0)
	var bvp_fg = Display.ef_button(c, bvp, bvp_h, false, "secondary", Display.CHAMPAGNE, 4.0)
	c.draw_string(host.font, Vector2(bvm.position.x, bvm.position.y + 21), "− 降低配乐", HORIZONTAL_ALIGNMENT_CENTER, bvm.size.x, 12, bvm_fg)
	c.draw_string(host.font, Vector2(bvp.position.x, bvp.position.y + 21), "+ 提高配乐", HORIZONTAL_ALIGNMENT_CENTER, bvp.size.x, 12, bvp_fg)
	var bv_txt = "战斗配乐  静音" if Sfx.combat_bgm_muted else ("配乐音量  %d%%" % roundi(Sfx.bgm_level * 100.0))
	c.draw_string(host.font, Vector2(512, 419), bv_txt, HORIZONTAL_ALIGNMENT_CENTER, 256, 12, Display.INK_MUTED if Sfx.combat_bgm_muted else Display.CHAMPAGNE_INK)
	var back_r = host.settings_pref_back_btn()
	var back_h = back_r.has_point(mp)
	Display.solid_cta(c, back_r, back_h, Display.EF_YELLOW)
	c.draw_string(host.font, Vector2(back_r.position.x + (5.0 if back_h else 0.0), back_r.position.y + 24), "←  返回暂停菜单  (Esc)", HORIZONTAL_ALIGNMENT_CENTER, back_r.size.x, 14, Display.INK_DARK)

static func _player_shot_color(host: Node2D, b: Dictionary) -> Color:
	var tone = String(b.get("tone", ""))
	if tone != "":
		return Fusion.COLORS[tone]
	if b.star:
		return Display.GOLD
	if b.get("shard", false):
		return Display.CYAN
	if b.v.length() > Circuit.SPEED + 1:
		return Display.BLUE
	return Display.GOLD if b.source >= 0 or b.armed else Display.MINT

static func _draw_player_shots(host: Node2D, bounds_rect: Rect2, allow_lod: bool) -> void:
	# 玩家弹丸（高密弹幕两趟合批：先底绘全量 draw_multiline_colors 尾迹，再连续提交同贴图彩晕+亮白核，兼顾 240 发 60 FPS 与锐利通透度）
	var lod_cut: int = host.budget.effective_lod_shots()
	var dense_shots = allow_lod and host.shots.size() > lod_cut
	var very_dense_shots = allow_lod and host.shots.size() > lod_cut + 28
	if dense_shots:
		var batch_trail_pts := PackedVector2Array()
		var batch_trail_cols := PackedColorArray()
		var bullet_tex: ImageTexture = Display._ensure_bullet_tex()
		var star_tex: ImageTexture = Display._ensure_star_tex() if very_dense_shots else null
		var orb_draws: Array = []
		var star_draws: Array = []
		var special_draws: Array = []
		for b in host.shots:
			if b.get("burn_zone", false):
				Display.burn_zone(host, b.center, float(b.radius), float(b.life) / maxf(0.01, float(b.max_life)), float(b.phase), host.elapsed, int(b.get("count", 5)), int(b.get("merge_stacks", 1)), float(b.get("merge_flash", 0.0)))
				continue
			if b.has("center") and not bounds_rect.has_point(b.p):
				continue
			var is_skill_shot = bool(b.get("pure_skill", false)) or String(b.get("damage_src", "")) == "skill"
			var vis: Array = Circuit.Events.traits(b, "visual")
			var color = _player_shot_color(host, b)
			if not is_skill_shot and not vis.is_empty() and String(b.get("tone", "")) == "":
				color = Display.visual_color(vis[0], color)
			var tcol := Color(color, 0.64 if b.tone != "" else 0.52)
			var prev_pt := Vector2.ZERO
			var has_prev := false
			for tp in b.trail:
				if bounds_rect.has_point(tp):
					if has_prev:
						batch_trail_pts.append(prev_pt)
						batch_trail_pts.append(tp)
						batch_trail_cols.append(tcol)
					prev_pt = tp
					has_prev = true
				else:
					has_prev = false
			if has_prev and bounds_rect.has_point(b.p):
				batch_trail_pts.append(prev_pt)
				batch_trail_pts.append(b.p)
				batch_trail_cols.append(tcol)
			if is_skill_shot or not vis.is_empty():
				special_draws.append([b, color, is_skill_shot, vis])
			elif b.star:
				star_draws.append(b)
			else:
				orb_draws.append([b, color])
		if not batch_trail_pts.is_empty():
			host.draw_multiline_colors(batch_trail_pts, batch_trail_cols, 2.6, false)
		# 连续提交全部普通弹丸（同一张 _bullet_tex，外彩晕 + 亮白核全合批）
		for od in orb_draws:
			var b: Dictionary = od[0]
			var color: Color = od[1]
			var rad = 4.5 + minf(float(b.damage) / 6.0, 3.5)
			var br = rad * 1.60
			var cr = rad * 0.62
			host.draw_texture_rect(bullet_tex, Rect2(b.p - Vector2(br, br), Vector2(br * 2.0, br * 2.0)), false, color)
			host.draw_texture_rect(bullet_tex, Rect2(b.p - Vector2(cr, cr), Vector2(cr * 2.0, cr * 2.0)), false, Color(1.0, 1.0, 1.0, 0.90))
		# 连续提交星形弹丸
		for b in star_draws:
			var sz = 7.0 if b.has("center") else 12.0
			if very_dense_shots:
				var dsz = sz * 2.4
				var csz = sz * 0.96
				host.draw_texture_rect(star_tex, Rect2(b.p - Vector2(sz * 1.2, sz * 1.2), Vector2(dsz, dsz)), false, Display.GOLD)
				host.draw_texture_rect(star_tex, Rect2(b.p - Vector2(csz * 0.5, csz * 0.5), Vector2(csz, csz)), false, Color(1.0, 0.99, 0.94, 0.92))
			else:
				Display.glow(host, b.p, sz, Display.GOLD)
				host.draw_colored_polygon(Display.fast_star_points(b.p, sz, b.get("phase", host.elapsed * 4.0)), Display.GOLD)
				host.draw_circle(b.p, sz * 0.3, Color.WHITE)
		# 自定义外观与纯技能弹丸
		for sd in special_draws:
			var b: Dictionary = sd[0]
			var is_skill_shot: bool = sd[2]
			var vis: Array = sd[3]
			if not is_skill_shot and not vis.is_empty():
				Display.draw_custom_bullet(host, b.p, b.v, float(b.damage), vis[0], host.elapsed, true, Vector2.ZERO, b.trail)
			else:
				var s_fwd: Vector2 = b.v.normalized() if Vector2(b.v).length_squared() > 0.1 else Vector2.RIGHT
				var s_side = s_fwd.orthogonal()
				var sr = 5.6
				var s_col: Color = Display.EF_YELLOW if host.last_skill_overcharged else Color(host.char_data.accent)
				var spoly = PackedVector2Array([b.p + s_fwd * (sr * 1.9), b.p + s_side * (sr * 0.72), b.p - s_fwd * (sr * 1.1), b.p - s_side * (sr * 0.72)])
				host.draw_colored_polygon(spoly, s_col)
				host.draw_circle(b.p + s_fwd * (sr * 0.2), sr * 0.42, Color.WHITE)
		return
	for b in host.shots:
		if b.get("burn_zone", false):
			Display.burn_zone(host, b.center, float(b.radius), float(b.life) / maxf(0.01, float(b.max_life)), float(b.phase), host.elapsed, int(b.get("count", 5)), int(b.get("merge_stacks", 1)), float(b.get("merge_flash", 0.0)))
			continue
		if b.has("center") and not bounds_rect.has_point(b.p):
			continue
		var is_skill_shot = bool(b.get("pure_skill", false)) or String(b.get("damage_src", "")) == "skill"
		var vis: Array = Circuit.Events.traits(b, "visual")
		var color = _player_shot_color(host, b)
		if not is_skill_shot and not vis.is_empty() and String(b.get("tone", "")) == "":
			color = Display.visual_color(vis[0], color)
		var last: Vector2 = b.p
		for k in range(b.trail.size() - 1, -1, -1):
			if bounds_rect.has_point(b.trail[k]) and bounds_rect.has_point(last):
				var f: float = float(k + 1) / maxf(1.0, float(b.trail.size()))
				host.draw_line(last, b.trail[k], Color(color, f * 0.65), 1.6 + 3.2 * f, true)
			last = b.trail[k]
		var effect = clampf(float(b.get("effect", 0.0)) / 0.22, 0.0, 1.0)
		if effect > 0.0:
			host.draw_arc(b.p, lerpf(21.0, 6.0, effect), 0, TAU, 16, Color(color, effect * 0.9), 1.8, true)
		if not is_skill_shot and not vis.is_empty():
			Display.draw_custom_bullet(host, b.p, b.v, float(b.damage), vis[0], host.elapsed, false, Vector2.ZERO, b.trail)
			continue
		if is_skill_shot:
			var s_fwd: Vector2 = b.v.normalized() if Vector2(b.v).length_squared() > 0.1 else Vector2.RIGHT
			var s_side = s_fwd.orthogonal()
			var sr = 5.6
			var s_col: Color = Display.EF_YELLOW if host.last_skill_overcharged else Color(host.char_data.accent)
			var spoly = PackedVector2Array([b.p + s_fwd * (sr * 1.9), b.p + s_side * (sr * 0.72), b.p - s_fwd * (sr * 1.1), b.p - s_side * (sr * 0.72)])
			host.draw_colored_polygon(spoly, s_col)
			host.draw_circle(b.p + s_fwd * (sr * 0.2), sr * 0.42, Color.WHITE)
		elif b.star:
			var sz = 7.0 if b.has("center") else 12.0
			Display.glow(host, b.p, sz, Display.GOLD)
			host.draw_colored_polygon(Display.fast_star_points(b.p, sz, b.get("phase", host.elapsed * 4.0)), Display.GOLD)
			host.draw_circle(b.p, sz * 0.3, Color.WHITE)
		else:
			var rad = 4.5 + minf(float(b.damage) / 6.0, 3.5)
			Display.glow(host, b.p, rad, color)
			host.draw_circle(b.p, rad, color)
			host.draw_circle(b.p, rad * 0.45, Color.WHITE)

static func _draw_pylon_beams(host: Node2D) -> void:
	for pb in host.pylon_beams:
		var ba: float = clampf(float(pb.life) / maxf(0.01, float(pb.max_life)), 0.0, 1.0)
		var pb_oc: bool = bool(pb.get("overcharged", false))
		host.draw_line(pb.a, pb.b, Color(Display.GOLD if pb_oc else Display.IRIS, ba * (0.45 if pb_oc else 0.35)), 12.0 if pb_oc else 9.0, true)
		host.draw_line(pb.a, pb.b, Color(Display.HOT if pb_oc else Display.CYAN, ba * 0.94), 4.0 if pb_oc else 3.0, true)
		host.draw_line(pb.a, pb.b, Color(1, 1, 1, ba), 1.6 if pb_oc else 1.2, true)

static func _draw_sparks(host: Node2D) -> void:
	if host.sparks.is_empty():
		return
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for s in host.sparks:
		var a = clampf(float(s.life) / 0.34, 0.0, 1.0)
		pts.append(s.p)
		pts.append(s.p - s.v * 0.036)
		cols.append(Color(s.get("col", Display.HOT), a))
	host.draw_multiline_colors(pts, cols, 2.0, false)

static func _draw_beam_emitter(host: Node2D) -> void:
	if host.beam_time > 0.0:
		Display.draw_beam_emitter(host, host.pilot + host.aim * 26.0, host.aim, host.beam_ratio, host.plan, host.elapsed)

static func draw(host: Node2D) -> void:
	host.draw_rect(Rect2(0, 0, 1280, 720), Display.BASE)
	if host.phase == "intermission":
		draw_intermission_left(host)
		return
	if host.phase in ["hub", "shop"]:
		ShopRoom.draw_room(host, host, host.elapsed)
		Display.draw_events(host, host.events, host.elapsed)
		Display.status_particles(host, ShopRoom.DUMMY_POS, ShopRoom.DUMMY_RADIUS, host.dummy_effects.get("ailments", {}), host.elapsed)
		if host.fade_t > 0.0 and not host.fade_paths.is_empty():
			Display.beam(host, host.fade_paths, [], host.fade_width, host.elapsed, Vector2.ZERO, 1.0, host.fade_t / 0.16)
		Display.beam(host, host.beam.paths, host.beam.contacts, host.beam_width, host.beam_time, Vector2.ZERO, 1.0, 1.0, host.beam.reflections)
		Display.beam_pulls(host, host.beam.pull_links, host.elapsed)
		Display.homing_pulls(host, host.shots, host.FIELD, host.elapsed)
		_draw_beam_emitter(host)
		for gh in host.dash_ghosts:
			var ga: float = clampf(float(gh.life) / maxf(0.01, float(gh.max_life)), 0.0, 1.0)
			Roster.draw_character(host, host.char_data, Vector2(gh.p), float(gh.angle), host.plan.laser, host.elapsed, 1.0, 0.0, true, Color(host.char_data.accent, ga * 0.42), false)
		for burst in host.bursts:
			var bt: float = float(burst.time) / 0.25
			host.draw_circle(burst.p, host.BLAST_RADIUS, Color(Display.GOLD, bt * 0.14))
			host.draw_arc(burst.p, host.BLAST_RADIUS * (1.0 - bt * bt), 0, TAU, 36, Color(Display.GOLD, bt * 0.85), 2.4, true)
		for dm in host.skill_domes:
			Display.draw_skill_dome(host, dm.p, float(dm.radius), float(dm.life) / maxf(0.01, float(dm.max_life)), host.elapsed, bool(dm.overcharged))
		for vx in host.skill_vortexes:
			Display.draw_skill_vortex(host, host.pilot, float(vx.radius), float(vx.angle), float(vx.life) / maxf(0.01, float(vx.max_life)), bool(vx.overcharged))
		for py in host.pylons:
			Roster.draw_prism_pylon(host, py, host.elapsed)
		host._draw_pylon_beams()
		for sl in host.slash_trails:
			var sa: float = clampf(float(sl.life) / maxf(0.01, float(sl.max_life)), 0.0, 1.0)
			var sl_oc: bool = bool(sl.get("overcharged", false))
			host.draw_line(sl.a, sl.b, Color(Display.GOLD if sl_oc else Display.RED, sa * 0.36), (34.0 if sl_oc else 24.0) * sa, true)
			host.draw_line(sl.a, sl.b, Color(Display.RED if sl_oc else Display.GOLD, sa * 0.90), (12.0 if sl_oc else 7.0) * sa, true)
			host.draw_line(sl.a, sl.b, Color(1, 1, 1, sa), 3.0 * sa, true)
		host._draw_player_shots(host.FIELD, true)
		host._draw_sparks()
		for rip in host.ripples:
			var f: float = 1.0 - float(rip.life) / float(rip.max_life)
			host.draw_arc(rip.p, lerpf(8.0, float(rip.radius), f), 0, TAU, 24, Color(rip.color, (1.0 - f) * 0.85), 2.0, true)
		if host.overdrive_t > 0.0:
			host.draw_arc(host.pilot, 36.0 + sin(host.elapsed * 14.0) * 2.5, host.elapsed * 3.0, host.elapsed * 3.0 + TAU * 0.8, 28, Color(Display.MINT, 0.72), 2.2, true)
		Roster.draw_character(host, host.char_data, host.pilot, host.aim.angle(), host.plan.laser, host.elapsed, 1.0, host.cooldown, host.pilot_moving, Color.WHITE, false)
		_draw_pilot_ammo_bar(host)
		var p_bar_x_s = host.pilot.x - 24.0
		var p_bar_y_s = host.pilot.y + 34.5
		var sk_full_s = host.skill_energy >= host.SKILL_COST_OVERCHARGE - host.SKILL_EPSILON
		host.draw_rect(Rect2(p_bar_x_s - 1.5, p_bar_y_s - 1.0, 51.0, 6.8), Color("0C0C0E", 0.88))
		for pci in 2:
			var pcx = p_bar_x_s + float(pci) * 26.0
			var pfill: float = clampf((host.skill_energy - float(pci) * 2.0) * 0.5, 0.0, 1.0)
			var pcol: Color = Display.GOLD if (pci == 1 or sk_full_s) else host.char_data.accent
			host.draw_rect(Rect2(pcx, p_bar_y_s, 22.0, 4.6), Color("242426"))
			if pfill > 0.01:
				host.draw_rect(Rect2(pcx, p_bar_y_s, 22.0 * pfill, 4.6), pcol)
		for pop in host.popups:
			var pa = clampf(float(pop.life) / maxf(0.01, float(pop.max_life)), 0.0, 1.0)
			host.draw_string(host.font, pop.p, String(pop.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(pop.get("size", 12)), Color(pop.color, pa))
		draw_combat_hud(host)
		if host.transition_t > 0.0:
			var ta = clampf(host.transition_t / 0.26, 0.0, 1.0)
			host.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", ta * 0.65))
		return
	var shake_off = Vector2.ZERO
	if host.shake_enabled and host.shake_trauma > 0.005:
		var mag = host.shake_trauma * host.shake_trauma * 7.5
		shake_off = Vector2(sin(host.elapsed * 73.0) * mag, cos(host.elapsed * 91.0) * mag)
	if not shake_off.is_zero_approx():
		host.draw_set_transform(shake_off)
	draw_scifi_map(host, shake_off)
	# 动态战区事件区域绘制（工业建筑地坪信号盘：走入不遮挡角色且轮廓鲜明）
	if not host.sector_event.is_empty() and host.exit_gate.is_empty():
		var ep: Vector2 = host.sector_event.p
		var er_z: float = float(host.sector_event.radius)
		if host.sector_event.kind == "overcharge":
			var zcol = Display.EF_YELLOW if host.in_overcharge_zone else Display.CYAN
			host.draw_circle(ep, er_z, Color(zcol, 0.13 if host.in_overcharge_zone else 0.05))
			# 外圈 4 段工业刻度弧 + 4 向校准角标
			for s_i in 4:
				var a0 = host.elapsed * 0.75 + float(s_i) * PI * 0.5 + 0.14
				var a1 = host.elapsed * 0.75 + float(s_i + 1) * PI * 0.5 - 0.14
				host.draw_arc(ep, er_z, a0, a1, 14, Color(zcol, 0.78 if host.in_overcharge_zone else 0.56), 2.2, true)
				var cv = Vector2.from_angle(float(s_i) * PI * 0.5 + PI * 0.25)
				host.draw_line(ep + cv * (er_z - 6.0), ep + cv * (er_z + 5.0), Color(zcol, 0.72), 1.6, true)
			host.draw_arc(ep, er_z * 0.62, -host.elapsed * 1.6, -host.elapsed * 1.6 + TAU * 0.70, 26, Color(zcol, 0.36), 1.4, true)
			# 中心嵌入工业增幅核心徽记
			host.draw_circle(ep, 14.0, Color("101318", 0.78))
			host.draw_arc(ep, 14.0, 0.0, TAU, 18, Color(zcol, 0.72), 1.4, true)
			host.draw_colored_polygon(PackedVector2Array([
				ep + Vector2(2.0, -9.0), ep + Vector2(-5.5, 0.5), ep + Vector2(0.0, 0.5),
				ep + Vector2(-2.0, 9.0), ep + Vector2(5.5, -0.5), ep + Vector2(0.0, -0.5)
			]), Color(zcol, 0.92 if host.in_overcharge_zone else 0.55))
			if host.in_overcharge_zone:
				var ztag = Rect2(ep.x - 28.0, ep.y + 18.0, 56.0, 15.0)
				host.draw_rect(ztag, Color("141416", 0.90))
				host.draw_rect(ztag, Display.EF_YELLOW, false, 1.0)
				label(host, Vector2(ztag.position.x, ztag.position.y + 11.5), "+25% 伤", 10, Display.EF_YELLOW, ztag.size.x)
		elif host.sector_event.kind == "bounty_beacon":
			var cap_req = maxf(0.1, float(host.sector_event.get("capture_req", 2.0)))
			var b_prog = clampf(float(host.sector_event.get("capture_t", 0.0)) / cap_req, 0.0, 1.0)
			var is_cap = bool(host.sector_event.get("capturing", false))
			var pulse_b = 0.5 + 0.5 * sin(host.elapsed * 8.0)
			host.draw_circle(ep, er_z, Color(Display.EF_YELLOW, (0.16 + 0.06 * pulse_b) if is_cap else 0.06))
			host.draw_arc(ep, er_z, 0.0, TAU, 32, Color(Display.EF_YELLOW, 0.65 if is_cap else 0.28), 1.8 if is_cap else 1.4, true)
			if b_prog > 0.005:
				host.draw_arc(ep, er_z, -PI * 0.5, -PI * 0.5 + TAU * b_prog, 36, Display.EF_YELLOW, 3.4, true)
			for t_i in 8:
				var tv = Vector2.from_angle(float(t_i) * (TAU / 8.0))
				host.draw_line(ep + tv * (er_z - 5.0), ep + tv * (er_z + 3.0), Color(Display.EF_YELLOW, 0.72 if is_cap else 0.42), 1.3, true)
			# 中心工业信用菱标 + 底部剩余次数圆点（零多余文字）
			var dm = PackedVector2Array([ep + Vector2(0, -11), ep + Vector2(11, 0), ep + Vector2(0, 11), ep + Vector2(-11, 0)])
			host.draw_colored_polygon(dm, Color("262210", 0.90) if is_cap else Color("181610", 0.86))
			var dm_o = dm.duplicate(); dm_o.append(dm[0])
			host.draw_polyline(dm_o, Display.EF_YELLOW, 1.8 if is_cap else 1.5, true)
			host.draw_circle(ep, 3.5 if is_cap else 2.8, Display.EF_YELLOW)
			var rem_n = int(host.sector_event.get("triggers_left", 1))
			var max_n = maxi(rem_n, int(host.sector_event.get("max_triggers", rem_n)))
			var pip_span = float(max_n - 1) * 10.0
			for pi_b in max_n:
				var px = ep.x - pip_span * 0.5 + float(pi_b) * 10.0
				var py = ep.y + er_z - 12.0
				host.draw_circle(Vector2(px, py), 2.8, Display.EF_YELLOW if pi_b < rem_n else Color(Display.EF_YELLOW, 0.22))
			if is_cap:
				var ctag = Rect2(ep.x - 28.0, ep.y - er_z - 18.0, 56.0, 15.0)
				host.draw_rect(ctag, Color("141416", 0.90))
				host.draw_rect(ctag, Display.EF_YELLOW, false, 1.0)
				label(host, Vector2(ctag.position.x, ctag.position.y + 11.5), "%.1fs" % maxf(0.0, cap_req - float(host.sector_event.get("capture_t", 0.0))), 10, Display.EF_YELLOW, ctag.size.x)
	host._draw_boss_hazards()
	Display.draw_events(host, host.events, host.elapsed)
	# 趣味奇遇「过载光栅阵」扫描光栅预警带与激光
	for gl in host.grid_lasers:
		var band_r = Rect2(host.FIELD.position.x, float(gl.pos) - float(gl.half_w), host.FIELD.size.x, float(gl.half_w) * 2.0) if bool(gl.horiz) else Rect2(float(gl.pos) - float(gl.half_w), host.FIELD.position.y, float(gl.half_w) * 2.0, host.FIELD.size.y)
		if float(gl.warn_t) > 0.0:
			var wa = 0.12 + 0.16 * absf(sin(host.elapsed * 20.0))
			host.draw_rect(band_r, Color(Display.RED, wa))
			host.draw_rect(band_r, Color(Display.GOLD, 0.72), false, 1.6)
			label(host, band_r.get_center() - Vector2(28, -4), "%.1fs" % float(gl.warn_t), 11, Display.GOLD, 56)
		else:
			host.draw_rect(band_r, Color(Display.IRIS, 0.34))
			var core_r: Rect2 = band_r.grow_individual(0.0, -10.0, 0.0, -10.0) if bool(gl.horiz) else band_r.grow_individual(-10.0, 0.0, -10.0, 0.0)
			host.draw_rect(core_r, Color("F0C8FF", 0.85))
	# 战区可破坏交互机关（风格化 2.5D 道具原画：TNT 爆裂桶 / 液氮罐 / 超导球 / 诱饵柱 / 电容柱 / 晶簇）
	for pr in host.props:
		Roster.draw_field_prop(host, pr, host.elapsed, host.font, shake_off)
	# 战场实体掉落物（信用芯片 / 工业模块卡匣 / 紫晶万能核心 / 试制蓝图板）
	for loot in host.pickups:
		var lc: Color = loot.color
		var lp: Vector2 = Vector2(loot.p)
		var ltype = String(loot.type)
		var bob_l = sin(host.elapsed * 5.2 + lp.x * 0.07) * 2.2
		var dp_l = lp + Vector2(0.0, bob_l)
		if ltype == "coin":
			var pulse_c = 1.0 + 0.10 * sin(host.elapsed * 9.0 + lp.x * 0.1)
			Display.glow(host, dp_l, 9.5, Display.EF_YELLOW)
			var hex_c = PackedVector2Array()
			for k in 6:
				hex_c.append(dp_l + Vector2.from_angle(k * TAU / 6.0 + PI / 6.0) * (7.2 * pulse_c))
			host.draw_colored_polygon(hex_c, Color("2A2310"))
			var hex_o = hex_c.duplicate(); hex_o.append(hex_c[0])
			host.draw_polyline(hex_o, Display.EF_YELLOW, 1.8, true)
			host.draw_circle(dp_l, 3.2 * pulse_c, Color("FFF4B8"))
		elif ltype == "wildcard":
			Display.glow(host, dp_l, 13.0, Display.IRIS)
			var pent = PackedVector2Array([
				dp_l + Vector2(0, -11), dp_l + Vector2(10, -3), dp_l + Vector2(6.5, 9.5),
				dp_l + Vector2(-6.5, 9.5), dp_l + Vector2(-10, -3)
			])
			host.draw_colored_polygon(pent, Color("26143D"))
			var pent_o = pent.duplicate(); pent_o.append(pent[0])
			host.draw_polyline(pent_o, Display.IRIS, 2.0, true)
			host.draw_circle(dp_l, 3.4, Color.WHITE)
			label(host, Vector2(dp_l.x - 40, dp_l.y - 16), loot.label, 11, Display.IRIS, 80)
		else:
			Display.glow(host, dp_l, 12.0, lc)
			var chip_r = Rect2(dp_l - Vector2(10.0, 10.0), Vector2(20.0, 20.0))
			Display.chamfer_box(host, chip_r, Color("14171D", 0.96), lc, 4.0, 1.8)
			for pin_x in [-4.0, 4.0]:
				host.draw_line(dp_l + Vector2(pin_x, 10.0), dp_l + Vector2(pin_x, 13.0), Display.EF_YELLOW, 1.5)
				host.draw_line(dp_l + Vector2(pin_x, -10.0), dp_l + Vector2(pin_x, -13.0), Display.EF_YELLOW, 1.5)
			if ltype == "part" and String(loot.get("kind", "")) != "":
				Display.module_icon(host, String(loot.kind), dp_l, 6.0, lc)
			else:
				Display.diamond(host, dp_l, 5.2, lc)
			label(host, Vector2(dp_l.x - 44, dp_l.y - 16), loot.label, 11, lc, 88)
	# 爆炸波、光束、收束余辉、枪口发射聚能环、涟漪
	for burst in host.bursts:
		var t: float = float(burst.time) / 0.25
		host.draw_circle(burst.p, host.BLAST_RADIUS, Color(Display.GOLD, t * 0.14))
		host.draw_arc(burst.p, host.BLAST_RADIUS * (1.0 - t * t), 0, TAU, 44, Color(Display.GOLD, t * 0.9), 2.6, true)
	if host.fade_t > 0.0 and not host.fade_paths.is_empty():
		Display.beam(host, host.fade_paths, [], host.fade_width, host.elapsed, Vector2.ZERO, 1.0, host.fade_t / 0.16)
	Display.beam(host, host.beam.paths, host.beam.contacts, host.beam_width, host.beam_time, Vector2.ZERO, 1.0, 1.0, host.beam.reflections)
	Display.beam_pulls(host, host.beam.pull_links, host.elapsed)
	Display.homing_pulls(host, host.shots, host.FIELD, host.elapsed)
	_draw_beam_emitter(host)
	for rip in host.ripples:
		var f: float = 1.0 - float(rip.life) / float(rip.max_life)
		host.draw_arc(rip.p, lerpf(8.0, float(rip.radius), f), 0, TAU, 24, Color(rip.color, (1.0 - f) * 0.85), 2.0, true)
	# 敌方跃迁增援传送门预警 & 波次清空后的中央跃迁黑洞
	_draw_exit_gate(host)
	for sp in host.spawn_portals:
		var prog: float = 1.0 - clampf(float(sp.t) / maxf(0.01, float(sp.max_t)), 0.0, 1.0)
		var r_p: float = lerpf(42.0, 18.0, prog)
		var scol: Color = sp.color
		host.draw_circle(sp.p, r_p, Color(scol, 0.14 + prog * 0.18))
		host.draw_arc(sp.p, r_p, host.elapsed * 4.5, host.elapsed * 4.5 + TAU * 0.78, 28, scol, 2.4, true)
		host.draw_arc(sp.p, r_p * 0.58, -host.elapsed * 6.0, -host.elapsed * 6.0 + TAU * 0.6, 20, Display.TEXT, 1.6, true)
		host.draw_line(sp.p - Vector2(0, 54 * (1.0 - prog)), sp.p, Color(scol, 0.55), 3.0, true)
	# 敌人
	for dm in host.skill_domes:
		Display.draw_skill_dome(host, dm.p, float(dm.radius), float(dm.life) / maxf(0.01, float(dm.max_life)), host.elapsed, bool(dm.overcharged))
	for e in host.enemies:
		draw_enemy_unit(host, e)
	host._draw_player_shots(host.FIELD, true)
	# 敌方花式弹幕绘制（统一高对比深黑外描边 + 绯红/炽红敌对威胁色系；>36 发时采用两趟合批保画质降 DrawCall）
	var dense_es: bool = host.enemy_shots.size() > 36
	var orb_draws: Array = []
	var special_draws: Array = []
	if dense_es:
		# Pass 1：单次 draw_multiline_colors 合批全部敌弹渐变尾迹（按各自弹种配色）
		var et_pts := PackedVector2Array()
		var et_cols := PackedColorArray()
		for s in host.enemy_shots:
			if float(s.delay) > 0.0:
				special_draws.append(s)
				continue
			var scol: Color = s.color
			var tr: Array = s.trail
			var tn: int = tr.size()
			if tn >= 1:
				var prev_t: Vector2 = tr[0]
				for k in range(1, tn):
					var f := float(k) / float(tn)
					var cur_t: Vector2 = tr[k]
					et_pts.append(prev_t)
					et_pts.append(cur_t)
					et_cols.append(Color(scol, lerpf(0.14, 0.56, f)))
					prev_t = cur_t
				et_pts.append(prev_t)
				et_pts.append(s.p)
				et_cols.append(Color(scol, 0.62))
			var st: String = String(s.style)
			if st == "orb" and float(s.get("stasis_t", 0.0)) <= 0.0:
				orb_draws.append(s)
			else:
				special_draws.append(s)
		if not et_pts.is_empty():
			host.draw_multiline_colors(et_pts, et_cols, 2.6, false)
		# Pass 2A：连续提交全部普通圆敌弹（同一张锐利圆盘贴图 _disc_tex，完整保留黑描边 + 绯红体 + 亮白核）
		if not orb_draws.is_empty():
			var disc_tex: ImageTexture = Display._ensure_disc_tex()
			var rim_col := Color("26040A", 0.92)
			var core_col := Color("FFF2F5")
			for s in orb_draws:
				var sp: Vector2 = s.p
				var sr: float = float(s.r)
				var rr := sr + 2.2
				var cr := sr * 0.42
				host.draw_texture_rect(disc_tex, Rect2(sp - Vector2(rr, rr), Vector2(rr * 2.0, rr * 2.0)), false, rim_col)
				host.draw_texture_rect(disc_tex, Rect2(sp - Vector2(sr, sr), Vector2(sr * 2.0, sr * 2.0)), false, s.color)
				host.draw_texture_rect(disc_tex, Rect2(sp - Vector2(cr, cr), Vector2(cr * 2.0, cr * 2.0)), false, core_col)
	var draw_list: Array = special_draws if dense_es else host.enemy_shots
	for s in draw_list:
		var scol: Color = s.color
		var sr: float = float(s.r)
		var st: String = String(s.style)
		if float(s.delay) > 0.0:
			var d_max: float = maxf(0.05, float(s.get("delay_max", s.delay)))
			var d_prog: float = clampf(1.0 - float(s.delay) / d_max, 0.0, 1.0)
			var d_rad: float = lerpf(sr * 2.35 + 4.0, sr + 1.5, d_prog)
			host.draw_circle(s.p, sr * lerpf(0.35, 0.72, d_prog), Color(scol, lerpf(0.28, 0.85, d_prog)))
			host.draw_arc(s.p, d_rad, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.12, d_prog), 18, Color(scol, lerpf(0.45, 0.96, d_prog)), lerpf(1.3, 2.2, d_prog), true)
			continue
		if not dense_es:
			var last_p: Vector2 = s.p
			for k in range(s.trail.size() - 1, -1, -1):
				var f: float = float(k + 1) / maxf(1.0, float(s.trail.size()))
				host.draw_line(last_p, s.trail[k], Color(scol, f * (0.68 if st in ["lance", "homing"] else 0.36)), sr * f * 0.9, true)
				last_p = s.trail[k]
		if float(s.get("stasis_t", 0.0)) > 0.0:
			var st_max: float = maxf(0.05, float(s.get("stasis_max_t", s.stasis_t)))
			var st_prog: float = clampf(1.0 - float(s.stasis_t) / st_max, 0.0, 1.0)
			var st_dir: Vector2 = Vector2(s.p).direction_to(host.pilot)
			var st_urgent: bool = st_prog > 0.80
			host.draw_line(s.p, s.p + st_dir * lerpf(48.0, 82.0, st_prog), Color(Display.EF_YELLOW, lerpf(0.38, 0.92, st_prog)), lerpf(1.2, 2.2, st_prog), true)
			host.draw_arc(s.p, sr + 5.2, 0.0, TAU, 16, Color(Display.EF_YELLOW, 0.22), 1.2, true)
			host.draw_arc(s.p, sr + 5.2, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.03, st_prog), 20, Color("FFF6C4") if st_urgent else Display.EF_YELLOW, 2.2 if st_urgent else 1.8, true)
		if not dense_es or st == "cluster":
			Display.glow(host, s.p, sr * (1.45 if st == "cluster" else 1.15), scol)
		# 深色高对比描边基底，防止叠加在玩家亮青/金色激光上时被吞色
		if st == "cluster":
			var sp_max: float = float(s.get("split_max_t", 0.0))
			var sp_t: float = float(s.get("split_t", 0.0))
			var sp_prog: float = clampf(1.0 - sp_t / maxf(0.05, sp_max), 0.0, 1.0) if sp_max > 0.0 else 0.0
			var urgent: bool = sp_max > 0.0 and sp_t <= 0.18
			var pulse_r: float = sr * (1.0 + (0.22 if urgent else 0.14) * sin(host.elapsed * (34.0 if urgent else 20.0)))
			host.draw_circle(s.p, pulse_r + 2.4, Color("26040A", 0.92))
			host.draw_circle(s.p, pulse_r, Color("FF9A3C") if urgent else scol)
			var ring_r: float = pulse_r + 4.0
			if sp_max > 0.0:
				host.draw_arc(s.p, ring_r, 0.0, TAU, 22, Color("FFD4D8", 0.22), 1.3, true)
				var arc_col: Color = Color("FFF8DC") if urgent else Color("FFD4D8").lerp(Display.EF_YELLOW, sp_prog * 0.7)
				host.draw_arc(s.p, ring_r, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.03, sp_prog), 24, arc_col, 2.5 if urgent else 2.0, true)
			else:
				host.draw_arc(s.p, ring_r, host.elapsed * 5.0, host.elapsed * 5.0 + PI * 1.4, 20, Color("FFD4D8"), 1.8, true)
			host.draw_circle(s.p, sr * (0.52 if urgent else 0.45), Color("FFF2F5"))
		elif st in ["lance", "homing", "petal"]:
			var fwd: Vector2 = s.v.normalized() if s.v.length_squared() > 0.1 else Vector2.LEFT
			var side := fwd.orthogonal()
			var len_f := 2.4 if st == "lance" else (1.85 if st == "homing" else 1.55)
			var wid_f := 0.55 if st == "lance" else 0.82
			var p0: Vector2 = s.p + fwd * (sr * len_f)
			var p1: Vector2 = s.p + side * (sr * wid_f)
			var p2: Vector2 = s.p - fwd * (sr * 1.15)
			var p3: Vector2 = s.p - side * (sr * wid_f)
			host.draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), scol)
			host.draw_polyline(PackedVector2Array([p0, p1, p2, p3, p0]), Color("24040C", 0.92), 2.0, not dense_es)
			host.draw_circle(s.p + fwd * (sr * 0.35), sr * 0.38, Color("FFF2F5"))
		else:
			host.draw_circle(s.p, sr + 2.2, Color("26040A", 0.92))
			host.draw_circle(s.p, sr, scol)
			host.draw_circle(s.p, sr * 0.42, Color("FFF2F5"))
	# 火花、暴击/破盾光斩星芒与高对比战斗伤害飘字
	host._draw_sparks()
	for isl in host.impact_slashes:
		var sa = clampf(float(isl.life) / maxf(0.01, float(isl.max_life)), 0.0, 1.0)
		var sp: Vector2 = isl.p
		var sc: Color = isl.col
		var sr: float = float(isl.rad) * (1.35 - 0.35 * sa)
		var d1 = Vector2.from_angle(float(isl.ang))
		var d2 = d1.orthogonal()
		host.draw_line(sp - d1 * sr, sp + d1 * sr, Color(sc, sa * 0.92), 3.6 * sa, true)
		host.draw_line(sp - d2 * (sr * 0.75), sp + d2 * (sr * 0.75), Color(sc, sa * 0.85), 2.8 * sa, true)
		host.draw_line(sp - d1 * (sr * 0.65), sp + d1 * (sr * 0.65), Color(1, 1, 1, sa), 1.6 * sa, true)
		host.draw_arc(sp, sr * 0.72, 0.0, TAU, 18, Color(sc, sa * 0.45), 1.4, true)
	for pop in host.popups:
		var pa = clampf(float(pop.life) / maxf(0.01, float(pop.max_life)), 0.0, 1.0)
		var psz: int = int(pop.get("size", 12))
		var ptxt = String(pop.text)
		host.draw_string(host.font, Vector2(pop.p) + Vector2(1.0, 1.2), ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, psz, Color(0.02, 0.04, 0.08, pa * 0.85))
		host.draw_string(host.font, pop.p, ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, psz, Color(pop.color, pa))
	# 全息折光塔、绯月回旋斩与协同射束、绯红闪刃轨（区分 1/2 基础 vs 2/2 金辉超载！）
	for vx in host.skill_vortexes:
		Display.draw_skill_vortex(host, host.pilot, float(vx.radius), float(vx.angle), float(vx.life) / maxf(0.01, float(vx.max_life)), bool(vx.overcharged))
	for py in host.pylons:
		Roster.draw_prism_pylon(host, py, host.elapsed, shake_off)
	host._draw_pylon_beams()
	for sl in host.slash_trails:
		var sa: float = clampf(float(sl.life) / maxf(0.01, float(sl.max_life)), 0.0, 1.0)
		var sl_oc: bool = bool(sl.get("overcharged", false))
		host.draw_line(sl.a, sl.b, Color(Display.GOLD if sl_oc else Display.RED, sa * (0.42 if sl_oc else 0.32)), (36.0 if sl_oc else 26.0) * sa, true)
		host.draw_line(sl.a, sl.b, Color(Display.RED if sl_oc else Display.GOLD, sa * 0.90), (14.0 if sl_oc else 7.0) * sa, true)
		host.draw_line(sl.a, sl.b, Color(1, 1, 1, sa), (3.4 if sl_oc else 2.4) * sa, true)
	# 相位冲刺残影（使用角色真实 2D 小人透明幻影）
	if host.overdrive_t > 0.0:
		host.draw_arc(host.pilot, 36.0 + sin(host.elapsed * 14.0) * 2.5, host.elapsed * 3.0, host.elapsed * 3.0 + TAU * 0.8, 28, Color(Display.MINT, 0.72), 2.2, true)
	if host.combo_count >= 5:
		host.draw_arc(host.pilot + Vector2(0, 22), 24.0, host.elapsed * 2.5, host.elapsed * 2.5 + TAU * 0.85, 24, Color(Display.GOLD, 0.58), 2.0, true)
	for gh in host.dash_ghosts:
		var ga = clampf(float(gh.life) / maxf(0.01, float(gh.max_life)), 0.0, 1.0)
		Roster.draw_character(host, host.char_data, gh.p, float(gh.angle), host.plan.laser, host.elapsed, 0.96, 0.0, false, Color(host.char_data.accent, ga * 0.45), false)
	# 玩家 2D 机师小人（无敌帧改为高光半透明相移闪烁而非完全消失，保证观感清晰）
	var inv_tint = Color.WHITE
	if host.armor_break_flash > 0.0:
		# 六片盾面沿法线散开，复用破甲闪光计时，不额外创建粒子节点。
		var fade = host.armor_break_flash / host.ARMOR_BREAK_DURATION
		var center = host.player_core_pos()
		for side in 6:
			var normal = Vector2.RIGHT.rotated(side * TAU / 6.0)
			var mid = center + normal * lerpf(68.0, 26.0, fade)
			var edge = normal.orthogonal() * (8.0 + 7.0 * fade)
			host.draw_line(mid - edge, mid + edge, Color(Display.CYAN, fade), 1.0 + 2.0 * fade, true)
	if host.armor_regening and host.player_armor < host.player_max_armor:
		# 脱战青甲自动回充微光脉冲环（角色周身柔光上升，直观感知护甲回充）
		for ri in 2:
			var prog = fmod(host.elapsed * 1.4 + float(ri) * 0.5, 1.0)
			var ry = lerpf(24.0, -24.0, prog)
			var ra = sin(prog * PI) * 0.65
			host.draw_arc(host.pilot + Vector2(0, ry), 24.0 + prog * 4.0, PI * 0.15, PI * 0.85, 16, Color(Display.CYAN, ra), 1.8, true)
	if host.invuln > 0.0:
		if int(host.elapsed * 20.0) % 2 == 1:
			inv_tint = Color(0.85, 0.96, 1.0, 0.58)
		host.draw_arc(host.pilot, 30.0, 0, TAU, 24, Color(Display.CYAN, 0.42), 1.6, true)
	if host.tutorial_mode:
		host.tutorial.draw_world(host, host, host.elapsed)
	Roster.draw_character(host, host.char_data, host.pilot, host.aim.angle(), host.plan.laser, host.elapsed, 1.0, host.cooldown, host.pilot_moving, inv_tint)
	# 胸口核心源判定点（清晰标示真实受击范围 7.5px，仅击中此核心扣血）
	var cpos_d = host.player_core_pos()
	var core_pulse = 1.0 + 0.12 * sin(host.elapsed * 9.0)
	host.draw_circle(cpos_d, host.CORE_HIT_RADIUS + 1.8, Color("050C16", 0.88))
	host.draw_arc(cpos_d, host.CORE_HIT_RADIUS * core_pulse, 0.0, TAU, 18, Color("7AFBFF"), 1.9, true)
	var cdia = PackedVector2Array([cpos_d + Vector2(0, -4.8), cpos_d + Vector2(4.8, 0), cpos_d + Vector2(0, 4.8), cpos_d + Vector2(-4.8, 0)])
	host.draw_colored_polygon(cdia, Color.WHITE)
	# 角色脚下极简仪表组：上=分段弹匣/激光燃料条，中=前后两格技能条，下=青色冲刺细条
	_draw_pilot_ammo_bar(host)
	var sk_full_p = host.skill_energy >= host.SKILL_COST_OVERCHARGE - host.SKILL_EPSILON
	var sk_basic_p = host.skill_energy >= host.SKILL_COST_BASIC - host.SKILL_EPSILON
	var sk_pulse_p = 0.5 + 0.5 * sin(host.elapsed * 8.5)
	var p_bar_x = host.pilot.x - 24.0
	var p_bar_y = host.pilot.y + 34.5
	var p_cell_w = 22.0
	var p_mid = 4.0
	host.draw_rect(Rect2(p_bar_x - 1.5, p_bar_y - 1.0, 51.0, 6.8), Color("0C0C0E", 0.88))
	for pci in 2:
		var pcx = p_bar_x + float(pci) * (p_cell_w + p_mid)
		var pfill: float = clampf((host.skill_energy - float(pci) * 2.0) * 0.5, 0.0, 1.0)
		var pcol: Color = Display.GOLD if (pci == 1 or sk_full_p) else host.char_data.accent
		host.draw_rect(Rect2(pcx, p_bar_y, p_cell_w, 4.6), Color("242426"))
		if pfill > 0.01:
			var lit_c = pcol.lerp(Display.EF_YELLOW_HOVER, 0.25 * sk_pulse_p) if (sk_full_p and pfill >= 0.999) else pcol
			host.draw_rect(Rect2(pcx, p_bar_y, p_cell_w * pfill, 4.6), lit_c)
	var dash_prog = 1.0 - clampf(host.dash_cd / host.dash_cooldown_max(), 0.0, 1.0)
	var dbar = Rect2(p_bar_x, p_bar_y + 6.5, 48.0, 2.5)
	host.draw_rect(dbar, Color("141416", 0.88))
	host.draw_rect(Rect2(dbar.position, Vector2(dbar.size.x * dash_prog, dbar.size.y)), Display.CYAN if host.dash_cd > 0.0 else Color(Display.CYAN, 0.45))
	if sk_full_p or sk_basic_p:
		var pip_col: Color = Display.EF_YELLOW if sk_full_p else host.char_data.accent
		var pip_r = Rect2(p_bar_x + 51.5, p_bar_y - 4.0, 22.0, 13.0)
		Display.pill(host, pip_r, Color("18181A", 0.94), pip_col)
		label(host, Vector2(pip_r.position.x, pip_r.position.y + 9.5), "★E" if sk_full_p else "⚡E", 9, pip_col, pip_r.size.x)
	if host.skill_ready_flash > 0.0:
		var rf_s = clampf(host.skill_ready_flash / (1.8 if host.skill_ready_tier >= 2 else 1.2), 0.0, 1.0)
		if host.skill_ready_tier >= 2:
			host.draw_arc(host.pilot, 30.0 + (1.0 - rf_s) * 28.0, 0.0, TAU, 28, Color(Display.GOLD, rf_s * 0.95), 2.6, true)
			host.draw_arc(host.pilot, 24.0 + (1.0 - rf_s) * 16.0, 0.0, TAU, 24, Color(host.char_data.accent, rf_s * 0.85), 1.8, true)
		else:
			host.draw_arc(host.pilot, 26.0 + (1.0 - rf_s) * 18.0, 0.0, TAU, 24, Color(host.char_data.accent, rf_s * 0.85), 2.0, true)
	host.draw_set_transform(Vector2.ZERO)
	var mouse = host.get_global_mouse_position()
	if host.phase == "combat" and not host.settings_open and host.FIELD.has_point(mouse):
		if host.show_aim_guide:
			host.draw_dashed_line(host.pilot + host.aim * 26, mouse - host.aim * 10, Color(host.char_data.accent, 0.2), 1.2, 8.0)
		host.draw_arc(mouse, 10.0, 0, TAU, 20, Color(host.char_data.accent, 0.6), 1.2, true)
		host.draw_circle(mouse, 2.0, Color.WHITE)
	draw_combat_hud(host)
	# 破甲瞬间青电边缘警报 + 低血量/胸口核心受击绯红边警报
	if host.armor_break_flash > 0.0:
		var ab_a = clampf(host.armor_break_flash / host.ARMOR_BREAK_DURATION, 0.0, 1.0) * 0.52
		var abc = Color("42E8FF", ab_a)
		host.draw_rect(Rect2(0, 56, 1280, 10), abc)
		host.draw_rect(Rect2(0, 710, 1280, 10), abc)
		host.draw_rect(Rect2(0, 56, 10, 664), abc)
		host.draw_rect(Rect2(1270, 56, 10, 664), abc)
	var hp_r_v = host.player_hp / maxf(1.0, host.player_max_hp)
	var vig_a = maxf(host.hurt_flash * 0.72, (0.28 * (0.55 + 0.45 * sin(host.elapsed * 7.0))) if (host.phase == "combat" and hp_r_v < 0.32) else 0.0)
	if vig_a > 0.01:
		var vc = Color("FF2244", vig_a)
		host.draw_rect(Rect2(0, 56, 1280, 14), vc)
		host.draw_rect(Rect2(0, 706, 1280, 14), vc)
		host.draw_rect(Rect2(0, 56, 14, 664), vc)
		host.draw_rect(Rect2(1266, 56, 14, 664), vc)
	if host.transition_t > 0.0:
		var ta = clampf(host.transition_t / 0.26, 0.0, 1.0)
		host.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", ta * 0.65))
		var scan_y = lerpf(66.0, 694.0, 1.0 - ta)
		host.draw_line(Vector2(26, scan_y), Vector2(1254, scan_y), Color(Display.EF_YELLOW, ta * 0.85), 2.4)
	if host.tutorial_mode and host.phase == "combat":
		host.tutorial.draw_hud(host, host)
	if host.show_telemetry and host.phase == "combat":
		host.budget.draw_hud(host, host.font, Vector2(host.FIELD.end.x - 304, host.FIELD.end.y - 34))
	if host.phase == "reward":
		draw_reward_overlay(host)
	elif host.phase in ["victory", "defeat"]:
		draw_end_overlay(host)
