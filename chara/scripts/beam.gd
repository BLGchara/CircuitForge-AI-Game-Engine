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
const SEEK_STEP := 14.0
const SEEK_SWEEP_RATE := 10.5
const SEEK_SPEED_MULT := 1.45
const HEAD_SCALE := 1.25
const SPLIT_SPEED_MULT := 1.3
const MAX_SPEED_MULT := 2.4
const SPLIT_ANGLES := [0.0, -0.25, 0.25]

var paths := []
var contacts := []
var tips := []
var fused_events := []
var reflections := []
var pull_links := []
var stage_reached := 0
var targets: PackedVector2Array
var hp: Array
var priority_count := 0
var field: Rect2
var obstacles: Array = []
var mirrors: Array = []
var branches := 0
var max_paths := MAX_PATHS
var branch_cap := MAX_PATHS
var seg_cap := MAX_SEGMENTS
var segments_used := 0
var condensed_splits := 0
var cur_plan: Dictionary
var plan_seek_lv: int
var plan_seek_dmg_mult: float
var plan_speed: float
var plan_stack_counts: Dictionary
var plan_visuals: Array = []
var has_obstacles: bool
var has_mirrors: bool
var target_count: int
var live_indices: Array[int] = []
var ray_targets: Array[int]
var shield_targets: Dictionary = {}
var flank_track: Dictionary = {}
var ray_pull_recorded: bool
var check_contacts: bool
var target_bounds: Rect2
var field_min: Vector2
var field_max: Vector2
var next_branch_id := 0
var raw_paths := []
# 仅复用收束后、进入紫光推进前的枪口几何。命中、分靶、扫射和紫光始终重新计算。
var _muzzle_key: Array = []
var _muzzle_paths: Array = []
var _muzzle_fusions: Array = []
var _intersection_key: Array = []
var _intersections: Array = []
var seek_headings := {}
var active_seek_keys := {}
var claimed_targets := {}
var step_dt := 1.0 / 60.0
var is_full := false
var hit_entries: Array[Vector2] = []
var seek_quantum := 0.0
var seg_hit_wall := false
var seg_wall_axis := -1
var seg_hit_mirror := false
var seg_mirror_normal := Vector2.UP

# follow 深度优先，分叉后父束不再推进。当前束的热字段仅在进入和离开分支时交换。
var ray_p: Vector2
var ray_dir: Vector2
var ray_left: int
var ray_bounces: int
var ray_mirrors: int
var ray_lock: int
var ray_lock_seen: int
var ray_seek_dir: Vector2
var ray_sweep_off: float
var ray_key_size: int
var ray_seek_key: String

func reset() -> void:
	paths.clear()
	raw_paths.clear()
	contacts.clear()
	tips.clear()
	fused_events.clear()
	reflections.clear()
	pull_links.clear()
	seek_headings.clear()
	_muzzle_key.clear()
	_muzzle_paths.clear()
	_muzzle_fusions.clear()
	_intersection_key.clear()
	_intersections.clear()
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
		"加速", "加速Ⅱ": return "speed_up"
		"减速": return "speed_down"
		"重弹": return "heavy"
		"索敌", "索敌Ⅱ": return "seek"
	return ""

func trace(plan: Dictionary, origin: Vector2, aim: Vector2, beam_time: float, positions: Array, health: Array, area: Rect2, full := false, dt := 1.0 / 60.0, blocks: Array = [], mirror_list: Array = [], prio_n := 0, target_shields: Dictionary = {}) -> void:
	# 摆动先于求交，实际命中、光路、遮挡和采样点保持一致。
	var motion: Dictionary = plan.get("motion", {})
	if not motion.is_empty():
		var amplitude := float(motion.amp) * (0.0005 if motion.style == "boomerang" else 0.001)
		aim = aim.rotated(amplitude * sin(beam_time * TAU * motion.freq))
	shield_targets = target_shields if int(plan.get("turn_level", 0)) > 0 else {}
	targets = PackedVector2Array(positions)
	hp = health
	priority_count = maxi(0, prio_n)
	field = area
	field_min = area.position
	field_max = area.end
	obstacles = blocks
	mirrors = mirror_list
	cur_plan = plan
	plan_seek_lv = int(plan.get("seek", 0))
	plan_seek_dmg_mult = Circuit.seek_damage_mult(plan_seek_lv)
	plan_speed = float(plan.get("speed", 200.0))
	plan_stack_counts = plan.get("stack_counts", {})
	plan_visuals = Circuit.Events.traits(plan, "visual")
	has_obstacles = not obstacles.is_empty()
	has_mirrors = not mirrors.is_empty()
	target_count = targets.size()
	live_indices.clear()
	for j in target_count:
		if float(hp[j]) > 0.0:
			if live_indices.is_empty():
				target_bounds = Rect2(targets[j], Vector2.ZERO)
			else:
				target_bounds = target_bounds.expand(targets[j])
			live_indices.append(j)
	target_bounds = target_bounds.grow(24.0)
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
	branch_cap = max_paths
	seg_cap = MAX_SEGMENTS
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
	var seek_level: int = plan_seek_lv
	var has_fusion_rule: bool = not plan.get("rule", {}).is_empty()
	var rico_lv: int = int(plan.get("ricochet", 0))
	var meet_dist := 24.0
	# 收束直融模式：红蓝前束只走极短的 24px 枪口汇聚 V 束，绝不在融合前提前触发分裂/试制转向导致红蓝残支泄漏；
	# 合成紫光束后再由紫光束完整执行全部弹道芯片（分裂/加速/重弹/索敌）！
	# 未装收束模式：平行红蓝光自动延长触壁射程，借墙/掩体/折射镜反弹合成更强力的反弹超强紫光！
	var dual_stages: Array = stages
	var muzzle_key: Array = []
	if is_dual and has_fusion_rule:
		if is_focused:
			var base_spd := float(plan.get("speed", 240.0))
			dual_stages = [{"length": 96.0, "chip": "", "speed": base_spd}]
			# 满长前束在 96px 内只相交一次。每帧仍检查近靶、边界与光学表面。
			if budget * maxf(20.0, base_spd * HEAD_SCALE * 2.2) >= 96.0 and _clear_muzzle(origin, plan.rays):
				muzzle_key = [origin, aim, plan.rays, max_paths, base_spd, plan.rule, plan.get("base_reach", 300.0),
					plan.get("star", false), plan.get("model", -1), plan.get("module_id", ""), plan_visuals]
				if muzzle_key == _muzzle_key:
					for path in _muzzle_paths:
						raw_paths.append(path.duplicate())
					segments_used = raw_paths.size()
					next_branch_id = segments_used
					branches = segments_used - _muzzle_fusions.size()
					_follow_fused(_muzzle_fusions, budget, stages, rico_lv)
					_finish_trace()
					return
		else:
			dual_stages = []
			var acc_l := 0.0
			var target_reach := maxf(540.0, field.size.x * 0.84)
			for st_i in stages.size():
				var st_d: Dictionary = stages[st_i].duplicate()
				if st_i == stages.size() - 1 and (st_d.chip is String and st_d.chip == ""):
					st_d.length = maxf(float(st_d.length), target_reach - acc_l)
				acc_l += float(st_d.length)
				dual_stages.append(st_d)
	for ray in plan.rays:
		root_idx += 1
		var base_origin: Vector2 = origin + aim.orthogonal() * ray.y
		var base_dir: Vector2 = aim.rotated(ray.x)
		if is_dual:
			pair_seq += 1
			var meet_p: Vector2 = (base_origin + base_dir * meet_dist).clamp(field.position + Vector2.ONE * 2.0, field.end - Vector2.ONE * 2.0)
			# 每对根光束领取相同的配额。余数按对分配，预留至少 16% 的段数给融合紫光。
			var roots: int = plan.rays.size()
			var half := max_paths >> 1
			var share := int(half / roots) + int(root_idx <= half % roots)
			var segment_share := int(MAX_SEGMENTS * 0.42 / roots)
			if share == 0:
				break
			for side in [-1, 1]:
				branch_cap = mini(max_paths, branches + share)
				seg_cap = mini(MAX_SEGMENTS, segments_used + segment_share)
				var start_p: Vector2 = base_origin + base_dir.orthogonal() * (side * dual_spread)
				start_p = start_p.clamp(field.position + Vector2.ONE * 2.0, field.end - Vector2.ONE * 2.0)
				if has_obstacles:
					for _pull in 4:
						var in_ob := false
						for ob in obstacles:
							if Rect2(ob).has_point(start_p):
								in_ob = true
								break
						if not in_ob:
							break
						start_p = start_p.lerp(base_origin, 0.5)
				# 收束模式下避免被掩体夹扁到完全重合导致两条射线平行永不相交
				if is_focused and start_p.distance_squared_to(base_origin) < 4.0:
					start_p = (base_origin + base_dir.orthogonal() * (side * 2.5)).clamp(field.position + Vector2.ONE * 1.5, field.end - Vector2.ONE * 1.5)
				# 默认射出「平行红蓝光」；仅装配「收束」时出膛向心汇聚直接合成紫光
				var dir: Vector2 = base_dir
				if is_focused:
					dir = (meet_p - start_p).normalized()
					if dir.is_zero_approx():
						dir = base_dir
				branches += 1
				next_branch_id += 1
				var state := {
					"p": start_p, "dir": dir, "eligible": live_indices.duplicate(), "left": 999, "bounces": 4 + rico_lv,
					"bounced": 0, "super_fused": false,
					# 融合前的红蓝双光束不启用索敌，保持精准弹墙/收束可控性；合成紫光束后再激活索敌！
					"seek": seek_level > 0 and not has_fusion_rule, "seek_level": seek_level,
					"scale": 1.0, "depth": 0, "hue": float(side),
					"tone": "red" if side < 0 else "blue", "star": plan.get("star", false),
					"speed_mult": 2.2 if (has_fusion_rule and is_focused) else (2.15 if has_fusion_rule else 1.0), "time_left": budget, "elapsed": 0.0,
					"branch_id": next_branch_id, "parent_branch": 0, "pair": pair_seq,
					"root_key": "r%d:%d" % [root_idx, side], "bounce_grace": 0.0,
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
				"p": base_origin, "dir": base_dir, "eligible": live_indices.duplicate(),
				"left": 999 if toned else 1 + int(plan.get("pierce", 0)),
				"bounces": (4 + rico_lv) if toned else rico_lv,
				"bounced": 0, "super_fused": false,
				"seek": seek_level > 0, "seek_level": seek_level, "scale": 1.0, "depth": 0, "hue": 0.0,
				"tone": base_tone, "star": plan.get("star", false),
				"speed_mult": 1.0, "time_left": budget, "elapsed": 0.0,
				"branch_id": next_branch_id, "parent_branch": 0, "pair": 0,
				"root_key": "r%d" % root_idx, "bounce_grace": 0.0,
				"gun_id": plan.get("model", -1), "module_id": plan.get("module_id", "")
			}
			follow(state, stages, 0)
	if has_fusion_rule:
		resolve_fusion(budget, stages, muzzle_key)
	_finish_trace()

func _clear_muzzle(origin: Vector2, rays: Array) -> bool:
	if has_obstacles or has_mirrors:
		return false
	var offset := 0.0
	for ray in rays:
		offset = maxf(offset, absf(ray.y))
	# 覆盖所有出膛偏移、双光间距和整个前段，另留 1px 浮点余量。
	var radius := offset + 11.0 + 96.0 + 1.0
	if not field.grow(-radius).has_point(origin):
		return false
	var cutoff_sq := (radius + 24.0) * (radius + 24.0)
	for j in live_indices:
		if origin.distance_squared_to(targets[j]) <= cutoff_sq:
			return false
	return true

func _finish_trace() -> void:
	for k in seek_headings.keys():
		if not active_seek_keys.has(k):
			seek_headings.erase(k)
	for rp in raw_paths:
		if not rp.dropped:
			paths.append(rp)

# 只对融合裁剪后的可见光路采样。先给末端和穿透点留位，再按所有线段的
# 总弧长等距布点，避免长紫束/多段反射耗尽上限后挤掉真正的命中点。
func _add_zone_point(out: PackedVector2Array, p: Vector2) -> void:
	for pt in out:
		if pt.distance_squared_to(p) <= 28.0 * 28.0:
			return
	out.append(p)

func zone_points(trigger: String, prop_count := 0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for tip in tips:
		if trigger != "hit" and tip.complete:
			_add_zone_point(out, tip.p)
			if out.size() >= Circuit.MAX_ZONES:
				return out
	for hit in contacts:
		if trigger != "end" and int(hit.target) >= prop_count:
			_add_zone_point(out, hit.point)
			if out.size() >= Circuit.MAX_ZONES:
				return out
	if trigger != "trail":
		return out
	var total := 0.0
	for path in paths:
		var pts: PackedVector2Array = path.points
		for i in range(1, pts.size()):
			total += pts[i-1].distance_to(pts[i])
	# 按 16px 分档步长 + 每条分支独立起算，防止单一靶机移动引起所有光束沿线冰圈整体漂移频闪。
	var raw_stride := total / float(maxi(1, Circuit.MAX_ZONES - out.size()))
	var stride := maxf(Circuit.ZONE_SPACING, ceilf(raw_stride / 16.0) * 16.0)
	for path in paths:
		var pts: PackedVector2Array = path.points
		var path_len := 0.0
		for i in range(1, pts.size()):
			path_len += pts[i-1].distance_to(pts[i])
		var offset := minf(path_len, stride * 0.5)
		for i in range(1, pts.size()):
			var length := pts[i-1].distance_to(pts[i])
			while offset <= length and length > 0.0:
				_add_zone_point(out, pts[i-1].lerp(pts[i], offset / length))
				if out.size() >= Circuit.MAX_ZONES:
					return out
				offset += stride
			offset -= length
	return out

func _path_visual(depth: int) -> Dictionary:
	if plan_visuals.is_empty():
		return {}
	return plan_visuals[1] if (depth > 0 and plan_visuals.size() >= 2) else plan_visuals[0]

func push_path(line: PackedVector2Array, times: PackedFloat32Array, seg_bounced: PackedByteArray, state: Dictionary, scale: float, joint: bool, split: bool, growing: bool, node_kind := "", stage_idx := 0) -> void:
	var bbox := Rect2(line[0], Vector2.ZERO)
	for pt_v in line:
		bbox = bbox.expand(pt_v)
	raw_paths.append({
		"points": line, "times": times, "seg_bounced": seg_bounced, "has_bounced": seg_bounced.has(1),
		"bbox": bbox, "scale": scale, "joint": joint,
		"split": split, "fused": false, "super_fused": state.super_fused,
		"node_kind": node_kind, "node_dir": ray_dir,
		"depth": state.depth, "hue": state.hue, "tone": state.tone, "star": state.star,
		"visual": _path_visual(int(state.depth)),
		"growing": growing, "branch_id": state.branch_id, "parent_branch": state.parent_branch,
		"pair": state.pair,
		"gun_id": state.gun_id, "module_id": state.module_id, "stage_idx": stage_idx, "dropped": false
	})

func follow(state: Dictionary, stages: Array, index: int) -> void:
	var seg_bounced := PackedByteArray()
	var scale: float = state.scale
	var growing := false
	var cur_stage_idx := index
	# 只遍历尚未贯穿的活靶，锁定与碰撞共享同一有序列表。
	ray_targets = state.eligible
	flank_track = {}
	ray_pull_recorded = state.get("pull_recorded", false)
	var time_left: float = state.time_left
	var finite_time: bool = not is_inf(time_left)
	var elapsed: float = state.elapsed
	var bounced: int = state.bounced
	var grace: float = state.bounce_grace
	var seeking: bool = state.seek
	var seek_lv: int = state.seek_level
	var seek_range: float = Circuit.seek_range(seek_lv)
	# 子分支重建锁定与扫射键，中央支路保留首次牵引记录。
	ray_p = state.p
	ray_dir = state.dir
	var line := PackedVector2Array([ray_p])
	var times := PackedFloat32Array([elapsed])
	ray_left = state.left
	ray_bounces = state.bounces
	ray_mirrors = int(state.get("mirror_left", 2))
	ray_lock = -1
	ray_lock_seen = -1
	ray_seek_dir = Vector2.ZERO
	ray_sweep_off = 0.0
	ray_key_size = -1
	var tone: String = state.tone
	var branch_id: int = state.branch_id
	var max_sm: float = 5.2 if tone == "purple" else MAX_SPEED_MULT
	var speed_mult: float = state.speed_mult
	for i in range(index, stages.size()):
		cur_stage_idx = i
		var stage: Dictionary = stages[i]
		var distance: float = stage.length
		var seg_speed: float = float(stage.get("speed", plan_speed))

		# 索敌光头沿用固定推进倍率，入圈、脱锁只改变曲率，不改变充能时序。
		var seek_boost: float = SEEK_SPEED_MULT if seeking else 1.0
		var head_speed: float = maxf(20.0, seg_speed * HEAD_SCALE * minf(speed_mult * seek_boost, max_sm))
		var reached_end := true
		while distance > 0.0001:
			if segments_used >= seg_cap:
				reached_end = false
				break
			if finite_time and time_left <= 0.000001:
				reached_end = false
				growing = true
				break
			var allowed: float = minf(distance, time_left * head_speed) if finite_time else distance
			if allowed <= 0.00001:
				reached_end = false
				growing = true
				break
			segments_used += 1
			var step: float = allowed
			seek_quantum = 0.0
			check_contacts = not ray_targets.is_empty()
			if seeking and check_contacts:
				if grace > 0.0:
					step = minf(ceilf(grace / SEEK_STEP) * SEEK_STEP, allowed)
					# 反射缓冲段通常在靶群包围盒外，可整体排除碰撞。
					check_contacts = target_bounds.grow(step + 0.001).has_point(ray_p)
				else:
					step = bend(state, allowed, seek_range, seek_lv)
			# 绕盾仍逐段求交，掩体和镜面可截断侧翼路径。
			if check_contacts and not shield_targets.is_empty() and grace <= 0.0:
				step = _flank_step(step)
			# 在求交前判断上一段能否延长，保留上次的反射点；本步若撞墙，精确交点仍是新端点。
			var merge := false
			if line.size() >= 2 and not seg_hit_wall and not seg_hit_mirror and bounced == int(seg_bounced[-1]):
				var d1: Vector2 = line[-1] - line[-2]
				var d2: Vector2 = ray_dir
				var dot: float = d1.dot(d2)
				merge = dot > 0.0 and dot * dot > 0.99985 * 0.99985 * d1.length_squared() * d2.length_squared()
			# 场地边界始终截断当前光段，只有可能命中时才进入圆靶求交。
			seg_wall_axis = -1
			seg_hit_mirror = false
			var moved: float = step
			var dx: float = ray_dir.x
			var dy: float = ray_dir.y
			if absf(dx) > 0.00001:
				var tx: float = ((field_max.x if dx > 0.0 else field_min.x) - ray_p.x) / dx
				if tx < moved:
					moved = maxf(0.0, tx)
					seg_wall_axis = 0
			if absf(dy) > 0.00001:
				var ty: float = ((field_max.y if dy > 0.0 else field_min.y) - ray_p.y) / dy
				if ty < moved:
					moved = maxf(0.0, ty)
					seg_wall_axis = 1
			if has_obstacles or has_mirrors:
				moved = clip_surfaces(ray_p.x, ray_p.y, dx, dy, moved)
			if check_contacts:
				moved = hit_targets(moved, head_speed, grace, scale, elapsed, branch_id)
			ray_p = Vector2(ray_p.x + dx * moved, ray_p.y + dy * moved)
			seg_hit_wall = seg_wall_axis >= 0
			if (seg_hit_wall and ray_bounces <= 0) or (seg_hit_mirror and ray_mirrors <= 0):
				seg_hit_mirror = false
				ray_left = 0
			grace = maxf(0.0, grace - moved)
			var dt_used := moved / head_speed
			if finite_time:
				time_left = maxf(0.0, time_left - dt_used)
			elapsed += dt_used
			var point: Vector2 = ray_p
			if merge and moved > 0.0:
				line[-1] = point
				times[-1] = elapsed
			else:
				line.append(point)
				times.append(elapsed)
				seg_bounced.append(bounced)
			distance -= moved
			if seg_hit_mirror:
				ray_mirrors -= 1
				bounced = 1
				scale *= 1.15
				reflections.append({"p": ray_p, "tone": tone if tone != "" else "cyan", "branch_id": branch_id, "time": elapsed})
				var mn: Vector2 = seg_mirror_normal
				if ray_dir.dot(mn) > 0.0:
					mn = -mn
				ray_dir = ray_dir.bounce(mn).normalized()
				ray_seek_dir = ray_dir
				grace = 24.0
				ray_p += mn * 1.4 + ray_dir * 1.5
				continue
			if seg_hit_wall and ray_bounces > 0:
				ray_bounces -= 1
				bounced = 1
				if tone == "":
					scale *= 1.15
				reflections.append({"p": ray_p, "tone": tone if tone != "" else "cyan", "branch_id": branch_id, "time": elapsed})
				var axis: int = seg_wall_axis
				ray_dir[axis] *= -1.0
				ray_seek_dir = ray_dir
				grace = 28.0
				ray_p = ray_p + ray_dir * 1.4
				ray_p[axis] += signf(ray_dir[axis]) * 1.0
				ray_p = ray_p.clamp(field.position + Vector2.ONE * 0.5, field.end - Vector2.ONE * 0.5)
				continue
			if ray_left <= 0:
				reached_end = false
				break
		if ray_left <= 0 or not reached_end:
			break
		var chip: Variant = stage.chip
		if chip is String and chip == "":
			continue
		stage_reached = maxi(stage_reached, i + 1)
		var nkind := chip_visual_kind(chip)
		var is_split := nkind == "split"
		push_path(line, times, seg_bounced, state, scale, true, is_split, false, nkind, i)
		line = PackedVector2Array([ray_p])
		times = PackedFloat32Array([elapsed])
		seg_bounced = PackedByteArray()
		if is_split:
			var count: int = int(chip.count) if chip is Dictionary else 3
			scale *= float(chip.ratio) if chip is Dictionary else (7.0 if chip == "分裂Ⅱ" else 6.0) / 15.0
			if int(state.depth) >= MAX_SPLIT_DEPTH or branches >= branch_cap:
				condensed_splits += count - 1
				scale *= float(count) * Circuit.condense_bonus(state, plan_stack_counts)
				continue
			# 只有真正分叉时才需要把当前光头快照交给子束。
			state.p = ray_p
			state.dir = ray_dir
			state.scale = scale
			state.elapsed = elapsed
			state.time_left = time_left
			state.bounced = bounced
			state.bounce_grace = grace
			state.seek = seeking
			state.seek_level = seek_lv
			fork(state, stages, i, Pattern.offsets(count, chip.angle) if chip is Dictionary else SPLIT_ANGLES)
			return
		if chip is Dictionary:
			if chip.op == "turn":
				ray_dir = ray_dir.rotated(deg_to_rad(chip.degrees))
			if chip.op != "seek":
				continue
			chip = "索敌Ⅱ"
		match chip:
			"索敌", "索敌Ⅱ":
				seeking = true
				seek_lv = maxi(seek_lv, 2 if chip == "索敌Ⅱ" else 1)
				seek_range = Circuit.seek_range(seek_lv)
				ray_seek_dir = Vector2.ZERO
			"重弹": scale *= 1.20
	if line.size() > 1:
		push_path(line, times, seg_bounced, state, scale, false, false, growing, "", cur_stage_idx)
	if not growing or ray_left <= 0:
		tips.append({"p": ray_p, "scale": scale, "complete": not growing, "branch_id": branch_id})

func fork(state: Dictionary, stages: Array, i: int, angles: Array) -> void:
	# 性能与玩法双控：超过分叉深度上限或场地分支预算时，触发「过载合束」——
	# 不再生成卡顿的多余细光束，而是把被截断分支的能量浓缩叠加回现有分支！
	if ray_lock >= 0 and claimed_targets.has(ray_lock):
		claimed_targets[ray_lock] = maxi(0, int(claimed_targets[ray_lock]) - 1)
	state.left = ray_left
	state.bounces = ray_bounces
	state.mirror_left = ray_mirrors
	state.pull_recorded = ray_pull_recorded
	var ordered: Array = angles
	if not is_same(angles, SPLIT_ANGLES):
		ordered = angles.duplicate()
		ordered.sort_custom(func(a, b): return absf(a) < absf(b))
	var direction: Vector2 = state.dir
	var base_mult: float = state.speed_mult
	var base_depth: int = state.depth
	var want_extra: int = ordered.size() - 1
	var extra_allowed: int = 0 if base_depth >= MAX_SPLIT_DEPTH else mini(want_extra, maxi(0, branch_cap - branches))
	var skipped: int = want_extra - extra_allowed
	var condense_mult := 1.0
	if skipped > 0:
		condensed_splits += skipped
		condense_mult = float(ordered.size()) / float(1 + extra_allowed)
		condense_mult *= Circuit.condense_bonus(state, plan_stack_counts)
	branches += extra_allowed
	var total := 1 + extra_allowed
	for k in total:
		var ang: float = ordered[k]
		var child: Dictionary = state.duplicate(false)
		child.eligible = state.eligible.duplicate()
		child.depth = base_depth if (skipped > 0 and extra_allowed == 0) else base_depth + 1
		child.scale = float(child.scale) * condense_mult
		child.hue = signf(ang)
		child.dir = direction.rotated(ang)
		child.root_key = "%s/%d:%d" % [state.root_key, i, k]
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

# 智能绕柱避障导向：当目标藏在障碍物柱后时，自动寻找最近的安全柱角绕行航点，令索敌光束优雅绕柱击敌！
func _steer_dir(from_p: Vector2, to_p: Vector2) -> Vector2:
	var direct := to_p - from_p
	var dist := direct.length()
	if dist <= 1.0:
		return Vector2.RIGHT
	var dir_n := direct / dist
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
func bend(state: Dictionary, allowed: float, seek_range: float, seek_lv: int) -> float:
	var limit_sq: float = seek_range * seek_range
	var origin: Vector2 = ray_p
	var direction: Vector2 = ray_dir
	var seen_count: int = live_indices.size() - ray_targets.size()
	var new_key: bool = ray_key_size != seen_count
	var best_idx: int = ray_lock
	var lock_seen: int = ray_lock_seen
	var relock: bool = seek_lv >= 3 and lock_seen >= 0 and lock_seen != seen_count
	# 现有锁仍在圈内便足以排除空段。重选时共用一次扫描求最近距离和分靶评分。
	if best_idx < 0 or lock_seen != seen_count or origin.distance_squared_to(targets[best_idx]) > limit_sq:
		var nearest_sq := INF
		var can_enter := false
		if best_idx >= 0:
			# 脱离感知圈时释放分靶占用，后续分支仍可锁定它。
			claimed_targets[best_idx] = maxi(0, int(claimed_targets.get(best_idx, 0)) - 1)
			ray_seek_dir = Vector2.ZERO
		best_idx = -1
		var best_score := INF
		var is_multi := (branches > 1)
		for i in ray_targets:
			var delta: Vector2 = targets[i] - origin
			var dist_sq: float = delta.length_squared()
			nearest_sq = minf(nearest_sq, dist_sq)
			if dist_sq > limit_sq:
				# 背离或侧向完全错开的靶不可能在下一次反射前入圈。
				if not can_enter and delta.dot(direction) > 0.0 and absf(delta.cross(direction)) <= seek_range + 0.001:
					can_enter = true
				continue
			if ray_targets.size() == 1:
				best_idx = i
				break
			var score: float = sqrt(dist_sq)
			if i < priority_count:
				# 场上战术道具（充能球/电容柱、过载晶簇）优先被索敌锁定，更快触发充能与范围引爆
				score -= 900.0
			if has_obstacles and not has_line_of_sight(origin, targets[i]):
				score += 240.0
			if is_multi:
				var claims: int = int(claimed_targets.get(i, 0))
				score += float(claims) * 260.0
				var ang_pen: float = absf(direction.angle_to(delta))
				score += ang_pen * 85.0
			if score < best_score:
				best_score = score
				best_idx = i
		ray_lock = best_idx
		ray_lock_seen = seen_count
		if best_idx < 0:
			check_contacts = false
			if not can_enter:
				return allowed
			return minf(allowed, maxf(SEEK_STEP, sqrt(nearest_sq) - seek_range + 2.0))
		claimed_targets[best_idx] = int(claimed_targets.get(best_idx, 0)) + 1
	var tgt_p: Vector2 = targets[best_idx]
	var delta_to_target: Vector2 = tgt_p - origin
	var target_dist: float = delta_to_target.length()
	var prox: float = clampf(1.0 - target_dist / seek_range, 0.0, 1.0)
	if not ray_pull_recorded:
		# 中央分支沿用父分支 ID，穿透换靶时也只记录首次入圈的位置。
		pull_links.append({"from": origin, "to": tgt_p, "strength": prox, "tone": state.tone,
			"branch_id": state.branch_id, "seek_level": seek_lv})
		ray_pull_recorded = true
	var desired: Vector2 = _steer_dir(origin, tgt_p) if has_obstacles else (delta_to_target / target_dist if target_dist > 1.0 else Vector2.RIGHT)
	if new_key:
		ray_key_size = seen_count
		ray_seek_key = "%s:%d" % [state.root_key, seen_count]
	var key: String = ray_seek_key
	var swept: Vector2 = ray_seek_dir
	var sweep_off: float = ray_sweep_off
	# 磁暴锁链只在穿透换靶时跳过帧间扫射，仍沿逐段曲率绕障。
	if relock:
		seek_headings.erase(key)
		active_seek_keys.erase(key)
	if new_key and not active_seek_keys.has(key):
		active_seek_keys[key] = true
		if is_full or relock:
			swept = desired
			sweep_off = 0.0
		else:
			var prev: Vector2 = seek_headings.get(key, ray_dir)
			var diff := prev.angle_to(desired)
			var max_turn := SEEK_SWEEP_RATE * step_dt
			swept = prev.rotated(clampf(diff, -max_turn, max_turn))
			seek_headings[key] = swept
			sweep_off = desired.angle_to(swept)
		ray_seek_dir = swept
		ray_sweep_off = sweep_off
	elif swept.is_zero_approx():
		swept = seek_headings.get(key, desired)
		ray_seek_dir = swept
		sweep_off = desired.angle_to(swept)
		ray_sweep_off = sweep_off
	# 切靶摆动期间沿 swept 匀速扫射（绝不一帧瞬移）；一旦扫射到位（|sweep_off| < 0.14）即每段实时跟踪最新 desired + 绕柱 + 近距自适应收口！
	var locked_in := (is_full or absf(sweep_off) < 0.14)
	var goal_dir: Vector2 = desired if locked_in else swept
	var angle: float = direction.angle_to(goal_dir)
	var step: float = minf(20.0 if branches > 12 else SEEK_STEP, allowed)
	# 所有阶数的最小曲率为 0.024，已经能转到目标时无需计算幂曲线。
	var max_angle: float = 0.024 * step
	if absf(angle) > max_angle:
		var eff_curve: float = (lerpf(0.042, 0.215, pow(prox, 1.15)) if seek_lv >= 3
			else lerpf(0.032, 0.175, pow(prox, 1.20)) if seek_lv == 2
			else lerpf(0.024, 0.135, pow(prox, 1.25)))
		max_angle = step * eff_curve
	ray_dir = direction.rotated(clampf(angle, -max_angle, max_angle))
	if absf(angle) > max_angle or has_obstacles or has_mirrors or allowed <= step:
		return step
	# 朝向已到位，直至命中或脱锁前每一步都共线。只合并完整步，命中所在步末仍要重新选靶。
	seek_quantum = step
	if not locked_in and (origin + ray_dir * allowed).distance_squared_to(tgt_p) > limit_sq:
		# 扫射方向固定时，求射线首次离开感知圆后的步进点。
		var along: float = delta_to_target.dot(ray_dir)
		var exit_dist: float = along + sqrt(maxf(0.0, along * along + limit_sq - delta_to_target.length_squared()))
		return minf(allowed, maxf(step, (floorf(exit_dist / step) + 1.0) * step))
	return allowed

# 无命中或单靶时不创建临时数组。多靶才按光头到达时间排序。
func hit_targets(end_at: float, head_speed: float, grace: float,
		hit_scale: float, elapsed: float, branch_id: int) -> float:
	var px: float = ray_p.x
	var py: float = ray_p.y
	var dx: float = ray_dir.x
	var dy: float = ray_dir.y
	var hit_count := 0
	var first_at := 0.0
	var first_j := -1
	for j in ray_targets:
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
			if seek_quantum > 0.0:
				var boundary: float = maxf(seek_quantum, ceilf(at / seek_quantum) * seek_quantum)
				if boundary < end_at:
					end_at = boundary
					seg_wall_axis = -1
					seg_hit_mirror = false
			if hit_count == 0:
				first_at = at
				first_j = j
			elif hit_count == 1:
				hit_entries.clear()
				hit_entries.append(Vector2(first_at, first_j))
				hit_entries.append(Vector2(at, j))
			else:
				hit_entries.append(Vector2(at, j))
			hit_count += 1
	if hit_count > 0:
		# 只有牵引中的光段享受锁定增伤，反弹缓冲段和红蓝前束除外。
		if ray_lock >= 0 and grace <= 0.0:
			hit_scale *= plan_seek_dmg_mult
		ray_lock = -1
		ray_seek_dir = Vector2.ZERO
		if hit_count > 1:
			hit_entries.sort()
		for k in hit_count:
			var j: int = first_j if hit_count == 1 else int(hit_entries[k].y)
			var at: float = first_at if hit_count == 1 else hit_entries[k].x
			if seek_quantum > 0.0 and at > end_at:
				break
			var pt := Vector2(px + dx * at, py + dy * at)
			contacts.append({
				"target": j, "point": pt, "dir": ray_dir, "scale": hit_scale,
				"flanked_shield": flank_track.get("flank_id", -1) == j and flank_track.get("flanked_shield", false),
				"branch_id": branch_id, "time": elapsed + at / head_speed
			})
			ray_targets.erase(j)
			ray_left -= 1
			if ray_left == 0:
				end_at = at
				seg_wall_axis = -1
				seg_hit_mirror = false
				break
	return end_at

func _flank_step(step: float) -> float:
	for j in shield_targets:
		if j not in ray_targets or (ray_lock >= 0 and ray_lock != j):
			continue
		var sh: Dictionary = shield_targets[j]
		var center: Vector2 = targets[j]
		var to: Vector2 = center - ray_p
		if to.length_squared() > 152.0 * 152.0:
			if to.dot(ray_dir) > 0.0 and absf(to.cross(ray_dir)) <= float(sh.radius) + 8.0:
				step = minf(step, to.length() - 140.0)
			continue
		var dir := Circuit.flank_direction(flank_track, j, ray_p, ray_dir, center, sh.shield_angle, sh.radius)
		if not dir.is_zero_approx():
			ray_dir = dir
			return minf(step, 7.0)
	return step

func clip_surfaces(px: float, py: float, dx: float, dy: float, end_at: float) -> float:
	if has_obstacles:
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
				seg_wall_axis = hit_axis
	if has_mirrors:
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
				seg_wall_axis = -1
				seg_hit_mirror = true
				seg_mirror_normal = Vector2(m.n)
	return end_at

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

static func seg_contact(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2, mode: String, bounced_grace := false) -> Variant:
	var cross = Geometry2D.segment_intersects_segment(a0, a1, b0, b1)
	if cross != null:
		return cross
	# 两条红蓝光束近距重合/共线重叠（视觉束宽 ~10px，中心距 <= 6.5px，远小于平行出膛间距 40px）也视为重合融合。
	var overlap_sq := 42.25
	if mode == "body":
		overlap_sq = 144.0
	elif mode == "touch":
		overlap_sq = 81.0
	elif bounced_grace:
		overlap_sq = 56.25
	var best_sq := overlap_sq + 1.0
	var best_pt := Vector2.ZERO
	for pt in [a0, a1]:
		var near := Geometry2D.get_closest_point_to_segment(pt, b0, b1)
		var dsq := near.distance_squared_to(pt)
		if dsq <= overlap_sq and dsq < best_sq:
			best_sq = dsq
			best_pt = (pt + near) * 0.5
	for pt in [b0, b1]:
		var near := Geometry2D.get_closest_point_to_segment(pt, a0, a1)
		var dsq := near.distance_squared_to(pt)
		if dsq <= overlap_sq and dsq < best_sq:
			best_sq = dsq
			best_pt = (pt + near) * 0.5
	return best_pt if best_sq <= overlap_sq else null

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
	rp.has_bounced = sbs.has(1)
	rp.joint = true
	rp.fused = true
	rp.super_fused = is_super
	rp.node_kind = "fused"
	rp.growing = false
	# 按时间因果精确级联裁剪：中央续束共用父 branch_id，因此只裁剪起始时间 >= 融合时刻的下游段与子分支，
	# 绝不误杀在融合点之前早已分叉出去的同色兄弟光束！
	var dead_times := {branch_id: t_fuse}
	var dropped_child_branches := 0
	for k in range(path_idx + 1, raw_paths.size()):
		var rk: Dictionary = raw_paths[k]
		if rk.dropped:
			continue
		var rbid: int = int(rk.branch_id)
		var rpid: int = int(rk.get("parent_branch", 0))
		var start_t: float = float(rk.times[0]) if not rk.times.is_empty() else INF
		if dead_times.has(rbid) and start_t >= float(dead_times[rbid]) - 0.0001:
			rk.dropped = true
		elif rpid > 0 and dead_times.has(rpid) and start_t >= float(dead_times[rpid]) - 0.0001:
			rk.dropped = true
			if not dead_times.has(rbid):
				dead_times[rbid] = start_t
				dropped_child_branches += 1
	for k in range(contacts.size() - 1, -1, -1):
		var cbid: int = int(contacts[k].branch_id)
		if dead_times.has(cbid) and float(contacts[k].time) > float(dead_times[cbid]) + 0.0001:
			contacts.remove_at(k)
	for k in range(tips.size() - 1, -1, -1):
		if dead_times.has(int(tips[k].get("branch_id", -1))):
			tips.remove_at(k)
	for k in range(pull_links.size() - 1, -1, -1):
		if dead_times.has(int(pull_links[k].branch_id)):
			pull_links.remove_at(k)
	for k in range(reflections.size() - 1, -1, -1):
		var rfbid: int = int(reflections[k].get("branch_id", -1))
		if dead_times.has(rfbid) and float(reflections[k].get("time", 0.0)) > float(dead_times[rfbid]) + 0.0001:
			reflections.remove_at(k)
	return dropped_child_branches

# 未收束的双光束会产生大量红蓝候选段。只复用上帧完全相同的线段求交结果，
# 靶位、命中、分支裁剪和紫光的后续追踪仍逐帧重算。
func _fusion_candidates(rule: Dictionary, is_focused_plan: bool) -> Array:
	var geometry := [rule.scope, rule.contact, is_focused_plan]
	if raw_paths.size() >= 12:
		for path in raw_paths:
			geometry.append([path.tone, path.pair, path.gun_id, path.module_id, path.dropped,
				path.points, path.times, path.seg_bounced])
		if geometry == _intersection_key:
			return _intersections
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
		return []
	var candidates := []
	var pair_checks := 0
	var eff_scope: String = rule.scope
	if not is_focused_plan and eff_scope == "pair":
		eff_scope = "gun"
	var pad_seg := 14.0 if rule.contact in ["body", "touch"] else 8.0
	for i in red_idx:
		if pair_checks >= 2800:
			break
		var ra: Dictionary = raw_paths[i]
		if ra.dropped:
			continue
		var ra_box: Rect2 = ra.bbox.grow(14.0)
		for j in blue_idx:
			var rb: Dictionary = raw_paths[j]
			if rb.dropped:
				continue
			# 收束模式保持逐对出膛汇聚（扇射+收束稳出 3 束）；非收束下同武器任意红蓝光束（如扇射/分裂/反弹交叉重合）均可融合！
			if not Fusion.compatible(ra, rb, eff_scope):
				continue
			if not ra_box.intersects(rb.bbox):
				continue
			var best_pair_t := INF
			var best_pair := {}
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
					var b0: Vector2 = rb.points[sb]
					var b1: Vector2 = rb.points[sb + 1]
					if maxf(b0.x, b1.x) < ax0 or minf(b0.x, b1.x) > ax1 or maxf(b0.y, b1.y) < ay0 or minf(b0.y, b1.y) > ay1:
						continue
					pair_checks += 1
					if pair_checks >= 2800:
						break
					var hit = seg_contact(a0, a1, b0, b1, rule.contact, bounced_fuse)
					if hit == null:
						continue
					var ta := interp_time(a0, a1, ra.times[sa], ra.times[sa + 1], hit)
					var tb := interp_time(b0, b1, rb.times[sb], rb.times[sb + 1], hit)
					var tf := maxf(ta, tb)
					if tf < best_pair_t:
						best_pair_t = tf
						best_pair = {
							"ri": i, "bi": j, "sa": sa, "sb": sb, "p": hit, "t": tf, "ta": ta, "tb": tb,
							"bank_fused": bounced_fuse, "ra_bounced": ra_bounced, "rb_bounced": rb_bounced,
							"da": (a1 - a0).normalized(), "db": (b1 - b0).normalized()
						}
			if not best_pair.is_empty():
				candidates.append(best_pair)
	# 全局按真实融合时间升序结算：防止同一分支较晚的段抢先截断较早的真实交叉！
	candidates.sort_custom(func(x, y): return float(x.t) < float(y.t))
	if raw_paths.size() >= 12:
		_intersection_key = geometry
		_intersections = candidates
	return candidates

func resolve_fusion(budget: float, stages: Array, muzzle_key: Array = []) -> void:
	var rule: Dictionary = cur_plan.get("rule", {})
	if rule.is_empty():
		return
	var used_branches := {}
	var spawned := []
	var is_focused_plan := bool(cur_plan.get("focused", false))
	var rico_lv: int = int(cur_plan.get("ricochet", 0))
	for best in _fusion_candidates(rule, is_focused_plan):
		var ra_win: Dictionary = raw_paths[best.ri]
		var rb_win: Dictionary = raw_paths[best.bi]
		if ra_win.dropped or rb_win.dropped or used_branches.has(ra_win.branch_id) or used_branches.has(rb_win.branch_id):
			continue
		var is_super: bool = bool(best.bank_fused)
		used_branches[ra_win.branch_id] = true
		used_branches[rb_win.branch_id] = true
		# 按各自到达交叉点的精确时间 ta / tb 截断，彻底消除截断点之后残留的幽灵命中与幽灵反射光斑！
		var freed_children := truncate_branch(ra_win.branch_id, best.ri, best.sa, best.p, float(best.ta), is_super) + truncate_branch(rb_win.branch_id, best.bi, best.sb, best.p, float(best.tb), is_super)
		branches = maxi(0, branches - freed_children - 1)
		var da: Vector2 = best.da
		var db: Vector2 = best.db
		var heading: Vector2
		if is_super and bool(best.ra_bounced) != bool(best.rb_bounced):
			# 单束先反弹穿过未反弹的平行孪生束：严格沿已反弹束的真实光学反射方向射出，绝不贴墙或贴折射镜侧滑！
			heading = da if bool(best.ra_bounced) else db
		else:
			var sum_d := da + db
			if sum_d.length_squared() > 0.04:
				heading = sum_d.normalized()
			else:
				# 近乎 180° 正面对撞：选朝向场地中心的方向，避免数值退化随机跳变 90°
				var to_mid := (field.get_center() - Vector2(best.p)).normalized()
				heading = da if da.dot(to_mid) >= db.dot(to_mid) else db
		# 反弹后合成的超强紫光获得 +35%（叠加反弹模块再 +15%/级）威力与 +20% 射程跃升！
		var bank_mult := (1.35 + 0.15 * float(rico_lv)) if is_super else 1.0
		var fused_scale: float = (ra_win.scale + rb_win.scale) * float(rule.gain) * bank_mult
		var fused_reach: float = float(cur_plan.get("base_reach", 300.0)) * float(rule.range_scale) * (1.20 if is_super else 1.0)
		var fused_speed: float = clampf(plan_speed * 1.2, 80.0, 600.0)
		var purple_sm: float = clampf(maxf(2.6, float(rule.range_scale) * 1.15), 2.6, 5.0)
		var resume_idx: int = 0 if (is_focused_plan and not is_super) else maxi(int(ra_win.stage_idx), int(rb_win.stage_idx))
		var spawn_p: Vector2 = Vector2(best.p).clamp(field.position + Vector2.ONE * 1.2, field.end - Vector2.ONE * 1.2)
		spawned.append({
			"p": spawn_p, "dir": heading, "scale": fused_scale, "reach": fused_reach,
			"speed": fused_speed, "speed_mult": purple_sm, "t": best.t, "super_fused": is_super,
			"depth": maxi(ra_win.depth, rb_win.depth), "pair": int(ra_win.pair),
			"resume_idx": resume_idx
		})
	if not muzzle_key.is_empty() and spawned.size() * 2 == raw_paths.size() and tips.is_empty():
		_muzzle_key = muzzle_key.duplicate(true)
		_muzzle_paths = raw_paths.duplicate(true)
		_muzzle_fusions = spawned
	_follow_fused(spawned, budget, stages, rico_lv)

func _follow_fused(spawned: Array, budget: float, stages: Array, rico_lv: int) -> void:
	branch_cap = max_paths
	seg_cap = MAX_SEGMENTS
	var purple_spawned := 0
	var fused_stages: Array = []
	var last_resume := -1
	var last_reach := -1.0
	for sp in spawned:
		fused_events.append({"p": sp.p, "scale": sp.scale, "reach": sp.reach, "time": sp.t, "super_fused": bool(sp.super_fused)})
		# 每次融合都用 1 条紫光束替换了 2 条红蓝前束，绝不因上游 branches 触顶而把紫光束吞掉！
		if purple_spawned >= max_paths:
			continue
		purple_spawned += 1
		# resolve_fusion 已将两个输入分支折算成一个紫光根，不能再重复占位。
		next_branch_id += 1
		var rem_time: float = INF if is_inf(budget) else maxf(0.0, budget - float(sp.t))
		# 融合紫光束完整继承电路板上剩余的下游形变芯片（分裂/索敌/试制转向/变速等）！
		# 同帧、同射程且从相同节点恢复的紫光共用只读时序。
		if last_resume != sp.resume_idx or last_reach != sp.reach:
			last_resume = sp.resume_idx
			last_reach = sp.reach
			fused_stages.clear()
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
			"p": sp.p, "dir": sp.dir, "eligible": live_indices.duplicate(), "left": 999, "bounces": 6 + rico_lv,
			"bounced": 1 if bool(sp.super_fused) else 0, "super_fused": bool(sp.super_fused),
			"seek": plan_seek_lv > 0, "seek_level": plan_seek_lv,
			"scale": sp.scale, "depth": sp.depth, "hue": 0.0,
			"tone": "purple", "star": cur_plan.get("star", false),
			"speed_mult": float(sp.speed_mult), "time_left": rem_time, "elapsed": sp.t,
			"branch_id": next_branch_id, "parent_branch": 0, "pair": 0,
			"root_key": "fused:p%d:%d" % [int(sp.pair), purple_spawned], "bounce_grace": 0.0,
			"gun_id": cur_plan.get("model", -1), "module_id": cur_plan.get("module_id", "")
		}
		follow(pstate, fused_stages, 0)
