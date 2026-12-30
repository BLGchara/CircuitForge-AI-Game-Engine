extends Node

# 零外部音频依赖的程序化科幻合成音效与 BGM 引擎（纯 GDScript PCM 波形生成）。
# 声学设计参考《元气骑士 / Soul Knight》的打击瞬态脆感、金币叮当声与《杀戮尖塔 / Slay the Spire》的卡牌/护盾/商店反馈：
#   - 每次开火与命中注入 6–10ms 瞬态击发（Click/Snap）+ 扎实低频冲击体，告别干涩纯正弦滴答声。
# 26 组试听目录、旧版擦弹兼容音和 4 首循环配乐。无头运行时静默保留计数。

const MIX_RATE := 22050
const POOL_SIZE := 10
const CUSTOM_SFX_DIR := "res://assets/audio/sfx"
const CUSTOM_BGM_DIR := "res://assets/audio/bgm"
const USER_AUDIO_ROOT := "user://custom_audio"
# rec_dur 以秒为单位，pitch_range 是推荐的最小/最大播放倍率。
const SFX_CATALOG := [
	{"id":"shoot", "name":"轻型开火", "category":"武器", "trigger":"轻型实弹出膛", "play_mode":"单次",
		"rec_dur":0.08, "min_gap_ms":45, "pitch_range":[0.95, 1.08], "anim_tag":"muzzle"},
	{"id":"shoot_heavy", "name":"重炮开火", "category":"武器", "trigger":"重型实弹出膛", "play_mode":"单次",
		"rec_dur":0.12, "min_gap_ms":45, "pitch_range":[0.95, 1.08], "anim_tag":"muzzle_heavy"},
	{"id":"laser_tick", "name":"激光供能", "category":"武器", "trigger":"持续发射激光", "play_mode":"连续点放",
		"rec_dur":0.125, "min_gap_ms":125, "pitch_range":[0.85, 1.25], "anim_tag":"beam"},
	{"id":"laser_hit", "name":"激光灼烧", "category":"命中", "trigger":"未蓄满的光束命中", "play_mode":"连续点放",
		"rec_dur":0.09, "min_gap_ms":95, "pitch_range":[0.90, 1.24], "anim_tag":"beam_spark"},
	{"id":"laser_hit_full", "name":"满蓄灼烧", "category":"命中", "trigger":"满蓄光束命中", "play_mode":"连续点放",
		"rec_dur":0.095, "min_gap_ms":95, "pitch_range":[0.90, 1.24], "anim_tag":"beam_flare"},
	{"id":"split", "name":"分裂", "category":"弹道", "trigger":"弹道张开或反射", "play_mode":"单次",
		"rec_dur":0.10, "min_gap_ms":60, "pitch_range":[0.86, 1.24], "anim_tag":"split"},
	{"id":"fusion", "name":"红蓝融合", "category":"弹道", "trigger":"双发交汇成紫光", "play_mode":"单次",
		"rec_dur":0.20, "min_gap_ms":120, "pitch_range":[1.00, 1.18], "anim_tag":"fusion"},
	{"id":"hit", "name":"实弹命中", "category":"命中", "trigger":"弹丸击中目标", "play_mode":"单次",
		"rec_dur":0.05, "min_gap_ms":55, "pitch_range":[0.94, 1.15], "anim_tag":"impact"},
	{"id":"shield_block", "name":"光盾格挡", "category":"命中", "trigger":"盾卫正面拦截", "play_mode":"单次",
		"rec_dur":0.13, "min_gap_ms":65, "pitch_range":[0.90, 1.15], "anim_tag":"shield"},
	{"id":"kill", "name":"击破", "category":"命中", "trigger":"敌机耐久归零", "play_mode":"单次",
		"rec_dur":0.21, "min_gap_ms":55, "pitch_range":[0.94, 1.12], "anim_tag":"shatter"},
	{"id":"blast", "name":"爆炸", "category":"命中", "trigger":"弹头引发溅射", "play_mode":"单次",
		"rec_dur":0.24, "min_gap_ms":70, "pitch_range":[0.90, 1.24], "anim_tag":"blast"},
	{"id":"dash", "name":"冲刺", "category":"机师", "trigger":"启动冲刺", "play_mode":"单次",
		"rec_dur":0.13, "min_gap_ms":50, "pitch_range":[1.00, 1.05], "anim_tag":"dash"},
	{"id":"reload", "name":"换弹", "category":"武器", "trigger":"开始更换弹匣", "play_mode":"单次",
		"rec_dur":0.18, "min_gap_ms":90, "pitch_range":[1.00, 1.00], "anim_tag":"magazine"},
	{"id":"hurt", "name":"受击", "category":"机师", "trigger":"机师受到伤害", "play_mode":"单次",
		"rec_dur":0.17, "min_gap_ms":90, "pitch_range":[0.90, 1.05], "anim_tag":"hurt"},
	{"id":"ui", "name":"界面点击", "category":"界面", "trigger":"选择或切换选项", "play_mode":"单次",
		"rec_dur":0.06, "min_gap_ms":40, "pitch_range":[1.00, 1.10], "anim_tag":"click"},
	{"id":"coin", "name":"拾取金币", "category":"补给", "trigger":"金币入账", "play_mode":"单次",
		"rec_dur":0.10, "min_gap_ms":45, "pitch_range":[0.98, 1.16], "anim_tag":"coin"},
	{"id":"buy", "name":"购买成功", "category":"补给", "trigger":"黑市交易完成", "play_mode":"单次",
		"rec_dur":0.20, "min_gap_ms":70, "pitch_range":[1.00, 1.16], "anim_tag":"purchase"},
	{"id":"deny", "name":"操作受限", "category":"界面", "trigger":"金币不足或条件未满足", "play_mode":"单次",
		"rec_dur":0.14, "min_gap_ms":90, "pitch_range":[0.95, 1.00], "anim_tag":"deny"},
	{"id":"combo", "name":"共振", "category":"界面", "trigger":"激活回路或完成装配", "play_mode":"单次",
		"rec_dur":0.12, "min_gap_ms":60, "pitch_range":[1.00, 1.15], "anim_tag":"resonance"},
	{"id":"victory", "name":"胜利", "category":"结算", "trigger":"完成战役", "play_mode":"单次",
		"rec_dur":0.35, "min_gap_ms":300, "pitch_range":[1.00, 1.00], "anim_tag":"victory"},
	{"id":"frost_trail", "name":"寒冰凝结", "category":"弹道", "trigger":"沿途冰晶成形", "play_mode":"连续点放",
		"rec_dur":0.12, "min_gap_ms":120, "pitch_range":[0.95, 1.08], "anim_tag":"frost"},
	{"id":"armor_break", "name":"护甲破碎", "category":"机师", "trigger":"护甲耗尽时预留", "play_mode":"单次",
		"rec_dur":0.22, "min_gap_ms":120, "pitch_range":[0.90, 1.05], "anim_tag":"armor_break"},
	{"id":"armor_regen", "name":"护甲修复", "category":"机师", "trigger":"护甲恢复时预留", "play_mode":"单次",
		"rec_dur":0.24, "min_gap_ms":160, "pitch_range":[1.00, 1.10], "anim_tag":"armor_regen"},
	{"id":"barrel_boom", "name":"爆桶引燃", "category":"环境", "trigger":"爆炸桶引爆时预留", "play_mode":"单次",
		"rec_dur":0.32, "min_gap_ms":140, "pitch_range":[0.90, 1.10], "anim_tag":"barrel"},
	{"id":"skill_cast", "name":"技能释放", "category":"机师", "trigger":"通用主动技或敌方施法", "play_mode":"单次",
		"rec_dur":0.24, "min_gap_ms":150, "pitch_range":[0.90, 1.20], "anim_tag":"skill"},
	{"id":"skill_vanguard", "name":"零式技能", "category":"机师", "trigger":"零式·霓虹主动技释放", "play_mode":"单次",
		"rec_dur":1.18, "min_gap_ms":120, "pitch_range":[0.98, 1.05], "anim_tag":"skill"},
	{"id":"skill_prism", "name":"星织技能", "category":"机师", "trigger":"星织·棱镜主动技释放", "play_mode":"单次",
		"rec_dur":1.22, "min_gap_ms":120, "pitch_range":[0.98, 1.05], "anim_tag":"skill"},
	{"id":"skill_striker", "name":"绯刃技能", "category":"机师", "trigger":"绯刃·过载主动技释放", "play_mode":"单次",
		"rec_dur":0.72, "min_gap_ms":120, "pitch_range":[0.98, 1.06], "anim_tag":"skill"},
	{"id":"tech_unlock", "name":"科技解锁", "category":"界面", "trigger":"解锁模块时预留", "play_mode":"单次",
		"rec_dur":0.30, "min_gap_ms":250, "pitch_range":[1.00, 1.00], "anim_tag":"unlock"}
]

# 主界面 3 首可选配乐（支持单曲循环 / 顺序轮播）
const BGM_TRACKS := [
	{"id": "main_1", "name": "星海序曲", "desc": "主界面 I · 电子吉他与星云节拍"},
	{"id": "main_2", "name": "静谧回廊", "desc": "主界面 II · 舒缓钢琴与弦乐"},
	{"id": "main_3", "name": "霓虹极光", "desc": "主界面 III · 赛博氛围电音"}
]

# 局内 6 首情境专属配乐（按战区阶段 / 首领 / 安全屋自动平滑淡入淡出）
const SITUATIONAL_BGM_TRACKS := [
	{"id": "fight_1", "name": "跃迁突袭", "desc": "前段战区 · 高能电子节拍"},
	{"id": "fight_2", "name": "棱镜疾驰", "desc": "中段战区 · 激昂电子脉冲"},
	{"id": "fight_3", "name": "深渊回路", "desc": "终段战区 · 暗黑赛博合成波"},
	{"id": "boss_1", "name": "铁幕裁决", "desc": "首领战 I · 重型工业电子金属"},
	{"id": "boss_2", "name": "星穹过载", "desc": "首领战 II · 疾走电吉他燃曲"},
	{"id": "saferoom", "name": "整备安全屋", "desc": "安全屋 / 黑市 · 钢琴 Lo-Fi"}
]

const LEGACY_BGM_MAP := {
	"starlight": "main_1",
	"rain_neon": "main_2",
	"prism_waltz": "main_3",
	"lounge": "saferoom"
}

signal bgm_track_changed(track_id: String)

static var muted := false
static var bgm_muted := false
static var selected_bgm := "main_1"
static var bgm_title_mode := "sequence" # "sequence" (播完切下一首) | "loop" (单曲循环)
static var sfx_level := 0.8
static var bgm_level := 0.6
static var volume_db := -6.5
static var bgm_volume_db := -19.0
static var _cache: Dictionary = {}
static var _bgm_cache: Dictionary = {}
static var _builtin_sfx := {}
static var _builtin_beam_ignite: AudioStreamWAV = null
static var _builtin_beam_loop: AudioStreamWAV = null
static var _builtin_beam_lock: AudioStreamWAV = null
static var _builtin_beam_release: AudioStreamWAV = null
static var _builtin_bgm := {}
static var _sfx_info := {}
static var _bgm_info := {}

var players: Array[AudioStreamPlayer] = []
var beam_player: AudioStreamPlayer
var beam_hold_t := 0.0
var _beam_active := false
var _beam_locked := false
var _beam_age := 0.0
var _beam_fade_out := 0.0
var _beam_target_db := -6.5
var bgm_player: AudioStreamPlayer
var bgm_fade_player: AudioStreamPlayer
var current_bgm := ""
var active_bgm_id := ""
var _bgm_fade_t := 0.0
var _bgm_fade_dur := 0.0
var _bgm_fade_out_from := -19.0
var _duck_target := 0.0
var _duck_current := 0.0
var _bgm_resume_pos: Dictionary = {}
var pool_idx := 0
var last_played: Dictionary = {}
var play_count := 0
var headless := false

static func all_bgm_catalog() -> Array:
	var out: Array = []
	out.append_array(BGM_TRACKS)
	out.append_array(SITUATIONAL_BGM_TRACKS)
	return out

static func normalize_bgm_id(track_id: String) -> String:
	var key := track_id.strip_edges()
	if LEGACY_BGM_MAP.has(key):
		return String(LEGACY_BGM_MAP[key])
	return key

static func normalize_title_bgm(track_id: String) -> String:
	var norm := normalize_bgm_id(track_id)
	for t in BGM_TRACKS:
		if String(t.id) == norm:
			return norm
	return String(BGM_TRACKS[0].id)

static func skill_sfx_for_hero(cid: String) -> String:
	match cid:
		"vanguard": return "skill_vanguard"
		"prism": return "skill_prism"
		"striker": return "skill_striker"
		_: return "skill_cast"

static func combat_track_for_wave(w: int, max_waves: int, endless: bool) -> String:
	if endless:
		var stage := int(maxi(0, w - 1) / 3) % 3
		return ["fight_1", "fight_2", "fight_3"][stage]
	# 战役按大阶段切换（绝不每回合切歌）：前段 fight_1 / 中段 fight_2 / 终段 fight_3
	if max_waves <= 5:
		return "fight_1" if w <= 2 else "fight_2"
	if w <= 2:
		return "fight_1"
	if w <= max_waves - 3:
		return "fight_2"
	return "fight_3"

static func boss_track_for(boss_id: String, w: int, is_midboss := false) -> String:
	if is_midboss:
		return "boss_2"
	match boss_id:
		"hive_sovereign", "chrono_monolith", "iron_fortress", "abyss_forge":
			return "boss_1"
		"starfall_seraph", "cryo_arbiter":
			return "boss_2"
		_:
			return "boss_1" if (w % 2 == 1) else "boss_2"

static func apply_audio_prefs(data: Dictionary, node: Node = null) -> void:
	muted = bool(data.get("sfx_muted", false))
	bgm_muted = bool(data.get("bgm_muted", false))
	selected_bgm = normalize_title_bgm(String(data.get("bgm_track", "main_1")))
	var mode_raw := String(data.get("bgm_title_mode", "sequence"))
	bgm_title_mode = "loop" if mode_raw == "loop" else "sequence"
	sfx_level = clampf(float(data.get("sfx_volume", 0.8)), 0.2, 1.0)
	bgm_level = clampf(float(data.get("bgm_volume", 0.6)), 0.2, 1.0)
	volume_db = lerpf(-20.0, -2.0, clampf((sfx_level - 0.2) / 0.8, 0.0, 1.0))
	bgm_volume_db = lerpf(-28.0, -10.0, clampf((bgm_level - 0.2) / 0.8, 0.0, 1.0))
	if not is_instance_valid(node):
		return
	for player in node.players:
		player.volume_db = volume_db
		if muted and player.playing:
			player.stop()
	if is_instance_valid(node.beam_player):
		node._beam_target_db = volume_db - 1.5
		node.beam_player.volume_db = volume_db - 1.5
		if muted:
			node.stop_beam_hum(true)
	if is_instance_valid(node.bgm_player):
		node._bgm_fade_dur = 0.0
		if is_instance_valid(node.bgm_fade_player) and node.bgm_fade_player.playing:
			node.bgm_fade_player.stop()
		node.bgm_player.volume_db = node._target_bgm_db()
	node.sync_bgm()

func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"
	ensure_samples()
	add_to_group("circuit_audio")
	if not headless:
		for _i in POOL_SIZE:
			var p := AudioStreamPlayer.new()
			p.volume_db = volume_db
			add_child(p)
			players.append(p)
		beam_player = AudioStreamPlayer.new()
		beam_player.volume_db = volume_db - 0.5
		add_child(beam_player)
		bgm_player = AudioStreamPlayer.new()
		bgm_player.volume_db = bgm_volume_db
		bgm_player.finished.connect(_on_bgm_finished)
		add_child(bgm_player)
		bgm_fade_player = AudioStreamPlayer.new()
		bgm_fade_player.volume_db = -56.0
		add_child(bgm_fade_player)

func _target_bgm_db() -> float:
	return bgm_volume_db + _duck_current

func set_bgm_duck(ducked: bool) -> void:
	_duck_target = -6.5 if ducked else 0.0

func clear_bgm_duck() -> void:
	_duck_target = 0.0
	_duck_current = 0.0

func reset_bgm_session() -> void:
	_bgm_resume_pos.clear()

func _process(dt: float) -> void:
	if _beam_active:
		_beam_age += dt
		if is_instance_valid(beam_player) and beam_player.playing:
			var ramp := clampf(_beam_age / 0.13, 0.0, 1.0)
			var want_db := lerpf(volume_db - 15.0, _beam_target_db, pow(ramp, 0.7))
			beam_player.volume_db = move_toward(beam_player.volume_db, want_db, dt * 65.0)
	if beam_hold_t > 0.0:
		beam_hold_t -= dt
		if beam_hold_t <= 0.0:
			stop_beam_hum(false)
	elif _beam_fade_out > 0.0:
		_beam_fade_out = maxf(0.0, _beam_fade_out - dt)
		if is_instance_valid(beam_player) and beam_player.playing:
			var f_u := _beam_fade_out / 0.085
			beam_player.volume_db = lerpf(-44.0, _beam_target_db, f_u)
			if _beam_fade_out <= 0.0:
				beam_player.stop()
	if not is_equal_approx(_duck_current, _duck_target):
		_duck_current = move_toward(_duck_current, _duck_target, dt * 26.0)
	if _bgm_fade_dur > 0.0:
		_bgm_fade_t += dt
		var u := clampf(_bgm_fade_t / _bgm_fade_dur, 0.0, 1.0)
		var target_db := _target_bgm_db()
		if is_instance_valid(bgm_player) and bgm_player.playing:
			bgm_player.volume_db = lerpf(-42.0, target_db, pow(u, 0.65))
		if is_instance_valid(bgm_fade_player) and bgm_fade_player.playing:
			bgm_fade_player.volume_db = lerpf(_bgm_fade_out_from, -56.0, pow(u, 1.35))
		if u >= 1.0:
			_bgm_fade_dur = 0.0
			if is_instance_valid(bgm_fade_player) and bgm_fade_player.playing:
				bgm_fade_player.stop()
			if is_instance_valid(bgm_player) and bgm_player.playing:
				bgm_player.volume_db = target_db
	elif is_instance_valid(bgm_player) and bgm_player.playing:
		bgm_player.volume_db = _target_bgm_db()

func _on_bgm_finished() -> void:
	if headless or bgm_muted or current_bgm != "title" or bgm_title_mode != "sequence":
		return
	var next_id := next_bgm_track(1)
	set_bgm("title", 0.55)
	bgm_track_changed.emit(next_id)

func _play_pool_stream(stream: AudioStream, pitch: float, db_offset := 0.0) -> void:
	if headless or muted or players.is_empty() or stream == null:
		return
	var p: AudioStreamPlayer = players[pool_idx]
	pool_idx = (pool_idx + 1) % players.size()
	p.stream = stream
	p.pitch_scale = clampf(pitch, 0.65, 1.50)
	p.volume_db = volume_db + db_offset
	p.play()

func stop_beam_hum(immediate := false) -> void:
	var was_active := _beam_active
	var held_sec := _beam_age
	beam_hold_t = 0.0
	_beam_active = false
	_beam_locked = false
	_beam_age = 0.0
	if immediate or muted or headless:
		_beam_fade_out = 0.0
		if is_instance_valid(beam_player) and beam_player.playing:
			beam_player.stop()
		return
	if is_instance_valid(beam_player) and beam_player.playing:
		_beam_fade_out = 0.085
	if was_active and held_sec >= 0.09 and _builtin_beam_release != null:
		_play_pool_stream(_builtin_beam_release, 1.0, -4.5)

static func ensure_samples(roots: Array = []) -> void:
	if not _cache.is_empty():
		return
	if _builtin_sfx.is_empty():
		_build_samples()
	_populate(_cache, _sfx_info, _builtin_sfx, false, roots)

static func _build_samples() -> void:
	# 元气骑士风：脆响瞬态 + 扎实弹体 + 高能棱镜激光灼烧命中音
	_builtin_sfx["shoot"] = _synth_blaster(760.0, 185.0, 0.072, 0.48, 0.24)
	_builtin_sfx["shoot_heavy"] = _synth_blaster(360.0, 74.0, 0.115, 0.58, 0.38)
	_builtin_sfx["laser_tick"] = _synth_laser_hum(587.0, 1174.0, 0.28, 0.42)
	_builtin_beam_ignite = _synth_laser_ignite(0.20, 0.54)
	_builtin_beam_loop = _synth_laser_beam_loop(587.0, 1.00, 0.26)
	_builtin_beam_lock = _synth_laser_lock(0.15, 0.42)
	_builtin_beam_release = _synth_laser_release(0.095, 0.22)
	_builtin_sfx["laser_hit"] = _synth_laser_hit(880.0, 1760.0, 0.042, 0.21)
	_builtin_sfx["laser_hit_full"] = _synth_laser_hit(1174.66, 2349.32, 0.048, 0.24)
	_builtin_sfx["split"] = _synth_arpeggio([1046.5, 1396.9, 1760.0], 0.026, 0.30)
	_builtin_sfx["fusion"] = _synth_fusion(290.0, 920.0, 0.20, 0.48)
	_builtin_sfx["hit"] = _synth_hit_pop(480.0, 190.0, 0.036, 0.34)
	_builtin_sfx["shield_block"] = _synth_metal_clang(980.0, 1520.0, 0.125, 0.42)
	_builtin_sfx["kill"] = _synth_kill_shatter(440.0, 78.0, 0.21, 0.54)
	_builtin_sfx["blast"] = _synth_impact(175.0, 38.0, 0.24, 0.56, 0.48)
	_builtin_sfx["dash"] = _synth_whoosh(360.0, 1380.0, 0.13, 0.38)
	_builtin_sfx["reload"] = _synth_reload_click()
	_builtin_sfx["hurt"] = _synth_blaster(230.0, 68.0, 0.17, 0.58, 0.46)
	# 杀戮尖塔风：卡牌温润木质/晶脆点击、升级和弦、商店成交与金币叮当
	_builtin_sfx["ui"] = _synth_card_click()
	_builtin_sfx["graze"] = _synth_graze_zip()
	_builtin_sfx["coin"] = _synth_arpeggio([1318.5, 1975.5], 0.042, 0.38)
	_builtin_sfx["buy"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.048, 0.42)
	_builtin_sfx["deny"] = _synth_arpeggio([220.0, 165.0], 0.065, 0.36)
	_builtin_sfx["combo"] = _synth_arpeggio([659.25, 880.0, 1174.66], 0.036, 0.36)
	_builtin_sfx["victory"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.062, 0.44)
	_builtin_sfx["frost_trail"] = _synth_metal_clang(1840.0, 3120.0, 0.12, 0.24)
	_builtin_sfx["armor_break"] = _synth_kill_shatter(880.0, 124.0, 0.22, 0.46)
	_builtin_sfx["armor_regen"] = _synth_hum(420.0, 1060.0, 0.24, 0.32)
	_builtin_sfx["barrel_boom"] = _synth_impact(128.0, 31.0, 0.32, 0.60, 0.56)
	_builtin_sfx["skill_cast"] = _synth_fusion(185.0, 1230.0, 0.24, 0.43)
	_builtin_sfx["skill_vanguard"] = _synth_fusion(220.0, 1320.0, 0.26, 0.45)
	_builtin_sfx["skill_prism"] = _synth_arpeggio([587.33, 880.0, 1174.66, 1760.0], 0.042, 0.40)
	_builtin_sfx["skill_striker"] = _synth_whoosh(420.0, 1680.0, 0.22, 0.48)
	_builtin_sfx["tech_unlock"] = _synth_arpeggio([784.0, 1174.66, 1568.0], 0.085, 0.35)

static func ensure_bgm(roots: Array = []) -> void:
	if not _bgm_cache.is_empty():
		return
	if _builtin_bgm.is_empty():
		_build_bgm()
	_populate(_bgm_cache, _bgm_info, _builtin_bgm, true, roots)
	var aliases := {
		"combat": "fight_1", "boss": "boss_1", "shop": "saferoom",
		"starlight": "main_1", "rain_neon": "main_2", "prism_waltz": "main_3", "lounge": "saferoom"
	}
	for key in aliases:
		var track: String = aliases[key]
		if _bgm_cache.has(track):
			_bgm_cache[key] = _bgm_cache[track]
			_bgm_info[key] = _bgm_info[track].duplicate()
			_bgm_info[key].id = key

static func _build_bgm() -> void:
	# 9 轨内置兜底合成流（正式版优先自动加载 res://assets/audio/bgm/<id>.ogg）
	var m1 := _synth_gentle_bgm(74.0, [130.81, 110.0, 87.31, 98.0], [523.25, 659.25, 783.99, 987.77, 783.99, 659.25, 587.33, 523.25], 0.22, 0)
	var m2 := _synth_gentle_bgm(80.0, [110.0, 98.0, 87.31, 82.41], [440.0, 523.25, 659.25, 587.33, 523.25, 493.88, 440.0, 392.0], 0.21, 1)
	var m3 := _synth_gentle_bgm(84.0, [146.83, 130.81, 110.0, 98.0], [587.33, 739.99, 880.0, 739.99, 659.25, 783.99, 880.0, 659.25], 0.21, 2)
	var sr := _synth_gentle_bgm(82.0, [130.81, 110.0, 87.31, 98.0], [523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.0, 783.99], 0.20, 1)
	_builtin_bgm["main_1"] = m1
	_builtin_bgm["main_2"] = m2
	_builtin_bgm["main_3"] = m3
	_builtin_bgm["fight_1"] = m1
	_builtin_bgm["fight_2"] = m2
	_builtin_bgm["fight_3"] = m3
	_builtin_bgm["boss_1"] = m3
	_builtin_bgm["boss_2"] = m2
	_builtin_bgm["saferoom"] = sr

# 只读标准 RIFF PCM。块长不含奇数字节的对齐填充，不能假定音频从第 44 字节开始。
static func _load_wav_file(abs_path: String) -> AudioStreamWAV:
	var file := FileAccess.open(abs_path, FileAccess.READ)
	if not file or file.get_length() < 12 or file.get_buffer(4).get_string_from_ascii() != "RIFF":
		return null
	var end := file.get_32() + 8
	if end > file.get_length() or file.get_buffer(4).get_string_from_ascii() != "WAVE":
		return null
	var channels := 0
	var rate := 0
	var bits := 0
	var frame_bytes := 0
	var data_at := 0
	var size := 0
	while file.get_position() + 8 <= end:
		var tag := file.get_buffer(4).get_string_from_ascii()
		var length := file.get_32()
		var next := file.get_position() + length
		if next > end:
			return null
		if tag == "fmt ":
			if length < 16 or file.get_16() != 1:
				return null
			channels = file.get_16()
			rate = file.get_32()
			file.get_32() # 每秒字节数
			frame_bytes = file.get_16()
			bits = file.get_16()
			if channels not in [1, 2] or bits not in [8, 16] or rate <= 0 or rate > 0x7fffffff:
				return null
			if frame_bytes * 8 != channels * bits:
				return null
		elif tag == "data":
			data_at = file.get_position()
			size = length
		if data_at > 0 and frame_bytes > 0:
			break
		file.seek(next + (length & 1))
	if size <= 0 or frame_bytes <= 0 or size % frame_bytes != 0:
		return null
	file.seek(data_at)
	var pcm := file.get_buffer(size)
	if pcm.size() != size:
		return null
	if bits == 8:
		# WAV 的 8 位样本无符号，Godot 的 8 位 PCM 有符号。
		for i in pcm.size():
			pcm[i] = pcm[i] ^ 0x80
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS if bits == 8 else AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = channels == 2
	wav.mix_rate = rate
	wav.data = pcm
	wav.loop_end = size / frame_bytes
	return wav

static func _load_ogg_file(abs_path: String, is_bgm: bool) -> AudioStreamOggVorbis:
	var file := FileAccess.open(abs_path, FileAccess.READ)
	if not file or file.get_length() < 35 or file.get_buffer(4).get_string_from_ascii() != "OggS":
		return null
	var ogg := AudioStreamOggVorbis.load_from_file(abs_path)
	if ogg:
		ogg.loop = is_bgm
	return ogg

static func _load_mp3_file(abs_path: String, is_bgm: bool) -> AudioStreamMP3:
	var bytes := FileAccess.get_file_as_bytes(abs_path)
	if bytes.size() < 128:
		return null
	var mp3 := AudioStreamMP3.new()
	mp3.data = bytes
	mp3.loop = is_bgm
	return mp3 if mp3.get_length() > 0.0 else null

# 默认只在首次使用或显式热重载时读取磁盘。测试根目录按传入顺序独占搜索范围。
static func _populate(cache: Dictionary, info: Dictionary, builtin: Dictionary, music: bool, roots: Array) -> void:
	var folder := "bgm" if music else "sfx"
	var dirs := []
	if roots.is_empty():
		dirs = [USER_AUDIO_ROOT.path_join(folder), CUSTOM_BGM_DIR if music else CUSTOM_SFX_DIR]
	else:
		for root in roots:
			var dir := str(root.get(folder, "")) if root is Dictionary else str(root).trim_suffix("/")
			if root is String and dir.get_file() != folder:
				dir = dir.path_join(folder)
			if dir != "":
				dirs.append(dir)
	for id in builtin:
		var stream: AudioStream = builtin[id]
		var path := ""
		for dir in dirs:
			for ext in [".ogg", ".wav", ".mp3"]:
				var candidate := ProjectSettings.globalize_path(str(dir).path_join(id + ext))
				if not FileAccess.file_exists(candidate):
					continue
				var loaded: AudioStream
				if ext == ".ogg":
					loaded = _load_ogg_file(candidate, music)
				elif ext == ".mp3":
					loaded = _load_mp3_file(candidate, music)
				else:
					var wav := _load_wav_file(candidate)
					if wav and music:
						wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
					loaded = wav
				if loaded and loaded.get_length() > 0.0:
					stream = loaded
					path = candidate
					break
			if path != "":
				break
		cache[id] = stream
		info[id] = {"id":id, "source":"builtin" if path == "" else "custom",
			"path":path, "duration_sec":stream.get_length()}

static func ensure_custom_dirs() -> Dictionary:
	var paths := {"sfx":USER_AUDIO_ROOT.path_join("sfx"), "bgm":USER_AUDIO_ROOT.path_join("bgm"),
		"res_sfx":CUSTOM_SFX_DIR, "res_bgm":CUSTOM_BGM_DIR}
	for key in paths:
		var path := ProjectSettings.globalize_path(paths[key])
		if not key.begins_with("res_") or OS.has_feature("editor"):
			if DirAccess.make_dir_recursive_absolute(path) != OK:
				path = ""
		paths[key] = path
	return paths

static func sample_info(id: String) -> Dictionary:
	ensure_samples()
	return _sfx_info.get(id, {}).duplicate()

static func bgm_info(id: String) -> Dictionary:
	ensure_bgm()
	return _bgm_info.get(id, {}).duplicate()

static func reload_custom_audio(node: Node = null, override_roots: Array = []) -> Dictionary:
	_cache.clear()
	_bgm_cache.clear()
	_sfx_info.clear()
	_bgm_info.clear()
	ensure_samples(override_roots)
	ensure_bgm(override_roots)
	var active := []
	if is_instance_valid(node):
		active.append(node)
	elif override_roots.is_empty() and Engine.get_main_loop() is SceneTree:
		active = Engine.get_main_loop().get_nodes_in_group("circuit_audio")
	for audio_node in active:
		audio_node.last_played.clear()
		if audio_node.has_method("stop_beam_hum"):
			audio_node.stop_beam_hum(true)
		for player in audio_node.players:
			player.stop()
			player.stream = null
		var bgm: AudioStreamPlayer = audio_node.bgm_player
		var position := bgm.get_playback_position() if is_instance_valid(bgm) and bgm.playing else 0.0
		if is_instance_valid(bgm) and (bgm_muted or audio_node.current_bgm == ""):
			bgm.stream = null
		audio_node.sync_bgm()
		if position > 0.0 and bgm.playing and bgm.stream and bgm.stream.get_length() > 0.0:
			bgm.seek(fmod(position, bgm.stream.get_length()))
	return {"sfx":_sfx_info.duplicate(true), "bgm":_bgm_info.duplicate(true)}

static func track_label(track_id: String) -> String:
	var norm := normalize_bgm_id(track_id)
	for t in all_bgm_catalog():
		if String(t.id) == norm:
			return String(t.name)
	return String(BGM_TRACKS[0].name)

static func track_index() -> int:
	var norm := normalize_title_bgm(selected_bgm)
	for i in BGM_TRACKS.size():
		if String(BGM_TRACKS[i].id) == norm:
			return i
	return 0

static func next_bgm_track(step := 1) -> String:
	selected_bgm = String(BGM_TRACKS[posmod(track_index() + step, BGM_TRACKS.size())].id)
	return selected_bgm

# 标题快捷入口与战斗暂停菜单共用「三首主界面配乐 → 静音 → 首曲」循环。
static func cycle_bgm() -> Dictionary:
	if bgm_muted:
		bgm_muted = false
		selected_bgm = String(BGM_TRACKS[0].id)
	elif track_index() == BGM_TRACKS.size() - 1:
		bgm_muted = true
	else:
		next_bgm_track()
	return {"bgm_track": selected_bgm, "bgm_muted": bgm_muted}

static func toggle_title_bgm_mode() -> Dictionary:
	bgm_title_mode = "loop" if bgm_title_mode == "sequence" else "sequence"
	return {"bgm_title_mode": bgm_title_mode}

static func _pack_pcm(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		if v < 0:
			v += 65536
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

static func _synth_blaster(f0: float, f1: float, dur: float, gain: float, grit := 0.22) -> AudioStreamWAV:
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var sub_p := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 17.0 + f1 * 31.0)
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 1.55) * minf(1.0, u * 90.0)
		var freq := lerpf(f0, f1, pow(u, 0.45))
		phase += TAU * freq / MIX_RATE
		sub_p += TAU * (freq * 0.5) / MIX_RATE
		# 0..7ms 干脆机械击发瞬态（参考元气骑士枪声击锤感）
		var snap := (rng.randf_range(-1.0, 1.0) * 0.8 + sin(phase * 3.1) * 0.4) * pow(maxf(0.0, 1.0 - u * 11.0), 2.0)
		var body := 0.62 * sin(phase) + 0.30 * sin(sub_p) + grit * 0.32 * clampf(sin(phase * 2.0) * 1.4, -1.0, 1.0)
		out[i] = clampf((body * env + snap * 0.55) * gain, -1.0, 1.0)
	return _pack_pcm(out)

static func _synth_hit_pop(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	# 温润克制的打击轻叩：去掉刺耳高频白噪，连续多发命中不吵耳
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 2.4) * minf(1.0, u * 90.0)
		phase += TAU * lerpf(f0, f1, pow(u, 0.5)) / MIX_RATE
		out[i] = (0.82 * sin(phase) + 0.18 * sin(phase * 2.0)) * env * gain
	return _pack_pcm(out)

static func _synth_metal_clang(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	# 参考杀戮尖塔格挡铁盾声：非整数倍金属泛音叠加 + 干脆起音
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 1.85) * minf(1.0, u * 110.0)
		var ring := 0.45 * sin(TAU * f0 * t) + 0.35 * sin(TAU * f1 * t) + 0.20 * sin(TAU * (f0 * 2.71) * t)
		out[i] = ring * env * gain
	return _pack_pcm(out)

static func _synth_card_click() -> AudioStreamWAV:
	# 参考杀戮尖塔卡牌轻弹声：温润低频叩击 + 极短高频脆点
	var dur := 0.044
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var p := 0.0
	for i in n:
		var u := float(i) / float(n)
		p += TAU * lerpf(560.0, 310.0, u) / MIX_RATE
		var wood := sin(p) * pow(1.0 - u, 2.6) * 0.65
		var crisp := sin(TAU * 1480.0 * float(i) / MIX_RATE) * pow(maxf(0.0, 1.0 - u * 4.0), 2.5) * 0.35
		out[i] = (wood + crisp) * 0.42
	return _pack_pcm(out)

static func _synth_reload_click() -> AudioStreamWAV:
	# 两段式机械弹匣「咔-哒」上膛反馈
	var dur := 0.13
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	for i in n:
		var u := float(i) / float(n)
		var t := float(i) / float(MIX_RATE)
		var c1 := 0.0
		if u < 0.35:
			var k := u / 0.35
			c1 = (0.7 * sin(TAU * 420.0 * t) + 0.3 * rng.randf_range(-1.0, 1.0)) * pow(1.0 - k, 2.4)
		var c2 := 0.0
		if u >= 0.48:
			var k2 := (u - 0.48) / 0.52
			c2 = (0.65 * sin(TAU * 880.0 * t) + 0.35 * sin(TAU * 1320.0 * t)) * pow(1.0 - k2, 2.0) * minf(1.0, k2 * 30.0)
		out[i] = (c1 * 0.45 + c2 * 0.55) * 0.40
	return _pack_pcm(out)

static func _synth_graze_zip() -> AudioStreamWAV:
	# 极限擦弹高频电流火花感：清脆上扬双泛音，与枪声完全不撞频段
	var dur := 0.078
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 1.6) * minf(1.0, u * 70.0)
		var f := lerpf(1560.0, 2640.0, pow(u, 0.55))
		phase += TAU * f / MIX_RATE
		out[i] = (0.68 * sin(phase) + 0.32 * sin(phase * 1.5)) * env * 0.36
	return _pack_pcm(out)

static func _synth_arpeggio(notes: Array, step_dur: float, gain: float) -> AudioStreamWAV:
	var step_n := maxi(64, int(step_dur * MIX_RATE))
	var tail_n := int(0.08 * MIX_RATE)
	var n := step_n * notes.size() + tail_n
	var out := PackedFloat32Array()
	out.resize(n)
	for ni in notes.size():
		var f: float = float(notes[ni])
		var start_i := ni * step_n
		var dur_i := step_n + tail_n
		for k in dur_i:
			var idx := start_i + k
			if idx >= n:
				break
			var u := float(k) / float(dur_i)
			var t := float(k) / float(MIX_RATE)
			var env := pow(1.0 - u, 2.1) * minf(1.0, u * 65.0)
			# 钟琴式温润泛音（基频 + 2倍泛音 + 极轻 3倍亮音）
			var bell := 0.68 * sin(TAU * f * t) + 0.24 * sin(TAU * f * 2.0 * t) + 0.08 * sin(TAU * f * 3.0 * t)
			out[idx] = clampf(out[idx] + bell * env * gain, -1.0, 1.0)
	return _pack_pcm(out)

# 带通晶透等离子气流（用于清脆高能光流与棱镜微爆空气感；seamless=true 时做等功率首尾交叉无缝循环）
static func _make_plasma_air(n: int, fc_lo: float, fc_hi: float, seed_val: int, seamless := false) -> PackedFloat32Array:
	var warmup := 1024
	var xfade := 1024 if seamless else 0
	var total := n + warmup + xfade
	var raw := PackedFloat32Array()
	raw.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var a_lp := clampf(TAU * fc_hi / (float(MIX_RATE) + TAU * fc_hi), 0.02, 0.92)
	var a_hp := clampf(float(MIX_RATE) / (float(MIX_RATE) + TAU * fc_lo), 0.05, 0.99)
	var lp1 := 0.0
	var lp2 := 0.0
	var hp_y := 0.0
	var hp_x := 0.0
	for i in total:
		var wn := rng.randf_range(-1.0, 1.0)
		lp1 += a_lp * (wn - lp1)
		lp2 += a_lp * (lp1 - lp2)
		hp_y = a_hp * (hp_y + lp2 - hp_x)
		hp_x = lp2
		raw[i] = hp_y * 2.6
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = raw[warmup + i]
	if seamless and xfade > 0 and xfade < n:
		for i in xfade:
			var u := float(i) / float(xfade)
			var w_in := sin(u * PI * 0.5)
			var w_out := cos(u * PI * 0.5)
			out[i] = out[i] * w_in + raw[warmup + n + i] * w_out
	return out

static func _synth_laser_ignite(dur: float, gain: float) -> AudioStreamWAV:
	# 阶段 1 · 晶脆棱镜激光启辉（D 调水晶棱镜：极脆镜片起振微击 + 晶透高能光闪展开，零沉底低音、零风箱呼啸）
	var n := maxi(64, int(roundf(dur * MIX_RATE)))
	var air_spark := _make_plasma_air(n, 2200.0, 4600.0, 31419, false)
	var air_shimmer := _make_plasma_air(n, 1500.0, 3400.0, 31415, false)
	var out := PackedFloat32Array()
	out.resize(n)
	var p_snap := 0.0
	var p_core := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var u := float(i) / float(n)
		# 1) 0..16ms 极脆光学水晶镜片触发瞬态（2640 -> 1174Hz + 1761Hz 晶点，清脆俐落零闷响）
		var snap_tone := 0.0
		if t < 0.016:
			var ku := t / 0.016
			p_snap += TAU * lerpf(2640.0, 1174.0, pow(ku, 0.48)) / float(MIX_RATE)
			var env_s := minf(1.0, t / 0.0007) * pow(1.0 - ku, 2.0)
			snap_tone = (0.58 * sin(p_snap) + 0.28 * sin(TAU * 1761.0 * t) + 0.14 * sin(p_snap * 1.5)) * env_s * 0.50
		# 2) 0..24ms 清亮晶棱破空空气瞬态（细腻丝滑不刺耳）
		var snap_air := air_spark[i] * minf(1.0, t / 0.001) * pow(maxf(0.0, 1.0 - t / 0.024), 2.1) * 0.52
		# 3) 水晶折射式 FM 晶透展开（587 / 880.5 / 1174 / 1761Hz 清透五度棱镜和声，短促打开即成束）
		var bloom := minf(1.0, u * 15.0) * pow(1.0 - u, 1.35)
		var open_br := sin(minf(1.0, u * 1.9) * PI * 0.5)
		p_core += TAU * 587.0 / float(MIX_RATE)
		var fm_idx := 0.30 * sin(minf(1.0, u * 2.2) * PI * 0.5) * pow(1.0 - u, 0.75)
		var crystal := (0.28 * sin(p_core + fm_idx * sin(p_core * 2.0)) + 0.24 * sin(p_core * 1.5) * open_br + 0.28 * sin(p_core * 2.0) * open_br + 0.16 * sin(p_core * 3.0) * open_br) * bloom * 0.44
		var shimmer := (air_shimmer[i] * 0.48 + air_spark[i] * 0.52 * open_br) * (0.76 + 0.24 * cos(TAU * 26.0 * t)) * bloom * 0.34
		var mix := (snap_tone + snap_air + crystal + shimmer) * gain
		out[i] = tanh(mix * 1.1) / 1.1
	return _pack_pcm(out)

static func _synth_laser_lock(dur: float, gain: float) -> AudioStreamWAV:
	# 阶段 3 · 满蓄成形锁束（清脆晶棱聚焦定型：水晶体微闪 + D 调清亮高次折射泛音，俐落融入光束）
	var n := maxi(64, int(roundf(dur * MIX_RATE)))
	var air_hi := _make_plasma_air(n, 2200.0, 4600.0, 27182, false)
	var out := PackedFloat32Array()
	out.resize(n)
	var p_tick := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var u := float(i) / float(n)
		# 0..16ms 晶透聚焦微点（2936 -> 1761Hz 钻石棱镜落锁脆点）
		var tick := 0.0
		if t < 0.016:
			var ku := t / 0.016
			p_tick += TAU * lerpf(2936.0, 1761.0, pow(ku, 0.5)) / float(MIX_RATE)
			tick = sin(p_tick) * minf(1.0, t / 0.0008) * pow(1.0 - ku, 2.1) * 0.38
		# 清脆晶透棱镜聚焦和声（1174 / 1761 / 2348 / 2935Hz，快收俐落不拖长叮咚）
		var env := minf(1.0, t / 0.004) * pow(1.0 - u, 2.0)
		var harm := 0.34 * sin(TAU * 1174.0 * t) + 0.30 * sin(TAU * 1761.0 * t) + 0.22 * sin(TAU * 2348.0 * t) + 0.14 * sin(TAU * 2935.0 * t)
		var crystal := harm * (0.85 + 0.15 * cos(TAU * 18.0 * t)) * 0.42 * env
		var airy := air_hi[i] * minf(1.0, t / 0.003) * pow(1.0 - u, 1.8) * 0.42
		out[i] = tanh((tick + crystal + airy) * gain * 1.08) / 1.08
	return _pack_pcm(out)

static func _synth_laser_release(dur: float, gain: float) -> AudioStreamWAV:
	# 阶段 4 · 松手余辉收束：轻盈晶透的光学散射收拢（零低沉下坠，无硬切咔嗒）
	var n := maxi(64, int(roundf(dur * MIX_RATE)))
	var air := _make_plasma_air(n, 1800.0, 4100.0, 16180, false)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := minf(1.0, u * 34.0) * pow(1.0 - u, 1.9)
		var f := lerpf(1174.0, 587.0, pow(u, 0.6))
		phase += TAU * f / float(MIX_RATE)
		var tone := (0.58 * sin(phase) + 0.28 * sin(phase * 1.5) + 0.14 * sin(phase * 2.0)) * 0.46
		var sigh := air[i] * 0.40
		out[i] = clampf((tone + sigh) * env * gain, -1.0, 1.0)
	return _pack_pcm(out)

static func _synth_laser_hum(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	# 试听台单次试听版：清脆晶棱启辉 + 闪烁高透光束 + 轻盈收束
	var n := maxi(64, int(roundf(dur * MIX_RATE)))
	var air_spark := _make_plasma_air(n, 2100.0, 4500.0, 42429, false)
	var air_mid := _make_plasma_air(n, 1500.0, 3400.0, 42424, false)
	var out := PackedFloat32Array()
	out.resize(n)
	var p_snap := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var u := float(i) / float(n)
		var snap := 0.0
		if t < 0.016:
			var ku := t / 0.016
			p_snap += TAU * lerpf(2640.0, f1, pow(ku, 0.48)) / float(MIX_RATE)
			snap = (0.65 * sin(p_snap) + 0.35 * sin(TAU * 1761.0 * t)) * minf(1.0, t / 0.0007) * pow(1.0 - ku, 2.0) * 0.44
		var env := minf(1.0, u * 20.0) * pow(1.0 - u, 1.05)
		var pad := 0.26 * sin(TAU * f0 * t) + 0.24 * sin(TAU * (f0 * 1.5) * t) + 0.30 * sin(TAU * f1 * t) + 0.16 * sin(TAU * (f0 * 3.0) * t)
		var pulse := 0.76 + 0.24 * cos(TAU * 22.0 * t)
		var flow := (air_mid[i] * 0.50 + air_spark[i] * 0.50 * pow(maxf(0.0, 1.0 - u * 1.4), 1.3)) * pulse
		out[i] = tanh((snap + (pad * 0.48 + flow * 0.36) * env) * gain * 1.08) / 1.08
	return _pack_pcm(out)

static func _synth_laser_beam_loop(f0: float, dur: float, gain: float) -> AudioStreamWAV:
	# 阶段 2 · 1.0 秒整数周期零接缝晶透光束流：余弦零斜率无缝相锁 + 清亮五度棱镜折射双振 + 丝滑微脉动光流（久听清脆不累耳）
	var n := maxi(64, int(roundf(dur * MIX_RATE)))
	var air_hi := _make_plasma_air(n, 2000.0, 4050.0, 88888, true)
	var air_pulse := _make_plasma_air(n, 1400.0, 3200.0, 88891, true)
	var out := PackedFloat32Array()
	out.resize(n)
	var f1 := roundf(f0)
	var f_fifth := roundf(f1 * 1.5)
	var f2 := f1 * 2.0
	var f3 := f1 * 3.0
	var f4 := f1 * 4.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		# 余弦反相交替相锁 + 温和呼吸感，确保循环接缝零跳变且久听丝滑晶透
		var core := 0.13 * cos(TAU * f1 * t + 0.14 * sin(TAU * f2 * t))
		var fifth := -0.12 * (cos(TAU * f_fifth * t) + cos(TAU * (f_fifth + 1.0) * t)) * 0.5 * (0.86 + 0.14 * cos(TAU * 3.0 * t))
		var prism2 := 0.14 * (cos(TAU * f2 * t) + cos(TAU * (f2 + 2.0) * t)) * 0.5 * (0.86 + 0.14 * cos(TAU * 4.0 * t))
		var prism3 := -0.08 * (cos(TAU * f3 * t) + cos(TAU * (f3 - 2.0) * t)) * 0.5 * (0.80 + 0.20 * cos(TAU * 5.0 * t))
		var glint := 0.032 * cos(TAU * f4 * t) * (0.76 + 0.24 * cos(TAU * 7.0 * t))
		var stream_air := 0.17 * air_hi[i] * (0.86 + 0.14 * cos(TAU * 4.0 * t)) + 0.22 * air_pulse[i] * (0.68 + 0.32 * cos(TAU * 22.0 * t))
		out[i] = tanh((core + fifth + prism2 + prism3 + glint + stream_air) * gain * 1.08) / 1.08
	var wav := _pack_pcm(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav

static func _synth_laser_hit(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	# 清脆晶透的水晶光棱命中轻响（与 D 调光束流清亮共振，干脆轻巧不吵耳）
	var n := maxi(64, int(dur * MIX_RATE))
	var air := _make_plasma_air(n, 2200.0, 5000.0, int(f0 * 19.0), false)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := minf(1.0, u * 36.0) * pow(1.0 - u, 2.2)
		var f_cur := lerpf(f0 * 1.06, f0 * 0.96, u)
		phase += TAU * f_cur / float(MIX_RATE)
		var tone := 0.52 * sin(phase) + 0.26 * sin(phase * 1.5) + 0.12 * sin(TAU * f1 * float(i) / float(MIX_RATE))
		var sizzle := air[i] * pow(1.0 - u, 1.6) * 0.30
		out[i] = clampf((tone + sizzle) * env * gain, -1.0, 1.0)
	return _pack_pcm(out)

static func _synth_hum(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var u := float(i) / float(n)
		var env := sin(u * PI)
		var t := float(i) / MIX_RATE
		out[i] = (0.7 * sin(TAU * f0 * t) + 0.3 * sin(TAU * f1 * t)) * env * gain
	return _pack_pcm(out)

static func _synth_fusion(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 1.2) * minf(1.0, u * 25.0)
		var freq := lerpf(f0, f1, sin(u * PI * 0.78))
		phase += TAU * freq / MIX_RATE
		var fm := sin(phase + 0.9 * sin(phase * 2.02))
		out[i] = fm * env * gain
	return _pack_pcm(out)

static func _synth_impact(f0: float, f1: float, dur: float, gain: float, noise_mix: float) -> AudioStreamWAV:
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 13.0 + dur * 997.0)
	var lp := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 1.85) * minf(1.0, u * 90.0)
		var freq := lerpf(f0, f1, u)
		phase += TAU * freq / MIX_RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.38)
		out[i] = ((1.0 - noise_mix) * sin(phase) + noise_mix * lp) * env * gain
	return _pack_pcm(out)

static func _synth_kill_shatter(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	# 击破爽感：低音爆破 + 清脆晶碎微响
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7771
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 1.35) * minf(1.0, u * 60.0)
		p1 += TAU * lerpf(f0, f1, pow(u, 0.65)) / MIX_RATE
		p2 += TAU * lerpf(1040.0, 1820.0, u) / MIX_RATE
		var spark := (sin(p2) * 0.65 + rng.randf_range(-1.0, 1.0) * 0.35) * pow(1.0 - u, 2.3) * 0.42
		out[i] = clampf((0.68 * sin(p1) + spark) * env * gain, -1.0, 1.0)
	return _pack_pcm(out)

static func _synth_whoosh(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4099
	var lp := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := sin(u * PI)
		var freq := lerpf(f0, f1, sin(u * PI))
		phase += TAU * freq / MIX_RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.25)
		out[i] = (0.52 * sin(phase) + 0.48 * lp) * env * gain
	return _pack_pcm(out)

static func _synth_gentle_bgm(bpm: float, bass_notes: Array, melody_notes: Array, gain: float, timbre := 0) -> AudioStreamWAV:
	# 轻柔空灵无缝循环合成：柔波正弦电钢/八音盒 + 温暖大七度铺底和声，极低打击感，听感安静松弛
	var step_sec := 60.0 / bpm * 0.5
	var steps := 16
	var total_sec := step_sec * steps
	var n := int(roundf(total_sec * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var b_phase := 0.0
	var m_phase := 0.0
	var p1_phase := 0.0
	var p2_phase := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var step_f := t / step_sec
		var si := mini(steps - 1, int(step_f))
		var u := step_f - float(si)
		var bf: float = float(bass_notes[(si / 4) % bass_notes.size()])
		var mf: float = float(melody_notes[si % melody_notes.size()])
		b_phase += TAU * bf / MIX_RATE
		m_phase += TAU * mf / MIX_RATE
		# 温暖三度 + 五度柔和氛围铺底（无尖锐泛音）
		p1_phase += TAU * (bf * 2.0) / MIX_RATE
		p2_phase += TAU * (bf * 3.0) / MIX_RATE
		var breath := 0.78 + 0.22 * sin(TAU * t / maxf(1.0, total_sec) * 2.0)
		var bass_env := pow(1.0 - u, 1.35) * minf(1.0, u * 16.0)
		var bass := (0.85 * sin(b_phase) + 0.15 * sin(b_phase * 2.0)) * bass_env * 0.30
		var note_on := (si % 2 == 0) if timbre == 0 else true
		var mel := 0.0
		if note_on:
			var mel_env := pow(1.0 - u, 1.9 if timbre == 0 else 2.2) * minf(1.0, u * 26.0)
			if timbre == 0:
				# 星海微光：通透柔润八音盒
				mel = (0.76 * sin(m_phase) + 0.20 * sin(m_phase * 2.0) + 0.04 * sin(m_phase * 3.0)) * mel_env * 0.34
			elif timbre == 1:
				# 霓虹细雨 / 港湾小憩：暖音 Rhodes 电钢
				mel = (0.82 * sin(m_phase) + 0.14 * sin(m_phase * 2.0) * (1.0 - u)) * mel_env * 0.32
			else:
				# 棱镜圆舞：轻盈竖琴拨弦
				mel = (0.72 * sin(m_phase) + 0.22 * sin(m_phase * 2.0) + 0.06 * sin(m_phase * 4.0) * pow(1.0 - u, 2.0)) * mel_env * 0.31
		var pad := (0.62 * sin(p1_phase) + 0.38 * sin(p2_phase)) * 0.20 * breath
		var seam := 1.0
		if i < 96:
			seam = float(i) / 96.0
		elif i > n - 96:
			seam = float(n - i) / 96.0
		out[i] = clampf((bass + mel + pad) * gain * seam, -1.0, 1.0)
	var wav := _pack_pcm(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav

static func _apply_stream_loop(stream: AudioStream, should_loop: bool) -> void:
	if stream is AudioStreamOggVorbis:
		stream.loop = should_loop
	elif stream is AudioStreamMP3:
		stream.loop = should_loop
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if should_loop else AudioStreamWAV.LOOP_DISABLED

func _resolve_bgm_id(track: String) -> String:
	if track == "":
		return ""
	if track == "title":
		return normalize_title_bgm(selected_bgm)
	if track == "shop":
		return "saferoom"
	if track == "combat":
		return "fight_1"
	if track == "boss":
		return "boss_1"
	var norm := normalize_bgm_id(track)
	return norm if _bgm_cache.has(norm) else "main_1"

func set_bgm(track: String, fade_sec := -1.0) -> void:
	current_bgm = track
	ensure_bgm()
	var resolved := _resolve_bgm_id(track)
	if bgm_muted or resolved == "":
		active_bgm_id = ""
		_bgm_fade_dur = 0.0
		if is_instance_valid(bgm_player) and bgm_player.playing:
			bgm_player.stop()
		if is_instance_valid(bgm_fade_player) and bgm_fade_player.playing:
			bgm_fade_player.stop()
		return
	var should_loop := not (track == "title" and bgm_title_mode == "sequence")
	var want_stream: AudioStream = _bgm_cache.get(resolved, _bgm_cache.get("main_1"))
	if want_stream == null:
		return
	_apply_stream_loop(want_stream, should_loop)
	if headless or not is_instance_valid(bgm_player):
		active_bgm_id = resolved
		return
	if bgm_player.stream == want_stream and bgm_player.playing:
		active_bgm_id = resolved
		return
	# 安全屋切回同阶段战斗曲时无缝续播，避免每回合重头播放；换大阶段则清旧断点从头进曲
	var prev_id := active_bgm_id
	var was_playing := bgm_player.playing and bgm_player.stream != null
	var prev_pos := bgm_player.get_playback_position() if was_playing else 0.0
	if was_playing and prev_id.begins_with("fight_") and resolved == "saferoom":
		_bgm_resume_pos[prev_id] = prev_pos
	elif resolved.begins_with("fight_") and prev_id.begins_with("fight_") and resolved != prev_id:
		_bgm_resume_pos.erase(prev_id)
	var dur := fade_sec
	if dur < 0.0:
		if not was_playing:
			dur = 0.45
		elif resolved.begins_with("boss_"):
			dur = 0.55
		else:
			dur = 1.05
	if was_playing and dur > 0.02 and is_instance_valid(bgm_fade_player):
		bgm_fade_player.stream = bgm_player.stream
		_bgm_fade_out_from = bgm_player.volume_db
		bgm_fade_player.volume_db = _bgm_fade_out_from
		bgm_fade_player.play(prev_pos)
	elif is_instance_valid(bgm_fade_player) and bgm_fade_player.playing:
		bgm_fade_player.stop()
	var start_pos := 0.0
	if resolved.begins_with("fight_") and _bgm_resume_pos.has(resolved):
		var saved_pos := float(_bgm_resume_pos[resolved])
		var slen := want_stream.get_length()
		if slen > 4.0 and saved_pos > 1.0 and saved_pos < slen - 4.0:
			start_pos = saved_pos
		_bgm_resume_pos.erase(resolved)
	active_bgm_id = resolved
	bgm_player.stream = want_stream
	if dur > 0.02:
		_bgm_fade_t = 0.0
		_bgm_fade_dur = dur
		bgm_player.volume_db = -42.0
	else:
		_bgm_fade_dur = 0.0
		bgm_player.volume_db = _target_bgm_db()
	bgm_player.play(start_pos)

func sync_bgm() -> void:
	set_bgm(current_bgm, 0.35)

static func bgm_names() -> Array:
	ensure_bgm()
	return _bgm_cache.keys()

func play(kind: String, pitch := 1.0, min_gap_ms := 40) -> void:
	ensure_samples()
	if muted or not _cache.has(kind):
		return
	# 四阶段棱镜激光音频引擎（启辉聚焦 → 平滑淡入持续光束流 → 满蓄锁束晶响 → 松手柔收）；玩家放入自定义 laser_tick 时走自定义文件
	if kind == "laser_tick" and min_gap_ms > 0 and String(_sfx_info.get("laser_tick", {}).get("source", "")) == "builtin" and _builtin_beam_loop != null:
		var now_b := Time.get_ticks_msec()
		var prev_b: int = int(last_played.get(kind, -9999))
		if now_b - prev_b >= min_gap_ms:
			last_played[kind] = now_b
			play_count += 1
		# 敌方低频扫射（pitch < 0.80，如指挥官扫射）走单次厚重启辉，不抢占玩家持续光束声道
		if pitch < 0.80:
			if now_b - prev_b >= min_gap_ms and _builtin_beam_ignite != null:
				_play_pool_stream(_builtin_beam_ignite, clampf(pitch * 1.06, 0.70, 0.86), -1.5)
			return
		var ratio := clampf((pitch - 0.85) / 0.40, 0.0, 1.0)
		var started_now := not _beam_active
		_beam_active = true
		_beam_fade_out = 0.0
		beam_hold_t = 0.18
		_beam_target_db = volume_db + lerpf(-8.5, -1.5, pow(ratio, 0.75))
		var locked_now := ratio >= 0.96 and not _beam_locked
		if locked_now:
			_beam_locked = true
		if headless or not is_instance_valid(beam_player):
			return
		if started_now:
			_beam_age = 0.0
			if _builtin_beam_ignite != null:
				_play_pool_stream(_builtin_beam_ignite, 1.0, -1.0)
		if locked_now and _builtin_beam_lock != null:
			_play_pool_stream(_builtin_beam_lock, 1.0, -1.8)
		var target_p := lerpf(0.94, 1.08, ratio)
		if beam_player.stream != _builtin_beam_loop or not beam_player.playing:
			beam_player.stream = _builtin_beam_loop
			beam_player.pitch_scale = target_p
			beam_player.volume_db = volume_db - 15.0
			beam_player.play()
		else:
			beam_player.pitch_scale = lerpf(beam_player.pitch_scale, target_p, 0.22)
		return
	var now := Time.get_ticks_msec()
	var prev: int = int(last_played.get(kind, -9999))
	if now - prev < min_gap_ms:
		return
	last_played[kind] = now
	play_count += 1
	if headless or players.is_empty():
		return
	var p: AudioStreamPlayer = players[pool_idx]
	pool_idx = (pool_idx + 1) % players.size()
	p.stream = _cache[kind]
	p.pitch_scale = clampf(pitch, 0.65, 1.50)
	p.volume_db = volume_db
	p.play()

static func sample_names() -> Array:
	ensure_samples()
	return _cache.keys()

static func sample_bytes(kind: String) -> int:
	ensure_samples()
	if not _cache.has(kind):
		return 0
	var stream: AudioStream = _cache[kind]
	if stream is AudioStreamWAV:
		return stream.data.size()
	var file := FileAccess.open(_sfx_info[kind].path, FileAccess.READ)
	return file.get_length() if file else 0
