extends RefCounted

const Pattern = preload("res://scripts/pattern.gd")
const CUSTOM := "试制"
var design := {}

func copy_board():
	var result = get_script().new(model)
	result.gun = gun.duplicate()
	result.grid = grid.duplicate()
	result.dirs = dirs.duplicate()
	result.owned = owned.duplicate()
	result.boosted = boosted.duplicate(true)
	result.design = design.duplicate(true)
	result.unlimited = unlimited
	result.core = core
	result.bonus_watts = bonus_watts
	return result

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
	elif slot not in compile_plan().path:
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
const CORE_NAMES := ["标准","增压","轻量"]
const WATTS := [18,24,14]
const GUN_NAMES := ["折线","星弧"]
const BEAM_SCALE := 0.75
const HEAD_SCALE := 1.25
const SPLIT_SPEED_MULT := 1.3
const SECONDS_PER_ROUND := 0.65
var model := 0
const RELOAD := [1.5,2.1,1.0]
# 每个部位使用三个连续槽位，保留原枪口的 0..2 编号。
const SECTIONS := ["枪口","弹匣","顶针","枪管"]
const GUN_PARTS := ["扇射","并排","收束","扩容","快换","尾弹","速射","慢射","首击","高速","穿透","激光"]
const FLIGHT_PARTS := ["分裂","加速","索敌","重弹","偏折","命散","延时","爆炸","减速"]
const COST := {"扇射":3,"并排":2,"收束":1,"扩容":2,"快换":1,"尾弹":2,
	"速射":3,"慢射":1,"首击":1,"高速":2,"穿透":2,"激光":4,
	"分裂":4,"加速":2,"索敌":2,"重弹":3,"偏折":1,"命散":3,"延时":1,"爆炸":3,"减速":1}
const EXTRA := {"分裂":2,"索敌":3,"扩容":2,"加速":1}
const HELP := {
	"扩容":"弹匣容量 +6。升级后改为 +12。",
	"快换":"装填用时缩短 35%。",
	"尾弹":"弹匣最后一发的伤害 +10。",
	"速射":"射击间隔降至 0.22 秒，和慢射互斥。",
	"慢射":"射击间隔延至 0.75 秒，伤害 +6。",
	"首击":"满匣时的第一发伤害 +5。",
	"高速":"初速 +100 px/s。激光的射程也会延长。",
	"穿透":"可多命中一台靶机，每条光路只算一次。",
	"激光":"按住发射，完全成型后沿光束执行形变。",
	"扇射":"左右各增加一发，扩大出膛角度。",
	"并排":"两侧各增一发平行弹，适合近距离。",
	"收束":"将前面已生成的夹角和横距减半。",
	"分裂":"分成三支，每支保留 7/15，升级后 9/15。",
	"加速":"速度 ×1.5，升级后 ×2。最高 600 px/s。",
	"索敌":"指向最近目标当时的位置。升级后持续追踪。",
	"减速":"速度 ×0.7。激光只缩短芯片之后的部分。",
	"重弹":"伤害 +4，速度 ×0.8，额外扣 30 px 射程。",
	"偏折":"弹道顺时针转 20°，可绕开前排目标。",
	"命散":"接在线路任意位置，命中散出三发。",
	"爆炸":"命中时在 92 px 内产生溅射，伤害为 40%。",
	"延时":"出膛即生效。寿命 +0.5 秒，不占形变步骤。"
}
const STEP := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const ARROW := ["→","↓","←","↑"]
const INITIAL := [0,0,0,1,1,2,2,2,0,0,0,1]
var gun := ["","","", "","","", "","","", "","",""]
var grid := ["枪械","分裂","加速","索敌","","","","","","","",""]
var dirs := INITIAL.duplicate()
var owned := {}
var boosted := [{},{}] # 两块板分别按槽位记录升级，拆下时释放额外功耗。
var core := 0
var bonus_watts := 0
var unlimited := false
var reason := ""

func _init(index:=0) -> void:
	model = index
	if model==1:
		gun[9] = "激光"
		grid[1] = "索敌"
		grid[2] = "爆炸"
		grid[3] = "加速"
	for part in GUN_PARTS + FLIGHT_PARTS:
		owned[part] = 1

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
			if upgraded(inside,slot) and not (part=="索敌" and gun.has("激光")):
				total += EXTRA.get(part,0)
	return total

func can_fire() -> bool:
	return unlimited or power() <= limit()

func upgrade(inside: bool, slot: int) -> bool:
	reason = ""
	var part: String = gun[slot] if inside else grid[slot]
	if part=="索敌" and gun.has("激光"):
		reason = "激光自带索敌Ⅱ，无需额外供电。"
		return false
	if not EXTRA.has(part):
		reason = "可升级扩容、分裂、加速或索敌。"
		return false
	var flags: Dictionary = boosted[int(inside)]
	if flags.erase(slot):
		return true
	if not unlimited and power()+EXTRA[part]>limit():
		reason = "升级还需 %d W。请更换核心或卸下组件。" % EXTRA[part]
		return false
	flags[slot] = true
	return true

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
		if inside and gun.has(part):
			reason = "同种枪械模块只能安装一枚。"
			return false
		if inside and part in ["速射","慢射"]:
			var opposite := "慢射" if part=="速射" else "速射"
			if gun.has(opposite) and old!=opposite:
				reason = "速射与慢射互斥，可直接替换原槽。"
				return false
		if available(part)<1:
			reason = "没有空闲的这类芯片，先拆下或击破敌机。"
			return false
	var before := power()
	var flags: Dictionary = boosted[int(inside)]
	var was_upgraded := flags.erase(slot)
	var old_dirs := dirs.duplicate()
	slots[slot] = part
	# 降低操作繁复度：往空槽安装芯片时，若恰好位于当前活跃线路末端的相邻格，自动把末端箭头接过来。
	if not inside and part != "" and old == "":
		var cur_path: Array = compile_plan().path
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

static func natural_range(steps: Array, life: float, speed:=SPEED) -> float:
	var distance := 0.0
	for chip in steps:
		if life <= INTERVAL:
			break
		distance += speed*INTERVAL
		life -= INTERVAL
		speed = speed_after(speed,chip)
	return distance + speed*life

# 一个时序编号对应一次形变。常驻属性的编号为 0。
func compile_plan() -> Dictionary:
	var path := [0]
	var steps := []
	var timing := {}
	var life := LIFETIME
	var armed := false
	var laser := gun.has("激光")
	var blast := 0
	var star := false
	var tone := ""
	var rule := {}
	var cost := 1
	var orbit := {}
	var muzzle_speed := (240.0 if model==1 else SPEED) + (100 if gun.has("高速") else 0)
	var capacity := 12 if model==1 else 8
	if gun.has("扩容"):
		capacity += 12 if upgraded(true,gun.find("扩容")) else 6
	var slot := next_slot(0)
	while slot>0 and grid[slot]!="" and not path.has(slot):
		path.append(slot)
		timing[slot] = 0
		match grid[slot]:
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
					if action.op=="ammo":
						cost = int(action.cost)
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
			"命散": armed = true
			"爆炸": blast += 1
			_:
				var boosted_step: bool = upgraded(false,slot) or (laser and grid[slot]=="索敌")
				steps.append(grid[slot]+("Ⅱ" if boosted_step else ""))
				timing[slot] = steps.size()
		slot = next_slot(slot)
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
	var dps := (base_damage+(6 if gun.has("慢射") else 0))*2.0*(1.15 if gun.has("速射") else 1.0)
	var resonances := detect_resonances(steps, laser, blast, armed)
	return {"tone":tone,"rule":rule,"module_id":JSON.stringify(design) if tone!="" else "","star":star,"cost":cost,"orbit":orbit,"dps":dps,"model":model,"blast":blast,"stages":stages,"base_reach":base_reach,
		"resonances":resonances,
		"charge":base_reach/(muzzle_speed*HEAD_SCALE),"rays":formation(), "path":path, "steps":steps, "timing":timing,
		"life":life, "armed":armed, "distance":distance, "reach":limit,
		"laser":laser, "speed":muzzle_speed, "pierce":int(gun.has("穿透")),
		"capacity":capacity, "reload":RELOAD[core]*(0.65 if gun.has("快换") else 1.0),
		"interval":0.22 if gun.has("速射") else (0.75 if gun.has("慢射") else (0.35 if model==1 else 0.43)),
		"damage":base_damage+(6 if gun.has("慢射") else 0), "first":gun.has("首击"), "last":gun.has("尾弹"),
		"idle":grid.size()-grid.count("")-path.size()}

# 4 组强调「芯片顺序与内外层协同」的回路共振，让构筑简洁而有深度。
func detect_resonances(steps: Array, laser: bool, blast: int, armed: bool) -> Array:
	var list := []
	var split_idx := -1
	var seek_idx := -1
	var has_speed := gun.has("高速")
	var has_heavy := false
	for i in steps.size():
		var s = steps[i]
		if s is Dictionary:
			if s.op == "split" and split_idx < 0: split_idx = i
			elif s.op == "speed" and float(s.factor) > 1.0: has_speed = true
		else:
			if s in ["分裂", "分裂Ⅱ"] and split_idx < 0: split_idx = i
			elif s in ["索敌", "索敌Ⅱ"] and seek_idx < 0: seek_idx = i
			elif s in ["加速", "加速Ⅱ"]: has_speed = true
			elif s == "重弹": has_heavy = true
	if split_idx >= 0 and seek_idx > split_idx:
		list.append({"id":"cascade","name":"聚焦裂变","short":"先分裂后索敌 · 伤+15%","color":Color("4FEAC8"),"dmg_bonus":0.15})
	if laser and (split_idx >= 0 or gun.has("穿透")):
		list.append({"id":"prism","name":"超导光棱","short":"激光+分裂/穿透 · 蓄能-20% 伤+12%","color":Color("5DEAFF"),"dmg_bonus":0.12,"charge_mult":0.80})
	if has_speed and (has_heavy or blast > 0):
		list.append({"id":"kinetic","name":"动能过载","short":"提速+重弹/爆炸 · 范围+28% 伤+12%","color":Color("FFC262"),"dmg_bonus":0.12,"blast_mult":1.28})
	if (gun.has("速射") or gun.has("扇射") or gun.has("并排")) and (armed or gun.has("首击") or gun.has("尾弹")):
		list.append({"id":"barrage","name":"连环弹幕","short":"多发/速射+特效 · 换弹-20% 伤+10%","color":Color("B38CFF"),"dmg_bonus":0.10,"reload_mult":0.80})
	return list


func random_build(inside: bool) -> void:
	# 复用手动安装规则，避免随机构筑绕开互斥和电力检查。
	var slots := gun if inside else grid
	var old := slots.duplicate()
	var old_flags: Dictionary = boosted[int(inside)].duplicate()
	var old_dirs := dirs.duplicate()
	var pool := []
	for kind in (GUN_PARTS if inside else FLIGHT_PARTS):
		for n in mini(owned[kind],1 if inside else 11):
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

# 估算当前完整装配（整枪 + 弹道 + 升级）的理论综合输出分，用于 AI 智能预测最大伤害装配。
func evaluate_build_score() -> float:
	if not can_fire() or not valid_links():
		return -1.0
	var p := compile_plan()
	var rays: float = float(p.rays.size() * (2 if p.tone == "dual" else 1))
	var split_mult := 1.0
	var heavy_bonus := 0.0
	var seek_bonus := 1.0
	var speed_bonus := 1.0
	for step in p.steps:
		if step is Dictionary:
			if step.op == "split":
				split_mult *= float(step.count) * float(step.ratio)
			elif step.op == "speed" and float(step.factor) > 1.0:
				speed_bonus += 0.08
		else:
			match step:
				"分裂": split_mult *= 3.0 * (7.0 / 15.0)
				"分裂Ⅱ": split_mult *= 3.0 * (9.0 / 15.0)
				"重弹": heavy_bonus += 4.0
				"索敌": seek_bonus = maxf(seek_bonus, 1.14)
				"索敌Ⅱ": seek_bonus = maxf(seek_bonus, 1.24)
				"加速": speed_bonus += 0.06
				"加速Ⅱ": speed_bonus += 0.11
	var blast_mult: float = 1.0 + 0.45 * float(p.blast)
	var pierce_mult: float = 1.0 + (0.42 if p.pierce > 0 or p.tone != "" else 0.0)
	var armed_mult: float = 1.38 if p.armed else 1.0
	var orbit_mult: float = 1.0 + (float(p.orbit.count) * float(p.orbit.ratio) * 0.45 if not p.orbit.is_empty() else 0.0)
	var fusion_mult: float = float(p.rule.gain) * 1.15 if not p.rule.is_empty() else 1.0
	var res_mult := 1.0
	for r in p.get("resonances", []):
		res_mult += float(r.get("dmg_bonus", 0.0))
	var base_dps: float
	if p.laser:
		var reach_factor: float = clampf(float(p.reach) / 300.0, 0.65, 1.45)
		base_dps = float(p.dps) * rays * split_mult * blast_mult * pierce_mult * armed_mult * seek_bonus * reach_factor * orbit_mult * fusion_mult * res_mult
		# 考虑满匣续航与换弹周期
		var sustain: float = float(p.capacity) * SECONDS_PER_ROUND / maxf(1.0, float(p.cost))
		var uptime: float = sustain / (sustain + float(p.reload))
		return base_dps * uptime * (1.0 + 0.08 * (1 if p.first else 0) + 0.12 * (1 if p.last else 0))
	else:
		var shot_dmg: float = (float(p.damage) + heavy_bonus) * split_mult
		var avg_bonus: float = ((5.0 if p.first else 0.0) + (10.0 if p.last else 0.0)) / maxf(1.0, float(p.capacity) / maxf(1.0, float(p.cost)))
		var burst_dps: float = (shot_dmg + avg_bonus) * rays / maxf(0.12, float(p.interval))
		var mag_shots: float = maxf(1.0, floorf(float(p.capacity) / maxf(1.0, float(p.cost))))
		var cycle_time: float = mag_shots * float(p.interval) + float(p.reload)
		var sustained_dps: float = ((shot_dmg + avg_bonus) * rays * mag_shots) / maxf(0.2, cycle_time)
		return (burst_dps * 0.45 + sustained_dps * 0.55) * blast_mult * pierce_mult * armed_mult * seek_bonus * speed_bonus * orbit_mult * fusion_mult * res_mult

# AI 智能预测：同时优化整枪配件、弹道电路与 Ⅱ 级升级，在供电与库存限制下寻找理论伤害最大化装配。
func predict_best() -> Dictionary:
	var kept_custom := design.duplicate(true) if grid.has(CUSTOM) and not design.is_empty() else {}
	var best_board = copy_board()
	var best_score: float = best_board.evaluate_build_score()
	var route := [1,2,3,7,6,5,4,8,9,10,11]
	# 候选整枪模板（自动按当前持有库存与功耗筛选）
	var gun_templates := [
		["扇射","并排","收束","扩容","快换","尾弹","速射","首击","","穿透","高速",""],
		["扇射","并排","","扩容","快换","尾弹","速射","首击","","激光","穿透","高速"],
		["扇射","","","扩容","快换","尾弹","慢射","首击","","穿透","高速",""],
		["扇射","并排","","扩容","尾弹","","速射","","","激光","穿透",""],
		["扇射","","","扩容","快换","","速射","","","穿透","高速",""],
		["","","","扩容","快换","","速射","","","激光","穿透",""],
		["扇射","并排","","","","","速射","","","","",""],
		["","","","","","","慢射","首击","","高速","",""]
	]
	var flight_orders := [
		["分裂","爆炸","命散","加速","索敌","重弹","偏折","延时"],
		["爆炸","分裂","索敌","加速","命散","重弹","延时"],
		["分裂","加速","索敌","爆炸","命散","重弹"],
		["爆炸","命散","重弹","索敌","加速","分裂"]
	]
	var try_custom_modes := [true, false] if not kept_custom.is_empty() else [false]
	for use_custom in try_custom_modes:
		for g_tpl in gun_templates:
			for f_ord in flight_orders:
				var cand = copy_board()
				cand.gun.fill("")
				cand.grid.fill("")
				cand.grid[0] = "枪械"
				cand.dirs = INITIAL.duplicate()
				cand.boosted = [{},{}]
				# 1. 尝试装配弹道层核心高伤件（优先保障试制件/分裂/爆炸）
				var slot_i := 0
				if use_custom and not kept_custom.is_empty():
					if cand.install(route[slot_i], kept_custom) == "":
						slot_i += 1
				# 先装最关键的枪械核心（激光/速射/扇射/并排/穿透）
				for g_idx in g_tpl.size():
					var gp: String = g_tpl[g_idx]
					if gp != "" and cand.available(gp) > 0:
						var base_s := (GUN_PARTS.find(gp) / 3) * 3
						var empty_s: int = cand.gun.find("", base_s)
						if empty_s >= base_s and empty_s < base_s + 3:
							cand.equip(true, empty_s, gp)
				# 再按优先级尽可能铺满弹道板
				for fp in f_ord:
					while slot_i < route.size() and cand.available(fp) > 0:
						if not cand.equip(false, route[slot_i], fp):
							break
						slot_i += 1
				# 如果还有剩余电力，继续补装高收益枪械件与升级 Ⅱ 级
				for gp in ["扇射","并排","穿透","速射","高速","尾弹","首击","扩容","快换","收束"]:
					if cand.available(gp) > 0 and not cand.gun.has(gp):
						var base_s := (GUN_PARTS.find(gp) / 3) * 3
						var empty_s: int = cand.gun.find("", base_s)
						if empty_s >= base_s and empty_s < base_s + 3:
							cand.equip(true, empty_s, gp)
				# 优先升级分裂Ⅱ、索敌Ⅱ、加速Ⅱ、扩容Ⅱ
				for up_part in ["分裂","索敌","加速"]:
					for s_idx in cand.grid.size():
						if cand.grid[s_idx] == up_part:
							cand.upgrade(false, s_idx)
				for s_idx in cand.gun.size():
					if cand.gun[s_idx] == "扩容":
						cand.upgrade(true, s_idx)
				var sc: float = cand.evaluate_build_score()
				if sc > best_score:
					best_score = sc
					best_board = cand
	gun = best_board.gun.duplicate()
	grid = best_board.grid.duplicate()
	dirs = best_board.dirs.duplicate()
	boosted = best_board.boosted.duplicate(true)
	design = best_board.design.duplicate(true)
	reason = ""
	return {"score": best_score, "power": power(), "limit": limit(), "laser": gun.has("激光")}

# 一键流派快捷构筑（burst: 裂变爆发 / prism: 光路追踪 / barrage: 高频弹幕），降低上手门槛同时保留深度微调空间。
func apply_style(style_id: String) -> Dictionary:
	var g_order: Array
	var f_order: Array
	if style_id == "prism":
		g_order = ["激光","穿透","高速","速射","扩容","快换","扇射","收束","尾弹","首击"]
		f_order = ["分裂","索敌","爆炸","加速","命散","重弹","偏折","延时"]
	elif style_id == "barrage":
		g_order = ["速射","扇射","并排","收束","扩容","快换","首击","尾弹","穿透","高速"]
		f_order = ["命散","爆炸","加速","分裂","索敌","重弹","延时"]
	else:
		g_order = ["扇射","并排","慢射","尾弹","首击","穿透","高速","扩容","快换"]
		f_order = ["分裂","加速","爆炸","重弹","索敌","命散","延时"]
	var cand = copy_board()
	cand.gun.fill("")
	cand.grid.fill("")
	cand.grid[0] = "枪械"
	cand.dirs = INITIAL.duplicate()
	cand.boosted = [{},{}]
	var route := [1,2,3,7,6,5,4,8,9,10,11]
	var slot_i := 0
	for gp in g_order:
		if cand.available(gp) > 0 and not cand.gun.has(gp):
			var base_s := (GUN_PARTS.find(gp) / 3) * 3
			var empty_s: int = cand.gun.find("", base_s)
			if empty_s >= base_s and empty_s < base_s + 3:
				cand.equip(true, empty_s, gp)
	for fp in f_order:
		while slot_i < route.size() and cand.available(fp) > 0:
			if not cand.equip(false, route[slot_i], fp):
				break
			slot_i += 1
	for up_part in ["分裂","加速","索敌"]:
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
