extends RefCounted

# 完整光学推进求解器：
# - 一次计算只读当前目标快照，按真实推进时间与各段弹速逐段展开；
# - 标记每个生效模块节点（split/turn/speed_up/speed_down/heavy/seek/wait/reflect/fused）供渲染与电路联动；
# - 多分支索敌自动分靶（sibling branches prefer distinct unobstructed targets）+ 连续角速度扫射；
# - 红蓝融合后的紫光束完整继承下游剩余芯片，形成全链路模块联动。
const Pattern = preload("res://scripts/pattern.gd")
const Fusion = preload("res://scripts/fusion.gd")
const Circuit = preload("res://scripts/circuit.gd")
const MAX_PATHS := 24
const MAX_SPLIT_DEPTH := 2
const MAX_SEGMENTS := 640
const TURN_RATE := 0.015
const SEEK_STEP := 14.0
const SEEK_SWEEP_RATE := 10.5
const SEEK_SPEED_MULT := 1.45
const HEAD_SCALE := 1.25
const SPLIT_SPEED_MULT := 1.3
const MAX_SPEED_MULT := 2.4

var paths := []
var contacts := []
var tips := []
var fused_events := []
var reflections := []
var pull_links := []
var stage_reached := 0
var targets: Array
var hp: Array
var priority_count := 0
var field: Rect2
var obstacles: Array = []
var mirrors: Array = []
var branches := 0
var max_paths := MAX_PATHS
var segments_used := 0
var condensed_splits := 0
var cur_plan: Dictionary
var next_branch_id := 0
var raw_paths := []
var seek_headings := {}
var active_seek_keys := {}
var claimed_targets := {}
var step_dt := 1.0 / 60.0
var is_full := false
var seg_moved := 0.0
var seg_hit_wall := false
var seg_wall_axis := -1
var seg_hit_mirror := false
var seg_mirror_normal := Vector2.UP
var seg_stopped := false

func reset() -> void:
	paths.clear()
	raw_paths.clear()
	contacts.clear()
	tips.clear()
	fused_events.clear()
	reflections.clear()
	pull_links.clear()
	seek_headings.clear()
	active_seek_keys.clear()
	claimed_targets.clear()
	stage_reached = 0
	branches = 0
	segments_used = 0
	condensed_splits = 0

static func chip_visual_kind(chip: Variant) -> String:
	if chip is Dictionary:
		match chip.op:
			"split": return "split"
			"turn": return "turn"
			"speed": return "speed_up" if float(chip.factor) >= 1.0 else "speed_down"
			"wait": return "wait"
			"heavy": return "heavy"
			"seek": return "seek"
		return ""
	match chip:
		"分裂", "分裂Ⅱ": return "split"
		"偏折": return "turn"
		"加速", "加速Ⅱ": return "speed_up"
		"减速": return "speed_down"
		"重弹": return "heavy"
		"索敌", "索敌Ⅱ": return "seek"
	return ""

func trace(plan: Dictionary, origin: Vector2, aim: Vector2, beam_time: float, positions: Array, health: Array, area: Rect2, full := false, dt := 1.0 / 60.0, blocks: Array = [], mirror_list: Array = [], prio_n := 0) -> void:
	targets = positions
	hp = health
	priority_count = maxi(0, prio_n)
	field = area
	obstacles = blocks
	mirrors = mirror_list
	cur_plan = plan
	step_dt = dt
	is_full = full
	paths.clear()
	raw_paths.clear()
	contacts.clear()
	tips.clear()
	fused_events.clear()
	reflections.clear()
	pull_links.clear()
	active_seek_keys.clear()
	claimed_targets.clear()
	stage_reached = 0
	next_branch_id = 0
	branches = 0
	segments_used = 0
	condensed_splits = 0
	if not full and beam_time <= 0.000001:
		seek_headings.clear()
		return
	var budget := INF if full else beam_time
	var stages: Array = plan.stages
	if stages.is_empty():
		return
	var base_tone: String = plan.get("tone", "")
	var is_dual := (base_tone == "dual")
	var is_focused := bool(plan.get("focused", false))
	var dual_spread := 11.0 if (is_dual and is_focused) else 20.0
	var pair_seq := 0
	var root_idx := 0
	var seek_level: int = int(plan.get("seek", 0))
	var has_fusion_rule: bool = not plan.get("rule", {}).is_empty()
	var rico_lv: int = int(plan.get("ricochet", 0))
	var meet_dist := 24.0
	# 收束直融模式：红蓝前束只走极短的 24px 枪口汇聚 V 束，绝不在融合前提前触发分裂/偏折导致红蓝残支泄漏；
	# 合成紫光束后再由紫光束完整执行全部弹道芯片（分裂/加速/重弹/索敌）！
	# 未装收束模式：平行红蓝光自动延长触壁射程，借墙/掩体/折射镜反弹合成更强力的反弹超强紫光！
	var dual_stages: Array = stages
	if is_dual and has_fusion_rule:
		if is_focused:
			var base_spd := float(plan.get("speed", 240.0))
			dual_stages = [{"length": 44.0, "chip": "", "speed": base_spd}]
		else:
			dual_stages = []
			var acc_l := 0.0
			for st_i in stages.size():
				var st_d: Dictionary = stages[st_i].duplicate()
				if st_i == stages.size() - 1 and (st_d.chip is String and st_d.chip == ""):
					st_d.length = maxf(float(st_d.length), 540.0 - acc_l)
				acc_l += float(st_d.length)
				dual_stages.append(st_d)
	for ray in plan.rays:
		root_idx += 1
		var base_origin: Vector2 = origin + aim.orthogonal() * ray.y
		var base_dir: Vector2 = aim.rotated(ray.x)
		if is_dual:
			pair_seq += 1
			var meet_p: Vector2 = base_origin + base_dir * meet_dist
			for side in [-1, 1]:
				if branches >= max_paths:
					break
				var start_p: Vector2 = base_origin + base_dir.orthogonal() * (side * dual_spread)
				start_p = start_p.clamp(field.position + Vector2.ONE * 2.0, field.end - Vector2.ONE * 2.0)
				if not obstacles.is_empty():
					for _pull in 4:
						var in_ob := false
						for ob in obstacles:
							if Rect2(ob).has_point(start_p):
								in_ob = true
								break
						if not in_ob:
							break
						start_p = start_p.lerp(base_origin, 0.5)
				# 默认射出「平行红蓝光」；仅装配「收束」时出膛向心汇聚直接合成紫光
				var dir: Vector2 = base_dir
				if is_focused:
					dir = (meet_p - start_p).normalized()
					if dir.is_zero_approx():
						dir = base_dir
				branches += 1
				next_branch_id += 1
				var state := {
					"p": start_p, "dir": dir, "seen": [], "left": 999, "bounces": 4 + rico_lv,
					"bounced": 0, "super_fused": false,
					# 融合前的红蓝双光束不启用索敌，保持精准弹墙/收束可控性；合成紫光束后再激活索敌！
					"seek": seek_level > 0 and not has_fusion_rule, "seek_level": seek_level,
					"scale": 1.0, "depth": 0, "hue": float(side),
					"tone": "red" if side < 0 else "blue", "star": plan.get("star", false),
					"speed_mult": 2.15 if (has_fusion_rule and not is_focused) else 1.0, "time_left": budget, "elapsed": 0.0,
					"branch_id": next_branch_id, "parent_branch": 0, "pair": pair_seq,
					"root_key": "r%d:%d" % [root_idx, side], "seek_dir": Vector2.ZERO, "bounce_grace": 0.0,
					"lock_idx": -1, "lock_seen": -1,
					"gun_id": plan.get("model", -1), "module_id": plan.get("module_id", "")
				}
				follow(state, dual_stages, 0)
		else:
			if branches >= max_paths:
				break
			var toned := (base_tone != "")
			branches += 1
			next_branch_id += 1
			var state := {
				"p": base_origin, "dir": base_dir, "seen": [],
				"left": 999 if toned else 1 + int(plan.get("pierce", 0)),
				"bounces": (4 + rico_lv) if toned else rico_lv,
				"bounced": 0, "super_fused": false,
				"seek": seek_level > 0, "seek_level": seek_level, "scale": 1.0, "depth": 0, "hue": 0.0,
				"tone": base_tone, "star": plan.get("star", false),
				"speed_mult": 1.0, "time_left": budget, "elapsed": 0.0,
				"branch_id": next_branch_id, "parent_branch": 0, "pair": 0,
				"root_key": "r%d" % root_idx, "seek_dir": Vector2.ZERO, "bounce_grace": 0.0,
				"lock_idx": -1, "lock_seen": -1,
				"gun_id": plan.get("model", -1), "module_id": plan.get("module_id", "")
			}
			follow(state, stages, 0)
	if not plan.get("rule", {}).is_empty():
		resolve_fusion(budget, stages)
	for k in seek_headings.keys():
		if not active_seek_keys.has(k):
			seek_headings.erase(k)
	for rp in raw_paths:
		if not rp.get("dropped", false):
			paths.append({
				"points": rp.points, "scale": rp.scale, "joint": rp.joint,
				"split": rp.split, "fused": rp.fused, "super_fused": bool(rp.get("super_fused", false)),
				"node_kind": rp.node_kind, "node_dir": rp.node_dir, "depth": rp.depth,
				"hue": rp.hue, "tone": rp.tone, "star": rp.star, "growing": rp.growing
			})

func push_path(line: PackedVector2Array, times: PackedFloat32Array, seg_bounced: PackedByteArray, state: Dictionary, scale: float, joint: bool, split: bool, growing: bool, node_kind := "", stage_idx := 0) -> void:
	var bbox := Rect2(line[0], Vector2.ZERO)
	for pt_v in line:
		bbox = bbox.expand(pt_v)
	raw_paths.append({
		"points": line, "times": times, "seg_bounced": seg_bounced, "bbox": bbox, "scale": scale, "joint": joint,
		"split": split, "fused": false, "super_fused": bool(state.get("super_fused", false)),
		"node_kind": node_kind, "node_dir": state.dir,
		"depth": state.depth, "hue": state.hue, "tone": state.tone, "star": state.star,
		"growing": growing, "branch_id": state.branch_id, "parent_branch": int(state.get("parent_branch", 0)),
		"pair": state.pair,
		"gun_id": state.gun_id, "module_id": state.module_id, "stage_idx": stage_idx, "dropped": false
	})

func follow(state: Dictionary, stages: Array, index: int) -> void:
	var line := PackedVector2Array([state.p])
	var times := PackedFloat32Array([state.elapsed])
	var seg_bounced := PackedByteArray()
	var scale: float = state.scale
	var growing := false
	var cur_stage_idx := index
	for i in range(index, stages.size()):
		cur_stage_idx = i
		var stage: Dictionary = stages[i]
		var distance: float = stage.length
		var seg_speed: float = float(stage.get("speed", cur_plan.get("speed", 200.0)))
		# 索敌光头沿用固定推进倍率，入圈、脱锁只改变曲率，不改变充能时序。
		var seek_boost: float = SEEK_SPEED_MULT if state.seek else 1.0
		var max_sm: float = 5.2 if state.tone == "purple" else MAX_SPEED_MULT
		var head_speed: float = maxf(20.0, seg_speed * HEAD_SCALE * minf(state.speed_mult * seek_boost, max_sm))
		var reached_end := true
		while distance > 0.0001:
			if segments_used >= MAX_SEGMENTS:
				reached_end = false
				break
			if not is_inf(state.time_left) and state.time_left <= 0.000001:
				reached_end = false
				growing = true
				break
			var budget_dist: float = distance if is_inf(state.time_left) else float(state.time_left) * head_speed
			var allowed: float = minf(distance, budget_dist)
			var step: float = minf(SEEK_STEP, allowed) if state.seek else allowed
			if step <= 0.00001:
				reached_end = false
				growing = true
				break
			segments_used += 1
			if state.seek and float(state.bounce_grace) <= 0.0:
				bend(state, step)
			segment(state, step, head_speed)
			var moved: float = seg_moved
			if float(state.bounce_grace) > 0.0:
				state.bounce_grace = maxf(0.0, float(state.bounce_grace) - moved)
			var dt_used := moved / head_speed
			if not is_inf(state.time_left):
				state.time_left = maxf(0.0, state.time_left - dt_used)
			state.elapsed += dt_used
			line.append(state.p)
			times.append(state.elapsed)
			seg_bounced.append(int(state.get("bounced", 0)))
			distance -= moved
			if seg_hit_mirror and int(state.get("mirror_left", 2)) > 0:
				state["mirror_left"] = int(state.get("mirror_left", 2)) - 1
				state["bounced"] = 1
				state.scale = float(state.scale) * 1.15
				scale = state.scale
				reflections.append({"p": state.p, "tone": state.tone if state.tone != "" else "cyan", "branch_id": state.branch_id, "time": state.elapsed})
				var mn: Vector2 = seg_mirror_normal
				if state.dir.dot(mn) > 0.0:
					mn = -mn
				state.dir = state.dir.bounce(mn).normalized()
				state.seek_dir = state.dir
				state.bounce_grace = 24.0
				state.p += state.dir * 2.0
				continue
			if seg_hit_wall and state.bounces > 0:
				state.bounces -= 1
				state["bounced"] = 1
				if state.tone == "":
					state.scale = float(state.scale) * 1.15
					scale = state.scale
				reflections.append({"p": state.p, "tone": state.tone if state.tone != "" else "cyan", "branch_id": state.branch_id, "time": state.elapsed})
				var axis: int = seg_wall_axis
				state.dir[axis] *= -1.0
				state.seek_dir = state.dir
				state.bounce_grace = 28.0
				state.p = state.p + state.dir * 1.4
				state.p[axis] += signf(state.dir[axis]) * 1.0
				state.p = state.p.clamp(field.position + Vector2.ONE * 0.5, field.end - Vector2.ONE * 0.5)
				continue
			if seg_stopped:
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
			var nkind := chip_visual_kind(stage.chip)
			var is_split := (nkind == "split")
			push_path(line, times, seg_bounced, state, scale, true, is_split, false, nkind, i)
			line = PackedVector2Array([state.p])
			times = PackedFloat32Array([state.elapsed])
			seg_bounced = PackedByteArray()
		var chip: Variant = stage.chip
		if chip is Dictionary and chip.op == "seek":
			chip = "索敌Ⅱ"
		if chip is Dictionary:
			var op: Dictionary = chip
			if op.op == "turn":
				state.dir = state.dir.rotated(deg_to_rad(op.degrees))
			elif op.op == "split":
				var cnt: int = int(op.count)
				state.scale *= op.ratio
				if int(state.depth) >= MAX_SPLIT_DEPTH or branches >= max_paths:
					# 原地过载合束：免除递归与路径切分，直接浓缩能量并增粗主束
					condensed_splits += maxi(0, cnt - 1)
					state.scale = float(state.scale) * float(cnt) * Circuit.condense_bonus(state, cur_plan.get("stack_counts", {}))
					scale = state.scale
					continue
				fork(state, stages, i, Pattern.offsets(cnt, op.angle))
				return
			scale = state.scale
			continue
		match chip:
			"索敌", "索敌Ⅱ":
				state.seek = true
				state.seek_level = maxi(int(state.seek_level), 2 if chip == "索敌Ⅱ" else 1)
				state.seek_dir = Vector2.ZERO
			"偏折":
				# 索敌逻辑优先级高于偏折：当光束（含融合前红蓝束）具备索敌且场上有有效目标时，不被偏折打偏
				if not ((state.seek or int(cur_plan.get("seek", 0)) > 0) and _has_valid_target(state)):
					state.dir = state.dir.rotated(deg_to_rad(20))
			"重弹": state.scale *= 1.20
			"分裂", "分裂Ⅱ":
				state.scale *= (7.0 if chip == "分裂Ⅱ" else 6.0) / 15.0
				if int(state.depth) >= MAX_SPLIT_DEPTH or branches >= max_paths:
					condensed_splits += 2
					state.scale = float(state.scale) * 3.0 * Circuit.condense_bonus(state, cur_plan.get("stack_counts", {}))
					scale = state.scale
					continue
				fork(state, stages, i, [0.0, -0.25, 0.25])
				return
		scale = state.scale
	if line.size() > 1:
		push_path(line, times, seg_bounced, state, scale, false, false, growing, "", cur_stage_idx)
	if not growing or state.left <= 0:
		tips.append({"p": state.p, "scale": scale, "complete": not growing, "branch_id": state.branch_id})

func fork(state: Dictionary, stages: Array, i: int, angles: Array) -> void:
	# 性能与玩法双控：超过分叉深度上限或场地分支预算时，触发「过载合束」——
	# 不再生成卡顿的多余细光束，而是把被截断分支的能量浓缩叠加回现有分支！
	if int(state.lock_idx) >= 0 and claimed_targets.has(state.lock_idx):
		claimed_targets[state.lock_idx] = maxi(0, int(claimed_targets[state.lock_idx]) - 1)
	var ordered := angles.duplicate()
	ordered.sort_custom(func(a, b): return absf(a) < absf(b))
	var direction: Vector2 = state.dir
	var base_mult: float = state.speed_mult
	var base_depth: int = state.depth
	var want_extra: int = ordered.size() - 1
	var extra_allowed: int = 0 if base_depth >= MAX_SPLIT_DEPTH else mini(want_extra, maxi(0, max_paths - branches))
	var skipped: int = want_extra - extra_allowed
	var condense_mult := 1.0
	if skipped > 0:
		condensed_splits += skipped
		condense_mult = float(ordered.size()) / float(1 + extra_allowed)
		condense_mult *= Circuit.condense_bonus(state, cur_plan.get("stack_counts", {}))
	branches += extra_allowed
	var total := 1 + extra_allowed
	for k in total:
		var ang: float = ordered[k]
		var child: Dictionary = state.duplicate(false)
		child.seen = state.seen.duplicate()
		child.depth = base_depth if (skipped > 0 and extra_allowed == 0) else base_depth + 1
		child.scale = float(child.scale) * condense_mult
		child.hue = signf(ang)
		child.dir = direction.rotated(ang)
		child.root_key = "%s/%d:%d" % [state.root_key, i, k]
		child.seek_dir = Vector2.ZERO
		child.lock_idx = -1
		child.lock_seen = -1
		if absf(ang) >= 0.001:
			child.speed_mult = minf(base_mult * SPLIT_SPEED_MULT, MAX_SPEED_MULT)
		if k > 0:
			next_branch_id += 1
			child.parent_branch = state.branch_id
			child.branch_id = next_branch_id
			child["pull_recorded"] = false
		follow(child, stages, i + 1)

func has_line_of_sight(from_p: Vector2, to_p: Vector2) -> bool:
	if obstacles.is_empty():
		return true
	var delta := to_p - from_p
	var dist := delta.length()
	if dist <= 1.0:
		return true
	var inv_d := 1.0 / dist
	var dx := delta.x * inv_d
	var dy := delta.y * inv_d
	var minx := minf(from_p.x, to_p.x)
	var maxx := maxf(from_p.x, to_p.x)
	var miny := minf(from_p.y, to_p.y)
	var maxy := maxf(from_p.y, to_p.y)
	for block in obstacles:
		var rect: Rect2 = block
		if maxx < rect.position.x or minx > rect.end.x or maxy < rect.position.y or miny > rect.end.y:
			continue
		if ray_rect_dist(from_p.x, from_p.y, dx, dy, rect, dist) >= 0.0:
			return false
	return true

func _has_valid_target(state: Dictionary) -> bool:
	for i in targets.size():
		if float(hp[i]) > 0.0 and not (i in state.seen):
			return true
	return false

# 智能绕柱避障导向：当目标藏在障碍物柱后时，自动寻找最近的安全柱角绕行航点，令索敌光束优雅绕柱击敌！
func _steer_dir(from_p: Vector2, to_p: Vector2) -> Vector2:
	var direct := to_p - from_p
	var dist := direct.length()
	if dist <= 1.0:
		return Vector2.RIGHT
	var dir_n := direct / dist
	if obstacles.is_empty():
		return dir_n
	var hit_rect := Rect2()
	var best_t := dist
	var found := false
	for block in obstacles:
		var rect: Rect2 = block
		var t_hit := ray_rect_dist(from_p.x, from_p.y, dir_n.x, dir_n.y, rect, best_t)
		if t_hit >= 0.0 and t_hit < best_t:
			best_t = t_hit
			hit_rect = rect
			found = true
	if not found:
		return dir_n
	var pad := hit_rect.grow(20.0)
	var corners := [
		Vector2(pad.position.x, pad.position.y),
		Vector2(pad.end.x, pad.position.y),
		Vector2(pad.position.x, pad.end.y),
		Vector2(pad.end.x, pad.end.y)
	]
	var best_wp := Vector2.ZERO
	var best_cost := INF
	for c_pt in corners:
		var wp: Vector2 = Vector2(c_pt).clamp(field.position + Vector2.ONE * 8.0, field.end - Vector2.ONE * 8.0)
		if from_p.distance_to(wp) < 8.0:
			continue
		if not has_line_of_sight(from_p, wp):
			continue
		var cost := from_p.distance_to(wp) + wp.distance_to(to_p)
		if not has_line_of_sight(wp, to_p):
			cost += 120.0
		if cost < best_cost:
			best_cost = cost
			best_wp = wp
	if best_cost < INF:
		return from_p.direction_to(best_wp)
	return dir_n

# 升级版激光智能索敌：
# 1. 多分支自动分靶 + 视线优先，避免多光束扎堆打同一残血目标；
# 2. 保留帧间高速平滑扫射（绝不瞬移），同时每段实时跟踪目标当前方位（修复旧版陈旧 seek_dir 擦肩脱靶 Bug）；
# 3. 障碍物智能绕柱航点 + 近距自适应收口曲率（彻底消除贴脸绕圈打不中）。
func bend(state: Dictionary, step: float) -> void:
	var seek_lv: int = maxi(1, int(state.get("seek_level", 2)))
	var seek_range: float = Circuit.seek_range(seek_lv)
	var limit_sq: float = seek_range * seek_range
	var origin: Vector2 = state.p
	var best_idx: int = int(state.lock_idx)
	var relock: bool = seek_lv >= 3 and int(state.lock_seen) >= 0 and int(state.lock_seen) != state.seen.size()
	var need_pick: bool = (best_idx < 0 or best_idx >= targets.size() or float(hp[best_idx]) <= 0.0
		or best_idx in state.seen or int(state.lock_seen) != state.seen.size()
		or origin.distance_squared_to(targets[best_idx]) > limit_sq)
	if need_pick:
		if best_idx >= 0:
			# 脱离感知圈时释放分靶占用，后续分支仍可锁定它。
			claimed_targets[best_idx] = maxi(0, int(claimed_targets.get(best_idx, 0)) - 1)
			state.seek_dir = Vector2.ZERO
		best_idx = -1
		var best_score := INF
		var is_multi := (branches > 1)
		for i in targets.size():
			if hp[i] <= 0 or i in state.seen:
				continue
			var delta: Vector2 = targets[i] - origin
			var dist_sq: float = delta.length_squared()
			if dist_sq > limit_sq:
				continue
			var score: float = sqrt(dist_sq)
			if i < priority_count:
				# 场上战术道具（充能球/电容柱、过载晶簇）优先被索敌锁定，更快触发充能与范围引爆
				score -= 900.0
			if not has_line_of_sight(state.p, targets[i]):
				score += 240.0
			if is_multi:
				var claims: int = int(claimed_targets.get(i, 0))
				score += float(claims) * 260.0
				var ang_pen: float = absf(state.dir.angle_to(delta.normalized()))
				score += ang_pen * 85.0
			if score < best_score:
				best_score = score
				best_idx = i
		state.lock_idx = best_idx
		state.lock_seen = state.seen.size()
		if best_idx < 0:
			return
		claimed_targets[best_idx] = int(claimed_targets.get(best_idx, 0)) + 1
	var tgt_p: Vector2 = targets[best_idx]
	var prox: float = Circuit.seek_proximity(origin.distance_to(tgt_p), seek_range)
	if not bool(state.get("pull_recorded", false)):
		# 中央分支沿用父分支 ID，穿透换靶时也只记录首次入圈的位置。
		pull_links.append({"from": origin, "to": tgt_p, "strength": prox, "tone": state.tone,
			"branch_id": state.branch_id, "seek_level": seek_lv})
		state["pull_recorded"] = true
	var desired: Vector2 = _steer_dir(state.p, tgt_p)
	var key := "%s:%d" % [state.root_key, state.seen.size()]
	var swept: Vector2 = state.seek_dir
	var sweep_off: float = float(state.get("seek_sweep_off", 0.0))
	# 磁暴锁链只在穿透换靶时跳过帧间扫射，仍沿逐段曲率绕障。
	if relock:
		seek_headings.erase(key)
		active_seek_keys.erase(key)
	if not active_seek_keys.has(key):
		active_seek_keys[key] = true
		if is_full or relock:
			swept = desired
			sweep_off = 0.0
		else:
			var prev: Vector2 = seek_headings.get(key, state.dir)
			var diff := prev.angle_to(desired)
			var max_turn := SEEK_SWEEP_RATE * step_dt
			swept = prev.rotated(clampf(diff, -max_turn, max_turn))
			seek_headings[key] = swept
			sweep_off = desired.angle_to(swept)
		state.seek_dir = swept
		state["seek_sweep_off"] = sweep_off
	elif swept.is_zero_approx():
		swept = seek_headings.get(key, desired)
		state.seek_dir = swept
		sweep_off = desired.angle_to(swept)
		state["seek_sweep_off"] = sweep_off
	# 切靶摆动期间沿 swept 匀速扫射（绝不一帧瞬移）；一旦扫射到位（|sweep_off| < 0.14）即每段实时跟踪最新 desired + 绕柱 + 近距自适应收口！
	var locked_in := (is_full or absf(sweep_off) < 0.14)
	var goal_dir: Vector2 = desired if locked_in else swept
	var eff_curve: float = (lerpf(0.042, 0.215, pow(prox, 1.15)) if seek_lv >= 3
		else lerpf(0.032, 0.175, pow(prox, 1.20)) if seek_lv == 2
		else lerpf(0.024, 0.135, pow(prox, 1.25)))
	var angle: float = state.dir.angle_to(goal_dir)
	state.dir = state.dir.rotated(clampf(angle, -step * eff_curve, step * eff_curve))

# 零分配热路径：射线求交场地边框、障碍物与圆形靶（避免每段反复分配 Dictionary/Array）。
func segment(state: Dictionary, distance: float, head_speed: float) -> void:
	var p: Vector2 = state.p
	var dir: Vector2 = state.dir
	var px: float = p.x
	var py: float = p.y
	var dx: float = dir.x
	var dy: float = dir.y
	var end_at := distance
	var wall_axis := -1
	var hit_mirror := false
	var hit_mirror_n := Vector2.UP
	if absf(dx) > 0.00001:
		var edge_x: float = field.end.x if dx > 0.0 else field.position.x
		var dw_x := maxf(0.0, (edge_x - px) / dx)
		if dw_x < end_at:
			end_at = dw_x
			wall_axis = 0
	if absf(dy) > 0.00001:
		var edge_y: float = field.end.y if dy > 0.0 else field.position.y
		var dw_y := maxf(0.0, (edge_y - py) / dy)
		if dw_y < end_at:
			end_at = dw_y
			wall_axis = 1
	if not obstacles.is_empty():
		var ex := px + dx * end_at
		var ey := py + dy * end_at
		var minx := minf(px, ex)
		var maxx := maxf(px, ex)
		var miny := minf(py, ey)
		var maxy := maxf(py, ey)
		for block in obstacles:
			var rect: Rect2 = block
			if maxx < rect.position.x or minx > rect.end.x or maxy < rect.position.y or miny > rect.end.y:
				continue
			var tmin := 0.0
			var tmax := end_at
			var hit_axis := -1
			var miss := false
			if absf(dx) < 0.00001:
				if px < rect.position.x or px > rect.end.x:
					miss = true
			else:
				var invx := 1.0 / dx
				var t1 := (rect.position.x - px) * invx
				var t2 := (rect.end.x - px) * invx
				if t1 > t2:
					var tmp := t1; t1 = t2; t2 = tmp
				if t1 > tmin:
					tmin = t1; hit_axis = 0
				tmax = minf(tmax, t2)
				if tmin > tmax:
					miss = true
			if not miss:
				if absf(dy) < 0.00001:
					if py < rect.position.y or py > rect.end.y:
						miss = true
				else:
					var invy := 1.0 / dy
					var ty1 := (rect.position.y - py) * invy
					var ty2 := (rect.end.y - py) * invy
					if ty1 > ty2:
						var tmp2 := ty1; ty1 = ty2; ty2 = tmp2
					if ty1 > tmin:
						tmin = ty1; hit_axis = 1
					tmax = minf(tmax, ty2)
					if tmin > tmax:
						miss = true
			if not miss and hit_axis >= 0 and tmin < end_at:
				end_at = tmin
				wall_axis = hit_axis
	if not mirrors.is_empty():
		for m in mirrors:
			var ma: Vector2 = m.a
			var mb: Vector2 = m.b
			var sx: float = mb.x - ma.x
			var sy: float = mb.y - ma.y
			var denom: float = dx * sy - dy * sx
			if absf(denom) < 0.00001:
				continue
			var qpx: float = ma.x - px
			var qpy: float = ma.y - py
			var t_m: float = (qpx * sy - qpy * sx) / denom
			var u_m: float = (qpx * dy - qpy * dx) / denom
			if t_m > 1.2 and t_m < end_at and u_m >= 0.0 and u_m <= 1.0:
				end_at = t_m
				wall_axis = -1
				hit_mirror = true
				hit_mirror_n = Vector2(m.n)
	var hit_count := 0
	var first_at := 0.0
	var first_j := -1
	var entries: Array = []
	var t_count: int = targets.size()
	var seen_arr: Array = state.seen
	for j in t_count:
		if float(hp[j]) <= 0.0 or j in seen_arr:
			continue
		var tp: Vector2 = targets[j]
		var rx := tp.x - px
		var ry := tp.y - py
		var along := rx * dx + ry * dy
		if along < -24.0 or along > end_at + 24.0:
			continue
		var disc := 576.0 - (rx * rx + ry * ry) + along * along
		if disc < 0.0:
			continue
		var sd := sqrt(disc)
		if along + sd < 0.0:
			continue
		var at := maxf(0.0, along - sd)
		if at <= end_at:
			if hit_count == 0:
				first_at = at
				first_j = j
			elif hit_count == 1:
				entries = [Vector2(first_at, first_j), Vector2(at, j)]
			else:
				entries.append(Vector2(at, j))
			hit_count += 1
	var hit_stopped := false
	var inv_spd := 1.0 / maxf(20.0, head_speed)
	# 只给当前发生牵引的光段加成，未起弯的红蓝前束及反弹缓冲段不享受锁定增伤。
	var hit_scale: float = float(state.scale)
	if hit_count > 0 and state.seek and int(state.lock_idx) >= 0 and float(state.bounce_grace) <= 0.0:
		hit_scale *= Circuit.seek_damage_mult(int(cur_plan.get("seek", 0)))
	if hit_count == 1:
		var pt := Vector2(px + dx * first_at, py + dy * first_at)
		contacts.append({
			"target": first_j, "point": pt, "dir": dir, "scale": hit_scale,
			"branch_id": state.branch_id, "time": state.elapsed + first_at * inv_spd
		})
		seen_arr.append(first_j)
		state.lock_idx = -1
		state.seek_dir = Vector2.ZERO
		state.left -= 1
		if state.left == 0:
			end_at = first_at
			wall_axis = -1
			hit_stopped = true
	elif hit_count > 1:
		entries.sort()
		for entry in entries:
			var j := int(entry.y)
			var ex_at: float = entry.x
			var pt := Vector2(px + dx * ex_at, py + dy * ex_at)
			contacts.append({
				"target": j, "point": pt, "dir": dir, "scale": hit_scale,
				"branch_id": state.branch_id, "time": state.elapsed + ex_at * inv_spd
			})
			seen_arr.append(j)
			state.lock_idx = -1
			state.seek_dir = Vector2.ZERO
			state.left -= 1
			if state.left == 0:
				end_at = ex_at
				wall_axis = -1
				hit_stopped = true
				break
	state.p = Vector2(px + dx * end_at, py + dy * end_at)
	if hit_stopped:
		hit_mirror = false
	var hit_wall := (wall_axis >= 0 and not hit_stopped and not hit_mirror)
	if hit_wall and state.bounces <= 0:
		state.left = 0
		hit_stopped = true
	if hit_mirror and int(state.get("mirror_left", 2)) <= 0:
		hit_mirror = false
		state.left = 0
		hit_stopped = true
	seg_moved = end_at
	seg_hit_wall = hit_wall
	seg_wall_axis = wall_axis
	seg_hit_mirror = hit_mirror
	seg_mirror_normal = hit_mirror_n
	seg_stopped = hit_stopped

static func ray_rect_dist(px: float, py: float, dx: float, dy: float, rect: Rect2, max_d: float) -> float:
	var tmin := 0.0
	var tmax := max_d
	var hit_axis := -1
	if absf(dx) < 0.00001:
		if px < rect.position.x or px > rect.end.x:
			return -1.0
	else:
		var invx := 1.0 / dx
		var t1 := (rect.position.x - px) * invx
		var t2 := (rect.end.x - px) * invx
		if t1 > t2:
			var tmp := t1; t1 = t2; t2 = tmp
		if t1 > tmin:
			tmin = t1; hit_axis = 0
		tmax = minf(tmax, t2)
		if tmin > tmax:
			return -1.0
	if absf(dy) < 0.00001:
		if py < rect.position.y or py > rect.end.y:
			return -1.0
	else:
		var invy := 1.0 / dy
		var ty1 := (rect.position.y - py) * invy
		var ty2 := (rect.end.y - py) * invy
		if ty1 > ty2:
			var tmp2 := ty1; ty1 = ty2; ty2 = tmp2
		if ty1 > tmin:
			tmin = ty1; hit_axis = 1
		tmax = minf(tmax, ty2)
		if tmin > tmax:
			return -1.0
	return tmin if hit_axis >= 0 else -1.0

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

func truncate_branch(branch_id: int, path_idx: int, seg_idx: int, hit_p: Vector2, t_fuse: float, is_super := false) -> int:
	var rp: Dictionary = raw_paths[path_idx]
	var pts := PackedVector2Array()
	var tms := PackedFloat32Array()
	var sbs := PackedByteArray()
	for k in range(seg_idx + 1):
		pts.append(rp.points[k])
		tms.append(rp.times[k])
		if k < rp.seg_bounced.size():
			sbs.append(rp.seg_bounced[k])
	pts.append(hit_p)
	tms.append(t_fuse)
	rp.points = pts
	rp.times = tms
	rp.seg_bounced = sbs
	rp.joint = true
	rp.fused = true
	rp.super_fused = is_super
	rp.node_kind = "fused"
	rp.growing = false
	# follow() 为严格深度优先：path_idx 之后由 dead_ids 派生出的全部子分支必然发生在融合截断点之后，无条件精确级联裁剪！
	var dead_ids := {branch_id: true}
	var dropped_child_branches := 0
	for k in range(path_idx + 1, raw_paths.size()):
		var rk: Dictionary = raw_paths[k]
		if rk.dropped:
			continue
		var rbid: int = int(rk.branch_id)
		var rpid: int = int(rk.get("parent_branch", 0))
		if dead_ids.has(rbid):
			rk.dropped = true
		elif rpid > 0 and dead_ids.has(rpid):
			rk.dropped = true
			if not dead_ids.has(rbid):
				dead_ids[rbid] = true
				dropped_child_branches += 1
	for k in range(contacts.size() - 1, -1, -1):
		var cbid: int = int(contacts[k].branch_id)
		if dead_ids.has(cbid) and (cbid != branch_id or contacts[k].time > t_fuse + 0.0001):
			contacts.remove_at(k)
	for k in range(tips.size() - 1, -1, -1):
		if dead_ids.has(int(tips[k].get("branch_id", -1))):
			tips.remove_at(k)
	for k in range(pull_links.size() - 1, -1, -1):
		if dead_ids.has(int(pull_links[k].branch_id)):
			pull_links.remove_at(k)
	for k in range(reflections.size() - 1, -1, -1):
		var rfbid: int = int(reflections[k].get("branch_id", -1))
		if dead_ids.has(rfbid) and (rfbid != branch_id or float(reflections[k].get("time", 0.0)) > t_fuse + 0.0001):
			reflections.remove_at(k)
	return dropped_child_branches

func resolve_fusion(budget: float, stages: Array) -> void:
	var rule: Dictionary = cur_plan.get("rule", {})
	if rule.is_empty():
		return
	var red_idx: Array[int] = []
	var blue_idx: Array[int] = []
	var initial_count := raw_paths.size()
	for idx in initial_count:
		var rp: Dictionary = raw_paths[idx]
		if rp.dropped:
			continue
		if rp.tone == "red":
			red_idx.append(idx)
		elif rp.tone == "blue":
			blue_idx.append(idx)
	if red_idx.is_empty() or blue_idx.is_empty():
		return
	var used_branches := {}
	var spawned := []
	var pair_checks := 0
	var is_focused_plan := bool(cur_plan.get("focused", false))
	var rico_lv: int = int(cur_plan.get("ricochet", 0))
	var pad_seg := 14.0 if rule.contact in ["body", "touch"] else 2.0
	for i in red_idx:
		if pair_checks >= 2400:
			break
		var ra: Dictionary = raw_paths[i]
		if ra.dropped or used_branches.has(ra.branch_id):
			continue
		var ra_box: Rect2 = ra.bbox.grow(14.0)
		var best_t := INF
		var best := {}
		for j in blue_idx:
			var rb: Dictionary = raw_paths[j]
			if rb.dropped or used_branches.has(rb.branch_id):
				continue
			if not Fusion.compatible(ra, rb, rule.scope):
				continue
			if not ra_box.intersects(rb.bbox):
				continue
			for sa in range(ra.points.size() - 1):
				var a0: Vector2 = ra.points[sa]
				var a1: Vector2 = ra.points[sa + 1]
				var ax0 := minf(a0.x, a1.x) - pad_seg
				var ax1 := maxf(a0.x, a1.x) + pad_seg
				var ay0 := minf(a0.y, a1.y) - pad_seg
				var ay1 := maxf(a0.y, a1.y) + pad_seg
				var ra_bounced: bool = (sa < ra.seg_bounced.size() and int(ra.seg_bounced[sa]) > 0)
				for sb in range(rb.points.size() - 1):
					var rb_bounced: bool = (sb < rb.seg_bounced.size() and int(rb.seg_bounced[sb]) > 0)
					var bounced_fuse: bool = ra_bounced or rb_bounced
					# 合成门槛：未装「收束」时仅反弹（墙/掩体/折射镜）后的红蓝交叉才能合成超强紫光；装了「收束」可直接出膛合成！
					if not is_focused_plan and not bounced_fuse:
						continue
					var b0: Vector2 = rb.points[sb]
					var b1: Vector2 = rb.points[sb + 1]
					if maxf(b0.x, b1.x) < ax0 or minf(b0.x, b1.x) > ax1 or maxf(b0.y, b1.y) < ay0 or minf(b0.y, b1.y) > ay1:
						continue
					pair_checks += 1
					if pair_checks >= 2400:
						break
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
							"bank_fused": bounced_fuse,
							"da": (a1 - a0).normalized(), "db": (b1 - b0).normalized()
						}
		if best.is_empty():
			continue
		var ra_win: Dictionary = raw_paths[best.ri]
		var rb_win: Dictionary = raw_paths[best.bi]
		var is_super: bool = bool(best.bank_fused)
		used_branches[ra_win.branch_id] = true
		used_branches[rb_win.branch_id] = true
		var freed_children := truncate_branch(ra_win.branch_id, best.ri, best.sa, best.p, best.t, is_super) + truncate_branch(rb_win.branch_id, best.bi, best.sb, best.p, best.t, is_super)
		branches = maxi(0, branches - freed_children - 1)
		var heading: Vector2 = (best.da + best.db).normalized()
		if heading.is_zero_approx():
			heading = best.da
		# 反弹后合成的超强紫光获得 +35%（叠加反弹模块再 +15%/级）威力与 +20% 射程跃升！
		var bank_mult := (1.35 + 0.15 * float(rico_lv)) if is_super else 1.0
		var fused_scale: float = (ra_win.scale + rb_win.scale) * float(rule.gain) * bank_mult
		var fused_reach: float = float(cur_plan.get("base_reach", 300.0)) * float(rule.range_scale) * (1.20 if is_super else 1.0)
		var fused_speed: float = clampf(float(cur_plan.get("speed", 200.0)) * 1.2, 80.0, 600.0)
		var purple_sm: float = clampf(maxf(2.6, float(rule.range_scale) * 1.15), 2.6, 5.0)
		var resume_idx: int = 0 if (is_focused_plan and not is_super) else maxi(int(ra_win.stage_idx), int(rb_win.stage_idx))
		spawned.append({
			"p": best.p, "dir": heading, "scale": fused_scale, "reach": fused_reach,
			"speed": fused_speed, "speed_mult": purple_sm, "t": best.t, "super_fused": is_super,
			"depth": maxi(ra_win.depth, rb_win.depth), "pair": int(ra_win.pair),
			"resume_idx": resume_idx
		})
	var purple_spawned := 0
	for sp in spawned:
		fused_events.append({"p": sp.p, "scale": sp.scale, "reach": sp.reach, "time": sp.t, "super_fused": bool(sp.super_fused)})
		# 每次融合都用 1 条紫光束替换了 2 条红蓝前束，绝不因上游 branches 触顶而把紫光束吞掉！
		if purple_spawned >= max_paths:
			continue
		purple_spawned += 1
		branches = mini(max_paths, branches + 1)
		next_branch_id += 1
		var rem_time: float = INF if is_inf(budget) else maxf(0.0, budget - float(sp.t))
		# 融合紫光束完整继承电路板上剩余的下游形变芯片（分裂/索敌/偏折/变速等）！
		var fused_stages := []
		var consumed := 0.0
		for si in range(int(sp.resume_idx), stages.size()):
			var st: Dictionary = stages[si]
			if st.chip is String and st.chip == "":
				continue
			var seg_l := float(st.length)
			fused_stages.append({"length": seg_l, "chip": st.chip, "speed": clampf(float(st.get("speed", sp.speed)) * 1.2, 80.0, 600.0)})
			consumed += seg_l
		fused_stages.append({"length": maxf(60.0, float(sp.reach) - consumed), "chip": "", "speed": sp.speed})
		var pstate := {
			"p": sp.p, "dir": sp.dir, "seen": [], "left": 999, "bounces": 6 + rico_lv,
			"bounced": 1 if bool(sp.super_fused) else 0, "super_fused": bool(sp.super_fused),
			"seek": int(cur_plan.get("seek", 0)) > 0, "seek_level": int(cur_plan.get("seek", 0)),
			"scale": sp.scale, "depth": sp.depth, "hue": 0.0,
			"tone": "purple", "star": cur_plan.get("star", false),
			"speed_mult": float(sp.speed_mult), "time_left": rem_time, "elapsed": sp.t,
			"branch_id": next_branch_id, "parent_branch": 0, "pair": 0,
			"root_key": "fused:p%d:%d" % [int(sp.pair), purple_spawned], "seek_dir": Vector2.ZERO, "bounce_grace": 0.0,
			"lock_idx": -1, "lock_seen": -1,
			"gun_id": cur_plan.get("model", -1), "module_id": cur_plan.get("module_id", "")
		}
		follow(pstate, fused_stages, 0)
