extends RefCounted

# 游戏内离线自然语言直造试制芯片解析器（100% 纯 GDScript，零外部依赖，严格经 pattern.gd 白名单校验）
# 让玩家在训练靶场与回合整备页直接输入中文描述（如「炎星」星形 分裂3发 48度 索敌 爆炸 6W）即时打造并装配试制件！

const Pattern = preload("res://scripts/pattern.gd")

const LIBRARY_PATH := "user://custom_blueprints.json"
const MAX_SAVED := 12

const EXAMPLES := [
	"「炎星」星形，分裂3发，48度，每发45%，爆炸，6W",
	"「折光」加速1.5倍，偏折-20度，索敌，爆炸，5W",
	"「星环雨」星形，消耗2发，5颗小星星环绕，半径58，转速110，持续1.2秒，4W",
	"「紫晶链」红蓝融合，拖尾交叉，指定弹对，伤害1.7倍，射程3.5倍，7W"
]

static func load_library(path := LIBRARY_PATH) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Array):
		return out
	for item in parsed:
		if not (item is Dictionary):
			continue
		var spec_raw = item.get("spec", item)
		if not (spec_raw is Dictionary):
			continue
		var spec: Dictionary = spec_raw.duplicate(true)
		if Pattern.validate(spec) != "":
			continue
		var prompt_s: String = String(item.get("prompt", ""))
		out.append({"spec": spec, "prompt": prompt_s})
		if out.size() >= MAX_SAVED:
			break
	return out

static func _write_library(items: Array, path := LIBRARY_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(items, "  "))
	f.close()
	return true

static func save_blueprint(spec: Dictionary, prompt_text := "", path := LIBRARY_PATH) -> Dictionary:
	var copy: Dictionary = spec.duplicate(true)
	var err: String = Pattern.validate(copy)
	if err != "":
		return {"ok": false, "error": err, "library": load_library(path)}
	var lib: Array = load_library(path)
	var target_name: String = String(copy.get("name", ""))
	var filtered: Array = []
	for item in lib:
		var s: Dictionary = item.spec
		if String(s.get("name", "")) != target_name:
			filtered.append(item)
	filtered.push_front({"spec": copy, "prompt": prompt_text.strip_edges().substr(0, 300)})
	if filtered.size() > MAX_SAVED:
		filtered = filtered.slice(0, MAX_SAVED)
	if not _write_library(filtered, path):
		return {"ok": false, "error": "本地芯片库写入失败", "library": lib}
	return {"ok": true, "error": "", "library": filtered}

static func delete_blueprint(name_key: String, path := LIBRARY_PATH) -> Array:
	var lib: Array = load_library(path)
	var filtered: Array = []
	for item in lib:
		var s: Dictionary = item.spec
		if String(s.get("name", "")) != name_key:
			filtered.append(item)
	_write_library(filtered, path)
	return filtered

static func _regex_first(pattern_s: String, text: String) -> RegExMatch:
	var rx := RegEx.new()
	rx.compile(pattern_s)
	return rx.search(text)

static func _normalize_cn_digits(text: String) -> String:
	var map := {"一": "1", "二": "2", "两": "2", "三": "3", "四": "4", "五": "5", "六": "6", "七": "7", "八": "8", "九": "9"}
	var rx := RegEx.new()
	rx.compile("[一二两三四五六七八九](?=[发枚颗个次])")
	var out := text
	var ms := rx.search_all(text)
	for i in range(ms.size() - 1, -1, -1):
		var m: RegExMatch = ms[i]
		var ch := m.get_string()
		out = out.substr(0, m.get_start()) + String(map.get(ch, ch)) + out.substr(m.get_end())
	return out

static func parse(prompt: String) -> Dictionary:
	var raw := prompt.strip_edges()
	if raw == "" or raw.length() > 300:
		return {"ok": false, "error": "请输入 1 至 300 字的中文模块描述。"}
	if _regex_first("黑洞|回旋|吸引|穿墙|附着|闪电|雷电|追踪玩家|召唤|传导", raw) != null:
		return {"ok": false, "error": "该效果不在安全指令集内，试试：分裂、偏折、加速、索敌、重弹、爆炸、星形、环绕、红蓝融合。"}

	var words := _normalize_cn_digits(raw)
	var steps: Array = []

	var name_m := _regex_first("[「『“](.{1,5}?)[」』”]", raw)
	var watts_m := _regex_first("(\\d+)\\s*(?:[wW]|点电力|瓦)", raw)

	if _regex_first("星形|星型|五角星|星星弹|星状", words) != null:
		steps.append({"op": "star"})

	var cost_m := _regex_first("(?:消耗|耗弹|扣除|扣|耗费)\\s*(\\d+)\\s*(?:发|枚|颗)?", words)
	if cost_m != null:
		steps.append({"op": "ammo", "cost": clampi(int(cost_m.get_string(1)), 1, 8)})

	if _regex_first("环绕|星环|圆环|公转|小星星|燃烧|灼烧|火焰区", words) != null:
		var cnt_m := _regex_first("(\\d+)\\s*[枚个颗发]\\s*(?:小?星|环绕|子弹)", words)
		var rad_m := _regex_first("半径\\s*(?:为|是|设为)?\\s*(\\d+)", words)
		var rpm_m := _regex_first("(?:转速(?:为)?|每分钟)\\s*(\\d+)", words)
		var sec_m := _regex_first("持续\\s*(\\d+(?:\\.\\d+)?)\\s*秒", words)
		var rat_m := _regex_first("(?:单颗|每颗|小星).*?(\\d+)\\s*[%％]", words)
		steps.append({
			"op": "orbit",
			"count": clampi(int(cnt_m.get_string(1)) if cnt_m != null else 5, 2, 9),
			"radius": clampi(int(rad_m.get_string(1)) if rad_m != null else 54, 16, 100),
			"rpm": clampi(int(rpm_m.get_string(1)) if rpm_m != null else 100, 15, 180),
			"seconds": clampf(float(sec_m.get_string(1)) if sec_m != null else 1.2, 0.3, 2.0),
			"ratio": clampf((float(rat_m.get_string(1)) / 100.0) if rat_m != null else 0.32, 0.05, 1.0)
		})

	if _regex_first("融合|合体|红蓝合|合并成紫", raw) != null:
		var contact := "cross"
		if _regex_first("弹体触尾|触尾", raw) != null:
			contact = "touch"
		elif _regex_first("弹体相撞|相撞|相碰", raw) != null:
			contact = "body"
		var scope := "pair"
		if _regex_first("世界|全局|全场", raw) != null:
			scope = "world"
		elif _regex_first("同枪|同一把枪", raw) != null:
			scope = "gun"
		elif _regex_first("同模块|同一模块", raw) != null:
			scope = "module"
		var gain_m := _regex_first("伤害(?:倍率)?(?:为|改成|改为)?\\s*(\\d+(?:\\.\\d+)?)\\s*[倍xX×]?", raw)
		var rng_m := _regex_first("射程(?:倍率)?(?:为|改成|改为)?\\s*(\\d+(?:\\.\\d+)?)\\s*[倍xX×]?", raw)
		steps.append({"op": "trail", "tone": "dual"})
		steps.append({
			"op": "fusion",
			"contact": contact,
			"scope": scope,
			"gain": clampf(float(gain_m.get_string(1)) if gain_m != null else 1.6, 1.0, 3.0),
			"range_scale": clampf(float(rng_m.get_string(1)) if rng_m != null else 3.2, 1.0, 5.0)
		})
	elif _regex_first("光幕|拖尾|红蓝双发", raw) != null:
		var tone := "dual" if ("红" in raw and "蓝" in raw) else ("blue" if "蓝" in raw else ("purple" if "紫" in raw else "red"))
		steps.append({"op": "trail", "tone": tone})

	var op_rx := RegEx.new()
	op_rx.compile("分裂|偏折|加速|减速|索敌|追踪|重弹|爆炸|等待")
	for m in op_rx.search_all(words):
		if steps.size() >= 6:
			break
		var tok := m.get_string()
		var tail := words.substr(m.get_end())
		if tok == "分裂":
			var n_m := _regex_first("^(?:成|为)?\\s*(\\d+)", tail)
			var a_m := _regex_first("(\\d+)\\s*[度°]", tail.substr(0, mini(24, tail.length())))
			var r_m := _regex_first("(\\d+)\\s*[%％]", tail.substr(0, mini(28, tail.length())))
			steps.append({
				"op": "split",
				"count": clampi(int(n_m.get_string(1)) if n_m != null else 3, 2, 9),
				"angle": clampi(int(a_m.get_string(1)) if a_m != null else 45, 1, 360),
				"ratio": clampf((float(r_m.get_string(1)) / 100.0) if r_m != null else 0.42, 0.05, 1.0)
			})
		elif tok == "偏折":
			var d_m := _regex_first("^\\s*(-?\\d+)", tail)
			steps.append({"op": "turn", "degrees": clampi(int(d_m.get_string(1)) if d_m != null else 20, -180, 180)})
		elif tok == "加速" or tok == "减速":
			var f_m := _regex_first("^\\s*(\\d+(?:\\.\\d+)?)\\s*倍?", tail)
			var def_f := 1.5 if tok == "加速" else 0.7
			steps.append({"op": "speed", "factor": clampf(float(f_m.get_string(1)) if f_m != null else def_f, 0.25, 3.0)})
		elif tok == "爆炸":
			if not steps.any(func(s): return s.op == "blast"):
				steps.append({"op": "blast"})
		elif tok == "索敌" or tok == "追踪":
			steps.append({"op": "seek"})
		elif tok == "重弹":
			steps.append({"op": "heavy"})
		elif tok == "等待":
			steps.append({"op": "wait"})

	if steps.is_empty():
		return {"ok": false, "error": "未能识别有效动作。示例：「炎星」星形，分裂3发，48度，索敌，爆炸，6W"}

	var auto_name := "自制芯"
	if name_m != null:
		auto_name = name_m.get_string(1).strip_edges()
	elif steps.any(func(s): return s.op == "fusion"):
		auto_name = "紫晶芯"
	elif steps.any(func(s): return s.op == "orbit"):
		auto_name = "星环芯"
	elif steps.any(func(s): return s.op == "split"):
		auto_name = "棱镜芯"
	var watts := clampi(int(watts_m.get_string(1)) if watts_m != null else mini(12, 2 + steps.size()), 1, 18)
	var spec := {"name": auto_name.substr(0, 5), "watts": watts, "steps": steps.slice(0, 6)}
	var err := Pattern.validate(spec)
	if err != "":
		return {"ok": false, "error": "未通过沙盒白名单校验：" + err, "spec": spec}
	var titles: Array[String] = []
	for st in spec.steps:
		titles.append(Pattern.title(st))
	return {"ok": true, "spec": spec, "summary": "「%s」 %dW · %s" % [spec.name, spec.watts, " → ".join(titles)]}

# ECHO 语境感知自动灵感芯片合成器：读取玩家当前枪械类型、剩余电力余量与已有共振，一键量身定制可装入的高协同试制芯片。
static func synthesize_for_board(board, seed_i := 0) -> Dictionary:
	var p: Dictionary = board.compile_plan()
	var is_laser: bool = bool(p.get("laser", false))
	var old_custom_w: int = int(board.design.get("watts", 0)) if board.grid.has("试制") else 0
	var free_w: int = maxi(3, int(board.limit()) - int(board.power()) + old_custom_w)
	var target_w: int = clampi(free_w, 3, 8)
	var laser_prompts := [
		"「光折」分裂3发，44度，每发45%%，索敌，%dW" % mini(target_w, 5),
		"「虹爆」加速1.5倍，分裂3发，46度，每发44%%，爆炸，%dW" % mini(target_w, 6),
		"「紫虹」红蓝融合，拖尾交叉，指定弹对，伤害1.7倍，射程3.5倍，%dW" % clampi(target_w, 5, 7),
		"「棱切」偏折-18度，加速1.6倍，索敌，爆炸，%dW" % mini(target_w, 5)
	]
	var proj_prompts := [
		"「星爆」星形，分裂3发，48度，每发45%%，爆炸，%dW" % mini(target_w, 6),
		"「星雨」星形，消耗2发，5颗小星星环绕，半径58，转速115，持续1.2秒，%dW" % mini(target_w, 4),
		"「追猎」加速1.6倍，分裂3发，40度，每发44%%，索敌，%dW" % mini(target_w, 5),
		"「紫星」星形，红蓝融合，弹体触尾，指定弹对，伤害1.8倍，射程3.4倍，%dW" % clampi(target_w, 6, 7)
	]
	var pool: Array = laser_prompts if is_laser else proj_prompts
	var chosen: String = String(pool[absi(seed_i) % pool.size()])
	var parsed: Dictionary = parse(chosen)
	parsed["prompt"] = chosen
	parsed["rationale"] = "ECHO 根据当前【%s · 可用 %dW】自动定制协同配方" % ["激光回路" if is_laser else "实弹回路", free_w]
	return parsed
