extends RefCounted

# 元气骑士风「局间独立整备安全屋 & 实体黑市商店」统一场景与严格靠近交互模块
# 每一关清场后进入独立可走动安全屋（WASD 移动 + Space 冲刺）：
#   - 常规波次（第 1/2/4/5… 波后）：整备安全屋（地面 3 选 1 战利品底座 + 左侧物理武器改装台 + 左上全息试枪沙袋 + 右侧下一回合跃迁传送门）
#   - 每 3 回合（第 3/6/9… 波后）：黑市安全屋（同上全部设施 + 2D 黑市商人露娜 + 地上 5 件实体商品 + 刷新货架底座）
# 所有场景内设施（战利品拾取 / 武器改装台 / 黑市商品 / 刷新座 / 跃迁传送门）均严格要求「人物靠近附近」后方可按 F/E 或左键点击交互！

const Display = preload("res://scripts/instruments.gd")
const Circuit = preload("res://scripts/circuit.gd")
const Roster = preload("res://scripts/roster.gd")
const NlForge = preload("res://scripts/nl_forge.gd")

const MERCHANT_POS := Vector2(653, 158)
const DUMMY_POS := Vector2(165, 118)
const DUMMY_RADIUS := 24.0
const WORKBENCH_RECT := Rect2(62, 184, 206, 198)
const FORGE_STATION_RECT := Rect2(62, 412, 206, 204)
const FORGE_BUTTON := FORGE_STATION_RECT
const PORTAL_RECT := Rect2(1036, 272, 176, 224)

# 全部货位与空投舱以商毯中轴 cx = 653 严格居中 3 列对称对齐（469 / 653 / 837，间距 184px）
const HUB_LOOT_SPOTS := [
	Vector2(469, 368),
	Vector2(653, 368),
	Vector2(837, 368)
]
const SHOP_LOOT_SPOTS := [
	Vector2(469, 272),
	Vector2(653, 272),
	Vector2(837, 272)
]
const ITEM_SPOTS := [
	Vector2(469, 392),
	Vector2(653, 392),
	Vector2(837, 392),
	Vector2(469, 522),
	Vector2(653, 522)
]
const REFRESH_POS := Vector2(837, 522)

const INTERACT_RADIUS_LOOT := 74.0
const INTERACT_RADIUS_ITEM := 68.0
const INTERACT_RADIUS_REFRESH := 68.0
const WORKBENCH_MARGIN := 26.0
const FORGE_MARGIN := 26.0
const PORTAL_MARGIN := 28.0
const FOCUS_CARD_RECT := Rect2(356, 604, 594, 78)
const FOCUS_CTA_RECT := Rect2(812, 626, 122, 34)

static func loot_spots(is_shop: bool) -> Array:
	return SHOP_LOOT_SPOTS if is_shop else HUB_LOOT_SPOTS

static func is_near_workbench(pilot: Vector2) -> bool:
	return WORKBENCH_RECT.grow(WORKBENCH_MARGIN).has_point(pilot)

static func is_near_forge_station(pilot: Vector2) -> bool:
	return FORGE_STATION_RECT.grow(FORGE_MARGIN).has_point(pilot)

static func is_near_portal(pilot: Vector2) -> bool:
	return PORTAL_RECT.grow(PORTAL_MARGIN).has_point(pilot)

static func is_near_loot(pilot: Vector2, index: int, is_shop: bool) -> bool:
	var spots := loot_spots(is_shop)
	if index < 0 or index >= spots.size():
		return false
	return pilot.distance_to(Vector2(spots[index])) <= INTERACT_RADIUS_LOOT

static func is_near_item(pilot: Vector2, it: Dictionary) -> bool:
	return pilot.distance_to(Vector2(it.pos)) <= INTERACT_RADIUS_ITEM

static func is_near_refresh(pilot: Vector2) -> bool:
	return pilot.distance_to(REFRESH_POS) <= INTERACT_RADIUS_REFRESH

static func item_cap_notice(board, blueprints: Array, item: Dictionary, wildcard_cores := 0) -> Dictionary:
	return Roster.reward_cap_notice(board, blueprints, item, wildcard_cores)

static func build_stock(board, rng: RandomNumberGenerator, wave: int, include_bonus_bps := false, max_waves := 7, titan_count := 0, cur_max_hp := 999.0) -> Array:
	return generate_stock(board, rng, wave, include_bonus_bps, max_waves, titan_count, cur_max_hp)

static func generate_stock(board, rng: RandomNumberGenerator, wave: int, include_bonus_bps := false, max_waves := 7, titan_count := 0, cur_max_hp := 999.0) -> Array:
	var items: Array = []
	var scale := 1.0 + maxf(0.0, float(wave - 2) * 0.12)

	# 本阶段可售模块全满时，分别提供射速和伤害强化（冰火模块第 2 回合起才进入商店/掉落池）。
	var max_t: int = Roster.max_module_tier_for_wave(wave, true)
	var fpool: Array = Roster.module_pool(board, Circuit.FLIGHT_PARTS, max_t, Roster.ModuleSource.SHOP, wave)
	if not fpool.is_empty():
		var fp := Roster.pick_weighted_module(rng, fpool)
		var fp_new: String = "【新解锁】" if not board.is_unlocked(fp) else ""
		items.append({
			"id": "flight",
			"kind": "flight_part",
			"part": fp,
			"name": "芯片 · " + fp,
			"tag": "弹道模块 T%d" % int(Circuit.MODULE_TIER.get(fp, 1)),
			"desc": "%s「%s」×1 入库（%s）" % [fp_new, fp, String(Circuit.HELP.get(fp, "强化弹道回路"))],
			"price": roundi(rng.randi_range(22, 32) * scale),
			"color": [Display.MINT, Display.IRIS, Display.GOLD][int(Circuit.MODULE_TIER[fp]) - 1],
			"pos": ITEM_SPOTS[0],
			"sold": false
		})
	else:
		items.append({
			"id": "flight_alt",
			"kind": "rate",
			"rate_mult": 1.12,
			"name": "超频谐振晶元",
			"tag": "阶段满配",
			"desc": "星弧射速与激光蓄能速度永久 +12%（当前可售弹道模块已满）。",
			"price": roundi(rng.randi_range(28, 38) * scale),
			"color": Display.MINT,
			"pos": ITEM_SPOTS[0],
			"sold": false
		})

	# 2. 枪械核心配件（不含激光；仅刷尚未拥有的配件，若全齐则自动转为过载强化件，绝不浪费货位）
	var gpool: Array = Roster.module_pool(board, Circuit.GUN_PARTS, max_t, Roster.ModuleSource.SHOP, wave)
	if not gpool.is_empty():
		var gp := Roster.pick_weighted_module(rng, gpool)
		var gp_new: String = "【新解锁】" if not board.is_unlocked(gp) else ""
		items.append({
			"id": "gun",
			"kind": "gun_part",
			"part": gp,
			"name": "配件 · " + gp,
			"tag": "枪械内层 T%d" % int(Circuit.MODULE_TIER.get(gp, 1)),
			"desc": "%s「%s」×1 入库（%s）" % [gp_new, gp, String(Circuit.HELP.get(gp, "改造整枪形态"))],
			"price": roundi(rng.randi_range(26, 38) * scale),
			"color": [Display.BLUE, Display.IRIS, Display.GOLD][int(Circuit.MODULE_TIER[gp]) - 1],
			"pos": ITEM_SPOTS[1],
			"sold": false
		})
	else:
		items.append({
			"id": "gun_alt",
			"kind": "dmg",
			"dmg_add": 0.10,
			"name": "精密膛线调校",
			"tag": "阶段满配",
			"desc": "星弧基础伤害永久 +10%（当前可售配件已集齐）。",
			"price": roundi(rng.randi_range(30, 40) * scale),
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
		"desc": "回复 22 生命，最大护甲 +4，伤害 +4%。",
		"heal": 22.0,
		"dmg_add": 0.04,
		"max_armor": 4.0,
		"price": roundi(rng.randi_range(18, 26) * scale),
		"color": Color("58F29A"),
		"pos": ITEM_SPOTS[2],
		"sold": false
	})

	# 4. 固定左下角摊位（ITEM_SPOTS[3]）：10% 低概率刷新「🩸 黑市血契」，其余 90% 正常售卖强化与遗物
	var b_item := {"id": "boost", "pos": ITEM_SPOTS[3], "sold": false, "tag": "机体强化", "color": Display.GOLD if wave > max_waves else Display.CYAN}
	if rng.randf() < 0.10:
		b_item.merge({
			"kind": "blood_pact", "name": "血契超频", "tag": "稀有血契", "color": Color("FF637D"),
			"price": 0, "hp_cost": 15.0, "min_hp_after": 10.0, "dmg_add": 0.14, "watts": 1,
			"desc": "需 ≥25 HP。消耗 15 生命，永久获得全局伤害 +14% 和供电 +1W，至少保留 10 HP。"
		}, true)
	elif wave > max_waves:
		b_item.merge({"kind":"endless_core", "name":"无尽过载微核", "price":90,
			"desc":"伤害 +9%（超过 2 倍后 +5%），最大生命 +18，回复 48 生命。"})
	elif wave >= 3 and rng.randf() < 0.08:
		b_item.merge({
			"kind": "shield_cap", "name": "相位护盾电容", "price": roundi(rng.randi_range(44, 58) * scale),
			"max_armor": 6.0, "armor_delay_delta": -0.45,
			"desc": "最大护甲 +6，回甲等待 -0.45 秒（最短 1.6 秒）。"
		})
	else:
		var can_titan := wave >= 4 and titan_count < Roster.TITAN_MAX_STACKS and cur_max_hp >= Roster.TITAN_MAX_HP_COST + Roster.TITAN_MIN_MAX_HP_AFTER
		var boost_roll: int = rng.randi_range(0, 4 if can_titan else 3)
		if boost_roll == 4:
			b_item.merge(Roster.titan_reactor(), true)
			b_item.name = b_item.title
			b_item.tag = b_item.rarity
			b_item.price = roundi(rng.randi_range(44, 58) * scale)
		elif boost_roll == 0:
			b_item.merge({"kind": "watts", "watts": 2, "name": "高能增压电池", "desc": "星弧核心供电上限永久 +2 W。", "price": roundi(rng.randi_range(34, 46) * scale)})
		elif boost_roll == 1:
			b_item.merge({"kind": "dmg", "dmg_add": 0.12, "name": "过载增幅核心", "desc": "星弧与主动技基础伤害永久 +12%。", "price": roundi(rng.randi_range(36, 48) * scale)})
		elif boost_roll == 2:
			b_item.merge({"kind": "rate", "rate_mult": 1.14, "name": "超导射控电容", "desc": "星弧射速与激光蓄能速度永久 +14%。", "price": roundi(rng.randi_range(34, 46) * scale)})
		else:
			b_item.merge({"kind": "cd", "cd_mult": 0.85, "name": "相位冷却线圈", "desc": "相位冲刺与专属主动技冷却永久缩短 15%。", "price": roundi(rng.randi_range(32, 44) * scale)})
	items.append(b_item)

	# 5. 黑市商店严禁直接售卖试制芯片（试制芯片仅限左侧实体「试制制作台」合成！）
	# 第 3 波起固定于底部中位供应紫色「✦ 万能核心」（上限 6 枚，满配自动折现 +28G），第 1–2 波售复合护甲板。
	if wave < 3:
		items.append({
			"id": "armor_dmg", "kind": "armor_dmg",
			"name": "复合护甲板", "tag": "战术核心",
			"desc": "最大护甲 +5，伤害 +8%。",
			"max_armor": 5.0, "dmg_add": 0.08,
			"price": rng.randi_range(32, 42), "color": Display.CYAN,
			"pos": ITEM_SPOTS[4], "sold": false
		})
		return items
	items.append({
		"id": "wildcard",
		"kind": "wildcard_core",
		"name": "✦ 万能核心",
		"tag": "紫色材料",
		"desc": "紫色合成材料（上限 6 枚）：在左侧实体「试制制作台」合成试制芯片时，可替代 1–2 个独有效果或 1:1 抵扣任意缺失普通模块。",
		"wildcards": 1,
		"price": roundi(rng.randi_range(34, 42) * scale),
		"color": Display.IRIS,
		"pos": ITEM_SPOTS[4],
		"sold": false
	})
	return items

# 展示、ECHO 与结算共用同一生命门槛，护甲不能支付血契。
static func required_hp(item: Dictionary) -> float:
	var cost := float(item.get("hp_cost", 0.0))
	return cost + float(item.get("min_hp_after", 0.0)) if cost > 0.0 else 0.0

static func required_max_hp(item: Dictionary) -> float:
	var hp_delta := float(item.get("max_hp", 0.0))
	if hp_delta >= 0.0:
		return 0.0
	return absf(hp_delta) + float(item.get("min_max_hp_after", Roster.TITAN_MIN_MAX_HP_AFTER))

static func price_label(item: Dictionary) -> String:
	var cost := float(item.get("hp_cost", 0.0))
	if cost > 0.0:
		return "♥ -%d HP" % roundi(cost)
	if String(item.get("kind", "")) == "blueprint" and item.has("recipe"):
		var rec: Dictionary = item.recipe
		var mod_n := 0
		for v in rec.get("modules", {}).values():
			mod_n += int(v)
		var wc := int(rec.get("wildcards", 0))
		var prefix := ""
		if mod_n > 0:
			prefix += "%d芯+" % mod_n
		if wc > 0:
			prefix += "✦%d+" % wc
		return "%s%dG" % [prefix, int(item.price)]
	return "🪙 %d G" % int(item.price)

static func nearest_interactable(pilot: Vector2, stock: Array, refresh_cost: int, is_shop := true, rewards: Array = [], reward_claimed := true) -> Dictionary:
	if is_near_workbench(pilot):
		return {"kind": "workbench", "label": "武器改装台", "pos": WORKBENCH_RECT.get_center()}
	if is_shop and is_near_forge_station(pilot):
		return {"kind": "forge_station", "label": "试制制作台", "pos": FORGE_STATION_RECT.get_center()}
	if is_near_portal(pilot):
		return {"kind": "portal", "label": "下一回合跃迁门", "pos": PORTAL_RECT.get_center()}
	var best := {}
	var best_d := 9999.0
	if not reward_claimed and not rewards.is_empty():
		var lspots := loot_spots(is_shop)
		for li in mini(rewards.size(), lspots.size()):
			var lp: Vector2 = lspots[li]
			var ld := pilot.distance_to(lp)
			if ld <= INTERACT_RADIUS_LOOT and ld < best_d:
				best_d = ld
				best = {"kind": "loot", "index": li, "choice": rewards[li], "label": String(rewards[li].title), "pos": lp}
	if is_shop:
		for i in stock.size():
			var it: Dictionary = stock[i]
			if bool(it.sold):
				continue
			var d := pilot.distance_to(Vector2(it.pos))
			if d <= INTERACT_RADIUS_ITEM and d < best_d:
				best_d = d
				best = {"kind": "item", "index": i, "item": it, "label": String(it.name), "pos": Vector2(it.pos)}
		var rd := pilot.distance_to(REFRESH_POS)
		if rd <= INTERACT_RADIUS_REFRESH and rd < best_d:
			best = {"kind": "refresh", "price": refresh_cost, "label": "刷新货架", "pos": REFRESH_POS}
	return best

static func clicked_interactable(mp: Vector2, stock: Array, is_shop := true, rewards: Array = [], reward_claimed := true) -> Dictionary:
	if WORKBENCH_RECT.has_point(mp):
		return {"kind": "workbench", "label": "武器改装台", "pos": WORKBENCH_RECT.get_center()}
	if is_shop and FORGE_STATION_RECT.has_point(mp):
		return {"kind": "forge_station", "label": "试制制作台", "pos": FORGE_STATION_RECT.get_center()}
	if PORTAL_RECT.has_point(mp):
		return {"kind": "portal", "label": "下一回合跃迁门", "pos": PORTAL_RECT.get_center()}
	if not reward_claimed and not rewards.is_empty():
		var lspots := loot_spots(is_shop)
		var half := Vector2(82, 54) if not is_shop else Vector2(78, 32)
		for li in mini(rewards.size(), lspots.size()):
			var lp: Vector2 = lspots[li]
			if Rect2(lp - half, half * 2.0).has_point(mp):
				return {"kind": "loot", "index": li, "choice": rewards[li], "label": String(rewards[li].title), "pos": lp}
	if is_shop:
		if mp.distance_to(REFRESH_POS) <= 58.0:
			return {"kind": "refresh", "label": "刷新货架", "pos": REFRESH_POS}
		for si in stock.size():
			if not bool(stock[si].sold) and mp.distance_to(Vector2(stock[si].pos)) <= 58.0:
				return {"kind": "item", "index": si, "item": stock[si], "label": String(stock[si].name), "pos": Vector2(stock[si].pos)}
	return {}

static func is_target_in_range(pilot: Vector2, target: Dictionary, is_shop: bool) -> bool:
	var k := String(target.get("kind", ""))
	if k == "workbench":
		return is_near_workbench(pilot)
	if k == "forge_station":
		return is_shop and is_near_forge_station(pilot)
	if k == "portal":
		return is_near_portal(pilot)
	if k == "loot":
		return is_near_loot(pilot, int(target.get("index", -1)), is_shop)
	if k == "item":
		return pilot.distance_to(Vector2(target.get("pos", Vector2.ZERO))) <= INTERACT_RADIUS_ITEM
	if k == "refresh":
		return is_near_refresh(pilot)
	return false

static func _draw_loot_icon(c: CanvasItem, icon_p: Vector2, kind: String, col: Color, is_once: bool, part_name := "") -> void:
	Display.glow(c, icon_p, 16.0 if is_once else 13.0, col)
	if part_name != "":
		Display.module_icon(c, part_name, icon_p, 10.5, col)
		return
	if kind in ["blueprint", "wildcard_core"]:
		# 紫晶菱柱晶体图示（万能核心带外圈星芒）
		c.draw_colored_polygon(PackedVector2Array([
			icon_p + Vector2(0, -14), icon_p + Vector2(11, -3), icon_p + Vector2(8, 13),
			icon_p + Vector2(-8, 13), icon_p + Vector2(-11, -3)
		]), Color("2A1244") if kind == "wildcard_core" else Color("1B1433"))
		c.draw_polyline(PackedVector2Array([
			icon_p + Vector2(0, -14), icon_p + Vector2(11, -3), icon_p + Vector2(8, 13),
			icon_p + Vector2(-8, 13), icon_p + Vector2(-11, -3), icon_p + Vector2(0, -14)
		]), col, 2.2, true)
		c.draw_circle(icon_p, 4.2, Color.WHITE if kind == "wildcard_core" else col)
	elif kind in ["armor_kit", "vamp_relic", "medkit", "armor_dmg", "shield_cap", "blood_pact", "hp_to_dmg"]:
		c.draw_rect(Rect2(icon_p - Vector2(10, 4), Vector2(20, 8)), col)
		c.draw_rect(Rect2(icon_p - Vector2(4, 10), Vector2(8, 20)), col)
	elif kind in ["endless_core", "endless_reactor", "overclock", "power_cell", "capacitor", "watts", "dmg", "rate", "cd"]:
		c.draw_colored_polygon(PackedVector2Array([
			icon_p + Vector2(2, -13), icon_p + Vector2(-8, 1), icon_p + Vector2(0, 1),
			icon_p + Vector2(-2, 13), icon_p + Vector2(8, -1), icon_p + Vector2(0, -1)
		]), col)
	else:
		c.draw_rect(Rect2(icon_p - Vector2(10, 10), Vector2(20, 20)), Color("111C2C"))
		c.draw_rect(Rect2(icon_p - Vector2(10, 10), Vector2(20, 20)), col, false, 2.2)
		c.draw_circle(icon_p, 4.0, col)

static func _draw_hex_pod(c: CanvasItem, center: Vector2, rx: float, ry: float, col: Color, active: bool, elapsed: float) -> void:
	var pts := PackedVector2Array()
	for k in 6:
		var ang := float(k) * TAU / 6.0
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	# 上升全息投影光柱（冷青/稀有色），与黑市木金地摊形成强烈材质反差
	var beam_poly := PackedVector2Array([
		center + Vector2(-rx * 0.56, 0.0),
		center + Vector2(rx * 0.56, 0.0),
		center + Vector2(rx * 0.78, -ry * 1.45),
		center + Vector2(-rx * 0.78, -ry * 1.45)
	])
	c.draw_colored_polygon(beam_poly, Color(col, 0.14 if active else 0.07))
	c.draw_colored_polygon(pts, Color("091D29", 0.94))
	var rim := pts.duplicate(); rim.append(pts[0])
	c.draw_polyline(rim, col if active else Color(col, 0.68), 2.4 if active else 1.5, true)
	c.draw_set_transform(center, 0.0, Vector2(1.0, ry / maxf(1.0, rx)))
	c.draw_arc(Vector2.ZERO, rx * 0.64, elapsed * 2.0, elapsed * 2.0 + TAU * 0.72, 20, Color(Display.CYAN, 0.70 if active else 0.36), 1.6, true)
	c.draw_set_transform(Vector2.ZERO)

static func draw_room(c: CanvasItem, arena, elapsed: float) -> void:
	var field: Rect2 = arena.FIELD
	var font: Font = arena.font
	var pilot: Vector2 = arena.pilot
	var mp: Vector2 = arena.get_global_mouse_position()
	var credits: int = int(arena.credits)
	var is_shop: bool = (String(arena.phase) == "shop")
	var rewards: Array = arena.reward_choices
	var reward_claimed: bool = bool(arena.reward_claimed)
	var accent_room := Display.GOLD if is_shop else Display.MINT

	# 1. 安全屋地砖背景（黑市暖紫金 vs 常规安全屋深青蓝）
	c.draw_rect(field, Color("110F1B") if is_shop else Color("0A121C"))
	var tile := 88.0
	var y := field.position.y
	var row := 0
	while y < field.end.y:
		var x := field.position.x
		while x < field.end.x:
			var r := Rect2(x + 2, y + 2, tile - 4, tile - 4).intersection(field)
			if r.size.x > 6 and r.size.y > 6:
				var alt := ((int(x / tile) + row) % 2 == 0)
				if is_shop:
					c.draw_rect(r, Color("181426", 0.72) if alt else Color("13101F", 0.55))
					c.draw_rect(r, Color("2E2546", 0.45), false, 1.0)
				else:
					c.draw_rect(r, Color("0F1B29", 0.74) if alt else Color("0B1521", 0.58))
					c.draw_rect(r, Color("1E354A", 0.45), false, 1.0)
			x += tile
		y += tile
		row += 1

	# 中央双分区地垫：黑市时明确分离「冷青全息空投甲板（免费战利品）」与「暖酒红金织商毯（黑市付费摊位）」！
	if is_shop:
		# 上区：冷青色全息战利品空投停机台（仅当还有未领战利品时亮起冷青光带）
		var drop_deck := Rect2(356, 214, 594, 106)
		if not reward_claimed and not rewards.is_empty():
			Display.rounded_box(c, drop_deck, Color("091926", 0.94), Color(Display.CYAN, 0.72), 12, 1.8, true)
			for sx_d in range(372, 932, 26):
				c.draw_line(Vector2(sx_d, drop_deck.position.y + 3), Vector2(sx_d + 10, drop_deck.position.y + 9), Color(Display.CYAN, 0.24), 1.6)
				c.draw_line(Vector2(sx_d, drop_deck.end.y - 9), Vector2(sx_d + 10, drop_deck.end.y - 3), Color(Display.CYAN, 0.24), 1.6)
			Display.pill(c, Rect2(572, 205, 162, 22), Color("072330", 0.98), Display.CYAN)
			c.draw_string(font, Vector2(572, 220), "⚡ 空投战利品", HORIZONTAL_ALIGNMENT_CENTER, 162, 11, Display.CYAN)
		else:
			Display.rounded_box(c, drop_deck, Color("0E1320", 0.55), Color("283446", 0.45), 10, 1.0)
			c.draw_string(font, Vector2(drop_deck.position.x, drop_deck.position.y + 58), "✓ 空投已拾取", HORIZONTAL_ALIGNMENT_CENTER, drop_deck.size.x, 12, Display.DIM)
		# 下区：暖酒红×黄铜金边编织商毯（黑市交易摊位专属暖色调视觉语言）
		var bazaar := Rect2(356, 330, 594, 264)
		Display.rounded_box(c, bazaar, Color("29121C", 0.94), Color("E5A948", 0.82), 14, 2.2, true)
		Display.rounded_box(c, bazaar.grow(-8), Color("331622", 0.68), Color("FFC262", 0.40), 10, 1.2)
		# 地毯左右边缘金色编织流苏装饰
		for ty in range(348, 582, 18):
			c.draw_line(Vector2(bazaar.position.x - 6, ty), Vector2(bazaar.position.x + 1, ty), Color("D99E3D", 0.72), 2.0)
			c.draw_line(Vector2(bazaar.end.x - 1, ty), Vector2(bazaar.end.x + 6, ty), Color("D99E3D", 0.72), 2.0)
		Display.pill(c, Rect2(582, 320, 142, 22), Color("2B1510", 0.98), Display.GOLD)
		c.draw_string(font, Vector2(582, 335), "🛒 黑市货架", HORIZONTAL_ALIGNMENT_CENTER, 142, 11, Display.GOLD)
	else:
		var rug := Rect2(356, 196, 594, 378)
		Display.rounded_box(c, rug, Color("0B1A28", 0.92), Color(Display.CYAN, 0.55), 14, 1.8, true)
		Display.rounded_box(c, rug.grow(-8), Color("0E2233", 0.55), Color(Display.MINT, 0.28), 10, 1.0)

	# 顶部氛围灯带
	for lx in range(int(field.position.x) + 60, int(field.end.x) - 40, 120):
		var glow_col := (Display.GOLD if (lx / 120) % 2 == 0 else Display.IRIS) if is_shop else (Display.MINT if (lx / 120) % 2 == 0 else Display.CYAN)
		c.draw_circle(Vector2(lx, field.position.y + 12), 14.0, Color(glow_col, 0.14))
		c.draw_circle(Vector2(lx, field.position.y + 12), 4.0, glow_col)
	c.draw_rect(field, Color(accent_room, 0.48), false, 1.6)
	Display.brackets(c, field, accent_room, 16.0, 2.0)

	# 2. 顶部区域：黑市商人露娜（以商毯中轴 cx = 653 居中对齐）
	if is_shop:
		var counter := Rect2(519, 174, 268, 25)
		Display.rounded_box(c, counter, Color("261D36"), Color(Display.GOLD, 0.72), 7, 1.6, true)
		c.draw_line(counter.position + Vector2(12, 5), Vector2(counter.end.x - 12, counter.position.y + 5), Color(Display.GOLD, 0.5), 1.8)
		Roster.draw_merchant(c, MERCHANT_POS + Vector2(0, -6), elapsed, 1.08)
		c.draw_string(font, Vector2(553, 192), "黑市军火商 · 露娜", HORIZONTAL_ALIGNMENT_CENTER, 200, 12, Display.GOLD)
		var speech: String = String(arena.shop_speech)
		if speech != "" and float(arena.banner_timer) <= 0.0:
			var sw := clampf(font.get_string_size(speech, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 32.0, 220.0, 490.0)
			var sb := Rect2(653.0 - sw * 0.5, 76.0, sw, 28.0)
			Display.rounded_box(c, sb, Color("131A29", 0.94), Color(Display.GOLD, 0.72), 9, 1.2, true)
			c.draw_string(font, Vector2(sb.position.x, sb.position.y + 19), speech, HORIZONTAL_ALIGNMENT_CENTER, sb.size.x, 12, Display.TEXT)

	# 2.5 左上角全息试枪靶（安全屋与黑市通用，左键验枪 / 按 E 测主动技看实时 DPS）
	var dbox := Rect2(62, 72, 206, 100)
	Display.chamfer_box(c, dbox, Color("0A1422", 0.90), Color(Display.GOLD, 0.55), 10.0, 1.3, Display.GOLD)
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
	c.draw_string(font, Vector2(dbox.position.x, dbox.end.y - 9), "DPS  %.1f" % dps_v, HORIZONTAL_ALIGNMENT_CENTER, dbox.size.x, 12, Display.MINT if dps_v > 0.1 else Display.DIM)

	# 预先解算全场唯一最近交互焦点 active_near，确保任意时刻至多只有 1 个设施高亮，且全部设施视觉格式严格统一！
	var stock: Array = arena.shop_stock if is_shop else []
	var rcost: int = int(arena.shop_refresh_cost)
	var active_near: Dictionary = nearest_interactable(pilot, stock, rcost, is_shop, rewards, reward_claimed)
	var near_kind: String = String(active_near.get("kind", ""))
	var near_idx: int = int(active_near.get("index", -1))

	# 3. 左中实体「武器改装台」（2D 赛博全息工作台立绘，单一焦点高亮 + 统一底栏格式）
	var wb_in_range := (near_kind == "workbench")
	var wb_hov := WORKBENCH_RECT.has_point(mp)
	var wb_accent := Display.MINT
	var wb_bd := wb_accent if wb_in_range else (Color(wb_accent, 0.78) if wb_hov else Color(wb_accent, 0.44))
	Display.chamfer_box(c, WORKBENCH_RECT, Color("0A1624", 0.93), wb_bd, 12.0, 2.0 if wb_in_range else 1.2, wb_accent if wb_in_range else Color(wb_accent, 0.55))
	if wb_in_range:
		Display.brackets(c, WORKBENCH_RECT.grow(2.5), wb_accent, 9.0, 2.0)
	var wbc := WORKBENCH_RECT.get_center()
	Display.chamfer_box(c, Rect2(WORKBENCH_RECT.position.x + 34, WORKBENCH_RECT.position.y + 8, WORKBENCH_RECT.size.x - 68, 22), Color("0B1E2A", 0.96), wb_accent if wb_in_range else Color(wb_accent, 0.62), 6.0, 1.1)
	c.draw_string(font, Vector2(WORKBENCH_RECT.position.x, WORKBENCH_RECT.position.y + 23), "武器改装台", HORIZONTAL_ALIGNMENT_CENTER, WORKBENCH_RECT.size.x, 12, wb_accent)
	Roster.draw_workbench(c, wbc + Vector2(0.0, 0.0), 130.0, elapsed, wb_in_range or wb_hov)
	var wb_cta := Rect2(WORKBENCH_RECT.position.x + 18, WORKBENCH_RECT.end.y - 34, WORKBENCH_RECT.size.x - 36, 26)
	Display.chamfer_box(c, wb_cta, wb_accent if wb_in_range else Color("0E1A28", 0.92), wb_accent if wb_in_range else Color(wb_accent, 0.34), 6.0, 1.2)
	c.draw_string(font, Vector2(wb_cta.position.x, wb_cta.position.y + 18), "[F] 打开改装" if wb_in_range else "靠近按 F 打开", HORIZONTAL_ALIGNMENT_CENTER, wb_cta.size.x, 11, Display.BASE if wb_in_range else Display.DIM)

	# 3.5 左下实体「试制制作台」（仅黑市开放，与改装台采用完全一致的卡片、标题与底栏视觉规范！）
	var fs_in_range := is_shop and (near_kind == "forge_station")
	var fs_hov := is_shop and FORGE_STATION_RECT.has_point(mp)
	if is_shop:
		var fs_accent := Display.IRIS
		var fs_bd := fs_accent if fs_in_range else (Color(fs_accent, 0.78) if fs_hov else Color(fs_accent, 0.44))
		Display.chamfer_box(c, FORGE_STATION_RECT, Color("130D24", 0.94), fs_bd, 12.0, 2.0 if fs_in_range else 1.2, fs_accent if fs_in_range else Color(fs_accent, 0.55))
		if fs_in_range:
			Display.brackets(c, FORGE_STATION_RECT.grow(2.5), fs_accent, 9.0, 2.0)
		var fsc := FORGE_STATION_RECT.get_center()
		Display.chamfer_box(c, Rect2(FORGE_STATION_RECT.position.x + 34, FORGE_STATION_RECT.position.y + 8, FORGE_STATION_RECT.size.x - 68, 22), Color("1B1232", 0.96), fs_accent if fs_in_range else Color(fs_accent, 0.62), 6.0, 1.1)
		c.draw_string(font, Vector2(FORGE_STATION_RECT.position.x, FORGE_STATION_RECT.position.y + 23), "试制制作台", HORIZONTAL_ALIGNMENT_CENTER, FORGE_STATION_RECT.size.x, 12, fs_accent)
		Roster.draw_forge_station(c, fsc + Vector2(0.0, -2.0), 132.0, elapsed, fs_in_range or fs_hov)
		var fs_cta := Rect2(FORGE_STATION_RECT.position.x + 18, FORGE_STATION_RECT.end.y - 34, FORGE_STATION_RECT.size.x - 36, 26)
		Display.chamfer_box(c, fs_cta, fs_accent if fs_in_range else Color("17122A", 0.92), fs_accent if fs_in_range else Color(fs_accent, 0.34), 6.0, 1.2)
		c.draw_string(font, Vector2(fs_cta.position.x, fs_cta.position.y + 18), "[F] 打开制作台" if fs_in_range else "靠近按 F 打开", HORIZONTAL_ALIGNMENT_CENTER, fs_cta.size.x, 11, Display.BASE if fs_in_range else Display.DIM)

	# 4. 右侧实体「下一回合跃迁传送门」+ 顶部下波情报预告卡（帮助玩家在进门前针对性改装！）
	var next_w := int(arena.wave) + 1
	var intel_txt := "▸ 下波 · 常规战区"
	var intel_col := Display.CYAN
	if arena.is_boss_wave(next_w):
		var bid := String(arena.boss_id_for_wave(next_w))
		var bname := String(Roster.BOSS_ARCHETYPES.get(bid, {}).get("name", "首领"))
		intel_txt = "⚠ 首领 · " + bname
		intel_col = Display.RED
	elif arena.is_midboss_wave(next_w):
		intel_txt = "⚔ 指挥官遭遇战"
		intel_col = Display.GOLD
	var intel_r := Rect2(PORTAL_RECT.position.x - 8, PORTAL_RECT.position.y - 34, PORTAL_RECT.size.x + 16, 26)
	Display.chamfer_box(c, intel_r, Color("0A1220", 0.94), Color(intel_col, 0.78), 6.0, 1.2, intel_col)
	c.draw_string(font, Vector2(intel_r.position.x, intel_r.position.y + 17), intel_txt, HORIZONTAL_ALIGNMENT_CENTER, intel_r.size.x, 11, intel_col)

	var pt_in_range := (near_kind == "portal")
	var pt_hov := PORTAL_RECT.has_point(mp)
	var pt_accent := Display.MINT
	Display.chamfer_box(c, PORTAL_RECT, Color("0B1C22", 0.93), pt_accent if pt_in_range else (Color(pt_accent, 0.78) if pt_hov else Color(pt_accent, 0.44)), 12.0, 2.0 if pt_in_range else 1.2, pt_accent if pt_in_range else Color(pt_accent, 0.55))
	if pt_in_range:
		Display.brackets(c, PORTAL_RECT.grow(2.5), pt_accent, 9.0, 2.0)
	var pc := PORTAL_RECT.get_center() + Vector2(0, -10)
	c.draw_circle(pc, 46.0, Color(pt_accent, 0.16 if pt_in_range else 0.08))
	c.draw_arc(pc, 46.0, elapsed * 2.2, elapsed * 2.2 + TAU * 0.78, 32, pt_accent, 2.8, true)
	c.draw_arc(pc, 32.0, -elapsed * 3.1, -elapsed * 3.1 + TAU * 0.65, 24, Display.CYAN, 2.0, true)
	c.draw_circle(pc, 12.0 + sin(elapsed * 5.0) * 2.0, Color("D4FFF6", 0.85))
	Display.chamfer_box(c, Rect2(PORTAL_RECT.position.x + 24, PORTAL_RECT.position.y + 8, PORTAL_RECT.size.x - 48, 22), Color("0A1F24", 0.96), pt_accent if pt_in_range else Color(pt_accent, 0.62), 6.0, 1.1)
	c.draw_string(font, Vector2(PORTAL_RECT.position.x, PORTAL_RECT.position.y + 23), "跃迁传送门", HORIZONTAL_ALIGNMENT_CENTER, PORTAL_RECT.size.x, 12, pt_accent)
	var pt_cta := Rect2(PORTAL_RECT.position.x + 18, PORTAL_RECT.end.y - 34, PORTAL_RECT.size.x - 36, 26)
	Display.chamfer_box(c, pt_cta, pt_accent if pt_in_range else Color("0E1A28", 0.92), pt_accent if pt_in_range else Color(pt_accent, 0.34), 6.0, 1.2)
	var pt_lbl := "[F] 第 %d 波 →" % next_w if pt_in_range else "靠近进入第 %d 波" % next_w
	c.draw_string(font, Vector2(pt_cta.position.x, pt_cta.position.y + 18), pt_lbl, HORIZONTAL_ALIGNMENT_CENTER, pt_cta.size.x, 11, Display.BASE if pt_in_range else Display.DIM)

	# 5. 场景内实体「3 选 1 掉落战利品底座」+ 黑市商品（严格以单一最近目标 active_near 为准，杜绝高亮与 F/底栏不一致！）
	var focus_card := {}
	if is_shop and (fs_in_range or (fs_hov and near_kind == "")):
		focus_card = {
			"kind": "forge_station", "in_range": fs_in_range, "can_buy": true, "color": Display.IRIS,
			"head": "[试制工坊] 实体试制制作台  ·  仅此处合成永久试制芯片",
			"body": "合成消耗引用模块与信用点；紫色万能核心替代独有效果并可 1:1 抵扣任意缺失模块。",
			"cta": "[F / 点击] 打开" if fs_in_range else "需走近打开"
		}
	if not reward_claimed and not rewards.is_empty():
		var lspots := loot_spots(is_shop)
		if not is_shop:
			Display.pill(c, Rect2(574, 228, 158, 24), Color("082230", 0.96), Color(Display.CYAN, 0.82))
			c.draw_string(font, Vector2(574, 244), "⚡ 空投战利品", HORIZONTAL_ALIGNMENT_CENTER, 158, 11, Display.CYAN)
		for li in mini(rewards.size(), lspots.size()):
			var ch: Dictionary = rewards[li]
			var subtitle := String(ch.get("short_subtitle", ch.subtitle))
			var notice := Roster.reward_cap_notice(arena.board, arena.blueprints, ch, int(arena.wildcard_cores))
			var lp: Vector2 = lspots[li]
			var col: Color = ch.color
			var is_once: bool = bool(ch.get("single_use", false))
			var in_r := (near_kind == "loot" and near_idx == li)
			var half := Vector2(82, 54) if not is_shop else Vector2(78, 32)
			var pad := Rect2(lp - half, half * 2.0)
			var hov := pad.has_point(mp)
			if in_r:
				focus_card = {
					"kind": "loot", "in_range": true, "color": col,
					"head": "[免费空投 · %s] %s  ·  %s" % [String(ch.rarity), String(ch.title), subtitle],
					"notice": notice, "body": String(ch.desc),
					"cta": "[F / 点击] 免费拾取"
				}
			elif hov and focus_card.is_empty():
				focus_card = {
					"kind": "loot", "in_range": false, "color": col,
					"head": "[免费空投 · %s] %s  ·  %s" % [String(ch.rarity), String(ch.title), subtitle],
					"notice": notice, "body": String(ch.desc),
					"cta": "需走近拾取"
				}
			# 独特「六角全息空投舱」造型（绝不与黑市方形木金摊位撞脸！）
			var pod_center := lp + Vector2(0.0, 10.0 if not is_shop else 4.0)
			_draw_hex_pod(c, pod_center, 66.0 if not is_shop else 58.0, 26.0 if not is_shop else 19.0, Display.CYAN if not is_once else col, in_r or hov, elapsed)
			if in_r:
				Display.brackets(c, pad, Display.CYAN, 9.0, 2.2)
			var rpill := Rect2(lp.x - 76, pad.position.y - 4 if not is_shop else pad.position.y - 6, 152, 17)
			Display.pill(c, rpill, Color("07202C", 0.96) if not is_once else Color("241238", 0.96), col)
			c.draw_string(font, Vector2(rpill.position.x, rpill.position.y + 12.5), notice.badge if notice.badge != "" else "免费 · " + String(ch.rarity), HORIZONTAL_ALIGNMENT_CENTER, rpill.size.x, 10, Display.GOLD if notice.warn else col)
			var bob := sin(elapsed * 4.2 + float(li) * 1.3) * 3.0
			var ip_icon := lp + Vector2(0, (-12.0 if not is_shop else -6.0) + bob)
			var loot_part := String(ch.parts[0]) if (ch.has("parts") and ch.parts is Array and not ch.parts.is_empty()) else ""
			_draw_loot_icon(c, ip_icon, String(ch.kind), col, is_once, loot_part)
			if not is_shop:
				c.draw_string(font, Vector2(pad.position.x + 4, lp.y + 20), String(ch.title), HORIZONTAL_ALIGNMENT_CENTER, pad.size.x - 8, 12, Display.TEXT if in_r else Display.CYAN)
				c.draw_string(font, Vector2(pad.position.x + 4, lp.y + 37), subtitle, HORIZONTAL_ALIGNMENT_CENTER, pad.size.x - 8, 10, Display.GOLD if is_once else Display.TEXT)
				if in_r:
					c.draw_string(font, Vector2(pad.position.x + 4, pad.end.y - 4), "[F] 拾取", HORIZONTAL_ALIGNMENT_CENTER, pad.size.x - 8, 10, Display.MINT)
			else:
				var title_bar := Rect2(lp.x - 68, pad.end.y - 16, 136, 17)
				Display.rounded_box(c, title_bar, Color("071A26", 0.92), Display.CYAN if in_r else Color(col, 0.55), 5, 1.0)
				c.draw_string(font, Vector2(title_bar.position.x, title_bar.position.y + 13), String(ch.title) + (" · F拾" if in_r else ""), HORIZONTAL_ALIGNMENT_CENTER, title_bar.size.x, 10, Display.TEXT if in_r else Display.CYAN)
	elif not is_shop:
		var done_box := Rect2(520, 356, 266, 48)
		Display.chamfer_box(c, done_box, Color("0D1C2A", 0.85), Color(Display.MINT, 0.38), 9.0, 1.2)
		c.draw_string(font, Vector2(done_box.position.x, done_box.position.y + 30), "✓ 战利品已拾取", HORIZONTAL_ALIGNMENT_CENTER, done_box.size.x, 15, Display.MINT)

	# 6. 黑市地上陈列的 5 件实体商品 + 刷新货架底座（仅黑市波次显示，严格以 active_near 为单一交互焦点）
	if is_shop:
		var rec: Dictionary = arena.shop_advisor
		var rec_idx: int = int(rec.get("index", -1))
		for i in stock.size():
			var it: Dictionary = stock[i]
			var ip: Vector2 = it.pos
			var col: Color = it.color
			var sold: bool = bool(it.sold)
			var notice := item_cap_notice(arena.board, arena.blueprints, it, int(arena.wildcard_cores))
			var is_rec := (not sold and i == rec_idx)
			var in_r := (not sold and near_kind == "item" and near_idx == i)
			var hov := (not sold and mp.distance_to(ip) < 52.0)
			var hp_trade := required_hp(it) > 0.0
			var short_hp: bool = hp_trade and float(arena.player_hp) < required_hp(it)
			var req_max_hp := required_max_hp(it)
			var short_max_hp: bool = req_max_hp > 0.0 and float(arena.player_max_hp) < req_max_hp
			var titan_full: bool = String(it.kind) == "hp_to_dmg" and arena.titan_stack_count() >= Roster.TITAN_MAX_STACKS
			var is_bp := String(it.kind) == "blueprint"
			var craft_st: Dictionary = arena.blueprint_craft_status(it.spec) if is_bp else {}
			var can_buy: bool = bool(craft_st.ok) if is_bp else (not short_hp and not short_max_hp and not titan_full and credits >= int(it.price))
			var price_text := price_label(it)
			var price_color: Color = (Color("E07A92") if short_hp else Display.RED) if hp_trade else ((Display.IRIS if can_buy else Display.RED) if is_bp else (Display.GOLD if can_buy else Display.RED))
			var shortage := ("缺 " + String(craft_st.reason)) if is_bp else ("已达上限 5/5" if titan_full else ("需上限 ≥ %d" % ceili(req_max_hp) if short_max_hp else ("需 ≥ %d HP" % ceili(required_hp(it)) if short_hp else "信用点不足")))
			if in_r or (hov and not bool(focus_card.get("in_range", false))):
				var head_tag := "🤖 ECHO 推荐 · " if is_rec else ""
				var cta := ("[F / 点击] 合成" if is_bp else "[F / 点击] 购买") if in_r else ("需走近合成" if is_bp else "需走近购买")
				focus_card = {
					"kind": "item", "in_range": in_r, "can_buy": can_buy,
					"color": price_color if hp_trade else (Display.CYAN if is_rec else col),
					"head": "%s[%s] %s   ·   %s" % [head_tag, String(it.tag), String(it.name), price_text],
					"notice": notice, "body": ("ECHO 点评：" + String(rec.get("reason", ""))) if is_rec else String(it.desc),
					"cta": cta if can_buy else ("已持有" if is_bp and bool(craft_st.get("already_owned", false)) else shortage)
				}
			# 暖木色×黄铜镶边黑市摊位货箱（带顶部遮阳金纹与挂牌价签，与上方冷青六角空投舱形成鲜明对比！）
			var pad := Rect2(ip.x - 56, ip.y - 26, 112, 54)
			var crate_bg := Color("2A1916", 0.95) if not sold else Color("171115", 0.62)
			var crate_bd := Display.GOLD if in_r else (Display.CYAN if is_rec else (Color("E6AC4E", 0.85) if hov else (Color("B88038", 0.72) if not sold else Display.BORDER)))
			Display.rounded_box(c, pad, crate_bg, crate_bd, 7, 2.2 if (in_r or is_rec) else 1.4, not sold)
			if not sold:
				# 顶部黄铜饰带与四角铆钉
				c.draw_rect(Rect2(pad.position.x + 3, pad.position.y + 3, pad.size.x - 6, 7), Color("5C361E", 0.88))
				c.draw_line(Vector2(pad.position.x + 3, pad.position.y + 10), Vector2(pad.end.x - 3, pad.position.y + 10), Color("E5AC4C", 0.65), 1.2)
				for rx_n in [pad.position.x + 6, pad.end.x - 6]:
					c.draw_circle(Vector2(rx_n, pad.end.y - 6), 1.8, Color("D99E42", 0.75))
			if in_r:
				Display.brackets(c, pad.grow(3.0), Display.GOLD, 8.0, 2.0)
			if not sold and (notice.badge != "" or is_rec):
				var rpill := Rect2(ip.x - 76, ip.y - 45, 152, 18)
				var tag_color := Display.GOLD if notice.warn else Display.CYAN
				Display.pill(c, rpill, Color("0A2430", 0.96), tag_color)
				c.draw_string(font, rpill.position + Vector2(0, 13), notice.badge if notice.badge != "" else "🤖 ECHO 推荐", HORIZONTAL_ALIGNMENT_CENTER, rpill.size.x, 10, tag_color)
			if sold:
				c.draw_string(font, Vector2(pad.position.x, ip.y + 6), "已售罄", HORIZONTAL_ALIGNMENT_CENTER, pad.size.x, 12, Display.DIM)
				continue
			var bob_y := sin(elapsed * 4.2 + float(i) * 1.1) * 2.4
			var icon_p := ip + Vector2(0, -1 + bob_y)
			var shop_part := String(it.get("part", ""))
			_draw_loot_icon(c, icon_p, String(it.kind), col, bool(it.get("single_use", false)), shop_part)
			c.draw_string(font, Vector2(ip.x - 68, ip.y + 41), String(it.name), HORIZONTAL_ALIGNMENT_CENTER, 136, 11, Display.TEXT if in_r else Color("F4DFC0"))
			var tag_width := 140.0 if short_hp else (106.0 if is_bp else 84.0)
			var tag_r := Rect2(ip.x - tag_width * 0.5, ip.y + 46, tag_width, 19)
			Display.rounded_box(c, tag_r, Color("241538", 0.96) if (is_bp and can_buy) else (Color("3A240A", 0.96) if can_buy and not hp_trade else Color("2D1219", 0.94)), price_color, 5, 1.3)
			var tag_text := price_text + (" · " + shortage if short_hp else "")
			c.draw_string(font, tag_r.position + Vector2(0, 14), tag_text, HORIZONTAL_ALIGNMENT_CENTER, tag_width, 11, price_color)

		# 刷新货架底座
		var r_in_r := (near_kind == "refresh")
		var r_hov := mp.distance_to(REFRESH_POS) < 52.0
		if r_in_r:
			var r_ok_c := credits >= rcost
			focus_card = {
				"kind": "refresh", "in_range": true, "can_buy": r_ok_c, "color": Display.CYAN,
				"head": "[黑市服务] 刷新全部 5 件货架商品  ·  🪙 %d G" % rcost,
				"body": "重新从星港调拨一批弹道芯片、枪械件、强化核心与传说/紫晶蓝图。",
				"cta": "[F / 点击] 刷新" if r_ok_c else "信用点不足"
			}
		elif r_hov and not bool(focus_card.get("in_range", false)):
			var r_ok_h := credits >= rcost
			focus_card = {
				"kind": "refresh", "in_range": false, "can_buy": r_ok_h, "color": Display.CYAN,
				"head": "[黑市服务] 刷新全部 5 件货架商品  ·  🪙 %d G" % rcost,
				"body": "重新从星港调拨一批弹道芯片、枪械件、强化核心与传说/紫晶蓝图。",
				"cta": "需走近刷新"
			}
		var rpad := Rect2(REFRESH_POS.x - 56, REFRESH_POS.y - 26, 112, 54)
		Display.rounded_box(c, rpad, Color("261A16", 0.95), Display.GOLD if r_in_r else Color("C89242", 0.72), 7, 2.0 if r_in_r else 1.3, r_in_r)
		c.draw_rect(Rect2(rpad.position.x + 3, rpad.position.y + 3, rpad.size.x - 6, 7), Color("5C361E", 0.85))
		if r_in_r:
			Display.brackets(c, rpad.grow(3.0), Display.GOLD, 8.0, 2.0)
		c.draw_arc(REFRESH_POS + Vector2(0, 1), 12.0, elapsed * 2.5, elapsed * 2.5 + TAU * 0.78, 18, Display.GOLD, 2.4, true)
		c.draw_string(font, Vector2(REFRESH_POS.x - 60, REFRESH_POS.y + 41), "刷新黑市货架", HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Display.GOLD)
		var rtag := Rect2(REFRESH_POS.x - 38, REFRESH_POS.y + 46, 76, 19)
		var r_ok := credits >= rcost
		Display.rounded_box(c, rtag, Color("3A240A", 0.96) if r_ok else Color("2D1219", 0.94), Display.GOLD if r_ok else Display.RED, 5, 1.3)
		c.draw_string(font, Vector2(rtag.position.x, rtag.position.y + 14), "🪙 %d G" % rcost, HORIZONTAL_ALIGNMENT_CENTER, rtag.size.x, 11, Display.GOLD if r_ok else Display.RED)

	# 7. 远处点击未达交互范围时的动态指引线与光圈脉冲
	if float(arena.interact_ping_t) > 0.0:
		var pt_t: float = clampf(float(arena.interact_ping_t) / 1.1, 0.0, 1.0)
		var pp: Vector2 = arena.interact_ping_pos
		c.draw_dashed_line(pilot, pp, Color(Display.GOLD, pt_t * 0.78), 2.0, 8.0)
		c.draw_arc(pp, 26.0 + (1.0 - pt_t) * 28.0, 0.0, TAU, 28, Color(Display.GOLD, pt_t * 0.92), 2.4, true)

	# 8. 底部信息与靠近交互浮窗卡（统一斜切赛博风格，自动两行折行）
	if not focus_card.is_empty():
		var card := Rect2(356, 604, 594, 78)
		var fcol: Color = focus_card.color
		var in_r: bool = bool(focus_card.get("in_range", false))
		var can_act: bool = in_r and bool(focus_card.get("can_buy", true))
		Display.chamfer_box(c, card, Color("09111E", 0.96), fcol if in_r else Color(fcol, 0.55), 10.0, 1.5, fcol if in_r else Color.TRANSPARENT)
		c.draw_string(font, Vector2(card.position.x + 16, card.position.y + 21), String(focus_card.head), HORIZONTAL_ALIGNMENT_LEFT, 424, 13, fcol)
		var body_s := String(focus_card.body)
		var cap_info: Dictionary = focus_card.get("notice", {})
		var has_cap_badge: bool = cap_info.get("badge", "") != ""
		if has_cap_badge:
			body_s = cap_info.detail
			var npill := Rect2(card.end.x - 148, card.position.y + 7, 136, 18)
			Display.pill(c, npill, Color("2B1F09", 0.96), Color(Display.GOLD, 0.84))
			c.draw_string(font, Vector2(npill.position.x, npill.position.y + 13), cap_info.badge, HORIZONTAL_ALIGNMENT_CENTER, npill.size.x, 10, Display.GOLD)
		var l1 := ""
		var l2 := ""
		for ch_c in body_s:
			if l2 == "" and font.get_string_size(l1 + ch_c, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= 424.0:
				l1 += ch_c
			else:
				l2 += ch_c
		c.draw_string(font, Vector2(card.position.x + 16, card.position.y + 44), l1, HORIZONTAL_ALIGNMENT_LEFT, 424, 11, Display.TEXT)
		if l2 != "":
			c.draw_string(font, Vector2(card.position.x + 16, card.position.y + 62), l2, HORIZONTAL_ALIGNMENT_LEFT, 424, 11, Display.DIM)
		var bpill := Rect2(card.end.x - 138, card.position.y + (31 if has_cap_badge else 22), 122, 34)
		var btn_fill := (Display.MINT if String(focus_card.kind) == "loot" else Display.GOLD) if can_act else (Color("172230") if not in_r else Color("2A161D"))
		var btn_bd := (Display.MINT if String(focus_card.kind) == "loot" else Display.GOLD) if can_act else (Display.GOLD if not in_r else Display.RED)
		Display.chamfer_box(c, bpill, btn_fill, btn_bd, 7.0, 1.2)
		c.draw_string(font, Vector2(bpill.position.x, bpill.position.y + 22), String(focus_card.cta), HORIZONTAL_ALIGNMENT_CENTER, bpill.size.x, 12, Display.BASE if can_act else (Display.GOLD if not in_r else Display.RED))
