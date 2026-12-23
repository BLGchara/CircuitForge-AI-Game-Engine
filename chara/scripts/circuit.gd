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
	return result

# 在克隆上试装，成功后调用者才能替换原电路。
func install(slot: int, data: Dictionary) -> String:
	var error := Pattern.validate(data)
	if error!="":
		return error
	if slot<1 or slot>=grid.size():
		return "请选择弹道板上的可用槽位。"
	if gun.has("激光") and Pattern.needs_projectile(data):
		return "仅适用实体弹，请按 F1 返回后切换到折线。"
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
	return WATTS[core]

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
		if part=="激光" and grid.has(CUSTOM) and Pattern.needs_projectile(design):
			reason = "当前试制件需要实体弹枪管。"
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
	slots[slot] = part
	if not can_fire() and power() > before and part!="":
		reason = "需要 %d / %d W，试试按 C 切换核心。" % [power(),limit()]
	elif not inside and not valid_links():
		reason = "会造成回路或重复输入，先调整方向。"
	else:
		return true
	slots[slot] = old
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
		# 时间轴映射到光束路径。每段只受之前的增减速影响，已生成的段不被缩放。
		limit = 0.0
		speed = muzzle_speed
		var penalty := 0.0
		var remaining := life
		for chip in steps:
			if remaining <= INTERVAL+0.00001:
				break
			var length := speed*INTERVAL*BEAM_SCALE
			stages.append({"length":length, "chip":chip})
			limit += length
			remaining -= INTERVAL
			speed = speed_after(speed,chip)
			if chip is String and chip=="重弹":
				penalty += HEAVY_PENALTY
		var tail := maxf(0,speed*remaining*BEAM_SCALE-penalty)
		stages.append({"length":tail,"chip":""})
		limit += tail
	var base_damage := 12 if model==1 else 15
	var dps := (base_damage+(6 if gun.has("慢射") else 0))*2.0*(1.15 if gun.has("速射") else 1.0)
	return {"tone":tone,"rule":rule,"module_id":JSON.stringify(design) if tone!="" else "","star":star,"cost":cost,"orbit":orbit,"dps":dps,"model":model,"blast":blast,"stages":stages,"base_reach":base_reach,
		"charge":base_reach/(muzzle_speed*HEAD_SCALE),"rays":formation(), "path":path, "steps":steps, "timing":timing,
		"life":life, "armed":armed, "distance":distance, "reach":limit,
		"laser":laser, "speed":muzzle_speed, "pierce":int(gun.has("穿透")),
		"capacity":capacity, "reload":RELOAD[core]*(0.65 if gun.has("快换") else 1.0),
		"interval":0.22 if gun.has("速射") else (0.75 if gun.has("慢射") else (0.35 if model==1 else 0.43)),
		"damage":base_damage+(6 if gun.has("慢射") else 0), "first":gun.has("首击"), "last":gun.has("尾弹"),
		"idle":grid.size()-grid.count("")-path.size()}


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
