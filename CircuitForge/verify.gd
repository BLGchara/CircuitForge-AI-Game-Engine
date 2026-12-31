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
	big.watts = 64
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
	var Presets = load(OS.get_environment("FORGE_DIR")+"/presets.gd")
	var presets: Array = Presets.builtins()
	check(presets.size()>=15,"curated linkage presets loaded")
	for entry in presets:
		check(Pattern.validate(entry.spec)=="","preset valid: "+entry.spec.name)
		for laser in [false,true]:
			var pb = bench.baseline(0,laser)
			check(pb.install(1,entry.spec)=="","preset installs: "+entry.spec.name)
			var pr: Dictionary = bench.run(pb,true)
			check(pr.frames.size()>1,"preset simulates: "+entry.spec.name)
	# v0.95 20 动作与 7 步（6 玩法 + 1 外观）无头校验与实测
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
	check_engine_upgrade()
	check_canvas.call_deferred()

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

const Forge = preload("res://scripts/nl_forge.gd")
const Display = preload("res://scripts/instruments.gd")
const Beam = preload("res://scripts/beam.gd")

func check_engine_upgrade() -> void:
	var zones := [
		{"op":"zone","trigger":"trail","element":"ice","effect":"slow","radius":34,"seconds":2,"power":0.4},
		{"op":"zone","trigger":"trail","element":"void","effect":"pull","radius":34,"seconds":2,"power":0.4},
		{"op":"zone","trigger":"end","element":"volt","effect":"shock","radius":60,"seconds":2,"power":0.4}]
	var motions := [{"op":"motion","style":"wave","freq":2,"amp":24},
		{"op":"motion","style":"spiral","freq":3,"amp":12},{"op":"motion","style":"boomerang","freq":2,"amp":24}]
	var utilities := [{"op":"utility","kind":"turret","seconds":3,"power":0.35},
		{"op":"utility","kind":"convert_shots","seconds":3,"power":0.35}]
	var statuses := [{"op":"status","kind":"chill","seconds":2,"strength":0.3},
		{"op":"status","kind":"burn","seconds":2,"strength":0.3},{"op":"status","kind":"vuln","seconds":2,"strength":0.3}]
	var gameplay := zones + motions + utilities + statuses + [{"op":"damage","mult":1.8}]
	var base := {"op":"visual","shape":"ring","accent":"none","palette":"ice","trail_fx":"sparks","scale":0.8,"spin":1.2}
	var custom := Forge._visual_step("fist","gold","none","sparks",1.55)
	var spec := {"name":"双层","steps":gameplay + [base, custom],"watts":64}
	check(Pattern.validate(spec) == "", "12 + 2 / 64 W")
	check(Pattern.validate({"name":"外观","steps":[base,custom],"watts":1}) == "", "pure layers")
	var bad := spec.duplicate()
	bad.watts = 65
	check(Pattern.validate(bad) != "", "65 W")
	for steps in [gameplay + [{"op":"wait"}], [base,base,base], [zones[0],zones[0]], [motions[0],motions[0]],
			[statuses[0],statuses[0]], [utilities[0],utilities[0]], [{"op":"damage","mult":1},{"op":"damage","mult":1}],
			zones + [zones[0].merged({"effect":"dot"},true)], statuses + [statuses[0].merged({"kind":"poison"},true)],
			[{"op":"nova","count":7,"ratio":0.3},{"op":"trail","tone":"dual"}]]:
		bad = spec.merged({"steps":steps}, true)
		check(Pattern.validate(bad) != "", "step, duplicate or branch limit")
	for value in [[0.1,0.5],[1.234,1.23],[3.001,3.0]]:
		bad.steps = [{"op":"damage","mult":value[0]}]
		var fixed: Dictionary = Pattern.clamp_spec(bad).spec
		check(is_equal_approx(fixed.steps[0].mult, value[1]) and Pattern.validate(fixed) == "", "damage clamping")
	check_geometry(custom)
	var board := Circuit.new()
	board.unlimited = true
	board.clear_layer(false)
	var before := board.compile_plan()
	check(board.install(1,spec) == "", "full installation")
	var plan := board.compile_plan()
	check(is_equal_approx(plan.damage, before.damage * 1.8) and is_equal_approx(plan.dps, before.dps * 1.8)
			and is_equal_approx(plan.damage_mult,1.8), "projectile + laser damage multiplier")
	check(plan.zones == zones and plan.statuses == statuses and plan.motions == motions and plan.utilities == utilities
			and plan.visuals == [base, custom] and plan.shot_scale == 0.8 and plan.child_visual == custom, "full compiled arrays")
	for pair in [["zone","zones"],["status","statuses"],["motion","motions"],["utility","utilities"],["visual","visuals"]]:
		check(plan[pair[0]] == plan[pair[1]][0], "singular compatibility " + pair[0])
	check(is_equal_approx(Circuit.shot_hit_radius(plan), 4.8) and Circuit.shot_hit_radius({}) == 6.0
			and is_equal_approx(Circuit.shot_hit_radius({"visual":{"scale":0.1}}),4.5), "shot radius bounds")
	var arena_script := preload("res://scripts/arena.gd")
	var enemy_grid := arena_script.EnemyGrid.new()
	enemy_grid.insert_enemy(0,Vector2(178,200),10.0)
	enemy_grid.insert(1,Vector2(178,200),10.0 + 7.0)
	check(enemy_grid.bucket(Vector2(159,200)) == [0,1], "normal and knockback grid padding")
	check_runtime(plan)
	check_forge()

func check_geometry(custom: Dictionary) -> void:
	if "--preview" in OS.get_cmdline_user_args():
		var sheet := Image.create(256,192,false,Image.FORMAT_RGBA8)
		sheet.fill(Color("303947"))
		var index := 0
		for key in Forge.CUSTOM_SHAPES:
			var layer := Forge._visual_step(key,"","none","none",1)
			var baked := Display._bake_visual_image(layer)
			sheet.blend_rect(baked,Rect2i(0,0,64,64),Vector2i(index%4, index/4)*64)
			index += 1
		sheet.resize(768,576,Image.INTERPOLATE_NEAREST)
		print("ATLAS ", Marshalls.raw_to_base64(sheet.save_png_to_buffer()))
	var circle := {"kind":"circle","tone":"main","x":0,"y":4,"r":2,"mirror_y":true}
	var spec := {"name":"边界","watts":1,"steps":[custom.duplicate(true)]}
	var vis: Dictionary = spec.steps[0]
	vis.erase("primitives")
	check(Pattern.validate(spec) != "", "missing geometry")
	var nine := []
	nine.resize(9)
	nine.fill(circle)
	for parts in [[], nine, [circle.merged({"x":13}, true)], [circle.merged({"tone":"#ff0011"}, true)],
			[circle.merged({"x":INF}, true)], [circle.merged({"y":NAN}, true)], [circle.merged({"mirror_y":1},true)],
			[circle.merged({"rot":1})], [circle.merged({"unknown":1})], [{"kind":"path","tone":"main"}],
			[{"kind":"poly","tone":"core","pts":[[0,0],[1,0],[1,1],[0,1],[0,2],[0,3],[0,4],[0,5],[1,6]]}],
			[{"kind":"poly","tone":"core","pts":[[0,0],[1,0],[0,"1"]]}], [{"kind":"poly","tone":"core","pts":[[0,0],[1,0]]}],
			[{"kind":"rect","tone":"core","x":0,"y":0,"w":1.2,"h":4,"rot":3.16}],
			[{"kind":"capsule","tone":"rim","x":0,"y":0,"r":8,"len":2}]]:
		vis.primitives = parts
		check(Pattern.validate(spec) != "" and Pattern.validate(Pattern.clamp_spec(spec).spec) != "", "malformed vector")
	vis.primitives = [circle]
	vis.label = "矢量\n图元一二三四五六"
	check(Pattern.validate(spec) != "" and Pattern.validate(Pattern.clamp_spec(spec).spec) == "", "sanitized label")
	vis.label = "镜像"
	var img := Display._bake_visual_image(vis)
	check(img.get_size() == Vector2i(64,64) and img.get_pixel(32,23).a > 0.99 and img.get_pixel(32,40).a > 0.99
			and img.get_pixel(0,0).a == 0.0 and img.get_pixel(32,32).a == 0.0, "mirrored centers and transparent gap")
	check(img.get_pixel(36,23).r < img.get_pixel(32,23).r and img.get_pixel(37,23).a > 0.0
			and img.get_pixel(37,23).a < 0.92, "outline + smooth alpha")
	var tex := Display.get_custom_visual_texture(vis)
	check(tex != null and tex.get_width() == 64 and tex == Display.get_custom_visual_texture(vis.duplicate(true)), "headless cache hit")
	for i in 65:
		vis.primitives = [circle.merged({"x":float(i)/4.0 - 8.0},true)]
		Display.get_custom_visual_texture(vis)
	check(Display._custom_prim_tex_cache.size() == 64, "bounded texture cache")
	for key in Forge.CUSTOM_SHAPES:
		var prototype: Dictionary = Forge.CUSTOM_SHAPES[key]
		var result := Forge.parse(prototype.label)
		check(result.ok and result.spec.steps[0].primitives == prototype.primitives and Pattern.validate(result.spec) == "", "prototype " + key)
		if result.ok:
			var layer: Dictionary = result.spec.steps[0]
			check(Display.get_custom_visual_texture(layer) != null and Display._bake_visual_image(layer).get_used_rect().size.x > 20, "baked " + key)

func check_runtime(plan: Dictionary) -> void:
	var lab = load("res://scenes/lab.tscn").instantiate()
	lab.simulation = true
	lab.plan = plan
	var origin := Vector2(300,300)
	var velocity := Vector2(200,0)
	lab.launch(origin,velocity,plan)
	var shot: Dictionary = lab.shots[0]
	check(shot.zones == plan.zones and shot.utilities.size() == 2 and shot.motions.size() == 3 and shot.visuals == [plan.visual] and shot.child_visual == plan.child_visual, "launch trait arrays")
	var displacement := Vector2.ZERO
	for motion in plan.motions:
		var single := shot.duplicate(true)
		single.motions = []
		single.motion = motion
		Circuit.advance_shot(single,0.05)
		displacement += single.p - origin
	Circuit.advance_shot(shot,0.05)
	check(Circuit.returning_shot(shot) and shot.p.is_equal_approx(origin + displacement - velocity * 0.1), "one forward movement plus three offsets")
	shot.p = origin + Vector2(43,0)
	lab.events.trail(lab, shot, origin)
	check(lab.events.zones.size() == 2 and is_equal_approx(shot.zone_distance,1.0), "shared stride spawns both trails")
	lab.events.impact(lab,shot,"hit",10)
	lab.events.impact(lab,shot,"end",10)
	check(lab.events.zones.size() == 3 and lab.events.turrets.size() == 1 and lab.ripples.size() == 1, "end zone, utilities once")
	lab.events.reset()
	lab.ripples.clear()
	var trace := Beam.new()
	trace.tips.append({"complete":true,"p":origin,"scale":1.0})
	var override := {"zones":[plan.zone],"zone":plan.zones[-1]}
	check(Circuit.Events.traits(override, "zone")[0].trigger == "end", "legacy single-slot replacement")
	lab.events.beam_events(lab,trace,plan,10)
	check(lab.events.zones.size() == 3 and lab.events.turrets.size() == 1 and lab.ripples.size() == 1, "all beam effects")
	lab.events.reset()
	trace.paths.append({"points":PackedVector2Array([origin, origin + Vector2(1000,0)])})
	var long_beam := {"zones":plan.zones.duplicate(true)}
	long_beam.zones[2].trigger = "trail"
	lab.events.beam_events(lab,trace,long_beam,10)
	for op in long_beam.zones:
		check(lab.events.zones.any(func(z): return z.effect == op.effect), "long beam retains " + op.effect)
	Circuit.split_shot_into(lab.shots,shot,[0.0,0.4],8,2)
	check(lab.shots[1].visuals == [plan.child_visual] and shot.visual == plan.child_visual and lab.shots[1].shot_scale == 1.55 and lab.shots[1].motions == plan.motions, "split arrays")
	lab.shots.clear()
	for tone in ["red","blue"]:
		var spec := plan.merged({"tone":tone,"pair":1,"rule":{"scope":"pair","contact":"body","gain":1.5,"range_scale":2}}, true)
		lab.launch(origin,velocity,spec)
		lab.shots[-1].trail = [origin - velocity * 0.01]
	Circuit.resolve_fusions(lab)
	var purple: Dictionary = lab.shots[0]
	check(lab.shots.size() == 1 and purple.tone == "purple" and purple.zones == plan.zones and purple.motions == plan.motions
			and purple.visuals == [plan.visual] and purple.child_visual == plan.child_visual and purple.utilities == plan.utilities and purple.shot_scale == 0.8 and purple.zone == plan.zone, "fusion arrays")
	lab.plan = lab.board.compile_plan()
	lab.events.reset()
	lab.targets = [origin,Vector2(500,300),Vector2(550,300)]
	for test in [[1.0,24.0,true],[1.0,25.0,false],[1.55,25.0,true],[0.75,23.0,false]]:
		lab.shots.clear()
		lab.hp = [75.0,0.0,0.0]
		lab.launch(origin + Vector2(-1,test[1]),velocity,{"shot_scale":test[0]})
		lab.advance_shots(0.005)
		check((lab.hp[0] < 75.0) == test[2], "real scaled target distance " + str(test))
	lab.free()

func check_forge() -> void:
	var compound := Forge.parse("沿途寒冰路径，牵引路径，终点雷池，范围大一点，持久一点，回旋和蛇形和螺旋，召唤浮游炮和转化敌弹，威力2倍")
	check(compound.ok and compound.spec.steps.size() == 9 and compound.spec.steps[0].radius > 34 and compound.spec.steps[1].seconds > 2
			and compound.spec.steps[2].trigger == "end" and compound.spec.steps[-1].mult == 2, "multi-event prompt " + compound.get("error",""))
	for pair in [["高伤",1.6],["超高伤",2.2],["省电一点",0.75],["伤害1.8倍",1.8]]:
		var result := Forge.parse(pair[0])
		check(result.ok and is_equal_approx(result.spec.steps[0].mult,pair[1]), "damage wording " + pair[0])
	var big := Forge.parse("超大光环叠加金色拳头")
	var small := Forge.parse("小巧猫爪")
	var normal := Forge.parse("猫爪")
	var crystal := Forge.parse("大子弹")
	check(big.ok and big.spec.steps.size() == 2 and big.spec.steps[0].shape == "ring" and big.spec.steps[1].label == "铁拳"
			and big.recipe.size_watts == 4 and big.watts > normal.watts, "two stages, scale priced once")
	check(small.ok and small.recipe.size_watts == -1 and small.spec.steps[0].scale == 0.8 and normal.watts == 4, "small discount and floor")
	check(crystal.ok and crystal.spec.steps[0].shape == "crystal" and crystal.spec.steps[0].scale == 1.4, "implicit crystal")
	var high := {"name":"密集","watts":4,"steps":[{"op":"split","count":9,"angle":1,"ratio":1.0}]}
	var approved := Forge.audit_spec(high)
	check(approved.ok and approved.single_ratio > 3.1 and approved.watts > 16 and approved.watts <= 64, "price high DPS without old rejection")
	high.steps.append({"op":"damage","mult":3.0})
	var over := Forge.audit_spec(high)
	check(over.audit_status == "overpowered" and over.unclamped_watts > 64 and over.tuned_audit.ok and over.tuned_spec.steps[1].mult < 3, "64W tuning")
	for laser in [false,true]:
		var board := Circuit.new()
		board.innate_laser = laser
		board.bonus_watts = 64
		var last := ""
		for i in 32:
			var prompt := Forge._creative_prompt(i,laser)
			var syn := Forge.synthesize_for_board(board,i)
			check(syn.ok and syn.prompt == prompt and syn.prompt != last and Pattern.validate(syn.spec) == "", "ECHO " + prompt + " " + syn.get("error",""))
			last = syn.get("prompt","")

# 实际 CanvasItem 绘制入口。无头驱动只验证指令提交与缓存复用，不测 GPU 帧率。
class DrawProbe extends Node2D:
	var visuals: Array
	var draws := 0
	var elapsed_usec := 0

	func _draw() -> void:
		var start := Time.get_ticks_usec()
		for i in 240:
			var p := Vector2(32 + 52 * (i % 20), 32 + 52 * (i / 20))
			Display.draw_custom_bullet_layers(self, p, Vector2.RIGHT, 15.0, visuals, 0.5, true)
			draws += 1
		elapsed_usec = Time.get_ticks_usec() - start
		Display.draw_custom_bullet_layers(self, Vector2(24,24), Vector2.UP, 10.0,
			[Forge._visual_step("ring","jade","halo","none",1.2),visuals[0]], 0.5)

func check_canvas() -> void:
	var probe := DrawProbe.new()
	probe.visuals = [Forge._visual_step("fist","gold","none","none",1.2), Forge._visual_step("rocket","ice","none","none",1.0)]
	for layer in probe.visuals:
		Display.get_custom_visual_texture(layer)
	var size_before := Display._custom_prim_tex_cache.size()
	root.add_child(probe)
	await process_frame
	await process_frame
	check(probe.draws >= 240 and Display._custom_prim_tex_cache.size() == size_before, "240 cached two-layer CanvasItem draws")
	if "--preview" in OS.get_cmdline_user_args():
		print("240 x 2 cached CPU submission: ",probe.elapsed_usec," us")
	probe.free()
	print("Module checks ",total," / failures ",failed)
	quit(1 if failed else 0)
