extends RefCounted
# 能量标签决定交互，显示颜色只由渲染层读取。
const COLORS := {"red":Color("ff5067"),"blue":Color("55adff"),"purple":Color("ca82ff")}
const MODES := {"body":"弹体相撞","cross":"拖尾交叉","touch":"弹体触尾"}
const SCOPES := {"world":"世界","gun":"同枪","module":"同模块","pair":"指定弹对"}
const TONES := {"dual":"红蓝双发","red":"红色","blue":"蓝色","purple":"紫色"}

static func compatible(a: Dictionary, b: Dictionary, scope: String) -> bool:
	match scope:
		"world": return true
		"gun": return a.gun_id==b.gun_id
		"module": return a.module_id!="" and a.module_id==b.module_id
		"pair": return a.pair==b.pair and a.pair>0
	return false

# 每个物理帧只检查新增的一段，历史轨迹之间的相交已在前帧处理。
static func edge_hits(a: Dictionary,b: Dictionary,body: bool) -> Variant:
	if a.trail.is_empty() or b.trail.size()<2:
		return null
	var prev: Vector2 = a.trail[-1]
	for k in range(b.trail.size()-1,0,-1):
		var point = Geometry2D.segment_intersects_segment(prev,a.p,b.trail[k-1],b.trail[k])
		if point!=null:
			return point
		if body:
			var near := Geometry2D.get_closest_point_to_segment(a.p,b.trail[k-1],b.trail[k])
			if near.distance_squared_to(a.p)<=81:
				return near
	return null

static func contact(a: Dictionary,b: Dictionary,mode: String) -> Variant:
	if a.trail.is_empty() or b.trail.is_empty():
		return null
	if mode=="body":
		var delta: Vector2 = a.p-b.p
		var closest := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a.trail[-1]-b.trail[-1],delta)
		return (a.p+b.p)*0.5 if closest.length_squared()<=144 else null
	if mode=="cross":
		var point = Geometry2D.segment_intersects_segment(a.trail[-1],a.p,b.trail[-1],b.p)
		if point!=null:
			return point
	var hit = edge_hits(a,b,mode=="touch")
	return edge_hits(b,a,mode=="touch") if hit==null else hit

static func reflect(b: Dictionary,field: Rect2) -> void:
	for axis in 2:
		var v: float = b.p[axis]
		if v<field.position[axis] or v>=field.end[axis]:
			var low := v<field.position[axis]
			var border: float = field.position[axis] if low else field.end[axis]
			b.p[axis] = clampf(2.0*border-v, field.position[axis]+0.001, field.end[axis]-0.001)
			b.v[axis] = absf(float(b.v[axis])) if low else -absf(float(b.v[axis]))
			b.bounces += 1

# 跨枪融合可能遇到两份不同的快照。等级取高，同行为只结算一次，
# 同类区域配置冲突时保留红弹整份参数，避免把两套配方拼成超限动作。
static func merged_traits(a: Dictionary, b: Dictionary) -> Dictionary:
	var spec := {"tone":"purple", "pierce_hits":{}, "stack_counts":{}}
	for parent in [a, b]:
		for key in ["orbit", "zone", "status", "motion", "utility", "nova", "visual"]:
			var op: Dictionary = parent.get(key, {})
			if not op.is_empty() and not spec.has(key):
				spec[key] = op.duplicate()
		if not parent.get("statuses", []).is_empty() and not spec.has("statuses"):
			spec["statuses"] = parent.get("statuses", []).duplicate(true)
		for key in ["star", "armed", "tracking", "turn_scaled"]:
			spec[key] = bool(spec.get(key, false)) or bool(parent.get(key, false))
		for key in ["pierce", "bounces", "seek", "seek_damage_level", "blast", "ricochet",
				"chain_lightning", "armor_pierce", "armed_level", "slow_level", "turn_level", "turn_boosted"]:
			spec[key] = maxi(int(spec.get(key, 0)), int(parent.get(key, 0)))
		spec.crit_chance = maxf(float(spec.get("crit_chance", 0.0)), float(parent.get("crit_chance", 0.0)))
		for key in parent.get("stack_counts", {}):
			spec.stack_counts[key] = maxi(int(spec.stack_counts.get(key, 0)), int(parent.stack_counts[key]))
		for key in ["homing", "chain", "heavy", "slow"]:
			if parent.get(key) and not spec.get(key):
				spec[key] = parent[key]
	return spec

# 兼容旧快照中的短字段。命中冷却、已穿透目标和索敌锁定点均属于旧弹体。
static func init_traits(shot: Dictionary, spec: Dictionary) -> void:
	for key in ["zone", "status", "motion", "utility", "visual"]:
		shot[key] = spec.get(key, {})
	shot["statuses"] = spec.get("statuses", []).duplicate(true) if spec.has("statuses") else ([] if shot.status.is_empty() else [shot.status.duplicate()])
	if not shot.motion.is_empty():
		shot.motion_life = shot.life
		shot.motion_origin = shot.p
	shot.bounces = int(spec.get("bounces", 0))
	shot.seek_damage_level = int(spec.get("seek_damage_level", shot.seek))
	shot.tracking = shot.tracking or spec.get("tracking", false)
	if shot.tone != "":
		shot.pierce_hits = shot.hit_wait
	for key in ["homing", "chain", "heavy", "slow"]:
		if spec.has(key):
			shot[key] = spec[key]
	if spec.get("homing", false):
		shot.tracking = true
	if spec.has("chain"):
		shot.chain_lightning = maxi(shot.chain_lightning, int(spec.chain))
	if spec.has("slow"):
		shot.slow_level = maxi(shot.slow_level, int(spec.slow))

static func resolve(lab) -> void:
	var red: Array[int] = []
	var blue: Array[int] = []
	var blue_by_pair := {}
	var blue_cells := {}
	var global_rule: Dictionary = lab.plan.get("rule", {})
	if global_rule.get("scope", "") != "world":
		global_rule = lab.standby_world
	var any_non_pair_rule: bool = not global_rule.is_empty() and String(global_rule.get("scope", "")) != "pair"
	const FUSE_CELL := 420.0
	const INV_FUSE_CELL := 1.0 / 420.0
	const MAX_DIST_SQ := 410.0 * 410.0
	for i in lab.shots.size():
		var sh: Dictionary = lab.shots[i]
		match sh.tone:
			"red":
				red.append(i)
			"blue":
				blue.append(i)
				var pid: int = int(sh.pair)
				if pid > 0:
					if not blue_by_pair.has(pid):
						blue_by_pair[pid] = []
					blue_by_pair[pid].append(i)
				if not any_non_pair_rule:
					var bsc: String = String(sh.rule.get("scope", ""))
					if bsc != "" and bsc != "pair":
						any_non_pair_rule = true
				var bp: Vector2 = sh.p
				var ckey: int = (int(floorf(bp.x * INV_FUSE_CELL)) + 64) * 256 + (int(floorf(bp.y * INV_FUSE_CELL)) + 64)
				if not blue_cells.has(ckey):
					blue_cells[ckey] = []
				blue_cells[ckey].append(i)
	if red.is_empty() or blue.is_empty():
		return
	var used := {}
	var results := []
	var checks := 0
	for i in red:
		if checks >= 2048:
			break
		var a: Dictionary = lab.shots[i]
		var candidates: Array
		var use_pair_fast: bool = not any_non_pair_rule and String(a.rule.get("scope", "")) == "pair"
		if use_pair_fast:
			candidates = blue_by_pair.get(int(a.pair), [])
		else:
			candidates = []
			var ap: Vector2 = a.p
			var acx: int = int(floorf(ap.x * INV_FUSE_CELL)) + 64
			var acy: int = int(floorf(ap.y * INV_FUSE_CELL)) + 64
			for dx in range(-1, 2):
				var row_k: int = (acx + dx) * 256
				for dy in range(-1, 2):
					var cell_list: Variant = blue_cells.get(row_k + acy + dy)
					if cell_list != null:
						candidates.append_array(cell_list)
		for j in candidates:
			if used.has(j):
				continue
			checks += 1
			if checks >= 2048:
				break
			var b: Dictionary = lab.shots[j]
			if a.p.distance_squared_to(b.p) > MAX_DIST_SQ:
				continue
			var rule := {}
			var p: Variant = null
			for option in [global_rule, a.rule, b.rule]:
				if option.is_empty() or not compatible(a, b, option.scope):
					continue
				p = contact(a, b, option.contact)
				if p != null:
					rule = option
					break
			if p == null:
				continue
			used[i] = true
			used[j] = true
			var heading: Vector2 = (a.v + b.v).normalized()
			if heading.is_zero_approx():
				heading = a.v.normalized()
			var length: float = maxf(a.base_range, b.base_range) * rule.range_scale
			var speed := clampf(maxf(a.v.length(), b.v.length()) * 1.2, 80, 600)
			var spec := merged_traits(a, b)
			spec.distance = length
			spec.life = length / speed + 0.01
			results.append({"p": p, "v": heading * speed, "spec": spec, "damage": (a.damage + b.damage) * rule.gain})
			break
	if used.is_empty():
		return
	for k in range(lab.shots.size() - 1, -1, -1):
		if used.has(k):
			lab.shots.remove_at(k)
	for merged in results:
		lab.launch(merged.p, merged.v, merged.spec, merged.damage)
		lab.fusions += 1
		lab.status = "红蓝融合   %.1f 伤害   %.0f px" % [merged.damage, merged.spec.distance]
