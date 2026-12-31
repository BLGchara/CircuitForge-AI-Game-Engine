extends Node2D

signal return_to_setup
signal return_to_title
signal tutorial_completed

const Circuit = preload("res://scripts/circuit.gd")
const Beam = preload("res://scripts/beam.gd")
const Lab = preload("res://scripts/lab.gd")
const Fusion = preload("res://scripts/fusion.gd")
const Pattern = preload("res://scripts/pattern.gd")
const Display = preload("res://scripts/instruments.gd")
const Roster = preload("res://scripts/roster.gd")
const SandboxBudget = preload("res://scripts/sandbox_budget.gd")
const Advisor = preload("res://scripts/advisor.gd")
const Profile = preload("res://scripts/profile.gd")
const Sfx = preload("res://scripts/sfx.gd")
const ForgeModal = preload("res://scripts/forge_modal.gd")
const NlForge = preload("res://scripts/nl_forge.gd")
const CHARGE_RULE := "时间回复（上限 3×）· 击杀敌机 +1 格（伤害无充能）"
const ShopRoom = preload("res://scripts/shop_room.gd")
const TutorialStage = preload("res://scripts/tutorial_stage.gd")
const TechTree = preload("res://scripts/tech_tree.gd")
const Handbook = preload("res://scripts/handbook.gd")
const ArenaSkills = preload("res://scripts/arena_skills.gd")
const BossDirector = preload("res://scripts/boss_director.gd")
const ArenaRender = preload("res://scripts/arena_render.gd")
const ArenaInput = preload("res://scripts/arena_input.gd")
const ArenaWave = preload("res://scripts/arena_wave.gd")
const SPECIAL_STAGES := {
	"mirror_labyrinth": {"id": "mirror_labyrinth", "name": "棱镜迷宫", "desc": "6面折射镜阵列 · 折射伤害 +40%", "color": Display.CYAN},
	"powder_keg": {"id": "powder_keg", "name": "爆破工坊", "desc": "连锁炸药桶/液氮桶 · 敌我通伤慎防点爆", "color": Display.HOT},
	"bounty_blitz": {"id": "bounty_blitz", "name": "赏金追猎", "desc": "击破逃窜黄金运输机夺取巨额金币与芯片", "color": Display.GOLD},
	"laser_grid": {"id": "laser_grid", "name": "过载光栅阵", "desc": "躲避扫描光栅（伤敌亦伤己）· 技能充能 ×2", "color": Display.IRIS},
	"overclock_arena": {"id": "overclock_arena", "name": "超导过载场", "desc": "击破/触碰金色超导球触发 3.5s 无限弹药狂潮", "color": Display.MINT},
	"swarm_tide": {"id": "swarm_tide", "name": "蜂群潮汐", "desc": "2.5× 密集轻甲蜂群 · 击破爆裂+回弹清屏爽局", "color": Color("58F6B8")},
	"elite_frenzy": {"id": "elite_frenzy", "name": "精英狂潮", "desc": "高密度精英小队突袭 · 模块掉率 ×2 且上限 4", "color": Display.GOLD},
	"hyper_rush": {"id": "hyper_rush", "name": "极速过载", "desc": "疾速乱战 · 冲刺冷却减半 · 技能充能 ×1.8", "color": Display.CYAN},
	"titan_phalanx": {"id": "titan_phalanx", "name": "巨像盾阵", "desc": "重装堡垒与棱镜盾阵 · 额外投放炸药桶/液氮桶", "color": Color("FF8C4A")}
}
const PanelScript = preload("res://scripts/panel.gd")

const FIELD := Rect2(26, 66, 1228, 628)
const TEST_BAY := Rect2(46, 62, 716, 256)
const CORE_HIT_RADIUS := 7.5
const MAX_SPLIT_DEPTH := 2
const MAX_BURSTS := 14
const MAX_POPUPS := 22
const MAX_ENEMY_SHOTS := 140
const BLAST_RADIUS := 92.0
const MAX_WAVES := 7
const SKILL_ENERGY_MAX := 4.0
const SKILL_COST_BASIC := 2.0
const SKILL_COST_OVERCHARGE := 4.0
const SKILL_EPSILON := 0.0001

var char_data: Dictionary = Roster.CHARACTERS[0]
var diff_data: Dictionary = Roster.DIFFICULTIES[0]
var theme: Dictionary = Roster.MAP_THEMES[0]
var rng := RandomNumberGenerator.new()
var font := SystemFont.new()

# 兼容 CircuitPanel 所需的状态字段
var board: Circuit
var plan: Dictionary
var stored := {}
var inside := false
var editing := false
var selected := 1
var selected_gun := 3
var tip := ""
var beam := Beam.new()
var beam_time := 0.0
var beam_ratio := 0.0
var beam_width := 0.0
var beam_power := 0.0
var beam_orbit_wait := 0.0
var beam_nova_wait := 0.0
var beam_fused_logged := false
var fade_paths := []
var fade_width := 0.0
var fade_t := 0.0
var fuel_used := 0.0
var shot_clock := -1.0
var elapsed := 0.0
var ammo := 8
var ammo_bounce_cd := 0.0
var reload_left := 0.0
var reload_duration := 0.0
var cooldown := 0.0
# 共用的 Fusion.resolve 会查询备用全局规则。战役只有一套配置，此表始终为空。
var standby_world := {}
var pair_id := 0
var fusions := 0
var status := ""

# 关卡与战斗状态
var phase := "combat" # combat / reward / shop / intermission / victory / defeat
var wave := 1
var wave_part_drops := 0
var terrain_id := -1
var terrain_name := ""
var _detour_grid: AStarGrid2D
var build_pity_waves := 0
var _pity_settled := false
var milestone_shards := 0
var credits := 10
var wildcard_cores := 0
var shop_stock: Array = []
var shop_advisor: Dictionary = {}
var echo_tips_shown: Dictionary = {}
var warden_blocks := 0
var shop_refresh_cost := 8
var shop_speech := ""
var shop_buys := 0
var shop_dummy_flash := 0.0
var shop_dummy_jolt := Vector2.ZERO
var shop_dummy_dps := 0.0
var shop_dummy_total := 0.0
var shop_dummy_hits: Array = []
var bench_dps := 0.0
var bench_hits: Array = []
var predict_goal_idx := 0
var saved_tut_obs: Array = []
var saved_tut_pilot := Vector2(220, 380)
var return_to_shop := false
var return_to_hub := false
var reward_claimed := false
var portal_warned := false
var require_fire_release := true
var interact_ping_pos := Vector2.ZERO
var interact_ping_t := 0.0
var tutorial_mode := false
var return_to_tutorial := false
var tutorial_test_fired := false
var tutorial := TutorialStage.new()
var quick_swap_t := 0.0
var hurt_flash := 0.0
var transition_t := 0.0
var bonus_bps_unlocked := false
const ARMOR_REGEN_DELAY := 3.5
const ARMOR_REGEN_RATE := 11.0
const ARMOR_BREAK_DURATION := 0.55
var player_hp := 55.0
var player_max_hp := 55.0
var player_armor := 65.0
var player_max_armor := 65.0
var armor_regen_wait := 0.0
var armor_regening := false
var armor_break_flash := 0.0
var armor_regen_delay_bonus := 0.0
var invuln := 0.0
var damage_mult := 1.0
var move_speed_mult := 1.0
var hp_dmg_per_10 := 0.0
var acquired_buffs: Dictionary = {}
var fire_rate_bonus := 1.0
var dash_cd_mult := 1.0
var skill_cd_mult := 1.0
var lifesteal_on_kill := 0.0
var bonus_watts := 0
var sector_event := {}
var in_overcharge_zone := false
var pilot := Vector2(180, 380)
var aim := Vector2.RIGHT
var blocked_click := false

var obstacles: Array = []
var mirrors: Array = []
var props: Array = []
var enemies: Array = []
var pending_spawns: Array = []
var spawn_portals: Array = []
var wave_timer := 0.0
var enemy_shots: Array = []
var shots: Array = []
var events := Circuit.Events.new()
var dummy_effects := {}
# 弹丸倒序遍历结束后再执行星环吞并，避免删除较小下标使在途弹重复推进。
var pending_burns: Array = []
var advancing_shots := false
var sparks: Array = []
var ripples: Array = []
var bursts: Array = []
var popups: Array = []
var impact_slashes: Array = []
const MAX_IMPACT_SLASHES := 12
var obstacle_hits: Array = []
const MAX_OBSTACLE_HITS := 24
var _beam_ob_hit_cd := 0.0
var pickups: Array = []
var proc_wait: Dictionary = {}
var reward_choices: Array = []
var blueprints: Array = []
var shop_blueprints: Array = []
var banner_text := ""
var banner_timer := 0.0
var kills := 0
var combo_count := 0
var combo_timer := 0.0
var best_combo := 0
var total_damage := 0.0
var laser_damage := 0.0
var proj_damage := 0.0
var skill_damage := 0.0
var skills_used := 0
var dashes_used := 0
var total_condensed := 0
var peak_shots_run := 0
var peak_beams_run := 0
var debrief_report := {}
var endless_mode := false
var endless_overclock_mult := 1.0
var endless_overclock_stacks := 0
var newly_unlocked_achs: Array = []
var last_shards_earned := 0
var tech_bonuses := {}
var tech_heal_mult := 1.0
var tech_break_nova := false
var tech_free_shop_refresh := false
var tech_start_skill_energy := 0.0
var tech_bonus_capacity := 0
var tech_skill_branch := {"vanguard": "a", "prism": "a", "striker": "a"}
var tech_skill_mastery := {"vanguard": 1.0, "prism": 1.0, "striker": 1.0}
var special_stage := {}
var special_clears := 0
var last_special_id := ""
var special_timer := 0.0
var surge_free_ammo_t := 0.0
var grid_lasers: Array = []
var exit_gate := {}
const EXIT_GATE_RADIUS := 42.0
const EXIT_GATE_INTERACT_R := 102.0
var skip_profile_save := false
var profile_path := Profile.runtime_path()
var fullscreen := false
var bot_control := false
var bot_move := Vector2.ZERO
var bot_fire := false
var run_time := 0.0
var panel_node: Node2D
var overlay_layer := CanvasLayer.new()
var overlay_draw := Node2D.new()
var motes: Array = []
var settings_open := false
var settings_page := 0 # 0 = 极简一级暂停菜单，1 = 分类偏好设置二级页，2 = 游戏机制手册
var pause_confirm := ""
var pause_confirm_t := 0.0
var handbook_cat := 0
var handbook_topic := 0
var vortex_rebound_cd := 0.0
var siphon_oc_cd := 0.0
var leech_mod_cd := 0.0
var stats_open := false
var stats_tab: int = 0
var stats_buff_page: int = 0
const STATS_CARD := Rect2(216, 64, 848, 594)
const BUFF_PAGE_SIZE := 8
var campaign_boss_id := "overmind"
var vanguard_boss_id := "overmind"
var last_boss_id := ""
var boss_hazards: Array = []
var _reserved_boss_wave := -1
var _reserved_boss_id := ""
var _lava_tick := 0.0
var _frozen_t := 0.0
var res_guide_open := false
var res_guide_page := 0
var overload_esc_warned := false
var show_aim_guide := true
var high_fx := true
var budget := SandboxBudget.new()
# ArenaWave 的 TNT 击退仍按旧版半径 + 7 提交，统一补足到 12px。
class EnemyGrid extends Circuit.SpatialGrid:
	func insert(idx: int, p: Vector2, rad: float) -> void:
		super.insert(idx, p, rad + (12.0 - 7.0))

	func insert_enemy(idx: int, p: Vector2, radius: float) -> void:
		super.insert(idx, p, radius + 12.0)

var _enemy_grid := EnemyGrid.new()
var _map_vp: SubViewport = null
var _map_canvas: Node2D = null
var _map_cache_key := ""
var _map_cache_frames := 0
var show_telemetry := false
var shake_enabled := true
var blast_shake_enabled := true
var shake_trauma := 0.0
var blast_shake_cd := 0.0
var hitstop_t := 0.0
var unlocked_modules_cache: Array = []
var predict_unlocked := true
var dash_cd := 0.0
var dash_t := 0.0
var dash_dir := Vector2.RIGHT
var dash_ghost_tick := 0.0
var dash_ghosts: Array = []
var pilot_moving := false
var pilot_vel := Vector2.ZERO
var skill_energy := 4.0:
	set(v):
		skill_energy = clampf(v, 0.0, SKILL_ENERGY_MAX)
# 兼容旧读写接口：冷却秒数表示仅靠自然回复距满能还需多久。
var skill_cd: float:
	get:
		return maxf(0.0, (1.0 - skill_energy / SKILL_ENERGY_MAX) * skill_cooldown_max())
	set(v):
		var mx: float = skill_cooldown_max()
		skill_energy = clampf((1.0 - maxf(0.0, v) / mx) * SKILL_ENERGY_MAX, 0.0, SKILL_ENERGY_MAX)
var skill_ready_flash := 0.0
var skill_ready_tier := 0 # 0 无提示，1 基础技可用，2 满能超载
var last_skill_overcharged := false
var skill_overcharge_count := 0
var overdrive_t := 0.0
var pylons: Array = []
var pylon_beams: Array = []
var slash_trails: Array = []
var skill_domes: Array = []
var skill_vortexes: Array = []
var bench_target_count := 3
var bench_targets_move := false
var _saved_bench_state := {}
var sfx: Node
var nl_modal: CanvasLayer
var undo_snapshot := {}
var advisor_brief := {}
var guide_enabled := false
var guide_done := {"combat": false, "intermission": false, "gun": false}
var combat_guide_t := 0.0

func single_weapon_mode() -> bool:
	return true

func weapon_button(_index: int) -> Rect2:
	return Rect2(46, 14, 214, 34)

func active_field() -> Rect2:
	return TEST_BAY if phase == "intermission" else FIELD

func current_predict_goal() -> String:
	return String(Circuit.PREDICT_GOALS[predict_goal_idx % Circuit.PREDICT_GOALS.size()].id)

func bench_target_count_rect() -> Rect2:
	return Rect2(TEST_BAY.end.x - 328, TEST_BAY.position.y + 10, 68, 24)

func bench_target_move_rect() -> Rect2:
	return Rect2(TEST_BAY.end.x - 254, TEST_BAY.position.y + 10, 80, 24)

func _rebuild_bench_dummies() -> void:
	enemies.clear()
	var pts: Array = []
	match bench_target_count:
		1: pts = [Vector2(548, 190)]
		5: pts = [Vector2(456, 134), Vector2(456, 248), Vector2(560, 190), Vector2(656, 128), Vector2(656, 254)]
		_: pts = [Vector2(478, 178), Vector2(624, 138), Vector2(624, 254)]
	for di in pts.size():
		var dp: Vector2 = pts[di]
		enemies.append({
			"id": 9000 + di,
			"kind": "dummy",
			"elite": "",
			"p": dp,
			"base_p": dp,
			"v": Vector2.ZERO,
			"hp": 99999.0,
			"max_hp": 99999.0,
			"shield_hp": 0.0,
			"shield_max": 0.0,
			"shield_angle": PI,
			"radius": 19.0,
			"speed": 0.0,
			"slow_t": 0.0, "slow_mult": 1.0,
			"flash": 0.0,
			"fire_cd": 99.0,
			"ai_t": float(di) * 1.3,
			"telegraph": 0.0,
			"aim_dir": Vector2.LEFT,
			"pattern": 0,
			"phase2": false,
			"sweep_t": 0.0,
			"sweep_angle": PI,
			"sweep_dir": 1.0
		})

func setup_intermission_test_bay() -> void:
	stop_beam()
	beam.reset()
	fade_paths.clear()
	fade_t = 0.0
	shots.clear()
	events.reset()
	dummy_effects.clear()
	bursts.clear()
	ripples.clear()
	popups.clear()
	pylons.clear()
	pylon_beams.clear()
	slash_trails.clear()
	skill_domes.clear()
	skill_vortexes.clear()
	dash_ghosts.clear()
	sparks.clear()
	bench_hits.clear()
	bench_dps = 0.0
	if return_to_tutorial:
		saved_tut_obs = obstacles.duplicate()
		saved_tut_pilot = pilot
	pilot = Vector2(118, 186)
	aim = Vector2.RIGHT
	pilot_moving = false
	dash_t = 0.0
	dash_cd = 0.0
	overdrive_t = 0.0
	skill_energy = SKILL_ENERGY_MAX
	obstacles = [Rect2(456, 228, 22, 48)]
	# 试射舱顶部内置一面 45° 光学折射镜，装上平行红蓝光即可当场打镜反弹合成超强紫光！
	var mc_b := Vector2(368, 108)
	var md_b := Vector2.from_angle(PI * 0.20)
	mirrors = [{"a": mc_b - md_b * 34.0, "b": mc_b + md_b * 34.0, "n": md_b.orthogonal().normalized()}]
	_rebuild_bench_dummies()
	ammo = plan.capacity
	fuel_used = 0.0
	reload_left = 0.0
	cooldown = 0.0

func _apply_settings(pdata: Dictionary) -> void:
	Sfx.apply_audio_prefs(pdata, sfx)
	fullscreen = bool(pdata.get("fullscreen", false))
	show_aim_guide = bool(pdata.get("show_aim_guide", true))
	show_telemetry = bool(pdata.get("show_telemetry", false))
	shake_enabled = bool(pdata.get("shake_enabled", true))
	blast_shake_enabled = bool(pdata.get("blast_shake_enabled", true))
	guide_enabled = not tutorial_mode and bool(pdata.get("guide_enabled", false))
	budget.set_tier(int(pdata.get("perf_tier", 1)))
	high_fx = budget.high_fx_enabled()
	beam.max_paths = budget.effective_max_paths()

func _save_settings(patch: Dictionary) -> void:
	if not skip_profile_save and DisplayServer.get_name() != "headless":
		Profile.save_settings(patch, profile_path)

func _toggle_telemetry() -> void:
	show_telemetry = not show_telemetry
	_save_settings({"show_telemetry": show_telemetry})

func apply_profile_progression(pdata: Dictionary) -> void:
	unlocked_modules_cache = pdata.get("unlocked_modules", Circuit.all_modules()).duplicate()
	predict_unlocked = Profile.is_predict_unlocked(pdata)
	_apply_settings(pdata)
	if board != null:
		board.set_unlocked_list(unlocked_modules_cache)

func is_predict_unlocked() -> bool:
	return predict_unlocked

func unlocked_module_count() -> int:
	if unlocked_modules_cache.is_empty():
		return Circuit.all_modules().size()
	return unlocked_modules_cache.size()

func _unlock_runtime_module(part: String) -> void:
	if part == "":
		return
	if not unlocked_modules_cache.is_empty() and part not in unlocked_modules_cache:
		unlocked_modules_cache.append(part)
		board.set_unlocked_list(unlocked_modules_cache)
		if not predict_unlocked and unlocked_modules_cache.size() >= Profile.PREDICT_UNLOCK_COUNT:
			predict_unlocked = true
			announce("★ 已解锁 14 枚模块！AI 智能预测与参谋正式开放！", 3.0)
	if not skip_profile_save and DisplayServer.get_name() != "headless":
		Profile.unlock_modules([part], profile_path)

# 星弧只挂载当前机师的初始组件。
func _mount_starter_parts(target: Circuit) -> void:
	target.grid.fill("")
	target.grid[0] = "枪械"
	target.gun.fill("")
	var slot := 1
	for part in char_data.starter_parts:
		if target.available(part) > 0:
			target.grid[slot] = part
			slot += 1
	for gp in char_data.starter_gun_parts:
		if target.available(gp) > 0:
			target.smart_toggle_gun_part(gp)

func setup_run(char_index: int, diff_level: int, seed_val := 0) -> void:
	char_data = Roster.CHARACTERS[clampi(char_index, 0, Roster.CHARACTERS.size() - 1)]
	diff_data = Roster.DIFFICULTIES[clampi(diff_level - 1, 0, Roster.DIFFICULTIES.size() - 1)]
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()
	campaign_boss_id = "overmind"
	vanguard_boss_id = "overmind"
	last_boss_id = ""
	_reserved_boss_wave = -1
	settings_page = 0
	vortex_rebound_cd = 0.0
	siphon_oc_cd = 0.0
	leech_mod_cd = 0.0
	stats_open = false
	stats_tab = 0
	stats_buff_page = 0
	acquired_buffs.clear()
	move_speed_mult = 1.0
	hp_dmg_per_10 = 0.0
	if diff_level >= 4:
		var pool := ["prism_weaver", "abyss_forge", "cryo_arbiter", "hive_sovereign", "starfall_seraph", "chrono_monolith"]
		for i in range(pool.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: String = pool[i]
			pool[i] = pool[j]
			pool[j] = tmp
		campaign_boss_id = pool[0]
		vanguard_boss_id = pool[1]
	bonus_watts = int(char_data.bonus_watts) + int(diff_data.player_watts_bonus)
	bonus_bps_unlocked = false
	var meta_gold := 0
	var prof_data := Profile.load_profile(profile_path)
	var use_prog := (not skip_profile_save and DisplayServer.get_name() != "headless")
	if use_prog:
		var perks: Dictionary = Profile.active_perks(prof_data)
		bonus_watts += int(perks.bonus_watts)
		meta_gold = int(perks.bonus_gold)
		bonus_bps_unlocked = bool(perks.bonus_blueprints)
		if int(perks.bonus_watts) > 0:
			record_buff("abyss_clear", "深渊征服者", "局外成就", Display.GOLD, {"watts": perks.bonus_watts})
		if meta_gold > 0:
			record_buff("shop_vip", "黑市常客", "局外成就", Display.GOLD, {"gold": meta_gold})
		if bonus_bps_unlocked:
			record_buff("first_boss", "首战告捷", "局外成就", Display.IRIS, {"blueprints": 2})
		unlocked_modules_cache = prof_data.get("unlocked_modules", Circuit.STARTER_UNLOCKED).duplicate()
		predict_unlocked = Profile.is_predict_unlocked(prof_data)
	else:
		unlocked_modules_cache.clear()
		predict_unlocked = true
	damage_mult = float(char_data.damage_mult) * float(diff_data.player_dmg_mult)
	endless_overclock_mult = 1.0
	endless_overclock_stacks = 0
	fire_rate_bonus = 1.0
	dash_cd_mult = 1.0
	skill_cd_mult = 1.0
	lifesteal_on_kill = 0.0
	player_max_hp = float(char_data.max_hp) + float(diff_data.player_hp_bonus)
	player_hp = player_max_hp
	player_max_armor = float(char_data.max_armor) + float(diff_data.player_armor_bonus)
	armor_regen_delay_bonus = 0.0
	tech_bonuses = {}
	tech_heal_mult = 1.0
	tech_break_nova = false
	tech_free_shop_refresh = false
	tech_start_skill_energy = 0.0
	tech_bonus_capacity = 0
	tech_skill_branch = {"vanguard": "a", "prism": "a", "striker": "a"}
	tech_skill_mastery = {"vanguard": 1.0, "prism": 1.0, "striker": 1.0}
	skill_domes.clear()
	skill_vortexes.clear()
	_saved_bench_state = {}
	last_shards_earned = 0
	milestone_shards = 0
	build_pity_waves = 0
	terrain_id = -1
	special_stage = {}
	special_clears = 0
	last_special_id = ""
	special_timer = 0.0
	surge_free_ammo_t = 0.0
	grid_lasers.clear()
	exit_gate.clear()
	stored.clear()
	standby_world.clear()
	mirrors.clear()
	undo_snapshot = {}
	blueprints.clear()
	shop_blueprints.clear()
	var starter_model: int = int(char_data.default_gun)
	var is_laser_char: int = 1 if bool(char_data.get("laser_exclusive", false)) else 0
	board = Circuit.new(starter_model, is_laser_char)
	board.bonus_watts = bonus_watts
	if use_prog:
		board.set_unlocked_list(unlocked_modules_cache)
	# 档案解锁（含全解锁口令）只影响可用池和预测权限，不发放局内库存。
	for fp in Circuit.FLIGHT_PARTS:
		board.owned[fp] = 0
	for gp in Circuit.GUN_PARTS:
		board.owned[gp] = 0
	for part in char_data.starter_parts + char_data.starter_gun_parts:
		board.owned[part] = mini(Circuit.module_collect_cap(part), int(board.owned.get(part, 0)) + 1)
		if not board.unlocked_set.is_empty():
			board.unlocked_set[part] = true
	_mount_starter_parts(board)
	if use_prog:
		apply_tech_bonuses(prof_data)
	else:
		var saved_br: Dictionary = prof_data.get("skill_branch", {})
		for cid_b in ["vanguard", "prism", "striker"]:
			var bk := String(saved_br.get(cid_b, "a"))
			if bk in ["a", "b"]:
				tech_skill_branch[cid_b] = bk
	plan = board.compile_plan()
	plan.capacity = int(plan.capacity) + tech_bonus_capacity
	ammo = plan.capacity
	fuel_used = 0.0
	reload_left = 0.0
	cooldown = 0.0
	ammo_bounce_cd = 0.0
	wave = 1
	if is_instance_valid(sfx) and sfx.has_method("reset_bgm_session"):
		sfx.reset_bgm_session()
	wave_part_drops = 0
	kills = 0
	credits = 10 + meta_gold + int(diff_data.get("start_gold_bonus", 0))
	if int(diff_data.level) >= 5:
		credits += 10
	wildcard_cores = 0
	shop_stock.clear()
	shop_advisor.clear()
	echo_tips_shown.clear()
	warden_blocks = 0
	shop_refresh_cost = 8
	shop_speech = ""
	shop_buys = 0
	shop_dummy_flash = 0.0
	shop_dummy_jolt = Vector2.ZERO
	shop_dummy_dps = 0.0
	shop_dummy_total = 0.0
	shop_dummy_hits.clear()
	guide_done = {"combat": false, "intermission": false, "gun": false}
	combat_guide_t = 0.0
	overload_esc_warned = false
	tutorial_mode = false
	return_to_tutorial = false
	tutorial_test_fired = false
	skill_ready_flash = 0.0
	quick_swap_t = 0.0
	hurt_flash = 0.0
	transition_t = 0.0
	combo_count = 0
	combo_timer = 0.0
	best_combo = 0
	total_damage = 0.0
	laser_damage = 0.0
	proj_damage = 0.0
	skill_damage = 0.0
	skills_used = 0
	skill_overcharge_count = 0
	dashes_used = 0
	total_condensed = 0
	peak_shots_run = 0
	peak_beams_run = 0
	debrief_report = {}
	endless_mode = false
	newly_unlocked_achs.clear()
	budget.reset_counters()
	_apply_settings(prof_data)
	run_time = 0.0
	elapsed = 0.0
	inside = false
	editing = false
	return_to_shop = false
	return_to_hub = false
	reward_claimed = false
	portal_warned = false
	interact_ping_t = 0.0
	latch_fire_release()
	selected = 1
	selected_gun = 3
	tip = ""
	motes.clear()
	for _m in 28:
		motes.append({"p": Vector2(rng.randf_range(FIELD.position.x, FIELD.end.x), rng.randf_range(FIELD.position.y, FIELD.end.y)), "v": Vector2(rng.randf_range(-16, 16), rng.randf_range(-12, 12)), "r": rng.randf_range(1.2, 2.6)})
	start_wave(1)

func latch_fire_release() -> void:
	require_fire_release = true

func armed_single_use_name() -> String:
	return ""

func consume_single_use_blueprints() -> Array:
	return []

func _ready() -> void:
	latch_fire_release()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	panel_node = Node2D.new()
	panel_node.name = "CircuitPanel"
	panel_node.set_script(PanelScript)
	panel_node.visible = false
	add_child(panel_node)
	sfx = Sfx.new()
	add_child(sfx)
	nl_modal = ForgeModal.new(self)
	add_child(nl_modal)
	overlay_layer.layer = 20
	add_child(overlay_layer)
	overlay_layer.add_child(overlay_draw)
	overlay_draw.draw.connect(func():
		if settings_open:
			draw_settings_overlay(overlay_draw)
		elif res_guide_open:
			PanelScript.draw_resonance_codex(overlay_draw, font, board, get_global_mouse_position(), res_guide_page)
		elif stats_open:
			draw_stats_overlay(overlay_draw)
		elif tutorial_spotlight_step() > 0 and not (is_instance_valid(nl_modal) and nl_modal.is_open):
			draw_tutorial_spotlight(overlay_draw)
		elif guide_enabled:
			draw_guide_bar(overlay_draw)
	)
	if board == null:
		setup_run(0, 1)
	else:
		_apply_settings(Profile.load_profile(profile_path))

func _exit_tree() -> void:
	_map_cache_key = ""
	_map_cache_frames = 0

func setup_tutorial() -> void:
	setup_run(0, 1, 202607)
	acquired_buffs.clear()
	tutorial_mode = true
	guide_enabled = false
	tutorial_test_fired = false
	credits = 20
	tutorial.reset(self)
	latch_fire_release()
	if is_instance_valid(sfx):
		if sfx.has_method("reset_bgm_session"):
			sfx.reset_bgm_session()
		sfx.set_bgm("fight_1", 0.50)

func tutorial_bench_locked() -> bool:
	return phase == "intermission" and return_to_tutorial

func tutorial_spotlight_step() -> int:
	if not tutorial_bench_locked() or inside:
		return 0
	if board.grid[2] != "分裂":
		return 1
	if board.grid[3] != "索敌":
		return 2
	if not tutorial_test_fired:
		return 3
	return 4

func tutorial_expected_part() -> String:
	match tutorial_spotlight_step():
		1: return "分裂"
		2: return "索敌"
	return ""

func tutorial_expected_slot() -> int:
	match tutorial_spotlight_step():
		1: return 2
		2: return 3
	return -1

func tutorial_allows_bench_action(action: String) -> bool:
	if not tutorial_bench_locked():
		return true
	match tutorial_spotlight_step():
		1, 2: return action == "fpart:" + tutorial_expected_part()
		4: return action == "play"
	return false

func tutorial_allows_bench_fire() -> bool:
	return not tutorial_bench_locked() or tutorial_spotlight_step() >= 3

func tutorial_allows_combat_action(kind: String) -> bool:
	if not tutorial_mode or phase != "combat":
		return true
	if tutorial.stage == 3:
		return kind == "stats" and not stats_open
	if tutorial.stage == 4:
		return kind in ["move", "forge"]
	match kind:
		"weapon_switch", "stats": return false
		"shoot", "reload", "skill": return tutorial.stage in [1, 5]
		"open_bench": return tutorial.stage == 2
	return true

func _open_tutorial_bench() -> void:
	if not tutorial_allows_combat_action("open_bench"):
		return
	return_to_tutorial = true
	tutorial.bench_open = true
	enter_intermission()

func complete_tutorial() -> void:
	if not skip_profile_save and DisplayServer.get_name() != "headless":
		Profile.mark_tutorial_done(profile_path)
	tutorial_mode = false
	if is_instance_valid(sfx):
		sfx.set_bgm("")
	tutorial_completed.emit()

func player_core_pos() -> Vector2:
	return pilot + Vector2(0.0, -2.0)

func refresh_shop_advisor() -> void:
	shop_advisor = Advisor.recommend_shop(board, shop_stock, credits, hp_total_ratio(), wave, blueprints, player_hp, player_armor, player_max_hp, wildcard_cores)

func enter_hub(with_shop := false, spawn_rewards := true) -> void:
	phase = "shop" if with_shop else "hub"
	_refill_armor()
	inside = false
	editing = false
	return_to_shop = false
	return_to_hub = false
	portal_warned = false
	interact_ping_t = 0.0
	transition_t = 0.26
	latch_fire_release()
	if is_instance_valid(panel_node):
		panel_node.visible = false
	_clear_test_bay()
	enemy_shots.clear()
	_clear_boss_effects()
	props.clear()
	pickups.clear()
	dash_ghosts.clear()
	banner_timer = 0.0
	sector_event = {}
	in_overcharge_zone = false
	overdrive_t = 0.0
	pylons.clear()
	pylon_beams.clear()
	slash_trails.clear()
	skill_domes.clear()
	skill_vortexes.clear()
	_saved_bench_state = {}
	skill_energy = maxf(skill_energy, SKILL_COST_BASIC)
	pilot = Vector2(342, 420)
	aim = Vector2.RIGHT
	dash_t = 0.0
	dash_cd = 0.0
	stats_open = false
	res_guide_open = false
	shop_dummy_flash = 0.0
	shop_dummy_jolt = Vector2.ZERO
	shop_dummy_dps = 0.0
	shop_dummy_total = 0.0
	shop_dummy_hits.clear()
	if spawn_rewards:
		reward_choices = Roster.build_rewards(board, rng, wave, bonus_bps_unlocked, campaign_max_waves(), build_pity_waves >= 2, titan_stack_count(), player_max_hp)
		reward_claimed = false
	elif reward_choices.is_empty():
		reward_claimed = true
	if with_shop:
		shop_refresh_cost = 0 if tech_free_shop_refresh else 8
		shop_stock = ShopRoom.build_stock(board, rng, wave, bonus_bps_unlocked, campaign_max_waves(), titan_stack_count(), player_max_hp)
		refresh_shop_advisor()
		shop_speech = "欢迎光临黑市！走近战利品、商品、改装台或试制制作台按 F 交互，按 E 可试放技能~"
		if is_instance_valid(sfx):
			sfx.set_bgm("saferoom", 1.05)
	else:
		shop_stock.clear()
		shop_advisor = {}
		shop_speech = ""
		if is_instance_valid(sfx):
			sfx.set_bgm("saferoom", 1.05)

func enter_shop() -> void:
	enter_hub(true, false)

# 清场或旧版领奖入口每波只计一次。先拾取核心件则本波不再累加。
func _settle_build_pity() -> void:
	if not _pity_settled:
		build_pity_waves += 1
		_pity_settled = true

func grant_module_or_gold(part: String, popup_pos := Vector2.ZERO, show_toast := false) -> Dictionary:
	var cap: int = Circuit.module_collect_cap(part)
	var cur: int = int(board.owned.get(part, 0))
	_unlock_runtime_module(part)
	var ppos := popup_pos if popup_pos != Vector2.ZERO else pilot
	if cur >= cap:
		var gold: int = Circuit.module_gold_value(part)
		credits += gold
		spawn_popup(ppos + Vector2(0, -14), "满配折现 +%dG" % gold, Display.GOLD, 12)
		announce("✓ 「%s」已达收集上限（%d/%d），已自动折算为 +%dG 信用点！" % [part, cap, cap, gold], 2.4)
		play_sfx("coin", rng.randf_range(0.98, 1.16), 45)
		return {"converted": true, "gold": gold, "part": part, "cap": cap}
	if Roster.is_core_flight(board, part):
		build_pity_waves = 0
		_pity_settled = true
	board.owned[part] = cur + 1
	if show_toast:
		var new_cnt: int = cur + 1
		var suffix := "（已满上限，后续自动折现）" if new_cnt >= cap else "（%d/%d）" % [new_cnt, cap]
		announce("回收模块 · %s ×1 %s" % [part, suffix], 1.7)
	return {"converted": false, "gold": 0, "part": part, "cap": cap}

func grant_blueprint_or_gold(spec: Dictionary, popup_pos := Vector2.ZERO) -> Dictionary:
	var bp_name: String = String(spec.get("name", ""))
	var ppos := popup_pos if popup_pos != Vector2.ZERO else pilot
	var notice := custom_cap_notice(spec)
	if notice.warn:
		var gold: int = notice.gold
		credits += gold
		spawn_popup(ppos + Vector2(0, -14), "重复蓝图 +%dG" % gold, Display.GOLD, 12)
		announce("✓ 你已获得「%s」，已自动折算为 +%dG 信用点！" % [bp_name, gold], 2.4)
		play_sfx("coin", 1.12, 50)
		return {"converted": true, "gold": gold, "name": bp_name}
	blueprints.append(spec.duplicate(true))
	if is_instance_valid(panel_node):
		panel_node.focus_blueprint(spec)
	return {"converted": false, "gold": 0, "name": bp_name}

func custom_cap_notice(spec: Dictionary) -> Dictionary:
	return Roster.reward_cap_notice(board, blueprints, {"spec": spec}, wildcard_cores)

func grant_wildcard_or_gold(amount := 1, popup_pos := Vector2.ZERO, show_toast := true) -> Dictionary:
	var cap: int = NlForge.WILDCARD_CORE_CAP
	var ppos := popup_pos if popup_pos != Vector2.ZERO else pilot
	var added := mini(maxi(0, amount), maxi(0, cap - wildcard_cores))
	var overflow := maxi(0, amount - added)
	wildcard_cores += added
	var gold := overflow * NlForge.WILDCARD_OVERFLOW_GOLD
	if gold > 0:
		credits += gold
		spawn_popup(ppos + Vector2(0, -14), "万能核心满额 +%dG" % gold, Display.GOLD, 12)
		if show_toast:
			announce("✓ ✦ 万能核心已满上限（%d/%d），溢出已自动折现 +%dG！" % [wildcard_cores, cap, gold], 2.4)
		play_sfx("coin", 1.12, 50)
	elif added > 0:
		spawn_popup(ppos + Vector2(0, -14), "+%d ✦万能核心 (%d/%d)" % [added, wildcard_cores, cap], Display.IRIS, 12)
		if show_toast:
			announce("✦ 获得万能核心 ×%d（%d/%d · 合成试制时可抵扣独有效果或任意缺失模块）" % [added, wildcard_cores, cap], 2.2)
		play_sfx("buy", 1.15, 55)
	return {"added": added, "overflow": overflow, "gold": gold, "converted": overflow > 0 and added == 0}

func can_use_forge() -> bool:
	if tutorial_mode:
		return phase == "combat" and tutorial.stage == 4 and not tutorial.forged_blueprint
	return wave >= 3 and (phase == "shop" or (phase == "intermission" and return_to_shop))

func open_shop_forge() -> bool:
	if not can_use_forge():
		tip = "实验制品制作台仅在黑市商店（每3波）出现时开放购买使用"
		announce(tip, 2.5)
		return false
	if is_instance_valid(panel_node):
		panel_node.cancel_drag()
	latch_fire_release()
	nl_modal.open_modal("shop")
	return nl_modal.is_open

func refresh_blueprints(saved: Array) -> void:
	# 局外库存只同步到购买目录，当前战役的掉落和已购数量单独维护。
	shop_blueprints.clear()
	for bp in Roster.starter_blueprints():
		shop_blueprints.append(bp.spec)
	for entry in saved.slice(0, NlForge.MAX_SAVED):
		if NlForge.is_entry_usable(entry) and not entry.get("is_default", false):
			shop_blueprints.append(entry.spec.duplicate(true))

func blueprint_craft_status(spec: Dictionary, wave_override := -1) -> Dictionary:
	var w: int = maxi(3, wave_override if wave_override > 0 else wave)
	var bal := NlForge.evaluate_balance(spec, w)
	var recipe: Dictionary = bal.get("recipe", NlForge.crafting_recipe(spec, w))
	var p_audit: Dictionary = bal.get("purchase_audit", NlForge.audit_purchase_conditions(recipe, int(bal.get("watts", spec.get("watts", 6))), w))
	var bp_name := String(spec.get("name", ""))
	var owned_bp := false
	for bp in blueprints:
		if String(bp.get("name", "")) == bp_name:
			owned_bp = true
			break
	var need_wc_unique := int(recipe.get("wildcards", 0))
	var spare_wc := maxi(0, wildcard_cores - need_wc_unique)
	var consume_modules := {}
	var substituted_mods := {}
	var wildcards_for_mods := 0
	var missing := PackedStringArray()
	var missing_count := 0
	for mod_k in Circuit.FLIGHT_PARTS:
		var need := int(recipe.get("modules", {}).get(mod_k, 0))
		if need > 0:
			var have := int(board.owned.get(mod_k, 0))
			var direct := mini(have, need)
			if direct > 0:
				consume_modules[mod_k] = direct
			var short := need - direct
			if short > 0 and spare_wc > 0:
				var sub := mini(spare_wc, short)
				spare_wc -= sub
				short -= sub
				wildcards_for_mods += sub
				substituted_mods[mod_k] = sub
			if short > 0:
				missing.append("%s×%d" % [mod_k, short])
				missing_count += short
	if wildcard_cores < need_wc_unique:
		var wc_short := need_wc_unique - wildcard_cores
		missing.append("✦万能核心×%d" % wc_short)
		missing_count += wc_short
	var price := int(recipe.get("price", 0))
	var gold_gap := maxi(0, price - credits)
	if gold_gap > 0:
		missing.append("%dG" % gold_gap)
	var cond_ok := bool(p_audit.get("ok", true))
	if not cond_ok:
		missing.append(String(p_audit.get("reason", "购买条件未通过")))
		missing_count += 3
	var ok := (not owned_bp) and missing.is_empty() and cond_ok and not bal.has("error")
	var reason := "已持有" if owned_bp else (" · ".join(missing) if not missing.is_empty() else "")
	return {
		"ok": ok, "recipe": recipe, "missing": missing, "missing_count": missing_count,
		"gold_gap": gold_gap, "already_owned": owned_bp, "reason": reason,
		"watts": int(bal.get("watts", spec.get("watts", 6))), "price": price,
		"consume_modules": consume_modules, "substituted_mods": substituted_mods,
		"wildcards_unique": need_wc_unique, "wildcards_for_mods": wildcards_for_mods,
		"wildcards_total": need_wc_unique + wildcards_for_mods,
		"purchase_audit": p_audit
	}

func _consume_crafting_recipe(cs_or_recipe: Dictionary) -> void:
	var has_cs := cs_or_recipe.has("consume_modules")
	var price := int(cs_or_recipe.get("price", 0))
	var wc_use := int(cs_or_recipe.get("wildcards_total", cs_or_recipe.get("wildcards", 0)))
	credits = maxi(0, credits - price)
	wildcard_cores = maxi(0, wildcard_cores - wc_use)
	var mods: Dictionary = cs_or_recipe.get("consume_modules", cs_or_recipe.get("modules", {})) if has_cs else cs_or_recipe.get("modules", {})
	var board_changed := false
	for mod_k in mods:
		var need := int(mods[mod_k])
		if need <= 0:
			continue
		var new_owned := maxi(0, int(board.owned.get(mod_k, 0)) - need)
		board.owned[mod_k] = new_owned
		while board.grid.count(mod_k) > new_owned:
			var rm_idx := -1
			for gi in range(board.grid.size() - 1, 0, -1):
				if String(board.grid[gi]) == String(mod_k):
					rm_idx = gi
					break
			if rm_idx < 0:
				break
			board.grid[rm_idx] = ""
			board.boosted[0].erase(rm_idx)
			board_changed = true
	if board_changed:
		plan = board.compile_plan()
		ammo = mini(ammo, plan.capacity)

func purchase_custom_blueprint(spec: Dictionary, price: int) -> bool:
	if not can_use_forge() or Pattern.validate(spec) != "":
		return false
	# 交易端重新计算，验证引用普通模块 + 紫色万能核心（含 1:1 缺件抵扣） + 信用点 + AI 购买条件校验全部齐备。
	var w := maxi(3, wave)
	# 官方定瓦只适用于完全相同的内置配方，同名自制件仍须通过实射审核。
	if not NlForge.is_default_spec(spec):
		var balance := NlForge.audit_spec(spec, w)
		if not balance.ok or price != balance.price or int(spec.watts) != balance.watts:
			return false
		spec = balance.spec
	var cs := blueprint_craft_status(spec, w)
	if price != int(cs.price):
		return false
	if not cs.ok:
		tip = "合成失败：" + ("已持有该试制" if cs.already_owned else ("缺少 " + String(cs.reason)))
		announce(tip, 2.4)
		play_sfx("deny", 1.0, 90)
		return false
	_consume_crafting_recipe(cs)
	shop_buys += 1
	var result := grant_blueprint_or_gold(spec)
	play_sfx("buy")
	if not result.converted:
		var sub_note := ("（✦万能核心抵扣 %d 芯）" % int(cs.wildcards_for_mods)) if int(cs.wildcards_for_mods) > 0 else ""
		announce("✓ 已合成常驻试制「%s」（消耗 %s）%s · 在改装台右侧仓库随时装卸" % [spec.name, String(cs.recipe.summary), sub_note], 3.0)
	tip = banner_text
	if tutorial_mode:
		tutorial.forged_blueprint = true
		tutorial.step(self, 0.0)
	else:
		refresh_shop_advisor()
		if phase == "intermission":
			refresh_advisor()
	return true

func record_shop_dummy_hit(amount: float, hit_pt: Vector2, is_laser := false, is_burst := false) -> void:
	if not is_burst:
		amount *= Circuit.incoming_mult(dummy_effects)
	shop_dummy_flash = 0.14
	shop_dummy_total += amount
	shop_dummy_hits.append({"t": elapsed, "d": amount})
	if amount >= 2.0:
		spawn_popup(hit_pt, "−%.0f" % amount, Display.GOLD if amount >= 20.0 else Display.TEXT, 12)
	if not is_laser:
		play_sfx("hit", rng.randf_range(0.95, 1.12), 80)

func hp_total_ratio() -> float:
	return (player_hp + player_armor) / maxf(1.0, player_max_hp + player_max_armor)

func effective_armor_regen_delay() -> float:
	return maxf(1.6, ARMOR_REGEN_DELAY - armor_regen_delay_bonus)

# 换场只重置护甲。生命损耗保留到主动治疗或下一局。
func _refill_armor() -> void:
	player_armor = player_max_armor
	armor_regen_wait = 0.0
	armor_regening = false
	armor_break_flash = 0.0
	hurt_flash = 0.0

func _advance_armor_regen(dt: float) -> void:
	if player_armor >= player_max_armor:
		armor_regening = false
		return
	# 跨过等待终点的一帧只恢复剩余时间，避免低帧率多回甲。
	var regen_dt := maxf(0.0, dt - armor_regen_wait)
	armor_regen_wait = maxf(0.0, armor_regen_wait - dt)
	if armor_regen_wait > 0.000001:
		return
	armor_regen_wait = 0.0
	if not armor_regening:
		armor_regening = true
		play_sfx("armor_regen", 1.0, 160)
	player_armor = minf(player_max_armor, player_armor + ARMOR_REGEN_RATE * regen_dt)
	if player_armor >= player_max_armor:
		armor_regening = false

func is_steady_state() -> bool:
	return player_armor >= player_max_armor * 0.80 - 0.001 and player_hp >= player_max_hp * 0.50 - 0.001

func titan_stack_count() -> int:
	return int(acquired_buffs.get("hp_to_dmg", {}).get("count", 0))

func hp_to_dmg_bonus() -> float:
	return ((player_hp + player_armor) / 10.0) * hp_dmg_per_10

func effective_damage_mult() -> float:
	return (damage_mult + (0.08 if is_steady_state() else 0.0) + hp_to_dmg_bonus()) * endless_overclock_mult

func effective_move_speed() -> float:
	var hyper := 1.15 if (phase == "combat" and String(special_stage.get("id", "")) == "hyper_rush") else 1.0
	return float(char_data.move_speed) * move_speed_mult * (1.05 if is_steady_state() else 1.0) * hyper

# 每种强化只记录一次来源。百分数字段记卡面百分点，耐久转伤保留小数系数。
func record_buff(id: String, title: String, rarity: String, color: Color, deltas: Dictionary) -> void:
	if not acquired_buffs.has(id):
		acquired_buffs[id] = {"id": id, "title": title, "rarity": rarity, "color": color, "count": 0, "deltas": {}}
	var entry: Dictionary = acquired_buffs[id]
	entry.count += 1
	var sums: Dictionary = entry.deltas
	for key in deltas:
		sums[key] = float(sums.get(key, 0.0)) + float(deltas[key])

func _buff_number(value: float) -> String:
	return ("%.2f" % value).trim_suffix("0").trim_suffix("0").trim_suffix(".")

func _buff_summary(d: Dictionary) -> String:
	var parts: PackedStringArray = []
	for field in [
		["watts", "供电 +%sW"], ["dmg_pct", "伤害 +%s%%"], ["rate_pct", "射速 +%s%%"],
		["max_hp", "生命上限 +%s"], ["max_armor", "护甲上限 +%s"], ["armor_delay_delta", "回甲等待 %ss"],
		["heal_total", "回复生命 +%s"], ["move_pct", "移速 +%s%%"],
		["dash_cd_pct", "冲刺冷却 %s%%"], ["skill_cd_pct", "技能冷却 %s%%"],
		["lifesteal", "击破回复生命 +%s"], ["hp_spent", "消耗 %s HP"], ["endless_oc_pct", "无尽独立增伤 +%s%%"],
		["gold", "开局 +%sG"], ["blueprints", "隐藏蓝图 +%s"]
	]:
		var value := float(d.get(field[0], 0.0))
		if not is_zero_approx(value):
			parts.append(String(field[1]) % _buff_number(value))
	if float(d.get("hp_dmg_per_10", 0.0)) > 0.0:
		parts.append("每10耐久 +%s%%伤（现 +%s%%）" % [_buff_number(float(d.hp_dmg_per_10) * 100.0), _buff_number(hp_to_dmg_bonus() * 100.0)])
	return " · ".join(parts)

func get_buff_entries() -> Array:
	var entries: Array = []
	for buff in acquired_buffs.values():
		var entry: Dictionary = buff.duplicate(true)
		entry.summary = _buff_summary(entry.deltas)
		entries.append(entry)
	return entries

# 共用结算路径，先计算无尽衰减，再把实际发放的数值记入本局明细。
func _apply_buff(item: Dictionary) -> void:
	var kind: String = item.kind
	var watts := int(item.get("watts", 0))
	var dmg := float(item.get("dmg_add", item.get("dmg_mult", 0.0)))
	var rate := float(item.get("rate_mult", 1.0))
	var cd := float(item.get("cd_mult", 1.0))
	var hp := float(item.get("max_hp", 0.0))
	var armor := float(item.get("max_armor", 0.0))
	var delay_delta := float(item.get("armor_delay_delta", 0.0))
	var heal := float(item.get("heal", 0.0))
	var move := float(item.get("move_speed_add", 0.0))
	var steal := float(item.get("heal_on_kill", 0.0))
	var conversion := float(item.get("hp_dmg_per_10", 0.0))
	var cost := float(item.get("hp_cost", 0.0))
	if kind == "endless_core":
		dmg = 0.05 if damage_mult > 2.0 else 0.09
		hp = 18.0
		heal = 48.0
	elif kind == "endless_reactor":
		watts = 2
		rate = 1.03 if fire_rate_bonus > 1.9 else 1.06
		cd = 0.95
	bonus_watts += watts
	board.bonus_watts = bonus_watts
	damage_mult += dmg
	fire_rate_bonus *= rate
	var dash_factor := cd * float(item.get("dash_mult", 1.0))
	dash_cd_mult *= dash_factor
	skill_cd_mult *= cd
	move_speed_mult += move
	lifesteal_on_kill += steal
	hp_dmg_per_10 += conversion
	player_max_hp = maxf(10.0, player_max_hp + hp)
	player_max_armor = maxf(0.0, player_max_armor + armor)
	armor_regen_delay_bonus -= delay_delta
	var eff_heal := roundf(heal * tech_heal_mult) if heal > 0.0 else 0.0
	player_hp = clampf(player_hp - cost + eff_heal, 1.0, player_max_hp)
	var title := String(item.get("title", item.get("name", kind)))
	var rarity := String(item.get("rarity", item.get("tag", "黑市强化")))
	if kind == "gun_and_heal":
		title = "枪械维护"
		rarity = "精良"
	record_buff(kind, title, rarity, item.get("color", Display.CYAN), {
		"watts": watts, "dmg_pct": dmg * 100.0, "rate_pct": (rate - 1.0) * 100.0,
		"max_hp": hp, "max_armor": armor, "armor_delay_delta": delay_delta,
		"heal_total": heal, "move_pct": move * 100.0,
		"dash_cd_pct": (dash_factor - 1.0) * 100.0, "skill_cd_pct": (cd - 1.0) * 100.0,
		"lifesteal": steal, "hp_dmg_per_10": conversion, "hp_spent": cost
	})

func buy_shop_item(index: int) -> bool:
	if phase != "shop" or index < 0 or index >= shop_stock.size():
		return false
	var it: Dictionary = shop_stock[index]
	if bool(it.sold):
		return false
	var price: int = int(it.price)
	var min_hp := ShopRoom.required_hp(it)
	if player_hp < min_hp:
		shop_speech = "血契超频需 ≥ %d HP，交易后须保留至少 %d HP。" % [ceili(min_hp), ceili(float(it.min_hp_after))]
		play_sfx("deny", 1.0, 90)
		spawn_popup(Vector2(it.pos), "需 ≥ %d HP" % ceili(min_hp), Display.RED, 12)
		return false
	var k: String = String(it.kind)
	if k == "hp_to_dmg":
		if titan_stack_count() >= Roster.TITAN_MAX_STACKS:
			shop_speech = "「泰坦血怒」已达本局上限（%d/%d），无法继续叠加。" % [Roster.TITAN_MAX_STACKS, Roster.TITAN_MAX_STACKS]
			play_sfx("deny", 1.0, 90)
			spawn_popup(Vector2(it.pos), "血怒上限 5/5!", Display.RED, 12)
			return false
		var req_max := ShopRoom.required_max_hp(it)
		if player_max_hp < req_max:
			shop_speech = "生命上限不足（需 ≥ %d，献祭 30 上限后须保留至少 10 上限）。" % ceili(req_max)
			play_sfx("deny", 1.0, 90)
			spawn_popup(Vector2(it.pos), "需上限 ≥ %d" % ceili(req_max), Display.RED, 12)
			return false
	if k == "blueprint":
		# v8.0：黑市商摊严禁售卖试制芯片，仅左下「✦ 试制制作台」开放合成！
		shop_speech = "试制芯片仅在左下「✦ 试制制作台」合成，黑市货架不直接售卖哦~"
		play_sfx("deny", 1.0, 90)
		spawn_popup(Vector2(it.pos), "请至左侧试制制作台!", Display.IRIS, 12)
		return false
	if credits < price:
		shop_speech = "信用点还差 %d G 呢，多击破精英机能拿双倍赏金哦~" % (price - credits)
		play_sfx("deny", 1.0, 90)
		spawn_popup(Vector2(it.pos), "信用点不足!", Display.RED, 12)
		return false
	credits -= price
	it.sold = true
	shop_buys += 1
	var conv_gold := 0
	match k:
		"medkit", "armor_dmg", "shield_cap", "watts", "dmg", "rate", "cd", "hp_to_dmg", "blood_pact", "endless_core", "endless_reactor":
			_apply_buff(it)
		"wildcard_core":
			var wres: Dictionary = grant_wildcard_or_gold(int(it.get("wildcards", 1)), Vector2(it.pos), false)
			conv_gold = int(wres.gold)
		"flight_part", "gun_part":
			var p_name: String = String(it.part)
			var gres: Dictionary = grant_module_or_gold(p_name, Vector2(it.pos), false)
			conv_gold = int(gres.gold)
	play_sfx("buy", 1.0, 70)
	refresh_shop_advisor()
	if conv_gold > 0:
		shop_speech = "「%s」你已凑满上限啦，已自动为你折现返还 +%dG 信用点！" % [String(it.name), conv_gold]
		announce("✓ 已购「%s」，已自动折算为 +%dG 信用点！" % [it.name, conv_gold], 2.5)
	else:
		shop_speech = "成交！已购入「%s」，快去左侧改装台试试威力吧~" % String(it.name)
		spawn_popup(Vector2(it.pos), "购入 %s!" % String(it.name), Display.GOLD, 13)
	if ripples.size() < budget.effective_max_ripples():
		ripples.append({"p": Vector2(it.pos), "life": 0.32, "max_life": 0.32, "radius": 52.0, "color": Display.GOLD})
	return true

func refresh_shop_stock() -> bool:
	if phase != "shop":
		return false
	if credits < shop_refresh_cost:
		shop_speech = "刷新货架需要 %d G，手头有点紧呀~" % shop_refresh_cost
		play_sfx("deny", 1.0, 90)
		return false
	credits -= shop_refresh_cost
	if shop_refresh_cost == 0:
		shop_refresh_cost = 8
	elif shop_refresh_cost == 8:
		shop_refresh_cost = 12
	elif shop_refresh_cost == 12:
		shop_refresh_cost = 18
	else:
		shop_refresh_cost += 8
	shop_stock = ShopRoom.build_stock(board, rng, wave, bonus_bps_unlocked, campaign_max_waves(), titan_stack_count(), player_max_hp)
	refresh_shop_advisor()
	shop_speech = "刚从星港调来一批新货，快看看有没有合眼缘的！"
	play_sfx("buy", 1.16, 70)
	spawn_popup(ShopRoom.REFRESH_POS, "货架已刷新!", Display.CYAN, 13)
	return true

func execute_room_target(target: Dictionary) -> bool:
	if target.is_empty():
		return false
	var is_shop_room := (phase == "shop")
	match String(target.kind):
		"workbench":
			return_to_shop = is_shop_room
			return_to_hub = not is_shop_room
			enter_intermission()
			return true
		"forge_station":
			return open_shop_forge()
		"portal":
			if not board.can_fire():
				shop_speech = "你的武器当前电力过载了，先去左侧改装台调一下再出发吧！"
				announce("当前电力过载！请先走近左侧「🔧 武器改装台」调整配置", 2.0)
				play_sfx("deny", 1.0, 90)
				return false
			if not reward_claimed and not reward_choices.is_empty() and not portal_warned:
				portal_warned = true
				announce("地上还有未拾取的战利品（3选1）！走近拾取，或再次交互直接出发", 2.4)
				play_sfx("ui", 1.1, 80)
				return false
			start_wave(wave + 1)
			return true
		"loot":
			claim_reward(int(target.index))
			return true
		"item":
			return buy_shop_item(int(target.index))
		"refresh":
			return refresh_shop_stock()
	return false

func try_room_click(mp: Vector2) -> bool:
	var is_shop_room := (phase == "shop")
	# 修复商店 Bug：点击底部说明卡（含「[F / 点击] 购买 / 拾取此项 / 刷新」按钮）直接执行当前最近可交互目标，绝不走火！
	if ShopRoom.FOCUS_CARD_RECT.has_point(mp):
		var near_t: Dictionary = ShopRoom.nearest_interactable(pilot, shop_stock, shop_refresh_cost, is_shop_room, reward_choices, reward_claimed)
		latch_fire_release()
		if not near_t.is_empty():
			execute_room_target(near_t)
		return true
	var target: Dictionary = ShopRoom.clicked_interactable(mp, shop_stock, is_shop_room, reward_choices, reward_claimed)
	if target.is_empty():
		return false
	latch_fire_release()
	if ShopRoom.is_target_in_range(pilot, target, is_shop_room):
		execute_room_target(target)
		return true
	# 严格靠近交互：远处点击不远程触发也不走火，亮起指引光环提醒走近！
	interact_ping_pos = Vector2(target.get("pos", mp))
	interact_ping_t = 1.1
	play_sfx("deny", 1.0, 90)
	spawn_popup(interact_ping_pos, "请走近交互!", Display.GOLD, 12)
	announce("距离过远！请走到「%s」附近再点击或按 F 交互" % String(target.get("label", "设施")), 1.8)
	return true

func interact_shop() -> void:
	var is_shop_room := (phase == "shop")
	var target: Dictionary = ShopRoom.nearest_interactable(pilot, shop_stock, shop_refresh_cost, is_shop_room, reward_choices, reward_claimed)
	if target.is_empty():
		announce("附近没有可交互设施，请走近战利品、改装台、商品或传送门！", 1.6)
		play_sfx("deny", 0.95, 90)
		return
	execute_room_target(target)

func campaign_max_waves() -> int:
	if diff_data is Dictionary and diff_data.has("max_waves"):
		return int(diff_data.max_waves)
	return MAX_WAVES

func is_boss_wave(w: int) -> bool:
	var mw := campaign_max_waves()
	if endless_mode:
		return w > mw and ((w - mw) % 5 == 0)
	return Roster.is_campaign_boss_wave(w, mw)

func is_midboss_wave(w: int) -> bool:
	return w >= 3 and not is_boss_wave(w) and (w % 3 == 0)

func pick_endless_boss_id() -> String:
	var pool := Roster.BOSS_ARCHETYPES.keys()
	pool.erase(last_boss_id)
	return pool[rng.randi_range(0, pool.size() - 1)]

# 预告和实际出场共享一次抽签。查看面板不会重抽或改写上一位首领。
func boss_id_for_wave(w: int) -> String:
	if w > campaign_max_waves() and is_boss_wave(w):
		if _reserved_boss_wave != w:
			_reserved_boss_wave = w
			_reserved_boss_id = pick_endless_boss_id()
		return _reserved_boss_id
	return vanguard_boss_id if w < campaign_max_waves() and is_boss_wave(w) else campaign_boss_id

# 只渐进应用难度增量。波次自身的成长和无尽上限保持独立。
func diff_wave_ramp(w: int) -> float:
	var level := int(diff_data.level)
	if level <= 1 or w >= 4:
		return 1.0
	var index := maxi(1, w) - 1
	if level >= 5:
		return [0.82, 0.92, 1.00][index]
	if level == 4:
		return [0.65, 0.82, 0.95][index]
	return [0.45, 0.70, 0.90][index]

func endless_tier(w := -1) -> int:
	var target_w := wave if w < 0 else w
	var endless_n := maxi(0, target_w - campaign_max_waves())
	return endless_n / 6

func _is_milestone() -> bool:
	var n := wave - campaign_max_waves()
	return endless_mode and n > 0 and n % 6 == 0

func _endless_scale(base: float, cap: float) -> float:
	base = lerpf(1.0, base, diff_wave_ramp(wave))
	var n := maxi(0, wave - campaign_max_waves())
	return minf(cap, lerpf(base, cap, 1.0 - pow(0.95, n)))

func eff_enemy_speed_mult() -> float:
	return minf(2.15, _endless_scale(diff_data.enemy_speed_mult, 1.80) * (1.0 + 0.04 * endless_tier()))

func eff_enemy_fire_mult() -> float:
	return minf(2.45, _endless_scale(diff_data.enemy_fire_mult, 2.05) * (1.0 + 0.04 * endless_tier()))

func eff_enemy_dmg_mult() -> float:
	# 同时上移渐近曲线的起点与上限。
	return minf(2.80, _endless_scale(diff_data.enemy_dmg_mult, 2.20) + 0.08 * endless_tier())

func apply_tech_bonuses(pdata: Dictionary) -> void:
	tech_bonuses = TechTree.compute_bonuses(pdata)
	var add_w := int(tech_bonuses.bonus_watts)
	if add_w > 0:
		bonus_watts += add_w
		board.bonus_watts = bonus_watts
		record_buff("tech_watts", "科技树 · 供电研发", "局外科技", Display.MINT, {"watts": add_w})
	var add_arm := float(tech_bonuses.bonus_armor)
	if add_arm > 0.0:
		player_max_armor += add_arm
		player_armor = player_max_armor
		record_buff("tech_armor", "科技树 · 复合镀层", "局外科技", Display.CYAN, {"max_armor": add_arm})
	var add_hp := float(tech_bonuses.bonus_hp)
	if add_hp > 0.0:
		player_max_hp += add_hp
		player_hp = player_max_hp
		record_buff("tech_hp", "科技树 · 生机舱", "局外科技", Display.RED, {"max_hp": add_hp})
	var del_d := float(tech_bonuses.regen_delay_delta)
	if del_d < 0.0:
		armor_regen_delay_bonus += absf(del_d)
		record_buff("tech_regen", "科技树 · 极速回充", "局外科技", Display.CYAN, {"armor_delay_delta": del_d})
	tech_heal_mult = 1.0 + float(tech_bonuses.heal_mult_bonus)
	tech_break_nova = bool(tech_bonuses.break_nova)
	tech_free_shop_refresh = bool(tech_bonuses.free_shop_refresh)
	tech_start_skill_energy = float(tech_bonuses.start_skill_energy)
	tech_bonus_capacity = int(tech_bonuses.bonus_capacity)
	tech_skill_branch = tech_bonuses.skill_branch.duplicate()
	tech_skill_mastery = tech_bonuses.get("skill_mastery", {"vanguard": 1.0, "prism": 1.0, "striker": 1.0}).duplicate()

var _forced_special_id := ""

func start_special_wave(w: int, forced_id := "") -> void:
	ArenaWave.start_special_wave(self, w, forced_id)

func _pick_special_stage(w: int) -> Dictionary:
	return ArenaWave._pick_special_stage(self, w)

func start_wave(w: int) -> void:
	ArenaWave.start_wave(self, w)

func spawn_mirrors(w: int) -> void:
	ArenaWave.spawn_mirrors(self, w)

func _make_prop(kind: String, pos: Vector2, idx_seed: int) -> Dictionary:
	return ArenaWave._make_prop(self, kind, pos, idx_seed)

func spawn_tactical_props(w: int) -> void:
	ArenaWave.spawn_tactical_props(self, w)

func setup_sector_event(w: int) -> void:
	ArenaWave.setup_sector_event(self, w)

const TERRAIN_NAMES := [
	"双翼掩体堡", "十字断墙街区", "斜向棱镜走廊", "双核环形岛", "残垣散柱阵",
	"太极旋臂阵", "俄罗斯方块·断层", "回字核心井", "琴键韵律阵", "星门菱阵"
]

# 坐标为相对场地中心的块中心。相接的矩形组成整面墙，独立掩体间留出通道。
func _cover(x: float, y: float, width: float, height: float) -> void:
	var size := Vector2(width, height)
	obstacles.append(Rect2(FIELD.get_center() + Vector2(x, y) - size * 0.5, size))

func build_obstacles(w: int) -> void:
	ArenaWave.build_obstacles(self, w)

func _build_terrain() -> void:
	ArenaWave._build_terrain(self)

func free_spawn_pos(min_x: float, max_x: float, radius: float) -> Vector2:
	return ArenaWave.free_spawn_pos(self, min_x, max_x, radius)

func make_enemy(kind: String, pos: Vector2, elite_mod := "") -> Dictionary:
	return ArenaWave.make_enemy(self, kind, pos, elite_mod)

func queue_portal(kind: String, pos: Vector2, delay := 0.9, elite_mod := "") -> void:
	ArenaWave.queue_portal(self, kind, pos, delay, elite_mod)

# 保留原来的固定精英名额，在剩余位置补足每阶 8 个百分点的期望增量。
func _extra_elite_chance(w: int, count: int, guaranteed: int) -> float:
	if not endless_mode or endless_tier(w) == 0 or count <= guaranteed:
		return 0.0
	var base := float(guaranteed) / count
	return clampf((minf(0.72, base + 0.08 * endless_tier(w)) - base) / (1.0 - base), 0.0, 1.0)

func spawn_wave_enemies(w: int) -> void:
	ArenaWave.spawn_wave_enemies(self, w)

func remaining_enemy_count() -> int:
	return enemies.size() + spawn_portals.size() + pending_spawns.size()

func announce(text: String, duration := 2.0) -> void:
	banner_text = text
	banner_timer = duration

# 保留共用面板调用接口，战役中的星弧型号由机师固定。
func switch_weapon(_index: int) -> void:
	pass

func refresh_advisor() -> void:
	advisor_brief = Advisor.recommend(board, wave + 1, blueprints, hp_total_ratio(), campaign_max_waves(), boss_id_for_wave(wave + 1))

func apply_advisor_plan() -> void:
	if phase != "intermission":
		return
	if not is_predict_unlocked():
		var need := maxi(1, Profile.PREDICT_UNLOCK_COUNT - unlocked_module_count())
		tip = "AI 一键参谋需先解锁满 14 枚模块（还差 %d 枚），先享受亲手拼装乐趣，或主界面输入作弊码 chara 全开！" % need
		play_sfx("deny", 1.0, 90)
		return
	if advisor_brief.is_empty():
		refresh_advisor()
	var snap: Dictionary = advisor_brief.get("snapshot", {})
	if snap.is_empty():
		return
	var tx: Dictionary = board.apply_transaction(func(bd): bd.restore(snap))
	if tx.ok:
		undo_snapshot = tx.before
		plan = board.compile_plan()
		ammo = mini(ammo, plan.capacity)
		if tutorial_mode:
			tutorial.modified_weapon = true
		refresh_advisor()
		tip = "已应用 AI 战术参谋方案（功耗 %d / %d W，可随时一键撤销）。" % [board.power(), board.limit()]
	else:
		budget.record_rollback(tx.error)
		tip = "参谋方案未通过沙盒校验并已自动回滚：" + tx.error

func undo_last_build() -> void:
	overload_esc_warned = false
	if phase != "intermission":
		return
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
	refresh_advisor()
	tip = "已按事务快照回滚至上一次配装。"

func _clear_test_bay() -> void:
	_clear_obstacle_hits()
	stop_beam()
	beam.reset()
	fade_paths.clear()
	fade_t = 0.0
	shots.clear()
	events.reset()
	dummy_effects.clear()
	enemies.clear()
	obstacles.clear()
	mirrors.clear()
	popups.clear()
	pylons.clear()
	pylon_beams.clear()
	slash_trails.clear()
	skill_domes.clear()
	skill_vortexes.clear()
	dash_ghosts.clear()
	bursts.clear()
	sparks.clear()
	ripples.clear()
	proc_wait.clear()
	pending_burns.clear()
	plan = board.compile_plan()
	ammo = plan.capacity
	fuel_used = 0.0
	reload_left = 0.0
	cooldown = 0.0

func _restore_pre_bench_state() -> void:
	if _saved_bench_state.is_empty():
		return
	skill_energy = float(_saved_bench_state.get("skill_energy", skill_energy))
	dash_cd = float(_saved_bench_state.get("dash_cd", 0.0))
	dash_t = 0.0
	overdrive_t = float(_saved_bench_state.get("overdrive_t", 0.0))
	_saved_bench_state = {}

func _leave_bench_cleanup() -> void:
	_clear_test_bay()
	_restore_pre_bench_state()

func modify(action: String) -> void:
	if phase != "intermission":
		return
	if action.begins_with("weapon:") or not tutorial_allows_bench_action(action):
		return
	overload_esc_warned = false
	if is_instance_valid(panel_node):
		panel_node.cancel_drag()
	stop_beam()
	tip = ""
	board.reason = ""
	var slot := selected_gun if inside else selected
	if action.begins_with("core:"):
		board.core = int(action.get_slice(":", 1))
	elif action.begins_with("slot:"):
		var i := int(action.get_slice(":", 1))
		if inside:
			selected_gun = i
		elif i == 0:
			inside = true
			return
		else:
			selected = i
	elif action.begins_with("gpart:"):
		var gpart := action.get_slice(":", 1)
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
				tip = "✦ 触发回路共振：【%s】（%s）！" % [String(rn_d.name), String(rn_d.short)]
				play_sfx("combo", 1.15, 60)
			elif String(gres.action) == "swapped":
				tip = "已自动替换为「%s」：%s" % [gpart, board.HELP[gpart]]
			else:
				tip = "已自动装入%s「%s」：%s" % [board.SECTIONS[selected_gun / 3], gpart, board.HELP[gpart]]
	elif action.begins_with("fpart:"):
		var fpart := action.get_slice(":", 1)
		var prev_fn: int = plan.get("resonances", []).size()
		var placed: int = tutorial_expected_slot()
		if placed < 0:
			placed = board.smart_append_flight_part(fpart, selected)
		elif not board.equip(false, placed, fpart):
			placed = -1
		if placed >= 1:
			var next_e: int = board.next_open_flight_slot(-1)
			selected = next_e if next_e >= 1 else placed
			var np_f: Dictionary = board.compile_plan()
			if np_f.get("resonances", []).size() > prev_fn:
				var rf_new: Dictionary = np_f.resonances[-1]
				tip = "✦ 触发回路共振：【%s】（%s）！" % [String(rf_new.name), String(rf_new.short)]
				play_sfx("combo", 1.15, 60)
			else:
				tip = "已将「%s」接入第 %d 格：%s" % [fpart, placed, board.HELP[fpart]]
	elif action.begins_with("part:"):
		var part := action.get_slice(":", 1)
		var prev_res_n: int = plan.get("resonances", []).size()
		if board.equip(inside, slot, part):
			var new_p: Dictionary = board.compile_plan()
			if new_p.get("resonances", []).size() > prev_res_n:
				var r_new: Dictionary = new_p.resonances[-1]
				tip = "✦ 触发回路共振：【%s】（%s）！" % [String(r_new.name), String(r_new.short)]
				play_sfx("combo", 1.15, 60)
			else:
				tip = board.HELP[part]
			# 引导关改装体验优化：装完一枚芯片自动跳到下一个空槽，连续两次点击即可轻松搭出「分裂→索敌」共振！
			if return_to_tutorial and not inside:
				var nxt_e: int = board.grid.find("", 1)
				if nxt_e >= 1:
					selected = nxt_e
	else:
		match action:
			"open", "tab:inner": inside = true
			"back", "tab:outer": inside = false
			"play", "pause":
				if board.can_fire():
					if return_to_shop or return_to_hub:
						var back_shop := return_to_shop
						return_to_shop = false
						return_to_hub = false
						phase = "shop" if back_shop else "hub"
						_refill_armor()
						inside = false
						editing = false
						latch_fire_release()
						_leave_bench_cleanup()
						pilot = Vector2(318, 396)
						if is_instance_valid(panel_node):
							panel_node.visible = false
						if back_shop:
							refresh_shop_advisor()
						if is_instance_valid(sfx):
							sfx.set_bgm("saferoom", 0.90)
						return
					if return_to_tutorial:
						return_to_tutorial = false
						tutorial.bench_open = false
						phase = "combat"
						inside = false
						editing = false
						latch_fire_release()
						_leave_bench_cleanup()
						obstacles = saved_tut_obs.duplicate()
						pilot = saved_tut_pilot
						# 同一帧再按 Tab 也不能重新打开改装台。
						if tutorial_mode and tutorial.stage == 2:
							tutorial.step(self, 0.0)
						if is_instance_valid(panel_node):
							panel_node.visible = false
						if is_instance_valid(sfx):
							sfx.set_bgm("fight_1", 0.80)
						return
					start_wave(wave + 1)
					return
				tip = "当前电力过载，无法继续出发！"
			"roll":
				undo_snapshot = board.snapshot()
				board.random_build(inside)
			"predict":
				var goal_id := current_predict_goal()
				if apply_predict_goal(goal_id):
					predict_goal_idx = (predict_goal_idx + 1) % Circuit.PREDICT_GOALS.size()
				return
			"core":
				board.core = (board.core + 1) % board.CORE_NAMES.size()
				tip = board.CORE_DESCS[board.core]
			"upgrade":
				if board.upgrade(inside, slot):
					tip = "已升级为 Ⅱ 级。" if board.upgraded(inside, slot) else "已还原为 Ⅰ 级。"
			"power":
				tip = "实战关卡中无法开启无限电力，请切换核心或调整配装。"
			"clear":
				undo_snapshot = board.snapshot()
				board.clear_layer(inside)
				if not inside:
					selected = 1
				tip = "已清空当前层，可自由重搭（点「↩ 撤销」可还原）。"
			"rotate":
				if not inside:
					board.rotate_slot(selected)
			"remove": board.equip(inside, slot, "")
	plan = board.compile_plan()
	ammo = mini(ammo, plan.capacity)
	if tutorial_mode and (action.begins_with("part:") or action.begins_with("fpart:") or action.begins_with("gpart:") or action in ["predict", "roll", "upgrade", "core"]):
		tutorial.modified_weapon = true
	refresh_advisor()
	if board.reason != "":
		tip = board.reason

func apply_predict_goal(goal_id: String) -> bool:
	if phase != "intermission":
		return false
	if not is_predict_unlocked():
		var need_p := maxi(1, Profile.PREDICT_UNLOCK_COUNT - unlocked_module_count())
		tip = "再解锁 %d 枚模块后开启多目标 AI 智能预测（先体验亲手组装乐趣，或主界面输入作弊码 chara 全开）！" % need_p
		play_sfx("deny", 1.0, 90)
		return false
	for gi in Circuit.PREDICT_GOALS.size():
		if String(Circuit.PREDICT_GOALS[gi].id) == goal_id:
			predict_goal_idx = gi
			break
	undo_snapshot = board.snapshot()
	var res: Dictionary = board.predict_best(blueprints, goal_id, wave + 1 >= 3)
	plan = board.compile_plan()
	ammo = plan.capacity
	fuel_used = 0.0
	reload_left = 0.0
	if tutorial_mode:
		tutorial.modified_weapon = true
	refresh_advisor()
	var extra_c := (" · 含「%s」" % res.custom) if res.custom != "" else ""
	tip = "AI 预测【%s】%s：评分 %.0f（%d/%dW）· Ctrl+Z 撤销" % [res.goal_label, extra_c, res.score, res.power, res.limit]
	play_sfx("combo", 1.06, 60)
	return true

func reward_card_rect(i: int) -> Rect2:
	return Rect2(142 + i * 342, 206, 312, 318)

func recommended_goal_idx_for_wave(next_w: int) -> int:
	if is_boss_wave(next_w):
		return 0 # 极限爆发打 Boss
	if is_midboss_wave(next_w):
		return 1 # 绕柱追猎克制指挥官与掩体护卫
	if next_w == 2 or next_w == 4:
		return 2 # 群怪清场
	return 3 # 轻快续航

func res_guide_btn() -> Rect2:
	return Rect2(544, 348, 110, 26)

func undo_btn() -> Rect2:
	return Rect2(662, 348, 86, 26)

func predict_goal_btn(i: int) -> Rect2:
	return Rect2(60 + i * 174, 384, 166, 50)

func next_wave_button() -> Rect2:
	return Rect2(256, 602, 296, 50)

func style_button(i: int) -> Rect2:
	return predict_goal_btn(i)

func intermission_forge_btn() -> Rect2:
	return Rect2(620, 14, 142, 34)

func guide_bar_rect() -> Rect2:
	if phase == "intermission":
		return Rect2(46, 680, 716, 34)
	return Rect2(226, 636, 828, 48)

func guide_dismiss_btn() -> Rect2:
	var b := guide_bar_rect()
	return Rect2(b.end.x - 94, b.position.y + (b.size.y - 26) * 0.5, 84, 26)

func end_button(i: int) -> Rect2:
	if phase == "victory":
		return Rect2(292 + i * 240, 566, 218, 46)
	return Rect2(416 + i * 236, 566, 212, 46)

func enter_endless_mode() -> void:
	endless_mode = true
	enter_hub(false, true)

func build_debrief(won: bool) -> void:
	debrief_report = Advisor.debrief({
		"total_damage": total_damage, "run_time": run_time,
		"laser_damage": laser_damage, "proj_damage": proj_damage, "skill_damage": skill_damage,
		"skills_used": skills_used, "dashes_used": dashes_used,
		"condensed": total_condensed, "ema_ms": budget.ema_ms, "peak_ms": budget.peak_ms,
		"peak_shots": peak_shots_run, "peak_beams": peak_beams_run, "throttle_trips": budget.throttle_trips
	}, board, won, wave, int(diff_data.level), campaign_max_waves())
	if not skip_profile_save and DisplayServer.get_name() != "headless":
		var rec := Profile.record_run({
			"won": won, "wave": wave, "diff_level": int(diff_data.level),
			"avg_dps": float(debrief_report.get("avg_dps", 0.0)), "kills": kills,
			"grade": String(debrief_report.get("grade", "B")),
			"condensed": total_condensed, "resonances": plan.get("resonances", []).size(),
			"skills_used": skills_used, "dashes_used": dashes_used,
			"shop_buys": shop_buys, "special_clears": special_clears
		}, profile_path)
		newly_unlocked_achs = rec.newly_unlocked
		last_shards_earned = int(rec.get("shards_earned", 0))
	else:
		last_shards_earned = TechTree.calc_run_shards({"won": won, "wave": wave, "diff_level": int(diff_data.level), "special_clears": special_clears})
	last_shards_earned += milestone_shards

func dash_cooldown_max() -> float:
	var base := 1.20 if String(char_data.get("id", "")) == "striker" else 1.55
	var hyper := 0.50 if (phase == "combat" and String(special_stage.get("id", "")) == "hyper_rush") else 1.0
	return maxf(0.45, base * dash_cd_mult * hyper)

func add_shake(amount: float) -> void:
	if shake_enabled:
		shake_trauma = minf(1.0, shake_trauma + amount)

func add_blast_shake(amount := 0.08) -> void:
	# 爆炸专用防叠加柔化抖动：独立开关控制 + 0.18s 冷却门控 + 0.24 上限，多弹同爆绝不剧烈狂抖
	if not shake_enabled or not blast_shake_enabled:
		return
	if blast_shake_cd > 0.0:
		return
	blast_shake_cd = 0.18
	shake_trauma = minf(maxf(shake_trauma, 0.24), shake_trauma + amount)

func play_sfx(kind: String, pitch := 1.0, gap_ms := 40) -> void:
	if is_instance_valid(sfx):
		sfx.play(kind, pitch, gap_ms)

func trigger_dash(move_vec := Vector2.ZERO) -> bool:
	if phase == "combat" and not tutorial_allows_combat_action("dash"):
		return false
	if phase == "intermission" and tutorial_bench_locked():
		return false
	if phase not in ["combat", "intermission"] or dash_cd > 0.0 or dash_t > 0.0:
		return false
	dash_dir = move_vec.normalized() if move_vec.length_squared() > 0.01 else aim.normalized()
	if dash_dir.is_zero_approx():
		dash_dir = Vector2.RIGHT
	dash_t = 0.15
	dash_cd = dash_cooldown_max()
	dash_ghost_tick = 0.0
	invuln = maxf(invuln, 0.24)
	dash_ghosts.append({"p": pilot, "angle": aim.angle(), "life": 0.22, "max_life": 0.22})
	dashes_used += 1
	if ripples.size() < budget.effective_max_ripples():
		ripples.append({"p": pilot, "life": 0.22, "max_life": 0.22, "radius": 34.0, "color": char_data.accent})
	play_sfx("dash", 1.05 if String(char_data.get("id", "")) == "striker" else 1.0, 50)
	return true

func skill_cooldown_max() -> float:
	var base_cd: float = float(char_data.get("skill_cd", 9.0))
	return maxf(base_cd / 3.0, base_cd * skill_cd_mult)

# 武器赋能主动技：当前改装武器的综合 DPS、射速、回路羁绊与战术词条（暴击/穿甲/链雷/爆炸/反弹）同步强化角色主动技！
func weapon_skill_profile() -> Dictionary:
	return ArenaSkills.weapon_skill_profile(self)

# 两档实算值同时驱动施放和 I 面板，避免展示值与实际射程/规模分离。
func _skill_tier(oc: bool, scale: float, reach: float, splits: int) -> Dictionary:
	return ArenaSkills._skill_tier(self, oc, scale, reach, splits)

func _skill_shot(sp: Dictionary, distance: float, life: float) -> Dictionary:
	return ArenaSkills._skill_shot(self, sp, distance, life)

func active_skill_info() -> Dictionary:
	return ArenaSkills.active_skill_info(self)

func _skill_dome_bullet_mult(pt: Vector2) -> float:
	return ArenaSkills._skill_dome_bullet_mult(self, pt)

func advance_skill_effects(dt: float) -> void:
	ArenaSkills.advance_skill_effects(self, dt)

func _notify_skill_ready(tier := 2) -> void:
	ArenaSkills._notify_skill_ready(self, tier)

func add_skill_energy(delta: float, allow_notify := true) -> void:
	ArenaSkills.add_skill_energy(self, delta, allow_notify)

func trigger_skill() -> bool:
	return ArenaSkills.trigger_skill(self)

func settings_menu_btn(i: int) -> Rect2:
	return ArenaInput.settings_menu_btn(self, i)

func settings_handbook_btn() -> Rect2:
	return ArenaInput.settings_handbook_btn(self)

func settings_handbook_stage() -> Rect2:
	return ArenaInput.settings_handbook_stage(self)

func settings_handbook_back_btn() -> Rect2:
	return ArenaInput.settings_handbook_back_btn(self)

func settings_pref_back_btn() -> Rect2:
	return ArenaInput.settings_pref_back_btn(self)

func settings_btn(i: int) -> Rect2:
	return ArenaInput.settings_btn(self, i)

func settings_bgm_btn() -> Rect2:
	return ArenaInput.settings_bgm_btn(self)

func settings_combat_bgm_btn() -> Rect2:
	return ArenaInput.settings_combat_bgm_btn(self)

func settings_blast_shake_btn() -> Rect2:
	return ArenaInput.settings_blast_shake_btn(self)

func settings_bgm_vol_btn(is_plus: bool) -> Rect2:
	return ArenaInput.settings_bgm_vol_btn(self, is_plus)

func resonance_mods() -> Dictionary:
	return Circuit.resonance_mods(plan.get("resonances", []))

func claim_reward(index: int) -> void:
	if not (phase in ["hub", "shop", "reward"]) or reward_claimed or index < 0 or index >= reward_choices.size():
		return
	_settle_build_pity()
	var choice: Dictionary = reward_choices[index]
	var was_legacy_reward := (phase == "reward")
	var drop_pos: Vector2 = pilot
	if phase in ["hub", "shop"]:
		var spots: Array = ShopRoom.loot_spots(phase == "shop")
		if index < spots.size():
			drop_pos = Vector2(spots[index])
	var conv_gold := 0
	var converted_parts := PackedStringArray()
	match choice.kind:
		"hp_to_dmg":
			var req_max_r := ShopRoom.required_max_hp(choice)
			if titan_stack_count() >= Roster.TITAN_MAX_STACKS:
				credits += 40
				conv_gold = 40
				announce("✓ 「泰坦血怒」已达上限（5/5），已自动折算为 +40G！", 2.4)
			elif player_max_hp < req_max_r:
				announce("生命上限不足（需 ≥ %d），无法承受泰坦血怒献祭！" % ceili(req_max_r), 2.4)
				play_sfx("deny", 1.0, 90)
				return
			else:
				_apply_buff(choice)
		"overclock", "power_cell", "armor_kit", "vamp_relic", "capacitor", "endless_core", "endless_reactor":
			_apply_buff(choice)
		"flight_pack", "gun_and_heal":
			for p in choice.parts:
				var gres := grant_module_or_gold(String(p), drop_pos)
				if gres.converted:
					converted_parts.append(p)
					conv_gold += int(gres.gold)
			if choice.kind == "gun_and_heal":
				_apply_buff(choice)
		"wildcard_core":
			var w_res := grant_wildcard_or_gold(int(choice.get("wildcards", 1)), drop_pos, false)
			conv_gold += int(w_res.gold)
			credits += int(choice.get("bonus_gold", 10))
		"blueprint":
			var bres: Dictionary = grant_blueprint_or_gold(choice.spec, drop_pos)
			conv_gold += int(bres.gold)
	reward_claimed = true
	reward_choices.clear()
	play_sfx("buy", 1.12, 60)
	if was_legacy_reward:
		enter_hub(wave % 3 == 0, false)
	else:
		spawn_popup(drop_pos, "获得 %s!" % String(choice.title), choice.color, 13)
		if ripples.size() < budget.effective_max_ripples():
			ripples.append({"p": drop_pos, "life": 0.34, "max_life": 0.34, "radius": 58.0, "color": choice.color})
		if conv_gold == 0:
			announce("✓ 已拾取战利品「%s」！可去左侧改装台调枪或右侧传送门出发" % choice.title, 2.3)
		if phase == "shop":
			refresh_shop_advisor()
	if conv_gold > 0:
		var title: String = choice.spec.name if choice.has("spec") else "、".join(converted_parts)
		announce("✓ 「%s」重复或已满，已自动折算为 +%dG 信用点！" % [title, conv_gold], 2.5)

func enter_intermission() -> void:
	_saved_bench_state = {
		"skill_energy": skill_energy,
		"dash_cd": dash_cd,
		"overdrive_t": overdrive_t
	}
	overload_esc_warned = false
	tutorial_test_fired = false
	phase = "intermission"
	inside = false
	editing = true
	undo_snapshot = {}
	pylons.clear()
	pylon_beams.clear()
	slash_trails.clear()
	skill_domes.clear()
	skill_vortexes.clear()
	overdrive_t = 0.0
	latch_fire_release()
	if is_instance_valid(sfx):
		sfx.set_bgm("")
	if is_instance_valid(panel_node):
		panel_node.cancel_drag()
		panel_node.visible = true
	tip = ""
	plan = board.compile_plan()
	setup_intermission_test_bay()
	refresh_advisor()

func install_blueprint(bp_index: int) -> void:
	if bp_index < 0 or bp_index >= blueprints.size():
		return
	var spec: Dictionary = blueprints[bp_index]
	var target_slot := board.grid.find(Circuit.CUSTOM)
	if target_slot < 1:
		target_slot = selected if selected >= 1 else 1
	var snap := board.snapshot()
	var result := board.drop_blueprint(target_slot, spec)
	if result.ok:
		selected = target_slot
		undo_snapshot = snap
		plan = board.compile_plan()
		ammo = mini(ammo, plan.capacity)
		refresh_advisor()
		tip = "已将试制芯片「%s」装入第 %d 格！（Ctrl+Z 撤销）" % [spec.name, target_slot]
	else:
		tip = "安装失败：" + String(result.reason)

func hud_stats_btn() -> Rect2:
	return Rect2(22, 6, 260, 44)

func hud_stats_pill_btn() -> Rect2:
	return Rect2(1018, 10, 88, 36)

func intermission_stats_btn() -> Rect2:
	return Rect2(512, 14, 96, 34)

func stats_tab_btn(index: int) -> Rect2:
	return Rect2(244 + 406 * index, 76, 386, 34)

func stats_buff_page_btn(next: bool) -> Rect2:
	return Rect2(912 if next else 244, 610, 124, 38)

func _buff_pages() -> int:
	return maxi(1, ceili(float(acquired_buffs.size()) / BUFF_PAGE_SIZE))

func _stats_entry_at(mp: Vector2) -> bool:
	if phase == "intermission":
		return not tutorial_bench_locked() and intermission_stats_btn().has_point(mp)
	return phase in ["combat", "hub", "shop"] and (hud_stats_btn().has_point(mp) or hud_stats_pill_btn().has_point(mp))

func _stats_click(mp: Vector2) -> void:
	ArenaInput._stats_click(self, mp)

func stats_close_btn() -> Rect2:
	return Rect2(546, 610, 188, 38)

func get_player_stats_snapshot() -> Dictionary:
	var rmod: Dictionary = resonance_mods()
	var owned_gun_n := 0
	for gp in Circuit.GUN_PARTS:
		if int(board.owned.get(gp, 0)) > 0:
			owned_gun_n += 1
	var eff_dmg_mult := effective_damage_mult() * float(rmod.dmg)
	var eff_rate := fire_rate_bonus
	var eff_reload := float(plan.reload) * float(char_data.reload_mult) * float(rmod.reload)
	var eff_interval := float(plan.interval) / maxf(0.4, eff_rate)
	var ray_n: int = plan.rays.size() * (2 if plan.tone == "dual" else 1)
	var crit_p: float = float(plan.get("crit_chance", 0.0))
	var eff_dps := (float(plan.dps) * float(ray_n) * eff_dmg_mult * eff_rate * (1.0 + crit_p * 0.75)) if plan.laser else ((float(plan.damage) * eff_dmg_mult * float(ray_n) * (1.0 + crit_p * 0.75)) / maxf(0.08, eff_interval))
	var sp: Dictionary = weapon_skill_profile()
	var entries := get_buff_entries()
	var totals: Dictionary = {}
	var picks := 0
	for entry in entries:
		picks += int(entry.count)
		for key in entry.deltas:
			totals[key] = float(totals.get(key, 0.0)) + float(entry.deltas[key])
	return {
		"buff_entries": entries, "buff_total_picks": picks, "buff_totals": totals,
		"steady_state_active": is_steady_state(),
		"hp_dmg_bonus_pct": hp_to_dmg_bonus() * 100.0, "hp_dmg_per_10": hp_dmg_per_10,
		"char_name": String(char_data.name),
		"diff_name": String(diff_data.name),
		"wave": wave,
		"max_waves": campaign_max_waves(),
		"hp": player_hp,
		"max_hp": player_max_hp,
		"armor": player_armor,
		"max_armor": player_max_armor,
		"armor_regen_delay": effective_armor_regen_delay(),
		"armor_regen_wait": armor_regen_wait,
		"armor_regening": armor_regening,
		"hp_total_ratio": hp_total_ratio(),
		"move_speed": effective_move_speed(),
		"damage_mult_pct": roundi(eff_dmg_mult * 100.0),
		"fire_rate_pct": roundi(eff_rate * 100.0),
		"reload_s": snappedf(eff_reload, 0.02),
		"dash_cd_s": snappedf(dash_cooldown_max(), 0.05),
		"skill_cd_s": snappedf(skill_cooldown_max(), 0.1),
		"skill_energy": snappedf(skill_energy, 0.05),
		"skill_segments": int(floor(skill_energy + SKILL_EPSILON)),
		"skill_overcharge_count": skill_overcharge_count,
		"skill_name":"[%s] %s" % [String(active_skill_info().branch).to_upper(), String(active_skill_info().name)], "skill_sources":sp.sources, "skill_range_scale":sp.range_scale,
		"skill_basic_text":sp.skill_summary.basic.text, "skill_overcharge_text":sp.skill_summary.overcharge.text,
		"skill_dmg_scale": float(sp.dmg_scale),
		"skill_rate_scale": float(sp.rate_scale),
		"skill_traits_label": String(sp.traits_label),
		"lifesteal": lifesteal_on_kill,
		"bonus_watts": bonus_watts,
		"credits": credits,
		"wildcard_cores": wildcard_cores,
		"weapon_name": "%s · %s" % [Circuit.GUN_NAMES[board.model], "专属激光" if plan.laser else "实弹"],
		"power": board.power(),
		"limit": board.limit(),
		"core_name": board.CORE_NAMES[board.core],
		"eff_dps": snappedf(eff_dps, 0.1),
		"shot_dmg": snappedf(float(plan.damage) * eff_dmg_mult, 0.1),
		"rays": ray_n,
		"capacity": int(plan.capacity),
		"interval_s": snappedf(eff_interval, 0.02),
		"reach_px": roundi(float(plan.reach)),
		"crit_pct": roundi(crit_p * 100.0),
		"pierce": int(plan.pierce),
		"armor_pierce": int(plan.get("armor_pierce", 0)),
		"ricochet": int(plan.get("ricochet", 0)),
		"chain_lightning": int(plan.get("chain_lightning", 0)),
		"owned_gun_parts": owned_gun_n,
		"total_gun_parts": Circuit.GUN_PARTS.size(),
		"resonances": plan.get("resonances", [])
	}

func _mark_input_handled() -> void:
	ArenaInput._mark_input_handled(self)

func _show_stats(open: bool) -> void:
	ArenaInput._show_stats(self, open)

func _handle_escape() -> void:
	ArenaInput._handle_escape(self)

func _unhandled_input(event: InputEvent) -> void:
	ArenaInput.handle_input(self, event)

func push_out_of_obstacles(p: Vector2, radius: float) -> Vector2:
	var box := active_field()
	var res := p.clamp(box.position + Vector2.ONE * radius, box.end - Vector2.ONE * radius)
	for ob in obstacles:
		var rect: Rect2 = ob
		var closest := Vector2(clampf(res.x, rect.position.x, rect.end.x), clampf(res.y, rect.position.y, rect.end.y))
		var diff := res - closest
		var dist_sq := diff.length_squared()
		if dist_sq < radius * radius:
			if dist_sq > 0.0001:
				res = closest + diff.normalized() * radius
			else:
				var dl := absf(res.x - rect.position.x)
				var dr := absf(rect.end.x - res.x)
				var dt := absf(res.y - rect.position.y)
				var db := absf(rect.end.y - res.y)
				var m := minf(minf(dl, dr), minf(dt, db))
				if m == dl: res.x = rect.position.x - radius
				elif m == dr: res.x = rect.end.x + radius
				elif m == dt: res.y = rect.position.y - radius
				else: res.y = rect.end.y + radius
	return res.clamp(FIELD.position + Vector2.ONE * radius, FIELD.end - Vector2.ONE * radius)

func _advance_pylon_beams(dt: float) -> void:
	for i in range(pylon_beams.size() - 1, -1, -1):
		pylon_beams[i].life = float(pylon_beams[i].life) - dt
		if float(pylon_beams[i].life) <= 0.0:
			pylon_beams.remove_at(i)

func _physics_process(dt: float) -> void:
	if require_fire_release and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		require_fire_release = false
	var ui_modal_open: bool = settings_open or stats_open or res_guide_open or (is_instance_valid(nl_modal) and bool(nl_modal.get("is_open")))
	if is_instance_valid(sfx) and sfx.has_method("set_bgm_duck"):
		sfx.set_bgm_duck(ui_modal_open)
	if ui_modal_open:
		if settings_open and pause_confirm_t > 0.0:
			pause_confirm_t = maxf(0.0, pause_confirm_t - dt)
			if pause_confirm_t <= 0.0:
				pause_confirm = ""
		return
	elapsed += dt
	_beam_ob_hit_cd = maxf(0.0, _beam_ob_hit_cd - dt)
	for i in range(obstacle_hits.size() - 1, -1, -1):
		obstacle_hits[i].life -= dt
		if obstacle_hits[i].life <= 0.0:
			obstacle_hits.remove_at(i)
	banner_timer = maxf(0.0, banner_timer - dt)
	interact_ping_t = maxf(0.0, interact_ping_t - dt)
	transition_t = maxf(0.0, transition_t - dt)
	hurt_flash = maxf(0.0, hurt_flash - dt)
	armor_break_flash = maxf(0.0, armor_break_flash - dt)
	for m in motes:
		m.p += m.v * dt
		if not FIELD.has_point(m.p):
			m.p = Vector2(rng.randf_range(FIELD.position.x, FIELD.end.x), rng.randf_range(FIELD.position.y, FIELD.end.y))
	if phase in ["hub", "shop"]:
		dash_cd = maxf(0.0, dash_cd - dt)
		shop_dummy_flash = maxf(0.0, shop_dummy_flash - dt)
		shop_dummy_jolt = shop_dummy_jolt.lerp(Vector2.ZERO, minf(1.0, dt * 11.0))
		skill_ready_flash = maxf(0.0, skill_ready_flash - dt)
		overdrive_t = maxf(0.0, overdrive_t - dt)
		vortex_rebound_cd = maxf(0.0, vortex_rebound_cd - dt)
		siphon_oc_cd = maxf(0.0, siphon_oc_cd - dt)
		leech_mod_cd = maxf(0.0, leech_mod_cd - dt)
		# 整备安全屋与黑市允许随时按 E / 右键试放技能，并提供快速充能方便体验两档爆发
		skill_energy = minf(SKILL_ENERGY_MAX, skill_energy + 1.65 * dt)
		for i in range(slash_trails.size() - 1, -1, -1):
			slash_trails[i].life = float(slash_trails[i].life) - dt
			if float(slash_trails[i].life) <= 0.0:
				slash_trails.remove_at(i)
		advance_pylons(dt)
		advance_skill_effects(dt)
		var smove := Vector2(
			int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
		)
		if dash_t > 0.0:
			dash_t = maxf(0.0, dash_t - dt)
			pilot_moving = true
			pilot = (pilot + dash_dir * effective_move_speed() * 2.8 * dt).clamp(FIELD.position + Vector2(22, 90), FIELD.end - Vector2(22, 34))
			dash_ghosts.append({"p": pilot, "angle": aim.angle(), "life": 0.18, "max_life": 0.18})
		else:
			pilot_moving = smove.length_squared() > 0.01
			pilot = (pilot + smove.normalized() * effective_move_speed() * dt).clamp(FIELD.position + Vector2(22, 90), FIELD.end - Vector2(22, 34))
		advance_weapon(dt)
		var smouse := get_global_mouse_position()
		if FIELD.has_point(smouse) and pilot.distance_to(smouse) > 2.0:
			aim = pilot.direction_to(smouse)
		# 允许玩家在安全屋/黑市内直接按住左键向全息沙袋试枪验货（点击设施、顶栏属性卡、左下技能栏或底栏购买按钮时绝不误开火）
		var over_ui := ShopRoom.FOCUS_CARD_RECT.has_point(smouse) or skill_hud_rect().has_point(smouse) or _stats_entry_at(smouse) or not ShopRoom.clicked_interactable(smouse, shop_stock, phase == "shop", reward_choices, reward_claimed).is_empty()
		var s_trig := FIELD.has_point(smouse) and not over_ui and not require_fire_release and board.can_fire() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if plan.laser:
			if s_trig and cooldown <= 0 and reload_left <= 0:
				sustain_beam(dt)
			else:
				stop_beam()
		elif s_trig:
			fire()
		advance_shots(dt)
		for bi in range(bursts.size() - 1, -1, -1):
			bursts[bi].time = float(bursts[bi].time) - dt
			if float(bursts[bi].time) <= 0.0:
				bursts.remove_at(bi)
		for gi in range(dash_ghosts.size() - 1, -1, -1):
			dash_ghosts[gi].life = float(dash_ghosts[gi].life) - dt
			if float(dash_ghosts[gi].life) <= 0.0:
				dash_ghosts.remove_at(gi)
		# 统计全息沙袋近 2.5s 滚动实时 DPS
		var win_sum := 0.0
		for hi in range(shop_dummy_hits.size() - 1, -1, -1):
			if elapsed - float(shop_dummy_hits[hi].t) > 2.5:
				shop_dummy_hits.remove_at(hi)
			else:
				win_sum += float(shop_dummy_hits[hi].d)
		_advance_pylon_beams(dt)
		shop_dummy_dps = win_sum / 2.5 if win_sum > 0.0 else 0.0
		for i in range(sparks.size() - 1, -1, -1):
			sparks[i].p += sparks[i].v * dt
			sparks[i].life -= dt
			if sparks[i].life <= 0:
				sparks.remove_at(i)
		for i in range(ripples.size() - 1, -1, -1):
			ripples[i].life -= dt
			if ripples[i].life <= 0:
				ripples.remove_at(i)
		for i in range(popups.size() - 1, -1, -1):
			popups[i].p.y -= 32.0 * dt
			popups[i].life = float(popups[i].life) - dt
			if float(popups[i].life) <= 0.0:
				popups.remove_at(i)
		return
	if phase == "intermission":
		if inside:
			stop_beam()
			return
		# 组装台试射舱支持与自由靶场一致的 WASD 走位、Space 冲刺、E/右键放技与靶机巡逻
		dash_cd = maxf(0.0, dash_cd - dt)
		overdrive_t = maxf(0.0, overdrive_t - dt)
		skill_energy = minf(SKILL_ENERGY_MAX, skill_energy + 2.2 * dt)
		for gi in range(dash_ghosts.size() - 1, -1, -1):
			dash_ghosts[gi].life = float(dash_ghosts[gi].life) - dt
			if float(dash_ghosts[gi].life) <= 0.0:
				dash_ghosts.remove_at(gi)
		for si in range(slash_trails.size() - 1, -1, -1):
			slash_trails[si].life = float(slash_trails[si].life) - dt
			if float(slash_trails[si].life) <= 0.0:
				slash_trails.remove_at(si)
		advance_pylons(dt)
		advance_skill_effects(dt)
		var bmove := Vector2.ZERO if tutorial_bench_locked() else (bot_move if bot_control else Vector2(
			int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
		))
		if dash_t > 0.0:
			dash_t = maxf(0.0, dash_t - dt)
			pilot_moving = true
			pilot = push_out_of_obstacles(pilot + dash_dir * effective_move_speed() * 2.8 * dt, 18.0)
			dash_ghosts.append({"p": pilot, "angle": aim.angle(), "life": 0.18, "max_life": 0.18})
		else:
			pilot_moving = bmove.length_squared() > 0.01
			var od_b := 1.25 if overdrive_t > 0.0 else 1.0
			pilot = push_out_of_obstacles(pilot + bmove.normalized() * effective_move_speed() * od_b * dt, 18.0)
		for e in enemies:
			var ep_b: Vector2 = e.p
			if pilot.distance_to(ep_b) < 38.0:
				pilot = push_out_of_obstacles(ep_b + ep_b.direction_to(pilot) * 38.0, 18.0)
		advance_weapon(dt)
		var bmouse := get_global_mouse_position()
		var over_bay_ctrl := bench_target_count_rect().has_point(bmouse) or bench_target_move_rect().has_point(bmouse)
		var in_bay: bool = tutorial_allows_bench_fire() and TEST_BAY.has_point(bmouse) and not over_bay_ctrl
		if in_bay and pilot.distance_to(bmouse) > 4.0:
			aim = pilot.direction_to(bmouse)
		var b_trig: bool = in_bay and not require_fire_release and not (is_instance_valid(panel_node) and bool(panel_node.has_pointer())) and board.can_fire() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if plan.laser:
			if b_trig and cooldown <= 0 and reload_left <= 0:
				sustain_beam(dt)
			else:
				stop_beam()
		elif b_trig:
			fire()
		for e in enemies:
			e.flash = maxf(0.0, float(e.flash) - dt)
			e.slow_t = maxf(0.0, float(e.get("slow_t", 0.0)) - dt)
			if float(e.slow_t) <= 0.0:
				e.slow_mult = 1.0
			var kt: float = float(e.get("knock_t", 0.0))
			if kt > 0.0:
				var kmax: float = maxf(0.01, float(e.get("knock_max_t", 0.28)))
				var step_dt: float = minf(dt, kt)
				var frac: float = maxf(0.0, (kt - 0.5 * step_dt) / kmax)
				var kv: Vector2 = e.get("knock_v", Vector2.ZERO)
				var move_vec: Vector2 = kv * frac * step_dt
				var prev_kp: Vector2 = Vector2(e.p)
				var r_d: float = float(e.radius)
				var next_kp := Vector2(
					clampf(prev_kp.x + move_vec.x, TEST_BAY.position.x + r_d + 8.0, TEST_BAY.end.x - r_d - 8.0),
					clampf(prev_kp.y + move_vec.y, TEST_BAY.position.y + 44.0, TEST_BAY.end.y - 24.0)
				)
				var actual_delta := next_kp - prev_kp
				e["knock_off"] = Vector2(e.get("knock_off", Vector2.ZERO)) + actual_delta
				e.p = next_kp
				var trail: Array = e.get("knock_trail", [])
				if trail.is_empty() or Vector2(trail[-1]).distance_squared_to(prev_kp) >= 36.0:
					trail.append(prev_kp)
					if trail.size() > 5:
						trail.pop_front()
					e["knock_trail"] = trail
				kt = maxf(0.0, kt - dt)
				if move_vec.length() > 2.5 and actual_delta.length() < move_vec.length() * 0.35:
					kt = 0.0
					_hit_sparks(next_kp, 3)
				e["knock_t"] = kt
				if kt <= 0.0:
					e["knock_v"] = Vector2.ZERO
					e["knock_trail"] = []
					e["knock_hold_t"] = 0.80
			elif float(e.get("knock_hold_t", 0.0)) > 0.0:
				e["knock_hold_t"] = maxf(0.0, float(e.get("knock_hold_t", 0.0)) - dt)
			else:
				var koff: Vector2 = e.get("knock_off", Vector2.ZERO)
				if koff.length_squared() > 0.25:
					e["knock_off"] = koff.move_toward(Vector2.ZERO, maxf(95.0, koff.length() * 3.8) * dt)
				elif koff != Vector2.ZERO:
					e["knock_off"] = Vector2.ZERO
			if e.has("base_p"):
				var bp: Vector2 = e.base_p
				var r_d2: float = float(e.radius)
				var patrol_y: float = bp.y
				if bench_targets_move:
					e.ai_t = float(e.ai_t) + dt * 1.9 * float(e.slow_mult)
					patrol_y = bp.y + sin(float(e.ai_t)) * 46.0
				var cur_koff: Vector2 = e.get("knock_off", Vector2.ZERO)
				e.p = Vector2(
					clampf(bp.x + cur_koff.x, TEST_BAY.position.x + r_d2 + 8.0, TEST_BAY.end.x - r_d2 - 8.0),
					clampf(patrol_y + cur_koff.y, TEST_BAY.position.y + 44.0, TEST_BAY.end.y - 24.0)
				)
			var ev_res: Dictionary = events.advance_target(e, Vector2(e.p), float(e.radius), dt)
			if float(ev_res.damage) > 0.0:
				bench_hits.append({"t": elapsed, "d": float(ev_res.damage)})
				e.flash = 0.05
		events.advance(self, dt)
		advance_shots(dt)
		var b_sum := 0.0
		for hi in range(bench_hits.size() - 1, -1, -1):
			if elapsed - float(bench_hits[hi].t) > 2.5:
				bench_hits.remove_at(hi)
			else:
				b_sum += float(bench_hits[hi].d)
		bench_dps = b_sum / 2.5 if b_sum > 0.0 else 0.0
		_advance_pylon_beams(dt)
		for i in range(sparks.size() - 1, -1, -1):
			sparks[i].p += sparks[i].v * dt
			sparks[i].life -= dt
			if sparks[i].life <= 0:
				sparks.remove_at(i)
		for i in range(ripples.size() - 1, -1, -1):
			ripples[i].life -= dt
			if ripples[i].life <= 0:
				ripples.remove_at(i)
		for i in range(popups.size() - 1, -1, -1):
			popups[i].p.y -= 32.0 * dt
			popups[i].life = float(popups[i].life) - dt
			if float(popups[i].life) <= 0.0:
				popups.remove_at(i)
		return
	if phase != "combat":
		return
	_advance_armor_regen(dt)
	shake_trauma = maxf(0.0, shake_trauma - dt * 4.5)
	blast_shake_cd = maxf(0.0, blast_shake_cd - dt)
	if hitstop_t > 0.0:
		hitstop_t = maxf(0.0, hitstop_t - dt)
		return
	var sim_t0 := Time.get_ticks_usec()
	beam.max_paths = budget.effective_max_paths()
	run_time += dt
	wave_timer += dt
	invuln = maxf(0.0, invuln - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	skill_ready_flash = maxf(0.0, skill_ready_flash - dt)
	if skill_ready_flash <= 0.0:
		skill_ready_tier = 0
	var sid_p := String(special_stage.get("id", ""))
	var skill_rate_mult := 2.0 if sid_p == "laser_grid" else (1.8 if sid_p == "hyper_rush" else 1.0)
	add_skill_energy((SKILL_ENERGY_MAX / skill_cooldown_max()) * dt * skill_rate_mult, true)
	overdrive_t = maxf(0.0, overdrive_t - dt)
	vortex_rebound_cd = maxf(0.0, vortex_rebound_cd - dt)
	siphon_oc_cd = maxf(0.0, siphon_oc_cd - dt)
	leech_mod_cd = maxf(0.0, leech_mod_cd - dt)
	surge_free_ammo_t = maxf(0.0, surge_free_ammo_t - dt)
	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - dt)
		if combo_timer <= 0.0:
			combo_count = 0
	for i in range(dash_ghosts.size() - 1, -1, -1):
		dash_ghosts[i].life = float(dash_ghosts[i].life) - dt
		if float(dash_ghosts[i].life) <= 0.0:
			dash_ghosts.remove_at(i)
	_advance_pylon_beams(dt)
	for i in range(slash_trails.size() - 1, -1, -1):
		slash_trails[i].life = float(slash_trails[i].life) - dt
		if float(slash_trails[i].life) <= 0.0:
			slash_trails.remove_at(i)
	advance_pylons(dt)
	advance_skill_effects(dt)
	advance_spawns(dt)
	if shot_clock >= 0:
		shot_clock += dt
	# 玩家移动、相位冲刺与掩体碰撞（支持无头 AI Bot 输入注入）
	var move := bot_move if bot_control else Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	)
	if not tutorial_allows_combat_action("move"):
		move = Vector2.ZERO
	var prev_pilot_p := pilot
	if dash_t > 0.0:
		dash_t = maxf(0.0, dash_t - dt)
		pilot_moving = true
		pilot = push_out_of_obstacles(pilot + dash_dir * effective_move_speed() * 3.1 * _ice_speed() * dt, 18.0)
		dash_ghost_tick -= dt
		if dash_ghost_tick <= 0.0:
			dash_ghost_tick = 0.028
			dash_ghosts.append({"p": pilot, "angle": aim.angle(), "life": 0.22, "max_life": 0.22})
	else:
		pilot_moving = move.length_squared() > 0.01
		var od_spd := 1.25 if overdrive_t > 0.0 else 1.0
		pilot = push_out_of_obstacles(pilot + move.normalized() * effective_move_speed() * od_spd * _ice_speed() * dt, 18.0)
	pilot = _push_out_of_titan_hulls(pilot, 18.0)
	pilot_vel = (pilot - prev_pilot_p) / maxf(0.001, dt)
	advance_weapon(dt)
	# 无头模拟在视口就绪前即可运行，瞄准由 Bot 提供。
	var mouse := Vector2.ZERO if bot_control else get_global_mouse_position()
	if not bot_control and FIELD.has_point(mouse) and pilot.distance_to(mouse) > 2.0:
		aim = pilot.direction_to(mouse)
	var holding_fire: bool = bot_fire if bot_control else (FIELD.has_point(mouse) and not require_fire_release and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var trigger: bool = tutorial_allows_combat_action("shoot") and holding_fire and board.can_fire()
	if guide_enabled and not guide_done.combat and (move.length_squared() > 0 or trigger):
		combat_guide_t += dt
		if combat_guide_t >= 4.5:
			guide_done.combat = true
	if plan.laser:
		if trigger and cooldown <= 0 and reload_left <= 0:
			sustain_beam(dt)
		else:
			stop_beam()
	elif trigger:
		fire()
	advance_props(dt)
	_advance_special_stage(dt)
	advance_shots(dt)
	advance_enemies(dt)
	advance_enemy_shots(dt)
	advance_sector_event(dt)
	collect_drops(dt)
	for i in range(sparks.size() - 1, -1, -1):
		sparks[i].p += sparks[i].v * dt
		sparks[i].life -= dt
		if sparks[i].life <= 0:
			sparks.remove_at(i)
	for i in range(ripples.size() - 1, -1, -1):
		ripples[i].life -= dt
		if ripples[i].life <= 0:
			ripples.remove_at(i)
	for i in range(popups.size() - 1, -1, -1):
		popups[i].p.y -= 32.0 * dt
		popups[i].life = float(popups[i].life) - dt
		if float(popups[i].life) <= 0.0:
			popups.remove_at(i)
	for i in range(impact_slashes.size() - 1, -1, -1):
		impact_slashes[i].life = float(impact_slashes[i].life) - dt
		if float(impact_slashes[i].life) <= 0.0:
			impact_slashes.remove_at(i)
	var sim_ms := (Time.get_ticks_usec() - sim_t0) / 1000.0
	var active_beams := beam.branches if beam_time > 0.0 else 0
	peak_shots_run = maxi(peak_shots_run, shots.size())
	peak_beams_run = maxi(peak_beams_run, active_beams)
	if beam_time > 0.0 and beam.condensed_splits > 0:
		total_condensed += 1
	budget.record_frame(sim_ms, shots.size(), active_beams, beam.condensed_splits)
	high_fx = budget.high_fx_enabled()
	# 清场后在场地中央生成可交互「跃迁黑洞」，由玩家走近按 F 或左键主动进入下一阶段，不再突兀瞬切。
	if tutorial_mode and phase == "combat":
		tutorial.step(self, dt)
	elif not exit_gate.is_empty() and phase == "combat":
		exit_gate.spawn_t = float(exit_gate.spawn_t) + dt
		interact_ping_t = maxf(0.0, interact_ping_t - dt)
		# 清场后自动加速磁吸场上残留金币与芯片，方便顺路收齐再进黑洞
		for loot in pickups:
			var lp: Vector2 = loot.p
			if lp.distance_to(pilot) > 12.0:
				loot.p = lp + lp.direction_to(pilot) * 420.0 * dt
	elif remaining_enemy_count() == 0 and phase == "combat":
		_spawn_exit_gate()

func is_near_exit_gate() -> bool:
	return not exit_gate.is_empty() and pilot.distance_to(Vector2(exit_gate.p)) <= float(exit_gate.get("interact_r", EXIT_GATE_INTERACT_R))

func _spawn_exit_gate() -> void:
	if not exit_gate.is_empty():
		return
	_settle_build_pity()
	if _is_milestone():
		# 参照奇遇每阶额外发放 15G 和 12 晶体，独立于局末 160 晶体上限。
		var gold := 15 * endless_tier()
		var shards := 12 * endless_tier()
		credits += gold
		milestone_shards += shards
		if not skip_profile_save and DisplayServer.get_name() != "headless":
			var data := Profile.load_profile(profile_path)
			data.core_shards = int(data.get("core_shards", 0)) + shards
			Profile.save_profile(data, profile_path)
		spawn_popup(pilot + Vector2(0, -24), "深渊跃迁 +%dG · +%d 晶体!" % [gold, shards], Display.GOLD, 14)
	stop_beam()
	enemy_shots.clear()
	grid_lasers.clear()
	var sr_bonus_g := 0
	var sr_rem_bc := 0
	if not sector_event.is_empty() and String(sector_event.get("kind", "")) == "bounty_beacon":
		var rem_bc := int(sector_event.get("triggers_left", 0))
		var sr_lim := float(sector_event.get("speedrun_limit", 18.0))
		if rem_bc > 0 and wave_timer <= sr_lim:
			var unit_g := roundi(float(sector_event.get("reward", 10)) * 1.2)
			sr_bonus_g = rem_bc * unit_g
			sr_rem_bc = rem_bc
			credits += sr_bonus_g
			spawn_popup(pilot + Vector2(0, -18), "⚡ 速通清算 +%dG (+20%%)" % sr_bonus_g, Display.EF_YELLOW, 14)
			play_sfx("coin", 1.18, 45)
	sector_event.clear()
	in_overcharge_zone = false
	_clear_boss_effects()
	_refill_armor()
	if not special_stage.is_empty():
		special_clears += 1
		credits += 15
		spawn_popup(pilot, "★ 奇遇通关 +15G · +12 晶体!", Display.GOLD, 14)
	if not skip_profile_save and DisplayServer.get_name() != "headless":
		var newly_m: Array = Profile.unlock_for_wave(wave, profile_path)
		for nm in newly_m:
			_unlock_runtime_module(String(nm))
		if not newly_m.is_empty():
			announce("★ 模块库扩容！解锁新模块：" + " / ".join(newly_m), 3.0)
	var is_win := (wave >= campaign_max_waves() and not endless_mode)
	var is_shop := (not is_win and wave % 3 == 0)
	var next_kind := "victory" if is_win else ("shop" if is_shop else "hub")
	var g_label := "凯旋跃迁黑洞 · 结算胜利" if is_win else ("黑市跃迁黑洞 · 进入黑市安全屋" if is_shop else "维度跃迁黑洞 · 进入整备安全屋")
	var g_col := Display.GOLD if is_win else (Color("FFB84D") if is_shop else Display.IRIS)
	var gate_p := push_out_of_obstacles(FIELD.get_center(), 46.0)
	exit_gate = {
		"p": gate_p,
		"radius": EXIT_GATE_RADIUS,
		"interact_r": EXIT_GATE_INTERACT_R,
		"next_kind": next_kind,
		"label": g_label,
		"color": g_col,
		"spawn_t": 0.0
	}
	if ripples.size() < budget.effective_max_ripples():
		ripples.append({"p": gate_p, "life": 0.55, "max_life": 0.55, "radius": 118.0, "color": g_col})
	play_sfx("fusion", 1.12, 60)
	if sr_bonus_g > 0:
		announce("✦ 第 %d 波清空 · ⚡ 速通清算 +%dG (+20%% · 余 %d 枚)" % [wave, sr_bonus_g, sr_rem_bc], 2.8)
	else:
		announce("✦ 第 %d 波清空" % wave, 2.0)

func try_interact_exit_gate() -> bool:
	if exit_gate.is_empty() or phase != "combat":
		return false
	if is_near_exit_gate():
		return enter_exit_gate()
	var gp: Vector2 = exit_gate.p
	interact_ping_pos = gp
	interact_ping_t = 1.1
	play_sfx("deny", 1.0, 90)
	spawn_popup(gp, "请走近黑洞交互!", Display.GOLD, 12)
	announce("距离过远！请走近中央「%s」后按 F 或左键进入" % String(exit_gate.label), 1.8)
	return false

func enter_exit_gate() -> bool:
	if exit_gate.is_empty() or phase != "combat":
		return false
	stop_beam()
	var next_k := String(exit_gate.next_kind)
	exit_gate.clear()
	var cashback := 0
	for loot in pickups:
		match loot.type:
			"coin": credits += int(loot.get("amount", 0))
			"wildcard": cashback += int(grant_wildcard_or_gold(int(loot.get("amount", 1)), pilot, false).gold)
			"blueprint": cashback += int(grant_blueprint_or_gold(loot.spec).gold)
			"part": cashback += int(grant_module_or_gold(loot.kind).gold)
	pickups.clear()
	var burned: Array = consume_single_use_blueprints()
	if next_k == "victory":
		build_debrief(true)
		play_sfx("victory", 1.0, 100)
		phase = "victory"
		return true
	enter_hub(next_k == "shop", true)
	if not burned.is_empty():
		announce("💎 紫晶单次过载芯片「%s」已完成本波使命并熔毁！" % " / ".join(burned), 3.4)
		play_sfx("blast", 1.18, 60)
	if cashback > 0:
		announce("✓ 战场回收重复或满配制品，已自动折算为 +%dG 信用点！" % cashback, 2.5)
	return true

func _draw_exit_gate() -> void:
	ArenaRender._draw_exit_gate(self)

# 第一束可能击碎道具并改变数组下标，第二束按对象身份排除已命中的目标。
func _nearest_pylon_target(origin: Vector2, candidates: Array, previous: Dictionary, reach: float, safe_props_only := false) -> int:
	var best := -1
	var best_d2 := reach * reach
	for i in candidates.size():
		var target: Dictionary = candidates[i]
		if float(target.hp) <= 0.0 or is_same(target, previous):
			continue
		if safe_props_only and String(target.get("kind", "")) in ["barrel_tnt", "barrel_cryo", "decoy_beacon"]:
			continue
		var d2 := origin.distance_squared_to(Vector2(target.p))
		if d2 <= best_d2:
			best_d2 = d2
			best = i
	return best

func advance_pylons(dt: float) -> void:
	if pylons.is_empty():
		return
	for i in range(pylons.size() - 1, -1, -1):
		var py: Dictionary = pylons[i]
		py.life = float(py.life) - dt
		if float(py.life) <= 0.0:
			pylons.remove_at(i)
			continue
		var py_p: Vector2 = py.p
		var py_oc: bool = bool(py.get("overcharged", false))
		var sp: Dictionary = py.profile if py.has("profile") else weapon_skill_profile()
		var tier: Dictionary = sp.skill_summary.overcharge if py_oc else sp.skill_summary.basic
		var s_dmg: float = sp.dmg_scale
		var s_rate: float = sp.rate_scale
		var buff_radius: float = tier.aura
		var ally_boost: float = minf(1.38, 1.26 + (s_dmg - 1.0) * 0.16) if py_oc else minf(1.28, 1.18 + (s_dmg - 1.0) * 0.14)
		# 友方弹丸穿过折光塔附近时获得武器联动增伤与能量环特效
		for b in shots:
			if not b.get("pylon_buffed", false) and Vector2(b.p).distance_to(py_p) <= buff_radius:
				b["pylon_buffed"] = true
				b.damage = float(b.damage) * ally_boost
				b.effect = 0.22
		py.fire_cd = float(py.fire_cd) - dt
		if phase in ["hub", "shop"]:
			if float(py.fire_cd) <= 0.0 and py_p.distance_to(ShopRoom.DUMMY_POS) <= tier.range_px:
				pylon_beams.append({"a": py_p, "b": ShopRoom.DUMMY_POS, "life": 0.16, "max_life": 0.16, "overcharged": py_oc})
				record_shop_dummy_hit(tier.damage * (1.2 if py_oc else 1.0), ShopRoom.DUMMY_POS, true)
				py.fire_cd = (0.62 if py_oc else 0.72) / s_rate
				play_sfx("laser_hit_full", 1.16, 160)
			continue
		if float(py.fire_cd) > 0.0 or (props.is_empty() and enemies.is_empty()):
			continue
		var max_targets := 2 if py_oc else 1
		var py_dmg: float = tier.damage
		var previous: Dictionary = {}
		for _beam in max_targets:
			var idx := _nearest_pylon_target(py_p, props, previous, tier.range_px, true)
			var is_prop := idx >= 0
			if not is_prop:
				idx = _nearest_pylon_target(py_p, enemies, previous, tier.range_px)
				if idx < 0:
					break
			previous = props[idx] if is_prop else enemies[idx]
			var tp: Vector2 = previous.p
			pylon_beams.append({"a": py_p, "b": tp, "life": 0.16, "max_life": 0.16, "overcharged": py_oc})
			if is_prop:
				damage_prop(idx, py_dmg, tp, true)
			else:
				var fb := bool(py.get("frost_breaker", false))
				var e_t: Dictionary = enemies[idx]
				var bonus_m := 1.35 if (fb and (float(e_t.get("shield_hp", 0.0)) > 0.0 or e_t.has("shield_angle"))) else 1.0
				_damage_skill_target(idx, py_dmg * bonus_m, py_p, sp)
				if fb and idx < enemies.size() and float(enemies[idx].hp) > 0.0:
					apply_slow(enemies[idx], 2.2, 0.65)
					enemies[idx]["vuln_t"] = maxf(float(enemies[idx].get("vuln_t", 0.0)), 2.0)
		if not previous.is_empty():
			py.fire_cd = (0.62 if py_oc else 0.72) / s_rate
			play_sfx("laser_hit_full", 1.16, 160)

func advance_sector_event(dt: float) -> void:
	if sector_event.is_empty() or not exit_gate.is_empty():
		in_overcharge_zone = false
		return
	var kind: String = String(sector_event.kind)
	if kind == "overcharge":
		sector_event.timer = float(sector_event.timer) - dt
		in_overcharge_zone = pilot.distance_to(sector_event.p) <= float(sector_event.radius) + 12.0
		if float(sector_event.timer) <= 0.0:
			var rem_oc := int(sector_event.get("triggers_left", 1)) - 1
			if rem_oc <= 0:
				sector_event = {}
				in_overcharge_zone = false
				return
			sector_event.triggers_left = rem_oc
			var next_oc := rng.randf_range(11.0, 16.0)
			sector_event.timer = next_oc
			sector_event.duration = next_oc
			sector_event.p = free_spawn_pos(FIELD.position.x + 190.0, FIELD.end.x - 240.0, 86.0)
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": sector_event.p, "life": 0.35, "max_life": 0.35, "radius": 84.0, "color": Display.GOLD})
	elif kind == "bounty_beacon":
		in_overcharge_zone = false
		var inside_bc := pilot.distance_to(sector_event.p) <= float(sector_event.radius) + 12.0
		sector_event.capturing = inside_bc
		if inside_bc:
			sector_event.capture_t = float(sector_event.get("capture_t", 0.0)) + dt
			var req_t := float(sector_event.get("capture_req", 2.0))
			if float(sector_event.capture_t) >= req_t - 0.0001:
				var rw := int(sector_event.get("reward", 10))
				_drop_coin(sector_event.p, rw)
				spawn_popup(sector_event.p + Vector2(0, -14), "+%dG" % rw, Display.EF_YELLOW, 13)
				play_sfx("coin", 1.10, 60)
				if ripples.size() < budget.effective_max_ripples():
					ripples.append({"p": sector_event.p, "life": 0.35, "max_life": 0.35, "radius": 58.0, "color": Display.EF_YELLOW})
				var rem_bc := int(sector_event.get("triggers_left", 1)) - 1
				if rem_bc <= 0:
					sector_event = {}
					return
				sector_event.triggers_left = rem_bc
				sector_event.capture_t = 0.0
				sector_event.capturing = false
				var next_p := free_spawn_pos(FIELD.position.x + 220.0, FIELD.end.x - 220.0, 56.0)
				for _try in 4:
					if next_p.distance_to(pilot) >= 160.0:
						break
					next_p = free_spawn_pos(FIELD.position.x + 220.0, FIELD.end.x - 220.0, 56.0)
				sector_event.p = next_p

func advance_spawns(dt: float) -> void:
	# 场上敌人数降至阈值以下时自动提前拉入下一批增援，避免空场冷场
	var is_swarm := String(special_stage.get("id", "")) == "swarm_tide"
	var low_water := 4 if is_swarm else 2
	# 深渊开局按时间顺序补员，给首批和后续精英留出间隔，避免提前拉入队尾。
	var paced := int(diff_data.level) >= 5 and wave <= 3 and not is_swarm
	var active := enemies.size() + spawn_portals.size()
	var pull_cap := 4 if is_swarm else (2 if paced else 3)
	var force_next := active <= (1 if paced else low_water)
	var slots := (3 if wave == 1 else 4) - active if paced else pending_spawns.size()
	var pulled := 0
	while pulled < slots and not pending_spawns.is_empty():
		var item: Dictionary = pending_spawns[0]
		if wave_timer < float(item.at) and not (force_next and pulled < pull_cap):
			break
		pending_spawns.pop_front()
		var pos := free_spawn_pos(FIELD.get_center().x - 80, FIELD.end.x - 64, 28.0)
		queue_portal(item.kind, pos, 0.78 if is_swarm else 0.90, String(item.get("elite", "")))
		pulled += 1
	for i in range(spawn_portals.size() - 1, -1, -1):
		var sp: Dictionary = spawn_portals[i]
		sp.t = float(sp.t) - dt
		if float(sp.t) <= 0.0:
			var unit := make_enemy(sp.kind, sp.p, String(sp.get("elite", "")))
			enemies.append(unit)
			if unit.get("boss_id", "") == "prism_weaver":
				_restore_nodes(unit)
			SandboxBudget.push_ripple(ripples, budget.effective_max_ripples(), {"p": sp.p, "life": 0.28, "max_life": 0.28, "radius": 44.0, "color": sp.color}, true)
			spawn_portals.remove_at(i)

func start_reload() -> void:
	if not tutorial_allows_combat_action("reload"):
		return
	if (ammo < plan.capacity or fuel_used > 0) and reload_left <= 0:
		stop_beam()
		var rmod: Dictionary = resonance_mods()
		reload_duration = float(plan.reload) * float(char_data.reload_mult) * float(rmod.reload)
		reload_left = reload_duration
		play_sfx("reload", 1.0, 90)

func advance_weapon(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	ammo_bounce_cd = maxf(0.0, ammo_bounce_cd - dt)
	if reload_left > 0:
		reload_left = maxf(0.0, reload_left - dt)
		if reload_left < 0.00001:
			reload_left = 0.0
			ammo = plan.capacity
			fuel_used = 0.0
	for k in proc_wait.keys():
		proc_wait[k] = maxf(0.0, float(proc_wait[k]) - dt)
	beam_orbit_wait = maxf(0.0, beam_orbit_wait - dt)
	beam_nova_wait = maxf(0.0, beam_nova_wait - dt)
	if fade_t > 0.0:
		fade_t = maxf(0.0, fade_t - dt)
		if fade_t <= 0.0:
			fade_paths.clear()
	for i in range(bursts.size() - 1, -1, -1):
		bursts[i].time -= dt
		if bursts[i].time <= 0:
			bursts.remove_at(i)

func fire() -> void:
	if not tutorial_allows_bench_fire() or not tutorial_allows_combat_action("shoot"):
		return
	if plan.laser or not board.can_fire() or cooldown > 0 or reload_left > 0:
		return
	if ammo < plan.cost:
		start_reload()
		return
	var rmod: Dictionary = resonance_mods()
	var combo_surge := 1.12 if combo_count >= 4 else 1.0
	var zone_mult := (1.25 if in_overcharge_zone else 1.0) * (1.22 if overdrive_t > 0.0 else 1.0) * combo_surge
	var eff_mult: float = effective_damage_mult() * float(rmod.dmg) * (1.25 if in_overcharge_zone else 1.0) * (1.15 if overdrive_t > 0.0 else 1.0)
	var damage: float = float(plan.damage) * eff_mult
	if plan.first and ammo == plan.capacity:
		damage *= 1.25
	if plan.last and ammo < 2 * plan.cost:
		damage *= 1.30
	var cur_f := active_field()
	var fire_spec: Dictionary = plan.duplicate()
	fire_spec["origin_mult"] = eff_mult
	var spawned := 0
	for ray in plan.rays:
		var origin: Vector2 = pilot + aim * 24.0 + aim.orthogonal() * ray.y
		var direction := aim.rotated(ray.x)
		if plan.tone == "dual":
			var next_pair: int = pair_id + 1
			var pair_spawned := false
			var spread := 13.0 if plan.get("focused", false) else 24.0
			for side in [-1, 1]:
				var spec: Dictionary = fire_spec.duplicate()
				spec.tone = "red" if side < 0 else "blue"
				spec.pair = next_pair
				var muzzle: Vector2 = origin + direction.orthogonal() * side * spread
				if cur_f.has_point(muzzle):
					var v: Vector2 = (direction * 104.0 - direction.orthogonal() * side * 26.0).normalized()
					if launch(muzzle, v * plan.speed, spec, damage, -1, true, spawned):
						spawned += 1
						pair_spawned = true
			if pair_spawned:
				pair_id = next_pair
		elif cur_f.has_point(origin):
			if launch(origin, direction * plan.speed, fire_spec, damage, -1, true, spawned):
				spawned += 1
	if spawned <= 0:
		cooldown = 0.06
		return
	if surge_free_ammo_t <= 0.0:
		ammo -= plan.cost
		fuel_used = 0.0
		if ammo < plan.cost:
			start_reload()
	cooldown = float(plan.interval) / maxf(0.5, fire_rate_bonus * zone_mult)
	shot_clock = 0.0
	if phase == "intermission" and return_to_tutorial:
		tutorial_test_fired = true
	play_sfx("shoot_heavy" if board.model == 0 else "shoot", rng.randf_range(0.95, 1.08), 45)

func stop_beam() -> void:
	if is_instance_valid(sfx) and sfx.has_method("stop_beam_hum"):
		sfx.stop_beam_hum()
	if beam_time > 0:
		if not beam.paths.is_empty():
			fade_paths = beam.paths.duplicate(true)
			fade_width = beam_width
			fade_t = 0.16
		beam.reset()
		beam_time = 0.0
		beam_ratio = 0.0
		beam_width = 0.0
		beam_power = 0.0
		beam_orbit_wait = 0.0
		beam_fused_logged = false

func sustain_beam(dt: float) -> void:
	if not tutorial_allows_bench_fire() or not tutorial_allows_combat_action("shoot"):
		return
	if not plan.laser or not board.can_fire() or reload_left > 0 or ammo <= 0:
		stop_beam()
		return
	var rate: float = float(maxi(1, plan.cost))
	var used := minf(dt, (ammo * Circuit.SECONDS_PER_ROUND - fuel_used) / rate)
	beam_time += used
	var rmod: Dictionary = resonance_mods()
	var combo_surge := 1.12 if combo_count >= 4 else 1.0
	var zone_mult := (1.25 if in_overcharge_zone else 1.0) * combo_surge
	var charge_rate := fire_rate_bonus * zone_mult * (1.22 if overdrive_t > 0.0 else 1.0)
	var eff_charge: float = maxf(0.2, float(plan.charge) * float(rmod.charge) / maxf(0.5, charge_rate))
	beam_ratio = minf(1.0, (beam_time + 0.0000001) / eff_charge)
	beam_width = lerpf(1.5, 10.0, beam_ratio)
	beam_power = lerpf(0.25, 1.0, beam_ratio)
	var positions := []
	var health := []
	var shields := {}
	var prop_snap: Array = []
	var prop_count := 0
	if phase in ["hub", "shop"]:
		positions.append(ShopRoom.DUMMY_POS)
		health.append(99999.0)
	else:
		# 场上道具（充能球/电容柱、过载晶簇）排在目标数组首位并以 prio_n 标注，令索敌激光优先锁定！
		prop_snap = props.duplicate()
		prop_count = prop_snap.size()
		for pr in prop_snap:
			positions.append(pr.p)
			health.append(pr.hp)
		for e in enemies:
			if plan.turn_level > 0 and e.has("shield_angle") and e.kind != "dummy":
				shields[positions.size()] = e
			positions.append(e.p)
			health.append(e.hp)
	beam.trace(plan, pilot, aim, beam_time, positions, health, active_field(), false, used, obstacles, [] if phase in ["hub", "shop"] else mirrors, prop_count, shields)
	if _beam_ob_hit_cd <= 0.0 and not obstacles.is_empty():
		_beam_obstacle_hits()
	# 只在光头首次到达反射点时触发，持续照射不会逐帧重复回弹。
	if rmod.vortex_rebound:
		for reflection in beam.reflections:
			if float(reflection.time) > beam_time - used:
				_trigger_vortex_rebound(reflection.p)
	if phase == "intermission" and return_to_tutorial and used > 0.0 and not beam.paths.is_empty():
		tutorial_test_fired = true
	play_sfx("laser_tick", lerpf(0.85, 1.25, beam_ratio), 125)
	if not beam.fused_events.is_empty() and not beam_fused_logged:
		beam_fused_logged = true
		fusions += beam.fused_events.size()
		var any_super := false
		for fev in beam.fused_events:
			if bool(fev.get("super_fused", false)):
				any_super = true
				spawn_popup(Vector2(fev.p), "✦ 反弹超强紫光 +35%!", Display.GOLD, 13)
				break
		play_sfx("fusion", 1.18 if any_super else 1.0, 120)
	var eff_mult: float = effective_damage_mult() * float(rmod.dmg) * zone_mult * (1.15 if overdrive_t > 0.0 else 1.0) * (1.0 + float(plan.get("crit_chance", 0.0)) * 0.75)
	var dps: float = Circuit.beam_dps(plan, beam_ratio) * eff_mult * fire_rate_bonus
	if plan.first and ammo == plan.capacity:
		dps *= 1.25
	if plan.last and ammo == 1:
		dps *= 1.30
	if phase in ["hub", "shop"]:
		for contact in beam.contacts:
			record_shop_dummy_hit(dps * float(contact.scale) * beam_power * used, Vector2(contact.point), true)
			events.inflict_all(self, dummy_effects, plan)
			_apply_elemental_modules_dummy(contact.point, plan, dps * float(contact.scale) * beam_power * used)
			if beam_ratio >= 1.0 and float(proc_wait.get("dummy", 0.0)) <= 0.000001:
				proc_wait["dummy"] = 0.45
				_dummy_on_hit(contact.dir, dps * contact.scale * 0.45, plan.armed, plan.blast, true,
					plan.armed_level, plan.seek, int(plan.get("chain_lightning", 0)))
				_hit_sparks(contact.point, 5)
	else:
		var ap_lv: int = int(plan.get("armor_pierce", 0))
		var ch_lv: int = int(plan.get("chain_lightning", 0))
		var beam_hit_bosses: Dictionary = {}
		for contact in beam.contacts:
			var t_idx: int = int(contact.target)
			var amount: float = dps * float(contact.scale) * beam_power * used
			if t_idx >= 0 and t_idx < prop_count:
				var pr_ref: Dictionary = prop_snap[t_idx]
				var cur_pi := props.find(pr_ref)
				if cur_pi >= 0:
					damage_prop(cur_pi, amount, contact.point, true)
				continue
			var j: int = t_idx - prop_count
			if j < 0 or j >= enemies.size() or enemies[j].hp <= 0:
				continue
			beam_hit_bosses[int(enemies[j].id)] = true
			var beam_spec: Dictionary = plan
			if contact.get("flanked_shield", false):
				beam_spec = plan.duplicate()
				beam_spec.flanked_shield = true
			damage_enemy(j, amount, contact.point, "laser", ap_lv, 0.0, beam_spec)
			var eid: int = enemies[j].id
			if beam_ratio >= 1.0 and float(proc_wait.get(eid, 0.0)) <= 0.000001:
				proc_wait[eid] = 0.45
				on_hit(j, contact.dir, dps * contact.scale * 0.45, plan.armed, plan.blast, true,
					ch_lv, plan.armed_level, plan.seek, ch_lv, plan.stack_counts)
		# 星穹奏者亮金过载翼核激光直击检测（点爆 +30 失衡值）
		for tj_s in enemies.size():
			var te_s: Dictionary = enemies[tj_s]
			if float(te_s.hp) <= 0.0 or String(te_s.get("boss_id", "")) != "starfall_seraph" or float(te_s.get("seraph_over_t", 0.0)) <= 0.0:
				continue
			var s_ems := _seraph_emitters(te_s)
			var s_nodes: Array = te_s.get("seraph_over_nodes", [])
			for nd in s_nodes:
				if not bool(nd.get("alive", false)):
					continue
				var ni: int = int(nd.get("idx", 0))
				if ni < 0 or ni >= s_ems.size():
					continue
				var em_p: Vector2 = s_ems[ni]
				var hit_em := false
				for path in beam.paths:
					var pts: PackedVector2Array = path.points
					for pi in range(pts.size() - 1):
						var cl := Geometry2D.get_closest_point_to_segment(em_p, pts[pi], pts[pi + 1])
						if cl.distance_to(em_p) <= 24.0:
							hit_em = true
							break
					if hit_em:
						break
				if hit_em:
					_hit_seraph_over_node(te_s, nd, dps * beam_power * used, em_p, "laser")
		# 巨型泰坦首领装甲翼/舰体激光受击（未直接命中核心时，照射翼展/巨舰舰体同样按 80% 伤害结算）
		for tj in enemies.size():
			var te: Dictionary = enemies[tj]
			if float(te.hp) <= 0.0 or not bool(te.get("titan", false)) or beam_hit_bosses.has(int(te.id)):
				continue
			var thr := _titan_hull_rect(te)
			if thr.size.x <= 0.0:
				continue
			var best_pt := Vector2.ZERO
			var best_dir := Vector2.RIGHT
			var hit_hull := false
			for path in beam.paths:
				var pts: PackedVector2Array = path.points
				for pi in range(pts.size() - 1):
					var seg_a := pts[pi]
					var seg_b := pts[pi + 1]
					var seg_len := seg_a.distance_to(seg_b)
					if seg_len <= 0.1:
						continue
					var seg_d := (seg_b - seg_a) / seg_len
					var ht := _ray_rect_t(seg_a, seg_d, thr, seg_len)
					if ht < seg_len:
						best_pt = seg_a + seg_d * ht
						best_dir = seg_d
						hit_hull = true
						break
				if hit_hull:
					break
			if hit_hull:
				var h_amt: float = dps * 0.80 * beam_power * used
				damage_enemy(tj, h_amt, best_pt, "laser", ap_lv, 0.0, plan, "hull")
				var teid: int = int(te.id)
				if beam_ratio >= 1.0 and float(proc_wait.get(teid, 0.0)) <= 0.000001:
					proc_wait[teid] = 0.45
					on_hit(tj, best_dir, dps * 0.80 * 0.45, plan.armed, plan.blast, true,
						ch_lv, plan.armed_level, plan.seek, ch_lv, plan.stack_counts)
	var nova_contacts := []
	for ct in beam.contacts:
		var ti := int(ct.target)
		if phase in ["hub", "shop"]:
			nova_contacts.append({"point": ct.point, "target": -999})
		elif ti >= prop_count and ti - prop_count < enemies.size():
			nova_contacts.append({"point": ct.point, "target": int(enemies[ti - prop_count].id)})
	beam_nova_wait = Circuit.beam_nova(launch, beam.tips, plan, dps * beam_power, beam_nova_wait, nova_contacts, active_field())
	events.beam_events(self, beam, plan, dps * 0.45 * beam_power, prop_count)
	var op: Dictionary = plan.orbit
	if plan.laser and not op.is_empty() and beam_orbit_wait <= 0.000001:
		var points := Lab.beam_orbit_points(beam, prop_count)
		if not points.is_empty():
			beam_orbit_wait = maxf(float(op.seconds) * 1.4, 1.2)
			for point in points:
				spawn_orbit_ring(point.p, dps * 0.72 * point.scale * beam_power * op.ratio, op, eff_mult)
	if surge_free_ammo_t <= 0.0:
		fuel_used += used * rate
		while fuel_used >= Circuit.SECONDS_PER_ROUND - 0.000001 and ammo > 0:
			fuel_used = maxf(0.0, fuel_used - Circuit.SECONDS_PER_ROUND)
			ammo -= 1
		if ammo == 0:
			start_reload()

func launch(origin: Vector2, velocity: Vector2, spec: Dictionary, damage := 15.0, source := -1, priority_evict := false, keep_tail := 0) -> bool:
	var shot_cap: int = budget.effective_max_shots()
	if shots.size() >= shot_cap:
		if not priority_evict or not Circuit.make_room_for_primary_shot(shots, shot_cap, keep_tail):
			return false
	var sk_lv: int = int(spec.get("seek", 0))
	var shot_d := {
		"p": origin, "v": velocity, "steps": spec.get("steps", []), "index": 0,
		"tone": spec.get("tone", ""), "pair": spec.get("pair", 0), "rule": spec.get("rule", {}),
		"gun_id": spec.get("model", -1), "module_id": spec.get("module_id", ""), "bounces": 0,
		"base_range": spec.get("reach", spec.get("distance", 400.0)), "hit_wait": {},
		"star": spec.get("star", false), "orbit": spec.get("orbit", {}), "shard": spec.get("shard", false),
		"pure_skill": bool(spec.get("pure_skill", false)),
		"nova": spec.get("nova", {}), "nova_child": spec.get("nova_child", false),
		"delay": Circuit.INTERVAL, "damage": damage, "source": source, "damage_src": spec.get("damage_src", "proj"),
		"armed": spec.get("armed", false), "blast": spec.get("blast", 0), "seek": sk_lv,
		"armed_level": int(spec.get("armed_level", 1 if bool(spec.get("armed", false)) else 0)),
		"slow_level": int(spec.get("slow_level", 0)), "turn_level": int(spec.get("turn_level", 0)),
		"turn_boosted": int(spec.get("turn_boosted", 0)), "flanked_shield": false,
		"stack_counts": spec.get("stack_counts", {}), "seek_damage_level": sk_lv,
		"boomerang_done": false, "turned": false, "flight_time": 0.0,
		"turn_scaled":spec.get("turn_scaled", false),
		"ricochet": int(spec.get("ricochet", 0)), "armor_pierce": int(spec.get("armor_pierce", 0)),
		"chain_lightning": int(spec.get("chain_lightning", 0)), "crit_chance": float(spec.get("crit_chance", 0.0)),
		"frost_level": int(spec.get("frost_level", 0)), "frost_boosted": int(spec.get("frost_boosted", 0)),
		"burn_level": int(spec.get("burn_level", 0)), "burn_boosted": int(spec.get("burn_boosted", 0)),
		"leech_level": int(spec.get("leech_level", 0)),
		"gravity_level": int(spec.get("gravity_level", 0)), "gravity_boosted": int(spec.get("gravity_boosted", 0)),
		"origin_mult": float(spec.get("origin_mult", 1.0)),
		"life": spec.get("life", Circuit.LIFETIME), "remaining": spec.get("distance", Circuit.SPEED * Circuit.LIFETIME),
		"homing_active": false, "homing_target_pos": Vector2.ZERO, "homing_strength": 0.0,
		"trail": [], "effect": 0.0, "pierce": spec.get("pierce", 0), "seen": [], "tracking": sk_lv >= 2, "split_depth": 0
	}
	Circuit.init_shot_traits(shot_d, spec)
	if source != -1:
		shot_d.seen.append(source)
	shots.append(shot_d)
	return true

func burn_zone_live_mult() -> float:
	var rmod: Dictionary = resonance_mods()
	return effective_damage_mult() * float(rmod.dmg) * (1.25 if in_overcharge_zone else 1.0) * (1.15 if overdrive_t > 0.0 else 1.0)

func spawn_orbit_ring(center_p: Vector2, star_damage: float, op: Dictionary, origin_mult := -1.0) -> void:
	if advancing_shots:
		pending_burns.append({"p": center_p, "damage": star_damage, "op": op, "origin_mult": origin_mult})
		return
	Circuit.spawn_burn_zone(shots, budget.effective_max_shots(), center_p, star_damage, op, origin_mult)

func split_shot(b: Dictionary, angles: Array = [0.0, -0.25, 0.25]) -> void:
	var skipped: int = Circuit.split_shot_into(shots, b, angles, budget.effective_max_shots(), MAX_SPLIT_DEPTH)
	if skipped > 0:
		total_condensed += skipped
	play_sfx("split", rng.randf_range(0.95, 1.12), 75)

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
			"speed": b.v = b.v.normalized() * Circuit.speed_after(b.v.length(), chip)
			"split":
				b.damage *= chip.ratio
				split_shot(b, Pattern.offsets(int(chip.count), chip.angle))
		return
	match chip:
		"加速", "加速Ⅱ", "减速", "重弹":
			b.v = b.v.normalized() * Circuit.speed_after(b.v.length(), chip)
			if chip == "重弹":
				b.heavy = true
				b.damage += 3.0 * effective_damage_mult() * float(plan.get("ray_scale", 1.0))
				b.remaining -= Circuit.HEAVY_PENALTY
		"分裂", "分裂Ⅱ":
			b.damage *= (7.0 if chip == "分裂Ⅱ" else 6.0) / 15.0
			split_shot(b)
		"索敌", "索敌Ⅱ":
			b.seek = maxi(int(b.get("seek", 0)), 2 if chip == "索敌Ⅱ" else 1)
			if chip == "索敌Ⅱ":
				b.tracking = true
			steer_toward_target(b, 0.06)

func _homing_target(b: Dictionary, max_range: float) -> Dictionary:
	var origin: Vector2 = b.p
	var limit_sq: float = max_range * max_range
	if phase in ["hub", "shop"]:
		if int(b.get("source", -1)) == -999 or (b.get("tone", "") == "" and "dummy" in b.get("seen", [])):
			return Circuit.NO_HOMING_TARGET
		if origin.distance_squared_to(ShopRoom.DUMMY_POS) <= limit_sq:
			return Circuit.homing_hit(origin, ShopRoom.DUMMY_POS)
		return Circuit.NO_HOMING_TARGET
	# 只有圈内有益充能/晶簇道具可以抢占敌机的优先级，避免自动引爆危险炸药桶。
	if not props.is_empty():
		var prop: Dictionary = _nearest_homing_target(origin, b.seen, props, limit_sq, true)
		if prop.found:
			return prop
	return _nearest_homing_target(origin, b.seen, enemies, limit_sq, false)

func _nearest_homing_target(origin: Vector2, seen: Array, candidates: Array, limit_sq: float, safe_props_only := false) -> Dictionary:
	var best_idx: int = -1
	var best_sq: float = INF
	for i in candidates.size():
		var candidate: Dictionary = candidates[i]
		if float(candidate.hp) <= 0.0 or int(candidate.get("id", -10000 - i)) in seen:
			continue
		if safe_props_only and String(candidate.get("kind", "")) in ["barrel_tnt", "barrel_cryo", "decoy_beacon"]:
			continue
		var dist_sq: float = origin.distance_squared_to(candidate.p)
		if dist_sq <= limit_sq and dist_sq < best_sq:
			best_idx = i
			best_sq = dist_sq
	if best_idx < 0:
		return Circuit.NO_HOMING_TARGET
	return Circuit.homing_hit(origin, candidates[best_idx].p)

func has_live_homing_target(b: Dictionary) -> bool:
	# 仅用于查询场上是否存在有效目标。
	return _homing_target(b, INF).found

func retarget(b: Dictionary) -> void:
	b["homing_cd"] = 0.0
	var level: int = Circuit.shot_seek_level(b)
	var hit: Dictionary = _homing_target(b, Circuit.seek_range(level))
	Circuit.steer_shot(b, hit, level, 0.0, true)

func steer_toward_target(b: Dictionary, dt: float) -> void:
	var sk_lv: int = Circuit.shot_seek_level(b)
	if sk_lv <= 0:
		return
	var max_range: float = Circuit.seek_range(sk_lv)
	if not (phase in ["hub", "shop"]) and props.is_empty():
		var hcd: float = float(b.get("homing_cd", 0.0)) - dt
		if hcd > 0.0:
			var tidx: int = int(b.get("homing_tidx", -1))
			var tid: int = int(b.get("homing_tid", -999999))
			if tidx >= 0 and tidx < enemies.size():
				var ce: Dictionary = enemies[tidx]
				if int(ce.id) == tid and float(ce.hp) > 0.0 and (b.seen.is_empty() or not (tid in b.seen)):
					var origin: Vector2 = b.p
					if origin.distance_squared_to(ce.p) <= max_range * max_range:
						b["homing_cd"] = hcd
						Circuit.steer_shot(b, Circuit.homing_hit(origin, ce.p), sk_lv, dt)
						return
		var limit_sq: float = max_range * max_range
		var origin: Vector2 = b.p
		var best_idx := -1
		var best_sq := INF
		var has_seen: bool = not b.seen.is_empty()
		for i in enemies.size():
			var ce: Dictionary = enemies[i]
			if float(ce.hp) <= 0.0 or (has_seen and int(ce.id) in b.seen):
				continue
			var dsq: float = origin.distance_squared_to(ce.p)
			if dsq <= limit_sq and dsq < best_sq:
				best_idx = i
				best_sq = dsq
		if best_idx >= 0:
			b["homing_tidx"] = best_idx
			b["homing_tid"] = int(enemies[best_idx].id)
			b["homing_cd"] = 0.05
			Circuit.steer_shot(b, Circuit.homing_hit(origin, enemies[best_idx].p), sk_lv, dt)
		else:
			b["homing_tidx"] = -1
			b["homing_cd"] = 0.05
			Circuit.steer_shot(b, Circuit.NO_HOMING_TARGET, sk_lv, dt)
		return
	var hit: Dictionary = _homing_target(b, max_range)
	Circuit.steer_shot(b, hit, sk_lv, dt)

func spawn_popup(pos: Vector2, text: String, col: Color, sz := 12) -> void:
	if popups.size() >= MAX_POPUPS:
		return
	popups.append({"p": pos + Vector2(rng.randf_range(-10.0, 10.0), -18.0), "text": text, "life": 0.55, "max_life": 0.55, "color": col, "size": sz})

func spawn_impact_slash(pos: Vector2, col: Color, rad := 26.0) -> void:
	if impact_slashes.size() >= MAX_IMPACT_SLASHES:
		return
	impact_slashes.append({"p": pos, "col": col, "rad": rad, "ang": rng.randf_range(-0.6, 0.6), "life": 0.22, "max_life": 0.22})

func _clear_obstacle_hits() -> void:
	obstacle_hits.clear()
	_beam_ob_hit_cd = 0.0

func spawn_obstacle_hit(ob_idx: int, pos: Vector2, col: Color, hit_dir := Vector2.ZERO) -> void:
	if obstacle_hits.size() >= MAX_OBSTACLE_HITS:
		obstacle_hits.pop_front()
	obstacle_hits.append({"ob": ob_idx, "p": pos, "col": col, "dir": hit_dir, "life": 0.20, "max_life": 0.20})
	# 逆入射方向抛出短火花。纯视觉效果不消耗关卡随机序列。
	var back := Vector2.UP if hit_dir.is_zero_approx() else -hit_dir.normalized()
	var count := mini(3, maxi(0, budget.effective_max_sparks() - sparks.size()))
	for k in count:
		var v := back.rotated((k - (count - 1) * 0.5) * 0.62) * (88.0 + k * 29.0)
		sparks.append({"p": pos, "v": v, "life": 0.14 + k * 0.02, "col": col})

func _beam_obstacle_hits() -> void:
	# 仅取融合裁剪后的可见末端，分支共用一次节流。
	for path in beam.paths:
		var pts: PackedVector2Array = path.points
		if pts.size() < 2:
			continue
		var end_p := pts[-1]
		for oi in obstacles.size():
			var ob: Rect2 = obstacles[oi]
			if not ob.grow(2.5).has_point(end_p) or ob.grow(-2.5).has_point(end_p):
				continue
			var col := Display.GOLD if path.star else Display.MINT
			if path.depth > 0:
				col = Display.BLUE if path.hue < 0 else (Display.IRIS if path.hue > 0 else Display.CYAN)
			col = Fusion.COLORS.get(path.tone, col)
			if path.tone == "purple" and path.super_fused:
				col = Color("E66BFF")
			spawn_obstacle_hit(oi, end_p, col, pts[-2].direction_to(end_p))
			_beam_ob_hit_cd = 0.07
			break

func _shot_obstacle_hit(oi: int, prev: Vector2, pos: Vector2, col: Color) -> void:
	# 回溯本步的入射点，避免高速弹的闪光落在墙内。不改动弹丸坐标或反弹判定。
	var dir := prev.direction_to(pos)
	var t := _ray_rect_t(prev, dir, obstacles[oi], prev.distance_to(pos))
	spawn_obstacle_hit(oi, prev + dir * t, col, dir)

func _ray_rect_t(origin: Vector2, dir: Vector2, rect: Rect2, max_t: float) -> float:
	var tmin := 0.0
	var tmax := max_t
	if absf(dir.x) < 0.00001:
		if origin.x < rect.position.x or origin.x > rect.end.x:
			return max_t
	else:
		var tx1 := (rect.position.x - origin.x) / dir.x
		var tx2 := (rect.end.x - origin.x) / dir.x
		tmin = maxf(tmin, minf(tx1, tx2))
		tmax = minf(tmax, maxf(tx1, tx2))
	if absf(dir.y) < 0.00001:
		if origin.y < rect.position.y or origin.y > rect.end.y:
			return max_t
	else:
		var ty1 := (rect.position.y - origin.y) / dir.y
		var ty2 := (rect.end.y - origin.y) / dir.y
		tmin = maxf(tmin, minf(ty1, ty2))
		tmax = minf(tmax, maxf(ty1, ty2))
	if tmax >= tmin and tmin >= 0.0 and tmin < max_t:
		return tmin
	return max_t

func raycast_arena(origin: Vector2, dir: Vector2, max_len := 920.0) -> Vector2:
	var d := dir.normalized()
	if d.is_zero_approx():
		return origin
	var best := max_len
	if d.x > 0.0001: best = minf(best, (FIELD.end.x - origin.x) / d.x)
	elif d.x < -0.0001: best = minf(best, (FIELD.position.x - origin.x) / d.x)
	if d.y > 0.0001: best = minf(best, (FIELD.end.y - origin.y) / d.y)
	elif d.y < -0.0001: best = minf(best, (FIELD.position.y - origin.y) / d.y)
	for ob in obstacles:
		best = minf(best, _ray_rect_t(origin, d, ob, best))
	return origin + d * maxf(0.0, best)

func _detonate_barrel_tnt(pp: Vector2) -> void:
	ArenaWave._detonate_barrel_tnt(self, pp)

func _detonate_barrel_cryo(pp: Vector2) -> void:
	ArenaWave._detonate_barrel_cryo(self, pp)

func advance_props(dt: float) -> void:
	ArenaWave.advance_props(self, dt)

func _advance_special_stage(dt: float) -> void:
	ArenaWave._advance_special_stage(self, dt)

func _trigger_energy_orb(pp: Vector2) -> void:
	ArenaWave._trigger_energy_orb(self, pp)

func damage_prop(index: int, amount: float, hit_pt: Vector2, is_laser := false, silent := false) -> void:
	ArenaWave.damage_prop(self, index, amount, hit_pt, is_laser, silent)

func apply_slow(e: Dictionary, duration: float, mult: float) -> void:
	e["slow_t"] = maxf(float(e.get("slow_t", 0.0)), duration)
	e["slow_mult"] = minf(float(e.get("slow_mult", 1.0)), mult)

# 首领附属物与伤害事件。节点死亡立即失效，和普通敌人一起在命中遍历结束时回收。
func _clear_boss_effects() -> void:
	BossDirector._clear_boss_effects(self)

func _boss_dead(e: Dictionary) -> void:
	BossDirector._boss_dead(self, e)

func _prism_nodes(e: Dictionary) -> Array:
	return BossDirector._prism_nodes(self, e)

func _hive_guards(e: Dictionary) -> Array:
	return BossDirector._hive_guards(self, e)

func _chrono_anchors(e: Dictionary) -> Array:
	return BossDirector._chrono_anchors(self, e)

func _titan_hull_rect(e: Dictionary) -> Rect2:
	return BossDirector._titan_hull_rect(self, e)

func _push_out_of_titan_hulls(p: Vector2, rad: float) -> Vector2:
	return BossDirector._push_out_of_titan_hulls(self, p, rad)

func _hive_ports(e: Dictionary) -> Array[Vector2]:
	return BossDirector._hive_ports(self, e)

func _seraph_emitters(e: Dictionary) -> Array[Vector2]:
	return BossDirector._seraph_emitters(self, e)

func _chrono_pylons(e: Dictionary) -> Array[Vector2]:
	return BossDirector._chrono_pylons(self, e)

func _add_titan_break(e: Dictionary, amount: float, pop_pt := Vector2.ZERO) -> void:
	BossDirector._add_titan_break(self, e, amount, pop_pt)

func _trigger_titan_break(e: Dictionary) -> void:
	BossDirector._trigger_titan_break(self, e)

func _seraph_spawn_over_nodes(e: Dictionary) -> void:
	BossDirector._seraph_spawn_over_nodes(self, e)

func _hit_seraph_over_node(e: Dictionary, node: Dictionary, dmg: float, hit_pt: Vector2, src: String) -> void:
	BossDirector._hit_seraph_over_node(self, e, node, dmg, hit_pt, src)

func _spawn_hive_guards(e: Dictionary, want_add: int) -> void:
	BossDirector._spawn_hive_guards(self, e, want_add)

func _spawn_chrono_anchors(e: Dictionary) -> void:
	BossDirector._spawn_chrono_anchors(self, e)

func _restore_nodes(e: Dictionary) -> void:
	BossDirector._restore_nodes(self, e)

func _shock(p: Vector2, radius: float, color: Color) -> void:
	BossDirector._shock(self, p, radius, color)

func _phase_shift(e: Dictionary) -> void:
	BossDirector._phase_shift(self, e)

func _break_armor(e: Dictionary) -> void:
	BossDirector._break_armor(self, e)

func _shield_pulse(center: Vector2, src: String) -> void:
	_shock(center, 68.0, Display.CYAN)
	spawn_popup(center, "✦裂盾震荡!", Display.GOLD, 14)
	for i in enemies.size():
		if enemies[i].hp > 0 and center.distance_to(enemies[i].p) <= 68.0:
			damage_enemy(i, 18.0, enemies[i].p, src)

func _cryo_hit(e: Dictionary, dealt: float) -> void:
	BossDirector._cryo_hit(self, e, dealt)

func _trigger_vortex_rebound(pos: Vector2) -> void:
	var rmod: Dictionary = resonance_mods()
	if not bool(rmod.vortex_rebound):
		return
	events.vortex(pos, rmod.singularity_barrage)
	if vortex_rebound_cd <= 0.0:
		vortex_rebound_cd = 0.38 if rmod.singularity_barrage else 0.75
		ammo = mini(plan.capacity, ammo + 1)
		spawn_popup(pos + Vector2(0, -14), "✦ 奇点回弹 +1", Color("C29BFF"), 11)

func _gravity_ripple(hit_pt: Vector2, key: Variant) -> void:
	if float(proc_wait.get(key, 0.0)) <= 0.000001:
		proc_wait[key] = 0.45
		if ripples.size() < budget.effective_max_ripples():
			ripples.append({"p": hit_pt, "life": 0.26, "max_life": 0.26, "radius": 64.0, "color": Color("C29BFF")})

func _gravity_anchor(e: Dictionary) -> Vector2:
	var ep: Vector2 = e.p
	var sum_p := ep * 2.0
	var weight := 2.0
	for other in enemies:
		if float(other.hp) > 0.0 and int(other.id) != int(e.id):
			var d := ep.distance_to(other.p)
			if d <= 110.0:
				var w := 1.0 - d / 130.0
				sum_p += Vector2(other.p) * w
				weight += w
	return sum_p / weight

# 将融爆算入本次直击，保留护盾、首领转阶段、击杀及伤害归属的单次结算。
func _apply_elemental_modules(e: Dictionary, hit_pt: Vector2, spec: Dictionary, base_hit: float, rmod: Dictionary) -> float:
	if spec.is_empty():
		return 0.0
	events.inflict_all(self, e, spec)
	var g_anchor := _gravity_anchor(e) if int(spec.get("gravity_level", 0)) > 0 else Vector2(e.p)
	events.apply_elements(self, e, hit_pt, spec, g_anchor)
	if int(spec.get("gravity_level", 0)) >= 3:
		_gravity_ripple(g_anchor, int(e.id) + 700000)
	if rmod.scorch_earth and (spec.get("heavy", false) or int(spec.get("blast", 0)) > 0) and e.get("ailments", {}).has("burn"):
		events.scorch(e.p)
	if not rmod.thermal_shock:
		return 0.0
	var burst := events.thermal_shock(self, e, e.p, base_hit, rmod, proc_wait, "shock_%d" % int(e.id))
	if burst > 0.0:
		spawn_popup(e.p + Vector2(0, -22), "❄🔥 热震!", Display.GOLD, 13)
	return burst

func _apply_leech(spec: Dictionary, src: String, is_kill: bool) -> void:
	var ll := int(spec.get("leech_level", 0))
	if ll > 0 and phase == "combat" and src != "element":
		if leech_mod_cd <= 0.0:
			leech_mod_cd = 0.85
			leech_health(1.5 + 0.5 * float(ll - 1))
			if ll >= 2:
				player_armor = minf(player_max_armor, player_armor + 2.5)
		if ll >= 3 and is_kill:
			leech_health(2.0)
			add_skill_energy(0.35, true)

func damage_enemy(index: int, amount: float, hit_pt: Vector2, src := "proj", armor_pierce := 0,
		crit_chance := 0.0, spec: Dictionary = {}, hit_zone := "core") -> void:
	if index < 0 or index >= enemies.size():
		return
	var e: Dictionary = enemies[index]
	if e.hp <= 0:
		return
	var boss_id: String = e.get("boss_id", "") if e.kind == "boss" else ""
	if boss_id == "overmind" and e.phase_invuln > 0.0:
		spawn_popup(hit_pt, "相位无敌", Display.CYAN, 12)
		return
	var break_active := bool(e.get("titan", false)) and float(e.get("break_t", 0.0)) > 0.0
	var eff_amt := amount * Circuit.incoming_mult(e)
	if boss_id == "prism_weaver":
		if not e.nodes_started:
			_restore_nodes(e)
		eff_amt *= 1.0 - 0.14 * _prism_nodes(e).size()
	elif boss_id == "hive_sovereign":
		if not break_active and not _hive_guards(e).is_empty():
			eff_amt *= 0.30
			if float(e.get("hive_dr_pop_t", 0.0)) <= 0.0:
				e["hive_dr_pop_t"] = 0.65
				spawn_popup(hit_pt + Vector2(0, -14), "护卫减伤 -70%", Display.GOLD, 11)
	# 击破瘫痪 +50% 易伤与常规小易伤 +25% 取高值不叠乘
	if break_active:
		eff_amt *= 1.50
	elif float(e.get("vuln_t", 0.0)) > 0.0:
		eff_amt *= 1.25
	# 直击使用在途弹丸或当前光束的快照，溅射、链跃和技能不重复触发直击加成。
	var counts: Dictionary = spec.get("stack_counts", {})
	if spec.is_empty() and armor_pierce > 0 and src != "skill":
		# 兼容只传穿甲等级的旧调用，升级带来的穿透次数不算额外枚数。
		counts = plan.get("stack_counts", {})
	var slow_lv: int = 0 if src == "skill" else int(spec.get("slow_level", 0))
	if slow_lv >= 3:
		if float(e.get("slow_t", 0.0)) > 0.0:
			eff_amt *= 1.25
		apply_slow(e, 2.2, 0.60)
	elif slow_lv == 2:
		apply_slow(e, 1.6, 0.75)
	if src != "skill" and int(counts.get("重弹", 0)) >= 3 and (e.kind in ["heavy", "bastion", "commander", "boss"] or String(e.get("elite", "")) != ""):
		eff_amt *= 1.18
	var full_ap: bool = int(counts.get("穿甲", 0)) >= 3 or (src == "skill" and armor_pierce >= 3)
	var is_crit := false
	if crit_chance > 0.0 and src != "laser" and rng.randf() < crit_chance:
		eff_amt *= 1.75
		is_crit = true
	var rmod_hit := resonance_mods()
	if String(e.kind) == "dummy":
		if src != "skill":
			eff_amt += _apply_elemental_modules(e, hit_pt, spec, eff_amt, rmod_hit)
		e.flash = 0.08
		bench_hits.append({"t": elapsed, "d": eff_amt})
		if eff_amt >= (4.0 if src == "laser" else 2.0):
			var dcol := Display.GOLD if is_crit else (Display.GOLD if eff_amt >= 22.0 else Display.TEXT)
			spawn_popup(hit_pt, ("⚡暴击−%.0f" if is_crit else "−%.0f") % eff_amt, dcol, 13 if is_crit else 11)
		if src != "laser":
			play_sfx("hit", rng.randf_range(0.95, 1.12), 80)
		return
	var shielded_hit := false
	var turn_lv := 0 if src == "skill" else int(spec.get("turn_level", 0))
	var shield_bonus := Circuit.turn_shield_damage_mult(turn_lv, 0 if src == "skill" else int(spec.get("turn_boosted", 0)))
	var flanked: bool = src != "skill" and bool(spec.get("flanked_shield", false)) and spec.get("flank_id", e.get("id", -1)) == e.get("id", -1)
	if e.has("shield_angle") and (flanked or hit_pt.distance_squared_to(Vector2(e.p)) > 4.0):
		var inc_ang: float = (hit_pt - Vector2(e.p)).angle()
		if not flanked and absf(angle_difference(float(e.shield_angle), inc_ang)) <= 1.05:
			eff_amt *= shield_bonus
			eff_amt *= 0.85 if full_ap else (0.70 if armor_pierce > 0 else 0.40)
			shielded_hit = true
			play_sfx("shield_block", rng.randf_range(0.95, 1.12), 75)
			warden_blocks += 1
			if warden_blocks == 3 and not tutorial_mode and not echo_tips_shown.has("warden"):
				echo_tips_shown["warden"] = true
				announce("🤖 ECHO：棱镜护卫正面减伤 60%！试试射 45° 折射镜、穿甲弹或绕后侧击！", 2.8)
		else:
			eff_amt *= Circuit.turn_flank_damage_mult(turn_lv)
			if flanked:
				_trigger_vortex_rebound(hit_pt)
	if src != "skill" and bool(rmod_hit.siphon_overcharge) and phase == "combat" and src != "element" and siphon_oc_cd <= 0.0 and (armor_pierce > 0 or int(spec.get("pierce", 0)) > 0 or float(e.get("shield_hp", 0.0)) > 0.0):
		siphon_oc_cd = 0.60
		add_skill_energy(0.45 if rmod_hit.overclock_eternity else 0.25, true)
		player_armor = minf(player_max_armor, player_armor + (4.0 if rmod_hit.overclock_eternity else 2.0))
		spawn_popup(pilot + Vector2(0, -16), "⚡ 虹吸回能+甲", Color("FF7298"), 11)
	var pulse := false
	# 护盾溢出时按同一倍率换回未被吸收的原始伤害。
	if float(e.get("shield_hp", 0.0)) > 0.0:
		var shield_mult: float = 2.0 if full_ap else (1.50 if armor_pierce > 0 else 1.0)
		if not shielded_hit:
			shield_mult *= shield_bonus
		var sh_dmg: float = eff_amt * shield_mult
		var absorb := minf(float(e.shield_hp), sh_dmg)
		e.shield_hp = float(e.shield_hp) - absorb
		eff_amt = maxf(0.0, eff_amt - absorb / shield_mult)
		total_damage += absorb
		if src == "laser": laser_damage += absorb
		elif src == "skill": skill_damage += absorb
		else: proj_damage += absorb
		e.flash = 0.06
		if float(e.shield_hp) <= 0.000001:
			e.shield_hp = 0.0
			if boss_id == "abyss_forge":
				_break_armor(e)
			pulse = src != "skill" and turn_lv >= 3
			spawn_popup(e.p, "⚡破盾!", Display.CYAN, 14)
			spawn_impact_slash(e.p, Display.CYAN, float(e.radius) * 1.45)
		if eff_amt <= 0.001:
			if src != "laser" and absorb >= 3.0:
				spawn_popup(hit_pt, "盾 −%.0f" % absorb, Display.CYAN, 11)
			if src != "laser":
				play_sfx("ui", 1.2, 70)
			if pulse:
				_shield_pulse(e.p, src)
			return
	if src != "skill" and eff_amt > 0.0:
		eff_amt += _apply_elemental_modules(e, hit_pt, spec, eff_amt, rmod_hit)
	var previous_hp := float(e.hp)
	e.hp = maxf(0.0, previous_hp - eff_amt)
	if boss_id == "overmind" and not e.phase2 and previous_hp >= e.max_hp * 0.5 and e.hp <= e.max_hp * 0.5:
		e.hp = e.max_hp * 0.5
		_phase_shift(e)
	var dealt := previous_hp - float(e.hp)
	if dealt > 0.0 and src != "skill":
		_apply_leech(spec, src, e.hp <= 0.0001)
	if boss_id == "cryo_arbiter":
		_cryo_hit(e, dealt)
	if bool(e.get("titan", false)) and dealt > 0.0:
		if break_active:
			e.break_dmg_taken = float(e.get("break_dmg_taken", 0.0)) + dealt
			if not bool(e.get("break_rebooted", false)) and float(e.break_dmg_taken) >= float(e.max_hp) * 0.35 and float(e.break_t) > 0.50:
				e.break_rebooted = true
				e.break_t = 0.50
				spawn_popup(Vector2(minf(float(e.p.x), FIELD.end.x - 175.0), float(e.p.y) - 24.0), "⚠ 过载保护 · 紧急重启!", Display.HOT, 14)
		elif float(e.hp) > 0.0:
			var zone_stagger := 0.20 if hit_zone == "hull" else 1.0
			var skill_a_mult := 1.35 if (src == "skill" and String(active_skill_info().branch) == "a") else 1.0
			var base_stagger := 1.80 if boss_id == "starfall_seraph" else 1.45
			var stagger_add := (dealt / maxf(1.0, float(e.max_hp))) * 100.0 * base_stagger * zone_stagger * skill_a_mult
			_add_titan_break(e, stagger_add, hit_pt)
	e.flash = 0.08
	total_damage += dealt
	if src == "laser": laser_damage += dealt
	elif src == "skill": skill_damage += dealt
	else: proj_damage += dealt
	if dealt >= (4.0 if src == "laser" else 2.0):
		var pcol := Display.GOLD if is_crit else (Display.BLUE if shielded_hit else (Display.GOLD if (dealt >= 22.0 or src == "skill") else Display.TEXT))
		var ptxt := ("⚡暴击−%.0f" if is_crit else ("盾−%.0f" if shielded_hit else "−%.0f")) % dealt
		spawn_popup(hit_pt, ptxt, pcol, 14 if is_crit else (13 if dealt >= 25.0 else 11))
		if is_crit:
			spawn_impact_slash(hit_pt, Display.GOLD, 24.0)
	if e.hp <= 0.0001:
		if phase == "combat" and e.kind != "dummy" and src != "skill":
			add_skill_energy(1.0, true)
		e.hp = 0.0
		if e.kind == "boss":
			spawn_impact_slash(e.p, Display.GOLD, 72.0)
			_boss_dead(e)
		elif e.kind == "commander" or String(e.get("elite", "")) != "":
			spawn_impact_slash(e.p, Display.GOLD if e.kind == "commander" else Display.HOT, 44.0 if e.kind == "commander" else 30.0)
		elif e.kind == "prism_node":
			for parent in enemies:
				if parent.id == e.owner_id and parent.hp > 0:
					parent.vuln_t = 4.0
					if parent.node_cd <= 0.0:
						parent.node_cd = 13.0
					spawn_popup(parent.p, "✦ 节点击碎 · 本体易伤 +25%!", Display.GOLD, 14)
			return
		elif e.kind == "hive_guard":
			for parent in enemies:
				if int(parent.id) == int(e.get("owner_id", -1)) and float(parent.hp) > 0.0:
					if _hive_guards(parent).is_empty():
						parent["hive_broken_t"] = 2.4
						parent.mech_streak = int(parent.get("mech_streak", 0)) + 1
						_shock(parent.p, 160.0, Display.GOLD)
						spawn_popup(parent.p, "✦ 护盾崩解 · 失衡 +47!", Display.GOLD, 15)
						announce("✦ 蜂巢护卫已全灭！黄金护盾崩解并大幅推进失衡条！", 2.2)
						_add_titan_break(parent, 47.0, parent.p)
					else:
						_add_titan_break(parent, 22.0, e.p)
		elif e.kind == "chrono_anchor":
			# 击破时律锚点：释放广域冰青时间减速波、令方碑易伤 3.5 秒并灌入 +28 失衡（连清两轮直触发 6s 深度瘫痪！）
			_shock(e.p, 210.0, Display.CYAN)
			for es in enemy_shots:
				if Vector2(es.p).distance_to(Vector2(e.p)) <= 220.0:
					es.v = Vector2(es.v) * 0.55
			for parent in enemies:
				if int(parent.id) == int(e.get("owner_id", -1)) and float(parent.hp) > 0.0:
					parent.vuln_t = maxf(float(parent.get("vuln_t", 0.0)), 3.5)
					if _chrono_anchors(parent).is_empty():
						parent.mech_streak = int(parent.get("mech_streak", 0)) + 1
					spawn_popup(parent.p, "⏳ 锚点击碎 · 失衡 +28!", Display.CYAN, 14)
					_add_titan_break(parent, 28.0, e.p)
			return
		kills += 1
		combo_count += 1
		combo_timer = 4.2
		best_combo = maxi(best_combo, combo_count)
		if combo_count >= 3:
			spawn_popup(e.p + Vector2(0, -14), "×%d 连破!" % combo_count, Display.GOLD if combo_count >= 4 else Display.CYAN, 13)
			play_sfx("combo", minf(1.38, 0.94 + combo_count * 0.04), 75)
		if lifesteal_on_kill > 0.0:
			leech_health(lifesteal_on_kill)
		# 灼烧 ×3 专精：击杀燃烧敌机触发烈焰爆燃（技能击杀不触发芯片特效）
		if src != "skill" and int(spec.get("burn_level", plan.get("burn_level", 0))) >= 3 and e.get("ailments", {}).has("burn"):
			if bursts.size() < MAX_BURSTS:
				bursts.append({"p": e.p, "time": 0.22})
			for bi in enemies.size():
				if bi != index and float(enemies[bi].hp) > 0.0 and Vector2(enemies[bi].p).distance_to(Vector2(e.p)) <= 84.0 + float(enemies[bi].radius):
					events.inflict(self, enemies[bi], {"kind": "burn", "strength": 0.9, "seconds": 2.5})
					damage_enemy(bi, 24.0 * effective_damage_mult(), enemies[bi].p, "element")
		# 趣味奇遇「蜂群潮汐」：击破触发小范围连锁爆裂 + 回复弹药，清屏爽感拉满
		if String(special_stage.get("id", "")) == "swarm_tide" and src != "element":
			ammo = mini(plan.capacity, ammo + 1)
			fuel_used = maxf(0.0, fuel_used - 0.35)
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": e.p, "life": 0.22, "max_life": 0.22, "radius": 56.0, "color": Color("58F6B8")})
			for si in enemies.size():
				if si != index and float(enemies[si].hp) > 0.0 and Vector2(enemies[si].p).distance_to(Vector2(e.p)) <= 56.0 + float(enemies[si].radius):
					damage_enemy(si, 14.0 * effective_damage_mult(), enemies[si].p, "element")
		add_shake(0.45 if e.kind == "boss" else 0.18)
		if shake_enabled:
			hitstop_t = maxf(hitstop_t, 0.06 if e.kind == "boss" else 0.026)
		play_sfx("kill", 0.78 if e.kind == "boss" else rng.randf_range(0.95, 1.15), 55)
		if ripples.size() < budget.effective_max_ripples():
			ripples.append({"p": e.p, "life": 0.30, "max_life": 0.30, "radius": float(e.radius) * 2.1, "color": Display.GOLD})
		var spark_n: int = mini(20 if e.kind == "boss" else 10, maxi(0, budget.effective_max_sparks() - sparks.size()))
		for _s in spark_n:
			sparks.append({"p": hit_pt, "v": Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(65, 250), "life": rng.randf_range(0.14, 0.34)})
		spawn_coin_drop(e)
		maybe_drop(e)
	else:
		if src != "laser":
			play_sfx("hit", rng.randf_range(0.92, 1.10), 80)
	if pulse:
		_shield_pulse(e.p, src)

func spawn_coin_drop(e: Dictionary) -> void:
	var lo := 2
	var hi := 5
	match String(e.kind):
		"courier": lo = 36; hi = 46
		"sniper": lo = 4; hi = 7
		"warden": lo = 5; hi = 8
		"bastion": lo = 6; hi = 10
		"commander": lo = 18; hi = 28
		"boss": lo = 48; hi = 68
	if String(special_stage.get("id", "")) == "swarm_tide" and String(e.kind) in ["scout", "sniper"]:
		lo = 1
		hi = 2
	if String(e.get("elite", "")) != "":
		lo += 3
		hi += 6
	var total_val: int = rng.randi_range(lo, hi)
	var pieces: int = 3 if total_val >= 35 else (2 if total_val >= 14 else 1)
	var left_v := total_val
	for k in pieces:
		var part_v := left_v if k == pieces - 1 else maxi(1, int(roundf(float(total_val) / float(pieces))))
		left_v -= part_v
		var v_sc := Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(55.0, 125.0)
		pickups.append({"p": Vector2(e.p), "v": v_sc, "life": 0.24, "type": "coin", "amount": part_v, "label": "+%dG" % part_v, "color": Display.GOLD})

func _drop_coin(pos: Vector2, amount: int) -> void:
	pickups.append({"p": pos, "life": 0.35, "type": "coin", "amount": amount, "label": "+%dG" % amount, "color": Display.GOLD})

func maybe_drop(e: Dictionary) -> void:
	if e.kind == "boss":
		if wave >= 3:
			pickups.append({"p": Vector2(e.p), "v": Vector2(0, -45), "life": 0.25, "type": "wildcard", "amount": 1, "label": "✦ 万能核心", "color": Display.IRIS})
		return
	if e.kind == "courier":
		var pool_c: Array = Roster.module_pool(board, Circuit.FLIGHT_PARTS, Roster.max_module_tier_for_wave(wave), Roster.ModuleSource.DROP, wave)
		if not pool_c.is_empty():
			var part_c := Roster.pick_weighted_module(rng, pool_c)
			pickups.append({"p": Vector2(e.p) + Vector2(14, 0), "v": Vector2(40, -30), "life": 0.25, "type": "part", "kind": part_c, "label": "★ " + part_c, "color": Display.GOLD})
		return
	var max_t: int = Roster.max_module_tier_for_wave(wave)
	if e.kind == "commander":
		_drop_coin(e.p + Vector2(-18, 0), 10)
		_drop_module(e.p + Vector2(18, 0), false, max_t)
		if wave >= 3:
			pickups.append({"p": Vector2(e.p) + Vector2(0, -18), "v": Vector2(0, -55), "life": 0.28, "type": "wildcard", "amount": 1, "label": "✦ 万能核心", "color": Display.IRIS})
		return
	var is_elite := String(e.get("elite", "")) != ""
	var is_frenzy := String(special_stage.get("id", "")) == "elite_frenzy"
	var chance: float = 0.45 if is_elite else float(diff_data.drop_chance)
	if is_frenzy:
		chance = minf(0.90, chance * 2.0)
	if rng.randf() > chance:
		return
	var roll := rng.randf()
	var drop_cap := 4 if is_frenzy else 3
	# 小额金币不占模块配额，指挥官仍保底一件模块与万能核心。
	if roll < 0.20 or wave_part_drops >= drop_cap:
		_drop_coin(e.p, rng.randi_range(4, 7))
		return
	# v7.0+：试制芯片不再免费掉落，第 4 波起普通/精英敌机改掉紫色「万能核心」用于制作台合成试制芯片！
	if wave >= 4 and roll >= (0.72 if is_elite else 0.88):
		wave_part_drops += 1
		pickups.append({"p": Vector2(e.p), "life": 0.32, "type": "wildcard", "amount": 1, "label": "✦ 万能核心", "color": Display.IRIS})
		return
	_drop_module(e.p, roll < 0.46, max_t)

func _drop_module(pos: Vector2, gun_part: bool, max_tier: int) -> void:
	var parts: Array = Circuit.GUN_PARTS if gun_part else Circuit.FLIGHT_PARTS
	var pool: Array = Roster.module_pool(board, parts, max_tier, Roster.ModuleSource.DROP, wave)
	if pool.is_empty():
		return
	var part := Roster.pick_weighted_module(rng, pool)
	wave_part_drops += 1
	pickups.append({"p": pos, "life": 0.35, "type": "part", "kind": part, "label": part,
		"color": [Display.BLUE if gun_part else Display.MINT, Display.IRIS, Display.GOLD][int(Circuit.MODULE_TIER[part]) - 1]})

# 折光塔与闪刃仅享受数值加成（伤倍/暴击率/穿甲），绝不触发溅射、链雷或任何芯片特效。
func _damage_skill_target(j: int, damage: float, hit_pt: Vector2, sp: Dictionary, _effect_scale := 1.0) -> void:
	damage_enemy(j, damage, hit_pt, "skill", int(sp.armor_pierce), float(sp.crit_chance), {})

func on_hit(j: int, direction: Vector2, damage: float, armed: bool, blast: int, from_laser := false,
		chain_n := 0, armed_lv := 0, inherit_seek := 0, inherit_chain := 0, stack_counts: Dictionary = {},
		damage_src := "proj", parent: Dictionary = {}) -> void:
	if j < 0 or j >= enemies.size():
		return
	if blast > 0 or chain_n > 0:
		_apply_splash_and_chain(j, damage, blast, chain_n, damage_src, stack_counts)
	if armed or armed_lv > 0:
		Circuit.launch_shards(launch, enemies[j].p, enemies[j].id, direction, damage, from_laser,
			maxi(1, armed_lv), inherit_seek, inherit_chain, plan if from_laser else parent)

func _apply_splash_and_chain(j: int, damage: float, blast: int, chain_n: int, src: String, stack_counts: Dictionary = {}) -> void:
	var ep: Vector2 = enemies[j].p
	var eid: int = enemies[j].id
	if blast > 0:
		var rmod: Dictionary = resonance_mods()
		var br: float = BLAST_RADIUS * float(rmod.blast)
		if blast >= 3:
			br *= 1.25
		if bursts.size() < MAX_BURSTS:
			bursts.append({"p": ep, "time": 0.25})
		add_blast_shake(0.08)
		play_sfx("blast", rng.randf_range(0.92, 1.08), 80)
		if bool(rmod.scorch_earth) and (enemies[j].get("ailments", {}).has("burn") or int(plan.get("burn_level", 0)) > 0):
			events.scorch(ep)
		for i in enemies.size():
			if enemies[i].hp > 0 and enemies[i].p.distance_to(ep) <= br + float(enemies[i].radius):
				var splash_ratio := 0.14 if i == j else 0.22
				damage_enemy(i, damage * splash_ratio * blast, enemies[i].p, src)
	if chain_n > 0:
		var rmod_c: Dictionary = resonance_mods()
		if stack_counts.is_empty() and chain_n >= 3:
			stack_counts = plan.get("stack_counts", {})
		var electrified: bool = int(stack_counts.get("链雷", 0)) >= 3
		var cur_p: Vector2 = ep
		var visited := [eid]
		var total_hops := mini(chain_n + int(rmod_c.chain_bonus), 4)
		for _hop in total_hops:
			var best_idx := -1
			var best_d: float = 205.0 if electrified else 165.0
			for ei in enemies.size():
				if float(enemies[ei].hp) > 0.0 and not (int(enemies[ei].id) in visited):
					var d_ch := cur_p.distance_to(Vector2(enemies[ei].p))
					if d_ch <= best_d:
						best_d = d_ch
						best_idx = ei
			if best_idx < 0:
				break
			var nxt_p: Vector2 = Vector2(enemies[best_idx].p)
			visited.append(int(enemies[best_idx].id))
			pylon_beams.append({"a": cur_p, "b": nxt_p, "life": 0.16, "max_life": 0.16})
			damage_enemy(best_idx, damage * 0.55, nxt_p, src)
			if float(enemies[best_idx].hp) > 0.0:
				if events.chain_stun(self, enemies[best_idx], nxt_p, rmod_c):
					spawn_popup(nxt_p + Vector2(0, -14), "❄⚡ 冻晕!", Color("7CE8FF"), 12)
				if electrified:
					apply_slow(enemies[best_idx], 0.6, 0.55)
			cur_p = nxt_p
		if visited.size() > 1:
			play_sfx("split", 1.38, 80)

func refund_bounce_ammo(b: Dictionary) -> void:
	if ammo_bounce_cd <= 0.0 and int(b.stack_counts.get("反弹", 0)) >= 3:
		ammo = mini(plan.capacity, ammo + 1)
		ammo_bounce_cd = 0.25

func end_shot(index: int, impact := -1.0, source_id := -1) -> void:
	var b: Dictionary = shots[index]
	shots.remove_at(index)
	if String(b.get("damage_src", "proj")) == "skill":
		return
	var eff_impact: float = impact if impact >= 0.0 else Circuit.shot_impact_damage(b)
	if not b.get("nova", {}).is_empty() and not b.get("nova_child", false) and ripples.size() < budget.effective_max_ripples():
		ripples.append({"p": b.p, "life": 0.24, "max_life": 0.24, "radius": 44.0, "color": Display.GOLD})
	Circuit.launch_nova(launch, b.p, b, eff_impact, false, source_id, active_field())
	events.impact(self, b, "end", eff_impact)
	var op: Dictionary = b.orbit
	if not op.is_empty():
		spawn_orbit_ring(b.p, eff_impact * float(op.ratio), op, float(b.get("origin_mult", 1.0)))

func _pierce_hit(b: Dictionary, impact: float) -> bool:
	events.impact(self, b, "hit", impact)
	if b.tone == "" and not Circuit.returning_shot(b):
		if b.pierce <= 0:
			return false
		b.pierce -= 1
	if not b.orbit.is_empty():
		spawn_orbit_ring(b.p, impact * float(b.orbit.ratio), b.orbit, float(b.get("origin_mult", 1.0)))
	return true

func device_target(origin: Vector2) -> Variant:
	if phase in ["hub", "shop"]:
		return ShopRoom.DUMMY_POS
	var nearest := _nearest_homing_target(origin, [], enemies, INF)
	return nearest.pos if nearest.found else null

func take_enemy_shots(center: Vector2) -> Array:
	var origins := []
	for i in range(enemy_shots.size() - 1, -1, -1):
		if center.distance_squared_to(enemy_shots[i].p) <= 96.0 * 96.0:
			origins.append(enemy_shots[i].p)
			enemy_shots.remove_at(i)
			if origins.size() == 6:
				break
	return origins

func leech_health(amount: float) -> bool:
	if phase != "combat" or player_hp <= 0.0 or player_hp >= player_max_hp:
		return false
	var gain := minf(amount, player_max_hp - player_hp)
	player_hp += gain
	spawn_popup(pilot, "汲取 +%.1f HP" % gain, Display.MINT, 12)
	return true

func _hit_sparks(point: Vector2, count: int) -> void:
	for _i in mini(count, maxi(0, budget.effective_max_sparks() - sparks.size())):
		sparks.append({"p": point, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(52, 185),
			"life": rng.randf_range(0.12, 0.26)})

func _apply_elemental_modules_dummy(hit_pt: Vector2, spec: Dictionary, base_hit := -1.0) -> void:
	var center := ShopRoom.DUMMY_POS
	var rmod := resonance_mods()
	events.apply_elements(self, dummy_effects, hit_pt, spec, center)
	if int(spec.get("gravity_level", 0)) >= 3:
		_gravity_ripple(center, "dummy_grav")
	if base_hit < 0.0:
		base_hit = float(spec.get("damage", 0.0))
	var burst := events.thermal_shock(self, dummy_effects, center, base_hit, rmod, proc_wait, "dummy_shock")
	if burst > 0.0:
		record_shop_dummy_hit(burst, center, false, true)
		spawn_popup(center + Vector2(0, -22), "❄🔥 热震!", Display.GOLD, 13)
	if rmod.scorch_earth and (spec.get("heavy", false) or int(spec.get("blast", 0)) > 0) and dummy_effects.get("ailments", {}).has("burn"):
		events.scorch(center)
	if rmod.siphon_overcharge and siphon_oc_cd <= 0.0:
		siphon_oc_cd = 0.60
		add_skill_energy(0.45 if rmod.overclock_eternity else 0.25)

func _dummy_on_hit(direction: Vector2, damage: float, armed: bool, blast: int, from_laser := false,
		armed_lv := 0, inherit_seek := 0, inherit_chain := 0, parent: Dictionary = {}) -> void:
	var center := ShopRoom.DUMMY_POS
	if blast > 0:
		if bursts.size() < MAX_BURSTS:
			bursts.append({"p": center, "time": 0.25})
		play_sfx("blast", 1.05, 80)
		if resonance_mods().scorch_earth and (dummy_effects.get("ailments", {}).has("burn") or int(plan.get("burn_level", 0)) > 0):
			events.scorch(center)
		record_shop_dummy_hit(damage * 0.14 * blast, center)
	if armed or armed_lv > 0:
		Circuit.launch_shards(launch, center, -999, direction, damage, from_laser, maxi(1, armed_lv), inherit_seek, inherit_chain, plan if from_laser else parent)
	if inherit_chain > 0:
		var angle := rng.randf() * TAU
		var rim := center + Vector2.from_angle(angle) * ShopRoom.DUMMY_RADIUS
		for k in 3:
			angle += 0.85
			var tip_p := center + Vector2.from_angle(angle) * (ShopRoom.DUMMY_RADIUS + rng.randf_range(1.0, 12.0))
			pylon_beams.append({"a": rim, "b": tip_p, "life": 0.12 + 0.025 * k, "max_life": 0.17})
			rim = tip_p

func _advance_events(dt: float) -> void:
	if phase in ["hub", "shop"]:
		dummy_effects.slow_t = maxf(0.0, float(dummy_effects.get("slow_t", 0.0)) - dt)
		if dummy_effects.slow_t <= 0.0:
			dummy_effects.slow_mult = 1.0
		var result := events.advance_target(dummy_effects, ShopRoom.DUMMY_POS, ShopRoom.DUMMY_RADIUS, dt)
		if result.damage > 0:
			record_shop_dummy_hit(result.damage, ShopRoom.DUMMY_POS)
	else:
		for j in enemies.size():
			var e: Dictionary = enemies[j]
			if e.hp <= 0 or (events.zones.is_empty() and not e.has("zone_waits") and not e.has("ailments")):
				continue
			var result := events.advance_target(e, e.p, e.radius, dt)
			if not result.shift.is_zero_approx() and e.kind not in ["dummy","prism_node"]:
				e.p = push_out_of_obstacles(e.p + result.shift, e.radius)
			if result.damage > 0:
				damage_enemy(j, result.damage, e.p, "element")
	events.advance(self, dt)

func advance_shots(dt: float) -> void:
	advancing_shots = true
	var cur_f := active_field()
	var in_safe: bool = phase in ["hub", "shop"]
	var dense_trail: bool = shots.size() > 64
	var has_mirrors: bool = not in_safe and not mirrors.is_empty()
	var has_obs: bool = not obstacles.is_empty()
	var has_props: bool = not in_safe and not props.is_empty()
	var max_sparks: int = budget.effective_max_sparks()
	var max_ripples: int = budget.effective_max_ripples()
	var titan_indices: Array[int] = []
	var shielded_enemies: Array = []
	var grid_enemy_count: int = enemies.size()
	_enemy_grid.clear()
	if not in_safe:
		for j in grid_enemy_count:
			var ej: Dictionary = enemies[j]
			if float(ej.hp) <= 0.0:
				continue
			if ej.has("shield_angle") and ej.kind != "dummy":
				shielded_enemies.append(ej)
			if bool(ej.get("titan", false)):
				titan_indices.append(j)
			else:
				_enemy_grid.insert_enemy(j, ej.p, float(ej.radius))
	for i in range(shots.size() - 1, -1, -1):
		var b: Dictionary = shots[i]
		if b.tone != "":
			b.trail.append(b.p)
			if b.trail.size() > 18:
				b.trail.pop_front()
		elif not dense_trail:
			b.trail.append(b.p)
			if b.trail.size() > 8:
				b.trail.pop_front()
		else:
			var tt: int = int(b.get("trail_tick", 0))
			b["trail_tick"] = tt + 1
			if (tt & 1) == 0 or b.trail.is_empty():
				b.trail.append(b.p)
				if b.trail.size() > 5:
					b.trail.pop_front()
		if b.get("burn_zone", false):
			for _tick in Circuit.advance_burn_zone(b, dt):
				var zc: Vector2 = b.center
				var zr: float = float(b.radius)
				var tick_d: float = float(b.damage) * (burn_zone_live_mult() / maxf(0.01, float(b.burn_live_mult)) if b.has("burn_live_mult") else 1.0)
				if in_safe:
					var dlim: float = zr + ShopRoom.DUMMY_RADIUS
					if ShopRoom.DUMMY_POS.distance_squared_to(zc) <= dlim * dlim:
						record_shop_dummy_hit(tick_d, ShopRoom.DUMMY_POS)
				else:
					for pi in range(props.size() - 1, -1, -1):
						var pr_r: float = zr + float(props[pi].radius)
						if Vector2(props[pi].p).distance_squared_to(zc) <= pr_r * pr_r:
							damage_prop(pi, tick_d, Vector2(props[pi].p), false, true)
					for j in enemies.size():
						var e: Dictionary = enemies[j]
						if e.hp > 0:
							var er_r: float = zr + float(e.radius)
							if Vector2(e.p).distance_squared_to(zc) <= er_r * er_r:
								damage_enemy(j, tick_d, e.p, "proj")
				if sparks.size() < max_sparks:
					var sa_f := rng.randf() * TAU
					sparks.append({"p": zc + Vector2.from_angle(sa_f) * rng.randf_range(0.0, zr * 0.8), "v": Vector2(rng.randf_range(-18, 18), rng.randf_range(-95, -45)), "life": 0.24})
			if b.life <= 0.000001:
				shots.remove_at(i)
			continue
		var b_rad := Circuit.shot_hit_radius(b)
		if b.has("center"):
			b.phase += b.omega * minf(b.life, dt)
			b.p = b.center + Vector2.from_angle(b.phase) * b.radius
			b.life -= dt
			if cur_f.has_point(b.p):
				if in_safe and "dummy" not in b.seen:
					var dlim_o: float = ShopRoom.DUMMY_RADIUS + b_rad
					if b.p.distance_squared_to(ShopRoom.DUMMY_POS) <= dlim_o * dlim_o:
						b.seen.append("dummy")
						record_shop_dummy_hit(b.damage, b.p)
				for j in enemies.size():
					var e: Dictionary = enemies[j]
					if e.hp > 0 and (b.seen.is_empty() or e.id not in b.seen):
						var elim_o: float = float(e.radius) + b_rad
						if b.p.distance_squared_to(e.p) <= elim_o * elim_o:
							b.seen.append(e.id)
							damage_enemy(j, b.damage, b.p)
			if b.life <= 0.000001:
				shots.remove_at(i)
			continue
		steer_toward_target(b, dt)
		if b.turn_level > 0 and not shielded_enemies.is_empty():
			for target in shielded_enemies:
				if target.hp > 0 and Circuit.steer_flank(b, target.id, target.p, target.shield_angle, target.radius):
					break
		var prev_p: Vector2 = b.p
		var speed: float = b.v.length()
		var step := minf(dt, minf(b.life, b.remaining / maxf(1.0, speed)))
		if b.motion.is_empty():
			b.p += b.v * step
		else:
			Circuit.advance_shot(b, step)
		b.flight_time += step
		b.life -= step
		b.remaining -= speed * step
		b.effect = maxf(0.0, b.effect - dt)
		# 45° 光学反射镜柱反射玩家实弹（+15% 聚焦增伤，最多反射 2 次）
		if has_mirrors and int(b.get("mirror_bounces", 0)) < 2:
			for m in mirrors:
				var hit_m = Geometry2D.segment_intersects_segment(prev_p, b.p, Vector2(m.a), Vector2(m.b))
				if hit_m != null:
					var mn: Vector2 = m.n
					if b.v.dot(mn) > 0.0:
						mn = -mn
					b.v = b.v.bounce(mn)
					b.p = Vector2(hit_m) + mn * 1.6 + b.v.normalized() * 2.5
					var mir_mult := 1.40 if String(special_stage.get("id", "")) == "mirror_labyrinth" else 1.15
					b.damage = float(b.damage) * mir_mult
					b["mirror_bounces"] = int(b.get("mirror_bounces", 0)) + 1
					b.effect = 0.20
					spawn_popup(Vector2(hit_m), "✦ 折射 +%d%%" % roundi((mir_mult - 1.0) * 100.0), Display.CYAN, 11)
					play_sfx("split", 1.24, 65)
					break
		# 障碍物碰撞：光幕弹与「反弹」模块可弹射，普通弹遇障碍物终结
		var hit_obstacle := false
		if has_obs:
			for oi in obstacles.size():
				var rect: Rect2 = obstacles[oi]
				if rect.has_point(b.p):
					var bounce: bool = b.tone != "" or int(b.get("ricochet", 0)) > 0
					_shot_obstacle_hit(oi, prev_p, b.p, Display.CYAN if bounce else _player_shot_color(b))
					if bounce:
						if prev_p.x < rect.position.x:
							b.v.x = -absf(float(b.v.x))
							b.p.x = rect.position.x - 1.5
						elif prev_p.x > rect.end.x:
							b.v.x = absf(float(b.v.x))
							b.p.x = rect.end.x + 1.5
						elif prev_p.y < rect.position.y:
							b.v.y = -absf(float(b.v.y))
							b.p.y = rect.position.y - 1.5
						elif prev_p.y > rect.end.y:
							b.v.y = absf(float(b.v.y))
							b.p.y = rect.end.y + 1.5
						else:
							# 若起点已在掩体内部（如贴掩体分裂/环爆），按最短逃逸轴推出掩体并定向反弹，杜绝内部无限抽搐
							var dl := absf(b.p.x - rect.position.x)
							var dr := absf(rect.end.x - b.p.x)
							var dt_o := absf(b.p.y - rect.position.y)
							var db := absf(rect.end.y - b.p.y)
							var m_pen := minf(minf(dl, dr), minf(dt_o, db))
							if m_pen == dl:
								b.p.x = rect.position.x - 1.5
								b.v.x = -absf(float(b.v.x))
							elif m_pen == dr:
								b.p.x = rect.end.x + 1.5
								b.v.x = absf(float(b.v.x))
							elif m_pen == dt_o:
								b.p.y = rect.position.y - 1.5
								b.v.y = -absf(float(b.v.y))
							else:
								b.p.y = rect.end.y + 1.5
								b.v.y = absf(float(b.v.y))
						b.bounces += 1
						refund_bounce_ammo(b)
						if b.tone == "":
							b["ricochet"] = int(b.get("ricochet", 0)) - 1
							b.damage = float(b.damage) * 1.15
							b.effect = 0.18
							_trigger_vortex_rebound(b.p)
							spawn_popup(b.p, "✦ 弹射 +15%", Display.CYAN, 11)
							play_sfx("split", 1.22, 65)
					else:
						hit_obstacle = true
					break
		if hit_obstacle:
			end_shot(i)
			continue
		if b.tone != "":
			var old_bounces: int = int(b.bounces)
			Fusion.reflect(b, cur_f)
			if b.bounces > old_bounces:
				refund_bounce_ammo(b)
			if not b.hit_wait.is_empty():
				for eid in b.hit_wait.keys():
					b.hit_wait[eid] = float(b.hit_wait[eid]) - dt
		elif not cur_f.has_point(b.p) and int(b.get("ricochet", 0)) > 0:
			if b.p.x < cur_f.position.x:
				b.v.x = absf(float(b.v.x))
			elif b.p.x >= cur_f.end.x:
				b.v.x = -absf(float(b.v.x))
			if b.p.y < cur_f.position.y:
				b.v.y = absf(float(b.v.y))
			elif b.p.y >= cur_f.end.y:
				b.v.y = -absf(float(b.v.y))
			b.p = b.p.clamp(cur_f.position + Vector2.ONE * 2.0, cur_f.end - Vector2.ONE * 2.0)
			refund_bounce_ammo(b)
			b["ricochet"] = int(b.get("ricochet", 0)) - 1
			b.damage = float(b.damage) * 1.15
			b.effect = 0.18
			_trigger_vortex_rebound(b.p)
			spawn_popup(b.p, "✦ 弹射 +15%", Display.CYAN, 11)
			play_sfx("split", 1.22, 65)
		if not cur_f.has_point(b.p):
			b.p = b.p.clamp(cur_f.position, cur_f.end)
			end_shot(i)
			continue
		if not b.zone.is_empty():
			events.trail(self, b, prev_p)
		b.delay -= step
		if b.delay <= 0.000001 and b.life > 0.000001 and b.remaining > 0.001 and b.index < b.steps.size():
			process_chip(b)
		var expired: bool = b.life <= 0.000001 or b.remaining <= 0.001
		var collided := false
		if in_safe:
			var can_hit: bool = float(b.hit_wait.get("dummy", 0.0)) <= 0.000001 if b.tone != "" else "dummy" not in b.seen
			var dummy_lim: float = ShopRoom.DUMMY_RADIUS + b_rad
			if b.source != -999 and can_hit and b.p.distance_squared_to(ShopRoom.DUMMY_POS) <= dummy_lim * dummy_lim:
				if b.tone != "":
					b.hit_wait["dummy"] = 0.3
				else:
					b.seen.append("dummy")
				var impact: float = Circuit.shot_impact_damage(b)
				var d_dmg := impact
				var d_crit: bool = float(b.get("crit_chance", 0.0)) > 0.0 and rng.randf() < float(b.get("crit_chance", 0.0))
				if d_crit:
					d_dmg *= 1.75
				record_shop_dummy_hit(d_dmg, b.p)
				if d_crit:
					spawn_popup(b.p + Vector2(0, -14), "⚡暴击!", Display.GOLD, 12)
				var is_skill_b := String(b.get("damage_src", "proj")) == "skill"
				var sk_lv := Circuit.shot_seek_level(b)
				if not is_skill_b:
					events.inflict_all(self, dummy_effects, b)
					_apply_elemental_modules_dummy(b.p, b, d_dmg)
					_dummy_on_hit(b.v.normalized(), impact, b.armed, b.blast, false, b.armed_level, sk_lv, b.chain_lightning, b)
				_hit_sparks(b.p, 5)
				if ripples.size() < max_ripples:
					ripples.append({"p": b.p, "life": 0.16, "max_life": 0.16, "radius": 18.0, "color": Display.GOLD})
				if is_skill_b or not _pierce_hit(b, impact):
					end_shot(i, impact, -999)
					collided = true
				elif sk_lv >= 3:
					retarget(b)
			if expired and not collided and not Circuit.try_boomerang(b):
				end_shot(i)
			continue
		if has_props:
			for pi in range(props.size() - 1, -1, -1):
				var pr: Dictionary = props[pi]
				var pid: int = int(pr.get("id", -10000 - pi))
				if not b.seen.is_empty() and pid in b.seen:
					continue
				var plim: float = float(pr.radius) + b_rad
				if b.p.distance_squared_to(Vector2(pr.p)) <= plim * plim:
					b.seen.append(pid)
					var impact: float = Circuit.shot_impact_damage(b)
					damage_prop(pi, impact, b.p)
					if _pierce_hit(b, impact):
						if Circuit.shot_seek_level(b) >= 3:
							retarget(b)
						continue
					end_shot(i, impact)
					collided = true
					break
			if collided:
				continue
		# 通过 80px 均匀空间网格 O(1) 取得当前格内常规敌机，并叠加铺屏巨像与同帧新刷敌机
		var cand_bucket: Array = _enemy_grid.bucket(b.p)
		var extra_n: int = enemies.size() - grid_enemy_count
		var pass_count: int = cand_bucket.size() + titan_indices.size() + maxi(0, extra_n)
		for ci in pass_count:
			var j: int
			if ci < cand_bucket.size():
				j = int(cand_bucket[ci])
			elif ci < cand_bucket.size() + titan_indices.size():
				j = titan_indices[ci - cand_bucket.size()]
			else:
				j = grid_enemy_count + (ci - cand_bucket.size() - titan_indices.size())
			var e: Dictionary = enemies[j]
			if e.hp <= 0 or b.source == e.id:
				continue
			# 星穹奏者亮金过载翼核优先直击判定（点爆每座 +30 失衡）
			if String(e.get("boss_id", "")) == "starfall_seraph" and float(e.get("seraph_over_t", 0.0)) > 0.0:
				var s_ems := _seraph_emitters(e)
				var s_nodes: Array = e.get("seraph_over_nodes", [])
				var hit_ov := false
				for nd in s_nodes:
					if not bool(nd.get("alive", false)):
						continue
					var ni: int = int(nd.get("idx", 0))
					var ov_id := -(9000 + ni)
					if (not b.seen.is_empty() and ov_id in b.seen) or ni < 0 or ni >= s_ems.size():
						continue
					if b.p.distance_squared_to(s_ems[ni]) <= (18.0 + b_rad) * (18.0 + b_rad):
						b.seen.append(ov_id)
						var ov_imp: float = Circuit.shot_impact_damage(b)
						_hit_seraph_over_node(e, nd, ov_imp, b.p, String(b.get("damage_src", "proj")))
						if not _pierce_hit(b, ov_imp):
							end_shot(i, ov_imp)
							collided = true
						hit_ov = true
						break
				if collided:
					break
				if hit_ov:
					continue
			var elim: float = float(e.radius) + b_rad
			var core_hit: bool = b.p.distance_squared_to(e.p) <= elim * elim
			var hull_hit := false
			if not core_hit and bool(e.get("titan", false)):
				var hr := _titan_hull_rect(e)
				hull_hit = hr.size.x > 0.0 and hr.grow(b_rad - 2.0).has_point(b.p)
			if not core_hit and not hull_hit:
				continue
			if b.tone != "":
				if float(b.hit_wait.get(e.id, 0.0)) > 0.000001:
					continue
				b.hit_wait[e.id] = 0.3
			elif not b.seen.is_empty() and e.id in b.seen:
				continue
			var sk_lv: int = Circuit.shot_seek_level(b)
			if b.tone == "" or (sk_lv >= 3 and e.id not in b.seen):
				b.seen.append(e.id)
			var impact: float = Circuit.shot_impact_damage(b) * (0.80 if hull_hit else 1.0)
			var damage_src: String = b.get("damage_src", "proj")
			var is_skill_shot := damage_src == "skill"
			damage_enemy(j, impact, b.p, damage_src, b.armor_pierce, b.crit_chance, {} if is_skill_shot else b, "hull" if hull_hit else "core")
			if b.tone == "" and ripples.size() < max_ripples:
				ripples.append({"p": b.p, "life": 0.18, "max_life": 0.18, "radius": 20.0, "color": Display.MINT})
			if not is_skill_shot:
				on_hit(j, b.v.normalized(), impact, b.armed, b.blast, false, b.chain_lightning,
					b.armed_level, sk_lv, b.chain_lightning, b.stack_counts, damage_src, b)
			if not is_skill_shot and _pierce_hit(b, impact):
				if sk_lv >= 3:
					retarget(b)
				continue
			end_shot(i, impact, int(e.id))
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
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].hp <= 0:
			enemies.remove_at(i)

func spawn_enemy_bullet(p: Vector2, v: Vector2, dmg: float, _col: Color, radius := 5.5, opts := {}) -> void:
	if enemy_shots.size() >= MAX_ENEMY_SHOTS:
		return
	var st: String = String(opts.get("style", "orb"))
	var delay_v: float = float(opts.get("delay", 0.0))
	var split_v: float = float(opts.get("split_t", 0.0))
	var stasis_v: float = float(opts.get("stasis_t", 0.0))
	var sp_pos: Vector2 = p
	var edge_pad: float = clampf(radius * 0.65, 2.0, 8.0)
	if not FIELD.has_point(sp_pos):
		sp_pos = sp_pos.clamp(FIELD.position + Vector2(edge_pad, edge_pad), FIELD.end - Vector2(edge_pad, edge_pad))
	if delay_v > 0.0 and not obstacles.is_empty():
		for ob in obstacles:
			if Rect2(ob).has_point(sp_pos):
				sp_pos = push_out_of_obstacles(sp_pos, maxf(radius, 6.0))
				break
	# 敌弹统一采用高辨识度「深红/绯红/炽红」敌对威胁色系，与玩家青/蓝/金/紫弹幕彻底区隔
	var threat_col := Color("FF2B4E")
	if st == "cluster":
		threat_col = Color("FF5A2A")
	elif st == "lance":
		threat_col = Color("FF1F70")
	elif st == "homing":
		threat_col = Color("FF2688")
	elif st == "petal":
		threat_col = Color("FF3D5E")
	enemy_shots.append({
		"p": sp_pos, "v": v * eff_enemy_speed_mult(), "dmg": dmg * eff_enemy_dmg_mult(), "color": threat_col,
		"delay": delay_v, "delay_max": delay_v,
		"bounces": int(opts.get("bounces", 0)), "lava": opts.get("lava", false),
		"r": radius, "life": float(opts.get("life", 4.4)),
		"turn_rate": float(opts.get("turn_rate", 0.0)),
		"accel": float(opts.get("accel", 0.0)),
		"split_t": split_v, "split_max_t": split_v,
		"split_n": int(opts.get("split_n", 0)),
		"homing_t": float(opts.get("homing_t", 0.0)),
		"stasis_t": stasis_v, "stasis_max_t": stasis_v,
		"stasis_redirect": bool(opts.get("stasis_redirect", false)),
		"style": st,
		"grazed": false,
		"trail": []
	})

func _zone(kind: String, p: Vector2, radius: float, ttl: float) -> void:
	BossDirector._zone(self, kind, p, radius, ttl)

func _ice_speed() -> float:
	return BossDirector._ice_speed(self)

func _rays(kind: String, p: Vector2, angle: float, count: int, gap: float, warn: float, duration: float) -> void:
	BossDirector._rays(self, kind, p, angle, count, gap, warn, duration)

# 红线与伤害共用同一份掩体裁剪结果。棱镜光线允许一次镜面或边界反射。
func _trace_hazard(h: Dictionary) -> void:
	BossDirector._trace_hazard(self, h)

func _advance_hazards(dt: float) -> void:
	BossDirector._advance_hazards(self, dt)

func _draw_boss_hazards() -> void:
	BossDirector._draw_boss_hazards(self)

func _boss_status(e: Dictionary) -> String:
	return BossDirector._boss_status(self, e)

func _advance_boss(e: Dictionary, dt: float, fire_dt: float, dir: Vector2) -> void:
	BossDirector._advance_boss(self, e, dt, fire_dt, dir)

# 轻度预判（仅 38% 混合，变向即可优雅躲开，杜绝自瞄赖皮）
func _lead_dir(origin: Vector2, direct: Vector2, proj_speed: float, weight := 0.38) -> Vector2:
	return BossDirector._lead_dir(self, origin, direct, proj_speed, weight)

# 距离与战况感知招式选池（杜绝机械 0→1→2→3 死循环，绝不连续重复同招，且贴脸/拉远各有反制）
func _pick_boss_pattern(e: Dictionary, pat_mod: int, dist: float) -> int:
	return BossDirector._pick_boss_pattern(self, e, pat_mod, dist)

# 七大首领差异化机动 AI 与战术位移技能（告别全体贴右边上下漂浮的木桩行为）
func _boss_desired_velocity(e: Dictionary, dt: float, dir: Vector2, dist: float) -> Vector2:
	return BossDirector._boss_desired_velocity(self, e, dt, dir, dist)

func _overmind_attack(e: Dictionary, dt: float, fire_dt: float, dir: Vector2) -> void:
	BossDirector._overmind_attack(self, e, dt, fire_dt, dir)

func _fan(p: Vector2, dir: Vector2, count: int, gap: float, speed: float, dmg: float, opts: Dictionary) -> void:
	BossDirector._fan(self, p, dir, count, gap, speed, dmg, opts)

func _ring(p: Vector2, count: int, speed: float, offset: float, opts: Dictionary = {}) -> void:
	BossDirector._ring(self, p, count, speed, offset, opts)

func _collapse(count: int, offset: float, star := false) -> void:
	BossDirector._collapse(self, count, offset, star)

func _start_fold(e: Dictionary) -> void:
	BossDirector._start_fold(self, e)

func _advance_weaver(e: Dictionary, dt: float) -> void:
	BossDirector._advance_weaver(self, e, dt)

func _weaver_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	BossDirector._weaver_attack(self, e, pat, dir)

func _forge_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	BossDirector._forge_attack(self, e, pat, dir)

func _cryo_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	BossDirector._cryo_attack(self, e, pat, dir)

func _hive_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	BossDirector._hive_attack(self, e, pat, dir)

func _seraph_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	BossDirector._seraph_attack(self, e, pat, dir)

func _chrono_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	BossDirector._chrono_attack(self, e, pat, dir)

# 长时间隔墙对峙时才寻路。8px 网格留出精英堡垒半径（29px），按地形延迟构建。
const DETOUR_CELL := 8.0

func _detour_path(origin: Vector2) -> PackedVector2Array:
	if _detour_grid == null:
		_detour_grid = AStarGrid2D.new()
		_detour_grid.cell_size = Vector2.ONE * DETOUR_CELL
		_detour_grid.offset = FIELD.position
		_detour_grid.region = Rect2i(Vector2i(4, 4), Vector2i(FIELD.size / DETOUR_CELL) - Vector2i(7, 7))
		_detour_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_detour_grid.update()
		for ob in obstacles:
			var wall: Rect2 = ob.grow(30.0)
			var lo := Vector2i(((wall.position - FIELD.position) / DETOUR_CELL).ceil())
			var hi := Vector2i(((wall.end - FIELD.position) / DETOUR_CELL).floor())
			_detour_grid.fill_solid_region(Rect2i(lo, hi - lo + Vector2i.ONE))
	var start := push_out_of_obstacles(origin, 36.0)
	var goal := push_out_of_obstacles(pilot, 36.0)
	var from := Vector2i(((start - FIELD.position) / DETOUR_CELL).round())
	var to := Vector2i(((goal - FIELD.position) / DETOUR_CELL).round())
	return _detour_grid.get_point_path(from, to, true)

func _detour_velocity(e: Dictionary, desired: Vector2, dt: float) -> Vector2:
	var pos: Vector2 = e.p
	if raycast_arena(pos, pilot - pos, pos.distance_to(pilot)).distance_to(pilot) < 1.0:
		e.blocked_t = maxf(0.0, float(e.get("blocked_t", 0.0)) - 3.0 * dt)
		e.erase("detour")
		return desired
	e.blocked_t = minf(3.0, float(e.get("blocked_t", 0.0)) + dt)
	if e.blocked_t < 3.0 or desired.is_zero_approx() or e.telegraph > 0.0:
		return desired
	if not e.has("detour") or e.route_cd <= 0.0:
		e.detour = _detour_path(pos)
		e.route_cd = 0.75
		e.route_index = 0
	e.route_cd -= dt
	var path: PackedVector2Array = e.detour
	while e.route_index < path.size() and pos.distance_to(path[e.route_index]) < 5.0:
		e.route_index += 1
	if e.route_index >= path.size():
		return desired
	return ((path[e.route_index] - pos) / maxf(dt, 0.0001)).limit_length(e.speed)

func advance_enemies(dt: float) -> void:
	_advance_hazards(dt)
	var fire_rate := eff_enemy_fire_mult()
	var cpos_e := player_core_pos()
	var rem_cnt := remaining_enemy_count()
	var has_tnt := false
	var has_decoy := false
	for pr_chk in props:
		var pk := String(pr_chk.get("kind", ""))
		if pk == "barrel_tnt" and float(pr_chk.get("fuse_t", 0.0)) <= 0.0:
			has_tnt = true
		elif pk == "decoy_beacon" and float(pr_chk.get("active_t", 0.0)) > 0.0:
			has_decoy = true
	for e in enemies:
		if e.hp <= 0.0:
			continue
		var knock_scale := 1.0
		var kt: float = float(e.get("knock_t", 0.0))
		if kt > 0.0:
			var kmax: float = maxf(0.01, float(e.get("knock_max_t", 0.24)))
			var step_dt: float = minf(dt, kt)
			var frac: float = maxf(0.0, (kt - 0.5 * step_dt) / kmax)
			var kv: Vector2 = e.get("knock_v", Vector2.ZERO)
			var move_vec: Vector2 = kv * frac * step_dt
			var prev_kp: Vector2 = Vector2(e.p)
			var next_kp: Vector2 = push_out_of_obstacles(prev_kp + move_vec, float(e.radius))
			var actual_len: float = (next_kp - prev_kp).length()
			e.p = next_kp
			var trail: Array = e.get("knock_trail", [])
			if trail.is_empty() or Vector2(trail[-1]).distance_squared_to(prev_kp) >= 36.0:
				trail.append(prev_kp)
				if trail.size() > 5:
					trail.pop_front()
				e["knock_trail"] = trail
			kt = maxf(0.0, kt - dt)
			if move_vec.length() > 2.5 and actual_len < move_vec.length() * 0.35:
				kt = 0.0
				_hit_sparks(next_kp, 3)
			e["knock_t"] = kt
			if kt <= 0.0:
				e["knock_v"] = Vector2.ZERO
				e["knock_trail"] = []
			else:
				knock_scale = clampf(1.0 - kt / kmax, 0.0, 1.0)
		if float(e.get("stun_t", 0.0)) > 0.0:
			e.stun_t = maxf(0.0, float(e.stun_t) - dt)
			e.flash = maxf(0.0, float(e.flash) - dt)
			continue
		var slow_t: float = float(e.get("slow_t", 0.0))
		var eff_slow_mult: float = 1.0
		if slow_t > 0.0:
			# 最后一帧只减慢实际处于迟缓的时段，预警与弹幕计时保持原速。
			eff_slow_mult = lerpf(1.0, float(e.get("slow_mult", 1.0)), minf(1.0, slow_t / maxf(dt, 0.000001)))
			e.slow_t = maxf(0.0, slow_t - dt)
			if e.slow_t <= 0.0:
				e.slow_mult = 1.0
		var fire_dt: float = dt * eff_slow_mult
		e.flash = maxf(0.0, float(e.flash) - dt)
		e.ai_t += dt
		var to_pilot: Vector2 = pilot - e.p
		var dist := maxf(1.0, to_pilot.length())
		var dir := to_pilot / dist
		var desired_v := Vector2.ZERO
		if e.kind == "prism_node":
			continue
		elif e.kind == "courier":
			e.escape_t = float(e.get("escape_t", 16.0)) - dt
			if float(e.escape_t) <= 0.0:
				e.hp = 0.0
				spawn_popup(e.p, "赏金机已跃迁逃离!", Display.DIM, 12)
				continue
			var flee := (-dir + dir.orthogonal() * sin(e.ai_t * 2.4 + float(e.id % 7)) * 0.95).normalized()
			desired_v = flee * e.speed
		elif e.kind == "drone":
			desired_v = dir * e.speed
			if dist < 44.0:
				_shock(e.p, 54.0, Display.RED)
				e.hp = 0.0
				if invuln <= 0.0:
					hurt_player(15.0 * eff_enemy_dmg_mult())
				continue
		elif e.kind == "scout":
			var orbit_dir := dir.orthogonal() * (1.0 if (e.id % 2 == 0) else -1.0)
			# 小队协同 AI：同类侦察蜂自动保持 85px 侧翼包夹间距，形成双钳夹击而非扎堆重叠
			var sep := Vector2.ZERO
			for other in enemies:
				if other.id != e.id and other.kind == "scout" and float(other.hp) > 0.0:
					var dv: Vector2 = Vector2(e.p) - Vector2(other.p)
					var d_sq := dv.length_squared()
					if d_sq > 0.01 and d_sq < 7225.0:
						var d_len := sqrt(d_sq)
						sep += dv / d_len * ((85.0 - d_len) / 85.0) * 1.15
			desired_v = (dir * (0.65 if dist > 230 else -0.45) + orbit_dir * 0.9 + sep).normalized() * e.speed
			e.fire_cd -= fire_dt * fire_rate
			if e.fire_cd <= 0:
				e.fire_cd = rng.randf_range(1.25, 1.75)
				var is_split_elite := String(e.get("elite", "")) == "splitter"
				if is_split_elite:
					for sa in [-0.22, 0.0, 0.22]:
						spawn_enemy_bullet(e.p + dir.rotated(sa) * 20, dir.rotated(sa) * 245.0, 11.0, Display.GOLD, 5.0, {"style": "petal"})
				else:
					spawn_enemy_bullet(e.p + dir * 20, dir * 245.0, 12.0, Display.RED, 5.0)
					if wave >= 3:
						spawn_enemy_bullet(e.p + dir.rotated(0.14) * 18, dir.rotated(0.14) * 225.0, 10.0, Display.RED, 4.5)
		elif e.kind == "warden":
			# 棱镜护卫 + 小队护航 AI：主动卡位掩护高价值远程/指挥官/Boss，同时保持定向光盾朝向玩家
			var target_ang := dir.angle()
			e.shield_angle = float(e.shield_angle) + clampf(angle_difference(float(e.shield_angle), target_ang), -1.45 * dt, 1.45 * dt)
			var escort_target: Vector2 = Vector2.ZERO
			var has_escort := false
			var best_ally_d_sq := 129600.0
			for ally in enemies:
				if ally.id != e.id and float(ally.hp) > 0.0 and String(ally.kind) in ["sniper", "commander", "boss"]:
					var ad_sq: float = Vector2(e.p).distance_squared_to(Vector2(ally.p))
					if ad_sq < best_ally_d_sq:
						best_ally_d_sq = ad_sq
						escort_target = Vector2(ally.p).lerp(pilot, 0.34)
						has_escort = true
			if has_escort and Vector2(e.p).distance_squared_to(escort_target) > 676.0:
				desired_v = Vector2(e.p).direction_to(escort_target) * e.speed
			else:
				var keep_w := dir * (0.7 if dist > 290 else (-0.4 if dist < 190 else 0.0)) + dir.orthogonal() * sin(e.ai_t * 1.1) * 0.85
				desired_v = keep_w.normalized() * e.speed
			e.fire_cd -= fire_dt * fire_rate
			if e.fire_cd <= 0:
				e.fire_cd = rng.randf_range(1.65, 2.15)
				var arms := 3 if String(e.get("elite", "")) == "splitter" else 2
				for k in arms:
					var off := (float(k) - float(arms - 1) * 0.5) * 0.28
					var d := dir.rotated(off)
					spawn_enemy_bullet(e.p + d * 26, d * 220.0, 13.0, Display.CYAN, 5.8, {"turn_rate": 0.35 if k % 2 == 0 else -0.35, "style": "petal"})
		elif e.kind == "bastion":
			desired_v = dir * (e.speed if dist > 260 else e.speed * 0.25)
			e.fire_cd -= fire_dt * fire_rate
			if e.fire_cd <= 0:
				e.fire_cd = rng.randf_range(1.85, 2.35)
				e.pattern = int(e.pattern) + 1
				if int(e.pattern) % 2 == 0:
					# 裂变子母重弹：飞行 0.72 秒后向 6 方向爆裂
					spawn_enemy_bullet(e.p + dir * 28, dir * 180.0, 16.0, Display.GOLD, 9.5, {"split_t": 0.72, "split_n": 6, "style": "cluster"})
				else:
					for ang in [-0.26, 0.0, 0.26]:
						spawn_enemy_bullet(e.p + dir.rotated(ang) * 26, dir.rotated(ang) * 205.0, 14.0, Color("FF984F"), 6.5)
		elif e.kind == "sniper":
			if e.telegraph > 0:
				e.telegraph -= dt * fire_rate
				desired_v = Vector2.ZERO
				if e.telegraph <= 0:
					spawn_enemy_bullet(e.p + e.aim_dir * 22, e.aim_dir * 460.0, 21.0, Display.IRIS, 6.0, {"style": "lance"})
					e.fire_cd = rng.randf_range(1.9, 2.4)
			else:
				var keep := -dir if dist < 340 else (dir * 0.6 if dist > 540 else dir.orthogonal() * sin(e.ai_t * 1.4))
				desired_v = keep.normalized() * e.speed
				e.fire_cd -= fire_dt * fire_rate
				if e.fire_cd <= 0:
					e.aim_dir = dir
					e.telegraph = 0.65
		elif e.kind == "commander":
			# 第 3 回合精英中 Boss「重装棱镜指挥官」：高机动巡航 + 掩体阻挡扫射激光 + 双肩炮连发
			var hover_c := Vector2(FIELD.end.x - 245.0 + cos(e.ai_t * 1.28) * 124.0, FIELD.get_center().y + sin(e.ai_t * 1.65) * 172.0)
			if float(e.sweep_t) > 0.0:
				e.sweep_t = maxf(0.0, float(e.sweep_t) - dt)
				e.sweep_angle = float(e.sweep_angle) + float(e.sweep_dir) * 0.96 * dt
				desired_v = (hover_c - e.p).limit_length(e.speed * 0.52)
				var s_dir := Vector2.from_angle(float(e.sweep_angle))
				var s_end := raycast_arena(Vector2(e.p), s_dir, 920.0)
				var cpos_s := player_core_pos()
				var cl_p := Geometry2D.get_closest_point_to_segment(cpos_s, Vector2(e.p), s_end)
				if invuln <= 0.0 and cpos_s.distance_to(cl_p) <= CORE_HIT_RADIUS + 7.5:
					hurt_player(19.0 * eff_enemy_dmg_mult())
				if float(e.sweep_t) <= 0.0:
					e.fire_cd = 1.35
			elif float(e.telegraph) > 0.0:
				e.telegraph -= dt * fire_rate
				desired_v = (hover_c - e.p).limit_length(e.speed * 0.25)
				if float(e.telegraph) <= 0.0:
					e.sweep_t = 1.12
					play_sfx("laser_tick", 0.72, 60)
			else:
				desired_v = (hover_c - e.p).limit_length(e.speed)
				e.fire_cd -= fire_dt * fire_rate
				if e.fire_cd <= 0.0:
					var cpat: int = int(e.pattern) % 2
					e.pattern = int(e.pattern) + 1
					if cpat == 0:
						e.sweep_dir = 1.0 if (int(e.pattern) % 4 < 2) else -1.0
						e.sweep_angle = dir.angle() - float(e.sweep_dir) * 0.48
						e.telegraph = 0.68
					else:
						var perp := dir.orthogonal()
						for side in [-1.0, 1.0]:
							var sp_o: Vector2 = Vector2(e.p) + perp * (side * 22.0) + dir * 20.0
							for k in 3:
								spawn_enemy_bullet(sp_o + dir * (k * 10.0), dir * (310.0 + k * 42.0), 14.0, Display.CYAN, 5.8, {"style": "lance"})
						for ang in [-0.45, -0.22, 0.22, 0.45]:
							var d_f := dir.rotated(ang)
							spawn_enemy_bullet(Vector2(e.p) + d_f * 32.0, d_f * 225.0, 12.0, Display.IRIS, 5.4, {"style": "petal"})
						e.fire_cd = 1.45
		elif e.kind == "hive_guard":
			# 护卫主动扇形护航在母舰与玩家之间拦截火力
			var owner_boss := {}
			for cand in enemies:
				if int(cand.id) == int(e.get("owner_id", -1)) and float(cand.hp) > 0.0:
					owner_boss = cand
					break
			if not owner_boss.is_empty():
				var bp: Vector2 = owner_boss.p
				var to_p := bp.direction_to(pilot)
				var wing_s := 1.0 if (int(e.id) % 2 == 0) else -1.0
				var guard_slot := push_out_of_obstacles(bp + to_p * 118.0 + to_p.orthogonal() * (wing_s * 76.0), float(e.radius))
				desired_v = (guard_slot - Vector2(e.p)).limit_length(float(e.speed) * 1.15)
			else:
				var orbit_d := (dir * (0.65 if dist > 260.0 else -0.35) + dir.orthogonal() * (0.95 if (int(e.id) % 2 == 0) else -0.95)).normalized()
				desired_v = orbit_d * e.speed
			e.fire_cd -= fire_dt * fire_rate
			if e.fire_cd <= 0.0:
				for ang in [-0.14, 0.14]:
					var dg := dir.rotated(float(ang))
					spawn_enemy_bullet(e.p + dg * 22.0, dg * 245.0, 12.0, Display.RED, 5.2, {"style": "lance"})
				e.fire_cd = rng.randf_range(1.45, 1.95)
		elif e.kind == "chrono_anchor":
			desired_v = Vector2.ZERO
		elif e.kind == "boss":
			var before_fold: Vector2 = e.p
			_advance_boss(e, dt, fire_dt, dir)
			if before_fold != e.p:
				continue # 折跃落地帧保持预告坐标和安全距离。
			desired_v = _boss_desired_velocity(e, dt, dir, dist)
		var confusion: Dictionary = e.get("ailments", {}).get("confuse", {})
		if not confusion.is_empty() and e.kind not in ["boss", "commander"]:
			var angle: float = e.ai_t * (5.0 + 8.0 * confusion.strength) + float(e.id % 17)
			desired_v = Vector2.from_angle(angle) * e.speed
		elif e.kind not in ["boss", "commander", "courier"]:
			if not obstacles.is_empty() and (rem_cnt <= 2 or wave_timer >= 30.0) and e.kind in ["scout", "bastion", "sniper", "warden"]:
				desired_v = _detour_velocity(e, desired_v, dt)
			if has_decoy:
				for pr in props:
					if String(pr.get("kind", "")) == "decoy_beacon" and float(pr.get("active_t", 0.0)) > 0.0 and Vector2(e.p).distance_squared_to(Vector2(pr.p)) <= 52900.0:
						desired_v = Vector2(e.p).direction_to(Vector2(pr.p)) * e.speed
						break
		e.p = push_out_of_obstacles(e.p + desired_v * dt * eff_slow_mult * knock_scale, float(e.radius))
		# 敌机冲撞危险炸药桶也会磨损其耐久（静默磨损避免 60Hz 擦碰触发高频哒哒音效）
		if has_tnt:
			for pi in range(props.size() - 1, -1, -1):
				var pr_b: Dictionary = props[pi]
				var t_lim: float = float(e.radius) + float(pr_b.radius)
				if String(pr_b.get("kind", "")) == "barrel_tnt" and float(pr_b.get("fuse_t", 0.0)) <= 0.0 and Vector2(e.p).distance_squared_to(Vector2(pr_b.p)) < t_lim * t_lim:
					damage_prop(pi, 20.0 * dt, Vector2(pr_b.p), false, true)
					break
		# 接触伤害（以胸口核心点精准判定）
		var c_lim: float = float(e.radius) + CORE_HIT_RADIUS + 4.0
		if invuln <= 0 and e.kind != "courier" and e.p.distance_squared_to(cpos_e) < c_lim * c_lim:
			hurt_player(16.0 * eff_enemy_dmg_mult())

func advance_enemy_shots(dt: float) -> void:
	var to_add := []
	var cpos := player_core_pos()
	var has_mirrors := not mirrors.is_empty()
	var has_obs := not obstacles.is_empty()
	var has_barrels := false
	for pr_chk in props:
		var pk := String(pr_chk.get("kind", ""))
		if pk == "barrel_tnt" or pk == "barrel_cryo":
			has_barrels = true
			break
	# 液氮桶和破甲脉冲可在命中回调内清弹。按帧初快照推进，只有下标移位时重新定位。
	var frame_shots := enemy_shots.duplicate()
	for index in range(frame_shots.size() - 1, -1, -1):
		var s: Dictionary = frame_shots[index]
		var i := index
		if i >= enemy_shots.size() or not is_same(enemy_shots[i], s):
			i = enemy_shots.find(s)
			if i < 0:
				continue
		if s.delay > 0.0:
			s.delay = maxf(0.0, float(s.delay) - dt)
			continue
		if float(s.get("stasis_t", 0.0)) > 0.0:
			s.stasis_t = maxf(0.0, float(s.stasis_t) - dt)
			if float(s.stasis_t) <= 0.0 and bool(s.get("stasis_redirect", false)):
				s.stasis_redirect = false
				var redir := Vector2(s.p).direction_to(pilot)
				if not redir.is_zero_approx():
					s.v = redir * maxf(215.0, Vector2(s.v).length())
			continue
		s.trail.append(s.p)
		if s.trail.size() > 7:
			s.trail.pop_front()
		if absf(float(s.turn_rate)) > 0.001:
			s.v = s.v.rotated(float(s.turn_rate) * dt)
		if float(s.accel) != 0.0:
			var spd: float = s.v.length()
			s.v = s.v.normalized() * clampf(spd + float(s.accel) * dt, 90.0, 480.0)
		if float(s.homing_t) > 0.0:
			s.homing_t = float(s.homing_t) - dt
			var want: Vector2 = (pilot - s.p).normalized()
			var cur_dir: Vector2 = s.v.normalized()
			var diff_a: float = cur_dir.angle_to(want)
			s.v = cur_dir.rotated(clampf(diff_a, -2.4 * dt, 2.4 * dt)) * s.v.length()
		var prev_p: Vector2 = s.p
		s.p += s.v * minf(dt, s.life) * _skill_dome_bullet_mult(s.p)
		if has_mirrors and int(s.get("mirror_bounces", 0)) < 2:
			for m in mirrors:
				var hit_m = Geometry2D.segment_intersects_segment(prev_p, s.p, Vector2(m.a), Vector2(m.b))
				if hit_m == null:
					continue
				var mn: Vector2 = m.n
				if s.v.dot(mn) > 0.0:
					mn = -mn
				s.v = s.v.bounce(mn)
				s.p = Vector2(hit_m) + mn * 2.0 + s.v.normalized() * 2.5
				s["mirror_bounces"] = int(s.get("mirror_bounces", 0)) + 1
				SandboxBudget.push_ripple(ripples, budget.effective_max_ripples(), {"p": hit_m, "life": 0.16, "max_life": 0.16, "radius": 20.0, "color": Display.CYAN}, false)
				_hit_sparks(hit_m, 3)
				play_sfx("split", 1.30, 80)
				break
		s.life = float(s.life) - dt
		var sr: float = float(s.r)
		var wall_pad: float = clampf(sr * 0.55, 1.0, 6.0) if sr >= 8.0 else 0.0
		var sp_now: Vector2 = s.p
		var hit_wall: bool = (sp_now.x < FIELD.position.x + wall_pad or sp_now.x > FIELD.end.x - wall_pad or sp_now.y < FIELD.position.y + wall_pad or sp_now.y > FIELD.end.y - wall_pad)
		if hit_wall and int(s.bounces) > 0:
			s.bounces = int(s.bounces) - 1
			if s.p.x <= FIELD.position.x + wall_pad:
				s.v.x = absf(float(s.v.x))
			elif s.p.x >= FIELD.end.x - wall_pad:
				s.v.x = -absf(float(s.v.x))
			if s.p.y <= FIELD.position.y + wall_pad:
				s.v.y = absf(float(s.v.y))
			elif s.p.y >= FIELD.end.y - wall_pad:
				s.v.y = -absf(float(s.v.y))
			var clamp_m := maxf(2.0, wall_pad + 0.5)
			s.p = Vector2(s.p).clamp(FIELD.position + Vector2(clamp_m, clamp_m), FIELD.end - Vector2(clamp_m, clamp_m))
			hit_wall = false
		if not hit_wall and has_obs:
			var ob_pad: float = sr * 0.45 if sr >= 8.0 else 0.0
			for oi in obstacles.size():
				var ob_r: Rect2 = obstacles[oi]
				if (ob_r.grow(ob_pad) if ob_pad > 0.0 else ob_r).has_point(s.p):
					_shot_obstacle_hit(oi, prev_p, s.p, s.get("col", s.get("color", Display.RED)))
					hit_wall = true
					break
		if hit_wall:
			if s.lava:
				_zone("lava_zone", s.p, 52.0, 3.5)
			elif float(s.split_t) > 0.0:
				# 方案 A：子母重弹未转满前撞墙/撞掩体直接撞碎消散，迸出清晰火星与碎裂小波纹，掩体稳稳挡弹不背刺
				_hit_sparks(s.p, 6)
				SandboxBudget.push_ripple(ripples, budget.effective_max_ripples(), {"p": s.p, "life": 0.18, "max_life": 0.18, "radius": 24.0, "color": Color("FF7A3A")}, true)
			enemy_shots.remove_at(i)
			continue
		if float(s.split_t) > 0.0:
			s.split_t = maxf(0.0, float(s.split_t) - dt)
			if float(s.split_t) <= 0.0:
				var bp: Vector2 = push_out_of_obstacles(Vector2(s.p).clamp(FIELD.position + Vector2(12.0, 12.0), FIELD.end - Vector2(12.0, 12.0)), 8.0)
				var n: int = maxi(4, int(s.split_n))
				for k in n:
					var d := Vector2.from_angle(TAU * k / n + float(elapsed))
					to_add.append({"p": bp, "v": d * 215.0, "dmg": 11.0, "col": Display.HOT, "r": 4.8, "opts": {"style": "petal", "life": 3.0}})
				SandboxBudget.push_ripple(ripples, budget.effective_max_ripples(), {"p": bp, "life": 0.24, "max_life": 0.24, "radius": 30.0, "color": Display.GOLD}, true)
				enemy_shots.remove_at(i)
				continue
		if float(s.life) <= 0:
			if s.lava:
				_zone("lava_zone", s.p, 52.0, 3.5)
			enemy_shots.remove_at(i)
			continue
		# 敌方弹幕同样能击中并引爆战场上的炸药桶与液氮桶！
		var hit_barrel := false
		if has_barrels:
			for pi in range(props.size() - 1, -1, -1):
				var pr_e: Dictionary = props[pi]
				var pkind_e := String(pr_e.get("kind", ""))
				var b_lim: float = sr + float(pr_e.radius)
				if (pkind_e == "barrel_tnt" or pkind_e == "barrel_cryo") and Vector2(s.p).distance_squared_to(Vector2(pr_e.p)) <= b_lim * b_lim:
					enemy_shots.remove_at(i)
					damage_prop(pi, maxf(10.0, float(s.dmg)), Vector2(s.p))
					hit_barrel = true
					break
		if hit_barrel:
			continue
		var p_lim: float = sr + CORE_HIT_RADIUS
		if Vector2(s.p).distance_squared_to(cpos) <= p_lim * p_lim:
			if s.lava:
				_zone("lava_zone", s.p, 52.0, 3.5)
			enemy_shots.remove_at(i)
			if invuln <= 0:
				hurt_player(float(s.dmg))
	for nb in to_add:
		spawn_enemy_bullet(nb.p, nb.v, nb.dmg, nb.col, nb.r, nb.opts)

func hurt_player(dmg: float) -> void:
	if dmg <= 0.0 or phase != "combat":
		return
	armor_regen_wait = effective_armor_regen_delay()
	armor_regening = false
	invuln = 0.55
	var absorbed := player_armor >= dmg
	var hit_color := Display.CYAN
	if absorbed:
		player_armor -= dmg
		play_sfx("shield_block", 1.0, 75)
		spawn_popup(pilot, "-%.0f 甲" % dmg, Display.CYAN, 12)
	elif player_armor > 0.0:
		# 只有跨过护甲的这一击享受溢出减半，恰好耗尽护甲时没有破甲保护。
		var bleed := (dmg - player_armor) * 0.5
		player_armor = 0.0
		player_hp = maxf(0.0, player_hp - bleed)
		armor_break_flash = ARMOR_BREAK_DURATION
		invuln = 0.65
		play_sfx("armor_break", 1.0, 120)
		spawn_popup(pilot, "护甲破碎!", Display.CYAN, 16)
		if tech_break_nova:
			# 科技树「破甲反击脉冲」：清 140px 敌弹并震飞近身敌机
			for si in range(enemy_shots.size() - 1, -1, -1):
				if Vector2(enemy_shots[si].p).distance_to(pilot) <= 140.0:
					enemy_shots.remove_at(si)
			for ei in enemies.size():
				var e_n: Dictionary = enemies[ei]
				if float(e_n.hp) > 0.0 and String(e_n.kind) not in ["boss", "prism_node"] and Vector2(e_n.p).distance_to(pilot) <= 140.0:
					var kd := pilot.direction_to(Vector2(e_n.p))
					apply_enemy_knockback(e_n, kd, 72.0, 0.26, Display.CYAN)
					if advancing_shots and not bool(e_n.get("titan", false)):
						_enemy_grid.insert_enemy(ei, e_n.p, float(e_n.radius))
			SandboxBudget.push_ripple(ripples, budget.effective_max_ripples(), {"p": pilot, "life": 0.36, "max_life": 0.36, "radius": 140.0, "color": Display.CYAN}, true)
			spawn_popup(pilot + Vector2(0, -18), "⚡ 破甲脉冲清弹!", Display.CYAN, 13)
	else:
		player_hp = maxf(0.0, player_hp - dmg)
		hurt_flash = 0.36
		hit_color = Display.RED
		play_sfx("hurt", 1.0, 90)
	add_shake(0.22 if absorbed else 0.36)
	if shake_enabled:
		hitstop_t = maxf(hitstop_t, 0.022 if absorbed else 0.036)
	if ripples.size() < budget.effective_max_ripples():
		ripples.append({"p": pilot, "life": 0.25, "max_life": 0.25, "radius": 36.0, "color": hit_color})
	# 教学护航须在战败判定前生效，避免单次致命伤跳过 tutorial.step()。
	if tutorial_mode:
		player_hp = maxf(player_hp, player_max_hp * 0.50)
	if player_hp <= 0.001:
		player_hp = 0.0
		stop_beam()
		if is_instance_valid(sfx):
			sfx.set_bgm("")
		build_debrief(false)
		phase = "defeat"
	elif skill_energy >= SKILL_COST_BASIC - SKILL_EPSILON and not tutorial_mode and not echo_tips_shown.has("skill"):
		echo_tips_shown["skill"] = true
		announce("🤖 ECHO：专属主动技已就绪！按 E 或右键可瞬开爆发/保命！", 2.5)

func apply_enemy_knockback(e: Dictionary, dir: Vector2, dist: float, duration := 0.24, col := Display.CYAN) -> void:
	if dist <= 0.5:
		return
	var d := dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
	var dur := maxf(0.08, duration)
	var origin: Vector2 = Vector2(e.p)
	var jolt := dist * 0.12
	var after_p: Vector2
	if phase == "intermission" and String(e.get("kind", "")) == "dummy":
		var r_d: float = float(e.radius)
		after_p = Vector2(
			clampf(origin.x + d.x * jolt, TEST_BAY.position.x + r_d + 8.0, TEST_BAY.end.x - r_d - 8.0),
			clampf(origin.y + d.y * jolt, TEST_BAY.position.y + 44.0, TEST_BAY.end.y - 24.0)
		)
		e["knock_off"] = Vector2(e.get("knock_off", Vector2.ZERO)) + (after_p - origin)
		e["knock_hold_t"] = 0.80
	else:
		after_p = push_out_of_obstacles(origin + d * jolt, float(e.radius))
	e.p = after_p
	var rem_dist := maxf(0.0, dist - jolt)
	e["knock_v"] = d * (rem_dist * 2.0 / dur)
	e["knock_t"] = dur
	e["knock_max_t"] = dur
	e["knock_col"] = col
	e["knock_trail"] = [origin]

func collect_drops(dt: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var loot: Dictionary = pickups[i]
		if loot.has("v") and float(loot.life) > 0.0:
			loot.p = (Vector2(loot.p) + Vector2(loot.v) * dt).clamp(FIELD.position + Vector2(18, 18), FIELD.end - Vector2(18, 18))
			loot.v = Vector2(loot.v) * maxf(0.0, 1.0 - dt * 5.5)
		loot.life -= dt
		if loot.life > 0:
			continue
		var spd := 720.0 if String(loot.type) == "coin" else 620.0
		loot.p = Vector2(loot.p).move_toward(pilot, dt * spd)
		if Vector2(loot.p).distance_to(pilot) < 22.0:
			if loot.type == "coin":
				var amt: int = int(loot.get("amount", 5))
				credits += amt
				spawn_popup(pilot + Vector2(0, -10), "+%dG" % amt, Display.GOLD, 12)
				play_sfx("coin", rng.randf_range(0.95, 1.18), 45)
			elif loot.type == "wildcard":
				grant_wildcard_or_gold(int(loot.get("amount", 1)), pilot, true)
			elif loot.type == "blueprint":
				var grant := grant_blueprint_or_gold(loot.spec, pilot)
				if not grant.converted:
					announce("✓ 获得实验制品「%s」 · 已加入弹道仓库" % grant.name)
					play_sfx("buy")
			elif loot.type == "part":
				var gres: Dictionary = grant_module_or_gold(String(loot.kind), pilot, true)
				if not bool(gres.converted):
					play_sfx("buy", 1.12, 60)
			pickups.remove_at(i)

func _process(_dt: float) -> void:
	queue_redraw()
	if is_instance_valid(panel_node) and panel_node.visible:
		panel_node.queue_redraw()
	if is_instance_valid(overlay_draw):
		overlay_draw.queue_redraw()

func label(p: Vector2, value: String, size: int, color: Color, w := -1.0) -> void:
	ArenaRender.label(self, p, value, size, color, w)

# 建筑图层始终在机关、弹道和角色之下，沿用战场的震屏变换。
func draw_scifi_map(shake_off := Vector2.ZERO) -> void:
	ArenaRender.draw_scifi_map(self, shake_off)

# 三大战区各自拥有独立的风格化地坪建筑平面（冰川切面台地 / 重工双通道厂坪 / 八角星穹圣坛）
func _draw_sector_deck(mid: Vector2) -> void:
	ArenaRender._draw_sector_deck(self, mid)

var _astrolabe_orbits: Array[PackedVector2Array] = []

func _draw_sector_motifs(mid: Vector2) -> void:
	ArenaRender._draw_sector_motifs(self, mid)

func _draw_terrain_landmarks(mid: Vector2) -> void:
	ArenaRender._draw_terrain_landmarks(self, mid)

# 三大巨型泰坦首领专属战区地坪仪轨（纯低对比战术导轨，绝不伪装为实心墙体）
func _draw_titan_stage_floor(mid: Vector2, bid: String) -> void:
	ArenaRender._draw_titan_stage_floor(self, mid, bid)

# 特殊关卡在两侧边台喷涂对应图形。避开主通道，不与实弹、预警线和拾取物争亮度。
func _draw_special_stage_floor(mid: Vector2) -> void:
	ArenaRender._draw_special_stage_floor(self, mid)

# 只缓存绘制几何。碰撞、寻路和弹道仍使用原来的独立 Rect2。
var _cover_layout: Array = []
var _cover_shapes: Array = []
var _cover_by_index: Array[Dictionary] = []
var _cover_face_marks := PackedVector2Array()
const COVER_FACE := 8.0

func _offset_outline(poly: PackedVector2Array, distance: float) -> PackedVector2Array:
	return ArenaRender._offset_outline(self, poly, distance)

func _rebuild_cover_meshes() -> void:
	ArenaRender._rebuild_cover_meshes(self)

func _draw_cover() -> void:
	ArenaRender._draw_cover(self)

func _draw_obstacle_hits() -> void:
	ArenaRender._draw_obstacle_hits(self)

func enemy_telegraph_end(origin: Vector2, dir: Vector2, max_dist: float) -> Vector2:
	return ArenaRender.enemy_telegraph_end(self, origin, dir, max_dist)

func _draw_enemy_telegraph(origin: Vector2, dir: Vector2, reach: float, boss: bool) -> void:
	ArenaRender._draw_enemy_telegraph(self, origin, dir, reach, boss)

# 巨型铺屏泰坦首领机体绘制（右侧 580px 战舰巨壁 / 顶部 1060px 炽天使翼阵 / 右侧 576px 时轮方碑巨型星盘）
func _draw_titan_colossus(e: Dictionary, flash: bool) -> void:
	ArenaRender._draw_titan_colossus(self, e, flash)

func draw_enemy_unit(e: Dictionary) -> void:
	ArenaRender.draw_enemy_unit(self, e)

func _draw_stats_button(box: Rect2) -> void:
	ArenaRender._draw_stats_button(self, box)

# 保留濒死时的 1 HP，下取整避免把不足 25 的生命显示成可支付血契。
func _display_hp() -> int:
	return maxi(1, floori(player_hp)) if player_hp > 0.0 else 0

func _draw_vital_bar(box: Rect2, value: float, maximum: float, threshold: float, color: Color, pulse := 0.0) -> void:
	ArenaRender._draw_vital_bar(self, box, value, maximum, threshold, color, pulse)

func _draw_pilot_ammo_bar() -> void:
	ArenaRender._draw_pilot_ammo_bar(self)

func skill_hud_rect() -> Rect2:
	return Rect2(36, FIELD.end.y - 58, 308, 48)

func _skill_hover_lines() -> Dictionary:
	return ArenaRender._skill_hover_lines(self)

func _draw_skill_hover_tooltip(sk_r: Rect2, sk_col: Color) -> void:
	ArenaRender._draw_skill_hover_tooltip(self, sk_r, sk_col)

func draw_combat_hud() -> void:
	ArenaRender.draw_combat_hud(self)

func draw_reward_overlay() -> void:
	ArenaRender.draw_reward_overlay(self)

func draw_intermission_left() -> void:
	ArenaRender.draw_intermission_left(self)

func draw_end_overlay() -> void:
	ArenaRender.draw_end_overlay(self)

func draw_guide_bar(c: CanvasItem) -> void:
	ArenaRender.draw_guide_bar(self, c)

func draw_stats_overlay(c: CanvasItem) -> void:
	ArenaRender.draw_stats_overlay(self, c)

func _draw_buff_page(c: CanvasItem, st: Dictionary) -> void:
	ArenaRender._draw_buff_page(self, c, st)

func _stats_line(c: CanvasItem, x: float, y: float, width: float, value: String, col: Color, size := 13) -> void:
	ArenaRender._stats_line(self, c, x, y, width, value, col, size)

func _draw_cutout_scrim(c: CanvasItem, hole: Rect2, col: Color) -> void:
	ArenaRender._draw_cutout_scrim(self, c, hole, col)

func _draw_spot_arrow(c: CanvasItem, from_p: Vector2, to_p: Vector2, col: Color) -> void:
	ArenaRender._draw_spot_arrow(self, c, from_p, to_p, col)

# 首次改装全局方案 + 局部高亮聚光引导（仅新手引导关首次改装触发，不阻挡鼠标点击）
func draw_tutorial_spotlight(c: CanvasItem) -> void:
	ArenaRender.draw_tutorial_spotlight(self, c)

func draw_settings_overlay(c: CanvasItem) -> void:
	ArenaRender.draw_settings_overlay(self, c)

func _player_shot_color(b: Dictionary) -> Color:
	return ArenaRender._player_shot_color(self, b)

func _draw_player_shots(bounds_rect: Rect2, allow_lod: bool) -> void:
	ArenaRender._draw_player_shots(self, bounds_rect, allow_lod)

func _draw_pylon_beams() -> void:
	ArenaRender._draw_pylon_beams(self)

func _draw_sparks() -> void:
	ArenaRender._draw_sparks(self)

func _draw_beam_emitter() -> void:
	ArenaRender._draw_beam_emitter(self)

func _draw() -> void:
	ArenaRender.draw(self)
