extends RefCounted
const Pattern = preload("res://scripts/pattern.gd")
const Fusion = preload("res://scripts/fusion.gd")
const CATEGORIES := ["弹丸交互","视觉拖尾","弹道行为","复合模块"]
var folder := "user://forge_presets"
var app
var mask: ColorRect
var panel: Panel
var reply: TextEdit
var answers := []
var selected := -1
var warning: Label
var resource_list: ItemList
var filter: OptionButton
var category: OptionButton
var title: LineEdit
var info: Label
var del_button: Button
var entries := []
var deleting := false
var current := {}
var use_ai := false

func _init(owner):
	app = owner

func dismiss() -> void:
	if is_instance_valid(mask):
		app.ui.remove_child(mask)
		mask.queue_free()
		mask = null
	answers.clear()

func modal(text: String) -> void:
	dismiss()
	mask = ColorRect.new()
	mask.color = Color("040911e3")
	app.place(mask,0,0,1280,720)
	panel = Panel.new()
	mask.add_child(panel)
	panel.position = Vector2(208,62)
	panel.size = Vector2(864,596)
	panel.add_theme_stylebox_override("panel",app.box(app.CARD,Color(app.MINT,0.45),12,24))
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel",app.box(Color("0B1420"),Color.TRANSPARENT,10))
	put(bar,2,2,860,64)
	var sep := ColorRect.new()
	sep.color = app.I.BORDER
	put(sep,2,66,860,1)
	label(text,34,18,650,38,22,app.MINT)
	btn("取消   Esc",712,15,120,36,dismiss)

func put(c: Control,x:int,y:int,w:int,h:int) -> void:
	panel.add_child(c)
	c.position = Vector2(x,y)
	c.size = Vector2(w,h)

func label(text:String,x:int,y:int,w:int,h:int,size:int,color:Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app.style_text(l,size,color)
	put(l,x,y,w,h)
	return l

func btn(text:String,x:int,y:int,w:int,h:int,action:Callable,primary:=false) -> Button:
	var b: Button = app.button(text,x,y,w,h,action,primary)
	b.reparent(panel,false)
	return b

func ask(msg: Dictionary, ai: bool) -> void:
	modal("需要你的选择    /    "+("AI 生成" if ai else "本地规则"))
	use_ai = ai
	selected = -1
	label(msg.question,34,69,790,62,19,app.TEXT)
	for i in msg.choices.size():
		var b := btn("%d     %s" % [i+1,msg.choices[i]],34,142+i*59,796,53,choose.bind(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.tooltip_text = msg.choices[i]
		answers.append(b)
	label("补充要求    /    可以只选方案，也可以直接写你的想法",34,322,785,34,16,app.DIM)
	reply = TextEdit.new()
	app.style_text(reply,17,app.TEXT)
	reply.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	reply.placeholder_text = "例如：只让同一次发射的指定弹对融合，射程改为 4 倍。"
	reply.add_theme_stylebox_override("normal",app.box(app.CODE,app.LINE))
	reply.add_theme_stylebox_override("focus",app.box(app.CODE,app.MINT))
	put(reply,34,366,796,104)
	warning = label("发送补充给模型可能收费。原草稿暂不变。" if ai else "等待答复。取消会保留之前的草稿。",34,494,557,70,15,app.GOLD)
	btn("发送给 AI" if ai else "确认并继续",623,507,207,48,submit,true)
	reply.grab_focus()

func choose(i:int) -> void:
	selected = i
	for j in answers.size():
		var b: Button = answers[j]
		b.add_theme_stylebox_override("normal",app.box(Color("1e514e") if j==i else app.LINE,app.MINT if j==i else app.LINE))
	reply.grab_focus()

func submit() -> void:
	var text := reply.text.strip_edges()
	if text=="" and selected<0:
		warning.text = "请先选择一个方案或填写回复。"
		return
	if not app.connected:
		warning.text = "连接已断开，原草稿未更改。"
		return
	if selected>=0:
		text = answers[selected].tooltip_text+"\n"+text
	if app.followup.length()+text.length()>1195:
		warning.text = "补充内容过长，请精简或重新描述。"
		return
	app.followup += "\n"+text
	dismiss()
	app.send_request(use_ai,true)

static func builtins() -> Array:
	var rows := []
	rows.append({"category":CATEGORIES[0],"path":"","spec":{"name":"紫晶裂变","watts":8,"steps":[
		{"op":"trail","tone":"dual"},{"op":"fusion","contact":"cross","scope":"pair","gain":1.6,"range_scale":3.5},{"op":"blast"}]}})
	rows.append({"category":CATEGORIES[3],"path":"","spec":{"name":"双星超新星","watts":7,"steps":[
		{"op":"star"},{"op":"trail","tone":"dual"},{"op":"fusion","contact":"touch","scope":"pair","gain":1.8,"range_scale":3.5},
		{"op":"orbit","count":4,"radius":56,"rpm":120,"seconds":1.1,"ratio":0.35}]}})
	rows.append({"category":CATEGORIES[2],"path":"","spec":{"name":"极光折跃","watts":5,"steps":[
		{"op":"speed","factor":1.6},{"op":"turn","degrees":-18},{"op":"seek"},{"op":"blast"}]}})
	rows.append({"category":CATEGORIES[3],"path":"","spec":{"name":"星环棱镜","watts":7,"steps":[
		{"op":"star"},{"op":"ammo","cost":2},{"op":"split","count":3,"angle":44,"ratio":0.45},
		{"op":"orbit","count":4,"radius":62,"rpm":110,"seconds":1.2,"ratio":0.35}]}})
	rows.append({"category":CATEGORIES[2],"path":"","spec":{"name":"折光追击","watts":6,"steps":[
		{"op":"split","count":3,"angle":50,"ratio":0.45},{"op":"seek"}]}})
	rows.append({"category":CATEGORIES[1],"path":"","spec":{"name":"折射光幕","watts":6,"steps":[
		{"op":"trail","tone":"blue"},{"op":"turn","degrees":-24},{"op":"speed","factor":1.4},{"op":"seek"}]}})
	rows.append({"category":CATEGORIES[3],"path":"","spec":{"name":"聚星爆裂","watts":7,"steps":[
		{"op":"star"},{"op":"speed","factor":1.45},{"op":"seek"},{"op":"blast"},
		{"op":"orbit","count":5,"radius":68,"rpm":120,"seconds":1.1,"ratio":0.35}]}})
	rows.append({"category":CATEGORIES[2],"path":"","spec":{"name":"棱镜","watts":4,"steps":[
		{"op":"split","count":3,"angle":42,"ratio":0.45}]}})
	for mode in Fusion.MODES:
		rows.append({"category":CATEGORIES[0],"path":"","spec":{"name":Fusion.MODES[mode],"watts":6,"steps":[
			{"op":"trail","tone":"dual"},{"op":"fusion","contact":mode,"scope":"module","gain":1.5,"range_scale":3}]}})
	for tone in Fusion.TONES:
		rows.append({"category":CATEGORIES[1],"path":"","spec":{"name":"双光幕" if tone=="dual" else Fusion.TONES[tone]+"光幕","watts":2,"steps":[{"op":"trail","tone":tone}]}})
	rows.append({"category":CATEGORIES[2],"path":"","spec":{"name":"星雨","watts":4,"steps":[{"op":"split","count":5,"angle":60,"ratio":0.3},{"op":"seek"}]}})
	rows.append({"category":CATEGORIES[3],"path":"","spec":{"name":"星环","watts":4,"steps":[{"op":"star"},{"op":"ammo","cost":2},{"op":"orbit","count":5,"radius":52,"rpm":90,"seconds":1.2,"ratio":0.3}]}})
	return rows

func picker(items:Array,x:int,y:int,w:int) -> OptionButton:
	var p := OptionButton.new()
	app.style_text(p,16,app.TEXT)
	app.style_text(p.get_popup(),16,app.TEXT)
	for name in items:
		p.add_item(name)
	put(p,x,y,w,38)
	return p

func library() -> void:
	app.pending = 0
	modal("资源库    /    模块预设")
	current = {}
	var json := JSON.new()
	if app.editor.text.length()<=2048 and json.parse(app.editor.text)==OK and Pattern.validate(json.data)=="":
		current = json.data.duplicate(true)
	filter = picker(["全部分类"]+CATEGORIES,34,80,370)
	filter.item_selected.connect(func(_i): refresh())
	resource_list = ItemList.new()
	app.style_text(resource_list,16,app.TEXT)
	resource_list.add_theme_stylebox_override("panel",app.box(app.CODE,app.LINE))
	resource_list.add_theme_constant_override("v_separation",10)
	resource_list.item_selected.connect(describe)
	put(resource_list,34,128,370,362)
	label("选中资源",435,81,350,28,17,app.MINT)
	var detail_bg := Panel.new()
	detail_bg.add_theme_stylebox_override("panel",app.box(app.CODE,app.I.BORDER,8))
	put(detail_bg,435,114,390,104)
	info = label("",451,126,358,86,15,app.TEXT)
	btn("载入到草稿",435,232,188,42,load_current)
	del_button = btn("删除预设",637,232,188,42,erase_current)
	var mid_sep := ColorRect.new()
	mid_sep.color = app.I.GRID
	put(mid_sep,435,289,390,1)
	label("另存当前草稿   ·   载入后可继续编辑",435,303,395,34,15,app.MINT)
	title = LineEdit.new()
	title.max_length = 5
	title.placeholder_text = "预设名称，最多五字"
	app.style_text(title,16,app.TEXT)
	title.add_theme_stylebox_override("normal",app.box(app.CODE,app.LINE))
	put(title,435,353,188,40)
	category = picker(CATEGORIES,635,353,190)
	var save := btn("保存为新预设",435,410,390,44,save_current,true)
	save.disabled = current.is_empty()
	if not current.is_empty():
		title.text = current.name
		category.select(3)
		for step in current.steps:
			if step.op=="fusion":
				category.select(0)
				break
			if step.op=="trail":
				category.select(1)
	warning = label("草稿需要先通过校验。" if current.is_empty() else "内置预设只读。删除自建预设不会影响已装配的副本。",34,506,785,65,16,app.GOLD)
	refresh()

func refresh() -> void:
	resource_list.clear()
	entries.clear()
	var items := builtins()
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".json"):
				continue
			var path := folder.path_join(file)
			var obj = JSON.parse_string(FileAccess.get_file_as_string(path))
			if obj is Dictionary and obj.get("category") in CATEGORIES and Pattern.validate(obj.get("spec"))=="":
				items.push_front({"path":path,"category":obj.category,"spec":obj.spec})
	for item in items:
		if filter.selected>0 and item.category!=CATEGORIES[filter.selected-1]:
			continue
		entries.append(item)
		resource_list.add_item(("内置" if item.path=="" else "自建")+"    /    "+item.category+"    ·    "+item.spec.name)
	if not entries.is_empty():
		resource_list.select(0)
		describe(0)

func describe(i:int) -> void:
	selected = i
	deleting = false
	var entry: Dictionary = entries[i]
	del_button.disabled = entry.path==""
	del_button.text = "删除预设"
	var actions := PackedStringArray()
	for step in entry.spec.steps:
		if step.op=="fusion":
			actions.append(Fusion.MODES[step.contact]+" / "+Fusion.SCOPES[step.scope])
		else:
			actions.append(Pattern.TITLES[step.op])
	info.text = "%s    ·    %d W\n%s" % [entry.spec.name,entry.spec.watts," → ".join(actions)]

func save_current() -> void:
	if current.is_empty():
		return
	var spec: Dictionary = current.duplicate(true)
	spec.name = title.text.strip_edges()
	if Pattern.validate(spec)!="":
		warning.text = "请输入有效的预设名。"
		return
	filter.select(0)
	refresh()
	for item in entries:
		if item.spec.name==spec.name and item.category==CATEGORIES[category.selected]:
			warning.text = "该类别已有同名预设，请换个名字。"
			return
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join("%d_%d.json" % [int(Time.get_unix_time_from_system()*1000000),Time.get_ticks_usec()])
	var f := FileAccess.open(path,FileAccess.WRITE)
	if f==null:
		warning.text = "写入失败，请检查目录权限。"
		return
	f.store_string(JSON.stringify({"category":CATEGORIES[category.selected],"spec":spec}))
	f.close()
	refresh()
	warning.text = "已保存「"+spec.name+"」。可在同类资源中找到。"

func load_current() -> void:
	if entries.is_empty():
		return
	var item: Dictionary = entries[selected].spec
	var text := PackedStringArray()
	for step in item.steps:
		match step.op:
			"fusion": text.append("融合 "+Fusion.MODES[step.contact]+" "+Fusion.SCOPES[step.scope]+" 伤害倍率 %.2f 射程 %.1f 倍" % [step.gain,step.range_scale])
			"trail": text.append(Fusion.TONES[step.tone]+"光幕")
			"split": text.append("分裂%d发，%d度，每发%.0f%%" % [step.count,step.angle,step.ratio*100])
			"orbit": text.append("%d颗小星星环绕，半径%d，转速%d" % [step.count,step.radius,step.rpm])
			"ammo": text.append("消耗%d发" % step.cost)
			"turn": text.append("偏折%d度" % roundi(step.degrees))
			"speed": text.append(("加速%.2f倍" if step.factor>=1.0 else "减速%.2f倍") % step.factor)
			_: text.append(Pattern.TITLES[step.op])
	app.prompt.text = "「%s」%s，%dW" % [item.name,"，".join(text),item.watts]
	app.set_draft(item)
	app.evaluate()
	dismiss()

func erase_current() -> void:
	if entries.is_empty() or entries[selected].path=="":
		return
	if not deleting:
		deleting = true
		del_button.text = "再次点击确认删除"
		return
	if DirAccess.remove_absolute(entries[selected].path)==OK:
		warning.text = "已删除预设，已有草稿和装配保持不变。"
		refresh()
	else:
		warning.text = "删除失败，请检查文件。"
