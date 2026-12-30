extends SceneTree

const Circuit = preload("res://scripts/circuit.gd")
const Pattern = preload("res://scripts/pattern.gd")
const LAB = preload("res://scenes/lab.tscn")
const SAVE := "user://forge_module.json"
const I = preload("res://scripts/instruments.gd")
const MINT := I.MINT
var viewer
const TEXT := Color("e4edf6")
const DIM := Color("9eb4c9")
const GOLD := Color("ffca7e")
const DARK := I.BASE
const CARD := I.PANEL
const LINE := I.GRID
const CODE := I.FIELD
const BLUE := Color("7dbfff")
const RED := Color("ff9095")
const EXAMPLES := [
	"「星环」星形子弹，每次消耗2发。命中或到期后生成五个小星星，半径52像素，快速环绕，4W",
	"「折光追击」分裂3发，50度，每发45%，索敌，6W",
	"「星环棱镜」星形，消耗2发，分裂3发，44度，每发45%，4颗小星星环绕，半径62，转速110，7W",
	"「紫晶裂变」红蓝融合，拖尾交叉，指定弹对，伤害1.6倍，射程3.5倍，爆炸，8W"
]
const Fusion = preload("res://scripts/fusion.gd")
var modal
var followup := ""
var questions := []
var ai_mode := false
var lab
var bench
var layer := CanvasLayer.new()
var ui := Control.new()
var badge := Button.new()
var prompt := TextEdit.new()
var editor := TextEdit.new()
var note := Label.new()
var fields := Control.new()
var toggle_view: Button
var form := {}
var visual := true
var save_path := SAVE
var link_status := Label.new()
var template_picker := OptionButton.new()
var template_specs := []
var online_button: Button
var local_button: Button
var apply_button: Button
var undo_button: Button
var slot := 1
var history := {}
var draft := {}
var report := []
var candidate := {}
var original := {}
var tested := ""
var install_error := ""
var ws := WebSocketPeer.new()
var connected := false
var online := false
var auth_sent := false
var request_id := 0
var pending := 0
var expiry := 0
var snapshot := ""
var testing := false
var started := 0
var refresh_at := 0

func _initialize() -> void:
	testing = "--check" in OS.get_cmdline_user_args()
	started = Time.get_ticks_msec()
	if testing:
		save_path = "user://forge_check_%d.json" % OS.get_process_id()
	bench = load(OS.get_environment("FORGE_DIR")+"/bench.gd")
	lab = LAB.instantiate()
	root.add_child(lab)
	root.add_child(layer)
	layer.layer = 30
	layer.set_script(load(OS.get_environment("FORGE_DIR")+"/keys.gd"))
	layer.connect("toggle",toggle)
	layer.add_child(ui)
	layer.add_child(badge)
	badge.position = Vector2(659,75)
	badge.size = Vector2(121,35)
	badge.text = "开发工具   F1"
	badge.focus_mode = Control.FOCUS_NONE
	badge.mouse_filter = Control.MOUSE_FILTER_STOP
	badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_text(badge,14,MINT)
	badge.add_theme_stylebox_override("normal",box(Color("113537"),Color(MINT,0.68),8))
	badge.add_theme_stylebox_override("hover",box(MINT,MINT,8))
	badge.add_theme_color_override("font_hover_color",DARK)
	badge.add_theme_stylebox_override("pressed",box(Color("225954"),MINT,8))
	badge.add_theme_color_override("font_pressed_color",TEXT)
	# 靶场每帧轮询鼠标。按下后即使拖进场地，也不应触发射击。
	badge.button_down.connect(func(): lab.blocked_click = true)
	badge.pressed.connect(open_forge)
	ui.size = Vector2(1280,720)
	ui.draw.connect(paint)
	modal = load(OS.get_environment("FORGE_DIR")+"/dialogs.gd").new(self)
	build_ui()
	viewer = load(OS.get_environment("FORGE_DIR")+"/viewer.gd").new(self)
	prompt.text = EXAMPLES[0]
	set_draft({"name":"星环","watts":4,"steps":[{"op":"star"},{"op":"ammo","cost":2},
		{"op":"orbit","count":5,"radius":52,"rpm":90,"seconds":1.2,"ratio":0.3}]})
	open_forge()
	var port := OS.get_environment("FORGE_PORT")
	if port!="":
		ws.connect_to_url("ws://127.0.0.1:"+port)
	call_deferred("after_start")

func after_start() -> void:
	root.title = "Circuit Forge   /   过载回路 1.0"
	if "--capture" in OS.get_cmdline_user_args():
		modal.folder = "user://capture_%d" % OS.get_process_id()
		for i in 90:
			if connected:
				break
			await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		viewer.fire_once_for_test(52)
		await capture_modal("preview09")
		prism()
		viewer.fire_once_for_test(78)
		await capture_modal("prism09")
		close_forge()
		await capture_modal("entry09")
		open_forge()
		viewer.set_laser(false)
		modal.library()
		await capture_modal("library09")
		modal.load_current()
		viewer.fire_once_for_test(32)
		await capture_modal("fusion09")
		prompt.text = "红蓝子弹融合"
		send_request(false)
		for i in 50:
			await process_frame
			if is_instance_valid(modal.mask):
				break
		await capture_modal("clarify09")
		quit()

func capture_modal(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FORGE_DIR")+"/"+file+".png")

func _process(_delta: float) -> bool:
	if ui.visible and is_instance_valid(viewer) and not is_instance_valid(modal.mask):
		if refresh_at!=0 and Time.get_ticks_msec()>=refresh_at:
			refresh_preview()
		if refresh_at==0:
			viewer.tick(_delta)
	ws.poll()
	var state := ws.get_ready_state()
	if state==WebSocketPeer.STATE_OPEN:
		if not auth_sent:
			ws.send_text(OS.get_environment("FORGE_SESSION"))
			auth_sent = true
		while ws.get_available_packet_count()>0:
			var msg = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if msg is Dictionary:
				receive(msg)
	elif state==WebSocketPeer.STATE_CLOSED and connected:
		connected = false
		pending = 0
		say("连接已断开，手动编辑和试射仍可用。",GOLD)
	if pending!=0 and Time.get_ticks_msec()>expiry:
		pending = 0
		say("请求超时，已保留原草稿。",RED)
	link_status.text = "本地已连接   /   "+("模型已配置" if online else "模型未配置") if connected else "离线   /   可手动编辑"
	local_button.disabled = not connected or pending!=0
	online_button.disabled = not online or local_button.disabled
	if testing and Time.get_ticks_msec()-started>12000:
		printerr("Forge check timed out")
		quit(1)
	return false

func receive(msg: Dictionary) -> void:
	if msg.get("ready",false):
		connected = true
		online = msg.ai
		if testing:
			send_request(false)
		return
	if pending==0 or msg.get("id")!=pending:
		return
	pending = 0
	if snapshot!=editor.text+"\n"+prompt.text or not ui.visible:
		say("草稿已变化，已丢弃旧回复。",GOLD)
		return
	if msg.has("error"):
		say(msg.error,RED)
		return
	if msg.has("question"):
		say("待你补充后再生成，当前草稿未改动。",GOLD)
		questions.append(msg.question)
		modal.ask(msg,ai_mode)
		if testing:
			if followup=="":
				modal.choose(1)
				modal.reply.text = "射程改为 4 倍"
			else:
				modal.reply.text = "指定弹对"
			modal.submit()
		return
	var problem := Pattern.validate(msg.get("spec"))
	if problem!="":
		say("拒绝生成结果  "+problem,RED)
		return
	set_draft(msg.spec)
	evaluate()
	if testing:
		if prompt.text=="红蓝融合":
			var success: bool = draft.steps[-1].get("contact")=="cross" and draft.steps[-1].get("scope")=="pair" and draft.steps[-1].range_scale==4 and candidate.fusions==1
			print("Questions + live trial ", "PASS" if success else "FAIL")
			quit(0 if success else 1)
		else:
			finish_test()

func send_request(use_ai: bool, continuing:=false) -> void:
	if not continuing:
		followup = ""
		questions.clear()
	ai_mode = use_ai
	if pending!=0 or not connected or (use_ai and not online):
		return
	if prompt.text.strip_edges()=="" or prompt.text.length()>800:
		say("需求须在 1 至 800 字之间。当前 %d 字。" % prompt.text.length(),RED)
		return
	request_id += 1
	pending = request_id
	expiry = Time.get_ticks_msec()+30000
	snapshot = editor.text+"\n"+prompt.text
	var data := {"mode":"ai" if use_ai else "local","prompt":prompt.text,"followup":followup,"questions":questions,"id":pending}
	if use_ai and not tested.is_empty() and tested==editor.text and draft.size()>0:
		data.draft = draft
		data.report = report
	ws.send_text(JSON.stringify(data))
	say("正在请求模型…" if use_ai else "正在解析指令…",BLUE)

func open_forge() -> void:
	lab.stop_beam()
	lab.set_physics_process(false)
	lab.set_process_unhandled_input(false)
	ui.show()
	badge.hide()
	slot = lab.board.grid.find(Circuit.CUSTOM)
	if slot<1:
		slot = lab.selected
	undo_button.disabled = not history.has(lab.board.model)
	evaluate()

func close_forge() -> void:
	var focused := root.gui_get_focus_owner()
	if focused!=null:
		focused.release_focus()
	pending = 0
	ui.hide()
	badge.show()
	lab.set_physics_process(true)
	lab.set_process_unhandled_input(true)
	lab.blocked_click = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func toggle(escape: bool) -> void:
	if is_instance_valid(modal.mask):
		modal.dismiss()
		say("已取消，原草稿保留。",GOLD)
		return
	if ui.visible:
		close_forge()
	elif not escape:
		open_forge()

func set_draft(data: Dictionary) -> void:
	var parts := PackedStringArray()
	for step in data.steps:
		parts.append("    "+JSON.stringify(step,"",false))
	editor.text = '{\n  "name": '+JSON.stringify(data.name)+', "watts": '+str(int(data.watts))+',\n  "steps": [\n'+",\n".join(parts)+"\n  ]\n}"
	editor.scroll_vertical = 0
	if visual:
		show_form(data)

func toggle_json() -> void:
	if visual:
		visual = false
		fields.hide()
		editor.show()
		toggle_view.text = "数值面板"
		return
	evaluate()
	if tested!="":
		visual = true
		show_form(draft)

func show_form(data: Dictionary) -> void:
	form = data.duplicate(true)
	editor.hide()
	fields.show()
	toggle_view.text = "编辑 JSON"
	for child in fields.get_children():
		fields.remove_child(child)
		child.queue_free()
	form_title(form.name+"   /   功耗",0,0,205)
	knob(-1,"watts",300,0,117,1,18,1,"W")
	for i in form.steps.size():
		var action: Dictionary = form.steps[i]
		var step_n: int = form.steps.size()
		var y: int = (24 + 23 * i) if step_n >= 7 else ((26 + 25 * i) if step_n >= 5 else (35 + 34 * i))
		var row_h: int = 22 if step_n >= 7 else 25
		form_title("%02d   %s" % [i+1,Pattern.TITLES[action.op]],0,y,113,row_h)
		match action.op:
			"trail": option(i,"tone",Fusion.TONES,130,y,146,row_h)
			"fusion":
				option(i,"contact",Fusion.MODES,119,y,146,row_h)
				option(i,"scope",Fusion.SCOPES,274,y,143,row_h)
				if step_n<=3:
					form_title("增伤 / 射程",0,139,108)
					knob(i,"gain",122,139,127,1,3,0.1,"倍")
					knob(i,"range_scale",273,139,132,1,5,0.1,"倍")
			"star": form_title("五角星主弹",125,y,238,row_h)
			"ammo": knob(i,"cost",300,y,117,1,8,1,"发 / 次",row_h)
			"visual":
				option(i,"shape",Pattern.RULES.visual.shape,119,y,146,row_h)
				option(i,"palette",Pattern.RULES.visual.palette,274,y,143,row_h)
				if step_n<=3:
					form_title("叠饰 / 尾迹",0,139,108)
					option(i,"accent",Pattern.RULES.visual.accent,119,139,146,25)
					option(i,"trail_fx",Pattern.RULES.visual.trail_fx,274,139,143,25)
			"zone":
				option(i,"trigger",Pattern.RULES.zone.trigger,119,y,96,row_h)
				option(i,"element",Pattern.RULES.zone.element,219,y,96,row_h)
				option(i,"effect",Pattern.RULES.zone.effect,319,y,98,row_h)
			"status":
				option(i,"kind",Pattern.RULES.status.kind,119,y,118,row_h)
				knob(i,"seconds",243,y,82,1.0,4.0,0.1,"s",row_h)
				knob(i,"strength",331,y,86,10,50,1,"%",row_h)
			"motion":
				option(i,"style",Pattern.RULES.motion.style,119,y,116,row_h)
				knob(i,"amp",241,y,84,12,72,1,"px",row_h)
				knob(i,"freq",331,y,86,1.0,6.0,0.1,"Hz",row_h)
			"utility":
				option(i,"kind",Pattern.RULES.utility.kind,119,y,126,row_h)
				knob(i,"seconds",251,y,78,1.5,4.5,0.1,"s",row_h)
				knob(i,"power",335,y,82,20,60,1,"%",row_h)
			"orbit":
				knob(i,"count",113,y,80,2,9,1,"颗",row_h)
				knob(i,"radius",200,y,95,16,100,1,"px",row_h)
				knob(i,"rpm",302,y,115,15,180,1,"转/分",row_h)
			"split":
				knob(i,"count",113,y,92,2,9,1,"发",row_h)
				knob(i,"angle",212,y,93,1,360,1,"°",row_h)
				knob(i,"ratio",312,y,105,5,100,1,"%",row_h)
			"nova":
				knob(i,"count",113,y,140,2,9,1,"发",row_h)
				knob(i,"ratio",262,y,155,5,100,1,"%",row_h)
			"bounce": knob(i,"count",300,y,117,1,4,1,"次",row_h)
			"pierce": knob(i,"count",300,y,117,1,4,1,"次",row_h)
			"speed": knob(i,"factor",300,y,117,0.25,3,0.01,"倍",row_h)
			"turn": knob(i,"degrees",300,y,117,-180,180,1,"°",row_h)
			"blast": form_title("命中溅射    ·    92 px",125,y,235,row_h)
			"seek": form_title("持续追踪最近目标",125,y,235,row_h)
			"wait": form_title("延后一步",125,y,235,row_h)
			"heavy": form_title("速度 × 0.8    ·    射程 −30 px",125,y,271,row_h)

	if form.steps.size()<=3 and not form.steps.any(func(x): return x.op in ["fusion","visual"]):
		for action in form.steps:
			if action.op=="orbit":
				form_title("命中或到期生成燃烧区  ·  持续 %.1f s  ·  按 %d 簇折算灼烧" % [maxf(float(action.seconds)*2.2,2.4),int(action.count)],0,142,415)

func option(i:int,key:String,options:Dictionary,x:int,y:int,w:int=146,h:int=26) -> void:
	var picker := OptionButton.new()
	fields.add_child(picker)
	style_text(picker,13 if h<=22 else 14,TEXT)
	style_text(picker.get_popup(),15,TEXT)
	for name in options:
		picker.add_item(options[name])
	picker.select(maxi(0, options.keys().find(form.steps[i][key])))
	picker.position = Vector2(x,y)
	picker.size = Vector2(w,h)
	picker.item_selected.connect(func(index):
		form.steps[i][key] = options.keys()[index]
		editor.text = JSON.stringify(form,"  ",false)
		schedule_preview()
	)

func form_title(value: String, x: int, y: int, w: int, h: int = 26) -> void:
	var label := Label.new()
	fields.add_child(label)
	style_text(label,13 if h<=22 else 15,TEXT if x==0 else DIM)
	label.text = value
	label.position = Vector2(x+6,y)
	label.size = Vector2(w,h)

func knob(i: int,key: String,x: int,y: int,w: int,low: float,high: float,inc: float,suffix: String,h: int = 25) -> void:
	var control := SpinBox.new()
	fields.add_child(control)
	control.min_value = low
	control.max_value = high
	control.step = inc
	control.suffix = suffix
	var factor := 100 if key in ["ratio","strength","power"] else 1
	control.value = (form.watts if i<0 else form.steps[i][key])*factor
	var line := control.get_line_edit()
	style_text(line,13 if h<=22 else 14,MINT)
	var bg := box(CODE,LINE)
	bg.content_margin_top = 1
	bg.content_margin_bottom = 1
	bg.content_margin_left = 4
	line.add_theme_stylebox_override("normal",bg)
	control.position = Vector2(x,y)
	control.size = Vector2(w,h)
	control.value_changed.connect(func(v):
		if i<0:
			form.watts = int(roundi(v))
		elif key in ["cost","count"]:
			form.steps[i][key] = int(roundi(v))
		else:
			form.steps[i][key] = snappedf(v / float(factor), 0.01)
		editor.text = JSON.stringify(form,"  ",false)
		schedule_preview()
	)



func schedule_preview() -> void:
	# 调参时保留上一帧画面，装配始终等待新草稿校验通过。
	tested = ""
	apply_button.disabled = true
	refresh_at = Time.get_ticks_msec()+180
	say("正在更新试射…",GOLD)

func refresh_preview() -> void:
	evaluate()

func invalidate() -> void:
	refresh_at = 0
	viewer.enable(false)
	install_error = ""
	tested = ""
	apply_button.disabled = true
	say("定义已变化，请重新校验试射。",GOLD)
	ui.queue_redraw()

func say(message: String, color:=MINT) -> void:
	note.text = message
	note.tooltip_text = message
	note.add_theme_color_override("font_color",color)

func evaluate() -> void:
	invalidate()
	if editor.text.length()>2048:
		say("草稿超过 2048 字。",RED)
		return
	var parser := JSON.new()
	if parser.parse(editor.text)!=OK:
		say("JSON 第 %d 行有误，请检查引号与逗号。" % parser.get_error_line(),RED)
		return
	var err := Pattern.validate(parser.data)
	if err!="":
		say(err,RED)
		return
	draft = parser.data
	tested = editor.text
	var base = viewer.baseline()
	report = bench.compare(draft,viewer.model,viewer.patrol,Vector2.RIGHT)
	var clone = base.copy_board()
	install_error = clone.install(1,draft)
	var lab_clone = lab.board.copy_board()
	var lab_err: String = lab_clone.install(slot,draft)
	apply_button.text = "装入靶场电路并返回"
	candidate = {}
	original = {}
	if install_error=="":
		candidate = bench.run(clone,true,viewer.patrol,Vector2.RIGHT)
		original = bench.run(base,true,viewer.patrol,Vector2.RIGHT)
		viewer.configure()
		apply_button.disabled = (lab_err!="")
		var valid := 0
		for row in report:
			if not row.has("error"):
				valid += 1
		if lab_err=="":
			say("已校验 %d / 10 组可运行。可直接右侧裸枪实测，或装入第 %d 格。" % [valid,slot])
		else:
			say("裸枪实测可用（当前靶场装配受限：%s）" % lab_err,GOLD)
	else:
		apply_button.disabled = true
		say(install_error,RED)
	ui.queue_redraw()

func commit() -> void:
	if tested=="" or tested!=editor.text or install_error!="":
		return
	var before = lab.board.copy_board()
	var issue: String = lab.board.install(slot,draft)
	if issue!="":
		say(issue,RED)
		return
	history[lab.board.model] = {"before":before,"after":lab.board.copy_board()}
	lab.selected = slot
	lab.modify("play")
	lab.status = "已装配 "+draft.name+"    F1 可撤销"
	close_forge()

func rollback() -> void:
	var key: int = lab.board.model
	if not history.has(key):
		return
	var item: Dictionary = history[key]
	var board = lab.board
	if board.grid!=item.after.grid or board.dirs!=item.after.dirs or board.boosted[0]!=item.after.boosted[0]:
		say("弹道板已另外改装，已停止覆盖。可用 X 拆除试制件。",GOLD)
		return
	var copy = board.copy_board()
	copy.grid = item.before.grid.duplicate()
	copy.boosted[0] = item.before.boosted[0].duplicate()
	copy.design = item.before.design.duplicate(true)
	if not copy.can_fire():
		say("原配置会超载，请先调整电源。",GOLD)
		return
	board.grid = copy.grid
	board.boosted[0] = copy.boosted[0]
	board.design = copy.design
	history.erase(key)
	lab.modify("play")
	lab.status = "已还原上一次试制前的电路"
	close_forge()

func save_design() -> void:
	evaluate()
	if tested=="":
		return
	var file := FileAccess.open(save_path,FileAccess.WRITE)
	if file==null:
		say("保存失败，请检查目录权限。",RED)
		return
	file.store_string(editor.text)
	file.close()
	say("已保存至本地草稿槽，下次可读取。")

func load_design() -> void:
	if not FileAccess.file_exists(save_path):
		say("还没有保存过草稿。",GOLD)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if Pattern.validate(data)!="":
		say("存档校验失败，保留当前草稿。",RED)
		return
	set_draft(data)
	evaluate()
func box(color: Color, border:=Color.TRANSPARENT, radius:=8, shadow:=0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.border_color = border
	b.set_border_width_all(1 if border.a > 0.001 else 0)
	b.content_margin_left = 10
	b.content_margin_right = 10
	b.content_margin_top = 6
	b.content_margin_bottom = 6
	if shadow > 0:
		b.shadow_size = shadow
		b.shadow_color = Color(0,0,0,0.45)
		b.shadow_offset = Vector2(0,4)
	return b

func style_text(control, size: int, color: Color) -> void:
	control.add_theme_font_override("font",lab.font)
	control.add_theme_font_size_override("font_size",size)
	control.add_theme_color_override("font_color",color)

func place(control: Control,x:int,y:int,w:int,h:int) -> void:
	ui.add_child(control)
	control.position = Vector2(x,y)
	control.size = Vector2(w,h)

func button(title: String, x: int,y: int,w: int,h: int,fn: Callable,primary:=false,subtle:=false) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_text(b,14 if subtle else 15,DARK if primary else (DIM if subtle else TEXT))
	b.add_theme_color_override("font_hover_color",DARK if primary else MINT)
	b.add_theme_color_override("font_pressed_color",TEXT)
	b.add_theme_color_override("font_disabled_color",Color("5E778F"))
	var rad := 14 if subtle else 8
	var normal_bg := MINT if primary else (Color("121F2D") if subtle else Color("172636"))
	var normal_bd := MINT if primary else (Color("263B50") if subtle else Color("2E465D"))
	b.add_theme_stylebox_override("normal",box(normal_bg,normal_bd,rad))
	b.add_theme_stylebox_override("hover",box(Color("8CF7DB") if primary else Color("1D3347"),MINT,rad))
	b.add_theme_stylebox_override("pressed",box(Color("225A55"),MINT,rad))
	b.add_theme_stylebox_override("disabled",box(Color("111B26"),Color("1C2B3B"),rad))
	b.pressed.connect(fn)
	place(b,x,y,w,h)
	return b

func _finalize() -> void:
	if is_instance_valid(viewer):
		viewer.free_sim()

func prism() -> void:
	pending = 0
	prompt.text = "「棱镜」分裂3发，42度，每发45%，4W"
	set_draft({"name":"棱镜","watts":4,"steps":[{"op":"split","count":3,"angle":42,"ratio":0.45}]})
	viewer.laser = true
	viewer.laser_btn.text = "弹种 · 激光"
	evaluate()

func apply_template_spec(spec: Dictionary, desc_text := "") -> void:
	pending = 0
	if desc_text != "":
		prompt.text = desc_text
	else:
		var text := PackedStringArray()
		for step in spec.steps:
			match step.op:
				"fusion": text.append("融合 "+Fusion.MODES[step.contact]+" "+Fusion.SCOPES[step.scope]+" 伤害倍率 %.2f 射程 %.1f 倍" % [step.gain,step.range_scale])
				"trail": text.append(Fusion.TONES[step.tone]+"光幕")
				"split": text.append("分裂%d发，%d度，每发%.0f%%" % [step.count,step.angle,step.ratio*100])
				"nova": text.append("环爆%d发，每发%.0f%%" % [step.count,step.ratio*100])
				"bounce": text.append("弹射%d次" % step.count)
				"pierce": text.append("穿透%d次" % step.count)
				"visual": text.append("%s%s外观" % [Pattern.RULES.visual.palette.get(step.palette,step.palette),Pattern.RULES.visual.shape.get(step.shape,step.shape)])
				"zone": text.append("%s%s场域" % [Pattern.RULES.zone.element.get(step.element,step.element),Pattern.RULES.zone.effect.get(step.effect,step.effect)])
				"status": text.append("附加%s%.1fs" % [Pattern.RULES.status.kind.get(step.kind,step.kind),step.seconds])
				"motion": text.append("%s轨迹" % Pattern.RULES.motion.style.get(step.style,step.style))
				"utility": text.append("%s%.1fs" % [Pattern.RULES.utility.kind.get(step.kind,step.kind),step.seconds])
				"orbit": text.append("%d颗小星星环绕，半径%d，转速%d" % [step.count,step.radius,step.rpm])
				"ammo": text.append("消耗%d发" % step.cost)
				"turn": text.append("偏折%d度" % roundi(step.degrees))
				"speed": text.append(("加速%.2f倍" if step.factor>=1.0 else "减速%.2f倍") % step.factor)
				_: text.append(Pattern.TITLES[step.op])
		prompt.text = "「%s」%s，%dW" % [spec.name,"，".join(text),spec.watts]
	set_draft(spec.duplicate(true))
	evaluate()

func build_ui() -> void:
	template_specs = modal.builtins()
	place(template_picker,354,11,172,36)
	style_text(template_picker,14,TEXT)
	style_text(template_picker.get_popup(),14,TEXT)
	template_picker.add_theme_stylebox_override("normal",box(Color("162637"),Color(MINT,0.45),8))
	template_picker.add_item("选择模板实验…")
	for item in template_specs:
		template_picker.add_item(item.spec.name+" · "+item.category)
	template_picker.item_selected.connect(func(idx: int):
		if idx <= 0:
			return
		apply_template_spec(template_specs[idx - 1].spec)
	)
	button("资源库",536,11,86,36,modal.library)
	button("试试融合",630,11,96,36,func():
		prompt.text = "红蓝子弹融合成紫弹，伤害提高，射程 3 倍"
		send_request(false)
	)
	button("棱镜",734,11,48,36,prism)
	style_text(link_status,14,MINT)
	place(link_status,824,15,264,30)
	button("F1   返回靶场",1100,11,160,36,close_forge)
	var quick_specs := [
		{"name":"星环","watts":4,"steps":[{"op":"star"},{"op":"ammo","cost":2},{"op":"orbit","count":5,"radius":52,"rpm":90,"seconds":1.2,"ratio":0.3}]},
		{"name":"折光追击","watts":6,"steps":[{"op":"split","count":3,"angle":50,"ratio":0.45},{"op":"seek"}]},
		{"name":"星环棱镜","watts":7,"steps":[{"op":"star"},{"op":"ammo","cost":2},{"op":"split","count":3,"angle":44,"ratio":0.45},{"op":"orbit","count":4,"radius":62,"rpm":110,"seconds":1.2,"ratio":0.35}]},
		{"name":"紫晶裂变","watts":8,"steps":[{"op":"trail","tone":"dual"},{"op":"fusion","contact":"cross","scope":"pair","gain":1.6,"range_scale":3.5},{"op":"blast"}]}
	]
	for i in 4:
		var q_spec: Dictionary = quick_specs[i]
		var q_text: String = EXAMPLES[i]
		button(["星环","折光","星棱","紫晶"][i],155+i*74,80,68,30,func(): apply_template_spec(q_spec,q_text),false,true)
	style_text(prompt,16,TEXT)
	prompt.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	prompt.add_theme_color_override("caret_color",MINT)
	prompt.tooltip_text = "最多 800 字。回车换行，点击下方按钮生成。"
	prompt.placeholder_text = "输入想创建的芯片…"
	prompt.add_theme_stylebox_override("normal",box(CODE,LINE))
	prompt.add_theme_stylebox_override("focus",box(CODE,MINT))
	place(prompt,33,121,414,67)
	local_button = button("本地规则生成",33,195,201,33,send_request.bind(false))
	online_button = button("AI 生成 / 修订",246,195,201,33,send_request.bind(true))
	online_button.tooltip_text = "仅点击后向配置的模型发送需求、已校验的草稿和十组测试数据，可能产生费用。"
	style_text(editor,16,TEXT)
	editor.add_theme_stylebox_override("normal",box(CODE,LINE))
	editor.add_theme_stylebox_override("focus",box(CODE,MINT))
	editor.add_theme_color_override("caret_color",MINT)
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.text_changed.connect(invalidate)
	place(editor,32,317,413,189)
	place(fields,27,317,428,189)
	toggle_view = button("编辑 JSON",317,279,130,32,toggle_json)
	button("保存草稿",33,522,129,34,save_design)
	button("读取草稿",174,522,129,34,load_design)
	undo_button = button("撤销装配",315,522,132,34,rollback)
	button("校验试射",33,595,145,46,evaluate)
	apply_button = button("装入电路并返回",190,595,257,46,commit,true)
	style_text(note,15,MINT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(note,33,649,418,47)

func txt(x:float,y:float,s:String,sz:=16,c:=TEXT,w:float=-1) -> void:
	ui.draw_string(lab.font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,w,sz,c)

func paint() -> void:
	ui.draw_rect(Rect2(0,0,1280,720),DARK)
	# 顶栏与微高光分隔
	ui.draw_rect(Rect2(0,0,1280,58),Color("0C1420"))
	ui.draw_line(Vector2(0,58),Vector2(1280,58),I.BORDER,1.4)
	for i in 3:
		var x := 26+i*10
		ui.draw_line(Vector2(x,41),Vector2(x+9,17),MINT if i<2 else I.CYAN,5.2,true)
	txt(73,39,"Circuit Forge",24)
	I.pill(ui,Rect2(246,16,96,26),Color("142334"),I.BORDER)
	ui.draw_string(lab.font,Vector2(246,34),"弹道工作台",HORIZONTAL_ALIGNMENT_CENTER,96,13,DIM)
	# 连接状态胶囊
	I.pill(ui,Rect2(790,13,296,32),Color("101D2B"),Color(MINT if connected else GOLD,0.42))
	ui.draw_circle(Vector2(809,29),6.5,Color(MINT if connected else GOLD,0.18))
	ui.draw_circle(Vector2(809,29),3.8,MINT if connected else GOLD)
	# 卡片容器（带微妙顶部高光与边框层次）
	for r in [Rect2(18,69,444,191),Rect2(18,270,444,298),Rect2(18,578,444,124),
			Rect2(475,69,785,390),Rect2(475,470,404,232),Rect2(890,470,370,232)]:
		I.rounded_box(ui,r,CARD,I.BORDER,10,1.2,true)
	# 区块标题左侧强调条
	for pos in [Vector2(26,86),Vector2(26,285),Vector2(483,85),Vector2(483,486),Vector2(898,486)]:
		ui.draw_rect(Rect2(pos,Vector2(3,18)),MINT)
	txt(38,103,"设计需求",18)
	txt(34,248,"回车换行  ·  点击 AI 按钮才会发送需求与试射报告",13,DIM)
	txt(38,302,"动作电路",18)
	I.pill(ui,Rect2(126,282,78,24),Color("122132"),I.GRID)
	ui.draw_string(lab.font,Vector2(126,299),"最多 6 步",HORIZONTAL_ALIGNMENT_CENTER,78,12,DIM)
	if visual and not form.is_empty():
		var count: int = form.steps.size()
		for j in count:
			var y := 317+(26+25*j if count>=5 else 35+34*j)
			ui.draw_line(Vector2(36,y-3),Vector2(442,y-3),Color(LINE,0.65))
		if count==1 and form.steps[0].op=="split":
			var step:Dictionary = form.steps[0]
			var diag := Rect2(34,404,412,96)
			I.rounded_box(ui,diag,CODE,LINE,8,1.0)
			var p := Vector2(106,452)
			var arc_r := 34.0
			var half_rad := deg_to_rad(float(step.angle)*0.5)
			if step.angle < 360:
				ui.draw_arc(p,arc_r,-half_rad,half_rad,24,Color(MINT,0.28),1.2,true)
			else:
				ui.draw_arc(p,arc_r,0,TAU,32,Color(MINT,0.28),1.2,true)
			ui.draw_line(p-Vector2(56,0),p,Color(MINT,0.22),6.0,true)
			ui.draw_line(p-Vector2(56,0),p,MINT,2.4,true)
			for angle in Pattern.offsets(int(step.count),step.angle):
				var dest := p+Vector2.from_angle(angle)*50.0
				var color := BLUE if angle<0 else (I.IRIS if angle>0 else I.CYAN)
				ui.draw_line(p,dest,Color(color,0.22),5.0,true)
				ui.draw_line(p,dest,color,2.0,true)
				ui.draw_circle(dest,3.0,TEXT)
			I.glow(ui,p,6.0,MINT)
			ui.draw_circle(p,4.2,TEXT)
			txt(196,442,"单支伤害  %d%%  ×  %d 支" % [roundi(step.ratio*100),step.count],15,TEXT)
			txt(196,469,"理论合计  %.0f%%  ·  全命中基准" % (step.count*step.ratio*100),13,GOLD)
	ui.draw_line(Vector2(34,512),Vector2(445,512),LINE)
	viewer.paint()

func test_mouse(pos:Vector2, down:bool) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	root.push_input(move,true)
	var click := InputEventMouseButton.new()
	click.position = pos
	click.global_position = pos
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	root.push_input(click,true)

func finish_test() -> void:
	var previous := prompt.text
	prompt.grab_focus()
	prompt.text = "长文本输入测试".repeat(15)
	prompt.set_caret_column(prompt.text.length())
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	var multiline: bool = prompt.get_line_count()==2 and pending==0 and prompt.get_line_wrap_count(0)>0
	print("Multiline input ",multiline)
	prompt.text = previous
	prompt.release_focus()
	var before: Array = lab.board.grid.duplicate()
	var check_form: bool = fields.visible and not editor.visible
	var first_knob = fields.get_child(1)
	first_knob.value = 7
	check_form = check_form and apply_button.disabled
	evaluate()
	check_form = check_form and draft.watts==7
	save_design()
	first_knob.value = 9
	load_design()
	check_form = check_form and draft.watts==7
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	toggle_json()
	editor.text = "{}"
	evaluate()
	check_form = check_form and apply_button.disabled
	set_draft(form)
	toggle_json()
	check_form = check_form and fields.visible and not editor.visible
	var check_ok: bool = multiline and check_form and draft.get("name")=="星环" and report.size()==10 and candidate.get("damage",0)>0
	commit()
	check_ok = check_ok and lab.board.grid[1]==Circuit.CUSTOM and not ui.visible
	open_forge()
	rollback()
	check_ok = check_ok and lab.board.grid==before and not ui.visible
	var key := InputEventKey.new()
	key.keycode = KEY_F1
	key.pressed = true
	root.push_input(key)
	check_ok = check_ok and ui.visible
	root.push_input(key)
	check_ok = check_ok and not ui.visible
	var ammo_at_entry:int = lab.ammo
	var entry := badge.get_rect().get_center()
	test_mouse(entry,true)
	var mouse_ok:bool = lab.blocked_click and not ui.visible
	test_mouse(entry,false)
	mouse_ok = mouse_ok and ui.visible and not badge.visible and not lab.is_physics_processing()
	for down in [true,false]:
		test_mouse(Vector2(1180,29),down)
	mouse_ok = mouse_ok and not ui.visible and badge.visible and lab.is_physics_processing()
	for down in [true,false]:
		test_mouse(entry,down)
	mouse_ok = mouse_ok and ui.visible and lab.ammo==ammo_at_entry and lab.shots.is_empty()
	print("Mouse open / return / reopen ", "PASS" if mouse_ok else "FAIL")
	if not mouse_ok:
		quit(1)
		return
	modal.folder = "user://test_lib_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	modal.library()
	var base_count: int = modal.entries.size()
	modal.title.text = "测试甲"
	modal.save_current()
	check_ok = check_ok and modal.entries.size()==base_count+1
	modal.dismiss()
	modal.library()
	check_ok = check_ok and modal.entries[0].spec.name=="测试甲"
	modal.load_current()
	check_ok = check_ok and draft.name=="测试甲"
	modal.library()
	modal.erase_current()
	check_ok = check_ok and modal.entries.size()==base_count+1
	modal.erase_current()
	check_ok = check_ok and modal.entries.size()==base_count and draft.name=="测试甲"
	modal.dismiss()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(modal.folder))
	var ammo_before:int = lab.ammo
	prism()
	check_ok = check_ok and viewer.laser and is_instance_valid(viewer.sim)
	viewer.fire_once_for_test(68)
	check_ok = check_ok and viewer.live_damage>0 and viewer.live_peak>=3
	viewer.swap_bare()
	check_ok = check_ok and viewer.bare_only and viewer.live_damage==0
	viewer.swap_bare()
	fields.get_child(3).value = 4
	check_ok = check_ok and refresh_at!=0 and apply_button.disabled
	refresh_preview()
	check_ok = check_ok and candidate.peak==4
	viewer.set_model(1)
	check_ok = check_ok and viewer.laser and viewer.model==1 and candidate.speed==240 and report[0].model==1
	viewer.set_laser(false)
	check_ok = check_ok and not viewer.laser and not viewer.sim.plan.laser
	viewer.change_targets()
	viewer.fire_once_for_test(10)
	check_ok = check_ok and viewer.patrol and lab.board.grid==before and lab.ammo==ammo_before
	viewer.change_targets()
	apply_template_spec(template_specs[0].spec)
	check_ok = check_ok and draft.name==template_specs[0].spec.name and tested!=""
	print("Forge integration + library + live bare sandbox ", "PASS" if check_ok else "FAIL")
	if not check_ok:
		quit(1)
		return
	prompt.text = "红蓝融合"
	send_request(false)
