extends RefCounted

# 局外研发科技树（核心晶体养成：武装研发 / 生存护甲 / 机师专精与技能分支）
const Display = preload("res://scripts/instruments.gd")
const Circuit = preload("res://scripts/circuit.gd")

const BRANCHES := [
	{"id": "arms", "name": "武装研发线", "sub": "供电 · 模块提前解锁 · 黑市特权", "color": Display.MINT},
	{"id": "defense", "name": "生存护甲线", "sub": "自动护甲强化 · 破甲脉冲 · 生命恢复", "color": Display.CYAN},
	{"id": "pilot", "name": "机师专精线", "sub": "三机师主动技分支切换 · 开局充能", "color": Display.IRIS}
]

const SKILL_BRANCHES := {
	"vanguard": {
		"a": {
			"name": "相位过载",
			"role": "机动爆发",
			"short": "瞬满弹匣 · 移速射速飙升 · 能量追猎针",
			"desc": "1格：瞬间满弹并进入 2.2s 相位加速，齐射 5 枚纯能量追猎针；2格超载：3.2s 极限爆发 + 8 枚双扇追猎针。"
		},
		"b": {
			"name": "离子力场盾",
			"role": "清弹反制",
			"short": "大范围清弹震退 · 瞬回护甲 · 离子震荡波",
			"desc": "1格：展开 125px 脉冲盾清除敌弹、震退敌机并回 +12 护甲，释出 8 道技能震荡波；2格超载：165px 广域清弹 +20 甲与 14 道震荡波。"
		}
	},
	"prism": {
		"a": {
			"name": "全息折光塔",
			"role": "炮台增幅",
			"short": "自动追踪激光塔 · 友方穿环增伤光环",
			"desc": "1格：部署折光塔自动锁射追踪光束并展开增幅光环；2格超载：双目标锁射并扩大增幅范围。"
		},
		"b": {
			"name": "寒光折跃穹顶",
			"role": "广域控场",
			"short": "减速敌机与敌弹 · 周期破盾易伤脉冲",
			"desc": "1格：在目标点展开 98px 寒光穹顶（4.2s），敌机移速 -42%、穿入敌弹减速 -45%，周期爆发破盾易伤波；2格超载：132px 巨型穹顶（5.6s）。"
		}
	},
	"striker": {
		"a": {
			"name": "绯红闪刃",
			"role": "无敌突斩",
			"short": "高速无敌直线穿斩 · 落点技能火花环",
			"desc": "1格：向前无敌突进 196px 斩裂路径敌机并撒出 4 枚纯技能火花；2格超载：252px 超长距极意穿斩与 7 枚火花环。"
		},
		"b": {
			"name": "绯月回旋斩",
			"role": "原地清弹",
			"short": "原地旋风刃轮劈碎敌弹 · 多段环斩斩杀返能",
			"desc": "1格：原地展开 124px 绯月刃轮旋转 0.9s，劈碎近身敌弹并多段环斩四周，斩杀刷新冲刺并返 1.5 格充能；2格超载：162px 双环旋风（1.3s）。"
		}
	}
}

const NODES := [
	# 1. 武装研发线
	{"id": "arm_watts_1", "branch": "arms", "tier": 1, "name": "稳压核心 Ⅰ", "cost": 30, "req": [],
		"short": "开局供电 +1W", "desc": "所有机师战役开局永久获得 +1W 核心供电上限。", "effects": {"bonus_watts": 1}},
	{"id": "arm_shop_free", "branch": "arms", "tier": 2, "name": "黑市贵宾卡", "cost": 45, "req": ["arm_watts_1"],
		"short": "黑市首刷免费", "desc": "每次进入黑市安全屋，首次刷新货架费用降为 0G。", "effects": {"free_shop_refresh": true}},
	{"id": "arm_unlock_pack", "branch": "arms", "tier": 3, "name": "高阶芯片库", "cost": 55, "req": ["arm_shop_free"],
		"short": "提前解锁 4 核心模块", "desc": "立刻永久解锁「穿甲 / 反弹 / 链雷 / 暴击」四枚高阶模块，跳过波次等待。", "effects": {"unlock_modules": ["穿甲", "反弹", "链雷", "暴击"]}},
	{"id": "arm_watts_2", "branch": "arms", "tier": 4, "name": "超导反应堆", "cost": 80, "req": ["arm_unlock_pack"],
		"short": "供电 +1W · 弹匣 +1", "desc": "全机师初始供电上限再 +1W，基础弹匣容量 +1 发。", "effects": {"bonus_watts": 1, "bonus_capacity": 1}},

	# 2. 生存护甲线
	{"id": "def_armor_1", "branch": "defense", "tier": 1, "name": "复合镀层", "cost": 30, "req": [],
		"short": "基础护甲 +5", "desc": "所有机师初始青色自动护甲上限永久 +5。", "effects": {"bonus_armor": 5.0}},
	{"id": "def_regen_fast", "branch": "defense", "tier": 2, "name": "极速回充阀", "cost": 45, "req": ["def_armor_1"],
		"short": "回甲等待 -0.6s", "desc": "脱战自动回甲等待时间由 3.5 秒缩短至 2.9 秒。", "effects": {"regen_delay_delta": -0.6}},
	{"id": "def_break_nova", "branch": "defense", "tier": 3, "name": "破甲反击脉冲", "cost": 60, "req": ["def_regen_fast"],
		"short": "破甲清弹震飞敌机", "desc": "护甲破碎瞬间向四周爆发 140px 电磁脉冲，清除近身敌弹并强力击退周围敌机！", "effects": {"break_nova": true}},
	{"id": "def_hp_1", "branch": "defense", "tier": 4, "name": "纳米生机舱", "cost": 75, "req": ["def_break_nova"],
		"short": "生命 +10 · 回血 +20%", "desc": "全机师初始红血上限 +10，且所有模块/遗物/黑市的生命回复量 +20%。", "effects": {"bonus_hp": 10.0, "heal_mult_bonus": 0.20}},

	# 3. 机师专精与技能增幅线（A/B 两套机制技能开局即自由切换，专精节点同时强化该机师 A/B 技能输出）
	{"id": "pilot_vanguard_mod", "branch": "pilot", "tier": 1, "name": "零式 · 相位专精", "cost": 50, "req": [],
		"short": "零式 A/B 技能伤 +12%", "desc": "强化零式·霓虹「相位过载 / 离子力场盾」两套主动技伤害 +12%（A/B 形态在选人界面随时免费切换）。", "effects": {"unlock_branch": "vanguard", "skill_mastery": "vanguard"}},
	{"id": "pilot_prism_mod", "branch": "pilot", "tier": 2, "name": "星织 · 折射专精", "cost": 50, "req": [],
		"short": "星织 A/B 技能伤 +12%", "desc": "强化星织·棱镜「全息折光塔 / 寒光折跃穹顶」两套主动技伤害 +12%（A/B 形态在选人界面随时免费切换）。", "effects": {"unlock_branch": "prism", "skill_mastery": "prism"}},
	{"id": "pilot_striker_mod", "branch": "pilot", "tier": 3, "name": "绯刃 · 绯月专精", "cost": 50, "req": [],
		"short": "绯刃 A/B 技能伤 +12%", "desc": "强化绯刃·过载「绯红闪刃 / 绯月回旋斩」两套主动技伤害 +12%（A/B 形态在选人界面随时免费切换）。", "effects": {"unlock_branch": "striker", "skill_mastery": "striker"}},
	{"id": "pilot_skill_cap", "branch": "pilot", "tier": 4, "name": "预充战术核", "cost": 85, "req_any": ["pilot_vanguard_mod", "pilot_prism_mod", "pilot_striker_mod"], "req": [],
		"short": "开局技能 +半格", "desc": "任意解锁 1 项机师专精即可研发。每波开局额外 +半格充能！", "effects": {"start_skill_energy": 1.0}}
]

static func nodes_for_branch(branch_id: String) -> Array:
	return NODES.filter(func(n): return String(n.branch) == branch_id)

static func get_node_def(node_id: String) -> Dictionary:
	for n in NODES:
		if String(n.id) == node_id:
			return n
	return {}

static func valid_node_ids() -> Array:
	var out := []
	for n in NODES:
		out.append(String(n.id))
	return out

static func is_unlocked(profile_data: Dictionary, node_id: String) -> bool:
	return node_id in profile_data.get("tech_nodes", [])

static func prereqs_met(profile_data: Dictionary, node_def: Dictionary) -> bool:
	var owned: Array = profile_data.get("tech_nodes", [])
	for r in node_def.get("req", []):
		if String(r) not in owned:
			return false
	var req_any: Array = node_def.get("req_any", [])
	if not req_any.is_empty():
		var hit := false
		for r in req_any:
			if String(r) in owned:
				hit = true
				break
		if not hit:
			return false
	return true

static func can_unlock(profile_data: Dictionary, node_id: String) -> Dictionary:
	var nd := get_node_def(node_id)
	if nd.is_empty():
		return {"ok": false, "reason": "未知科技节点"}
	if is_unlocked(profile_data, node_id):
		return {"ok": false, "reason": "已完成研发"}
	if not prereqs_met(profile_data, nd):
		return {"ok": false, "reason": "请先研发前置科技节点"}
	var shards := int(profile_data.get("core_shards", 0))
	var cost := int(nd.cost)
	if shards < cost:
		return {"ok": false, "reason": "核心晶体不足（还差 %d 枚）" % (cost - shards)}
	return {"ok": true, "reason": ""}

static func unlock_node(node_id: String, profile_path: String) -> Dictionary:
	const Profile = preload("res://scripts/profile.gd")
	var data := Profile.load_profile(profile_path)
	var check := can_unlock(data, node_id)
	if not check.ok:
		return {"ok": false, "reason": check.reason, "profile": data}
	var nd := get_node_def(node_id)
	data.core_shards = maxi(0, int(data.get("core_shards", 0)) - int(nd.cost))
	var nodes: Array = data.get("tech_nodes", []).duplicate()
	nodes.append(node_id)
	data.tech_nodes = nodes
	var fx: Dictionary = nd.get("effects", {})
	if fx.has("unlock_modules"):
		var mods: Array = data.get("unlocked_modules", []).duplicate()
		for m in fx.unlock_modules:
			if String(m) not in mods:
				mods.append(String(m))
		data.unlocked_modules = mods
	if fx.has("unlock_branch"):
		var cid := String(fx.unlock_branch)
		var branches: Dictionary = data.get("skill_branch", {}).duplicate()
		branches[cid] = "b"
		data.skill_branch = branches
	Profile.save_profile(data, profile_path)
	return {"ok": true, "reason": "", "node": nd, "profile": data}

static func set_skill_branch(char_id: String, branch_key: String, profile_path: String) -> Dictionary:
	const Profile = preload("res://scripts/profile.gd")
	var data := Profile.load_profile(profile_path)
	if char_id not in SKILL_BRANCHES or branch_key not in ["a", "b"]:
		return {"ok": false, "reason": "无效分支", "profile": data}
	var branches: Dictionary = data.get("skill_branch", {"vanguard": "a", "prism": "a", "striker": "a"}).duplicate()
	branches[char_id] = branch_key
	data.skill_branch = branches
	Profile.save_profile(data, profile_path)
	return {"ok": true, "reason": "", "profile": data}

static func compute_bonuses(profile_data: Dictionary) -> Dictionary:
	var out := {
		"bonus_watts": 0, "bonus_capacity": 0, "bonus_armor": 0.0, "bonus_hp": 0.0,
		"regen_delay_delta": 0.0, "heal_mult_bonus": 0.0, "start_skill_energy": 0.0,
		"free_shop_refresh": false, "break_nova": false,
		"skill_branch": {"vanguard": "a", "prism": "a", "striker": "a"},
		"skill_mastery": {"vanguard": 1.0, "prism": 1.0, "striker": 1.0}
	}
	var owned: Array = profile_data.get("tech_nodes", [])
	for n in NODES:
		if String(n.id) not in owned:
			continue
		var fx: Dictionary = n.get("effects", {})
		out.bonus_watts += int(fx.get("bonus_watts", 0))
		out.bonus_capacity += int(fx.get("bonus_capacity", 0))
		out.bonus_armor += float(fx.get("bonus_armor", 0.0))
		out.bonus_hp += float(fx.get("bonus_hp", 0.0))
		out.regen_delay_delta += float(fx.get("regen_delay_delta", 0.0))
		out.heal_mult_bonus += float(fx.get("heal_mult_bonus", 0.0))
		out.start_skill_energy += float(fx.get("start_skill_energy", 0.0))
		if bool(fx.get("free_shop_refresh", false)):
			out.free_shop_refresh = true
		if bool(fx.get("break_nova", false)):
			out.break_nova = true
		var sm := String(fx.get("skill_mastery", ""))
		if sm != "" and out.skill_mastery.has(sm):
			out.skill_mastery[sm] = float(out.skill_mastery[sm]) + 0.12
	var saved_b: Dictionary = profile_data.get("skill_branch", {})
	for cid in ["vanguard", "prism", "striker"]:
		var chosen := String(saved_b.get(cid, "a"))
		if chosen in ["a", "b"]:
			out.skill_branch[cid] = chosen
	return out

static func calc_run_shards(summary: Dictionary) -> int:
	var wave := maxi(1, int(summary.get("wave", 1)))
	var diff_lv := clampi(int(summary.get("diff_level", 1)), 1, 5)
	var won := bool(summary.get("won", false))
	var specials := maxi(0, int(summary.get("special_clears", 0)))
	var base := 10 + wave * 6 + (diff_lv - 1) * 7 + (28 if won else 0) + specials * 12
	return clampi(base, 15, 160)
