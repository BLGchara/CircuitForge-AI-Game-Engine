extends Node2D

const Circuit = preload("res://scripts/circuit.gd")
const FIELD := Rect2(48, 126, 726, 470)
const DOCK_FIELD := Rect2(48, 126, 726, 236)
const Display = preload("res://scripts/instruments.gd")
const MINT := Display.MINT
const GOLD := Display.GOLD
const RED := Display.RED
const INK := Display.BASE
const PAPER := Display.TEXT
const DIM := Display.DIM
const CAP := 160
const MAX_SPLIT_DEPTH := 2
const MAX_BURSTS := 14
const MAX_POPUPS := 18
const TARGETS := [Vector2(548,361), Vector2(606,292), Vector2(664,470)]
const TARGET_COUNTS := [1, 2, 3, 5]
const TARGET_LAYOUTS := {
	1: [Vector2(576, 361)],
	2: [Vector2(548, 304), Vector2(616, 428)],
	3: TARGETS,
	5: [Vector2(510, 256), Vector2(640, 256), Vector2(574, 361), Vector2(510, 466), Vector2(640, 466)]
}
const DPS_WINDOW := 2.5
const MAX_HP := 75.0
const BLAST_RADIUS := 92.0
const SKILL_ENERGY_MAX := 4.0
const SKILL_COST_BASIC := 2.0
const SKILL_COST_OVERCHARGE := 4.0
const SKILL_EPSILON := 0.0001
const Beam = preload("res://scripts/beam.gd")
const SandboxBudget = preload("res://scripts/sandbox_budget.gd")
const Roster = preload("res://scripts/roster.gd")
const Profile = preload("res://scripts/profile.gd")
const Sfx = preload("res://scripts/sfx.gd")
const ForgeModal = preload("res://scripts/forge_modal.gd")
const TechTree = preload("res://scripts/tech_tree.gd")
var beam := Beam.new()
var budget := SandboxBudget.new()
var sfx: Node
@onready var panel_node: Node2D = get_node_or_null("CircuitPanel")
var nl_modal: CanvasLayer
var default_blueprints: Array = []
var player_blueprints: Array = []
var blueprints: Array = []
var profile_path := Profile.runtime_path()
var profile_data := {}
var show_aim_guide := true
var show_telemetry := false
var res_guide_open := false
var res_guide_page := 0
var codex_layer: CanvasLayer = null
var codex_draw: Node2D = null
var _static_bg: Node2D = null
var _codex_was_open := false
var undo_snapshot := {}
var predict_goal_idx := 0
var _predict_unlocked_cache := true
var _unlocked_count_cache := 24
var _panel_signature := -1
var _panel_redraw_left := 0.0
var dash_cd := 0.0
var dash_t := 0.0
var dash_dir := Vector2.RIGHT
var dash_ghosts: Array = []
var pilot_moving := false
var char_index := 0
var char_data: Dictionary = Roster.CHARACTERS[0]
var skill_energy := 4.0:
	set(v):
		skill_energy = clampf(v, 0.0, SKILL_ENERGY_MAX)
var skill_ready_flash := 0.0
var last_skill_overcharged := false
var overdrive_t := 0.0
var pylons: Array = []
var pylon_beams: Array = []
var slash_trails: Array = []
var skill_domes: Array = []
var skill_vortexes: Array = []
var vortex_rebound_cd := 0.0
var siphon_oc_cd := 0.0
var beam_time := 0.0
var fuel_used := 0.0
var beam_ratio := 0.0
var beam_width := 0.0
var beam_power := 0.0
var beam_orbit_wait := 0.0
var beam_nova_wait := 0.0
var beam_fused_logged := false
var fade_paths := []
var fade_width := 0.0
var fade_t := 0.0
var proc_wait := [0.0,0.0,0.0]
var bursts := []
var stored := {}
var board := Circuit.new()
var plan: Dictionary
var inside := false
var selected := 1
var selected_gun := 3
var ammo := 8
var reload_left := 0.0
var reload_duration := 0.0

var tip := ""
var target_count := 3
var target_bases: Array = TARGETS.duplicate()
var targets_infinite_hp := false
var targets_moving := true
var target_hits: Array = [[], [], []]
var target_dps: Array[float] = [0.0, 0.0, 0.0]
var targets := TARGETS.duplicate()
var pickups: Array[Dictionary] = []
var rewards := 0
const Fusion = preload("res://scripts/fusion.gd")
var fusions := 0
var condensed_splits := 0
var pair_id := 0
var standby_world := {}
var simulation := false
var last_drop := ""
var drop_timer := 0.0
var shot_clock := -1.0
var blocked_click := false
var pilot := Vector2(199,361)
var aim := Vector2.RIGHT
var shots: Array[Dictionary] = []
var events := Circuit.Events.new()
var target_effects := {}
# 弹丸倒序遍历结束后再执行星环吞并，避免删除较小下标使在途弹重复推进。
var pending_burns: Array = []
var advancing_shots := false
var sparks: Array[Dictionary] = []
var ripples: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var hp := [MAX_HP,MAX_HP,MAX_HP]
# 可选盾靶按靶位索引配置 shield_angle、radius、shield_hp，普通靶与外部调用保持原样。
var target_shields: Dictionary = {}
var reboot := [0.0,0.0,0.0]
var flash := [0.0,0.0,0.0]
var cooldown := 0.0
var editing := false
var hits := 0
var destroyed := 0
var lab_hits: Array = []
var lab_dps := 0.0
var elapsed := 0.0
var status := "准备就绪"
var font := SystemFont.new()

func pilot_button(index: int) -> Rect2:
	return Rect2(37 + 124 * index, 76, 118, 32)

func is_forge_docked() -> bool:
	return is_instance_valid(nl_modal) and nl_modal.is_open and nl_modal.docked_lab

func active_field() -> Rect2:
	return DOCK_FIELD if is_forge_docked() else FIELD

func lab_skill_rect() -> Rect2:
	return Rect2(48, 374 if is_forge_docked() else 618, 316, 46)

func lab_skill_branch_rect() -> Rect2:
	return Rect2(374, 379 if is_forge_docked() else 622, 112, 36)

func lab_resonance_rect() -> Rect2:
	return Rect2(496, lab_skill_rect().position.y, 278, 46)

func _field_point(point: Vector2, previous: Rect2, margin: float) -> Vector2:
	var field := active_field()
	point.y = field.position.y + (point.y - previous.position.y) * field.size.y / previous.size.y
	return point.clamp(field.position + Vector2.ONE * margin, field.end - Vector2.ONE * margin)

func _layout_targets() -> void:
	target_bases = TARGET_LAYOUTS[target_count].duplicate()
	for j in target_bases.size():
		target_bases[j] = _field_point(target_bases[j], FIELD, 24.0)

func sync_forge_layout() -> void:
	var docked := is_forge_docked()
	var previous := FIELD if docked else DOCK_FIELD
	if is_instance_valid(panel_node):
		panel_node.cancel_drag()
		panel_node.visible = not docked
		panel_node.queue_redraw()
	pilot = _field_point(pilot, previous, 24.0)
	for loot in pickups:
		loot.p = _field_point(loot.p, previous, 12.0)
	for obj in pylons + skill_domes:
		obj.p = _field_point(obj.p, previous, 28.0)
	_layout_targets()
	targets = target_bases.duplicate()
	patrol_targets()
	# 切换边界后旧光路、弹道和场域坐标失效。保留靶机血量、统计和掉落。
	stop_beam()
	beam.reset()
	events.reset()
	for transient in [shots, pending_burns, bursts, ripples, sparks, popups, fade_paths, dash_ghosts, slash_trails, pylon_beams]:
		transient.clear()
	blocked_click = true
	if is_instance_valid(_static_bg):
		_static_bg.queue_redraw()
	queue_redraw()

func _range_blocked() -> bool:
	return res_guide_open or (is_instance_valid(nl_modal) and nl_modal.is_open and (
		not is_forge_docked() or is_instance_valid(nl_modal.subdialog)))

func _typing() -> bool:
	var focused := get_viewport().gui_get_focus_owner()
	return is_forge_docked() and (focused is LineEdit or focused is TextEdit)

func active_skill_branch() -> String:
	var cid := String(char_data.get("id", "vanguard"))
	var br: Dictionary = profile_data.get("skill_branch", {})
	var k := String(br.get(cid, "a"))
	return k if k in ["a", "b"] else "a"

func toggle_skill_branch() -> void:
	var cid := String(char_data.get("id", "vanguard"))
	var nxt := "b" if active_skill_branch() == "a" else "a"
	var res: Dictionary = TechTree.set_skill_branch(cid, nxt, profile_path)
	if res.ok:
		profile_data = res.profile
	else:
		var br: Dictionary = profile_data.get("skill_branch", {}).duplicate()
		br[cid] = nxt
		profile_data["skill_branch"] = br
	var binfo: Dictionary = TechTree.SKILL_BRANCHES[cid][nxt]
	tip = "已切换 %s 主动技 → [%s] %s（%s）" % [char_data.name, nxt.to_upper(), binfo.name, binfo.role]
	status = "[%s] %s" % [nxt.to_upper(), binfo.name]
	play_sfx("ui", 1.12 if nxt == "b" else 1.0, 40)

func weapon_button(index: int) -> Rect2:
	return pilot_button(clampi(index, 0, Roster.CHARACTERS.size() - 1))

func resonance_mods() -> Dictionary:
	return Circuit.NEUTRAL_MODS if simulation else Circuit.resonance_mods(plan.get("resonances", []))

func burn_zone_live_mult() -> float:
	return float(resonance_mods().dmg) * (1.15 if overdrive_t > 0.0 else 1.0)

func select_character(idx: int) -> void:
	var clamped := clampi(idx, 0, Roster.CHARACTERS.size() - 1)
	char_index = clamped
	char_data = Roster.CHARACTERS[char_index]
	var target_model := 1 if bool(char_data.get("laser_exclusive", false)) else 0
	_switch_model_internal(target_model)
	pylons.clear()
	pylon_beams.clear()
	slash_trails.clear()
	skill_domes.clear()
	skill_vortexes.clear()
	overdrive_t = 0.0
	skill_energy = SKILL_ENERGY_MAX
	var br_s := active_skill_branch()
	var sinfo: Dictionary = TechTree.SKILL_BRANCHES.get(String(char_data.id), {}).get(br_s, {"name": char_data.skill_name})
	tip = "已切换机师「%s」（星弧·%s · 主动技[%s]：%s）" % [char_data.name, "专属激光" if plan.laser else "突击实弹", br_s.to_upper(), sinfo.name]
	status = char_data.name
	play_sfx("ui", 1.08, 40)

func trigger_skill() -> bool:
	if skill_energy < SKILL_COST_BASIC - SKILL_EPSILON:
		return false
	var is_oc := skill_energy >= SKILL_COST_OVERCHARGE - SKILL_EPSILON
	skill_energy = maxf(0.0, skill_energy - (SKILL_COST_OVERCHARGE if is_oc else SKILL_COST_BASIC))
	last_skill_overcharged = is_oc
	skill_ready_flash = 0.0
	var cid: String = String(char_data.get("id", "vanguard"))
	var br := active_skill_branch()
	var rmod: Dictionary = resonance_mods()
	var scale: float = float(char_data.damage_mult) * float(rmod.dmg)
	var dir := aim.normalized()
	if dir.is_zero_approx():
		dir = Vector2.RIGHT
	if cid == "vanguard":
		if br == "b":
			# B · 离子力场盾（清弹震退 + 护甲回复 + 纯技能离子震荡波，不串子弹特效）
			var pulse_r := 165.0 if is_oc else 125.0
			var burst_dmg := (26.0 if is_oc else 18.0) * scale
			for j in targets.size():
				if hp[j] > 0.0 and pilot.distance_to(targets[j]) <= pulse_r + 24.0:
					var away := pilot.direction_to(targets[j])
					if away.is_zero_approx():
						away = Vector2.RIGHT
					apply_target_knockback(j, away, 92.0 if is_oc else 68.0, 0.30 if is_oc else 0.28, GOLD if is_oc else Display.CYAN)
					apply_damage(j, burst_dmg, true)
			var w_cnt := 14 if is_oc else 8
			var w_spec := {"damage_src": "skill", "pure_skill": true, "shard": true, "life": 0.42, "distance": 195.0 if is_oc else 150.0}
			for k in w_cnt:
				var wd := Vector2.from_angle(dir.angle() + TAU * float(k) / float(w_cnt))
				launch(pilot + wd * 18.0, wd * 420.0, w_spec, (11.0 if is_oc else 8.5) * scale)
			if not simulation and ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": pilot, "life": 0.40, "max_life": 0.40, "radius": pulse_r, "color": GOLD if is_oc else Display.CYAN})
				ripples.append({"p": pilot, "life": 0.28, "max_life": 0.28, "radius": pulse_r * 0.65, "color": MINT})
			status = "★ 超载·离子力场盾" if is_oc else "✦ 离子力场盾"
		else:
			ammo = plan.capacity
			reload_left = 0.0
			fuel_used = 0.0
			overdrive_t = 3.2 if is_oc else 2.2
			var n_cnt := 8 if is_oc else 5
			var nd_dmg := (13.0 if is_oc else 10.0) * scale
			var spec := {"damage_src": "skill", "pure_skill": true, "shard": true, "seek": 1, "life": 0.9, "distance": 440.0}
			for k in n_cnt:
				var nd := dir.rotated((float(k) - float(n_cnt - 1) * 0.5) * 0.18)
				launch(pilot + nd * 20.0, nd * 465.0, spec, nd_dmg)
			if not simulation and ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": pilot, "life": 0.34, "max_life": 0.34, "radius": 82.0 if is_oc else 56.0, "color": GOLD if is_oc else MINT})
			status = "★ 超载·相位风暴" if is_oc else "✦ 相位过载"
	elif cid == "prism":
		var deploy_p := (pilot + dir * (128.0 if br == "b" else 100.0)).clamp(active_field().position + Vector2.ONE * 28, active_field().end - Vector2.ONE * 28)
		if br == "b":
			# B · 寒光折跃穹顶（广域减速 + 易伤 + 周期破盾光环）
			var d_life := 5.6 if is_oc else 4.2
			skill_domes.append({"p": deploy_p, "radius": 132.0 if is_oc else 98.0, "life": d_life, "max_life": d_life,
				"pulse_cd": 0.15, "overcharged": is_oc, "dmg": (11.5 if is_oc else 8.5) * scale})
			if skill_domes.size() > 1:
				skill_domes.pop_front()
			if not simulation and ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": deploy_p, "life": 0.36, "max_life": 0.36, "radius": 132.0 if is_oc else 98.0, "color": GOLD if is_oc else Display.CYAN})
			status = "★ 超载·寒光折跃穹顶" if is_oc else "✦ 寒光折跃穹顶"
		else:
			var py_life := 5.2 if is_oc else 4.0
			pylons.append({"p": deploy_p, "life": py_life, "max_life": py_life, "range": 380.0, "buff_radius": 62.0 if is_oc else 46.0, "fire_cd": 0.10, "overcharged": is_oc, "dmg": (12.0 if is_oc else 9.0) * scale})
			if pylons.size() > 1:
				pylons.pop_front()
			if not simulation and ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": deploy_p, "life": 0.32, "max_life": 0.32, "radius": 68.0 if is_oc else 50.0, "color": GOLD if is_oc else Display.IRIS})
			status = "★ 超载·双束折光塔" if is_oc else "✦ 全息折光塔"
	else:
		if br == "b":
			# B · 绯月回旋斩（原地旋转清弹刃轮 + 多段环斩，不强行突进）
			var v_life := 1.30 if is_oc else 0.90
			skill_vortexes.append({"radius": 162.0 if is_oc else 124.0, "life": v_life, "max_life": v_life,
				"tick_cd": 0.0, "overcharged": is_oc, "dmg": (19.0 if is_oc else 14.0) * scale, "angle": dir.angle()})
			if skill_vortexes.size() > 1:
				skill_vortexes.pop_front()
			if not simulation and ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": pilot, "life": 0.34, "max_life": 0.34, "radius": 162.0 if is_oc else 124.0, "color": GOLD if is_oc else RED})
			status = "★ 超载·绯月双环斩" if is_oc else "✦ 绯月回旋斩"
		else:
			var start_p := pilot
			var dist := 220.0 if is_oc else 170.0
			var dest := (pilot + dir * dist).clamp(active_field().position + Vector2.ONE * 20, active_field().end - Vector2.ONE * 20)
			for st_i in 4:
				dash_ghosts.append({"p": start_p.lerp(dest, float(st_i) / 4.0), "angle": dir.angle(), "life": 0.24, "max_life": 0.24})
			pilot = dest
			slash_trails.append({"a": start_p, "b": pilot, "life": 0.32, "max_life": 0.32, "overcharged": is_oc})
			var sl_dmg := (52.0 if is_oc else 34.0) * scale
			var corr := 48.0 if is_oc else 38.0
			for j in targets.size():
				if hp[j] > 0.0:
					var cl := Geometry2D.get_closest_point_to_segment(targets[j], start_p, pilot)
					if Vector2(targets[j]).distance_to(cl) <= 24.0 + corr:
						strike(j, targets[j], dir, sl_dmg, false, 0, {"damage_src": "skill"})
			var sp_cnt := 7 if is_oc else 4
			var sp_dmg := (10.0 if is_oc else 8.0) * scale
			var sp_spec := {"damage_src": "skill", "pure_skill": true, "shard": true, "life": 0.65, "distance": 190.0}
			for k in sp_cnt:
				var ang := dir.angle() + TAU * float(k) / float(sp_cnt)
				launch(pilot, Vector2.from_angle(ang) * (Circuit.SPEED * 1.4), sp_spec, sp_dmg)
			status = "★ 超载·绯红闪刃" if is_oc else "✦ 绯红闪刃"
	play_sfx(Sfx.skill_sfx_for_hero(cid), 1.04 if is_oc else 1.0, 60)
	return true

func grant_lab_stock() -> void:
	# 自由训练靶场慷慨提供每个弹道模块 3 枚（满上限）与每个枪械配件 2 枚（两种模式可独立装配），畅快测试任意叠加组合！
	for fp in Circuit.FLIGHT_PARTS:
		board.owned[fp] = Circuit.MAX_SAME_MODULE
	for gp in Circuit.GUN_PARTS:
		board.owned[gp] = 2

func current_predict_goal() -> String:
	return String(Circuit.PREDICT_GOALS[predict_goal_idx % Circuit.PREDICT_GOALS.size()].id)

func _ready() -> void:
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_title("过载回路 0.9")
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	if not simulation:
		blocked_click = true
		sfx = Sfx.new()
		add_child(sfx)
		nl_modal = ForgeModal.new(self)
		refresh_blueprints(ForgeModal.NlForge.load_library(nl_modal.library_path))
		if DisplayServer.get_name() != "headless":
			grant_lab_stock()
			profile_data = refresh_profile_cache()
		else:
			# 无头试射沿用原有库存规则，仍继承测试档案的显示和音频偏好。
			profile_data = Profile.load_profile(profile_path)
		budget.set_tier(int(profile_data.perf_tier))
		beam.max_paths = budget.effective_max_paths()
		show_aim_guide = bool(profile_data.show_aim_guide)
		show_telemetry = bool(profile_data.show_telemetry)
		Sfx.apply_audio_prefs(profile_data, sfx)
		sfx.set_bgm("title")
		add_child(nl_modal)
		codex_layer = CanvasLayer.new()
		codex_draw = Node2D.new()
		codex_layer.layer = 18
		add_child(codex_layer)
		codex_layer.add_child(codex_draw)
		codex_draw.draw.connect(func():
			if res_guide_open:
				preload("res://scripts/panel.gd").draw_resonance_codex(codex_draw, font, board, get_global_mouse_position(), res_guide_page)
		)
		# 靶场静态底图层（网格、测距标尺、轨道底线、标题栏与底部键帽）：仅初始化绘制一次，避免每帧重复排版 20+ 处中文字与网格！
		_static_bg = Node2D.new()
		_static_bg.show_behind_parent = true
		add_child(_static_bg)
		move_child(_static_bg, 0)
		_static_bg.draw.connect(_draw_static_chrome)
		_static_bg.queue_redraw()
	plan = board.compile_plan()

func refresh_blueprints(saved: Array) -> void:
	default_blueprints.clear()
	player_blueprints.clear()
	for bp in Roster.starter_blueprints():
		default_blueprints.append(bp.spec)
	for item in saved:
		if player_blueprints.size() >= ForgeModal.NlForge.MAX_SAVED:
			break
		if ForgeModal.NlForge.is_entry_usable(item) and not item.get("is_default", false):
			player_blueprints.append(item.spec.duplicate(true))
	blueprints = default_blueprints + player_blueprints

func install_blueprint(index: int) -> void:
	if index >= 0 and index < blueprints.size():
		install_lab_spec(blueprints[index])

func _trial_slot() -> int:
	var current := board.grid.find(Circuit.CUSTOM)
	return current if current >= 1 else maxi(1, selected)

# 与真实替换共用事务，计算时扣掉旧芯片及其升级，不改变当前电路。
func projected_power(spec: Dictionary) -> int:
	var trial: Circuit = board.copy_board()
	trial.unlimited = true
	trial.drop_blueprint(_trial_slot(), spec)
	return trial.power()

func install_lab_spec(spec: Dictionary, live := false, enable_unlimited := false) -> bool:
	var slot := _trial_slot()
	var snap: Dictionary = board.snapshot()
	if enable_unlimited:
		board.unlimited = true
	var result: Dictionary = board.drop_blueprint(slot, spec)
	if not result.ok:
		board.unlimited = snap.unlimited
		tip = result.reason
		return false
	inside = false
	selected = slot
	stop_beam()
	if not live:
		undo_snapshot = snap
	plan = board.compile_plan()
	ammo = mini(ammo, plan.capacity)
	tip = "已装入「%s」 · Ctrl+Z 撤销" % spec.name
	return true

func forge_button_rect() -> Rect2:
	return Rect2(654, 78, 124, 30)

func lab_codex_button_rect() -> Rect2:
	return Rect2(552, 78, 96, 30)

func lab_target_count_rect() -> Rect2:
	return Rect2(58, 136, 68, 26)

func lab_inf_hp_rect() -> Rect2:
	return Rect2(132, 136, 74, 26)

func lab_move_rect() -> Rect2:
	return Rect2(212, 136, 68, 26)

func _over_target_controls(p: Vector2) -> bool:
	return lab_target_count_rect().has_point(p) or lab_inf_hp_rect().has_point(p) or lab_move_rect().has_point(p) or lab_skill_branch_rect().has_point(p)

func _input(event: InputEvent) -> void:
	if simulation or _range_blocked() or (editing and not is_forge_docked()):
		return
	if is_forge_docked() and _dock_input(event):
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var pos: Vector2 = get_canvas_transform().affine_inverse() * event.position
	if lab_target_count_rect().has_point(pos):
		cycle_target_count()
	elif lab_inf_hp_rect().has_point(pos):
		toggle_targets_infinite_hp()
	elif lab_move_rect().has_point(pos):
		toggle_targets_moving()
	elif lab_skill_branch_rect().has_point(pos):
		toggle_skill_branch()
	else:
		return
	blocked_click = true
	play_sfx("ui")
	get_viewport().set_input_as_handled()

func play_sfx(kind: String, pitch := 1.0, gap_ms := 40) -> void:
	if not simulation and is_instance_valid(sfx):
		sfx.play(kind, pitch, gap_ms)

# 先于 GUI 捕获靶区按下，拖动滑条经过靶区不会误射。长按由物理帧继续供弹。
func _dock_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and not _typing():
		match event.keycode:
			KEY_N: nl_modal.close_modal()
			KEY_1, KEY_2, KEY_3:
				select_character(event.keycode - KEY_1)
				nl_modal.refresh_supply()
			KEY_P:
				modify("power")
				nl_modal.refresh_supply()
			KEY_SPACE: _dash()
			KEY_R: start_reload()
			KEY_E: trigger_skill()
			_: return false
		return true
	if not event is InputEventMouseButton or not event.pressed or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return false
	var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
	if event.button_index == MOUSE_BUTTON_LEFT:
		blocked_click = true
		if forge_button_rect().has_point(point):
			nl_modal.close_modal()
			return true
		for idx in Roster.CHARACTERS.size():
			if pilot_button(idx).has_point(point):
				select_character(idx)
				nl_modal.refresh_supply()
				return true
	if not active_field().has_point(point):
		return false
	get_viewport().gui_release_focus()
	if _over_target_controls(point):
		return false
	if pilot.distance_to(point) > 1:
		aim = pilot.direction_to(point)
	if event.button_index == MOUSE_BUTTON_RIGHT:
		trigger_skill()
	else:
		blocked_click = false
		if plan.laser and board.can_fire() and cooldown <= 0 and reload_left <= 0:
			sustain_beam(0.0)
		else:
			fire()
	return true

func _dash() -> void:
	if dash_cd > 0.0 or dash_t > 0.0:
		return
	var mv := Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
	dash_dir = mv.normalized() if mv.length_squared() > 0.01 else aim.normalized()
	dash_t = 0.14
	dash_cd = 1.4
	dash_ghosts.append({"p": pilot, "life": 0.2, "max_life": 0.2})
	play_sfx("dash")

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(nl_modal) and nl_modal.is_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			nl_modal.handle_escape()
			get_viewport().set_input_as_handled()
		elif not _range_blocked() and _dock_input(event):
			get_viewport().set_input_as_handled()
		return
	if res_guide_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
			res_guide_page = 0 if event.keycode in [KEY_LEFT, KEY_A] else 1
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_H]:
			res_guide_open = false
			blocked_click = true
			if event.keycode == KEY_ESCAPE and get_viewport() != null:
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var mp_rg := get_global_mouse_position()
			var Pnl = preload("res://scripts/panel.gd")
			if Pnl.RES_CODEX_TAB_1.has_point(mp_rg) or (res_guide_page > 0 and Pnl.RES_CODEX_PREV.has_point(mp_rg)):
				res_guide_page = 0
				play_sfx("ui", 1.02, 40)
				return
			if Pnl.RES_CODEX_TAB_2.has_point(mp_rg) or (res_guide_page < 1 and Pnl.RES_CODEX_NEXT.has_point(mp_rg)):
				res_guide_page = 1
				play_sfx("ui", 1.08, 40)
				return
			if Pnl.RES_CODEX_CLOSE.has_point(mp_rg) or not Pnl.RES_CODEX_CARD.has_point(mp_rg):
				res_guide_open = false
				blocked_click = true
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: select_character(0)
			KEY_2: select_character(1)
			KEY_3: select_character(2)
			KEY_E: trigger_skill()
			KEY_H:
				res_guide_open = not res_guide_open
				blocked_click = true
				play_sfx("ui")
			KEY_N:
				if is_instance_valid(nl_modal):
					$CircuitPanel.cancel_drag()
					nl_modal.open_modal("lab")
			KEY_TAB:
				# v8.0：靶场不需要按 Tab 暂停，保留实时试射
				pass
			KEY_ESCAPE:
				if has_node("CircuitPanel") and $CircuitPanel.is_dragging():
					$CircuitPanel.cancel_drag()
					blocked_click = true
				elif inside:
					modify("back")
				else:
					return
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
				return
			KEY_X, KEY_U:
				var key_action := "remove" if event.keycode==KEY_X else "upgrade"
				shortcut(key_action,get_global_mouse_position())
			KEY_C: modify("core")
			KEY_F:
				if not editing:
					start_reload()
			KEY_Q: modify("back" if inside else "open")
			KEY_R:
				var hovered_r: String = $CircuitPanel.action_at(get_global_mouse_position())
				if editing or hovered_r.begins_with("slot:"):
					if hovered_r.begins_with("slot:") and not inside and hovered_r != "slot:0":
						selected = int(hovered_r.get_slice(":", 1))
					modify("rotate")
				else:
					start_reload()
			KEY_G: modify("predict")
			KEY_P: modify("power")
			KEY_DELETE, KEY_BACKSPACE: modify("remove")
			KEY_T: reset_lab()
			KEY_F3:
				show_telemetry = not show_telemetry
				if not simulation:
					profile_data = Profile.save_settings({"show_telemetry": show_telemetry}, profile_path)
			KEY_SPACE:
				if not editing:
					_dash()
			KEY_Z:
				if Input.is_key_pressed(KEY_CTRL):
					undo_last_build()
	if event is InputEventMouseMotion:
		$CircuitPanel.update_drag(get_canvas_transform().affine_inverse() * event.position)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				$CircuitPanel.end_pointer(get_canvas_transform().affine_inverse() * event.position)
				blocked_click = false
				return
			blocked_click = not active_field().has_point(get_canvas_transform().affine_inverse() * event.position)
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
			var mp_lab: Vector2 = get_canvas_transform().affine_inverse() * event.position
			if event.button_index == MOUSE_BUTTON_RIGHT and active_field().has_point(mp_lab):
				trigger_skill()
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				for pi in Roster.CHARACTERS.size():
					if pilot_button(pi).has_point(mp_lab):
						select_character(pi)
						blocked_click = true
						return
			if event.button_index == MOUSE_BUTTON_LEFT and lab_codex_button_rect().has_point(mp_lab):
				$CircuitPanel.cancel_drag()
				res_guide_open = true
				blocked_click = true
				play_sfx("ui")
				return
			if event.button_index == MOUSE_BUTTON_LEFT and is_instance_valid(nl_modal) and forge_button_rect().has_point(mp_lab):
				$CircuitPanel.cancel_drag()
				blocked_click = true
				nl_modal.open_modal("lab")
				return
			if event.button_index == MOUSE_BUTTON_LEFT and $CircuitPanel.begin_pointer(mp_lab):
				blocked_click = true
				return
			var action: String = $CircuitPanel.action_at(mp_lab)
			if action == "":
				return
			if event.button_index == MOUSE_BUTTON_RIGHT:
				if action.begins_with("slot:") and not inside and action!="slot:0":
					selected = int(action.get_slice(":",1))
					modify("rotate")
				elif action.begins_with("slot:") and inside:
					selected_gun = int(action.get_slice(":",1))
					modify("remove")
			elif event.button_index == MOUSE_BUTTON_MIDDLE:
				if action.begins_with("slot:"):
					var idx := int(action.get_slice(":",1))
					if inside:
						selected_gun = idx
					elif idx > 0:
						selected = idx
					modify("remove")
			else:
				if action.begins_with("part:") and not inside and Input.is_key_pressed(KEY_SHIFT):
					var next_empty: int = board.grid.find("", 1)
					if next_empty >= 1:
						selected = next_empty
				modify(action)

func shortcut(action: String, mouse: Vector2) -> void:
	var hovered: String = $CircuitPanel.action_at(mouse)
	if hovered.begins_with("slot:"):
		var index := int(hovered.get_slice(":",1))
		if inside:
			selected_gun = index
		elif index>0:
			selected = index
		else:
			return
	modify(action)

func switch_weapon(index: int) -> void:
	if index == 1:
		char_index = 1
		char_data = Roster.CHARACTERS[1]
	elif char_index == 1:
		char_index = 0
		char_data = Roster.CHARACTERS[0]
	_switch_model_internal(index)

func _switch_model_internal(index: int) -> void:
	if index==board.model:
		return
	if has_node("CircuitPanel"):
		$CircuitPanel.cancel_drag()
	undo_snapshot = {}
	stop_beam()
	stored[board.model] = {"board":board,"ammo":ammo,"fuel":fuel_used,
		"cool":cooldown,"reload":reload_left,"duration":reload_duration}
	if not stored.has(index):
		var other := Circuit.new(index)
		other.owned = board.owned
		other.unlocked_set = board.unlocked_set.duplicate()
		stored[index] = {"board":other,"ammo":other.compile_plan().capacity,"fuel":0.0,
			"cool":0.0,"reload":0.0,"duration":0.0}
	var state: Dictionary = stored[index]
	standby_world = plan.rule if plan.rule.get("scope","")=="world" else {}
	board = state.board
	plan = board.compile_plan()
	ammo = state.ammo
	cooldown = state.cool
	fuel_used = state.fuel
	reload_left = state.reload
	reload_duration = state.duration
	tip = "已切换至星弧 · %s模式（两套试射配置分别保留）。" % ("激光" if plan.laser else "实弹")
	shot_clock = -1
	status = "试射模式已切换"

func modify(action: String) -> void:
	if action.begins_with("weapon:"):
		var wi := int(action.get_slice(":", 1))
		if wi >= 2:
			select_character(wi)
		else:
			switch_weapon(wi)
		return
	if is_instance_valid($CircuitPanel):
		$CircuitPanel.cancel_drag()
	stop_beam()
	tip = ""
	board.reason = ""
	var slot := selected_gun if inside else selected
	if action.begins_with("core:"):
		board.core = int(action.get_slice(":",1))
	elif action.begins_with("slot:"):
		var i := int(action.get_slice(":",1))
		if inside:
			selected_gun = i
		elif i == 0:
			modify("open")
			return
		else:
			selected = i
	elif action.begins_with("gpart:"):
		var gpart := action.get_slice(":",1)
		var prev_rn: int = plan.get("resonances", []).size()
		var gres: Dictionary = board.smart_toggle_gun_part(gpart)
		if bool(gres.ok):
			if int(gres.slot) >= 0:
				selected_gun = int(gres.slot)
			var np: Dictionary = board.compile_plan()
			if String(gres.action) == "removed":
				tip = "已一键卸下枪械配件「%s」。" % gpart
			elif np.get("resonances", []).size() > prev_rn:
				var rn_d: Dictionary = np.resonances[-1]
				tip = "✦ 回路共振激活：【%s】（%s）！" % [String(rn_d.name), String(rn_d.short)]
				play_sfx("combo", 1.12, 60)
			elif String(gres.action) == "swapped":
				tip = "已自动替换为「%s」：%s" % [gpart, board.HELP[gpart]]
			else:
				tip = "已自动装入%s「%s」：%s" % [board.SECTIONS[selected_gun / 3], gpart, board.HELP[gpart]]
	elif action.begins_with("fpart:"):
		var fpart := action.get_slice(":",1)
		var prev_fn: int = plan.get("resonances", []).size()
		var placed: int = board.smart_append_flight_part(fpart, selected)
		if placed >= 1:
			var next_e: int = board.next_open_flight_slot(-1)
			selected = next_e if next_e >= 1 else placed
			var np_f: Dictionary = board.compile_plan()
			if np_f.get("resonances", []).size() > prev_fn:
				var rf_new: Dictionary = np_f.resonances[-1]
				tip = "✦ 回路共振激活：【%s】（%s）！" % [String(rf_new.name), String(rf_new.short)]
				play_sfx("combo", 1.12, 60)
			else:
				tip = "已将「%s」接入第 %d 格：%s" % [fpart, placed, board.HELP[fpart]]
	elif action.begins_with("part:"):
		var part := action.get_slice(":",1)
		var prev_res_n: int = plan.get("resonances", []).size()
		if board.equip(inside,slot,part):
			var new_p: Dictionary = board.compile_plan()
			if new_p.get("resonances", []).size() > prev_res_n:
				var r_new: Dictionary = new_p.resonances[-1]
				tip = "✦ 回路共振激活：【%s】（%s）！" % [String(r_new.name), String(r_new.short)]
				play_sfx("combo", 1.12, 60)
			else:
				tip = board.HELP[part]
	else:
		match action:
			"open", "tab:inner":
				inside = true
			"back", "tab:outer":
				inside = false
			"play", "pause":
				inside = false
				editing = false
			"roll":
				undo_snapshot = board.snapshot()
				board.random_build(inside)
			"predict":
				if not is_predict_unlocked():
					tip = "解锁满 14 枚模块后自动开启智能预测（或在主界面输入作弊码 chara 瞬间全解锁）！"
					return
				undo_snapshot = board.snapshot()
				var Roster = preload("res://scripts/roster.gd")
				var bp_specs := []
				for bp in Roster.CUSTOM_BLUEPRINTS:
					bp_specs.append(bp.spec)
				var goal_id := current_predict_goal()
				var res: Dictionary = board.predict_best(bp_specs, goal_id)
				predict_goal_idx = (predict_goal_idx + 1) % Circuit.PREDICT_GOALS.size()
				var extra_c := (" · 含试制「%s」" % res.custom) if res.custom != "" else ""
				tip = "AI 智能预测【%s】%s · 评分 %.1f · %d/%dW · 按 G 切换目标" % [res.goal_label, extra_c, res.score, res.power, res.limit]
			"core":
				board.core = (board.core+1)%board.CORE_NAMES.size()
				tip = board.CORE_DESCS[board.core]
			"upgrade":
				if board.upgrade(inside,slot):
					tip = "已升级为 Ⅱ 级。" if board.upgraded(inside,slot) else "已还原为 Ⅰ 级。"
			"power":
				board.unlimited = not board.unlimited
				tip = "电力不限，仍须使用已获得的组件。" if board.unlimited else "已恢复两层共用供电上限。" 
			"clear":
				undo_snapshot = board.snapshot()
				board.clear_layer(inside)
				if not inside:
					selected = 1
				tip = "已清空当前层，按 Ctrl+Z 可撤销。"
			"rotate":
				if not inside:
					board.rotate_slot(selected)
			"remove": board.equip(inside,slot,"")
	plan = board.compile_plan()
	ammo = mini(ammo,plan.capacity)
	shot_clock = -1
	if board.reason != "":
		tip = board.reason

func refresh_profile_cache() -> Dictionary:
	var pdata := Profile.load_profile(profile_path)
	var unlocked: Array = pdata.get("unlocked_modules", Circuit.all_modules())
	_predict_unlocked_cache = Profile.is_predict_unlocked(pdata)
	_unlocked_count_cache = unlocked.size()
	board.set_unlocked_list(unlocked)
	for saved in stored.values():
		saved.board.set_unlocked_list(unlocked)
	return pdata

func is_predict_unlocked() -> bool:
	if simulation or DisplayServer.get_name() == "headless":
		return true
	return _predict_unlocked_cache

func unlocked_module_count() -> int:
	if simulation or DisplayServer.get_name() == "headless":
		return Circuit.all_modules().size()
	return _unlocked_count_cache

func undo_last_build() -> void:
	if undo_snapshot.is_empty():
		tip = "没有可撤销的改装快照。"
		return
	if undo_snapshot.get("model", board.model) != board.model:
		undo_snapshot = {}
		tip = "不可跨模式撤销改装。"
		return
	stop_beam()
	board.restore(undo_snapshot)
	undo_snapshot = {}
	plan = board.compile_plan()
	ammo = mini(ammo, plan.capacity)
	tip = "已按事务快照回滚至上一次配装。"

func set_target_count(count: int) -> void:
	if count not in TARGET_COUNTS:
		return
	target_count = count
	_layout_targets()
	_reset_targets()
	if is_instance_valid(_static_bg):
		_static_bg.queue_redraw()

func cycle_target_count() -> void:
	set_target_count(TARGET_COUNTS[(TARGET_COUNTS.find(target_count) + 1) % TARGET_COUNTS.size()])

func set_targets_infinite_hp(enabled: bool) -> void:
	targets_infinite_hp = enabled
	if enabled:
		hp.fill(MAX_HP)
		reboot.fill(0.0)

func toggle_targets_infinite_hp() -> void:
	set_targets_infinite_hp(not targets_infinite_hp)

func set_targets_moving(enabled: bool) -> void:
	targets_moving = enabled
	patrol_targets()
	if is_instance_valid(_static_bg):
		_static_bg.queue_redraw()

func toggle_targets_moving() -> void:
	set_targets_moving(not targets_moving)

# 换靶时旧弹的 seen / source、激光缓存和靶机状态都指向旧索引。
func _reset_targets() -> void:
	targets = target_bases.duplicate()
	target_shields.clear()
	target_effects.clear()
	target_hits.clear()
	for _i in targets.size():
		target_hits.append([])
	target_dps.resize(targets.size())
	target_dps.fill(0.0)
	hp.resize(targets.size())
	hp.fill(MAX_HP)
	for timers in [flash, reboot, proc_wait]:
		timers.resize(targets.size())
		timers.fill(0.0)
	lab_hits.clear()
	lab_dps = 0.0
	shots.clear()
	pending_burns.clear()
	events.reset()
	stop_beam()
	beam.reset()
	beam_nova_wait = 0.0
	fade_paths.clear()
	fade_t = 0.0
	siphon_oc_cd = 0.0

func reset_lab() -> void:
	_reset_targets()
	elapsed = 0.0
	shot_clock = -1
	fusions = 0
	condensed_splits = 0
	hits = 0
	destroyed = 0
	drop_timer = 0
	fuel_used = 0
	bursts.clear()
	reload_left = 0
	ammo = plan.capacity
	sparks.clear()
	ripples.clear()
	popups.clear()
	pilot = Vector2(199, active_field().get_center().y)
	cooldown = 0.0
	overdrive_t = 0.0
	skill_energy = SKILL_ENERGY_MAX
	pylons.clear()
	pylon_beams.clear()
	slash_trails.clear()
	skill_domes.clear()
	skill_vortexes.clear()
	vortex_rebound_cd = 0.0
	status = "实验区已重置"

func _patrol_radius(j: int) -> float:
	return (14.0 if j == 0 else 46.0) * active_field().size.y / FIELD.size.y

func _target_position(p: Vector2) -> Vector2:
	var field := active_field()
	return p.clamp(field.position + Vector2(24, 30), field.end - Vector2(24, 30))

func apply_target_knockback(j: int, dir: Vector2, dist: float, duration := 0.28, col := Display.CYAN) -> void:
	if j < 0 or j >= targets.size() or dist <= 0.5:
		return
	var st := _target_state(j)
	var d := dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
	var dur := maxf(0.08, duration)
	var origin: Vector2 = targets[j]
	var jolt := dist * 0.12
	var cur_off: Vector2 = st.get("knock_off", Vector2.ZERO)
	var target_after := _target_position(origin + d * jolt)
	st["knock_off"] = cur_off + (target_after - origin)
	targets[j] = target_after
	var rem_dist := maxf(0.0, dist - jolt)
	st["knock_v"] = d * (rem_dist * 2.0 / dur)
	st["knock_t"] = dur
	st["knock_max_t"] = dur
	st["knock_hold_t"] = 0.80
	st["knock_col"] = col
	st["knock_trail"] = [origin]

func advance_target_knockbacks(dt: float) -> void:
	for j in targets.size():
		if not target_effects.has(j):
			continue
		var st: Dictionary = target_effects[j]
		var kt: float = float(st.get("knock_t", 0.0))
		if kt > 0.0:
			var kmax: float = maxf(0.01, float(st.get("knock_max_t", 0.28)))
			var step_dt: float = minf(dt, kt)
			var frac: float = maxf(0.0, (kt - 0.5 * step_dt) / kmax)
			var kv: Vector2 = st.get("knock_v", Vector2.ZERO)
			var move_vec: Vector2 = kv * frac * step_dt
			var prev_p: Vector2 = targets[j]
			var next_p: Vector2 = _target_position(prev_p + move_vec)
			var delta_p: Vector2 = next_p - prev_p
			st["knock_off"] = Vector2(st.get("knock_off", Vector2.ZERO)) + delta_p
			targets[j] = next_p
			var trail: Array = st.get("knock_trail", [])
			if trail.is_empty() or Vector2(trail[-1]).distance_squared_to(prev_p) >= 36.0:
				trail.append(prev_p)
				if trail.size() > 5:
					trail.pop_front()
				st["knock_trail"] = trail
			kt = maxf(0.0, kt - dt)
			if move_vec.length() > 2.5 and delta_p.length() < move_vec.length() * 0.35:
				kt = 0.0
				if not simulation and sparks.size() < budget.effective_max_sparks():
					for _si in 3:
						sparks.append({"p": next_p, "v": Vector2.RIGHT.rotated(randf() * TAU) * randf_range(60.0, 180.0), "life": randf_range(0.12, 0.22)})
			st["knock_t"] = kt
			if kt <= 0.0:
				st["knock_v"] = Vector2.ZERO
				st["knock_trail"] = []
		elif float(st.get("knock_hold_t", 0.0)) > 0.0:
			st["knock_hold_t"] = maxf(0.0, float(st.get("knock_hold_t", 0.0)) - dt)
		else:
			var koff: Vector2 = st.get("knock_off", Vector2.ZERO)
			if koff.length_squared() > 0.25:
				st["knock_off"] = koff.move_toward(Vector2.ZERO, maxf(95.0, koff.length() * 3.8) * dt)
			elif koff != Vector2.ZERO:
				st["knock_off"] = Vector2.ZERO

func patrol_targets() -> void:
	for j in targets.size():
		if hp[j]>0:
			var state: Dictionary = target_effects.get(j, {})
			var extra_off: Vector2 = Vector2(state.get("offset", Vector2.ZERO)) + Vector2(state.get("knock_off", Vector2.ZERO))
			if not targets_moving:
				targets[j] = _target_position(target_bases[j] + extra_off)
				continue
			var radius := _patrol_radius(j)
			var phase_time := elapsed - float(state.get("lag", 0.0))
			if state.get("ailments", {}).has("confuse"):
				phase_time += sin(elapsed * 8.0) * 0.7
			targets[j] = _target_position(target_bases[j] + Vector2(0,sin(phase_time*1.3+j*PI)*radius) + extra_off)

func _rolling_dps(history: Array) -> float:
	var total := 0.0
	for i in range(history.size() - 1, -1, -1):
		if elapsed - float(history[i].t) > DPS_WINDOW:
			history.remove_at(i)
		else:
			total += float(history[i].d)
	return total / DPS_WINDOW

func _physics_process(dt: float) -> void:
	if blocked_click and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		blocked_click = false
	if _range_blocked():
		return
	var sim_t0 := Time.get_ticks_usec()
	beam.max_paths = budget.effective_max_paths()
	elapsed += dt
	skill_energy = minf(SKILL_ENERGY_MAX, skill_energy + 1.45 * dt)
	skill_ready_flash = maxf(0.0, skill_ready_flash - dt)
	overdrive_t = maxf(0.0, overdrive_t - dt)
	vortex_rebound_cd = maxf(0.0, vortex_rebound_cd - dt)
	siphon_oc_cd = maxf(0.0, siphon_oc_cd - dt)
	for i in range(pylon_beams.size() - 1, -1, -1):
		pylon_beams[i].life = float(pylon_beams[i].life) - dt
		if float(pylon_beams[i].life) <= 0.0:
			pylon_beams.remove_at(i)
	for i in range(slash_trails.size() - 1, -1, -1):
		slash_trails[i].life = float(slash_trails[i].life) - dt
		if float(slash_trails[i].life) <= 0.0:
			slash_trails.remove_at(i)
	for i in range(skill_domes.size() - 1, -1, -1):
		var dm: Dictionary = skill_domes[i]
		dm.life = float(dm.life) - dt
		if float(dm.life) <= 0.0:
			skill_domes.remove_at(i)
			continue
		var dp: Vector2 = dm.p
		var dr: float = float(dm.radius)
		dm.pulse_cd = float(dm.pulse_cd) - dt
		var do_pulse := float(dm.pulse_cd) <= 0.0
		if do_pulse:
			dm.pulse_cd = 0.46 if bool(dm.overcharged) else 0.60
			if not simulation and ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": dp, "life": 0.28, "max_life": 0.28, "radius": dr, "color": Display.CYAN})
		for j in targets.size():
			if hp[j] > 0.0 and dp.distance_to(targets[j]) <= dr + 24.0:
				var st := _target_state(j)
				st.slow_t = maxf(float(st.get("slow_t", 0.0)), 0.35)
				st.slow_mult = minf(float(st.get("slow_mult", 1.0)), 0.58)
				events.inflict(self, st, {"kind": "vuln", "strength": 0.22, "seconds": 0.8})
				if do_pulse:
					apply_damage(j, float(dm.dmg), true)
	for i in range(skill_vortexes.size() - 1, -1, -1):
		var vx: Dictionary = skill_vortexes[i]
		vx.life = float(vx.life) - dt
		vx.angle = float(vx.angle) + dt * (11.5 if bool(vx.overcharged) else 9.5)
		if float(vx.life) <= 0.0:
			skill_vortexes.remove_at(i)
			continue
		vx.tick_cd = float(vx.tick_cd) - dt
		if float(vx.tick_cd) <= 0.0:
			vx.tick_cd = 0.22
			for j in targets.size():
				if hp[j] > 0.0 and pilot.distance_to(targets[j]) <= float(vx.radius) + 24.0:
					apply_damage(j, float(vx.dmg), true)
	for i in range(pylons.size() - 1, -1, -1):
		var py: Dictionary = pylons[i]
		py.life = float(py.life) - dt
		if float(py.life) <= 0.0:
			pylons.remove_at(i)
			continue
		var py_p: Vector2 = py.p
		var py_oc: bool = bool(py.get("overcharged", false))
		var b_rad := float(py.get("buff_radius", 46.0))
		for b in shots:
			if not b.get("pylon_buffed", false) and not b.get("burn_zone", false) and Vector2(b.p).distance_to(py_p) <= b_rad:
				b["pylon_buffed"] = true
				b.damage = float(b.damage) * (1.28 if py_oc else 1.20)
				b.effect = 0.22
		py.fire_cd = float(py.fire_cd) - dt
		if float(py.fire_cd) <= 0.0:
			var fired_n := 0
			var max_t := 2 if py_oc else 1
			var used_t := []
			for _k in max_t:
				var best_j := -1
				var best_d := float(py.get("range", 380.0))
				for j in targets.size():
					if hp[j] > 0.0 and j not in used_t:
						var dj := py_p.distance_to(targets[j])
						if dj <= best_d:
							best_d = dj
							best_j = j
				if best_j < 0:
					break
				used_t.append(best_j)
				pylon_beams.append({"a": py_p, "b": targets[best_j], "life": 0.16, "max_life": 0.16, "overcharged": py_oc})
				apply_damage(best_j, float(py.get("dmg", 10.0)))
				fired_n += 1
			if fired_n > 0:
				py.fire_cd = 0.56 if py_oc else 0.66
				play_sfx("laser_hit_full", 1.16, 160)
	if shot_clock >= 0:
		shot_clock += dt
	drop_timer = maxf(0,drop_timer-dt)
	advance_target_knockbacks(dt)
	patrol_targets()
	collect_drops(dt)
	var move := Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
	var typing := _typing()
	if typing:
		move = Vector2.ZERO
	dash_cd = maxf(0.0, dash_cd - dt)
	for gi in range(dash_ghosts.size() - 1, -1, -1):
		dash_ghosts[gi].life = float(dash_ghosts[gi].life) - dt
		if float(dash_ghosts[gi].life) <= 0.0:
			dash_ghosts.remove_at(gi)
	var step_v := dash_dir * (dt * 760.0) if dash_t > 0.0 else move.normalized() * dt * 260.0
	pilot_moving = dash_t > 0.0 or move.length_squared() > 0.01
	if dash_t > 0.0:
		dash_t = maxf(0.0, dash_t - dt)
		dash_ghosts.append({"p": pilot, "angle": aim.angle(), "life": 0.18, "max_life": 0.18})
	var next := (pilot + step_v).clamp(active_field().position+Vector2.ONE*20, active_field().end-Vector2.ONE*20)
	for pos in targets:
		if next.distance_to(pos) < 43:
			next = pos + pos.direction_to(next)*43
	pilot = next.clamp(active_field().position + Vector2.ONE * 20, active_field().end - Vector2.ONE * 20)
	for i in targets.size():
		flash[i] = maxf(0.0, flash[i]-dt)
		if reboot[i] > 0:
			reboot[i] -= dt
			if reboot[i] <= 0:
				hp[i] = MAX_HP
				target_effects.erase(i)
	advance_weapon(dt)
	var mouse := get_global_mouse_position()
	var aiming := active_field().has_point(mouse) and not _over_target_controls(mouse) and pilot.distance_to(mouse)>1
	if aiming:
		aim = pilot.direction_to(mouse)
	var trigger := aiming and not typing and board.can_fire() and not blocked_click and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if plan.laser:
		if trigger and cooldown<=0 and reload_left<=0:
			sustain_beam(dt)
		else:
			stop_beam()
	elif trigger:
		fire()
	advance_shots(dt)
	lab_dps = _rolling_dps(lab_hits)
	for j in targets.size():
		target_dps[j] = _rolling_dps(target_hits[j])
	for i in range(sparks.size()-1,-1,-1):
		var s := sparks[i]
		s.p += s.v * dt
		s.life -= dt
		if s.life <= 0:
			sparks.remove_at(i)
	for i in range(ripples.size()-1,-1,-1):
		ripples[i].life -= dt
		if ripples[i].life <= 0:
			ripples.remove_at(i)
	for i in range(popups.size()-1,-1,-1):
		popups[i].p.y -= 28.0 * dt
		popups[i].life -= dt
		if popups[i].life <= 0:
			popups.remove_at(i)
	if not simulation:
		var sim_ms := (Time.get_ticks_usec() - sim_t0) / 1000.0
		budget.record_frame(sim_ms, shots.size(), beam.branches if beam_time > 0.0 else 0, beam.condensed_splits + condensed_splits)

func start_reload() -> void:
	if (ammo < plan.capacity or fuel_used>0) and reload_left<=0:
		stop_beam()
		reload_duration = float(plan.reload) * float(resonance_mods().reload)
		reload_left = reload_duration
		play_sfx("reload", 1.0, 90)

func advance_weapon(dt: float) -> void:
	cooldown = maxf(0.0,cooldown-dt)
	if reload_left>0:
		reload_left = maxf(0.0,reload_left-dt)
		if reload_left<0.00001:
			reload_left = 0
			ammo = plan.capacity
			fuel_used = 0
	for j in proc_wait.size():
		proc_wait[j] = maxf(0,proc_wait[j]-dt)
	beam_orbit_wait = maxf(0.0,beam_orbit_wait-dt)
	beam_nova_wait = maxf(0.0, beam_nova_wait - dt)
	if fade_t > 0.0:
		fade_t = maxf(0.0, fade_t - dt)
		if fade_t <= 0.0:
			fade_paths.clear()
	for i in range(bursts.size()-1,-1,-1):
		bursts[i].time -= dt
		if bursts[i].time<=0:
			bursts.remove_at(i)

func fire() -> void:
	if plan.laser or not board.can_fire() or cooldown>0 or reload_left>0:
		return
	if ammo<plan.cost:
		start_reload()
		return
	var eff_mult := burn_zone_live_mult()
	var damage: float = float(plan.damage) * eff_mult
	if plan.first and ammo==plan.capacity:
		damage *= 1.25
	if plan.last and ammo<2*plan.cost:
		damage *= 1.30
	var fire_spec: Dictionary = plan.duplicate()
	fire_spec["origin_mult"] = eff_mult
	var spawned := 0
	for ray in plan.rays:
		var origin: Vector2 = pilot + aim*26 + aim.orthogonal()*ray.y
		var direction := aim.rotated(ray.x)
		if plan.tone=="dual":
			var next_pair: int = pair_id + 1
			var pair_spawned := false
			var spread := 13.0 if plan.get("focused", false) else 26.0
			for side in [-1,1]:
				var spec: Dictionary = fire_spec.duplicate()
				spec.tone = "red" if side<0 else "blue"
				spec.pair = next_pair
				var muzzle: Vector2 = origin+direction.orthogonal()*side*spread
				if active_field().has_point(muzzle):
					var v: Vector2 = (direction*104-direction.orthogonal()*side*26).normalized()
					if launch(muzzle,v*plan.speed,spec,damage,-1,true,spawned):
						spawned += 1
						pair_spawned = true
			if pair_spawned:
				pair_id = next_pair
		elif active_field().has_point(origin):
			if launch(origin,direction*plan.speed,fire_spec,damage,-1,true,spawned):
				spawned += 1
	if spawned <= 0:
		cooldown = 0.06
		var shot_cap: int = CAP if simulation else budget.effective_max_shots()
		status = "弹幕已达上限" if shots.size() >= shot_cap else "枪口受阻"
		return
	ammo -= plan.cost
	fuel_used = 0
	if ammo<plan.cost:
		start_reload()
	cooldown = float(plan.interval) / (1.22 if overdrive_t > 0.0 else 1.0)
	shot_clock = 0.0
	status = "出膛 × %d" % spawned
	if not simulation:
		play_sfx("shoot_heavy" if board.model == 0 else "shoot", randf_range(0.95, 1.08), 45)

func stop_beam() -> void:
	if is_instance_valid(sfx) and sfx.has_method("stop_beam_hum"):
		sfx.stop_beam_hum()
	if beam_time>0:
		if not simulation and not beam.paths.is_empty():
			fade_paths = beam.paths.duplicate(true)
			fade_width = beam_width
			fade_t = 0.16
		status = "激光已收束"
		beam.reset()
		beam_time = 0
		beam_ratio = 0
		beam_width = 0
		beam_power = 0
		beam_orbit_wait = 0
		beam_fused_logged = false

# 战役与靶场共用同一轮星环落点。保留一个完整末端，再让途经目标优先占用余下名额。
# 同一目标被多束穿过，或接触点也是该束末端时，都只点燃一次。
static func beam_orbit_points(trace, prop_count := 0) -> Array:
	var last_contact: Dictionary = {}
	for hit in trace.contacts:
		if int(hit.target) >= prop_count:
			last_contact[hit.branch_id] = hit
	var seen: Dictionary = {}
	var ends: Array = []
	for tip in trace.tips:
		if not tip.complete:
			continue
		# 只有该分支的最后一次接触可能与末端重合。
		var last: Dictionary = last_contact.get(tip.branch_id, {})
		if not last.is_empty() and Vector2(tip.p).is_equal_approx(last.point):
			if seen.has(last.target):
				continue
			seen[last.target] = true
		ends.append(tip)
	var points: Array = []
	if not ends.is_empty():
		points.append(ends[0])
	for hit in trace.contacts:
		if points.size() == 3:
			break
		if int(hit.target) < prop_count or seen.has(hit.target):
			continue
		seen[hit.target] = true
		points.append({"p": hit.point, "scale": hit.scale})
	var extra_ends := mini(ends.size() - 1, 3 - points.size())
	for i in maxi(0, extra_ends):
		points.append(ends[i + 1])
	return points

func sustain_beam(dt: float) -> void:
	if not plan.laser or not board.can_fire() or reload_left>0 or ammo<=0:
		stop_beam()
		return
	var rate: float = float(maxi(1,plan.cost))
	var used := minf(dt,(ammo*Circuit.SECONDS_PER_ROUND-fuel_used)/rate)
	beam_time += used
	var rmod := resonance_mods()
	var eff_charge: float = maxf(0.2, float(plan.charge) * float(rmod.charge) / (1.22 if overdrive_t > 0.0 else 1.0))
	# 蓄能平滑拉升束宽与伤害倍率；光头沿各段实际速度实时推进，遇分裂支路以 1.3× 速射。
	beam_ratio = minf(1.0,(beam_time+0.0000001)/eff_charge)
	beam_width = lerpf(1.5,10.0,beam_ratio)
	beam_power = lerpf(0.25,1.0,beam_ratio)
	beam.trace(plan,pilot,aim,beam_time,targets,hp,active_field(),false,used,[],[],0,target_shields)
	# 只在光头首次到达反射点时触发，持续照射不会逐帧重复回弹。
	if rmod.vortex_rebound:
		for reflection in beam.reflections:
			if float(reflection.time) > beam_time - used:
				_trigger_vortex_rebound(reflection.p)
	play_sfx("laser_tick", lerpf(0.85, 1.25, beam_ratio), 125)
	if not beam.fused_events.is_empty() and not beam_fused_logged:
		beam_fused_logged = true
		fusions += beam.fused_events.size()
		var any_super := false
		for fev in beam.fused_events:
			if bool(fev.get("super_fused", false)):
				any_super = true
				break
		play_sfx("fusion", 1.18 if any_super else 1.0, 120)
	var eff_mult := float(rmod.dmg) * (1.15 if overdrive_t > 0.0 else 1.0)
	var dps: float = Circuit.beam_dps(plan, beam_ratio) * eff_mult
	if plan.first and ammo==plan.capacity:
		dps *= 1.25
	if plan.last and ammo==1:
		dps *= 1.30
	for contact in beam.contacts:
		var j: int = contact.target
		if hp[j]<=0:
			continue
		var amount: float = dps*contact.scale*beam_power*used
		var shielded := float(target_shields.get(j, {}).get("shield_hp", 0.0)) > 0.0
		amount = _shield_hit(j, contact.point, amount, plan, contact.get("flanked_shield", false))
		apply_damage(j, amount)
		_inflict(j, plan)
		_apply_elemental_modules(j, contact.point, plan, amount, shielded)
		if beam_ratio>=1.0 and proc_wait[j]<=0.000001:
			proc_wait[j] = 0.45
			hits += 1
			on_hit(j, contact.dir, dps * contact.scale * 0.45, plan.armed, plan.blast, true,
				plan.armed_level, plan.seek, plan.chain_lightning, plan.stack_counts)
	beam_nova_wait = Circuit.beam_nova(launch, beam.tips, plan, dps * beam_power, beam_nova_wait, beam.contacts, active_field())
	events.beam_events(self, beam, plan, dps * 0.45 * beam_power)
	var op: Dictionary = plan.orbit
	if plan.laser and not op.is_empty() and beam_orbit_wait <= 0.000001:
		var points := beam_orbit_points(beam)
		if not points.is_empty():
			beam_orbit_wait = maxf(float(op.seconds) * 1.4, 1.2)
			for point in points:
				spawn_orbit_ring(point.p, dps * 0.72 * point.scale * beam_power * op.ratio, op, eff_mult)
	if not beam.fused_events.is_empty():
		var is_bank := false
		for fev in beam.fused_events:
			if bool(fev.get("super_fused", false)):
				is_bank = true
				break
		status = ("反弹超强紫光 (+35%%) · 蓄能 %d%%" if is_bank else "收束紫光融合 · 蓄能 %d%% · 输出 %d%%") % ([roundi(beam_ratio*100)] if is_bank else [roundi(beam_ratio*100),roundi(beam_power*100)])
	elif plan.tone == "dual" and not plan.get("focused", false):
		status = "平行红蓝双光（弹墙/镜合超强紫光，或装「收束」直融） · %d%%" % roundi(beam_ratio*100)
	else:
		status = "蓄能 %d%%    输出 %d%%" % [roundi(beam_ratio*100),roundi(beam_power*100)]
	fuel_used += used*rate
	while fuel_used>=Circuit.SECONDS_PER_ROUND-0.000001 and ammo>0:
		fuel_used = maxf(0,fuel_used-Circuit.SECONDS_PER_ROUND)
		ammo -= 1
	if ammo==0:
		start_reload()

# 每发弹共用不可变的步骤快照，各自推进进度。分裂弹只继承剩余步骤。
func launch(origin: Vector2, velocity: Vector2, spec: Dictionary, damage:=15.0, source:=-1, priority_evict:=false, keep_tail:=0) -> bool:
	var shot_cap: int = CAP if simulation else budget.effective_max_shots()
	if shots.size() >= shot_cap:
		if not priority_evict or not Circuit.make_room_for_primary_shot(shots, shot_cap, keep_tail):
			return false
	var sk_lv: int = int(spec.get("seek", 0))
	var shot_d := {"p":origin,"v":velocity,"steps":spec.get("steps",[]),"index":0,
		"tone":spec.get("tone",""),"pair":spec.get("pair",0),"rule":spec.get("rule",{}),
		"gun_id":spec.get("model",-1),"module_id":spec.get("module_id",""),"bounces":0,
		"base_range":spec.get("reach",spec.get("distance",400.0)),"hit_wait":{},
		"star":spec.get("star",false),"orbit":spec.get("orbit",{}),"shard":spec.get("shard",false),
		"pure_skill":bool(spec.get("pure_skill", false)),
		"nova":spec.get("nova",{}), "nova_child":spec.get("nova_child",false),
		"ricochet":int(spec.get("ricochet",0)), "armor_pierce":int(spec.get("armor_pierce",0)),
		"delay":Circuit.INTERVAL,"damage":damage,"source":source,"damage_src":spec.get("damage_src", "proj"),"armed":spec.get("armed",false),"blast":spec.get("blast",0),"seek":sk_lv,
		"armed_level": int(spec.get("armed_level", 1 if bool(spec.get("armed", false)) else 0)),
		"slow_level": int(spec.get("slow_level", 0)), "turn_level": int(spec.get("turn_level", 0)),
		"turn_boosted": int(spec.get("turn_boosted", 0)), "flanked_shield": false,
		"stack_counts": spec.get("stack_counts", {}), "seek_damage_level": sk_lv,
		"boomerang_done": false, "turned": false, "flight_time": 0.0,
		"chain_lightning": int(spec.get("chain_lightning", 0)),
		"frost_level": int(spec.get("frost_level", 0)), "frost_boosted": int(spec.get("frost_boosted", 0)),
		"burn_level": int(spec.get("burn_level", 0)), "burn_boosted": int(spec.get("burn_boosted", 0)),
		"leech_level": int(spec.get("leech_level", 0)),
		"gravity_level": int(spec.get("gravity_level", 0)), "gravity_boosted": int(spec.get("gravity_boosted", 0)),
		"origin_mult": float(spec.get("origin_mult", 1.0)),
		"life":spec.get("life",Circuit.LIFETIME),"remaining":spec.get("distance",Circuit.SPEED*Circuit.LIFETIME),
		"homing_active": false, "homing_target_pos": Vector2.ZERO, "homing_strength": 0.0,
		"trail":[],"effect":0.0,"pierce":spec.get("pierce",0),"seen":[],"tracking":sk_lv >= 2,"split_depth":0}
	Circuit.init_shot_traits(shot_d, spec)
	if source != -1:
		shot_d.seen.append(source)
	shots.append(shot_d)
	return true

func split_shot(b: Dictionary, angles: Array=[0.0,-0.25,0.25]) -> void:
	# 性能与玩法双控：超过 2 层分裂深度或同屏子弹预算时，触发「过载合束」——
	# 不再生成卡顿的超额细弹，而是将截断支路的伤害能量浓缩叠加回现存弹丸！
	var shot_cap: int = CAP if simulation else budget.effective_max_shots()
	var skipped: int = Circuit.split_shot_into(shots, b, angles, shot_cap, MAX_SPLIT_DEPTH)
	if skipped > 0:
		condensed_splits += skipped

func process_chip(b: Dictionary) -> void:
	var chip: Variant = b.steps[b.index]
	b.index += 1
	b.delay += Circuit.INTERVAL
	b.effect = 0.16
	if chip is Dictionary and chip.op == "seek":
		chip = "索敌Ⅱ"
	if chip is Dictionary:
		match chip.op:
			"turn": b.v = b.v.rotated(deg_to_rad(chip.degrees))
			"speed": b.v = b.v.normalized()*Circuit.speed_after(b.v.length(),chip)
			"split":
				b.damage *= chip.ratio
				split_shot(b,Circuit.Pattern.offsets(int(chip.count),chip.angle))
		return
	match chip:
		"加速", "加速Ⅱ", "减速", "重弹":
			b.v = b.v.normalized()*Circuit.speed_after(b.v.length(),chip)
			if chip=="重弹":
				b.heavy = true
				b.damage += 3.0 * float(plan.get("ray_scale", 1.0))
				b.remaining -= Circuit.HEAVY_PENALTY
		"分裂","分裂Ⅱ":
			b.damage *= (7.0 if chip=="分裂Ⅱ" else 6.0)/15.0
			split_shot(b)
		"索敌", "索敌Ⅱ":
			b.seek = maxi(int(b.get("seek", 0)), 2 if chip == "索敌Ⅱ" else 1)
			if chip == "索敌Ⅱ":
				b.tracking = true
			steer_toward_target(b, 0.06)

func _homing_target(b: Dictionary, max_range: float) -> Dictionary:
	var origin: Vector2 = b.p
	var limit_sq: float = max_range * max_range
	var best_idx: int = -1
	var best_sq: float = INF
	for j in targets.size():
		if hp[j] <= 0 or j in b.seen:
			continue
		var dist_sq: float = origin.distance_squared_to(targets[j])
		if dist_sq <= limit_sq and dist_sq < best_sq:
			best_idx = j
			best_sq = dist_sq
	if best_idx < 0:
		return Circuit.NO_HOMING_TARGET
	return Circuit.homing_hit(origin, targets[best_idx])

func has_live_homing_target(b: Dictionary) -> bool:
	# 仅用于查询场上是否存在有效目标。
	return _homing_target(b, INF).found

func retarget(b: Dictionary) -> void:
	var level: int = Circuit.shot_seek_level(b)
	var hit: Dictionary = _homing_target(b, Circuit.seek_range(level))
	Circuit.steer_shot(b, hit, level, 0.0, true)

func steer_toward_target(b: Dictionary, dt: float) -> void:
	var sk_lv: int = Circuit.shot_seek_level(b)
	if sk_lv <= 0:
		return
	var hit: Dictionary = _homing_target(b, Circuit.seek_range(sk_lv))
	Circuit.steer_shot(b, hit, sk_lv, dt)

func apply_damage(j: int, damage: float, is_burst := false) -> void:
	if hp[j]<=0:
		return
	if not is_burst:
		damage *= Circuit.incoming_mult(target_effects.get(j, {}))
	hp[j] = MAX_HP if targets_infinite_hp else maxf(0.0, hp[j] - damage)
	if damage > 0.0 and (not simulation or targets_infinite_hp):
		var hit := {"t": elapsed, "d": damage}
		lab_hits.append(hit)
		target_hits[j].append(hit)
	flash[j] = 0.07
	if hp[j]<=0.00001:
		hp[j] = 0
		defeat(j)

func _apply_elemental_modules(j: int, hit_pt: Vector2, spec: Dictionary, base_hit := 0.0, shielded := false) -> void:
	if spec.is_empty():
		return
	# 无元素、无相关羁绊时不创建状态，避免空状态迫使每帧遍历所有靶机。
	var has_elements := int(spec.get("frost_level", 0)) > 0 or int(spec.get("burn_level", 0)) > 0 or int(spec.get("gravity_level", 0)) > 0
	var rmod := resonance_mods()
	if not has_elements and not (rmod.thermal_shock or rmod.siphon_overcharge or rmod.scorch_earth):
		return
	var st := _target_state(j)
	if has_elements:
		var g_anchor: Vector2 = targets[j]
		if int(spec.get("gravity_level", 0)) > 0:
			var sum_p := g_anchor * 2.0
			var w_sum := 2.0
			for oi in targets.size():
				if oi != j and hp[oi] > 0.0:
					var d_o := g_anchor.distance_to(targets[oi])
					if d_o <= 115.0:
						var w := 1.0 - d_o / 135.0
						sum_p += targets[oi] * w
						w_sum += w
			g_anchor = sum_p / w_sum
		events.apply_elements(self, st, hit_pt, spec, g_anchor)
	var burst := events.thermal_shock(self, st, targets[j], base_hit, rmod, st, "shock_wait") if rmod.thermal_shock else 0.0
	if burst > 0.0:
		apply_damage(j, burst, true)
		if popups.size() < MAX_POPUPS:
			popups.append({"p": targets[j] + Vector2(0, -28), "text": "❄🔥 热震!", "life": 0.55, "max_life": 0.55, "color": GOLD})
	if rmod.siphon_overcharge and siphon_oc_cd <= 0.0 and (shielded or int(spec.get("armor_pierce", 0)) > 0 or int(spec.get("pierce", 0)) > 0):
		siphon_oc_cd = 0.60
		skill_energy += 0.45 if rmod.overclock_eternity else 0.25
	if rmod.scorch_earth and (spec.get("heavy", false) or int(spec.get("blast", 0)) > 0) and st.get("ailments", {}).has("burn"):
		events.scorch(targets[j])

func _trigger_vortex_rebound(pos: Vector2) -> void:
	var rmod := resonance_mods()
	if not rmod.vortex_rebound:
		return
	events.vortex(pos, rmod.singularity_barrage)
	if vortex_rebound_cd <= 0.0:
		vortex_rebound_cd = 0.38 if rmod.singularity_barrage else 0.75
		ammo = mini(plan.capacity, ammo + 1)

func on_hit(j: int, direction: Vector2, damage: float, armed: bool, blast: int, from_laser := false,
		armed_lv := 0, inherit_seek := 0, inherit_chain := 0, stack_counts: Dictionary = {}, parent: Dictionary = {}) -> void:
	var rmod := resonance_mods()
	if blast>0:
		var br: float = BLAST_RADIUS * float(rmod.blast) * (1.25 if blast >= 3 else 1.0)
		if bursts.size() < MAX_BURSTS:
			bursts.append({"p":targets[j],"time":0.25})
		if bool(rmod.scorch_earth) and (_target_state(j).get("ailments", {}).has("burn") or int(plan.get("burn_level", 0)) > 0):
			events.scorch(targets[j])
		for i in targets.size():
			if targets[i].distance_to(targets[j]) <= br:
				apply_damage(i,damage*0.22*blast)
	if inherit_chain > 0:
		var visited: Array = [j]
		var reach: float = 205.0 if int(stack_counts.get("链雷", 0)) >= 3 else 165.0
		for _hop in mini(inherit_chain + int(rmod.chain_bonus), 4):
			var nearest: int = -1
			var best_dist: float = reach
			for i in targets.size():
				if hp[i] <= 0 or i in visited:
					continue
				var dist: float = targets[visited[-1]].distance_to(targets[i])
				if dist <= best_dist:
					nearest = i
					best_dist = dist
			if nearest < 0:
				break
			var prev_j: int = visited[-1]
			visited.append(nearest)
			pylon_beams.append({"a": targets[prev_j], "b": targets[nearest], "life": 0.16, "max_life": 0.16})
			apply_damage(nearest, damage * 0.55)
			if hp[nearest] > 0.0 and rmod.cryo_stun:
				events.chain_stun(self, _target_state(nearest), targets[nearest], rmod)
	if armed or armed_lv > 0:
		Circuit.launch_shards(launch, targets[j], j, direction, damage, from_laser,
			maxi(1, armed_lv), inherit_seek, inherit_chain, plan if from_laser else parent)

func _shield_hit(j: int, point: Vector2, amount: float, spec: Dictionary, flanked: bool) -> float:
	if not target_shields.has(j):
		return amount
	var sh: Dictionary = target_shields[j]
	var lv := int(spec.get("turn_level", 0))
	var mult := Circuit.turn_shield_damage_mult(lv, int(spec.get("turn_boosted", 0)))
	if flanked or absf(angle_difference(sh.shield_angle, (point - Vector2(targets[j])).angle())) > 1.05:
		if flanked:
			_trigger_vortex_rebound(point)
		amount *= Circuit.turn_flank_damage_mult(lv)
	else:
		amount *= 0.40 * mult
	if float(sh.get("shield_hp", 0.0)) > 0.0:
		var absorb := minf(sh.shield_hp, amount * mult)
		sh.shield_hp -= absorb
		amount = maxf(0.0, amount - absorb / mult)
		if sh.shield_hp <= 0.0 and lv >= 3:
			for i in targets.size():
				if hp[i] > 0 and Vector2(targets[i]).distance_to(targets[j]) <= 68.0:
					apply_damage(i, 18.0)
			if not simulation:
				SandboxBudget.push_ripple(ripples, budget.effective_max_ripples(), {"p":targets[j],"life":0.28,"max_life":0.28,"radius":68.0,"color":GOLD}, true)
				if popups.size() < MAX_POPUPS:
					popups.append({"p":point,"text":"✦裂盾震荡!","life":0.55,"max_life":0.55,"color":MINT})
	return amount

func strike(j: int, point: Vector2, direction: Vector2, damage: float, armed: bool, blast: int, shot: Dictionary = {}) -> void:
	var is_skill_shot := String(shot.get("damage_src", "proj")) == "skill"
	var shielded := float(target_shields.get(j, {}).get("shield_hp", 0.0)) > 0.0
	if not is_skill_shot:
		damage = _shield_hit(j, point, damage, shot, bool(shot.get("flanked_shield", false)) and int(shot.get("flank_id", -1)) == j)
	apply_damage(j,damage)
	if not is_skill_shot:
		_inflict(j, shot)
		_apply_elemental_modules(j, point, shot, damage, shielded)
	hits += 1
	if not simulation:
		play_sfx("kill" if hp[j]==0 else "hit", randf_range(0.94, 1.12), 55)
		var want_sparks: int = 14 if hp[j]==0 else 5
		var spark_n: int = mini(want_sparks, maxi(0, budget.effective_max_sparks() - sparks.size()))
		for _k in spark_n:
			sparks.append({"p":point,"v":Vector2.RIGHT.rotated(randf()*TAU)*randf_range(52,225),"life":randf_range(0.12,0.29)})
		if ripples.size() < budget.effective_max_ripples():
			ripples.append({"p":point,"life":0.22,"max_life":0.22,"radius":38.0 if hp[j]==0 else 22.0,"color":GOLD if hp[j]==0 else MINT})
		if popups.size() < MAX_POPUPS:
			popups.append({"p":point+Vector2(randf_range(-10,10),-18),"text":"−%.1f" % damage,"life":0.55,"max_life":0.55,"color":GOLD if damage>=16.0 else Display.TEXT})
	if not is_skill_shot:
		on_hit(j, direction, damage, armed, blast, false, int(shot.get("armed_level", 0)),
			Circuit.shot_seek_level(shot), int(shot.get("chain_lightning", 0)), shot.get("stack_counts", {}), shot)
	status = "技能命中  /  伤害 %.1f" % damage if is_skill_shot else ("命散触发" if armed else "命中  /  伤害 %.1f" % damage)

func defeat(index: int) -> void:
	destroyed += 1
	reboot[index] = 2.3
	if simulation:
		return
	var pool := [] # 枪械配件不可重复装配，优先掉落尚未囤满 3 枚的弹道模块。
	for p in Circuit.FLIGHT_PARTS:
		if int(board.owned.get(p, 0)) < Circuit.MAX_SAME_MODULE:
			pool.append(p)
	if pool.is_empty():
		pool = Circuit.FLIGHT_PARTS
	var part: String = "加速" if rewards==0 else pool.pick_random()
	rewards += 1
	pickups.append({"p":targets[index],"life":0.45,"kind":part})

func collect_drops(dt: float) -> void:
	for i in range(pickups.size()-1,-1,-1):
		var loot := pickups[i]
		loot.life -= dt
		if loot.life > 0:
			continue
		loot.p = loot.p.move_toward(pilot,dt*800)
		if loot.p.distance_to(pilot)<14:
			last_drop = loot.kind
			board.owned[last_drop] = mini(Circuit.module_collect_cap(last_drop), int(board.owned[last_drop]) + 1)
			drop_timer = 2.4
			pickups.remove_at(i)

# 实弹与激光的途经、末端共用「星焰燃烧区」生成逻辑：吃角色与模块倍率，持续更久！
func spawn_orbit_ring(center_p: Vector2, star_damage: float, op: Dictionary, origin_mult := -1.0) -> void:
	if advancing_shots:
		pending_burns.append({"p": center_p, "damage": star_damage, "op": op, "origin_mult": origin_mult})
		return
	var shot_cap: int = CAP if simulation else budget.effective_max_shots()
	Circuit.spawn_burn_zone(shots, shot_cap, center_p, star_damage, op, origin_mult)

func end_shot(index: int, impact := -1.0, source_idx := -1) -> void:
	var b := shots[index]
	shots.remove_at(index)
	if String(b.get("damage_src", "proj")) == "skill":
		return
	var eff_impact: float = impact if impact >= 0.0 else Circuit.shot_impact_damage(b)
	if not b.get("nova", {}).is_empty() and not b.get("nova_child", false) and not simulation and ripples.size() < budget.effective_max_ripples():
		ripples.append({"p": b.p, "life": 0.24, "max_life": 0.24, "radius": 44.0, "color": GOLD})
	Circuit.launch_nova(launch, b.p, b, eff_impact, false, source_idx, active_field())
	events.impact(self, b, "end", eff_impact)
	var op: Dictionary = b.orbit
	if op.is_empty():
		return
	spawn_orbit_ring(b.p, eff_impact * float(op.ratio), op, float(b.get("origin_mult", 1.0)))

func advance_orbit(i: int, b: Dictionary, dt: float) -> void:
	if b.get("burn_zone", false):
		for _tick in Circuit.advance_burn_zone(b, dt):
			var zc: Vector2 = b.center
			var zr: float = float(b.radius)
			var tick_d: float = float(b.damage) * (burn_zone_live_mult() / maxf(0.01, float(b.burn_live_mult)) if b.has("burn_live_mult") else 1.0)
			var bz_lim: float = zr + 26.0
			var bz_lim_sq: float = bz_lim * bz_lim
			for j in targets.size():
				if hp[j]>0 and zc.distance_squared_to(targets[j])<=bz_lim_sq:
					strike(j,targets[j],Vector2.UP,tick_d,false,0)
			if not simulation and sparks.size() < budget.effective_max_sparks():
				var sa_f := randf() * TAU
				sparks.append({"p": zc + Vector2.from_angle(sa_f) * randf_range(0.0, zr * 0.8), "v": Vector2(randf_range(-18, 18), randf_range(-95, -45)), "life": 0.24})
		if b.life<=0.000001:
			shots.remove_at(i)
		return
	b.phase += b.omega * minf(b.life, dt)
	b.life -= dt
	b.p = b.center+Vector2.from_angle(b.phase)*b.radius
	if active_field().has_point(b.p):
		var orbit_limit := 20.0 + Circuit.shot_hit_radius(b)
		for j in targets.size():
			if hp[j]>0 and (b.seen.is_empty() or j not in b.seen) and b.p.distance_squared_to(targets[j]) <= orbit_limit * orbit_limit:
				b.seen.append(j)
				var tangent := Vector2.from_angle(b.phase+PI/2.0)
				strike(j,b.p,tangent,b.damage,false,0)
	if b.life<=0.000001:
		shots.remove_at(i)

func device_target(origin: Vector2) -> Variant:
	var nearest := _homing_target({"p":origin, "seen":[]}, INF)
	return nearest.pos if nearest.found else null

func take_enemy_shots(_center: Vector2) -> Array:
	return [] # 无敌弹时共用装置逻辑仍会发出脉冲。

func leech_health(_amount: float) -> bool:
	return false # 靶场没有实战护甲。

func _target_state(j: int) -> Dictionary:
	if not target_effects.has(j):
		target_effects[j] = {"slow_mult":1.0, "slow_t":0.0, "lag":0.0, "offset":Vector2.ZERO}
	return target_effects[j]

func _inflict(j: int, spec: Dictionary) -> void:
	if not spec.get("statuses", []).is_empty() or not spec.get("status", {}).is_empty():
		events.inflict_all(self, _target_state(j), spec)

func _advance_events(dt: float) -> void:
	if not events.zones.is_empty() or not target_effects.is_empty():
		for j in targets.size():
			if hp[j] <= 0:
				continue
			var state := _target_state(j)
			state.shock_wait = maxf(0.0, float(state.get("shock_wait", 0.0)) - dt)
			var stunned := minf(dt, float(state.get("stun_t", 0.0)))
			state.stun_t = float(state.get("stun_t", 0.0)) - stunned
			state.slow_t = maxf(0.0, state.slow_t - dt)
			if state.slow_t <= 0.0:
				state.slow_mult = 1.0
			var result := events.advance_target(state, targets[j], 24.0, dt)
			state.lag += stunned + (dt - stunned) * (1.0 - state.slow_mult)
			targets[j] = _target_position(targets[j] + result.shift)
			state.offset += result.shift
			if result.shift.is_zero_approx():
				state.offset = state.offset.move_toward(Vector2.ZERO, dt * 42.0)
			if result.damage > 0.0:
				apply_damage(j, result.damage)
	events.advance(self, dt)

func advance_shots(dt: float) -> void:
	advancing_shots = true
	var dense_trail: bool = not simulation and shots.size() > 64
	for i in range(shots.size()-1,-1,-1):
		var b := shots[i]
		var prev_p: Vector2 = b.p
		if b.tone != "":
			b.trail.append(prev_p)
			if b.trail.size() > 18:
				b.trail.pop_front()
		elif not dense_trail:
			b.trail.append(prev_p)
			if b.trail.size() > 8:
				b.trail.pop_front()
		else:
			var tt: int = int(b.get("trail_tick", 0))
			b["trail_tick"] = tt + 1
			if (tt & 1) == 0 or b.trail.is_empty():
				b.trail.append(prev_p)
				if b.trail.size() > 5:
					b.trail.pop_front()
		if b.has("center"):
			advance_orbit(i,b,dt)
			continue
		steer_toward_target(b, dt)
		if b.turn_level > 0:
			for j in target_shields:
				var sh: Dictionary = target_shields[j]
				if hp[j] > 0 and Circuit.steer_flank(b, j, targets[j], sh.shield_angle, sh.radius):
					break
		var speed: float = b.v.length()
		var step := minf(dt,minf(b.life,b.remaining/maxf(1.0, speed)))
		if b.motion.is_empty():
			b.p += b.v * step
		else:
			Circuit.advance_shot(b, step)
		b.flight_time += step
		b.life -= step
		b.remaining -= speed*step
		b.effect = maxf(0,b.effect-dt)
		if b.tone!="":
			Fusion.reflect(b,active_field())
			if not b.hit_wait.is_empty():
				for j in b.hit_wait:
					b.hit_wait[j] -= dt
		elif not active_field().has_point(b.p) and int(b.get("ricochet", 0)) > 0:
			Fusion.reflect(b, active_field())
			b.ricochet -= 1
			b.damage *= 1.15
			b.effect = 0.18
			_trigger_vortex_rebound(b.p)
		if not active_field().has_point(b.p):
			b.p = b.p.clamp(active_field().position, active_field().end)
			end_shot(i)
			continue
		if not b.zone.is_empty():
			events.trail(self, b, prev_p)
		b.delay -= step
		if b.delay <= 0.000001 and b.life>0.000001 and b.remaining>0.001 and b.index < b.steps.size():
			process_chip(b)
		var expired: bool = b.life<=0.000001 or b.remaining<=0.001
		var collided := false
		var b_rad := Circuit.shot_hit_radius(b)
		var hit_limit := 18.0 + b_rad
		for j in targets.size():
			if hp[j]<=0 or b.source==j or b.p.distance_squared_to(targets[j]) > hit_limit * hit_limit:
				continue
			if b.tone != "":
				if float(b.hit_wait.get(j, 0.0)) > 0.000001:
					continue
				b.hit_wait[j] = 0.3
			elif not b.seen.is_empty() and j in b.seen:
				continue
			if b.tone == "" or (Circuit.shot_seek_level(b) >= 3 and j not in b.seen):
				b.seen.append(j)
			var impact: float = Circuit.shot_impact_damage(b)
			strike(j, b.p, b.v.normalized(), impact, b.armed, b.blast, b)
			events.impact(self, b, "hit", impact)
			if b.tone != "" or b.pierce > 0 or Circuit.returning_shot(b):
				if not b.orbit.is_empty():
					spawn_orbit_ring(b.p, impact * float(b.orbit.ratio), b.orbit, float(b.get("origin_mult", 1.0)))
				if b.tone == "" and b.pierce > 0:
					b.pierce -= 1
				if Circuit.shot_seek_level(b) >= 3:
					retarget(b)
				continue
			end_shot(i, impact, j)
			collided = true
			break
		if expired and not collided and not Circuit.try_boomerang(b):
			end_shot(i)
	advancing_shots = false
	for pending in pending_burns:
		spawn_orbit_ring(pending.p, pending.damage, pending.op, float(pending.get("origin_mult", 1.0)))
	pending_burns.clear()
	Circuit.resolve_fusions(self)
	_advance_events(dt)

func _panel_needs_redraw(dt: float, hovered_panel: bool, dragging: bool) -> bool:
	# 嵌套容器原地编辑也会改变哈希。鼠标离开面板时立即清除悬停提示。
	var signature: int = hash([board.grid, board.gun, board.dirs, board.boosted, board.core,
		board.unlimited, board.model, board.design, board.owned, board.reason, selected,
		selected_gun, inside, editing, tip, beam.stage_reached, shot_clock >= 0.0,
		predict_goal_idx, res_guide_open, hovered_panel, dragging, _unlocked_count_cache])
	_panel_redraw_left -= dt
	if hovered_panel or dragging or inside or editing or signature != _panel_signature or _panel_redraw_left <= 0.0:
		_panel_signature = signature
		_panel_redraw_left = 0.12
		return true
	return false

func _process(dt: float) -> void:
	queue_redraw()
	if not is_forge_docked() and _panel_needs_redraw(dt, get_global_mouse_position().x >= 804.0, $CircuitPanel.is_dragging()):
		$CircuitPanel.queue_redraw()
	if is_instance_valid(codex_draw) and (res_guide_open or _codex_was_open):
		_codex_was_open = res_guide_open
		codex_draw.queue_redraw()

func label(p: Vector2, value: String, size: int, color: Color) -> void:
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _draw_static_chrome() -> void:
	var c := _static_bg
	c.draw_rect(Rect2(0,0,1280,720),INK)
	# 终末地纯中性深炭顶部仪表栏
	c.draw_rect(Rect2(0,0,808,68),Display.PANEL)
	c.draw_line(Vector2(0,68),Vector2(808,68),Color(1.0, 1.0, 1.0, 0.14),1.0)
	c.draw_rect(Rect2(34,20,5,28),Display.EF_YELLOW)
	c.draw_string(font,Vector2(48,43),"自由靶场",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Display.INK_SLATE)
	# 靶场容器与精密等高线光学网格 + 射程测距标尺
	Display.ef_panel(c, active_field().grow(11), Display.EF_YELLOW, false, 96.0, Display.FIELD)
	Display.grid(c,active_field(),36)
	for dist_m in [100, 200, 300, 400, 500]:
		var rx: float = 199.0 + float(dist_m)
		if rx < active_field().end.x - 16:
			c.draw_line(Vector2(rx, active_field().position.y + 4), Vector2(rx, active_field().position.y + 12), Color(Display.EF_YELLOW, 0.34), 1.2)
			c.draw_string(font, Vector2(rx - 18, active_field().position.y + 24), "%d" % dist_m, HORIZONTAL_ALIGNMENT_CENTER, 36, 13, Display.DIM)
	for j in targets.size():
		if not targets_moving:
			break
		var base_pos: Vector2 = target_bases[j]
		var span := _patrol_radius(j)
		c.draw_dashed_line(base_pos-Vector2(0,span),base_pos+Vector2(0,span),Color(1.0, 1.0, 1.0, 0.14),1.2,4.0)
	for k in 5:
		c.draw_line(_field_point(Vector2(366,225+k*65), FIELD, 0),_field_point(Vector2(366,251+k*65), FIELD, 0),Color(1.0, 1.0, 1.0, 0.16),1.6)

func _draw() -> void:
	if _static_bg == null:
		draw_rect(Rect2(0,0,1280,720),INK)
		draw_rect(Rect2(0,0,808,68),Display.PANEL)
		Display.ef_panel(self,active_field().grow(11),Display.EF_YELLOW,false,96.0,Display.FIELD)
		Display.grid(self,active_field(),36)
	# 电力仪表卡片 + 实时 DPS + 击破遥测卡（终末地哑光暗炭仪）
	var pwr_ok: bool = board.can_fire()
	var pwr_col := Display.EF_YELLOW if board.unlimited else (MINT if pwr_ok else RED)
	Display.ef_panel(self,Rect2(204,13,220,42),pwr_col,false,48.0,Display.CARD)
	label(Vector2(216,33),"电力 %d / %s W" % [board.power(),"∞" if board.unlimited else str(board.limit())],13,pwr_col)
	var pwr_fill := 1.0 if board.unlimited else clampf(float(board.power())/maxf(1.0,float(board.limit())),0.0,1.0)
	Display.segmented_bar(self,Rect2(216,41,196,7),pwr_fill,pwr_col,Color("242426"),10)
	# 实时 DPS + 击破遥测卡
	Display.ef_panel(self,Rect2(438,13,342,42),Display.EF_YELLOW if lab_dps >= 60.0 else Display.CHAMPAGNE,false,64.0,Display.CARD)
	label(Vector2(452,39),"DPS", 13,DIM)
	label(Vector2(484,40),"%6.1f" % lab_dps,17,Display.EF_YELLOW if lab_dps >= 60.0 else Display.CYAN)
	draw_line(Vector2(574,22),Vector2(574,46),Color(1.0, 1.0, 1.0, 0.12),1.0)
	label(Vector2(588,39),"击破", 13,DIM)
	label(Vector2(624,40),"%02d" % destroyed,17,Display.EF_YELLOW if destroyed>0 else PAPER)
	draw_line(Vector2(666,22),Vector2(666,46),Color(1.0, 1.0, 1.0, 0.12),1.0)
	label(Vector2(678,39),"共振", 13,DIM)
	var res_n: int = plan.get("resonances", []).size()
	label(Vector2(714,40),"%d/%d" % [res_n, Circuit.RESONANCE_RECIPES.size()],15,MINT if res_n > 0 else DIM)

	# 靶机动态范围环与可选沙盒预算遥测（按 F3 显隐）
	for j in targets.size():
		var pos: Vector2 = targets[j]
		draw_circle(pos,46,Color("1A1A1D",0.44))
		for k in 4:
			draw_arc(pos,46,k*PI/2.0+0.12,(k+1)*PI/2.0-0.12,8,Color(1.0, 1.0, 1.0, 0.22),1.4,false)
	if show_telemetry:
		budget.draw_hud(self, font, Vector2(active_field().end.x - 310, 138))

	# 实战战术瞄准引导线与动态准星
	Display.draw_events(self, events, elapsed)
	var mouse := get_global_mouse_position()
	if (not editing or is_forge_docked()) and active_field().has_point(mouse) and not _over_target_controls(mouse) and pilot.distance_to(mouse)>14:
		if show_aim_guide:
			draw_dashed_line(pilot+aim*28,mouse-aim*10,Color(MINT,0.22),1.2,7.0)
		var r_aim := 10.0+sin(elapsed*6.0)*1.2
		draw_arc(mouse,r_aim,0,TAU,24,Color(MINT,0.55),1.2,true)
		for dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
			draw_line(mouse+dir*(r_aim-3),mouse+dir*(r_aim+4),Color(MINT,0.85),1.4,true)
		draw_circle(mouse,1.8,PAPER)

	# 光束、收束余辉、枪口聚能发射环、爆炸波、命中涟漪、掉落物
	if fade_t > 0.0 and not fade_paths.is_empty():
		Display.beam(self,fade_paths,[],fade_width,elapsed,Vector2.ZERO,1.0,fade_t/0.16)
	Display.beam(self,beam.paths,beam.contacts,beam_width,beam_time,Vector2.ZERO,1.0,1.0,beam.reflections)
	Display.beam_pulls(self,beam.pull_links,elapsed)
	Display.homing_pulls(self,shots,active_field(),elapsed)
	if beam_time > 0.0:
		Display.draw_beam_emitter(self, pilot + aim * 26.0, aim, beam_ratio, plan, elapsed)
	for burst in bursts:
		var t: float = burst.time/0.25
		Display.glow(self, burst.p, BLAST_RADIUS * 0.42, Color(GOLD, t * 0.42))
		draw_arc(burst.p,BLAST_RADIUS*(1-t*t),0,TAU,28,Color(GOLD,t*0.92),2.8,false)
		draw_arc(burst.p,BLAST_RADIUS*(1-t*t)*0.72,0,TAU,22,Color(Display.HOT,t*0.45),1.4,false)
	for rip in ripples:
		var f: float = 1.0 - rip.life/rip.max_life
		draw_arc(rip.p,lerpf(8.0,rip.radius,f),0,TAU,20,Color(rip.color,(1.0-f)*0.62),1.8*(1.0-f*0.5),false)
	for loot in pickups:
		Display.glow(self,loot.p,11.0,GOLD)
		var spin := elapsed*3.5
		var diamond := PackedVector2Array()
		for k in 4:
			diamond.append(loot.p+Vector2.from_angle(spin+k*PI*0.5)*12.0)
		draw_colored_polygon(diamond,Color("1A170D"))
		diamond.append(diamond[0])
		draw_polyline(diamond,GOLD,2.0,true)
		draw_circle(loot.p,3.0,Display.HOT)
		Display.pill(self,Rect2(loot.p.x-24,loot.p.y-34,48,20),Color("151921",0.92),Color(GOLD,0.65))
		draw_string(font,Vector2(loot.p.x-24,loot.p.y-20),loot.kind,HORIZONTAL_ALIGNMENT_CENTER,48,13,GOLD)
	for i in targets.size():
		draw_target(i)

	# 实体弹与拖尾（同屏高密弹幕两趟合批：先底绘全量尾迹，再连续绘制同贴图外彩晕+亮白核）
	var lod_cut: int = budget.effective_lod_shots()
	var dense_shots := shots.size() > lod_cut
	var very_dense_shots := shots.size() > lod_cut + 28
	if dense_shots:
		var batch_trail_pts := PackedVector2Array()
		var batch_trail_cols := PackedColorArray()
		var bullet_tex: ImageTexture = Display._ensure_bullet_tex()
		var star_tex: ImageTexture = Display._ensure_star_tex() if very_dense_shots else null
		var orb_draws: Array = []
		var star_draws: Array = []
		var vis_draws: Array = []
		for b in shots:
			if b.get("burn_zone", false):
				Display.burn_zone(self, b.center, float(b.radius), float(b.life) / maxf(0.01, float(b.max_life)), float(b.phase), elapsed, int(b.get("count", 5)), int(b.get("merge_stacks", 1)), float(b.get("merge_flash", 0.0)))
				continue
			if b.has("center") and not active_field().has_point(b.p):
				continue
			var color := GOLD if b.source>=0 or b.armed else MINT
			var vis: Array = Circuit.Events.traits(b, "visual")
			var is_skill_shot := bool(b.get("pure_skill", false)) or String(b.get("damage_src", "")) == "skill"
			if b.get("shard", false):
				color = Display.CYAN
			elif b.v.length()>Circuit.SPEED+1:
				color = Display.BLUE
			if b.star:
				color = GOLD
			if b.tone!="":
				color = Fusion.COLORS[b.tone]
			elif not is_skill_shot and not vis.is_empty():
				color = Display.visual_color(vis[0], color)
			var tcol := Color(color, 0.70 if b.tone != "" else 0.54)
			var prev_pt := Vector2.ZERO
			var has_prev := false
			for tp in b.trail:
				if active_field().has_point(tp):
					if has_prev:
						batch_trail_pts.append(prev_pt)
						batch_trail_pts.append(tp)
						batch_trail_cols.append(tcol)
					prev_pt = tp
					has_prev = true
				else:
					has_prev = false
			if has_prev and active_field().has_point(b.p):
				batch_trail_pts.append(prev_pt)
				batch_trail_pts.append(b.p)
				batch_trail_cols.append(tcol)
			if not is_skill_shot and not vis.is_empty():
				vis_draws.append([b, vis])
			elif b.star:
				star_draws.append(b)
			else:
				orb_draws.append([b, color])
		if not batch_trail_pts.is_empty():
			draw_multiline_colors(batch_trail_pts, batch_trail_cols, 2.8, false)
		for od in orb_draws:
			var b: Dictionary = od[0]
			var color: Color = od[1]
			var rad := 4.2+minf(b.damage/5.5,3.8)
			var br := rad * 1.60
			var cr := rad * 0.62
			draw_texture_rect(bullet_tex, Rect2(b.p - Vector2(br, br), Vector2(br * 2.0, br * 2.0)), false, color)
			draw_texture_rect(bullet_tex, Rect2(b.p - Vector2(cr, cr), Vector2(cr * 2.0, cr * 2.0)), false, Color(1.0, 1.0, 1.0, 0.90))
		for b in star_draws:
			var size := 7.0 if b.has("center") else 13.0
			if very_dense_shots:
				var dsz := size * 2.4
				var csz := size * 0.96
				draw_texture_rect(star_tex, Rect2(b.p - Vector2(size * 1.2, size * 1.2), Vector2(dsz, dsz)), false, GOLD)
				draw_texture_rect(star_tex, Rect2(b.p - Vector2(csz * 0.5, csz * 0.5), Vector2(csz, csz)), false, Color(1.0, 0.99, 0.94, 0.92))
			else:
				Display.glow(self,b.p,size*0.9,GOLD)
				draw_colored_polygon(Display.fast_star_points(b.p,size,b.get("phase",elapsed*4.0)),GOLD)
				draw_circle(b.p,size*0.32,PAPER)
		for vd in vis_draws:
			var b: Dictionary = vd[0]
			Display.draw_custom_bullet(self, b.p, b.v, float(b.damage), vd[1][0], elapsed, true, Vector2.ZERO, b.trail)
	else:
		for b in shots:
			if b.get("burn_zone", false):
				Display.burn_zone(self, b.center, float(b.radius), float(b.life) / maxf(0.01, float(b.max_life)), float(b.phase), elapsed, int(b.get("count", 5)), int(b.get("merge_stacks", 1)), float(b.get("merge_flash", 0.0)))
				continue
			if b.has("center") and not active_field().has_point(b.p):
				continue
			var color := GOLD if b.source>=0 or b.armed else MINT
			var vis: Array = Circuit.Events.traits(b, "visual")
			var is_skill_shot := bool(b.get("pure_skill", false)) or String(b.get("damage_src", "")) == "skill"
			if b.get("shard", false):
				color = Display.CYAN
			elif b.v.length()>Circuit.SPEED+1:
				color = Display.BLUE
			if b.star:
				color = GOLD
			if b.tone!="":
				color = Fusion.COLORS[b.tone]
			elif not is_skill_shot and not vis.is_empty():
				color = Display.visual_color(vis[0], color)
			var last: Vector2 = b.p
			for k in range(b.trail.size()-1,-1,-1):
				if active_field().has_point(b.trail[k]) and active_field().has_point(last):
					var f: float = float(k+1)/maxf(1.0,float(b.trail.size()))
					if b.tone!="":
						draw_line(last,b.trail[k],Color(color,f*0.48),3.0+10.5*f,true)
						draw_line(last,b.trail[k],Color(color,f*0.92),2.6,true)
					else:
						draw_line(last,b.trail[k],Color(color,f*0.18),2.0+5.5*f,true)
						draw_line(last,b.trail[k],Color(color,f*0.68),1.2+2.6*f,true)
				last = b.trail[k]
			if b.effect>0:
				draw_arc(b.p,18.0-b.effect*70.0,0,TAU,20,Color(color,b.effect*4.2),1.8,true)
			if not is_skill_shot and not vis.is_empty():
				Display.draw_custom_bullet(self, b.p, b.v, float(b.damage), vis[0], elapsed, false, Vector2.ZERO, b.trail)
				continue
			if b.star:
				var size := 7.0 if b.has("center") else 13.0
				Display.glow(self,b.p,size*0.9,GOLD)
				draw_colored_polygon(Display.fast_star_points(b.p,size,b.get("phase",elapsed*4.0)),GOLD)
				draw_circle(b.p,size*0.32,PAPER)
				continue
			var rad := 4.2+minf(b.damage/5.5,3.8)
			Display.glow(self,b.p,rad*1.05,color)
			var fwd: Vector2 = b.v.normalized() if b.v.length_squared()>0.1 else Vector2.RIGHT
			var side := fwd.orthogonal()
			var bolt := PackedVector2Array([b.p+fwd*(rad*1.75),b.p+side*(rad*0.78),b.p-fwd*(rad*1.15),b.p-side*(rad*0.78)])
			draw_colored_polygon(bolt,color)
			draw_circle(b.p+fwd*(rad*0.25),rad*0.45,Color.WHITE)
	if not sparks.is_empty():
		var sp_pts := PackedVector2Array()
		for s in sparks:
			sp_pts.append(s.p)
			sp_pts.append(s.p - s.v * 0.038)
		draw_multiline(sp_pts, Color(Display.HOT, 0.82), 2.0)
	for dm in skill_domes:
		Display.draw_skill_dome(self, dm.p, float(dm.radius), float(dm.life) / maxf(0.01, float(dm.max_life)), elapsed, bool(dm.overcharged))
	for vx in skill_vortexes:
		Display.draw_skill_vortex(self, pilot, float(vx.radius), float(vx.angle), float(vx.life) / maxf(0.01, float(vx.max_life)), bool(vx.overcharged))
	for py in pylons:
		Roster.draw_prism_pylon(self, py, elapsed)
	for pb in pylon_beams:
		var ba: float = clampf(float(pb.life) / maxf(0.01, float(pb.max_life)), 0.0, 1.0)
		var pb_oc: bool = bool(pb.get("overcharged", false))
		draw_line(pb.a, pb.b, Color(GOLD if pb_oc else Display.IRIS, ba * 0.40), 10.0 if pb_oc else 8.0, true)
		draw_line(pb.a, pb.b, Color(Display.HOT if pb_oc else Display.CYAN, ba * 0.92), 3.4 if pb_oc else 2.6, true)
		draw_line(pb.a, pb.b, Color(1, 1, 1, ba), 1.4, true)
	for sl in slash_trails:
		var sa: float = clampf(float(sl.life) / maxf(0.01, float(sl.max_life)), 0.0, 1.0)
		var sl_oc: bool = bool(sl.get("overcharged", false))
		draw_line(sl.a, sl.b, Color(GOLD if sl_oc else RED, sa * 0.36), (34.0 if sl_oc else 24.0) * sa, true)
		draw_line(sl.a, sl.b, Color(RED if sl_oc else GOLD, sa * 0.90), (12.0 if sl_oc else 7.0) * sa, true)
		draw_line(sl.a, sl.b, Color(1, 1, 1, sa), 3.0 * sa, true)
	for pop in popups:
		var pa: float = clampf(float(pop.life) / float(pop.max_life), 0.0, 1.0)
		draw_string(font, pop.p, pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(pop.color, pa))
	for gh in dash_ghosts:
		var ga := clampf(float(gh.life) / maxf(0.01, float(gh.max_life)), 0.0, 1.0)
		Roster.draw_character(self, char_data, gh.p, float(gh.get("angle", aim.angle())), plan.laser, elapsed, 0.94, 0.0, false, Color(char_data.accent, ga * 0.45), false)
	if overdrive_t > 0.0:
		draw_arc(pilot, 35.0 + sin(elapsed * 14.0) * 2.5, elapsed * 3.0, elapsed * 3.0 + TAU * 0.8, 28, Color(MINT, 0.72), 2.2, true)
	draw_pilot()

	if drop_timer>0:
		var drop_txt := "回收  "+last_drop+" ×1  已入库"
		var dw := font.get_string_size(drop_txt,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+28.0
		Display.chamfer_box(self,Rect2(active_field().end.x-dw-12,active_field().position.y+12,dw,24),Color("221B0D",0.92),Color(GOLD,0.75),5.0,1.1)
		label(Vector2(active_field().end.x-dw+2,active_field().position.y+28),drop_txt,13,GOLD)

	# 顶部 3 位机师一键切换栏 + 羁绊 + 试制工坊（全员终末地暖黄选中/悬停）
	for index in Roster.CHARACTERS.size():
		var cd: Dictionary = Roster.CHARACTERS[index]
		var box := pilot_button(index)
		var active: bool = index == char_index
		var hov := box.has_point(mouse)
		var col: Color = cd.accent
		var pfg := Display.ef_button(self, box, hov, active, "tab", Display.EF_YELLOW, 0.0)
		if not active and not hov:
			draw_rect(Rect2(box.position.x, box.position.y, 2.8, box.size.y), col)
		var tag := "激光" if bool(cd.get("laser_exclusive", false)) else "实弹"
		draw_string(font, box.position + Vector2(0, 21), "%d %s·%s" % [index + 1, String(cd.name).get_slice("·", 0), tag], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 13, pfg)
	var mode_s := ("%.1f/s" % plan.dps) if plan.laser else ("%d伤 ×%d" % [roundi(plan.damage), plan.rays.size()])
	draw_rect(Rect2(414, 76, 132, 32), Display.CARD)
	draw_rect(Rect2(414, 76, 132, 32), Color(1.0, 1.0, 1.0, 0.12), false, 1.0)
	draw_string(font, Vector2(414, 97), mode_s, HORIZONTAL_ALIGNMENT_CENTER, 132, 13, Display.INK_SLATE)
	var cb_r := lab_codex_button_rect()
	var chov := cb_r.has_point(mouse)
	var cbfg := Display.ef_button(self, cb_r, chov, false, "secondary", Display.CERULEAN, 5.0)
	draw_string(font, cb_r.position + Vector2(3.0 if chov else 0.0, 20), "羁绊 H", HORIZONTAL_ALIGNMENT_CENTER, cb_r.size.x, 13, cbfg)
	var fb := forge_button_rect()
	var fhov := fb.has_point(mouse)
	var fbfg := Display.ef_button(self, fb, fhov, false, "secondary", Display.IRIS, 5.0)
	draw_string(font, fb.position + Vector2(4.0 if fhov else 0.0, 20), "← 返回电路板" if is_forge_docked() else "✦ 试制工坊 N", HORIZONTAL_ALIGNMENT_CENTER, fb.size.x, 13, fbfg)

	# 靶场底部战术条（纯中性暗炭 + 暖黄满能高亮）
	var sk_r := lab_skill_rect()
	var sk_full := skill_energy >= SKILL_COST_OVERCHARGE - SKILL_EPSILON
	var sk_basic := skill_energy >= SKILL_COST_BASIC - SKILL_EPSILON
	var sk_col: Color = Display.EF_YELLOW if sk_full else (char_data.accent if sk_basic else Display.DIM)
	draw_rect(sk_r, Color("161618", 0.96))
	draw_rect(sk_r, sk_col if (sk_full or sk_basic) else Color(1.0, 1.0, 1.0, 0.14), false, 1.4 if sk_full else 1.0)
	draw_rect(Rect2(sk_r.position.x, sk_r.position.y, 3.5, sk_r.size.y), sk_col)
	var med_c := Vector2(sk_r.position.x + 25.0, sk_r.position.y + 24.0)
	draw_circle(med_c, 17.5, Color("1E1E21"))
	draw_arc(med_c, 17.0, 0.0, TAU, 24, Display.GRID, 2.0, true)
	Display.skill_icon(self, String(char_data.get("id", "vanguard")), med_c, 9.5, sk_col, elapsed)
	var kcap := Rect2(sk_r.position.x + 50.0, sk_r.position.y + 6.0, 20.0, 17.0)
	draw_rect(kcap, sk_col if (sk_full or sk_basic) else Display.CARD)
	draw_string(font, Vector2(kcap.position.x, kcap.position.y + 12.5), "E", HORIZONTAL_ALIGNMENT_CENTER, kcap.size.x, 13, Display.INK_DARK if (sk_full or sk_basic) else Display.DIM)
	var cur_br := active_skill_branch()
	var sk_info: Dictionary = TechTree.SKILL_BRANCHES.get(String(char_data.get("id", "vanguard")), {}).get(cur_br, {"name": String(char_data.get("skill_name", "主动技")), "role": ""})
	label(Vector2(sk_r.position.x + 76.0, sk_r.position.y + 19.0), "[%s] %s" % [cur_br.to_upper(), String(sk_info.name)], 13, Display.INK_SLATE)
	var br_r := lab_skill_branch_rect()
	var br_hov := br_r.has_point(mouse)
	var br_fg := Display.ef_button(self, br_r, br_hov, false, "secondary", Display.EF_YELLOW, 4.0)
	draw_string(font, Vector2(br_r.position.x + (3.0 if br_hov else 0.0), br_r.position.y + 23.0), "切 %s 技能" % ("B" if cur_br == "a" else "A"), HORIZONTAL_ALIGNMENT_CENTER, br_r.size.x, 13, br_fg)
	var st_pill := Rect2(sk_r.end.x - 90.0, sk_r.position.y + 4.0, 80.0, 20.0)
	var st_str := "★ 超载 2/2" if sk_full else ("⚡ 可放 1/2" if sk_basic else "%.0f%%" % (skill_energy / SKILL_ENERGY_MAX * 100.0))
	draw_rect(st_pill, Display.EF_YELLOW if sk_full else (Color("2A2616") if sk_basic else Display.CARD))
	if sk_basic and not sk_full:
		draw_rect(st_pill, Display.EF_YELLOW, false, 1.0)
	draw_string(font, Vector2(st_pill.position.x, st_pill.position.y + 14.5), st_str, HORIZONTAL_ALIGNMENT_CENTER, st_pill.size.x, 13, Display.INK_DARK if sk_full else (Display.EF_YELLOW if sk_basic else Display.DIM))
	var bar_x := sk_r.position.x + 50.0
	var bar_y := sk_r.position.y + 28.0
	for ci in 2:
		var cx := bar_x + float(ci) * 132.0
		var cfill: float = clampf((skill_energy - float(ci) * 2.0) * 0.5, 0.0, 1.0)
		var ccol: Color = Display.EF_YELLOW if (ci == 1 or sk_full) else char_data.accent
		draw_rect(Rect2(cx, bar_y, 124.0, 11.0), Color("242426"))
		if cfill > 0.01:
			draw_rect(Rect2(cx, bar_y, 124.0 * cfill, 11.0), Color(ccol, 0.94))
	var rcard := lab_resonance_rect()
	Display.ef_panel(self, rcard, Display.EF_YELLOW, false, 64.0, Color("161618", 0.96))
	var res_list: Array = plan.get("resonances", [])
	if res_list.is_empty():
		draw_string(font, Vector2(rcard.position.x, rcard.position.y + 29), "未激活羁绊", HORIZONTAL_ALIGNMENT_CENTER, rcard.size.x, 13, DIM)
	else:
		var rx := rcard.position.x + 12.0
		for r in res_list.slice(0, 3):
			var rtxt := "✦ " + String(r.name)
			var rw := font.get_string_size(rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16.0
			if rx + rw > rcard.end.x - 10.0:
				break
			draw_rect(Rect2(rx, rcard.position.y + 13.0, rw, 22.0), Color("222225"))
			draw_rect(Rect2(rx, rcard.position.y + 13.0, rw, 22.0), r.color, false, 1.0)
			draw_string(font, Vector2(rx, rcard.position.y + 28.0), rtxt, HORIZONTAL_ALIGNMENT_CENTER, rw, 13, r.color)
			rx += rw + 6.0
	if sk_r.has_point(mouse):
		var tip_r := Rect2(sk_r.position.x, sk_r.position.y - 84, 372, 76)
		Display.ef_panel(self, tip_r, sk_col, true, 64.0, Color("171719", 0.97))
		label(Vector2(tip_r.position.x + 12, tip_r.position.y + 20), "E · [%s] %s · %s" % [cur_br.to_upper(), String(sk_info.name), String(sk_info.get("role", ""))], 13, Display.EF_YELLOW)
		var sk_d := String(sk_info.get("desc", ""))
		var cut_i := sk_d.find("；")
		var d1 := sk_d.substr(0, cut_i) if cut_i > 0 else sk_d
		var d2 := sk_d.substr(cut_i + 1) if cut_i > 0 else String(sk_info.get("short", ""))
		label(Vector2(tip_r.position.x + 12, tip_r.position.y + 42), d1, 13, Display.READ_BODY)
		label(Vector2(tip_r.position.x + 12, tip_r.position.y + 62), d2, 13, Display.CHAMPAGNE_INK)
	# 靶场靶机实时控制坞（纯中性暗炭 + 暖黄激活/悬停）
	var dock := Rect2(54, 132, 232, 34)
	draw_rect(dock, Color("161618", 0.94))
	draw_rect(dock, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	for button in [[lab_target_count_rect(), "靶数 %d" % target_count, true, Display.EF_YELLOW],
			[lab_inf_hp_rect(), "无限血" if targets_infinite_hp else "常规血", targets_infinite_hp, Display.EF_YELLOW],
			[lab_move_rect(), "移动开" if targets_moving else "静止靶", targets_moving, Display.EF_YELLOW]]:
		var rect: Rect2 = button[0]
		var is_on: bool = bool(button[2])
		var hov := rect.has_point(mouse)
		var bfg := Display.ef_button(self, rect, hov, is_on, "tab", Display.EF_YELLOW, 0.0)
		draw_string(font, rect.position + Vector2(0, 18), button[1], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, bfg)

func draw_target(i: int) -> void:
	var p: Vector2 = targets[i]
	var cur_dps: float = target_dps[i] if i < target_dps.size() else 0.0
	var hot_dps := cur_dps > 0.1
	var badge := Rect2(p.x - 42, minf(p.y + 30, active_field().end.y - 20), 84, 20)
	var dcol := Display.EF_YELLOW if cur_dps >= 40.0 else (Display.CYAN if hot_dps else Display.DIM)
	draw_rect(badge, Color("161618", 0.94))
	draw_rect(badge, Color(dcol, 0.72 if hot_dps else 0.25), false, 1.0)
	draw_string(font, badge.position + Vector2(0, 14.5), "DPS %.1f" % cur_dps, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 13, dcol)
	if hp[i] == 0:
		draw_circle(p,22,Color("0D1622",0.75))
		draw_arc(p,21,-PI*0.5,-PI*0.5+TAU*(1.0-reboot[i]/2.3),24,Display.CYAN,2.6,false)
		draw_arc(p,14,0,TAU,18,Color(DIM,0.35),1.2,false)
		draw_string(font,Vector2(p.x-22,p.y+5),"%.1f" % reboot[i],HORIZONTAL_ALIGNMENT_CENTER,44, 13,DIM)
		return
	var st_k: Dictionary = target_effects.get(i, {})
	var kt: float = float(st_k.get("knock_t", 0.0))
	if kt > 0.0:
		var kmax: float = maxf(0.01, float(st_k.get("knock_max_t", 0.28)))
		var kfrac: float = clampf(kt / kmax, 0.0, 1.0)
		var kcol: Color = st_k.get("knock_col", Display.CYAN)
		var ktrail: Array = st_k.get("knock_trail", [])
		if not ktrail.is_empty():
			var pts := PackedVector2Array()
			for tp in ktrail:
				pts.append(Vector2(tp))
			pts.append(p)
			if pts.size() >= 2:
				draw_polyline(pts, Color(kcol, 0.56 * kfrac), maxf(3.0, 24.0 * 0.36 * kfrac), true)
			for idx in ktrail.size():
				var tf: float = float(idx + 1) / float(ktrail.size() + 1)
				var ghost_p: Vector2 = Vector2(ktrail[idx])
				draw_circle(ghost_p, 24.0 * (0.62 + 0.26 * tf), Color(kcol, 0.24 * tf * kfrac))
				draw_arc(ghost_p, 24.0 * (0.76 + 0.24 * tf), 0.0, TAU, 18, Color(kcol, 0.50 * tf * kfrac), 1.8, true)
		var kv: Vector2 = st_k.get("knock_v", Vector2.ZERO)
		if kv.length_squared() > 1.0:
			var kdir: Vector2 = kv.normalized()
			var kperp: Vector2 = kdir.orthogonal()
			var kang: float = kdir.angle()
			draw_arc(p, 29.0 + 5.0 * kfrac, kang - 1.15, kang + 1.15, 16, Color(kcol, 0.88 * kfrac), 2.8, true)
			for si_k in [-1.0, 0.0, 1.0]:
				var slen: float = (34.0 if si_k == 0.0 else 24.0) * (0.45 + 0.55 * kfrac)
				var s_head: Vector2 = p - kdir * 16.0 + kperp * (si_k * 13.0)
				draw_line(s_head, s_head - kdir * slen, Color(kcol, (0.78 if si_k == 0.0 else 0.52) * kfrac), 2.2 if si_k == 0.0 else 1.5, true)
	Display.target(self,p,24,hp[i],flash[i]>0,elapsed)
	Display.status_particles(self, p, 24.0, target_effects.get(i, {}).get("ailments", {}), elapsed)

func draw_pilot() -> void:
	Roster.draw_character(self, char_data, pilot, aim.angle(), plan.laser, elapsed, 1.0, cooldown, pilot_moving)
	# 人物脚下统一分段弹匣/激光燃料条 + 2 格技能微条（与战役安全屋一致）
	var ax := pilot.x - 24.0
	var ay := minf(pilot.y + 26.5, active_field().end.y - 14.0)
	var reloading := reload_left > 0.0
	var m_prog: float = 1.0 - reload_left / maxf(0.01, reload_duration) if reloading else (ammo - fuel_used / Circuit.SECONDS_PER_ROUND) / maxf(1.0, float(plan.capacity))
	m_prog = clampf(m_prog, 0.0, 1.0)
	var col := Display.CYAN if reloading else (Color("A78BFA") if plan.laser else GOLD)
	draw_rect(Rect2(ax - 1.5, ay - 1.0, 51.0, 7.5), Color("050C14", 0.90))
	Display.segmented_bar(self, Rect2(ax, ay, 48.0, 5.5), m_prog, col, Color("142233"), 1 if (reloading or plan.laser) else mini(10, maxi(4, int(plan.capacity))))
	var sy := ay + 8.0
	var sk_full := skill_energy >= SKILL_COST_OVERCHARGE - SKILL_EPSILON
	draw_rect(Rect2(ax - 1.5, sy - 1.0, 51.0, 6.6), Color("050C14", 0.88))
	for pci in 2:
		var pcx := ax + float(pci) * 26.0
		var pfill: float = clampf((skill_energy - float(pci) * 2.0) * 0.5, 0.0, 1.0)
		var pcol: Color = GOLD if (pci == 1 or sk_full) else char_data.accent
		draw_rect(Rect2(pcx, sy, 22.0, 4.4), Color("142233"))
		if pfill > 0.01:
			draw_rect(Rect2(pcx, sy, 22.0 * pfill, 4.4), pcol)
