extends Node2D

const Display = preload("res://scripts/instruments.gd")
const MINT := Display.MINT
const GOLD := Color("ffc263")
const TEXT := Color("e0ebf6")
const DIM := Color("99b1c4")
const LINE := Display.GRID
const DARK := Display.FIELD
const BLUE := Color("6bcaff")
@onready var lab = get_parent()

func cell(i: int) -> Vector2:
	if lab.inside:
		return Vector2(951+i%3*118,125+((i/3+3)%4)*58)
	return Vector2(880+(i%4)*105,137+(i/4)*80)

func cell_box(i: int) -> Rect2:
	var half := Vector2(53,24) if lab.inside else Vector2(40,31)
	return Rect2(cell(i)-half,half*2)

func shelf(i: int) -> Rect2:
	if not lab.inside:
		return Rect2(835+i%5*84,372+(i/5)*52,77,46)
	return Rect2(835+i%4*106,372+(i/4)*52,97,46)

func power_box() -> Rect2:
	return Rect2(1095,10,155,46) if not lab.inside else shelf(3)

func button(i: int) -> Rect2:
	return Rect2(835+i%2*212,481+(i/2)*48,200,40)

func parts() -> Array:
	return lab.board.options(lab.selected_gun) if lab.inside else lab.board.FLIGHT_PARTS

func actions() -> Dictionary:
	if lab.inside:
		return {"remove":"X   快拆","roll":"G   随机内线","back":"Q   返回弹道板","play":"Tab   继续试射"}
	return {"remove":"X   快拆","rotate":"R   旋转输出","roll":"G   随机弹道","pause":"Tab   继续试射" if lab.editing else "Tab   暂停改装"}

func action_at(p: Vector2) -> String:
	for index in 2:
		if lab.weapon_button(index).has_point(p):
			return "weapon:"+str(index)
	if power_box().has_point(p):
		return "power"
	if lab.inside:
		for i in 3:
			if core_box(i).has_point(p):
				return "core:"+str(i)
	if upgrade_box().has_point(p):
		return "upgrade"
	for i in 12:
		if cell_box(i).has_point(p):
			return "slot:"+str(i)
	for i in parts().size():
		if shelf(i).has_point(p):
			return "part:"+parts()[i]
	for i in 4:
		if button(i).has_point(p):
			return actions().keys()[i]
	return ""

func label(p: Vector2, s: String, sz: int, color: Color, w: float=-1) -> void:
	draw_string(lab.font,p,s,HORIZONTAL_ALIGNMENT_CENTER if w>0 else HORIZONTAL_ALIGNMENT_LEFT,w,sz,color)

func chip_rect(box: Rect2, accent: Color, selected: bool) -> void:
	draw_rect(box,Color(accent,0.13 if selected else 0.045))
	draw_rect(box,Color(accent,0.7 if selected else 0.3),false,1.2,true)
	if selected:
		Display.brackets(self,box,accent,8,2.2)

func draw_grid() -> void:
	label(Vector2(835,46),"弹道电路",23,TEXT)
	label(Vector2(959,45),"04 × 03",14,DIM)
	if lab.plan.laser:
		label(Vector2(835,79),"蓄能 %.1f s    射程 %d → %d px    初始 %d 束" % [lab.plan.charge,roundi(lab.plan.base_reach),roundi(lab.plan.reach),lab.plan.rays.size()],16,MINT)
	else:
		label(Vector2(835,79),"出膛 %d 发    形变 %.1f s    寿命 %.1f s    射程 %d px" % [
		lab.plan.rays.size()*(2 if lab.plan.tone=="dual" else 1),lab.board.INTERVAL,lab.plan.life,roundi(lab.plan.reach)],16,MINT)
	draw_rect(Rect2(827,97,435,241),DARK)
	var board = lab.board
	for i in 12:
		var p := cell(i)
		var target: int = board.next_slot(i)
		if target>=0 and board.grid[target]!="":
			var v := p.direction_to(cell(target))
			var pad := Vector2(40,31)
			var head := cell(target)-v*pad
			var col := MINT if i in lab.plan.path else LINE
			draw_line(p+v*pad,head,Color(col,0.12),7,true)
			draw_line(p+v*pad,head,col,2,true)
			if i in lab.plan.path:
				draw_circle((p+v*pad).lerp(head,fposmod(lab.elapsed*1.5,1.0)),2.5,TEXT)
			draw_colored_polygon(PackedVector2Array([head,head-v*8+v.orthogonal()*4,head-v*8-v.orthogonal()*4]),col)
	for i in 12:
		var p := cell(i)
		var kind: String = board.grid[i]
		if kind==board.CUSTOM:
			kind = board.design.name
		var k: int = lab.plan.timing.get(i,-1)
		var color := MINT if k>=0 else DIM
		if i==0 or k==0:
			color = GOLD
		if k>0 and lab.plan.laser and lab.beam_ratio>=1:
			color = BLUE
		elif k>0 and lab.shot_clock>=k*board.INTERVAL and lab.shot_clock<(k+1)*board.INTERVAL:
			color = BLUE
		var selected: bool = i==lab.selected
		chip_rect(cell_box(i),MINT if selected and kind=="" else (color if kind!="" else Color("63768C")),selected)
		if kind=="" and not selected:
			label(p+Vector2(-40,7),"+",22,Color("556981"),80)
			continue
		if i==0:
			label(p+Vector2(-40,-1),"枪械",17,color,80)
			label(p+Vector2(-40,19),"Q  编辑",13,color,80)
			continue
		if board.upgraded(false,i) or (kind=="索敌" and lab.plan.laser):
			kind += "Ⅱ"
		label(p+Vector2(-40,-1),kind if kind!="" else "+",14 if kind.length()>=5 else 17,color,80)
		var sub := board.ARROW[board.dirs[i]] as String
		if k>0:
			if lab.plan.laser:
				var distance := 0.0
				for stage in mini(k,lab.plan.stages.size()):
					distance += lab.plan.stages[stage].length
				sub = ("%.0f%% %s" % [distance*100/lab.plan.reach,sub]) if distance<lab.plan.reach else "超程"
			else:
				sub = "%.1fs %s" % [k*board.INTERVAL,sub]
		elif k==0:
			sub = ("满蓄 " if lab.plan.laser else "常驻 ")+sub
		elif kind!="":
			sub = "离线 "+sub
		label(p+Vector2(-40,21),sub,14,color,80)

func core_box(i: int) -> Rect2:
	return Rect2(128+190*i,454,178,67)

func upgrade_box() -> Rect2:
	return Rect2(1050,594,196,36)

var last_plan := {}
var sketch := []
var paths := []
var bounds := Rect2()

# 枪械改装时用独立弹丸实例计算无目标的出膛轨迹。只在配置改变后重建。
func sketch_gun(spec:Dictionary) -> void:
	if last_plan==spec:
		return
	last_plan = spec
	sketch.clear()
	paths = []
	var o := Vector2(199,361)
	bounds = Rect2(o,Vector2.ZERO)
	if spec.laser:
		var beam := preload("res://scripts/beam.gd").new()
		beam.trace(spec,o,Vector2.RIGHT,1.0,[],[],lab.FIELD)
		paths = beam.paths
		for path in paths:
			for p in path.points:
				bounds = bounds.expand(p)
	else:
		var sim = lab.get_script().new()
		sim.simulation = true
		sim.board = lab.board.copy_board()
		sim.plan = spec
		sim.reset_lab()
		sim.hp.fill(0.0)
		sim.fire()
		for i in 36:
			sim.advance_shots(1.0/60)
			for b in sim.shots:
				bounds = bounds.expand(b.p)
				if not b.trail.is_empty():
					sketch.append([b.trail[-1],b.p,b.tone,i==35])
		sim.free()

func draw_sketch(spec:Dictionary) -> void:
	sketch_gun(spec)
	var z := minf(2.0,minf(482.0/maxf(bounds.size.x,1),141.0/maxf(bounds.size.y,1)))
	var shift := Vector2(410,275)-bounds.get_center()*z
	var p := Vector2(199,361)*z+shift
	draw_line(Vector2(136,275),Vector2(686,275),Display.GRID)
	if spec.laser:
		Display.beam(self,paths,[],clampf(4.8/z,8,26),lab.elapsed,shift,z)
		p.x -= 12
	else:
		for pair in sketch:
			var col:Color = lab.Fusion.COLORS.get(pair[2],GOLD if spec.star else MINT)
			draw_line(pair[0]*z+shift,pair[1]*z+shift,col,2.0,true)
			if pair[3]:
				draw_circle(pair[1]*z+shift,3.5,col)
	draw_colored_polygon(PackedVector2Array([p+Vector2(13,0),p+Vector2(-9,-8),p-Vector2(5,0),p+Vector2(-9,8)]),TEXT)

func draw_specs() -> void:
	var spec: Dictionary = lab.plan
	draw_rect(Rect2(93,134,633,438),DARK)
	draw_rect(Rect2(93,134,633,438),LINE,false,2)
	label(Vector2(128,172),lab.Circuit.GUN_NAMES[lab.board.model]+("    /    满蓄光路" if spec.laser else "    /    出膛 0.6 秒"),20,TEXT)
	label(Vector2(471,171),"无靶预览     1 / 2 切换武器",15,DIM)
	draw_line(Vector2(128,188),Vector2(685,188),LINE)
	draw_sketch(spec)
	if spec.laser:
		label(Vector2(128,380),"弹匣 %d 发    续航 %.1f s    装填 %.2f s    满蓄 %.1f 伤害/秒" % [spec.capacity,spec.capacity*lab.Circuit.SECONDS_PER_ROUND,spec.reload,spec.dps],17,TEXT)
	else:
		label(Vector2(128,380),"弹匣 %d 发      换弹 %.2f s      间隔 %.2f s      基础伤害 %d" % [spec.capacity,spec.reload,spec.interval,spec.damage],17,TEXT)
	var ammo_type := "光头 %d px/s" % (spec.speed*lab.Circuit.HEAD_SCALE) if spec.laser else "初速 %d px/s" % spec.speed
	label(Vector2(128,409),"%s      齐射 ×%d      射程 %d px      %s" % [ammo_type,spec.rays.size()*(2 if spec.tone=="dual" else 1),roundi(spec.reach),"持续穿透" if spec.tone!="" else "穿透 %d 次" % spec.pierce],16,MINT)
	label(Vector2(128,438),"电源核心    /    C 切换",16,GOLD)
	for i in 3:
		var box := core_box(i)
		var c := MINT if lab.board.core==i else DIM
		chip_rect(box,c,lab.board.core==i)
		label(box.position+Vector2(0,27),"%s   %d W" % [lab.board.CORE_NAMES[i],lab.board.WATTS[i]],17,c,178)
		label(box.position+Vector2(0,51),"基础换弹 %.1f s" % lab.board.RELOAD[i],14,TEXT,178)

func draw_gun() -> void:
	draw_specs()
	label(Vector2(835,46),"枪械改装",24,TEXT)
	label(Vector2(1090,44),"IN    /    4 部位",15,DIM)
	label(Vector2(835,79),"选择部位的空槽，再点下方模块安装",16,GOLD)
	draw_rect(Rect2(827,93,435,237),DARK)
	for i in 12:
		var p := cell(i)
		var part: String = lab.board.gun[i]
		var c := GOLD if i==lab.selected_gun else (MINT if part!="" else DIM)
		chip_rect(cell_box(i),c,i==lab.selected_gun)
		if i%3==0:
			label(Vector2(842,p.y+6),lab.board.SECTIONS[i/3],17,TEXT)
		if part=="":
			label(p+Vector2(-53,6),"+",20,c,106)
		else:
			var level: bool = lab.board.upgraded(true,i)
			label(p+Vector2(-53,0),part+("Ⅱ" if level else ""),16,c,106)
			var cost: int = lab.board.COST[part]+(lab.board.EXTRA[part] if level else 0)
			label(p+Vector2(-53,18),"%d W" % cost,13,TEXT,106)

func _draw() -> void:
	draw_rect(Rect2(808,0,472,720),Display.PANEL)
	draw_rect(Rect2(808,0,2,720),LINE)
	var hover := action_at(get_global_mouse_position())
	if lab.inside:
		draw_gun()
	else:
		draw_grid()
	var title := "芯片库存      选中槽位后点击安装"
	if lab.inside:
		title = lab.board.SECTIONS[lab.selected_gun/3]+"   /   同款限一枚，速射与慢射互斥"
	label(Vector2(835,362),title,15,DIM)
	for i in parts().size():
		var part: String = parts()[i]
		var left: int = lab.board.available(part)
		var box := shelf(i)
		var color := MINT if left>0 else DIM
		chip_rect(box,color,hover=="part:"+part)
		label(box.position+Vector2(0,19),part+" ×"+str(left),15,color,box.size.x)
		label(box.position+Vector2(0,38),"%d W" % lab.board.COST[part],13,DIM,box.size.x)
	var toggle := power_box()
	var accent := GOLD if lab.board.unlimited else BLUE
	chip_rect(toggle,accent,hover=="power")
	label(toggle.position+Vector2(0,19),"P  电力",15,accent,toggle.size.x)
	label(toggle.position+Vector2(0,38),"无限" if lab.board.unlimited else "限 %d W" % lab.board.limit(),13,TEXT,toggle.size.x)
	if lab.inside:
		label(Vector2(837,453),"按住左键持续照射，每 0.65 秒消耗 1 发。" if lab.plan.laser else "每次齐射消耗 %d 发。余弹不足时自动换弹。" % lab.plan.cost,15,DIM)
	var keys := actions()
	for i in 4:
		var key: String = keys.keys()[i]
		var box := button(i)
		chip_rect(box,BLUE if key!="play" else GOLD,hover==key)
		label(box.position+Vector2(0,26),keys[key],16,TEXT,box.size.x)
	draw_line(Vector2(836,588),Vector2(1246,588),LINE)
	draw_rect(Rect2(827,631,430,71),DARK)
	label(Vector2(836,618),"ECHO     本地提示",16,GOLD)
	var part: String = lab.board.gun[lab.selected_gun] if lab.inside else lab.board.grid[lab.selected]
	var up := "U   升降级"
	var can_boost: bool = lab.board.EXTRA.has(part)
	if part=="索敌" and lab.plan.laser:
		can_boost = false
		up = "激光自动索敌Ⅱ"
	if can_boost:
		var plus: int = lab.board.EXTRA[part]
		up = ("U   降级  −%d W" if lab.board.upgraded(lab.inside,lab.selected_gun if lab.inside else lab.selected) else "U   升级  +%d W") % plus
	chip_rect(upgrade_box(),GOLD if can_boost else DIM,hover=="upgrade")
	label(upgrade_box().position+Vector2(0,24),up,15,TEXT,196)
	var hint: String = lab.tip if lab.tip!="" else lab.board.HELP.get(part,"选中空槽后，从库存安装一枚芯片。")
	if part==lab.board.CUSTOM:
		hint = "试制件  %s    %d W    %d 个动作" % [lab.board.design.name,lab.board.design.watts,lab.board.design.steps.size()]
	if hover.begins_with("part:"):
		hint = lab.board.HELP[hover.get_slice(":",1)]
		if lab.board.reason!="":
			hint = lab.board.reason
	if lab.plan.laser and (hover=="part:索敌" or (part=="索敌" and hover=="")):
		hint = "光束成型后自动弯向最近目标，无需升级。"
	if hover=="power":
		hint = "切换电力上限。两层已安装模块共同耗电。"
	if not lab.board.can_fire():
		hint = "电力过载，暂停开火。请卸下组件或按 P。"
	label(Vector2(840,657),hint,15,TEXT if lab.board.can_fire() else GOLD)
	var footer := "按住左键蓄能。百分比标明满蓄后的触发位置。" if lab.plan.laser else "悬停按 X 快拆。右键旋转，金色属性常驻。"
	if lab.inside:
		footer = "枪口从左到右执行。悬停按 X 快拆。"
	elif lab.plan.idle>0:
		footer = "%d 枚芯片离线。检查箭头与空槽。" % lab.plan.idle
	label(Vector2(840,684),footer,15,DIM)
