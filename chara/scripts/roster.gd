extends RefCounted

# 角色配置、难度词条（1-5 级正负面效果）、地图美术主题与 3 选 1 奖励池。
# 角色预留 sprite_path / portrait_path 字段，后续可直接替换为二次元小人立绘与帧动画。

const CHARACTERS := [
	{
		"id": "vanguard",
		"name": "零式 · 霓虹",
		"codename": "VANGUARD-01",
		"role": "均衡突击",
		"desc": "稳健的全能机师，兼顾机动与生存。开局自带额外「加速」芯片，适合实体弹与激光双修。",
		"accent": Color("4FEAC8"),
		"secondary": Color("65AEFF"),
		"hair_color": Color("68F2D6"),
		"default_gun": 0,
		"max_hp": 120.0,
		"move_speed": 265.0,
		"bonus_watts": 0,
		"reload_mult": 1.0,
		"damage_mult": 1.0,
		"starter_parts": ["加速"],
		"sprite_path": "",
		"portrait_path": ""
	},
	{
		"id": "prism",
		"name": "星织 · 棱镜",
		"codename": "PRISM-07",
		"role": "光学特化",
		"desc": "专注高能光路构筑的战术观测员。核心供电上限 +3 W，默认主手为「星弧」激光枪。",
		"accent": Color("B38CFF"),
		"secondary": Color("5DEAFF"),
		"hair_color": Color("CBA8FF"),
		"default_gun": 1,
		"max_hp": 105.0,
		"move_speed": 255.0,
		"bonus_watts": 3,
		"reload_mult": 0.95,
		"damage_mult": 1.05,
		"starter_parts": ["偏折", "穿透"],
		"sprite_path": "",
		"portrait_path": ""
	},
	{
		"id": "striker",
		"name": "绯刃 · 过载",
		"codename": "STRIKER-09",
		"role": "高机动爆发",
		"desc": "极限输出型突击手。移速与换弹大幅加快、伤害 +12%，但护甲较薄，依赖走位与掩体。",
		"accent": Color("FF7184"),
		"secondary": Color("FFC262"),
		"hair_color": Color("FF8B9A"),
		"default_gun": 0,
		"max_hp": 85.0,
		"move_speed": 305.0,
		"bonus_watts": 1,
		"reload_mult": 0.82,
		"damage_mult": 1.12,
		"starter_parts": ["爆炸"],
		"sprite_path": "",
		"portrait_path": ""
	}
]

const DIFFICULTIES := [
	{
		"level": 1,
		"name": "Ⅰ · 标准演习",
		"tag": "入门推荐",
		"pros": ["自身最大护甲 +20", "回合结束额外回复 30 点护甲", "击破掉落率 22%"],
		"cons": ["敌方维持基础血量与弹速", "第 5 回合 Boss 标准弹幕"],
		"player_hp_bonus": 20.0,
		"player_watts_bonus": 0,
		"player_dmg_mult": 1.0,
		"wave_heal": 30.0,
		"drop_chance": 0.22,
		"enemy_hp_mult": 1.0,
		"enemy_speed_mult": 1.0,
		"enemy_fire_mult": 1.0,
		"enemy_dmg_mult": 1.0,
		"extra_enemies": 0,
		"extra_starter_chips": 0,
		"color": Color("4FEAC8")
	},
	{
		"level": 2,
		"name": "Ⅱ · 高压协议",
		"tag": "进阶对抗",
		"pros": ["供电上限 +2 W", "开局随机赠送 1 枚弹道芯片", "击破掉落率提升至 28%"],
		"cons": ["敌方耐久 +22%，弹速 +12%", "敌方攻击频率提高 12%"],
		"player_hp_bonus": 0.0,
		"player_watts_bonus": 2,
		"player_dmg_mult": 1.04,
		"wave_heal": 22.0,
		"drop_chance": 0.28,
		"enemy_hp_mult": 1.22,
		"enemy_speed_mult": 1.12,
		"enemy_fire_mult": 1.12,
		"enemy_dmg_mult": 1.1,
		"extra_enemies": 1,
		"extra_starter_chips": 1,
		"color": Color("65AEFF")
	},
	{
		"level": 3,
		"name": "Ⅲ · 过载频段",
		"tag": "战术高压",
		"pros": ["供电上限 +3 W，武器伤害 +10%", "击破掉落率 34%，高概率出枪械配件"],
		"cons": ["敌方耐久 +45%，伤害 +20%", "每波增派 1 台单位，狙击预警缩短"],
		"player_hp_bonus": 0.0,
		"player_watts_bonus": 3,
		"player_dmg_mult": 1.10,
		"wave_heal": 18.0,
		"drop_chance": 0.34,
		"enemy_hp_mult": 1.45,
		"enemy_speed_mult": 1.20,
		"enemy_fire_mult": 1.24,
		"enemy_dmg_mult": 1.2,
		"extra_enemies": 1,
		"extra_starter_chips": 1,
		"color": Color("FFC262")
	},
	{
		"level": 4,
		"name": "Ⅳ · 裂变灾域",
		"tag": "高危挑战",
		"pros": ["供电上限 +4 W，武器伤害 +18%", "开局获赠 2 枚芯片，掉落率 40%"],
		"cons": ["敌方耐久 +75%，伤害 +35%", "每波增派 2 台单位，Boss 弹幕加密"],
		"player_hp_bonus": -5.0,
		"player_watts_bonus": 4,
		"player_dmg_mult": 1.18,
		"wave_heal": 15.0,
		"drop_chance": 0.40,
		"enemy_hp_mult": 1.75,
		"enemy_speed_mult": 1.28,
		"enemy_fire_mult": 1.36,
		"enemy_dmg_mult": 1.35,
		"extra_enemies": 2,
		"extra_starter_chips": 2,
		"color": Color("FF9A52")
	},
	{
		"level": 5,
		"name": "Ⅴ · 深渊过载",
		"tag": "极限过载",
		"pros": ["供电上限 +6 W，武器伤害 +26%", "开局获赠 2 枚芯片，击破掉落率 48%"],
		"cons": ["敌方耐久翻倍（+105%），伤害 +50%", "高密度敌群 + Boss 狂暴弹幕"],
		"player_hp_bonus": -10.0,
		"player_watts_bonus": 6,
		"player_dmg_mult": 1.26,
		"wave_heal": 12.0,
		"drop_chance": 0.48,
		"enemy_hp_mult": 2.05,
		"enemy_speed_mult": 1.36,
		"enemy_fire_mult": 1.48,
		"enemy_dmg_mult": 1.5,
		"extra_enemies": 2,
		"extra_starter_chips": 2,
		"color": Color("FF5A78")
	}
]

# 告别单调靶场网格：三套科幻工业/生态反应堆/红警核心战场视觉主题
const MAP_THEMES := [
	{
		"name": "SECTOR 01 · 苍蓝冷凝甲板",
		"floor_a": Color("0A141E"),
		"floor_b": Color("0E1B28"),
		"plate_line": Color("1C3347"),
		"conduit": Color("31C7B8"),
		"hazard": Color("D8A648"),
		"wall_fill": Color("152435"),
		"wall_top": Color("223A52"),
		"wall_edge": Color("4FEAC8"),
		"ambient": Color("173952")
	},
	{
		"name": "SECTOR 02 · 琥珀工业熔炉",
		"floor_a": Color("14100E"),
		"floor_b": Color("1B1512"),
		"plate_line": Color("352821"),
		"conduit": Color("FF9E4F"),
		"hazard": Color("FFC262"),
		"wall_fill": Color("251B17"),
		"wall_top": Color("382923"),
		"wall_edge": Color("FFB05C"),
		"ambient": Color("462516")
	},
	{
		"name": "SECTOR 03 · 紫晶主脑核心",
		"floor_a": Color("100B18"),
		"floor_b": Color("171024"),
		"plate_line": Color("2D2044"),
		"conduit": Color("B57BFF"),
		"hazard": Color("FF6482"),
		"wall_fill": Color("201633"),
		"wall_top": Color("32234F"),
		"wall_edge": Color("CA82FF"),
		"ambient": Color("381952")
	}
]

const CUSTOM_BLUEPRINTS := [
	{"name":"棱镜","watts":4,"desc":"三分叉 42° 棱镜，激光支路 1.3× 速射。","spec":{"name":"棱镜","watts":4,"steps":[{"op":"split","count":3,"angle":42,"ratio":0.45}]}},
	{"name":"星环","watts":4,"desc":"星形主弹/光束 + 终结 5 颗环绕小星星。","spec":{"name":"星环","watts":4,"steps":[{"op":"star"},{"op":"ammo","cost":2},{"op":"orbit","count":5,"radius":60,"rpm":100,"seconds":1.2,"ratio":0.35}]}},
	{"name":"折光追击","watts":6,"desc":"棱镜三分叉后各自高速扫射索敌。","spec":{"name":"折光追击","watts":6,"steps":[{"op":"split","count":3,"angle":48,"ratio":0.45},{"op":"seek"}]}},
	{"name":"紫晶裂变","watts":8,"desc":"红蓝光幕交汇融合成穿透反弹的高爆紫弹/紫光束。","spec":{"name":"紫晶裂变","watts":8,"steps":[{"op":"trail","tone":"dual"},{"op":"fusion","contact":"cross","scope":"pair","gain":1.6,"range_scale":3.5},{"op":"blast"}]}},
	{"name":"极光折跃","watts":5,"desc":"1.6× 提速斜切绕柱后持续索敌并在掩体后爆裂。","spec":{"name":"极光折跃","watts":5,"steps":[{"op":"speed","factor":1.6},{"op":"turn","degrees":-18},{"op":"seek"},{"op":"blast"}]}},
	{"name":"双星超新星","watts":7,"desc":"双星红蓝触尾融合成高能紫星，终结绽放 4 颗环绕星芒。","spec":{"name":"双星超新星","watts":7,"steps":[{"op":"star"},{"op":"trail","tone":"dual"},{"op":"fusion","contact":"touch","scope":"pair","gain":1.8,"range_scale":3.5},{"op":"orbit","count":4,"radius":56,"rpm":120,"seconds":1.1,"ratio":0.35}]}}
]

static func theme_for_wave(wave: int) -> Dictionary:
	if wave >= 5:
		return MAP_THEMES[2]
	if wave >= 3:
		return MAP_THEMES[1]
	return MAP_THEMES[0]

static func build_rewards(board, rng: RandomNumberGenerator, wave: int) -> Array:
	var pool := []
	# 1. 弹道芯片组合包（优先发尚未囤满 3 枚的模块，避免浪费掉落）
	var all_flight := ["分裂","加速","索敌","爆炸","命散","重弹","偏折","延时","减速"]
	var flight_picks := []
	for p in all_flight:
		if int(board.owned.get(p, 0)) < 3:
			flight_picks.append(p)
	if flight_picks.is_empty():
		flight_picks = all_flight
	var f1: String = flight_picks[rng.randi() % flight_picks.size()]
	var f2: String = flight_picks[rng.randi() % flight_picks.size()]
	if flight_picks.size() > 1 and f2 == f1:
		f2 = flight_picks[(flight_picks.find(f1) + 1) % flight_picks.size()]
	pool.append({
		"kind": "flight_pack",
		"rarity": "稀有",
		"color": Color("4FEAC8"),
		"title": "弹道芯片补给",
		"subtitle": "%s ×1  +  %s ×1" % [f1, f2],
		"desc": "将两枚弹道芯片加入仓库，可在整备阶段自由装入两把武器（同款每枪限 3 枚）。",
		"parts": [f1, f2]
	})
	# 2. 枪械组件 + 修复（优先发尚未持有的枪械配件）
	var all_gun := ["穿透","高速","速射","慢射","扩容","快换","扇射","并排","收束","尾弹","首击"]
	var gun_picks := []
	for p in all_gun:
		if int(board.owned.get(p, 0)) < 1:
			gun_picks.append(p)
	if gun_picks.is_empty():
		gun_picks = all_gun
	var g1: String = gun_picks[rng.randi() % gun_picks.size()]
	pool.append({
		"kind": "gun_and_heal",
		"rarity": "精良",
		"color": Color("65AEFF"),
		"title": "枪械改装 + 维护",
		"subtitle": "%s ×1  +  回复 35 护甲" % g1,
		"desc": "获得枪械内部组件并立刻修复机体护甲，适合稳扎稳打推进。",
		"parts": [g1],
		"heal": 35.0
	})
	# 3. 电源超频 / 最大护甲提升
	pool.append({
		"kind": "overclock",
		"rarity": "史诗",
		"color": Color("FFC262"),
		"title": "反应堆超频",
		"subtitle": "供电上限 +3 W  ·  伤害 +10%",
		"desc": "永久提升本局所有核心的供电上限，并强化全部武器的基础出力。",
		"watts": 3,
		"dmg_mult": 0.10
	})
	# 4. 机体扩容 + 全面修复
	pool.append({
		"kind": "armor_kit",
		"rarity": "精良",
		"color": Color("5DEAFF"),
		"title": "纳米装甲修复",
		"subtitle": "最大护甲 +25  ·  立即回血 55",
		"desc": "大幅增强容错率，备战后续高危回合与第 5 回合 Boss 战。",
		"max_hp": 25.0,
		"heal": 55.0
	})
	# 5. 试制芯片蓝图（每回合高概率刷出 1 枚强力联动试制件！）
	var bp: Dictionary = CUSTOM_BLUEPRINTS[rng.randi() % CUSTOM_BLUEPRINTS.size()]
	pool.append({
		"kind": "blueprint",
		"rarity": "传说",
		"color": Color("B38CFF"),
		"title": "试制芯片 · " + bp.name,
		"subtitle": "%d W 联动模组 · 立刻入库" % bp.watts,
		"desc": bp.desc + "（选择后将在整备页提供一键试装按钮）",
		"spec": bp.spec.duplicate(true)
	})
	# 洗牌并选出 3 个不重复选项，第 2/4 回合保底包含 1 个传说或史诗选项
	pool.shuffle()
	var choices := pool.slice(0, 3)
	if (wave == 2 or wave == 4) and not choices.any(func(x): return x.kind == "blueprint"):
		for item in pool:
			if item.kind == "blueprint":
				choices[2] = item
				break
	return choices

# 绘制角色预览 / 实机小人（预留 sprite 替换点，当前用精细 2D 矢量涂装表现不同机师风格）
static func draw_character(c: CanvasItem, char_data: Dictionary, p: Vector2, angle: float, laser: bool, elapsed: float, scale := 1.0, cooldown := 0.0) -> void:
	var accent: Color = char_data.accent
	var sec: Color = char_data.secondary
	c.draw_circle(p + Vector2(0, 5 * scale), 22 * scale, Color("05090F", 0.55))
	c.draw_arc(p, 26 * scale, angle - 0.95, angle + 0.95, 24, Color(accent, 0.55), 1.6 * scale, true)
	c.draw_set_transform(p, angle, Vector2(scale, scale))
	var pulse := 0.85 + 0.15 * sin(elapsed * 12.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-18, -5), Vector2(-27 * pulse, 0), Vector2(-18, 5)]), Color(sec, 0.58))
	if char_data.id == "prism":
		# 星织：棱镜光翼造型
		var wings := PackedVector2Array([Vector2(-15, -18), Vector2(4, -10), Vector2(10, 0), Vector2(4, 10), Vector2(-15, 18), Vector2(-10, 0)])
		c.draw_colored_polygon(wings, Color("1A1830"))
		var out := wings.duplicate()
		out.append(wings[0])
		c.draw_polyline(out, accent, 1.6, true)
	elif char_data.id == "striker":
		# 绯刃：前掠双刃造型
		var blades := PackedVector2Array([Vector2(-12, -17), Vector2(12, -11), Vector2(6, -5), Vector2(13, 0), Vector2(6, 5), Vector2(12, 11), Vector2(-12, 17), Vector2(-16, 0)])
		c.draw_colored_polygon(blades, Color("29141C"))
		var out := blades.duplicate()
		out.append(blades[0])
		c.draw_polyline(out, accent, 1.6, true)
	else:
		# 零式：战术双翼造型
		var wings := PackedVector2Array([Vector2(-14, -16), Vector2(2, -13), Vector2(9, -7), Vector2(9, 7), Vector2(2, 13), Vector2(-14, 16), Vector2(-18, 9), Vector2(-15, 0), Vector2(-18, -9)])
		c.draw_colored_polygon(wings, Color("162637"))
		var out := wings.duplicate()
		out.append(wings[0])
		c.draw_polyline(out, Color("7FB0CE"), 1.5, true)
	# 机身与头盔/面罩轮廓
	var hull := PackedVector2Array([Vector2(-9, -8), Vector2(7, -6), Vector2(12, 0), Vector2(7, 6), Vector2(-9, 8), Vector2(-12, 0)])
	c.draw_colored_polygon(hull, Color("EAF3FF"))
	var visor := PackedVector2Array([Vector2(-1, -5), Vector2(7, -3.5), Vector2(9, 0), Vector2(7, 3.5), Vector2(-1, 5)])
	c.draw_colored_polygon(visor, Color("12283A"))
	c.draw_line(Vector2(2, -3.5), Vector2(6.5, 0), accent, 2.2, true)
	c.draw_line(Vector2(6.5, 0), Vector2(2, 3.5), accent, 2.2, true)
	# 武器导轨
	c.draw_rect(Rect2(10, -4, 18, 8), Color("26394B"))
	c.draw_line(Vector2(12, 0), Vector2(28, 0), accent, 2.5, true)
	if laser:
		var prism := PackedVector2Array([Vector2(19, -7), Vector2(27, -5), Vector2(31, 0), Vector2(27, 5), Vector2(19, 7)])
		c.draw_colored_polygon(prism, Color("1E4463"))
		c.draw_line(Vector2(26, -4), Vector2(26, 4), sec, 2.8, true)
	if cooldown > 0.18:
		c.draw_circle(Vector2(33, 0), 5.0, Color("FFE3A7"))
	c.draw_set_transform(Vector2.ZERO)
