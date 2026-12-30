extends RefCounted

# 局外持久战绩与战术成就档案（纯本地 user:// JSON，零外部依赖）

const Circuit = preload("res://scripts/circuit.gd")

const DEFAULT_PATH := "user://overload_profile.json"
const BACKUP_PATH := "user://overload_profile_backup.json"
const SETTINGS_KEYS := [
	"fullscreen", "perf_tier", "show_telemetry", "bgm_track", "bgm_title_mode", "bgm_muted", "combat_bgm_muted", "bgm_volume",
	"sfx_muted", "sfx_volume", "show_aim_guide", "shake_enabled", "blast_shake_enabled", "guide_enabled"
]
const GRADE_ORDER := {"B": 1, "A": 2, "S": 3, "S+": 4}
const PREDICT_UNLOCK_COUNT := 14
const CHEAT_CODE := "chara"

# 渐进式模块库波次解锁表（逐步升级强度，避免开局一次性全开；输入作弊码 chara 可瞬间全解）
const WAVE_UNLOCK_GROUPS := {
	1: ["索敌", "反弹", "扇射"],
	2: ["穿甲", "穿透", "减速", "并排"],
	3: ["爆炸", "分裂", "尾弹"],
	4: ["命散", "链雷", "慢射"],
	5: ["暴击", "首击"]
}

const ACHIEVEMENTS := [
	{"id": "first_boss", "name": "首战告捷", "desc": "首次击破战役终波首领"},
	{"id": "endless_push", "name": "无尽突围者", "desc": "在无尽过载模式抵达第 2 波"},
	{"id": "abyss_clear", "name": "深渊征服者", "desc": "在难度 4 或 5 击败终波首领"},
	{"id": "condense_master", "name": "过载合束大师", "desc": "单局触发过载合束 5 次以上"},
	{"id": "triple_res", "name": "多重共鸣学者", "desc": "通关或结算时同时激活 3 项回路共振"},
	{"id": "skill_ace", "name": "技战术王牌", "desc": "单局释放角色专属主动技 5 次以上"},
	{"id": "dash_dancer", "name": "相位舞者", "desc": "单局施展相位冲刺 12 次以上"},
	{"id": "blueprint_smith", "name": "试制工匠", "desc": "在游戏内自然语言工坊打造并试装试制芯片"},
	{"id": "shop_vip", "name": "黑市常客", "desc": "在黑市商店累计采购 2 件及以上强化或部件（解锁开局 +15G）"}
]

static func active_perks(data: Dictionary) -> Dictionary:
	var achs: Array = data.get("achievements", [])
	return {
		"bonus_gold": 15 if "shop_vip" in achs else 0,
		"bonus_watts": 1 if "abyss_clear" in achs else 0,
		"bonus_blueprints": "first_boss" in achs
	}

static func perk_summary_lines(data: Dictionary) -> Array:
	var p := active_perks(data)
	var out: Array = []
	if bool(p.bonus_blueprints): out.append("★ [首战告捷] 已解锁 2 枚隐藏传说试制蓝图")
	if int(p.bonus_gold) > 0: out.append("★ [黑市常客] 每局开局自带 +%dG 黑市启动资金" % int(p.bonus_gold))
	if int(p.bonus_watts) > 0: out.append("★ [深渊征服者] 全角色永久 +%dW 核心供电上限" % int(p.bonus_watts))
	return out

static func empty_data() -> Dictionary:
	return {
		"runs": 0,
		"victories": 0,
		"best_wave": 0,
		"best_dps": 0.0,
		"total_kills": 0,
		"best_grade": "",
		"forged_count": 0,
		"tutorial_done": false,
		"cheat_unlocked": false,
		"fullscreen": false,
		"perf_tier": 1,
		"show_telemetry": false,
		"bgm_track": "main_1",
		"bgm_title_mode": "sequence",
		"bgm_muted": false,
		"combat_bgm_muted": false,
		"bgm_volume": 0.6,
		"sfx_muted": false,
		"sfx_volume": 0.8,
		"show_aim_guide": true,
		"shake_enabled": true,
		"blast_shake_enabled": true,
		"guide_enabled": false,
		"core_shards": 0,
		"tech_nodes": [],
		"skill_branch": {"vanguard": "a", "prism": "a", "striker": "a"},
		"unlocked_modules": Circuit.STARTER_UNLOCKED.duplicate(),
		"achievements": []
	}

# 场景可在加入树之前注入路径。无头运行的默认档与玩家档完全隔离。
static func runtime_path() -> String:
	return "user://smoke_v510_profile_%d.json" % OS.get_process_id() if DisplayServer.get_name() == "headless" else DEFAULT_PATH

static func backup_for(path: String) -> String:
	return BACKUP_PATH if path == DEFAULT_PATH else path.get_basename() + "_backup.json"

static func apply_display_mode(fullscreen: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)

static func _merge_settings(data: Dictionary, patch: Dictionary) -> void:
	for key in SETTINGS_KEYS:
		if not patch.has(key):
			continue
		var value: Variant = patch[key]
		match key:
			"perf_tier":
				if (value is int or value is float) and is_finite(value):
					data[key] = int(clampf(value, 0.0, 2.0))
			"bgm_volume", "sfx_volume":
				if (value is int or value is float) and is_finite(value):
					data[key] = roundi(clampf(value, 0.2, 1.0) * 5.0) / 5.0
			"bgm_track":
				# 保留旧档的曲目 ID，由音频引擎处理不可用曲目。
				if value is String and not value.strip_edges().is_empty():
					data[key] = value.strip_edges()
			"bgm_title_mode":
				if value is String:
					data[key] = "loop" if value.strip_edges() == "loop" else "sequence"
			_:
				if value is bool or value is int or value is float:
					data[key] = bool(value)

static func _read_archive(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return empty_data()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	# 有效的空 JSON 对象视为旧档，仍允许写入首个设置。
	return empty_data() if json.data.is_empty() else json.data

static func save_settings(patch: Dictionary, path := DEFAULT_PATH) -> Dictionary:
	# 只写回白名单，避免加载时的模块/成就过滤改变存盘进度及未知字段。
	var archive := _read_archive(path)
	var data := _profile_data(archive)
	_merge_settings(data, patch)
	if archive.is_empty():
		push_warning("档案不可读，未覆盖原文件。")
		return data
	for key in SETTINGS_KEYS:
		archive[key] = data[key]
	if not save_profile(archive, path):
		push_warning("无法保存游戏设置。")
	return data

static func reset_settings_to_default(path := DEFAULT_PATH) -> Dictionary:
	return save_settings(empty_data(), path)

static func load_profile(path := DEFAULT_PATH) -> Dictionary:
	return _profile_data(_read_archive(path))

static func _profile_data(parsed: Dictionary) -> Dictionary:
	var data := empty_data()
	for k in data:
		if k not in SETTINGS_KEYS and parsed.has(k):
			data[k] = parsed[k]
	_merge_settings(data, parsed)
	if not (data.achievements is Array):
		data.achievements = []
	var valid_ach_ids := {}
	for a in ACHIEVEMENTS:
		valid_ach_ids[String(a.id)] = true
	var clean_achs: Array = []
	for aid in data.achievements:
		var s := String(aid)
		if valid_ach_ids.has(s) and s not in clean_achs:
			clean_achs.append(s)
	data.achievements = clean_achs
	if not (data.unlocked_modules is Array) or data.unlocked_modules.is_empty():
		data.unlocked_modules = Circuit.STARTER_UNLOCKED.duplicate()
	# 确保初始基础模块始终可用，并过滤已移除旧模块名（如旧版「激光」）
	var valid_all: Array = Circuit.all_modules()
	var cleaned: Array = []
	for m in Circuit.STARTER_UNLOCKED:
		if m not in cleaned:
			cleaned.append(m)
	for m in data.unlocked_modules:
		var ms := String(m)
		if ms in valid_all and ms not in cleaned:
			cleaned.append(ms)
	if bool(data.get("cheat_unlocked", false)):
		cleaned = valid_all.duplicate()
	data.unlocked_modules = cleaned
	data.core_shards = maxi(0, int(data.get("core_shards", 0)))
	const TechTreeRef = preload("res://scripts/tech_tree.gd")
	var valid_nodes: Array = TechTreeRef.valid_node_ids()
	var cleaned_nodes: Array = []
	for tn in data.get("tech_nodes", []):
		var ts := String(tn)
		if ts in valid_nodes and ts not in cleaned_nodes:
			cleaned_nodes.append(ts)
	data.tech_nodes = cleaned_nodes
	var raw_br: Variant = data.get("skill_branch", {})
	var clean_br := {"vanguard": "a", "prism": "a", "striker": "a"}
	if raw_br is Dictionary:
		for cid in ["vanguard", "prism", "striker"]:
			var v := String(raw_br.get(cid, "a"))
			clean_br[cid] = "b" if v == "b" else "a"
	data.skill_branch = clean_br
	return data

static func is_predict_unlocked(data: Dictionary) -> bool:
	if bool(data.get("cheat_unlocked", false)):
		return true
	var mods: Array = data.get("unlocked_modules", [])
	return mods.size() >= PREDICT_UNLOCK_COUNT

static func unlock_modules(parts: Array, path := DEFAULT_PATH) -> Dictionary:
	var data := load_profile(path)
	var valid_all: Array = Circuit.all_modules()
	var newly: Array = []
	for p in parts:
		var ps := String(p)
		if ps in valid_all and ps not in data.unlocked_modules:
			data.unlocked_modules.append(ps)
			newly.append(ps)
	if not newly.is_empty():
		save_profile(data, path)
	return {"profile": data, "newly_unlocked": newly}

static func unlock_for_wave(w: int, path := DEFAULT_PATH) -> Array:
	var grp: Array = WAVE_UNLOCK_GROUPS.get(w, [])
	if grp.is_empty():
		return []
	var res := unlock_modules(grp, path)
	return res.newly_unlocked

static func activate_cheat_chara(path := DEFAULT_PATH) -> Dictionary:
	var data := load_profile(path)
	data.cheat_unlocked = true
	data.tutorial_done = true
	data.core_shards = maxi(999, int(data.get("core_shards", 0)))
	data.unlocked_modules = Circuit.all_modules().duplicate()
	for ach in ACHIEVEMENTS:
		var aid: String = String(ach.id)
		if aid not in data.achievements:
			data.achievements.append(aid)
	save_profile(data, path)
	return data

static func set_bgm_track(track: String, path := DEFAULT_PATH) -> void:
	save_settings({"bgm_track": track}, path)

static func set_shake_prefs(shake_on: bool, blast_on: bool, path := DEFAULT_PATH) -> void:
	save_settings({"shake_enabled": shake_on, "blast_shake_enabled": blast_on}, path)

static func is_newcomer_state(data: Dictionary) -> bool:
	return (
		not bool(data.get("tutorial_done", false))
		and not bool(data.get("cheat_unlocked", false))
		and int(data.get("runs", 0)) == 0
		and data.get("unlocked_modules", []).size() <= Circuit.STARTER_UNLOCKED.size()
		and data.get("achievements", []).is_empty()
	)

static func has_veteran_backup(backup_path := BACKUP_PATH) -> bool:
	return FileAccess.file_exists(backup_path)

static func switch_to_newcomer(path := DEFAULT_PATH, backup_path := BACKUP_PATH) -> Dictionary:
	var cur := load_profile(path)
	if not is_newcomer_state(cur) and not has_veteran_backup(backup_path):
		save_profile(cur, backup_path)
	var fresh := empty_data()
	for key in SETTINGS_KEYS:
		fresh[key] = cur[key]
	save_profile(fresh, path)
	return fresh

static func restore_veteran_backup(path := DEFAULT_PATH, backup_path := BACKUP_PATH) -> Dictionary:
	if not FileAccess.file_exists(backup_path):
		return {"restored": false, "profile": load_profile(path)}
	var cur := load_profile(path)
	var restored := load_profile(backup_path)
	for key in SETTINGS_KEYS:
		restored[key] = cur[key]
	save_profile(restored, path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path))
	return {"restored": true, "profile": restored}

static func save_profile(data: Dictionary, path := DEFAULT_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	return true

static func mark_tutorial_done(path := DEFAULT_PATH) -> Dictionary:
	var data := load_profile(path)
	data.tutorial_done = true
	save_profile(data, path)
	return data

static func unlock_achievement(aid: String, path := DEFAULT_PATH) -> bool:
	var data := load_profile(path)
	if aid in data.achievements:
		return false
	data.achievements.append(aid)
	if aid == "blueprint_smith":
		data.forged_count = int(data.forged_count) + 1
	save_profile(data, path)
	return true

static func record_run(summary: Dictionary, path := DEFAULT_PATH) -> Dictionary:
	var data := load_profile(path)
	data.runs = int(data.runs) + 1
	var won: bool = bool(summary.get("won", false))
	var wave: int = int(summary.get("wave", 1))
	var diff_lv: int = int(summary.get("diff_level", 1))
	const Roster = preload("res://scripts/roster.gd")
	var difficulty: Dictionary = Roster.DIFFICULTIES[clampi(diff_lv - 1, 0, Roster.DIFFICULTIES.size() - 1)]
	var endless_waves: int = wave - int(difficulty.max_waves)
	var dps: float = float(summary.get("avg_dps", 0.0))
	var kills: int = int(summary.get("kills", 0))
	var grade: String = String(summary.get("grade", "B"))
	if won:
		data.victories = int(data.victories) + 1
	data.best_wave = maxi(int(data.best_wave), wave)
	data.best_dps = maxf(float(data.best_dps), snappedf(dps, 0.1))
	data.total_kills = int(data.total_kills) + kills
	var prev_g: String = String(data.best_grade)
	if int(GRADE_ORDER.get(grade, 0)) > int(GRADE_ORDER.get(prev_g, 0)):
		data.best_grade = grade

	var newly := []
	var checks := {
		"first_boss": won or endless_waves > 0,
		"endless_push": endless_waves >= 2,
		"abyss_clear": (won or endless_waves > 0) and diff_lv >= 4,
		"condense_master": int(summary.get("condensed", 0)) >= 5,
		"triple_res": int(summary.get("resonances", 0)) >= 3,
		"skill_ace": int(summary.get("skills_used", 0)) >= 5,
		"dash_dancer": int(summary.get("dashes_used", 0)) >= 12,
		"shop_vip": int(summary.get("shop_buys", 0)) >= 2
	}
	for item in ACHIEVEMENTS:
		var aid: String = String(item.id)
		if checks.get(aid, false) and aid not in data.achievements:
			data.achievements.append(aid)
			newly.append(String(item.name))
	const TechTreeRef = preload("res://scripts/tech_tree.gd")
	var shards_earned: int = TechTreeRef.calc_run_shards(summary)
	data.core_shards = int(data.get("core_shards", 0)) + shards_earned
	save_profile(data, path)
	return {"profile": data, "newly_unlocked": newly, "shards_earned": shards_earned}
