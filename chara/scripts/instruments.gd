extends RefCounted

# 「A 为骨（工业机能钛灰）+ B 为润（暗房护眼雾钛星穹）」统一视觉 Token 与程序化绘制规范。仅影响呈现，不修改判定。
# ── 功能与战斗高可读语义色（柔和去刺眼感，保战场清晰度） ──
const MINT := Color("46D4B2")
const CYAN := Color("5ACCE8")
const BLUE := Color("62A8F5")
const IRIS := Color("A385F5")
const HOT := Color("F5DBA0")
const GOLD := Color("E5BC38")
const RED := Color("EC626E")

# ── A 骨：哑光冷钛工业骨架（零暗蓝荧光，耐看护眼） ──
const TEXT := Color("E8ECF2")
const DIM := Color("8C96A6")
const BASE := Color("121419")
const PANEL := Color("181C23")
const CARD := Color("1F242D")
const GRID := Color("272D38")
const BORDER := Color("394150")
const FIELD := Color("0F1217")
const SOLAR := Color("E5BC38")
const INK_DARK := Color("14161A")

# ── B 润：暗房护眼「雾钛星穹」柔光层次 + 香槟星轨金 + 柔冰蓝（彻底消除大面积白屏眩光） ──
const PORCELAIN := Color("D6DCE6")
const PORCELAIN_SOFT := Color("222733")
const PORCELAIN_BORDER := Color("3E4759")
const INK_SLATE := Color("EDF1F7")
const INK_MUTED := Color("94A0B4")
const READ_BODY := Color("C5CEDD")
const SURFACE_ELEV := Color("212632")
const SURFACE_HEAD := Color("292F3E")
const SURFACE_SUB := Color("1A1E28")
const SURFACE_WARM := Color("27231B")
const CHAMPAGNE := Color("D4B36A")
const CHAMPAGNE_SOFT := Color("28241B")
const CHAMPAGNE_INK := Color("E8C97E")
const CERULEAN := Color("6CB4FF")
const CERULEAN_SOFT := Color("1D2B3E")

static var _box_sb: StyleBoxFlat = null
static var _glow_tex: ImageTexture = null

static func _ensure_glow_tex() -> ImageTexture:
	if _glow_tex != null:
		return _glow_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in sz:
		var dy := (float(y) - half) / half
		for x in sz:
			var dx := (float(x) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			if d >= 1.0:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
			else:
				var inv := 1.0 - d
				# 柔和三段光晕曲线（外围薄雾 + 中层泛光 + 明亮内核）
				var a := clampf(inv * inv * 0.34 + pow(inv, 4.5) * 0.50, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex

static func rounded_box(c:CanvasItem, r:Rect2, fill:Color, border:=Color.TRANSPARENT, radius:=6, width:=1.0, top_glow:=false) -> void:
	if _box_sb == null:
		_box_sb = StyleBoxFlat.new()
		_box_sb.anti_aliasing = false
	_box_sb.bg_color = fill
	_box_sb.corner_detail = 2 if radius <= 8 else 3
	_box_sb.set_corner_radius_all(radius)
	if border.a > 0.001:
		_box_sb.border_color = border
		_box_sb.set_border_width_all(maxi(1, roundi(width)))
	else:
		_box_sb.set_border_width_all(0)
	c.draw_style_box(_box_sb, r)
	if top_glow and r.size.x > radius*2 + 8:
		c.draw_line(Vector2(r.position.x + radius, r.position.y + 1), Vector2(r.end.x - radius, r.position.y + 1), Color(1, 1, 1, 0.08), 1.0)

static func pill(c:CanvasItem, r:Rect2, fill:Color, border:Color) -> void:
	rounded_box(c, r, fill, border, int(minf(r.size.y * 0.5, 4.0)), 1.0)

# 「A 为骨」哑光工业结构块（0 发光硬朗建筑直角 + 左侧实心色标 + 右上精准工程刻点）
static func chamfer_box(c:CanvasItem, r:Rect2, fill:Color, border:=Color.TRANSPARENT, cut:=10.0, width:=1.4, accent_col:=Color.TRANSPARENT) -> void:
	var x0 := r.position.x; var y0 := r.position.y
	var x1 := r.end.x; var y1 := r.end.y
	var k := clampf(cut * 0.22, 0.0, minf(r.size.x, r.size.y) * 0.14) if cut >= 12.0 else 0.0
	if k >= 1.5:
		var pts := PackedVector2Array([
			Vector2(x0, y0), Vector2(x1 - k, y0), Vector2(x1, y0 + k),
			Vector2(x1, y1), Vector2(x0 + k, y1), Vector2(x0, y1 - k)
		])
		c.draw_colored_polygon(pts, fill)
		if border.a > 0.001:
			var loop := pts.duplicate()
			loop.append(pts[0])
			c.draw_polyline(loop, border, width, true)
	else:
		c.draw_rect(r, fill)
		if border.a > 0.001:
			c.draw_rect(r, border, false, width)
	# 极克制的左上微弱高光边（无霓虹光晕）
	if r.size.x > 24.0 and fill.a > 0.35:
		c.draw_line(Vector2(x0 + 1.0, y0 + 1.0), Vector2(x1 - k - 1.0, y0 + 1.0), Color(1.0, 1.0, 1.0, 0.05), 1.0)
	# 左侧实心工业色标条
	if accent_col.a > 0.001:
		c.draw_rect(Rect2(x0, y0, 3.5, maxf(2.0, r.size.y - k)), accent_col)
	# 大面板右下精密建筑标尺微刻点
	if r.size.x >= 120.0 and r.size.y >= 44.0 and border.a > 0.001:
		c.draw_line(Vector2(x1 - 7.0, y1 - 3.0), Vector2(x1 - 3.0, y1 - 3.0), Color(border, 0.72), 1.2)
		c.draw_line(Vector2(x1 - 3.0, y1 - 7.0), Vector2(x1 - 3.0, y1 - 3.0), Color(border, 0.72), 1.2)

# 「B 为润」暗房护眼雾钛星穹阅读卡（低眩光柔雾冷灰基底 + 极细顶高光 + 香槟菱形微标，久看不伤眼）
static func porcelain_card(c:CanvasItem, r:Rect2, accent:=CHAMPAGNE, header_h:=0.0, bg:=SURFACE_ELEV) -> void:
	c.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x, r.size.y), Color(0.02, 0.03, 0.05, 0.34))
	c.draw_rect(r, bg)
	if header_h > 0.0 and header_h < r.size.y:
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, header_h), SURFACE_HEAD)
		c.draw_line(Vector2(r.position.x, r.position.y + header_h), Vector2(r.end.x, r.position.y + header_h), PORCELAIN_BORDER, 1.0)
	c.draw_rect(r, PORCELAIN_BORDER, false, 1.1)
	c.draw_line(Vector2(r.position.x + 1.0, r.position.y + 3.0), Vector2(r.end.x - 1.0, r.position.y + 3.0), Color(1.0, 1.0, 1.0, 0.05), 1.0)
	if accent.a > 0.001:
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2.2), accent)
	if r.size.x >= 160.0 and r.size.y >= 64.0:
		diamond(c, Vector2(r.end.x - 11.0, r.end.y - 11.0), 2.8, Color(CHAMPAGNE, 0.55), false)

# B 润星轨菱形几何标徽（◇ / ◆）
static func diamond(c:CanvasItem, center:Vector2, r:float, col:Color, filled:=true) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, -r), center + Vector2(r, 0.0),
		center + Vector2(0.0, r), center + Vector2(-r, 0.0)
	])
	if filled:
		c.draw_colored_polygon(pts, col)
	else:
		var loop := pts.duplicate()
		loop.append(pts[0])
		c.draw_polyline(loop, col, 1.2, true)

# A 骨精密十字坐标锚点 (+)
static func crosshair_mark(c:CanvasItem, p:Vector2, arm:=4.0, col:=Color("4A5260")) -> void:
	c.draw_line(p - Vector2(arm, 0.0), p + Vector2(arm, 0.0), col, 1.0)
	c.draw_line(p - Vector2(0.0, arm), p + Vector2(0.0, arm), col, 1.0)

# A 骨微型工业条形码装饰条
static func barcode_strip(c:CanvasItem, r:Rect2, col:=Color("F1F4F8", 0.36)) -> void:
	var widths := [2.0, 1.0, 3.0, 1.0, 2.0, 4.0, 1.0, 2.0, 1.0, 3.0, 2.0, 1.0, 2.0, 3.0]
	var x := r.position.x
	var idx := 0
	while x + 2.0 < r.end.x:
		var w: float = minf(float(widths[idx % widths.size()]), r.end.x - x)
		c.draw_rect(Rect2(x, r.position.y, w, r.size.y), col)
		x += w + (2.0 if idx % 3 == 0 else 1.5)
		idx += 1

# A 骨实心反相主按钮（常态警示黄/主色 + 纯黑字；悬停瓷白反相 + 纯黑字；零发光）
static func solid_cta(c:CanvasItem, r:Rect2, hovered:bool, primary_col:=SOLAR) -> void:
	var bg := PORCELAIN if hovered else primary_col
	c.draw_rect(r, bg)
	if not hovered:
		diagonal_bg(c, r.grow(-2.0), 14.0, Color(INK_DARK, 0.08))
	c.draw_rect(Rect2(r.position.x, r.position.y, 4.0, r.size.y), primary_col if hovered else Color.WHITE)
	c.draw_rect(r, PORCELAIN if hovered else primary_col, false, 1.4)

# 分段式工业战术进度条（锐利清晰，无浑浊底色）
static func segmented_bar(c:CanvasItem, r:Rect2, ratio:float, col:Color, bg:=Color("1D222B"), segs:=8, threshold:=-1.0, pulse_t:=0.0) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	c.draw_rect(r, bg)
	var gap := 2.0
	var sw := (r.size.x - gap * float(segs - 1)) / float(segs)
	for i in segs:
		var seg_r := Rect2(r.position.x + float(i) * (sw + gap), r.position.y, sw, r.size.y)
		var seg_min := float(i) / float(segs)
		var seg_max := float(i + 1) / float(segs)
		if clamped >= seg_max - 0.001:
			var boost := 0.12 * absf(sin(pulse_t * 6.0 - float(i) * 0.5)) if pulse_t > 0.0 else 0.0
			c.draw_rect(seg_r, col.lightened(boost))
			c.draw_line(seg_r.position + Vector2(0, 1), Vector2(seg_r.end.x, seg_r.position.y + 1), Color(1, 1, 1, 0.24), 1.0)
		elif clamped > seg_min:
			var frac := (clamped - seg_min) / (seg_max - seg_min)
			c.draw_rect(Rect2(seg_r.position, Vector2(seg_r.size.x * frac, seg_r.size.y)), col)
	if threshold > 0.0 and threshold < 1.0:
		var tx := r.position.x + r.size.x * threshold
		c.draw_line(Vector2(tx, r.position.y - 1.5), Vector2(tx, r.end.y + 1.5), Color.WHITE if clamped >= threshold - 0.001 else Color("5E7690"), 1.5)

static func diagonal_bg(c:CanvasItem, r:Rect2, spacing:=22.0, col:=Color(1, 1, 1, 0.025)) -> void:
	var pts := PackedVector2Array()
	var x := r.position.x - r.size.y
	while x < r.end.x:
		var p0 := Vector2(maxf(r.position.x, x), r.position.y + maxf(0.0, r.position.x - x))
		var p1 := Vector2(minf(r.end.x, x + r.size.y), r.end.y - maxf(0.0, (x + r.size.y) - r.end.x))
		if p0.x < r.end.x and p1.x > r.position.x:
			pts.append(p0); pts.append(p1)
		x += spacing
	if pts.size() >= 2:
		c.draw_multiline(pts, col, 1.0)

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
	# 极淡中性冷灰聚光（彻底去廉价深蓝泛光，让彩弹与 Q 版角色对比度拉满）
	var spot_r := minf(r.size.x, r.size.y) * 0.58
	c.draw_texture_rect(_ensure_glow_tex(), Rect2(mid - Vector2(spot_r, spot_r), Vector2(spot_r * 2.0, spot_r * 2.0)), false, Color("2A303C", 0.34))
	var minor_pts := PackedVector2Array()
	var major_pts := PackedVector2Array()
	var tick_pts := PackedVector2Array()
	var cross_pts := PackedVector2Array()
	var nx := int(r.size.x / 2.0 / space)
	var ny := int(r.size.y / 2.0 / space)
	for i in range(-nx, nx + 1):
		var x := mid.x + space * float(i)
		var major := (i % 4 == 0)
		if major:
			major_pts.append(Vector2(x, r.position.y)); major_pts.append(Vector2(x, r.end.y))
		else:
			minor_pts.append(Vector2(x, r.position.y)); minor_pts.append(Vector2(x, r.end.y))
		var tl := 7.0 if major else 3.0
		tick_pts.append(Vector2(x, r.position.y)); tick_pts.append(Vector2(x, r.position.y + tl))
		tick_pts.append(Vector2(x, r.end.y)); tick_pts.append(Vector2(x, r.end.y - tl))
		if i % 2 == 0:
			for j in range(-ny, ny + 1):
				if j % 2 == 0:
					var y := mid.y + space * float(j)
					var cr := 2.4 if (major and j % 4 == 0) else 1.4
					cross_pts.append(Vector2(x - cr, y)); cross_pts.append(Vector2(x + cr, y))
					cross_pts.append(Vector2(x, y - cr)); cross_pts.append(Vector2(x, y + cr))
	for j in range(-ny, ny + 1):
		var y := mid.y + space * float(j)
		var ymajor := (j % 4 == 0)
		if ymajor:
			major_pts.append(Vector2(r.position.x, y)); major_pts.append(Vector2(r.end.x, y))
		else:
			minor_pts.append(Vector2(r.position.x, y)); minor_pts.append(Vector2(r.end.x, y))
		var tl2 := 6.0 if ymajor else 2.5
		tick_pts.append(Vector2(r.position.x, y)); tick_pts.append(Vector2(r.position.x + tl2, y))
		tick_pts.append(Vector2(r.end.x, y)); tick_pts.append(Vector2(r.end.x - tl2, y))
	if not minor_pts.is_empty():
		c.draw_multiline(minor_pts, Color(GRID, 0.36), 1.0)
	if not major_pts.is_empty():
		c.draw_multiline(major_pts, Color(GRID, 0.78), 1.0)
	if not cross_pts.is_empty():
		c.draw_multiline(cross_pts, Color("485060", 0.65), 1.0)
	if not tick_pts.is_empty():
		c.draw_multiline(tick_pts, Color("565F70", 0.72), 1.0)
	# 细微香槟金中轴校准线 + 四角工业 L 型角标
	c.draw_line(Vector2(r.position.x + 12, mid.y), Vector2(r.end.x - 12, mid.y), Color(CHAMPAGNE, 0.08), 1.0)
	c.draw_rect(r, BORDER, false, 1.2)
	brackets(c, r, Color(SOLAR, 0.78), 12.0, 1.8)

static func glow(c:CanvasItem, p:Vector2, r:float, col:Color) -> void:
	var outer := r * 2.75
	if outer <= 0.5 or col.a <= 0.005:
		return
	c.draw_texture_rect(_ensure_glow_tex(), Rect2(p - Vector2(outer, outer), Vector2(outer * 2.0, outer * 2.0)), false, Color(col.r, col.g, col.b, col.a * 0.78))

static func target(c:CanvasItem, p:Vector2, r:float, hp:float, flash:=false, t:=0.0) -> void:
	var ratio := clampf(hp / 75.0, 0.0, 1.0)
	var base_col := RED.lerp(GOLD, 0.22) if ratio < 0.35 else RED
	var col := TEXT if flash else base_col
	if hp <= 0:
		c.draw_circle(p, r * 0.9, Color("101923", 0.5))
		c.draw_arc(p, r, 0, TAU, 24, Color(DIM, 0.32), 1.4, false)
		c.draw_multiline(PackedVector2Array([
			p + Vector2(-6, -6), p + Vector2(6, 6),
			p + Vector2(-6, 6), p + Vector2(6, -6)
		]), Color(DIM, 0.7), 1.6)
		return
	# 外环微弱预警光晕与旋转刻度
	glow(c, p, r * 0.65, Color(col, 0.42 if flash else 0.22))
	c.draw_circle(p, r, Color("1C0F1B"))
	c.draw_circle(p, r * 0.76, Color(col, 0.16 if flash else 0.10))
	var spin := t * 0.65
	var tick_pts := PackedVector2Array()
	for k in 4:
		var a0 := spin + k * PI / 2.0 + 0.14
		var a1 := spin + (k + 1) * PI / 2.0 - 0.14
		c.draw_arc(p, r, a0, a1, 8, col, 2.4, false)
		var tick_dir := Vector2.from_angle(spin + k * PI / 2.0)
		tick_pts.append(p + tick_dir * (r - 2.0))
		tick_pts.append(p + tick_dir * (r + 3.5))
	c.draw_multiline(tick_pts, Color(col, 0.7), 1.4)
	c.draw_arc(p, r * 0.60, 0, TAU, 20, Color(col, 0.72), 1.4, false)
	c.draw_circle(p, r * 0.30, Color(col, 0.28))
	c.draw_circle(p, r * 0.18, TEXT if flash else col)
	if flash:
		c.draw_arc(p, r * 1.22, 0, TAU, 24, Color(HOT, 0.75), 1.8, false)
	# 精致护甲/生命条
	var bar_w := maxf(r * 2.1, 34.0)
	var bar := Rect2(p.x - bar_w * 0.5, p.y - r - 11, bar_w, 4.5)
	c.draw_rect(bar.grow(1), Color("0B1118", 0.9))
	c.draw_rect(bar, Color("3A212C"))
	var fill := Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y))
	c.draw_rect(fill, col)
	if ratio > 0.02:
		c.draw_rect(Rect2(fill.end.x - 1.5, fill.position.y, 1.5, fill.size.y), Color(1, 1, 1, 0.75))

# 均匀等宽连续光带绘制（单次 GPU 三角带提交）：
# 彻底消除 draw_polyline 在转圈/弯曲/折返时因端帽重叠发胖、外角缺口与尖刺导致的粗细不均。
static func _draw_beam_ribbon(c: CanvasItem, pts: PackedVector2Array, col: Color, width: float) -> void:
	var n: int = pts.size()
	if n < 2 or width <= 0.1 or col.a <= 0.002:
		return
	var hw: float = width * 0.5
	var verts := PackedVector2Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()
	var prev_dir := Vector2.RIGHT
	for i in n:
		var p: Vector2 = pts[i]
		var d_prev := prev_dir
		var d_next := prev_dir
		if i > 0:
			var dv: Vector2 = p - pts[i - 1]
			if dv.length_squared() > 0.0001:
				d_prev = dv.normalized()
		if i + 1 < n:
			var dn: Vector2 = pts[i + 1] - p
			if dn.length_squared() > 0.0001:
				d_next = dn.normalized()
		if i == 0:
			d_prev = d_next
		elif i == n - 1:
			d_next = d_prev
		prev_dir = d_next
		var n1 := Vector2(-d_prev.y, d_prev.x)
		var n2 := Vector2(-d_next.y, d_next.x)
		var cos_a: float = d_prev.dot(d_next)
		if i > 0 and i < n - 1 and cos_a < -0.20:
			# 急折反弹角使用倒角双顶点，既保等宽又杜绝尖针外刺
			verts.append(p + n1 * hw)
			verts.append(p - n1 * hw)
			colors.append(col); colors.append(col)
			verts.append(p + n2 * hw)
			verts.append(p - n2 * hw)
			colors.append(col); colors.append(col)
		else:
			var avg := n1 + n2
			var norm := n1 if avg.length_squared() < 0.0001 else avg.normalized()
			var miter := minf(1.18, 1.0 / maxf(0.45, norm.dot(n1)))
			verts.append(p + norm * (hw * miter))
			verts.append(p - norm * (hw * miter))
			colors.append(col); colors.append(col)
	var pairs: int = verts.size() / 2
	for k in range(pairs - 1):
		var a: int = k * 2
		indices.append(a); indices.append(a + 1); indices.append(a + 2)
		indices.append(a + 1); indices.append(a + 3); indices.append(a + 2)
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), indices, verts, colors)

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
	var very_dense := paths.size() > 16
	# 高密多分支合批桶：补齐柔光外晕桶并精细到 0.5px 档位，消除跨越 16/17 束阈值时的突然变细跳变
	var batch_gold: Dictionary = {}
	var batch_halo: Dictionary = {}
	var batch_outer: Dictionary = {}
	var batch_core: Dictionary = {}
	for path in paths:
		var raw_pts: PackedVector2Array = path.points
		if raw_pts.size() < 2:
			continue
		var pts: PackedVector2Array = raw_pts if (zoom == 1.0 and origin == Vector2.ZERO) else (transform * raw_pts)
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
		# 平滑限幅 scale 波动，避免转圈擦到墙角/合束临界时整束粗细大幅闪烁跳变
		var eff_scale: float = clampf(sqrt(float(path.scale)), 0.72, 1.24)
		var w := clampf(width * eff_scale * pow(0.88, path.depth) * minf(zoom, 1.05) * (1.14 if is_super else 1.0), 1.4, 15.0 if is_super else 13.0) * (0.45 + 0.55 * alpha)
		# 自适应渲染 LOD：低/中密采用统一均匀等宽三角光带，高密多分支保留完整外晕合批
		if not dense:
			if is_super and tone == "purple":
				_draw_beam_ribbon(c, pts, Color(GOLD, 0.14 * alpha), w * 3.8)
			_draw_beam_ribbon(c, pts, Color(col, 0.06 * alpha), w * 3.6)
			_draw_beam_ribbon(c, pts, Color(col, 0.17 * alpha), w * 2.15)
			_draw_beam_ribbon(c, pts, Color(col, 0.90 * alpha), w)
			_draw_beam_ribbon(c, pts, Color("FFF8FF" if is_super else "F6FFFF", alpha), maxf(1.3, w * (0.42 if is_super else 0.38)))
		elif not very_dense:
			if is_super and tone == "purple":
				_draw_beam_ribbon(c, pts, Color(GOLD, 0.16 * alpha), w * 2.5)
			_draw_beam_ribbon(c, pts, Color(col, 0.18 * alpha), w * 2.15)
			_draw_beam_ribbon(c, pts, Color(col, 0.90 * alpha), w)
			_draw_beam_ribbon(c, pts, Color("FFF8FF" if is_super else "F6FFFF", alpha), maxf(1.2, w * 0.38))
		else:
			var wb: float = clampf(roundf(w * 2.0) * 0.5, 1.5, 15.0)
			var hw_halo: float = wb * 2.15
			var ow: float = wb
			var cw: float = maxf(1.2, wb * 0.38)
			var w_key: int = roundi(wb * 2.0)
			var ck: String = "%s|%d" % [col.to_html(false), w_key]
			if not batch_halo.has(ck):
				batch_halo[ck] = {"col": Color(col, 0.15 * alpha), "w": hw_halo, "pts": PackedVector2Array()}
			var hpt: PackedVector2Array = batch_halo[ck].pts
			if not batch_outer.has(ck):
				batch_outer[ck] = {"col": Color(col, 0.88 * alpha), "w": ow, "pts": PackedVector2Array()}
			var opt: PackedVector2Array = batch_outer[ck].pts
			if not batch_core.has(w_key):
				batch_core[w_key] = {"col": Color("FFF8FF" if is_super else "F6FFFF", alpha), "w": cw, "pts": PackedVector2Array()}
			var cpt: PackedVector2Array = batch_core[w_key].pts
			var gpt: PackedVector2Array
			var add_gold := is_super and tone == "purple"
			if add_gold:
				if not batch_gold.has(w_key):
					batch_gold[w_key] = {"w": wb * 2.4, "pts": PackedVector2Array()}
				gpt = batch_gold[w_key].pts
			for si in range(pts.size() - 1):
				var pa: Vector2 = pts[si]
				var pb: Vector2 = pts[si + 1]
				hpt.append(pa); hpt.append(pb)
				opt.append(pa); opt.append(pb)
				cpt.append(pa); cpt.append(pb)
				if add_gold:
					gpt.append(pa); gpt.append(pb)
		if alpha > 0.5 and not very_dense:
			var stride := 130.0 if dense else 84.0
			var travel := fposmod(t * 210.0 + path.hue * 29.0, stride)
			var dot_r := w * 0.52
			for j in range(1, pts.size()):
				var dist := pts[j - 1].distance_to(pts[j])
				while travel < dist:
					var dot := pts[j - 1].lerp(pts[j], travel / dist)
					if dense:
						c.draw_rect(Rect2(dot - Vector2(dot_r, dot_r), Vector2(dot_r * 2.0, dot_r * 2.0)), Color(1, 1, 1, 0.78 * alpha))
					else:
						c.draw_circle(dot, dot_r, Color(1, 1, 1, 0.8 * alpha))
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
	if very_dense:
		for g_item in batch_gold.values():
			if not g_item.pts.is_empty():
				c.draw_multiline(g_item.pts, Color(GOLD, 0.18 * alpha), float(g_item.w))
		for h_item in batch_halo.values():
			if not h_item.pts.is_empty():
				c.draw_multiline(h_item.pts, h_item.col, float(h_item.w))
		for o_item in batch_outer.values():
			if not o_item.pts.is_empty():
				c.draw_multiline(o_item.pts, o_item.col, float(o_item.w))
		for c_item in batch_core.values():
			if not c_item.pts.is_empty():
				c.draw_multiline(c_item.pts, c_item.col, float(c_item.w))
	var drawn_ends: Array[Vector2] = []
	for end in ends:
		var ep: Vector2 = end[0]
		if very_dense:
			var dup_e := false
			for pe in drawn_ends:
				if pe.distance_squared_to(ep) < 100.0:
					dup_e = true
					break
			if dup_e:
				continue
			drawn_ends.append(ep)
		var ecol: Color = end[1]
		var ew: float = end[2]
		var estar: bool = end[3]
		var growing: bool = end[4]
		glow(c, ep, ew * (1.25 if growing else 0.90), Color(ecol, ecol.a * alpha))
		if estar:
			var sr := maxf(6.5, ew * 1.1)
			c.draw_colored_polygon(Pattern.star_points(ep, sr, t * 3.2), Color(GOLD, alpha))
			c.draw_rect(Rect2(ep - Vector2(sr * 0.28, sr * 0.28), Vector2(sr * 0.56, sr * 0.56)), Color(1, 1, 1, alpha))
		else:
			if growing and alpha > 0.5 and not very_dense:
				c.draw_arc(ep, maxf(5.0, ew * 1.15), 0, TAU, 14, Color(TEXT, 0.72 * alpha), 1.4, not dense)
			var cr := maxf(2.0, ew * (0.55 if growing else 0.40))
			if very_dense:
				c.draw_rect(Rect2(ep - Vector2(cr, cr), Vector2(cr * 2.0, cr * 2.0)), Color(1, 1, 1, alpha))
			else:
				c.draw_circle(ep, cr, Color(1, 1, 1, alpha))
	# 模块作用节点可视化：高密多分支时按 14px 去重并关闭 CPU 抗锯齿，保留清晰光学节点
	var drawn_mn: Array[Vector2] = []
	var mn_aa := not dense
	for mn in mod_nodes:
		var mp: Vector2 = mn[0]
		if dense:
			var dup_mn := false
			for pmn in drawn_mn:
				if pmn.distance_squared_to(mp) < 196.0:
					dup_mn = true
					break
			if dup_mn or drawn_mn.size() >= 18:
				continue
			drawn_mn.append(mp)
		var nk: String = mn[1]
		var ndir: Vector2 = mn[2]
		var mcol: Color = mn[3]
		var perp := ndir.orthogonal()
		if nk == "turn":
			c.draw_line(mp - perp * 9.0, mp + perp * 9.0, Color(CYAN, 0.9 * alpha), 2.6, mn_aa)
			c.draw_rect(Rect2(mp - Vector2(2.6, 2.6), Vector2(5.2, 5.2)), Color(1, 1, 1, alpha))
		elif nk == "speed_up":
			for off in [-3.5, 2.5]:
				var cp: Vector2 = mp + ndir * float(off)
				c.draw_polyline(PackedVector2Array([cp - ndir * 5.0 + perp * 7.0, cp + ndir * 4.0, cp - ndir * 5.0 - perp * 7.0]), Color(BLUE, 0.9 * alpha), 1.8, mn_aa)
		elif nk == "speed_down":
			c.draw_arc(mp, 6.5, 0, TAU, 14, Color(DIM, 0.85 * alpha), 1.6, mn_aa)
			c.draw_rect(Rect2(mp - Vector2(2.2, 2.2), Vector2(4.4, 4.4)), Color(mcol, alpha))
		elif nk == "heavy":
			glow(c, mp, 9.0, Color(GOLD, alpha))
			c.draw_arc(mp, 8.2, 0, TAU, 16, Color(GOLD, 0.9 * alpha), 2.4, mn_aa)
			c.draw_rect(Rect2(mp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(HOT, alpha))
		elif nk == "seek":
			var sr := 8.0 + sin(t * 8.0) * 0.8
			c.draw_arc(mp, sr, t * 2.5, t * 2.5 + 1.2, 10, Color(MINT, 0.9 * alpha), 1.8, mn_aa)
			c.draw_arc(mp, sr, t * 2.5 + PI, t * 2.5 + PI + 1.2, 10, Color(MINT, 0.9 * alpha), 1.8, mn_aa)
			c.draw_rect(Rect2(mp - Vector2(2.4, 2.4), Vector2(4.8, 4.8)), Color(CYAN, alpha))
		elif nk == "wait":
			c.draw_arc(mp, 5.2, 0, TAU, 12, Color(DIM, 0.7 * alpha), 1.3, mn_aa)
	var drawn_joints: Array[Vector2] = []
	for jdata in joints:
		var p: Vector2 = jdata[0]
		if very_dense:
			var dup_j := false
			for pj in drawn_joints:
				if pj.distance_squared_to(p) < 144.0:
					dup_j = true
					break
			if dup_j or drawn_joints.size() >= 14:
				continue
			drawn_joints.append(p)
		var jstar: bool = jdata[1]
		var jcol: Color = GOLD if jstar else MINT
		var r := 7.8 + sin(7.0 * t) * 0.85
		glow(c, p, r * 1.55, Color(jcol, alpha))
		if jstar:
			c.draw_colored_polygon(Pattern.star_points(p, r * 1.15, t * 2.5), Color(GOLD, alpha))
			c.draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), Color(1, 1, 1, alpha))
		else:
			var lens := PackedVector2Array([p + Vector2(-r, 0), p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
			c.draw_colored_polygon(lens.slice(0, 4), Color("164258", alpha))
			c.draw_polyline(lens, Color("ECFFFF", alpha), 1.8, not dense)
			c.draw_rect(Rect2(p - Vector2(2.6, 2.6), Vector2(5.2, 5.2)), Color(CYAN, alpha))
		if not very_dense:
			for j in 2:
				c.draw_arc(p, r + 4.2, j * PI + t * 2.2, j * PI + t * 2.2 + 1.55, 12, Color(jcol, 0.85 * alpha), 1.5, not dense)
	var drawn_fused: Array[Vector2] = []
	for fdata in fused_nodes:
		var fp: Vector2 = fdata[0]
		var dup_f := false
		for pf in drawn_fused:
			if pf.distance_squared_to(fp) < 100.0:
				dup_f = true
				break
		if dup_f:
			continue
		drawn_fused.append(fp)
		var fsuper: bool = bool(fdata[1])
		var r := (12.0 if fsuper else 10.5) + sin(9.0 * t) * 1.2
		var fcol: Color = Color("E66BFF") if fsuper else Color(Fusion.COLORS.purple)
		glow(c, fp, r * (2.2 if fsuper else 1.85), Color(GOLD if fsuper else fcol, alpha))
		var crystal := PackedVector2Array([fp + Vector2(-r, 0), fp + Vector2(0, -r * 0.85), fp + Vector2(r, 0), fp + Vector2(0, r * 0.85), fp + Vector2(-r, 0)])
		c.draw_colored_polygon(crystal.slice(0, 4), Color("4A1B66" if fsuper else "3A1859", alpha))
		c.draw_polyline(crystal, Color(GOLD if fsuper else Color("F3D6FF"), alpha), 2.2 if fsuper else 2.0, not dense)
		c.draw_rect(Rect2(fp - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color(1, 1, 1, alpha))
		if not very_dense:
			for j in 3:
				c.draw_arc(fp, r + 5.2, j * TAU / 3.0 + t * 3.2, j * TAU / 3.0 + t * 3.2 + 1.1, 12, Color(GOLD if fsuper else fcol, 0.92 * alpha), 1.8, not dense)
	# 墙面/镜面反射光斑：按距离去重 + GPU 柔光光核替代多层圆盘，高密分支同样流畅利落
	var drawn_refs: Array[Vector2] = []
	for ref in reflections:
		if drawn_refs.size() >= 16:
			break
		var rp: Vector2 = ref.p if (zoom == 1.0 and origin == Vector2.ZERO) else (transform * ref.p)
		var dup_ref := false
		for prev_rp in drawn_refs:
			if prev_rp.distance_squared_to(rp) < 144.0:
				dup_ref = true
				break
		if dup_ref:
			continue
		drawn_refs.append(rp)
		var rcol: Color = Fusion.COLORS.get(ref.get("tone", ""), CYAN)
		glow(c, rp, 5.2, Color(rcol, 0.85 * alpha))
		c.draw_rect(Rect2(rp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(1, 1, 1, 0.92 * alpha))
	if alpha > 0.5:
		var max_hits: int = mini(contacts.size(), 6 if very_dense else (10 if dense else contacts.size()))
		var spark_n: int = 2 if very_dense else (3 if dense else 6)
		var hit_lines := PackedVector2Array()
		for hi in max_hits:
			var hit: Dictionary = contacts[hi]
			var p: Vector2 = hit.point if (zoom == 1.0 and origin == Vector2.ZERO) else (transform * hit.point)
			glow(c, p, 8.5, HOT)
			for i in spark_n:
				var f := fposmod(t * 4.5 + i * 0.37, 1.0)
				var dir: Vector2 = -hit.dir.rotated((i - float(spark_n - 1) * 0.5) * 0.52)
				if dense:
					hit_lines.append(p + dir * f * 10.0)
					hit_lines.append(p + dir * f * 22.0)
				else:
					c.draw_line(p + dir * f * 10.0, p + dir * f * 23.0, Color(HOT, 1.0 - f), 1.8, true)
			c.draw_rect(Rect2(p - Vector2(3.2, 3.2), Vector2(6.4, 6.4)), Color.WHITE)
		if not hit_lines.is_empty():
			c.draw_multiline(hit_lines, Color(HOT, 0.78), 1.8)

const ELEMENT_COLORS := {"fire":Color("FF7938"), "poison":Color("64FA92"), "void":Color("AF75FF"), "volt":Color("46D9FF")}
const STATUS_COLORS := {"burn":Color("FF843C"), "poison":Color("65FF8D"), "chill":CYAN, "vuln":Color("FF5784"), "confuse":IRIS}

static func draw_events(c: CanvasItem, events, elapsed: float) -> void:
	for z in events.zones:
		element_zone(c, z.p, z.radius, z.life / z.max_life, elapsed, z.element, int(z.get("stacks", 1)), float(z.get("merge_flash", 0.0)))
	for turret in events.turrets:
		var p: Vector2 = turret.p + Vector2(0, -10 + sin(elapsed * 6.0) * 3.0)
		glow(c, p, 14.0, CYAN)
		c.draw_line(turret.p, p, Color(CYAN, 0.5), 1.5)
		c.draw_circle(p, 8.0, Color("122C48"))
		c.draw_arc(p, 9, elapsed * 4, elapsed * 4 + TAU * 0.8, 16, CYAN, 2.0, true)
		c.draw_line(p + Vector2(-12,0), p + Vector2(12,0), MINT, 3.0)
		c.draw_circle(p, 3.6 if turret.wait > 0.3 else 2.0, Color.WHITE)

static func status_particles(c: CanvasItem, p: Vector2, r: float, states: Dictionary, t: float) -> void:
	for kind in states:
		var col: Color = STATUS_COLORS[kind]
		for k in 5:
			var phase := fposmod(t * 1.65 + k * 0.4, 1.0)
			var dot := p + Vector2.from_angle(k * TAU / 5 + t) * (r + 5) - Vector2(0, phase * 12)
			c.draw_circle(dot, 2.6 - phase, Color(col, 1.0 - phase * 0.65))

static func element_zone(c: CanvasItem, p: Vector2, r: float, life_ratio: float, elapsed: float, element: String, stacks := 1, merge_flash := 0.0) -> void:
	if element == "ice":
		_ice_crystal(c, p, r, life_ratio, elapsed)
		return
	if element == "void":
		_void_singularity(c, p, r, life_ratio, elapsed, stacks, merge_flash)
		return
	var col: Color = ELEMENT_COLORS[element]
	var alpha := clampf(life_ratio * 3.0, 0.0, 1.0)
	var time := elapsed + p.x * 0.03
	c.draw_circle(p, r, Color(col, alpha * 0.19))
	c.draw_arc(p, r, 0, TAU, 32, Color(col, alpha * 0.62), 1.6, true)
	for k in 8:
		var phase := fposmod(time * 1.6 + k * 0.37, 1.0)
		var axis := Vector2.from_angle(k * TAU / 8 + time * 0.6)
		var q := p + axis * r * (0.44 + 0.31 * sin(k * 3.7 + time))
		match element:
			"fire":
				c.draw_line(q, q - Vector2(3, 14) * phase, Color(col, alpha * (1.0 - phase)), 3.0)
				c.draw_circle(q - Vector2(3, 14) * phase, 1.5, Color(GOLD, alpha))
			"poison":
				c.draw_arc(q, 2.0 + 5.0 * phase, 0.0, TAU, 12, Color(col, alpha * (1.0 - phase)), 1.5)
			"volt":
				var bend := axis.orthogonal() * r * sin(time * 25 + k) * 0.22
				c.draw_polyline(PackedVector2Array([p + axis * r * 0.2, p + axis * r * 0.55 + bend,
					p + axis * r * 0.58 - bend, p + axis * r * 0.9]), Color(col, alpha * (0.45 + phase * 0.5)), 1.6, true)

static func _void_singularity(c: CanvasItem, p: Vector2, r: float, life_ratio: float, elapsed: float, stacks := 1, merge_flash := 0.0) -> void:
	var alpha := clampf(life_ratio * 3.2, 0.0, 1.0)
	var t := elapsed + p.x * 0.02
	var col := Color("C28BFF") if stacks >= 2 else Color("AF75FF")
	var core_r := clampf(r * 0.20, 10.0, 20.0)
	# 引力场外晕 + 引力透镜边界环
	c.draw_circle(p, r, Color("240B48", alpha * (0.16 + 0.04 * float(stacks - 1))))
	c.draw_arc(p, r, 0.0, TAU, 36, Color(col, alpha * 0.52), 1.5, true)
	c.draw_arc(p, r * 0.68, t * 1.4, t * 1.4 + TAU * 0.72, 24, Color("7C5CFF", alpha * 0.42), 1.3, true)
	# 6 条向心吸积旋臂 + 吸入星尘
	for k in 6:
		var a0 := t * (2.6 + 0.35 * float(stacks - 1)) + float(k) * TAU / 6.0
		var phase := fposmod(t * 1.35 + float(k) * 0.167, 1.0)
		var ring_r := lerpf(r * 0.92, core_r + 3.0, phase)
		c.draw_arc(p, ring_r, a0, a0 + 0.72, 10, Color(col, alpha * (1.0 - phase * 0.55) * 0.78), 1.8, true)
		var mote_p := p + Vector2.from_angle(a0 + 0.35) * ring_r
		c.draw_circle(mote_p, 1.8 + (1.0 - phase) * 1.2, Color("EBD6FF", alpha * (1.0 - phase * 0.5)))
	# 黑洞事件视界内核 + 亮紫白光子环
	c.draw_circle(p, core_r + 3.5, Color(col, alpha * 0.38))
	c.draw_circle(p, core_r, Color("070312", alpha * 0.92))
	c.draw_arc(p, core_r + 0.8, 0.0, TAU, 24, Color("F0DEFF", alpha * 0.92), 2.0, true)
	if stacks >= 2:
		c.draw_arc(p, core_r + 5.5, -t * 3.4, -t * 3.4 + TAU * 0.65, 20, Color(GOLD if stacks >= 3 else CYAN, alpha * 0.72), 1.6, true)
	if merge_flash > 0.01:
		var mf := clampf(merge_flash / 0.28, 0.0, 1.0)
		c.draw_arc(p, lerpf(r * 1.06, core_r + 6.0, mf), 0.0, TAU, 28, Color("F4DCFF", mf * 0.88), 2.8 * mf, true)

static func _ice_crystal(c: CanvasItem, p: Vector2, r: float, life_ratio: float, elapsed: float) -> void:
	var fade := clampf(life_ratio * 3.0, 0.0, 1.0)
	var ice := Color("80DFFF")
	var facet := Color("DBFBFF")
	var hex := PackedVector2Array()
	var rays := PackedVector2Array()
	var phase := elapsed * 2.0 + p.x * 0.07 + p.y * 0.11
	c.draw_circle(p, r * 1.07, Color(ice, 0.06 * fade))
	c.draw_arc(p, r * 0.92, 0.0, TAU, 24, Color(ice, 0.11 * fade), 6.0)
	for i in 6:
		var axis := Vector2.from_angle(i * TAU / 6.0 + PI / 6.0)
		hex.append(p + axis * r * 0.93)
		rays.append(p)
		rays.append(p + axis * r * 0.66)
		for sign_i in [-1, 1]:
			rays.append(p + axis * r * 0.32)
			rays.append(p + axis.rotated(sign_i * 0.31) * r * 0.48)
		var glint := 0.5 + 0.5 * sin(phase + i * 2.4)
		c.draw_circle(p + axis * r * (0.78 + glint * 0.18), 0.7 + glint, Color(facet, fade * glint))
	c.draw_colored_polygon(hex, Color(ice, 0.14 * fade))
	hex.append(hex[0])
	c.draw_polyline(hex, Color(ice, 0.64 * fade), 1.2, true)
	c.draw_multiline(rays, Color(facet, 0.56 * fade), 1.0)

static func burn_zone(c: CanvasItem, center: Vector2, radius: float, life_ratio: float, phase: float, t: float, ember_count := 5, merge_stacks := 1, merge_flash := 0.0) -> void:
	var fade: float = clampf(life_ratio * 3.2, 0.0, 1.0)
	if fade <= 0.01 or radius <= 1.0:
		return
	var Pattern = preload("res://scripts/pattern.gd")
	var stacks: int = clampi(merge_stacks, 1, 4)
	var pulse := 1.0 + (0.04 + float(stacks - 1) * 0.012) * sin(t * (11.0 + float(stacks) * 1.4) + center.x * 0.05)
	var r_draw := radius * pulse
	# 合并层数色相进化：1层炽橙金 → 2层耀阳金 → 3层炽白星核 → 4层超新星紫金火海！
	var outer_col := Color("C84CFF") if stacks >= 4 else (Color("FF6B22") if stacks == 3 else (Color("FF5B1A") if stacks == 2 else Color("FF5218")))
	var inner_col := Color("FFB648") if stacks >= 4 else (Color("FFE98A") if stacks == 3 else (Color("FFD95E") if stacks == 2 else Color("FFC84D")))
	var rim_col := Color("E07BFF") if stacks >= 4 else (Color("FF9238") if stacks >= 2 else Color("FF5A24"))
	# 1) GPU 渐变灼烧热浪底盘（单四边形柔光 + 外圈炽烤火床）
	var glow_r := r_draw * (1.38 + float(stacks - 1) * 0.06)
	c.draw_texture_rect(_ensure_glow_tex(), Rect2(center - Vector2(glow_r, glow_r), Vector2(glow_r * 2.0, glow_r * 2.0)), false, Color(outer_col, (0.62 + float(stacks - 1) * 0.06) * fade))
	c.draw_texture_rect(_ensure_glow_tex(), Rect2(center - Vector2(r_draw * 0.78, r_draw * 0.78), Vector2(r_draw * 1.56, r_draw * 1.56)), false, Color(inner_col, (0.52 + float(stacks - 1) * 0.08) * fade))
	# 合并瞬间融合脉冲波
	if merge_flash > 0.01:
		var mf: float = clampf(merge_flash / 0.36, 0.0, 1.0)
		var shock_r := r_draw * lerpf(1.42, 0.72, mf)
		c.draw_arc(center, shock_r, 0.0, TAU, 32, Color("FFF4C8" if stacks < 4 else "F2B8FF", mf * 0.92), 3.4 * mf + 1.2, true)
		c.draw_arc(center, shock_r * 0.85, 0.0, TAU, 24, Color(GOLD, mf * 0.65), 2.0 * mf + 0.8, true)
	# 2) 外环跃动火舌群（随合并层数增至 6..10 簇双色火焰尖）
	var flame_n := 5 + stacks + (1 if stacks >= 4 else 0)
	for fi in flame_n:
		var ang := phase * 0.35 + TAU * float(fi) / float(flame_n)
		var flick := 0.68 + 0.32 * sin(t * 13.0 + float(fi) * 2.13)
		var base_p := center + Vector2.from_angle(ang) * (r_draw * 0.86)
		var out_dir := (Vector2.from_angle(ang) * 0.55 + Vector2(0.0, -0.85)).normalized()
		var side := Vector2(-out_dir.y, out_dir.x)
		var flen := clampf(r_draw * (0.29 + float(stacks - 1) * 0.03), 12.0, 30.0) * flick
		var fw := clampf(r_draw * 0.135, 5.5, 11.5)
		var sway := sin(t * 15.0 + float(fi) * 1.7) * 3.4
		var tip := base_p + out_dir * flen + side * sway
		c.draw_colored_polygon(PackedVector2Array([base_p - side * fw, tip, base_p + side * fw]), Color(outer_col, 0.58 * fade))
		var inner_tip := base_p + out_dir * (flen * 0.68) + side * (sway * 0.6)
		c.draw_colored_polygon(PackedVector2Array([base_p - side * (fw * 0.48), inner_tip, base_p + side * (fw * 0.48)]), Color(inner_col, 0.78 * fade))
	# 3) 灼烧区边界与剩余时长高亮火环（2+ 层追加内旋星环与合并层数星点）
	c.draw_arc(center, r_draw, 0.0, TAU, 24, Color(rim_col, 0.78 * fade), 2.2 + float(stacks - 1) * 0.45, false)
	c.draw_arc(center, r_draw * 0.91, phase, phase + TAU * clampf(life_ratio, 0.0, 1.0), 22, Color(GOLD if stacks < 4 else Color("FFE8FF"), 0.92 * fade), 2.4, false)
	if stacks >= 2:
		c.draw_arc(center, r_draw * 0.62, -phase * 1.2, -phase * 1.2 + TAU * (0.45 + float(stacks) * 0.12), 20, Color(inner_col, 0.52 * fade), 1.8, false)
		for sp_i in stacks:
			var sp_ang := -PI * 0.5 + (float(sp_i) - float(stacks - 1) * 0.5) * 0.24
			var sp_p := center + Vector2.from_angle(sp_ang) * (r_draw + 5.0)
			c.draw_colored_polygon(Pattern.star_points(sp_p, 4.6, t * 3.0), Color("FFF6D8" if stacks < 4 else "F6C8FF", 0.95 * fade))
	# 4) 区域内升腾的星焰火星（保留「星环」视觉基因）
	var n_em := clampi(ember_count, 3, 4 if stacks >= 3 else 3)
	for k in n_em:
		var ang := phase * 0.60 + TAU * float(k) / float(n_em)
		var ring_r := r_draw * (0.30 + 0.40 * absf(sin(t * 3.2 + float(k) * 1.37)))
		var lift := -fposmod(t * 34.0 + float(k) * 13.0, 18.0)
		var ep := center + Vector2.from_angle(ang) * ring_r + Vector2(sin(t * 8.0 + float(k)) * 3.0, lift)
		var esz := (5.2 + float(stacks - 1) * 0.7) + 1.8 * sin(t * 9.0 + float(k))
		c.draw_colored_polygon(Pattern.star_points(ep, esz, t * 4.5 + float(k)), Color(inner_col, 0.94 * fade))
		c.draw_rect(Rect2(ep - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), Color("FFF8E3", 0.95 * fade))
	# 5) 中心炽烈星焰核心（随层数放大并转白金星核）
	var core_sz := (8.2 + float(stacks - 1) * 2.0) * pulse
	c.draw_colored_polygon(Pattern.star_points(center, core_sz, -t * 2.8), Color(outer_col if stacks >= 4 else Color("FF7A2E"), 0.90 * fade))
	c.draw_colored_polygon(Pattern.star_points(center, core_sz * 0.58, t * 3.8), Color("FFF8DF", 0.96 * fade))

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
	var drawn_n := mini(pull_links.size(), 6)
	var dense := pull_links.size() > 8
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
		c.draw_arc(fp, ring_r, 0.0, TAU, 12, Color(CYAN if is_t3_b else col, 0.50 * st), 1.6 if is_t3_b else 1.3, not dense)
		var d_sz := 4.2 * zoom
		var dia := PackedVector2Array([fp + Vector2(0, -d_sz), fp + Vector2(d_sz, 0), fp + Vector2(0, d_sz), fp + Vector2(-d_sz, 0)])
		c.draw_colored_polygon(dia, Color(col, 0.78 * st))
		var cr := 1.7 * zoom
		c.draw_rect(Rect2(fp - Vector2(cr, cr), Vector2(cr * 2.0, cr * 2.0)), Color(1, 1, 1, 0.90))
		if not dense and fp.distance_squared_to(tp) > 256.0:
			c.draw_dashed_line(fp, tp, Color(col, 0.20 * st), 1.2, 6.0)
		var dup := false
		for prev in locked_tgts:
			if prev.distance_squared_to(tp) < 324.0:
				dup = true
				break
		if not dup and locked_tgts.size() < 4:
			locked_tgts.append(tp)
	for ti in locked_tgts.size():
		var tp_b: Vector2 = locked_tgts[ti]
		var r_b := 27.0 * zoom
		var a_b := -t * 3.0 + float(ti) * 1.1
		for k in 2:
			c.draw_arc(tp_b, r_b, a_b + k * PI, a_b + k * PI + 0.78, 10, Color(CYAN, 0.44), 1.6, not dense)

static func _pip(c: CanvasItem, p: Vector2, r: float, col: Color, smooth: bool) -> void:
	if smooth and r >= 2.6:
		c.draw_circle(p, r, col)
	else:
		c.draw_rect(Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), col)

# 24 枚弹道/整枪模块 + 枪口 + 试制蓝图专属矢量图标（大尺寸抗锯齿、小徽章零 CPU 羽化三角化，流畅高帧）
static func module_icon(c: CanvasItem, part: String, center: Vector2, sz: float, col: Color, alpha := 1.0) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	if a <= 0.01 or sz <= 1.0:
		return
	var pc := Color(col, col.a * a)
	var hi := Color(1.0, 1.0, 1.0, 0.90 * a)
	var fill := Color(col, 0.22 * a)
	var w := clampf(sz * 0.22, 1.35, 2.5)
	var s := sz
	var aa := sz > 9.5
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
			_pip(c, center + Vector2(s * 0.52, 0.0), s * 0.16, hi, aa)
		"试制":
			var dia := PackedVector2Array([
				center + Vector2(0.0, -s * 0.92), center + Vector2(s * 0.32, -s * 0.32),
				center + Vector2(s * 0.92, 0.0), center + Vector2(s * 0.32, s * 0.32),
				center + Vector2(0.0, s * 0.92), center + Vector2(-s * 0.32, s * 0.32),
				center + Vector2(-s * 0.92, 0.0), center + Vector2(-s * 0.32, -s * 0.32)
			])
			c.draw_colored_polygon(dia, fill)
			var rim := dia.duplicate(); rim.append(dia[0])
			c.draw_polyline(rim, pc, w, aa)
			_pip(c, center, s * 0.22, hi, aa)
		"加速":
			for off_x in [-s * 0.36, s * 0.24]:
				var ox := center.x + float(off_x)
				c.draw_polyline(PackedVector2Array([
					Vector2(ox - s * 0.34, center.y - s * 0.56),
					Vector2(ox + s * 0.32, center.y),
					Vector2(ox - s * 0.34, center.y + s * 0.56)
				]), pc, w * 1.15, aa)
		"偏折":
			c.draw_line(center + Vector2(-s * 0.78, -s * 0.12), center + Vector2(-s * 0.05, -s * 0.12), pc, w, aa)
			c.draw_line(center + Vector2(-s * 0.05, -s * 0.12), center + Vector2(s * 0.66, s * 0.56), pc, w, aa)
			c.draw_line(center + Vector2(-s * 0.24, -s * 0.64), center + Vector2(s * 0.28, -s * 0.02), hi, w * 1.1, aa)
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
			c.draw_polyline(hex, pc, w * 1.1, aa)
			_pip(c, center, s * 0.34, pc, aa)
			_pip(c, center, s * 0.16, hi, aa)
		"延时":
			c.draw_line(center + Vector2(-s * 0.58, -s * 0.78), center + Vector2(s * 0.58, -s * 0.78), pc, w, aa)
			c.draw_line(center + Vector2(-s * 0.58, s * 0.78), center + Vector2(s * 0.58, s * 0.78), pc, w, aa)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.44, -s * 0.68), center + Vector2(s * 0.44, -s * 0.68), center
			]), fill)
			c.draw_colored_polygon(PackedVector2Array([
				center, center + Vector2(s * 0.44, s * 0.68), center + Vector2(-s * 0.44, s * 0.68)
			]), fill)
			c.draw_polyline(PackedVector2Array([
				center + Vector2(-s * 0.46, -s * 0.74), center + Vector2(s * 0.46, s * 0.74),
				center + Vector2(-s * 0.46, s * 0.74), center + Vector2(s * 0.46, -s * 0.74)
			]), pc, w * 0.92, aa)
			_pip(c, center, s * 0.14, hi, aa)
		"减速":
			for k in 3:
				var ang := float(k) * PI / 3.0
				var d := Vector2.from_angle(ang) * (s * 0.84)
				c.draw_line(center - d, center + d, pc, w, aa)
				var tip_a := center + d * 0.68
				var perp := d.orthogonal().normalized() * (s * 0.24)
				c.draw_line(tip_a, tip_a + perp, pc, w * 0.8, aa)
				c.draw_line(tip_a, tip_a - perp, pc, w * 0.8, aa)
			_pip(c, center, s * 0.22, hi, aa)
		"索敌":
			c.draw_arc(center, s * 0.66, 0.0, TAU, 12, pc, w, aa)
			for k in 4:
				var d := Vector2.from_angle(float(k) * PI * 0.5)
				c.draw_line(center + d * (s * 0.44), center + d * (s * 0.94), pc, w, aa)
			_pip(c, center, s * 0.19, hi, aa)
		"反弹":
			c.draw_line(center + Vector2(-s * 0.84, -s * 0.64), center + Vector2(s * 0.84, -s * 0.64), hi, w * 1.15, aa)
			c.draw_polyline(PackedVector2Array([
				center + Vector2(-s * 0.68, s * 0.62),
				center + Vector2(0.0, -s * 0.54),
				center + Vector2(s * 0.64, s * 0.48)
			]), pc, w, aa)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(s * 0.78, s * 0.68),
				center + Vector2(s * 0.36, s * 0.56),
				center + Vector2(s * 0.72, s * 0.22)
			]), pc)
		"穿甲":
			c.draw_arc(center + Vector2(s * 0.10, 0.0), s * 0.62, -1.15, 1.15, 8, Color(hi, 0.78 * a), w, aa)
			c.draw_line(center + Vector2(-s * 0.86, 0.0), center + Vector2(s * 0.62, 0.0), pc, w * 1.1, aa)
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
			c.draw_polyline(rim_b, pc, w * 0.9, aa)
			_pip(c, center, s * 0.24, hi, aa)
		"命散":
			_pip(c, center, s * 0.22, hi, aa)
			for k in 5:
				var ang := -PI * 0.5 + float(k) * TAU / 5.0
				var d := Vector2.from_angle(ang)
				c.draw_line(center + d * (s * 0.34), center + d * (s * 0.84), pc, w, aa)
				_pip(c, center + d * (s * 0.86), s * 0.14, pc, aa)
		"分裂":
			var j := center + Vector2(-s * 0.10, 0.0)
			c.draw_line(center + Vector2(-s * 0.86, 0.0), j, pc, w * 1.1, aa)
			for dy in [-s * 0.66, 0.0, s * 0.66]:
				var tip := center + Vector2(s * 0.80, float(dy))
				c.draw_line(j, tip, pc, w, aa)
				_pip(c, tip, s * 0.14, hi, aa)
			_pip(c, j, s * 0.20, hi, aa)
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
			_pip(c, center, s * 0.16, hi, aa)
		"寒霜":
			for k in 3:
				var a_f := float(k) * PI / 3.0
				var dv := Vector2.from_angle(a_f) * (s * 0.82)
				c.draw_line(center - dv, center + dv, pc, w, aa)
			_pip(c, center, s * 0.22, hi, aa)
		"灼烧":
			var flame := PackedVector2Array([
				center + Vector2(0.0, -s * 0.90),
				center + Vector2(s * 0.62, s * 0.10),
				center + Vector2(s * 0.36, s * 0.82),
				center + Vector2(0.0, s * 0.56),
				center + Vector2(-s * 0.36, s * 0.82),
				center + Vector2(-s * 0.62, s * 0.10)
			])
			c.draw_colored_polygon(flame, pc)
			_pip(c, center + Vector2(0.0, s * 0.14), s * 0.22, hi, aa)
		"汲取":
			var drop := PackedVector2Array([
				center + Vector2(0.0, -s * 0.88),
				center + Vector2(s * 0.56, s * 0.18),
				center + Vector2(0.0, s * 0.86),
				center + Vector2(-s * 0.56, s * 0.18)
			])
			c.draw_colored_polygon(drop, fill)
			var dr := drop.duplicate(); dr.append(drop[0])
			c.draw_polyline(dr, pc, w * 1.1, aa)
			c.draw_line(center + Vector2(-s * 0.26, s * 0.16), center + Vector2(s * 0.26, s * 0.16), hi, w, aa)
			c.draw_line(center + Vector2(0.0, -s * 0.10), center + Vector2(0.0, s * 0.42), hi, w, aa)
		"引力":
			c.draw_arc(center, s * 0.78, 0.2, 2.7, 10, pc, w * 1.05, aa)
			c.draw_arc(center, s * 0.78, PI + 0.2, PI + 2.7, 10, pc, w * 1.05, aa)
			c.draw_arc(center, s * 0.42, 0.8, 3.3, 8, hi, w * 0.9, aa)
			_pip(c, center, s * 0.20, pc, aa)
		"扩容":
			var mr := Rect2(center + Vector2(-s * 0.66, -s * 0.66), Vector2(s * 0.88, s * 1.32))
			c.draw_rect(mr, fill)
			c.draw_rect(mr, pc, false, w)
			c.draw_line(center + Vector2(s * 0.30, 0.0), center + Vector2(s * 0.86, 0.0), hi, w, aa)
			c.draw_line(center + Vector2(s * 0.58, -s * 0.28), center + Vector2(s * 0.58, s * 0.28), hi, w, aa)
		"快换":
			c.draw_arc(center, s * 0.66, -2.5, 0.55, 8, pc, w * 1.05, aa)
			c.draw_arc(center, s * 0.66, 0.75, 3.65, 8, pc, w * 1.05, aa)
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
			c.draw_polyline(br, pc, w, aa)
			_pip(c, center + Vector2(s * 0.42, 0.0), s * 0.20, hi, aa)
		"速射":
			for row in [-1, 0, 1]:
				var ry := center.y + float(row) * s * 0.46
				var rx := center.x + (s * 0.16 if row == 0 else -s * 0.08)
				c.draw_line(Vector2(rx - s * 0.64, ry), Vector2(rx + s * 0.46, ry), pc, w * 1.15, aa)
				_pip(c, Vector2(rx + s * 0.56, ry), s * 0.14, hi, aa)
		"慢射":
			var shell := PackedVector2Array([
				center + Vector2(-s * 0.78, -s * 0.48), center + Vector2(s * 0.28, -s * 0.48),
				center + Vector2(s * 0.88, 0.0), center + Vector2(s * 0.28, s * 0.48),
				center + Vector2(-s * 0.78, s * 0.48)
			])
			c.draw_colored_polygon(shell, fill)
			var sr := shell.duplicate(); sr.append(shell[0])
			c.draw_polyline(sr, pc, w * 1.2, aa)
			c.draw_line(center + Vector2(-s * 0.44, -s * 0.44), center + Vector2(-s * 0.44, s * 0.44), hi, w, aa)
		"首击":
			var star := PackedVector2Array([
				center + Vector2(0.0, -s * 0.86), center + Vector2(s * 0.24, -s * 0.24),
				center + Vector2(s * 0.86, 0.0), center + Vector2(s * 0.24, s * 0.24),
				center + Vector2(0.0, s * 0.86), center + Vector2(-s * 0.24, s * 0.24),
				center + Vector2(-s * 0.86, 0.0), center + Vector2(-s * 0.24, -s * 0.24)
			])
			c.draw_colored_polygon(star, pc)
			_pip(c, center, s * 0.20, hi, aa)
		"高速":
			c.draw_line(center + Vector2(-s * 0.86, 0.0), center + Vector2(s * 0.82, 0.0), hi, w * 1.1, aa)
			c.draw_polyline(PackedVector2Array([
				center + Vector2(-s * 0.46, -s * 0.68),
				center + Vector2(s * 0.82, 0.0),
				center + Vector2(-s * 0.46, s * 0.68)
			]), pc, w * 1.05, aa)
		"穿透":
			c.draw_line(center + Vector2(-s * 0.26, -s * 0.72), center + Vector2(-s * 0.26, s * 0.72), Color(hi, 0.75 * a), w, aa)
			c.draw_line(center + Vector2(s * 0.24, -s * 0.72), center + Vector2(s * 0.24, s * 0.72), Color(hi, 0.75 * a), w, aa)
			c.draw_line(center + Vector2(-s * 0.88, 0.0), center + Vector2(s * 0.68, 0.0), pc, w * 1.15, aa)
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
			c.draw_polyline(cr, pc, w * 1.1, aa)
			c.draw_line(center + Vector2(-s * 0.72, 0.0), center + Vector2(s * 0.72, 0.0), hi, w * 0.85, aa)
			_pip(c, center, s * 0.18, hi, aa)
		"扇射":
			var o := center + Vector2(-s * 0.74, 0.0)
			for ang in [-0.54, 0.0, 0.54]:
				var tip := o + Vector2.from_angle(float(ang)) * (s * 1.54)
				c.draw_line(o, tip, pc, w, aa)
				_pip(c, tip, s * 0.14, hi, aa)
			_pip(c, o, s * 0.16, hi, aa)
		"并排":
			for dy in [-s * 0.50, 0.0, s * 0.50]:
				c.draw_line(center + Vector2(-s * 0.74, float(dy)), center + Vector2(s * 0.64, float(dy)), pc, w * 1.1, aa)
				_pip(c, center + Vector2(s * 0.72, float(dy)), s * 0.14, hi, aa)
		"收束":
			c.draw_polyline(PackedVector2Array([
				center + Vector2(-s * 0.78, -s * 0.62), center + Vector2(-s * 0.24, 0.0), center + Vector2(-s * 0.78, s * 0.62)
			]), pc, w * 1.1, aa)
			c.draw_polyline(PackedVector2Array([
				center + Vector2(s * 0.78, -s * 0.62), center + Vector2(s * 0.24, 0.0), center + Vector2(s * 0.78, s * 0.62)
			]), pc, w * 1.1, aa)
			_pip(c, center, s * 0.20, hi, aa)
		_:
			c.draw_rect(Rect2(center - Vector2(s * 0.55, s * 0.55), Vector2(s * 1.1, s * 1.1)), fill)
			c.draw_rect(Rect2(center - Vector2(s * 0.55, s * 0.55), Vector2(s * 1.1, s * 1.1)), pc, false, w)
			_pip(c, center, s * 0.18, hi, aa)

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
