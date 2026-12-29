extends RefCounted

# 角色配置、难度词条（1-5 级正负面效果）、地图美术主题与 3 选 1 奖励池。
# 角色预留 sprite_path / portrait_path 字段，后续可直接替换为二次元小人立绘与帧动画。

const CHARACTERS := [
	{
		"id": "vanguard",
		"name": "零式 · 霓虹",
		"codename": "VANGUARD-01",
		"role": "均衡突击",
		"desc": "稳健实弹突击机师，兼顾机动与生存。自带「加速」「速射」，擅长高稳态压制。",
		"accent": Color("4FEAC8"),
		"secondary": Color("65AEFF"),
		"hair_color": Color("68F2D6"),
		"default_gun": 0,
		"laser_exclusive": false,
		"max_hp": 55.0,
		"max_armor": 32.0,
		"move_speed": 265.0,
		"bonus_watts": 1,
		"reload_mult": 0.90,
		"damage_mult": 1.15,
		"starter_parts": ["加速"],
		"starter_gun_parts": ["速射"],
		"skill_name": "相位过载",
		"skill_cd": 9.0,
		"skill_desc": "前格基础技·满弹速射 5 针　双格满能超载·延长速射 8 针",
		"sprite_path": "res://assets/chars/vanguard.png",
		"portrait_path": "res://assets/chars/vanguard.png"
	},
	{
		"id": "prism",
		"name": "星织 · 棱镜",
		"codename": "PRISM-07",
		"role": "专属光束",
		"desc": "精通专属光学激光的战术观测员。核心供电 +2W，自带「偏折」「加速」。",
		"accent": Color("B38CFF"),
		"secondary": Color("5DEAFF"),
		"hair_color": Color("CBA8FF"),
		"default_gun": 1,
		"laser_exclusive": true,
		"max_hp": 45.0,
		"max_armor": 32.0,
		"move_speed": 255.0,
		"bonus_watts": 2,
		"reload_mult": 0.95,
		"damage_mult": 0.96,
		"starter_parts": ["偏折", "加速"],
		"starter_gun_parts": ["高速"],
		"skill_name": "全息折光塔",
		"skill_cd": 10.0,
		"skill_desc": "前格基础技·单束塔增幅友弹　双格满能超载·双束锁敌",
		"sprite_path": "res://assets/chars/prism.png",
		"portrait_path": "res://assets/chars/prism.png"
	},
	{
		"id": "striker",
		"name": "绯刃 · 过载",
		"codename": "STRIKER-09",
		"role": "高机动爆发",
		"desc": "极限输出型实弹突击手。移速与换弹大幅加快、伤害 +15%，开局自带「重弹」「速射」，依赖走位与掩体。",
		"accent": Color("FF7184"),
		"secondary": Color("FFC262"),
		"hair_color": Color("FF8B9A"),
		"default_gun": 0,
		"laser_exclusive": false,
		"max_hp": 45.0,
		"max_armor": 25.0,
		"move_speed": 305.0,
		"bonus_watts": 1,
		"reload_mult": 0.82,
		"damage_mult": 1.15,
		"starter_parts": ["重弹"],
		"starter_gun_parts": ["速射"],
		"skill_name": "绯红闪刃",
		"skill_cd": 7.0,
		"skill_desc": "前格基础技·突斩 4 枚火花　双格满能超载·远斩 7 枚火花",
		"sprite_path": "res://assets/chars/striker.png",
		"portrait_path": "res://assets/chars/striker.png"
	}
]

const DIFFICULTIES := [
	{
		"level": 1,
		"max_waves": 7,
		"name": "Ⅰ · 标准演习",
		"tag": "入门 · 7波",
		"pros": ["开局额外生命 +10 / 护甲 +5", "脱战自动回甲 · 生命靠补给恢复", "普通敌机掉落率 18%"],
		"cons": ["总计 7 回合（第 3/6 波指挥官+黑市 / 第 7 波主脑）", "敌方维持基础血量与弹速，盾卫第4波登场"],
		"player_hp_bonus": 10.0,
		"player_armor_bonus": 5.0,
		"player_watts_bonus": 0,
		"player_dmg_mult": 1.0,
		"wave_heal": 0.0,
		"drop_chance": 0.18,
		"enemy_hp_mult": 1.0,
		"enemy_speed_mult": 1.0,
		"enemy_fire_mult": 1.0,
		"enemy_dmg_mult": 1.0,
		"extra_enemies": 0,
		"extra_starter_chips": 0,
		"start_gold_bonus": 0,
		"color": Color("4FEAC8")
	},
	{
		"level": 2,
		"max_waves": 8,
		"name": "Ⅱ · 高压协议",
		"tag": "进阶 · 8波",
		"pros": ["供电上限 +2 W", "开局金币 +12 · 脱战自动回甲", "普通敌机掉落率 20%"],
		"cons": ["关卡扩容至 8 波（第 3/6 波指挥官+黑市 / 第 8 波主脑）", "敌方耐久 +22%，弹速与射频 +12%", "前3波倍率渐增，第4波起出现盾卫与强盾精英"],
		"player_hp_bonus": 0.0,
		"player_armor_bonus": 0.0,
		"player_watts_bonus": 2,
		"player_dmg_mult": 1.04,
		"wave_heal": 0.0,
		"drop_chance": 0.20,
		"enemy_hp_mult": 1.22,
		"enemy_speed_mult": 1.12,
		"enemy_fire_mult": 1.12,
		"enemy_dmg_mult": 1.1,
		"extra_enemies": 1,
		"extra_starter_chips": 0,
		"start_gold_bonus": 12,
		"color": Color("65AEFF")
	},
	{
		"level": 3,
		"max_waves": 9,
		"name": "Ⅲ · 过载频段",
		"tag": "高压 · 9波",
		"pros": ["供电上限 +3 W，武器伤害 +10%", "开局金币 +14 · 脱战自动回甲", "普通敌机掉落率 22%"],
		"cons": ["关卡扩容至 9 波（第 3/6 波指挥官+黑市 / 第 9 波主脑）", "敌方耐久 +45%，伤害 +20%", "前3波倍率渐增，第4波起出现盾卫与强盾精英"],
		"player_hp_bonus": 0.0,
		"player_armor_bonus": 0.0,
		"player_watts_bonus": 3,
		"player_dmg_mult": 1.10,
		"wave_heal": 0.0,
		"drop_chance": 0.22,
		"enemy_hp_mult": 1.45,
		"enemy_speed_mult": 1.20,
		"enemy_fire_mult": 1.24,
		"enemy_dmg_mult": 1.2,
		"extra_enemies": 1,
		"extra_starter_chips": 0,
		"start_gold_bonus": 14,
		"color": Color("FFC262")
	},
	{
		"level": 4,
		"max_waves": 10,
		"name": "Ⅳ · 裂变灾域",
		"tag": "高危 · 10波",
		"pros": ["供电上限 +4 W，武器伤害 +18%", "开局金币 +18 · 脱战自动回甲", "普通敌机掉落率 25%"],
		"cons": ["10 波 · 第 5、10 波迎战两位不同的随机首领", "敌方耐久 +78%，伤害 +40%，射频 +45%", "前3波倍率渐增，第4波起出现盾卫与强盾精英"],
		"player_hp_bonus": -5.0,
		"player_armor_bonus": 0.0,
		"player_watts_bonus": 4,
		"player_dmg_mult": 1.18,
		"wave_heal": 0.0,
		"drop_chance": 0.25,
		"enemy_hp_mult": 1.78,
		"enemy_speed_mult": 1.32,
		"enemy_fire_mult": 1.45,
		"enemy_dmg_mult": 1.40,
		"extra_enemies": 2,
		"extra_starter_chips": 0,
		"start_gold_bonus": 18,
		"color": Color("FF9A52")
	},
	{
		"level": 5,
		"max_waves": 12,
		"name": "Ⅴ · 深渊过载",
		"tag": "深渊 · 12波",
		"pros": ["供电上限 +6 W，武器伤害 +26%", "开局金币 +34 · 脱战自动回甲", "普通敌机掉落率 28%"],
		"cons": ["12 波 · 第 6、12 波迎战两位不同的随机首领", "敌方耐久 +128%，伤害 +66%，首领机制随机", "前3波倍率渐增，第4波起出现盾卫与强盾精英"],
		"player_hp_bonus": -5.0,
		"player_armor_bonus": 0.0,
		"player_watts_bonus": 6,
		"player_dmg_mult": 1.26,
		"wave_heal": 0.0,
		"drop_chance": 0.28,
		"enemy_hp_mult": 2.28,
		"enemy_speed_mult": 1.46,
		"enemy_fire_mult": 1.72,
		"enemy_dmg_mult": 1.66,
		"extra_enemies": 2,
		"extra_starter_chips": 0,
		"start_gold_bonus": 24,
		"color": Color("FF5A78")
	}
]

# 战区风格化建筑色板（与中性深炭 UI 形成鲜明氛围反差，同时严控明度保障弹幕锐利可读）。
const MAP_THEMES := [
	{
		"id": "cryo_basin", "code": "01", "name": "SECTOR 01 · 苍青冰川测站",
		"floor_a": Color("102029"), "floor_b": Color("162B36"), "ambient": Color("1E485C"),
		"plate_line": Color("2E5466"), "conduit": Color("54E4D4"), "hazard": Color("E2C462"),
		"wall_fill": Color("203948"), "wall_side": Color("0E1B24"), "wall_top": Color("2F5063"),
		"wall_edge": Color("74F2E2"), "wall_trim": Color("EAD06E"), "shadow": Color("04090D"),
		"accent_soft": Color("245064"), "stencil": Color("94D0DE")
	},
	{
		"id": "ochre_foundry", "code": "02", "name": "SECTOR 02 · 赭红锈铁熔炉",
		"floor_a": Color("211510"), "floor_b": Color("2D1D15"), "ambient": Color("5A2C17"),
		"plate_line": Color("543829"), "conduit": Color("FA9F48"), "hazard": Color("F0C84B"),
		"wall_fill": Color("3C261B"), "wall_side": Color("1B100B"), "wall_top": Color("523526"),
		"wall_edge": Color("FFB45C"), "wall_trim": Color("EE724E"), "shadow": Color("090503"),
		"accent_soft": Color("64351E"), "stencil": Color("E6AE86")
	},
	{
		"id": "astral_sanctum", "code": "03", "name": "SECTOR 03 · 靛墨星穹圣殿",
		"floor_a": Color("161126"), "floor_b": Color("211938"), "ambient": Color("422670"),
		"plate_line": Color("4B3675"), "conduit": Color("C38CFF"), "hazard": Color("EAD06B"),
		"wall_fill": Color("2E204B"), "wall_side": Color("130D22"), "wall_top": Color("412E68"),
		"wall_edge": Color("D49EFF"), "wall_trim": Color("ECD06B"), "shadow": Color("06040C"),
		"accent_soft": Color("4F337F"), "stencil": Color("C9B6EE")
	}
]

# 4 枚差异化初始内置试制芯片（灼烧火海 / 寒冰路径 / 延时五向环爆 / 红蓝折射紫光，不计入 20 格自制仓库上限）
const STARTER_BLUEPRINTS := [
	{"name":"星环","watts":6,"tag":"灼烧控场","color":Color("FF9C4A"),"desc":"星形主弹/光束，命中、穿透或终结留下持久灼烧的「星焰燃烧区」，重叠融合为超新星火海。","spec":{"name":"星环","watts":6,"steps":[{"op":"star"},{"op":"ammo","cost":2},{"op":"orbit","count":5,"radius":60,"rpm":100,"seconds":1.2,"ratio":0.35}]}},
	{"name":"霜痕","watts":6,"tag":"寒冰路径","color":Color("64E2FF"),"desc":"沿途铺设寒冰减速带（减速 40% + 易伤 18%），穿透 1 名目标持续封锁敌群走位。","spec":{"name":"霜痕","watts":6,"steps":[{"op":"zone","element":"ice","effect":"slow","trigger":"trail","radius":34,"seconds":2.2,"power":0.40},{"op":"pierce","count":1}]}},
	{"name":"风铃","watts":7,"tag":"延时环爆","color":Color("6BF0B4"),"desc":"飞抵敌阵后 360° 五向环爆并触发范围溅射；激光末端发射 5 向高速光碎针。","spec":{"name":"风铃","watts":7,"steps":[{"op":"wait"},{"op":"nova","count":5,"ratio":0.38},{"op":"blast"}]}},
	{"name":"紫晶裂变","watts":10,"tag":"红蓝紫光","color":Color("E678FF"),"desc":"红蓝双光重合交叉即融为高爆紫光；借墙/镜反弹合成超强紫光（+35%伤），装「收束」直融。","spec":{"name":"紫晶裂变","watts":10,"steps":[{"op":"trail","tone":"dual"},{"op":"fusion","contact":"cross","scope":"pair","gain":1.6,"range_scale":3.5},{"op":"blast"}]}}
]

const CUSTOM_BLUEPRINTS := [
	{"name":"棱镜","watts":6,"desc":"三分叉 42° 棱镜，激光支路 1.3× 速射。","spec":{"name":"棱镜","watts":6,"steps":[{"op":"split","count":3,"angle":42,"ratio":0.45}]}},
	{"name":"星环","watts":6,"desc":"星形主弹/光束 + 命中/终结生成持久灼烧的「星焰燃烧区」（持续 2.6s）。","spec":{"name":"星环","watts":6,"steps":[{"op":"star"},{"op":"ammo","cost":2},{"op":"orbit","count":5,"radius":60,"rpm":100,"seconds":1.2,"ratio":0.35}]}},
	{"name":"折光追击","watts":8,"desc":"棱镜三分叉后各自高速扫射索敌。","spec":{"name":"折光追击","watts":8,"steps":[{"op":"split","count":3,"angle":48,"ratio":0.45},{"op":"seek"}]}},
	{"name":"紫晶裂变","watts":10,"desc":"红蓝双光重合交叉即融为高爆紫光；借墙/镜反弹合成超强紫光（+35%伤），装「收束」直融。","spec":{"name":"紫晶裂变","watts":10,"steps":[{"op":"trail","tone":"dual"},{"op":"fusion","contact":"cross","scope":"pair","gain":1.6,"range_scale":3.5},{"op":"blast"}]}},
	{"name":"极光折跃","watts":8,"desc":"1.6× 提速斜切绕柱后持续索敌并在掩体后爆裂。","spec":{"name":"极光折跃","watts":8,"steps":[{"op":"speed","factor":1.6},{"op":"turn","degrees":-18},{"op":"seek"},{"op":"blast"}]}},
	{"name":"双星超新星","watts":10,"desc":"双星平行红蓝光，反弹交叉合成超强紫星（或装「收束」直融），末端留下高能星焰燃烧区。","spec":{"name":"双星超新星","watts":10,"steps":[{"op":"star"},{"op":"trail","tone":"dual"},{"op":"fusion","contact":"touch","scope":"pair","gain":1.8,"range_scale":3.5},{"op":"orbit","count":4,"radius":56,"rpm":120,"seconds":1.1,"ratio":0.35}]}}
]

# 通关「首战告捷」成就后解锁的 2 枚隐藏传说试制蓝图
const BONUS_BLUEPRINTS := [
	{"name":"时空折跃","watts":10,"desc":"【成就解锁】高速星弹五分叉 + 索敌 + 范围爆裂。","spec":{"name":"时空折跃","watts":10,"steps":[{"op":"star"},{"op":"split","count":5,"angle":56,"ratio":0.36},{"op":"seek"},{"op":"blast"}]}},
	{"name":"超星棱镜","watts":11,"desc":"【成就解锁】极速平行红蓝光，反弹交叉合成超强重击紫光（或装「收束」直融）。","spec":{"name":"超星棱镜","watts":11,"steps":[{"op":"speed","factor":1.5},{"op":"trail","tone":"dual"},{"op":"fusion","contact":"cross","scope":"pair","gain":1.9,"range_scale":3.8},{"op":"heavy"}]}}
]

# v7.0 取消试制芯片单次熔毁限制：统一由模块 + 紫色「万能核心」+ 信用点在黑市/制作台合成后永久常驻。
static func is_single_use_blueprint(_spec: Dictionary) -> bool:
	return false

static var _measured_single_use := {}

static func register_measured_rarity(_spec: Dictionary) -> void:
	pass

static func starter_blueprints() -> Array:
	return STARTER_BLUEPRINTS.duplicate(true)

static func starter_blueprint_meta(bp_name: String) -> Dictionary:
	for bp in STARTER_BLUEPRINTS:
		if String(bp.name) == bp_name:
			return bp
	return {}

static func all_blueprints(include_bonus := false) -> Array:
	var out: Array = CUSTOM_BLUEPRINTS.duplicate()
	if include_bonus:
		out.append_array(BONUS_BLUEPRINTS)
	return out

static func is_campaign_boss_wave(wave: int, max_waves: int) -> bool:
	if max_waves >= 12:
		return wave == 6 or wave == 12
	if max_waves >= 10:
		return wave == 5 or wave == 10
	return wave == max_waves

static func max_module_tier_for_wave(wave: int, for_shop := false) -> int:
	if wave >= (6 if for_shop else 7):
		return 3
	if wave >= (3 if for_shop else 4):
		return 2
	return 1

static func available_blueprints_for_wave(wave: int, include_bonus := false, for_shop := false) -> Array:
	if wave < (3 if for_shop else 4):
		return []
	var pool: Array = all_blueprints(include_bonus)
	if wave >= (6 if for_shop else 7):
		return pool
	return pool.filter(func(bp: Dictionary) -> bool:
		return int(bp.watts) <= 8
	)

# 每件金色候选的权重是同池普通候选的 35%，始终使用局内随机源。
static func _weighted_index(rng: RandomNumberGenerator, pool: Array, blueprint: bool) -> int:
	const CircuitRef = preload("res://scripts/circuit.gd")
	var weights: Array[float] = []
	var total := 0.0
	for item in pool:
		var gold: bool = int(item.get("watts", 0)) >= 9 if blueprint else int(CircuitRef.MODULE_TIER.get(item, 1)) == 3
		total += 0.35 if gold else 1.0
		weights.append(total)
	var roll := rng.randf() * total
	for i in weights.size():
		if roll < weights[i]:
			return i
	return pool.size() - 1

static func pick_weighted_module(rng: RandomNumberGenerator, pool: Array) -> String:
	return "" if pool.is_empty() else pool[_weighted_index(rng, pool, false)]

static func pick_weighted_blueprint(rng: RandomNumberGenerator, pool: Array) -> Dictionary:
	return {} if pool.is_empty() else pool[_weighted_index(rng, pool, true)]

static func reward_cap_notice(board, blueprints: Array, choice: Dictionary, wildcard_cores := 0) -> Dictionary:
	const CircuitRef = preload("res://scripts/circuit.gd")
	var notice := {"warn": false, "badge": "", "detail": "", "gold": 0}
	if String(choice.get("kind", "")) == "wildcard_core":
		if wildcard_cores >= 6:
			return {"warn": true, "badge": "已满上限·折现+28G", "gold": 28,
				"detail": "「✦ 万能核心」已达携带上限（6/6），再次获得将自动折算为 +28G"}
		return notice
	if choice.has("spec"):
		var spec: Dictionary = choice.spec
		var count := 0
		for bp in blueprints:
			if bp.get("name", "") == spec.name:
				count += 1
		if count == 0:
			return notice
		if is_single_use_blueprint(spec):
			notice.badge = "已有×%d·可续囤" % count
			notice.detail = "已持有「%s」×%d，可继续囤积，每波实战熔毁一枚。" % [spec.name, count]
			return notice
		return {"warn": true, "badge": "已持有", "gold": 0,
			"detail": "你已持有紫色试制「%s」（本局常驻复用，无需重复合成）" % spec.name}
	# 按发放顺序预演，覆盖只剩一款可选时同包两枚的溢出。
	var incoming := {}
	var details := PackedStringArray()
	var parts: Array = [choice.part] if choice.has("part") else choice.get("parts", [])
	for part in parts:
		var cap := CircuitRef.module_collect_cap(part)
		var current := int(board.owned.get(part, 0)) + int(incoming.get(part, 0))
		incoming[part] = int(incoming.get(part, 0)) + 1
		if current >= cap:
			var value := CircuitRef.module_gold_value(part)
			notice.gold += value
			details.append("「%s」已达上限(%d/%d)，再次选取将自动折算为 +%dG" % [part, cap, cap, value])
	if notice.gold > 0:
		notice.warn = true
		notice.badge = "已满上限·折现+%dG" % notice.gold
		notice.detail = "  ".join(details)
	return notice

enum ModuleSource { DROP, REWARD, SHOP }

const WAVE_MIN_MODULE := {"寒霜": 2, "灼烧": 2}
const TITAN_MAX_STACKS := 5
const TITAN_MAX_HP_COST := 30.0
const TITAN_MIN_MAX_HP_AFTER := 10.0

static func is_module_allowed_for_wave(part: String, wave: int) -> bool:
	return wave < 0 or wave >= int(WAVE_MIN_MODULE.get(part, 1))

# 掉落和奖励在本阶段全满时可折现，商店则改售属性强化。仅奖励限已解锁件；冰火模块第 2 回合起掉落。
static func module_pool(board, parts: Array, max_tier: int, source: ModuleSource, wave := -1) -> Array:
	const CircuitRef = preload("res://scripts/circuit.gd")
	var available: Array = []
	var capped: Array = []
	for part in parts:
		if int(CircuitRef.MODULE_TIER[part]) > max_tier:
			continue
		if wave >= 0 and not is_module_allowed_for_wave(part, wave):
			continue
		if source == ModuleSource.REWARD and not board.is_unlocked(part):
			continue
		if int(board.owned.get(part, 0)) < CircuitRef.module_collect_cap(part):
			available.append(part)
		elif source != ModuleSource.SHOP:
			capped.append(part)
	return capped if available.is_empty() else available

static func theme_for_wave(wave: int, boss := false) -> Dictionary:
	if boss:
		return MAP_THEMES[2]
	var cycle := (wave - 1) % 4
	if cycle >= 2:
		return MAP_THEMES[1]
	return MAP_THEMES[0]

# 奖励与黑市共用遗物数值：泰坦血怒上限 5 层，每枚献祭 30 最大生命换取高额耐久转伤。
static func titan_reactor() -> Dictionary:
	return {
		"kind": "hp_to_dmg", "rarity": "紫色遗物", "color": Color("B38CFF"),
		"title": "泰坦血怒反应炉", "max_hp": -TITAN_MAX_HP_COST, "max_armor": 0.0,
		"hp_dmg_per_10": 0.05, "max_stacks": TITAN_MAX_STACKS, "min_max_hp_after": TITAN_MIN_MAX_HP_AFTER,
		"subtitle": "最大生命 -30 · 每 10 耐久 +5% 伤害（限 5 层）",
		"short_subtitle": "上限 -30 HP · 每10耐久+5%伤",
		"desc": "以生命上限献祭换取极限出力：最大生命 -30（至少保留 10 上限），每 10 点当前总耐久提供 +5% 全局伤害，本局上限 5 个。"
	}

static func _flight_resonance(board, part: String) -> String:
	# 先预演入库，否则从未获得或已全部装上的芯片会被 available() 排除。
	var probe = board.copy_board()
	probe.owned[part] = int(probe.owned.get(part, 0)) + 1
	var slot: int = probe.grid.find("", 1)
	if slot < 1:
		return ""
	var resonance: String = probe.would_trigger_new_resonance(false, slot, part)
	if resonance != "":
		return resonance
	# 电路转弯后最小空槽未必接入主路。
	var path: Array = probe._connected_path()
	if not path.is_empty():
		var next: int = probe.next_slot(path[-1])
		if next > 0 and next != slot and probe.grid[next] == "":
			return probe.would_trigger_new_resonance(false, next, part)
	return ""

const CORE_FLIGHT := ["重弹", "灼烧", "穿甲", "反弹", "索敌", "引力", "爆炸", "命散", "分裂", "链雷"]

static func is_core_flight(board, part: String) -> bool:
	const CircuitRef = preload("res://scripts/circuit.gd")
	if part not in CircuitRef.FLIGHT_PARTS or int(board.owned.get(part, 0)) >= CircuitRef.module_collect_cap(part):
		return false
	return part in CORE_FLIGHT or _flight_resonance(board, part) != ""

static func _pity_pick(board, rng: RandomNumberGenerator, candidates: Array, max_tier: int) -> Dictionary:
	const CircuitRef = preload("res://scripts/circuit.gd")
	var resonant := []
	var offensive := []
	var starter := []
	for part in candidates:
		if int(board.owned.get(part, 0)) >= CircuitRef.module_collect_cap(part):
			continue
		if _flight_resonance(board, part) != "":
			resonant.append(part)
		elif part in CORE_FLIGHT:
			if CircuitRef.MODULE_TIER[part] >= 2:
				offensive.append(part)
			else:
				starter.append(part)
	# W1–3 仅允许 T1，优先保底重弹或灼烧，不越级发放。
	var pool := resonant if not resonant.is_empty() else (offensive if not offensive.is_empty() else starter)
	if pool.is_empty():
		# 本阶段已解锁的核心全部满配时仍投放核心包，沿用折金规则，不清空保底。
		pool = module_pool(board, CORE_FLIGHT, max_tier, ModuleSource.REWARD)
		if pool.is_empty():
			return {}
		var advanced := pool.filter(func(p): return CircuitRef.MODULE_TIER[p] >= 2)
		return {"part":pick_weighted_module(rng, advanced if not advanced.is_empty() else pool), "resonance":false, "capped":true}
	return {"part":pick_weighted_module(rng, pool), "resonance":not resonant.is_empty()}

static func build_rewards(board, rng: RandomNumberGenerator, wave: int, include_bonus_bps := false, max_waves := 7, pity_guarantee := false, titan_count := 0, cur_max_hp := 999.0) -> Array:
	const CircuitRef = preload("res://scripts/circuit.gd")
	var max_tier: int = max_module_tier_for_wave(wave)
	var pool := []
	# 1. 弹道芯片组合包（按波次渐进，优先发尚未达上限的模块；若已有满配则拾取时自动转化为金币！）
	var flight_picks: Array = module_pool(board, CircuitRef.FLIGHT_PARTS, max_tier, ModuleSource.REWARD, wave)
	if not flight_picks.is_empty():
		var pity := _pity_pick(board, rng, flight_picks, max_tier) if pity_guarantee else {}
		var f1: String = pity.part if not pity.is_empty() else pick_weighted_module(rng, flight_picks)
		if flight_picks.size() > 1:
			flight_picks.erase(f1)
		var f2 := pick_weighted_module(rng, flight_picks)
		pool.append({
			"kind": "flight_pack",
			"rarity": "稀有",
			"color": Color("4FEAC8"),
			"title": "弹道芯片补给",
			"subtitle": "%s ×1  +  %s ×1" % [f1, f2],
			"desc": "将两枚弹道芯片加入仓库，可在整备阶段自由装入星弧武器（同款限 3 枚）。",
			"parts": [f1, f2]
		})
		if not pity.is_empty():
			var pack: Dictionary = pool[-1]
			pack.pity_guaranteed = true
			pack.title = "共振芯片补给" if pity.resonance else "核心芯片补给"
			var badge := "✦ 保底共振" if pity.resonance else "✦ 保底核心"
			if pity.get("capped", false):
				badge += "折现"
			pack.subtitle = badge + " · %s + %s" % [f1, f2]
	# 2. 枪械组件 + 修复（按波次渐进，绝不掉落已移除的激光模块）
	var gun_picks: Array = module_pool(board, CircuitRef.GUN_PARTS, max_tier, ModuleSource.REWARD, wave)
	if not gun_picks.is_empty():
		var g1 := pick_weighted_module(rng, gun_picks)
		pool.append({
			"kind": "gun_and_heal",
			"rarity": "精良",
			"color": Color("65AEFF"),
			"title": "枪械改装 + 维护",
			"subtitle": "%s ×1  ·  回复 12 生命" % g1,
			"desc": "获得枪械内部组件并立即回复生命。",
			"parts": [g1],
			"heal": 12.0
		})
	# 3. 供电成长：第 1–6 波提供精良级「便携储能电芯 (+1W)」；第 7 波起解锁金色史诗「反应堆超频 (+3W · 伤 +10%)」
	if wave >= 7:
		pool.append({
			"kind": "overclock",
			"rarity": "金色史诗",
			"color": Color("FFC262"),
			"title": "反应堆超频",
			"subtitle": "供电上限 +3 W  ·  伤害 +10%",
			"desc": "永久提升本局所有核心的供电上限，并强化星弧的基础出力。",
			"watts": 3,
			"dmg_mult": 0.10
		})
	else:
		pool.append({
			"kind": "power_cell",
			"rarity": "精良",
			"color": Color("4FEAC8"),
			"title": "便携储能电芯",
			"subtitle": "供电上限 +1 W  ·  回复 14 生命",
			"desc": "小幅扩充星弧核心供电并立即回复生命。",
			"watts": 1,
			"heal": 14.0
		})
	# 4. 机体扩容 + 全面修复
	pool.append({
		"kind": "armor_kit",
		"rarity": "精良",
		"color": Color("5DEAFF"),
		"title": "纳米生命修复",
		"subtitle": "最大生命 +10 · 最大护甲 +4 · 回复 22 生命 · 移速 +4%",
		"short_subtitle": "回复 22 生命 · 甲 +4 · 移速 +4%",
		"desc": "最大生命 +10，最大护甲 +4，立即回复 22 生命，移速 +4%。",
		"max_hp": 10.0,
		"max_armor": 4.0,
		"heal": 22.0,
		"move_speed_add": 0.04
	})
	# 5. 紫色万能核心（第 4 波起随紫色阶位进入常规战利品；第 3 波黑市与指挥官已同步产出！）
	if wave >= 4:
		pool.append({
			"kind": "wildcard_core",
			"rarity": "紫色材料",
			"color": Color("B38CFF"),
			"title": "✦ 万能核心",
			"subtitle": "万能核心 ×1  ·  +10 G",
			"short_subtitle": "万能核心 ×1 · +10G",
			"desc": "紫色合成材料：在黑市或制作台合成试制芯片时，每枚可替代 1–2 个非普通模块独有效果。",
			"wildcards": 1,
			"bonus_gold": 10
		})
	# 6. 紫色遗物：泰坦血怒（上限 5 层且需当前生命上限 ≥ 40）与纳米汲取核心（第 4 波起开放）
	if wave >= 4:
		if titan_count < TITAN_MAX_STACKS and cur_max_hp >= TITAN_MAX_HP_COST + TITAN_MIN_MAX_HP_AFTER:
			pool.append(titan_reactor())
		pool.append({
			"kind": "vamp_relic",
			"rarity": "紫色遗物",
			"color": Color("B38CFF"),
			"title": "纳米汲取核心",
			"subtitle": "击破回复 3 生命  ·  冲刺冷却 -15%",
			"desc": "每摧毁一台敌机立即回复 3 点生命，并加快相位冲刺循环。",
			"heal_on_kill": 3.0,
			"dash_mult": 0.85
		})
	# 7. 战术核心遗物：超导电容阵列（星弧射速/充能 +15% + 伤害 +8%）
	pool.append({
		"kind": "capacitor",
		"rarity": "稀有",
		"color": Color("5DEAFF"),
		"title": "超导电容阵列",
		"subtitle": "星弧射速/充能 +15%  ·  伤害 +8%",
		"desc": "直接强化整机供能频率，激光满蓄更快、实弹射速更高，与所有构筑完美叠加。",
		"rate_mult": 1.15,
		"dmg_add": 0.08
	})
	if wave > max_waves:
		pool.append({"kind":"endless_core", "title":"无尽过载微核", "rarity":"无尽", "color":Color("FFC262"),
			"subtitle":"伤害 +9% · 最大生命 +18 · 回复 48 生命", "desc":"伤害倍率超过 2.0 倍后，每次增加 5%。"})
		pool.append({"kind":"endless_reactor", "title":"超限反应炉", "rarity":"无尽", "color":Color("5DEAFF"),
			"subtitle":"供电 +2W · 射速/蓄能 +6% · 冲刺/充能加快 5%", "desc":"射速倍率超过 1.9 倍后，每次增加 3%。"})
	for card in pool:
		var tier := 1
		for part in card.get("parts", []):
			tier = maxi(tier, int(CircuitRef.MODULE_TIER[part]))
		if tier >= 2:
			card.color = Color("FFC262") if tier == 3 else Color("B38CFF")
			card.rarity = "金色 T3" if tier == 3 else "紫色 T2"
	# 保底包占一席，第 4 波仍给万能核心留位。其他卡按原权重无放回抽取。
	var choices: Array = []
	if pool[0].get("pity_guaranteed", false):
		choices.append(pool.pop_front())
	for i in 3 - choices.size():
		var total_w := 0.0
		for c_it in pool:
			total_w += 0.35 if String(c_it.kind) == "overclock" else 1.0
		var r_pick := rng.randf() * total_w
		var pick_i := pool.size() - 1
		var acc_w := 0.0
		for pi in pool.size():
			acc_w += 0.35 if String(pool[pi].kind) == "overclock" else 1.0
			if r_pick < acc_w:
				pick_i = pi
				break
		choices.append(pool.pop_at(pick_i))
	if wave == 4:
		for item in pool:
			if item.kind == "wildcard_core":
				choices[2] = item
				break
	return choices

static var _tex_cache := {}
const USER_CHARS_DIR := "user://custom_chars"
static var _sprite_cache := {}
static var _custom_chars_dir := USER_CHARS_DIR

const BOSS_ARCHETYPES := {
	"overmind": {"name":"主脑核心", "codename":"OVERMIND CORE", "accent":Color("B391FF"),
		"tag":"半血相位盾", "strategy":"半血转场时躲弹换弹，随后用偏折或穿甲击碎过载盾。"},
	"prism_weaver": {"name":"棱镜织网者", "codename":"PRISM WEAVER", "accent":Color("50E9DA"),
		"tag":"双节点 · 空间折跃", "strategy":"击破折光节点，利用 4 秒易伤窗口集中火力。"},
	"abyss_forge": {"name":"深渊熔炉", "codename":"ABYSS FORGE", "accent":Color("FF864D"),
		"tag":"三层装甲 · 破甲狂暴", "strategy":"用偏折和穿甲破盾，趁装甲重装时爆发，借掩体挡熔柱。"},
	"cryo_arbiter": {"name":"霜穹仲裁者", "codename":"CRYO ARBITER", "accent":Color("75D5FF"),
		"tag":"冰域 · 冰冠打断", "strategy":"绕开冰域，冰冠蓄力时打掉 8% 生命即可打断并触发易伤。"},
	"hive_sovereign": {"name":"蜂巢母舰 · 赫拉", "codename":"HIVE SOVEREIGN", "accent":Color("F2B830"),
		"titan":true, "hp_mult":1.45,
		"tag":"大型首领 · 护卫联结 −70% 伤", "strategy":"优先清空母舰间断放出的蜂巢护卫；护卫存活时本体减伤 70%，全灭后才承受全额伤害。"},
	"starfall_seraph": {"name":"星穹奏者 · 炽翼", "codename":"STARFALL SERAPH", "accent":Color("FF6B9D"),
		"titan":true, "hp_mult":1.40,
		"tag":"大型首领 · 八重星幕弹幕海", "strategy":"无锁血高血量纯弹幕巅峰战，识别双螺旋、经纬格栅与花瓣安全走廊稳健走位输出。"},
	"chrono_monolith": {"name":"时律方碑 · 克洛诺斯", "codename":"CHRONO MONOLITH", "accent":Color("6CE8FF"),
		"titan":true, "hp_mult":1.42,
		"tag":"大型首领 · 极速/凝滞双相位", "strategy":"极速期击破时律锚点令方碑易伤；凝滞期敌弹会悬停并转向再射，看清金色预警线躲避！"}
}

const ENEMY_SPRITES := {
	"scout": "res://assets/enemies/scout.png",
	"bastion": "res://assets/enemies/bastion.png",
	"sniper": "res://assets/enemies/sniper.png",
	"warden": "res://assets/enemies/warden.png",
	"commander": "res://assets/enemies/commander.png",
	"boss": "res://assets/enemies/boss.png",
	"boss_overmind": "res://assets/enemies/boss_overmind.png",
	"boss_prism_weaver": "res://assets/enemies/boss_prism_weaver.png",
	"boss_abyss_forge": "res://assets/enemies/boss_abyss_forge.png",
	"boss_cryo_arbiter": "res://assets/enemies/boss_cryo_arbiter.png",
	"boss_hive_sovereign": "res://assets/enemies/boss_hive_sovereign.png",
	"boss_starfall_seraph": "res://assets/enemies/boss_starfall_seraph.png",
	"boss_chrono_monolith": "res://assets/enemies/boss_chrono_monolith.png"
}

const PROP_SPRITES := {
	"barrel_tnt": "res://assets/props/barrel_tnt.png",
	"barrel_cryo": "res://assets/props/barrel_cryo.png",
	"energy_orb": "res://assets/props/energy_orb.png",
	"decoy_beacon": "res://assets/props/decoy_beacon.png",
	"capacitor": "res://assets/props/capacitor.png",
	"crystal": "res://assets/props/crystal.png",
	"mirror_prism": "res://assets/props/mirror_prism.png",
	"prism_pylon": "res://assets/props/prism_pylon.png"
}

static func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tex: Texture2D = null
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.new()
		if img.load(abs_path) == OK and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(path):
		tex = load(path)
	_tex_cache[path] = tex
	return tex

# 机师和敌机的缓存分开。更换目录或同名覆盖时重新读取 PNG 字节。
static func reload_custom_sprites(custom_dir := USER_CHARS_DIR) -> Dictionary:
	_custom_chars_dir = custom_dir
	_sprite_cache.clear()
	var sources := {}
	for data in CHARACTERS:
		_tex_cache.erase(data.sprite_path)
		get_sprite(data)
		sources[data.id] = _sprite_cache[data.id].path
	return sources

static func get_sprite(char_data: Dictionary) -> Texture2D:
	var id := str(char_data.get("id", ""))
	var fallback := str(char_data.get("sprite_path", ""))
	if id.is_empty() or id != id.get_file() or not id.is_valid_identifier():
		return _load_tex(fallback)
	if not _sprite_cache.has(id) or _sprite_cache[id].fallback != fallback:
		var path := ProjectSettings.globalize_path(_custom_chars_dir.path_join(id + ".png"))
		var tex: Texture2D
		if FileAccess.file_exists(path):
			var img := Image.new()
			if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
		if not tex:
			path = fallback
			tex = _load_tex(fallback)
		_sprite_cache[id] = {"tex":tex, "path":path, "fallback":fallback}
	return _sprite_cache[id].tex

static func get_enemy_sprite(kind: String) -> Texture2D:
	var tex := _load_tex(String(ENEMY_SPRITES.get(kind, "")))
	if tex == null and kind.begins_with("boss_"):
		return _load_tex(ENEMY_SPRITES.boss)
	return tex

static func get_merchant_sprite() -> Texture2D:
	return _load_tex("res://assets/chars/merchant.png")

static func get_workbench_sprite() -> Texture2D:
	return _load_tex("res://assets/props/workbench.png")

static func get_forge_station_sprite() -> Texture2D:
	return _load_tex("res://assets/props/forge_station.png")

static func get_prop_sprite(kind: String) -> Texture2D:
	return _load_tex(String(PROP_SPRITES.get(kind, "")))

# 绘制 45° / 任意角度光学折射镜（严格贴合反射线段 ma -> mb，俯视装甲钳座 + 冰青晶面 + 流动光学高光）
static func draw_mirror(c: CanvasItem, ma: Vector2, mb: Vector2, elapsed: float, compact := false, base_offset := Vector2.ZERO) -> void:
	var mc := (ma + mb) * 0.5
	var seg := mb - ma
	var seg_len := maxf(24.0, seg.length())
	var ang := seg.angle()
	var dir := seg / seg_len
	var n := dir.orthogonal()
	var bar_w := seg_len + (10.0 if compact else 16.0)
	var bar_h := clampf(bar_w * 0.25, 18.0 if compact else 22.0, 27.0)
	# 落地投影与微弱冰青光学底晕
	c.draw_set_transform(base_offset + mc + Vector2(3.0, 5.0), ang, Vector2.ONE)
	c.draw_rect(Rect2(-bar_w * 0.48, -bar_h * 0.42, bar_w * 0.96, bar_h * 0.84), Color("05080D", 0.52))
	c.draw_set_transform(base_offset)
	c.draw_line(ma, mb, Color("5DEAFF", 0.20), 15.0 if not compact else 11.0, true)
	var tex := get_prop_sprite("mirror_prism")
	if tex != null:
		c.draw_set_transform(base_offset + mc, ang, Vector2.ONE)
		c.draw_texture_rect(tex, Rect2(-bar_w * 0.5, -bar_h * 0.5, bar_w, bar_h), false, Color.WHITE)
		# 动态镜面扫光高光带（沿光学晶体核心平滑滑行）
		var glint := sin(elapsed * 2.6 + mc.x * 0.015) * (seg_len * 0.30)
		var g_half := minf(15.0, seg_len * 0.16)
		c.draw_line(Vector2(glint - g_half, 0.0), Vector2(glint + g_half, 0.0), Color("E8FDFF", 0.82), 2.2, true)
		c.draw_line(Vector2(-seg_len * 0.38, 0.0), Vector2(seg_len * 0.38, 0.0), Color("A8F8FF", 0.35), 1.2, true)
		c.draw_set_transform(base_offset)
	else:
		c.draw_line(ma, mb, Color("A8F8FF"), 4.6, true)
		c.draw_line(ma, mb, Color.WHITE, 1.8, true)
		for p in [ma, mb]:
			c.draw_circle(p, 7.2, Color("1C1C20"))
			c.draw_circle(p, 2.7, Color("5DEAFF"))
	# 双向微弱光学反射法向标（提示双面皆可折射激光/弹丸）
	if not compact:
		var pulse := 0.42 + 0.28 * sin(elapsed * 3.8 + mc.y * 0.02)
		for side in [-1.0, 1.0]:
			var s := float(side)
			var tip := mc + n * (bar_h * 0.58 * s)
			var base_p := mc + n * (bar_h * 0.36 * s)
			c.draw_polyline(PackedVector2Array([base_p - dir * 5.0, tip, base_p + dir * 5.0]), Color("8BF6FF", pulse), 1.3, true)

# 绘制战区交互机关道具（TNT 爆裂桶 / 液氮罐 / 超导充能球 / 电磁诱饵柱 / 高压电容柱 / 星能晶簇）
static func draw_field_prop(c: CanvasItem, pr: Dictionary, elapsed: float, font: Font, base_offset := Vector2.ZERO) -> void:
	var pp: Vector2 = pr.p
	var pr_r: float = float(pr.radius)
	var pkind := String(pr.get("kind", ""))
	var pflash := float(pr.get("flash", 0.0)) > 0.0
	var primed := pkind == "barrel_tnt" and float(pr.get("fuse_t", 0.0)) > 0.0
	var active_d := pkind == "decoy_beacon" and float(pr.get("active_t", 0.0)) > 0.0

	# 1. 区域级前置预警 / 脉冲场（绘制在实体下方）
	if primed:
		var f_ratio := clampf(float(pr.get("fuse_t", 0.0)) / 0.38, 0.0, 1.0)
		c.draw_circle(pp, 148.0, Color("FF4F66", 0.08 + (1.0 - f_ratio) * 0.09))
		c.draw_arc(pp, 148.0, 0.0, TAU, 44, Color("FF8C52", 0.80), 2.0, true)
		c.draw_arc(pp, maxf(18.0, 148.0 * f_ratio), 0.0, TAU, 36, Color("E8D422", 0.94), 2.4, true)
	elif active_d:
		var pulse_r := 44.0 + fposmod(elapsed * 180.0, 186.0)
		c.draw_arc(pp, pulse_r, 0.0, TAU, 36, Color("B38CFF", clampf(1.0 - pulse_r / 230.0, 0.10, 0.82)), 2.2, true)
		c.draw_arc(pp, 230.0, 0.0, TAU, 48, Color("B38CFF", 0.22), 1.2, true)

	# 2. 按道具类型设定功能主色、图绘规格、悬浮/抖动微动效与极简战术标签
	var accent := Color("5DEAFF")
	var sz := 50.0
	var y_off := -5.0
	var bob := 0.0
	var jitter := Vector2.ZERO
	var tag := ""
	var tex_key := pkind
	match pkind:
		"barrel_tnt":
			accent = Color("E8D422") if (primed and int(elapsed * 24.0) % 2 == 0) else Color("FF5A66")
			sz = 48.0
			y_off = -4.0
			if primed:
				jitter = Vector2(sin(elapsed * 64.0), cos(elapsed * 78.0)) * 2.0
			tag = "⚠ 引爆" if primed else "TNT"
		"barrel_cryo":
			accent = Color("7CEEFF")
			sz = 48.0
			y_off = -4.0
			tag = "液氮"
		"energy_orb":
			accent = Color("52F2C2")
			sz = 48.0
			y_off = -6.0
			bob = sin(elapsed * 4.2 + pp.x * 0.05) * 3.0
			tag = "充能球"
		"decoy_beacon":
			accent = Color("C59BFF") if active_d else Color("9A84D4")
			sz = 54.0
			y_off = -8.0
			tag = "诱饵 %.0fs" % ceilf(float(pr.active_t)) if active_d else "诱饵柱"
		"crystal":
			accent = Color("F2C85B")
			sz = 52.0
			y_off = -6.0
			tag = "晶簇"
		_:
			tex_key = "capacitor"
			accent = Color("5DEAFF")
			sz = 52.0
			y_off = -7.0
			tag = "电容柱"

	# 3. 统一 2.5D 落地投影 + 终末地风格分段功能底环（确保在三种风格化地图底色上轮廓利落）
	var pulse := 0.5 + 0.5 * sin(elapsed * 4.6 + pp.x * 0.04)
	c.draw_circle(pp + Vector2(0.0, y_off * 0.4), pr_r * 1.18, Color(accent, (0.16 if (primed or active_d) else 0.09) + 0.04 * pulse))
	c.draw_set_transform(base_offset + pp + Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.42))
	c.draw_circle(Vector2.ZERO, pr_r * 1.05, Color("04070C", 0.62))
	var ring_a := 0.85 if (primed or active_d) else (0.44 + 0.16 * pulse)
	var spin := elapsed * (1.8 if pkind == "energy_orb" else 0.65)
	for seg_i in 3:
		var a0 := spin + float(seg_i) * (TAU / 3.0) + 0.18
		var a1 := spin + float(seg_i + 1) * (TAU / 3.0) - 0.18
		c.draw_arc(Vector2.ZERO, pr_r * 1.12, a0, a1, 10, Color(accent, ring_a), 1.9 if (primed or active_d) else 1.4, true)
	c.draw_set_transform(base_offset)

	# 4. 绘制风格化原画 Sprite（支持受击高亮闪白 + 微动效）
	var tex := get_prop_sprite(tex_key)
	var draw_p := pp + Vector2(0.0, y_off + bob) + jitter
	if tex != null:
		var tint := Color(2.2, 2.2, 2.2, 1.0) if pflash else (Color(1.22, 1.04, 0.92, 1.0) if primed else (Color(1.14, 1.06, 1.24, 1.0) if active_d else Color.WHITE))
		var tilt := sin(elapsed * 2.2 + pp.y * 0.03) * 0.04 if pkind == "energy_orb" else 0.0
		c.draw_set_transform(base_offset + draw_p, tilt, Vector2.ONE)
		c.draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, tint)
		c.draw_set_transform(base_offset)
		# 超导球外圈微光旋转轨道 / 诱饵激活脉冲顶环
		if pkind == "energy_orb":
			c.draw_arc(draw_p, pr_r * 1.16, elapsed * 3.0, elapsed * 3.0 + PI * 0.72, 18, Color(accent, 0.62), 1.5, true)
			c.draw_arc(draw_p, pr_r * 1.16, elapsed * 3.0 + PI, elapsed * 3.0 + PI * 1.72, 18, Color("E8D422", 0.52), 1.3, true)
		elif active_d:
			c.draw_arc(draw_p + Vector2(0.0, -14.0), 10.0 + 4.0 * pulse, 0.0, TAU, 18, Color("E6C8FF", 0.75), 1.4, true)
	else:
		# 兜底矢量图标（无贴图时）
		c.draw_circle(draw_p, pr_r * 0.85, Color("1A1E26") if not pflash else Color.WHITE)
		c.draw_arc(draw_p, pr_r * 0.92, 0.0, TAU, 20, accent, 2.0, true)

	# 5. 受损极简血条（仅扣血后出现）与清爽无冗余战术标签
	var pr_ratio := clampf(float(pr.hp) / maxf(1.0, float(pr.max_hp)), 0.0, 1.0)
	if pr_ratio < 0.99 and not primed:
		var pb := Rect2(pp.x - 16.0, pp.y - pr_r - 12.0, 32.0, 3.2)
		c.draw_rect(pb, Color("121316", 0.90))
		c.draw_rect(Rect2(pb.position, Vector2(pb.size.x * pr_ratio, pb.size.y)), accent)
	if tag != "" and font != null:
		var ty := pp.y + pr_r + 12.0
		var tw := 58.0
		if primed or active_d:
			var badge := Rect2(pp.x - tw * 0.5, ty - 10.5, tw, 14.0)
			c.draw_rect(badge, Color("141416", 0.88))
			c.draw_rect(badge, accent, false, 1.0)
		c.draw_string(font, Vector2(pp.x - tw * 0.5 + 1.0, ty + 1.0), tag, HORIZONTAL_ALIGNMENT_CENTER, tw, 10, Color(0.02, 0.03, 0.04, 0.85))
		c.draw_string(font, Vector2(pp.x - tw * 0.5, ty), tag, HORIZONTAL_ALIGNMENT_CENTER, tw, 10, accent if (primed or active_d) else Color(accent, 0.86))

# 绘制星织主动技部署的「全息折光塔」（战斗与安全屋通用）
static func draw_prism_pylon(c: CanvasItem, py: Dictionary, elapsed: float, base_offset := Vector2.ZERO) -> void:
	var pp: Vector2 = py.p
	var py_oc: bool = bool(py.get("overcharged", false))
	var p_ratio: float = clampf(float(py.life) / maxf(0.01, float(py.max_life)), 0.0, 1.0)
	var py_rad := float(py.get("buff_radius", 62.0 if py_oc else 46.0))
	var py_col: Color = Color("E8D422") if py_oc else Color("5DEAFF")
	var sec_col: Color = Color("C59BFF")
	# 友方弹道增幅领域 + 剩余寿命弧
	c.draw_circle(pp, py_rad, Color(py_col if py_oc else sec_col, 0.10 if py_oc else 0.07))
	c.draw_arc(pp, py_rad, -PI * 0.5, -PI * 0.5 + TAU * p_ratio, 36, Color(py_col, 0.82 if py_oc else 0.58), 2.2 if py_oc else 1.6, true)
	if py_oc:
		c.draw_arc(pp, py_rad * 0.76, -elapsed * 2.6, -elapsed * 2.6 + TAU * 0.72, 24, Color(sec_col, 0.65), 1.5, true)
	# 落地投影 + 悬浮折光塔原画
	var bob := sin(elapsed * 4.4 + pp.x * 0.05) * 3.0
	c.draw_set_transform(base_offset + pp + Vector2(0.0, 15.0), 0.0, Vector2(1.0, 0.40))
	c.draw_circle(Vector2.ZERO, 17.0 if py_oc else 14.0, Color("05040D", 0.60))
	c.draw_arc(Vector2.ZERO, 18.0 if py_oc else 15.0, 0.0, TAU, 20, Color(py_col, 0.58), 1.4, true)
	c.draw_set_transform(base_offset)
	var tex := get_prop_sprite("prism_pylon")
	var draw_p := pp + Vector2(0.0, -6.0 + bob)
	if tex != null:
		var sz := 54.0 if py_oc else 46.0
		var tint := Color(1.18, 1.12, 0.96, 1.0) if py_oc else Color.WHITE
		c.draw_texture_rect(tex, Rect2(draw_p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false, tint)
	else:
		var cry_s := 20.0 if py_oc else 16.0
		var cry := PackedVector2Array([draw_p + Vector2(0, -cry_s), draw_p + Vector2(cry_s * 0.75, 0), draw_p + Vector2(0, cry_s), draw_p + Vector2(-cry_s * 0.75, 0)])
		c.draw_colored_polygon(cry, Color("38214F") if py_oc else Color("291848"))
		var cry_o := cry.duplicate(); cry_o.append(cry[0])
		c.draw_polyline(cry_o, py_col, 2.4 if py_oc else 2.0, true)
		c.draw_circle(draw_p, 5.0, Color.WHITE)

static func draw_forge_station(c: CanvasItem, center: Vector2, sz: float, elapsed: float, highlight := false) -> void:
	var pulse := 0.5 + 0.5 * sin(elapsed * 4.8)
	var bob := sin(elapsed * 3.0) * 1.6
	c.draw_set_transform(center + Vector2(0.0, sz * 0.28), 0.0, Vector2(1.0, 0.38))
	c.draw_circle(Vector2.ZERO, sz * 0.44, Color("060412", 0.62))
	c.draw_arc(Vector2.ZERO, sz * 0.46, 0.0, TAU, 28, Color("B38CFF", (0.65 if highlight else 0.30) + 0.18 * pulse), 2.2 if highlight else 1.4, true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_circle(center + Vector2(0.0, -sz * 0.08), sz * 0.36, Color("C97BFF", (0.16 if highlight else 0.09) + 0.06 * pulse))
	var tex := get_forge_station_sprite()
	if tex != null:
		var draw_c := center + Vector2(0.0, bob * 0.4)
		var rect := Rect2(draw_c - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz))
		var tint := Color(1.10, 1.06, 1.16, 1.0) if highlight else Color.WHITE
		c.draw_texture_rect(tex, rect, false, tint)
		return
	var base := Rect2(center + Vector2(-sz * 0.36, -sz * 0.06), Vector2(sz * 0.72, sz * 0.34))
	c.draw_rect(base, Color("1E1432"))
	c.draw_rect(base, Color("B38CFF"), false, 2.0)
	c.draw_arc(center + Vector2(0.0, -sz * 0.18 + bob), sz * 0.18, 0.0, TAU, 24, Color("E0A8FF", 0.85), 2.0, true)

static func draw_workbench(c: CanvasItem, center: Vector2, sz: float, elapsed: float, highlight := false) -> void:
	var pulse := 0.5 + 0.5 * sin(elapsed * 4.5)
	var bob := sin(elapsed * 2.8) * 1.6
	# 地面全息投影光晕与底部阴影，让 2D 赛博改装台自然贴地
	c.draw_set_transform(center + Vector2(0.0, sz * 0.28), 0.0, Vector2(1.0, 0.38))
	c.draw_circle(Vector2.ZERO, sz * 0.44, Color("040910", 0.58))
	c.draw_arc(Vector2.ZERO, sz * 0.46, 0.0, TAU, 28, Color("4FEAC8", (0.58 if highlight else 0.26) + 0.16 * pulse), 2.0 if highlight else 1.3, true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_circle(center + Vector2(0.0, -sz * 0.08), sz * 0.36, Color("5DEAFF", (0.14 if highlight else 0.08) + 0.05 * pulse))
	var tex := get_workbench_sprite()
	if tex != null:
		var draw_c := center + Vector2(0.0, bob * 0.4)
		var rect := Rect2(draw_c - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz))
		var tint := Color(1.08, 1.10, 1.12, 1.0) if highlight else Color.WHITE
		c.draw_texture_rect(tex, rect, false, tint)
		return
	# 兜底矢量改装台（无贴图时）
	var base := Rect2(center + Vector2(-sz * 0.36, -sz * 0.06), Vector2(sz * 0.72, sz * 0.34))
	c.draw_rect(base, Color("162636"))
	c.draw_rect(base, Color("4FEAC8"), false, 2.0)
	c.draw_arc(center + Vector2(0.0, -sz * 0.18 + bob), sz * 0.18, 0.0, TAU, 24, Color("5DEAFF", 0.8), 2.0, true)

static func draw_merchant(c: CanvasItem, p: Vector2, elapsed: float, scale := 1.0) -> void:
	var bob := sin(elapsed * 3.4) * 2.2 * scale
	var dp := p + Vector2(0.0, bob)
	c.draw_circle(dp, 30.0 * scale, Color("FFC262", 0.14))
	c.draw_set_transform(p + Vector2(0.0, 26.0 * scale), 0.0, Vector2(1.0, 0.4))
	c.draw_circle(Vector2.ZERO, 22.0 * scale, Color("04070E", 0.56))
	c.draw_set_transform(Vector2.ZERO)
	var tex := get_merchant_sprite()
	if tex != null:
		var sz := 78.0 * scale
		c.draw_set_transform(dp, sin(elapsed * 1.9) * 0.03, Vector2.ONE)
		c.draw_texture_rect(tex, Rect2(Vector2(-sz * 0.5, -sz * 0.55), Vector2(sz, sz)), false)
		c.draw_set_transform(Vector2.ZERO)
		return
	# 精致 2D 二次元 Q 版黑市商人小姐姐兜底绘制（焦糖双丸子头 + 琥珀护目镜 + 藏青金边斗篷 + 发光芯片）
	c.draw_set_transform(dp, sin(elapsed * 1.8) * 0.025, Vector2(scale, scale))
	# 斗篷与围裙
	var cloak := PackedVector2Array([Vector2(-18, 24), Vector2(-13, -1), Vector2(13, -1), Vector2(18, 24)])
	c.draw_colored_polygon(cloak, Color("1A243C"))
	c.draw_polyline(PackedVector2Array([Vector2(-18, 24), Vector2(-13, -1), Vector2(13, -1), Vector2(18, 24), Vector2(-18, 24)]), Color("FFC262"), 2.0, true)
	c.draw_rect(Rect2(-7, 4, 14, 15), Color("283558"))
	c.draw_circle(Vector2(0, 11), 4.5, Color("FFC262"))
	# 焦糖发色双丸子头
	c.draw_circle(Vector2(-14, -18), 7.5, Color("D99B58"))
	c.draw_circle(Vector2(14, -18), 7.5, Color("D99B58"))
	c.draw_circle(Vector2(0, -11), 14.5, Color("E3A864"))
	# 脸庞与笑容
	c.draw_circle(Vector2(0, -9), 11.0, Color("FFE8D8"))
	c.draw_circle(Vector2(-4, -9), 2.1, Color("3A2444"))
	c.draw_circle(Vector2(4, -9), 2.1, Color("3A2444"))
	c.draw_circle(Vector2(-4.5, -9.7), 0.8, Color.WHITE)
	c.draw_circle(Vector2(3.5, -9.7), 0.8, Color.WHITE)
	c.draw_arc(Vector2(0, -5), 3.0, 0.2, PI - 0.2, 8, Color("C96A6B"), 1.3, true)
	# 额头琥珀护目镜
	c.draw_rect(Rect2(-12, -20, 24, 6), Color("2B3448"))
	c.draw_rect(Rect2(-9, -19, 7, 4), Color("FFB84D"))
	c.draw_rect(Rect2(2, -19, 7, 4), Color("FFB84D"))
	# 右手托举发光青色芯片
	var chip_p := Vector2(18, 5 + sin(elapsed * 5.0) * 1.6)
	c.draw_circle(chip_p, 7.0, Color("5DEAFF", 0.28))
	c.draw_rect(Rect2(chip_p - Vector2(4, 4), Vector2(8, 8)), Color("5DEAFF"))
	c.draw_set_transform(Vector2.ZERO)

# 绘制 2D 二次元女性 Q 版机师小人（直立视角：左右水平翻转朝向 + 呼吸/奔跑微弹跳 + 后坐力 + 脚底投影，永不倒立旋转）
static func draw_character(c: CanvasItem, char_data: Dictionary, p: Vector2, angle: float, laser: bool, elapsed: float, scale := 1.0, cooldown := 0.0, moving := false, tint := Color.WHITE, show_aim_chevron := true) -> void:
	var accent: Color = char_data.accent
	var sec: Color = char_data.secondary
	var aim_dir := Vector2.from_angle(angle)
	var flip_x := -1.0 if aim_dir.x < -0.05 else 1.0
	var bob := (absf(sin(elapsed * 14.0)) * -3.6) if moving else (sin(elapsed * 4.2) * 1.5)
	var tilt := (sin(elapsed * 14.0) * 0.075 * flip_x) if moving else (sin(elapsed * 2.1) * 0.018)
	var kick := maxf(0.0, cooldown - 0.16) * 14.0
	var draw_pos := p + Vector2(0.0, bob * scale) - aim_dir * (kick * 0.35 * scale)

	# 脚底柔和椭圆投影 + 柔和背光轮廓晕（让二次元小人在暗色战区中依然清晰突出）
	if tint.a > 0.7:
		c.draw_circle(draw_pos, 26.0 * scale, Color(accent, 0.11))
		c.draw_circle(draw_pos, 16.0 * scale, Color(sec, 0.08))
		c.draw_set_transform(p + Vector2(0.0, 23.0 * scale), 0.0, Vector2(1.0, 0.42))
		c.draw_circle(Vector2.ZERO, 20.0 * scale, Color("04080F", 0.56))
		c.draw_arc(Vector2.ZERO, 20.5 * scale, 0.0, TAU, 24, Color(accent, 0.36), 1.4 * scale, true)
		c.draw_set_transform(Vector2.ZERO)

	# 实战轻量瞄准方向小箭头（指示真实弹道出膛方向）
	if show_aim_chevron and tint.a > 0.7:
		var tip := p + aim_dir * (27.0 * scale)
		var side := aim_dir.orthogonal()
		var chev := PackedVector2Array([tip + aim_dir * (5.5 * scale), tip - aim_dir * (2.5 * scale) + side * (4.5 * scale), tip - aim_dir * (2.5 * scale) - side * (4.5 * scale)])
		c.draw_colored_polygon(chev, Color(sec if laser else accent, 0.85))
		if cooldown > 0.19:
			c.draw_circle(tip + aim_dir * (4.0 * scale), 5.5 * scale, Color("FFE6A8", 0.9))

	var tex := get_sprite(char_data)
	if tex != null:
		var sz := 70.0 * scale
		var rect := Rect2(Vector2(-sz * 0.5, -sz * 0.54), Vector2(sz, sz))
		c.draw_set_transform(draw_pos, tilt, Vector2(flip_x, 1.0))
		c.draw_texture_rect(tex, rect, false, tint)
		c.draw_set_transform(Vector2.ZERO)
		return

	# 无贴图时的兜底简易 Q 版人形绘制（依然保持直立二次元小人，不再用圆环/战机）
	c.draw_set_transform(draw_pos, tilt, Vector2(flip_x * scale, scale))
	var hair: Color = char_data.get("hair_color", accent)
	c.draw_circle(Vector2(0, -10), 13.0, hair)
	c.draw_circle(Vector2(1, -9), 9.5, Color("FFE7D6"))
	c.draw_circle(Vector2(-2, -9), 1.8, accent)
	c.draw_circle(Vector2(5, -9), 1.8, accent)
	c.draw_rect(Rect2(-8, 0, 16, 15), Color("1A2638"))
	c.draw_line(Vector2(-8, 4), Vector2(8, 4), accent, 2.2)
	c.draw_rect(Rect2(-6, 15, 5, 8), Color("283446"))
	c.draw_rect(Rect2(1, 15, 5, 8), Color("283446"))
	c.draw_rect(Rect2(4, 3, 18, 5), sec if laser else accent)
	c.draw_set_transform(Vector2.ZERO)
