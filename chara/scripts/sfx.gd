extends Node

# 零外部音频资源依赖的程序化科幻合成音效引擎（纯 GDScript PCM 波形生成）。
# 在 headless 无头测试模式下自动静默并保留计数接口，确保测试快速且零音频驱动报错。

const MIX_RATE := 22050
const POOL_SIZE := 8

static var muted := false
static var bgm_muted := false
static var volume_db := -6.0
static var bgm_volume_db := -17.0
static var _cache: Dictionary = {}
static var _bgm_cache: Dictionary = {}

var players: Array[AudioStreamPlayer] = []
var bgm_player: AudioStreamPlayer
var current_bgm := ""
var pool_idx := 0
var last_played: Dictionary = {}
var play_count := 0
var headless := false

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
	_cache["shoot"] = _synth_sweep(780.0, 210.0, 0.075, 0.42, 0.15)
	_cache["shoot_heavy"] = _synth_sweep(440.0, 115.0, 0.105, 0.50, 0.25)
	_cache["laser_tick"] = _synth_hum(330.0, 660.0, 0.11, 0.18)
	_cache["split"] = _synth_chime(1080.0, 1660.0, 0.085, 0.30)
	_cache["fusion"] = _synth_fusion(280.0, 860.0, 0.18, 0.44)
	_cache["hit"] = _synth_impact(520.0, 175.0, 0.048, 0.30, 0.28)
	_cache["kill"] = _synth_kill(420.0, 72.0, 0.19, 0.48)
	_cache["blast"] = _synth_impact(165.0, 42.0, 0.21, 0.48, 0.42)
	_cache["dash"] = _synth_whoosh(320.0, 1180.0, 0.135, 0.34)
	_cache["reload"] = _synth_chime(560.0, 820.0, 0.09, 0.28)
	_cache["hurt"] = _synth_sweep(210.0, 75.0, 0.16, 0.52, 0.35)
	_cache["ui"] = _synth_chime(760.0, 1020.0, 0.055, 0.20)
	_cache["combo"] = _synth_chime(880.0, 1320.0, 0.11, 0.32)

static func ensure_bgm() -> void:
	if not _bgm_cache.is_empty():
		return
	_bgm_cache["combat"] = _synth_bgm_loop(120.0, [73.42, 73.42, 87.31, 65.41], [293.66, 349.23, 440.0, 523.25, 440.0, 349.23, 329.63, 293.66], 0.24)
	_bgm_cache["boss"] = _synth_bgm_loop(136.0, [65.41, 73.42, 77.78, 87.31], [261.63, 311.13, 392.0, 523.25, 466.16, 392.0, 349.23, 311.13], 0.28)

static func _synth_bgm_loop(bpm: float, bass_notes: Array, arp_notes: Array, gain: float) -> AudioStreamWAV:
	var step_sec := 60.0 / bpm * 0.5 # 8th-note grid
	var steps := 16
	var total_sec := step_sec * steps
	var n := int(roundf(total_sec * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var b_phase := 0.0
	var a_phase := 0.0
	var p_phase := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var step_f := t / step_sec
		var si := mini(steps - 1, int(step_f))
		var u := step_f - float(si)
		var bf: float = float(bass_notes[(si / 4) % bass_notes.size()])
		var af: float = float(arp_notes[si % arp_notes.size()])
		b_phase += TAU * bf / MIX_RATE
		a_phase += TAU * af / MIX_RATE
		p_phase += TAU * (bf * 2.0) / MIX_RATE
		var kick_env := pow(maxf(0.0, 1.0 - u * 2.6), 3.0) if (si % 2 == 0) else 0.0
		var kick := sin(TAU * lerpf(115.0, 42.0, minf(1.0, u * 3.0)) * u * step_sec) * kick_env * 0.42
		var bass_env := pow(1.0 - u, 0.85) * minf(1.0, u * 28.0)
		var bass := (0.72 * sin(b_phase) + 0.28 * sin(b_phase * 2.0)) * bass_env * 0.45
		var arp_env := pow(1.0 - u, 1.9) * minf(1.0, u * 45.0)
		var arp := (0.68 * sin(a_phase) + 0.22 * sin(a_phase * 2.0)) * arp_env * 0.34
		var pad := sin(p_phase) * 0.12
		# Soft fade only across very first/last 64 samples to guarantee click-free loop seam
		var seam := 1.0
		if i < 64:
			seam = float(i) / 64.0
		elif i > n - 64:
			seam = float(n - i) / 64.0
		out[i] = (kick + bass + arp + pad) * gain * seam
	var wav := _pack_pcm(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav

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

static func _synth_sweep(f0: float, f1: float, dur: float, gain: float, grit := 0.0) -> AudioStreamWAV:
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 17.0 + f1 * 31.0)
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 1.65) * minf(1.0, u * 40.0)
		var freq := lerpf(f0, f1, pow(u, 0.6))
		phase += TAU * freq / MIX_RATE
		var s := sin(phase) + grit * (0.45 * sin(phase * 2.0) + 0.25 * rng.randf_range(-1.0, 1.0) * (1.0 - u))
		out[i] = s * env * gain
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

static func _synth_chime(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 1.8) * minf(1.0, u * 50.0)
		var freq := f0 if u < 0.35 else f1
		phase += TAU * freq / MIX_RATE
		out[i] = (0.75 * sin(phase) + 0.25 * sin(phase * 1.5)) * env * gain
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
		var env := pow(1.0 - u, 2.0) * minf(1.0, u * 80.0)
		var freq := lerpf(f0, f1, u)
		phase += TAU * freq / MIX_RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
		out[i] = ((1.0 - noise_mix) * sin(phase) + noise_mix * lp) * env * gain
	return _pack_pcm(out)

static func _synth_kill(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	var n := maxi(64, int(dur * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := pow(1.0 - u, 1.45) * minf(1.0, u * 45.0)
		p1 += TAU * lerpf(f0, f1, pow(u, 0.7)) / MIX_RATE
		p2 += TAU * lerpf(920.0, 1540.0, u) / MIX_RATE
		var spark := sin(p2) * pow(1.0 - u, 2.4) * 0.35
		out[i] = (0.72 * sin(p1) + spark) * env * gain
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
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.22)
		out[i] = (0.55 * sin(phase) + 0.45 * lp) * env * gain
	return _pack_pcm(out)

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
	p.pitch_scale = clampf(pitch, 0.65, 1.45)
	p.volume_db = volume_db
	p.play()

func set_bgm(track: String) -> void:
	current_bgm = track
	if headless or not is_instance_valid(bgm_player):
		return
	if bgm_muted or track == "":
		if bgm_player.playing:
			bgm_player.stop()
		return
	ensure_bgm()
	if not _bgm_cache.has(track):
		return
	var want_stream: AudioStreamWAV = _bgm_cache[track]
	if bgm_player.stream != want_stream or not bgm_player.playing:
		bgm_player.stream = want_stream
		bgm_player.volume_db = bgm_volume_db
		bgm_player.play()

func sync_bgm() -> void:
	set_bgm(current_bgm)

static func bgm_names() -> Array:
	ensure_bgm()
	return _bgm_cache.keys()

static func sample_names() -> Array:
	ensure_samples()
	return _cache.keys()

static func sample_bytes(kind: String) -> int:
	ensure_samples()
	if not _cache.has(kind):
		return 0
	var wav: AudioStreamWAV = _cache[kind]
	return wav.data.size()
