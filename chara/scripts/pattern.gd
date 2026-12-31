extends RefCounted
# 模块只描述有限动作。先验证整份定义，再编译进射击快照。
const Fusion = preload("res://scripts/fusion.gd")
const RULES := {
	"trail":{"tone":Fusion.TONES},
	"fusion":{"contact":Fusion.MODES,"scope":Fusion.SCOPES,"gain":[1,3],"range_scale":[1,5]},
	"star":{}, "ammo":{"cost":[1,8]},
	"visual":{"shape":{"petal":"樱花瓣","sword":"飞剑","crescent":"月牙剑气","blade":"利刃","crystal":"棱晶",
		"ring":"光环","butterfly":"蝶翼","note":"音符","shuriken":"手里剑","trident":"三叉戟","custom":"矢量定制"},
		"accent":{"none":"无叠饰","crossguard":"剑格","halo":"光晕环","aura_arc":"剑气弧","core_star":"星芒芯","twin_wings":"双翼"},
		"palette":{"sakura":"樱粉","jade":"青玉","ice":"冰蓝","gold":"暖金","amethyst":"星紫","mint":"翠青","ink":"水墨","solar":"琥珀","azure":"湛蓝","pearl":"月白"},
		"trail_fx":{"none":"标准尾迹","petals":"飘瓣","sparks":"星火","mist":"雾韵","ribbon":"剑光带"},
		"scale":[0.75,1.55],"spin":[0.0,8.0]},
	"zone":{"trigger":{"trail":"沿途路径","hit":"命中点","end":"终点"},
		"element":{"ice":"寒冰","fire":"炽炎","poison":"剧毒","void":"虚空引力","volt":"雷电"},
		"effect":{"slow":"减速易伤","dot":"持续灼毒","pull":"牵引聚怪","shock":"周期感电"},
		"radius":[20,88],"seconds":[0.8,3.5],"power":[0.10,0.55]},
	"status":{"kind":{"chill":"寒缓","burn":"燃烧","poison":"剧毒","vuln":"破甲易伤","confuse":"混乱","leech":"微量汲取"},
		"seconds":[1.0,4.0],"strength":[0.10,0.50]},
	"motion":{"style":{"boomerang":"回旋折返","wave":"蛇形波浪","spiral":"螺旋展开","custom":"自绘轨迹"},"amp":[12,72],"freq":[1.0,6.0]},
	"utility":{"kind":{"turret":"迷你浮游炮","convert_shots":"转化敌弹"},"seconds":[1.5,4.5],"power":[0.20,0.60]},
	"orbit":{"count":[2,9],"radius":[16,100],"rpm":[15,180],"seconds":[0.3,2.0],"ratio":[0.05,1.0]},
	"split":{"count":[2,9],"angle":[1,360],"ratio":[0.05,1.0]},
	"nova":{"count":[2,9],"ratio":[0.05,1.0]},
	"bounce":{"count":[1,4]}, "pierce":{"count":[1,4]},
	"turn":{"degrees":[-180,180]},
	"damage":{"mult":[0.5,3.0]},
	"speed":{"factor":[0.25,3.0]},
	"seek":{}, "blast":{}, "wait":{}, "heavy":{}
}
const TITLES := {"damage":"威能倍率","trail":"光幕","fusion":"红蓝融合","star":"星形","ammo":"耗弹","visual":"弹幕外观","orbit":"星焰燃烧","split":"分裂","turn":"偏折","speed":"变速","seek":"索敌Ⅱ","blast":"爆炸","wait":"等待","heavy":"重弹",
	"zone":"元素场域", "status":"附加状态", "motion":"特殊轨迹", "utility":"战术装置", "nova":"原地环爆", "bounce":"自制弹射", "pierce":"自制穿透"}
const EVENTS := ["zone","status","motion","utility"]
const UNIQUE := ["fusion","trail","star","ammo","orbit","blast","nova","bounce","pierce","damage"]
const MAX_MODULE_WATTS := 64
const MAX_GAMEPLAY_STEPS := 12
const MAX_VISUAL_STEPS := 2
const MAX_DISTINCT_STATUS := 3
const MAX_DISTINCT_ZONE := 3
const MAX_DISTINCT_MOTION := 3
const MAX_DISTINCT_UTILITY := 3
const SUBTYPE := {"zone":"effect","status":"kind","motion":"style","utility":"kind"}
const DISTINCT_LIMITS := {"zone":MAX_DISTINCT_ZONE,"status":MAX_DISTINCT_STATUS,
	"motion":MAX_DISTINCT_MOTION,"utility":MAX_DISTINCT_UTILITY}
const MAX_PRIMITIVES := 8
const MIN_WAYPOINTS := 2
const MAX_WAYPOINTS := 8
const PRIMITIVE_TONES := ["main","rim","core","dark"]
const PRIMITIVE_RULES := {
	"circle":{"x":[-12,12],"y":[-12,12],"r":[0.8,10.0]},
	"rect":{"x":[-12,12],"y":[-12,12],"w":[1.2,20],"h":[1.2,20],"rot":[-3.15,3.15]},
	"capsule":{"x":[-12,12],"y":[-12,12],"len":[1.2,20],"r":[0.8,7],"rot":[-3.15,3.15]},
	"poly":{"pts":[-12,12]}
}
const PARAM_NAMES := {
	"mult":"伤害倍率",
	"trigger":"触发时机", "element":"元素", "effect":"效果", "kind":"类型", "style":"轨迹样式",
	"shape":"主体外形", "accent":"叠饰构件", "palette":"主题配色", "trail_fx":"尾迹特效", "scale":"外观缩放", "spin":"自转速度",
	"amp":"振幅", "freq":"频率", "power":"威力", "strength":"强度", "seconds":"持续时间",
	"cost":"弹药消耗", "degrees":"角度", "radius":"半径", "rpm":"转速", "factor":"倍率",
	"tone":"光幕颜色", "contact":"触发方式", "scope":"作用范围", "gain":"伤害倍率",
	"angle":"角度", "range_scale":"射程倍率", "ratio":"伤害比例", "count":"数量"
}

static func number(v: Variant, low: float, high: float, whole:=false) -> bool:
	return (v is float or v is int) and is_finite(v) and v>=low and v<=high and (not whole or floorf(v)==v)

# 矢量几何是封闭的数据格式。越界、缺项、未知字段一律拒绝，禁止软钳制改变轮廓。
static func validate_primitives(items: Variant) -> String:
	if not items is Array or items.is_empty() or items.size() > MAX_PRIMITIVES:
		return "矢量定制需要 1 至 8 个图元。"
	for part in items:
		if not part is Dictionary or not part.get("kind") is String or not PRIMITIVE_RULES.has(part.kind):
			return "图元类型仅允许 circle、rect、capsule、poly。"
		if not part.get("tone") is String or part.tone not in PRIMITIVE_TONES:
			return "图元色槽仅允许 main、rim、core、dark。"
		if not part.get("mirror_y", false) is bool:
			return "图元镜像标记须为布尔值。"
		var rules: Dictionary = PRIMITIVE_RULES[part.kind]
		for key in part:
			if key not in ["kind","tone","mirror_y"] and not rules.has(key):
				return "图元含未注册字段。"
		for key in rules:
			if key == "rot" and not part.has(key):
				continue
			if key == "pts":
				var pts: Variant = part.get(key)
				if not pts is Array or pts.size() < 3 or pts.size() > 8:
					return "多边形须有 3 至 8 个顶点。"
				for pt in pts:
					if not pt is Array or pt.size() != 2 or not number(pt[0],-12,12) or not number(pt[1],-12,12):
						return "多边形顶点须为一对 -12 至 12 的坐标。"
			elif not number(part.get(key), rules[key][0], rules[key][1]):
				return "图元参数 %s 缺失或越界。" % key
	return ""

# 自绘轨迹微 DSL 同样是封闭数据结构：2–8 个相对航点 [fx, fy] ∈ [-1.5, 1.5]，严禁越界或未知字段。
static func validate_waypoints(items: Variant) -> String:
	if not items is Array or items.size() < MIN_WAYPOINTS or items.size() > MAX_WAYPOINTS:
		return "自绘轨迹需要 2 至 8 个相对航点。"
	for pt in items:
		if not pt is Array or pt.size() != 2 or not number(pt[0], -1.5, 1.5) or not number(pt[1], -1.5, 1.5):
			return "轨迹航点须为一对 -1.5 至 1.5 的相对坐标。"
	return ""

static func _clean_label(label: String) -> String:
	var result := ""
	for c in label:
		var code := c.unicode_at(0)
		if code >= 32 and (code < 127 or code > 159):
			result += c
			if result.length() == 8:
				break
	return result

# 纯数值微超限软钳制（仅修正合法动作内的数值范围与整数取整，绝不放行非法动作或越权字段）。
static func clamp_spec(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {"spec": data, "adjustments": PackedStringArray()}
	var copy: Dictionary = data.duplicate(true)
	var notes := PackedStringArray()
	if copy.has("watts") and (copy.watts is float or copy.watts is int) and is_finite(copy.watts):
		var w_raw := float(copy.watts)
		copy.watts = roundi(clampf(w_raw, 1.0, MAX_MODULE_WATTS))
	if copy.get("steps") is Array:
		var steps: Array = copy.steps
		for step in steps:
			if not step is Dictionary or not step.get("op") is String or not RULES.has(step.op):
				continue
			if step.op == "visual":
				if step.get("label") is String:
					step.label = _clean_label(step.label)
				if step.has("primitives") or step.get("shape") == "custom":
					var error := validate_primitives(step.get("primitives"))
					if error != "":
						return {"spec":copy, "adjustments":notes, "error":error}
			elif step.op == "motion":
				if step.get("label") is String:
					step.label = _clean_label(step.label)
				if step.has("waypoints") or step.get("style") == "custom":
					var merr := validate_waypoints(step.get("waypoints"))
					if merr != "":
						return {"spec":copy, "adjustments":notes, "error":merr}
			var limits: Dictionary = RULES[step.op]
			for key in limits:
				if limits[key] is Dictionary or not step.has(key):
					continue
				var val: Variant = step[key]
				if not (val is float or val is int) or not is_finite(val):
					continue
				var span: Array = limits[key]
				var lo := float(span[0])
				var hi := float(span[1])
				var whole: bool = str(key) in ["count", "cost"]
				var raw := float(val)
				var fixed: Variant = roundi(clampf(raw, lo, hi)) if whole else snappedf(clampf(raw, lo, hi), 0.01)
				if raw < lo or raw > hi or (key == "mult" and raw != float(fixed)) or absf(raw - float(fixed)) > 0.005:
					notes.append("「%s · %s」已由 %s 自动调平至 %s（边界 %s 至 %s）" % [TITLES[step.op], PARAM_NAMES[key], str(snappedf(raw, 0.01)), str(fixed), span[0], span[1]])
					step[key] = fixed
				elif whole and not (val is int):
					step[key] = int(fixed)
	return {"spec": copy, "adjustments": notes}

static func validate(data: Variant) -> String:
	if not data is Dictionary or data.size()!=3 or not data.has_all(["name","watts","steps"]):
		return "配方格式有误（边界：仅接受名称、功耗和动作序列三项）。"
	if not data.name is String or data.name.length()>5 or data.name.strip_edges()=="":
		return "芯片名称不符合边界（当前 %d 字，允许 1 至 5 字）。" % (data.name.length() if data.name is String else 0)
	for c in data.name:
		if c.unicode_at(0)<32:
			return "名称中不能包含控制字符。"
	if not number(data.watts,1,MAX_MODULE_WATTS,true):
		return "功耗超出边界（当前 %s，须为 1 至 64 的整数）。" % str(data.watts)
	if not data.steps is Array or data.steps.size()<1:
		return "动作数量不足（边界：至少需要 1 个动作，玩法最多 12 步，外观最多 2 层）。"
	var non_visual := 0
	var branches := 1
	var attributes := {}
	var seen := {"zone":{}, "status":{}, "motion":{}, "utility":{}}
	var visual_count := 0
	for step in data.steps:
		if not step is Dictionary or not step.get("op") is String or not RULES.has(step.op):
			return "包含未在白名单内的未知动作，请检查动作名和参数。"
		if step.op != "visual":
			non_visual += 1
		var limits: Dictionary = RULES[step.op]
		var optional := 0
		if step.op == "visual":
			visual_count += 1
			if visual_count > MAX_VISUAL_STEPS:
				return "弹幕外观最多 2 层。"
			if step.has("label"):
				optional += 1
				if not step.label is String or step.label != _clean_label(step.label):
					return "外观标签最多 8 字，不能含控制字符。"
			if step.has("primitives") or step.get("shape") == "custom":
				optional += 1
				var error := validate_primitives(step.get("primitives"))
				if error != "":
					return error
		elif non_visual > MAX_GAMEPLAY_STEPS:
			return "玩法动作超出边界：最多 12 步。"
		if step.op == "motion":
			if step.has("label"):
				optional += 1
				if not step.label is String or step.label != _clean_label(step.label):
					return "轨迹标签最多 8 字，不能含控制字符。"
			if step.has("waypoints") or step.get("style") == "custom":
				optional += 1
				if step.get("style") != "custom":
					return "仅自绘轨迹允许附带航点列表。"
				var merr := validate_waypoints(step.get("waypoints"))
				if merr != "":
					return merr
		if step.size()!=limits.size()+1+optional:
			return "「%s」参数缺失或含多余字段（需要 %d 项参数）。" % [TITLES[step.op], limits.size()]
		for key in limits:
			if limits[key] is Dictionary:
				if not step.get(key) is String or not limits[key].has(step[key]):
					return "「%s · %s」选项无效（允许：%s）。" % [TITLES[step.op], PARAM_NAMES[key], " / ".join(PackedStringArray(limits[key].values()))]
				continue
			var span: Array = limits[key]
			var whole: bool = str(key) in ["count","cost"]
			if not number(step.get(key),span[0],span[1],whole):
				return "「%s · %s」超出边界：当前 %s（范围 %s 至 %s%s）。" % [TITLES[step.op], PARAM_NAMES[key], str(step.get(key)), span[0], span[1], "，须为整数" if whole else ""]
		if step.op=="trail" and step.tone=="dual":
			branches *= 2
		if step.op in ["split","orbit","nova"]:
			branches *= int(step.count)
			if branches>12:
				return "单模块总分支超出边界：当前 %d 支（允许 ≤ 12 支，请降低分裂/环爆/星环数量）。" % branches
		if step.op in EVENTS:
			var field: String = SUBTYPE[step.op]
			var subtype: String = step[field]
			var kinds: Dictionary = seen[step.op]
			if kinds.has(subtype):
				return "「%s · %s」只能出现一次（同类效果不可重复）。" % [TITLES[step.op], limits[field][subtype]]
			kinds[subtype] = true
			if kinds.size() > DISTINCT_LIMITS[step.op]:
				return "「%s」种类过多：单芯片最多 %d 种不同效果。" % [TITLES[step.op], DISTINCT_LIMITS[step.op]]
		elif step.op in UNIQUE:
			if attributes.has(step.op):
				return "「%s」只能出现一次（单芯片同类机制上限为 1）。" % TITLES[step.op]
			attributes[step.op] = true
	if branches>12:
		return "单模块总分支超出边界：当前 %d 支（允许 ≤ 12 支）。" % branches
	if attributes.has("fusion") and not attributes.has("trail"):
		return "「红蓝融合」缺少前置光幕（边界：融合必须同时包含「光幕」动作）。"
	return ""

static func needs_projectile(_data: Dictionary) -> bool:
	return false

static func star_points(center: Vector2, radius: float, phase: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		points.append(center+Vector2.from_angle(phase+i*PI/5.0)*radius*(1.0 if i%2==0 else 0.45))
	return points

static func offsets(count: int, arc: float) -> Array:
	var angles := []
	var stride := deg_to_rad(arc)/(count if arc>=360 else count-1)
	for i in count:
		angles.append((i-(count-1)*0.5)*stride)
	return angles

static func title(chip: Variant) -> String:
	return TITLES[chip.op] if chip is Dictionary else str(chip)
