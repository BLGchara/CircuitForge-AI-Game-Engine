extends RefCounted

const Pattern = preload("res://scripts/pattern.gd")
const Fusion = preload("res://scripts/fusion.gd")
const CUSTOM := "试制"
const MAX_GUN_PARTS := 5
const MAX_PER_GUN_SECTION := 2
const GUN_MUTEX := [["速射", "慢射"], ["扇射", "并排"], ["首击", "尾弹"]]

func gun_count() -> int:
	return gun.size() - gun.count("")

func _mutex_slot(part: String) -> int:
	for pair in GUN_MUTEX:
		if part in pair:
			return gun.find(pair[1] if pair[0] == part else pair[0])
	return -1

func _gun_limits() -> String:
	for pair in GUN_MUTEX:
		if gun.has(pair[0]) and gun.has(pair[1]):
			return "「%s」与「%s」互斥，请先拆下或直接替换。" % pair
	for section in SECTIONS.size():
		if gun.slice(section * 3, section * 3 + 3).count("") < 3 - MAX_PER_GUN_SECTION:
			return "「%s」部位最多安装 %d 件配件。" % [SECTIONS[section], MAX_PER_GUN_SECTION]
	if gun_count() > MAX_GUN_PARTS:
		return "整枪最多安装 %d 件配件（已达上限 %d/%d），请先拆下旧件或直接替换。" % [MAX_GUN_PARTS, MAX_GUN_PARTS, MAX_GUN_PARTS]
	return ""
var design := {}

func copy_board():
	var result = get_script().new(model, 1 if innate_laser else 0)
	result.gun = gun.duplicate()
	result.grid = grid.duplicate()
	result.dirs = dirs.duplicate()
	result.owned = owned.duplicate()
	result.unlocked_set = unlocked_set.duplicate()
	result.boosted = boosted.duplicate(true)
	result.design = design.duplicate(true)
	result.unlimited = unlimited
	result.core = core
	result.bonus_watts = bonus_watts
	return result

# 事务式快照与自动回滚：确保 AI 配装/批量改写满足全部不变量（链路无环、电力合法、同款上限、试制白名单）
func snapshot() -> Dictionary:
	return {
		"model": model,
		"innate_laser": innate_laser,
		"core": core,
		"bonus_watts": bonus_watts,
		"unlimited": unlimited,
		"gun": gun.duplicate(),
		"grid": grid.duplicate(),
		"dirs": dirs.duplicate(),
		"boosted": boosted.duplicate(true),
		"design": design.duplicate(true)
	}

func restore(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	model = int(snap.get("model", model))
	innate_laser = bool(snap.get("innate_laser", innate_laser))
	core = int(snap.get("core", core))
	bonus_watts = int(snap.get("bonus_watts", bonus_watts))
	unlimited = bool(snap.get("unlimited", unlimited))
	gun = snap.get("gun", gun).duplicate()
	grid = snap.get("grid", grid).duplicate()
	dirs = snap.get("dirs", dirs).duplicate()
	boosted = snap.get("boosted", boosted).duplicate(true)
	design = snap.get("design", design).duplicate(true)
	reason = ""

func verify_invariants() -> String:
	if grid.size() != 12 or gun.size() != 12 or grid[0] != "枪械":
		return "电路槽位结构异常。"
	if not valid_links():
		return "电路连线存在回路或重复输入。"
	if not can_fire():
		return "功耗 %d / %d W 超出核心供电上限。" % [power(), limit()]
	var gun_error := _gun_limits()
	if gun_error != "":
		return gun_error
	for i in gun.size():
		if gun[i] != "" and gun[i] not in options(i):
			return "枪械配件部位不匹配。"
	for gp in GUN_PARTS:
		if gun.count(gp) > 1:
			return "枪械配件「%s」超出同款 1 枚上限。" % gp
		if available(gp) < 0:
			return "枪械配件「%s」超出库存。" % gp
	for fp in FLIGHT_PARTS:
		if grid.count(fp) > MAX_SAME_MODULE:
			return "弹道模块「%s」超出同款 %d 枚上限。" % [fp, MAX_SAME_MODULE]
		if available(fp) < 0:
			return "弹道模块「%s」超出库存。" % fp
	if _boosted_turn_count() > 2:
		return "偏折Ⅱ最多强化两枚。"
	if grid.count(CUSTOM) > 1:
		return "每把枪最多安装 1 枚试制件。"
	if grid.has(CUSTOM):
		var perr := Pattern.validate(design)
		if perr != "":
			return "试制件未通过白名单校验：" + perr
	return ""

func apply_transaction(mutator: Callable) -> Dictionary:
	var before := snapshot()
	mutator.call(self)
	var err := verify_invariants()
	if err != "":
		restore(before)
		reason = "沙盒事务回滚：" + err
		return {"ok": false, "rolled_back": true, "error": err, "before": before}
	return {"ok": true, "rolled_back": false, "error": "", "before": before}

# 在克隆上试装，成功后调用者才能替换原电路。
func install(slot: int, data: Dictionary) -> String:
	var error := Pattern.validate(data)
	if error!="":
		return error
	if slot<1 or slot>=grid.size():
		return "请选择弹道板上的可用槽位。"
	var prev: int = grid.find(CUSTOM)
	if prev>=1 and prev!=slot:
		return "每把枪限一枚试制件，请先拆下旧件。"
	var old: String = grid[slot]
	var previous := design
	var was_upgraded := upgraded(false,slot)
	boosted[0].erase(slot)
	grid[slot] = CUSTOM
	design = data.duplicate(true)
	if not valid_links():
		error = "插入后线路无效，请先旋转输出。"
	elif not can_fire():
		error = "需 %d / %d W，请降低功耗或更换核心。" % [power(),limit()]
	elif slot not in _connected_path():
		error = "槽位离线，请先连通线路。"
	if error!="":
		grid[slot] = old
		design = previous
		if was_upgraded:
			boosted[0][slot] = true
	return error


const SPEED := 200.0
const INTERVAL := 0.2
const LIFETIME := 2.0
const EXTEND := 0.5
const HEAVY_PENALTY := 30.0
const TOP_SPEED := 600.0
const SEEK_RANGE_T1 := 220.0
const SEEK_RANGE_T2 := 340.0
const SEEK_RANGE_T3 := 460.0
const NO_HOMING_TARGET := {"found": false, "pos": Vector2.ZERO, "dist": INF, "dir": Vector2.ZERO}
const CORE_NAMES := ["标准","增压","轻量"]
const WATTS := [18, 24, 14]
const RELOAD := [1.5, 2.4, 0.85]
const CORE_DMG_MULT := [1.00, 1.15, 0.88]
const CORE_INTERVAL_MULT := [1.00, 1.38, 0.74]
const CORE_LASER_DPS_MULT := [1.00, 0.95, 1.05]
const CORE_CHARGE_MULT := [1.00, 1.20, 0.80]
const CORE_DESCS := [
	"标准核心 · 18W · 伤害 100% · 射速 100% · 蓄能 100% · 换弹 1.5s",
	"增压核心 · 24W · 实弹+15%/射速-28% · 激光-5%/蓄能慢20% · 换弹 2.4s（大回路上限）",
	"轻量核心 · 14W · 实弹-12%/射速+35% · 激光+5%/蓄能快25% · 换弹 0.85s（高频快蓄）"
]
const CORE_SHORT := [
	"均衡 · 换弹 1.5s",
	"+6W 大回路 · 慢射 2.4s",
	"速射/快蓄 · 0.85s"
]
const GUN_NAMES := ["星弧", "星弧"]
const BEAM_SCALE := 0.75
const HEAD_SCALE := 1.25
const SPLIT_SPEED_MULT := 1.3
const SECONDS_PER_ROUND := 0.65
const MAX_SAME_MODULE := 3
var model := 0
var innate_laser := false
# 每个部位使用三个连续槽位，保留原枪口的 0..2 编号。激光已移除出模块池，改为「星织·棱镜」角色专属光学武器！
const SECTIONS := ["枪口","弹匣","顶针","枪管"]
const GUN_PARTS := ["扇射","并排","收束","扩容","快换","尾弹","速射","慢射","首击","高速","穿透","暴击"]
# 弹道模块库扩充至 16 枚（含 4 枚微虚拟机基础效果模块：寒霜/灼烧/汲取/引力），按 T1/T2/T3 三档渐进解锁
const FLIGHT_PARTS := ["加速","偏折","重弹","延时","减速","索敌","反弹","穿甲","爆炸","命散","分裂","链雷","寒霜","灼烧","汲取","引力"]
const MODULE_TIER := {
	"加速":1,"偏折":1,"重弹":1,"延时":1,"寒霜":1,"灼烧":1,"收束":1,"扩容":1,"快换":1,"速射":1,"高速":1,
	"减速":2,"索敌":2,"反弹":2,"穿甲":2,"汲取":2,"引力":2,"扇射":2,"并排":2,"尾弹":2,"慢射":2,"穿透":2,
	"爆炸":3,"命散":3,"分裂":3,"链雷":3,"首击":3,"暴击":3
}
const STARTER_UNLOCKED := ["加速","偏折","重弹","延时","收束","扩容","快换","速射","高速"]
const COST := {
	"扇射":3,"并排":2,"收束":1,"扩容":2,"快换":1,"尾弹":2,
	"速射":3,"慢射":1,"首击":1,"高速":2,"穿透":2,"暴击":2,
	"加速":2,"偏折":1,"重弹":3,"延时":1,"减速":1,"索敌":2,
	"反弹":2,"穿甲":3,"爆炸":3,"命散":3,"分裂":4,"链雷":4,
	"寒霜":2,"灼烧":2,"汲取":3,"引力":3
}
const EXTRA := {"偏折":1,"分裂":2,"索敌":3,"扩容":2,"加速":1,"反弹":2,"穿甲":2,"链雷":3,"寒霜":2,"灼烧":2,"引力":2}
const HELP := {
	"扩容":"[T1] 弹匣容量 +6。升级后改为 +12。",
	"快换":"[T1] 装填用时缩短 25%。",
	"尾弹":"[T2] 弹匣最后一发的伤害 +30%。",
	"速射":"[T1] 射击间隔缩短 20%，激光输出 +20%，和慢射互斥。",
	"慢射":"[T2] 射击间隔延至 1.3 倍，基础伤害 +50%（单发重击）。",
	"首击":"[T3] 满匣时的第一发伤害 +25%。",
	"高速":"[T1] 初速 +100 px/s。星织专属激光射程同步延长。",
	"穿透":"[T2] 可多命中一台目标，每条光路/弹丸独立计次。",
	"暴击":"[T3] 25% 几率触发 1.75× 会心暴击（激光转化为持续暴击过载增伤）。",
	"扇射":"[T2] 出膛变为 3 支扇形（总伤 +20%），配收束/特效爆发极强。",
	"并排":"[T2] 出膛变为 3 支平行弹（总伤 +20%），适合近距叠加触发。",
	"收束":"[T1] 收窄多发夹角/横距；搭配红蓝融合激光可直接出膛汇聚合成紫光（不装则射平行红蓝光，借反弹合超强紫光）！",
	"加速":"[T1] 速度 ×1.5，升级后 ×2。配合重弹/爆炸激活「动能过载」。",
	"偏折":"[T1] 常驻绕盾，叠2/3增伤18/26%，破盾+10/55/100%。Ⅱ再加伤10%、破盾20%。",
	"重弹":"[T1] 伤害 +3（+20%），速度 ×0.8，额外扣 30 px 射程。",
	"延时":"[T1] 出膛即生效。寿命 +0.5 秒，控距延后触发后续形变。",
	"减速":"[T2] 弹速×0.7，×2迟缓敌机，×3对迟缓目标增伤25%。",
	"索敌":"[T2] 叠加牵引220/340/460px，Ⅲ阶瞬转锁并增伤24%。",
	"反弹":"[T2] 遇掩体或墙面弹射 1 次（Ⅱ级 2 次），每次弹射 +15% 伤；叠 2/3 枚附带 +10%/+20% 通用增伤！",
	"穿甲":"[T2] 额外穿透 +1 目标（Ⅱ级 +2），且无视 50% 护盾减伤！",
	"爆炸":"[T3] 命中在 92 px 内溅射范围伤害，多枚/分裂叠炸极强。",
	"命散":"[T3] 命中散出3/5/7发，×2继承索敌链雷，×3环爆溅射。",
	"分裂":"[T3] 一分为三，每支 40%（总伤 +20%），升级后 47%，强力联动核心。",
	"链雷":"[T3] 命中触发电磁链跃，自动电击 165 px 内邻近敌机（Ⅱ级 2 跳，55% 伤）！",
	"寒霜":"[T1] 命中附加寒缓（-28% 移速 2.2s，Ⅱ级 3.2s），×2 叠加易伤 +15%，×3 命中生成冰域。",
	"灼烧":"[T1] 命中点燃目标持续灼伤（2.5s，Ⅱ级伤 +40%），×2 灼伤叠层，×3 击杀燃烧敌机引爆炎浪。",
	"汲取":"[T2] 命中汲取生命（最多 +1.5 HP / 0.85s 冷却），×2 同步回甲 +2.5，×3 击杀额外回血回能。",
	"引力":"[T2] 命中/终结生成 68px 微型引力漩涡聚怪（Ⅱ级 88px），×2 附带易伤 +15%，×3 结束坍缩爆伤。"
}
const STACK_MASTERIES := {
	"索敌": {"name": "磁暴锁链", "short": "460px 感知 · 锁敌+24%伤 · 击中瞬转锁", "color": Color("55EAE0")},
	"命散": {"name": "星爆破片", "short": "360° 7发环爆破片 · 继承特效与溅射", "color": Color("EE9AFF")},
	"减速": {"name": "时滞重击", "short": "深霜迟缓-40% · 对迟缓目标+25%伤", "color": Color("87D6FF")},
	"偏折": {"name": "相位回旋", "short": "实弹折返 · 破盾×2 · 裂盾震荡", "color": Color("90ACFF")},
	"爆炸": {"name": "核融爆心", "short": "爆炸溅射半径 ×1.25", "color": Color("FF875A")},
	"反弹": {"name": "永动跳弹", "short": "通用 +20% 伤 · 每次弹射回复 +1 弹药", "color": Color("67EBA2")},
	"穿甲": {"name": "裂盾重穿", "short": "破盾 2.0× · 护卫盾穿透率 85%", "color": Color("FCD870")},
	"链雷": {"name": "高压感电", "short": "链跃 205px · 附带 0.6s 感电迟缓", "color": Color("7FACFF")},
	"加速": {"name": "超音穿刺", "short": "额外穿透 +1 · 撞击+15%伤", "color": Color("4FEAC8")},
	"重弹": {"name": "泰坦重锤", "short": "对精英/指挥官/首领 +18%伤", "color": Color("FFAD68")},
	"延时": {"name": "蓄势增幅", "short": "长距飞行/满蓄至高 +25%伤", "color": Color("C4ACFF")},
	"分裂": {"name": "裂变超频", "short": "过载合束与分叉密度额外 +15%伤", "color": Color("F48DCA")},
	"寒霜": {"name": "绝对零度", "short": "命中留下寒霜冻域 · 深度迟缓与易伤", "color": Color("75E2FF")},
	"灼烧": {"name": "烈焰炼狱", "short": "击杀燃烧敌机引爆 95px 炎浪冲击", "color": Color("FF7A45")},
	"汲取": {"name": "猩红虹吸", "short": "击杀额外回复 +2 HP 与 +0.35 技能能量", "color": Color("FF6B8A")},
	"引力": {"name": "奇点坍缩", "short": "漩涡聚怪后触发坍缩冲击高伤", "color": Color("B38CFF")}
}
const STEP := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const ARROW := ["→","↓","←","↑"]
const INITIAL := [0,0,0,1,1,2,2,2,0,0,0,1]
var gun := ["","","", "","","", "","","", "","",""]
var grid := ["枪械","分裂","加速","索敌","","","","","","","",""]
var dirs := INITIAL.duplicate()
var owned := {}
var unlocked_set := {} # 若为空表示全解锁（自由沙盒/测试）；战役模式由 Profile 注入渐进解锁表
var boosted := [{},{}] # 两块板分别按槽位记录升级，拆下时释放额外功耗。
var core := 0
var bonus_watts := 0
var unlimited := false
var reason := ""

func _init(index := 0, laser_override := -1) -> void:
	model = index
	innate_laser = (laser_override == 1) if laser_override >= 0 else (model == 1)
	if model == 1:
		grid[1] = "索敌"
		grid[2] = "爆炸"
		grid[3] = "加速"
	for part in GUN_PARTS + FLIGHT_PARTS:
		owned[part] = 1

static func all_modules() -> Array:
	return FLIGHT_PARTS + GUN_PARTS

func is_unlocked(part: String) -> bool:
	if unlocked_set.is_empty():
		return true
	return unlocked_set.has(part)

func set_unlocked_list(list: Array) -> void:
	unlocked_set.clear()
	for p in list:
		unlocked_set[String(p)] = true

# 检查将某枚芯片装入目标槽位后是否会激活「新的回路共振」，用于货架金光共振指引（降低新手门槛、放大组装爽感）
func would_trigger_new_resonance(is_inner: bool, slot_idx: int, part: String) -> String:
	if part == "" or not is_unlocked(part) or available(part) < 1:
		return ""
	if is_inner and gun.has(part):
		return ""
	if not is_inner and grid.count(part) >= MAX_SAME_MODULE:
		return ""
	var cur_ids := {}
	for r in compile_plan().get("resonances", []):
		cur_ids[String(r.id)] = true
	var probe = copy_board()
	var target_s := slot_idx
	if not is_inner:
		if target_s < 1 or target_s >= probe.grid.size() or probe.grid[target_s] != "":
			var empty_f: int = probe.grid.find("", 1)
			if empty_f >= 1:
				target_s = empty_f
	if not probe.equip(is_inner, target_s, part):
		return ""
	for r in probe.compile_plan().get("resonances", []):
		if not cur_ids.has(String(r.id)):
			return String(r.name)
	return ""

func available(part: String) -> int:
	return owned.get(part,0) - gun.count(part) - grid.count(part)

func options(slot: int) -> Array:
	var base := (slot / 3)*3
	return GUN_PARTS.slice(base,base+3)

func upgraded(inside: bool, slot: int) -> bool:
	return boosted[int(inside)].has(slot)

func limit() -> int:
	return WATTS[core] + bonus_watts

func power() -> int:
	var total := 0
	for inside in [false,true]:
		var slots := gun if inside else grid
		for slot in slots.size():
			var part: String = slots[slot]
			total += int(design.watts) if part==CUSTOM else COST.get(part,0)
			if upgraded(inside,slot) and not (part=="索敌" and innate_laser):
				total += EXTRA.get(part,0)
	return total

func can_fire() -> bool:
	return unlimited or power() <= limit()

func _boosted_turn_count() -> int:
	var count := 0
	for idx in boosted[0]:
		if grid[idx] == "偏折":
			count += 1
	return count

func upgrade(inside: bool, slot: int) -> bool:
	reason = ""
	var part: String = gun[slot] if inside else grid[slot]
	if part=="索敌" and innate_laser:
		reason = "角色专属激光自带索敌Ⅱ，无需额外供电。"
		return false
	if not EXTRA.has(part):
		reason = "可升级扩容、分裂、加速、偏折、索敌、反弹、穿甲或链雷。"
		return false
	var flags: Dictionary = boosted[int(inside)]
	if flags.erase(slot):
		return true
	if part == "偏折" and _boosted_turn_count() >= 2:
		reason = "偏折Ⅱ最多强化两枚。"
		return false
	if not unlimited and power()+EXTRA[part]>limit():
		reason = "升级还需 %d W。请更换核心或卸下组件。" % EXTRA[part]
		return false
	flags[slot] = true
	return true

func next_open_flight_slot(preferred := -1) -> int:
	# 优先沿着当前激活链末端顺延查找下一个空槽，让新手连续点芯片即可零操作自动串联！
	if preferred >= 1 and preferred < grid.size() and grid[preferred] == "":
		var cur_p: Array = compile_plan().path
		if cur_p.is_empty():
			return preferred
		var tail_p: int = cur_p[-1]
		if next_slot(tail_p) == preferred:
			return preferred
		var d_pref := Vector2i(preferred % 4 - tail_p % 4, preferred / 4 - tail_p / 4)
		if STEP.find(d_pref) >= 0:
			return preferred
	var cur_path: Array = compile_plan().path
	if not cur_path.is_empty():
		var tail: int = cur_path[-1]
		var nxt := next_slot(tail)
		if nxt >= 1 and grid[nxt] == "":
			return nxt
		# 末端指向边缘或非空格时，优先找末端相邻的空槽自动拐弯续接
		for d_vec in STEP:
			var dv: Vector2i = d_vec
			var nb: Vector2i = Vector2i(tail % 4, tail / 4) + dv
			if Rect2i(0, 0, 4, 3).has_point(nb):
				var ni: int = nb.y * 4 + nb.x
				if ni >= 1 and grid[ni] == "":
					return ni
	if preferred >= 1 and preferred < grid.size() and grid[preferred] == "":
		return preferred
	return grid.find("", 1)

func smart_append_flight_part(part: String, preferred := -1) -> int:
	var target := next_open_flight_slot(preferred)
	if target < 1:
		reason = "弹道板已满，请先拆下旧芯片或点「清空重搭」。"
		return -1
	if equip(false, target, part):
		return target
	return -1

func clear_layer(inner: bool) -> void:
	if inner:
		gun.fill("")
		boosted[1].clear()
	else:
		grid.fill("")
		grid[0] = "枪械"
		dirs = INITIAL.duplicate()
		boosted[0].clear()
		design = {}
	reason = ""

# 鼠标拖动核心接口 1：槽位间移动或直接互换（完整保留 Ⅱ 级升级状态与试制蓝图，且保证链路合法）
func move_or_swap_slot(inside: bool, from_slot: int, to_slot: int) -> Dictionary:
	reason = ""
	if from_slot == to_slot:
		return {"ok": true, "mode": "noop", "reason": ""}
	if inside:
		if from_slot < 0 or from_slot >= gun.size() or to_slot < 0 or to_slot >= gun.size():
			reason = "无效的枪械槽位。"
			return {"ok": false, "mode": "error", "reason": reason}
		if gun[from_slot] == "":
			reason = "源槽位为空。"
			return {"ok": false, "mode": "error", "reason": reason}
		if from_slot / 3 != to_slot / 3:
			reason = "只能在同部位（%s）内拖动排序。" % SECTIONS[from_slot / 3]
			return {"ok": false, "mode": "error", "reason": reason}
		# 同部位排序保持数量及互斥关系，拒绝非法快照。
		reason = _gun_limits()
		if reason != "":
			return {"ok": false, "mode": "error", "reason": reason}
		var was_empty: bool = gun[to_slot] == ""
		var tmp_g: String = gun[from_slot]
		gun[from_slot] = gun[to_slot]
		gun[to_slot] = tmp_g
		var b_from: bool = boosted[1].has(from_slot)
		var b_to: bool = boosted[1].has(to_slot)
		boosted[1].erase(from_slot)
		boosted[1].erase(to_slot)
		if b_from:
			boosted[1][to_slot] = true
		if b_to:
			boosted[1][from_slot] = true
		return {"ok": true, "mode": "move" if was_empty else "swap", "reason": ""}
	# 外层弹道电路板（0 格为固定枪口）
	if to_slot == 0:
		reason = "枪口是固定发射起点，不能覆盖。"
		return {"ok": false, "mode": "error", "reason": reason}
	if from_slot < 1 or from_slot >= grid.size() or to_slot < 1 or to_slot >= grid.size():
		reason = "无效的弹道槽位。"
		return {"ok": false, "mode": "error", "reason": reason}
	if grid[from_slot] == "":
		reason = "源槽位为空。"
		return {"ok": false, "mode": "error", "reason": reason}
	if grid[to_slot] != "":
		# 两个已装槽位直接互换：保持箭头拓扑与两枚芯片各自的 Ⅱ 级升级状态！
		var tmp_f: String = grid[from_slot]
		grid[from_slot] = grid[to_slot]
		grid[to_slot] = tmp_f
		var bf: bool = boosted[0].has(from_slot)
		var bt: bool = boosted[0].has(to_slot)
		boosted[0].erase(from_slot)
		boosted[0].erase(to_slot)
		if bf:
			boosted[0][to_slot] = true
		if bt:
			boosted[0][from_slot] = true
		return {"ok": true, "mode": "swap", "reason": ""}
	# 移动到空槽：自动修复潜在回路冲突，并在邻近主链末端时自动续接箭头
	var old_grid := grid.duplicate()
	var old_dirs := dirs.duplicate()
	var old_b: Dictionary = boosted[0].duplicate()
	grid[to_slot] = grid[from_slot]
	grid[from_slot] = ""
	if boosted[0].erase(from_slot):
		boosted[0][to_slot] = true
	if not valid_links():
		var fixed := false
		for k in 4:
			dirs[to_slot] = (old_dirs[to_slot] + k) % 4
			if valid_links():
				fixed = true
				break
		if not fixed:
			grid = old_grid
			dirs = old_dirs
			boosted[0] = old_b
			reason = "目标格会造成回路冲突，请先调整箭头方向。"
			return {"ok": false, "mode": "error", "reason": reason}
	var cur_path: Array = compile_plan().path
	if to_slot not in cur_path and not cur_path.is_empty():
		var tail: int = cur_path[-1]
		if tail > 0:
			var delta := Vector2i(to_slot % 4 - tail % 4, to_slot / 4 - tail / 4)
			var dir_idx := STEP.find(delta)
			if dir_idx >= 0:
				var prev_tail_dir: int = dirs[tail]
				dirs[tail] = dir_idx
				if not valid_links():
					dirs[tail] = prev_tail_dir
	return {"ok": true, "mode": "move", "reason": ""}

# 鼠标拖动核心接口 2：从货架直接拖放到指定槽位（自动支持替换旧芯片、整枪互斥无缝切换与部位提醒）
func drop_shelf_part(inside: bool, part: String, to_slot: int) -> Dictionary:
	reason = ""
	if inside:
		var g_idx: int = GUN_PARTS.find(part)
		if g_idx < 0:
			reason = "未知枪械配件。"
			return {"ok": false, "mode": "error", "reason": reason}
		var want_sec: int = g_idx / 3
		if to_slot < 0 or to_slot >= gun.size() or to_slot / 3 != want_sec:
			reason = "「%s」属于「%s」部位，请拖入对应行。" % [part, SECTIONS[want_sec]]
			return {"ok": false, "mode": "error", "reason": reason}
		var was_empty_g: bool = gun[to_slot] == ""
		# 首击与尾弹分属不同部位，先移除冲突件，失败时连同强化状态回滚。
		var snap_g := snapshot()
		var opp_idx := _mutex_slot(part)
		if opp_idx >= 0 and opp_idx != to_slot:
			equip(true, opp_idx, "")
		if equip(true, to_slot, part):
			return {"ok": true, "mode": "install" if was_empty_g and opp_idx < 0 else "replace", "reason": ""}
		var err_g := reason
		restore(snap_g)
		reason = err_g
		return {"ok": false, "mode": "error", "reason": reason}
	if to_slot == 0:
		reason = "枪口是固定发射起点，请拖放到右侧 1~11 号槽位。"
		return {"ok": false, "mode": "error", "reason": reason}
	if to_slot < 1 or to_slot >= grid.size():
		reason = "无效的弹道槽位。"
		return {"ok": false, "mode": "error", "reason": reason}
	var was_empty_f: bool = grid[to_slot] == ""
	if equip(false, to_slot, part):
		return {"ok": true, "mode": "install" if was_empty_f else "replace", "reason": ""}
	return {"ok": false, "mode": "error", "reason": reason}

# 鼠标拖动核心接口 3：将试制蓝图直接拖放到弹道板指定槽位（自动替换旧试制位并智能续接末端箭头）
func drop_blueprint(to_slot: int, data: Dictionary) -> Dictionary:
	reason = ""
	var err := Pattern.validate(data)
	if err != "":
		reason = err
		return {"ok": false, "mode": "error", "reason": reason}
	if to_slot < 1 or to_slot >= grid.size():
		reason = "请将试制芯片拖放到弹道板 1~11 号槽位。"
		return {"ok": false, "mode": "error", "reason": reason}
	var snap := snapshot()
	var prev_custom: int = grid.find(CUSTOM)
	if prev_custom >= 1 and prev_custom != to_slot:
		grid[prev_custom] = ""
		boosted[0].erase(prev_custom)
	var was_empty: bool = grid[to_slot] == ""
	boosted[0].erase(to_slot)
	grid[to_slot] = CUSTOM
	design = data.duplicate(true)
	if not valid_links():
		var fixed := false
		for k in 4:
			dirs[to_slot] = (dirs[to_slot] + 1) % 4
			if valid_links():
				fixed = true
				break
		if not fixed:
			restore(snap)
			reason = "目标格会造成回路冲突，请先调整箭头。"
			return {"ok": false, "mode": "error", "reason": reason}
	if to_slot not in compile_plan().path:
		var cur_p: Array = compile_plan().path
		if not cur_p.is_empty():
			var tail: int = cur_p[-1]
			if tail > 0:
				var delta := Vector2i(to_slot % 4 - tail % 4, to_slot / 4 - tail / 4)
				var dir_idx := STEP.find(delta)
				if dir_idx >= 0:
					var old_td: int = dirs[tail]
					dirs[tail] = dir_idx
					if not valid_links():
						dirs[tail] = old_td
	if not can_fire():
		var need_str := "需 %d / %d W，请降低功耗或更换核心。" % [power(), limit()]
		restore(snap)
		reason = need_str
		return {"ok": false, "mode": "error", "reason": reason}
	return {"ok": true, "mode": "install" if was_empty else "replace", "reason": ""}

func equip(inside: bool, slot: int, part: String) -> bool:
	reason = ""
	var slots := gun if inside else grid
	if slot < 0 or slot >= slots.size() or (not inside and slot == 0):
		reason = "枪械是固定接口。"
		return false
	var old: String = slots[slot]
	if old == part:
		return true
	if part!="":
		if part not in (options(slot) if inside else FLIGHT_PARTS):
			reason = "该部位无法安装此组件。"
			return false
		if not is_unlocked(part):
			reason = "模块「%s」(T%d) 尚未解锁！推进波次、黑市探索或输入作弊码解锁。" % [part, int(MODULE_TIER.get(part, 2))]
			return false
		if inside and gun.has(part):
			reason = "同种枪械模块只能安装一枚。"
			return false
		if not inside and grid.count(part) >= MAX_SAME_MODULE:
			reason = "同种模块每把枪最多添加 %d 个。" % MAX_SAME_MODULE
			return false
		if inside:
			slots[slot] = part
			reason = _gun_limits()
			slots[slot] = old
			if reason != "":
				return false
		if available(part)<1:
			reason = "没有空闲的这类芯片，先拆下或击破敌机。"
			return false
	var before: int = 0 if unlimited else power()
	var flags: Dictionary = boosted[int(inside)]
	var was_upgraded := flags.erase(slot)
	var old_dirs := dirs.duplicate()
	slots[slot] = part
	# 降低操作繁复度：往空槽安装芯片时，若恰好位于当前活跃线路末端的相邻格，自动把末端箭头接过来。
	if not inside and part != "" and old == "":
		var cur_path: Array = _connected_path()
		if slot not in cur_path and not cur_path.is_empty():
			var tail: int = cur_path[-1]
			if tail > 0:
				var delta := Vector2i(slot % 4 - tail % 4, slot / 4 - tail / 4)
				var dir_idx := STEP.find(delta)
				if dir_idx >= 0:
					dirs[tail] = dir_idx
					if not valid_links():
						dirs = old_dirs.duplicate()
	if not can_fire() and power() > before and part!="":
		reason = "需要 %d / %d W，试试按 C 切换核心。" % [power(),limit()]
	elif not inside and not valid_links():
		reason = "会造成回路或重复输入，先调整方向。"
	else:
		return true
	slots[slot] = old
	dirs = old_dirs
	if was_upgraded:
		flags[slot] = true
	return false

func next_slot(i: int) -> int:
	if grid[i]=="":
		return -1
	var next: Vector2i = Vector2i(i%4,i/4)+STEP[dirs[i]]
	if not Rect2i(0,0,4,3).has_point(next):
		return -1
	return next.y*4+next.x

# 检查所有已布线的片段，包括暂时没接到枪口的部分。
func valid_links() -> bool:
	var incoming := {}
	for i in grid.size():
		var target := next_slot(i)
		if target < 0 or grid[target] == "":
			continue
		if target == 0 or incoming.has(target):
			return false
		incoming[target] = i
	for start in incoming:
		var seen := {}
		var slot: int = start
		while incoming.has(slot):
			if seen.has(slot):
				return false
			seen[slot] = true
			slot = incoming[slot]
	return true

func rotate_slot(slot: int) -> bool:
	reason = ""
	if slot<=0 or slot>=grid.size():
		reason = "枪械接口固定向右。"
		return false
	var old: int = dirs[slot]
	for k in range(1,4):
		dirs[slot] = (old+k)%4
		if valid_links():
			return true
	dirs[slot] = old
	reason = "没有其他合法方向。"
	return false

# 出膛阵形用 (夹角, 横向偏移) 描述。线性读取，先收束再扇射与反过来不同。
func formation() -> Array:
	var pattern := [Vector2.ZERO]
	for part in gun.slice(0,3):
		if part == "收束":
			for i in pattern.size():
				pattern[i] *= 0.5
		elif part in ["扇射","并排"]:
			var offset := Vector2(0.19,0) if part=="扇射" else Vector2(0,15)
			for ray in pattern:
				if part=="扇射":
					offset.x = maxf(offset.x,absf(ray.x)+0.19)
				else:
					offset.y = maxf(offset.y,absf(ray.y)+15)
			pattern.append(offset)
			pattern.append(-offset)
	return pattern

# 预览和实际飞行共用速度公式。先分段积分，再单独扣除重弹的距离。
static func speed_after(speed: float, chip: Variant) -> float:
	if chip is Dictionary:
		return clampf(speed*chip.factor,80,TOP_SPEED) if chip.op=="speed" else speed
	match chip:
		"加速Ⅱ": return minf(TOP_SPEED, speed*2.0)
		"加速": return minf(TOP_SPEED, speed*1.5)
		"减速": return maxf(80, speed*0.7)
		"重弹": return maxf(80, speed*0.8)
	return speed

static func shot_seek_level(b: Dictionary) -> int:
	var level: int = int(b.get("seek", 0))
	return clampi(level, 2 if bool(b.get("tracking", false)) else 0, 3)

static func seek_range(level: int) -> float:
	return SEEK_RANGE_T3 if level >= 3 else (SEEK_RANGE_T2 if level == 2 else SEEK_RANGE_T1)

static func seek_damage_mult(level: int) -> float:
	return 1.24 if level >= 3 else (1.12 if level == 2 else 1.0)

static func seek_proximity(dist: float, max_range: float) -> float:
	return clampf(1.0 - dist / maxf(1.0, max_range), 0.0, 1.0)

static func homing_hit(origin: Vector2, pos: Vector2) -> Dictionary:
	var delta: Vector2 = pos - origin
	var dist: float = delta.length()
	return {"found": true, "pos": pos, "dist": dist, "dir": delta / dist if dist > 0.0 else Vector2.ZERO}

# 战役与靶场只负责选靶，弧线和牵引强度共用同一条曲线。
static func steer_shot(b: Dictionary, hit: Dictionary, level: int, dt: float, instant := false) -> void:
	# 紫弹自带无限穿透。一阶只牵引至首击，防止绕着已穿透的目标反复打转。
	# 二阶仍持续追踪，三阶仍可在穿透后立即转锁。
	var guided_purple: bool = level == 1 and b.get("tone") == "purple"
	if not hit.found or (guided_purple and not b.pierce_hits.is_empty()):
		b["homing_active"] = false
		b["homing_strength"] = 0.0
		return
	var prox: float = seek_proximity(float(hit.dist), seek_range(level))
	b["homing_active"] = true
	b["homing_target_pos"] = hit.pos
	b["homing_strength"] = prox
	if hit.dir.is_zero_approx():
		return
	if instant:
		b.v = hit.dir * b.v.length()
		return
	var rate: float = (lerpf(8.5, 22.0, pow(prox, 1.15)) if level >= 3
		else lerpf(6.0, 16.5, pow(prox, 1.25)) if level == 2
		else lerpf(3.2, 9.5, pow(prox, 1.35)))
	var velocity: Vector2 = b.v
	# 首击已经在正前方的命中范围内时保留融合航向，避免细小校正被长距离反弹放大。
	if guided_purple and velocity.dot(hit.dir) > 0.0 and absf(velocity.normalized().cross(hit.dir)) * hit.dist <= 18.0:
		return
	var diff: float = velocity.angle_to(hit.dir)
	b.v = velocity.rotated(clampf(diff, -rate * dt, rate * dt))

static func turn_base_damage_mult(turn_level: int, turn_boosted := 0) -> float:
	if turn_level <= 0:
		return 1.0
	return (1.26 if turn_level >= 3 else (1.18 if turn_level == 2 else 1.0)) + 0.10 * clampi(turn_boosted, 0, 2)

static func ricochet_base_damage_mult(ricochet_stacks: int) -> float:
	if ricochet_stacks >= 3:
		return 1.20
	if ricochet_stacks == 2:
		return 1.10
	return 1.0

static func turn_flank_damage_mult(turn_level: int) -> float:
	return [1.0, 1.14, 1.28, 1.40][clampi(turn_level, 0, 3)]

static func turn_shield_damage_mult(turn_level: int, turn_boosted := 0) -> float:
	if turn_level <= 0:
		return 1.0
	return (2.0 if turn_level >= 3 else (1.55 if turn_level == 2 else 1.10)) + 0.20 * clampi(turn_boosted, 0, 2)

# 只有正面来弹切入侧翼。沿盾面外沿取两个航点，越过盾缘后向核心收口。
static func flank_direction(track: Dictionary, target_id: int, origin: Vector2, heading: Vector2,
		center: Vector2, angle: float, radius: float) -> Vector2:
	var front := Vector2.from_angle(angle)
	var rel := origin - center
	var side := front.orthogonal()
	if int(track.get("flank_id", -1)) != target_id:
		if rel.length_squared() > 152.0 * 152.0 or rel.normalized().dot(front) < cos(1.05):
			return Vector2.ZERO
		if rel.dot(heading) >= 0.0 or absf(rel.cross(heading)) > radius + 8.0:
			return Vector2.ZERO
		track.flank_id = target_id
		track.wing = 1.0 if rel.dot(side) >= 0.0 else -1.0
		track.flanked_shield = false
		track.wing_reached = false
	side *= float(track.wing)
	var margin := radius + 20.0
	if rel.dot(side) >= margin * 0.86:
		track.wing_reached = true
	if track.wing_reached:
		# 离开正面扇区即记入侧击，不能等到跨过中心线才标记，近侧已可能命中。
		if rel.normalized().dot(front) < cos(1.05):
			track.flanked_shield = true
		if rel.dot(front) <= 2.0:
			return origin.direction_to(center)
		var curve := smoothstep(0.0, margin * 0.62, rel.dot(front))
		return origin.direction_to(center + side * margin * curve - front * 20.0)
	var offset := minf(rel.dot(front), margin * 0.70)
	return origin.direction_to(center + side * margin + front * offset)

static func steer_flank(b: Dictionary, target_id: int, center: Vector2, angle: float, radius: float) -> bool:
	if target_id in b.seen:
		return false
	var v: Vector2 = b.v
	var dir := flank_direction(b, target_id, b.p, v.normalized(), center, angle, radius)
	if dir.is_zero_approx():
		return false
	b.v = dir * v.length()
	return true

# 只在命中时结算，穿透、分裂或折返不改写弹丸的基础伤害。
static func shot_impact_damage(b: Dictionary) -> float:
	var amount: float = float(b.damage)
	var counts: Dictionary = b.stack_counts
	if b.homing_active:
		# 试制件的定时 seek 只改变牵引，锁定增伤取出膛时的常驻索敌阶数。
		amount *= seek_damage_mult(int(b.seek_damage_level))
	if not b.get("turn_scaled", false):
		amount *= turn_base_damage_mult(b.turn_level, int(b.get("turn_boosted", 0)))
	amount *= ricochet_base_damage_mult(int(counts.get("反弹", 0)))
	if int(counts.get("加速", 0)) >= 3:
		amount *= 1.15
	if int(counts.get("延时", 0)) >= 3:
		amount *= 1.0 + minf(0.25, floorf((float(b.flight_time) + 0.000001) / 0.5) * 0.10)
	return amount

# 实弹和激光共用星焰。刷新保留相位与下次结算时间，避免同帧重复命中。
const MAX_BURN_ZONES := 6
const BURN_INTERVAL := 0.25

static func _merge_burn(zone: Dictionary, center: Vector2, radius: float, damage: float, duration: float, origin_mult := -1.0) -> void:
	var stacks := mini(4, int(zone.get("merge_stacks", 1)) + 1)
	var base_r := float(zone.get("base_radius", zone.radius))
	var old_r := float(zone.radius)
	var base_d := float(zone.get("base_damage", zone.damage))
	# 伤害与其出膛倍率一起保留，防止合并后重复计算临时增伤。
	if damage >= base_d:
		base_d = damage
		if origin_mult > 0.0:
			zone.burn_live_mult = origin_mult
		else:
			zone.erase("burn_live_mult")
	zone.base_radius = base_r
	zone.base_damage = base_d
	zone.merge_stacks = stacks
	zone.center = Vector2(zone.center).lerp(center, 1.0 / stacks)
	zone.p = zone.center
	zone.radius = minf(minf(132.0, base_r * 1.88), sqrt(old_r * old_r + radius * radius * 0.44))
	zone.damage = base_d * (1.0 + float(stacks - 1) * 0.60)
	zone.life = minf(4.6, maxf(float(zone.life), duration) + 0.45)
	zone.max_life = maxf(float(zone.max_life), float(zone.life))
	zone.merge_flash = 0.36

static func spawn_burn_zone(shots: Array, shot_cap: int, center_p: Vector2, star_damage: float, op: Dictionary, origin_mult := -1.0) -> void:
	var dur: float = maxf(float(op.seconds) * 2.2, 2.4)
	var ticks: float = floorf(dur / BURN_INTERVAL) + 1.0
	var tick_dmg: float = (star_damage * float(int(op.count)) * 1.35) / ticks
	var burn_count := 0
	var oldest_idx := -1
	for idx in shots.size():
		var ez: Dictionary = shots[idx]
		if not ez.get("burn_zone", false):
			continue
		if center_p.distance_to(ez.center) <= (float(op.radius) + float(ez.radius)) * 0.92:
			_merge_burn(ez, center_p, float(op.radius), tick_dmg, dur, origin_mult)
			# 每次移动圆心后重扫，最多吞并 MAX_BURN_ZONES - 1 次。
			var i := 0
			while i < shots.size():
				var other: Dictionary = shots[i]
				if not is_same(ez, other) and other.get("burn_zone", false) and Vector2(ez.center).distance_to(other.center) <= (float(ez.radius) + float(other.radius)) * 0.92:
					_merge_burn(ez, other.center, other.radius, other.get("base_damage", other.damage), other.life, other.get("burn_live_mult", -1.0))
					shots.remove_at(i)
					i = 0
				else:
					i += 1
			return
		burn_count += 1
		if oldest_idx < 0:
			oldest_idx = idx
	if burn_count >= MAX_BURN_ZONES:
		shots.remove_at(oldest_idx)
	if shots.size() >= shot_cap:
		return
	shots.append({
		"p": center_p, "v": Vector2.ZERO, "steps": [], "index": 0,
		"tone": "", "pair": 0, "rule": {}, "gun_id": -1, "module_id": "", "bounces": 0,
		"base_range": float(op.radius), "hit_wait": {},
		"star": true, "orbit": {}, "shard": false,
		"delay": 99.0, "damage": tick_dmg, "source": -1,
		"armed": false, "blast": 0, "seek": 0,
		"ricochet": 0, "armor_pierce": 0, "chain_lightning": 0, "crit_chance": 0.0,
		"burn_zone": true, "center": center_p, "radius": float(op.radius),
		"base_radius": float(op.radius), "base_damage": tick_dmg, "merge_stacks": 1, "merge_flash": 0.0,
		"phase": 0.0, "omega": TAU * float(op.rpm) / 60.0, "count": int(op.count),
		"tick_cd": 0.0, "tick_interval": BURN_INTERVAL,
		"life": dur, "max_life": dur, "remaining": 9999.0,
		"trail": [], "effect": 0.0, "pierce": 0, "seen": [], "tracking": false, "split_depth": 0
	})
	if origin_mult > 0.0:
		shots[-1].burn_live_mult = origin_mult

static func advance_burn_zone(b: Dictionary, dt: float) -> int:
	# 首跳在 t=0，末帧只结算寿命以内的跳数。
	var step: float = minf(float(b.life), dt)
	b.merge_flash = maxf(0.0, float(b.get("merge_flash", 0.0)) - dt)
	b.phase += b.omega * step
	b.life -= step
	b.tick_cd -= step
	var ticks := 0
	while float(b.tick_cd) <= 0.000001:
		b.tick_cd += b.tick_interval
		ticks += 1
	return ticks

# 玩家主动开火碰到弹幕上限时，优先回收次生残弹（split/shard/nova）或剩余寿命最短的旧常规弹；
# 严禁回收星焰燃烧区、主动技实体弹、已融合紫弹或本轮齐射尾部刚生成的弹丸。
static func make_room_for_primary_shot(shots: Array, shot_cap: int, keep_tail := 0) -> bool:
	var cap: int = maxi(0, shot_cap)
	var need: int = shots.size() - cap + 1
	if need <= 0:
		return true
	if cap <= 0:
		return false
	var limit: int = maxi(0, shots.size() - maxi(0, keep_tail))
	var candidates: Array = []
	for i in limit:
		var s: Dictionary = shots[i]
		if bool(s.get("burn_zone", false)) or bool(s.get("pure_skill", false)) or String(s.get("tone", "")) == "purple":
			continue
		var is_secondary: bool = int(s.get("split_depth", 0)) > 0 or bool(s.get("shard", false)) or bool(s.get("nova_child", false))
		var life_val: float = float(s.get("life", 0.0))
		if not is_finite(life_val):
			life_val = 0.0
		candidates.append({"idx": i, "tier": 0 if is_secondary else 1, "life": life_val})
	if candidates.size() < need:
		return false
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.tier != b.tier:
			return a.tier < b.tier
		if a.life != b.life:
			return a.life < b.life
		return a.idx < b.idx
	)
	var remove_indices: Array = []
	for k in need:
		remove_indices.append(int(candidates[k].idx))
	remove_indices.sort()
	for k in range(remove_indices.size() - 1, -1, -1):
		shots.remove_at(int(remove_indices[k]))
	return true

# 战役与靶场共用的分裂+过载合束辅助，保证双端伤害浓缩倍率与子弹快照一致。
static func split_shot_into(shots: Array, b: Dictionary, angles: Array, shot_cap: int, max_split_depth: int) -> int:
	var ordered: Array
	if angles.size() == 3 and angles[0] == 0.0 and absf(float(angles[1])) <= absf(float(angles[2])) + 0.0001:
		ordered = angles
	else:
		ordered = angles.duplicate()
		ordered.sort_custom(func(a, c): return absf(a) < absf(c))
	var velocity: Vector2 = b.v
	var cur_depth: int = int(b.get("split_depth", 0))
	var want_extra: int = ordered.size() - 1
	var allowed: int = 0 if cur_depth >= max_split_depth else mini(want_extra, maxi(0, shot_cap - shots.size()))
	var skipped: int = want_extra - allowed
	if skipped > 0:
		b.damage *= float(ordered.size()) / float(1 + allowed) * condense_bonus(b, b.stack_counts)
		b.effect = 0.22
	b.split_depth = cur_depth + 1
	b.v = velocity.rotated(ordered[0])
	# 中路复用原弹，和两侧新弹同时进入子弹阶段。
	_apply_child_visual(b, b)
	for i in range(1, 1 + allowed):
		var child := b.duplicate()
		child.trail = []
		child.hit_wait = b.hit_wait.duplicate()
		child.seen = b.seen.duplicate()
		child.v = velocity.rotated(ordered[i])
		_apply_child_visual(child, b)
		shots.append(child)
	return skipped

# 1280×720 战区轻量均匀空间网格（80px 步长，仅清空脏格），将高弹幕碰撞从 O(S×E) 降为 O(S)。
class SpatialGrid extends RefCounted:
	const CELL := 80.0
	const INV_CELL := 1.0 / 80.0
	const COLS := 17
	const ROWS := 10
	var cells: Array = []
	var dirty: Array[int] = []

	func _init() -> void:
		cells.resize(COLS * ROWS)
		for i in cells.size():
			cells[i] = []

	func clear() -> void:
		for c in dirty:
			cells[c].clear()
		dirty.clear()

	func insert(idx: int, p: Vector2, rad: float) -> void:
		var x0: int = clampi(int((p.x - rad) * INV_CELL), 0, COLS - 1)
		var x1: int = clampi(int((p.x + rad) * INV_CELL), 0, COLS - 1)
		var y0: int = clampi(int((p.y - rad) * INV_CELL), 0, ROWS - 1)
		var y1: int = clampi(int((p.y + rad) * INV_CELL), 0, ROWS - 1)
		for cy in range(y0, y1 + 1):
			var row_base: int = cy * COLS
			for cx in range(x0, x1 + 1):
				var ci: int = row_base + cx
				var bucket: Array = cells[ci]
				if bucket.is_empty():
					dirty.append(ci)
				bucket.append(idx)

	func bucket(p: Vector2) -> Array:
		var cx: int = clampi(int(p.x * INV_CELL), 0, COLS - 1)
		var cy: int = clampi(int(p.y * INV_CELL), 0, ROWS - 1)
		return cells[cy * COLS + cx]

# 每个场景独立持有事件状态。只消费编译后的固定参数，不保存场景引用或任意回调。
const MAX_ZONES := 14
const MAX_VOID_ZONES := 2
const ZONE_SPACING := 42.0

const TRAIT_ARRAYS := {"zone":"zones", "motion":"motions", "utility":"utilities", "visual":"visuals"}
const NO_TRAITS := []

static func visual_scale(visuals: Array) -> float:
	var scale := 1.0 if visuals.is_empty() else 0.75
	for vis in visuals:
		scale = maxf(scale, float(vis.get("scale", 1.0)))
	return clampf(scale, 0.75, 1.55)

# 配方保存两个阶段，飞行快照只暴露当前轮廓。功耗另按两阶段中较大尺寸核定。
static func _primary_scale(visuals: Array) -> float:
	return 1.0 if visuals.is_empty() else clampf(float(visuals[0].get("scale", 1.0)), 0.75, 1.55)

static func _apply_child_visual(child: Dictionary, parent: Dictionary) -> void:
	var stages: Array = parent.get("visuals", NO_TRAITS)
	var vis: Dictionary = parent.get("child_visual", stages[1] if stages.size() >= 2 else {})
	if vis.is_empty():
		vis = parent.get("visual", stages[0] if not stages.is_empty() else {})
	if not vis.is_empty():
		child.visual = vis.duplicate(true)
		child.visuals = [child.visual]
		child.shot_scale = _primary_scale(child.visuals)

static func shot_hit_radius(b: Dictionary) -> float:
	if b.has("shot_scale"):
		return 6.0 * clampf(float(b.shot_scale), 0.75, 1.55)
	return 6.0 * _primary_scale(Events.traits(b, "visual"))

static func init_shot_traits(shot: Dictionary, spec: Dictionary) -> void:
	Fusion.init_traits(shot, spec)
	for key in TRAIT_ARRAYS:
		var items := Events.traits(spec, key)
		if not items.is_empty():
			# 融合器按红弹优先选整组参数，解包后单数键仍是原始首项。
			items = items[0].get("_layers", items)
			shot[key] = items[0]
		shot[TRAIT_ARRAYS[key]] = items
	if not shot.statuses.is_empty():
		shot.status = shot.statuses[0]
	if not shot.motions.is_empty():
		shot.motion_origin = shot.p
		shot.motion_life = shot.life
	var stages: Array = shot.visuals
	shot.child_visual = stages[1] if stages.size() >= 2 else spec.get("child_visual", {})
	if stages.size() >= 2:
		shot.visuals = [stages[0]]
	shot.shot_scale = _primary_scale(stages) if not stages.is_empty() else float(spec.get("shot_scale", 1.0))

# 旧 Fusion.merged_traits 浅复制每组首项。仅在配对期间封装多层快照，不污染配方或跨枪拼接。
static func resolve_fusions(world) -> void:
	var wrapped := []
	for b in world.shots:
		if b.tone != "red" and b.tone != "blue":
			continue
		for key in TRAIT_ARRAYS:
			var items: Array = b.get(TRAIT_ARRAYS[key], NO_TRAITS)
			if key == "visual" and not items.is_empty() and not b.get("child_visual", {}).is_empty():
				items = [items[0], b.child_visual]
			if items.size() > 1:
				wrapped.append([b, key, b[key]])
				b[key] = items[0].duplicate()
				b[key]._layers = items
	Fusion.resolve(world)
	for entry in wrapped:
		entry[0][entry[1]] = entry[2]

class Events:
	static func traits(source: Dictionary, key: String) -> Array:
		var items: Array = source.get(TRAIT_ARRAYS[key], NO_TRAITS)
		# 旧调用方可在编译后直接替换单槽字典。多层时始终以完整列表为准。
		if items.size() > 1 or not source.has(key) or source[key].is_empty():
			return items
		if items.is_empty() or not is_same(items[0], source[key]):
			return [source[key]]
		return items

	const SOUNDS := {"ice":"frost_trail", "fire":"blast", "void":"fusion", "volt":"laser_hit", "poison":"hit"}
	const TICKS := {"dot":[0.30, 8.4], "shock":[0.45, 5.4], "slow":[0.35, 2.8], "pull":[0.40, 1.65]}
	const DOT_TICKS := {"burn":8.0, "poison":6.8}
	const STACK_CD := 0.22
	const STACK_WEIGHTS := [1.0, 0.5, 0.25]
	var zones := []
	var fading_zones := []
	var turrets := []
	var beam_wait := 0.0
	var device_wait := 0.0
	var leech_wait := 0.0
	var void_wait := 0.0

	func reset() -> void:
		zones.clear()
		fading_zones.clear()
		turrets.clear()
		beam_wait = 0.0
		device_wait = 0.0
		leech_wait = 0.0
		void_wait = 0.0

	func _evict_zone(idx: int) -> void:
		if idx < 0 or idx >= zones.size():
			return
		var old: Dictionary = zones[idx]
		zones.remove_at(idx)
		if fading_zones.size() >= 20:
			fading_zones.pop_front()
		fading_zones.append({
			"p": old.p, "radius": float(old.radius), "element": String(old.element),
			"stacks": int(old.get("stacks", 1)), "fade_life": 0.22, "fade_max": 0.22
		})

	# 引力黑洞专项生成：优先与覆盖重叠的现有黑洞吞并叠层（平滑移向敌群质心、扩大半径并封顶寿命），
	# 独立节流且同屏上限 2 座（绝不把火海/冰域挤出 MAX_ZONES）。
	func spawn_void(center: Vector2, radius: float, seconds: float, power: float, force := false) -> bool:
		var best_i := -1
		var best_d := INF
		for i in zones.size():
			var z: Dictionary = zones[i]
			if z.element == "void" and z.effect == "pull":
				var merge_dist: float = (float(z.radius) + radius) * 0.65
				var d := center.distance_to(z.p)
				if d <= merge_dist and d < best_d:
					best_d = d
					best_i = i
		if best_i >= 0:
			var z: Dictionary = zones[best_i]
			var can_stack: bool = force or float(z.get("merge_cd", 0.0)) <= 0.000001
			if can_stack:
				var stacks := mini(3, int(z.get("stacks", 1)) + 1)
				z.stacks = stacks
				z.p = Vector2(z.p).lerp(center, 0.16)
				var base_r := maxf(float(z.get("base_radius", z.radius)), radius)
				var base_pw := maxf(float(z.get("base_power", z.power)), power)
				z.base_radius = base_r
				z.base_power = base_pw
				z.radius = minf(118.0, base_r * (1.0 + 0.09 * float(stacks - 1)))
				# 吞并只扩大控制范围、牵引力和寿命，独立黑洞的伤害按场域衰减。
				z.power = base_pw
				z.pull_mult = 1.0 + 0.20 * float(stacks - 1)
				z.life = minf(2.6, maxf(float(z.life), seconds) + 0.30)
				z.max_life = maxf(float(z.max_life), float(z.life))
				z.merge_flash = 0.28
				z.merge_cd = 0.38
			else:
				z.life = maxf(float(z.life), minf(seconds, 1.5))
			zones.remove_at(best_i)
			zones.append(z)
			return false
		if not force and void_wait > 0.000001:
			return false
		var void_idx: Array[int] = []
		for i in zones.size():
			if zones[i].element == "void" and zones[i].effect == "pull":
				void_idx.append(i)
		if void_idx.size() >= MAX_VOID_ZONES:
			var drop_i: int = void_idx[0]
			for vi in void_idx:
				if float(zones[vi].life) < float(zones[drop_i].life):
					drop_i = vi
			_evict_zone(drop_i)
		elif zones.size() >= MAX_ZONES:
			_evict_zone(0)
		zones.append({
			"p": center, "radius": radius, "base_radius": radius,
			"life": seconds, "max_life": seconds, "born_t": 0.0,
			"power": power, "base_power": power, "pull_mult": 1.0,
			"effect": "pull", "element": "void",
			"stacks": 1, "merge_flash": 0.22, "merge_cd": 0.38
		})
		if not force:
			void_wait = 0.42
		return true

	func spawn_zone(p: Vector2, op: Dictionary, renew_pad := 0.0) -> bool:
		if op.element == "void" and op.effect == "pull":
			return spawn_void(p, float(op.radius), float(op.seconds), float(op.power), true)
		for i in zones.size():
			var z: Dictionary = zones[i]
			if z.element == op.element and z.effect == op.effect:
				var merge_r := 28.0 + renew_pad
				if p.distance_squared_to(z.p) <= merge_r * merge_r:
					z.life = maxf(z.life, op.seconds)
					z.max_life = maxf(z.max_life, op.seconds)
					z.power = maxf(z.power, op.power)
					z.radius = maxf(z.radius, op.radius)
					zones.remove_at(i)
					zones.append(z)
					return false
		if zones.size() >= MAX_ZONES:
			_evict_zone(0)
		zones.append({"p":p, "radius":op.radius, "life":op.seconds, "max_life":op.seconds, "born_t":0.0,
			"power":op.power, "effect":op.effect, "element":op.element})
		return true

	func trail(world, b: Dictionary, start: Vector2) -> void:
		# 所有沿途场域使用同一固定间距，每种从同一帧起点独立铺设。
		var length := start.distance_to(b.p)
		var distance := float(b.get("zone_distance", 0.0))
		for op in Events.traits(b, "zone"):
			if op.trigger != "trail":
				continue
			var offset := ZONE_SPACING - distance
			var created := false
			while offset <= length and length > 0.0:
				created = spawn_zone(start.lerp(b.p, offset / length), op) or created
				offset += ZONE_SPACING
			b.zone_distance = ZONE_SPACING + length - offset
			if created:
				world.play_sfx(SOUNDS[op.element], 1.0, 120)

	static func _resolve_device_visual(source: Dictionary) -> Dictionary:
		var child_vis: Dictionary = source.get("child_visual", {})
		if not child_vis.is_empty():
			return child_vis
		var stages: Array = source.get("visuals", NO_TRAITS)
		if stages.size() >= 2 and stages[1] is Dictionary and not stages[1].is_empty():
			return stages[1]
		var vis: Dictionary = source.get("visual", {})
		if not vis.is_empty():
			return vis
		if not stages.is_empty() and stages[0] is Dictionary and not stages[0].is_empty():
			return stages[0]
		return {}

	# 装置只在第一处命中或终点部署一轮，装置弹无事件词条。
	func impact(world, b: Dictionary, event: String, damage: float) -> void:
		for zone in Events.traits(b, "zone"):
			if zone.trigger == event and spawn_zone(b.p, zone):
				world.play_sfx(SOUNDS[zone.element], 1.0, 120)
		if not b.get("deployed", false):
			var dvis := _resolve_device_visual(b)
			for op in Events.traits(b, "utility"):
				b.deployed = true
				deploy(world, b.p, op, damage, dvis)

	func beam_events(world, trace, plan: Dictionary, damage: float, prop_count := 0) -> void:
		if beam_wait <= 0.000001:
			var layers := Events.traits(plan, "zone")
			# 超长光路均匀抽样，避免最后一种场域一次挤掉前面所有场域。
			var quota := floori(float(MAX_ZONES) / maxi(1, layers.size()))
			for zone in layers:
				var points: PackedVector2Array = trace.zone_points(zone.trigger, prop_count)
				var renew_pad := 10.0 if zone.trigger == "trail" else 0.0
				var created := false
				for i in mini(points.size(), quota):
					var idx := i if points.size() <= quota else roundi(float(i) * (points.size() - 1) / (quota - 1))
					created = spawn_zone(points[idx], zone, renew_pad) or created
				if not points.is_empty():
					beam_wait = 0.26 if zone.trigger == "trail" else 0.20
				if created:
					world.play_sfx(SOUNDS[zone.element], 1.0, 120)
		var utilities := Events.traits(plan, "utility")
		if device_wait > 0.000001 or utilities.is_empty():
			return
		var dvis := _resolve_device_visual(plan)
		for hit in trace.contacts:
			if hit.target >= prop_count:
				for op in utilities:
					deploy(world, hit.point, op, damage * hit.scale, dvis)
				device_wait = 0.8
				return
		for tip in trace.tips:
			if tip.complete:
				for op in utilities:
					deploy(world, tip.p, op, damage * tip.scale, dvis)
				device_wait = 0.8
				return

	func _bolt(world, p: Vector2, damage: float, seconds: float, vis := {}) -> bool:
		var target: Variant = world.device_target(p)
		if target == null:
			return false
		var dir := p.direction_to(target)
		if dir.is_zero_approx():
			dir = Vector2.RIGHT
		var spec := {"shard":true, "life":seconds, "distance":360.0 * seconds}
		if not vis.is_empty():
			var bolt_vis: Dictionary = vis.duplicate(true)
			bolt_vis["scale"] = clampf(float(bolt_vis.get("scale", 1.0)) * 0.84, 0.75, 1.15)
			spec["visual"] = bolt_vis
			spec["visuals"] = [bolt_vis]
		world.launch(p, dir * 360.0, spec, damage)
		return true

	func deploy(world, p: Vector2, op: Dictionary, damage: float, vis := {}) -> void:
		var scaled := damage * float(op.power)
		if op.kind == "turret":
			if turrets.size() >= 2:
				turrets.pop_front()
			var entry := {"p":p, "life":op.seconds, "damage":scaled, "wait":0.0}
			if not vis.is_empty():
				entry["visual"] = vis.duplicate(true)
			turrets.append(entry)
			world.play_sfx("skill_cast", 1.1, 150)
		else:
			var origins: Array = world.take_enemy_shots(p)
			for origin in origins:
				_bolt(world, origin, scaled, op.seconds, vis)
			if world.ripples.size() < world.budget.effective_max_ripples():
				world.ripples.append({"p":p,"life":0.32,"max_life":0.32,"radius":96.0,"color":Color("62ECFF")})
			world.play_sfx("fusion", 1.15, 150)

	func advance(world, dt: float) -> void:
		leech_wait = maxf(0.0, leech_wait - dt)
		beam_wait = maxf(0.0, beam_wait - dt)
		device_wait = maxf(0.0, device_wait - dt)
		void_wait = maxf(0.0, void_wait - dt)
		for i in range(zones.size() - 1, -1, -1):
			zones[i].life -= dt
			zones[i]["born_t"] = float(zones[i].get("born_t", 0.2)) + dt
			if zones[i].has("merge_flash"):
				zones[i].merge_flash = maxf(0.0, float(zones[i].merge_flash) - dt)
			if zones[i].has("merge_cd"):
				zones[i].merge_cd = maxf(0.0, float(zones[i].merge_cd) - dt)
			if zones[i].life <= 0.000001:
				zones.remove_at(i)
		for i in range(fading_zones.size() - 1, -1, -1):
			fading_zones[i].fade_life = float(fading_zones[i].fade_life) - dt
			if float(fading_zones[i].fade_life) <= 0.000001:
				fading_zones.remove_at(i)
		for i in range(turrets.size() - 1, -1, -1):
			var turret: Dictionary = turrets[i]
			turret.wait -= minf(dt, turret.life)
			while turret.wait < 0.0:
				turret.wait += 0.40
				if _bolt(world, turret.p, turret.damage, 1.6, turret.get("visual", {})):
					world.play_sfx("shoot", 1.3, 90)
			turret.life -= dt
			if turret.life <= 0.000001:
				turrets.remove_at(i)

	# 同源只在跳伤时取最强三层。大步长跨过过期点时，仅计入该跳仍存活的层。
	func _dot_power(sources: Array, field: String, at: float) -> float:
		var powers: Array[float] = []
		for source in sources:
			if source.life > at + 0.000001:
				powers.append(source[field])
		powers.sort()
		var result := 0.0
		for i in mini(powers.size(), STACK_WEIGHTS.size()):
			result += powers[-1 - i] * STACK_WEIGHTS[i]
		return result

	func _dot_stacks(state: Dictionary) -> Array:
		if not state.has("stacks"):
			state.stacks = []
			if state.get("life", 0.0) > 0.0:
				state.stacks.append({"life":state.life, "strength":state.strength})
		return state.stacks

	func _sync_dot(state: Dictionary) -> void:
		state.life = 0.0
		state.strength = 0.0
		for stack in state.stacks:
			state.life = maxf(state.life, stack.life)
			state.strength = maxf(state.strength, stack.strength)

	func _inflict_dot(state: Dictionary, op: Dictionary) -> void:
		var stacks := _dot_stacks(state)
		var add_layer: bool = stacks.is_empty() or state.get("stack_cd", 0.0) <= 0.000001
		if add_layer and stacks.size() < STACK_WEIGHTS.size():
			stacks.append({"life":float(op.seconds), "strength":float(op.strength)})
		else:
			# 冷却期续最强层，满层后优先刷新最先到期的一层。
			var chosen: Dictionary = stacks[0]
			for s in stacks:
				if add_layer:
					if s.life < chosen.life or (s.life == chosen.life and s.strength < chosen.strength):
						chosen = s
				elif s.strength > chosen.strength or (s.strength == chosen.strength and s.life > chosen.life):
					chosen = s
			chosen.life = maxf(chosen.life, op.seconds)
			chosen.strength = maxf(chosen.strength, op.strength)
		if add_layer:
			state.stack_cd = STACK_CD
		state.wait = state.get("wait", 0.0)
		_sync_dot(state)

	func inflict(world, target: Dictionary, op: Dictionary) -> void:
		if op.is_empty():
			return
		if op.kind == "leech":
			if leech_wait <= 0.000001 and world.leech_health(minf(2.0, op.strength * 6.0)):
				leech_wait = maxf(0.8, op.seconds * 0.4)
			return
		if op.kind == "confuse" and target.get("kind") in ["boss", "commander", "prism_node", "hive_guard", "chrono_anchor", "dummy"]:
			return
		if not target.has("ailments"):
			target.ailments = {}
		var old: Dictionary = target.ailments.get(op.kind, {})
		if DOT_TICKS.has(op.kind):
			_inflict_dot(old, op)
			target.ailments[op.kind] = old
			return
		target.ailments[op.kind] = {"life":maxf(op.seconds, old.get("life", 0.0)),
			"strength":maxf(op.strength, old.get("strength", 0.0)), "wait":old.get("wait", 0.0)}

	func inflict_all(world, target: Dictionary, source: Dictionary) -> void:
		var list: Array = source.get("statuses", [])
		if not list.is_empty():
			for st in list:
				if st is Dictionary and not st.is_empty():
					inflict(world, target, st)
		else:
			inflict(world, target, source.get("status", {}))

	# 同一击先附着冰火，再检查热震。引力黑洞锚定目标/敌群质心并走智能吞并+冷却节流。
	func apply_elements(world, e: Dictionary, hit_pt: Vector2, spec: Dictionary, anchor_pt := Vector2.INF) -> void:
		var fl := int(spec.get("frost_level", 0))
		if fl > 0:
			var fb := int(spec.get("frost_boosted", 0))
			var sm := 0.56 if fl >= 2 else (0.66 if fb > 0 else 0.72)
			var fd := 2.6 if fl >= 2 else (2.4 if fb > 0 else 2.0)
			e.slow_t = maxf(float(e.get("slow_t", 0.0)), fd)
			e.slow_mult = minf(float(e.get("slow_mult", 1.0)), sm)
			inflict(world, e, {"kind": "chill", "strength": 1.0 - sm, "seconds": fd})
			if fl >= 2:
				inflict(world, e, {"kind": "vuln", "strength": 0.15, "seconds": 2.4})
			if fl >= 3:
				spawn_zone(hit_pt, {"element": "ice", "effect": "slow", "radius": 68.0, "seconds": 2.4, "power": 0.45}, 14.0)
		var bl := int(spec.get("burn_level", 0))
		if bl > 0:
			var bb := int(spec.get("burn_boosted", 0))
			var sb := (0.25 + 0.14 * float(bl - 1)) * (1.40 if bb > 0 else 1.0)
			inflict(world, e, {"kind": "burn", "strength": sb, "seconds": 2.4 + 0.35 * float(bl - 1)})
		var gl := int(spec.get("gravity_level", 0))
		if gl > 0:
			var gb := int(spec.get("gravity_boosted", 0))
			var gr := 88.0 if gb > 0 else 68.0
			var v_pos: Vector2 = anchor_pt if not is_inf(anchor_pt.x) else Vector2(e.get("p", hit_pt))
			spawn_void(v_pos, gr, 1.35 + 0.25 * float(gl - 1), 0.78 + 0.25 * float(gl - 1), false)
			if gl >= 2:
				inflict(world, e, {"kind": "vuln", "strength": 0.14, "seconds": 2.0})

	func scorch(center: Vector2, enhanced := false) -> void:
		spawn_zone(center, {"element": "fire", "effect": "dot", "radius": 82.0 if enhanced else 70.0,
			"seconds": 2.6 if enhanced else 2.2, "power": 1.35 if enhanced else 1.15})

	func thermal_shock(world, target: Dictionary, center: Vector2, base_hit: float, mods: Dictionary,
			waits: Dictionary, key: String) -> float:
		var ailments: Dictionary = target.get("ailments", {})
		if not mods.thermal_shock or float(waits.get(key, 0.0)) > 0.000001 or not (ailments.has("chill") and ailments.has("burn")):
			return 0.0
		waits[key] = 0.60
		inflict(world, target, {"kind": "vuln", "strength": 0.15, "seconds": 2.5})
		if mods.cataclysm:
			scorch(center, true)
		for color in [Color("7CE8FF"), Color("FF8C4A")]:
			var life := 0.32 if color.b > color.r else 0.23
			world.budget.push_ripple(world.ripples, world.budget.effective_max_ripples(),
				{"p": center, "life": life, "max_life": life, "radius": 76.0, "color": color}, true)
		return maxf(4.0, base_hit * 0.18)

	func vortex(pos: Vector2, advanced: bool) -> void:
		spawn_void(pos, 58.0 * (1.35 if advanced else 1.0), 1.15, 1.05, true)

	func chain_stun(world, target: Dictionary, pos: Vector2, mods: Dictionary) -> bool:
		var ailments: Dictionary = target.get("ailments", {})
		var chilled := float(target.get("slow_t", 0.0)) > 0.0 or ailments.has("chill")
		if not mods.cryo_stun or not (chilled or (mods.thunder_freeze and ailments.has("burn"))):
			return false
		target.stun_t = maxf(float(target.get("stun_t", 0.0)), 0.95 if mods.thunder_freeze else 0.55)
		if mods.thunder_freeze:
			world.budget.push_ripple(world.ripples, world.budget.effective_max_ripples(),
				{"p": pos, "life": 0.25, "max_life": 0.25, "radius": 54.0, "color": Color("7CE8FF")}, true)
		return true

	# 每个目标独立计时，连续激光刷新持续时间，不重置跳伤时钟。
	func advance_target(target: Dictionary, p: Vector2, radius: float, dt: float) -> Dictionary:
		var damage := 0.0
		var shift := Vector2.ZERO
		var slow := 0.0
		target.chill_vuln_t = maxf(0.0, float(target.get("chill_vuln_t", 0.0)) - dt)
		var ailments: Dictionary = target.get("ailments", {})
		for kind in ailments.keys():
			var state: Dictionary = ailments[kind]
			var step := minf(state.life, dt)
			if DOT_TICKS.has(kind):
				var stacks := _dot_stacks(state)
				var at := float(state.get("wait", 0.0))
				while at < step - 0.000001:
					damage += _dot_power(stacks, "strength", at) * DOT_TICKS[kind]
					at += 0.30
				state.wait = maxf(0.0, at - step)
				state.stack_cd = maxf(0.0, float(state.get("stack_cd", 0.0)) - dt)
				for i in range(stacks.size() - 1, -1, -1):
					stacks[i].life -= dt
					if stacks[i].life <= 0.000001:
						stacks.remove_at(i)
				_sync_dot(state)
			else:
				if kind == "chill":
					slow = maxf(slow, state.strength)
				state.life -= step
			if state.life <= 0.000001:
				ailments.erase(kind)
		# 各效果独立计时。控制只取最强单区，伤害按同效果覆盖数衰减。
		var active := {}
		for z in zones:
			if p.distance_to(z.p) <= z.radius + radius:
				if not active.has(z.effect):
					active[z.effect] = []
				active[z.effect].append(z)
		var waits: Dictionary = target.get("zone_waits", {})
		for effect in waits.keys():
			if not active.has(effect):
				waits[effect] -= dt
				if waits[effect] <= 0.0:
					waits.erase(effect)
		for effect in active:
			var covering: Array = active[effect]
			var z: Dictionary = covering[0]
			var life := float(z.life)
			for other in covering:
				life = maxf(life, other.life)
				if other.power > z.power:
					z = other
			var step := minf(dt, z.life)
			if effect == "slow":
				target.chill_vuln_t = 0.12
				slow = maxf(slow, z.power)
			elif effect == "pull":
				var d_v := p.distance_to(z.p)
				if d_v > 14.0:
					var resist := 0.28 if String(target.get("kind", "")) in ["boss", "commander"] else 1.0
					var radial := lerpf(0.75, 1.25, clampf(1.0 - d_v / maxf(1.0, float(z.radius) + radius), 0.0, 1.0))
					var pull_step := minf(d_v - 14.0, 145.0 * float(z.power) * float(z.get("pull_mult", 1.0)) * radial * resist * step)
					shift = p.direction_to(z.p) * pull_step
			var wait := float(waits.get(effect, 0.0))
			while wait < minf(dt, life) - 0.000001:
				damage += _dot_power(covering, "power", wait) * TICKS[effect][1]
				wait += TICKS[effect][0]
			waits[effect] = maxf(0.0, wait - dt)
		target.zone_waits = waits
		if slow > 0.0:
			target.slow_mult = minf(float(target.get("slow_mult", 1.0)), 1.0 - slow)
			target.slow_t = maxf(float(target.get("slow_t", 0.0)), 0.12)
		return {"damage":damage, "shift":shift}

static func incoming_mult(target: Dictionary) -> float:
	var vuln: Dictionary = target.get("ailments", {}).get("vuln", {})
	return (1.18 if float(target.get("chill_vuln_t", 0.0)) > 0.0 else 1.0) * (1.0 + float(vuln.get("strength", 0.0)))

static func returning_shot(b: Dictionary) -> bool:
	for motion in Events.traits(b, "motion"):
		if motion.style == "boomerang":
			return true
	return false

# 保留旧调用入口。速度与射程只推进一次，各附加轨迹按两帧相位差叠加。
static func move_shot(b: Dictionary, step: float) -> void:
	advance_shot(b, step)

static func advance_shot(b: Dictionary, step: float) -> void:
	var motions := Events.traits(b, "motion")
	if motions.is_empty():
		b.p += b.v * step
		return
	var t := float(b.flight_time)
	var heading: Vector2 = b.v.normalized()
	var next := t + step
	var duration := maxf(0.001, b.motion_life)
	var offset := Vector2.ZERO
	var returning := false
	for motion in motions:
		var phase := TAU * float(motion.freq)
		var amp := float(motion.amp)
		match motion.style:
			"boomerang":
				returning = true
				var turn := duration * 0.52
				if not b.boomerang_done and next >= turn:
					b.boomerang_done = true
					b.seen.clear()
					b.hit_wait.clear()
					b.v = -b.v
				var scale := clampf((0.52 - next / duration) * (4.0 + motion.freq), -1.35, 1.0)
				if b.boomerang_done:
					b.v = b.p.direction_to(b.motion_origin) * maxf(1.0, b.v.length())
					b.p = b.p.move_toward(b.motion_origin, b.v.length() * absf(scale) * step)
					if b.p.is_equal_approx(b.motion_origin):
						b.remaining = 0.0
						return
				else:
					b.p += b.v * scale * step + heading.orthogonal() * amp * 0.25 * (sin(PI * next / turn) - sin(PI * t / turn))
			"wave":
				offset += heading.orthogonal() * amp * (sin(next * phase) - sin(t * phase))
			"spiral":
				var orbit := Vector2.from_angle(next * phase) * next - Vector2.from_angle(t * phase) * t
				offset += orbit.rotated(heading.angle()) * amp / duration
			"custom":
				var wps: Array = motion.get("waypoints", [])
				if wps.size() >= 2:
					var cycles := maxf(0.5, float(motion.freq) * 0.5)
					var p0 := _sample_custom_motion(wps, (t / duration) * cycles)
					var p1 := _sample_custom_motion(wps, (next / duration) * cycles)
					offset += ((p1 - p0) * amp).rotated(heading.angle())
	if not returning:
		b.p += b.v * step
	b.p += offset

static func _sample_custom_motion(waypoints: Array, phase: float) -> Vector2:
	var n := waypoints.size()
	if n < 2:
		return Vector2.ZERO
	var u := fposmod(phase, 1.0)
	var segs := n + 1
	var s := clampf(u, 0.0, 1.0) * float(segs)
	var idx := mini(int(floor(s)), segs - 1)
	var frac := s - float(idx)
	var sm := 0.5 - 0.5 * cos(frac * PI)
	var a := Vector2.ZERO if idx == 0 else Vector2(float(waypoints[idx - 1][0]), float(waypoints[idx - 1][1]))
	var b := Vector2.ZERO if idx + 1 >= segs else Vector2(float(waypoints[idx][0]), float(waypoints[idx][1]))
	return a.lerp(b, sm)

static func beam_dps(plan: Dictionary, ratio: float) -> float:
	var charged: bool = ratio >= 0.98 and int(plan.get("stack_counts", {}).get("延时", 0)) >= 3
	return float(plan.dps) * (1.18 if charged else 1.0)

# 分支预算与深度上限可能先后截断同一路，专精增幅只计一次。
static func condense_bonus(state: Dictionary, counts: Dictionary) -> float:
	if int(counts.get("分裂", 0)) < 3 or bool(state.get("overclocked", false)):
		return 1.0
	state["overclocked"] = true
	return 1.15

static func try_boomerang(b: Dictionary) -> bool:
	if b.turn_level < 3 or b.boomerang_done:
		return false
	b.boomerang_done = true
	b.erase("flank_id")
	b.flanked_shield = false
	b.v = -b.v
	b.life = 0.55
	b.remaining = 180.0
	b.seen.clear()
	b.hit_wait.clear()
	return true

static func launch_shards(launch: Callable, origin: Vector2, source: int, direction: Vector2,
		damage: float, from_laser: bool, armed_lv: int, inherit_seek: int, inherit_chain: int, parent: Dictionary = {}) -> void:
	var speed: float = SPEED * (1.5 if from_laser else 1.0)
	var spec: Dictionary = {
		"shard": from_laser, "armed": false, "armed_level": 0, "blast": int(armed_lv >= 3),
		"seek": mini(1, inherit_seek) if armed_lv >= 2 else 0,
		"chain_lightning": mini(1, inherit_chain) if armed_lv >= 2 else 0
	}
	_apply_child_visual(spec, parent)
	if armed_lv >= 3:
		for k in 7:
			launch.call(origin, direction.rotated(k * TAU / 7.0) * speed, spec, damage * 0.50, source)
	else:
		var angles: Array = [-0.85, -0.42, 0.0, 0.42, 0.85] if armed_lv == 2 else [-0.52, 0.0, 0.52]
		var ratio: float = 0.48 if armed_lv == 2 else 0.45
		for angle in angles:
			launch.call(origin, direction.rotated(angle) * speed, spec, damage * ratio, source)

# 只复制战斗属性。子弹有全新的射程、命中记录和空动作链，仍走宿主的同屏预算。
# 命中敌机或撞墙触发时跳过已命中原目标并将爆心拉回场内，确保 360° 环爆子母弹完整向四周射出。
static func launch_nova(launch: Callable, origin: Vector2, parent: Dictionary, damage: float, laser := false, source := -1, field := Rect2()) -> void:
	var op: Dictionary = parent.get("nova", {})
	if op.is_empty() or parent.get("nova_child", false):
		return
	var spawn_p := origin
	if field.has_area():
		spawn_p = origin.clamp(field.position + Vector2(12.0, 12.0), field.end - Vector2(12.0, 12.0))
	var child := {"nova_child": true, "nova": {}, "shard": laser, "seek": shot_seek_level(parent)}
	if laser and "索敌Ⅱ" in parent.get("steps", []):
		child.seek = maxi(2, child.seek)
	for key in ["star", "blast", "chain_lightning", "ricochet", "armor_pierce", "crit_chance", "pierce", "stack_counts",
			"zone", "zones", "status", "statuses", "motion", "motions", "utility", "utilities", "shot_scale"]:
		if parent.has(key):
			child[key] = parent[key]
	_apply_child_visual(child, parent)
	var speed := SPEED * (1.8 if laser else 1.0)
	for angle in Pattern.offsets(int(op.count), 360.0):
		var d := Vector2.from_angle(angle)
		launch.call(spawn_p + d * 6.0, d * speed, child, damage * float(op.ratio), source)

static func beam_nova(launch: Callable, tips: Array, plan: Dictionary, power: float, cooldown: float, contacts: Array = [], field := Rect2()) -> float:
	if cooldown > 0.000001 or plan.get("nova", {}).is_empty():
		return cooldown
	for tip in tips:
		if tip.complete:
			var src := -1
			var tp: Vector2 = tip.p
			for ct in contacts:
				if Vector2(ct.point).distance_squared_to(tp) <= 900.0:
					src = int(ct.target)
					break
			launch_nova(launch, tp, plan, power * float(tip.scale) * 0.45, true, src, field)
			cooldown = 0.65
	return cooldown

static func natural_range(steps: Array, life: float, speed:=SPEED) -> float:
	var distance := 0.0
	for chip in steps:
		if life <= INTERVAL:
			break
		distance += speed*INTERVAL
		life -= INTERVAL
		speed = speed_after(speed,chip)
	return distance + speed*life

# 试装和自动接线只需要连通槽位，无需展开整套弹道、光路和共振。
func _connected_path() -> Array:
	var path := [0]
	var slot := next_slot(0)
	while slot > 0 and grid[slot] != "" and not path.has(slot):
		path.append(slot)
		slot = next_slot(slot)
	return path

# 一个时序编号对应一次形变。常驻属性的编号为 0。
func compile_plan() -> Dictionary:
	var path := _connected_path()
	var steps := []
	var timing := {}
	var life := LIFETIME
	var stack_counts: Dictionary = {}
	var seek := 0
	var turn_boosted := 0
	var laser := innate_laser
	var blast := 0
	var ricochet := 0
	var armor_pierce := 0
	var chain_lightning := 0
	var frost_boosted := 0
	var burn_boosted := 0
	var gravity_boosted := 0
	var star := false
	var tone := ""
	var rule := {}
	var cost := 1
	var orbit := {}
	var visuals: Array = []
	var custom_damage_mult := 1.0
	var events_zones: Array = []
	var events_statuses: Array = []
	var events_motions: Array = []
	var events_utilities: Array = []
	var events := {"zone":events_zones, "status":events_statuses, "motion":events_motions, "utility":events_utilities}
	var nova := {}
	var custom_pierce := 0
	var muzzle_speed := (240.0 if model==1 else SPEED) + (100 if gun.has("高速") else 0)
	var capacity := 12 if model==1 else 8
	if gun.has("扩容"):
		capacity += 12 if upgraded(true,gun.find("扩容")) else 6
	for path_idx in range(1, path.size()):
		var slot: int = path[path_idx]
		timing[slot] = 0
		var part: String = grid[slot]
		if part in FLIGHT_PARTS:
			stack_counts[part] = mini(MAX_SAME_MODULE, int(stack_counts.get(part, 0)) + 1)
		match part:
			CUSTOM:
				for action in design.steps:
					if action.op=="trail":
						tone = action.tone
						continue
					if action.op=="fusion":
						rule = action.duplicate()
						continue
					if action.op=="star":
						star = true
						continue
					if action.op=="visual":
						visuals.append(action.duplicate(true))
						continue
					if action.op == "damage":
						custom_damage_mult *= clampf(float(action.mult), 0.5, 3.0)
						continue
					if action.op=="ammo":
						cost = int(action.cost)
						continue
					if action.op=="nova":
						nova = action.duplicate()
						continue
					if action.op=="bounce":
						ricochet += int(action.count)
						continue
					if action.op=="pierce":
						custom_pierce += int(action.count)
						continue
					if action.op in Pattern.EVENTS:
						events[action.op].append(action.duplicate())
						continue
					if action.op=="orbit":
						orbit = action.duplicate()
						continue
					if action.op=="blast":
						blast += 1
						continue
					if timing[slot]==0:
						timing[slot] = steps.size()+1
					match action.op:
						"seek": steps.append("索敌Ⅱ")
						"heavy": steps.append("重弹")
						_: steps.append(action.duplicate())
			"延时": life += EXTEND
			"命散": pass # 常驻属性，按主路枚数结算。
			"偏折":
				if upgraded(false, slot):
					turn_boosted = mini(2, turn_boosted + 1)
			"索敌": seek += 2 if upgraded(false, slot) else 1
			"爆炸": blast += 1
			"反弹": ricochet += 2 if upgraded(false,slot) else 1
			"穿甲": armor_pierce += 2 if upgraded(false,slot) else 1
			"链雷": chain_lightning += 2 if upgraded(false,slot) else 1
			"寒霜":
				if upgraded(false, slot):
					frost_boosted += 1
			"灼烧":
				if upgraded(false, slot):
					burn_boosted += 1
			"汲取": pass
			"引力":
				if upgraded(false, slot):
					gravity_boosted += 1
			_:
				var boosted_step: bool = upgraded(false,slot)
				steps.append(grid[slot]+("Ⅱ" if boosted_step else ""))
				timing[slot] = steps.size()
	seek = mini(3, seek + int(laser and seek > 0))
	var armed_level: int = int(stack_counts.get("命散", 0))
	var armed: bool = armed_level > 0
	var slow_level: int = int(stack_counts.get("减速", 0))
	var turn_level: int = int(stack_counts.get("偏折", 0))
	var frost_level: int = int(stack_counts.get("寒霜", 0))
	var burn_level: int = int(stack_counts.get("灼烧", 0))
	var leech_level: int = int(stack_counts.get("汲取", 0))
	var gravity_level: int = int(stack_counts.get("引力", 0))
	var ricochet_stacks: int = int(stack_counts.get("反弹", 0))
	var pierce: int = int(gun.has("穿透")) + armor_pierce + custom_pierce
	if int(stack_counts.get("加速", 0)) >= 3:
		pierce += 1
	var masteries: Array = []
	for part in stack_counts:
		if int(stack_counts[part]) >= 3 or (part == "索敌" and seek >= 3):
			var entry: Dictionary = STACK_MASTERIES[part].duplicate()
			entry["part"] = part
			masteries.append(entry)
	var distance := natural_range(steps,life,muzzle_speed)
	var limit := distance
	var traveled := 0.0
	var speed := muzzle_speed
	for i in steps.size():
		traveled += speed*INTERVAL
		if traveled >= limit-0.001:
			break
		speed = speed_after(speed,steps[i])
		if steps[i] is String and steps[i]=="重弹":
			limit = maxf(traveled,limit-HEAVY_PENALTY)
	var base_reach := muzzle_speed*LIFETIME*BEAM_SCALE
	var stages := []
	if laser:
		# 时间轴映射到光束路径。每段记录当段弹速，光头实时推进并按段速变化。
		limit = 0.0
		speed = muzzle_speed
		var penalty := 0.0
		var remaining := life
		for chip in steps:
			if remaining <= INTERVAL+0.00001:
				break
			var length := speed*INTERVAL*BEAM_SCALE
			stages.append({"length":length, "chip":chip, "speed":speed})
			limit += length
			remaining -= INTERVAL
			speed = speed_after(speed,chip)
			if chip is String and chip=="重弹":
				penalty += HEAVY_PENALTY
		var tail := maxf(0,speed*remaining*BEAM_SCALE-penalty)
		stages.append({"length":tail,"chip":"","speed":speed})
		limit += tail
	var base_damage := 12 if model==1 else 15
	var rays := formation()
	# 单件平衡原则：扇射/并排使总弹数翻倍，单发按比例微调使单件总伤约 +20%，组合收束/分裂/爆炸再大幅超标。
	var ray_scale := 1.0
	if rays.size() >= 5:
		ray_scale = 0.28
	elif rays.size() >= 3:
		ray_scale = 0.40
	var c_idx := clampi(core, 0, CORE_NAMES.size() - 1)
	var heavy_mode := gun.has("慢射")
	var rapid_mode := gun.has("速射")
	var slow_bonus := 6 if model == 1 else 8
	var shot_scale := _primary_scale(visuals)
	var eff_damage: float = custom_damage_mult * float(base_damage + (slow_bonus if heavy_mode else 0)) * ray_scale * float(CORE_DMG_MULT[c_idx])
	var base_interval := 0.35 if model == 1 else 0.43
	var interval: float = base_interval * (0.80 if rapid_mode else (1.30 if heavy_mode else 1.0)) * float(CORE_INTERVAL_MULT[c_idx])
	var dps: float = custom_damage_mult * float(base_damage + (slow_bonus if heavy_mode else 0)) * 2.0 * (1.20 if rapid_mode else (0.92 if heavy_mode else 1.0)) * ray_scale * float(CORE_LASER_DPS_MULT[c_idx])
	if laser:
		dps *= turn_base_damage_mult(turn_level, turn_boosted) * ricochet_base_damage_mult(ricochet_stacks)
	var split_count := 0
	var split_product := 1
	for chip in steps:
		if chip is Dictionary and chip.op == "split":
			split_count += 1
			split_product = mini(999, split_product * int(chip.count))
		elif chip is String and chip in ["分裂", "分裂Ⅱ"]:
			split_count += 1
			split_product = mini(999, split_product * 3)
	var max_branches: int = rays.size() * (2 if tone == "dual" else 1) * split_product
	max_branches *= int(nova.get("count", 1))
	var condensed: bool = (split_count > 2 or max_branches > (24 if laser else 48))
	var resonances := detect_resonances(steps, laser, blast, armed, ricochet, armor_pierce, chain_lightning, seek, stack_counts)
	var crit_chance := 0.25 if gun.has("暴击") else 0.0
	return {"tone":tone,"rule":rule,"module_id":JSON.stringify(design) if tone!="" else "","star":star,"cost":cost,"orbit":orbit,"dps":dps,"model":model,"blast":blast,"ricochet":ricochet,"ricochet_stacks":ricochet_stacks,"armor_pierce":armor_pierce,"chain_lightning":chain_lightning,"crit_chance":crit_chance,"seek":seek,"stages":stages,"base_reach":base_reach,
		"resonances":resonances,"ray_scale":ray_scale,"focused":gun.has("收束"),
		"max_branches":max_branches,"split_depth":split_count,"condensed":condensed,
		"heavy":steps.has("重弹"), "charge":(base_reach/(muzzle_speed*HEAD_SCALE))*float(CORE_CHARGE_MULT[c_idx]),"rays":rays, "path":path, "steps":steps, "timing":timing,
		"life":life, "armed":armed, "distance":distance, "reach":limit,
		"stack_counts":stack_counts, "masteries":masteries, "armed_level":armed_level,
		"slow_level":slow_level, "turn_level":turn_level, "turn_boosted":turn_boosted,
		"frost_level":frost_level, "frost_boosted":frost_boosted,
		"burn_level":burn_level, "burn_boosted":burn_boosted,
		"leech_level":leech_level,
		"gravity_level":gravity_level, "gravity_boosted":gravity_boosted,
		"laser":laser, "speed":muzzle_speed, "pierce":pierce, "nova":nova,
		"shot_scale":shot_scale, "damage_mult":custom_damage_mult,
		"child_visual":visuals[1] if visuals.size() >= 2 else {},
		"visuals":visuals, "visual":visuals[0] if not visuals.is_empty() else {},
		"zones":events_zones, "zone":events_zones[0] if not events_zones.is_empty() else {},
		"statuses":events_statuses, "status":events_statuses[0] if not events_statuses.is_empty() else {},
		"motions":events_motions, "motion":events_motions[0] if not events_motions.is_empty() else {},
		"utilities":events_utilities, "utility":events_utilities[0] if not events_utilities.is_empty() else {},
		"capacity":capacity, "reload":RELOAD[c_idx]*(0.75 if gun.has("快换") else 1.0),
		"interval":interval, "core":c_idx,
		"damage":eff_damage, "first":gun.has("首击"), "last":gun.has("尾弹"),
		"idle":grid.size()-grid.count("")-path.size()}

# 每个配方需满足两组条件，组内用 | 表示任选其一。高阶只读取已激活的基础羁绊。
const RESONANCE_RECIPES := [
	{"id": "cascade", "tier": 1, "name": "聚焦裂变", "color": Color("4FEAC8"),
		"parts": ["分裂", "索敌"], "recipe": "「分裂」+「索敌」",
		"bonus": "伤害 +24%", "tip": "分裂后的子弹与光束会各自索敌，模块顺序不限。",
		"dmg_bonus": 0.24},
	{"id": "kinetic", "tier": 1, "name": "动能过载", "color": Color("FFC262"),
		"parts": ["加速|高速", "重弹|爆炸|穿甲"], "recipe": "「加速 / 高速」+「重弹 / 爆炸 / 穿甲」",
		"bonus": "伤害 +22% · 爆炸范围 +30%", "tip": "提高弹速后，用重弹、爆炸或穿甲打击密集目标。",
		"dmg_bonus": 0.22, "blast_mult": 1.30},
	{"id": "barrage", "tier": 1, "name": "连环弹幕", "color": Color("B38CFF"),
		"parts": ["速射|扇射|并排", "命散|暴击|收束|首击|尾弹"], "recipe": "「速射 / 扇射 / 并排」+「命散 / 暴击 / 收束 / 首击 / 尾弹」",
		"bonus": "伤害 +20% · 换弹时间 -25%", "tip": "多发或速射搭配弹药强化，缩短持续射击的换弹空窗。",
		"dmg_bonus": 0.20, "reload_mult": 0.75},
	{"id": "thermal_shock", "tier": 1, "name": "冰火热震", "color": Color("79E5FF"),
		"parts": ["寒霜", "灼烧"], "recipe": "「寒霜」+「灼烧」",
		"bonus": "伤害 +12% · 热震融爆 +18%", "tip": "冰火同时附着时引发热震，施加 15% 易伤 2.5 秒。每个目标冷却 0.60 秒。",
		"dmg_bonus": 0.12, "thermal_shock": true},
	{"id": "cryo_arc", "tier": 1, "name": "超导冻雷", "color": Color("7CE8FF"),
		"parts": ["寒霜", "链雷"], "recipe": "「寒霜」+「链雷」",
		"bonus": "伤害 +12% · 链雷 +1 跳", "tip": "链雷命中寒缓目标时冻晕 0.55 秒。减速模块不能替代寒霜。",
		"dmg_bonus": 0.12, "chain_bonus": 1, "cryo_stun": true},
	{"id": "scorch_earth", "tier": 1, "name": "焦土余烬", "color": Color("FF8C4A"),
		"parts": ["灼烧", "爆炸|重弹"], "recipe": "「灼烧」+「爆炸 / 重弹」",
		"bonus": "伤害 +12% · 爆炸范围 +22%", "tip": "重弹或爆炸击中燃烧目标时留下持续 2.2 秒的火海。",
		"dmg_bonus": 0.12, "blast_mult": 1.22, "scorch_earth": true},
	{"id": "vortex_rebound", "tier": 1, "name": "折射奇点", "color": Color("C29BFF"),
		"parts": ["引力", "反弹|偏折"], "recipe": "「引力」+「反弹 / 偏折」",
		"bonus": "伤害 +10% · 回弹 +1", "tip": "弹射或绕盾时生成漩涡并回复一发弹药，回弹冷却 0.75 秒。",
		"dmg_bonus": 0.10, "vortex_rebound": true},
	{"id": "siphon_overcharge", "tier": 1, "name": "虹吸超频", "color": Color("FF7298"),
		"parts": ["汲取", "穿甲|速射"], "recipe": "「汲取」+「穿甲 / 速射」",
		"bonus": "伤害 +10% · 回能 +0.25 · 回甲 +2", "tip": "穿透或命中护盾时回复技能能量与护甲。",
		"dmg_bonus": 0.10, "siphon_overcharge": true},
	{"id": "elemental_cataclysm", "tier": 2, "name": "极寒焚天", "color": Color("FF885C"),
		"requires": ["thermal_shock", "scorch_earth"], "recipe": "「冰火热震」+「焦土余烬」",
		"bonus": "伤害 +26% · 爆炸范围 +25%", "tip": "热震在爆心留下半径 82 的强化火海，持续 2.6 秒。",
		"dmg_bonus": 0.26, "blast_mult": 1.25, "cataclysm": true},
	{"id": "thunder_freeze", "tier": 2, "name": "绝零雷狱", "color": Color("8BF6FF"),
		"requires": ["thermal_shock", "cryo_arc"], "recipe": "「冰火热震」+「超导冻雷」",
		"bonus": "伤害 +24% · 链雷再 +1 跳", "tip": "链雷命中寒缓或燃烧目标时引发雷暴，冻晕延长到 0.95 秒。",
		"dmg_bonus": 0.24, "chain_bonus": 1, "thunder_freeze": true},
	{"id": "singularity_barrage", "tier": 2, "name": "奇点星爆", "color": Color("D3A3FF"),
		"requires": ["vortex_rebound", "cascade"], "recipe": "「折射奇点」+「聚焦裂变」",
		"bonus": "伤害 +24% · 聚怪半径 +35%", "tip": "回弹冷却缩短到 0.38 秒，分裂支路自动锁定漩涡附近的敌人。",
		"dmg_bonus": 0.24, "singularity_barrage": true},
	{"id": "overclock_eternity", "tier": 2, "name": "永动超频", "color": Color("FF719F"),
		"requires": ["siphon_overcharge", "kinetic|barrage"], "recipe": "「虹吸超频」+「动能过载 / 连环弹幕」",
		"bonus": "伤害 +22% · 换弹时间再 -15%", "tip": "穿透或命中护盾时回复 0.45 能量与 4 点护甲。",
		"dmg_bonus": 0.22, "reload_mult": 0.85, "overclock_eternity": true}
]

func resonance_progress() -> Array:
	var p := compile_plan()
	return detect_resonances(p.steps, p.laser, p.blast, p.armed, p.ricochet, p.armor_pierce,
		p.chain_lightning, p.seek, p.stack_counts, true)

func detect_resonances(steps: Array, _laser: bool, blast: int, armed: bool, ricochet := 0,
		armor_pierce := 0, chain_lightning := 0, seek := 0, stack_counts: Dictionary = {}, progress := false) -> Array:
	var parts := {"爆炸": blast, "命散": int(armed), "反弹": ricochet, "穿甲": armor_pierce,
		"链雷": chain_lightning, "索敌": seek}
	for key in ["寒霜", "灼烧", "汲取", "引力", "偏折"]:
		parts[key] = int(stack_counts.get(key, 0))
	for part in gun:
		if part != "":
			parts[part] = 1
	for step in steps:
		if step is String:
			parts[step.trim_suffix("Ⅱ")] = 1
		elif step.op == "split":
			parts["分裂"] = 1
		elif step.op == "seek":
			parts["索敌"] = 1
		elif step.op == "speed" and float(step.factor) > 1.0:
			parts["加速"] = 1
	var active_basic := {}
	var out: Array = []
	for rec in RESONANCE_RECIPES:
		var basic: bool = rec.tier == 1
		var keys: Array = rec.parts if basic else rec.requires
		var present: Dictionary = parts if basic else active_basic
		var missing := 0
		var need := ""
		for k in keys.size():
			var met := false
			for option in String(keys[k]).split("|"):
				if int(present.get(option, 0)) > 0:
					met = true
					break
			if not met:
				missing += 1
				if not progress:
					break
				need = String(rec.recipe).get_slice("+", k)
				if basic and "|" not in keys[k]:
					need += "（库存有！）" if available(keys[k]) > 0 else "（待获取）"
		if missing == 0 and basic:
			active_basic[rec.id] = 1
		if progress or missing == 0:
			var entry: Dictionary = rec.duplicate()
			entry.short = rec.bonus
			if progress:
				entry.requires = rec.get("requires", [])
				entry.active = missing == 0
				entry.almost = missing == 1
				entry.need = "" if missing == 0 else ("差" + need if missing == 1 else "需" + rec.recipe)
			out.append(entry)
	return out

# 战役、试射和安全屋共用同一套叠加规则。裸枪标定传空列表。
const NEUTRAL_MODS := {
	"dmg": 1.0, "charge": 1.0, "reload": 1.0, "blast": 1.0, "chain_bonus": 0,
	"cryo_stun": false, "vortex_rebound": false, "scorch_earth": false, "siphon_overcharge": false,
	"thermal_shock": false, "cataclysm": false, "thunder_freeze": false,
	"singularity_barrage": false, "overclock_eternity": false
}

static func resonance_mods(resonances: Array) -> Dictionary:
	if resonances.is_empty():
		return NEUTRAL_MODS
	var mods := NEUTRAL_MODS.duplicate()
	for r in resonances:
		mods.dmg += float(r.get("dmg_bonus", 0.0))
		mods.charge *= float(r.get("charge_mult", 1.0))
		mods.reload *= float(r.get("reload_mult", 1.0))
		mods.blast *= float(r.get("blast_mult", 1.0))
		mods.chain_bonus += int(r.get("chain_bonus", 0))
		for flag in r:
			if r[flag] is bool and r[flag] and mods.has(flag):
				mods[flag] = true
	return mods


func random_build(inside: bool) -> void:
	# 复用手动安装规则，避免随机构筑绕开互斥和电力检查。
	var slots := gun if inside else grid
	var old := slots.duplicate()
	var old_flags: Dictionary = boosted[int(inside)].duplicate()
	var old_dirs := dirs.duplicate()
	var pool := []
	for kind in (GUN_PARTS if inside else FLIGHT_PARTS):
		if not is_unlocked(kind):
			continue
		for n in mini(owned.get(kind, 0), 1 if inside else MAX_SAME_MODULE):
			pool.append(kind)
	pool.shuffle()
	slots.fill("")
	boosted[int(inside)].clear()
	if not inside:
		grid[0] = "枪械"
		dirs = INITIAL.duplicate()
	var route := [1,2,3,7,6,5,4,8,9,10,11]
	var placed := 0
	for kind in pool:
		var slot: int = route[placed]
		if inside:
			var base := (GUN_PARTS.find(kind)/3)*3
			slot = gun.find("",base)
			if slot<0 or slot>=base+3:
				continue
		if equip(inside,slot,kind):
			placed += 1
		if placed==route.size():
			break
	reason = ""
	if placed==0:
		slots.assign(old)
		boosted[int(inside)] = old_flags
		dirs = old_dirs
		reason = "没有可用电力，保留原配置。"

const PREDICT_GOALS := [
	{"id": "burst", "label": "⚡ 极限爆发", "desc": "追求最高理论 DPS、暴击、分裂与单点重击"},
	{"id": "seek", "label": "🎯 绕柱追猎", "desc": "优先索敌、偏折、反弹与穿甲，专克掩体与光盾"},
	{"id": "aoe", "label": "⛈ 群怪清场", "desc": "优先链雷、爆炸、命散与多发齐射，清屏效率拉满"},
	{"id": "sustain", "label": "🔋 轻快续航", "desc": "优先快换、扩容、速射与低负荷稳定手感"}
]

# 支持完整 3 叠专精与 12 组一/二阶羁绊探索，由评分与空槽补满统一择优。
const PREDICT_MAX_COPY := {
	"索敌": 3, "命散": 3, "偏折": 3, "减速": 3, "延时": 3,
	"加速": 3, "重弹": 3, "反弹": 3, "穿甲": 3, "爆炸": 3, "分裂": 3, "链雷": 3,
	"寒霜": 3, "灼烧": 3, "汲取": 3, "引力": 3
}

static func is_non_stackable_flight(_part: String) -> bool:
	return false

static func module_collect_cap(part: String) -> int:
	return 1 if part in GUN_PARTS else MAX_SAME_MODULE

static func module_gold_value(part: String) -> int:
	var tier: int = int(MODULE_TIER.get(part, 1))
	if tier >= 3:
		return 28
	if tier == 2:
		return 20
	return 14

static func goal_label(goal_id: String) -> String:
	for g in PREDICT_GOALS:
		if String(g.id) == goal_id:
			return String(g.label)
	return "⚡ 极限爆发"

# 自动归位，同部位互斥件原地替换，跨部位沿用拖放事务。
func smart_toggle_gun_part(part: String) -> Dictionary:
	reason = ""
	var p_idx := GUN_PARTS.find(part)
	if p_idx < 0:
		return {"ok": false, "action": "invalid", "slot": -1}
	var existing := gun.find(part)
	if existing >= 0:
		equip(true, existing, "")
		return {"ok": true, "action": "removed", "slot": existing}
	if not is_unlocked(part):
		reason = "枪械组件「%s」(T%d) 尚未解锁！推进波次、黑市探索或主界面输入 chara 解锁。" % [part, int(MODULE_TIER.get(part, 2))]
		return {"ok": false, "action": "locked", "slot": -1}
	var base_s := (p_idx / 3) * 3
	var opp_slot := _mutex_slot(part)
	var target_s := gun.find("", base_s)
	if opp_slot >= base_s and opp_slot < base_s + 3:
		target_s = opp_slot
	var result := drop_shelf_part(true, part, target_s)
	if result.ok:
		return {"ok": true, "action": "swapped" if opp_slot >= 0 else "equipped", "slot": target_s}
	return {"ok": false, "action": "failed", "slot": target_s, "reason": reason}

# 估算当前完整装配（整枪 + 弹道 + 升级）的理论综合输出分，支持 4 种不同策略目标（burst / seek / aoe / sustain）。
func evaluate_build_score(goal := "burst", shield_wave := false) -> float:
	if not can_fire() or not valid_links():
		return -1.0
	var p := compile_plan()
	var rays: float = float(p.rays.size() * (2 if p.tone == "dual" else 1))
	var split_mult := 1.0
	var heavy_bonus := 0.0
	var p_seek: int = int(p.get("seek", 0))
	var seek_bonus: float = [1.0, 1.14, 1.24, 1.30][p_seek]
	var speed_bonus := 1.0
	var has_seek := p_seek > 0
	for step in p.steps:
		if step is Dictionary:
			if step.op == "split":
				split_mult *= float(step.count) * float(step.ratio)
			elif step.op == "speed" and float(step.factor) > 1.0:
				speed_bonus += 0.08
			elif step.op == "seek":
				seek_bonus = maxf(seek_bonus, 1.24)
				has_seek = true
		else:
			match step:
				"分裂": split_mult *= 3.0 * (6.0 / 15.0)
				"分裂Ⅱ": split_mult *= 3.0 * (7.0 / 15.0)
				"重弹": heavy_bonus += 3.0
				"索敌":
					seek_bonus = maxf(seek_bonus, 1.14)
					has_seek = true
				"索敌Ⅱ":
					seek_bonus = maxf(seek_bonus, 1.24)
					has_seek = true
				"加速": speed_bonus += 0.06
				"加速Ⅱ": speed_bonus += 0.11
	# 偏折、满叠 3 专精、4 枚元素模块与 12 组一/二阶羁绊完整纳入估值。
	var utility: float = 1.0 + 0.03 * float(p.masteries.size())
	var sc_map: Dictionary = p.get("stack_counts", {})
	if int(sc_map.get("爆炸", 0)) >= 3:
		utility += 0.07
	if int(sc_map.get("链雷", 0)) >= 3:
		utility += 0.07
	if int(sc_map.get("寒霜", 0)) >= 3:
		utility += 0.08
	if int(sc_map.get("灼烧", 0)) >= 3:
		utility += 0.07
	if int(sc_map.get("引力", 0)) >= 3:
		utility += 0.06
	if int(sc_map.get("分裂", 0)) >= 3:
		utility += 0.06
	if int(sc_map.get("反弹", 0)) >= 3:
		utility += 0.06
	if int(sc_map.get("穿甲", 0)) >= 3:
		utility += 0.06
	if p.turn_level > 0:
		if not p.laser:
			utility *= turn_base_damage_mult(p.turn_level, p.turn_boosted)
		utility *= 1.06 if has_seek else 1.03
		if shield_wave:
			utility *= 1.12 + 0.30 * (turn_shield_damage_mult(p.turn_level, p.turn_boosted) - 1.0)
	if p.slow_level > 0:
		utility *= 0.86 if p.slow_level == 1 else (1.04 if p.slow_level == 2 else 1.12)
	var frost_lv := int(p.get("frost_level", 0))
	var burn_lv := int(p.get("burn_level", 0))
	var leech_lv := int(p.get("leech_level", 0))
	var grav_lv := int(p.get("gravity_level", 0))
	var elem_mult := 1.0 + 0.14 * float(frost_lv) + 0.04 * float(p.get("frost_boosted", 0))
	elem_mult += 0.16 * float(burn_lv) + 0.05 * float(p.get("burn_boosted", 0))
	elem_mult += 0.09 * float(leech_lv)
	elem_mult += 0.13 * float(grav_lv) + 0.04 * float(p.get("gravity_boosted", 0))
	var blast_mult: float = 1.0 + 0.24 * float(p.blast)
	var pierce_mult: float = 1.0 + (0.28 if p.pierce > 0 or p.tone != "" else 0.0) + 0.10 * float(p.get("armor_pierce", 0))
	var armed_mult: float = [1.0, 1.24, 1.38, 1.46][p.armed_level]
	var rico_mult: float = 1.0 + 0.14 * float(p.get("ricochet", 0))
	var chain_mult: float = 1.0 + 0.26 * float(p.get("chain_lightning", 0))
	var crit_mult: float = 1.0 + float(p.get("crit_chance", 0.0)) * 0.75
	var orbit_mult: float = 1.0 + (float(p.orbit.count) * float(p.orbit.ratio) * 0.42 if not p.orbit.is_empty() else 0.0)
	var fusion_mult: float = float(p.rule.gain) * (1.28 if (p.laser and p.get("focused", false)) else (1.22 if (p.laser and int(p.get("ricochet", 0)) > 0) else 1.05)) if not p.rule.is_empty() else 1.0
	var res_list: Array = p.get("resonances", [])
	var rmod := resonance_mods(res_list)
	var res_mult := 1.0
	for r in res_list:
		res_mult += float(r.get("dmg_bonus", 0.0))
		if int(r.get("tier", 1)) >= 2:
			res_mult += 0.22
	if rmod.thermal_shock: res_mult += 0.20
	if rmod.cryo_stun: res_mult += 0.16
	if rmod.scorch_earth: res_mult += 0.16
	if rmod.vortex_rebound: res_mult += 0.15
	if rmod.siphon_overcharge: res_mult += 0.13
	var raw_score: float
	if p.laser:
		var reach_factor: float = clampf(float(p.reach) / 300.0, 0.65, 1.45)
		var base_dps: float = float(p.dps) * rays * split_mult * elem_mult * blast_mult * pierce_mult * armed_mult * rico_mult * chain_mult * crit_mult * seek_bonus * reach_factor * orbit_mult * fusion_mult * res_mult
		var sustain: float = float(p.capacity) * SECONDS_PER_ROUND / maxf(1.0, float(p.cost))
		var uptime: float = sustain / (sustain + float(p.reload))
		var charge_factor: float = clampf(1.2 / maxf(0.4, float(p.charge)), 0.86, 1.16)
		raw_score = base_dps * uptime * charge_factor * (1.0 + 0.08 * (1 if p.first else 0) + 0.12 * (1 if p.last else 0))
	else:
		var shot_dmg: float = (float(p.damage) + heavy_bonus * float(p.get("ray_scale", 1.0))) * split_mult
		var avg_bonus: float = ((float(p.damage) * 0.25 if p.first else 0.0) + (float(p.damage) * 0.30 if p.last else 0.0)) / maxf(1.0, float(p.capacity) / maxf(1.0, float(p.cost)))
		var burst_dps: float = (shot_dmg + avg_bonus) * rays / maxf(0.12, float(p.interval))
		var mag_shots: float = maxf(1.0, floorf(float(p.capacity) / maxf(1.0, float(p.cost))))
		var cycle_time: float = mag_shots * float(p.interval) + float(p.reload)
		var sustained_dps: float = ((shot_dmg + avg_bonus) * rays * mag_shots) / maxf(0.2, cycle_time)
		raw_score = (burst_dps * 0.45 + sustained_dps * 0.55) * elem_mult * blast_mult * pierce_mult * armed_mult * rico_mult * chain_mult * crit_mult * seek_bonus * speed_bonus * orbit_mult * fusion_mult * res_mult
	# 按选定策略目标施加差异化评分权重，确保 4 个目标产出截然不同且各具特色的配装
	var goal_mult := 1.0
	match goal:
		"seek":
			if has_seek: goal_mult += 0.45
			if int(p.get("ricochet", 0)) > 0: goal_mult += 0.40
			if int(p.get("armor_pierce", 0)) > 0 or p.pierce > 0: goal_mult += 0.32
			if rmod.vortex_rebound: goal_mult += 0.16
			if p.get("focused", false): goal_mult += 0.14
		"aoe":
			if int(p.get("chain_lightning", 0)) > 0: goal_mult += 0.55
			if int(p.blast) > 0: goal_mult += 0.42
			if p.armed: goal_mult += 0.38
			if rmod.cryo_stun or rmod.scorch_earth or rmod.thermal_shock: goal_mult += 0.22
			if grav_lv > 0: goal_mult += 0.14
			if rays >= 3.0: goal_mult += 0.22
		"sustain":
			if gun.has("快换"): goal_mult += 0.36
			if gun.has("扩容"): goal_mult += 0.34
			if gun.has("速射"): goal_mult += 0.28
			if gun.has("高速"): goal_mult += 0.18
			if leech_lv > 0: goal_mult += 0.20
			if rmod.siphon_overcharge or rmod.overclock_eternity: goal_mult += 0.22
			if float(p.reload) <= 1.15: goal_mult += 0.24
			if int(p.cost) <= 1 and not gun.has("慢射"): goal_mult += 0.18
		_: # burst
			if float(p.get("crit_chance", 0.0)) > 0.0: goal_mult += 0.24
			if split_mult > 1.1: goal_mult += 0.22
			if rmod.thermal_shock or rmod.cataclysm: goal_mult += 0.18
			if gun.has("首击") or gun.has("尾弹"): goal_mult += 0.14
	return raw_score * goal_mult * utility

# AI 智能预测：支持 4 种策略目标（burst / seek / aoe / sustain），同时优化整枪配件、全 16 弹道芯片（含元素、12 组一/二阶羁绊与满叠 3 专精）、试制模块与 Ⅱ 级升级，并贪心填满剩余有效槽位。
func _fill_remaining_slots(route: Array, start_slot: int, priority: Array, goal: String, shield_wave: bool) -> void:
	var slot_i := start_slot
	while slot_i < route.size() and grid[route[slot_i]] != "":
		slot_i += 1
	if slot_i >= route.size():
		return
	var pool: Array = []
	for fp in priority:
		if fp in FLIGHT_PARTS and fp not in pool:
			pool.append(fp)
	for fp in FLIGHT_PARTS:
		if fp not in pool:
			pool.append(fp)
	var cur_score: float = evaluate_build_score(goal, shield_wave)
	while slot_i < route.size():
		var best_part := ""
		var best_sc: float = cur_score
		var fallback_part := ""
		var fallback_sc: float = -1.0
		var slot: int = route[slot_i]
		for fp in pool:
			if not is_unlocked(fp) or available(fp) <= 0 or grid.count(fp) >= MAX_SAME_MODULE:
				continue
			if not equip(false, slot, fp):
				continue
			var sc: float = evaluate_build_score(goal, shield_wave)
			equip(false, slot, "")
			if sc > best_sc:
				best_sc = sc
				best_part = fp
			elif sc > fallback_sc:
				fallback_sc = sc
				fallback_part = fp
		var chosen := best_part if best_part != "" else fallback_part
		if chosen == "" or not equip(false, slot, chosen):
			break
		cur_score = best_sc if best_part != "" else fallback_sc
		slot_i += 1

func predict_best(extra_blueprints: Array = [], goal := "burst", shield_wave := false) -> Dictionary:
	var candidate_specs: Array = [{}]
	if not design.is_empty() and Pattern.validate(design) == "":
		candidate_specs.append(design.duplicate(true))
	for bp in extra_blueprints:
		if bp is Dictionary and Pattern.validate(bp) == "":
			var dup := false
			for existing in candidate_specs:
				if existing == bp:
					dup = true
					break
			if not dup:
				candidate_specs.append(bp.duplicate(true))
	var best_board = copy_board()
	var best_score: float = -1.0
	var route := [1,2,3,7,6,5,4,8,9,10,11]
	var gun_templates := [
		["扇射","收束","速射","首击","暴击"],
		["并排","扩容","快换","速射","穿透"],
		["扇射","尾弹","慢射","穿透","暴击"],
		["并排","收束","尾弹","速射","暴击"],
		["收束","扩容","快换","速射","高速"],
		["扇射","速射"],
		["暴击","速射"]
	]
	# 每组目标均覆盖经典羁绊 + 元素一/二阶升华羁绊（极寒焚天/绝零雷狱/奇点星爆/永动超频）+ 叠 3 专精路线
	var flight_orders := [
		["分裂","索敌","寒霜","灼烧","爆炸","加速","穿甲","重弹","链雷","引力","反弹","命散","偏折","汲取","延时"],
		["寒霜","灼烧","爆炸","重弹","分裂","加速","链雷","索敌","穿甲","引力","反弹","命散","偏折","汲取","延时"],
		["链雷","寒霜","爆炸","命散","分裂","引力","灼烧","加速","索敌","反弹","穿甲","重弹","偏折","汲取","延时"],
		["加速","重弹","穿甲","汲取","反弹","引力","索敌","分裂","寒霜","灼烧","爆炸","偏折","延时"]
	]
	if goal == "seek":
		flight_orders = [
			["反弹","偏折","引力","索敌","穿甲","分裂","寒霜","链雷","加速","灼烧","爆炸","汲取","重弹","延时"],
			["分裂","索敌","反弹","穿甲","寒霜","链雷","偏折","加速","引力","灼烧","爆炸","汲取","延时"]
		]
	elif goal == "aoe":
		flight_orders = [
			["寒霜","链雷","爆炸","分裂","命散","引力","灼烧","加速","索敌","穿甲","反弹","重弹","汲取","延时"],
			["寒霜","灼烧","爆炸","重弹","链雷","命散","分裂","引力","加速","索敌","穿甲","反弹","延时"]
		]
	elif goal == "sustain":
		gun_templates = [
			["收束","扩容","快换","速射","高速"],
			["扇射","收束","扩容","快换","速射"],
			["扩容","尾弹","速射","高速","暴击"],
			["快换","速射"]
		]
		flight_orders = [
			["汲取","穿甲","加速","偏折","反弹","引力","寒霜","灼烧","索敌","分裂","链雷","爆炸","重弹","延时"],
			["加速","索敌","汲取","寒霜","灼烧","反弹","爆炸","穿甲","引力","分裂","重弹","延时"]
		]
	if shield_wave:
		flight_orders.push_front(["偏折","索敌","穿甲","引力","反弹","分裂","寒霜","灼烧","加速","重弹","爆炸"])
	var fallback_gun := ["扇射","并排","暴击","穿透","速射","高速","尾弹","首击","扩容","快换","收束"]
	if goal == "sustain":
		fallback_gun = ["扩容","快换","速射","高速","收束","穿透","暴击","尾弹","首击","扇射"]
	elif goal == "seek":
		fallback_gun = ["穿透","高速","收束","快换","速射","暴击","扩容","扇射","尾弹","首击"]
	var up_flight := ["分裂","链雷","灼烧","寒霜","引力","索敌","反弹","穿甲","加速"]
	if goal == "seek": up_flight = ["反弹","偏折","穿甲","引力","索敌","分裂","寒霜","加速"]
	elif goal == "aoe": up_flight = ["链雷","寒霜","灼烧","引力","分裂","加速","索敌"]
	elif goal == "sustain": up_flight = ["加速","穿甲","寒霜","灼烧","反弹","索敌"]
	if shield_wave:
		up_flight.push_front("偏折")
	var best_priority: Array = flight_orders[0]
	for custom_spec in candidate_specs:
		# 每种试制件只试装一次，枪械模板也只装一次，弹道候选各自复制再升级。
		var base = copy_board()
		base.gun.fill("")
		base.grid.fill("")
		base.grid[0] = "枪械"
		base.dirs = INITIAL.duplicate()
		base.boosted = [{}, {}]
		var first_slot := 0
		if not custom_spec.is_empty() and base.install(route[0], custom_spec) == "":
			first_slot = 1
		for g_tpl in gun_templates:
			var equipped = base.copy_board()
			for gp in g_tpl:
				if gp != "" and equipped.is_unlocked(gp) and equipped.available(gp) > 0:
					var base_s: int = (GUN_PARTS.find(gp) / 3) * 3
					var empty_s: int = equipped.gun.find("", base_s)
					if empty_s >= base_s and empty_s < base_s + 3:
						equipped.equip(true, empty_s, gp)
			for f_ord in flight_orders:
				for max_stack in [2, 3]:
					var cand = equipped.copy_board()
					var slot_i: int = first_slot
					# 第一轮每款 1 枚优先凑出核心与二阶升华羁绊；第二轮按策略顺序叠加至 2 或 3 枚触发满叠专精！
					for fp in f_ord:
						if slot_i >= route.size():
							break
						if not cand.is_unlocked(fp) or cand.available(fp) <= 0:
							continue
						if cand.grid.count(fp) >= 1:
							continue
						if cand.equip(false, route[slot_i], fp):
							slot_i += 1
					for fp in f_ord:
						if slot_i >= route.size():
							break
						if not cand.is_unlocked(fp):
							continue
						var cap_f: int = mini(max_stack, int(PREDICT_MAX_COPY.get(fp, 3)))
						while slot_i < route.size() and cand.available(fp) > 0 and cand.grid.count(fp) < cap_f:
							if not cand.equip(false, route[slot_i], fp):
								break
							slot_i += 1
					# 若当前列表未装满且仍有可用电力/空槽，补装其余已解锁可用弹道件（含低瓦 1W 件），绝不白白留空槽。
					if slot_i < route.size():
						for fp in FLIGHT_PARTS:
							if slot_i >= route.size():
								break
							if not cand.is_unlocked(fp):
								continue
							while slot_i < route.size() and cand.available(fp) > 0 and cand.grid.count(fp) < MAX_SAME_MODULE:
								if not cand.equip(false, route[slot_i], fp):
									break
								slot_i += 1
					for gp in fallback_gun:
						if cand.is_unlocked(gp) and cand.available(gp) > 0 and not cand.gun.has(gp):
							var base_s := (GUN_PARTS.find(gp) / 3) * 3
							var empty_s: int = cand.gun.find("", base_s)
							if empty_s >= base_s and empty_s < base_s + 3:
								cand.equip(true, empty_s, gp)
					for up_part in (["扩容"] if goal == "sustain" else []):
						for s_idx in cand.gun.size():
							if cand.gun[s_idx] == up_part:
								cand.upgrade(true, s_idx)
					var seek_level: int = cand.grid.count("索敌")
					if cand.innate_laser and seek_level > 0:
						seek_level += 1
					for up_part in up_flight:
						for s_idx in cand.grid.size():
							if cand.grid[s_idx] != up_part:
								continue
							if up_part == "索敌" and (seek_level >= 3 or cand.innate_laser):
								break
							if cand.upgrade(false, s_idx) and up_part == "索敌":
								seek_level += 1
					for s_idx in cand.gun.size():
						if cand.gun[s_idx] == "扩容":
							cand.upgrade(true, s_idx)
					var sc: float = cand.evaluate_build_score(goal, shield_wave)
					if sc > best_score:
						best_score = sc
						best_board = cand
						best_priority = f_ord
	if best_score > 0.0:
		# 对胜出构筑做一次精准贪心空槽补满 + 升级复查，确保电力与空槽物尽其用。
		best_board._fill_remaining_slots(route, 0, best_priority, goal, shield_wave)
		best_score = best_board.evaluate_build_score(goal, shield_wave)
		gun = best_board.gun.duplicate()
		grid = best_board.grid.duplicate()
		dirs = best_board.dirs.duplicate()
		boosted = best_board.boosted.duplicate(true)
		design = best_board.design.duplicate(true)
	reason = ""
	var chosen_custom: String = String(design.get("name", "")) if grid.has(CUSTOM) else ""
	return {"score": maxf(0.0, best_score), "power": power(), "limit": limit(), "laser": innate_laser, "custom": chosen_custom, "goal": goal, "goal_label": goal_label(goal)}

# 一键流派快捷构筑（burst: 裂变爆发 / prism: 精准追猎 / barrage: 高频弹幕），降低上手门槛同时保留深度微调空间。
func apply_style(style_id: String) -> Dictionary:
	var g_order: Array
	var f_order: Array
	if style_id == "prism":
		g_order = ["穿透","暴击","高速","速射","扩容","快换","扇射","收束","尾弹","首击"]
		f_order = ["分裂","索敌","反弹","穿甲","链雷","爆炸","加速","命散","重弹","偏折","延时"]
	elif style_id == "barrage":
		g_order = ["速射","扇射","并排","暴击","收束","扩容","快换","首击","尾弹","穿透","高速"]
		f_order = ["命散","链雷","爆炸","加速","分裂","索敌","反弹","重弹","延时"]
	else:
		g_order = ["扇射","并排","暴击","慢射","尾弹","首击","穿透","高速","扩容","快换"]
		f_order = ["分裂","加速","爆炸","穿甲","重弹","链雷","索敌","命散","延时"]
	var cand = copy_board()
	cand.gun.fill("")
	cand.grid.fill("")
	cand.grid[0] = "枪械"
	cand.dirs = INITIAL.duplicate()
	cand.boosted = [{},{}]
	var route := [1,2,3,7,6,5,4,8,9,10,11]
	var slot_i := 0
	for gp in g_order:
		if cand.is_unlocked(gp) and cand.available(gp) > 0 and not cand.gun.has(gp):
			var base_s := (GUN_PARTS.find(gp) / 3) * 3
			var empty_s: int = cand.gun.find("", base_s)
			if empty_s >= base_s and empty_s < base_s + 3:
				cand.equip(true, empty_s, gp)
	# 同样采用两阶段装配：先每款 1 枚凑羁绊，再仅对有效叠加芯片补叠，杜绝重复塞索敌/命散
	for fp in f_order:
		if slot_i >= route.size():
			break
		if not cand.is_unlocked(fp) or cand.available(fp) <= 0 or cand.grid.count(fp) >= 1:
			continue
		if cand.equip(false, route[slot_i], fp):
			slot_i += 1
	for fp in f_order:
		if slot_i >= route.size():
			break
		if not cand.is_unlocked(fp):
			continue
		var cap_f: int = mini(MAX_SAME_MODULE, int(PREDICT_MAX_COPY.get(fp, 1)))
		while slot_i < route.size() and cand.available(fp) > 0 and cand.grid.count(fp) < cap_f:
			if not cand.equip(false, route[slot_i], fp):
				break
			slot_i += 1
	for up_part in ["分裂","链雷","加速","索敌","反弹","穿甲"]:
		for s_idx in cand.grid.size():
			if cand.grid[s_idx] == up_part:
				cand.upgrade(false, s_idx)
	gun = cand.gun.duplicate()
	grid = cand.grid.duplicate()
	dirs = cand.dirs.duplicate()
	boosted = cand.boosted.duplicate(true)
	design = cand.design.duplicate(true)
	var p := compile_plan()
	return {"resonances": p.resonances, "power": power(), "limit": limit()}
