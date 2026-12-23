extends RefCounted

const I = preload("res://scripts/instruments.gd")
const Pattern = preload("res://scripts/pattern.gd")
const Fusion = preload("res://scripts/fusion.gd")
const Circuit = preload("res://scripts/circuit.gd")
const AREA := Rect2(493,125,749,231)
const SPEEDS := [1.0,0.5,0.25,2.0]
const BASELINES := ["当前电路","折线  /  实体","折线  /  激光","星弧  /  实体","星弧  /  激光"]
var app
var index := 0
var rate := 1
var patrol := false
var aim := Vector2.RIGHT
var old := false
var running := true
var cursor := 0.0
var zoom := 1.0
var offset := Vector2.ZERO
var selector := OptionButton.new()
var timebar := HSlider.new()
var go: Button
var speed: Button
var compare: Button
var mode: Button
var reset: Button
var replay: Button
var model := 0
var laser := false
var current := {}

func _init(host):
	app = host
	app.place(selector,621,80,182,34)
	app.style_text(selector,15,I.TEXT)
	app.style_text(selector.get_popup(),15,I.TEXT)
	for name in BASELINES:
		selector.add_item(name)
	selector.add_theme_stylebox_override("normal",app.box(I.GRID,Color("3F546A")))
	selector.item_selected.connect(select_baseline)
	selector.tooltip_text = "基准只影响预览。折线和星弧均使用裸枪，试制件安装在第一格。"
	mode = app.button("固定靶",812,80,102,34,change_targets)
	mode.tooltip_text = "切换静止三靶和实战巡逻轨迹。靶机在一轮内不复活。"
	compare = app.button("看原装",924,80,107,34,swap)
	reset = app.button("重置瞄准",1041,80,105,34,reset_aim)
	replay = app.button("重播",1155,80,87,34,restart)
	go = app.button("暂停",493,365,80,32,pause)
	speed = app.button("0.5×",581,365,75,32,cycle_speed)
	app.place(timebar,674,365,392,32)
	timebar.min_value = 0
	timebar.step = 1
	timebar.focus_mode = Control.FOCUS_NONE
	timebar.value_changed.connect(scrub)
	timebar.drag_started.connect(stop)
	timebar.tooltip_text = "拖动定位帧，播放以 60 Hz 采样"
	for key in ["grabber_area","grabber_area_highlight","slider"]:
		var bg := StyleBoxFlat.new()
		bg.bg_color = I.MINT if key!="slider" else Color("3A4C61")
		bg.set_content_margin_all(2)
		bg.set_corner_radius_all(2)
		timebar.add_theme_stylebox_override(key,bg)
	var canvas := Control.new()
	app.place(canvas,493,125,749,231)
	canvas.mouse_default_cursor_shape = Control.CURSOR_CROSS
	canvas.gui_input.connect(click_at)
	enable(false)

func enable(on:bool) -> void:
	for b in [go,speed,replay,compare]:
		b.disabled = not on
	timebar.editable = on
	if not on:
		current = {}
		timebar.set_value_no_signal(0)

func select_baseline(which:int) -> void:
	index = which
	selector.select(which)
	recalculate()

func recalculate() -> void:
	var frozen := not current.is_empty() and not running
	var frame := cursor
	app.evaluate()
	if frozen and not current.is_empty():
		scrub(frame)

func baseline():
	var board
	if index==0:
		board = app.lab.board.copy_board()
	else:
		var kind := 0 if index<=2 else 1
		board = app.bench.baseline(kind,index%2==0)
	model = board.model
	laser = board.gun.has("激光")
	selector.set_item_text(0,"当前 · "+Circuit.GUN_NAMES[app.lab.board.model]+(" 激光" if app.lab.board.gun.has("激光") else " 实体"))
	return board

func change_targets() -> void:
	patrol = not patrol
	mode.text = "巡逻靶" if patrol else "固定靶"
	recalculate()

func reset_aim() -> void:
	aim = Vector2.RIGHT
	recalculate()

func click_at(event:InputEvent) -> void:
	if current.is_empty() or not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	var d:Vector2 = event.position+AREA.position-pt(current.origin)
	if d.length()>5:
		aim = d.normalized()
		recalculate()

func configure() -> void:
	enable(true)
	old = false
	compare.text = "看原装"
	var bounds: Rect2 = app.candidate.bounds.merge(app.original.bounds)
	bounds = bounds.grow(38)
	zoom = minf(1.47,minf(647.0/bounds.size.x,221.0/bounds.size.y))
	offset = AREA.get_center()-bounds.get_center()*zoom
	load_run()

func load_run() -> void:
	current = app.original if old else app.candidate
	timebar.max_value = current.frames.size()-1
	restart()

func swap() -> void:
	var was_running := running
	var frame := cursor
	old = not old
	compare.text = "看试制" if old else "看原装"
	load_run()
	cursor = minf(frame,timebar.max_value)
	timebar.set_value_no_signal(cursor)
	if not was_running:
		stop()

func stop() -> void:
	running = false
	go.text = "播放"

func pause() -> void:
	if running:
		stop()
	else:
		if cursor>=timebar.max_value:
			cursor = 0
		running = true
		go.text = "暂停"

func restart() -> void:
	cursor = 0
	running = true
	go.text = "暂停"
	timebar.set_value_no_signal(0)
	app.ui.queue_redraw()

func cycle_speed() -> void:
	rate = (rate+1)%SPEEDS.size()
	speed.text = str(SPEEDS[rate]).trim_suffix(".0")+"×"

func scrub(frame:float) -> void:
	stop()
	cursor = clampf(frame,0,timebar.max_value)
	timebar.set_value_no_signal(cursor)
	app.ui.queue_redraw()

func tick(dt:float) -> void:
	if not running or current.is_empty():
		return
	cursor += minf(dt,0.1)*60*SPEEDS[rate]
	if cursor>timebar.max_value+14:
		cursor = 0
	timebar.set_value_no_signal(minf(cursor,timebar.max_value))
	app.ui.queue_redraw()

func pt(p:Vector2) -> Vector2:
	return p*zoom+offset

func draw_dots(c:Control, frame:Dictionary, seconds:float) -> void:
	for dot in frame.dots:
		var p := pt(dot[0])
		var col:Color = Fusion.COLORS.get(dot[2],I.GOLD if dot[3] else I.MINT)
		var trail:PackedVector2Array = dot[1]
		var last := p
		for j in range(trail.size()-1,-1,-1):
			var prev := pt(trail[j])
			if AREA.has_point(prev) and AREA.has_point(last):
				var f := float(j+1)/trail.size()
				c.draw_line(prev,last,Color(col,0.18*f),f*(11 if dot[2]!="" else 8),true)
				c.draw_line(prev,last,Color(col,0.9*f),3.2*f,true)
			last = prev
		var r := clampf(6.0*zoom,4.0,7.5)
		I.glow(c,p,r,col)
		if dot[3]:
			c.draw_colored_polygon(Pattern.star_points(p,r*(1.35 if dot[5] else 2),dot[4] if dot[5] else seconds*4),col)
		else:
			c.draw_circle(p,r*0.8,col)
		c.draw_circle(p,r*0.36,Color.WHITE)
		if dot[6]>0:
			c.draw_circle(p,15-dot[6]*45,Color(col,dot[6]*4.0),false,1.3,true)

func draw_frame(c:Control) -> void:
	I.grid(c,AREA,31)
	if current.is_empty():
		app.txt(540,242,app.install_error if app.install_error!="" else "调整完成后点击「校验试射」更新轨迹",17,I.GOLD,660)
		return
	var i := mini(int(cursor),current.frames.size()-1)
	var moment := i/60.0
	var frame:Dictionary = current.frames[i]
	var pilot := pt(current.origin)
	var facing:Vector2 = current.aim
	c.draw_dashed_line(pilot,pilot+facing*minf(110,zoom*90),Color(I.DIM,0.55),1.0,4)
	var taken := 0.0
	for j in frame.hp.size():
		var pos := pt(frame.targets[j])
		var flash := false
		if i>0:
			flash = current.frames[maxi(i-4,0)].hp[j]>frame.hp[j]
		var r := 24*zoom
		I.target(c,pos,r,frame.hp[j],flash,moment)
		taken += 75-frame.hp[j]
		if frame.hp[j]<75:
			var dmg_x := minf(pos.x+r+14,1176)
			I.pill(c,Rect2(dmg_x-6,pos.y-22,56,20),Color("1B150E",0.88),Color(I.GOLD,0.45))
			app.txt(dmg_x,pos.y-7,"−%.1f" % (75-frame.hp[j]),13,I.GOLD)
	for burst in frame.bursts:
		var radius: float = app.lab.BLAST_RADIUS*zoom*(1-burst.time/0.25)
		var v := pt(burst.p)
		var area := AREA.grow(-radius)
		if area.has_point(v):
			c.draw_circle(v,maxf(2,radius),Color(I.GOLD,0.75*burst.time/0.25),false,2,true)
		else:
			for arc in 60:
				var a := v+Vector2.from_angle(arc*TAU/60)*radius
				var b := v+Vector2.from_angle((arc+1)*TAU/60)*radius
				if AREA.has_point(a) and AREA.has_point(b):
					c.draw_line(a,b,Color(I.GOLD,0.75*burst.time/0.25),2,true)
	I.beam(c,frame.paths,frame.contacts,frame.width,moment,offset,zoom)
	draw_dots(c,frame,moment)
	var delta := facing.orthogonal()
	var points := PackedVector2Array([pilot+facing*17,pilot-facing*11+delta*10,pilot-facing*6,pilot-facing*11-delta*10])
	I.glow(c,pilot,10.0,I.CYAN if laser else I.MINT)
	c.draw_arc(pilot,18,facing.angle()+0.6,facing.angle()+TAU-0.6,30,I.MINT,1.5,true)
	c.draw_colored_polygon(points,I.MINT)
	c.draw_circle(pilot,3.2,I.FIELD)
	# 画布四角半透明 HUD 胶囊，避免与轨迹重叠
	var tag: String = "原装对照" if old else app.draft.name
	var tl_txt := tag+"  /  "+("激光" if laser else "实体弹")
	var tl_w := clampf(app.lab.font.get_string_size(tl_txt,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+26.0,118.0,210.0)
	I.pill(c,Rect2(501,132,tl_w,24),Color("09131F",0.86),Color(I.GOLD if old else I.MINT,0.42))
	app.txt(513,149,tl_txt,13,I.GOLD if old else I.TEXT,190)
	I.pill(c,Rect2(501,325,84,22),Color("09131F",0.82),I.GRID)
	app.txt(515,340,"点击瞄准",12,I.DIM)
	var tr_txt := ("蓄能 %3d%%" % roundi(frame.ratio*100)) if laser else "在场 %02d 颗" % frame.count
	I.pill(c,Rect2(1118,132,114,24),Color("09131F",0.86),Color(I.MINT,0.38))
	app.txt(1131,149,tr_txt,13,I.MINT)
	I.pill(c,Rect2(1106,325,126,24),Color("19150E",0.86),Color(I.GOLD,0.45))
	app.txt(1119,342,"已扣血 %5.1f" % taken,13,I.GOLD)
	I.pill(c,Rect2(1078,366,164,30),Color("0D1724"),I.GRID)
	c.draw_string(app.lab.font,Vector2(1078,386),"%05.2f  /  %05.2f s" % [moment,timebar.max_value/60],HORIZONTAL_ALIGNMENT_CENTER,164,14,I.TEXT)
	# 四枚核心指标卡片
	var delta_dmg: float = app.candidate.damage - app.original.damage
	var dmg_col := I.MINT if delta_dmg > 0.05 else (I.RED if delta_dmg < -0.05 else I.GOLD)
	var kpi_labels := ["总伤害  原装 → 试制","理论射程" if laser else "主弹射程","峰值数量","电路总功耗"]
	var kpi_vals := ["%.1f → %.1f" % [app.original.damage,app.candidate.damage],"%d px" % roundi(current.reach),"%d 支" % current.peak,"%d W" % current.watts]
	var kpi_cols := [dmg_col,I.CYAN,I.TEXT,I.GOLD]
	for k in 4:
		var tile := Rect2(493+k*189,405,180,46)
		I.rounded_box(c,tile,Color("0D1724"),I.GRID,7,1.0,true)
		app.txt(tile.position.x+12,tile.position.y+17,kpi_labels[k],12,I.DIM)
		app.txt(tile.position.x+12,tile.position.y+38,kpi_vals[k],18,kpi_cols[k])

func paint() -> void:
	var c:Control = app.ui
	app.txt(495,102,"弹道回放",18,I.TEXT)
	draw_frame(c)
	app.txt(495,503,"组合试射",18,I.TEXT)
	I.pill(c,Rect2(710,484,154,24),Color("112031"),Color(I.BLUE,0.38))
	c.draw_string(app.lab.font,Vector2(710,501),Circuit.GUN_NAMES[model]+"  /  裸枪基准",HORIZONTAL_ALIGNMENT_CENTER,154,13,I.BLUE)
	app.txt(910,503,("光路位置" if laser else "执行采样")+("  /  原装" if old else "  /  试制"),18,I.TEXT)
	if app.report.is_empty() or (app.refresh_at==0 and (app.tested=="" or app.tested!=app.editor.text)):
		return
	I.rounded_box(c,Rect2(491,514,372,24),Color("0C1520"),I.GRID,5,1.0)
	for k in 4:
		app.txt([500,582,684,798][k],530,["组合","齐射一次","激光 2 s","峰值"][k],13,I.DIM)
	var max_dmg := 1.0
	for row in app.report:
		if not row.has("error"):
			max_dmg = maxf(max_dmg,row.damage)
	for k in 5:
		var a:Dictionary = app.report[k*2]
		var b:Dictionary = app.report[k*2+1]
		var y := 561+29*k
		if k%2==1:
			c.draw_rect(Rect2(491,y-19,372,27),Color("111D2B",0.65))
		c.draw_line(Vector2(491,y-20),Vector2(863,y-20),Color(I.GRID,0.6))
		app.txt(500,y,("＋" if k else "")+a.mode,14,I.TEXT)
		if not a.has("error"):
			c.draw_rect(Rect2(582,y-13,clampf(a.damage/max_dmg*76.0,4.0,76.0),15),Color(I.BLUE,0.14))
		app.txt(584,y,"超载" if a.has("error") else "%.1f" % a.damage,14,I.GOLD if a.has("error") else I.BLUE)
		if not b.has("error"):
			c.draw_rect(Rect2(684,y-13,clampf(b.damage/max_dmg*76.0,4.0,76.0),15),Color(I.MINT,0.14))
		app.txt(686,y,("不适用" if Pattern.needs_projectile(app.draft) else "超载") if b.has("error") else "%.1f" % b.damage,14,I.DIM if b.has("error") else I.MINT)
		app.txt(804,y,str(maxi(a.get("peak",0),b.get("peak",0))),14,I.TEXT)
	if current.is_empty():
		return
	var n := mini(6,current.log.size())
	if n==0:
		app.txt(912,555,"本次没有计时动作",14,I.DIM)
	if n>1:
		c.draw_line(Vector2(917,534),Vector2(917,534+25*(n-1)),Color("2E4C61"),1.6)
	for k in n:
		var entry:String = current.log[k]
		var active:bool = (current.frames[mini(int(cursor),current.frames.size()-1)].ratio>=1.0 if laser else (cursor/60>=entry.get_slice(" ",0).to_float()))
		var y := 534+25*k
		if active:
			I.rounded_box(c,Rect2(906,y-11,336,22),Color(I.MINT,0.08),Color(I.MINT,0.22),5,1.0)
			c.draw_circle(Vector2(917,y),6.0,Color(I.MINT,0.22))
		c.draw_circle(Vector2(917,y),3.8,I.MINT if active else Color("495D72"))
		app.txt(931,y+5,entry,13,I.TEXT if active else I.DIM,304)
	if n<=4:
		var stats := "光头 %d px/s  ·  满蓄 %.1f 伤害/秒" % [current.speed*Circuit.HEAD_SCALE,current.dps] if laser else "初速 %d px/s  ·  基伤 %d  ·  %s" % [current.speed,current.base_damage,("巡逻" if patrol else "固定三靶")]
		I.pill(c,Rect2(908,636,334,26),Color("0C1622"),I.GRID)
		app.txt(920,654,stats,13,I.BLUE)
	if n<6:
		app.txt(912,683,"设计位置，实际以碰撞为准" if laser else "按 60 Hz 采样  ·  时间单位为秒",12,I.DIM)
