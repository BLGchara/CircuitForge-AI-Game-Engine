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
		"a": {"name": "相位过载 · 疾射", "desc": "标准爆发：瞬满弹匣 + 射速/移速飙升 + 追猎针"},
		"b": {"name": "相位分裂 · 弹幕风暴", "desc": "追猎针数 ×1.5 且弹头携带微型分裂，群怪压制拉满"}
	},
	"prism": {
		"a": {"name": "全息折光塔 · 增幅", "desc": "标准折光塔：自动追踪光束并增幅穿过友弹 +35%"},
		"b": {"name": "棱镜寒光塔 · 破盾", "desc": "光束额外 +35% 对盾破盾伤并施加 35% 寒霜减速易伤"}
	},
	"striker": {
		"a": {"name": "绯红闪刃 · 爆裂", "desc": "标准突斩：高伤无敌穿透斩击 + 落点爆裂火花"},
		"b": {"name": "疾风连斩 · 刷新", "desc": "闪刃斩杀任意敌机立刻返还 +1.5 段技能充能并刷新冲刺"}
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
		"short": "基础护甲 +10", "desc": "所有机师初始青色自动护甲上限永久 +10。", "effects": {"bonus_armor": 10.0}},
	{"id": "def_regen_fast", "branch": "defense", "tier": 2, "name": "极速回充阀", "cost": 45, "req": ["def_armor_1"],
		"short": "回甲等待 -0.6s", "desc": "脱战自动回甲等待时间由 3.5 秒缩短至 2.9 秒。", "effects": {"regen_delay_delta": -0.6}},
	{"id": "def_break_nova", "branch": "defense", "tier": 3, "name": "破甲反击脉冲", "cost": 60, "req": ["def_regen_fast"],
		"short": "破甲清弹震飞敌机", "desc": "护甲破碎瞬间向四周爆发 140px 电磁脉冲，清除近身敌弹并强力击退周围敌机！", "effects": {"break_nova": true}},
	{"id": "def_hp_1", "branch": "defense", "tier": 4, "name": "纳米生机舱", "cost": 75, "req": ["def_break_nova"],
		"short": "生命 +10 · 回血 +20%", "desc": "全机师初始红血上限 +10，且所有模块/遗物/黑市的生命回复量 +20%。", "effects": {"bonus_hp": 10.0, "heal_mult_bonus": 0.20}},

	# 3. 机师专精与技能分支线
	{"id": "pilot_vanguard_mod", "branch": "pilot", "tier": 1, "name": "零式 · 弹幕改型", "cost": 50, "req": [],
		"short": "解锁零式 B 技能分支", "desc": "解锁零式·霓虹「相位分裂·弹幕风暴」分支，可在科技树自由切换 A/B 形态。", "effects": {"unlock_branch": "vanguard"}},
	{"id": "pilot_prism_mod", "branch": "pilot", "tier": 2, "name": "星织 · 寒光改型", "cost": 50, "req": [],
		"short": "解锁星织 B 技能分支", "desc": "解锁星织·棱镜「棱镜寒光塔·破盾」分支，塔光束附带高额破盾与寒霜减速。", "effects": {"unlock_branch": "prism"}},
	{"id": "pilot_striker_mod", "branch": "pilot", "tier": 3, "name": "绯刃 · 疾风改型", "cost": 50, "req": [],
		"short": "解锁绯刃 B 技能分支", "desc": "解锁绯刃·过载「疾风连斩·刷新」分支，闪刃斩杀敌机返还 1.5 段充能并刷新冲刺。", "effects": {"unlock_branch": "striker"}},
	{"id": "pilot_skill_cap", "branch": "pilot", "tier": 4, "name": "预充战术核", "cost": 85, "req_any": ["pilot_vanguard_mod", "pilot_prism_mod", "pilot_striker_mod"], "req": [],
		"short": "开局技能 +1 段 (3/4)", "desc": "任意解锁 1 项机师专精即可研发。每波开局额外 +1 段充能，起手即 3/4 能量！", "effects": {"start_skill_energy": 1.0}}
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
	if branch_key == "b" and not is_unlocked(data, "pilot_%s_mod" % char_id):
		return {"ok": false, "reason": "请先在科技树研发该机师改型", "profile": data}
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
		"skill_branch": {"vanguard": "a", "prism": "a", "striker": "a"}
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
	var saved_b: Dictionary = profile_data.get("skill_branch", {})
	for cid in ["vanguard", "prism", "striker"]:
		var chosen := String(saved_b.get(cid, "a"))
		if chosen == "b" and is_unlocked(profile_data, "pilot_%s_mod" % cid):
			out.skill_branch[cid] = "b"
	return out

static func calc_run_shards(summary: Dictionary) -> int:
	var wave := maxi(1, int(summary.get("wave", 1)))
	var diff_lv := clampi(int(summary.get("diff_level", 1)), 1, 5)
	var won := bool(summary.get("won", false))
	var specials := maxi(0, int(summary.get("special_clears", 0)))
	var base := 10 + wave * 6 + (diff_lv - 1) * 7 + (28 if won else 0) + specials * 12
	return clampi(base, 15, 160)
