extends RefCounted

# 试射记录、靶场与工作台共用视觉与基础绘制规范。仅影响呈现，不修改判定。
const MINT := Color("4FEAC8")
const CYAN := Color("5DEAFF")
const BLUE := Color("65AEFF")
const IRIS := Color("B38CFF")
const HOT := Color("FFE3A7")
const GOLD := Color("FFC262")
const TEXT := Color("EAF3FF")
const DIM := Color("8FA4B8")
const BASE := Color("070C14")
const PANEL := Color("0F1824")
const CARD := Color("131F2E")
const GRID := Color("1E3042")
const BORDER := Color("2A4156")
const FIELD := Color("09121C")
const RED := Color("FF6B7E")

static func rounded_box(c:CanvasItem, r:Rect2, fill:Color, border:=Color.TRANSPARENT, radius:=6, width:=1.0, top_glow:=false) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	if border.a > 0.001:
		sb.border_color = border
		sb.set_border_width_all(maxi(1, roundi(width)))
	c.draw_style_box(sb, r)
	if top_glow and r.size.x > radius*2 + 8:
		c.draw_line(Vector2(r.position.x + radius, r.position.y + 1), Vector2(r.end.x - radius, r.position.y + 1), Color(1, 1, 1, 0.08), 1.0)

static func pill(c:CanvasItem, r:Rect2, fill:Color, border:Color) -> void:
	rounded_box(c, r, fill, border, int(minf(r.size.y * 0.5, 10.0)), 1.0)

static func keycap(c:CanvasItem, font:Font, p:Vector2, key:String, desc:String, accent:=MINT, sz:=14) -> float:
	var kw := maxf(24.0, font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, sz - 1).x + 14.0)
	var box := Rect2(p.x, p.y - 16, kw, 22)
	rounded_box(c, box, Color("132232"), Color(accent, 0.45), 5, 1.0, true)
	c.draw_string(font, Vector2(box.position.x, p.y), key, HORIZONTAL_ALIGNMENT_CENTER, kw, sz - 1, accent)
	var dw := font.get_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	c.draw_string(font, Vector2(box.end.x + 6, p.y), desc, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, DIM)
	return kw + 6.0 + dw + 18.0

static func brackets(c:CanvasItem, r:Rect2, col:Color, side:=11.0, width:=1.6) -> void:
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			var tip := r.get_center() + r.size * Vector2(dx, dy) * 0.5
			c.draw_polyline(PackedVector2Array([tip - Vector2(dx * side, 0), tip, tip - Vector2(0, dy * side)]), col, width, true)

static func grid(c:CanvasItem, r:Rect2, space:=32.0) -> void:
	c.draw_rect(r, FIELD)
	var mid := r.get_center().round()
	# 微弱中心聚光层次，突出作战与回放主体区域
	c.draw_circle(mid, minf(r.size.x, r.size.y) * 0.58, Color("112336", 0.24))
	c.draw_circle(mid, minf(r.size.x, r.size.y) * 0.32, Color("152C42", 0.18))
	for i in range(-int(r.size.x / 2 / space), int(r.size.x / 2 / space) + 1):
		var x := mid.x + space * i
		var major := (i % 4 == 0)
		c.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(GRID, 0.72 if major else 0.34))
		for j in range(-int(r.size.y / 2 / space), int(r.size.y / 2 / space) + 1):
			var y := mid.y + space * j
			if i == 0:
				var ymajor := (j % 4 == 0)
				c.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(GRID, 0.72 if ymajor else 0.34))
			if i % 2 == 0 and j % 2 == 0:
				c.draw_circle(Vector2(x, y), 1.35 if (major and j % 4 == 0) else 1.0, Color("3A5268", 0.75))
		for y in [r.position.y, r.end.y]:
			c.draw_line(Vector2(x, y), Vector2(x, y + (7 if major else 3) * signf(mid.y - y)), Color("4B6780", 0.85))
	for j in range(-int(r.size.y / 2 / space), int(r.size.y / 2 / space) + 1):
		var y := mid.y + space * j
		for x in [r.position.x, r.end.x]:
			c.draw_line(Vector2(x, y), Vector2(x + (6 if j % 4 == 0 else 2.5) * signf(mid.x - x), y), Color("4B6780", 0.65))
	# 细微中心轴十字线
	c.draw_line(Vector2(r.position.x + 12, mid.y), Vector2(r.end.x - 12, mid.y), Color(MINT, 0.08), 1.0)
	c.draw_rect(r, BORDER, false, 1.2)
	brackets(c, r, Color(MINT, 0.82), 13.0, 1.8)

static func glow(c:CanvasItem, p:Vector2, r:float, col:Color) -> void:
	c.draw_circle(p, r * 2.8, Color(col, 0.05))
	c.draw_circle(p, r * 1.85, Color(col, 0.11))
	c.draw_circle(p, r, Color(col, 0.28))

static func target(c:CanvasItem, p:Vector2, r:float, hp:float, flash:=false, t:=0.0) -> void:
	var ratio := clampf(hp / 75.0, 0.0, 1.0)
	var base_col := RED.lerp(GOLD, 0.22) if ratio < 0.35 else RED
	var col := TEXT if flash else base_col
	if hp <= 0:
		c.draw_circle(p, r * 0.9, Color("101923", 0.5))
		c.draw_arc(p, r, 0, TAU, 36, Color(DIM, 0.32), 1.4, true)
		for s in [-1, 1]:
			c.draw_line(p + Vector2(-6, s * 6), p + Vector2(6, -s * 6), Color(DIM, 0.7), 1.6, true)
		return
	# 外环微弱预警光晕与旋转刻度
	c.draw_circle(p, r * 1.28, Color(col, 0.12 if flash else 0.05))
	c.draw_circle(p, r, Color("1C0F1B"))
	c.draw_circle(p, r * 0.78, Color(col, 0.16 if flash else 0.10))
	var spin := t * 0.65
	for k in 4:
		var a0 := spin + k * PI / 2.0 + 0.14
		var a1 := spin + (k + 1) * PI / 2.0 - 0.14
		c.draw_arc(p, r, a0, a1, 14, col, 2.4, true)
		var tick_dir := Vector2.from_angle(spin + k * PI / 2.0)
		c.draw_line(p + tick_dir * (r - 2.0), p + tick_dir * (r + 3.5), Color(col, 0.7), 1.4, true)
	c.draw_arc(p, r * 0.60, 0, TAU, 32, Color(col, 0.72), 1.4, true)
	c.draw_circle(p, r * 0.32, Color(col, 0.28))
	c.draw_circle(p, r * 0.18, TEXT if flash else col)
	if flash:
		c.draw_arc(p, r * 1.22, 0, TAU, 36, Color(HOT, 0.75), 1.8, true)
	# 精致护甲/生命条
	var bar_w := maxf(r * 2.1, 34.0)
	var bar := Rect2(p.x - bar_w * 0.5, p.y - r - 11, bar_w, 4.5)
	c.draw_rect(bar.grow(1), Color("0B1118", 0.9))
	c.draw_rect(bar, Color("3A212C"))
	var fill := Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y))
	c.draw_rect(fill, col)
	if ratio > 0.02:
		c.draw_rect(Rect2(fill.end.x - 1.5, fill.position.y, 1.5, fill.size.y), Color(1, 1, 1, 0.75))

static func beam(c:CanvasItem, paths:Array, contacts:Array, width:float, t:float, origin:=Vector2.ZERO, zoom:=1.0, alpha:=1.0, reflections:Array=[]) -> void:
	if paths.is_empty() or alpha <= 0.01:
		return
	var Pattern = preload("res://scripts/pattern.gd")
	var Fusion = preload("res://scripts/fusion.gd")
	var transform := Transform2D(0, Vector2(zoom, zoom), 0, origin)
	var joints := []
	var mod_nodes := []
	var fused_nodes := []
	var ends := []
	var dense := paths.size() > 10
	var very_dense := paths.size() > 18
	for path in paths:
		var pts: PackedVector2Array = transform * path.points
		if pts.size() < 2:
			continue
		var tone: String = path.get("tone", "")
		var is_star: bool = path.get("star", false)
		var is_super: bool = bool(path.get("super_fused", false))
		var col := MINT
		if tone != "" and Fusion.COLORS.has(tone):
			col = Color("E66BFF") if (tone == "purple" and is_super) else Fusion.COLORS[tone]
		elif is_star and path.depth == 0:
			col = GOLD
		elif path.depth > 0:
			col = BLUE if path.hue < 0 else (IRIS if path.hue > 0 else CYAN)
		var w := clampf(width * sqrt(path.scale) * pow(0.88, path.depth) * minf(zoom, 1.05) * (1.14 if is_super else 1.0), 1.2, 16.0 if is_super else 14.0) * (0.45 + 0.55 * alpha)
		# 自适应渲染 LOD：多分支高密光束自动合并光晕通道，防止分裂过多时 2D 抗锯齿 draw call 暴涨掉帧
		if not dense:
			if is_super and tone == "purple":
				c.draw_polyline(pts, Color(GOLD, 0.14 * alpha), w * 4.4, true)
			c.draw_polyline(pts, Color(col, 0.06 * alpha), w * 4.2, true)
			c.draw_polyline(pts, Color(col, 0.16 * alpha), w * 2.2, true)
			c.draw_polyline(pts, Color(col, 0.88 * alpha), w, true)
			c.draw_polyline(pts, Color("FFF8FF" if is_super else "F6FFFF", alpha), maxf(1.2, w * (0.42 if is_super else 0.38)), true)
		else:
			if is_super and tone == "purple":
				c.draw_polyline(pts, Color(GOLD, 0.16 * alpha), w * 2.6, false)
			c.draw_polyline(pts, Color(col, 0.22 * alpha), w * 2.1, false)
			c.draw_polyline(pts, Color(col, 0.88 * alpha), w, false)
			c.draw_polyline(pts, Color("FFF8FF" if is_super else "F6FFFF", alpha), maxf(1.0, w * 0.35), false)
		if alpha > 0.5 and not very_dense:
			var stride := 130.0 if dense else 84.0
			var travel := fposmod(t * 210.0 + path.hue * 29.0, stride)
			for j in range(1, pts.size()):
				var dist := pts[j - 1].distance_to(pts[j])
				while travel < dist:
					var dot := pts[j - 1].lerp(pts[j], travel / dist)
					c.draw_circle(dot, w * 0.52, Color(1, 1, 1, 0.8 * alpha))
					travel += stride
				travel -= dist
		var nkind: String = path.get("node_kind", "")
		if path.get("fused", false) or nkind == "fused":
			fused_nodes.append([pts[-1], is_super])
		elif path.split or nkind == "split":
			joints.append([pts[-1], is_star, col])
		elif path.joint and nkind != "":
			mod_nodes.append([pts[-1], nkind, path.get("node_dir", Vector2.RIGHT), col])
		elif not path.joint:
			ends.append([pts[-1], col, w, is_star, path.get("growing", false)])
	for end in ends:
		var ep: Vector2 = end[0]
		var ecol: Color = end[1]
		var ew: float = end[2]
		var estar: bool = end[3]
		var growing: bool = end[4]
		if not very_dense:
			glow(c, ep, ew * (1.35 if growing else 0.95), Color(ecol, ecol.a * alpha))
		if estar:
			var sr := maxf(6.5, ew * 1.1)
			c.draw_colored_polygon(Pattern.star_points(ep, sr, t * 3.2), Color(GOLD, alpha))
			c.draw_circle(ep, sr * 0.32, Color(1, 1, 1, alpha))
		else:
			if growing and alpha > 0.5 and not very_dense:
				c.draw_arc(ep, maxf(5.0, ew * 1.15), 0, TAU, 18, Color(TEXT, 0.72 * alpha), 1.4, not dense)
			c.draw_circle(ep, maxf(2.0, ew * (0.58 if growing else 0.42)), Color(1, 1, 1, alpha))
	# 模块作用节点可视化：偏折镜翼 / 加速环 / 重弹聚能环 / 索敌准环 / 中继点
	for mn in mod_nodes:
		var mp: Vector2 = mn[0]
		var nk: String = mn[1]
		var ndir: Vector2 = mn[2]
		var mcol: Color = mn[3]
		var perp := ndir.orthogonal()
		if nk == "turn":
			c.draw_line(mp - perp * 9.0, mp + perp * 9.0, Color(CYAN, 0.9 * alpha), 2.6, true)
			c.draw_circle(mp, 3.2, Color(1, 1, 1, alpha))
		elif nk == "speed_up":
			for off in [-3.5, 2.5]:
				var cp: Vector2 = mp + ndir * float(off)
				c.draw_polyline(PackedVector2Array([cp - ndir * 5.0 + perp * 7.0, cp + ndir * 4.0, cp - ndir * 5.0 - perp * 7.0]), Color(BLUE, 0.9 * alpha), 1.8, true)
		elif nk == "speed_down":
			c.draw_arc(mp, 6.5, 0, TAU, 18, Color(DIM, 0.85 * alpha), 1.6, true)
			c.draw_circle(mp, 2.6, Color(mcol, alpha))
		elif nk == "heavy":
			glow(c, mp, 9.0, Color(GOLD, alpha))
			c.draw_arc(mp, 8.2, 0, TAU, 22, Color(GOLD, 0.9 * alpha), 2.4, true)
			c.draw_circle(mp, 3.6, Color(HOT, alpha))
		elif nk == "seek":
			var sr := 8.0 + sin(t * 8.0) * 0.8
			c.draw_arc(mp, sr, t * 2.5, t * 2.5 + 1.2, 12, Color(MINT, 0.9 * alpha), 1.8, true)
			c.draw_arc(mp, sr, t * 2.5 + PI, t * 2.5 + PI + 1.2, 12, Color(MINT, 0.9 * alpha), 1.8, true)
			c.draw_circle(mp, 2.8, Color(CYAN, alpha))
		elif nk == "wait":
			c.draw_arc(mp, 5.2, 0, TAU, 14, Color(DIM, 0.7 * alpha), 1.3, true)
	for jdata in joints:
		var p: Vector2 = jdata[0]
		var jstar: bool = jdata[1]
		var jcol: Color = GOLD if jstar else MINT
		var r := 7.8 + sin(7.0 * t) * 0.85
		if not very_dense:
			glow(c, p, r * 1.75, Color(jcol, alpha))
		if jstar:
			c.draw_colored_polygon(Pattern.star_points(p, r * 1.15, t * 2.5), Color(GOLD, alpha))
			c.draw_circle(p, 3.0, Color(1, 1, 1, alpha))
		else:
			var lens := PackedVector2Array([p + Vector2(-r, 0), p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
			c.draw_colored_polygon(lens.slice(0, 4), Color("164258", alpha))
			c.draw_polyline(lens, Color("ECFFFF", alpha), 1.8, not dense)
			c.draw_circle(p, 3.2, Color(CYAN, alpha))
		if not very_dense:
			for j in 2:
				c.draw_arc(p, r + 4.2, j * PI + t * 2.2, j * PI + t * 2.2 + 1.55, 16, Color(jcol, 0.85 * alpha), 1.5, not dense)
	for fdata in fused_nodes:
		var fp: Vector2 = fdata[0]
		var fsuper: bool = bool(fdata[1])
		var r := (12.0 if fsuper else 10.5) + sin(9.0 * t) * 1.2
		var fcol: Color = Color("E66BFF") if fsuper else Color(Fusion.COLORS.purple)
		glow(c, fp, r * (2.5 if fsuper else 2.1), Color(GOLD if fsuper else fcol, alpha))
		var crystal := PackedVector2Array([fp + Vector2(-r, 0), fp + Vector2(0, -r * 0.85), fp + Vector2(r, 0), fp + Vector2(0, r * 0.85), fp + Vector2(-r, 0)])
		c.draw_colored_polygon(crystal.slice(0, 4), Color("4A1B66" if fsuper else "3A1859", alpha))
		c.draw_polyline(crystal, Color(GOLD if fsuper else Color("F3D6FF"), alpha), 2.2 if fsuper else 2.0, true)
		c.draw_circle(fp, 4.4 if fsuper else 4.0, Color(1, 1, 1, alpha))
		for j in 3:
			c.draw_arc(fp, r + 5.2, j * TAU / 3.0 + t * 3.2, j * TAU / 3.0 + t * 3.2 + 1.1, 16, Color(GOLD if fsuper else fcol, 0.92 * alpha), 2.0 if fsuper else 1.8, true)
	# 墙面/镜面反射光斑：按距离去重 + 柔光同色光核替代突兀白框圆圈，高密分支同样干净利落
	var drawn_refs: Array[Vector2] = []
	for ref in reflections:
		var rp: Vector2 = transform * ref.p
		var dup_ref := false
		for prev_rp in drawn_refs:
			if prev_rp.distance_squared_to(rp) < 121.0:
				dup_ref = true
				break
		if dup_ref:
			continue
		drawn_refs.append(rp)
		var rcol: Color = Fusion.COLORS.get(ref.get("tone", ""), CYAN)
		c.draw_circle(rp, 7.2, Color(rcol, 0.22 * alpha))
		c.draw_circle(rp, 3.8, Color(rcol, 0.72 * alpha))
		c.draw_circle(rp, 1.9, Color(1, 1, 1, 0.92 * alpha))
	if alpha > 0.5:
		var max_hits: int = mini(contacts.size(), 10 if dense else contacts.size())
		var spark_n: int = 3 if dense else 6
		for hi in max_hits:
			var hit: Dictionary = contacts[hi]
			var p: Vector2 = transform * hit.point
			if not very_dense:
				glow(c, p, 9.5, HOT)
			for i in spark_n:
				var f := fposmod(t * 4.5 + i * 0.37, 1.0)
				var dir: Vector2 = -hit.dir.rotated((i - float(spark_n - 1) * 0.5) * 0.52)
				c.draw_line(p + dir * f * 10.0, p + dir * f * 23.0, Color(HOT, 1.0 - f), 1.8, not dense)
			c.draw_circle(p, 3.8, Color.WHITE)

static func burn_zone(c: CanvasItem, center: Vector2, radius: float, life_ratio: float, phase: float, t: float, ember_count := 5) -> void:
	var fade: float = clampf(life_ratio * 3.2, 0.0, 1.0)
	if fade <= 0.01 or radius <= 1.0:
		return
	var Pattern = preload("res://scripts/pattern.gd")
	var pulse := 1.0 + 0.04 * sin(t * 11.0 + center.x * 0.05)
	var r_draw := radius * pulse
	# 1) 灼烧热浪分层底盘：深红炽烤外圈 + 橙红火床 + 金白灼热中心
	c.draw_circle(center, r_draw * 1.04, Color("FF3314", 0.14 * fade))
	c.draw_circle(center, r_draw * 0.88, Color("FF5C1A", 0.18 * fade))
	c.draw_circle(center, r_draw * 0.56, Color("FF9A2E", 0.19 * fade))
	c.draw_circle(center, r_draw * 0.28, Color("FFE07A", 0.22 * fade))
	# 2) 外环跃动火舌群（12 簇摇曳火焰尖，一眼识别持续燃烧区域）
	var flame_n := 12
	for fi in flame_n:
		var ang := phase * 0.35 + TAU * float(fi) / float(flame_n)
		var flick := 0.65 + 0.35 * sin(t * 13.0 + float(fi) * 2.13)
		var base_p := center + Vector2.from_angle(ang) * (r_draw * 0.86)
		var out_dir := (Vector2.from_angle(ang) * 0.55 + Vector2(0.0, -0.85)).normalized()
		var side := Vector2(-out_dir.y, out_dir.x)
		var flen := clampf(r_draw * 0.28, 10.0, 20.0) * flick
		var fw := clampf(r_draw * 0.12, 4.5, 8.5)
		var sway := sin(t * 15.0 + float(fi) * 1.7) * 3.2
		var tip := base_p + out_dir * flen + side * sway
		var poly := PackedVector2Array([base_p - side * fw, base_p + out_dir * (flen * 0.35) - side * (fw * 0.55), tip, base_p + out_dir * (flen * 0.35) + side * (fw * 0.55), base_p + side * fw])
		c.draw_colored_polygon(poly, Color("FF521B", 0.48 * fade))
		var inner_tip := base_p + out_dir * (flen * 0.65) + side * (sway * 0.6)
		var inner_poly := PackedVector2Array([base_p - side * (fw * 0.48), inner_tip, base_p + side * (fw * 0.48)])
		c.draw_colored_polygon(inner_poly, Color("FFD15C", 0.66 * fade))
	# 3) 灼烧区边界与剩余时长高亮火环
	c.draw_arc(center, r_draw, 0.0, TAU, 36, Color("FF5A24", 0.72 * fade), 2.2, true)
	c.draw_arc(center, r_draw * 0.91, phase, phase + TAU * clampf(life_ratio, 0.0, 1.0), 32, Color(GOLD, 0.90 * fade), 2.4, true)
	# 4) 区域内升腾的星焰火舌与火星（保留「星环」基因同时凸显火海灼烧）
	var n_em := clampi(ember_count, 3, 7)
	for k in n_em:
		var ang := phase * 0.60 + TAU * float(k) / float(n_em)
		var ring_r := r_draw * (0.28 + 0.42 * absf(sin(t * 3.2 + float(k) * 1.37)))
		var lift := -fposmod(t * 34.0 + float(k) * 13.0, 18.0)
		var ep := center + Vector2.from_angle(ang) * ring_r + Vector2(sin(t * 8.0 + float(k)) * 3.0, lift)
		var esz := 4.8 + 1.8 * sin(t * 9.0 + float(k))
		# 小火苗尾焰
		var wisp := PackedVector2Array([ep + Vector2(-esz * 0.65, 3.0), ep + Vector2(0.0, -esz * 1.9), ep + Vector2(esz * 0.65, 3.0)])
		c.draw_colored_polygon(wisp, Color("FF6B24", 0.52 * fade))
		c.draw_colored_polygon(Pattern.star_points(ep, esz, t * 4.5 + float(k)), Color("FFC95C", 0.92 * fade))
		c.draw_circle(ep, esz * 0.34, Color("FFF8E3", 0.95 * fade))
	# 5) 中心炽烈星焰核心
	c.draw_colored_polygon(Pattern.star_points(center, 8.0 * pulse, -t * 2.8), Color("FF7A2E", 0.85 * fade))
	c.draw_circle(center, 3.4, Color("FFF8DF", 0.95 * fade))

# 近距感知牵引视觉（实弹）：飞入敌人/道具感知圈时点亮青色磁力锁环与柔光引力弧丝，越近吸力越强！
static func homing_pulls(c: CanvasItem, shots: Array, area: Rect2, t: float) -> void:
	if shots.is_empty():
		return
	var Fusion = preload("res://scripts/fusion.gd")
	var dense: bool = shots.size() > 36
	var locked_targets: Array[Vector2] = []
	var locked_strengths: Array[float] = []
	var link_drawn := 0
	for b in shots:
		if b.get("burn_zone", false) or not bool(b.get("homing_active", false)):
			continue
		var bp: Vector2 = b.p
		if not area.has_point(bp):
			continue
		var tp: Vector2 = b.get("homing_target_pos", Vector2.ZERO)
		var strength: float = clampf(float(b.get("homing_strength", 0.0)), 0.0, 1.0)
		var is_t3: bool = int(b.get("seek", 0)) >= 3
		var col: Color = Fusion.COLORS.get(String(b.get("tone", "")), GOLD if is_t3 else CYAN)
		# 弹头磁力感应收口环（越靠近目标半径越紧凑、越明亮；3 阶「磁暴锁链」升级金青双辉！）
		var halo_r := lerpf(12.0 if is_t3 else 11.5, 7.5, strength)
		var spin := t * ((7.2 if is_t3 else 5.5) + strength * 4.5)
		c.draw_arc(bp, halo_r, spin, spin + PI * 0.65, 10, Color(col, 0.40 + 0.45 * strength), 1.7 if is_t3 else 1.4, true)
		c.draw_arc(bp, halo_r, spin + PI, spin + PI * 1.65, 10, Color(CYAN if is_t3 else col, 0.36 + 0.42 * strength), 1.5 if is_t3 else 1.4, true)
		if not dense and link_drawn < 12 and tp != Vector2.ZERO and bp.distance_squared_to(tp) > 196.0:
			link_drawn += 1
			# 细腻弯曲引力弧丝（顺着弹丸当前速度自然过渡到目标）
			var vel: Vector2 = b.get("v", Vector2.RIGHT)
			var mid: Vector2 = bp.lerp(tp, 0.48)
			if vel.length_squared() > 1.0:
				var ctrl_off: Vector2 = (vel.normalized() * bp.distance_to(tp) * 0.22)
				mid = (bp + ctrl_off).lerp(tp, 0.46)
			var arc_pts := PackedVector2Array()
			for si in 6:
				var u := float(si) / 5.0
				var q := bp.lerp(mid, u).lerp(mid.lerp(tp, u), u)
				arc_pts.append(q)
			c.draw_polyline(arc_pts, Color(col, 0.14 + 0.24 * strength), 1.3, true)
		if tp != Vector2.ZERO:
			var merged := false
			for ti in locked_targets.size():
				if locked_targets[ti].distance_squared_to(tp) < 324.0:
					locked_strengths[ti] = maxf(locked_strengths[ti], strength)
					merged = true
					break
			if not merged and locked_targets.size() < 8:
				locked_targets.append(tp)
				locked_strengths.append(strength)
	# 去重后的目标引力捕获光括弧（同一目标被多弹牵引只画 1 组清爽光弧）
	for ti in locked_targets.size():
		var tp_d: Vector2 = locked_targets[ti]
		var st: float = locked_strengths[ti]
		var r_lock := lerpf(28.0, 23.0, st)
		var base_a := -t * 2.6 + float(ti) * 0.9
		var a_col := Color(CYAN, 0.26 + 0.34 * st)
		for k in 2:
			c.draw_arc(tp_d, r_lock, base_a + k * PI, base_a + k * PI + 0.72, 12, a_col, 1.6, true)

# 近距感知牵引视觉（星织激光）：在光束半路入圈起弯处点亮磁力入圈棱点与柔和引力连丝！
static func beam_pulls(c: CanvasItem, pull_links: Array, t: float, offset := Vector2.ZERO, zoom := 1.0) -> void:
	if pull_links.is_empty():
		return
	var Fusion = preload("res://scripts/fusion.gd")
	var locked_tgts: Array[Vector2] = []
	var drawn_n := mini(pull_links.size(), 8)
	for i in drawn_n:
		var pl: Dictionary = pull_links[i]
		var fp: Vector2 = Vector2(pl.from) * zoom + offset
		var tp: Vector2 = Vector2(pl.to) * zoom + offset
		var st: float = maxf(0.45, clampf(float(pl.get("strength", 0.5)), 0.0, 1.0))
		var tone: String = String(pl.get("tone", ""))
		var is_t3_b: bool = int(pl.get("seek_level", 2)) >= 3
		var col: Color = Fusion.COLORS.get(tone, GOLD if is_t3_b else CYAN)
		# 半路入圈起弯磁力菱点 + 呼吸光环（3 阶「磁暴锁链」升级金青双辉菱点！）
		var ring_r := ((9.0 if is_t3_b else 7.5) + 2.2 * sin(t * 9.0 + float(i))) * zoom
		c.draw_arc(fp, ring_r, 0.0, TAU, 16, Color(CYAN if is_t3_b else col, 0.50 * st), 1.6 if is_t3_b else 1.3, true)
		var d_sz := 4.2 * zoom
		var dia := PackedVector2Array([fp + Vector2(0, -d_sz), fp + Vector2(d_sz, 0), fp + Vector2(0, d_sz), fp + Vector2(-d_sz, 0)])
		c.draw_colored_polygon(dia, Color(col, 0.78 * st))
		c.draw_circle(fp, 1.7 * zoom, Color(1, 1, 1, 0.90))
		if fp.distance_squared_to(tp) > 256.0:
			c.draw_dashed_line(fp, tp, Color(col, 0.20 * st), 1.2, 6.0)
		var dup := false
		for prev in locked_tgts:
			if prev.distance_squared_to(tp) < 324.0:
				dup = true
				break
		if not dup and locked_tgts.size() < 6:
			locked_tgts.append(tp)
	for ti in locked_tgts.size():
		var tp_b: Vector2 = locked_tgts[ti]
		var r_b := 27.0 * zoom
		var a_b := -t * 3.0 + float(ti) * 1.1
		for k in 2:
			c.draw_arc(tp_b, r_b, a_b + k * PI, a_b + k * PI + 0.78, 12, Color(CYAN, 0.44), 1.6, true)

# 24 枚弹道/整枪模块 + 枪口 + 试制蓝图专属矢量图标（抗锯齿几何徽章，任意尺寸清晰锐利）
static func module_icon(c: CanvasItem, part: String, center: Vector2, sz: float, col: Color, alpha := 1.0) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	if a <= 0.01 or sz <= 1.0:
		return
	var pc := Color(col, col.a * a)
	var hi := Color(1.0, 1.0, 1.0, 0.90 * a)
	var fill := Color(col, 0.22 * a)
	var w := clampf(sz * 0.22, 1.35, 2.5)
	var s := sz
	match part:
		"枪口", "枪械":
			c.draw_rect(Rect2(center + Vector2(-s * 0.85, -s * 0.34), Vector2(s * 0.95, s * 0.68)), fill)
			c.draw_rect(Rect2(center + Vector2(-s * 0.85, -s * 0.34), Vector2(s * 0.95, s * 0.68)), pc, false, w)
			var flare := PackedVector2Array([
				center + Vector2(s * 0.18, 0.0),
				center + Vector2(s * 0.56, -s * 0.46),
				center + Vector2(s * 0.92, 0.0),
				center + Vector2(s * 0.56, s * 0.46)
			])
			c.draw_colored_polygon(flare, pc)
			c.draw_circle(center + Vector2(s * 0.52, 0.0), s * 0.16, hi)
		"试制":
			var dia := PackedVector2Array([
				center + Vector2(0.0, -s * 0.92), center + Vector2(s * 0.32, -s * 0.32),
				center + Vector2(s * 0.92, 0.0), center + Vector2(s * 0.32, s * 0.32),
				center + Vector2(0.0, s * 0.92), center + Vector2(-s * 0.32, s * 0.32),
				center + Vector2(-s * 0.92, 0.0), center + Vector2(-s * 0.32, -s * 0.32)
			])
			c.draw_colored_polygon(dia, fill)
			var rim := dia.duplicate(); rim.append(dia[0])
			c.draw_polyline(rim, pc, w, true)
			c.draw_circle(center, s * 0.22, hi)
		"加速":
			for off_x in [-s * 0.36, s * 0.24]:
				var ox := center.x + float(off_x)
				c.draw_polyline(PackedVector2Array([
					Vector2(ox - s * 0.34, center.y - s * 0.56),
					Vector2(ox + s * 0.32, center.y),
					Vector2(ox - s * 0.34, center.y + s * 0.56)
				]), pc, w * 1.15, true)
		"偏折":
			c.draw_line(center + Vector2(-s * 0.78, -s * 0.12), center + Vector2(-s * 0.05, -s * 0.12), pc, w, true)
			c.draw_line(center + Vector2(-s * 0.05, -s * 0.12), center + Vector2(s * 0.66, s * 0.56), pc, w, true)
			c.draw_line(center + Vector2(-s * 0.24, -s * 0.64), center + Vector2(s * 0.28, -s * 0.02), hi, w * 1.1, true)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(s * 0.80, s * 0.70),
				center + Vector2(s * 0.32, s * 0.62),
				center + Vector2(s * 0.68, s * 0.26)
			]), pc)
		"重弹":
			var hex := PackedVector2Array()
			for k in 6:
				hex.append(center + Vector2.from_angle(float(k) * TAU / 6.0) * (s * 0.84))
			c.draw_colored_polygon(hex, fill)
			hex.append(hex[0])
			c.draw_polyline(hex, pc, w * 1.1, true)
			c.draw_circle(center, s * 0.36, pc)
			c.draw_circle(center, s * 0.16, hi)
		"延时":
			c.draw_line(center + Vector2(-s * 0.58, -s * 0.78), center + Vector2(s * 0.58, -s * 0.78), pc, w, true)
			c.draw_line(center + Vector2(-s * 0.58, s * 0.78), center + Vector2(s * 0.58, s * 0.78), pc, w, true)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.44, -s * 0.68), center + Vector2(s * 0.44, -s * 0.68), center
			]), fill)
			c.draw_colored_polygon(PackedVector2Array([
				center, center + Vector2(s * 0.44, s * 0.68), center + Vector2(-s * 0.44, s * 0.68)
			]), fill)
			c.draw_polyline(PackedVector2Array([
				center + Vector2(-s * 0.46, -s * 0.74), center + Vector2(s * 0.46, s * 0.74),
				center + Vector2(-s * 0.46, s * 0.74), center + Vector2(s * 0.46, -s * 0.74)
			]), pc, w * 0.92, true)
			c.draw_circle(center, s * 0.14, hi)
		"减速":
			for k in 3:
				var ang := float(k) * PI / 3.0
				var d := Vector2.from_angle(ang) * (s * 0.84)
				c.draw_line(center - d, center + d, pc, w, true)
				var tip_a := center + d * 0.68
				var perp := d.orthogonal().normalized() * (s * 0.24)
				c.draw_line(tip_a, tip_a + perp, pc, w * 0.8, true)
				c.draw_line(tip_a, tip_a - perp, pc, w * 0.8, true)
			c.draw_circle(center, s * 0.24, hi)
		"索敌":
			c.draw_arc(center, s * 0.66, 0.0, TAU, 18, pc, w, true)
			for k in 4:
				var d := Vector2.from_angle(float(k) * PI * 0.5)
				c.draw_line(center + d * (s * 0.44), center + d * (s * 0.94), pc, w, true)
			c.draw_circle(center, s * 0.20, hi)
		"反弹":
			c.draw_line(center + Vector2(-s * 0.84, -s * 0.64), center + Vector2(s * 0.84, -s * 0.64), hi, w * 1.15, true)
			c.draw_polyline(PackedVector2Array([
				center + Vector2(-s * 0.68, s * 0.62),
				center + Vector2(0.0, -s * 0.54),
				center + Vector2(s * 0.64, s * 0.48)
			]), pc, w, true)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(s * 0.78, s * 0.68),
				center + Vector2(s * 0.36, s * 0.56),
				center + Vector2(s * 0.72, s * 0.22)
			]), pc)
		"穿甲":
			c.draw_arc(center + Vector2(s * 0.10, 0.0), s * 0.62, -1.15, 1.15, 12, Color(hi, 0.78 * a), w, true)
			c.draw_line(center + Vector2(-s * 0.86, 0.0), center + Vector2(s * 0.62, 0.0), pc, w * 1.1, true)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(s * 0.94, 0.0),
				center + Vector2(s * 0.32, -s * 0.36),
				center + Vector2(s * 0.46, 0.0),
				center + Vector2(s * 0.32, s * 0.36)
			]), pc)
		"爆炸":
			var pts := PackedVector2Array()
			for k in 16:
				var r_k := (s * 0.90) if (k % 2 == 0) else (s * 0.42)
				pts.append(center + Vector2.from_angle(float(k) * TAU / 16.0) * r_k)
			c.draw_colored_polygon(pts, fill)
			var rim_b := pts.duplicate(); rim_b.append(pts[0])
			c.draw_polyline(rim_b, pc, w * 0.9, true)
			c.draw_circle(center, s * 0.26, hi)
		"命散":
			c.draw_circle(center, s * 0.24, hi)
			for k in 5:
				var ang := -PI * 0.5 + float(k) * TAU / 5.0
				var d := Vector2.from_angle(ang)
				c.draw_line(center + d * (s * 0.34), center + d * (s * 0.84), pc, w, true)
				c.draw_circle(center + d * (s * 0.86), s * 0.14, pc)
		"分裂":
			var j := center + Vector2(-s * 0.10, 0.0)
			c.draw_line(center + Vector2(-s * 0.86, 0.0), j, pc, w * 1.1, true)
			for dy in [-s * 0.66, 0.0, s * 0.66]:
				var tip := center + Vector2(s * 0.80, float(dy))
				c.draw_line(j, tip, pc, w, true)
				c.draw_circle(tip, s * 0.14, hi)
			c.draw_circle(j, s * 0.22, hi)
		"链雷":
			var bolt := PackedVector2Array([
				center + Vector2(s * 0.24, -s * 0.88),
				center + Vector2(-s * 0.46, s * 0.04),
				center + Vector2(s * 0.06, s * 0.04),
				center + Vector2(-s * 0.26, s * 0.88),
				center + Vector2(s * 0.52, -s * 0.08),
				center + Vector2(0.0, -s * 0.08)
			])
			c.draw_colored_polygon(bolt, pc)
			c.draw_circle(center, s * 0.16, hi)
		"扩容":
			var mr := Rect2(center + Vector2(-s * 0.66, -s * 0.66), Vector2(s * 0.88, s * 1.32))
			c.draw_rect(mr, fill)
			c.draw_rect(mr, pc, false, w)
			c.draw_line(center + Vector2(s * 0.30, 0.0), center + Vector2(s * 0.86, 0.0), hi, w, true)
			c.draw_line(center + Vector2(s * 0.58, -s * 0.28), center + Vector2(s * 0.58, s * 0.28), hi, w, true)
		"快换":
			c.draw_arc(center, s * 0.66, -2.5, 0.55, 12, pc, w * 1.05, true)
			c.draw_arc(center, s * 0.66, 0.75, 3.65, 12, pc, w * 1.05, true)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(s * 0.74, s * 0.36),
				center + Vector2(s * 0.36, s * 0.46),
				center + Vector2(s * 0.68, s * 0.02)
			]), hi)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.74, -s * 0.36),
				center + Vector2(-s * 0.36, -s * 0.46),
				center + Vector2(-s * 0.68, -s * 0.02)
			]), hi)
		"尾弹":
			var body := PackedVector2Array([
				center + Vector2(-s * 0.72, -s * 0.34), center + Vector2(s * 0.20, -s * 0.34),
				center + Vector2(s * 0.78, 0.0), center + Vector2(s * 0.20, s * 0.34),
				center + Vector2(-s * 0.72, s * 0.34)
			])
			c.draw_colored_polygon(body, fill)
			var br := body.duplicate(); br.append(body[0])
			c.draw_polyline(br, pc, w, true)
			c.draw_circle(center + Vector2(s * 0.42, 0.0), s * 0.22, hi)
		"速射":
			for row in [-1, 0, 1]:
				var ry := center.y + float(row) * s * 0.46
				var rx := center.x + (s * 0.16 if row == 0 else -s * 0.08)
				c.draw_line(Vector2(rx - s * 0.64, ry), Vector2(rx + s * 0.46, ry), pc, w * 1.15, true)
				c.draw_circle(Vector2(rx + s * 0.56, ry), s * 0.14, hi)
		"慢射":
			var shell := PackedVector2Array([
				center + Vector2(-s * 0.78, -s * 0.48), center + Vector2(s * 0.28, -s * 0.48),
				center + Vector2(s * 0.88, 0.0), center + Vector2(s * 0.28, s * 0.48),
				center + Vector2(-s * 0.78, s * 0.48)
			])
			c.draw_colored_polygon(shell, fill)
			var sr := shell.duplicate(); sr.append(shell[0])
			c.draw_polyline(sr, pc, w * 1.2, true)
			c.draw_line(center + Vector2(-s * 0.44, -s * 0.44), center + Vector2(-s * 0.44, s * 0.44), hi, w, true)
		"首击":
			var star := PackedVector2Array([
				center + Vector2(0.0, -s * 0.86), center + Vector2(s * 0.24, -s * 0.24),
				center + Vector2(s * 0.86, 0.0), center + Vector2(s * 0.24, s * 0.24),
				center + Vector2(0.0, s * 0.86), center + Vector2(-s * 0.24, s * 0.24),
				center + Vector2(-s * 0.86, 0.0), center + Vector2(-s * 0.24, -s * 0.24)
			])
			c.draw_colored_polygon(star, pc)
			c.draw_circle(center, s * 0.22, hi)
		"高速":
			c.draw_line(center + Vector2(-s * 0.86, 0.0), center + Vector2(s * 0.82, 0.0), hi, w * 1.1, true)
			c.draw_polyline(PackedVector2Array([
				center + Vector2(-s * 0.46, -s * 0.68),
				center + Vector2(s * 0.82, 0.0),
				center + Vector2(-s * 0.46, s * 0.68)
			]), pc, w * 1.05, true)
		"穿透":
			c.draw_line(center + Vector2(-s * 0.26, -s * 0.72), center + Vector2(-s * 0.26, s * 0.72), Color(hi, 0.75 * a), w, true)
			c.draw_line(center + Vector2(s * 0.24, -s * 0.72), center + Vector2(s * 0.24, s * 0.72), Color(hi, 0.75 * a), w, true)
			c.draw_line(center + Vector2(-s * 0.88, 0.0), center + Vector2(s * 0.68, 0.0), pc, w * 1.15, true)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(s * 0.92, 0.0),
				center + Vector2(s * 0.48, -s * 0.30),
				center + Vector2(s * 0.48, s * 0.30)
			]), pc)
		"暴击":
			var crit := PackedVector2Array([
				center + Vector2(0.0, -s * 0.90), center + Vector2(s * 0.52, 0.0),
				center + Vector2(0.0, s * 0.90), center + Vector2(-s * 0.52, 0.0)
			])
			c.draw_colored_polygon(crit, fill)
			var cr := crit.duplicate(); cr.append(crit[0])
			c.draw_polyline(cr, pc, w * 1.1, true)
			c.draw_line(center + Vector2(-s * 0.72, 0.0), center + Vector2(s * 0.72, 0.0), hi, w * 0.85, true)
			c.draw_circle(center, s * 0.20, hi)
		"扇射":
			var o := center + Vector2(-s * 0.74, 0.0)
			for ang in [-0.54, 0.0, 0.54]:
				var tip := o + Vector2.from_angle(float(ang)) * (s * 1.54)
				c.draw_line(o, tip, pc, w, true)
				c.draw_circle(tip, s * 0.14, hi)
			c.draw_circle(o, s * 0.18, hi)
		"并排":
			for dy in [-s * 0.50, 0.0, s * 0.50]:
				c.draw_line(center + Vector2(-s * 0.74, float(dy)), center + Vector2(s * 0.64, float(dy)), pc, w * 1.1, true)
				c.draw_circle(center + Vector2(s * 0.72, float(dy)), s * 0.14, hi)
		"收束":
			c.draw_polyline(PackedVector2Array([
				center + Vector2(-s * 0.78, -s * 0.62), center + Vector2(-s * 0.24, 0.0), center + Vector2(-s * 0.78, s * 0.62)
			]), pc, w * 1.1, true)
			c.draw_polyline(PackedVector2Array([
				center + Vector2(s * 0.78, -s * 0.62), center + Vector2(s * 0.24, 0.0), center + Vector2(s * 0.78, s * 0.62)
			]), pc, w * 1.1, true)
			c.draw_circle(center, s * 0.22, hi)
		_:
			c.draw_rect(Rect2(center - Vector2(s * 0.55, s * 0.55), Vector2(s * 1.1, s * 1.1)), fill)
			c.draw_rect(Rect2(center - Vector2(s * 0.55, s * 0.55), Vector2(s * 1.1, s * 1.1)), pc, false, w)
			c.draw_circle(center, s * 0.20, hi)

# 机师专属主动技矢量徽章（用于左下技能充能仪表盘）
static func skill_icon(c: CanvasItem, char_id: String, center: Vector2, sz: float, col: Color, t := 0.0) -> void:
	var hi := Color(1.0, 1.0, 1.0, 0.92)
	var w := clampf(sz * 0.18, 1.6, 2.6)
	match char_id:
		"prism":
			var cry := PackedVector2Array([
				center + Vector2(0.0, -sz * 0.88), center + Vector2(sz * 0.64, 0.0),
				center + Vector2(0.0, sz * 0.88), center + Vector2(-sz * 0.64, 0.0)
			])
			c.draw_colored_polygon(cry, Color(col, 0.28))
			var rim := cry.duplicate(); rim.append(cry[0])
			c.draw_polyline(rim, col, w, true)
			c.draw_arc(center, sz * 0.96, t * 2.2, t * 2.2 + PI * 1.15, 16, Color(CYAN, 0.85), w * 0.85, true)
			c.draw_circle(center, sz * 0.24, hi)
		"striker":
			var blade := PackedVector2Array([
				center + Vector2(-sz * 0.78, sz * 0.68),
				center + Vector2(sz * 0.18, -sz * 0.42),
				center + Vector2(sz * 0.86, -sz * 0.82),
				center + Vector2(sz * 0.42, sz * 0.14),
				center + Vector2(-sz * 0.46, sz * 0.82)
			])
			c.draw_colored_polygon(blade, col)
			c.draw_line(center + Vector2(-sz * 0.64, sz * 0.62), center + Vector2(sz * 0.74, -sz * 0.72), hi, w, true)
		_:
			var bolt := PackedVector2Array([
				center + Vector2(sz * 0.22, -sz * 0.90),
				center + Vector2(-sz * 0.56, sz * 0.08),
				center + Vector2(sz * 0.04, sz * 0.08),
				center + Vector2(-sz * 0.26, sz * 0.90),
				center + Vector2(sz * 0.58, -sz * 0.10),
				center + Vector2(-sz * 0.02, -sz * 0.10)
			])
			c.draw_colored_polygon(bolt, col)
			c.draw_circle(center, sz * 0.20, hi)
