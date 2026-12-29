extends RefCounted
const Lab = preload("res://scenes/lab.tscn")
const Circuit = preload("res://scripts/circuit.gd")
const Pattern = preload("res://scripts/pattern.gd")
const MODES := ["单装","加速","分裂","索敌","爆炸"]
const DT := 1.0/60
const TARGETS := [Vector2(447,361),Vector2(476,284),Vector2(476,438)]

# 0 沿用当前电路。其它项只保留对应机型的基础参数，清空内外层组件。
static func baseline(model:int, laser:bool):
	var board := Circuit.new(model, 1 if laser else 0)
	board.gun.fill("")
	board.grid.fill("")
	board.grid[0] = "枪械"
	return board

# 保留每一帧的渲染数据。不能引用会被后续帧改写的弹丸和轨迹数组。
static func record_frame(sim, sample: Dictionary) -> void:
	var dots := []
	var bounds: Rect2 = sample.bounds
	for pos in sim.targets:
		bounds = bounds.expand(pos)
	for shot in sim.shots:
		if not sim.FIELD.has_point(shot.p):
			continue
		bounds = bounds.expand(shot.p)
		var trail := PackedVector2Array(shot.trail)
		dots.append([shot.p,trail,shot.tone,shot.star,shot.get("phase",0.0),shot.has("center"),shot.effect])
	for path in sim.beam.paths:
		for point in path.points:
			bounds = bounds.expand(point)
	sample.bounds = bounds
	sample.frames.append({"hp":sim.hp.duplicate(),"dots":dots,"targets":sim.targets.duplicate(),
		"paths":sim.beam.paths.duplicate(),"contacts":sim.beam.contacts.duplicate(),
		"width":sim.beam_width,"ratio":sim.beam_ratio,"power":sim.beam_power,
		"bursts":sim.bursts.duplicate(true),"count":sim.shots.size()+(sim.beam.branches if sim.beam_time>0 else 0)})

# 复用真正的武器、碰撞与伤害代码。在场景树外运行独立实例，不读取输入。
static func run(board, record: bool, patrol:=false, aim:=Vector2.RIGHT, custom_targets: Array = []) -> Dictionary:
	var sim = Lab.instantiate()
	sim.board = board
	sim.plan = board.compile_plan()
	sim.reset_lab()
	sim.targets = custom_targets.duplicate() if not custom_targets.is_empty() else (sim.TARGETS.duplicate() if patrol else TARGETS.duplicate())
	sim.simulation = true
	sim.aim = aim
	var laser: bool = sim.plan.laser
	var sample := {"damage":0.0,"peak":0,"log":[],"lines":[],"hp":[],"watts":board.power(),
		"rings":[],"star":sim.plan.star,"laser":laser,"hits":0,"reach":sim.plan.reach,"origin":sim.pilot,"targets":sim.targets.duplicate(),"aim":aim}
	sample.colors = []
	sample.frames = []
	sample.bounds = Rect2(sim.pilot,Vector2.ZERO)
	for target in sim.targets:
		sample.bounds = sample.bounds.expand(target)
	sample.cost = sim.plan.cost
	sample.model = board.model
	sample.speed = sim.plan.speed
	sample.dps = sim.plan.dps
	sample.base_damage = sim.plan.damage
	var noted := {}
	if sim.plan.star or sim.plan.cost>1:
		sample.log.append(("出膛   %s   ·   %d× 耗弹" if laser else "出膛   %s   ·   消耗 %d 发") % ["星形" if sim.plan.star else ("光束" if laser else "实体弹"),sim.plan.cost])
	if laser:
		var dist_acc := 0.0
		var time_acc := 0.0
		for stage in sim.plan.stages:
			if stage.chip is String and stage.chip=="":
				break
			var hspd: float = float(stage.get("speed",sim.plan.speed))*Circuit.HEAD_SCALE
			time_acc += stage.length/maxf(20.0,hspd)
			dist_acc += stage.length
			var extra := " · 1.3×" if (stage.chip is Dictionary and stage.chip.op=="split") or (stage.chip is String and stage.chip in ["分裂","分裂Ⅱ"]) else ""
			sample.log.append("%.2f s  %s  ·  %.0f px%s" % [time_acc,Pattern.title(stage.chip),dist_acc,extra])
	if not laser:
		sim.fire()
	if record:
		record_frame(sim,sample)
	var frames := 120 if laser else ceili((sim.plan.life + (maxf(float(sim.plan.orbit.seconds) * 2.2, 2.4) if not sim.plan.orbit.is_empty() else 0.0)) * 60) + 60
	if not laser and not sim.plan.rule.is_empty():
		frames = 1800
	for frame in range(1,frames+1):
		if patrol:
			sim.elapsed = frame*DT
			sim.patrol_targets()
		sim.advance_weapon(DT)
		if laser:
			sim.sustain_beam(DT)
		sim.advance_shots(DT)
		sample.peak = maxi(sample.peak,sim.shots.size()+(sim.beam.branches if laser else 0))
		if record:
			record_frame(sim,sample)
		if record and laser:
			if not sim.beam.fused_events.is_empty() and not noted.has("laser_fusion"):
				noted.laser_fusion = true
				var ev: Dictionary = sim.beam.fused_events[0]
				sample.log.append("%.2f s  激光融合  %.1f/s  %.0f px" % [ev.time,sim.plan.dps*ev.scale,ev.reach])
			for b in sim.shots:
				if b.has("center") and b.center not in sample.rings:
					sample.rings.append(b.center)
					if sample.rings.size()==1:
						sample.log.append("%.2f s  末端星焰燃烧  r=%dpx" % [frame*DT,roundi(float(sim.plan.orbit.radius))])
		if record and not laser:
			for b in sim.shots:
				if b.tone=="purple" and not noted.has("fusion") and sim.fusions>0:
					noted.fusion = true
					sample.log.append("%.2f s   融合   %.1f 伤害" % [frame*DT,b.damage])
					sample.log.append("%.2f s   紫弹射程  %.0f px" % [frame*DT,b.base_range])
				if b.has("center"):
					if b.center not in sample.rings:
						sample.rings.append(b.center)
						if sample.rings.size()==1:
							sample.log.append("%.2f s  星焰燃烧区  r=%dpx" % [frame*DT,roundi(float(sim.plan.orbit.radius))])
					continue
				if b.source>=0:
					continue
				if not b.trail.is_empty() and b.trail[-1]!=b.p:
					sample.colors.append(b.tone)
					sample.lines.append(PackedVector2Array([b.trail[-1],b.p]))
				if b.index>0 and not noted.has(b.index):
					noted[b.index] = true
					var title := Pattern.title(b.steps[b.index-1])
					sample.log.append("%.2f s  %s   ·   %d px/s   %.1f 伤害" % [frame*DT,title,b.v.length(),b.damage])
		if not laser and sim.shots.is_empty():
			break
	if record and laser:
		for line in sim.beam.paths:
			sample.lines.append(line.points)
		sample.log.append("%.2f s  光束满蓄  100%%" % sim.plan.charge)
	sample.orbit = sim.plan.orbit
	sample.hp = sim.hp.duplicate()
	for hp in sample.hp:
		sample.damage += sim.MAX_HP-hp
	sample.hits = sim.hits
	sample.fusions = sim.fusions
	sim.free()
	return sample

static func compare(spec: Dictionary, model:=0, patrol:=false, aim:=Vector2.RIGHT) -> Array:
	var results := []
	for mode in MODES:
		for laser in [false,true]:
			var board = baseline(model,laser)
			if mode!="单装":
				board.grid[2] = mode
			var error := board.install(1,spec)
			if error!="":
				results.append({"mode":mode,"model":model,"laser":laser,"error":error})
				continue
			var result := run(board,false,patrol,aim)
			results.append({"mode":mode,"model":model,"laser":laser,"fusions":result.fusions,"damage":snappedf(result.damage,0.01),"peak":result.peak})
	return results
