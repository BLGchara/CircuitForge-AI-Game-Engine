extends Node

# 零外部音频依赖的程序化科幻合成音效与 BGM 引擎（纯 GDScript PCM 波形生成）。
# 声学设计参考《元气骑士 / Soul Knight》的打击瞬态脆感、金币叮当声与《杀戮尖塔 / Slay the Spire》的卡牌/护盾/商店反馈：
#   - 每次开火与命中注入 6–10ms 瞬态击发（Click/Snap）+ 扎实低频冲击体，告别干涩纯正弦滴答声。
# 26 组试听目录、旧版擦弹兼容音和 4 首循环配乐。无头运行时静默保留计数。

const MIX_RATE := 22050
const POOL_SIZE := 10
const CUSTOM_SFX_DIR := "res://assets/audio/sfx"
const SCIFI_SFX_DIR := "res://assets/audio/sfx_scifi"
const CUSTOM_BGM_DIR := "res://assets/audio/bgm"
const USER_AUDIO_ROOT := "user://custom_audio"
# 新版 CC0 科幻音效包按条精调增益（dB），避免爆炸过响或激光压过命中音
const SCIFI_GAIN_DB := {
	"shoot": -1.5, "shoot_heavy": -2.0, "laser_tick": -4.0,
	"laser_hit": -3.5, "laser_hit_full": -2.5, "split": -2.5,
	"fusion": -2.0, "hit": -2.0, "shield_block": -1.5,
	"kill": -3.5, "blast": -2.0, "dash": -2.0, "reload": -1.5,
	"hurt": 0.0, "ui": 0.5, "coin": -1.5, "buy": -1.0, "deny": -1.0,
	"combo": -1.5, "victory": -1.0, "frost_trail": -3.5,
	"armor_break": 0.5, "armor_regen": -1.5, "barrel_boom": -2.5,
	"skill_cast": -2.0, "tech_unlock": -1.0
}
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
	{"id":"skill_cast", "name":"技能释放", "category":"机师", "trigger":"主动技能释放时预留", "play_mode":"单次",
		"rec_dur":0.24, "min_gap_ms":150, "pitch_range":[0.90, 1.20], "anim_tag":"skill"},
	{"id":"tech_unlock", "name":"科技解锁", "category":"界面", "trigger":"解锁模块时预留", "play_mode":"单次",
		"rec_dur":0.30, "min_gap_ms":250, "pitch_range":[1.00, 1.00], "anim_tag":"unlock"}
]

const BGM_TRACKS := [
	{"id": "starlight", "name": "星海微光", "desc": "74 BPM · 空灵八音盒与温暖星云铺底"},
	{"id": "rain_neon", "name": "霓虹细雨", "desc": "80 BPM · 轻缓 Lo-Fi 暖电钢琴"},
	{"id": "prism_waltz", "name": "棱镜圆舞", "desc": "84 BPM · 柔和竖琴分解和弦"},
	{"id": "lounge", "name": "港湾小憩", "desc": "82 BPM · 惬意安全屋电钢小调"}
]

static var muted := false
static var bgm_muted := false
static var selected_bgm := "starlight"
static var sfx_pack := "scifi" # "scifi" = 新版 CC0 科幻音效包 | "classic" = 旧版程序化合成音效
static var sfx_level := 0.8
static var bgm_level := 0.8
static var volume_db := -6.5
static var bgm_volume_db := -18.0
static var _cache: Dictionary = {}
static var _bgm_cache: Dictionary = {}
static var _builtin_sfx := {}
static var _scifi_sfx := {}
static var _scifi_paths := {}
static var _scifi_loaded := false
static var _scifi_beam_loop: AudioStream = null
static var _builtin_bgm := {}
static var _sfx_info := {}
static var _bgm_info := {}

var players: Array[AudioStreamPlayer] = []
var beam_player: AudioStreamPlayer
var beam_hold_t := 0.0
var bgm_player: AudioStreamPlayer
var current_bgm := ""
var pool_idx := 0
var last_played: Dictionary = {}
var play_count := 0
var headless := false

static func apply_audio_prefs(data: Dictionary, node: Node = null) -> void:
	muted = bool(data.get("sfx_muted", false))
	bgm_muted = bool(data.get("bgm_muted", false))
	selected_bgm = String(data.get("bgm_track", "starlight"))
	var want_pack := String(data.get("sfx_pack", "scifi"))
	if want_pack not in ["scifi", "classic"]:
		want_pack = "scifi"
	if want_pack != sfx_pack:
		set_sfx_pack(want_pack, node)
	sfx_level = clampf(float(data.get("sfx_volume", 0.8)), 0.2, 1.0)
	bgm_level = clampf(float(data.get("bgm_volume", 0.8)), 0.2, 1.0)
	volume_db = lerpf(-20.0, -2.0, clampf((sfx_level - 0.2) / 0.8, 0.0, 1.0))
	bgm_volume_db = lerpf(-30.0, -14.0, clampf((bgm_level - 0.2) / 0.8, 0.0, 1.0))
	if not is_instance_valid(node):
		return
	for player in node.players:
		player.volume_db = volume_db
		if muted and player.playing:
			player.stop()
	if is_instance_valid(node.beam_player):
		node.beam_player.volume_db = volume_db + float(SCIFI_GAIN_DB.get("laser_tick", -4.0))
		if muted and node.beam_player.playing:
			node.beam_player.stop()
			node.beam_hold_t = 0.0
	if is_instance_valid(node.bgm_player):
		node.bgm_player.volume_db = bgm_volume_db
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
		beam_player.volume_db = volume_db + float(SCIFI_GAIN_DB.get("laser_tick", -4.0))
		add_child(beam_player)
		bgm_player = AudioStreamPlayer.new()
		bgm_player.volume_db = bgm_volume_db
		add_child(bgm_player)

func _process(dt: float) -> void:
	if beam_hold_t > 0.0:
		beam_hold_t -= dt
		if beam_hold_t <= 0.0:
			stop_beam_hum()

func stop_beam_hum() -> void:
	beam_hold_t = 0.0
	if is_instance_valid(beam_player) and beam_player.playing:
		beam_player.stop()

static func _ensure_scifi_pack() -> void:
	if _scifi_loaded:
		return
	_scifi_loaded = true
	for item in SFX_CATALOG:
		var id := String(item.id)
		var abs_p := ProjectSettings.globalize_path(SCIFI_SFX_DIR.path_join(id + ".ogg"))
		if FileAccess.file_exists(abs_p):
			var st := _load_ogg_file(abs_p, false)
			if st and st.get_length() > 0.0:
				_scifi_sfx[id] = st
				_scifi_paths[id] = abs_p
	var loop_p := ProjectSettings.globalize_path(SCIFI_SFX_DIR.path_join("laser_tick.ogg"))
	if FileAccess.file_exists(loop_p):
		_scifi_beam_loop = _load_ogg_file(loop_p, true)

static func pack_label(pack := "") -> String:
	var p := sfx_pack if pack == "" else pack
	return "新版科幻" if p == "scifi" else "旧版合成"

static func set_sfx_pack(pack: String, node: Node = null) -> String:
	sfx_pack = "classic" if pack == "classic" else "scifi"
	_cache.clear()
	_sfx_info.clear()
	ensure_samples()
	var active := []
	if is_instance_valid(node):
		active.append(node)
	elif Engine.get_main_loop() is SceneTree:
		active = Engine.get_main_loop().get_nodes_in_group("circuit_audio")
	for audio_node in active:
		audio_node.last_played.clear()
		if audio_node.has_method("stop_beam_hum"):
			audio_node.stop_beam_hum()
		for player in audio_node.players:
			player.stop()
			player.stream = null
	return sfx_pack

static func toggle_sfx_pack(node: Node = null) -> String:
	return set_sfx_pack("classic" if sfx_pack == "scifi" else "scifi", node)

static func ensure_samples(roots: Array = []) -> void:
	if not _cache.is_empty():
		return
	if _builtin_sfx.is_empty():
		_build_samples()
	if roots.is_empty():
		_ensure_scifi_pack()
	_populate(_cache, _sfx_info, _builtin_sfx, false, roots)

static func _build_samples() -> void:
	# 元气骑士风：脆响瞬态 + 扎实弹体 + 高能棱镜激光灼烧命中音
	_builtin_sfx["shoot"] = _synth_blaster(760.0, 185.0, 0.072, 0.48, 0.24)
	_builtin_sfx["shoot_heavy"] = _synth_blaster(360.0, 74.0, 0.115, 0.58, 0.38)
	_builtin_sfx["laser_tick"] = _synth_laser_hum(260.0, 520.0, 0.125, 0.15)
	_builtin_sfx["laser_hit"] = _synth_laser_hit(820.0, 1640.0, 0.084, 0.34)
	_builtin_sfx["laser_hit_full"] = _synth_laser_hit(1120.0, 2240.0, 0.094, 0.38)
	_builtin_sfx["split"] = _synth_arpeggio([1046.5, 1396.9, 1760.0], 0.026, 0.30)
	_builtin_sfx["fusion"] = _synth_fusion(290.0, 920.0, 0.20, 0.48)
	_builtin_sfx["hit"] = _synth_hit_pop(680.0, 240.0, 0.040, 0.38)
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
	_builtin_sfx["tech_unlock"] = _synth_arpeggio([784.0, 1174.66, 1568.0], 0.085, 0.35)

static func ensure_bgm(roots: Array = []) -> void:
	if not _bgm_cache.is_empty():
		return
	if _builtin_bgm.is_empty():
		_build_bgm()
	_populate(_bgm_cache, _bgm_info, _builtin_bgm, true, roots)
	var aliases := {"combat":"starlight", "boss":"rain_neon", "shop":"lounge"}
	for key in aliases:
		var track: String = aliases[key]
		_bgm_cache[key] = _bgm_cache[track]
		_bgm_info[key] = _bgm_info[track].duplicate()
		_bgm_info[key].id = key

static func _build_bgm() -> void:
	# 4 首轻柔舒缓的无缝循环纯合成配乐（无刺耳锯齿波与激昂鼓点，主界面与战斗皆温柔流动）
	_builtin_bgm["starlight"] = _synth_gentle_bgm(74.0, [130.81, 110.0, 87.31, 98.0], [523.25, 659.25, 783.99, 987.77, 783.99, 659.25, 587.33, 523.25], 0.22, 0)
	_builtin_bgm["rain_neon"] = _synth_gentle_bgm(80.0, [110.0, 98.0, 87.31, 82.41], [440.0, 523.25, 659.25, 587.33, 523.25, 493.88, 440.0, 392.0], 0.21, 1)
	_builtin_bgm["prism_waltz"] = _synth_gentle_bgm(84.0, [146.83, 130.81, 110.0, 98.0], [587.33, 739.99, 880.0, 739.99, 659.25, 783.99, 880.0, 659.25], 0.21, 2)
	_builtin_bgm["lounge"] = _synth_gentle_bgm(82.0, [130.81, 110.0, 87.31, 98.0], [523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.0, 783.99], 0.20, 1)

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
	var allow_scifi := (not music) and roots.is_empty() and sfx_pack == "scifi"
	for id in builtin:
		var stream: AudioStream = builtin[id]
		var src := "builtin"
		var path := ""
		for dir in dirs:
			for ext in [".ogg", ".wav"]:
				var candidate := ProjectSettings.globalize_path(str(dir).path_join(id + ext))
				if not FileAccess.file_exists(candidate):
					continue
				var loaded: AudioStream
				if ext == ".ogg":
					loaded = _load_ogg_file(candidate, music)
				else:
					var wav := _load_wav_file(candidate)
					if wav and music:
						wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
					loaded = wav
				if loaded and loaded.get_length() > 0.0:
					stream = loaded
					path = candidate
					src = "custom"
					break
			if path != "":
				break
		if src == "builtin" and allow_scifi and _scifi_sfx.has(id):
			stream = _scifi_sfx[id]
			path = String(_scifi_paths.get(id, ""))
			src = "scifi"
		cache[id] = stream
		info[id] = {"id":id, "source":src,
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
			audio_node.stop_beam_hum()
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
	for t in BGM_TRACKS:
		if String(t.id) == track_id:
			return String(t.name)
	return "星海微光"

static func track_index() -> int:
	for i in BGM_TRACKS.size():
		if String(BGM_TRACKS[i].id) == selected_bgm:
			return i
	return 0

static func next_bgm_track(step := 1) -> String:
	selected_bgm = String(BGM_TRACKS[posmod(track_index() + step, BGM_TRACKS.size())].id)
	return selected_bgm

# 标题快捷入口与战斗暂停菜单共用「四首配乐 → 静音 → 首曲」循环。
static func cycle_bgm() -> Dictionary:
	if bgm_muted:
		bgm_muted = false
		selected_bgm = String(BGM_TRACKS[0].id)
	elif track_index() == BGM_TRACKS.size() - 1:
		bgm_muted = true
	else:
		next_bgm_track()
	return {"bgm_track": selected_bgm, "bgm_muted": bgm_muted}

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
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 2.2) * minf(1.0, u * 120.0)
		phase += TAU * lerpf(f0, f1, pow(u, 0.5)) / MIX_RATE
		var tick := rng.randf_range(-1.0, 1.0) * pow(maxf(0.0, 1.0 - u * 6.5), 2.0) * 0.45
		out[i] = (0.72 * sin(phase) + 0.25 * sin(phase * 2.3) + tick) * env * gain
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

static func _synth_laser_hum(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	# 温润顺滑的光学棱镜载波底鸣（无刺耳锯齿，与 laser_hit 和谐叠层）
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var u := float(i) / float(n)
		var env := sin(u * PI)
		env = env * env
		var t := float(i) / float(MIX_RATE)
		var wave := 0.58 * sin(TAU * f0 * t) + 0.28 * sin(TAU * f1 * t) + 0.14 * sin(TAU * (f0 * 3.0) * t)
		out[i] = wave * env * gain
	return _pack_pcm(out)

static func _synth_laser_hit(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	# 专属高能激光灼烧命中音：晶透光棱泛音 + 高通等离子滋滋灼烧感 + 丝滑包络（彻底替代实弹闷响）
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 13.0 + f1 * 7.0)
	var prev_n := 0.0
	var phase := 0.0
	for i in n:
		var u := float(i) / float(n)
		var t := float(i) / float(MIX_RATE)
		# 5ms 柔顺起音 + 丝滑余韵，连续灼烧连贯不咔哒
		var attack := minf(1.0, u * 18.0)
		var env := attack * pow(1.0 - u, 1.45)
		var f_cur := lerpf(f0 * 1.12, f0 * 0.94, u)
		phase += TAU * f_cur / float(MIX_RATE)
		# 轻度 FM 光晶泛音 + 2倍/3倍高亮谐波
		var crystal := 0.48 * sin(phase + 0.42 * sin(TAU * f1 * t)) + 0.30 * sin(TAU * f1 * t) + 0.16 * sin(TAU * (f0 * 3.0) * t)
		# 差分高通等离子滋滋声（细腻高频灼烧质感，绝不混浊）
		var raw_n := rng.randf_range(-1.0, 1.0)
		var sizzle := (raw_n - prev_n) * 0.42 * (0.45 + 0.55 * pow(1.0 - u, 1.2))
		prev_n = raw_n
		out[i] = clampf((crystal * 0.72 + sizzle * 0.48) * env * gain, -1.0, 1.0)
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

func set_bgm(track: String) -> void:
	current_bgm = track
	if headless or not is_instance_valid(bgm_player):
		return
	if bgm_muted or track == "":
		if bgm_player.playing:
			bgm_player.stop()
		return
	ensure_bgm()
	var resolved := track
	if track in ["combat", "boss", "title", "shop"]:
		resolved = selected_bgm
	if not _bgm_cache.has(resolved):
		resolved = "starlight"
	var want_stream: AudioStream = _bgm_cache[resolved]
	if bgm_player.stream != want_stream or not bgm_player.playing:
		bgm_player.stream = want_stream
		bgm_player.volume_db = bgm_volume_db
		bgm_player.play()

func sync_bgm() -> void:
	set_bgm(current_bgm)

static func bgm_names() -> Array:
	ensure_bgm()
	return _bgm_cache.keys()

func play(kind: String, pitch := 1.0, min_gap_ms := 40) -> void:
	ensure_samples()
	if muted or not _cache.has(kind):
		return
	var src_kind := String(_sfx_info.get(kind, {}).get("source", "builtin"))
	# 新版科幻激光采用专属连续无缝循环声道，彻底告别旧版 125ms 断续电锯音
	if kind == "laser_tick" and min_gap_ms > 0 and src_kind == "scifi" and _scifi_beam_loop != null:
		var now_b := Time.get_ticks_msec()
		var prev_b: int = int(last_played.get(kind, -9999))
		if now_b - prev_b >= min_gap_ms:
			last_played[kind] = now_b
			play_count += 1
		if headless or not is_instance_valid(beam_player):
			return
		beam_hold_t = 0.22
		var target_p := clampf(pitch, 0.80, 1.36)
		beam_player.volume_db = volume_db + float(SCIFI_GAIN_DB.get("laser_tick", -4.0))
		if beam_player.stream != _scifi_beam_loop or not beam_player.playing:
			beam_player.stream = _scifi_beam_loop
			beam_player.pitch_scale = target_p
			beam_player.play()
		else:
			beam_player.pitch_scale = lerpf(beam_player.pitch_scale, target_p, 0.28)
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
	var trim_db := float(SCIFI_GAIN_DB.get(kind, 0.0)) if src_kind == "scifi" else 0.0
	p.volume_db = volume_db + trim_db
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
