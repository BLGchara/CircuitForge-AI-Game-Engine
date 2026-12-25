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
	# 弹道电路与整枪改装统一采用清晰 6 列 × 2 行货架，12 枚模块全量同屏直选，无需来回翻找部位！
	return Rect2(831 + (i % 6) * 72, 372 + (i / 6) * 50, 68, 46)

func power_box() -> Rect2:
	return Rect2(1095, 10, 155, 46)

func layer_tab(inner: bool) -> Rect2:
	return Rect2(954 if inner else 827, 14, 120, 36)

func button(i: int) -> Rect2:
	return Rect2(835+i%2*212,481+(i/2)*48,200,40)

func parts() -> Array:
	return lab.board.GUN_PARTS if lab.inside else lab.board.FLIGHT_PARTS

func predict_is_open() -> bool:
	if lab.has_method("is_predict_unlocked"):
		return bool(lab.is_predict_unlocked())
	return true

func actions() -> Dictionary:
	var pred_lbl := "G   智能预测"
	if predict_is_open() and lab.has_method("current_predict_goal"):
		pred_lbl = "G " + lab.board.goal_label(String(lab.current_predict_goal()))
	elif not predict_is_open():
		var cnt: int = int(lab.unlocked_module_count()) if lab.has_method("unlocked_module_count") else 0
		pred_lbl = "🔒 预测 (%d/14)" % cnt
	var in_campaign: bool = (lab.get("phase") == "intermission")
	var go_txt := "Tab   开始下波"
	if in_campaign:
		if lab.get("return_to_shop") == true:
			go_txt = "Tab   返回黑市"
		elif lab.get("return_to_hub") == true:
			go_txt = "Tab   返回安全屋"
		elif lab.get("return_to_tutorial") == true:
			go_txt = "Tab   返回引导"
	if lab.inside:
		return {"remove":"X   快拆","predict":pred_lbl,"back":"Q   返回弹道板","play":go_txt if in_campaign else "Tab   继续试射"}
	return {"remove":"X   快拆","rotate":"R   旋转输出","predict":pred_lbl,"pause":go_txt if in_campaign else ("Tab   继续试射" if lab.editing else "Tab   暂停改装")}

func action_at(p: Vector2) -> String:
	for index in 2:
		if lab.weapon_button(index).has_point(p):
			return "weapon:"+str(index)
	if layer_tab(false).has_point(p):
		return "tab:outer"
	if layer_tab(true).has_point(p):
		return "tab:inner"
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
			return ("gpart:" if lab.inside else "part:") + parts()[i]
	for i in 4:
		if button(i).has_point(p):
			return actions().keys()[i]
	return ""

func label(p: Vector2, s: String, sz: int, color: Color, w: float=-1) -> void:
	draw_string(lab.font,p,s,HORIZONTAL_ALIGNMENT_CENTER if w>0 else HORIZONTAL_ALIGNMENT_LEFT,w,sz,color)

func chip_rect(box: Rect2, accent: Color, selected: bool, radius:=6) -> void:
	var fill := Color(accent,0.16 if selected else 0.055)
	var border := Color(accent,0.82 if selected else 0.34)
	Display.rounded_box(self,box,fill,border,radius,1.4 if selected else 1.0,selected)
	if selected:
		Display.brackets(self,box,accent,8.0,2.2)

func draw_layer_tabs() -> void:
	var hover := action_at(get_global_mouse_position())
	for inner in [false, true]:
		var r := layer_tab(inner)
		var active: bool = (lab.inside == inner)
		var hov: bool = (hover == ("tab:inner" if inner else "tab:outer"))
		var col := GOLD if inner else MINT
		Display.rounded_box(self, r, Color(col, 0.20 if active else (0.10 if hov else 0.04)), col if (active or hov) else Display.BORDER, 8, 1.5 if active else 1.0, active)
		if active:
			draw_rect(Rect2(r.position.x + 12, r.end.y - 3, r.size.x - 24, 2.5), col)
		label(r.position + Vector2(0, 23), "整枪改装 Q" if inner else "弹道电路", 14, col if active else (TEXT if hov else DIM), r.size.x)

func draw_grid() -> void:
	draw_layer_tabs()
	Display.pill(self,Rect2(827,59,435,28),Color("0C1521"),Display.GRID)
	var top_cond: bool = lab.plan.get("condensed", false)
	var sep := " · " if top_cond else "  ·  "
	if lab.plan.laser:
		label(Vector2(839,78),"蓄能 %.1fs%s射程 %d→%dpx%s初始 %d 束" % [lab.plan.charge,sep,roundi(lab.plan.base_reach),roundi(lab.plan.reach),sep,lab.plan.rays.size()*(2 if lab.plan.tone=="dual" else 1)],13,MINT)
	else:
		label(Vector2(839,78),"出膛 %d 发%s形变 %.1fs%s寿命 %.1fs%s射程 %dpx" % [
		lab.plan.rays.size()*(2 if lab.plan.tone=="dual" else 1),sep,lab.board.INTERVAL,sep,lab.plan.life,sep,roundi(lab.plan.reach)],13,MINT)
	if top_cond:
		Display.pill(self, Rect2(1176, 62, 82, 22), Color(GOLD, 0.16), Color(GOLD, 0.78))
		label(Vector2(1176, 77), "⚡ 过载合束", 11, GOLD, 82)
	Display.rounded_box(self,Rect2(827,97,435,241),DARK,Display.BORDER,8,1.2,true)
	var board = lab.board
	for i in 12:
		var p := cell(i)
		var target: int = board.next_slot(i)
		if target>=0 and board.grid[target]!="":
			var v := p.direction_to(cell(target))
			var pad := Vector2(40,31)
			var tail := p+v*pad
			var head := cell(target)-v*pad
			var active_link: bool = i in lab.plan.path
			var col := MINT if active_link else Color("34495C")
			draw_line(tail,head,Color(col,0.16 if active_link else 0.08),7.5,true)
			draw_line(tail,head,col,2.2 if active_link else 1.5,true)
			draw_circle(tail,2.6,col)
			if active_link:
				var pulse := tail.lerp(head,fposmod(lab.elapsed*1.6,1.0))
				draw_circle(pulse,4.5,Color(Display.CYAN,0.28))
				draw_circle(pulse,2.3,TEXT)
			draw_colored_polygon(PackedVector2Array([head,head-v*8+v.orthogonal()*4.2,head-v*8-v.orthogonal()*4.2]),col)
	for i in 12:
		var p := cell(i)
		var box := cell_box(i)
		var kind: String = board.grid[i]
		var is_custom: bool = (kind == board.CUSTOM)
		if is_custom:
			kind = board.design.name
		var k: int = lab.plan.timing.get(i,-1)
		var color := MINT if k>=0 else DIM
		if i==0 or k==0:
			color = GOLD
		elif is_custom and k>=0:
			color = Display.IRIS
		if k>0 and lab.plan.laser and lab.beam_time>0 and k<=lab.beam.stage_reached:
			color = Display.CYAN
		elif k>0 and lab.shot_clock>=k*board.INTERVAL and lab.shot_clock<(k+1)*board.INTERVAL:
			color = Display.CYAN
		var selected: bool = i==lab.selected
		chip_rect(box,MINT if selected and kind=="" else (color if kind!="" else Color("4E6378")),selected,6)
		if kind!="" and i>0:
			draw_rect(Rect2(box.position.x+8,box.position.y+2,box.size.x-16,2.2),Color(color,0.65 if k>=0 else 0.25))
			if k > 0:
				draw_circle(box.position+Vector2(10,10),6.5,Color(color,0.20))
				label(box.position+Vector2(4,14),str(k),10,color,12)
		if kind=="" and not selected:
			label(p+Vector2(-40,7),"+",21,Color("485C72"),80)
			continue
		if i==0:
			label(p+Vector2(-40,-2),"枪械",17,color,80)
			label(p+Vector2(-40,18),"Q  编辑",12,Color(GOLD,0.85),80)
			continue
		var boosted: bool = board.upgraded(false,i) or (kind=="索敌" and lab.plan.laser)
		if boosted:
			kind += "Ⅱ"
			draw_circle(box.position+Vector2(box.size.x-8,9),2.8,GOLD)
		label(p+Vector2(-40,-1),kind if kind!="" else "+",14 if kind.length()>=5 else 17,color if kind!="" else MINT,80)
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
		label(p+Vector2(-40,21),sub,13,Color(color,0.88),80)

func core_box(i: int) -> Rect2:
	return Rect2(128+190*i,454,178,67)

func upgrade_box() -> Rect2:
	return Rect2(1050,594,196,36)

var last_plan := {}
var sketch := []
var paths := []
var bounds := Rect2()
var res_hint_cache := {}
var res_hint_sig := ""

func _refresh_res_hints() -> void:
	var sig := "%d|%s|%s|%d|%d" % [lab.board.model, str(lab.board.grid), str(lab.board.gun), int(lab.inside), lab.selected_gun if lab.inside else lab.selected]
	if sig == res_hint_sig:
		return
	res_hint_sig = sig
	res_hint_cache.clear()
	var slot_i: int = lab.selected_gun if lab.inside else lab.selected
	for p in parts():
		var p_s := String(p)
		var target_s := slot_i
		if lab.inside:
			var g_idx: int = lab.board.GUN_PARTS.find(p_s)
			if g_idx >= 0:
				var bs := (g_idx / 3) * 3
				var em: int = lab.board.gun.find("", bs)
				target_s = em if (em >= bs and em < bs + 3) else bs
		var rn: String = lab.board.would_trigger_new_resonance(lab.inside, target_s, p_s)
		if rn != "":
			res_hint_cache[p_s] = rn

# 通用实时迷你弹道示波器（复用缓存的 sketch_gun 数据，支持回合整备页外层弹道板即时可视化预览！）
func draw_mini_preview(c: CanvasItem, vp: Rect2, spec: Dictionary, t_now: float) -> void:
	sketch_gun(spec)
	Display.rounded_box(c, vp, Color("07101B"), Color(MINT, 0.48), 7, 1.1)
	Display.grid(c, vp.grow(-2), 20)
	var b_size: Vector2 = bounds.size
	var z := minf(1.5, minf((vp.size.x - 36.0) / maxf(b_size.x, 1.0), (vp.size.y - 24.0) / maxf(b_size.y, 1.0)))
	var shift := vp.get_center() - bounds.get_center() * z
	var p := Vector2(199, 361) * z + shift
	if spec.laser:
		Display.beam(c, paths, [], clampf(3.6 / maxf(0.2, z), 5.0, 14.0), t_now, shift, z)
		p.x -= 8.0
	else:
		var pulse_phase := fposmod(t_now * 1.4, 1.0)
		var n_seg := sketch.size()
		for si in n_seg:
			var pair = sketch[si]
			var col: Color = lab.Fusion.COLORS.get(pair[2], GOLD if spec.star else MINT)
			var a_pt: Vector2 = pair[0] * z + shift
			var b_pt: Vector2 = pair[1] * z + shift
			c.draw_line(a_pt, b_pt, Color(col, 0.24), 4.0, true)
			c.draw_line(a_pt, b_pt, col, 1.7, true)
			if pair[3]:
				c.draw_circle(b_pt, 2.6, TEXT)
		if n_seg > 0:
			var hi_i := mini(n_seg - 1, int(pulse_phase * float(n_seg)))
			var hp_pt: Vector2 = sketch[hi_i][1] * z + shift
			Display.glow(c, hp_pt, 6.0, Display.CYAN)
			c.draw_circle(hp_pt, 3.0, Color.WHITE)
	Display.glow(c, p, 5.0, MINT)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(9, 0), p + Vector2(-6, -5), p - Vector2(3, 0), p + Vector2(-6, 5)]), TEXT)
	c.draw_string(lab.font, Vector2(vp.position.x + 8, vp.position.y + 15), "⚡ 实时弹道预览（改芯即变）", HORIZONTAL_ALIGNMENT_LEFT, vp.size.x - 16, 10, Display.CYAN)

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
		beam.trace(spec,o,Vector2.RIGHT,1.0,[],[],lab.FIELD,true)
		paths = beam.paths
		for path in paths:
			for p in path.points:
				bounds = bounds.expand(p)
	else:
		var sim = preload("res://scripts/lab.gd").new()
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
	var vp := Rect2(124,196,570,152)
	Display.grid(self,vp,28)
	var z := minf(2.0,minf(472.0/maxf(bounds.size.x,1),128.0/maxf(bounds.size.y,1)))
	var shift := Vector2(409,272)-bounds.get_center()*z
	var p := Vector2(199,361)*z+shift
	if spec.laser:
		Display.beam(self,paths,[],clampf(4.8/z,8,26),lab.elapsed,shift,z)
		p.x -= 12
	else:
		var pulse_ph := fposmod(lab.elapsed * 1.4, 1.0)
		var seg_n := sketch.size()
		for si in seg_n:
			var pair = sketch[si]
			var col:Color = lab.Fusion.COLORS.get(pair[2],GOLD if spec.star else MINT)
			draw_line(pair[0]*z+shift,pair[1]*z+shift,Color(col,0.22),5.0,true)
			draw_line(pair[0]*z+shift,pair[1]*z+shift,col,2.1,true)
			if pair[3]:
				Display.glow(self,pair[1]*z+shift,4.0,col)
				draw_circle(pair[1]*z+shift,3.2,TEXT)
		if seg_n > 0:
			var pi := mini(seg_n - 1, int(pulse_ph * float(seg_n)))
			var pp: Vector2 = sketch[pi][1] * z + shift
			Display.glow(self, pp, 6.5, Display.CYAN)
			draw_circle(pp, 3.2, Color.WHITE)
	Display.glow(self,p,7.0,MINT)
	draw_colored_polygon(PackedVector2Array([p+Vector2(13,0),p+Vector2(-9,-8),p-Vector2(5,0),p+Vector2(-9,8)]),TEXT)

func _gun_archetype_badge(spec: Dictionary) -> Array:
	var g: Array = lab.board.gun
	if spec.laser:
		return ["✦ 专属折射光束", Display.CYAN]
	if g.has("扇射") and g.has("并排"):
		return ["✦ 广域齐射风暴", Display.GOLD]
	if g.has("慢射") and (g.has("暴击") or g.has("首击")):
		return ["✦ 重炮会心狙击", Color("FF7184")]
	if g.has("速射") and (g.has("扇射") or g.has("并排")):
		return ["✦ 高频弹幕压制", Display.IRIS]
	if g.has("暴击") or g.has("穿透"):
		return ["✦ 穿甲暴击特化", GOLD]
	if g.has("扩容") or g.has("快换"):
		return ["✦ 轻快续航构型", MINT]
	return ["标准制式枪械", DIM]

func draw_specs() -> void:
	var spec: Dictionary = lab.plan
	var card := Rect2(93,134,633,438)
	Display.rounded_box(self,card,Color("0B1420",0.98),Display.BORDER,10,1.5,true)
	Display.brackets(self,card,Color(MINT,0.55),12.0,1.6)
	label(Vector2(124,173),lab.Circuit.GUN_NAMES[lab.board.model]+("  ·  专属光路" if spec.laser else "  ·  实弹枪械"),20,TEXT)
	var arch: Array = _gun_archetype_badge(spec)
	var acol: Color = arch[1]
	Display.pill(self, Rect2(336, 151, 146, 28), Color(acol, 0.16), Color(acol, 0.78))
	label(Vector2(336, 170), String(arch[0]), 12, acol, 146)
	Display.pill(self,Rect2(492,151,202,28),Color("122132"),Display.BORDER)
	label(Vector2(492,170),"实时构型预览 · 1/2 切枪",12,DIM,202)
	draw_sketch(spec)
	var base_cap: int = 12 if lab.board.model == 1 else 8
	var base_int: float = 0.35 if lab.board.model == 1 else 0.43
	var cap_txt := ("%d → %d 发" % [base_cap, spec.capacity]) if spec.capacity != base_cap else ("%d 发" % spec.capacity)
	var int_txt := ("%.1f s/匣" % (spec.capacity*lab.Circuit.SECONDS_PER_ROUND/maxf(1.0,float(spec.cost)))) if spec.laser else (("%.2f→%.2fs" % [base_int, spec.interval]) if absf(float(spec.interval) - base_int) > 0.01 else ("%.2f s" % spec.interval))
	var kpis := [
		["弹匣容量", cap_txt, MINT if spec.capacity > base_cap else TEXT],
		["续航 / 射速", int_txt, Display.CYAN if (not spec.laser and float(spec.interval) < base_int) else MINT],
		["换弹耗时", "%.2f s" % spec.reload, GOLD],
		["基准 / 暴击", ("%.1f/s" % spec.dps if spec.laser else "%d伤" % roundi(spec.damage)) + (" · 25%暴" if float(spec.get("crit_chance", 0.0)) > 0.0 else ""), Display.GOLD if float(spec.get("crit_chance", 0.0)) > 0.0 else Display.CYAN]
	]
	for k in 4:
		var tile := Rect2(124+k*145,358,136,44)
		Display.rounded_box(self,tile,Color("101C2A"),Display.GRID,6,1.0,true)
		label(tile.position+Vector2(10,17),kpis[k][0],11,DIM)
		label(tile.position+Vector2(10,36),kpis[k][1],14,kpis[k][2])
	var ammo_type := "光头 %d px/s" % (spec.speed*lab.Circuit.HEAD_SCALE) if spec.laser else "初速 %d px/s" % spec.speed
	var ray_n: int = spec.rays.size() * (2 if spec.tone == "dual" else 1)
	label(Vector2(126,424),"%s  ·  齐射 ×%d  ·  射程 %d px  ·  %s" % [ammo_type, ray_n, roundi(spec.reach), "持续穿透" if spec.tone != "" else "穿透 %d 次" % spec.pierce],13,MINT)
	label(Vector2(126,447),"电源核心   /   点击或按 C 切换（决定供电上限与基础换弹）",13,GOLD)
	for i in 3:
		var box := core_box(i)
		var active: bool = lab.board.core==i
		var c := MINT if active else DIM
		chip_rect(box,c,active,7)
		label(box.position+Vector2(0,25),"%s   %d W" % [lab.board.CORE_NAMES[i],lab.board.WATTS[i]],16,c,178)
		label(box.position+Vector2(0,44),"基础换弹 %.1f s" % lab.board.RELOAD[i],13,TEXT,178)
		var bar := Rect2(box.position+Vector2(18,54),Vector2(142,4))
		draw_rect(bar,Display.GRID)
		draw_rect(Rect2(bar.position,Vector2(bar.size.x*(lab.board.WATTS[i]/24.0),bar.size.y)),MINT if active else Color("486076"))

func draw_gun() -> void:
	draw_specs()
	draw_layer_tabs()
	Display.pill(self,Rect2(827,59,435,28),Color("1B1810"),Color(GOLD,0.45))
	label(Vector2(839,78),"点下方任意配件一键自动归位（再点卸下 · 速射/慢射自动互换）",12,GOLD)
	Display.rounded_box(self,Rect2(827,93,435,237),DARK,Display.BORDER,8,1.2,true)
	var sec_cols := [MINT, GOLD, Display.IRIS, Display.CYAN]
	var sec_subs := ["枪口·弹型", "弹匣·续航", "顶针·节拍", "枪管·特效"]
	for i in 12:
		var p := cell(i)
		var part: String = lab.board.gun[i]
		var sec_i: int = i / 3
		var scol: Color = sec_cols[sec_i]
		var selected: bool = i==lab.selected_gun
		var c := GOLD if selected else (scol if part!="" else DIM)
		chip_rect(cell_box(i),c,selected,6)
		if i%3==0:
			draw_circle(Vector2(834, p.y), 3.0, scol)
			label(Vector2(842, p.y - 2), lab.board.SECTIONS[sec_i], 13, scol)
			label(Vector2(842, p.y + 14), sec_subs[sec_i].get_slice("·", 1), 10, DIM)
		if part=="":
			label(p+Vector2(-53,6),"+",18,c if selected else Color("485C72"),106)
		else:
			var level: bool = lab.board.upgraded(true,i)
			label(p+Vector2(-53,0),part+("Ⅱ" if level else ""),15,c,106)
			var cost: int = lab.board.COST[part]+(lab.board.EXTRA[part] if level else 0)
			label(p+Vector2(-53,18),"%d W" % cost,12,TEXT,106)

func _draw() -> void:
	draw_rect(Rect2(808,0,472,720),Display.PANEL)
	draw_line(Vector2(808,0),Vector2(808,720),Display.BORDER,1.6)
	var hover := action_at(get_global_mouse_position())
	if lab.inside:
		draw_gun()
	else:
		draw_grid()
	var title := "芯片库存  ·  同款限 %d 枚  /  Shift+点自动续接" % lab.board.MAX_SAME_MODULE
	if lab.inside:
		title = "全 12 枚枪械配件（点击一键自动装配 / 再点卸下）"
	label(Vector2(835,361),title,13,DIM)
	_refresh_res_hints()
	var in_tut_bench: bool = (lab.get("return_to_tutorial") == true) and not lab.inside
	var tut_pick := ""
	if in_tut_bench:
		if lab.board.available("分裂") > 0 and not lab.board.grid.has("分裂"):
			tut_pick = "分裂"
		elif lab.board.available("索敌") > 0 and not lab.board.grid.has("索敌"):
			tut_pick = "索敌"
		elif lab.board.available("重弹") > 0 and not lab.board.grid.has("重弹"):
			tut_pick = "重弹"
	var sec_cols_s := [MINT, GOLD, Display.IRIS, Display.CYAN]
	for i in parts().size():
		var part: String = parts()[i]
		var unlocked: bool = lab.board.is_unlocked(part)
		var tier: int = int(lab.board.MODULE_TIER.get(part, 1))
		var left: int = lab.board.available(part)
		var equipped: int = lab.board.gun.count(part) if lab.inside else lab.board.grid.count(part)
		var cap_n: int = 1 if lab.inside else lab.board.MAX_SAME_MODULE
		var at_cap: bool = equipped >= cap_n
		var usable: bool = unlocked and ((equipped > 0) if lab.inside else (left > 0 and not at_cap))
		var res_new: String = String(res_hint_cache.get(part, ""))
		var is_tut_hi := (tut_pick != "" and part == tut_pick and usable)
		var box := shelf(i)
		var cat_col: Color = sec_cols_s[i / 3] if lab.inside else (GOLD if tier == 3 else (BLUE if tier == 2 else MINT))
		var color := cat_col if (usable or (lab.inside and unlocked and left > 0)) else Color("495C6E")
		var pulse_border := is_tut_hi or (res_new != "" and left > 0 and not at_cap and unlocked)
		var is_hov: bool = (hover == ("gpart:" if lab.inside else "part:") + part)
		chip_rect(box, GOLD if is_tut_hi else (Display.CYAN if (res_new != "" and not at_cap and unlocked and left > 0) else color), is_hov or is_tut_hi or (lab.inside and at_cap), 6)
		if unlocked and (usable or left > 0):
			draw_rect(Rect2(box.position.x + 5, box.position.y + 2, box.size.x - 10, 2.2), Color(GOLD if pulse_border else cat_col, 0.85 if pulse_border else 0.72))
		if not unlocked:
			label(box.position + Vector2(0, 19), "🔒" + part, 12, Color("5B6E82"), box.size.x)
			label(box.position + Vector2(0, 38), "T%d 待解锁" % tier, 10, Color("4C5D6F"), box.size.x)
		elif lab.inside:
			var sec_tags := ["口", "匣", "顶", "管"]
			label(box.position + Vector2(0, 19), ("✓" if at_cap else "") + part, 12, GOLD if at_cap else color, box.size.x)
			var gsub := "已装·点拆" if at_cap else (("✦ 触发共振" if (res_new != "" and left > 0) else "%s·%dW" % [sec_tags[i / 3], lab.board.COST[part]]) if left > 0 else "无库存")
			var gsub_col := GOLD if at_cap else (Display.CYAN if (res_new != "" and left > 0) else (DIM if left > 0 else Color("495A6B")))
			label(box.position + Vector2(0, 38), gsub, 10, gsub_col, box.size.x)
		else:
			label(box.position + Vector2(0, 19), part + " ×" + str(left), 12, GOLD if is_tut_hi else color, box.size.x)
			var sub_txt := "T%d·%dW" % [tier, lab.board.COST[part]]
			var sub_col := DIM if usable else Color("495A6B")
			if is_tut_hi:
				sub_txt = "★ 点我装!"
				sub_col = GOLD
			elif res_new != "" and usable:
				sub_txt = "✦ 触发共振"
				sub_col = Display.CYAN
			elif at_cap:
				sub_txt = "上限%d/%d" % [equipped, cap_n]
				sub_col = Color(GOLD, 0.72)
			elif equipped > 0:
				sub_txt = "%dW·%d/%d" % [lab.board.COST[part], equipped, cap_n]
			label(box.position + Vector2(0, 38), sub_txt, 10, sub_col, box.size.x)
	var toggle := power_box()
	var accent := GOLD if lab.board.unlimited else BLUE
	chip_rect(toggle,accent,hover=="power",7)
	label(toggle.position+Vector2(0,20),"P  电力",14,accent,toggle.size.x)
	label(toggle.position+Vector2(0,38),"无限模式" if lab.board.unlimited else "限 %d W" % lab.board.limit(),12,TEXT,toggle.size.x)
	# 回路共振徽章条（直观展示已激活的构筑协同，让深度可视化）
	var res_list: Array = lab.plan.get("resonances", [])
	if not res_list.is_empty():
		var rx := 835.0
		for r in res_list.slice(0, 3):
			var rtxt: String = "✦ " + String(r.name)
			var rw: float = float(lab.font.get_string_size(rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) + 16.0
			var rcol: Color = r.color
			Display.pill(self, Rect2(rx, 572, rw, 19), Color(rcol, 0.16), Color(rcol, 0.72))
			label(Vector2(rx, 585), rtxt, 11, rcol, rw)
			rx += rw + 6.0
	else:
		label(Vector2(835, 586), "提示：先分裂再索敌 / 反弹+索敌 / 链雷+爆炸 / 加速+穿甲 触发共振", 11, Color("6B8096"))
	var keys := actions()
	for i in 4:
		var key: String = keys.keys()[i]
		var box := button(i)
		var pred_locked := (key == "predict" and not predict_is_open())
		var bcol := Color("4C6075") if pred_locked else (GOLD if key=="play" else (Display.IRIS if key=="predict" else (MINT if key=="pause" and lab.editing else BLUE)))
		chip_rect(box,bcol,hover==key and not pred_locked,7)
		label(box.position+Vector2(0,26),keys[key],14 if pred_locked else 15,DIM if pred_locked else TEXT,box.size.x)
	draw_line(Vector2(827,593),Vector2(1262,593),Display.GRID,1.0)
	Display.rounded_box(self,Rect2(827,631,435,73),DARK,Display.BORDER,8,1.2,true)
	draw_circle(Vector2(839,612),4.0,GOLD if lab.board.can_fire() else Display.RED)
	label(Vector2(850,618),"ECHO   ·   本地诊断",15,GOLD)
	var part: String = lab.board.gun[lab.selected_gun] if lab.inside else lab.board.grid[lab.selected]
	var up := "U   升降级"
	var can_boost: bool = lab.board.EXTRA.has(part)
	if part=="索敌" and lab.plan.laser:
		can_boost = false
		up = "激光自动索敌Ⅱ"
	if can_boost:
		var plus: int = lab.board.EXTRA[part]
		up = ("U   降级  −%d W" if lab.board.upgraded(lab.inside,lab.selected_gun if lab.inside else lab.selected) else "U   升级  +%d W") % plus
	chip_rect(upgrade_box(),GOLD if can_boost else Color("56687A"),hover=="upgrade",7)
	label(upgrade_box().position+Vector2(0,24),up,14,TEXT if can_boost else DIM,196)
	var hint: String = lab.tip if lab.tip!="" else lab.board.HELP.get(part,"选中空槽后，从库存安装一枚芯片。")
	if part==lab.board.CUSTOM:
		var once_tag := " · 💎单次限定(实战1波熔毁)" if preload("res://scripts/roster.gd").is_single_use_blueprint(lab.board.design) else ""
		hint = "试制件 %s  ·  %d W  ·  %d 动作%s" % [lab.board.design.name,lab.board.design.watts,lab.board.design.steps.size(),once_tag]
	if hover.begins_with("part:") or hover.begins_with("gpart:"):
		var hp_part := hover.get_slice(":",1)
		if not lab.board.is_unlocked(hp_part):
			hint = "「%s」(T%d) 尚未解锁：通关波次/黑市采购逐步解锁，或主界面输入作弊码 chara 全开！" % [hp_part, int(lab.board.MODULE_TIER.get(hp_part, 2))]
		else:
			var r_hit: String = String(res_hint_cache.get(hp_part, ""))
			hint = ("★ 装入可立即激活「%s」回路共振！ " % r_hit if r_hit != "" else "") + lab.board.HELP[hp_part]
			var hp_eq: int = lab.board.gun.count(hp_part) if lab.inside else lab.board.grid.count(hp_part)
			if lab.inside and hp_eq >= 1:
				hint = "已装配「%s」：再次点击可一键卸下。" % hp_part
			elif not lab.inside and hp_eq >= lab.board.MAX_SAME_MODULE:
				hint = "同种模块每把枪最多添加 %d 个，已达上限。" % lab.board.MAX_SAME_MODULE
		if lab.board.reason!="":
			hint = lab.board.reason
	elif hover == "predict" and not predict_is_open():
		hint = "解锁满 14 枚模块后自动开放 AI 智能预测（先享受亲手拼装乐趣，或输入 chara 全解）！"
	if lab.plan.laser and (hover=="part:索敌" or (part=="索敌" and hover=="")):
		hint = "光束成型后自动弯向最近目标，无需升级。"
	if hover=="power":
		hint = "切换电力上限。两层已安装模块共同耗电。"
	if not lab.board.can_fire():
		hint = "电力过载，暂停开火。请卸下组件或按 P。"
	draw_string(lab.font, Vector2(842,658), hint, HORIZONTAL_ALIGNMENT_LEFT, 412, 12, TEXT if lab.board.can_fire() else GOLD)
	var footer := "光头沿回路实时推进，分裂支路 1.3× 速射。" if lab.plan.laser else "悬停按 X 快拆。右键旋转，金色属性常驻。"
	var is_condensed: bool = lab.plan.get("condensed", false)
	if not res_list.is_empty():
		footer = "已激活共振：" + String(res_list[0].name) + "（" + String(res_list[0].short) + "）" + (" · ⚡超额合束" if is_condensed else "")
	elif is_condensed:
		footer = "⚡ 超过 2 层/分支上限时自动合束增伤，稳帧不亏输出。"
	elif lab.inside:
		footer = "点击任意配件即可一键装卸，再按 Q 返回弹道板。"
	elif lab.plan.idle>0:
		footer = "%d 枚芯片离线。检查箭头与空槽。" % lab.plan.idle
	draw_string(lab.font, Vector2(842,686), footer, HORIZONTAL_ALIGNMENT_LEFT, 412, 12, GOLD if is_condensed and res_list.is_empty() else DIM)
