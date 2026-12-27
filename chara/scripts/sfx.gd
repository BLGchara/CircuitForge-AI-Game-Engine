extends Node

# 零外部音频依赖的程序化科幻合成音效与 BGM 引擎（纯 GDScript PCM 波形生成）。
# 声学设计参考《元气骑士 / Soul Knight》的打击瞬态脆感、金币叮当声与《杀戮尖塔 / Slay the Spire》的卡牌/护盾/商店反馈：
#   - 每次开火与命中注入 6–10ms 瞬态击发（Click/Snap）+ 扎实低频冲击体，告别干涩纯正弦滴答声。
#   - 内置 19 组 SFX 波形 + 3 套无缝循环合成 BGM（combat / boss / shop），headless 下自动静默并保留计数接口。

const MIX_RATE := 22050
const POOL_SIZE := 10
const BGM_TRACKS := [
	{"id": "starlight", "name": "星海微光", "desc": "74 BPM · 空灵八音盒与温暖星云铺底"},
	{"id": "rain_neon", "name": "霓虹细雨", "desc": "80 BPM · 轻缓 Lo-Fi 暖电钢琴"},
	{"id": "prism_waltz", "name": "棱镜圆舞", "desc": "84 BPM · 柔和竖琴分解和弦"},
	{"id": "lounge", "name": "港湾小憩", "desc": "82 BPM · 惬意安全屋电钢小调"}
]

static var muted := false
static var bgm_muted := false
static var selected_bgm := "starlight"
static var sfx_level := 0.8
static var bgm_level := 0.8
static var volume_db := -6.5
static var bgm_volume_db := -18.0
static var _cache: Dictionary = {}
static var _bgm_cache: Dictionary = {}

var players: Array[AudioStreamPlayer] = []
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
	if is_instance_valid(node.bgm_player):
		node.bgm_player.volume_db = bgm_volume_db
	node.sync_bgm()

func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"
	ensure_samples()
	if not headless:
		for _i in POOL_SIZE:
			var p := AudioStreamPlayer.new()
			p.volume_db = volume_db
			add_child(p)
			players.append(p)
		bgm_player = AudioStreamPlayer.new()
		bgm_player.volume_db = bgm_volume_db
		add_child(bgm_player)

static func ensure_samples() -> void:
	if not _cache.is_empty():
		return
	# 元气骑士风：脆响瞬态 + 扎实弹体 + 高能棱镜激光灼烧命中音
	_cache["shoot"] = _synth_blaster(760.0, 185.0, 0.072, 0.48, 0.24)
	_cache["shoot_heavy"] = _synth_blaster(360.0, 74.0, 0.115, 0.58, 0.38)
	_cache["laser_tick"] = _synth_laser_hum(260.0, 520.0, 0.125, 0.15)
	_cache["laser_hit"] = _synth_laser_hit(820.0, 1640.0, 0.084, 0.34)
	_cache["laser_hit_full"] = _synth_laser_hit(1120.0, 2240.0, 0.094, 0.38)
	_cache["split"] = _synth_arpeggio([1046.5, 1396.9, 1760.0], 0.026, 0.30)
	_cache["fusion"] = _synth_fusion(290.0, 920.0, 0.20, 0.48)
	_cache["hit"] = _synth_hit_pop(680.0, 240.0, 0.040, 0.38)
	_cache["shield_block"] = _synth_metal_clang(980.0, 1520.0, 0.125, 0.42)
	_cache["kill"] = _synth_kill_shatter(440.0, 78.0, 0.21, 0.54)
	_cache["blast"] = _synth_impact(175.0, 38.0, 0.24, 0.56, 0.48)
	_cache["dash"] = _synth_whoosh(360.0, 1380.0, 0.13, 0.38)
	_cache["reload"] = _synth_reload_click()
	_cache["hurt"] = _synth_blaster(230.0, 68.0, 0.17, 0.58, 0.46)
	# 杀戮尖塔风：卡牌温润木质/晶脆点击、升级和弦、商店成交与金币叮当
	_cache["ui"] = _synth_card_click()
	_cache["graze"] = _synth_graze_zip()
	_cache["coin"] = _synth_arpeggio([1318.5, 1975.5], 0.042, 0.38)
	_cache["buy"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.048, 0.42)
	_cache["deny"] = _synth_arpeggio([220.0, 165.0], 0.065, 0.36)
	_cache["combo"] = _synth_arpeggio([659.25, 880.0, 1174.66], 0.036, 0.36)
	_cache["victory"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.062, 0.44)

static func ensure_bgm() -> void:
	if not _bgm_cache.is_empty():
		return
	# 4 首轻柔舒缓的无缝循环纯合成配乐（无刺耳锯齿波与激昂鼓点，主界面与战斗皆温柔流动）
	_bgm_cache["starlight"] = _synth_gentle_bgm(74.0, [130.81, 110.0, 87.31, 98.0], [523.25, 659.25, 783.99, 987.77, 783.99, 659.25, 587.33, 523.25], 0.22, 0)
	_bgm_cache["rain_neon"] = _synth_gentle_bgm(80.0, [110.0, 98.0, 87.31, 82.41], [440.0, 523.25, 659.25, 587.33, 523.25, 493.88, 440.0, 392.0], 0.21, 1)
	_bgm_cache["prism_waltz"] = _synth_gentle_bgm(84.0, [146.83, 130.81, 110.0, 98.0], [587.33, 739.99, 880.0, 739.99, 659.25, 783.99, 880.0, 659.25], 0.21, 2)
	_bgm_cache["lounge"] = _synth_gentle_bgm(82.0, [130.81, 110.0, 87.31, 98.0], [523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.0, 783.99], 0.20, 1)
	# 兼容旧曲目名映射：战斗与 Boss 均保持轻缓流动，不再激烈刺耳
	_bgm_cache["combat"] = _bgm_cache["starlight"]
	_bgm_cache["boss"] = _bgm_cache["rain_neon"]
	_bgm_cache["shop"] = _bgm_cache["lounge"]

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
	var want_stream: AudioStreamWAV = _bgm_cache[resolved]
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
	if muted or not _cache.has(kind):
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
	var wav: AudioStreamWAV = _cache[kind]
	return wav.data.size()
