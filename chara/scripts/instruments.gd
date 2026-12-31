extends RefCounted

const _Pattern = preload("res://scripts/pattern.gd")
const _Fusion = preload("res://scripts/fusion.gd")

# 「终末地瑞士工业精密 × 暖黄护眼深炭」统一视觉 Token 与程序化绘制规范。仅影响呈现，不修改判定。
# ── 功能与战斗高可读语义色（保留战场高区分度，去刺眼荧光） ──
const MINT := Color("46D4A8")
const CYAN := Color("4CC9E6")
const BLUE := Color("5AA2F0")
const IRIS := Color("A882F6")
const HOT := Color("F5DDA4")
const GOLD := Color("E8D422")
const RED := Color("E65A64")

# ── 终末地暗色纯中性深炭阶梯（零蓝调发灰、零大块反白眩光） ──
const TEXT := Color("EEEEEE")
const DIM := Color("8C8C8C")
const BASE := Color("101010")
const PANEL := Color("171717")
const CARD := Color("212121")
const GRID := Color("2A2A2C")
const BORDER := Color("3A3A3C")
const BORDER_STRONG := Color("5A5A5E")
const FIELD := Color("121212")

# ── 终末地暖黄三态与印刷对位三色（唯一焦点 / 可操作色，黄底恒配深炭黑字） ──
const EF_YELLOW := Color("E8D422")
const EF_YELLOW_HOVER := Color("F2E258")
const EF_YELLOW_PRESSED := Color("A69614")
const EF_TRI_A := Color("FF00F0")
const EF_TRI_B := Color("E8D422")
const EF_TRI_C := Color("00FFA2")
const SOLAR := Color("E8D422")
const INK_DARK := Color("141414")

# ── 中性暗炭层级与暖金细标（兼容旧常量名，彻底消除刺眼白悬停与冷蓝灰） ──
const PORCELAIN := Color("EBEBEB")
const PORCELAIN_BORDER := Color("38383A")
const INK_SLATE := Color("F2F2F2")
const INK_MUTED := Color("949494")
const READ_BODY := Color("C8C8C8")
const SURFACE_ELEV := Color("1F1F21")
const SURFACE_HEAD := Color("29292B")
const SURFACE_SUB := Color("19191B")
const SURFACE_WARM := Color("252216")
const CHAMPAGNE := Color("D6BE58")
const CHAMPAGNE_SOFT := Color("282415")
const CHAMPAGNE_INK := Color("EAD678")
const CERULEAN := Color("42C6EA")

static var _box_sb: StyleBoxFlat = null
static var _glow_tex: ImageTexture = null
static var _bullet_tex: ImageTexture = null
static var _disc_tex: ImageTexture = null
static var _star_tex: ImageTexture = null
static var _unit_star: PackedVector2Array = PackedVector2Array()
static var _contour_cache: Dictionary = {}

static func _ensure_bullet_tex() -> ImageTexture:
	if _bullet_tex != null:
		return _bullet_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in sz:
		var dy := (float(y) - half) / half
		for x in sz:
			var dx := (float(x) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			if d >= 1.0:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
			elif d <= 0.44:
				# 明亮微暖白核，随外侧色调制后仍清晰通透
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0))
			elif d <= 0.72:
				var t := (d - 0.44) / 0.28
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, lerpf(0.96, 0.84, t)))
			else:
				var inv := (1.0 - d) / 0.28
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(inv * inv * 0.52, 0.0, 1.0)))
	_bullet_tex = ImageTexture.create_from_image(img)
	return _bullet_tex

# 锐利平实抗锯齿圆盘贴图：供敌方高对比黑描边圆弹合批使用（与柔光 _bullet_tex 分工）
static func _ensure_disc_tex() -> ImageTexture:
	if _disc_tex != null:
		return _disc_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in sz:
		var dy := (float(y) - half) / half
		for x in sz:
			var dx := (float(x) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			if d <= 0.88:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0))
			elif d < 1.0:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf((1.0 - d) / 0.12, 0.0, 1.0)))
			else:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
	_disc_tex = ImageTexture.create_from_image(img)
	return _disc_tex

static func _ensure_star_tex() -> ImageTexture:
	if _star_tex != null:
		return _star_tex
	var sz := 40
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	var poly := _Pattern.star_points(Vector2(half, half), half * 0.86, -PI * 0.5)
	for y in sz:
		for x in sz:
			var p := Vector2(float(x), float(y))
			var d := p.distance_to(Vector2(half, half)) / half
			if Geometry2D.is_point_in_polygon(p, poly):
				var core := 1.0 if d < 0.30 else 0.94
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, core))
			elif d < 1.0:
				var inv := 1.0 - d
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(inv * inv * 0.36, 0.0, 1.0)))
			else:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
	_star_tex = ImageTexture.create_from_image(img)
	return _star_tex

static func fast_star_points(center: Vector2, radius: float, phase: float) -> PackedVector2Array:
	if _unit_star.is_empty():
		for i in 10:
			var r := 1.0 if i % 2 == 0 else 0.45
			_unit_star.append(Vector2.from_angle(float(i) * PI / 5.0) * r)
	var cs := cos(phase) * radius
	var sn := sin(phase) * radius
	var pts := PackedVector2Array()
	pts.resize(10)
	for i in 10:
		var u := _unit_star[i]
		pts[i] = Vector2(center.x + u.x * cs - u.y * sn, center.y + u.x * sn + u.y * cs)
	return pts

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

static func rounded_box(c:CanvasItem, r:Rect2, fill:Color, border:=Color.TRANSPARENT, radius:=4, width:=1.0, top_glow:=false) -> void:
	if _box_sb == null:
		_box_sb = StyleBoxFlat.new()
		_box_sb.anti_aliasing = false
	var rad := mini(radius, 4)
	_box_sb.bg_color = fill
	_box_sb.corner_detail = 2
	_box_sb.set_corner_radius_all(rad)
	if border.a > 0.001:
		_box_sb.border_color = border
		_box_sb.set_border_width_all(maxi(1, roundi(width)))
	else:
		_box_sb.set_border_width_all(0)
	c.draw_style_box(_box_sb, r)
	if top_glow and r.size.x > rad * 2 + 8:
		c.draw_line(Vector2(r.position.x + rad, r.position.y + 1), Vector2(r.end.x - rad, r.position.y + 1), Color(1, 1, 1, 0.06), 1.0)

static func pill(c:CanvasItem, r:Rect2, fill:Color, border:Color) -> void:
	rounded_box(c, r, fill, border, 2, 1.0)

# 单角微切几何（仅切右下角 = 终末地「可点击进入」语义）
static func _single_cut_poly(r: Rect2, cut_br: float) -> PackedVector2Array:
	var x0 := r.position.x; var y0 := r.position.y
	var x1 := r.end.x; var y1 := r.end.y
	var k := clampf(cut_br, 0.0, minf(r.size.x, r.size.y) * 0.34)
	if k < 1.5:
		return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
	return PackedVector2Array([
		Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1 - k),
		Vector2(x1 - k, y1), Vector2(x0, y1)
	])

# 终末地 1:1:4 印刷对位三色极细标尺（整屏最多 1 处）
static func tricolor_rule(c: CanvasItem, r: Rect2) -> void:
	var w1 := r.size.x / 6.0
	var w2 := r.size.x / 6.0
	var w3 := r.size.x - w1 - w2
	c.draw_rect(Rect2(r.position.x, r.position.y, w1, r.size.y), EF_TRI_A)
	c.draw_rect(Rect2(r.position.x + w1, r.position.y, w2, r.size.y), EF_TRI_B)
	c.draw_rect(Rect2(r.position.x + w1 + w2, r.position.y, w3, r.size.y), EF_TRI_C)

# 齐平内嵌 -45° 微斜纹带（严格裁剪在 r 边界内部，零溢出投影）
static func stripe_band(c: CanvasItem, r: Rect2, col := Color(1.0, 1.0, 1.0, 0.08), spacing := 7.0) -> void:
	if r.size.x < 2.0 or r.size.y < 2.0:
		return
	var pts := PackedVector2Array()
	var x := r.position.x
	var max_x := r.end.x + r.size.y
	while x < max_x:
		var p0 := Vector2(x - r.size.y, r.end.y)
		var p1 := Vector2(x, r.position.y)
		if p0.x < r.position.x:
			var dx := r.position.x - p0.x
			p0 = Vector2(r.position.x, p0.y - dx)
		if p1.x > r.end.x:
			var dx2 := p1.x - r.end.x
			p1 = Vector2(r.end.x, p1.y + dx2)
		if p0.x <= r.end.x and p1.x >= r.position.x and p0.y >= r.position.y and p1.y <= r.end.y:
			pts.append(p0)
			pts.append(p1)
		x += spacing
	if pts.size() >= 2:
		c.draw_multiline(pts, col, 1.0)

# 终末地招牌斜线纹带分区标题：中文标题  ENGLISH  ■ ///////////////////////
static func section_bar(c: CanvasItem, font: Font, x0: float, x1: float, y: float, title_cn: String, title_en := "", accent := EF_YELLOW, sz := 14) -> void:
	c.draw_string(font, Vector2(x0, y), title_cn, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, INK_SLATE)
	var cur_x := x0 + font.get_string_size(title_cn, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 10.0
	if title_en != "":
		c.draw_string(font, Vector2(cur_x, y - 1.0), title_en, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, sz - 3), DIM)
		cur_x += font.get_string_size(title_en, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, sz - 3)).x + 10.0
	# 实心小方块锚点 + 向右延伸的齐平微斜纹带
	var sq_sz := 6.0
	c.draw_rect(Rect2(cur_x, y - sq_sz - 2.0, sq_sz, sq_sz), accent)
	var band_x := cur_x + sq_sz + 8.0
	if x1 - band_x > 16.0:
		stripe_band(c, Rect2(band_x, y - 10.0, x1 - band_x, 9.0), Color(1.0, 1.0, 1.0, 0.13), 6.5)

# 终末地通用看板/卡片（1px 极弱结构线 + 顶边短页签线，悬停或选中时页签线横向舒展变暖黄）
static func ef_panel(c: CanvasItem, r: Rect2, accent := EF_YELLOW, hovered := false, tab_w := 56.0, bg := SURFACE_ELEV, cut_br := 0.0) -> void:
	var bd := Color(accent, 0.85) if hovered else Color(1.0, 1.0, 1.0, 0.13)
	if cut_br >= 2.0:
		var poly := _single_cut_poly(r, cut_br)
		c.draw_colored_polygon(poly, bg)
		var loop := poly.duplicate(); loop.append(poly[0])
		c.draw_polyline(loop, bd, 1.2 if hovered else 1.0, true)
	else:
		c.draw_rect(r, bg)
		c.draw_rect(r, bd, false, 1.2 if hovered else 1.0)
	var tw := minf(r.size.x - 2.0, tab_w * (1.85 if hovered else 1.0))
	if tw > 8.0:
		c.draw_rect(Rect2(r.position.x, r.position.y, tw, 2.4), accent if hovered else Color(accent, 0.72))

# 终末地全站统一交互按钮（彻底零白屏眩光：悬停统一暖黄擦入 + 左竖条变形右向三角 ▸；危险键仅悬停显红）
static func ef_button(c: CanvasItem, r: Rect2, hovered: bool, selected := false, variant := "secondary", accent := EF_YELLOW, cut_br := 6.0) -> Color:
	var bg := CARD
	var bd := Color(1.0, 1.0, 1.0, 0.14)
	var fg := TEXT
	var show_hatch := false
	var show_morph := false
	var morph_col := accent
	var active_cut := cut_br
	match variant:
		"primary":
			bg = EF_YELLOW_HOVER if hovered else accent
			bd = bg
			fg = INK_DARK
			show_hatch = true
			show_morph = r.size.x >= 110.0
			morph_col = INK_DARK
		"secondary":
			if selected:
				bg = accent
				bd = accent
				fg = INK_DARK
				show_hatch = true
			elif hovered:
				bg = EF_YELLOW
				bd = EF_YELLOW
				fg = INK_DARK
				show_morph = r.size.x >= 96.0
				morph_col = INK_DARK
			else:
				bg = CARD
				bd = Color(1.0, 1.0, 1.0, 0.15)
				fg = TEXT
				show_morph = false
		"tab":
			active_cut = 0.0
			if selected:
				bg = accent
				bd = accent
				fg = INK_DARK
			elif hovered:
				bg = Color("2A2A2D")
				bd = Color(accent, 0.80)
				fg = INK_SLATE
			else:
				bg = Color("1A1A1C")
				bd = Color(1.0, 1.0, 1.0, 0.10)
				fg = DIM
		"danger":
			if hovered:
				bg = RED
				bd = RED
				fg = Color.WHITE
			else:
				bg = Color("1C1C1E")
				bd = Color(1.0, 1.0, 1.0, 0.12)
				fg = DIM
		"ghost":
			active_cut = 0.0
			if selected:
				bg = Color("282518")
				bd = EF_YELLOW
				fg = EF_YELLOW
			elif hovered:
				bg = EF_YELLOW
				bd = EF_YELLOW
				fg = INK_DARK
			else:
				bg = Color("1C1C1E")
				bd = Color(1.0, 1.0, 1.0, 0.12)
				fg = TEXT
	var poly := _single_cut_poly(r, active_cut)
	c.draw_colored_polygon(poly, bg)
	if show_hatch:
		stripe_band(c, r.grow(-1.0), Color(INK_DARK, 0.09), 9.0)
	var loop := poly.duplicate(); loop.append(poly[0])
	c.draw_polyline(loop, bd, 1.3 if (hovered or selected) else 1.0, true)
	# 左竖条 -> 悬停变形为右向实心三角 ▸（终末地官网/实机核心交互语言）
	if show_morph:
		var cy := r.get_center().y
		var mx := r.position.x + (13.0 if hovered else 10.0)
		if hovered:
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(mx, cy - 5.0), Vector2(mx + 6.5, cy), Vector2(mx, cy + 5.0)
			]), morph_col)
		else:
			c.draw_rect(Rect2(mx, cy - 7.0, 2.5, 14.0), morph_col)
	elif variant == "secondary" and not hovered and not selected and accent.a > 0.01 and accent != EF_YELLOW:
		c.draw_rect(Rect2(r.position.x, r.position.y, 2.6, r.size.y), accent)
	elif variant == "tab" and hovered and not selected:
		c.draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), accent)
	return fg

# 无竖框瑞士列表行（仅底部 1px 细线；悬停左侧落暖黄 3px trace 竖条 + 底面微提亮，绝不反白！）
static func ef_list_row(c: CanvasItem, r: Rect2, hovered: bool, selected := false, accent := EF_YELLOW) -> float:
	if selected:
		c.draw_rect(r, Color("292619"))
		c.draw_rect(Rect2(r.position.x, r.position.y, 3.2, r.size.y), accent)
	elif hovered:
		c.draw_rect(r, Color("252527"))
		c.draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), EF_YELLOW)
	c.draw_line(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), Color(1.0, 1.0, 1.0, 0.10), 1.0)
	return 6.0 if (hovered or selected) else 0.0

# 连续地质等高线（移植 endfield-ui-skill marks.dart 域翘曲脊状分形 + Marching Squares，按尺寸与种子缓存零掉帧）
static func _hash2(x: int, y: int, seed_v: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + seed_v * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0x7fffffff) / 2147483647.0

static func _snoise(x: float, y: float, seed_v: int) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var xf := x - float(xi)
	var yf := y - float(yi)
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var a := _hash2(xi, yi, seed_v)
	var b := _hash2(xi + 1, yi, seed_v)
	var cc := _hash2(xi, yi + 1, seed_v)
	var d := _hash2(xi + 1, yi + 1, seed_v)
	return a + (b - a) * u + (cc - a) * v + (a - b - cc + d) * u * v

static func _elev(x: float, y: float, seed_v: int) -> float:
	var wx := _snoise(x * 0.8 + 1.7, y * 0.8 + 9.2, seed_v)
	var wy := _snoise(x * 0.8 + 8.3, y * 0.8 + 2.8, seed_v)
	var px := x + (wx - 0.5) * 1.1
	var py := y + (wy - 0.5) * 1.1
	var sum := 0.0
	var amp := 0.55
	var freq := 1.0
	for _o in 3:
		var n := _snoise(px * freq, py * freq, seed_v) * 2.0 - 1.0
		var ridge := 1.0 - absf(n)
		sum += ridge * ridge * amp
		freq *= 2.05
		amp *= 0.5
	return sum

static func _build_contours(w: float, h: float, seed_v: int, corner_mask: bool) -> Dictionary:
	var key := "%d_%d_%d_%d" % [roundi(w), roundi(h), seed_v, 1 if corner_mask else 0]
	if _contour_cache.has(key):
		return _contour_cache[key]
	var cols := 36
	var rows := 24
	var field := PackedFloat32Array()
	field.resize((rows + 1) * (cols + 1))
	for r in range(rows + 1):
		var wy := 1.8 + float(r) / float(rows) * 2.1 * (h / maxf(1.0, w))
		for c_i in range(cols + 1):
			var wx := 2.2 + float(c_i) / float(cols) * 2.2
			field[r * (cols + 1) + c_i] = _elev(wx, wy, seed_v)
	var dx := w / float(cols)
	var dy := h / float(rows)
	var minor := PackedVector2Array()
	var major := PackedVector2Array()
	var levels := 9
	for lv in levels:
		var th := 0.24 + (float(lv) / float(levels)) * 0.58
		var is_maj := (lv % 4 == 0)
		var dst: PackedVector2Array = major if is_maj else minor
		for r in rows:
			for c_i in cols:
				if corner_mask:
					var nx := (float(c_i) + 0.5) / float(cols)
					var ny := (float(r) + 0.5) / float(rows)
					# 仅在右上与左下两对角温和显现，中间留 55% 干净呼吸留白
					var in_rt := (nx > 0.56 and ny < 0.58 and (nx - 0.56) + (0.58 - ny) > 0.24)
					var in_lb := (nx < 0.42 and ny > 0.54 and (0.42 - nx) + (ny - 0.54) > 0.22)
					if not in_rt and not in_lb:
						continue
				var v0 := field[r * (cols + 1) + c_i]
				var v1 := field[r * (cols + 1) + c_i + 1]
				var v2 := field[(r + 1) * (cols + 1) + c_i + 1]
				var v3 := field[(r + 1) * (cols + 1) + c_i]
				var pts: Array[Vector2] = []
				var p0 := Vector2(float(c_i) * dx, float(r) * dy)
				var p1 := Vector2(float(c_i + 1) * dx, float(r) * dy)
				var p2 := Vector2(float(c_i + 1) * dx, float(r + 1) * dy)
				var p3 := Vector2(float(c_i) * dx, float(r + 1) * dy)
				if (v0 < th) != (v1 < th):
					pts.append(p0.lerp(p1, (th - v0) / (v1 - v0)))
				if (v1 < th) != (v2 < th):
					pts.append(p1.lerp(p2, (th - v1) / (v2 - v1)))
				if (v2 < th) != (v3 < th):
					pts.append(p2.lerp(p3, (th - v2) / (v3 - v2)))
				if (v3 < th) != (v0 < th):
					pts.append(p3.lerp(p0, (th - v3) / (v0 - v3)))
				if pts.size() == 2:
					dst.append(pts[0]); dst.append(pts[1])
				elif pts.size() == 4:
					dst.append(pts[0]); dst.append(pts[1])
					dst.append(pts[2]); dst.append(pts[3])
	var res := {"minor": minor, "major": major}
	if _contour_cache.size() >= 16:
		_contour_cache.clear()
	_contour_cache[key] = res
	return res

static func contours(c: CanvasItem, r: Rect2, seed_v := 2026, alpha_scale := 1.0, corner_mask := true) -> void:
	var data := _build_contours(r.size.x, r.size.y, seed_v, corner_mask)
	var min_pts: PackedVector2Array = data.minor
	var maj_pts: PackedVector2Array = data.major
	if r.position == Vector2.ZERO:
		if not min_pts.is_empty():
			c.draw_multiline(min_pts, Color(1.0, 1.0, 1.0, 0.048 * alpha_scale), 1.0)
		if not maj_pts.is_empty():
			c.draw_multiline(maj_pts, Color(1.0, 1.0, 1.0, 0.095 * alpha_scale), 1.3)
	else:
		var off := r.position
		if not min_pts.is_empty():
			var shifted := PackedVector2Array()
			shifted.resize(min_pts.size())
			for i in min_pts.size():
				shifted[i] = min_pts[i] + off
			c.draw_multiline(shifted, Color(1.0, 1.0, 1.0, 0.048 * alpha_scale), 1.0)
		if not maj_pts.is_empty():
			var shifted2 := PackedVector2Array()
			shifted2.resize(maj_pts.size())
			for i in maj_pts.size():
				shifted2[i] = maj_pts[i] + off
			c.draw_multiline(shifted2, Color(1.0, 1.0, 1.0, 0.095 * alpha_scale), 1.3)

# 终末地工业结构块（0 发光纯中性暗炭 + 1px 结构细线 + 单右下微切角 + 左迹线色标）
static func chamfer_box(c:CanvasItem, r:Rect2, fill:Color, border:=Color.TRANSPARENT, cut:=10.0, width:=1.2, accent_col:=Color.TRANSPARENT) -> void:
	var k := clampf(cut * 0.45, 0.0, minf(r.size.x, r.size.y) * 0.22) if cut >= 6.0 else 0.0
	if k >= 2.0:
		var pts := _single_cut_poly(r, k)
		c.draw_colored_polygon(pts, fill)
		if border.a > 0.001:
			var loop := pts.duplicate()
			loop.append(pts[0])
			c.draw_polyline(loop, border, width, true)
	else:
		c.draw_rect(r, fill)
		if border.a > 0.001:
			c.draw_rect(r, border, false, width)
	# 左侧 3px 结构色标条
	if accent_col.a > 0.001:
		c.draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), accent_col)
	# 大面板顶部短页签头（终末地看板特征）
	if r.size.x >= 160.0 and r.size.y >= 64.0 and accent_col.a > 0.001:
		c.draw_rect(Rect2(r.position.x, r.position.y, minf(72.0, r.size.x * 0.28), 2.4), accent_col)

# 终末地暗房护眼结构阅读卡（纯中性深炭 + 1px 细线 + 齐平内嵌微斜纹顶栏 + 顶页签短线）
static func porcelain_card(c:CanvasItem, r:Rect2, accent:=EF_YELLOW, header_h:=0.0, bg:=SURFACE_ELEV) -> void:
	c.draw_rect(r, bg)
	if header_h > 0.0 and header_h < r.size.y:
		var head_r := Rect2(r.position.x, r.position.y, r.size.x, header_h)
		c.draw_rect(head_r, SURFACE_HEAD)
		stripe_band(c, head_r, Color(1.0, 1.0, 1.0, 0.055), 8.0)
		c.draw_line(Vector2(r.position.x, r.position.y + header_h), Vector2(r.end.x, r.position.y + header_h), BORDER_STRONG, 1.0)
	c.draw_rect(r, Color(1.0, 1.0, 1.0, 0.13), false, 1.0)
	if accent.a > 0.001:
		var tw := minf(r.size.x, 86.0 if header_h <= 0.0 else r.size.x)
		c.draw_rect(Rect2(r.position.x, r.position.y, tw, 2.2), accent)

# 几何菱形微标（◇ / ◆）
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

# 精密十字坐标锚点 (+)
static func crosshair_mark(c:CanvasItem, p:Vector2, arm:=4.0, col:=Color(1.0, 1.0, 1.0, 0.28)) -> void:
	c.draw_line(p - Vector2(arm, 0.0), p + Vector2(arm, 0.0), col, 1.0)
	c.draw_line(p - Vector2(0.0, arm), p + Vector2(0.0, arm), col, 1.0)

# 兼容接口保留（终末地反例已去除伪装饰条形码）
static func barcode_strip(_c:CanvasItem, _r:Rect2, _col:=Color("F1F4F8", 0.36)) -> void:
	pass

# 终末地暖黄主按钮（常态暖黄 + 内嵌微斜纹 + 黑字；悬停提亮至暖亮黄 + 左竖条变形右三角 ▸，彻底根除反白！）
static func solid_cta(c:CanvasItem, r:Rect2, hovered:bool, primary_col:=EF_YELLOW) -> void:
	ef_button(c, r, hovered, false, "primary", primary_col, 7.0)

# 分段式工业战术进度条（中性深炭底槽 + 锐利分段）
static func segmented_bar(c:CanvasItem, r:Rect2, ratio:float, col:Color, bg:=Color("242426"), segs:=8, threshold:=-1.0, pulse_t:=0.0) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	c.draw_rect(r, bg)
	var gap := 2.0
	var sw := (r.size.x - gap * float(segs - 1)) / float(segs)
	for i in segs:
		var seg_r := Rect2(r.position.x + float(i) * (sw + gap), r.position.y, sw, r.size.y)
		var seg_min := float(i) / float(segs)
		var seg_max := float(i + 1) / float(segs)
		if clamped >= seg_max - 0.001:
			var boost := 0.10 * absf(sin(pulse_t * 6.0 - float(i) * 0.5)) if pulse_t > 0.0 else 0.0
			c.draw_rect(seg_r, col.lightened(boost))
		elif clamped > seg_min:
			var frac := (clamped - seg_min) / (seg_max - seg_min)
			c.draw_rect(Rect2(seg_r.position, Vector2(seg_r.size.x * frac, seg_r.size.y)), col)
	if threshold > 0.0 and threshold < 1.0:
		var tx := r.position.x + r.size.x * threshold
		c.draw_line(Vector2(tx, r.position.y - 1.5), Vector2(tx, r.end.y + 1.5), EF_YELLOW if clamped >= threshold - 0.001 else Color("58585C"), 1.5)

static func diagonal_bg(c:CanvasItem, r:Rect2, spacing:=18.0, col:=Color(1, 1, 1, 0.035)) -> void:
	stripe_band(c, r, col, spacing)

static func keycap(c:CanvasItem, font:Font, p:Vector2, key:String, desc:String, accent:=EF_YELLOW, sz:=14) -> float:
	var kw := maxf(24.0, font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, sz - 1).x + 12.0)
	var box := Rect2(p.x, p.y - 16, kw, 22)
	rounded_box(c, box, Color("212121"), Color(1.0, 1.0, 1.0, 0.22), 2, 1.0, false)
	c.draw_string(font, Vector2(box.position.x, p.y), key, HORIZONTAL_ALIGNMENT_CENTER, kw, sz - 1, accent)
	var dw := font.get_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	c.draw_string(font, Vector2(box.end.x + 6, p.y), desc, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, DIM)
	return kw + 6.0 + dw + 18.0

# 终末地唯一焦点四角瞄准括号 [ ]（仅用于当前唯一选定/聚焦目标）
static func brackets(c:CanvasItem, r:Rect2, col:Color, side:=10.0, width:=1.8) -> void:
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			var tip := r.get_center() + r.size * Vector2(dx, dy) * 0.5
			c.draw_polyline(PackedVector2Array([tip - Vector2(dx * side, 0), tip, tip - Vector2(0, dy * side)]), col, width, true)

static func grid(c:CanvasItem, r:Rect2, space:=32.0) -> void:
	c.draw_rect(r, FIELD)
	var mid := r.get_center().round()
	# 极淡中性地形等高线（替代密集格纸，给弹幕与角色更高对比与留白呼吸感）
	if r.size.x >= 260.0 and r.size.y >= 120.0:
		contours(c, r, 2026 + roundi(r.size.x) % 31, 0.82, true)
	var major_pts := PackedVector2Array()
	var tick_pts := PackedVector2Array()
	var cross_pts := PackedVector2Array()
	var step := maxf(space * 2.0, 56.0)
	var nx := int(r.size.x / 2.0 / step)
	var ny := int(r.size.y / 2.0 / step)
	for i in range(-nx, nx + 1):
		var x := mid.x + step * float(i)
		var major := (i % 2 == 0)
		if major:
			major_pts.append(Vector2(x, r.position.y)); major_pts.append(Vector2(x, r.end.y))
		var tl := 6.0 if major else 3.0
		tick_pts.append(Vector2(x, r.position.y)); tick_pts.append(Vector2(x, r.position.y + tl))
		tick_pts.append(Vector2(x, r.end.y)); tick_pts.append(Vector2(x, r.end.y - tl))
		for j in range(-ny, ny + 1):
			var y := mid.y + step * float(j)
			var cr := 2.6 if (major and j % 2 == 0) else 1.5
			cross_pts.append(Vector2(x - cr, y)); cross_pts.append(Vector2(x + cr, y))
			cross_pts.append(Vector2(x, y - cr)); cross_pts.append(Vector2(x, y + cr))
	for j in range(-ny, ny + 1):
		var y := mid.y + step * float(j)
		var ymajor := (j % 2 == 0)
		if ymajor:
			major_pts.append(Vector2(r.position.x, y)); major_pts.append(Vector2(r.end.x, y))
		var tl2 := 6.0 if ymajor else 3.0
		tick_pts.append(Vector2(r.position.x, y)); tick_pts.append(Vector2(r.position.x + tl2, y))
		tick_pts.append(Vector2(r.end.x, y)); tick_pts.append(Vector2(r.end.x - tl2, y))
	if not major_pts.is_empty():
		c.draw_multiline(major_pts, Color(1.0, 1.0, 1.0, 0.042), 1.0)
	if not cross_pts.is_empty():
		c.draw_multiline(cross_pts, Color(1.0, 1.0, 1.0, 0.14), 1.0)
	if not tick_pts.is_empty():
		c.draw_multiline(tick_pts, Color(1.0, 1.0, 1.0, 0.22), 1.0)
	c.draw_line(Vector2(r.position.x + 12, mid.y), Vector2(r.end.x - 12, mid.y), Color(EF_YELLOW, 0.06), 1.0)
	c.draw_rect(r, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	brackets(c, r, Color(EF_YELLOW, 0.72), 11.0, 1.6)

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
		var vis: Dictionary = path.get("visual", {})
		var has_vis := not vis.is_empty()
		var pal: Dictionary = VISUAL_PALETTES.get(String(vis.get("palette", "ice")), VISUAL_PALETTES.ice) if has_vis else {}
		var col := MINT
		if tone != "" and Fusion.COLORS.has(tone):
			col = Color("E66BFF") if (tone == "purple" and is_super) else Fusion.COLORS[tone]
		elif has_vis:
			col = pal.main
		elif is_star and path.depth == 0:
			col = GOLD
		elif path.depth > 0:
			col = BLUE if path.hue < 0 else (IRIS if path.hue > 0 else CYAN)
		# 平滑限幅 scale 波动，避免转圈擦到墙角/合束临界时整束粗细大幅闪烁跳变
		var eff_scale: float = clampf(sqrt(float(path.scale)), 0.72, 1.24)
		var vis_width_mult: float = lerpf(0.84, 1.28, clampf((float(vis.get("scale", 1.0)) - 0.75) / 0.80, 0.0, 1.0)) if has_vis else 1.0
		var w := clampf(width * eff_scale * vis_width_mult * pow(0.88, path.depth) * minf(zoom, 1.05) * (1.14 if is_super else 1.0), 1.4, 16.5 if is_super else 15.0) * (0.45 + 0.55 * alpha)
		var core_col: Color = Color("FFF8FF" if is_super else "F6FFFF", alpha)
		if has_vis and tone == "":
			core_col = Color(pal.core, alpha)
		# 自适应渲染 LOD：低/中密采用统一均匀等宽三角光带，高密多分支保留完整外晕合批
		if not dense:
			if is_super and tone == "purple":
				_draw_beam_ribbon(c, pts, Color(GOLD, 0.14 * alpha), w * 3.8)
			_draw_beam_ribbon(c, pts, Color(col, 0.06 * alpha), w * 3.6)
			_draw_beam_ribbon(c, pts, Color(col, 0.17 * alpha), w * 2.15)
			_draw_beam_ribbon(c, pts, Color(col, 0.90 * alpha), w)
			_draw_beam_ribbon(c, pts, core_col, maxf(1.3, w * (0.42 if is_super else 0.38)))
		elif not very_dense:
			if is_super and tone == "purple":
				_draw_beam_ribbon(c, pts, Color(GOLD, 0.16 * alpha), w * 2.5)
			_draw_beam_ribbon(c, pts, Color(col, 0.18 * alpha), w * 2.15)
			_draw_beam_ribbon(c, pts, Color(col, 0.90 * alpha), w)
			_draw_beam_ribbon(c, pts, core_col, maxf(1.2, w * 0.38))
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
				batch_core[w_key] = {"col": core_col, "w": cw, "pts": PackedVector2Array()}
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
			var tfx: String = String(vis.get("trail_fx", "none")) if has_vis else "none"
			var vshape: String = String(vis.get("shape", "")) if has_vis else ""
			var rim_col: Color = pal.rim if (has_vis and tone == "") else Color(1, 1, 1, 1)
			if tfx == "ribbon" and not dense:
				var rib_a := PackedVector2Array()
				var rib_b := PackedVector2Array()
				var acc := 0.0
				for j in range(1, pts.size()):
					var seg_v := pts[j] - pts[j - 1]
					var seg_len := seg_v.length()
					if seg_len < 1.0:
						continue
					var nrm := (seg_v / seg_len).orthogonal()
					var steps := maxi(2, mini(14, int(seg_len / 22.0)))
					for si in range(0 if j == 1 else 1, steps + 1):
						var frac := float(si) / float(steps)
						var cur_p := pts[j - 1].lerp(pts[j], frac)
						var wave := sin((acc + seg_len * frac) * 0.085 - t * 8.5) * maxf(3.8, w * 0.92)
						rib_a.append(cur_p + nrm * wave)
						rib_b.append(cur_p - nrm * wave)
					acc += seg_len
				if rib_a.size() >= 2:
					c.draw_polyline(rib_a, Color(rim_col, 0.48 * alpha), 1.5, true)
					c.draw_polyline(rib_b, Color(col, 0.36 * alpha), 1.2, true)
			var stride := 130.0 if dense else 84.0
			var travel := fposmod(t * 210.0 + path.hue * 29.0, stride)
			var dot_r := w * 0.52
			var glyph_idx := 0
			for j in range(1, pts.size()):
				var seg_v := pts[j] - pts[j - 1]
				var dist := seg_v.length()
				if dist < 0.01:
					continue
				var fwd := seg_v / dist
				var side := fwd.orthogonal()
				while travel < dist:
					var dot := pts[j - 1].lerp(pts[j], travel / dist)
					if dense:
						c.draw_rect(Rect2(dot - Vector2(dot_r, dot_r), Vector2(dot_r * 2.0, dot_r * 2.0)), Color(rim_col, 0.78 * alpha))
					elif tfx == "petals" or vshape in ["petal", "butterfly"]:
						var drift := side * sin(t * 4.2 + float(glyph_idx) * 1.9) * (w * 0.72 + 2.5)
						var gp := dot + drift
						var gsz := maxf(3.0, dot_r * 1.15)
						c.draw_colored_polygon(PackedVector2Array([gp + fwd * gsz, gp + side * (gsz * 0.58), gp - fwd * gsz, gp - side * (gsz * 0.58)]), Color(rim_col, 0.74 * alpha))
					elif tfx == "sparks":
						var drift := side * (1.0 if glyph_idx % 2 == 0 else -1.0) * (w * 0.55 + 1.5)
						c.draw_line(dot + drift - fwd * (dot_r * 1.8), dot + drift + fwd * (dot_r * 1.5), Color(rim_col, 0.80 * alpha), 1.6, true)
					elif tfx == "mist":
						var drift := side * sin(t * 3.0 + float(glyph_idx) * 2.3) * (w * 0.75)
						c.draw_circle(dot + drift, maxf(3.2, dot_r * 1.35), Color(rim_col, 0.28 * alpha))
						c.draw_circle(dot, dot_r * 0.65, Color(core_col, 0.72 * alpha))
					elif vshape in ["sword", "blade", "crescent", "trident"]:
						var csz := maxf(4.2, w * 0.78)
						c.draw_polyline(PackedVector2Array([dot - fwd * csz + side * csz, dot + fwd * (csz * 0.85), dot - fwd * csz - side * csz]), Color(rim_col, 0.78 * alpha), 1.6, true)
					else:
						c.draw_circle(dot, dot_r, Color(rim_col if has_vis else Color.WHITE, 0.8 * alpha))
					travel += stride
					glyph_idx += 1
				travel -= dist
		var nkind: String = path.get("node_kind", "")
		if path.get("fused", false) or nkind == "fused":
			fused_nodes.append([pts[-1], is_super])
		elif path.split or nkind == "split":
			joints.append([pts[-1], is_star, col])
		elif path.joint and nkind != "":
			mod_nodes.append([pts[-1], nkind, path.get("node_dir", Vector2.RIGHT), col])
		elif not path.joint:
			var edir := (pts[-1] - pts[-2]).normalized() if pts.size() >= 2 and pts[-1].distance_squared_to(pts[-2]) > 0.01 else Vector2.RIGHT
			ends.append([pts[-1], col, w, is_star, path.get("growing", false), vis, edir])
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
		var evis: Dictionary = end[5] if end.size() > 5 else {}
		var edir: Vector2 = end[6] if end.size() > 6 else Vector2.RIGHT
		glow(c, ep, ew * (1.25 if growing else 0.90), Color(ecol, ecol.a * alpha))
		if not evis.is_empty() and alpha > 0.14:
			var epal: Dictionary = VISUAL_PALETTES.get(String(evis.get("palette", "ice")), VISUAL_PALETTES.ice)
			var izoom := clampf((0.64 + ew * 0.042) * minf(zoom, 1.05), 0.62, 1.15)
			if not very_dense:
				var ring_r := maxf(8.0, ew * 1.45) * (0.94 + 0.06 * sin(t * 5.0))
				c.draw_arc(ep, ring_r, 0.0, TAU, 18, Color(epal.rim, 0.44 * alpha), 1.4, not dense)
			draw_custom_bullet(c, ep, edir, 7.0, evis, t, dense, Vector2.ZERO, [], true, izoom)
		elif estar:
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

static func draw_beam_emitter(c: CanvasItem, emit_p: Vector2, aim_dir: Vector2, beam_ratio: float, plan: Dictionary, elapsed: float) -> void:
	var Fusion = preload("res://scripts/fusion.gd")
	var vis: Dictionary = plan.get("visual", {})
	var tone: String = String(plan.get("tone", ""))
	var er: float = lerpf(4.8, 11.8, beam_ratio)
	var col: Color = CYAN
	var rim: Color = Color("F0FFFF")
	if tone != "" and Fusion.COLORS.has(tone):
		col = Fusion.COLORS[tone]
	elif not vis.is_empty():
		var pal: Dictionary = VISUAL_PALETTES.get(String(vis.get("palette", "ice")), VISUAL_PALETTES.ice)
		col = pal.main
		rim = pal.rim
		er *= lerpf(0.88, 1.22, clampf((float(vis.get("scale", 1.0)) - 0.75) / 0.80, 0.0, 1.0))
	glow(c, emit_p, er * 1.45, col)
	c.draw_arc(emit_p, er, elapsed * 5.0, elapsed * 5.0 + PI * 1.4, 20, Color(rim, 0.86), 1.6, true)
	c.draw_circle(emit_p, er * 0.40, Color.WHITE)
	if vis.is_empty():
		return
	var acc := String(vis.get("accent", "none"))
	var fwd := aim_dir.normalized() if aim_dir.length_squared() > 0.01 else Vector2.RIGHT
	var side := fwd.orthogonal()
	match acc:
		"halo":
			c.draw_arc(emit_p, er * 1.48, -elapsed * 3.8, -elapsed * 3.8 + PI * 1.45, 22, Color(rim, 0.72), 1.5, true)
		"core_star":
			c.draw_colored_polygon(fast_star_points(emit_p, er * 1.22, elapsed * 2.6), Color(rim, 0.82))
			c.draw_circle(emit_p, er * 0.36, Color.WHITE)
		"twin_wings":
			for sgn in [-1.0, 1.0]:
				var wpts := PackedVector2Array([
					emit_p + fwd * (er * 0.3) + side * (sgn * er * 0.5),
					emit_p - fwd * (er * 0.7) + side * (sgn * er * 1.65),
					emit_p - fwd * (er * 1.2) + side * (sgn * er * 0.95)
				])
				c.draw_polyline(wpts, Color(rim, 0.78), 1.8, true)
		"crossguard", "aura_arc":
			var ang := fwd.angle()
			c.draw_arc(emit_p + fwd * (er * 0.35), er * 1.25, ang - 1.1, ang + 1.1, 14, Color(rim, 0.80), 1.9, true)

static func draw_events(c: CanvasItem, events, elapsed: float) -> void:
	for fz in events.fading_zones:
		var ratio := clampf(float(fz.fade_life) / maxf(0.01, float(fz.fade_max)), 0.0, 1.0)
		element_zone(c, fz.p, fz.radius, ratio * 0.33, elapsed, fz.element, int(fz.get("stacks", 1)), 0.0, ratio)
	for z in events.zones:
		var born := clampf(float(z.get("born_t", 0.20)) / 0.16, 0.0, 1.0)
		element_zone(c, z.p, z.radius, z.life / maxf(0.01, z.max_life), elapsed, z.element, int(z.get("stacks", 1)), float(z.get("merge_flash", 0.0)), born)
	for turret in events.turrets:
		var p: Vector2 = turret.p + Vector2(0, -10 + sin(elapsed * 6.0) * 3.0)
		var tvis: Dictionary = turret.get("visual", {})
		var tcol: Color = visual_color(tvis, CYAN) if not tvis.is_empty() else CYAN
		glow(c, p, 14.0, tcol)
		c.draw_line(turret.p, p, Color(tcol, 0.5), 1.5)
		c.draw_circle(p, 8.5, Color(tcol, 0.22).blend(Color("122C48", 0.92)))
		c.draw_arc(p, 10.5, elapsed * 4.0, elapsed * 4.0 + TAU * 0.78, 16, tcol, 2.0, true)
		if not tvis.is_empty():
			draw_custom_bullet(c, p, Vector2.from_angle(sin(elapsed * 2.2) * 0.22), float(turret.get("damage", 16.0)), tvis, elapsed, true, Vector2.ZERO, [], false, 0.70)
		else:
			c.draw_line(p + Vector2(-12,0), p + Vector2(12,0), MINT, 3.0)
			c.draw_circle(p, 3.6 if turret.wait > 0.3 else 2.0, Color.WHITE)

static func status_particles(c: CanvasItem, p: Vector2, r: float, states: Dictionary, t: float) -> void:
	for kind in states:
		var col: Color = STATUS_COLORS[kind]
		for k in 5:
			var phase := fposmod(t * 1.65 + k * 0.4, 1.0)
			var dot := p + Vector2.from_angle(k * TAU / 5 + t) * (r + 5) - Vector2(0, phase * 12)
			c.draw_circle(dot, 2.6 - phase, Color(col, 1.0 - phase * 0.65))

static func element_zone(c: CanvasItem, p: Vector2, r: float, life_ratio: float, elapsed: float, element: String, stacks := 1, merge_flash := 0.0, fade_mult := 1.0) -> void:
	if fade_mult <= 0.01:
		return
	if element == "ice":
		_ice_crystal(c, p, r, life_ratio, elapsed, fade_mult)
		return
	if element == "void":
		_void_singularity(c, p, r, life_ratio, elapsed, stacks, merge_flash, fade_mult)
		return
	var col: Color = ELEMENT_COLORS[element]
	var alpha := clampf(life_ratio * 3.0, 0.0, 1.0) * fade_mult
	var time := elapsed + p.x * 0.03
	c.draw_circle(p, r, Color(col, alpha * 0.14))
	c.draw_arc(p, r, 0, TAU, 32, Color(col, alpha * 0.46), 1.4, true)
	for k in 8:
		var phase := fposmod(time * 1.4 + k * 0.37, 1.0)
		var axis := Vector2.from_angle(k * TAU / 8 + time * 0.5)
		var q := p + axis * r * (0.44 + 0.28 * sin(k * 3.7 + time))
		match element:
			"fire":
				c.draw_line(q, q - Vector2(3, 14) * phase, Color(col, alpha * (1.0 - phase) * 0.85), 2.6)
				c.draw_circle(q - Vector2(3, 14) * phase, 1.4, Color(GOLD, alpha * 0.85))
			"poison":
				c.draw_arc(q, 2.0 + 5.0 * phase, 0.0, TAU, 12, Color(col, alpha * (1.0 - phase) * 0.85), 1.4)
			"volt":
				var bend := axis.orthogonal() * r * sin(time * 8.5 + k * 1.7) * 0.18
				c.draw_polyline(PackedVector2Array([p + axis * r * 0.2, p + axis * r * 0.55 + bend,
					p + axis * r * 0.58 - bend, p + axis * r * 0.9]), Color(col, alpha * (0.30 + phase * 0.34)), 1.4, true)

static func _void_singularity(c: CanvasItem, p: Vector2, r: float, life_ratio: float, elapsed: float, stacks := 1, merge_flash := 0.0, fade_mult := 1.0) -> void:
	var alpha := clampf(life_ratio * 3.2, 0.0, 1.0) * fade_mult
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

static func _ice_crystal(c: CanvasItem, p: Vector2, r: float, life_ratio: float, elapsed: float, fade_mult := 1.0) -> void:
	var fade := clampf(life_ratio * 3.0, 0.0, 1.0) * fade_mult
	if fade <= 0.01:
		return
	var ice := Color("76D4F2")
	var facet := Color("BBEFFF")
	var hex := PackedVector2Array()
	var rays := PackedVector2Array()
	var breath := 0.88 + 0.12 * sin(elapsed * 1.2 + p.x * 0.04 + p.y * 0.06)
	c.draw_circle(p, r * 1.04, Color(ice, 0.04 * fade))
	c.draw_arc(p, r * 0.90, 0.0, TAU, 24, Color(ice, 0.07 * fade), 4.0)
	for i in 6:
		var axis := Vector2.from_angle(i * TAU / 6.0 + PI / 6.0)
		hex.append(p + axis * r * 0.93)
		rays.append(p)
		rays.append(p + axis * r * 0.62)
		for sign_i in [-1, 1]:
			rays.append(p + axis * r * 0.32)
			rays.append(p + axis.rotated(sign_i * 0.31) * r * 0.46)
		c.draw_circle(p + axis * r * 0.88, 1.15, Color(facet, 0.28 * fade * breath))
	c.draw_colored_polygon(hex, Color(ice, 0.09 * fade))
	hex.append(hex[0])
	c.draw_polyline(hex, Color(ice, 0.36 * fade * breath), 1.15, true)
	c.draw_multiline(rays, Color(facet, 0.24 * fade), 1.0)

static func burn_zone(c: CanvasItem, center: Vector2, radius: float, life_ratio: float, phase: float, t: float, ember_count := 5, merge_stacks := 1, merge_flash := 0.0) -> void:
	var fade: float = clampf(life_ratio * 3.2, 0.0, 1.0)
	if fade <= 0.01 or radius <= 1.0:
		return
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
		var sway := sin(t * 8.5 + float(fi) * 1.7) * 2.8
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
			c.draw_colored_polygon(fast_star_points(sp_p, 4.6, t * 3.0), Color("FFF6D8" if stacks < 4 else "F6C8FF", 0.95 * fade))
	# 4) 区域内升腾的星焰火星（保留「星环」视觉基因）
	var n_em := clampi(ember_count, 3, 4 if stacks >= 3 else 3)
	for k in n_em:
		var ang := phase * 0.60 + TAU * float(k) / float(n_em)
		var ring_r := r_draw * (0.30 + 0.40 * absf(sin(t * 3.2 + float(k) * 1.37)))
		var lift := -fposmod(t * 34.0 + float(k) * 13.0, 18.0)
		var ep := center + Vector2.from_angle(ang) * ring_r + Vector2(sin(t * 8.0 + float(k)) * 3.0, lift)
		var esz := (5.2 + float(stacks - 1) * 0.7) + 1.8 * sin(t * 9.0 + float(k))
		c.draw_colored_polygon(fast_star_points(ep, esz, t * 4.5 + float(k)), Color(inner_col, 0.94 * fade))
		c.draw_rect(Rect2(ep - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), Color("FFF8E3", 0.95 * fade))
	# 5) 中心炽烈星焰核心（随层数放大并转白金星核）
	var core_sz := (8.2 + float(stacks - 1) * 2.0) * pulse
	c.draw_colored_polygon(fast_star_points(center, core_sz, -t * 2.8), Color(outer_col if stacks >= 4 else Color("FF7A2E"), 0.90 * fade))
	c.draw_colored_polygon(fast_star_points(center, core_sz * 0.58, t * 3.8), Color("FFF8DF", 0.96 * fade))

# 近距感知牵引视觉（实弹）：飞入敌人/道具感知圈时点亮青色磁力锁环与柔光引力弧丝，越近吸力越强！
static func homing_pulls(c: CanvasItem, shots: Array, area: Rect2, t: float) -> void:
	if shots.is_empty():
		return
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
		var col: Color = _Fusion.COLORS.get(String(b.get("tone", "")), GOLD if is_t3 else CYAN)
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
		var col: Color = _Fusion.COLORS.get(tone, GOLD if is_t3_b else CYAN)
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

# 10 组与敌弹暗黑绯红严格隔离的自定义弹幕审美色板（0W 免费视觉原语）
const VISUAL_PALETTES := {
	"sakura": {"main": Color("FF9EC8"), "rim": Color("FFD8EA"), "core": Color("FFF8FC")},
	"jade": {"main": Color("4FEAC8"), "rim": Color("A6FFF0"), "core": Color("F2FFFC")},
	"ice": {"main": Color("6CE4FF"), "rim": Color("C6F7FF"), "core": Color("F4FDFF")},
	"gold": {"main": Color("E8D422"), "rim": Color("FFF08C"), "core": Color("FFFCEB")},
	"amethyst": {"main": Color("C288FF"), "rim": Color("E6C8FF"), "core": Color("FBF5FF")},
	"mint": {"main": Color("64F2A8"), "rim": Color("BEFFE0"), "core": Color("F4FFF9")},
	"ink": {"main": Color("8FA6BC"), "rim": Color("E2EEF8"), "core": Color("FFFFFF")},
	"solar": {"main": Color("FFA84D"), "rim": Color("FFDCA0"), "core": Color("FFF8EC")},
	"azure": {"main": Color("5EA8FF"), "rim": Color("BCDBFF"), "core": Color("F2F8FF")},
	"pearl": {"main": Color("DFE8F2"), "rim": Color("FFFFFF"), "core": Color("FFFFFF")}
}

static var _CUSTOM_SWORD := PackedVector2Array([
	Vector2(15.5, 0.0), Vector2(4.0, -3.2), Vector2(-9.5, -2.4),
	Vector2(-12.5, 0.0), Vector2(-9.5, 2.4), Vector2(4.0, 3.2)
])
static var _CUSTOM_SWORD_RIM := PackedVector2Array([
	Vector2(15.5, 0.0), Vector2(4.0, -3.2), Vector2(-9.5, -2.4),
	Vector2(-12.5, 0.0), Vector2(-9.5, 2.4), Vector2(4.0, 3.2), Vector2(15.5, 0.0)
])
static var _CUSTOM_CRESCENT := PackedVector2Array([
	Vector2(8.5, 0.0), Vector2(4.5, -7.5), Vector2(-3.5, -12.5),
	Vector2(1.5, -5.5), Vector2(2.8, 0.0), Vector2(1.5, 5.5),
	Vector2(-3.5, 12.5), Vector2(4.5, 7.5)
])
static var _CUSTOM_BLADE := PackedVector2Array([Vector2(13.0, 0.0), Vector2(0.0, -4.4), Vector2(-10.5, 0.0), Vector2(0.0, 4.4)])
static var _CUSTOM_CRYSTAL := PackedVector2Array([
	Vector2(11.0, 0.0), Vector2(3.5, -6.2), Vector2(-6.5, -4.8),
	Vector2(-10.5, 0.0), Vector2(-6.5, 4.8), Vector2(3.5, 6.2)
])
static var _CUSTOM_CRYSTAL_RIM := PackedVector2Array([
	Vector2(11.0, 0.0), Vector2(3.5, -6.2), Vector2(-6.5, -4.8),
	Vector2(-10.5, 0.0), Vector2(-6.5, 4.8), Vector2(3.5, 6.2), Vector2(11.0, 0.0)
])
static var _CUSTOM_SHURIKEN := PackedVector2Array([
	Vector2(10.5, 0.0), Vector2(2.404, 2.404), Vector2(0.0, 10.5), Vector2(-2.404, 2.404),
	Vector2(-10.5, 0.0), Vector2(-2.404, -2.404), Vector2(0.0, -10.5), Vector2(2.404, -2.404)
])
static var _CUSTOM_BUTTERFLY_TOP: Array = [
	PackedVector2Array([Vector2(1.0, 0.0), Vector2(7.5, 9.5), Vector2(-1.5, 10.5), Vector2(-2.5, 2.5)]),
	PackedVector2Array([Vector2(1.0, 0.0), Vector2(7.5, -9.5), Vector2(-1.5, -10.5), Vector2(-2.5, -2.5)])
]
static var _CUSTOM_BUTTERFLY_BOT: Array = [
	PackedVector2Array([Vector2(-1.0, 0.0), Vector2(-3.5, 6.8), Vector2(-9.5, 4.2), Vector2(-4.5, 0.0)]),
	PackedVector2Array([Vector2(-1.0, 0.0), Vector2(-3.5, -6.8), Vector2(-9.5, -4.2), Vector2(-4.5, 0.0)])
]
static var _CUSTOM_NOTE_FLAG := PackedVector2Array([Vector2(0.0, -9.5), Vector2(8.5, -6.5), Vector2(6.5, -2.0)])
static var _CUSTOM_TRIDENT_TIP := PackedVector2Array([Vector2(14.5, 0.0), Vector2(8.5, -2.6), Vector2(8.5, 2.6)])
static var _CUSTOM_TRIDENT_PRONGS: Array = [
	PackedVector2Array([Vector2(1.5, 0.0), Vector2(4.0, -6.2), Vector2(10.5, -5.2)]),
	PackedVector2Array([Vector2(1.5, 0.0), Vector2(4.0, 6.2), Vector2(10.5, 5.2)])
]
static var _CUSTOM_TWIN_WINGS: Array = [
	PackedVector2Array([Vector2(-2.0, -2.5), Vector2(-8.0, -9.5), Vector2(-12.5, -5.0)]),
	PackedVector2Array([Vector2(-2.0, 2.5), Vector2(-8.0, 9.5), Vector2(-12.5, 5.0)])
]
static var _CUSTOM_PETALS: Array = []
static var _CUSTOM_PETAL_RIMS: Array = []

static func _ensure_custom_petals() -> void:
	if not _CUSTOM_PETALS.is_empty():
		return
	for pi in 5:
		var a := float(pi) * TAU / 5.0
		var dir_p := Vector2.from_angle(a)
		var side_p := dir_p.orthogonal()
		var pet := PackedVector2Array([
			dir_p * 1.6,
			dir_p * 6.2 + side_p * 3.6,
			dir_p * 10.2 + side_p * 1.8,
			dir_p * 8.6,
			dir_p * 10.2 - side_p * 1.8,
			dir_p * 6.2 - side_p * 3.6
		])
		var rim_p := pet.duplicate()
		rim_p.append(pet[0])
		_CUSTOM_PETALS.append(pet)
		_CUSTOM_PETAL_RIMS.append(rim_p)

# 图元坐标以弹体中心为原点，朝向 +X。缓存只按画材和几何区分，缩放和旋转交给画布。
const PRIM_PX := 2.067
const PRIM_CENTER := Vector2(31.5, 31.5)
const PRIM_OUTLINE := Color("12151C", 0.92)
static var _custom_prim_tex_cache: Dictionary = {}

static func _polygon_sdf(p: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	var winding := 0
	var a := pts[-1]
	for b in pts:
		var edge := b - a
		var d := p - a
		var t := clampf(d.dot(edge) / maxf(edge.length_squared(), 0.000001), 0.0, 1.0)
		best = minf(best, (d - edge * t).length_squared())
		if a.y <= p.y and b.y > p.y and edge.cross(d) > 0.0:
			winding += 1
		elif a.y > p.y and b.y <= p.y and edge.cross(d) < 0.0:
			winding -= 1
		a = b
	return sqrt(best) * (-1.0 if winding != 0 else 1.0)

# 只遍历图元包围盒。累积并集距离与有序面色，最后在并集描边上合成，内部交界不出黑边。
static func _raster_primitive(part: Dictionary, paint: Color, distances: PackedFloat32Array, fills: PackedColorArray) -> void:
	var pts := PackedVector2Array()
	var center := Vector2(part.get("x", 0), part.get("y", 0))
	var rot := float(part.get("rot", 0.0))
	var axis := Vector2.from_angle(rot)
	var half_size := Vector2(part.get("w", part.get("len", 0)), part.get("h", 0)) * 0.5
	var radius := float(part.get("r", 0))
	var extent := axis.abs() * half_size.x + axis.orthogonal().abs() * half_size.y + Vector2.ONE * radius
	var bounds := Rect2(center - extent, extent * 2.0)
	var kind: String = part.kind
	if kind == "poly":
		for pair in part.pts:
			var point := Vector2(pair[0], pair[1])
			bounds = Rect2(point, Vector2.ZERO) if pts.is_empty() else bounds.expand(point)
			pts.append(point)
	var start := (bounds.position * PRIM_PX + PRIM_CENTER - Vector2.ONE * 2.1).floor()
	var end := (bounds.end * PRIM_PX + PRIM_CENTER + Vector2.ONE * 2.1).ceil()
	for y in range(maxi(0, int(start.y)), mini(64, int(end.y) + 1)):
		for x in range(maxi(0, int(start.x)), mini(64, int(end.x) + 1)):
			var p := (Vector2(x, y) - PRIM_CENTER) / PRIM_PX
			var d := p - center
			var sdf: float
			match kind:
				"circle":
					sdf = d.length() - radius
				"rect":
					var q := Vector2(axis.dot(d), axis.cross(d)).abs() - half_size
					sdf = q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0)
				"capsule":
					sdf = (d - axis * clampf(axis.dot(d), -half_size.x, half_size.x)).length() - radius
				_:
					sdf = _polygon_sdf(p, pts)
			sdf *= PRIM_PX
			var idx := y * 64 + x
			distances[idx] = minf(distances[idx], sdf)
			if sdf < 0.5:
				var bevel := 0.22 * smoothstep(-2.0, -0.25, sdf)
				var fill := paint.lightened(bevel)
				fill.a = 1.0 - smoothstep(-0.5, 0.5, sdf)
				fills[idx] = fills[idx].blend(fill)

static func _bake_visual_image(vis: Dictionary) -> Image:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var pal: Dictionary = VISUAL_PALETTES.get(vis.get("palette", "ice"), VISUAL_PALETTES.ice)
	var distances := PackedFloat32Array()
	distances.resize(4096)
	distances.fill(INF)
	var fills := PackedColorArray()
	fills.resize(4096)
	fills.fill(Color.TRANSPARENT)
	for part in vis.get("primitives", []):
		var paint: Color = pal.get(part.tone, Color(pal.main).darkened(0.58))
		_raster_primitive(part, paint, distances, fills)
		if part.get("mirror_y", false):
			var mirror: Dictionary = part.duplicate(true)
			if part.kind == "poly":
				for pt in mirror.pts:
					pt[1] = -pt[1]
			else:
				mirror.y = -part.y
				if part.has("rot"):
					mirror.rot = -part.rot
			_raster_primitive(mirror, paint, distances, fills)
	for i in 4096:
		if distances[i] >= 2.1:
			continue
		var shell := PRIM_OUTLINE
		shell.a *= 1.0 - smoothstep(1.1, 2.1, distances[i])
		img.set_pixel(i % 64, i >> 6, shell.blend(fills[i]))
	return img

static func get_custom_visual_texture(vis: Dictionary) -> ImageTexture:
	var prims: Variant = vis.get("primitives", [])
	var pal_name := String(vis.get("palette", "ice"))
	var key := pal_name + "|" + JSON.stringify(prims)
	var cached: ImageTexture = _custom_prim_tex_cache.get(key)
	if cached != null:
		return cached
	if _Pattern.validate_primitives(prims) != "":
		return null
	var tex := ImageTexture.create_from_image(_bake_visual_image(vis))
	if _custom_prim_tex_cache.size() >= 64:
		_custom_prim_tex_cache.erase(_custom_prim_tex_cache.keys()[0])
	_custom_prim_tex_cache[key] = tex
	return tex

# 旧调用方仍可传完整外观数组，实弹只绘当前阶段。
static func draw_custom_bullet_layers(c: CanvasItem, p: Vector2, v: Vector2, damage: float, visuals: Array,
		elapsed: float, dense := false, base_offset := Vector2.ZERO, trail: Array = []) -> void:
	if not visuals.is_empty():
		draw_custom_bullet(c, p, v, damage, visuals[0], elapsed, dense, base_offset, trail)

static func draw_stage_preview(c: CanvasItem, rect: Rect2, visuals: Array, elapsed: float, font: Font, laser_mode := false) -> void:
	c.draw_rect(rect, FIELD)
	var grid_col := Color(Color.WHITE, 0.06)
	for x in range(0, int(rect.size.x), 16):
		var start := rect.position + Vector2(x, 0)
		c.draw_line(start, start + Vector2(0, rect.size.y), grid_col)
	for y in range(0, int(rect.size.y), 16):
		var start := rect.position + Vector2(0, y)
		c.draw_line(start, start + Vector2(rect.size.x, 0), grid_col)
	c.draw_rect(rect.grow(-0.5), Color(Color.WHITE, 0.15), false, 1.0)
	var dual := visuals.size() >= 2
	var center := rect.get_center()
	if dual:
		center.y -= 10.0
		c.draw_line(center - Vector2(9, 0), center + Vector2(6, 0), EF_YELLOW, 1.5)
		c.draw_colored_polygon(PackedVector2Array([center + Vector2(10, 0), center + Vector2(3, -4), center + Vector2(3, 4)]), EF_YELLOW)
	for i in (2 if dual else 1):
		var p := center
		if dual:
			p.x += rect.size.x * (-0.26 if i == 0 else 0.26)
			var stage_lbl := ("主束" if laser_mode else "主弹") if i == 0 else ("分叉/环爆" if laser_mode else "分裂/环爆")
			c.draw_string(font, Vector2(p.x - 42, rect.end.y - 7), stage_lbl, HORIZONTAL_ALIGNMENT_CENTER, 84, 13, TEXT)
		p.y += 1.8 * sin(elapsed * 3.0)
		if laser_mode:
			var bcol := MINT if visuals.is_empty() else (GOLD if visuals[i].get("shape") == "star" else visual_color(visuals[i], MINT))
			var b0 := Vector2(p.x - (34.0 if dual else 66.0), p.y)
			var b1 := p
			c.draw_line(b0, b1, Color(bcol, 0.22), 11.0, true)
			c.draw_line(b0, b1, Color(bcol, 0.90), 4.8, true)
			c.draw_line(b0, b1, Color.WHITE, 1.8, true)
		if visuals.is_empty():
			glow(c, p, 16.0, MINT)
			c.draw_circle(p, 8.0, MINT)
			c.draw_circle(p, 5.0, Color.WHITE)
		elif visuals[i].get("shape") == "star":
			glow(c, p, 16.0, GOLD)
			c.draw_colored_polygon(fast_star_points(p, 16.0, elapsed * 2.0), GOLD)
		else:
			var trail := [] if laser_mode else [p - Vector2(33, 0), p - Vector2(26, 0), p - Vector2(20, 0)]
			draw_custom_bullet(c, p, Vector2.RIGHT, 6.0, visuals[i], elapsed, false, Vector2.ZERO, trail, laser_mode, (1.35 if dual else 1.70) if laser_mode else (1.52 if dual else 1.95))
	if laser_mode and not dual:
		c.draw_string(font, Vector2(rect.position.x + 8, rect.end.y - 7), "激光语义预览", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, CYAN)

static func visual_color(vis: Dictionary, fallback := MINT) -> Color:
	var pk := String(vis.get("palette", ""))
	if VISUAL_PALETTES.has(pk):
		return VISUAL_PALETTES[pk].main
	return fallback

# 可组合矢量弹幕渲染器（樱花瓣/飞剑/月牙剑气/利刃/棱晶/光环/蝶翼/音符/手里剑/三叉戟 + 叠饰 + 轻粒子尾迹）
static func draw_custom_bullet(c: CanvasItem, p: Vector2, v: Vector2, damage: float, vis: Dictionary,
		elapsed: float, dense := false, base_offset := Vector2.ZERO, trail: Array = [], overlay := false, zoom := 1.0) -> void:
	var pal: Dictionary = VISUAL_PALETTES.get(String(vis.get("palette", "ice")), VISUAL_PALETTES.ice)
	var col: Color = pal.main
	var rim: Color = pal.rim
	var core: Color = pal.core
	var shape := String(vis.get("shape", "crystal"))
	var accent := String(vis.get("accent", "none"))
	var trail_fx := String(vis.get("trail_fx", "none"))
	var sc := zoom * clampf(float(vis.get("scale", 1.0)), 0.75, 1.55) * clampf(0.86 + damage / 42.0, 0.86, 1.28)
	var spin := float(vis.get("spin", 0.0))
	var heading := v.angle() if v.length_squared() > 0.1 else 0.0
	var rot := (heading + elapsed * spin) if spin > 0.05 else heading
	var r := 9.5 * sc

	# 轻粒子尾迹特效（高密弹幕自动降级以稳帧）
	if not overlay and not dense and trail_fx != "none" and not trail.is_empty():
		var step_i := maxi(1, trail.size() / 3)
		for k in range(0, trail.size(), step_i):
			var tp: Vector2 = trail[k]
			var frac := float(k + 1) / maxf(1.0, float(trail.size()))
			match trail_fx:
				"petals":
					var off := Vector2(sin(elapsed * 7.0 + float(k) * 2.1), cos(elapsed * 6.0 + float(k) * 1.7)) * 4.5
					var pa := elapsed * 4.5 + float(k) * 1.3
					var pt := tp + off
					var d1 := Vector2.from_angle(pa) * (3.2 * frac)
					var d2 := d1.orthogonal() * 0.55
					c.draw_colored_polygon(PackedVector2Array([pt + d1, pt + d2, pt - d1, pt - d2]), Color(col, frac * 0.72))
				"sparks":
					var sp_off := Vector2(sin(float(k) * 3.7 + elapsed * 12.0), cos(float(k) * 2.9 + elapsed * 11.0)) * 3.5
					c.draw_circle(tp + sp_off, 1.8 * frac, Color(rim, frac * 0.85))
				"mist":
					c.draw_circle(tp, (3.2 + 3.0 * (1.0 - frac)) * sc, Color(col, frac * 0.20))
				"ribbon":
					if k + 1 < trail.size():
						c.draw_line(tp, trail[k + 1], Color(rim, frac * 0.65), 2.4 * frac * sc, true)

	if not overlay and not dense:
		glow(c, p, r * 1.15, col)

	c.draw_set_transform(base_offset + p, rot, Vector2(sc, sc))
	match shape:
		"custom":
			var tex := get_custom_visual_texture(vis)
			if tex != null:
				c.draw_texture_rect(tex, Rect2(-15.0, -15.0, 30.0, 30.0), false)
		"petal":
			# 五瓣樱花（预烘焙静态顶点零每帧分配）
			_ensure_custom_petals()
			for pi in 5:
				c.draw_colored_polygon(_CUSTOM_PETALS[pi], col)
				if not dense:
					c.draw_polyline(_CUSTOM_PETAL_RIMS[pi], Color(rim, 0.82), 1.0, true)
			c.draw_circle(Vector2.ZERO, 2.6, core)
		"sword":
			# 沿 +X 疾驰的科幻飞剑（长剑脊 + 剑柄 + 寒光刃芯）
			c.draw_colored_polygon(_CUSTOM_SWORD, col)
			c.draw_line(Vector2(-10.0, 0.0), Vector2(13.5, 0.0), core, 1.8, true)
			c.draw_rect(Rect2(-13.5, -1.5, 4.5, 3.0), rim)
			if not dense:
				c.draw_polyline(_CUSTOM_SWORD_RIM, rim, 1.1, true)
		"crescent":
			# 凌厉弧形月牙剑气波（朝 +X 斩出）
			c.draw_colored_polygon(_CUSTOM_CRESCENT, col)
			c.draw_arc(Vector2(-2.0, 0.0), 10.2, -1.15, 1.15, 14, core, 2.0, true)
		"blade":
			# 锋利单翼飞刃/苦无
			c.draw_colored_polygon(_CUSTOM_BLADE, col)
			c.draw_line(Vector2(-7.0, 0.0), Vector2(11.0, 0.0), core, 1.6, true)
		"crystal":
			c.draw_colored_polygon(_CUSTOM_CRYSTAL, col)
			if not dense:
				c.draw_polyline(_CUSTOM_CRYSTAL_RIM, rim, 1.2, true)
			c.draw_circle(Vector2(1.5, 0.0), 2.8, core)
		"ring":
			c.draw_circle(Vector2.ZERO, 8.2, Color(col, 0.24))
			c.draw_arc(Vector2.ZERO, 8.2, 0.0, TAU, 18, col, 2.4, true)
			c.draw_arc(Vector2.ZERO, 5.4, 0.0, TAU, 14, core, 1.2, true)
		"butterfly":
			for wi in 2:
				c.draw_colored_polygon(_CUSTOM_BUTTERFLY_TOP[wi], col)
				c.draw_colored_polygon(_CUSTOM_BUTTERFLY_BOT[wi], Color(rim, 0.88))
			c.draw_line(Vector2(-6.5, 0.0), Vector2(7.5, 0.0), core, 1.8, true)
		"note":
			c.draw_circle(Vector2(-3.5, 4.0), 4.2, col)
			c.draw_circle(Vector2(-3.5, 4.0), 1.8, core)
			c.draw_line(Vector2(0.0, 4.0), Vector2(0.0, -9.5), rim, 2.2, true)
			c.draw_polyline(_CUSTOM_NOTE_FLAG, col, 2.4, true)
		"shuriken":
			c.draw_colored_polygon(_CUSTOM_SHURIKEN, col)
			c.draw_circle(Vector2.ZERO, 2.6, core)
		"trident":
			c.draw_line(Vector2(-11.0, 0.0), Vector2(12.5, 0.0), col, 2.4, true)
			c.draw_colored_polygon(_CUSTOM_TRIDENT_TIP, core)
			for ti in 2:
				c.draw_polyline(_CUSTOM_TRIDENT_PRONGS[ti], rim, 1.8, true)
		_:
			c.draw_circle(Vector2.ZERO, 7.0, col)
			c.draw_circle(Vector2.ZERO, 3.0, core)

	# 叠加饰件（高密模式下跳过以稳帧）
	if not dense:
		match accent:
			"crossguard":
				c.draw_line(Vector2(-6.5, -6.8), Vector2(-6.5, 6.8), rim, 2.4, true)
				c.draw_circle(Vector2(-6.5, 0.0), 2.2, core)
			"halo":
				c.draw_arc(Vector2.ZERO, 12.0, elapsed * 3.0, elapsed * 3.0 + TAU * 0.72, 16, Color(rim, 0.72), 1.3, true)
			"aura_arc":
				c.draw_arc(Vector2(2.0, 0.0), 12.5, -1.05, 1.05, 12, Color(rim, 0.85), 2.0, true)
				c.draw_arc(Vector2(4.0, 0.0), 14.5, -0.78, 0.78, 10, Color(col, 0.45), 1.4, true)
			"core_star":
				for k in 4:
					var d := Vector2.from_angle(float(k) * PI * 0.25) * 4.5
					c.draw_line(-d, d, core, 1.2, true)
			"twin_wings":
				for wi in 2:
					c.draw_polyline(_CUSTOM_TWIN_WINGS[wi], Color(rim, 0.82), 1.6, true)

	c.draw_set_transform(base_offset)

# 星织 B 分支「寒光折跃穹顶」风格化渲染
static func draw_skill_dome(c: CanvasItem, p: Vector2, radius: float, life_ratio: float, elapsed: float, overcharged: bool) -> void:
	var col := Color("7CEEFF") if not overcharged else EF_YELLOW
	var ice := Color("7CEEFF")
	var hex := PackedVector2Array()
	for k in 6:
		hex.append(p + Vector2.from_angle(elapsed * 0.35 + float(k) * TAU / 6.0) * radius)
	c.draw_colored_polygon(hex, Color("0A2838", 0.22 if overcharged else 0.16))
	var rim := hex.duplicate(); rim.append(hex[0])
	c.draw_polyline(rim, Color(ice, 0.55), 1.6, true)
	c.draw_arc(p, radius, -PI * 0.5, -PI * 0.5 + TAU * clampf(life_ratio, 0.0, 1.0), 42, Color(col, 0.88), 2.4, true)
	c.draw_arc(p, radius * 0.64, -elapsed * 1.4, -elapsed * 1.4 + TAU * 0.72, 28, Color(ice, 0.45), 1.4, true)
	for ti in 6:
		var v := Vector2.from_angle(elapsed * 0.35 + float(ti) * TAU / 6.0)
		c.draw_line(p + v * (radius - 7.0), p + v * (radius + 5.0), Color(col, 0.75), 1.6, true)
	c.draw_circle(p, 11.0, Color("102634", 0.85))
	c.draw_arc(p, 11.0, 0.0, TAU, 16, col, 1.8, true)
	c.draw_circle(p, 4.0, Color.WHITE)

# 绯刃 B 分支「绯月回旋斩」原地清弹旋风刃轮渲染
static func draw_skill_vortex(c: CanvasItem, p: Vector2, radius: float, ang: float, life_ratio: float, overcharged: bool) -> void:
	var a := clampf(life_ratio * 1.35, 0.22, 1.0)
	var main_c := EF_YELLOW if overcharged else RED
	var sub_c := RED if overcharged else GOLD
	c.draw_circle(p, radius, Color(RED, 0.07 * a))
	c.draw_arc(p, radius, 0.0, TAU, 40, Color(main_c, 0.34 * a), 1.6, true)
	var blades := 3 if overcharged else 2
	for bi in blades:
		var ba := ang + float(bi) * TAU / float(blades)
		c.draw_arc(p, radius * 0.94, ba - 0.85, ba + 0.45, 22, Color(main_c, 0.88 * a), 7.5 if overcharged else 6.0, true)
		c.draw_arc(p, radius * 0.94, ba - 0.55, ba + 0.42, 18, Color(1.0, 0.96, 0.92, 0.92 * a), 2.4, true)
		c.draw_arc(p, radius * 0.62, -ba - 0.75, -ba + 0.35, 16, Color(sub_c, 0.68 * a), 3.6, true)
