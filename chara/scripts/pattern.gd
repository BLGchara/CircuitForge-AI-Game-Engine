extends RefCounted
# 模块只描述有限动作。先验证整份定义，再编译进射击快照。
const Fusion = preload("res://scripts/fusion.gd")
const RULES := {
	"trail":{"tone":Fusion.TONES},
	"fusion":{"contact":Fusion.MODES,"scope":Fusion.SCOPES,"gain":[1,3],"range_scale":[1,5]},
	"star":{}, "ammo":{"cost":[1,8]},
	"orbit":{"count":[2,9],"radius":[16,100],"rpm":[15,180],"seconds":[0.3,2.0],"ratio":[0.05,1.0]},
	"split":{"count":[2,9],"angle":[1,360],"ratio":[0.05,1.0]},
	"nova":{"count":[2,9],"ratio":[0.05,1.0]},
	"bounce":{"count":[1,4]}, "pierce":{"count":[1,4]},
	"turn":{"degrees":[-180,180]},
	"speed":{"factor":[0.25,3.0]},
	"seek":{}, "blast":{}, "wait":{}, "heavy":{}
}
const TITLES := {"trail":"光幕","fusion":"红蓝融合","star":"星形","ammo":"耗弹","orbit":"星焰燃烧","split":"分裂","turn":"偏折","speed":"变速","seek":"索敌Ⅱ","blast":"爆炸","wait":"等待","heavy":"重弹",
	"nova":"原地环爆", "bounce":"自制弹射", "pierce":"自制穿透"}
const UNIQUE := ["fusion","trail","star","ammo","orbit","blast","nova","bounce","pierce"]

static func number(v: Variant, low: float, high: float, whole:=false) -> bool:
	return (v is float or v is int) and is_finite(v) and v>=low and v<=high and (not whole or floorf(v)==v)

static func validate(data: Variant) -> String:
	if not data is Dictionary or data.size()!=3 or not data.has_all(["name","watts","steps"]):
		return "顶层只接受 name、watts、steps。"
	if not data.name is String or data.name.length()>5 or data.name.strip_edges()=="":
		return "名称须为 1 至 5 字。"
	for c in data.name:
		if c.unicode_at(0)<32:
			return "名称中不能有控制字符。"
	if not number(data.watts,1,18,true):
		return "功耗必须为 1 至 18 的整数。"
	if not data.steps is Array or data.steps.size()<1 or data.steps.size()>6:
		return "需要 1 至 6 个动作。"
	var branches := 1
	var attributes := {}
	for step in data.steps:
		if not step is Dictionary or not step.get("op") is String or not RULES.has(step.op):
			return "未知动作。请检查动作名和参数。"
		var limits: Dictionary = RULES[step.op]
		if step.size()!=limits.size()+1:
			return step.op+" 参数缺失或含额外字段。"
		for key in limits:
			if limits[key] is Dictionary:
				if not step.get(key) is String or not limits[key].has(step[key]):
					return "不支持的选项 "+key
				continue
			var span: Array = limits[key]
			if not number(step.get(key),span[0],span[1],key in ["count","cost"]):
				return "%s 范围 %s 至 %s" % [key,span[0],span[1]]
		if step.op=="trail" and step.tone=="dual":
			branches *= 2
		if step.op in ["split","orbit","nova"]:
			branches *= int(step.count)
			if branches>12:
				return "单模块最多产生 12 支。请降低分裂数量。"
		if step.op in UNIQUE:
			if attributes.has(step.op):
				return TITLES[step.op]+"只能出现一次。"
			attributes[step.op] = true
	if branches>12:
		return "单模块最多产生 12 支。"
	if attributes.has("fusion") and not attributes.has("trail"):
		return "融合规则需要光幕标签，请添加 trail。"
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
