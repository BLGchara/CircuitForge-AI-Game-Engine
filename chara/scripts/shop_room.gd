extends RefCounted

# 元气骑士风「实体黑市商店区域」逻辑与场景渲染模块
# 玩家可直接在游戏战场内 WASD 走动：
#   - 左侧：发光「武器改装台」区域（进入/按 F/Tab/点击即打开双层电路改装与离线试制工坊）
#   - 中央：2D 商人小姐姐柜台 + 地上铺陈 5 件实体商品 + 1 座「刷新货架」底座（走近显示浮窗，按 F 或左键购买）
#   - 右侧：发光「下一回合跃迁传送门」（走近按 F 或直接点击出发）

const Display = preload("res://scripts/instruments.gd")
const Circuit = preload("res://scripts/circuit.gd")
const Roster = preload("res://scripts/roster.gd")

const MERCHANT_POS := Vector2(640, 178)
const DUMMY_POS := Vector2(181, 154)
const DUMMY_RADIUS := 24.0
const WORKBENCH_RECT := Rect2(74, 246, 214, 276)
const PORTAL_RECT := Rect2(1036, 272, 176, 224)
const ITEM_SPOTS := [
	Vector2(454, 336),
	Vector2(640, 336),
	Vector2(826, 336),
	Vector2(484, 508),
	Vector2(674, 508)
]
const REFRESH_POS := Vector2(856, 508)

static func generate_stock(board, rng: RandomNumberGenerator, wave: int, include_bonus_bps := false) -> Array:
	var items: Array = []
	var scale := 1.0 + maxf(0.0, float(wave - 2) * 0.12)

	# 1. 稀缺弹道芯片（按波次渐进，黑市可提前刷出已解锁或下一阶新模块，购入即永久解锁！）
	var max_t: int = 2 if wave <= 2 else 3
	var fpool: Array = []
	for p in Circuit.FLIGHT_PARTS:
		if int(Circuit.MODULE_TIER.get(p, 1)) <= max_t and int(board.owned.get(p, 0)) < Circuit.MAX_SAME_MODULE:
			fpool.append(p)
	if fpool.is_empty():
		fpool = Circuit.FLIGHT_PARTS.duplicate()
	var fp: String = fpool[rng.randi() % fpool.size()]
	var fp_new: String = "【新解锁】" if not board.is_unlocked(fp) else ""
	items.append({
		"id": "flight",
		"kind": "flight_part",
		"part": fp,
		"name": "芯片 · " + fp,
		"tag": "弹道模块 T%d" % int(Circuit.MODULE_TIER.get(fp, 1)),
		"desc": "%s「%s」×1 入库（%s）" % [fp_new, fp, String(Circuit.HELP.get(fp, "强化弹道回路"))],
		"price": roundi(rng.randi_range(22, 32) * scale),
		"color": Display.MINT,
		"pos": ITEM_SPOTS[0],
		"sold": false
	})

	# 2. 枪械核心配件（不含激光，按波次渐进）
	var gpool: Array = []
	for p in Circuit.GUN_PARTS:
		if int(Circuit.MODULE_TIER.get(p, 1)) <= max_t and int(board.owned.get(p, 0)) < 1:
			gpool.append(p)
	if gpool.is_empty():
		gpool = Circuit.GUN_PARTS.duplicate()
	var gp: String = gpool[rng.randi() % gpool.size()]
	var gp_new: String = "【新解锁】" if not board.is_unlocked(gp) else ""
	items.append({
		"id": "gun",
		"kind": "gun_part",
		"part": gp,
		"name": "配件 · " + gp,
		"tag": "枪械内层 T%d" % int(Circuit.MODULE_TIER.get(gp, 1)),
		"desc": "%s「%s」×1 入库（%s）" % [gp_new, gp, String(Circuit.HELP.get(gp, "改造整枪形态"))],
		"price": roundi(rng.randi_range(26, 38) * scale),
		"color": Display.BLUE,
		"pos": ITEM_SPOTS[1],
		"sold": false
	})

	# 3. 纳米急救试剂（回血 + 最大护甲）
	items.append({
		"id": "med",
		"kind": "medkit",
		"name": "纳米急救试剂",
		"tag": "生命补给",
		"desc": "立即恢复 45 护甲，且最大护甲永久 +12。",
		"heal": 45.0,
		"max_hp": 12.0,
		"price": roundi(rng.randi_range(18, 26) * scale),
		"color": Color("58F29A"),
		"pos": ITEM_SPOTS[2],
		"sold": false
	})

	# 4. 永久强化芯片（随机四选一：+2W 电力 / +12% 伤害 / +14% 射速 / -15% 冲刺与技能CD）
	var boost_roll := rng.randi() % 4
	var b_item := {"id": "boost", "pos": ITEM_SPOTS[3], "sold": false, "tag": "机体强化", "color": Display.GOLD}
	if boost_roll == 0:
		b_item.merge({"kind": "watts", "watts": 2, "name": "高能增压电池", "desc": "所有武器核心供电上限永久 +2 W。", "price": roundi(rng.randi_range(34, 46) * scale)})
	elif boost_roll == 1:
		b_item.merge({"kind": "dmg", "dmg_add": 0.12, "name": "过载增幅核心", "desc": "全武器与主动技基础伤害永久 +12%。", "price": roundi(rng.randi_range(36, 48) * scale)})
	elif boost_roll == 2:
		b_item.merge({"kind": "rate", "rate_mult": 1.14, "name": "超导射控电容", "desc": "全武器射速与激光蓄能速度永久 +14%。", "price": roundi(rng.randi_range(34, 46) * scale)})
	else:
		b_item.merge({"kind": "cd", "cd_mult": 0.85, "name": "相位冷却线圈", "desc": "相位冲刺与专属主动技冷却永久缩短 15%。", "price": roundi(rng.randi_range(32, 44) * scale)})
	items.append(b_item)

	# 5. 黑市传说试制蓝图
	var bp_pool: Array = Roster.all_blueprints(include_bonus_bps)
	var bp: Dictionary = bp_pool[rng.randi() % bp_pool.size()]
	items.append({
		"id": "bp",
		"kind": "blueprint",
		"name": "试制 · " + String(bp.name),
		"tag": "传说蓝图",
		"desc": String(bp.desc) + "（购入后可在左侧改装台一键试装）",
		"spec": bp.spec.duplicate(true),
		"price": roundi(rng.randi_range(44, 58) * scale),
		"color": Display.IRIS,
		"pos": ITEM_SPOTS[4],
		"sold": false
	})
	return items

static func nearest_interactable(pilot: Vector2, stock: Array, refresh_cost: int) -> Dictionary:
	if WORKBENCH_RECT.grow(16.0).has_point(pilot):
		return {"kind": "workbench"}
	if PORTAL_RECT.grow(14.0).has_point(pilot):
		return {"kind": "portal"}
	var best := {}
	var best_d := 86.0
	for i in stock.size():
		var it: Dictionary = stock[i]
		if bool(it.sold):
			continue
		var d := pilot.distance_to(Vector2(it.pos))
		if d < best_d:
			best_d = d
			best = {"kind": "item", "index": i, "item": it}
	if pilot.distance_to(REFRESH_POS) < best_d:
		best = {"kind": "refresh", "price": refresh_cost}
	return best

static func draw_room(c: CanvasItem, arena, elapsed: float) -> void:
	var field: Rect2 = arena.FIELD
	var font: Font = arena.font
	var pilot: Vector2 = arena.pilot
	var mp: Vector2 = arena.get_global_mouse_position()
	var credits: int = int(arena.credits)

	# 1. 暖霓虹黑市地砖背景（区别于冷酷战场，营造元气骑士风格轻松安全屋氛围）
	c.draw_rect(field, Color("110F1B"))
	var tile := 88.0
	var y := field.position.y
	var row := 0
	while y < field.end.y:
		var x := field.position.x
		while x < field.end.x:
			var r := Rect2(x + 2, y + 2, tile - 4, tile - 4).intersection(field)
			if r.size.x > 6 and r.size.y > 6:
				var alt := ((int(x / tile) + row) % 2 == 0)
				c.draw_rect(r, Color("181426", 0.72) if alt else Color("13101F", 0.55))
				c.draw_rect(r, Color("2E2546", 0.45), false, 1.0)
			x += tile
		y += tile
		row += 1
	# 中央迎宾红金地毯（从入口通向商人柜台与商品陈列区）
	var rug := Rect2(356, 224, 594, 356)
	Display.rounded_box(c, rug, Color("221324", 0.88), Color("D9A34A", 0.48), 14, 1.8)
	Display.rounded_box(c, rug.grow(-8), Color("2B172C", 0.55), Color("FFC262", 0.25), 10, 1.0)
	# 顶部氛围灯带
	for lx in range(int(field.position.x) + 60, int(field.end.x) - 40, 120):
		var glow_col := Display.GOLD if (lx / 120) % 2 == 0 else Display.IRIS
		c.draw_circle(Vector2(lx, field.position.y + 12), 14.0, Color(glow_col, 0.14))
		c.draw_circle(Vector2(lx, field.position.y + 12), 4.0, glow_col)
	c.draw_rect(field, Color(Display.GOLD, 0.48), false, 1.6)
	Display.brackets(c, field, Display.GOLD, 16.0, 2.0)

	# 2. 商人柜台与 2D 商人小姐姐 NPC + 对话气泡
	var counter := Rect2(506, 198, 268, 34)
	Display.rounded_box(c, counter, Color("261D36"), Color(Display.GOLD, 0.72), 8, 1.6, true)
	c.draw_line(counter.position + Vector2(12, 8), Vector2(counter.end.x - 12, counter.position.y + 8), Color(Display.GOLD, 0.5), 2.0)
	Roster.draw_merchant(c, MERCHANT_POS, elapsed, 1.18)
	c.draw_string(font, Vector2(540, 220), "黑市军火商 · 露娜", HORIZONTAL_ALIGNMENT_CENTER, 200, 13, Display.GOLD)
	var speech: String = String(arena.shop_speech)
	if speech != "":
		var sw := clampf(font.get_string_size(speech, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 32.0, 200.0, 460.0)
		var sb := Rect2(640.0 - sw * 0.5, 84.0, sw, 32.0)
		Display.rounded_box(c, sb, Color("131A29", 0.94), Color(Display.GOLD, 0.72), 9, 1.2, true)
		c.draw_string(font, Vector2(sb.position.x, sb.position.y + 21), speech, HORIZONTAL_ALIGNMENT_CENTER, sb.size.x, 12, Display.TEXT)

	# 2.5 左上角黑市「全息试枪沙袋」（买完芯片/改完枪即可当场试射看实时 DPS！）
	var dbox := Rect2(74, 96, 214, 126)
	Display.rounded_box(c, dbox, Color("0E1824", 0.88), Color(Display.GOLD, 0.50), 10, 1.3)
	c.draw_string(font, Vector2(dbox.position.x, dbox.position.y + 20), "🎯 试枪全息沙袋 (左键验货)", HORIZONTAL_ALIGNMENT_CENTER, dbox.size.x, 11, Display.GOLD)
	var dflash: float = float(arena.shop_dummy_flash)
	var dcol := Display.TEXT if dflash > 0.0 else Display.GOLD
	var wobble := sin(dflash * 48.0) * 4.5 if dflash > 0.0 else 0.0
	var dp := DUMMY_POS + Vector2(wobble, 0.0)
	Display.glow(c, dp, 24.0, Display.GOLD)
	var oct := PackedVector2Array()
	for k in 8:
		oct.append(dp + Vector2.from_angle(k * TAU / 8.0 + PI / 8.0) * DUMMY_RADIUS)
	c.draw_colored_polygon(oct, Color("241B12"))
	oct.append(oct[0])
	c.draw_polyline(oct, dcol, 2.2, true)
	c.draw_arc(dp, 13.0, 0.0, TAU, 18, Color(dcol, 0.72), 1.6, true)
	c.draw_circle(dp, 5.0, Display.HOT if dflash > 0.0 else Display.GOLD)
	var dps_v: float = float(arena.shop_dummy_dps)
	c.draw_string(font, Vector2(dbox.position.x, dbox.end.y - 11), "实时 DPS: %.1f  ·  累计 %.0f" % [dps_v, float(arena.shop_dummy_total)], HORIZONTAL_ALIGNMENT_CENTER, dbox.size.x, 11, Display.MINT if dps_v > 0.1 else Display.DIM)

	# 3. 左侧实体「武器改装区域」（改装台）
	var wb_near := WORKBENCH_RECT.grow(16.0).has_point(pilot) or WORKBENCH_RECT.has_point(mp)
	Display.rounded_box(c, WORKBENCH_RECT, Color("0D1E2C", 0.92), Display.MINT if wb_near else Color(Display.CYAN, 0.52), 12, 2.0 if wb_near else 1.3, wb_near)
	Display.brackets(c, WORKBENCH_RECT, Display.MINT if wb_near else Display.CYAN, 12.0, 1.8)
	var wbc := WORKBENCH_RECT.get_center()
	# 全息武器台图示
	Display.rounded_box(c, Rect2(wbc.x - 68, wbc.y - 44, 136, 68), Color("0A1420"), Color(Display.MINT, 0.65), 8, 1.2)
	c.draw_line(wbc + Vector2(-42, -10), wbc + Vector2(42, -10), Display.MINT, 2.6, true)
	for gi in 3:
		c.draw_rect(Rect2(wbc.x - 42 + gi * 32, wbc.y - 24, 20, 20), Color(Display.CYAN, 0.35), false, 1.5)
	c.draw_string(font, Vector2(WORKBENCH_RECT.position.x, WORKBENCH_RECT.position.y + 30), "🔧 武器改装区域", HORIZONTAL_ALIGNMENT_CENTER, WORKBENCH_RECT.size.x, 16, Display.MINT)
	c.draw_string(font, Vector2(WORKBENCH_RECT.position.x, WORKBENCH_RECT.position.y + 52), "装芯片 · AI参谋 · 试制工坊", HORIZONTAL_ALIGNMENT_CENTER, WORKBENCH_RECT.size.x, 11, Display.DIM)
	var wb_cta := Rect2(WORKBENCH_RECT.position.x + 22, WORKBENCH_RECT.end.y - 48, WORKBENCH_RECT.size.x - 44, 32)
	Display.rounded_box(c, wb_cta, Display.MINT if wb_near else Color(Display.MINT, 0.16), Display.MINT, 7, 1.3)
	c.draw_string(font, Vector2(wb_cta.position.x, wb_cta.position.y + 21), "[F / Tab / 点击] 改装", HORIZONTAL_ALIGNMENT_CENTER, wb_cta.size.x, 12, Display.BASE if wb_near else Display.MINT)

	# 4. 右侧实体「下一回合跃迁传送门」
	var pt_near := PORTAL_RECT.grow(14.0).has_point(pilot) or PORTAL_RECT.has_point(mp)
	Display.rounded_box(c, PORTAL_RECT, Color("0E2024", 0.90), Display.MINT if pt_near else Color(Display.MINT, 0.45), 12, 2.0 if pt_near else 1.2, pt_near)
	var pc := PORTAL_RECT.get_center() + Vector2(0, -10)
	c.draw_circle(pc, 46.0, Color(Display.MINT, 0.14 if pt_near else 0.08))
	c.draw_arc(pc, 46.0, elapsed * 2.2, elapsed * 2.2 + TAU * 0.78, 32, Display.MINT, 2.8, true)
	c.draw_arc(pc, 32.0, -elapsed * 3.1, -elapsed * 3.1 + TAU * 0.65, 24, Display.CYAN, 2.0, true)
	c.draw_circle(pc, 12.0 + sin(elapsed * 5.0) * 2.0, Color("D4FFF6", 0.85))
	c.draw_string(font, Vector2(PORTAL_RECT.position.x, PORTAL_RECT.position.y + 28), "下一回合跃迁门", HORIZONTAL_ALIGNMENT_CENTER, PORTAL_RECT.size.x, 14, Display.MINT)
	var pt_cta := Rect2(PORTAL_RECT.position.x + 14, PORTAL_RECT.end.y - 46, PORTAL_RECT.size.x - 28, 30)
	Display.rounded_box(c, pt_cta, Display.MINT if pt_near else Color(Display.MINT, 0.18), Display.MINT, 7, 1.2)
	c.draw_string(font, Vector2(pt_cta.position.x, pt_cta.position.y + 20), "进入第 %d 回合 →" % (int(arena.wave) + 1), HORIZONTAL_ALIGNMENT_CENTER, pt_cta.size.x, 12, Display.BASE if pt_near else Display.MINT)

	# 5. 地上陈列的 5 件实体商品（底座 + 悬浮物品 + 价签 + ECHO AI 智能推荐标牌）
	var stock: Array = arena.shop_stock
	var rec: Dictionary = arena.shop_advisor
	var rec_idx: int = int(rec.get("index", -1))
	var focus_item := {}
	var focus_is_rec := false
	for i in stock.size():
		var it: Dictionary = stock[i]
		var ip: Vector2 = it.pos
		var col: Color = it.color
		var sold: bool = bool(it.sold)
		var is_rec := (not sold and i == rec_idx)
		var near := not sold and (pilot.distance_to(ip) < 86.0 or mp.distance_to(ip) < 48.0)
		if near:
			focus_item = it
			focus_is_rec = is_rec
		# 地面发光陈列垫
		var pad := Rect2(ip.x - 52, ip.y - 28, 104, 56)
		Display.rounded_box(c, pad, Color("1A1224", 0.90) if not sold else Color("12101A", 0.55), Display.CYAN if (is_rec and not near) else (col if near else (Color(col, 0.42) if not sold else Display.BORDER)), 9, 2.0 if (near or is_rec) else 1.1, near or is_rec)
		if is_rec:
			var rpill := Rect2(ip.x - 46, ip.y - 47, 92, 18)
			Display.pill(c, rpill, Color("0A2430", 0.95), Display.CYAN)
			c.draw_string(font, Vector2(rpill.position.x, rpill.position.y + 13), "🤖 ECHO 推荐", HORIZONTAL_ALIGNMENT_CENTER, rpill.size.x, 10, Display.CYAN)
		if sold:
			c.draw_string(font, Vector2(pad.position.x, ip.y + 5), "已售罄", HORIZONTAL_ALIGNMENT_CENTER, pad.size.x, 13, Display.DIM)
			continue
		var bob_y := sin(elapsed * 4.2 + float(i) * 1.1) * 3.2
		var icon_p := ip + Vector2(0, -10 + bob_y)
		Display.glow(c, icon_p, 16.0, col)
		if String(it.kind) == "medkit":
			c.draw_rect(Rect2(icon_p - Vector2(10, 4), Vector2(20, 8)), col)
			c.draw_rect(Rect2(icon_p - Vector2(4, 10), Vector2(8, 20)), col)
		elif String(it.kind) == "blueprint":
			c.draw_colored_polygon(PackedVector2Array([icon_p + Vector2(0, -13), icon_p + Vector2(13, 0), icon_p + Vector2(0, 13), icon_p + Vector2(-13, 0)]), col)
			c.draw_circle(icon_p, 4.5, Color.WHITE)
		else:
			c.draw_rect(Rect2(icon_p - Vector2(10, 10), Vector2(20, 20)), Color("111C2C"))
			c.draw_rect(Rect2(icon_p - Vector2(10, 10), Vector2(20, 20)), col, false, 2.2)
			c.draw_circle(icon_p, 4.0, col)
		# 名称与地面价签
		c.draw_string(font, Vector2(ip.x - 66, ip.y + 44), String(it.name), HORIZONTAL_ALIGNMENT_CENTER, 132, 12, Display.TEXT if near else col)
		var can_buy := credits >= int(it.price)
		var tag_r := Rect2(ip.x - 36, ip.y + 50, 72, 20)
		Display.pill(c, tag_r, Color(Display.GOLD if can_buy else Display.RED, 0.20), Display.GOLD if can_buy else Display.RED)
		c.draw_string(font, Vector2(tag_r.position.x, tag_r.position.y + 15), "🪙 %d G" % int(it.price), HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 11, Display.GOLD if can_buy else Display.RED)

	# 6. 刷新货架底座
	var rcost: int = int(arena.shop_refresh_cost)
	var rnear := pilot.distance_to(REFRESH_POS) < 86.0 or mp.distance_to(REFRESH_POS) < 48.0
	var rpad := Rect2(REFRESH_POS.x - 52, REFRESH_POS.y - 28, 104, 56)
	Display.rounded_box(c, rpad, Color("1A1828", 0.90), Display.CYAN if rnear else Color(Display.CYAN, 0.45), 9, 2.0 if rnear else 1.1, rnear)
	c.draw_arc(REFRESH_POS + Vector2(0, -6), 12.0, elapsed * 2.5, elapsed * 2.5 + TAU * 0.78, 18, Display.CYAN, 2.4, true)
	c.draw_string(font, Vector2(REFRESH_POS.x - 60, REFRESH_POS.y + 44), "刷新货架", HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Display.CYAN)
	var rtag := Rect2(REFRESH_POS.x - 36, REFRESH_POS.y + 50, 72, 20)
	var r_ok := credits >= rcost
	Display.pill(c, rtag, Color(Display.GOLD if r_ok else Display.RED, 0.18), Display.GOLD if r_ok else Display.RED)
	c.draw_string(font, Vector2(rtag.position.x, rtag.position.y + 15), "🪙 %d G" % rcost, HORIZONTAL_ALIGNMENT_CENTER, rtag.size.x, 11, Display.GOLD if r_ok else Display.RED)

	# 7. 商品悬浮说明卡（走近或鼠标悬停时在底部居中展示，清晰不遮挡人物与货架）
	if not focus_item.is_empty():
		var card := Rect2(356, 608, 594, 72)
		var fcol: Color = Display.CYAN if focus_is_rec else focus_item.color
		var can_f := credits >= int(focus_item.price)
		Display.rounded_box(c, card, Color("0A1220", 0.96), fcol, 10, 1.5, true)
		var head_tag := "🤖 ECHO 推荐 · " if focus_is_rec else ""
		c.draw_string(font, Vector2(card.position.x + 16, card.position.y + 22), "%s[%s] %s   ·   🪙 %d G" % [head_tag, String(focus_item.tag), String(focus_item.name), int(focus_item.price)], HORIZONTAL_ALIGNMENT_LEFT, 435, 13, fcol)
		var sub_txt: String = ("ECHO 点评：" + String(rec.get("reason", ""))) if focus_is_rec else String(focus_item.desc)
		c.draw_string(font, Vector2(card.position.x + 16, card.position.y + 49), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, 435, 12, Display.TEXT)
		var bpill := Rect2(card.end.x - 134, card.position.y + 19, 118, 34)
		Display.rounded_box(c, bpill, Display.GOLD if can_f else Color("2A161D"), Display.GOLD if can_f else Display.RED, 7, 1.2)
		c.draw_string(font, Vector2(bpill.position.x, bpill.position.y + 22), "[F / 点击] 购买" if can_f else "信用点不足", HORIZONTAL_ALIGNMENT_CENTER, bpill.size.x, 12, Display.BASE if can_f else Display.RED)
	else:
		var hint := Rect2(356, 622, 594, 44)
		Display.rounded_box(c, hint, Color("0B121F", 0.88), Color(Display.GOLD, 0.42), 9, 1.1)
		c.draw_string(font, Vector2(hint.position.x, hint.position.y + 27), "黑市安全屋：WASD 走动 · 按 F/点击买货 · 左侧改枪 · 左上角对着沙袋左键试射 · 右侧出发", HORIZONTAL_ALIGNMENT_CENTER, hint.size.x, 12, Display.TEXT)
