extends RefCounted

# AI 原生执行沙盒预算与实时性能监控器（纯本地零外部依赖，可独立随 chara/ 发布）
# 负责：性能档位管控（节能/标准/高配）、实时模拟帧耗时统计、超载熔断动态降级与 HUD 遥测渲染。

const Display = preload("res://scripts/instruments.gd")

const TIERS := [
	{
		"id": 0, "name": "节能", "desc": "14光/96弹",
		"max_paths": 14, "max_shots": 96, "max_sparks": 36, "max_ripples": 14,
		"lod_shots": 24, "high_fx": false
	},
	{
		"id": 1, "name": "标准", "desc": "24光/160弹",
		"max_paths": 24, "max_shots": 160, "max_sparks": 96, "max_ripples": 28,
		"lod_shots": 40, "high_fx": true
	},
	{
		"id": 2, "name": "高配", "desc": "32光/240弹",
		"max_paths": 32, "max_shots": 240, "max_sparks": 144, "max_ripples": 40,
		"lod_shots": 60, "high_fx": true
	}
]

const THROTTLE_ENTER_MS := 10.5
const THROTTLE_EXIT_MS := 6.0
const MAX_EVENTS := 16

var tier_index := 1
var ema_ms := 0.0
var last_ms := 0.0
var peak_ms := 0.0
var cur_shots := 0
var cur_branches := 0
var cur_condensed := 0
var throttled := false
var high_streak := 0
var calm_streak := 0
var throttle_trips := 0
var rollback_count := 0
var events: Array = []

func current_tier() -> Dictionary:
	return TIERS[clampi(tier_index, 0, TIERS.size() - 1)]

func set_tier(idx: int) -> void:
	tier_index = clampi(idx, 0, TIERS.size() - 1)
	log_event("tier", "性能预算切换为「%s」（%s）" % [current_tier().name, current_tier().desc])

func cycle_tier() -> Dictionary:
	set_tier((tier_index + 1) % TIERS.size())
	return current_tier()

func effective_max_paths() -> int:
	var base: int = int(current_tier().max_paths)
	return maxi(10, base - 6) if throttled else base

func effective_max_shots() -> int:
	var base: int = int(current_tier().max_shots)
	return maxi(64, base - 36) if throttled else base

func effective_max_sparks() -> int:
	var base: int = int(current_tier().max_sparks)
	return maxi(16, base / 2) if throttled else base

func effective_max_ripples() -> int:
	var base: int = int(current_tier().max_ripples)
	return maxi(8, base / 2) if throttled else base

# 关键大特效（热震/裂盾/爆裂/传送门）满池时顶掉剩余寿命最短的旧残影，确保表现零丢失且总数严格封顶。
static func push_ripple(ripples: Array, cap: int, entry: Dictionary, important := false) -> void:
	if cap <= 0:
		return
	if ripples.size() < cap:
		ripples.append(entry)
		return
	if not important or ripples.is_empty():
		return
	var oldest_i := 0
	var min_life := float(ripples[0].get("life", 0.0))
	for k in range(1, ripples.size()):
		var lf := float(ripples[k].get("life", 0.0))
		if lf < min_life:
			min_life = lf
			oldest_i = k
	ripples[oldest_i] = entry

func effective_lod_shots() -> int:
	var base: int = int(current_tier().lod_shots)
	return maxi(10, base / 2) if throttled else base

func high_fx_enabled() -> bool:
	return bool(current_tier().high_fx) and not throttled

func reset_counters() -> void:
	ema_ms = 0.0
	last_ms = 0.0
	peak_ms = 0.0
	cur_shots = 0
	cur_branches = 0
	cur_condensed = 0
	throttled = false
	high_streak = 0
	calm_streak = 0

func log_event(kind: String, message: String) -> void:
	events.append({"kind": kind, "msg": message, "ms": snappedf(ema_ms, 0.01)})
	if events.size() > MAX_EVENTS:
		events.pop_front()

func record_rollback(reason: String) -> void:
	rollback_count += 1
	log_event("rollback", "事务自动回滚：" + reason)

func record_frame(sim_ms: float, shots_n: int, branches_n: int, condensed_n: int) -> void:
	last_ms = sim_ms
	ema_ms = sim_ms if ema_ms <= 0.0001 else lerpf(ema_ms, sim_ms, 0.14)
	peak_ms = maxf(peak_ms, sim_ms)
	cur_shots = shots_n
	cur_branches = branches_n
	cur_condensed = condensed_n
	if ema_ms > THROTTLE_ENTER_MS:
		high_streak += 1
		calm_streak = 0
		if not throttled and high_streak >= 10:
			throttled = true
			throttle_trips += 1
			log_event("throttle", "模拟耗时 %.1fms 触发动态熔断降级，保护 60 FPS" % ema_ms)
	elif ema_ms < THROTTLE_EXIT_MS:
		calm_streak += 1
		high_streak = 0
		if throttled and calm_streak >= 30:
			throttled = false
			log_event("recover", "模拟负载回落至 %.1fms，恢复标准特效" % ema_ms)
	else:
		high_streak = maxi(0, high_streak - 1)

func load_ratio() -> float:
	var shot_r: float = float(cur_shots) / maxf(1.0, float(effective_max_shots()))
	var beam_r: float = float(cur_branches) / maxf(1.0, float(effective_max_paths()))
	var ms_r: float = ema_ms / 16.67
	return clampf(maxf(maxf(shot_r, beam_r), ms_r), 0.0, 1.0)

func draw_hud(c: CanvasItem, font: Font, pos: Vector2) -> void:
	var w := 296.0
	var h := 26.0
	var r := Rect2(pos, Vector2(w, h))
	var ratio := load_ratio()
	var col := Display.RED if (throttled or ratio > 0.85) else (Display.EF_YELLOW if ratio > 0.5 else Display.MINT)
	c.draw_rect(r, Color("161618", 0.94))
	c.draw_rect(r, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	c.draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), col)
	# 底部迷你负载条
	var bar := Rect2(pos + Vector2(10, 19), Vector2(w - 20, 3))
	c.draw_rect(bar, Display.GRID)
	c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), col)
	var tag: String = "熔断" if throttled else String(current_tier().name)
	var txt := "SANDBOX[%s] %.1fms | 弹%d/%d | 光%d/%d" % [
		tag, ema_ms, cur_shots, effective_max_shots(), cur_branches, effective_max_paths()
	]
	c.draw_string(font, pos + Vector2(11, 15), txt, HORIZONTAL_ALIGNMENT_LEFT, w - 20, 11, col)
