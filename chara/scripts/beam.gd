extends RefCounted

# 一次计算只读当前目标快照。所有光路按实时推进时间逐段展开，求完后再统一结算伤害。
const Pattern = preload("res://scripts/pattern.gd")
const Fusion = preload("res://scripts/fusion.gd")
const MAX_PATHS := 48
const TURN_RATE := 0.015
const SEEK_CURVE_RATE := 0.036
const SEEK_SWEEP_RATE := 7.2
const SEEK_SPEED_MULT := 1.45
const HEAD_SCALE := 1.25
const SPLIT_SPEED_MULT := 1.3
const MAX_SPEED_MULT := 2.4

var paths := []
var contacts := []
var tips := []
var fused_events := []
var stage_reached := 0
var targets: Array
var hp: Array
var field: Rect2
var obstacles: Array = []
var branches := 0
var cur_plan: Dictionary
var next_branch_id := 0
var raw_paths := []
var seek_headings := {}
var active_seek_keys := {}
var step_dt := 1.0 / 60.0
var is_full := false

func reset() -> void:
	paths.clear()
	raw_paths.clear()
	contacts.clear()
	tips.clear()
	fused_events.clear()
	seek_headings.clear()
	active_seek_keys.clear()
	stage_reached = 0
	branches = 0

func trace(plan: Dictionary, origin: Vector2, aim: Vector2, beam_time: float, positions: Array, health: Array, area: Rect2, full := false, dt := 1.0 / 60.0, blocks: Array = []) -> void:
	targets = positions
	hp = health
	field = area
	obstacles = blocks
	cur_plan = plan
	step_dt = dt
	is_full = full
	paths.clear()
	raw_paths.clear()
	contacts.clear()
	tips.clear()
	fused_events.clear()
	active_seek_keys.clear()
	stage_reached = 0
	next_branch_id = 0
	branches = 0
	if not full and beam_time <= 0.000001:
		seek_headings.clear()
		return
	var budget := INF if full else beam_time
	var stages: Array = plan.stages
	if stages.is_empty():
		return
	var base_tone: String = plan.get("tone", "")
	var is_dual := (base_tone == "dual")
	var pair_seq := 0
	var root_idx := 0
	for ray in plan.rays:
		root_idx += 1
		var base_origin: Vector2 = origin + aim.orthogonal() * ray.y
		var base_dir: Vector2 = aim.rotated(ray.x)
		if is_dual:
			pair_seq += 1
			for side in [-1, 1]:
				if branches >= MAX_PATHS:
					break
				var start_p: Vector2 = base_origin + base_dir.orthogonal() * (side * 26.0)
				if not field.has_point(start_p):
					start_p = start_p.clamp(field.position + Vector2.ONE, field.end - Vector2.ONE)
				var dir: Vector2 = (base_dir * 104.0 - base_dir.orthogonal() * (side * 26.0)).normalized()
				branches += 1
				next_branch_id += 1
				var state := {
					"p": start_p, "dir": dir, "seen": [], "left": 999, "bounces": 4,
					"seek": false, "scale": 1.0, "depth": 0, "hue": float(side),
					"tone": "red" if side < 0 else "blue", "star": plan.get("star", false),
					"speed_mult": 1.0, "time_left": budget, "elapsed": 0.0,
					"branch_id": next_branch_id, "pair": pair_seq,
					"root_key": "r%d:%d" % [root_idx, side], "seek_dir": Vector2.ZERO,
					"gun_id": plan.get("model", -1), "module_id": plan.get("module_id", "")
				}
				follow(state, stages, 0)
		else:
			if branches >= MAX_PATHS:
				break
			var toned := (base_tone != "")
			branches += 1
			next_branch_id += 1
			var state := {
				"p": base_origin, "dir": base_dir, "seen": [],
				"left": 999 if toned else 1 + int(plan.get("pierce", 0)),
				"bounces": 4 if toned else 0,
				"seek": false, "scale": 1.0, "depth": 0, "hue": 0.0,
				"tone": base_tone, "star": plan.get("star", false),
				"speed_mult": 1.0, "time_left": budget, "elapsed": 0.0,
				"branch_id": next_branch_id, "pair": 0,
				"root_key": "r%d" % root_idx, "seek_dir": Vector2.ZERO,
				"gun_id": plan.get("model", -1), "module_id": plan.get("module_id", "")
			}
			follow(state, stages, 0)
	if not plan.get("rule", {}).is_empty():
		resolve_fusion(budget)
	for k in seek_headings.keys():
		if not active_seek_keys.has(k):
			seek_headings.erase(k)
	for rp in raw_paths:
		if not rp.get("dropped", false):
			paths.append({
				"points": rp.points, "scale": rp.scale, "joint": rp.joint,
				"split": rp.split, "fused": rp.fused, "depth": rp.depth,
				"hue": rp.hue, "tone": rp.tone, "star": rp.star, "growing": rp.growing
			})

func push_path(line: PackedVector2Array, times: PackedFloat32Array, state: Dictionary, scale: float, joint: bool, split: bool, growing: bool) -> void:
	raw_paths.append({
		"points": line, "times": times, "scale": scale, "joint": joint,
		"split": split, "fused": false, "depth": state.depth, "hue": state.hue,
		"tone": state.tone, "star": state.star, "growing": growing,
		"branch_id": state.branch_id, "pair": state.pair,
		"gun_id": state.gun_id, "module_id": state.module_id, "dropped": false
	})

func follow(state: Dictionary, stages: Array, index: int) -> void:
	var line := PackedVector2Array([state.p])
	var times := PackedFloat32Array([state.elapsed])
	var scale: float = state.scale
	var growing := false
	for i in range(index, stages.size()):
		var stage: Dictionary = stages[i]
		var distance: float = stage.length
		var seg_speed: float = float(stage.get("speed", cur_plan.get("speed", 200.0)))
		var seek_boost: float = SEEK_SPEED_MULT if state.seek else 1.0
		var head_speed: float = maxf(20.0, seg_speed * HEAD_SCALE * minf(state.speed_mult * seek_boost, MAX_SPEED_MULT))
		var reached_end := true
		while distance > 0.0001:
			if not is_inf(state.time_left) and state.time_left <= 0.000001:
				reached_end = false
				growing = true
				break
			var budget_dist: float = distance if is_inf(state.time_left) else float(state.time_left) * head_speed
			var allowed: float = minf(distance, budget_dist)
			var step: float = minf(8.0, allowed) if state.seek else allowed
			if step <= 0.00001:
				reached_end = false
				growing = true
				break
			if state.seek:
				bend(state, step)
			var res := segment(state, step)
			var moved: float = res.moved
			var dt_used := moved / head_speed
			if not is_inf(state.time_left):
				state.time_left = maxf(0.0, state.time_left - dt_used)
			state.elapsed += dt_used
			line.append(state.p)
			times.append(state.elapsed)
			distance -= moved
			if res.hit_wall and state.bounces > 0:
				state.bounces -= 1
				var axis: int = res.wall_axis
				state.dir[axis] *= -1.0
				state.p[axis] = clampf(state.p[axis] + signf(state.dir[axis]) * 0.05, field.position[axis] + 0.02, field.end[axis] - 0.02)
				continue
			if res.stopped:
				reached_end = false
				break
			if not is_inf(state.time_left) and state.time_left <= 0.000001 and distance > 0.0001:
				reached_end = false
				growing = true
				break
		if state.left <= 0 or not reached_end:
			break
		if stage.chip is Dictionary or stage.chip != "":
			stage_reached = maxi(stage_reached, i + 1)
			var is_split: bool = (stage.chip.op == "split") if stage.chip is Dictionary else (stage.chip in ["分裂", "分裂Ⅱ"])
			push_path(line, times, state, scale, true, is_split, false)
			line = PackedVector2Array([state.p])
			times = PackedFloat32Array([state.elapsed])
		if stage.chip is Dictionary:
			var op: Dictionary = stage.chip
			if op.op == "turn":
				state.dir = state.dir.rotated(deg_to_rad(op.degrees))
			elif op.op == "split":
				state.scale *= op.ratio
				fork(state, stages, i, Pattern.offsets(int(op.count), op.angle))
				return
			scale = state.scale
			continue
		match stage.chip:
			"索敌", "索敌Ⅱ":
				state.seek = true
				state.seek_dir = Vector2.ZERO
			"偏折": state.dir = state.dir.rotated(deg_to_rad(20))
			"重弹": state.scale *= 1.20
			"分裂", "分裂Ⅱ":
				state.scale *= (7.0 if stage.chip == "分裂Ⅱ" else 6.0) / 15.0
				fork(state, stages, i, [0.0, -0.25, 0.25])
				return
		scale = state.scale
	if line.size() > 1:
		push_path(line, times, state, scale, false, false, growing)
	if not growing or state.left <= 0:
		tips.append({"p": state.p, "scale": scale, "complete": not growing})

func fork(state: Dictionary, stages: Array, i: int, angles: Array) -> void:
	# 中心续行支路保持当前推进速度；向两侧分叉的新射线以 1.3× 速度高速射出。
	var ordered := angles.duplicate()
	ordered.sort_custom(func(a, b): return absf(a) < absf(b))
	var direction: Vector2 = state.dir
	var base_mult: float = state.speed_mult
	var base_depth: int = state.depth
	var extra_allowed := mini(ordered.size() - 1, MAX_PATHS - branches)
	branches += extra_allowed
	var total := 1 + extra_allowed
	for k in total:
		var ang: float = ordered[k]
		var child: Dictionary = state.duplicate(true)
		child.depth = base_depth + 1
		child.hue = signf(ang)
		child.dir = direction.rotated(ang)
		child.root_key = "%s/%d:%d" % [state.root_key, i, k]
		child.seek_dir = Vector2.ZERO
		if absf(ang) >= 0.001:
			child.speed_mult = minf(base_mult * SPLIT_SPEED_MULT, MAX_SPEED_MULT)
		if k > 0:
			next_branch_id += 1
			child.branch_id = next_branch_id
		follow(child, stages, i + 1)

# 激光索敌改为平滑高速扫射：光束头加速射出并按角速度扫向目标，切靶或起手不再一帧瞬移。
func bend(state: Dictionary, step: float) -> void:
	var best := INF
	var best_idx := -1
	for i in targets.size():
		if hp[i] <= 0 or i in state.seen:
			continue
		var delta: Vector2 = targets[i] - state.p
		if delta.length_squared() < best:
			best = delta.length_squared()
			best_idx = i
	if best_idx < 0:
		return
	var desired: Vector2 = (targets[best_idx] - state.p).normalized()
	var key := "%s:%d" % [state.root_key, state.seen.size()]
	var swept: Vector2 = state.seek_dir
	if not active_seek_keys.has(key):
		active_seek_keys[key] = true
		if is_full:
			swept = desired
		else:
			var prev: Vector2 = seek_headings.get(key, state.dir)
			var diff := prev.angle_to(desired)
			var max_turn := SEEK_SWEEP_RATE * step_dt
			swept = prev.rotated(clampf(diff, -max_turn, max_turn))
			seek_headings[key] = swept
		state.seek_dir = swept
	elif swept.is_zero_approx():
		swept = seek_headings.get(key, desired)
		state.seek_dir = swept
	# 扫射接近锁定角时微调对准目标中心，确保精准命中巡逻靶；大角度切靶时保持可见扫射轨迹。
	var goal_dir: Vector2 = desired if absf(swept.angle_to(desired)) < 0.14 else swept
	var angle: float = state.dir.angle_to(goal_dir)
	state.dir = state.dir.rotated(clampf(angle, -step * SEEK_CURVE_RATE, step * SEEK_CURVE_RATE))

# 通过射线和圆形靶的入射点排序。剩余穿透数沿途继承，同一支不会重复命中同一靶。
func segment(state: Dictionary, distance: float) -> Dictionary:
	var p: Vector2 = state.p
	var dir: Vector2 = state.dir
	var end_at := distance
	var wall_axis := -1
	for axis in 2:
		if absf(dir[axis]) > 0.00001:
			var edge := field.end[axis] if dir[axis] > 0 else field.position[axis]
			var d_wall := maxf(0.0, (edge - p[axis]) / dir[axis])
			if d_wall < end_at:
				end_at = d_wall
				wall_axis = axis
	for block in obstacles:
		var rect: Rect2 = block
		var hit_ob := ray_rect(p, dir, rect, end_at)
		if hit_ob.hit and hit_ob.dist < end_at:
			end_at = hit_ob.dist
			wall_axis = hit_ob.axis
	var entries := []
	for j in targets.size():
		if hp[j] <= 0 or j in state.seen:
			continue
		var delta: Vector2 = targets[j] - p
		var along := delta.dot(dir)
		var disc := 576.0 - delta.length_squared() + along * along
		if disc < 0 or along + sqrt(disc) < 0:
			continue
		var at := maxf(0.0, along - sqrt(disc))
		if at <= end_at:
			entries.append(Vector2(at, j))
	entries.sort()
	var hit_stopped := false
	for entry in entries:
		var j := int(entry.y)
		var pt: Vector2 = p + dir * entry.x
		var head_speed: float = maxf(20.0, float(cur_plan.get("speed", 200.0)) * HEAD_SCALE * state.speed_mult)
		contacts.append({
			"target": j, "point": pt, "dir": dir, "scale": state.scale,
			"branch_id": state.branch_id, "time": state.elapsed + entry.x / head_speed
		})
		state.seen.append(j)
		state.left -= 1
		if state.left == 0:
			end_at = entry.x
			wall_axis = -1
			hit_stopped = true
			break
	state.p = p + dir * end_at
	var hit_wall := (wall_axis >= 0 and not hit_stopped)
	if hit_wall and state.bounces <= 0:
		state.left = 0
		hit_stopped = true
	return {"moved": end_at, "hit_wall": hit_wall, "wall_axis": wall_axis, "stopped": hit_stopped}

static func ray_rect(p: Vector2, dir: Vector2, rect: Rect2, max_d: float) -> Dictionary:
	var tmin := 0.0
	var tmax := max_d
	var hit_axis := -1
	for axis in 2:
		if absf(dir[axis]) < 0.00001:
			if p[axis] < rect.position[axis] or p[axis] > rect.end[axis]:
				return {"hit": false, "dist": max_d, "axis": -1}
		else:
			var inv := 1.0 / dir[axis]
			var t1 := (rect.position[axis] - p[axis]) * inv
			var t2 := (rect.end[axis] - p[axis]) * inv
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			if t1 > tmin:
				tmin = t1
				hit_axis = axis
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return {"hit": false, "dist": max_d, "axis": -1}
	if hit_axis < 0:
		return {"hit": false, "dist": max_d, "axis": -1}
	return {"hit": true, "dist": tmin, "axis": hit_axis}

static func seg_contact(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2, mode: String) -> Variant:
	var cross = Geometry2D.segment_intersects_segment(a0, a1, b0, b1)
	if cross != null:
		return cross
	if mode == "body" or mode == "touch":
		var threshold := 144.0 if mode == "body" else 81.0
		for pair in [[a1, b0, b1], [b1, a0, a1]]:
			var near := Geometry2D.get_closest_point_to_segment(pair[0], pair[1], pair[2])
			if near.distance_squared_to(pair[0]) <= threshold:
				return (pair[0] + near) * 0.5
	return null

static func interp_time(p0: Vector2, p1: Vector2, t0: float, t1: float, hit: Vector2) -> float:
	var total := p0.distance_to(p1)
	if total <= 0.0001:
		return t0
	return lerpf(t0, t1, clampf(p0.distance_to(hit) / total, 0.0, 1.0))

func truncate_branch(branch_id: int, path_idx: int, seg_idx: int, hit_p: Vector2, t_fuse: float) -> void:
	var rp: Dictionary = raw_paths[path_idx]
	var pts := PackedVector2Array()
	var tms := PackedFloat32Array()
	for k in range(seg_idx + 1):
		pts.append(rp.points[k])
		tms.append(rp.times[k])
	pts.append(hit_p)
	tms.append(t_fuse)
	rp.points = pts
	rp.times = tms
	rp.joint = true
	rp.fused = true
	rp.growing = false
	for k in range(path_idx + 1, raw_paths.size()):
		if raw_paths[k].branch_id == branch_id:
			raw_paths[k].dropped = true
	for k in range(contacts.size() - 1, -1, -1):
		if contacts[k].branch_id == branch_id and contacts[k].time > t_fuse + 0.0001:
			contacts.remove_at(k)

func resolve_fusion(budget: float) -> void:
	var rule: Dictionary = cur_plan.get("rule", {})
	if rule.is_empty():
		return
	var used_branches := {}
	var spawned := []
	var initial_count := raw_paths.size()
	for i in initial_count:
		var ra: Dictionary = raw_paths[i]
		if ra.dropped or ra.tone != "red" or used_branches.has(ra.branch_id):
			continue
		var best_t := INF
		var best := {}
		for j in initial_count:
			var rb: Dictionary = raw_paths[j]
			if rb.dropped or rb.tone != "blue" or used_branches.has(rb.branch_id):
				continue
			if not Fusion.compatible(ra, rb, rule.scope):
				continue
			for sa in range(ra.points.size() - 1):
				var a0: Vector2 = ra.points[sa]
				var a1: Vector2 = ra.points[sa + 1]
				for sb in range(rb.points.size() - 1):
					var b0: Vector2 = rb.points[sb]
					var b1: Vector2 = rb.points[sb + 1]
					var hit = seg_contact(a0, a1, b0, b1, rule.contact)
					if hit == null:
						continue
					var ta := interp_time(a0, a1, ra.times[sa], ra.times[sa + 1], hit)
					var tb := interp_time(b0, b1, rb.times[sb], rb.times[sb + 1], hit)
					var tf := maxf(ta, tb)
					if tf < best_t:
						best_t = tf
						best = {
							"ri": i, "bi": j, "sa": sa, "sb": sb, "p": hit, "t": tf,
							"da": (a1 - a0).normalized(), "db": (b1 - b0).normalized()
						}
		if best.is_empty():
			continue
		var ra_win: Dictionary = raw_paths[best.ri]
		var rb_win: Dictionary = raw_paths[best.bi]
		used_branches[ra_win.branch_id] = true
		used_branches[rb_win.branch_id] = true
		truncate_branch(ra_win.branch_id, best.ri, best.sa, best.p, best.t)
		truncate_branch(rb_win.branch_id, best.bi, best.sb, best.p, best.t)
		var heading: Vector2 = (best.da + best.db).normalized()
		if heading.is_zero_approx():
			heading = best.da
		var fused_scale: float = (ra_win.scale + rb_win.scale) * float(rule.gain)
		var fused_reach: float = float(cur_plan.get("base_reach", 300.0)) * float(rule.range_scale)
		var fused_speed: float = clampf(float(cur_plan.get("speed", 200.0)) * 1.2, 80.0, 600.0)
		spawned.append({
			"p": best.p, "dir": heading, "scale": fused_scale, "reach": fused_reach,
			"speed": fused_speed, "t": best.t, "depth": maxi(ra_win.depth, rb_win.depth) + 1
		})
	for sp in spawned:
		fused_events.append({"p": sp.p, "scale": sp.scale, "reach": sp.reach, "time": sp.t})
		if branches >= MAX_PATHS:
			continue
		branches += 1
		next_branch_id += 1
		var rem_time: float = INF if is_inf(budget) else maxf(0.0, budget - float(sp.t))
		var pstate := {
			"p": sp.p, "dir": sp.dir, "seen": [], "left": 999, "bounces": 6,
			"seek": false, "scale": sp.scale, "depth": sp.depth, "hue": 0.0,
			"tone": "purple", "star": cur_plan.get("star", false),
			"speed_mult": 1.0, "time_left": rem_time, "elapsed": sp.t,
			"branch_id": next_branch_id, "pair": 0,
			"root_key": "fused:%d" % next_branch_id, "seek_dir": Vector2.ZERO,
			"gun_id": cur_plan.get("model", -1), "module_id": cur_plan.get("module_id", "")
		}
		follow(pstate, [{"length": sp.reach, "chip": "", "speed": sp.speed}], 0)
