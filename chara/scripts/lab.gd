extends Node2D

const Circuit = preload("res://scripts/circuit.gd")
const FIELD := Rect2(48, 126, 726, 470)
const Display = preload("res://scripts/instruments.gd")
const MINT := Display.MINT
const GOLD := Color("ffc263")
const RED := Color("ff646e")
const INK := Display.BASE
const PAPER := Color("e7f4ff")
const DIM := Display.DIM
const CAP := 120
const TARGETS := [Vector2(548,361), Vector2(606,292), Vector2(664,470)]
const MAX_HP := 75.0
const BLAST_RADIUS := 92.0
const Beam = preload("res://scripts/beam.gd")
var beam := Beam.new()
var beam_time := 0.0
var fuel_used := 0.0
var beam_ratio := 0.0
var beam_width := 0.0
var beam_power := 0.0
var proc_wait := [0.0,0.0,0.0]
var bursts := []
var stored := {}
var board := Circuit.new()
var plan: Dictionary
var inside := false
var selected := 1
var selected_gun := 3
var ammo := 8
var reload_left := 0.0
var reload_duration := 0.0

var tip := ""
var targets := TARGETS.duplicate()
var pickups: Array[Dictionary] = []
var rewards := 0
const Fusion = preload("res://scripts/fusion.gd")
var fusions := 0
var pair_id := 0
var standby_world := {}
var simulation := false
var last_drop := ""
var drop_timer := 0.0
var shot_clock := -1.0
var blocked_click := false
var pilot := Vector2(199,361)
var aim := Vector2.RIGHT
var shots: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var hp := [MAX_HP,MAX_HP,MAX_HP]
var reboot := [0.0,0.0,0.0]
var flash := [0.0,0.0,0.0]
var cooldown := 0.0
var editing := false
var hits := 0
var destroyed := 0
var elapsed := 0.0
var status := "准备就绪"
var font := SystemFont.new()

func weapon_button(index: int) -> Rect2:
	return Rect2(37+168*index,76,158,34)

func _ready() -> void:
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_title("过载回路 0.9")
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	plan = board.compile_plan()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: switch_weapon(0)
			KEY_2: switch_weapon(1)
			KEY_TAB: modify("pause")
			KEY_ESCAPE: modify("back" if inside else "play")
			KEY_X, KEY_U:
				var key_action := "remove" if event.keycode==KEY_X else "upgrade"
				shortcut(key_action,get_global_mouse_position())
			KEY_C: modify("core")
			KEY_F:
				if not editing:
					start_reload()
			KEY_Q: modify("back" if inside else "open")
			KEY_R: modify("rotate")
			KEY_G: modify("roll")
			KEY_P: modify("power")
			KEY_DELETE, KEY_BACKSPACE: modify("remove")
			KEY_T: reset_lab()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				blocked_click = false
				return
			blocked_click = not FIELD.has_point(get_global_mouse_position())
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			var action: String = $CircuitPanel.action_at(get_global_mouse_position())
			if action == "":
				return
			if event.button_index == MOUSE_BUTTON_RIGHT:
				if action.begins_with("slot:") and not inside and action!="slot:0":
					selected = int(action.get_slice(":",1))
					modify("rotate")
			else:
				modify(action)

func shortcut(action: String, mouse: Vector2) -> void:
	var hovered: String = $CircuitPanel.action_at(mouse)
	if hovered.begins_with("slot:"):
		var index := int(hovered.get_slice(":",1))
		if inside:
			selected_gun = index
		elif index>0:
			selected = index
		else:
			return
	modify(action)

func switch_weapon(index: int) -> void:
	if index==board.model:
		return
	stop_beam()
	stored[board.model] = {"board":board,"ammo":ammo,"fuel":fuel_used,
		"cool":cooldown,"reload":reload_left,"duration":reload_duration}
	if not stored.has(index):
		var other := Circuit.new(index)
		other.owned = board.owned
		stored[index] = {"board":other,"ammo":other.compile_plan().capacity,"fuel":0.0,
			"cool":0.0,"reload":0.0,"duration":0.0}
	var state: Dictionary = stored[index]
	standby_world = plan.rule if plan.rule.get("scope","")=="world" else {}
	board = state.board
	plan = board.compile_plan()
	ammo = state.ammo
	cooldown = state.cool
	fuel_used = state.fuel
	reload_left = state.reload
	reload_duration = state.duration
	tip = "已切换至"+Circuit.GUN_NAMES[index]+"，两把枪分别保留配置。"
	shot_clock = -1
	status = "武器已切换"

func modify(action: String) -> void:
	if action.begins_with("weapon:"):
		switch_weapon(int(action.get_slice(":",1)))
		return
	stop_beam()
	tip = ""
	board.reason = ""
	var slot := selected_gun if inside else selected
	if action.begins_with("core:"):
		board.core = int(action.get_slice(":",1))
	elif action.begins_with("slot:"):
		var i := int(action.get_slice(":",1))
		if inside:
			selected_gun = i
		elif i == 0:
			modify("open")
			return
		else:
			selected = i
	elif action.begins_with("part:"):
		var part := action.get_slice(":",1)
		if board.equip(inside,slot,part):
			tip = board.HELP[part]
	else:
		match action:
			"open":
				inside = true
				editing = true
			"back": inside = false
			"play":
				inside = false
				editing = false
			"pause":
				inside = false
				editing = not editing
			"roll": board.random_build(inside)
			"core":
				board.core = (board.core+1)%board.CORE_NAMES.size()
				tip = "%s核心  %d W   基础换弹 %.1f 秒" % [board.CORE_NAMES[board.core],board.limit(),board.RELOAD[board.core]]
			"upgrade":
				if board.upgrade(inside,slot):
					tip = "已升级为 Ⅱ 级。" if board.upgraded(inside,slot) else "已还原为 Ⅰ 级。"
			"power":
				board.unlimited = not board.unlimited
				tip = "电力不限，仍须使用已获得的组件。" if board.unlimited else "已恢复两层共用供电上限。" 
			"rotate":
				if not inside:
					board.rotate_slot(selected)
			"remove": board.equip(inside,slot,"")
	plan = board.compile_plan()
	ammo = mini(ammo,plan.capacity)
	shot_clock = -1
	if board.reason != "":
		tip = board.reason

func reset_lab() -> void:
	targets = TARGETS.duplicate()
	elapsed = 0.0
	shot_clock = -1
	hp = [MAX_HP,MAX_HP,MAX_HP]
	reboot = [0.0,0.0,0.0]
	flash = [0.0,0.0,0.0]
	fusions = 0
	hits = 0
	destroyed = 0
	shots.clear()
	drop_timer = 0
	stop_beam()
	fuel_used = 0
	bursts.clear()
	proc_wait.fill(0.0)
	reload_left = 0
	ammo = plan.capacity
	sparks.clear()
	pilot = Vector2(199,361)
	cooldown = 0.0
	status = "实验区已重置"

func patrol_targets() -> void:
	for j in targets.size():
		if hp[j]>0:
			var radius := 14.0 if j==0 else 46.0
			targets[j] = TARGETS[j] + Vector2(0,sin(elapsed*1.3+j*PI)*radius)

func _physics_process(dt: float) -> void:
	if editing:
		return
	elapsed += dt
	if shot_clock >= 0:
		shot_clock += dt
	drop_timer = maxf(0,drop_timer-dt)
	patrol_targets()
	collect_drops(dt)
	var move := Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
	var next := (pilot + move.normalized()*dt*260).clamp(FIELD.position+Vector2.ONE*20, FIELD.end-Vector2.ONE*20)
	for pos in targets:
		if next.distance_to(pos) < 43:
			next = pos + pos.direction_to(next)*43
	pilot = next
	for i in TARGETS.size():
		flash[i] = maxf(0.0, flash[i]-dt)
		if reboot[i] > 0:
			reboot[i] -= dt
			if reboot[i] <= 0:
				hp[i] = MAX_HP
	advance_weapon(dt)
	var mouse := get_global_mouse_position()
	var aiming := FIELD.has_point(mouse) and pilot.distance_to(mouse)>1
	if aiming:
		aim = pilot.direction_to(mouse)
	var trigger := aiming and board.can_fire() and not blocked_click and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if plan.laser:
		if trigger and cooldown<=0 and reload_left<=0:
			sustain_beam(dt)
		else:
			stop_beam()
	elif trigger:
		fire()
	advance_shots(dt)
	for i in range(sparks.size()-1,-1,-1):
		var s := sparks[i]
		s.p += s.v * dt
		s.life -= dt
		if s.life <= 0:
			sparks.remove_at(i)

func start_reload() -> void:
	if (ammo < plan.capacity or fuel_used>0) and reload_left<=0:
		stop_beam()
		reload_duration = plan.reload
		reload_left = reload_duration

func advance_weapon(dt: float) -> void:
	cooldown = maxf(0.0,cooldown-dt)
	if reload_left>0:
		reload_left = maxf(0.0,reload_left-dt)
		if reload_left<0.00001:
			reload_left = 0
			ammo = plan.capacity
			fuel_used = 0
	for j in proc_wait.size():
		proc_wait[j] = maxf(0,proc_wait[j]-dt)
	for i in range(bursts.size()-1,-1,-1):
		bursts[i].time -= dt
		if bursts[i].time<=0:
			bursts.remove_at(i)

func fire() -> void:
	if plan.laser or editing or not board.can_fire() or cooldown>0 or reload_left>0:
		return
	if ammo<plan.cost:
		start_reload()
		return
	var damage: float = plan.damage
	if plan.first and ammo==plan.capacity:
		damage += 5
	if plan.last and ammo<2*plan.cost:
		damage += 10
	ammo -= plan.cost
	fuel_used = 0
	if ammo<plan.cost:
		start_reload()
	cooldown = plan.interval
	shot_clock = 0.0
	for ray in plan.rays:
		var origin: Vector2 = pilot + aim*26 + aim.orthogonal()*ray.y
		var direction := aim.rotated(ray.x)
		if plan.tone=="dual":
			pair_id += 1
			for side in [-1,1]:
				var spec: Dictionary = plan.duplicate()
				spec.tone = "red" if side<0 else "blue"
				spec.pair = pair_id
				var muzzle: Vector2 = origin+direction.orthogonal()*side*26
				if FIELD.has_point(muzzle):
					var v: Vector2 = (direction*104-direction.orthogonal()*side*26).normalized()
					launch(muzzle,v*plan.speed,spec,damage)
		elif FIELD.has_point(origin):
			launch(origin,direction*plan.speed,plan,damage)
	status = "出膛 × %d" % (plan.rays.size()*(2 if plan.tone=="dual" else 1))

func stop_beam() -> void:
	if beam_time>0:
		status = "激光已收束"
		beam.paths.clear()
		beam.contacts.clear()
		beam_time = 0
		beam_ratio = 0
		beam_width = 0
		beam_power = 0

func sustain_beam(dt: float) -> void:
	if editing or not plan.laser or not board.can_fire() or reload_left>0 or ammo<=0:
		stop_beam()
		return
	var used := minf(dt,ammo*Circuit.SECONDS_PER_ROUND-fuel_used)
	beam_time += used
	# 以按住时长决定蓄能，碰撞点只截断几何路径。
	beam_ratio = minf(1.0,(beam_time+0.0000001)/plan.charge)
	beam_width = lerpf(1.5,10.0,beam_ratio)
	beam_power = lerpf(0.25,1.0,beam_ratio)
	beam.trace(plan,pilot,aim,beam_ratio,targets,hp,FIELD)
	var dps: float = plan.dps
	if plan.first and ammo==plan.capacity:
		dps += 10.0
	if plan.last and ammo==1:
		dps += 20.0
	for contact in beam.contacts:
		var j: int = contact.target
		if hp[j]<=0:
			continue
		var amount: float = dps*contact.scale*beam_power*used
		apply_damage(j,amount)
		if beam_ratio>=1.0 and proc_wait[j]<=0.000001:
			proc_wait[j] = 0.45
			hits += 1
			on_hit(j,contact.dir,dps*contact.scale*0.45,plan.armed,plan.blast)
	status = "蓄能 %d%%    输出 %d%%" % [roundi(beam_ratio*100),roundi(beam_power*100)]
	fuel_used += used
	while fuel_used>=Circuit.SECONDS_PER_ROUND-0.000001 and ammo>0:
		fuel_used = maxf(0,fuel_used-Circuit.SECONDS_PER_ROUND)
		ammo -= 1
	if ammo==0:
		start_reload()

# 每发弹共用不可变的步骤快照，各自推进进度。分裂弹只继承剩余步骤。
func launch(origin: Vector2, velocity: Vector2, spec: Dictionary, damage:=15.0, source:=-1) -> void:
	if shots.size() >= CAP:
		return
	shots.append({"p":origin,"v":velocity,"steps":spec.get("steps",[]),"index":0,
		"tone":spec.get("tone",""),"pair":spec.get("pair",0),"rule":spec.get("rule",{}),
		"gun_id":spec.get("model",-1),"module_id":spec.get("module_id",""),"bounces":0,
		"base_range":spec.get("reach",spec.get("distance",400.0)),"hit_wait":{},
		"star":spec.get("star",false),"orbit":spec.get("orbit",{}),
		"delay":Circuit.INTERVAL,"damage":damage,"source":source,"armed":spec.get("armed",false),"blast":spec.get("blast",0),
		"life":spec.get("life",Circuit.LIFETIME),"remaining":spec.get("distance",Circuit.SPEED*Circuit.LIFETIME),
		"trail":[],"effect":0.0,"pierce":spec.get("pierce",0),"seen":[],"tracking":false})

func split_shot(b: Dictionary, angles: Array=[0.0,-0.25,0.25]) -> void:
	var velocity: Vector2 = b.v
	b.v = velocity.rotated(angles[0])
	for i in range(1,angles.size()):
		if shots.size() >= CAP:
			return
		# 分支沿用当前剩余时间、射程、属性与时序，不会重新开始计时。
		var child := b.duplicate()
		child.trail = []
		child.hit_wait = b.hit_wait.duplicate()
		child.seen = b.seen.duplicate()
		child.v = velocity.rotated(angles[i])
		shots.append(child)

func process_chip(b: Dictionary) -> void:
	var chip: Variant = b.steps[b.index]
	b.index += 1
	b.delay += Circuit.INTERVAL
	b.effect = 0.16
	if chip is Dictionary:
		match chip.op:
			"turn": b.v = b.v.rotated(deg_to_rad(chip.degrees))
			"speed": b.v = b.v.normalized()*Circuit.speed_after(b.v.length(),chip)
			"split":
				b.damage *= chip.ratio
				split_shot(b,Circuit.Pattern.offsets(int(chip.count),chip.angle))
		return
	match chip:
		"加速", "加速Ⅱ", "减速", "重弹":
			b.v = b.v.normalized()*Circuit.speed_after(b.v.length(),chip)
			if chip=="重弹":
				b.damage += 4
				b.remaining -= Circuit.HEAVY_PENALTY
		"分裂","分裂Ⅱ":
			b.damage *= (9.0 if chip=="分裂Ⅱ" else 7.0)/15.0
			split_shot(b)
		"索敌", "索敌Ⅱ":
			if chip=="索敌Ⅱ":
				b.tracking = true
			retarget(b)
		"偏折": b.v = b.v.rotated(deg_to_rad(20))

func retarget(b: Dictionary) -> void:
	var best := INF
	var heading: Vector2 = b.v.normalized()
	for j in targets.size():
		if hp[j]<=0 or j in b.seen:
			continue
		var dist: float = b.p.distance_squared_to(targets[j])
		if dist<best and dist>0.01:
			best = dist
			heading = b.p.direction_to(targets[j])
	b.v = heading*b.v.length()

func apply_damage(j: int, damage: float) -> void:
	if hp[j]<=0:
		return
	hp[j] = maxf(0.0,hp[j]-damage)
	flash[j] = 0.07
	if hp[j]<=0.00001:
		hp[j] = 0
		defeat(j)

func on_hit(j: int, direction: Vector2, damage: float, armed: bool, blast: int) -> void:
	if blast>0:
		bursts.append({"p":targets[j],"time":0.25})
		for i in targets.size():
			if targets[i].distance_to(targets[j])<=BLAST_RADIUS:
				apply_damage(i,damage*0.4*blast)
	if armed:
		for angle in [-0.85,0.0,0.85]:
			launch(targets[j],direction.rotated(angle)*Circuit.SPEED,{},damage,j)

func strike(j: int, point: Vector2, direction: Vector2, damage: float, armed: bool, blast: int) -> void:
	apply_damage(j,damage)
	hits += 1
	for k in (0 if simulation else (18 if hp[j]==0 else 6)):
		sparks.append({"p":point,"v":Vector2.RIGHT.rotated(randf()*TAU)*randf_range(52,225),"life":randf_range(0.12,0.29)})
	on_hit(j,direction,damage,armed,blast)
	status = "命散触发" if armed else "命中  /  伤害 %.1f" % damage

func defeat(index: int) -> void:
	destroyed += 1
	reboot[index] = 2.3
	if simulation:
		return
	var pool := Circuit.FLIGHT_PARTS # 枪械配件不可重复装配，只掉落可叠加的弹道模块。
	var part: String = "加速" if rewards==0 else pool.pick_random()
	rewards += 1
	pickups.append({"p":targets[index],"life":0.45,"kind":part})

func collect_drops(dt: float) -> void:
	for i in range(pickups.size()-1,-1,-1):
		var loot := pickups[i]
		loot.life -= dt
		if loot.life > 0:
			continue
		loot.p = loot.p.move_toward(pilot,dt*800)
		if loot.p.distance_to(pilot)<14:
			last_drop = loot.kind
			board.owned[last_drop] += 1
			drop_timer = 2.4
			pickups.remove_at(i)

# 消亡事件只执行一次。环绕弹没有原弹的终结动作，不会递归生成。
func end_shot(index: int) -> void:
	var b := shots[index]
	shots.remove_at(index)
	var op: Dictionary = b.orbit
	if op.is_empty():
		return
	var count := mini(int(op.count),CAP-shots.size())
	for k in count:
		var phase := TAU*k/count-PI/2.0
		var p: Vector2 = b.p+Vector2.from_angle(phase)*op.radius
		launch(p,Vector2.RIGHT,{"star":true,"life":op.seconds},b.damage*op.ratio)
		var child: Dictionary = shots.back()
		child.center = b.p
		child.phase = phase
		child.radius = op.radius
		child.omega = TAU*op.rpm/60.0

func advance_orbit(i: int, b: Dictionary, dt: float) -> void:
	b.phase += b.omega*minf(b.life,dt)
	b.p = b.center+Vector2.from_angle(b.phase)*b.radius
	b.life -= dt
	if FIELD.has_point(b.p):
		for j in targets.size():
			if hp[j]>0 and j not in b.seen and b.p.distance_to(targets[j])<=26:
				b.seen.append(j)
				var tangent := Vector2.from_angle(b.phase+PI/2.0)
				strike(j,b.p,tangent,b.damage,false,0)
	if b.life<=0.000001:
		shots.remove_at(i)

func advance_shots(dt: float) -> void:
	for i in range(shots.size()-1,-1,-1):
		var b := shots[i]
		b.trail.append(b.p)
		if b.trail.size()>(18 if b.tone!="" else 8):
			b.trail.pop_front()
		if b.has("center"):
			advance_orbit(i,b,dt)
			continue
		if b.tracking:
			retarget(b)
		var speed: float = b.v.length()
		var step := minf(dt,minf(b.life,b.remaining/speed))
		b.p += b.v * step
		b.life -= step
		b.remaining -= speed*step
		b.effect = maxf(0,b.effect-dt)
		if b.tone!="":
			Fusion.reflect(b,FIELD)
			for j in b.hit_wait:
				b.hit_wait[j] -= dt
		if not FIELD.has_point(b.p):
			shots.remove_at(i)
			continue
		b.delay -= step
		if b.delay <= 0.000001 and b.life>0.000001 and b.remaining>0.001 and b.index < b.steps.size():
			process_chip(b)
		var expired: bool = b.life<=0.000001 or b.remaining<=0.001
		var collided := false
		for j in targets.size():
			if hp[j]<=0 or b.source==j or b.p.distance_to(targets[j])>24:
				continue
			if b.tone!="":
				if b.hit_wait.get(j,0.0)<=0.000001:
					b.hit_wait[j] = 0.3
					strike(j,b.p,b.v.normalized(),b.damage,b.armed,b.blast)
				continue
			if j in b.seen:
				continue
			b.seen.append(j)
			strike(j,b.p,b.v.normalized(),b.damage,b.armed,b.blast)
			if b.pierce>0:
				b.pierce -= 1
				continue
			end_shot(i)
			collided = true
			break
		if expired and not collided:
			end_shot(i)
	Fusion.resolve(self)

func _process(_dt: float) -> void:
	queue_redraw()
	$CircuitPanel.queue_redraw()

func label(p: Vector2, value: String, size: int, color: Color) -> void:
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720),INK)
	for i in 3:
		var x := 38+i*12
		draw_line(Vector2(x,66),Vector2(x+11,36),MINT,7)
	label(Vector2(94,62),"过载回路",29,PAPER)
	
	label(Vector2(232,58),"电力  %d / %s W" % [board.power(),"∞" if board.unlimited else str(board.limit())],16,MINT if board.can_fire() else RED)
	label(Vector2(566,58),"命中  %03d     击破  %02d" % [hits,destroyed],18,PAPER)
	draw_rect(FIELD.grow(11),Display.PANEL)
	Display.grid(self,FIELD,36)
	for pos in targets:
		draw_circle(pos,46,Color("192B39",0.48))
		for k in 4:
			draw_arc(pos,46,k*PI/2.0+0.09,(k+1)*PI/2.0-0.09,14,Color("325065"),2)
	label(Vector2(73,161),"LAB   01     /     巡逻靶机",15,DIM)
	for k in 5:
		draw_line(Vector2(366,225+k*65),Vector2(366,251+k*65),Color("314858"),3)
	label(Vector2(72,575),"状态    "+status,15,DIM)
	if drop_timer>0:
		label(Vector2(485,575),"回收    "+last_drop+" ×1    已入库",16,GOLD)
	Display.beam(self,beam.paths,beam.contacts,beam_width,beam_time)
	for burst in bursts:
		var t: float = burst.time/0.25
		draw_circle(burst.p,BLAST_RADIUS,Color(GOLD,t*0.16))
		draw_arc(burst.p,BLAST_RADIUS*(1-t*t),0,TAU,48,Color(GOLD,t),3,true)
	for loot in pickups:
		draw_rect(Rect2(loot.p-Vector2.ONE*10,Vector2.ONE*20),INK)
		draw_rect(Rect2(loot.p-Vector2.ONE*9,Vector2.ONE*18),GOLD,false,2)
		label(loot.p+Vector2(-16,-18),loot.kind,15,GOLD)
	for i in TARGETS.size():
		draw_target(i)
	for b in shots:
		if b.has("center") and not FIELD.has_point(b.p):
			continue
		var color := GOLD if b.source>=0 or b.armed else MINT
		if b.v.length()>Circuit.SPEED+1:
			color = Color("6bcaff")
		if b.star:
			color = GOLD
		if b.tone!="":
			color = Fusion.COLORS[b.tone]
		var last: Vector2 = b.p
		for k in range(b.trail.size()-1,-1,-1):
			if FIELD.has_point(b.trail[k]) and FIELD.has_point(last):
				if b.tone!="":
					var t: float = float(k+1)/b.trail.size()
					draw_line(last,b.trail[k],Color(color,t*0.50),3+10*t,true)
					draw_line(last,b.trail[k],Color(color,t*0.85),2.4,true)
				else:
					draw_line(last,b.trail[k],Color(color,(k+1)*0.1),4)
			last = b.trail[k]
		if b.effect>0:
			draw_circle(b.p,18-b.effect*70,Color(color,b.effect*4),false,1.8)
		if b.star:
			var size := 7.0 if b.has("center") else 13.0
			draw_circle(b.p,size*1.35,Color(GOLD,0.15))
			draw_colored_polygon(Circuit.Pattern.star_points(b.p,size,b.get("phase",elapsed*4.0)),GOLD)
			draw_circle(b.p,size*0.28,PAPER)
			continue
		draw_circle(b.p,4+minf(b.damage/5.0,4),color)
		draw_circle(b.p,3,PAPER)
	for s in sparks:
		draw_line(s.p,s.p-s.v*0.035,GOLD,3)
	draw_pilot()
	var mag := "弹匣  %02d / %02d" % [ammo,plan.capacity]
	if reload_left>0:
		mag = "装填中  %.1f s" % reload_left
	label(Vector2(401,57),mag,17,GOLD)
	var progress: float = 1.0-reload_left/reload_duration if reload_left>0 else (ammo-fuel_used/Circuit.SECONDS_PER_ROUND)/plan.capacity
	var unit: float = 138.0/plan.capacity
	for j in plan.capacity:
		var meter := Rect2(401+j*unit,64,unit-1.5,5)
		draw_rect(meter,Display.GRID)
		meter.size.x *= clampf(progress*plan.capacity-j,0,1)
		draw_rect(meter,GOLD)
	if editing:
		draw_rect(FIELD,Color(INK,0.65))
		if not inside:
			draw_rect(Rect2(248,325,326,68),INK)
			label(Vector2(295,368),"改装中    /    TAB 继续",23,MINT)
	for index in 2:
		var box := weapon_button(index)
		var active: bool = index==board.model
		draw_rect(box,Color("18413D") if active else Display.PANEL)
		if active:
			draw_rect(Rect2(box.position,Vector2(3,box.size.y)),MINT)
		label(box.position+Vector2(10,23),"%d   %s  /  %s" % [index+1,Circuit.GUN_NAMES[index],"重击" if index==0 else "高速"],15,MINT if active else DIM)
	var mode := ("实体弹  %d 发 / 次" % plan.cost) if not plan.laser else "持续光束  %.1f s / 匣" % (plan.capacity*Circuit.SECONDS_PER_ROUND)
	label(Vector2(394,99),mode+("     %.1f 伤害/秒" % plan.dps if plan.laser else "     %d 基伤" % plan.damage),16,DIM)
	label(Vector2(36,663),"WASD  移动     左键  射击     F  换弹     Tab  暂停改装     T  重置",17,PAPER)
	label(Vector2(36,695),"Q  整枪改装       X  快拆       U  升降级       C  核心       P  电力       G  随机",15,DIM)

func draw_target(i: int) -> void:
	var p: Vector2 = targets[i]
	if hp[i] == 0:
		draw_arc(p,21,0,TAU*reboot[i]/2.3,36,DIM,3)
		return
	Display.target(self,p,24,hp[i],flash[i]>0)

func draw_pilot() -> void:
	draw_circle(pilot+Vector2(0,6),21,Color(INK,0.65))
	draw_arc(pilot,27,0,TAU,40,Color(MINT,0.35),1.5)
	draw_set_transform(pilot,aim.angle())
	draw_rect(Rect2(-17,-12,27,24),INK)
	draw_rect(Rect2(-10,-17,13,34),PAPER)
	draw_rect(Rect2(-13,-11,22,22),PAPER)
	draw_rect(Rect2(-4,-9,12,18),Color("204055"))
	draw_rect(Rect2(3,-7,4,14),MINT)
	draw_rect(Rect2(9,-5,21,10),DIM)
	draw_rect(Rect2(14,-2,17,4),MINT)
	draw_rect(Rect2(-20,-7,5,14),MINT)
	if plan.laser:
		draw_rect(Rect2(19,-8,11,16),Color("365e86"))
		draw_rect(Rect2(26,-6,5,12),MINT)
	if cooldown>0.19:
		draw_circle(Vector2(34,0),6,GOLD)
	draw_set_transform(Vector2.ZERO)
