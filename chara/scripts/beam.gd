extends RefCounted

# 一次计算只读当前目标快照。所有光路都求完后再结算，防止同一帧穿过刚击破的目标。
const MAX_PATHS := 48
const TURN_RATE := 0.015
var paths := []
var contacts := []
var targets: Array
var hp: Array
var field: Rect2
var branches := 0

func trace(plan: Dictionary, origin: Vector2, aim: Vector2, ratio: float, positions: Array, health: Array, area: Rect2) -> void:
	targets = positions
	hp = health
	field = area
	paths.clear()
	contacts.clear()
	branches = plan.rays.size()
	var stages: Array = plan.stages if ratio>=1 else [{"length":plan.base_reach*ratio,"chip":""}]
	for ray in plan.rays:
		var state := {"p":origin+aim.orthogonal()*ray.y,"dir":aim.rotated(ray.x),
			"seen":[],"left":1+plan.pierce,"seek":false,"scale":1.0,"depth":0,"hue":0.0}
		follow(state,stages,0)

func follow(state: Dictionary, stages: Array, index: int) -> void:
	var line := PackedVector2Array([state.p])
	var scale: float = state.scale
	for i in range(index,stages.size()):
		var stage: Dictionary = stages[i]
		var distance: float = stage.length
		while distance>0.0001:
			var step := minf(8.0,distance) if state.seek else distance
			if state.seek:
				bend(state,step)
			var stopped := segment(state,step)
			line.append(state.p)
			distance -= step
			if stopped:
				break
		if state.left<=0:
			break
		if stage.chip is Dictionary or stage.chip!="":
			var split: bool = stage.chip.op=="split" if stage.chip is Dictionary else stage.chip in ["分裂","分裂Ⅱ"]
			paths.append({"points":line,"scale":scale,"joint":true,"split":split,"depth":state.depth,"hue":state.hue})
			line = PackedVector2Array([state.p])
		if stage.chip is Dictionary:
			var op: Dictionary = stage.chip
			if op.op=="turn":
				state.dir = state.dir.rotated(deg_to_rad(op.degrees))
			elif op.op=="split":
				state.scale *= op.ratio
				fork(state,stages,i,preload("res://scripts/pattern.gd").offsets(int(op.count),op.angle))
			scale = state.scale
			continue
		match stage.chip:
			"索敌", "索敌Ⅱ": state.seek = true
			"偏折": state.dir = state.dir.rotated(deg_to_rad(20))
			"重弹": state.scale *= 1.25
			"分裂", "分裂Ⅱ":
				state.scale *= (9.0 if stage.chip=="分裂Ⅱ" else 7.0)/15.0
				fork(state,stages,i,[0.0,-0.25,0.25])
		scale = state.scale
	if line.size()>1:
		paths.append({"points":line,"scale":scale,"joint":false,"split":false,"depth":state.depth,"hue":state.hue})

func fork(state: Dictionary, stages: Array, i: int, angles: Array) -> void:
	var direction: Vector2 = state.dir
	state.depth += 1
	state.hue = signf(angles[0])
	state.dir = direction.rotated(angles[0])
	var count := mini(angles.size()-1,MAX_PATHS-branches)
	branches += count
	for k in range(1,count+1):
		var side := state.duplicate(true)
		side.hue = signf(angles[k])
		side.dir = direction.rotated(angles[k])
		follow(side,stages,i+1)

func bend(state: Dictionary, step: float) -> void:
	var best := INF
	var angle := 0.0
	for i in targets.size():
		if hp[i]<=0 or i in state.seen:
			continue
		var delta: Vector2 = targets[i]-state.p
		if delta.length_squared()<best:
			best = delta.length_squared()
			angle = state.dir.angle_to(delta)
	state.dir = state.dir.rotated(clampf(angle,-step*TURN_RATE,step*TURN_RATE))

# 通过射线和圆形靶的入射点排序。剩余穿透数沿途继承，同一支不会重复命中同一靶。
func segment(state: Dictionary, distance: float) -> bool:
	var p: Vector2 = state.p
	var dir: Vector2 = state.dir
	var end_at := distance
	for axis in 2:
		if absf(dir[axis])>0.00001:
			var edge := field.end[axis] if dir[axis]>0 else field.position[axis]
			end_at = minf(end_at,maxf(0,(edge-p[axis])/dir[axis]))
	var entries := []
	for j in targets.size():
		if hp[j]<=0 or j in state.seen:
			continue
		var delta: Vector2 = targets[j]-p
		var along := delta.dot(dir)
		var disc := 576.0-delta.length_squared()+along*along
		if disc<0 or along+sqrt(disc)<0:
			continue
		var at := maxf(0,along-sqrt(disc))
		if at<=end_at:
			entries.append(Vector2(at,j))
	entries.sort()
	for entry in entries:
		var j := int(entry.y)
		contacts.append({"target":j,"point":p+dir*entry.x,"dir":dir,"scale":state.scale})
		state.seen.append(j)
		state.left -= 1
		if state.left==0:
			end_at = entry.x
			break
	state.p = p+dir*end_at
	if end_at<distance-0.00001:
		state.left = 0
	return state.left<=0
