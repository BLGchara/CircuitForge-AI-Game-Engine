extends SceneTree
const Pattern = preload("res://scripts/pattern.gd")
const Circuit = preload("res://scripts/circuit.gd")
var total := 0
var failed := 0

func check(ok: bool, title: String) -> void:
	total += 1
	if not ok:
		failed += 1
		printerr(title)

func _initialize() -> void:
	var bench = load(OS.get_environment("FORGE_DIR")+"/bench.gd")
	var split := {"op":"split","count":5,"angle":60,"ratio":0.3}
	var design := {"name":"星雨","watts":4,"steps":[split,{"op":"seek"}]}
	for bad in [null,{},[],true,"",{"steps":[]}]:
		check(Pattern.validate(bad)!="","bad top")
	for steps in [[split,split],[{"op":"other"}],[{"op":"speed","factor":INF}],
			[{"op":"speed","factor":0}],[{"op":"blast"},{"op":"blast"}],
			[{"op":"seek","extra":true}],[{"op":"split","count":2.5,"angle":40,"ratio":0.5}],
			[{"op":"turn","degrees":182}],[],[1],[{"op":2}]]:
		var bad: Dictionary = design.duplicate(true)
		bad.steps = steps
		check(Pattern.validate(bad)!="","unknown or invalid action")
	var board := Circuit.new()
	var prev := board.grid.duplicate()
	check(board.install(0,design)!="" and board.grid==prev,"locked")
	check(board.install(10,design)!="" and board.grid==prev,"offline")
	board.upgrade(false,1)
	var big := design.duplicate(true)
	big.watts = 18
	check(board.install(1,big)!="" and board.upgraded(false,1) and board.grid==prev,"overload rolls back")
	check(board.install(1,design)=="" and board.power()==8 and board.available("分裂")==1,"cost and inventory")
	check(board.install(2,design)!="","one per board")
	var result: Dictionary = bench.run(board,true)
	check(is_equal_approx(result.damage,22.5) and result.peak==5,"split damage")
	check(result.log.size()==3 and "0.60" in result.log[2],"downstream order")
	var before := board.compile_plan()
	design.steps[0].ratio = 0.6
	check(before.steps[0].ratio==0.3 and board.design.steps[0].ratio==0.3,"snapshot isolated")
	var comparison: Array = bench.compare(board.design)
	check(comparison.size()==10 and comparison==bench.compare(board.design),"repeatable")
	check(comparison[0].damage==22.5 and comparison[1].damage>0 and comparison[1].peak==5,"both weapons")
	check(comparison[8].damage>comparison[0].damage,"splash")
	var curve := {"name":"曲线","watts":6,"steps":[{"op":"turn","degrees":-40},{"op":"speed","factor":1.3},{"op":"wait"},{"op":"heavy"},{"op":"blast"},{"op":"seek"}]}
	var alt := Circuit.new(1)
	check(alt.install(1,curve)=="","mixed laser")
	check(bench.run(alt,true).lines.size()>0,"bent paths")
	check(board.install(1,curve)=="" and bench.run(board,true).log.size()>=4,"mixed bullets")
	check(board.equip(false,1,"") and board.power()==4,"remove")
	var stars := {"name":"星环","watts":4,"steps":[{"op":"star"},{"op":"ammo","cost":2},
		{"op":"orbit","count":5,"radius":52,"rpm":90,"seconds":1.2,"ratio":0.3}]}
	board = Circuit.new()
	check(board.install(1,stars)=="" and board.compile_plan().steps==["加速"] and int(board.compile_plan().seek)==1,"attributes do not consume slots")
	check(alt.install(1,stars)=="","star orbit and ammo now work on laser")
	var laser_short: Dictionary = bench.run(alt,true)
	var wide_stars: Dictionary = stars.duplicate(true)
	wide_stars.steps[2].radius = 68
	alt.install(1,wide_stars)
	var laser_wide: Dictionary = bench.run(alt,true)
	check(laser_short.rings.size()>0 and laser_wide.damage>laser_short.damage,"laser star ring sweeps neighboring targets")
	var short: Dictionary = bench.run(board,true)
	stars.steps[2].radius = 68
	board.install(1,stars)
	var wide: Dictionary = bench.run(board,true)
	print("Radii 52 / 68: ",short.damage," / ",wide.damage)
	check(wide.damage>short.damage and wide.rings.size()>=1,"burn zone hits neighboring targets")
	var sim = load("res://scenes/lab.tscn").instantiate()
	sim.simulation = true
	sim.board = board
	sim.plan = board.compile_plan()
	sim.reset_lab()
	sim.fire()
	check(sim.ammo==6 and sim.shots.size()==1 and sim.shots[0].star,"star costs two")
	for frame in 100:
		sim.advance_shots(1.0/60)
		if sim.shots.size()==1 and sim.shots[0].get("burn_zone",false):
			break
	check(sim.shots.size()==1 and sim.shots[0].get("burn_zone",false) and sim.hits>=1,"hit creates burning star-flame zone")
	var zone: Dictionary = sim.shots[0]
	check(absf(float(zone.radius)-68.0)<0.01 and zone.star and zone.orbit.is_empty() and float(zone.max_life)>=2.4,"burn zone radius, extended duration, and no recursion")
	var phase0: float = float(zone.phase)
	for frame in 10:
		sim.advance_shots(1.0/60)
	check(absf((float(sim.shots[0].phase)-phase0)-PI/2)<0.001,"90 rpm flame vortex rotation")
	for frame in 140:
		sim.advance_shots(1.0/60)
	check(sim.shots.size()==1 and sim.shots[0].get("burn_zone",false),"burn zone persists beyond 2.4s")
	for frame in 14:
		sim.advance_shots(1.0/60)
	check(sim.shots.is_empty(),"burn zone expiration")
	sim.reset_lab()
	sim.ammo = 1
	sim.fire()
	check(sim.ammo==1 and sim.shots.is_empty() and sim.reload_left>0,"no partial fire")
	sim.reset_lab()
	sim.launch(Vector2(90,220),Vector2.RIGHT*200,{"star":true,"orbit":stars.steps[2]})
	for frame in 120:
		sim.advance_shots(1.0/60)
	check(sim.shots.size()==1 and sim.shots[0].get("burn_zone",false) and sim.hits==0,"timeout without collision creates burn zone")
	sim.free()
	var Fusion = preload("res://scripts/fusion.gd")
	for mode in Fusion.MODES:
		for scope in Fusion.SCOPES:
			var combo := {"name":"红蓝","watts":6,"steps":[{"op":"trail","tone":"dual"},
				{"op":"fusion","contact":mode,"scope":scope,"gain":1.5,"range_scale":3}]}
			var gun := Circuit.new()
			check(gun.install(1,combo)=="","fusion install")
			var run: Dictionary = bench.run(gun,true)
			check(run.fusions==1 and run.damage==75,"trigger "+mode+" / "+scope)
	var lfusion := {"name":"紫光","watts":6,"steps":[{"op":"trail","tone":"dual"},
		{"op":"fusion","contact":"cross","scope":"pair","gain":1.5,"range_scale":3}]}
	var lgun = bench.baseline(0,true)
	check(lgun.install(1,lfusion)=="","laser fusion install")
	var lrun_par: Dictionary = bench.run(lgun,true,false,Vector2.RIGHT)
	check(lrun_par.fusions==0,"unfocused parallel red-blue laser does not auto-fuse straight ahead")
	var lrun_bank: Dictionary = bench.run(lgun,true,false,Vector2(0.82,-0.57).normalized())
	check(lrun_bank.fusions==1,"diagonal bank-shot reflection fuses parallel red-blue into super purple beam")
	lgun.owned["收束"] = 1
	lgun.equip(true,2,"收束")
	var lrun: Dictionary = bench.run(lgun,true)
	check(lrun.fusions==1 and lrun.damage>0,"focused red-blue laser fusion creates purple beam")
	var has_purple := false
	for p in lrun.frames[-1].paths:
		if p.get("tone","")=="purple":
			has_purple = true
	check(has_purple,"purple fused laser rendered")
	var a := {"gun_id":0,"pair":1,"module_id":"a","p":Vector2(4,0),"trail":[Vector2(-4,0)]}
	var b := {"gun_id":1,"pair":2,"module_id":"b","p":Vector2(0,40),"trail":[Vector2(0,-24),Vector2(0,24)]}
	check(Fusion.compatible(a,b,"world") and not Fusion.compatible(a,b,"gun"),"different guns")
	check(not Fusion.compatible(a,b,"module") and not Fusion.compatible(a,b,"pair"),"different modules and pairs")
	check(Fusion.contact(a,b,"cross")!=null and Fusion.contact(a,b,"body")==null,"crossing trails without body hit")
	a.p = Vector2(5,0)
	a.trail = [Vector2(8,0)]
	check(Fusion.contact(a,b,"cross")==null and Fusion.contact(a,b,"touch")!=null,"only touches trail")
	var ric = load("res://scenes/lab.tscn").instantiate()
	ric.simulation = true
	ric.plan = ric.board.compile_plan()
	ric.hp = [0,0,0]
	ric.launch(Vector2(370,300),Vector2.RIGHT*240,{"tone":"purple","life":5.01,"distance":1200},45)
	for frame in 299:
		ric.advance_shots(1.0/60)
	check(ric.shots.size()==1 and ric.shots[0].bounces==2 and is_equal_approx(ric.shots[0].remaining,4.0),"two bounces")
	ric.advance_shots(1.0/60)
	check(ric.shots.is_empty(),"distance budget")
	ric.free()
	check_replays(bench,stars)
	var Dialogs = load(OS.get_environment("FORGE_DIR")+"/dialogs.gd")
	var presets: Array = Dialogs.builtins()
	check(presets.size()>=15,"curated linkage presets loaded")
	for entry in presets:
		check(Pattern.validate(entry.spec)=="","preset valid: "+entry.spec.name)
		for laser in [false,true]:
			var pb = bench.baseline(0,laser)
			check(pb.install(1,entry.spec)=="","preset installs: "+entry.spec.name)
			var pr: Dictionary = bench.run(pb,true)
			check(pr.frames.size()>1,"preset simulates: "+entry.spec.name)
	# v0.95 工作台 20 动作与 7 步（6 玩法 + 1 外观）同步校验与实测
	var seven_step := {
		"name": "七步剑阵",
		"watts": 8,
		"steps": [
			{"op": "nova", "count": 4, "ratio": 0.35},
			{"op": "bounce", "count": 2},
			{"op": "pierce", "count": 2},
			{"op": "zone", "trigger": "hit", "element": "ice", "effect": "slow", "radius": 44, "seconds": 2.0, "power": 0.35},
			{"op": "status", "kind": "vuln", "seconds": 2.5, "strength": 0.3},
			{"op": "motion", "style": "wave", "amp": 24, "freq": 2.5},
			{"op": "visual", "shape": "sword", "accent": "aura_arc", "palette": "jade", "trail_fx": "ribbon", "scale": 1.1, "spin": 0.0}
		]
	}
	check(Pattern.validate(seven_step) == "", "v0.95 7-step 20-op spec valid")
	var b7 = bench.baseline(0, false)
	check(b7.install(1, seven_step) == "", "v0.95 7-step spec installs")
	var r7: Dictionary = bench.run(b7, true)
	check(r7.frames.size() > 1 and r7.damage > 0.0, "v0.95 7-step spec simulates with damage")
	var main_src: String = FileAccess.get_file_as_string(OS.get_environment("FORGE_DIR") + "/main.gd")
	for op_tag in ["\"visual\":", "\"zone\":", "\"status\":", "\"motion\":", "\"utility\":", "\"nova\":", "\"bounce\":", "\"pierce\":"]:
		check(main_src.contains(op_tag), "v0.95 main.gd form supports " + op_tag)
	var viewer_src: String = FileAccess.get_file_as_string(OS.get_environment("FORGE_DIR") + "/viewer.gd")
	check(viewer_src.contains("draw_custom_bullet") and viewer_src.contains("merge_stacks"), "v0.95 viewer.gd renders visual bullets and burn merge")
	print("Module checks ",total," / failures ",failed)
	quit(1 if failed else 0)

func check_replays(bench,stars:Dictionary) -> void:
	var prism := {"name":"棱镜","watts":4,"steps":[{"op":"split","count":3,"angle":42,"ratio":0.45}]}
	for model in [0,1]:
		for laser in [false,true]:
			var base = bench.baseline(model,laser)
			var clone = base.copy_board()
			check(clone.install(1,prism)=="" and base.grid[1]=="","baseline isolation")
			var shot:Dictionary = bench.run(clone,true)
			var frames:Array = shot.frames
			check(shot.model==model and shot.laser==laser and shot.peak==3,"model and barrel")
			check(shot.speed==(240 if model else 200) and shot.base_damage==(12 if model else 15),"model defaults")
			check(frames[0].hp==[75.0,75.0,75.0] and frames[-1].hp==shot.hp and shot.damage>0,"independent health snapshots")
			if laser:
				check(shot.reach==(360 if model else 300) and frames.size()==121,"two second beam")
				check(frames[0].paths.is_empty() and is_equal_approx(frames[36].ratio,0.5),"charging")
				check(frames[7].paths.size()==1 and frames[8].paths.size()==4,"progressive split at prism")
				var mid_paths: Array = frames[20].paths
				var c_len: float = mid_paths[1].points[0].distance_to(mid_paths[1].points[-1])
				var s_len: float = mid_paths[2].points[0].distance_to(mid_paths[2].points[-1])
				check(mid_paths[2].growing and absf(s_len/c_len-1.3)<0.03,"side rays lance at 1.3x speed")
				check(frames[72].paths[0].split and frames[72].paths[0].depth==0,"prism joint")
				var hues := []
				for path in frames[72].paths.slice(1):
					hues.append(path.hue)
				check(-1.0 in hues and 1.0 in hues and 0.0 in hues,"three directions")
			else:
				check(frames[11].dots.size()==1 and frames[12].dots.size()==3,"split on tick twelve")
				check(frames[0].dots[0][1].is_empty() and frames[-1].dots.is_empty(),"immutable trails and expiry")
				var miss:Dictionary = bench.run(clone,true,false,Vector2.UP)
				check(miss.damage==0 and miss.frames[1].dots[0][0].y<miss.frames[0].dots[0][0].y,"custom aim")
				var patrol:Dictionary = bench.run(clone,true,true)
				check(patrol.frames[1].targets!=patrol.frames[12].targets and frames[1].targets==frames[12].targets,"target modes")
		var report:Array = bench.compare(prism,model)
		check(report.size()==10 and report.all(func(row): return row.model==model),"model in all combinations")
	var star_gun = bench.baseline(0,false)
	check(star_gun.install(1,stars)=="","star setup")
	var ring:Dictionary = bench.run(star_gun,true)
	check(ring.frames[45].dots.size()==1 and not ring.frames[45].dots[0][5] and ring.frames[61].dots.size()==1 and ring.frames[61].dots[0][5] and ring.frames[150].dots.size()==1 and ring.frames[-1].dots.is_empty(),"timed extended burn zone")
	check(ring.frames[61].dots[0][0]==ring.frames[62].dots[0][0] and ring.frames[61].dots[0][4]!=ring.frames[62].dots[0][4],"stationary burn zone rotates flame phase")
