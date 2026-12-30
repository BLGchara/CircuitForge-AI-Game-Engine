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
const CAP := 84
const MAX_SPLIT_DEPTH := 2
const MAX_SPARKS := 64
const MAX_RIPPLES := 20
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
	if is_laser:
		play_sfx("laser_hit_full" if beam_ratio >= 0.98 else "laser_hit", lerpf(0.90, 1.20, beam_ratio), 160)
	else:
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
	_forced_special_id = forced_id
	start_wave(w)
	_forced_special_id = ""

func _pick_special_stage(w: int) -> Dictionary:
	if _forced_special_id != "" and SPECIAL_STAGES.has(_forced_special_id):
		return SPECIAL_STAGES[_forced_special_id].duplicate()
	if tutorial_mode or w < 2 or is_boss_wave(w) or is_midboss_wave(w):
		return {}
	var ids := SPECIAL_STAGES.keys()
	ids.erase(last_special_id)
	if w < 4:
		ids.erase("titan_phalanx")
	var chosen: String = ids[rng.randi_range(0, ids.size() - 1)]
	return SPECIAL_STAGES[chosen].duplicate()

func start_wave(w: int) -> void:
	wave = w
	_pity_settled = false
	_refill_armor()
	wave_part_drops = 0
	tutorial_test_fired = false
	phase = "combat"
	inside = false
	editing = false
	return_to_shop = false
	return_to_hub = false
	latch_fire_release()
	if is_instance_valid(panel_node):
		panel_node.visible = false
	theme = Roster.theme_for_wave(wave, is_boss_wave(wave))
	pilot = Vector2(148, FIELD.get_center().y)
	aim = Vector2.RIGHT
	invuln = 0.9
	dash_cd = 0.0
	dash_t = 0.0
	dash_ghosts.clear()
	skill_energy = minf(SKILL_ENERGY_MAX, SKILL_COST_BASIC + tech_start_skill_energy)
	skill_ready_flash = 0.0
	skill_ready_tier = 0
	last_skill_overcharged = false
	overdrive_t = 0.0
	vortex_rebound_cd = 0.0
	siphon_oc_cd = 0.0
	leech_mod_cd = 0.0
	pylons.clear()
	pylon_beams.clear()
	slash_trails.clear()
	skill_domes.clear()
	skill_vortexes.clear()
	_saved_bench_state = {}
	shake_trauma = 0.0
	hitstop_t = 0.0
	shots.clear()
	events.reset()
	dummy_effects.clear()
	enemy_shots.clear()
	_clear_boss_effects()
	if is_boss_wave(w):
		last_boss_id = boss_id_for_wave(w)
	pending_spawns.clear()
	spawn_portals.clear()
	wave_timer = 0.0
	sparks.clear()
	ripples.clear()
	bursts.clear()
	popups.clear()
	impact_slashes.clear()
	pickups.clear()
	proc_wait.clear()
	stop_beam()
	beam.reset()
	fade_paths.clear()
	fade_t = 0.0
	plan = board.compile_plan()
	plan.capacity = int(plan.capacity) + tech_bonus_capacity
	ammo = plan.capacity
	fuel_used = 0.0
	reload_left = 0.0
	cooldown = 0.0
	special_stage = _pick_special_stage(wave)
	if not special_stage.is_empty():
		last_special_id = String(special_stage.id)
	special_timer = 4.5
	surge_free_ammo_t = 0.0
	grid_lasers.clear()
	exit_gate.clear()
	build_obstacles(wave)
	if is_boss_wave(wave):
		if last_boss_id == "starfall_seraph":
			pilot = Vector2(FIELD.get_center().x, FIELD.end.y - 96.0)
			aim = Vector2.UP
		elif last_boss_id in ["hive_sovereign", "chrono_monolith"]:
			pilot = Vector2(FIELD.position.x + 150.0, FIELD.get_center().y)
			aim = Vector2.RIGHT
	spawn_tactical_props(wave)
	setup_sector_event(wave)
	spawn_wave_enemies(wave)
	if String(special_stage.get("id", "")) == "bounty_blitz":
		for ci in 2:
			if not pending_spawns.is_empty():
				pending_spawns.pop_back()
			elif not spawn_portals.is_empty():
				spawn_portals.pop_back()
			var cp := free_spawn_pos(FIELD.get_center().x + 60.0, FIELD.end.x - 80.0, 26.0)
			enemies.append(make_enemy("courier", cp))
	transition_t = 0.26
	var wave_head := ("无尽第 %d 回合" % wave) if endless_mode else ("第 %d / %d 回合" % [wave, campaign_max_waves()])
	if is_boss_wave(w):
		var archetype: Dictionary = Roster.BOSS_ARCHETYPES[last_boss_id]
		wave_head = "第 %d 回合 · %s" % [w, archetype.name]
	elif is_midboss_wave(w):
		wave_head = "第 %d 回合 · 指挥官遭遇战" % w
	elif not special_stage.is_empty():
		wave_head = "第 %d 回合 · ★ %s" % [w, String(special_stage.name)]
	if _is_milestone():
		announce("⚠ 深渊跃迁 · 第 %d 阶" % endless_tier(), 2.8)
	else:
		announce(wave_head, 2.0)
	warden_blocks = 0
	combo_count = 0
	combo_timer = 0.0
	if is_instance_valid(sfx):
		if is_boss_wave(wave):
			sfx.set_bgm(Sfx.boss_track_for(last_boss_id, wave, false), 0.50)
		elif is_midboss_wave(wave):
			sfx.set_bgm(Sfx.boss_track_for("commander", wave, true), 0.50)
		else:
			sfx.set_bgm(Sfx.combat_track_for_wave(wave, campaign_max_waves(), endless_mode), 1.05)

func spawn_mirrors(w: int) -> void:
	mirrors.clear()
	var cx: float = FIELD.get_center().x
	var cy: float = FIELD.get_center().y
	if String(special_stage.get("id", "")) == "mirror_labyrinth":
		var lab_cands := [
			{"c": Vector2(cx - 210.0, cy - 180.0), "ang": PI * 0.25},
			{"c": Vector2(cx - 210.0, cy + 180.0), "ang": -PI * 0.25},
			{"c": Vector2(cx + 20.0, cy - 220.0), "ang": -PI * 0.22},
			{"c": Vector2(cx + 20.0, cy + 220.0), "ang": PI * 0.22},
			{"c": Vector2(cx + 250.0, cy - 140.0), "ang": PI * 0.28},
			{"c": Vector2(cx + 250.0, cy + 140.0), "ang": -PI * 0.28}
		]
		for cd in lab_cands:
			var cp: Vector2 = cd.c
			var dm := Vector2.from_angle(float(cd.ang))
			mirrors.append({"a": cp - dm * 46.0, "b": cp + dm * 46.0, "n": dm.orthogonal().normalized()})
		return
	if terrain_id == 2 and not is_boss_wave(w):
		for side in [-1, 1]:
			var cp := Vector2(cx + side * 280, cy - side * 110)
			var dm := Vector2.from_angle(side * PI * 0.25)
			mirrors.append({"a":cp - dm * 46.0, "b":cp + dm * 46.0, "n":dm.orthogonal()})
	if w < 2:
		return
	var len_h := 44.0
	var candidates := [
		{"c": Vector2(cx - 50.0, cy - 205.0), "ang": PI * 0.25},
		{"c": Vector2(cx - 50.0, cy + 205.0), "ang": -PI * 0.25}
	]
	if is_boss_wave(w):
		if boss_id_for_wave(w) == "starfall_seraph":
			candidates = [
				{"c": Vector2(cx - 385.0, cy + 20.0), "ang": -PI * 0.22},
				{"c": Vector2(cx + 385.0, cy + 20.0), "ang": PI * 0.22}
			]
		else:
			candidates = [
				{"c": Vector2(cx - 80.0, cy - 220.0), "ang": PI * 0.22},
				{"c": Vector2(cx - 80.0, cy + 220.0), "ang": -PI * 0.22}
			]
	var max_m := 1 if w == 2 else 2
	for i in mini(max_m, candidates.size()):
		var c_p: Vector2 = candidates[i].c
		var dir_m := Vector2.from_angle(float(candidates[i].ang))
		var a_p := c_p - dir_m * len_h
		var b_p := c_p + dir_m * len_h
		var blocked := false
		for ob in obstacles:
			if _ray_rect_t(a_p, dir_m, ob.grow(14.0), len_h * 2.0) < len_h * 2.0:
				blocked = true
				break
		if not blocked:
			mirrors.append({"a": a_p, "b": b_p, "n": dir_m.orthogonal().normalized()})

func _make_prop(kind: String, pos: Vector2, idx_seed: int) -> Dictionary:
	var max_hp := 24.0 if kind == "barrel_tnt" else (22.0 if kind == "barrel_cryo" else (14.0 if kind == "energy_orb" else (30.0 if kind == "decoy_beacon" else (38.0 if kind == "crystal" else 34.0))))
	return {
		"id": -(wave * 100 + idx_seed + 1),
		"kind": kind,
		"p": pos,
		"hp": max_hp,
		"max_hp": max_hp,
		"radius": 19.0 if kind.begins_with("barrel_") else 18.0,
		"flash": 0.0,
		"fuse_t": 0.0,
		"active_t": 0.0
	}

func spawn_tactical_props(w: int) -> void:
	props.clear()
	var kinds: Array = []
	var sid := String(special_stage.get("id", ""))
	if sid == "powder_keg":
		kinds = ["barrel_tnt", "barrel_tnt", "barrel_tnt", "barrel_cryo", "barrel_tnt", "barrel_cryo", "barrel_tnt"]
	elif sid == "overclock_arena":
		kinds = ["energy_orb", "energy_orb", "energy_orb", "barrel_cryo"]
	elif sid == "titan_phalanx":
		kinds = ["barrel_tnt", "barrel_cryo", "barrel_tnt", "barrel_cryo", "barrel_tnt"]
	elif sid == "swarm_tide":
		kinds = ["barrel_tnt", "barrel_cryo", "capacitor"]
	elif w == 1:
		kinds = ["barrel_tnt", "barrel_tnt"]
	elif w == 2:
		kinds = ["barrel_tnt", "barrel_cryo", "capacitor"]
	else:
		kinds = ["barrel_tnt", "barrel_cryo", "decoy_beacon", "capacitor"]
	for i in kinds.size():
		var pos := free_spawn_pos(FIELD.position.x + 210.0, FIELD.end.x - 170.0, 42.0)
		for _retry in 3:
			var too_close := false
			for pr in props:
				if pos.distance_to(Vector2(pr.p)) < 96.0:
					too_close = true
					break
			if not too_close:
				break
			pos = free_spawn_pos(FIELD.position.x + 190.0, FIELD.end.x - 160.0, 38.0)
		props.append(_make_prop(String(kinds[i]), pos, i))

func setup_sector_event(w: int) -> void:
	in_overcharge_zone = false
	var kind := "overcharge" if (w % 2 == 1 or is_boss_wave(w)) else "bounty_beacon"
	var pos := free_spawn_pos(FIELD.position.x + 190.0, FIELD.end.x - 240.0, 86.0 if kind == "overcharge" else 56.0)
	if kind == "overcharge":
		var oc_dur := rng.randf_range(11.0, 16.0)
		var oc_cap := 6 if is_boss_wave(w) else 4
		sector_event = {"kind": "overcharge", "name": "过载充能圈", "p": pos, "radius": 82.0,
			"timer": oc_dur, "duration": oc_dur, "triggers_left": oc_cap, "max_triggers": oc_cap}
	else:
		var bc_cap := 4 if (is_midboss_wave(w) or is_boss_wave(w)) else 3
		var sr_lim := 28.0 if (is_midboss_wave(w) or is_boss_wave(w)) else (18.0 if w <= 4 else (20.0 if w <= 8 else 22.0))
		sector_event = {"kind": "bounty_beacon", "name": "信用信标×%d" % bc_cap, "p": pos, "radius": 52.0,
			"capture_req": 2.0, "capture_t": 0.0, "capturing": false, "reward": 10,
			"triggers_left": bc_cap, "max_triggers": bc_cap, "speedrun_limit": sr_lim}

const TERRAIN_NAMES := [
	"双翼掩体堡", "十字断墙街区", "斜向棱镜走廊", "双核环形岛", "残垣散柱阵",
	"太极旋臂阵", "俄罗斯方块·断层", "回字核心井", "琴键韵律阵", "星门菱阵"
]

# 坐标为相对场地中心的块中心。相接的矩形组成整面墙，独立掩体间留出通道。
func _cover(x: float, y: float, width: float, height: float) -> void:
	var size := Vector2(width, height)
	obstacles.append(Rect2(FIELD.get_center() + Vector2(x, y) - size * 0.5, size))

func build_obstacles(w: int) -> void:
	_detour_grid = null
	# setup_run 也经由 start_wave 重建场地，旧的掩体下标不再有效。
	_clear_obstacle_hits()
	obstacles.clear()
	terrain_name = ""
	# 专属场地不改写上一个普通地形，避免回到普通场地时重抽同款。
	if String(special_stage.get("id", "")) == "mirror_labyrinth":
		_cover(-86, 0, 48, 116)
		_cover(119, 0, 48, 116)
	elif is_boss_wave(w):
		var bid := boss_id_for_wave(w)
		match bid:
			"hive_sovereign":
				# 专属地形「登舰甲板掩体」：左中交错防爆隔舱，留出右侧整面母舰巨壁与护卫空战走廊
				_cover(-328, -138, 52, 114)
				_cover(-328, 138, 52, 114)
				_cover(-68, 0, 56, 132)
			"starfall_seraph":
				# 专属地形「星穹观星廊」：开阔纵版弹幕舞台 + 底部左右双矮庇护墩，顶部留给千像素炽天使巨翼
				_cover(-285, 158, 84, 38)
				_cover(285, 158, 84, 38)
			"chrono_monolith":
				# 专属地形「日晷回廊」：偏左环列四座日晷石柱，右侧整面盘踞巨型时轮方碑星盘
				_cover(-300, -142, 52, 90)
				_cover(-300, 142, 52, 90)
				_cover(-24, -142, 52, 90)
				_cover(-24, 142, 52, 90)
			_:
				for side in [-1, 1]:
					_cover(-292, side * 131, 56, 118)
					_cover(278, side * 131, 56, 118)
	else:
		var next := rng.randi_range(0, TERRAIN_NAMES.size() - (2 if terrain_id >= 0 else 1))
		if terrain_id >= 0 and next >= terrain_id:
			next += 1
		terrain_id = next
		terrain_name = TERRAIN_NAMES[terrain_id]
		_build_terrain()
	spawn_mirrors(w)

func _build_terrain() -> void:
	match terrain_id:
		0:
			for side in [-1, 1]:
				_cover(-186, side * 112, 48, 126)
				_cover(316, side * 149, 52, 92)
			_cover(91, 0, 72, 128)
		1:
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					_cover(sx * 234, sy * 183, 176, 42)
					_cover(sx * 301, sy * 116, 42, 92)
		2:
			for side in [-1, 1]:
				for i in 4:
					_cover(side * (320 - 160 * i), side * (200 - 62 * i), 68, 42)
		3:
			for side in [-1, 1]:
				_cover(210 * side, 0, 152, 112)
				for sy in [-1, 1]:
					_cover(210 * side, 77 * sy, 92, 42)
		4:
			_cover(-324, -158, 54, 76)
			_cover(-276, 96, 48, 94)
			_cover(-141, -35, 62, 84)
			_cover(-88, 177, 58, 50)
			_cover(34, -169, 66, 58)
			_cover(115, 54, 54, 86)
			_cover(255, -88, 50, 96)
			_cover(344, 149, 76, 62)
		5:
			for side in [-1, 1]:
				_cover(side * 104, side * 100, 248, 44)
				_cover(side * 250, side * 27, 44, 190)
				_cover(side * 311, -side * 90, 166, 44)
				_cover(-side * 42, side * 150, 44, 144)
		6:
			# Z、T、L 三组相邻方格按行列合并。
			_cover(-288, -158, 112, 56)
			_cover(-232, -102, 112, 56)
			_cover(-70, 94, 168, 56)
			_cover(-70, 150, 56, 56)
			_cover(234, -40, 56, 168)
			_cover(290, 16, 56, 56)
		7:
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					_cover(sx * 142, sy * 192, 140, 40)
					_cover(sx * 192, sy * 122, 40, 100)
		8:
			for i in 6:
				_cover(-340 + 136 * i, 78 if i % 2 else -78, 32, 268)
		9:
			for side in [-1, 1]:
				_cover(340 * side, 0, 56, 48)
				_cover(0, 210 * side, 56, 48)
				for sy in [-1, 1]:
					_cover(170 * side, 105 * sy, 56, 48)

func free_spawn_pos(min_x: float, max_x: float, radius: float) -> Vector2:
	var pad_y: float = maxf(52.0, radius + 26.0)
	var min_y: float = FIELD.position.y + pad_y
	var eff_max_x: float = max_x
	if is_boss_wave(wave):
		var t_bid := boss_id_for_wave(wave)
		if t_bid == "starfall_seraph":
			min_y = maxf(min_y, FIELD.position.y + 236.0 + radius)
		elif t_bid in ["hive_sovereign", "chrono_monolith"]:
			eff_max_x = minf(eff_max_x, FIELD.end.x - 196.0 - radius)
	eff_max_x = maxf(min_x + 40.0, eff_max_x)
	for _attempt in 40:
		var cand := Vector2(rng.randf_range(min_x, eff_max_x), rng.randf_range(min_y, FIELD.end.y - pad_y))
		var ok := cand.distance_to(pilot) > 220.0
		for ob in obstacles:
			if ob.grow(radius + 12.0).has_point(cand):
				ok = false
				break
		for e in enemies:
			if cand.distance_to(e.p) < radius + float(e.radius) + 28.0:
				ok = false
				break
		if ok:
			for pr in props:
				if cand.distance_to(Vector2(pr.p)) < radius + float(pr.radius) + 28.0:
					ok = false
					break
		if ok:
			return cand
	# 密集地形下随机采样可能耗尽，至少保证落点不在墙内。
	return push_out_of_obstacles(Vector2(max_x - 40.0, FIELD.get_center().y), radius)

func make_enemy(kind: String, pos: Vector2, elite_mod := "") -> Dictionary:
	var depth := mini(wave, campaign_max_waves())
	var endless_n := maxi(0, wave - depth)
	var difficulty_hp := lerpf(1.0, float(diff_data.enemy_hp_mult), diff_wave_ramp(wave))
	var hp_mult: float = difficulty_hp * (1.0 + (depth - 1) * 0.14) * pow(1.09, endless_n)
	var base_hp := 65.0
	var radius := 19.0
	var speed := 112.0
	var fire_cd := 1.4
	if kind == "bastion":
		base_hp = 135.0
		radius = 26.0
		speed = 58.0
		fire_cd = 1.9
	elif kind == "courier":
		base_hp = 90.0
		radius = 20.0
		speed = 158.0
		fire_cd = 99.0
		elite_mod = ""
	elif kind == "sniper":
		base_hp = 80.0
		radius = 21.0
		speed = 82.0
		fire_cd = 2.2
	elif kind == "warden":
		base_hp = 110.0
		radius = 24.0
		speed = 76.0
		fire_cd = 1.75
	elif kind == "commander":
		var cmd_tier := 1.0 + maxf(0.0, float(depth - 3) * 0.22)
		base_hp = 720.0 * difficulty_hp * cmd_tier * pow(1.10, endless_n)
		hp_mult = 1.0
		radius = 34.0
		speed = 112.0
		fire_cd = 1.50
		elite_mod = ""
	elif kind == "hive_guard":
		base_hp = 155.0 * difficulty_hp * (1.0 + maxf(0.0, float(depth - 4) * 0.14)) * pow(1.09, endless_n)
		hp_mult = 1.0
		radius = 20.0
		speed = 122.0
		fire_cd = 1.55
		elite_mod = ""
	elif kind == "chrono_anchor":
		base_hp = 190.0 * difficulty_hp * (1.0 + maxf(0.0, float(depth - 4) * 0.14)) * pow(1.09, endless_n)
		hp_mult = 1.0
		radius = 21.0
		speed = 0.0
		fire_cd = 99.0
		elite_mod = ""
	elif kind == "boss":
		var boss_tier := 1.0 + maxf(0.0, float(depth - 7) * 0.12)
		if wave < campaign_max_waves() and is_boss_wave(wave):
			boss_tier *= 0.72
		var b_id := boss_id_for_wave(wave)
		var b_meta: Dictionary = Roster.BOSS_ARCHETYPES[b_id]
		var titan_hp_mult := float(b_meta.get("hp_mult", 1.0))
		base_hp = 2175.0 * difficulty_hp * boss_tier * titan_hp_mult * pow(1.11, endless_n)
		hp_mult = 1.0
		radius = 60.0 if bool(b_meta.get("titan", false)) else 46.0
		speed = 74.0 if bool(b_meta.get("titan", false)) else 68.0
		fire_cd = 1.5
		elite_mod = ""
	if elite_mod != "":
		hp_mult *= 1.62
		if elite_mod == "swift":
			speed *= 1.35
			fire_cd *= 0.78
	var sid_e := String(special_stage.get("id", ""))
	if sid_e == "swarm_tide" and kind in ["scout", "sniper"]:
		hp_mult *= 0.44
		speed *= 1.12
	elif sid_e == "hyper_rush" and kind not in ["boss", "commander"]:
		speed *= 1.18
	var max_h := roundf(base_hp * hp_mult * pow(1.18, float(endless_tier())))
	var sh_max := roundf(max_h * 0.38) if elite_mod == "shielded" else 0.0
	if kind == "commander":
		sh_max = roundf(max_h * 0.15)
	var unit := {
		"id": rng.randi(),
		"kind": kind,
		"elite": elite_mod,
		"p": pos,
		"v": Vector2.ZERO,
		"hp": max_h,
		"max_hp": max_h,
		"shield_hp": sh_max,
		"shield_max": sh_max,
		"radius": radius + (3.0 if elite_mod != "" else 0.0),
		"speed": speed * eff_enemy_speed_mult(),
		"slow_t": 0.0, "slow_mult": 1.0,
		"stun_t": 0.0,
		"escape_t": 16.0 if kind == "courier" else 0.0,
		"flash": 0.0,
		"fire_cd": rng.randf_range(0.6, fire_cd),
		"ai_t": rng.randf_range(0.0, TAU),
		"telegraph": 0.0,
		"aim_dir": Vector2.LEFT,
		"pattern": 0,
		"phase2": false,
		"sweep_t": 0.0,
		"sweep_angle": PI,
		"sweep_dir": 1.0
	}
	if kind == "warden":
		unit.shield_angle = PI
	elif kind == "boss":
		var id := boss_id_for_wave(wave)
		var data: Dictionary = Roster.BOSS_ARCHETYPES[id]
		var layers := 3 if id == "abyss_forge" else 0
		unit.merge({"boss_id":id, "boss_name":data.name, "boss_codename":data.codename, "boss_accent":data.accent,
			"titan":bool(data.get("titan", false)),
			"phase_invuln":0.0, "vuln_t":0.0, "armor_layers":layers, "armor_layers_max":layers,
			"armor_cd":0.0, "fire_boost":1.0, "charge_t":0.0, "charge_dmg":0.0, "charge_cd":10.0,
			"tp_cd":7.5, "tp_telegraph":0.0, "tp_target":pos, "hazard_cd":3.0, "cryo_marks":0,
			"node_cd":0.0, "nodes_started":false,
			"hive_cd":1.6, "hive_broken_t":0.0,
			"chrono_phase":"hyper", "chrono_t":8.0, "chrono_anchors_cd":1.2,
			"last_pat":-1, "orbit_dir":1.0, "orbit_flip_cd":4.2,
			"rush_cd":5.8, "rush_warn":0.0, "rush_t":0.0, "rush_rec":0.0,
			"rush_dir":Vector2.LEFT, "rush_target":pos, "rush_wake_t":0.0,
			"anchor_idx":0, "anchor_cd":4.6,
			"blink_cd":4.5, "blink_warn":0.0, "blink_target":pos,
			"break_val":0.0, "break_max":100.0, "break_t":0.0, "break_dur":0.0,
			"break_immune_t":0.0, "break_dmg_taken":0.0, "break_count":0,
			"break_deep":false, "break_rebooted":false, "mech_streak":0,
			"seraph_over_cd":5.5, "seraph_over_t":0.0, "seraph_over_nodes":[], "seraph_over_pair":0})
		if layers > 0:
			unit.shield_max = roundf(max_h * 0.15)
			unit.shield_hp = unit.shield_max
	return unit

func queue_portal(kind: String, pos: Vector2, delay := 0.9, elite_mod := "") -> void:
	var col := Display.RED
	if kind == "bastion":
		col = Color("FF984F")
	elif kind == "sniper":
		col = Display.IRIS
	elif kind == "warden":
		col = Display.CYAN
	elif kind == "commander":
		col = Color("DA7BFF")
	elif kind == "boss":
		col = Color("C86BFF")
	if elite_mod != "":
		col = Display.GOLD
	spawn_portals.append({"kind": kind, "elite": elite_mod, "p": pos, "t": delay, "max_t": delay, "color": col})

# 保留原来的固定精英名额，在剩余位置补足每阶 8 个百分点的期望增量。
func _extra_elite_chance(w: int, count: int, guaranteed: int) -> float:
	if not endless_mode or endless_tier(w) == 0 or count <= guaranteed:
		return 0.0
	var base := float(guaranteed) / count
	return clampf((minf(0.72, base + 0.08 * endless_tier(w)) - base) / (1.0 - base), 0.0, 1.0)

func spawn_wave_enemies(w: int) -> void:
	enemies.clear()
	pending_spawns.clear()
	spawn_portals.clear()
	if is_boss_wave(w):
		var bid := boss_id_for_wave(w)
		var bpos := Vector2(FIELD.end.x - 210.0, FIELD.get_center().y)
		if bid == "starfall_seraph":
			bpos = Vector2(FIELD.get_center().x, FIELD.position.y + 126.0)
		elif bid in ["hive_sovereign", "chrono_monolith"]:
			bpos = Vector2(FIELD.end.x - 104.0, FIELD.get_center().y)
		queue_portal("boss", bpos, 1.0)
		return
	var extra := int(diff_data.extra_enemies)
	var abyss := int(diff_data.level) >= 5
	if w <= 2 and not abyss:
		extra = 0 if w == 1 and int(diff_data.level) <= 3 else mini(1, extra)
	if is_midboss_wave(w):
		queue_portal("commander", push_out_of_obstacles(Vector2(FIELD.end.x - 220, FIELD.get_center().y), 34.0), 0.95)
		var escorts := ["scout", "sniper", "bastion"] if w < 4 else ["scout", "warden", "sniper", "bastion"]
		var esc_n := mini(5, 2 + extra + int(abyss and w == 3))
		var escort_chance := _extra_elite_chance(w, esc_n, int(esc_n > 2))
		for i in esc_n:
			var ek: String = escorts[i % escorts.size()]
			var mod := "swift" if i >= 2 and i == esc_n - 1 else ""
			if mod == "" and escort_chance > 0.0 and rng.randf() < escort_chance:
				mod = "swift"
			if i < 2:
				queue_portal(ek, free_spawn_pos(FIELD.get_center().x + 20, FIELD.end.x - 90, 28.0), 0.75 + i * 0.22, mod)
			else:
				pending_spawns.append({"kind": ek, "elite": mod, "at": 4.2 + float(i - 2) * 3.4})
		return
	var sid := String(special_stage.get("id", ""))
	if sid == "swarm_tide":
		var base_n := 5 + mini(w, 6) + extra
		var swarm_total := clampi(roundi(float(base_n) * 2.5), 14, 24)
		var vg_s := mini(swarm_total, 6)
		var swarm_chance := _extra_elite_chance(w, swarm_total, 1)
		for i in swarm_total:
			var sk := "sniper" if (w >= 2 and i % 6 == 5) else "scout"
			var emod_s := "swift" if i == swarm_total - 1 or (swarm_chance > 0.0 and rng.randf() < swarm_chance) else ""
			if i < vg_s:
				var sp_p := free_spawn_pos(FIELD.get_center().x - 60, FIELD.end.x - 56, 22.0)
				queue_portal(sk, sp_p, 0.35 + float(i) * 0.10, emod_s)
			else:
				var batch_s := (i - vg_s) / 4
				pending_spawns.append({"kind": sk, "elite": emod_s, "at": 3.8 + float(batch_s) * 3.8 + float((i - vg_s) % 4) * 0.22})
		return
	if sid == "titan_phalanx":
		var ph_total := mini(11, 5 + mini(w, 4) + extra)
		var ph_pool := ["bastion", "warden", "bastion", "sniper", "warden"] if w >= 4 else ["bastion", "scout", "sniper"]
		var ph_chance := _extra_elite_chance(w, ph_total, 2)
		var vg_p := mini(ph_total, 4)
		for i in ph_total:
			var pk: String = ph_pool[i % ph_pool.size()]
			var emod_p := "shielded" if w >= 4 and (i >= ph_total - 2 or (ph_chance > 0.0 and rng.randf() < ph_chance)) else ""
			if i < vg_p:
				queue_portal(pk, free_spawn_pos(FIELD.get_center().x - 20, FIELD.end.x - 68, 28.0), 0.50 + float(i) * 0.16, emod_p)
			else:
				var batch_p := (i - vg_p) / 3
				pending_spawns.append({"kind": pk, "elite": emod_p, "at": 4.8 + float(batch_p) * 4.8 + float((i - vg_p) % 3) * 0.35})
		return
	var total := mini(14, 5 + mini(w, 6) + extra)
	var kinds := ["scout", "bastion"]
	var elite_mods := ["swift", "splitter"]
	if w >= 2:
		kinds.append("sniper")
	if w >= 4:
		kinds.append("warden")
		elite_mods.append("shielded")
	var list := []
	for i in total:
		if i == 0:
			list.append("scout")
		elif i == 1:
			list.append("bastion")
		elif i == 2 and w >= 2:
			list.append("sniper")
		elif i == 3 and w >= 4:
			list.append("warden")
		else:
			list.append(kinds[rng.randi() % kinds.size()])
	var elite_slots := clampi(roundi(float(total) * 0.65), 3, total - 1) if sid == "elite_frenzy" else clampi(w - 1, 0, 2)
	var elite_chance := _extra_elite_chance(w, total, elite_slots)
	var vanguard := mini(list.size(), 3 if w == 1 else 4)
	for i in list.size():
		var emod := ""
		if abyss and w == 1 and i == list.size() - 1:
			list[i] = "scout"
			emod = "swift"
		elif i >= list.size() - elite_slots or (elite_chance > 0.0 and rng.randf() < elite_chance):
			emod = elite_mods[rng.randi() % elite_mods.size()]
		if i < vanguard:
			var pos := free_spawn_pos(FIELD.get_center().x - 40, FIELD.end.x - 64, 28.0)
			queue_portal(list[i], pos, 0.45 + i * 0.16, emod)
		else:
			var batch := (i - vanguard) / 3
			pending_spawns.append({"kind": list[i], "elite": emod, "at": 4.6 + float(batch) * 5.0 + float((i - vanguard) % 3) * 0.35})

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
	var rmod: Dictionary = resonance_mods()
	var ray_n: int = plan.rays.size() * (2 if plan.tone == "dual" else 1)
	var crit_p: float = float(plan.get("crit_chance", 0.0))
	var crit_avg: float = 1.0 + crit_p * 0.75
	var heavy_add := 0.0
	var split_mult := 1.0
	for st_item in plan.steps:
		if st_item is String:
			if st_item == "重弹":
				heavy_add += 3.0 * float(plan.get("ray_scale", 1.0))
			elif st_item == "分裂":
				split_mult *= 1.20
			elif st_item == "分裂Ⅱ":
				split_mult *= 1.40
		elif st_item is Dictionary and String(st_item.get("op", "")) == "split":
			split_mult *= maxf(1.0, float(int(st_item.get("count", 3))) * float(st_item.get("ratio", 0.4)))
	split_mult = minf(split_mult, 2.2)
	var eff_rate: float = maxf(0.5, fire_rate_bonus)
	var base_dps: float
	var ref_dps: float
	if plan.laser:
		base_dps = (float(plan.dps) + heavy_add * 1.6) * float(ray_n) * split_mult * crit_avg * eff_rate * float(rmod.dmg)
		ref_dps = 24.0
	else:
		var shot_d: float = (float(plan.damage) + heavy_add) * float(ray_n) * split_mult * crit_avg
		base_dps = (shot_d / maxf(0.12, float(plan.interval) / eff_rate)) * float(rmod.dmg)
		ref_dps = 35.0
	var ap: int = int(plan.get("armor_pierce", 0))
	var ch: int = int(plan.get("chain_lightning", 0))
	var bl: int = int(plan.blast)
	var rc: int = int(plan.get("ricochet", 0))
	var trait_bonus: float = 1.0 + 0.08 * float(mini(3, bl)) + 0.09 * float(mini(3, ch)) + (0.08 if bool(plan.armed) else 0.0) + 0.06 * float(mini(3, ap))
	var ratio: float = (base_dps / maxf(1.0, ref_dps)) * trait_bonus
	var counts: Dictionary = plan.get("stack_counts", {})
	var turn := mini(3, int(plan.get("turn_level", 0)))
	var upgraded_turns := int(plan.get("turn_boosted", 0))
	var seek := mini(2, int(plan.get("seek", 0)))
	var slow := mini(2, int(plan.get("slow_level", 0)))
	var splits := mini(2, int(counts.get("分裂", 0)))
	var turn_mult := Circuit.turn_base_damage_mult(turn, upgraded_turns)
	if plan.laser:
		ratio /= turn_mult # 光束 DPS 已乘偏折，技能统一在封顶前计算一次。
	var dmg_scale := snappedf(minf(1.85, pow(maxf(1.0, ratio), 0.42) * turn_mult), 0.01)
	var base_iv := 0.35 if board.model == 1 else 0.43
	var rate_scale := snappedf(clampf(eff_rate * base_iv / maxf(0.16, float(plan.interval)), 1.0, 1.45), 0.01)
	var base_range := (240.0 if board.model == 1 else Circuit.SPEED) * Circuit.LIFETIME * (Circuit.BEAM_SCALE if plan.laser else 1.0)
	var extra := maxf(0.0, float(plan.reach) / base_range - 1.0)
	var range_scale := snappedf(minf(1.48, 1.0 + 0.24 * extra + 0.06 * int(board.gun.has("高速"))
		+ 0.04 * int(counts.get("加速", 0)) + 0.05 * int(counts.get("延时", 0))), 0.01)
	crit_p = minf(0.25, crit_p * 0.65)
	ap = mini(3, ap)
	# 技能弹丸与斩击只继承武器纯数值加成（伤倍/频率/射程/弹数/暴击率/穿甲破防），严禁触发爆炸/链雷/反弹/减速/元素等芯片特效！
	var traits: Array[String] = []
	if crit_p > 0.0:
		traits.append("暴击%d%%" % roundi(crit_p * 100.0))
	if ap > 0:
		traits.append("穿甲%d" % ap)
	var sources: Array[String] = []
	var reach_parts: Array[String] = []
	var damage_parts: Array[String] = []
	for part in ["高速", "加速", "延时"]:
		if board.gun.has(part) or counts.has(part):
			reach_parts.append(part)
	if range_scale > 1.0:
		sources.append("%s → 射程 +%d%%" % ["/".join(reach_parts) if reach_parts else "武器射程", roundi((range_scale - 1.0) * 100)])
	for part in ["重弹", "分裂", "命散", "扇射", "并排", "慢射", "速射", "暴击", "穿甲", "链雷", "爆炸", "偏折"]:
		if board.gun.has(part) or counts.has(part):
			damage_parts.append(part)
	for resonance in plan.get("resonances", []):
		damage_parts.append(resonance.name)
	if dmg_scale > 1.0:
		sources.append("%s → 伤害 ×%.2f" % ["/".join(damage_parts) if damage_parts else "武器火力", dmg_scale])
	if rate_scale > 1.0:
		sources.append("%s → 频率 ×%.2f" % ["速射" if board.gun.has("速射") else "射速强化", rate_scale])
	if splits > 0 and char_data.id != "prism":
		sources.append("分裂 → %s +%d" % ["追猎针" if char_data.id == "vanguard" else "火花", splits])
	if not traits.is_empty():
		sources.append("数值继承 → " + "/".join(traits))
	var summary := {}
	for oc in [false, true]:
		summary["overcharge" if oc else "basic"] = _skill_tier(oc, effective_damage_mult() * dmg_scale, range_scale, splits)
	return {
		"range_scale":range_scale, "sources":sources, "skill_summary":summary,
		"slow_level":0, "seek_level":0, "turn_level":0, "turn_boosted":0, "split_bonus":splits,
		"dmg_scale": snappedf(dmg_scale, 0.01),
		"rate_scale": snappedf(rate_scale, 0.01),
		"crit_chance": crit_p,
		"armor_pierce": ap,
		"chain_lightning": 0,
		"blast": 0,
		"ricochet": 0,
		"traits_label": ((" · ".join(traits)) + "（仅数值加成 · 不触发特效）") if not traits.is_empty() else "纯武器数值加成（不触发芯片特效）"
	}

# 两档实算值同时驱动施放和 I 面板，避免展示值与实际射程/规模分离。
func _skill_tier(oc: bool, scale: float, reach: float, splits: int) -> Dictionary:
	var data := {}
	match char_data.id:
		"vanguard":
			data.count = 8 + splits if oc else 5 + mini(1, splits)
			data.damage = (13.0 if oc else 10.0) * scale
			data.range_px = 420.0 * reach
			data.size_text = "%d 枚追猎针" % data.count
		"prism":
			data.count = 2 if oc else 1
			data.damage = (11.5 if oc else 8.5) * scale
			data.range_px = 360.0 * reach
			data.aura = (62.0 if oc else 46.0) * lerpf(1.0, reach, 0.72)
			data.size_text = "%d 束 · 光环 %dpx" % [data.count, roundi(data.aura)]
		"striker":
			data.count = (7 if oc else 4) + splits
			data.damage = (52.0 if oc else 34.0) * scale
			data.step = 28.0 * lerpf(1.0, reach, 0.85)
			data.range_px = (9 if oc else 7) * data.step
			data.spark_damage = (10.0 if oc else 8.0) * scale
			data.spark_range = 180.0 * reach
			data.size_text = "火花 %d×%.1f / %dpx" % [data.count, data.spark_damage, roundi(data.spark_range)]
	data.text = "%.1f 伤 · %dpx · %s" % [data.damage, roundi(data.range_px), data.size_text]
	return data

func _skill_shot(sp: Dictionary, distance: float, life: float) -> Dictionary:
	# 技能弹丸仅继承数值属性（射程/穿甲/暴击率），绝不继承爆炸/链雷/反弹/元素/减速/偏折/武器外观等模块特效！
	return {"damage_src":"skill", "pure_skill":true, "shard":true, "life":life, "distance":distance,
		"armor_pierce":sp.armor_pierce, "crit_chance":sp.crit_chance}

func active_skill_info() -> Dictionary:
	var cid: String = String(char_data.get("id", "vanguard"))
	var br: String = String(tech_skill_branch.get(cid, "a"))
	var info: Dictionary = TechTree.SKILL_BRANCHES.get(cid, {}).get(br, {})
	if info.is_empty():
		return {"branch": "a", "name": String(char_data.get("skill_name", "主动技")), "role": "主动技", "short": "", "desc": String(char_data.get("skill_desc", ""))}
	var out := info.duplicate()
	out["branch"] = br
	return out

func _skill_dome_bullet_mult(pt: Vector2) -> float:
	for dm in skill_domes:
		if Vector2(dm.p).distance_to(pt) <= float(dm.radius):
			return 0.55
	return 1.0

func advance_skill_effects(dt: float) -> void:
	var in_safe := phase in ["hub", "shop"]
	var in_bench := phase == "intermission"
	# 1. 星织 B 分支「寒光折跃穹顶」：减速敌机 -42% + 易伤 + 周期破盾脉冲
	for i in range(skill_domes.size() - 1, -1, -1):
		var dm: Dictionary = skill_domes[i]
		dm.life = float(dm.life) - dt
		if float(dm.life) <= 0.0:
			skill_domes.remove_at(i)
			continue
		var dp: Vector2 = dm.p
		var dr: float = float(dm.radius)
		var dm_oc: bool = bool(dm.overcharged)
		dm.pulse_cd = float(dm.pulse_cd) - dt
		var do_pulse := float(dm.pulse_cd) <= 0.0
		if do_pulse:
			dm.pulse_cd = 0.46 if dm_oc else 0.60
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": dp, "life": 0.28, "max_life": 0.28, "radius": dr, "color": Display.EF_YELLOW if dm_oc else Display.CYAN})
			play_sfx("laser_hit", 1.15 if dm_oc else 1.02, 110)
		var sp: Dictionary = dm.profile
		if in_safe:
			if do_pulse and dp.distance_to(ShopRoom.DUMMY_POS) <= dr + ShopRoom.DUMMY_RADIUS:
				record_shop_dummy_hit(float(dm.dmg), ShopRoom.DUMMY_POS, true)
			continue
		for ei in range(enemies.size() - 1, -1, -1):
			var e_t: Dictionary = enemies[ei]
			if float(e_t.hp) <= 0.0:
				continue
			if dp.distance_to(Vector2(e_t.p)) <= dr + float(e_t.radius):
				apply_slow(e_t, 0.35, 0.58)
				e_t["vuln_t"] = maxf(float(e_t.get("vuln_t", 0.0)), 0.75)
				if do_pulse:
					var sh_m := 1.65 if (float(e_t.get("shield_hp", 0.0)) > 0.0 or e_t.has("shield_angle")) else 1.0
					_damage_skill_target(ei, float(dm.dmg) * sh_m, dp, sp)
		if do_pulse and not in_bench:
			for pi in range(props.size() - 1, -1, -1):
				if dp.distance_to(Vector2(props[pi].p)) <= dr + float(props[pi].radius):
					damage_prop(pi, float(dm.dmg), props[pi].p, true)
	# 2. 绯刃 B 分支「绯月回旋斩」：原地清弹刃轮 + 多段环斩 + 击杀刷新冲刺与返还 1.5 格能量
	for i in range(skill_vortexes.size() - 1, -1, -1):
		var vx: Dictionary = skill_vortexes[i]
		vx.life = float(vx.life) - dt
		vx.angle = float(vx.angle) + dt * (11.5 if bool(vx.overcharged) else 9.5)
		var vr: float = float(vx.radius)
		if not enemy_shots.is_empty():
			for si in range(enemy_shots.size() - 1, -1, -1):
				if pilot.distance_to(Vector2(enemy_shots[si].p)) <= vr + float(enemy_shots[si].r):
					_hit_sparks(enemy_shots[si].p, 2)
					enemy_shots.remove_at(si)
		vx.tick_cd = float(vx.tick_cd) - dt
		if float(vx.tick_cd) <= 0.0:
			vx.tick_cd = 0.22
			var sp_v: Dictionary = vx.profile
			if in_safe:
				if pilot.distance_to(ShopRoom.DUMMY_POS) <= vr + ShopRoom.DUMMY_RADIUS:
					record_shop_dummy_hit(float(vx.dmg), ShopRoom.DUMMY_POS, false)
			else:
				var kills_before := kills
				for ei in range(enemies.size() - 1, -1, -1):
					var ep: Vector2 = enemies[ei].p
					if float(enemies[ei].hp) > 0.0 and pilot.distance_to(ep) <= vr + float(enemies[ei].radius):
						_damage_skill_target(ei, float(vx.dmg), pilot, sp_v, 0.55)
				if not bool(vx.refunded) and kills > kills_before:
					vx.refunded = true
					add_skill_energy(1.2, true)
					dash_cd = 0.0
					spawn_popup(pilot, "✦ 绯月连斩 +1.2格 · 冲刺刷新!", Display.GOLD, 13)
				for pi in range(props.size() - 1, -1, -1):
					if pilot.distance_to(Vector2(props[pi].p)) <= vr + float(props[pi].radius):
						damage_prop(pi, float(vx.dmg), props[pi].p)
		if float(vx.life) <= 0.0:
			skill_vortexes.remove_at(i)

func _notify_skill_ready(tier := 2) -> void:
	skill_ready_tier = tier
	skill_ready_flash = 1.8 if tier >= 2 else 1.2
	play_sfx("buy", 1.38 if tier >= 2 else 1.12, 80)
	var color: Color = Display.GOLD if tier >= 2 else char_data.accent
	if ripples.size() < budget.effective_max_ripples():
		var life := 0.44 if tier >= 2 else 0.32
		ripples.append({"p": pilot, "life": life, "max_life": life, "radius": 58.0 if tier >= 2 else 42.0, "color": color})
	var pop_txt: String = "★ 满能超载 [E] (2/2)!" if tier >= 2 else "⚡ 技能可用 [E] (1/2)"
	spawn_popup(pilot + Vector2(0, -34), pop_txt, color, 13 if tier >= 2 else 12)

func add_skill_energy(delta: float, allow_notify := true) -> void:
	if delta <= 0.0:
		return
	var prev: float = skill_energy
	skill_energy = minf(SKILL_ENERGY_MAX, skill_energy + delta)
	if not allow_notify or phase != "combat":
		return
	# 一次充能跨过两档时只提示满能。
	if prev < SKILL_COST_OVERCHARGE - SKILL_EPSILON and skill_energy >= SKILL_COST_OVERCHARGE - SKILL_EPSILON:
		_notify_skill_ready(2)
	elif prev < SKILL_COST_BASIC - SKILL_EPSILON and skill_energy >= SKILL_COST_BASIC - SKILL_EPSILON:
		_notify_skill_ready(1)

func trigger_skill() -> bool:
	var in_safe := phase in ["hub", "shop"]
	var in_bench := phase == "intermission" and not inside
	if not (phase == "combat" or in_safe or in_bench) or (phase == "combat" and not tutorial_allows_combat_action("skill")) or skill_energy < SKILL_COST_BASIC - SKILL_EPSILON:
		return false
	var is_overcharged: bool = skill_energy >= SKILL_COST_OVERCHARGE - SKILL_EPSILON
	var cost: float = SKILL_COST_OVERCHARGE if is_overcharged else SKILL_COST_BASIC
	skill_energy = maxf(0.0, skill_energy - cost)
	skill_ready_flash = 0.0
	skill_ready_tier = 0
	last_skill_overcharged = is_overcharged
	if phase == "combat":
		skills_used += 1
		if is_overcharged:
			skill_overcharge_count += 1

	var cid: String = String(char_data.get("id", "vanguard"))
	var mastery: float = float(tech_skill_mastery.get(cid, 1.0))
	var sp: Dictionary = weapon_skill_profile()
	var s_dmg: float = float(sp.dmg_scale) * mastery
	var tier: Dictionary = sp.skill_summary.overcharge if is_overcharged else sp.skill_summary.basic
	var dir := aim.normalized()
	if dir.is_zero_approx():
		dir = Vector2.RIGHT
	if cid == "vanguard":
		var is_b_van := String(tech_skill_branch.get("vanguard", "a")) == "b"
		if is_b_van:
			# 零式 · B「离子力场盾」（清弹反制态：湮灭范围内敌弹 + 震退敌机 + 瞬回护甲 + 纯技能离子震荡波）
			var pulse_r := 165.0 if is_overcharged else 125.0
			var cleared := 0
			for si in range(enemy_shots.size() - 1, -1, -1):
				if pilot.distance_to(Vector2(enemy_shots[si].p)) <= pulse_r + float(enemy_shots[si].r):
					_hit_sparks(enemy_shots[si].p, 2)
					enemy_shots.remove_at(si)
					cleared += 1
			var arm_gain := 16.0 if is_overcharged else 10.0
			player_armor = minf(player_max_armor, player_armor + arm_gain)
			var push_dmg: float = tier.damage * 1.85 * mastery
			if in_safe and pilot.distance_to(ShopRoom.DUMMY_POS) <= pulse_r + ShopRoom.DUMMY_RADIUS:
				record_shop_dummy_hit(push_dmg, ShopRoom.DUMMY_POS, false)
			for ei in range(enemies.size() - 1, -1, -1):
				var ep: Vector2 = enemies[ei].p
				if float(enemies[ei].hp) > 0.0 and pilot.distance_to(ep) <= pulse_r + float(enemies[ei].radius):
					if String(enemies[ei].kind) not in ["boss", "commander", "dummy", "chrono_anchor"]:
						var away := pilot.direction_to(ep)
						if away.is_zero_approx():
							away = Vector2.RIGHT
						enemies[ei].p = push_out_of_obstacles(ep + away * (92.0 if is_overcharged else 68.0), float(enemies[ei].radius))
					_damage_skill_target(ei, push_dmg, pilot, sp, 0.70)
			var wave_n := 14 if is_overcharged else 8
			var wave_spec := _skill_shot(sp, (200.0 if is_overcharged else 155.0) * sp.range_scale, 0.44 * sp.range_scale)
			for k in wave_n:
				var wd := Vector2.from_angle(dir.angle() + TAU * float(k) / float(wave_n))
				launch(pilot + wd * 18.0, wd * 430.0, wave_spec, tier.damage * 0.85 * mastery)
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": pilot, "life": 0.40, "max_life": 0.40, "radius": pulse_r, "color": Display.EF_YELLOW if is_overcharged else Display.CYAN})
				ripples.append({"p": pilot, "life": 0.28, "max_life": 0.28, "radius": pulse_r * 0.65, "color": Display.MINT})
			play_sfx(Sfx.skill_sfx_for_hero(cid), 1.04 if is_overcharged else 1.0, 60)
			spawn_popup(pilot + Vector2(0, -18), "+%d 护甲 · 清弹 %d" % [roundi(arm_gain), cleared], Display.CYAN, 12)
			announce("✦ 离子力场盾%s！清弹 %d · 护甲 +%d · 震退反击！" % [" [2/2]" if is_overcharged else " [1/2]", cleared, roundi(arm_gain)], 1.6)
		else:
			# 零式 · A「相位过载」（机动爆发态：瞬满弹匣 + 射速/移速飙升 + 纯能量追猎针）
			ammo = plan.capacity
			reload_left = 0.0
			fuel_used = 0.0
			overdrive_t = minf(4.0, 3.2 + (s_dmg - 1.0) * 0.90) if is_overcharged else minf(2.8, 2.2 + (s_dmg - 1.0) * 0.70)
			var needle_spec := _skill_shot(sp, tier.range_px, 0.90 * sp.range_scale)
			needle_spec.seek = 1
			var total_needles: int = int(tier.count)
			var fans := 2 if is_overcharged else 1
			for fan in fans:
				var per_fan := ceili(float(total_needles - fan) / fans)
				var side := float(fan * 2 - 1) if is_overcharged else 0.0
				var origin := pilot + dir.orthogonal() * side * 8.0
				for k in per_fan:
					var needle_dir := dir.rotated((k - (per_fan - 1) * 0.5) * 0.20 - side * 0.055)
					launch(origin + needle_dir * 20.0, needle_dir * (420.0 / 0.90), needle_spec, tier.damage * mastery)
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": pilot, "life": 0.35, "max_life": 0.35, "radius": 86.0 if is_overcharged else 58.0,
					"color": Display.GOLD if is_overcharged else Display.MINT})
			play_sfx(Sfx.skill_sfx_for_hero(cid), 1.04 if is_overcharged else 1.0, 60)
			if is_overcharged:
				announce("★ 超载·相位风暴 [2/2]！%.1fs 极限爆发 · %d 发追猎针 ×%.2f 伤！" % [overdrive_t, total_needles, s_dmg], 1.7)
			else:
				announce("✦ 相位过载 [1/2]！%.1fs 速射爆发 · 武器赋能 ×%.2f 伤" % [overdrive_t, s_dmg], 1.7)
	elif cid == "prism":
		var is_b_prism := String(tech_skill_branch.get("prism", "a")) == "b"
		var deploy_p := push_out_of_obstacles(pilot + dir * (132.0 if is_b_prism else 108.0), 22.0)
		if is_b_prism:
			# 星织 · B「寒光折跃穹顶」（广域控场态：大范围减速敌机 -42%、缓速敌弹 -45%、易伤 + 周期破盾脉冲）
			var d_life := minf(6.2, 5.6 + (s_dmg - 1.0) * 0.6) if is_overcharged else minf(4.8, 4.2 + (s_dmg - 1.0) * 0.5)
			var d_rad := 132.0 if is_overcharged else 98.0
			skill_domes.append({"p": deploy_p, "radius": d_rad, "life": d_life, "max_life": d_life,
				"pulse_cd": 0.10, "overcharged": is_overcharged, "profile": sp, "dmg": tier.damage * 0.95 * mastery})
			if skill_domes.size() > 1:
				skill_domes.pop_front()
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": deploy_p, "life": 0.36, "max_life": 0.36, "radius": d_rad, "color": Display.EF_YELLOW if is_overcharged else Display.CYAN})
			play_sfx(Sfx.skill_sfx_for_hero(cid), 1.04 if is_overcharged else 1.0, 60)
			announce("❄ 寒光折跃穹顶%s！敌机 −42%% / 敌弹 −45%% 减速 + 周期破盾脉冲！" % (" [2/2]" if is_overcharged else " [1/2]"), 1.7)
		else:
			# 星织 · A「全息折光塔」（炮台增幅态：自动锁射光束 + 友方增伤光环）
			var py_life := minf(6.0, 5.0 + (s_dmg - 1.0) * 1.15) if is_overcharged else minf(4.6, 3.8 + (s_dmg - 1.0) * 0.90)
			pylons.append({"p": deploy_p, "life": py_life, "max_life": py_life,
				"range":tier.range_px, "buff_radius":tier.aura, "profile":sp, "mastery": mastery,
				"fire_cd": 0.10 if is_overcharged else 0.15, "overcharged": is_overcharged, "frost_breaker": false})
			if pylons.size() > 1:
				pylons.pop_front()
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": deploy_p, "life": 0.32, "max_life": 0.32, "radius": 72.0 if is_overcharged else 52.0,
					"color": Display.GOLD if is_overcharged else Display.IRIS})
			play_sfx(Sfx.skill_sfx_for_hero(cid), 1.04 if is_overcharged else 1.0, 60)
			if is_overcharged:
				announce("★ 超载·双束折光圣塔 [2/2]！双目标锁射 · 武器赋能 ×%.2f 伤！" % s_dmg, 1.7)
			else:
				announce("✦ 全息折光塔 [1/2]！武器赋能 ×%.2f 伤 · ×%.2f 频！" % [s_dmg, float(sp.rate_scale)], 1.7)
	else:
		var is_b_striker := String(tech_skill_branch.get("striker", "a")) == "b"
		if is_b_striker:
			# 绯刃 · B「绯月回旋斩」（原地清弹旋风：安全不撞弹幕 + 劈碎近身敌弹 + 多段环斩 + 击杀刷新冲刺与返能）
			var v_life := 1.30 if is_overcharged else 0.90
			var v_rad := 162.0 if is_overcharged else 124.0
			invuln = maxf(invuln, 0.55 if is_overcharged else 0.38)
			skill_vortexes.append({"radius": v_rad, "life": v_life, "max_life": v_life,
				"tick_cd": 0.0, "overcharged": is_overcharged, "profile": sp,
				"dmg": tier.damage * 0.48 * mastery, "angle": dir.angle(), "refunded": false})
			if skill_vortexes.size() > 1:
				skill_vortexes.pop_front()
			advance_skill_effects(0.001)
			add_blast_shake(0.14)
			play_sfx(Sfx.skill_sfx_for_hero(cid), 1.05 if is_overcharged else 1.0, 60)
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": pilot, "life": 0.34, "max_life": 0.34, "radius": v_rad, "color": Display.EF_YELLOW if is_overcharged else Display.RED})
			announce("✦ 绯月回旋斩%s！原地清弹旋风 · 斩杀刷新冲刺并返能！" % (" [2/2]" if is_overcharged else " [1/2]"), 1.6)
		else:
			# 绯刃 · A「绯红闪刃」（高速无敌直线突进穿斩 + 落点纯技能火花环）
			var start_p := pilot
			var cur_p := pilot
			var steps := 9 if is_overcharged else 7
			for _step in steps:
				cur_p = push_out_of_obstacles(cur_p + dir * float(tier.step), 18.0)
				if _step % 2 == 0:
					dash_ghosts.append({"p": cur_p, "angle": dir.angle(), "life": 0.28, "max_life": 0.28})
			pilot = cur_p
			invuln = maxf(invuln, 0.44 if is_overcharged else 0.30)
			slash_trails.append({"a": start_p, "b": pilot, "life": 0.32, "max_life": 0.32, "overcharged": is_overcharged})
			var slash_dmg: float = tier.damage * mastery
			var corridor := 48.0 if is_overcharged else 38.0
			if in_safe:
				var cl_d := Geometry2D.get_closest_point_to_segment(ShopRoom.DUMMY_POS, start_p, pilot)
				if ShopRoom.DUMMY_POS.distance_to(cl_d) <= ShopRoom.DUMMY_RADIUS + corridor:
					record_shop_dummy_hit(slash_dmg, ShopRoom.DUMMY_POS, false)
			for ei in range(enemies.size() - 1, -1, -1):
				var ep: Vector2 = enemies[ei].p
				var closest := Geometry2D.get_closest_point_to_segment(ep, start_p, pilot)
				if ep.distance_to(closest) <= float(enemies[ei].radius) + corridor:
					_damage_skill_target(ei, slash_dmg, start_p, sp, 0.65)
			for pi in range(props.size() - 1, -1, -1):
				var prp: Vector2 = props[pi].p
				var clp := Geometry2D.get_closest_point_to_segment(prp, start_p, pilot)
				if prp.distance_to(clp) <= float(props[pi].radius) + corridor:
					damage_prop(pi, slash_dmg, clp)
			var spark_spec := _skill_shot(sp, tier.spark_range, 0.65 * sp.range_scale)
			var spark_count: int = tier.count
			var spark_dmg: float = tier.spark_damage * mastery
			for k in spark_count:
				var ang := dir.angle() + TAU * float(k) / float(spark_count)
				launch(pilot, Vector2.from_angle(ang) * (Circuit.SPEED * 1.45), spark_spec, spark_dmg)
			add_blast_shake(0.16)
			play_sfx(Sfx.skill_sfx_for_hero(cid), 1.05 if is_overcharged else 1.0, 60)
			if is_overcharged:
				if ripples.size() < budget.effective_max_ripples():
					ripples.append({"p": pilot, "life": 0.32, "max_life": 0.32, "radius": 86.0, "color": Display.GOLD})
				announce("★ 超载·绯红极意闪刃 [2/2]！高伤长距斩击 ×%.2f 伤！" % s_dmg, 1.5)
			else:
				announce("✦ 绯红闪刃 [1/2]！武器赋能 ×%.2f 伤！" % s_dmg, 1.5)
	return true

func settings_menu_btn(i: int) -> Rect2:
	if i == 1:
		return Rect2(468, 314, 166, 42)
	return Rect2(468, 260 + i * 54, 344, 42)

func settings_handbook_btn() -> Rect2:
	return Rect2(646, 314, 166, 42)

func settings_handbook_stage() -> Rect2:
	return Rect2(180, 122, 920, 464)

func settings_handbook_back_btn() -> Rect2:
	return Rect2(490, 598, 300, 38)

func settings_pref_back_btn() -> Rect2:
	return Rect2(490, 548, 300, 38)

func settings_btn(i: int) -> Rect2:
	if settings_page == 0:
		match i:
			0: return settings_menu_btn(0)
			8: return settings_menu_btn(2)
			9: return Rect2()
			10: return settings_menu_btn(3)
	# 二级偏好设置页（分类清晰：画面与性能 / 音频与手感 / 辅助提示）
	match i:
		0: return settings_pref_back_btn()
		1: return Rect2(392, 206, 242, 36)
		3: return Rect2(646, 206, 242, 36)
		4: return Rect2(392, 252, 496, 36)
		5: return Rect2(392, 330, 242, 36)
		6: return Rect2(392, 376, 242, 36)
		2: return Rect2(392, 454, 242, 36)
		7: return Rect2(646, 454, 242, 36)
		8: return settings_menu_btn(2)
		9: return settings_menu_btn(3)
		10: return settings_menu_btn(4)
	return settings_menu_btn(0)

func settings_bgm_btn() -> Rect2:
	return Rect2(646, 330, 242, 36)

func settings_blast_shake_btn() -> Rect2:
	return Rect2(646, 376, 242, 36)

func settings_bgm_vol_btn(is_plus: bool) -> Rect2:
	return Rect2(768 if is_plus else 392, 498, 120, 34)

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
	if stats_close_btn().has_point(mp) or (not tutorial_mode and not STATS_CARD.has_point(mp)):
		_show_stats(false)
		return
	if tutorial_mode and tutorial.stage == 3:
		return
	for i in 2:
		if stats_tab_btn(i).has_point(mp):
			stats_tab = i
			stats_buff_page = 0
			return
	if stats_tab == 1:
		for forward in [false, true]:
			if stats_buff_page_btn(forward).has_point(mp):
				stats_buff_page = clampi(stats_buff_page + (1 if forward else -1), 0, _buff_pages() - 1)
				return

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
	if get_viewport() != null:
		get_viewport().set_input_as_handled()

func _show_stats(open: bool) -> void:
	stats_open = open
	latch_fire_release()
	if open:
		stats_tab = 0
		stats_buff_page = 0
		if phase == "intermission" and is_instance_valid(panel_node):
			panel_node.cancel_drag()
		stop_beam()
		play_sfx("ui")
	if tutorial_mode and tutorial.stage == 3:
		if open:
			tutorial.inspected_stats = true
		else:
			tutorial.step(self, 0.0)

func _handle_escape() -> void:
	if tutorial_mode and tutorial.stage in [3, 4] and not stats_open and not nl_modal.is_open:
		return
	if tutorial_bench_locked():
		if is_instance_valid(panel_node) and panel_node.is_dragging():
			panel_node.cancel_drag()
			latch_fire_release()
		elif tutorial_spotlight_step() == 4 and board.can_fire():
			modify("play")
	elif is_instance_valid(nl_modal) and nl_modal.is_open:
		nl_modal.handle_escape()
	elif res_guide_open:
		res_guide_open = false
		latch_fire_release()
	elif stats_open:
		_show_stats(false)
	elif settings_open:
		pause_confirm = ""
		pause_confirm_t = 0.0
		if settings_page in [1, 2]:
			settings_page = 0
		else:
			settings_open = false
			latch_fire_release()
	elif phase == "intermission":
		if is_instance_valid(panel_node) and panel_node.is_dragging():
			panel_node.cancel_drag()
			latch_fire_release()
		elif inside:
			modify("back")
		elif return_to_hub or return_to_shop:
			if board.can_fire():
				modify("play")
			elif not overload_esc_warned:
				overload_esc_warned = true
				tip = "电力过载无法退出改装台：请拆下1枚芯片或按 Ctrl+Z 撤销（再按 Esc 打开设置）"
				play_sfx("deny", 1.0, 90)
			else:
				overload_esc_warned = false
				settings_page = 0
				settings_open = true
		else:
			settings_page = 0
			settings_open = true
	elif phase in ["combat", "hub", "shop", "reward", "victory", "defeat"]:
		stop_beam()
		settings_page = 0
		settings_open = true
	else:
		return
	_mark_input_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_handle_escape()
		return
	# 教学台先于通用快捷键和按钮分发，避免选槽、撤销或打开弹窗等副作用。
	if tutorial_bench_locked() and event is InputEventKey:
		if event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_SPACE, KEY_TAB] and tutorial_spotlight_step() == 4:
			modify("play")
		return
	if is_instance_valid(nl_modal) and nl_modal.is_open:
		return
	# 教学判定使用事件发生时的坐标，快速拖动时按下与松开仍能命中各自的目标。
	var mp: Vector2 = Vector2.ZERO
	if event is InputEventMouseButton or (phase == "intermission" and event is InputEventMouseMotion):
		mp = get_canvas_transform().affine_inverse() * event.position
	if res_guide_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
			res_guide_page = 0 if event.keycode in [KEY_LEFT, KEY_A] else 1
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
			res_guide_open = false
			latch_fire_release()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if PanelScript.RES_CODEX_TAB_1.has_point(mp) or (res_guide_page > 0 and PanelScript.RES_CODEX_PREV.has_point(mp)):
				res_guide_page = 0
				play_sfx("ui", 1.02, 40)
				return
			if PanelScript.RES_CODEX_TAB_2.has_point(mp) or (res_guide_page < 1 and PanelScript.RES_CODEX_NEXT.has_point(mp)):
				res_guide_page = 1
				play_sfx("ui", 1.08, 40)
				return
			if PanelScript.RES_CODEX_CLOSE.has_point(mp) or not PanelScript.RES_CODEX_CARD.has_point(mp):
				res_guide_open = false
				latch_fire_release()
		return
	if stats_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_I:
			_show_stats(false)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_stats_click(mp)
		return
	if tutorial_mode and phase == "combat" and tutorial.stage == 3:
		var key_open: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_I
		var card_open: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _stats_entry_at(mp)
		if key_open or card_open:
			_show_stats(true)
		return
	if tutorial_mode and phase == "combat" and tutorial.stage == 4:
		var near_bench := TutorialStage.BENCH_RECT.grow(24).has_point(pilot)
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_N or (near_bench and event.keycode == KEY_F)):
			open_shop_forge()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and (TutorialStage.FORGE_CTA.has_point(mp) or TutorialStage.BENCH_RECT.has_point(mp)):
			open_shop_forge()
		return
	if settings_open:
		if settings_page == 2 and event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_LEFT, KEY_A]:
				handbook_cat = posmod(handbook_cat - 1, Handbook.CATEGORIES.size())
				handbook_topic = 0
				play_sfx("ui")
				return
			elif event.keycode in [KEY_RIGHT, KEY_D]:
				handbook_cat = posmod(handbook_cat + 1, Handbook.CATEGORIES.size())
				handbook_topic = 0
				play_sfx("ui")
				return
			elif event.keycode in [KEY_UP, KEY_W]:
				var tcnt: int = Handbook.CATEGORIES[handbook_cat].topics.size()
				handbook_topic = posmod(handbook_topic - 1, tcnt)
				play_sfx("ui")
				return
			elif event.keycode in [KEY_DOWN, KEY_S]:
				var tcnt: int = Handbook.CATEGORIES[handbook_cat].topics.size()
				handbook_topic = posmod(handbook_topic + 1, tcnt)
				play_sfx("ui")
				return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if settings_page == 0:
				if settings_menu_btn(0).has_point(mp):
					settings_open = false
					pause_confirm = ""
					pause_confirm_t = 0.0
					latch_fire_release()
				elif settings_menu_btn(1).has_point(mp):
					settings_page = 1
					pause_confirm = ""
					pause_confirm_t = 0.0
					play_sfx("ui")
				elif settings_handbook_btn().has_point(mp):
					settings_page = 2
					pause_confirm = ""
					pause_confirm_t = 0.0
					play_sfx("ui")
				elif settings_menu_btn(2).has_point(mp):
					if pause_confirm != "restart":
						pause_confirm = "restart"
						pause_confirm_t = 2.8
						play_sfx("ui")
					else:
						pause_confirm = ""
						pause_confirm_t = 0.0
						settings_open = false
						if tutorial_mode:
							setup_tutorial()
						else:
							setup_run(Roster.CHARACTERS.find(char_data), int(diff_data.level))
				elif settings_menu_btn(3).has_point(mp):
					if pause_confirm != "title":
						pause_confirm = "title"
						pause_confirm_t = 2.8
						play_sfx("ui")
					else:
						pause_confirm = ""
						pause_confirm_t = 0.0
						settings_open = false
						return_to_title.emit()
				else:
					pause_confirm = ""
					pause_confirm_t = 0.0
			elif settings_page == 2:
				if settings_handbook_back_btn().has_point(mp):
					settings_page = 0
					play_sfx("ui")
				else:
					var hit := Handbook.hit_test(settings_handbook_stage(), handbook_cat, mp)
					if hit.kind == "cat":
						handbook_cat = int(hit.index)
						handbook_topic = 0
						play_sfx("ui")
					elif hit.kind == "topic":
						handbook_topic = int(hit.index)
						play_sfx("ui")
			else:
				if settings_pref_back_btn().has_point(mp):
					settings_page = 0
					play_sfx("ui")
				elif settings_btn(1).has_point(mp):
					fullscreen = not fullscreen
					Profile.apply_display_mode(fullscreen)
					_save_settings({"fullscreen": fullscreen})
				elif settings_btn(2).has_point(mp):
					show_aim_guide = not show_aim_guide
					_save_settings({"show_aim_guide": show_aim_guide})
				elif settings_btn(3).has_point(mp):
					budget.cycle_tier()
					high_fx = budget.high_fx_enabled()
					beam.max_paths = budget.effective_max_paths()
					_save_settings({"perf_tier": budget.tier_index})
				elif settings_btn(4).has_point(mp):
					_toggle_telemetry()
					play_sfx("ui")
				elif settings_btn(5).has_point(mp):
					Sfx.muted = not Sfx.muted
					_save_settings({"sfx_muted": Sfx.muted})
					if not Sfx.muted:
						play_sfx("ui")
				elif settings_bgm_btn().has_point(mp):
					_save_settings(Sfx.cycle_bgm())
					if is_instance_valid(sfx):
						sfx.sync_bgm()
					play_sfx("ui")
				elif settings_bgm_vol_btn(false).has_point(mp) or settings_bgm_vol_btn(true).has_point(mp):
					var step_v := 0.2 if settings_bgm_vol_btn(true).has_point(mp) else -0.2
					var next_v := clampf(roundf((Sfx.bgm_level + step_v) * 5.0) / 5.0, 0.2, 1.0)
					_save_settings({"bgm_volume": next_v, "bgm_muted": false})
					Sfx.apply_audio_prefs({"bgm_volume": next_v, "bgm_muted": false, "sfx_muted": Sfx.muted, "sfx_volume": Sfx.sfx_level, "bgm_track": Sfx.selected_bgm, "bgm_title_mode": Sfx.bgm_title_mode}, sfx)
					play_sfx("ui")
				elif settings_btn(6).has_point(mp):
					shake_enabled = not shake_enabled
					if not shake_enabled:
						shake_trauma = 0.0
						hitstop_t = 0.0
					_save_settings({"shake_enabled": shake_enabled})
					play_sfx("ui")
				elif settings_blast_shake_btn().has_point(mp):
					blast_shake_enabled = not blast_shake_enabled
					_save_settings({"blast_shake_enabled": blast_shake_enabled})
					play_sfx("ui")
				elif settings_btn(7).has_point(mp) and not tutorial_mode:
					guide_enabled = not guide_enabled
					_save_settings({"guide_enabled": guide_enabled})
					if guide_enabled:
						guide_done = {"combat": false, "intermission": false, "gun": false}
						combat_guide_t = 0.0
					play_sfx("ui")
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			_toggle_telemetry()
			return
		if event.keycode == KEY_I and phase in ["combat", "hub", "shop", "intermission"]:
			if not tutorial_allows_combat_action("stats"):
				return
			_show_stats(true)
			return
		if phase == "combat":
			match event.keycode:
				KEY_R, KEY_F:
					if event.keycode == KEY_F and not exit_gate.is_empty():
						try_interact_exit_gate()
					elif event.keycode == KEY_F and tutorial_mode and tutorial_allows_combat_action("open_bench") and TutorialStage.BENCH_RECT.grow(24.0).has_point(pilot):
						_open_tutorial_bench()
					elif tutorial_allows_combat_action("reload"):
						start_reload()
				KEY_E: trigger_skill()
				KEY_SPACE, KEY_SHIFT:
					var mv := Vector2(
						int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
						int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
					)
					trigger_dash(mv)
				KEY_Q, KEY_TAB:
					if not tutorial_mode:
						announce("战斗回合中禁止改装，清空本波敌人后可自由改装！", 1.5)
					elif tutorial_allows_combat_action("open_bench"):
						_open_tutorial_bench()
		elif phase in ["hub", "shop"]:
			match event.keycode:
				KEY_N: open_shop_forge()
				KEY_R: start_reload()
				KEY_F: interact_shop()
				KEY_E: trigger_skill()
				KEY_TAB, KEY_Q:
					if ShopRoom.is_near_workbench(pilot):
						return_to_shop = (phase == "shop")
						return_to_hub = (phase == "hub")
						enter_intermission()
					else:
						interact_ping_pos = ShopRoom.WORKBENCH_RECT.get_center()
						interact_ping_t = 1.1
						play_sfx("deny", 1.0, 90)
						announce("请先走到左侧「🔧 武器改装台」附近再进行改装！", 1.8)
				KEY_SPACE, KEY_SHIFT:
					var mv_s := Vector2(
						int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
						int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
					)
					if dash_cd <= 0.0 and dash_t <= 0.0:
						dash_dir = mv_s.normalized() if mv_s.length_squared() > 0.01 else aim.normalized()
						dash_t = 0.14
						dash_cd = 0.75
						play_sfx("dash")
		elif phase == "reward":
			match event.keycode:
				KEY_1: claim_reward(0)
				KEY_2: claim_reward(1)
				KEY_3: claim_reward(2)
		elif phase == "intermission":
			match event.keycode:
				KEY_Q: modify("back" if inside else "open")
				KEY_E:
					if not inside and not tutorial_bench_locked():
						trigger_skill()
				KEY_X, KEY_U:
					var act := "remove" if event.keycode == KEY_X else "upgrade"
					var hovered: String = panel_node.action_at(get_global_mouse_position())
					if hovered.begins_with("slot:"):
						var idx := int(hovered.get_slice(":", 1))
						if inside:
							selected_gun = idx
						elif idx > 0:
							selected = idx
					modify(act)
				KEY_R:
					var hov_r: String = panel_node.action_at(get_global_mouse_position()) if is_instance_valid(panel_node) else ""
					if inside or hov_r.begins_with("slot:"):
						if hov_r.begins_with("slot:") and not inside and hov_r != "slot:0":
							selected = int(hov_r.get_slice(":", 1))
						modify("rotate")
					else:
						start_reload()
				KEY_C: modify("core")
				KEY_G: modify("predict")
				KEY_H:
					res_guide_open = not res_guide_open
					latch_fire_release()
					play_sfx("ui")
				KEY_N:
					if not inside:
						open_shop_forge()
				KEY_Z:
					if Input.is_key_pressed(KEY_CTRL):
						undo_last_build()
				KEY_DELETE, KEY_BACKSPACE: modify("remove")
				KEY_SPACE, KEY_SHIFT:
					if not inside and not tutorial_bench_locked():
						var mv_b := Vector2(
							int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
							int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
						)
						if dash_cd <= 0.0 and dash_t <= 0.0:
							dash_dir = mv_b.normalized() if mv_b.length_squared() > 0.01 else aim.normalized()
							dash_t = 0.14
							dash_cd = 0.78
							play_sfx("dash")
				KEY_ENTER, KEY_TAB:
					if inside:
						modify("back")
					else:
						modify("play")
	if phase == "intermission" and is_instance_valid(panel_node):
		if event is InputEventMouseMotion:
			panel_node.update_drag(mp)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if panel_node.has_pointer():
				panel_node.end_pointer(mp)
				latch_fire_release()
				return
	if event is InputEventMouseButton and event.pressed:
		if tutorial_bench_locked():
			if event.button_index == MOUSE_BUTTON_LEFT:
				match tutorial_spotlight_step():
					1, 2:
						if is_instance_valid(panel_node) and panel_node.begin_pointer(mp):
							latch_fire_release()
					4:
						if next_wave_button().has_point(mp):
							modify("play")
			return
		if event.button_index == MOUSE_BUTTON_LEFT and _stats_entry_at(mp):
			if not tutorial_allows_combat_action("stats"):
				return
			_show_stats(true)
			return
		if phase == "combat" and event.button_index == MOUSE_BUTTON_LEFT and not exit_gate.is_empty():
			if mp.distance_to(Vector2(exit_gate.p)) <= 64.0:
				latch_fire_release()
				try_interact_exit_gate()
				return
		if phase == "combat" and event.button_index == MOUSE_BUTTON_LEFT and tutorial_mode and tutorial_allows_combat_action("open_bench") and TutorialStage.BENCH_RECT.has_point(mp):
			if TutorialStage.BENCH_RECT.grow(36.0).has_point(pilot):
				_open_tutorial_bench()
			return
		if phase in ["hub", "shop"] and event.button_index == MOUSE_BUTTON_LEFT:
			if try_room_click(mp):
				return
			return
		if phase in ["hub", "shop"] and event.button_index == MOUSE_BUTTON_RIGHT and FIELD.has_point(mp) and not ShopRoom.FOCUS_CARD_RECT.has_point(mp):
			trigger_skill()
			return
		if phase == "combat" and event.button_index == MOUSE_BUTTON_RIGHT and FIELD.has_point(mp):
			trigger_skill()
			return
		if guide_enabled and event.button_index == MOUSE_BUTTON_LEFT and guide_dismiss_btn().has_point(mp):
			if phase == "combat" and not guide_done.combat:
				guide_done.combat = true
				return
			elif phase == "intermission" and not inside and not guide_done.intermission:
				guide_done.intermission = true
				return
			elif phase == "intermission" and inside and not guide_done.gun:
				guide_done.gun = true
				return
		if phase == "reward" and event.button_index == MOUSE_BUTTON_LEFT:
			for i in reward_choices.size():
				if reward_card_rect(i).has_point(mp):
					claim_reward(i)
					return
		elif phase == "intermission":
			if event.button_index == MOUSE_BUTTON_RIGHT and not inside and TEST_BAY.has_point(mp) and not tutorial_bench_locked():
				trigger_skill()
				return
			if event.button_index == MOUSE_BUTTON_LEFT and not inside:
				if bench_target_count_rect().has_point(mp):
					bench_target_count = 3 if bench_target_count == 1 else (5 if bench_target_count == 3 else 1)
					_rebuild_bench_dummies()
					latch_fire_release()
					play_sfx("ui")
					return
				if bench_target_move_rect().has_point(mp):
					bench_targets_move = not bench_targets_move
					latch_fire_release()
					play_sfx("ui")
					return
				if res_guide_btn().has_point(mp):
					res_guide_open = true
					latch_fire_release()
					play_sfx("ui")
					return
				if undo_btn().has_point(mp):
					undo_last_build()
					return
				if is_instance_valid(nl_modal) and intermission_forge_btn().has_point(mp):
					open_shop_forge()
					return
				if next_wave_button().has_point(mp):
					modify("play")
					return
				for i in Circuit.PREDICT_GOALS.size():
					if predict_goal_btn(i).has_point(mp):
						predict_goal_idx = i
						apply_predict_goal(String(Circuit.PREDICT_GOALS[i].id))
						return
			if event.button_index == MOUSE_BUTTON_LEFT and panel_node.begin_pointer(mp):
				latch_fire_release()
				return
			var action: String = panel_node.action_at(mp)
			if action != "":
				if event.button_index == MOUSE_BUTTON_RIGHT:
					if action.begins_with("slot:") and not inside and action != "slot:0":
						selected = int(action.get_slice(":", 1))
						modify("rotate")
					elif action.begins_with("slot:") and inside:
						selected_gun = int(action.get_slice(":", 1))
						modify("remove")
				elif event.button_index == MOUSE_BUTTON_LEFT:
					if action.begins_with("part:") and not inside and Input.is_key_pressed(KEY_SHIFT):
						var next_empty: int = board.grid.find("", 1)
						if next_empty >= 1:
							selected = next_empty
					modify(action)
		elif phase == "victory" and event.button_index == MOUSE_BUTTON_LEFT:
			if end_button(0).has_point(mp):
				enter_endless_mode()
			elif end_button(1).has_point(mp):
				setup_run(Roster.CHARACTERS.find(char_data), int(diff_data.level))
			elif end_button(2).has_point(mp):
				return_to_title.emit()
		elif phase == "defeat" and event.button_index == MOUSE_BUTTON_LEFT:
			if end_button(0).has_point(mp):
				setup_run(Roster.CHARACTERS.find(char_data), int(diff_data.level))
			elif end_button(1).has_point(mp):
				return_to_title.emit()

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
			if bench_targets_move and e.has("base_p"):
				e.ai_t = float(e.ai_t) + dt * 1.9 * float(e.slow_mult)
				var bp: Vector2 = e.base_p
				e.p = Vector2(bp.x, clampf(bp.y + sin(float(e.ai_t)) * 46.0, TEST_BAY.position.y + 48.0, TEST_BAY.end.y - 26.0))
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
	if exit_gate.is_empty():
		return
	var gp: Vector2 = exit_gate.p
	var col: Color = exit_gate.color
	var near := is_near_exit_gate()
	var scale_in := clampf(float(exit_gate.spawn_t) / 0.35, 0.25, 1.0)
	var r_outer := float(exit_gate.radius) * scale_in
	var r_core := 21.0 * scale_in * (1.0 + 0.06 * sin(elapsed * 6.0))
	# 引力透镜外晕 + 交互感知圈
	Display.glow(self, gp, r_outer * 1.9, col)
	if near:
		draw_circle(gp, float(exit_gate.interact_r), Color(col, 0.06))
		draw_arc(gp, float(exit_gate.interact_r), 0.0, TAU, 48, Color(col, 0.52), 1.6, true)
	else:
		draw_arc(gp, float(exit_gate.interact_r), elapsed * 0.4, elapsed * 0.4 + TAU * 0.85, 36, Color(col, 0.18), 1.2, true)
	# 双层反向旋转吸积盘与吸入引力星尘
	draw_arc(gp, r_outer * 1.18, elapsed * 2.4, elapsed * 2.4 + PI * 1.45, 32, Color(col, 0.72), 2.8, true)
	draw_arc(gp, r_outer * 0.88, -elapsed * 3.4, -elapsed * 3.4 + PI * 1.35, 28, Color(Display.CYAN, 0.78), 2.2, true)
	for k in 8:
		var phase_p := fmod(elapsed * 1.3 + float(k) / 8.0, 1.0)
		var ang := elapsed * 2.8 + float(k) * TAU / 8.0 + phase_p * 2.4
		var dist := lerpf(r_outer * 1.55, r_core * 0.9, phase_p)
		var pt := gp + Vector2.from_angle(ang) * dist
		draw_circle(pt, lerpf(3.2, 1.2, phase_p), Color(col if k % 2 == 0 else Display.CYAN, (1.0 - phase_p) * 0.85))
	# 深邃黑洞视界核心与光子环
	draw_circle(gp, r_core + 4.5, Color(col, 0.32))
	draw_circle(gp, r_core, Color("03040A", 0.98))
	draw_arc(gp, r_core + 1.2, 0.0, TAU, 32, Color("F6F2FF", 0.92), 2.0, true)
	if interact_ping_t > 0.0 and interact_ping_pos.distance_to(gp) < 20.0:
		var pr := lerpf(r_outer, float(exit_gate.interact_r), 1.0 - clampf(interact_ping_t / 1.1, 0.0, 1.0))
		draw_arc(gp, pr, 0.0, TAU, 36, Color(Display.GOLD, clampf(interact_ping_t, 0.0, 1.0)), 2.4, true)
	# 仅走近时在下方浮现极简 [F] 交互提示，远处彻底零文字干扰；外圈配终末地刻度线
	var ir := float(exit_gate.interact_r)
	for ti in 8:
		var ang := float(ti) * (TAU / 8.0) + elapsed * 0.18
		var v := Vector2.from_angle(ang)
		draw_line(gp + v * (ir - 5.0), gp + v * (ir + 3.0), Color(Display.EF_YELLOW if near else col, 0.65 if near else 0.30), 1.4, true)
	if near:
		var sub_w := 94.0
		var sr := Rect2(gp.x - sub_w * 0.5, gp.y + r_outer + 12.0, sub_w, 22.0)
		Display.solid_cta(self, sr, false, Display.EF_YELLOW)
		label(Vector2(sr.position.x, sr.position.y + 15.0), "[F] 进入", 11, Display.INK_DARK, sr.size.x)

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
			ripples.append({"p": sp.p, "life": 0.28, "max_life": 0.28, "radius": 44.0, "color": sp.color})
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
	Fusion.init_traits(shot_d, spec)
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
	var ordered := angles.duplicate()
	ordered.sort_custom(func(a, c): return absf(a) < absf(c))
	var velocity: Vector2 = b.v
	var cur_depth: int = int(b.get("split_depth", 0))
	var want_extra: int = ordered.size() - 1
	var allowed: int = 0 if cur_depth >= MAX_SPLIT_DEPTH else mini(want_extra, maxi(0, budget.effective_max_shots() - shots.size()))
	var skipped: int = want_extra - allowed
	if skipped > 0:
		total_condensed += skipped
		b.damage *= float(ordered.size()) / float(1 + allowed) * Circuit.condense_bonus(b, b.stack_counts)
		b.effect = 0.22
	b.split_depth = cur_depth + 1
	b.v = velocity.rotated(ordered[0])
	for i in range(1, 1 + allowed):
		var child := b.duplicate()
		child.trail = []
		child.hit_wait = b.hit_wait.duplicate()
		child.seen = b.seen.duplicate()
		child.v = velocity.rotated(ordered[i])
		shots.append(child)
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
	var level: int = Circuit.shot_seek_level(b)
	var hit: Dictionary = _homing_target(b, Circuit.seek_range(level))
	Circuit.steer_shot(b, hit, level, 0.0, true)

func steer_toward_target(b: Dictionary, dt: float) -> void:
	var sk_lv: int = Circuit.shot_seek_level(b)
	if sk_lv <= 0:
		return
	var hit: Dictionary = _homing_target(b, Circuit.seek_range(sk_lv))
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
	var blast_r := 148.0
	var dmg_e: float = 115.0 * effective_damage_mult()
	if bursts.size() < MAX_BURSTS:
		bursts.append({"p": pp, "time": 0.28})
	if ripples.size() < budget.effective_max_ripples():
		ripples.append({"p": pp, "life": 0.40, "max_life": 0.40, "radius": blast_r, "color": Display.HOT})
	play_sfx("barrel_boom", rng.randf_range(0.92, 1.08), 80)
	add_blast_shake(0.24)
	spawn_popup(pp, "💥 炸药桶轰爆!", Display.HOT, 15)
	# 对敌高伤 + 强力击退（撞墙/撞掩体触发额外撞墙伤 + 0.7s 眩晕！）
	for ei in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[ei]
		if float(e.hp) <= 0.0:
			continue
		var dist := Vector2(e.p).distance_to(pp)
		if dist <= blast_r + float(e.radius):
			damage_enemy(ei, dmg_e, Vector2(e.p), "skill")
			if ei < enemies.size() and float(enemies[ei].hp) > 0.0 and String(enemies[ei].kind) not in ["boss", "prism_node"]:
				var kdir := pp.direction_to(Vector2(enemies[ei].p))
				if kdir.is_zero_approx():
					kdir = Vector2.RIGHT
				var cur_pos := Vector2(enemies[ei].p)
				var er: float = float(enemies[ei].radius)
				var slammed := false
				for _ks in 4:
					var step_raw := cur_pos + kdir * 18.5
					var step_clamped := push_out_of_obstacles(step_raw, er)
					cur_pos = step_clamped
					if step_raw.distance_to(step_clamped) > 4.0:
						slammed = true
						break
				enemies[ei].p = cur_pos
				if slammed:
					enemies[ei]["stun_t"] = maxf(float(enemies[ei].get("stun_t", 0.0)), 0.70)
					damage_enemy(ei, 22.0 * effective_damage_mult(), cur_pos, "skill")
					spawn_popup(cur_pos + Vector2(0, -16), "💫 撞墙 +22!", Display.GOLD, 12)
	# 双刃剑：若玩家未无敌且站在爆炸圈内也会受伤！
	if invuln <= 0.0 and player_core_pos().distance_to(pp) <= blast_r + CORE_HIT_RADIUS:
		hurt_player(24.0 * eff_enemy_dmg_mult())
		spawn_popup(pilot + Vector2(0, -18), "⚠ 炸药波及!", Display.RED, 13)
	# 连锁引爆邻近炸药桶 / 液氮桶
	for pi in range(props.size() - 1, -1, -1):
		var op: Dictionary = props[pi]
		if Vector2(op.p).distance_to(pp) <= blast_r + float(op.radius):
			var okind := String(op.get("kind", ""))
			if okind == "barrel_tnt":
				if float(op.get("fuse_t", 0.0)) <= 0.0:
					op.hp = 0.0
					op.fuse_t = 0.14
			elif okind == "barrel_cryo":
				var cp: Vector2 = op.p
				props.remove_at(pi)
				_detonate_barrel_cryo(cp)
	var sp_n: int = mini(16, maxi(0, budget.effective_max_sparks() - sparks.size()))
	for _s in sp_n:
		sparks.append({"p": pp, "v": Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(90, 290), "life": rng.randf_range(0.18, 0.36)})

func _detonate_barrel_cryo(pp: Vector2) -> void:
	var cryo_r := 156.0
	if ripples.size() < budget.effective_max_ripples():
		ripples.append({"p": pp, "life": 0.42, "max_life": 0.42, "radius": cryo_r, "color": Color("80F2FF")})
	play_sfx("frost_trail", 0.92, 60)
	spawn_popup(pp, "❄ 液氮冰爆 · 清弹减速!", Color("80F2FF"), 14)
	# 清除范围内所有敌方弹幕
	for si in range(enemy_shots.size() - 1, -1, -1):
		if Vector2(enemy_shots[si].p).distance_to(pp) <= cryo_r:
			enemy_shots.remove_at(si)
	# 重度减速 + 易伤范围内全部敌机
	for e in enemies:
		if float(e.hp) > 0.0 and Vector2(e.p).distance_to(pp) <= cryo_r + float(e.radius):
			apply_slow(e, 3.5, 0.40)
			e["vuln_t"] = maxf(float(e.get("vuln_t", 0.0)), 3.5)

func advance_props(dt: float) -> void:
	for pi in range(props.size() - 1, -1, -1):
		if pi >= props.size():
			continue
		var pr: Dictionary = props[pi]
		pr["flash"] = maxf(0.0, float(pr.get("flash", 0.0)) - dt)
		var kind := String(pr.get("kind", ""))
		if kind == "barrel_tnt" and float(pr.get("fuse_t", 0.0)) > 0.0:
			pr.fuse_t = float(pr.fuse_t) - dt
			if float(pr.fuse_t) <= 0.0:
				var pp: Vector2 = pr.p
				props.remove_at(pi)
				_detonate_barrel_tnt(pp)
		elif kind == "energy_orb":
			if Vector2(pr.p).distance_to(pilot) <= float(pr.radius) + 22.0:
				var op_p: Vector2 = pr.p
				props.remove_at(pi)
				_trigger_energy_orb(op_p)
		elif kind == "decoy_beacon" and float(pr.get("active_t", 0.0)) > 0.0:
			pr.active_t = float(pr.active_t) - dt
			# 电磁诱饵微幅偏折 180px 内敌弹
			for s in enemy_shots:
				var d: float = Vector2(s.p).distance_to(Vector2(pr.p))
				if d > 12.0 and d <= 180.0:
					var pull_dir := Vector2(s.p).direction_to(Vector2(pr.p))
					s.v = (Vector2(s.v) + pull_dir * (190.0 * dt)).normalized() * Vector2(s.v).length()
			if float(pr.active_t) <= 0.0:
				props.remove_at(pi)

func _advance_special_stage(dt: float) -> void:
	var sid := String(special_stage.get("id", ""))
	if sid == "":
		return
	if sid == "powder_keg":
		special_timer -= dt
		if special_timer <= 0.0:
			special_timer = 7.0
			if props.size() < 10:
				for k in 2:
					if props.size() >= 10:
						break
					var kind := "barrel_tnt" if k == 0 else "barrel_cryo"
					var pos := free_spawn_pos(FIELD.position.x + 200.0, FIELD.end.x - 160.0, 42.0)
					props.append(_make_prop(kind, pos, props.size() + 30))
					if ripples.size() < budget.effective_max_ripples():
						ripples.append({"p": pos, "life": 0.30, "max_life": 0.30, "radius": 38.0, "color": Display.HOT if k == 0 else Color("80F2FF")})
	elif sid == "overclock_arena":
		special_timer -= dt
		if special_timer <= 0.0:
			special_timer = 6.5
			var orb_n := 0
			for pr in props:
				if String(pr.get("kind", "")) == "energy_orb":
					orb_n += 1
			if orb_n < 4:
				var opos := free_spawn_pos(FIELD.position.x + 220.0, FIELD.end.x - 180.0, 38.0)
				props.append(_make_prop("energy_orb", opos, props.size() + 60))
				if ripples.size() < budget.effective_max_ripples():
					ripples.append({"p": opos, "life": 0.35, "max_life": 0.35, "radius": 44.0, "color": Display.MINT})
	elif sid == "laser_grid":
		special_timer -= dt
		if special_timer <= 0.0:
			special_timer = 5.5
			var horiz := (rng.randi() % 2 == 0)
			var pos_v := rng.randf_range(FIELD.position.y + 84.0, FIELD.end.y - 84.0) if horiz else rng.randf_range(FIELD.position.x + 140.0, FIELD.end.x - 140.0)
			grid_lasers.append({"horiz": horiz, "pos": pos_v, "half_w": 26.0, "warn_t": 1.4, "fire_t": 0.65, "hit_cd": 0.0})
		for gi in range(grid_lasers.size() - 1, -1, -1):
			var gl: Dictionary = grid_lasers[gi]
			if float(gl.warn_t) > 0.0:
				gl.warn_t = float(gl.warn_t) - dt
			else:
				gl.fire_t = float(gl.fire_t) - dt
				gl.hit_cd = maxf(0.0, float(gl.hit_cd) - dt)
				if float(gl.hit_cd) <= 0.0:
					gl.hit_cd = 0.24
					var cpos := player_core_pos()
					var p_hit: bool = (absf(cpos.y - float(gl.pos)) <= float(gl.half_w)) if bool(gl.horiz) else (absf(cpos.x - float(gl.pos)) <= float(gl.half_w))
					if p_hit and invuln <= 0.0:
						hurt_player(14.0 * eff_enemy_dmg_mult())
					for ei in range(enemies.size() - 1, -1, -1):
						if float(enemies[ei].hp) <= 0.0:
							continue
						var ep: Vector2 = enemies[ei].p
						var e_hit: bool = (absf(ep.y - float(gl.pos)) <= float(gl.half_w) + float(enemies[ei].radius)) if bool(gl.horiz) else (absf(ep.x - float(gl.pos)) <= float(gl.half_w) + float(enemies[ei].radius))
						if e_hit:
							damage_enemy(ei, 26.0, ep, "skill")
				if float(gl.fire_t) <= 0.0:
					grid_lasers.remove_at(gi)

func _trigger_energy_orb(pp: Vector2) -> void:
	surge_free_ammo_t = maxf(surge_free_ammo_t, 3.5)
	overdrive_t = maxf(overdrive_t, 3.5)
	ammo = plan.capacity
	fuel_used = 0.0
	reload_left = 0.0
	if ripples.size() < budget.effective_max_ripples():
		ripples.append({"p": pp, "life": 0.42, "max_life": 0.42, "radius": 110.0, "color": Display.MINT})
	spawn_impact_slash(pp, Display.GOLD, 32.0)
	play_sfx("fusion", 1.28, 60)
	spawn_popup(pp, "⚡ 超导狂潮 3.5s · 无限弹药!", Display.MINT, 14)

func damage_prop(index: int, amount: float, hit_pt: Vector2, is_laser := false, silent := false) -> void:
	if index < 0 or index >= props.size():
		return
	var pr: Dictionary = props[index]
	var pkind: String = String(pr.get("kind", ""))
	if pkind == "decoy_beacon":
		pr["flash"] = 0.10
		if float(pr.get("active_t", 0.0)) <= 0.0:
			pr["active_t"] = 4.5
			spawn_popup(Vector2(pr.p), "🧲 电磁诱饵启动!", Display.IRIS, 13)
			play_sfx("fusion", 1.24, 80)
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": pr.p, "life": 0.36, "max_life": 0.36, "radius": 120.0, "color": Display.IRIS})
		return
	if pkind == "barrel_tnt" and float(pr.get("fuse_t", 0.0)) > 0.0:
		return
	pr.hp = maxf(0.0, float(pr.hp) - amount)
	pr["flash"] = 0.08
	if float(pr.hp) > 0.001:
		if not silent:
			if is_laser:
				play_sfx("laser_hit_full" if beam_ratio >= 0.98 else "laser_hit", lerpf(0.95, 1.20, beam_ratio), 160)
			else:
				play_sfx("hit", 0.92, 95)
		return
	if pkind == "barrel_tnt":
		pr.fuse_t = 0.38
		spawn_popup(Vector2(pr.p), "⚠ 即将引爆!", Display.RED, 13)
		play_sfx("deny", 1.35, 60)
		return
	var pp: Vector2 = pr.p
	props.remove_at(index)
	if pkind == "barrel_cryo":
		_detonate_barrel_cryo(pp)
		return
	if pkind == "energy_orb":
		_trigger_energy_orb(pp)
		return
	if pkind == "crystal":
		var blast_r := 168.0
		var blast_dmg: float = 72.0 * effective_damage_mult()
		if bursts.size() < MAX_BURSTS:
			bursts.append({"p": pp, "time": 0.25})
		if ripples.size() < budget.effective_max_ripples():
			ripples.append({"p": pp, "life": 0.36, "max_life": 0.36, "radius": blast_r, "color": Display.GOLD})
		for ei in range(enemies.size() - 1, -1, -1):
			if float(enemies[ei].hp) > 0.0 and Vector2(enemies[ei].p).distance_to(pp) <= blast_r + float(enemies[ei].radius):
				damage_enemy(ei, blast_dmg, Vector2(enemies[ei].p), "skill")
		spawn_popup(pp, "⚡ 晶簇引爆!", Display.GOLD, 14)
		add_blast_shake(0.18)
		play_sfx("blast", 0.92, 60)
	else:
		dash_cd = 0.0
		add_skill_energy(1.0, phase == "combat")
		if ripples.size() < budget.effective_max_ripples():
			ripples.append({"p": pp, "life": 0.32, "max_life": 0.32, "radius": 88.0, "color": Display.CYAN})
		spawn_popup(pp, "✦ 技能 +1格 · 冲刺刷新", Display.CYAN, 13)
		play_sfx("fusion", 1.15, 60)
	var sp_n: int = mini(12, maxi(0, budget.effective_max_sparks() - sparks.size()))
	for _s in sp_n:
		sparks.append({"p": hit_pt, "v": Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(70, 220), "life": rng.randf_range(0.14, 0.30)})

func apply_slow(e: Dictionary, duration: float, mult: float) -> void:
	e["slow_t"] = maxf(float(e.get("slow_t", 0.0)), duration)
	e["slow_mult"] = minf(float(e.get("slow_mult", 1.0)), mult)

# 首领附属物与伤害事件。节点死亡立即失效，和普通敌人一起在命中遍历结束时回收。
func _clear_boss_effects() -> void:
	boss_hazards.clear()
	_lava_tick = 0.0
	_frozen_t = 0.0
	for i in range(mirrors.size() - 1, -1, -1):
		if mirrors[i].has("ttl"):
			mirrors.remove_at(i)

func _boss_dead(e: Dictionary) -> void:
	_clear_boss_effects()
	for node in enemies:
		if node.get("owner_id", -1) == e.id:
			node.hp = 0.0
	for shot in enemy_shots:
		if shot.get("lava", false):
			shot.lava = false
	# 无尽模式每击破 1 位终极首领，自动授予独立乘区「无尽超限跃升」与 +2W 供电，支撑冲刺 W30-W40 高层！
	if endless_mode and is_boss_wave(wave) and phase == "combat":
		endless_overclock_stacks += 1
		endless_overclock_mult *= 1.18
		bonus_watts += 2
		board.bonus_watts = bonus_watts
		record_buff("endless_overclock", "无尽超限跃升", "无尽里程碑", Display.EF_YELLOW, {"endless_oc_pct": 18.0, "watts": 2})
		spawn_popup(pilot + Vector2(0, -34), "⚡ 无尽超限 ×1.18 独立伤 · +2W!", Display.EF_YELLOW, 15)
		announce("⚡ 无尽首领击破！获得独立超限增伤 ×1.18 与 +2W 供电（累计 ×%.2f）" % endless_overclock_mult, 2.8)

func _prism_nodes(e: Dictionary) -> Array:
	var nodes := []
	for node in enemies:
		if node.kind == "prism_node" and node.hp > 0 and node.owner_id == e.id:
			nodes.append(node)
	return nodes

func _hive_guards(e: Dictionary) -> Array:
	var guards := []
	for g in enemies:
		if g.kind == "hive_guard" and float(g.hp) > 0.0 and int(g.get("owner_id", -1)) == int(e.id):
			guards.append(g)
	return guards

func _chrono_anchors(e: Dictionary) -> Array:
	var anchors := []
	for a in enemies:
		if a.kind == "chrono_anchor" and float(a.hp) > 0.0 and int(a.get("owner_id", -1)) == int(e.id):
			anchors.append(a)
	return anchors

func _titan_hull_rect(e: Dictionary) -> Rect2:
	if String(e.get("kind", "")) != "boss" or not bool(e.get("titan", false)):
		return Rect2()
	match String(e.get("boss_id", "")):
		"hive_sovereign":
			return Rect2(float(e.p.x) - 34.0, FIELD.position.y + 22.0, 120.0, FIELD.size.y - 44.0)
		"starfall_seraph":
			return Rect2(FIELD.position.x + 84.0, FIELD.position.y + 66.0, FIELD.size.x - 168.0, 92.0)
		"chrono_monolith":
			return Rect2(float(e.p.x) - 34.0, FIELD.position.y + 26.0, 120.0, FIELD.size.y - 52.0)
	return Rect2()

func _push_out_of_titan_hulls(p: Vector2, rad: float) -> Vector2:
	var res := p
	for e in enemies:
		if float(e.hp) <= 0.0 or not bool(e.get("titan", false)):
			continue
		var hr := _titan_hull_rect(e)
		if hr.size.x <= 0.0:
			continue
		var closest := Vector2(clampf(res.x, hr.position.x, hr.end.x), clampf(res.y, hr.position.y, hr.end.y))
		var diff := res - closest
		var d2 := diff.length_squared()
		if d2 < rad * rad:
			if d2 > 0.0001:
				res = closest + diff.normalized() * rad
			else:
				if String(e.get("boss_id", "")) == "starfall_seraph":
					res.y = hr.end.y + rad
				else:
					res.x = hr.position.x - rad
	return res.clamp(FIELD.position + Vector2.ONE * rad, FIELD.end - Vector2.ONE * rad)

func _hive_ports(e: Dictionary) -> Array[Vector2]:
	var mid_y := FIELD.get_center().y
	var px := float(e.p.x) - 36.0
	return [Vector2(px, mid_y - 204.0), Vector2(px, mid_y - 92.0), Vector2(px, mid_y + 92.0), Vector2(px, mid_y + 204.0)]

func _seraph_emitters(e: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for pair in [[-360.0, 18.0], [-245.0, 28.0], [-130.0, 34.0], [130.0, 34.0], [245.0, 28.0], [360.0, 18.0]]:
		var gx := clampf(float(e.p.x) + float(pair[0]), FIELD.position.x + 68.0, FIELD.end.x - 68.0)
		out.append(Vector2(gx, float(e.p.y) + float(pair[1])))
	return out

func _chrono_pylons(e: Dictionary) -> Array[Vector2]:
	var mid_y := FIELD.get_center().y
	var px := float(e.p.x) - 24.0
	return [Vector2(px, mid_y - 196.0), Vector2(px, mid_y + 196.0)]

func _add_titan_break(e: Dictionary, amount: float, pop_pt := Vector2.ZERO) -> void:
	if not bool(e.get("titan", false)) or float(e.hp) <= 0.0 or amount <= 0.0:
		return
	if float(e.get("break_t", 0.0)) > 0.0 or float(e.get("break_immune_t", 0.0)) > 0.0:
		return
	var bmax: float = maxf(1.0, float(e.get("break_max", 100.0)))
	e.break_val = minf(bmax, float(e.get("break_val", 0.0)) + amount)
	if float(e.break_val) >= bmax - 0.001:
		_trigger_titan_break(e)

func _trigger_titan_break(e: Dictionary) -> void:
	var is_deep := int(e.get("mech_streak", 0)) >= 2
	var dur := 6.0 if is_deep else 4.5
	e.break_t = dur
	e.break_dur = dur
	e.break_val = float(e.get("break_max", 100.0))
	e.break_dmg_taken = 0.0
	e.break_rebooted = false
	e.break_deep = is_deep
	e.break_count = int(e.get("break_count", 0)) + 1
	e.mech_streak = 0
	e.telegraph = 0.0
	e.seraph_over_t = 0.0
	e.seraph_over_nodes = []
	# 击破瞬间清除高危激光预警，并消散机师贴脸敌弹、缓速近身弹幕，创造安全冲锋爆发窗
	for hi in range(boss_hazards.size() - 1, -1, -1):
		if String(boss_hazards[hi].get("kind", "")) in ["prism_fan", "molten_cross"]:
			boss_hazards.remove_at(hi)
	for si in range(enemy_shots.size() - 1, -1, -1):
		var d_p := pilot.distance_to(Vector2(enemy_shots[si].p))
		if d_p <= 115.0:
			_hit_sparks(enemy_shots[si].p, 2)
			enemy_shots.remove_at(si)
		elif d_p <= 280.0:
			enemy_shots[si].v = Vector2(enemy_shots[si].v) * 0.45
	hitstop_t = maxf(hitstop_t, 0.075)
	add_blast_shake(0.28)
	_shock(e.p, 320.0, Display.EF_YELLOW)
	spawn_impact_slash(e.p, Display.EF_YELLOW, 88.0)
	var tag := "⚡ 深度击破 6.0s! +50%" if is_deep else "⚡ 过载击破 4.5s! +50%"
	spawn_popup(Vector2(minf(float(e.p.x), FIELD.end.x - 175.0), float(e.p.y) - 34.0), tag, Display.EF_YELLOW, 16)
	announce("✦ %s 进入%s（%.1f 秒停火 · 易伤 +50%%）！" % [String(e.boss_name), "「深度击破瘫痪」" if is_deep else "「过载击破瘫痪」", dur], 2.5)
	play_sfx("blast", 0.72, 90)
	play_sfx("fusion", 1.15, 90)

func _seraph_spawn_over_nodes(e: Dictionary) -> void:
	if float(e.get("break_t", 0.0)) > 0.0 or float(e.get("break_immune_t", 0.0)) > 0.0:
		return
	var pairs := [[0, 5], [1, 4], [2, 3]]
	var p_idx: int = int(e.get("seraph_over_pair", 0)) % pairs.size()
	e.seraph_over_pair = p_idx + 1
	var pair_a: Array = pairs[p_idx]
	var depth := mini(wave, campaign_max_waves())
	var endless_n := maxi(0, wave - depth)
	var diff_hp := lerpf(1.0, float(diff_data.enemy_hp_mult), diff_wave_ramp(wave))
	var node_hp := roundf(155.0 * diff_hp * (1.0 + maxf(0.0, float(depth - 4) * 0.14)) * pow(1.09, endless_n) * pow(1.18, float(endless_tier())))
	var nodes: Array = []
	var ems := _seraph_emitters(e)
	for raw_i in pair_a:
		var ni: int = int(raw_i)
		nodes.append({"idx": ni, "hp": node_hp, "max_hp": node_hp, "alive": true, "flash": 0.0})
		if ni >= 0 and ni < ems.size() and ripples.size() < budget.effective_max_ripples():
			ripples.append({"p": ems[ni], "life": 0.36, "max_life": 0.36, "radius": 44.0, "color": Display.EF_YELLOW})
	e.seraph_over_nodes = nodes
	e.seraph_over_t = 4.5
	play_sfx("ui", 1.28, 80)

func _hit_seraph_over_node(e: Dictionary, node: Dictionary, dmg: float, hit_pt: Vector2, src: String) -> void:
	if not bool(node.get("alive", false)) or dmg <= 0.0:
		return
	node.hp = maxf(0.0, float(node.hp) - dmg)
	node.flash = 0.08
	total_damage += dmg
	if src == "laser": laser_damage += dmg
	elif src == "skill": skill_damage += dmg
	else: proj_damage += dmg
	if dmg >= (4.0 if src == "laser" else 2.0):
		spawn_popup(hit_pt, "核−%.0f" % dmg, Display.EF_YELLOW, 12)
	if float(node.hp) <= 0.001:
		node.alive = false
		node.hp = 0.0
		_shock(hit_pt, 125.0, Display.EF_YELLOW)
		spawn_impact_slash(hit_pt, Display.EF_YELLOW, 38.0)
		play_sfx("blast", 1.15, 70)
		var alive_left := 0
		for nd in e.get("seraph_over_nodes", []):
			if bool(nd.get("alive", false)):
				alive_left += 1
		if alive_left == 0:
			e.mech_streak = int(e.get("mech_streak", 0)) + 1
			e.seraph_over_t = 0.0
			spawn_popup(hit_pt, "✦ 翼核双破 +30 失衡!", Display.EF_YELLOW, 14)
		else:
			spawn_popup(hit_pt, "✦ 翼核击爆 +30 失衡!", Display.GOLD, 13)
		_add_titan_break(e, 30.0, hit_pt)

func _spawn_hive_guards(e: Dictionary, want_add: int) -> void:
	var cur := _hive_guards(e).size()
	if cur > 0:
		e.mech_streak = 0
	var room := maxi(0, 4 - cur)
	var cnt := mini(want_add, room)
	if cnt <= 0:
		return
	var mid_y := FIELD.get_center().y
	for k in cnt:
		# 护卫直接从右侧母舰上下两座机库闸门弹射起飞！
		var side := -1.0 if ((cur + k) % 2 == 0) else 1.0
		var bay_p := Vector2(float(e.p.x) - 74.0, mid_y + side * (168.0 + float(k / 2) * 32.0))
		var pos := push_out_of_obstacles(bay_p, 22.0)
		var g := make_enemy("hive_guard", pos)
		g["owner_id"] = e.id
		enemies.append(g)
		if ripples.size() < budget.effective_max_ripples():
			ripples.append({"p": pos, "life": 0.34, "max_life": 0.34, "radius": 44.0, "color": Display.GOLD})
	announce("🐝 蜂巢母舰开启机库放出 %d 台蜂巢护卫！清光前母舰减伤 70%%！" % cnt, 2.2)
	play_sfx("skill_cast", 0.85, 120)

func _spawn_chrono_anchors(e: Dictionary) -> void:
	var cur := _chrono_anchors(e).size()
	if cur > 0:
		e.mech_streak = 0
	var need := maxi(0, 2 - cur)
	for k in need:
		var side := -1.0 if (cur + k) % 2 == 0 else 1.0
		var ap := push_out_of_obstacles(Vector2(float(e.p.x) - 210.0, FIELD.get_center().y + side * 158.0), 24.0)
		var anc := make_enemy("chrono_anchor", ap)
		anc["owner_id"] = e.id
		enemies.append(anc)
		if ripples.size() < budget.effective_max_ripples():
			ripples.append({"p": ap, "life": 0.36, "max_life": 0.36, "radius": 48.0, "color": Display.CYAN})

func _restore_nodes(e: Dictionary) -> void:
	var active := _prism_nodes(e)
	for i in range(active.size(), 2):
		var node := make_enemy("prism_node", e.p)
		node.owner_id = e.id
		node.orbit_angle = 0.0 if active.is_empty() else float(active[0].orbit_angle) + PI
		node.radius = 17.0
		node.hp = roundf(e.max_hp * 0.14)
		node.max_hp = node.hp
		node.p = push_out_of_obstacles(e.p + Vector2.from_angle(node.orbit_angle) * 98.0, node.radius)
		enemies.append(node)
		active.append(node)
	e.nodes_started = true
	e.node_cd = 0.0

func _shock(p: Vector2, radius: float, color: Color) -> void:
	if ripples.size() < budget.effective_max_ripples():
		ripples.append({"p":p, "life":0.38, "max_life":0.38, "radius":radius, "color":color})
	add_shake(0.18)

func _phase_shift(e: Dictionary) -> void:
	e.phase2 = true
	e.phase_invuln = 1.0
	e.shield_max = roundf(e.max_hp * (0.28 if endless_mode or diff_data.level >= 5 else 0.18))
	e.shield_hp = e.shield_max
	enemy_shots.clear()
	e.telegraph = 0.0
	e.fire_cd = 1.0
	_shock(e.p, 280.0, e.boss_accent)
	announce("主脑相位转场 · 1 秒无敌，过载盾启动！", 2.0)
	for i in 2:
		queue_portal("scout", free_spawn_pos(FIELD.get_center().x, FIELD.end.x - 90, 22.0), 0.9)

func _break_armor(e: Dictionary) -> void:
	e.armor_layers -= 1
	e.fire_boost = 1.0 + 0.12 * (e.armor_layers_max - e.armor_layers)
	e.armor_cd = 3.5 if e.armor_layers > 0 else 0.0
	_shock(e.p, 205.0, e.boss_accent)
	if pilot.distance_to(e.p) <= 205.0:
		pilot = push_out_of_obstacles(pilot + Vector2(e.p).direction_to(pilot) * 26.0, 18.0)

func _shield_pulse(center: Vector2, src: String) -> void:
	_shock(center, 68.0, Display.CYAN)
	spawn_popup(center, "✦裂盾震荡!", Display.GOLD, 14)
	for i in enemies.size():
		if enemies[i].hp > 0 and center.distance_to(enemies[i].p) <= 68.0:
			damage_enemy(i, 18.0, enemies[i].p, src)

func _cryo_hit(e: Dictionary, dealt: float) -> void:
	while e.cryo_marks < 2 and e.hp <= e.max_hp * (0.70 if e.cryo_marks == 0 else 0.35):
		e.cryo_marks += 1
		_shock(e.p, 310.0, e.boss_accent)
		for side in [-1, 1]:
			var p: Vector2 = pilot + Vector2.from_angle(e.ai_t + e.cryo_marks * 1.5) * (side * 92.0)
			_zone("cryo_zone", push_out_of_obstacles(p, 30.0), 84.0, 6.0)
	if e.charge_t > 0.0:
		e.charge_dmg += dealt
		if e.charge_dmg >= e.max_hp * 0.08:
			e.charge_t = 0.0
			e.vuln_t = 3.2
			spawn_popup(e.p, "✦ 冰冠打断 · 易伤 +25%!", Display.GOLD, 14)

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
		if src == "laser":
			play_sfx("laser_hit_full" if beam_ratio >= 0.98 else "laser_hit", lerpf(0.90, 1.20, beam_ratio), 160)
		else:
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
			if src == "laser":
				play_sfx("laser_hit", lerpf(1.00, 1.18, beam_ratio), 160)
			else:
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
		if src == "laser":
			play_sfx("laser_hit_full" if beam_ratio >= 0.98 else "laser_hit", lerpf(0.90, 1.20, beam_ratio), 160)
		else:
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
		damage_src := "proj") -> void:
	if j < 0 or j >= enemies.size():
		return
	if blast > 0 or chain_n > 0:
		_apply_splash_and_chain(j, damage, blast, chain_n, damage_src, stack_counts)
	if armed or armed_lv > 0:
		Circuit.launch_shards(launch, enemies[j].p, enemies[j].id, direction, damage, from_laser,
			maxi(1, armed_lv), inherit_seek, inherit_chain)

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
		armed_lv := 0, inherit_seek := 0, inherit_chain := 0) -> void:
	var center := ShopRoom.DUMMY_POS
	if blast > 0:
		if bursts.size() < MAX_BURSTS:
			bursts.append({"p": center, "time": 0.25})
		play_sfx("blast", 1.05, 80)
		if resonance_mods().scorch_earth and (dummy_effects.get("ailments", {}).has("burn") or int(plan.get("burn_level", 0)) > 0):
			events.scorch(center)
		record_shop_dummy_hit(damage * 0.14 * blast, center)
	if armed or armed_lv > 0:
		Circuit.launch_shards(launch, center, -999, direction, damage, from_laser, maxi(1, armed_lv), inherit_seek, inherit_chain)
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
	for i in range(shots.size() - 1, -1, -1):
		var b: Dictionary = shots[i]
		b.trail.append(b.p)
		if b.trail.size() > (18 if b.tone != "" else 8):
			b.trail.pop_front()
		var cur_f := active_field()
		if b.get("burn_zone", false):
			for _tick in Circuit.advance_burn_zone(b, dt):
				var zc: Vector2 = b.center
				var zr: float = float(b.radius)
				var tick_d: float = float(b.damage) * (burn_zone_live_mult() / maxf(0.01, float(b.burn_live_mult)) if b.has("burn_live_mult") else 1.0)
				if phase in ["hub", "shop"]:
					if ShopRoom.DUMMY_POS.distance_to(zc) <= zr + ShopRoom.DUMMY_RADIUS:
						record_shop_dummy_hit(tick_d, ShopRoom.DUMMY_POS)
				else:
					for pi in range(props.size() - 1, -1, -1):
						if Vector2(props[pi].p).distance_to(zc) <= zr + float(props[pi].radius):
							damage_prop(pi, tick_d, Vector2(props[pi].p), false, true)
					for j in enemies.size():
						var e: Dictionary = enemies[j]
						if e.hp > 0 and Vector2(e.p).distance_to(zc) <= zr + float(e.radius):
							damage_enemy(j, tick_d, e.p, "proj")
				if sparks.size() < budget.effective_max_sparks():
					var sa_f := rng.randf() * TAU
					sparks.append({"p": zc + Vector2.from_angle(sa_f) * rng.randf_range(0.0, zr * 0.8), "v": Vector2(rng.randf_range(-18, 18), rng.randf_range(-95, -45)), "life": 0.24})
			if b.life <= 0.000001:
				shots.remove_at(i)
			continue
		if b.has("center"):
			b.phase += b.omega * minf(b.life, dt)
			b.p = b.center + Vector2.from_angle(b.phase) * b.radius
			b.life -= dt
			if cur_f.has_point(b.p):
				if phase in ["hub", "shop"] and "dummy" not in b.seen and b.p.distance_to(ShopRoom.DUMMY_POS) <= ShopRoom.DUMMY_RADIUS + 6.0:
					b.seen.append("dummy")
					record_shop_dummy_hit(b.damage, b.p)
				for j in enemies.size():
					var e: Dictionary = enemies[j]
					if e.hp > 0 and e.id not in b.seen and b.p.distance_to(e.p) <= float(e.radius) + 6.0:
						b.seen.append(e.id)
						damage_enemy(j, b.damage, b.p)
			if b.life <= 0.000001:
				shots.remove_at(i)
			continue
		steer_toward_target(b, dt)
		if b.turn_level > 0:
			for target in enemies:
				if target.hp > 0 and target.has("shield_angle") and target.kind != "dummy" and Circuit.steer_flank(b, target.id, target.p, target.shield_angle, target.radius):
					break
		var prev_p: Vector2 = b.p
		var speed: float = b.v.length()
		var step := minf(dt, minf(b.life, b.remaining / maxf(1.0, speed)))
		Circuit.move_shot(b, step)
		b.flight_time += step
		b.life -= step
		b.remaining -= speed * step
		b.effect = maxf(0.0, b.effect - dt)
		# 45° 光学反射镜柱反射玩家实弹（+15% 聚焦增伤，最多反射 2 次）
		if not (phase in ["hub", "shop"]) and not mirrors.is_empty() and int(b.get("mirror_bounces", 0)) < 2:
			for m in mirrors:
				var hit_m = Geometry2D.segment_intersects_segment(prev_p, b.p, Vector2(m.a), Vector2(m.b))
				if hit_m != null:
					var mn: Vector2 = m.n
					if b.v.dot(mn) > 0.0:
						mn = -mn
					b.v = b.v.bounce(mn)
					b.p = Vector2(hit_m) + b.v.normalized() * 3.0
					var mir_mult := 1.40 if String(special_stage.get("id", "")) == "mirror_labyrinth" else 1.15
					b.damage = float(b.damage) * mir_mult
					b["mirror_bounces"] = int(b.get("mirror_bounces", 0)) + 1
					b.effect = 0.20
					spawn_popup(Vector2(hit_m), "✦ 折射 +%d%%" % roundi((mir_mult - 1.0) * 100.0), Display.CYAN, 11)
					play_sfx("split", 1.24, 65)
					break
		# 障碍物碰撞：光幕弹与「反弹」模块可弹射，普通弹遇障碍物终结
		var hit_obstacle := false
		for oi in obstacles.size():
			var rect: Rect2 = obstacles[oi]
			if rect.has_point(b.p):
				var bounce: bool = b.tone != "" or int(b.get("ricochet", 0)) > 0
				_shot_obstacle_hit(oi, prev_p, b.p, Display.CYAN if bounce else _player_shot_color(b))
				if bounce:
					if prev_p.x < rect.position.x or prev_p.x > rect.end.x:
						b.v.x *= -1.0
					else:
						b.v.y *= -1.0
					b.p = prev_p + b.v * (step * 0.4)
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
			for eid in b.hit_wait.keys():
				b.hit_wait[eid] = float(b.hit_wait[eid]) - dt
		elif not cur_f.has_point(b.p) and int(b.get("ricochet", 0)) > 0:
			if b.p.x < cur_f.position.x or b.p.x >= cur_f.end.x:
				b.v.x *= -1.0
			if b.p.y < cur_f.position.y or b.p.y >= cur_f.end.y:
				b.v.y *= -1.0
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
		if phase in ["hub", "shop"]:
			var can_hit: bool = float(b.hit_wait.get("dummy", 0.0)) <= 0.000001 if b.tone != "" else "dummy" not in b.seen
			if b.source != -999 and can_hit and b.p.distance_to(ShopRoom.DUMMY_POS) <= ShopRoom.DUMMY_RADIUS + 6.0:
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
					_dummy_on_hit(b.v.normalized(), impact, b.armed, b.blast, false, b.armed_level, sk_lv, b.chain_lightning)
				_hit_sparks(b.p, 5)
				if ripples.size() < budget.effective_max_ripples():
					ripples.append({"p": b.p, "life": 0.16, "max_life": 0.16, "radius": 18.0, "color": Display.GOLD})
				if is_skill_b or not _pierce_hit(b, impact):
					end_shot(i, impact, -999)
					collided = true
				elif sk_lv >= 3:
					retarget(b)
			if expired and not collided and not Circuit.try_boomerang(b):
				end_shot(i)
			continue
		for pi in range(props.size() - 1, -1, -1):
			var pr: Dictionary = props[pi]
			var pid: int = int(pr.get("id", -10000 - pi))
			if pid in b.seen:
				continue
			if b.p.distance_to(Vector2(pr.p)) <= float(pr.radius) + 6.0:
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
		for j in enemies.size():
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
					if ov_id in b.seen or ni < 0 or ni >= s_ems.size():
						continue
					if b.p.distance_to(s_ems[ni]) <= 24.0:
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
			var core_hit: bool = b.p.distance_to(e.p) <= float(e.radius) + 6.0
			var hull_hit := false
			if not core_hit and bool(e.get("titan", false)):
				var hr := _titan_hull_rect(e)
				hull_hit = hr.size.x > 0.0 and hr.grow(4.0).has_point(b.p)
			if not core_hit and not hull_hit:
				continue
			if b.tone != "":
				if float(b.hit_wait.get(e.id, 0.0)) > 0.000001:
					continue
				b.hit_wait[e.id] = 0.3
			elif e.id in b.seen:
				continue
			var sk_lv: int = Circuit.shot_seek_level(b)
			if b.tone == "" or (sk_lv >= 3 and e.id not in b.seen):
				b.seen.append(e.id)
			var impact: float = Circuit.shot_impact_damage(b) * (0.80 if hull_hit else 1.0)
			var damage_src: String = b.get("damage_src", "proj")
			var is_skill_shot := damage_src == "skill"
			damage_enemy(j, impact, b.p, damage_src, b.armor_pierce, b.crit_chance, {} if is_skill_shot else b, "hull" if hull_hit else "core")
			if b.tone == "" and ripples.size() < MAX_RIPPLES:
				ripples.append({"p": b.p, "life": 0.18, "max_life": 0.18, "radius": 20.0, "color": Display.MINT})
			if not is_skill_shot:
				on_hit(j, b.v.normalized(), impact, b.armed, b.blast, false, b.chain_lightning,
					b.armed_level, sk_lv, b.chain_lightning, b.stack_counts, damage_src)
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
	Fusion.resolve(self)
	_advance_events(dt)
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].hp <= 0:
			enemies.remove_at(i)

func spawn_enemy_bullet(p: Vector2, v: Vector2, dmg: float, _col: Color, radius := 5.5, opts := {}) -> void:
	if enemy_shots.size() >= MAX_ENEMY_SHOTS:
		return
	var st: String = String(opts.get("style", "orb"))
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
		"p": p, "v": v * eff_enemy_speed_mult(), "dmg": dmg * eff_enemy_dmg_mult(), "color": threat_col,
		"delay":float(opts.get("delay", 0.0)), "bounces":int(opts.get("bounces", 0)), "lava":opts.get("lava", false),
		"r": radius, "life": float(opts.get("life", 4.4)),
		"turn_rate": float(opts.get("turn_rate", 0.0)),
		"accel": float(opts.get("accel", 0.0)),
		"split_t": float(opts.get("split_t", 0.0)),
		"split_n": int(opts.get("split_n", 0)),
		"homing_t": float(opts.get("homing_t", 0.0)),
		"style": st,
		"grazed": false,
		"trail": []
	})

func _zone(kind: String, p: Vector2, radius: float, ttl: float) -> void:
	boss_hazards.append({"kind":kind, "p":p, "radius":radius, "ttl":ttl})

func _ice_speed() -> float:
	if _frozen_t > 0.0:
		return 0.65
	for h in boss_hazards:
		if h.kind == "cryo_zone" and pilot.distance_to(h.p) <= h.radius:
			return 0.65
	return 1.0

func _rays(kind: String, p: Vector2, angle: float, count: int, gap: float, warn: float, duration: float) -> void:
	var h := {"kind":kind, "p":p, "angle":angle, "count":count, "gap":gap, "warning":warn,
		"ttl":warn + duration, "lines":[], "spin":0.65 if kind == "molten_cross" else 0.0}
	_trace_hazard(h)
	boss_hazards.append(h)

# 红线与伤害共用同一份掩体裁剪结果。棱镜光线允许一次镜面或边界反射。
func _trace_hazard(h: Dictionary) -> void:
	h.lines.clear()
	for i in int(h.count):
		var offset: float = i if h.count == 4 else i - (h.count - 1) * 0.5
		var dir := Vector2.from_angle(h.angle + offset * h.gap)
		var end := raycast_arena(h.p, dir, 1500.0)
		var normal := Vector2.ZERO
		if h.kind in ["reflect_snipe", "prism_fan"]:
			if absf(end.x - FIELD.position.x) < 0.01 or absf(end.x - FIELD.end.x) < 0.01:
				normal = Vector2.RIGHT
			elif absf(end.y - FIELD.position.y) < 0.01 or absf(end.y - FIELD.end.y) < 0.01:
				normal = Vector2.DOWN
			for mirror in mirrors:
				var pt = Geometry2D.segment_intersects_segment(h.p, end, mirror.a, mirror.b)
				if pt != null:
					end = pt
					normal = mirror.n
		h.lines.append([h.p, end])
		if not normal.is_zero_approx():
			h.lines.append([end, raycast_arena(end, dir.bounce(normal), 1500.0)])

func _advance_hazards(dt: float) -> void:
	for i in range(mirrors.size() - 1, -1, -1):
		if mirrors[i].has("ttl"):
			mirrors[i].ttl -= dt
			if mirrors[i].ttl <= 0.0:
				mirrors.remove_at(i)
	_frozen_t = maxf(0.0, _frozen_t - dt)
	var lava_time := 0.0
	for i in range(boss_hazards.size() - 1, -1, -1):
		var h: Dictionary = boss_hazards[i]
		var step := minf(dt, h.ttl)
		h.ttl -= dt
		if h.kind == "lava_zone" and pilot.distance_to(h.p) <= h.radius:
			lava_time = maxf(lava_time, step)
		if h.has("lines"):
			var active := maxf(0.0, step - h.warning)
			h.warning = maxf(0.0, h.warning - dt)
			if active > 0.0:
				h.angle += h.spin * active
				_trace_hazard(h)
				for line in h.lines:
					if invuln > 0.0 or line[0] == line[1]:
						continue
					var near := Geometry2D.get_closest_point_to_segment(player_core_pos(), line[0], line[1])
					if player_core_pos().distance_to(near) <= CORE_HIT_RADIUS + 6.0:
						hurt_player(16.0 * eff_enemy_dmg_mult())
						if h.kind == "frost_fan":
							_frozen_t = 1.2
		if h.ttl <= 0.000001:
			boss_hazards.remove_at(i)
	_lava_tick = _lava_tick + lava_time if lava_time > 0.0 else 0.0
	if _lava_tick >= 0.999999:
		_lava_tick -= 1.0
		if invuln <= 0.0:
			hurt_player(12.0)

func _draw_boss_hazards() -> void:
	for h in boss_hazards:
		if h.has("lines"):
			var is_warn: bool = float(h.warning) > 0.0
			var pulse_w: float = 0.45 + 0.45 * absf(sin(elapsed * 22.0))
			for line in h.lines:
				var la: Vector2 = line[0]
				var lb: Vector2 = line[1]
				if is_warn:
					draw_dashed_line(la, lb, Color("FF7244", 0.78 * pulse_w), 2.4, 10.0)
					draw_line(la, lb, Color("FF3548", 0.24 * pulse_w), 12.0, true)
				else:
					draw_line(la, lb, Color("FF4E1A", 0.28), 24.0, true)
					draw_line(la, lb, Color("FF6B2B", 0.90), 10.5, true)
					draw_line(la, lb, Color("FFF4D2", 0.96), 3.6, true)
					Display.glow(self, lb, 13.0, Color("FF7230"))
		else:
			var lava: bool = h.kind == "lava_zone"
			var col := Color("FF5C2E") if lava else Color("6ED4FF")
			var hr: float = float(h.radius)
			var hp_pos: Vector2 = h.p
			var pulse := 1.0 + 0.04 * sin(elapsed * 8.0 + hp_pos.x * 0.04)
			var dr := hr * pulse
			Display.glow(self, hp_pos, dr * 1.05, Color(col, 0.45))
			if lava:
				draw_circle(hp_pos, dr, Color("2E0C0A", 0.52))
				draw_circle(hp_pos, dr * 0.74, Color("FF4D1A", 0.22))
				draw_arc(hp_pos, dr, 0.0, TAU, 32, Color("FF6832", 0.85), 2.4, true)
				draw_arc(hp_pos, dr * 0.72, elapsed * 1.4, elapsed * 1.4 + TAU * 0.7, 24, Color("FFB84D", 0.65), 1.8, true)
				for bk in 4:
					var ba := elapsed * 0.9 + float(bk) * TAU * 0.25
					var bp := hp_pos + Vector2.from_angle(ba) * (dr * 0.46)
					draw_circle(bp, 4.0 + sin(elapsed * 9.0 + float(bk)) * 1.5, Color("FFA03A", 0.72))
			else:
				var hex := PackedVector2Array()
				for k in 6:
					hex.append(hp_pos + Vector2.from_angle(elapsed * 0.25 + float(k) * TAU / 6.0) * dr)
				draw_colored_polygon(hex, Color("0A263C", 0.46))
				hex.append(hex[0])
				draw_polyline(hex, Color("7AE2FF", 0.82), 2.2, true)
				for k in 3:
					var a := elapsed * 0.25 + float(k) * PI / 3.0
					var dv := Vector2.from_angle(a) * (dr * 0.84)
					draw_line(hp_pos - dv, hp_pos + dv, Color("9BEBFF", 0.28), 1.4, true)
				draw_arc(hp_pos, dr * 0.56, -elapsed * 1.1, -elapsed * 1.1 + TAU * 0.75, 22, Color("C6F6FF", 0.55), 1.5, true)

func _boss_status(e: Dictionary) -> String:
	if bool(e.get("titan", false)) and float(e.get("break_t", 0.0)) > 0.0:
		return ("⚡ 深度击破 %.1fs (+50%%)" if bool(e.get("break_deep", false)) else "⚡ 过载瘫痪 %.1fs (+50%%)") % float(e.break_t)
	if e.boss_id == "cryo_arbiter" and e.vuln_t > 0.0:
		return "易伤 +25%% %.1fs" % e.vuln_t
	match e.boss_id:
		"prism_weaver": return "折光节点 %d/2%s" % [_prism_nodes(e).size(), " · 易伤 +25%% %.1fs" % e.vuln_t if e.vuln_t > 0.0 else ""]
		"abyss_forge": return "装甲 %d/3 · 狂暴 +%d%%" % [e.armor_layers, roundi((e.fire_boost - 1.0) * 100)]
		"cryo_arbiter": return "冰冠 %.1fs · 集火打断" % e.charge_t if e.charge_t > 0 else "冰冠冷却 %.1fs" % e.charge_cd
		"hive_sovereign":
			var gn := _hive_guards(e).size()
			var bp := roundi(clampf(float(e.get("break_val", 0.0)) / maxf(1.0, float(e.get("break_max", 100.0))), 0.0, 1.0) * 100.0)
			return "护卫 −70%% (余%d) · 失衡 %d%%" % [gn, bp] if gn > 0 else "全额受击 · 失衡 %d%%" % bp
		"starfall_seraph":
			var bp_s := roundi(clampf(float(e.get("break_val", 0.0)) / maxf(1.0, float(e.get("break_max", 100.0))), 0.0, 1.0) * 100.0)
			if float(e.get("seraph_over_t", 0.0)) > 0.0:
				return "✦ 翼核过载 %.1fs · 失衡 %d%%" % [float(e.seraph_over_t), bp_s]
			return "%s · 失衡 %d%%" % ["星幕终章" if e.phase2 else "八重星幕", bp_s]
		"chrono_monolith":
			var cp := String(e.get("chrono_phase", "hyper"))
			var bp_c := roundi(clampf(float(e.get("break_val", 0.0)) / maxf(1.0, float(e.get("break_max", 100.0))), 0.0, 1.0) * 100.0)
			return ("⏳ 凝滞 %.1fs · 失衡 %d%%" if cp == "stasis" else "⚡ 极速 %.1fs · 失衡 %d%%") % [maxf(0.0, float(e.get("chrono_t", 0.0))), bp_c]
	if e.phase_invuln > 0.0:
		return "相位无敌"
	return "过载盾 %d" % ceili(e.shield_hp) if e.phase2 else "半血相位盾"

func _advance_boss(e: Dictionary, dt: float, fire_dt: float, dir: Vector2) -> void:
	e.vuln_t = maxf(0.0, e.vuln_t - dt)
	if e.has("hive_dr_pop_t"):
		e.hive_dr_pop_t = maxf(0.0, float(e.hive_dr_pop_t) - dt)
	# 巨型泰坦首领「失衡击破瘫痪」期间彻底停机（不移动、不攻击、不召唤、不推进相位）
	if bool(e.get("titan", false)):
		if float(e.get("break_immune_t", 0.0)) > 0.0:
			e.break_immune_t = maxf(0.0, float(e.break_immune_t) - dt)
		if float(e.get("break_t", 0.0)) > 0.0:
			e.break_t = maxf(0.0, float(e.break_t) - dt)
			if float(e.break_t) <= 0.0:
				e.break_val = 0.0
				e.break_max = minf(150.0, float(e.get("break_max", 100.0)) + 25.0)
				e.break_immune_t = 2.5
				e.break_dmg_taken = 0.0
				e.break_deep = false
				e.break_rebooted = false
				_shock(e.p, 175.0, e.boss_accent)
				play_sfx("skill_cast", 0.82, 80)
			return
	match e.boss_id:
		"overmind":
			if e.phase_invuln > 0.0:
				e.phase_invuln = maxf(0.0, e.phase_invuln - dt)
				return
			_overmind_attack(e, dt, fire_dt, dir)
			return
		"prism_weaver":
			_advance_weaver(e, dt)
		"abyss_forge":
			if e.armor_cd > 0.0:
				e.armor_cd = maxf(0.0, e.armor_cd - dt)
				if e.armor_cd <= 0.0 and e.armor_layers > 0:
					e.shield_hp = e.shield_max
		"cryo_arbiter":
			e.charge_cd -= dt
			if e.charge_t > 0.0:
				e.charge_t = maxf(0.0, e.charge_t - dt)
				if e.charge_t <= 0.0:
					for arm in 6:
						var axis := Vector2.from_angle(arm * TAU / 6.0)
						_fan(e.p, axis, 7, 0.12, 280.0, 14.0, {"style":"lance"})
				return
			if e.charge_cd <= 0.0:
				e.charge_cd = 10.0
				e.charge_t = 2.4
				e.charge_dmg = 0.0
				announce("聚能冰冠 · 2.4 秒内打掉 8% 生命打断星爆！", 2.4)
				return
		"hive_sovereign":
			e.hive_broken_t = maxf(0.0, float(e.get("hive_broken_t", 0.0)) - dt)
			e.hive_cd = float(e.get("hive_cd", 1.6)) - dt
			if float(e.hive_cd) <= 0.0:
				var want := 3 if (float(e.hp) <= float(e.max_hp) * 0.55 or int(diff_data.level) >= 4) else 2
				_spawn_hive_guards(e, want)
				e.hive_cd = 11.5
		"starfall_seraph":
			if not e.phase2 and float(e.hp) <= float(e.max_hp) * 0.5:
				e.phase2 = true
				e.fire_boost = 1.24
				_shock(e.p, 260.0, e.boss_accent)
				announce("✦ 星穹奏者进入「星幕终章」！八重弹幕全面提速！", 2.4)
			if float(e.get("seraph_over_t", 0.0)) > 0.0:
				e.seraph_over_t = maxf(0.0, float(e.seraph_over_t) - dt)
				for nd in e.get("seraph_over_nodes", []):
					if float(nd.get("flash", 0.0)) > 0.0:
						nd.flash = maxf(0.0, float(nd.flash) - dt)
				if float(e.seraph_over_t) <= 0.0:
					for nd in e.get("seraph_over_nodes", []):
						if bool(nd.get("alive", false)):
							e.mech_streak = 0
							break
					e.seraph_over_nodes = []
			else:
				e.seraph_over_cd = float(e.get("seraph_over_cd", 5.5)) - dt
				if float(e.seraph_over_cd) <= 0.0:
					_seraph_spawn_over_nodes(e)
					e.seraph_over_cd = 10.0
		"chrono_monolith":
			e.chrono_t = float(e.get("chrono_t", 8.0)) - dt
			if String(e.get("chrono_phase", "hyper")) == "hyper":
				e.fire_boost = 1.22
				e.chrono_anchors_cd = float(e.get("chrono_anchors_cd", 1.2)) - dt
				if float(e.chrono_anchors_cd) <= 0.0:
					_spawn_chrono_anchors(e)
					e.chrono_anchors_cd = 12.0
				if float(e.chrono_t) <= 0.0:
					e.chrono_phase = "stasis"
					e.chrono_t = 6.5
					e.fire_boost = 1.0
					# 凝滞反演：将场上全部敌弹冻结 0.85s 并齐齐转向玩家二次折射！
					for es in enemy_shots:
						if float(es.delay) <= 0.0:
							es["stasis_t"] = 0.85
							es["stasis_redirect"] = true
					_shock(e.p, 240.0, Display.EF_YELLOW)
					announce("⏳ 时律方碑启动「凝滞反演」！悬停敌弹即将转向齐射！", 2.2)
			else:
				if float(e.chrono_t) <= 0.0:
					e.chrono_phase = "hyper"
					e.chrono_t = 8.0
					_spawn_chrono_anchors(e)
					_shock(e.p, 200.0, Display.CYAN)
					announce("⚡ 时律方碑切回「极速相位」！击破时律锚点制造易伤！", 2.0)
	e.fire_cd -= fire_dt * eff_enemy_fire_mult() * e.fire_boost
	if e.fire_cd > 0.0:
		return
	var pat_mod := 8 if e.boss_id == "starfall_seraph" else 7
	var pat := _pick_boss_pattern(e, pat_mod, Vector2(e.p).distance_to(pilot))
	e.last_pat = pat
	e.pattern = int(e.pattern) + 1
	e.fire_cd = 1.62 if e.boss_id == "starfall_seraph" else 1.92
	var aim_lead := _lead_dir(e.p, dir, 270.0, 0.38)
	match e.boss_id:
		"prism_weaver": _weaver_attack(e, pat, aim_lead if pat in [1, 6] else dir)
		"abyss_forge": _forge_attack(e, pat, aim_lead if pat in [0, 5] else dir)
		"cryo_arbiter": _cryo_attack(e, pat, aim_lead if pat in [4, 6] else dir)
		"hive_sovereign": _hive_attack(e, pat, aim_lead if pat in [1, 6] else dir)
		"starfall_seraph": _seraph_attack(e, pat, aim_lead if pat in [3, 5] else dir)
		"chrono_monolith": _chrono_attack(e, pat, aim_lead if pat in [0, 4] else dir)

# 轻度预判（仅 38% 混合，变向即可优雅躲开，杜绝自瞄赖皮）
func _lead_dir(origin: Vector2, direct: Vector2, proj_speed: float, weight := 0.38) -> Vector2:
	if pilot_vel.length_squared() < 400.0 or proj_speed <= 1.0:
		return direct
	var t_est := clampf(origin.distance_to(pilot) / proj_speed, 0.12, 0.65)
	var predicted := pilot + pilot_vel * t_est * weight
	var d := origin.direction_to(predicted)
	return d if not d.is_zero_approx() else direct

# 距离与战况感知招式选池（杜绝机械 0→1→2→3 死循环，绝不连续重复同招，且贴脸/拉远各有反制）
func _pick_boss_pattern(e: Dictionary, pat_mod: int, dist: float) -> int:
	var last_p := int(e.get("last_pat", -1))
	var close_bias: Array = []
	var far_bias: Array = []
	match String(e.boss_id):
		"prism_weaver":
			close_bias = [2, 4, 5]
			far_bias = [0, 1, 6]
		"abyss_forge":
			close_bias = [1, 4, 6]
			far_bias = [0, 2, 5]
		"cryo_arbiter":
			close_bias = [0, 2, 3]
			far_bias = [1, 4, 5, 6]
		"hive_sovereign":
			close_bias = [0, 4, 5]
			far_bias = [1, 2, 3, 6]
		"starfall_seraph":
			close_bias = [0, 2, 4, 6]
			far_bias = [1, 3, 5, 7]
		"chrono_monolith":
			close_bias = [1, 2, 5]
			far_bias = [0, 3, 4, 6]
	var weights: Array[float] = []
	var total := 0.0
	for k in pat_mod:
		var w := 1.0
		if k == last_p:
			w = 0.0
		elif dist < 215.0 and k in close_bias:
			w = 2.4
		elif dist > 455.0 and k in far_bias:
			w = 2.3
		weights.append(w)
		total += w
	if total <= 0.0:
		return int(e.pattern) % pat_mod
	var roll := rng.randf() * total
	var acc := 0.0
	for k in pat_mod:
		acc += weights[k]
		if roll <= acc:
			return k
	return (last_p + 1) % pat_mod

# 七大首领差异化机动 AI 与战术位移技能（告别全体贴右边上下漂浮的木桩行为）
func _boss_desired_velocity(e: Dictionary, dt: float, dir: Vector2, dist: float) -> Vector2:
	if bool(e.get("titan", false)) and float(e.get("break_t", 0.0)) > 0.0:
		return Vector2.ZERO
	var bid := String(e.get("boss_id", "overmind"))
	var spd := float(e.speed) * (1.22 if bool(e.phase2) else 1.0)
	var mid := FIELD.get_center()
	e.orbit_flip_cd = float(e.get("orbit_flip_cd", 4.2)) - dt
	if float(e.orbit_flip_cd) <= 0.0:
		e.orbit_dir = -float(e.get("orbit_dir", 1.0))
		e.orbit_flip_cd = rng.randf_range(3.6, 5.4)
	var odir := float(e.get("orbit_dir", 1.0))
	match bid:
		"overmind":
			# 主脑：以玩家为参照在中距离（300–410px）全场动态绕飞 + 贴脸战术滑步拉开
			var radial := -dir * 1.15 if dist < 245.0 else (dir * 0.75 if dist > 430.0 else Vector2.ZERO)
			var tangent := dir.orthogonal() * odir * 0.92
			var center_pull := (mid - Vector2(e.p)) * 0.0016
			return (radial + tangent + center_pull).normalized() * (spd * 1.18)
		"prism_weaver":
			# 织网者：拉扯风筝保持 360–490px 距离，横向移动寻找最佳棱镜折射角
			if float(e.tp_telegraph) > 0.0:
				return Vector2.ZERO
			var kite := -dir * 1.05 if dist < 350.0 else (dir * 0.55 if dist > 520.0 else Vector2.ZERO)
			var strafe := dir.orthogonal() * odir * 1.05
			var pull_c := (mid - Vector2(e.p)) * 0.0014
			return (kite + strafe + pull_c).normalized() * (spd * 1.24)
		"abyss_forge":
			# 深渊熔炉：重装压迫逼近 + 带 0.65s 橙红轨道预警的「熔核冲撞」（冲过留下熔岩尾迹 + 0.5s 喘息硬直）
			if float(e.get("rush_rec", 0.0)) > 0.0:
				e.rush_rec = maxf(0.0, float(e.rush_rec) - dt)
				return Vector2.ZERO
			if float(e.get("rush_t", 0.0)) > 0.0:
				e.rush_t = maxf(0.0, float(e.rush_t) - dt)
				e.rush_wake_t = float(e.get("rush_wake_t", 0.0)) - dt
				if float(e.rush_wake_t) <= 0.0:
					_zone("lava_zone", e.p, 46.0, 3.0)
					e.rush_wake_t = 0.16
				if float(e.rush_t) <= 0.0:
					e.rush_rec = 0.50
					_ring(e.p, 10, 210.0, e.ai_t, {"style": "petal"})
					play_sfx("blast", 0.85, 80)
				return Vector2(e.rush_dir) * (spd * 3.85)
			if float(e.get("rush_warn", 0.0)) > 0.0:
				e.rush_warn = maxf(0.0, float(e.rush_warn) - dt)
				if float(e.rush_warn) <= 0.0:
					e.rush_t = 0.42
					e.rush_wake_t = 0.04
					play_sfx("skill_cast", 0.78, 80)
				return Vector2.ZERO
			e.rush_cd = float(e.get("rush_cd", 5.8)) - dt
			if float(e.rush_cd) <= 0.0 and dist > 180.0 and float(e.fire_cd) > 0.35:
				e.rush_dir = dir
				e.rush_target = push_out_of_obstacles(Vector2(e.p) + dir * minf(340.0, dist + 60.0), float(e.radius))
				e.rush_warn = 0.65
				e.rush_cd = 6.8 if int(e.armor_layers) <= 1 else 8.2
				return Vector2.ZERO
			var press := dir * 0.95 if dist > 280.0 else (-dir * 0.45 if dist < 175.0 else Vector2.ZERO)
			var flank := dir.orthogonal() * odir * 0.65
			return (press + flank).normalized() * (spd * 1.12)
		"cryo_arbiter":
			# 极寒裁决：聚能冰冠期间站定给玩家输出窗口；常规态在全场划出大弧度 8 字冰轨
			if float(e.charge_t) > 0.0:
				return Vector2.ZERO
			var liss := Vector2(mid.x + sin(e.ai_t * 0.62) * 285.0, mid.y + sin(e.ai_t * 1.24) * 185.0)
			return (liss - Vector2(e.p)).limit_length(spd * 1.22)
		"hive_sovereign":
			# 巨型轨道母舰巨壁：盘踞整个右侧边界，主炮核心随战况沉稳上下巡航
			var anchor_h := Vector2(FIELD.end.x - 102.0, clampf(lerpf(mid.y, pilot.y, 0.30), mid.y - 52.0, mid.y + 52.0))
			return (anchor_h - Vector2(e.p)).limit_length(spd * 0.92)
		"starfall_seraph":
			# 横跨顶部整屏的千像素天穹圣机：紧贴首领血条下方沿顶部天幕优雅左右巡航，令漫天羽翼弹幕角度流动变化
			var sx_range := 140.0 if bool(e.phase2) else 112.0
			var anchor_s := Vector2(mid.x + sin(e.ai_t * (0.68 if bool(e.phase2) else 0.48)) * sx_range, FIELD.position.y + 126.0)
			return (anchor_s - Vector2(e.p)).limit_length(spd * 1.35)
		"chrono_monolith":
			# 盘踞右侧整面天幕的巨型时轮方碑星盘：极速相位沿右侧星轨上下律动，凝滞相位定锚正中释放全屏折返
			var target_y := mid.y if String(e.get("chrono_phase", "hyper")) == "stasis" else (mid.y + sin(e.ai_t * 0.65) * 44.0)
			var anchor_c := Vector2(FIELD.end.x - 104.0, target_y)
			return (anchor_c - Vector2(e.p)).limit_length(spd * 1.05)
	var fallback_h := Vector2(mid.x + cos(e.ai_t * 0.8) * 240.0, mid.y + sin(e.ai_t * 1.1) * 165.0)
	return (fallback_h - Vector2(e.p)).limit_length(spd)

func _overmind_attack(e: Dictionary, dt: float, fire_dt: float, dir: Vector2) -> void:
	var b_rate := eff_enemy_fire_mult() * (1.28 if e.phase2 else 1.0)
	if e.telegraph > 0:
		e.telegraph -= dt
		if e.telegraph <= 0:
			for ang in [-0.30, 0.0, 0.30]:
				var d2: Vector2 = e.aim_dir.rotated(ang)
				for k in 4:
					spawn_enemy_bullet(e.p + d2 * (46 + k * 14), d2 * (350.0 + k * 45.0), 16.0, Display.IRIS, 6.2, {"style": "lance"})
			e.fire_cd = 1.35
	else:
		e.fire_cd -= fire_dt * b_rate
		if e.fire_cd <= 0:
			var pat_count := 8
			var pat: int = int(e.pattern) % pat_count
			e.pattern = int(e.pattern) + 1
			if pat == 0:
				# 花式 1：双螺旋星云弹幕（正反双旋向弧线弹流）
				var arms := 8 if e.phase2 else 6
				var offset_a: float = float(e.ai_t) * 1.25
				for k in arms:
					var d := Vector2.from_angle(offset_a + TAU * k / arms)
					spawn_enemy_bullet(e.p + d * 44, d * 205.0, 13.0, Display.CYAN, 5.5, {"turn_rate": 0.48, "style": "petal"})
					var d_rev := Vector2.from_angle(-offset_a + TAU * k / arms + 0.25)
					spawn_enemy_bullet(e.p + d_rev * 44, d_rev * 205.0, 13.0, Display.RED, 5.5, {"turn_rate": -0.48, "style": "petal"})
				e.fire_cd = 1.45
			elif pat == 1:
				# 花式 2：裂变子母星弹（3 枚金色巨球空中炸出 8 向星弹）
				for ang in [-0.34, 0.0, 0.34]:
					var d := dir.rotated(ang)
					spawn_enemy_bullet(e.p + d * 46, d * 210.0, 16.0, Display.GOLD, 10.5, {"split_t": 0.68, "split_n": 8, "style": "cluster"})
				e.fire_cd = 1.55
			elif pat == 2:
				# 花式 3：三叉预警过载光束齐射
				e.aim_dir = dir
				e.telegraph = 0.82
			elif pat == 3:
				# 花式 4：能量莲花瓣环（快慢交替环形花瓣弹幕）
				var petal_n := 16 if e.phase2 else 12
				var base_a: float = float(e.ai_t) * 0.9
				for k in petal_n:
					var d := Vector2.from_angle(base_a + TAU * k / petal_n)
					var fast := (k % 2 == 0)
					spawn_enemy_bullet(e.p + d * 44, d * (265.0 if fast else 165.0), 13.0, Color("FF6FA5") if fast else Display.IRIS, 6.5 if fast else 5.2, {"accel": 25.0 if not fast else 0.0, "style": "petal"})
				e.fire_cd = 1.4
			elif pat == 4:
				# 花式 5：交错网格弹墙（7 路快慢错落扇面波）
				for k in 7:
					var ang := (float(k) - 3.0) * 0.14
					var d := dir.rotated(ang)
					var spd := 290.0 if k % 2 == 0 else 195.0
					spawn_enemy_bullet(e.p + d * 44, d * spd, 14.0, Display.GOLD if k % 2 == 0 else Display.CYAN, 6.0, {"style": "lance" if k % 2 == 0 else "orb"})
				e.fire_cd = 1.35
			elif pat == 5:
				# 花式 6：过载追踪弧弹
				for ang in [-0.85, -0.35, 0.35, 0.85]:
					var d := dir.rotated(ang)
					spawn_enemy_bullet(e.p + d * 46, d * 235.0, 15.0, Color("FF4D88"), 7.0, {"homing_t": 0.78, "style": "homing"})
				e.fire_cd = 1.5
			elif pat == 6:
				_ring(e.p, 14, 172.0, e.ai_t)
				_ring(e.p, 14, 265.0, e.ai_t + PI / 14.0)
				e.fire_cd = 1.65
			else:
				_fan(e.p, dir.rotated(-0.10), 6, 0.16, 355.0, 14.0, {"style":"lance"})
				_fan(e.p, dir.rotated(0.10), 6, 0.16, 370.0, 14.0, {"style":"lance", "delay":0.32})
				e.fire_cd = 1.65

func _fan(p: Vector2, dir: Vector2, count: int, gap: float, speed: float, dmg: float, opts: Dictionary) -> void:
	for i in count:
		var d := dir.rotated((i - (count - 1) * 0.5) * gap)
		spawn_enemy_bullet(p + d * 40.0, d * speed, dmg, Display.RED, 10.0 if opts.has("lava") else 5.5, opts)

func _ring(p: Vector2, count: int, speed: float, offset: float, opts: Dictionary = {}) -> void:
	for i in count:
		var d := Vector2.from_angle(offset + i * TAU / count)
		spawn_enemy_bullet(p + d * 40.0, d * speed, 13.0, Display.RED, 5.5, opts)

func _collapse(count: int, offset: float, star := false) -> void:
	var center := player_core_pos()
	for i in count:
		var d := Vector2.from_angle(offset + i * TAU / count)
		var pos := center + d * (268.0 if not star or i % 2 == 0 else 165.0)
		if FIELD.has_point(pos):
			spawn_enemy_bullet(pos, -d * 164.0, 13.0, Display.RED, 6.0, {"style":"lance", "delay":0.45})

func _start_fold(e: Dictionary) -> void:
	var dest := free_spawn_pos(FIELD.position.x + 100.0, FIELD.end.x - 100.0, e.radius)
	if dest.distance_to(pilot) < 210.0:
		return
	e.tp_target = push_out_of_obstacles(dest, e.radius)
	e.tp_telegraph = 0.75
	e.tp_cd = 7.5

func _advance_weaver(e: Dictionary, dt: float) -> void:
	e.tp_cd -= dt
	if e.tp_telegraph > 0.0:
		e.tp_telegraph = maxf(0.0, e.tp_telegraph - dt)
		if e.tp_telegraph <= 0.0:
			# 玩家可在预警期间冲到落点，重新预警，绝不无提示改落点。
			if pilot.distance_to(e.tp_target) < 210.0:
				_start_fold(e)
			else:
				e.p = e.tp_target
				_ring(e.p, 12, 235.0, e.ai_t, {"style":"petal"})
	elif e.tp_cd <= 0.0:
		_start_fold(e)
	e.hazard_cd -= dt
	if e.hazard_cd <= 0.0:
		var center := push_out_of_obstacles(Vector2(e.p).lerp(pilot, 0.45), 55.0)
		var arm := Vector2.ONE * 40.0
		mirrors.append({"a":center - arm, "b":center + arm, "n":arm.orthogonal().normalized(), "ttl":8.0})
		e.hazard_cd = 12.0
	if not e.nodes_started:
		_restore_nodes(e)
	if _prism_nodes(e).size() < 2:
		if e.node_cd <= 0.0:
			e.node_cd = 13.0
		e.node_cd -= dt
		if e.node_cd <= 0.0:
			_restore_nodes(e)
	for node in _prism_nodes(e):
		node.orbit_angle += 1.1 * dt
		node.p = push_out_of_obstacles(e.p + Vector2.from_angle(node.orbit_angle) * 98.0, node.radius)

func _weaver_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	match pat:
		0:
			for side in [-1, 1]:
				var p: Vector2 = e.p + dir.orthogonal() * (side * 80.0)
				_rays("prism_fan", p, dir.angle() + side * 0.24, 3, 0.20, 0.70, 0.30)
		1: _rays("reflect_snipe", e.p, dir.angle(), 4, PI / 2.0, 0.9, 0.24)
		2: _collapse(8, e.ai_t)
		3: _fan(e.p, dir, 5, 0.32, 148.0, 10.0, {"style":"cluster", "split_t":1.15, "split_n":6})
		4:
			for i in 3:
				_ring(e.p, 7, 192.0, e.ai_t + i * 0.23, {"style":"petal", "turn_rate":0.76, "delay":i * 0.18})
		5:
			if e.tp_telegraph <= 0.0:
				if e.tp_cd < 3.0:
					_start_fold(e)
				else:
					_ring(e.tp_target, 14, 245.0, e.ai_t, {"style":"petal", "delay":0.35})
		6:
			for i in 3:
				_fan(e.p, dir, 2, 0.62, 275.0, 14.0, {"style":"lance", "homing_t":0.72, "delay":i * 0.28})

func _forge_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	match pat:
		0:
			var travel := clampf((pilot.distance_to(e.p) - 40.0) / (205.0 * eff_enemy_speed_mult()), 0.3, 3.8)
			_fan(e.p, dir, 5, 0.22, 205.0, 16.0, {"lava":true, "life":travel})
		1:
			_rays("molten_cross", e.p, dir.angle(), 4, PI / 2.0, 0.85, 1.8)
			e.fire_cd = 3.2
		2:
			for side in 2:
				for i in 10:
					if (i + side * 2) % 5 == 2:
						continue
					var p := Vector2(FIELD.position.x + 8.0 if side == 0 else FIELD.end.x - 8.0, FIELD.position.y + 32.0 + i * 62.0)
					spawn_enemy_bullet(p, Vector2.RIGHT * (180.0 if side == 0 else -180.0), 13.0, Display.RED, 7.0, {"delay":side * 0.70})
		3: _fan(e.p, dir, 7, 0.48, 206.0, 14.0, {"style":"homing", "turn_rate":0.64, "homing_t":1.25})
		4:
			for side in [-1, 1]:
				var drone := make_enemy("drone", e.p + dir.orthogonal() * (side * 65.0))
				# 首领已涨 50%，召唤物只涨 25%：原 1.2% × 1.25 / 1.50。
				drone.max_hp = roundf(maxf(27.5, e.max_hp * 0.010))
				drone.hp = drone.max_hp
				drone.speed = 194.0 * eff_enemy_speed_mult()
				drone.radius = 13.0
				drone.owner_id = e.id
				enemies.append(drone)
		5:
			for i in 3:
				_fan(e.p, dir.rotated((i - 1) * 0.06), 1, 0.0, 418.0, 19.0, {"style":"lance", "delay":i * 0.24})
		6: _ring(e.p, 18, 226.0, e.ai_t, {"accel":48.0, "style":"petal"})

func _cryo_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	match pat:
		0:
			for side in [-1, 1]:
				_ring(e.p, 10, 212.0, side * 0.16, {"style":"lance", "turn_rate":side * 0.42})
		1: _ring(e.p, 4, 244.0, dir.angle(), {"style":"homing", "homing_t":1.22})
		2: _collapse(12, e.ai_t, true)
		3: _ring(e.p, 12, 236.0, e.ai_t, {"bounces":1, "style":"petal"})
		4: _rays("frost_fan", e.p, dir.angle(), 5, 0.20, 0.85, 0.40)
		5:
			for i in 18:
				var p := Vector2(FIELD.position.x + 38.0 + 66.0 * i, FIELD.position.y + 10.0)
				spawn_enemy_bullet(p, Vector2.DOWN.rotated(rng.randf_range(-0.24, 0.24)) * 242.0, 11.0, Display.RED, 5.0, {"delay":rng.randf_range(0.0, 0.65)})
		6:
			for i in 9:
				var p: Vector2 = e.p + Vector2.from_angle(i * TAU / 9.0) * 112.0
				spawn_enemy_bullet(p, p.direction_to(pilot) * 320.0, 14.0, Display.RED, 5.5, {"style":"lance", "delay":0.44})

func _hive_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	var ports := _hive_ports(e)
	match pat:
		0:
			# 招式 1：全舷 4 座副炮交替横扫齐射（从整面右侧舰体依次倾泻，留出清晰上下走位缝隙）
			for pi in ports.size():
				var pp: Vector2 = ports[pi]
				_fan(pp, Vector2.LEFT, 3, 0.22, 215.0 + float(pi % 2) * 35.0, 12.0, {"style":"petal", "delay":float(pi) * 0.16})
		1:
			# 招式 2：上下机库双翼追猎蜂刺交叉压制
			for pp in [ports[0], ports[3]]:
				_fan(pp, pp.direction_to(pilot), 4, 0.18, 255.0, 13.0, {"style":"lance", "homing_t":0.42})
		2:
			# 招式 3：舰体 3 枚子母蜂巢核弹（滞空炸出 6 向蜂群）
			for pp in [ports[0], Vector2(e.p) + Vector2(-42.0, 0.0), ports[3]]:
				var dp: Vector2 = Vector2(pp).direction_to(pilot)
				spawn_enemy_bullet(pp, dp * 176.0, 14.0, Display.RED, 10.0, {"style":"cluster", "split_t":0.82, "split_n":6})
		3:
			# 招式 4：上下双联母舰主炮光束预警横扫
			_rays("prism_fan", ports[1], PI, 2, 0.28, 0.80, 0.36)
			_rays("prism_fan", ports[2], PI, 2, 0.28, 0.80, 0.36)
		4:
			# 招式 5：护卫协同齐射 + 中央反应堆扇形压制
			var gs := _hive_guards(e)
			for g in gs:
				var gd: Vector2 = Vector2(g.p).direction_to(pilot)
				_fan(g.p, gd, 3, 0.24, 235.0, 12.0, {"style":"lance"})
			_fan(Vector2(e.p) + Vector2(-36.0, 0.0), dir, 7, 0.17, 245.0, 13.0, {"style":"petal"})
		5:
			# 招式 6：蜂网围猎 + 舰体齐鸣
			_collapse(8, e.ai_t)
			for pp in [ports[1], ports[2]]:
				_fan(pp, pp.direction_to(pilot), 3, 0.20, 230.0, 12.0, {"style":"petal", "delay":0.25})
		6:
			# 招式 7：阶梯宽幅高速光矛阵（4 炮位波浪连射）
			for wi in 2:
				for pi in ports.size():
					var pp: Vector2 = ports[pi]
					var dp := pp.direction_to(pilot)
					_fan(pp, dp, 2, 0.14, 260.0 + float(wi) * 45.0, 12.0, {"style":"lance", "delay":float(wi) * 0.28 + float(pi) * 0.06})

func _seraph_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	var finale: bool = bool(e.phase2)
	var emitters := _seraph_emitters(e)
	match pat:
		0:
			# 招式 1：双翼尖镜像反旋星云（左右 ±360px 翼尖同步绽放对称双螺旋！）
			var arms := 8 if finale else 6
			for step_i in 3:
				var base_a := float(e.ai_t) + float(step_i) * 0.26
				for side_i in 2:
					var origin: Vector2 = emitters[0] if side_i == 0 else emitters[5]
					var spin_s := 1.0 if side_i == 0 else -1.0
					for k in arms:
						var d := Vector2.from_angle(base_a * spin_s + TAU * float(k) / float(arms))
						spawn_enemy_bullet(origin, d * 192.0, 12.0, Display.RED, 5.2, {"style":"petal", "turn_rate":spin_s * 0.44, "delay":float(step_i) * 0.24})
		1:
			# 招式 2：六翼星瀑垂落（整屏 6 座羽翼发生器交替倾泻纵版星幕，自带清晰横移缝隙）
			var waves := 3 if finale else 2
			for w_i in waves:
				for ei in emitters.size():
					if (ei + w_i) % 3 == 1:
						continue
					var ep: Vector2 = emitters[ei]
					_fan(ep, Vector2.DOWN, 3, 0.20, 205.0 + float(w_i) * 28.0, 12.0, {"style":"petal", "delay":float(w_i) * 0.30})
		2:
			# 招式 3：天穹玫瑰百花雨（核心花瓣扇幕 + 双中翼弯弧包夹）
			var petals := 15 if finale else 11
			for k in petals:
				var ang := PI * 0.14 + float(k) * (PI * 0.72 / float(petals - 1))
				var d := Vector2.from_angle(ang)
				var spd_v := 168.0 + 82.0 * (0.5 + 0.5 * sin(float(k) * 3.0))
				spawn_enemy_bullet(Vector2(e.p) + d * 42.0, d * spd_v, 12.0, Display.RED, 5.6, {"style":"petal", "accel":20.0})
		3:
			# 招式 4：四翼星核连爆（4 座羽翼投下分裂星核，空中炸出流星雨）
			for ep in [emitters[0], emitters[2], emitters[3], emitters[5]]:
				var dp: Vector2 = Vector2(ep).direction_to(pilot)
				spawn_enemy_bullet(ep, dp * 205.0, 13.0, Display.RED, 9.2, {"style":"cluster", "split_t":0.68, "split_n":8 if finale else 6})
		4:
			# 招式 5：圣光天柱预警光束（中翼垂直垂落 3 道圣光柱，分割安全区）
			for ep in [emitters[1], Vector2(e.p) + Vector2(0.0, 32.0), emitters[4]]:
				_rays("prism_fan", ep, PI * 0.5, 1, 0.0, 0.85, 0.42)
			_fan(Vector2(e.p) + Vector2(0.0, 36.0), dir, 5, 0.24, 215.0, 12.0, {"style":"petal", "delay":0.35})
		5:
			# 招式 6：六翼交叉光矛齐射（由外向内依次锁射机师）
			for pair_i in 3:
				for ep in [emitters[pair_i], emitters[5 - pair_i]]:
					var wd: Vector2 = Vector2(ep).direction_to(pilot)
					_fan(ep, wd, 2, 0.14, 305.0 + float(pair_i) * 24.0, 12.0, {"style":"lance", "delay":float(pair_i) * 0.22})
		6:
			# 招式 7：双层羽翼加速星环
			for r_i in 3:
				_ring(Vector2(e.p) + Vector2(0.0, 26.0), 14 if finale else 10, 135.0 + float(r_i) * 30.0, e.ai_t + float(r_i) * 0.24, {"style":"petal", "accel":62.0, "delay":float(r_i) * 0.26})
		7:
			# 招式 8：全翼浪潮弧线交响（从左翼扫向右翼的波浪弹帘）
			for ei in emitters.size():
				var ep: Vector2 = emitters[ei]
				var sweep := (float(ei) - 2.5) * 0.12
				_fan(ep, Vector2.DOWN.rotated(sweep), 3 if finale else 2, 0.18, 225.0, 12.0, {"style":"petal", "turn_rate":-0.22 if ei % 2 == 0 else 0.22, "delay":float(ei) * 0.11})

func _chrono_attack(e: Dictionary, pat: int, dir: Vector2) -> void:
	var in_stasis := String(e.get("chrono_phase", "hyper")) == "stasis"
	var pylons_c := _chrono_pylons(e)
	match pat:
		0:
			# 招式 1：十二时辰星盘辐射（右侧巨型表盘发出快慢双层时针弹幕）
			_ring(e.p, 12, 235.0, e.ai_t, {"style":"lance"})
			_ring(e.p, 12, 152.0, e.ai_t + PI / 12.0, {"style":"petal", "delay":0.28})
		1:
			# 招式 2：时停悬空转向阵列（上下方碑同步布阵，滞空后金线锁向急射）
			for cp in [pylons_c[0], Vector2(e.p), pylons_c[1]]:
				for k in 4:
					var ang := PI * 0.65 + float(k) * (PI * 0.70 / 3.0)
					var d := Vector2.from_angle(ang)
					spawn_enemy_bullet(cp + d * 28.0, d * 205.0, 13.0, Display.RED, 6.0, {"style":"lance", "stasis_t":0.72 if in_stasis else 0.48, "stasis_redirect":true})
		2:
			# 招式 3：上下沙漏方碑交叉弧流
			for idx_p in 2:
				var side := -1.0 if idx_p == 0 else 1.0
				var cp: Vector2 = pylons_c[idx_p]
				_fan(cp, cp.direction_to(pilot).rotated(side * -0.14), 5, 0.18, 245.0, 13.0, {"style":"petal", "turn_rate":side * 0.34})
		3:
			# 招式 4：巨型表盘旋转时针光柱扫描
			_rays("molten_cross", e.p, dir.angle() + 0.35, 3, PI / 3.0, 0.85, 1.35)
		4:
			# 招式 5：全壁时空回弹波（碰壁反弹 1 次）
			for cp in [pylons_c[0], pylons_c[1]]:
				_fan(cp, Vector2.LEFT, 5, 0.24, 210.0, 12.0, {"bounces":1, "style":"petal"})
		5:
			# 招式 6：三点追踪裂隙弹
			for cp in [pylons_c[0], Vector2(e.p), pylons_c[1]]:
				_fan(cp, cp.direction_to(pilot), 2, 0.34, 228.0, 13.0, {"style":"homing", "homing_t":0.88})
		6:
			# 招式 7：时钟蓄速三连齐鸣
			for wi in 3:
				for cp in [pylons_c[0], Vector2(e.p), pylons_c[1]]:
					_fan(cp, cp.direction_to(pilot), 2, 0.16, 170.0, 12.0, {"style":"lance", "accel":90.0, "delay":float(wi) * 0.24})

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
	for e in enemies:
		if e.hp <= 0.0:
			continue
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
					var d_len := dv.length()
					if d_len > 0.1 and d_len < 85.0:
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
			var best_ally_d := 360.0
			for ally in enemies:
				if ally.id != e.id and float(ally.hp) > 0.0 and String(ally.kind) in ["sniper", "commander", "boss"]:
					var ad: float = Vector2(e.p).distance_to(Vector2(ally.p))
					if ad < best_ally_d:
						best_ally_d = ad
						escort_target = Vector2(ally.p).lerp(pilot, 0.34)
						has_escort = true
			if has_escort and Vector2(e.p).distance_to(escort_target) > 26.0:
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
			if not obstacles.is_empty() and (remaining_enemy_count() <= 2 or wave_timer >= 30.0) and e.kind in ["scout", "bastion", "sniper", "warden"]:
				desired_v = _detour_velocity(e, desired_v, dt)
			for pr in props:
				if String(pr.get("kind", "")) == "decoy_beacon" and float(pr.get("active_t", 0.0)) > 0.0 and Vector2(e.p).distance_to(Vector2(pr.p)) <= 230.0:
					desired_v = Vector2(e.p).direction_to(Vector2(pr.p)) * e.speed
					break
		e.p = push_out_of_obstacles(e.p + desired_v * dt * eff_slow_mult, float(e.radius))
		# 敌机冲撞危险炸药桶也会磨损其耐久（静默磨损避免 60Hz 擦碰触发高频哒哒音效）
		for pi in range(props.size() - 1, -1, -1):
			var pr_b: Dictionary = props[pi]
			if String(pr_b.get("kind", "")) == "barrel_tnt" and float(pr_b.get("fuse_t", 0.0)) <= 0.0 and Vector2(e.p).distance_to(Vector2(pr_b.p)) < float(e.radius) + float(pr_b.radius):
				damage_prop(pi, 20.0 * dt, Vector2(pr_b.p), false, true)
				break
		# 接触伤害（以胸口核心点精准判定）
		if invuln <= 0 and e.kind != "courier" and e.p.distance_to(player_core_pos()) < float(e.radius) + CORE_HIT_RADIUS + 4.0:
			hurt_player(16.0 * eff_enemy_dmg_mult())

func advance_enemy_shots(dt: float) -> void:
	var to_add := []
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
			s.delay -= dt
			continue
		if float(s.get("stasis_t", 0.0)) > 0.0:
			s.stasis_t = float(s.stasis_t) - dt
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
		if not mirrors.is_empty() and int(s.get("mirror_bounces", 0)) < 2:
			for m in mirrors:
				var hit_m = Geometry2D.segment_intersects_segment(prev_p, s.p, Vector2(m.a), Vector2(m.b))
				if hit_m == null:
					continue
				var mn: Vector2 = m.n
				if s.v.dot(mn) > 0.0:
					mn = -mn
				s.v = s.v.bounce(mn)
				s.p = Vector2(hit_m) + s.v.normalized() * 3.0
				s["mirror_bounces"] = int(s.get("mirror_bounces", 0)) + 1
				if ripples.size() < budget.effective_max_ripples():
					ripples.append({"p": hit_m, "life": 0.16, "max_life": 0.16, "radius": 20.0, "color": Display.CYAN})
				_hit_sparks(hit_m, 3)
				play_sfx("split", 1.30, 80)
				break
		s.life = float(s.life) - dt
		if float(s.split_t) > 0.0:
			s.split_t = float(s.split_t) - dt
			if float(s.split_t) <= 0.0:
				var n: int = maxi(4, int(s.split_n))
				for k in n:
					var d := Vector2.from_angle(TAU * k / n + float(elapsed))
					to_add.append({"p": s.p, "v": d * 215.0, "dmg": 11.0, "col": Display.HOT, "r": 4.8, "opts": {"style": "petal", "life": 3.0}})
				ripples.append({"p": s.p, "life": 0.22, "max_life": 0.22, "radius": 28.0, "color": Display.GOLD})
				enemy_shots.remove_at(i)
				continue
		var hit_wall := not FIELD.has_point(s.p)
		if hit_wall and s.bounces > 0:
			s.bounces -= 1
			if s.p.x <= FIELD.position.x or s.p.x >= FIELD.end.x:
				s.v.x *= -1.0
			if s.p.y <= FIELD.position.y or s.p.y >= FIELD.end.y:
				s.v.y *= -1.0
			s.p = Vector2(s.p).clamp(FIELD.position + Vector2.ONE, FIELD.end - Vector2.ONE)
			hit_wall = false
		if not hit_wall:
			for oi in obstacles.size():
				if obstacles[oi].has_point(s.p):
					_shot_obstacle_hit(oi, prev_p, s.p, s.get("col", s.get("color", Display.RED)))
					hit_wall = true
					break
		if hit_wall or float(s.life) <= 0:
			if s.lava:
				_zone("lava_zone", s.p, 52.0, 3.5)
			enemy_shots.remove_at(i)
			continue
		# 敌方弹幕同样能击中并引爆战场上的炸药桶与液氮桶！
		var hit_barrel := false
		for pi in range(props.size() - 1, -1, -1):
			var pr_e: Dictionary = props[pi]
			if String(pr_e.get("kind", "")) in ["barrel_tnt", "barrel_cryo"] and Vector2(s.p).distance_to(Vector2(pr_e.p)) <= float(s.r) + float(pr_e.radius):
				enemy_shots.remove_at(i)
				damage_prop(pi, maxf(10.0, float(s.dmg)), Vector2(s.p))
				hit_barrel = true
				break
		if hit_barrel:
			continue
		var cpos := player_core_pos()
		if Vector2(s.p).distance_to(cpos) <= float(s.r) + CORE_HIT_RADIUS:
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
					e_n.p = push_out_of_obstacles(Vector2(e_n.p) + (kd if not kd.is_zero_approx() else Vector2.RIGHT) * 72.0, float(e_n.radius))
			if ripples.size() < budget.effective_max_ripples():
				ripples.append({"p": pilot, "life": 0.36, "max_life": 0.36, "radius": 140.0, "color": Display.CYAN})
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
	draw_string(font, p, value, HORIZONTAL_ALIGNMENT_CENTER if w > 0 else HORIZONTAL_ALIGNMENT_LEFT, w, size, color)

# 建筑图层始终在机关、弹道和角色之下，沿用战场的震屏变换。
func draw_scifi_map(shake_off := Vector2.ZERO) -> void:
	var mid := FIELD.get_center()
	var sector_idx := int(theme.code) - 1
	if _cover_layout != obstacles:
		_rebuild_cover_meshes()
	draw_rect(FIELD, theme.floor_a)
	draw_texture_rect(Display._ensure_glow_tex(), FIELD, false, Color(theme.ambient, 0.92))
	_draw_sector_deck(mid)
	Display.contours(self, FIELD, 300 + sector_idx * 17, 0.92, false)
	# 巨型低对比环境编号水印 + 右下角清爽战区标识（避开左上状态栏与左下技能条）
	label(mid + Vector2(-584, 218), theme.code, 206, Color(theme.stencil, 0.085))
	var sec_sub := "CRYO BASIN" if theme.id == "cryo_basin" else ("OCHRE FOUNDRY" if theme.id == "ochre_foundry" else "ASTRAL SANCTUM")
	var right_wall_titan := is_boss_wave(wave) and last_boss_id in ["hive_sovereign", "chrono_monolith"]
	var sec_x := (FIELD.end.x - 418.0) if right_wall_titan else (FIELD.end.x - 246.0)
	draw_string(font, Vector2(sec_x, FIELD.end.y - 36), "SEC-%s  //  %s" % [theme.code, sec_sub], HORIZONTAL_ALIGNMENT_RIGHT, 224, 12, Color(theme.stencil, 0.46))
	_draw_sector_motifs(mid)
	# 首领、镜阵和教学各有专属障碍物，terrain_id 可能仍是上一波的编号。
	if not terrain_name.is_empty() and not tutorial_mode:
		_draw_terrain_landmarks(mid)
	if is_boss_wave(wave) and last_boss_id in ["hive_sovereign", "starfall_seraph", "chrono_monolith"]:
		_draw_titan_stage_floor(mid, last_boss_id)
	if not special_stage.is_empty():
		_draw_special_stage_floor(mid)
	if high_fx:
		for m in motes:
			draw_circle(m.p, m.r, Color(theme.conduit, 0.24))
	draw_rect(FIELD, Color(theme.wall_edge, 0.48), false, 1.6)
	Display.brackets(self, FIELD, theme.wall_edge, 14.0, 2.0)
	_draw_cover()
	_draw_obstacle_hits()
	# 45° 光学反射镜柱（俯视风格化装甲反射晶阵）
	for m in mirrors:
		Roster.draw_mirror(self, m.a, m.b, elapsed, false, shake_off)

# 三大战区各自拥有独立的风格化地坪建筑平面（冰川切面台地 / 重工双通道厂坪 / 八角星穹圣坛）
func _draw_sector_deck(mid: Vector2) -> void:
	match theme.id:
		"cryo_basin":
			# 错层冰川观测台地：锐角冷青切面阶地，视觉轻盈通透
			for side in [-1, 1]:
				var s := float(side)
				var shelf := PackedVector2Array([
					mid + Vector2(-594, -284) * s, mid + Vector2(-148, -284) * s,
					mid + Vector2(-72, -208) * s, mid + Vector2(-248, -32) * s,
					mid + Vector2(-438, -32) * s, mid + Vector2(-516, 46) * s,
					mid + Vector2(-594, 46) * s
				])
				draw_colored_polygon(shelf, Color(theme.floor_b, 0.92))
				var shelf_l := shelf.duplicate(); shelf_l.append(shelf[0])
				draw_polyline(shelf_l, Color(theme.plate_line, 0.88), 1.2)
				var terrace := PackedVector2Array([
					mid + Vector2(-594, 96) * s, mid + Vector2(-462, 96) * s,
					mid + Vector2(-334, 224) * s, mid + Vector2(-108, 224) * s,
					mid + Vector2(-46, 284) * s, mid + Vector2(-594, 284) * s
				])
				draw_colored_polygon(terrace, Color(theme.accent_soft, 0.30))
				var ter_l := terrace.duplicate(); ter_l.append(terrace[0])
				draw_polyline(ter_l, Color(theme.plate_line, 0.78), 1.0)
				for pt in [shelf[2], shelf[4], terrace[2]]:
					Display.crosshair_mark(self, pt, 5.0, Color(theme.stencil, 0.42))
		"ochre_foundry":
			# 重装工业熔炉双通道厂坪：粗犷矩形卸货区 + 中央脊梁压痕 + 温暖炉火余辉
			var spine := Rect2(mid.x - 588, mid.y - 48, 1176, 96)
			draw_rect(spine, Color(theme.floor_b, 0.90))
			draw_line(Vector2(spine.position.x, spine.position.y), Vector2(spine.end.x, spine.position.y), Color(theme.plate_line, 0.92), 1.4)
			draw_line(Vector2(spine.position.x, spine.end.y), Vector2(spine.end.x, spine.end.y), Color(theme.plate_line, 0.92), 1.4)
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					var bay := Rect2(mid + Vector2(sx * 246 - 178, sy * 176 - 86), Vector2(356, 172))
					draw_rect(bay, Color(theme.floor_b, 0.72))
					draw_rect(bay, Color(theme.plate_line, 0.82), false, 1.2)
					draw_rect(Rect2(bay.position.x, bay.position.y if sy < 0 else bay.end.y - 4.0, bay.size.x, 4.0), Color(theme.conduit, 0.24))
					Display.crosshair_mark(self, bay.get_center(), 6.0, Color(theme.stencil, 0.34))
			# 熔炉中心微暖底光
			draw_texture_rect(Display._ensure_glow_tex(), Rect2(mid - Vector2(320, 210), Vector2(640, 420)), false, Color(theme.conduit, 0.14))
		"astral_sanctum":
			# 仪式感八角星穹圣坛：中央双层阶梯八角台地 + 东西仪轨长廊
			for rad_i in [[348.0, 248.0, Color(theme.floor_b, 0.88), 0.92], [238.0, 170.0, Color(theme.accent_soft, 0.36), 0.78]]:
				var oct := PackedVector2Array()
				for k in 8:
					var a := PI * 0.125 + float(k) * PI * 0.25
					oct.append(mid + Vector2(cos(a) * float(rad_i[0]), sin(a) * float(rad_i[1])))
				draw_colored_polygon(oct, rad_i[2])
				var oct_l := oct.duplicate(); oct_l.append(oct[0])
				draw_polyline(oct_l, Color(theme.plate_line, float(rad_i[3])), 1.3, true)
			for side in [-1, 1]:
				var alcove := PackedVector2Array([
					mid + Vector2(592 * side, -162), mid + Vector2(416 * side, -162),
					mid + Vector2(376 * side, -110), mid + Vector2(376 * side, 110),
					mid + Vector2(416 * side, 162), mid + Vector2(592 * side, 162)
				])
				draw_colored_polygon(alcove, Color(theme.floor_b, 0.78))
				var al_l := alcove.duplicate(); al_l.append(alcove[0])
				draw_polyline(al_l, Color(theme.plate_line, 0.82), 1.1)
				Display.diamond(self, mid + Vector2(486 * side, 0), 9.0, Color(theme.wall_trim, 0.38), false)

var _astrolabe_orbits: Array[PackedVector2Array] = []

func _draw_sector_motifs(mid: Vector2) -> void:
	var ink := Color(theme.stencil, 0.30)
	var lines := PackedVector2Array()
	match theme.id:
		"cryo_basin":
			for side in [-1, 1]:
				var start := mid + Vector2(-520, 278) * float(side)
				var run := Vector2(226, -556) * float(side)
				var axis := run.normalized()
				var normal := axis.orthogonal()
				draw_line(start, start + run, Color(theme.shadow, 0.24), 20.0)
				draw_line(start, start + run, Color(theme.accent_soft, 0.34), 14.0)
				for off in [-10, 10]:
					draw_line(start + normal * off, start + run + normal * off, Color(theme.conduit, 0.34), 1.2)
				for i in 7:
					var p := start + run * (0.02 + 0.96 * fposmod(i + elapsed * 0.21, 7.0) / 7.0)
					var wing := p - axis * 6.5
					lines.append_array(PackedVector2Array([wing - normal * 6.5, p, p, wing + normal * 6.5]))
				for i in range(-28, 29):
					var tick := mid + Vector2(i * 20, side * 307)
					lines.append(tick)
					lines.append(tick - Vector2(0, side * (13 if i % 5 == 0 else 5)))
			draw_multiline(lines, Color(theme.conduit, 0.38), 1.3)
			draw_arc(mid, 130, 0, TAU, 80, Color(theme.stencil, 0.22), 1.1, true)
			for q in 4:
				var a := q * PI * 0.5
				draw_arc(mid, 138, a - 0.30, a + 0.30, 14, ink, 1.8, true)
				draw_line(mid + Vector2.from_angle(a) * 118, mid + Vector2.from_angle(a) * 150, ink, 1.2)
		"ochre_foundry":
			for side in [-1, 1]:
				# 纯平低对比厂坪热流导向轨线（严禁黑框/亮壁色，彻底杜绝误判为实心墙体）
				var lane_x := mid.x + float(side) * 476.0
				draw_line(Vector2(lane_x, mid.y - 118.0), Vector2(lane_x, mid.y + 118.0), Color(theme.plate_line, 0.42), 1.2)
				draw_line(Vector2(lane_x + float(side) * 10.0, mid.y - 104.0), Vector2(lane_x + float(side) * 10.0, mid.y + 104.0), Color(theme.conduit, 0.20), 1.0)
				for y_t in range(-96, 100, 32):
					var tp := Vector2(lane_x, mid.y + float(y_t))
					draw_line(tp - Vector2(6.0, 0.0), tp + Vector2(6.0, 0.0), Color(theme.plate_line, 0.36), 1.0)
				var joint := mid + Vector2(0, 234 * side)
				draw_line(joint - Vector2(564, 0), joint + Vector2(564, 0), Color(theme.shadow, 0.36), 2.5)
				draw_line(joint - Vector2(564, 2), joint + Vector2(564, -2), Color(theme.plate_line, 0.55), 1.0)
				for i in range(-11, 12):
					var tip := mid + Vector2(i * 44, 288 * side)
					lines.append_array(PackedVector2Array([tip + Vector2(-14, side * 12), tip, tip, tip + Vector2(14, side * 12)]))
			draw_multiline(lines, Color(theme.hazard, 0.30), 4.0)
		"astral_sanctum":
			if _astrolabe_orbits.is_empty():
				for tilt in [-0.35, 0.35]:
					var orbit := PackedVector2Array()
					for i in 97:
						var pt := Vector2.from_angle(i * TAU / 96.0) * Vector2(522, 192)
						orbit.append(mid + pt.rotated(tilt))
					_astrolabe_orbits.append(orbit)
			for orbit in _astrolabe_orbits:
				draw_polyline(orbit, Color(theme.wall_trim, 0.30), 1.4, true)
			for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var dist := 282.0 if dir.x == 0 else 566.0
				draw_line(mid + dir * 34, mid + dir * dist, ink, 1.2)
				for r in [dist - 20, 164]:
					Display.diamond(self, mid + dir * r, 7, Color(theme.wall_trim, 0.48), false)
			if is_boss_wave(wave):
				var pulse := 0.5 + 0.5 * sin(elapsed * 2.6)
				draw_arc(mid, 180 + 6 * pulse, 0, TAU, 88, Color(theme.conduit, 0.14 + 0.10 * pulse), 5.0, true)
				draw_arc(mid, 174, 0, TAU, 88, Color(theme.wall_trim, 0.32), 1.2, true)

func _draw_terrain_landmarks(mid: Vector2) -> void:
	var ink := Color(theme.stencil, 0.28)
	var accent := Color(theme.conduit, 0.34)
	var lines := PackedVector2Array()
	match terrain_id:
		0: # 双翼掩体堡
			for side in [-1, 1]:
				var lane := Rect2(mid + Vector2(-376, 112 * side - 23), Vector2(752, 46))
				draw_rect(lane, Color(theme.accent_soft, 0.25))
				draw_rect(lane, ink, false, 1.0)
				Display.brackets(self, lane, accent, 14, 2.0)
			Display.crosshair_mark(self, mid, 42, accent)
			Display.brackets(self, Rect2(mid - Vector2(18, 18), Vector2(36, 36)), ink, 7, 1.0)
		1: # 十字断墙街区
			for side in [-1, 1]:
				for gap in [51, 60]:
					var dx := Vector2(gap * side, 0)
					var dy := Vector2(0, gap * side)
					lines.append_array(PackedVector2Array([mid + dx - Vector2(0, 273), mid + dx + Vector2(0, 273),
						mid + dy - Vector2(524, 0), mid + dy + Vector2(524, 0)]))
			Display.brackets(self, Rect2(mid - Vector2(80, 80), Vector2(160, 160)), accent, 20, 2.2)
		2: # 斜向棱镜走廊，导轨与四级错位墙平行
			var slope := Vector2(520, 520 * 62.0 / 160.0)
			for side in [-1, 1]:
				var center := mid + Vector2(0, side * 24)
				draw_line(center - slope, center + slope, ink, 1.4, true)
				for i in range(-3, 4):
					var p := center + slope * (i * 0.25)
					lines.append(p)
					lines.append(p + Vector2(-3, 8) * side)
		3: # 双核环形岛
			for side in [-1, 1]:
				var center := mid + Vector2(210 * side, 0)
				draw_arc(center, 104, 0, TAU, 64, accent, 1.8, true)
				for q in 4:
					var a := q * PI / 2
					draw_arc(center, 116, a - 0.58, a + 0.58, 16, ink, 3.0, true)
		4: # 残垣散柱阵
			var centers := PackedVector2Array()
			for ob in obstacles:
				centers.append(ob.get_center())
				Display.brackets(self, ob.grow(11), accent, 10, 1.5)
			for i in range(1, centers.size()):
				lines.append(centers[i - 1])
				lines.append(centers[i])
				if i >= 2:
					lines.append(centers[i - 2])
					lines.append(centers[i])
		5: # 太极旋臂阵
			for side in [-1, 1]:
				var shift := Vector2(38 * side, 0)
				var start := 0.0 if side > 0 else PI
				draw_arc(mid + shift, 152, start, start + PI, 54, accent, 1.6, true)
				draw_arc(mid - shift, 228, start + PI, start + TAU, 68, ink, 1.6, true)
		6: # 断层的施工槽沿 Z / T / L 整体轮廓外扩
			for block in _cover_shapes:
				draw_polyline(block.bay, ink, 6.0, true)
				draw_polyline(block.bay, Color(theme.shadow, 0.26), 3.0)
		7: # 回字核心井
			var well := PackedVector2Array()
			for i in 8:
				well.append(mid + Vector2.from_angle(PI / 8 + i * PI / 4) * 76)
			draw_colored_polygon(well, Color(theme.shadow, 0.26))
			well.append(well[0])
			draw_polyline(well, ink, 2.0, true)
			for x in range(-60, 61, 10):
				var h := minf(66, 96 - absf(x))
				lines.append(mid + Vector2(x, -h))
				lines.append(mid + Vector2(x, h))
			draw_arc(mid, 86, 0, TAU, 64, Color(theme.hazard, 0.24), 2.0, true)
		8: # 琴键韵律阵
			for i in 6:
				var x := mid.x - 340 + 136 * i
				var side := 1 if i % 2 else -1
				var key := Rect2(x - 29, mid.y - 211 + 43 * side, 58, 422)
				draw_rect(key, Color(theme.accent_soft, 0.26))
				draw_rect(key, ink, false, 1.0)
				for n in 3:
					var y := mid.y - side * (150 - 8 * n)
					lines.append(Vector2(x - 19, y))
					lines.append(Vector2(x + 19, y))
		9: # 星门菱阵
			var dx := Vector2(340, 0)
			var dy := Vector2(0, 210)
			draw_polyline(PackedVector2Array([mid + dx, mid + dy, mid - dx, mid - dy, mid + dx]), ink, 1.6, true)
			draw_rect(Rect2(mid - Vector2(170, 105), Vector2(340, 210)), ink, false, 1.6)
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					lines.append(mid)
					lines.append(mid + Vector2(sx * 170, sy * 105))
			Display.diamond(self, mid, 38, accent, false)
	if not lines.is_empty():
		draw_multiline(lines, ink, 1.0)

# 三大巨型泰坦首领专属战区地坪仪轨（纯低对比战术导轨，绝不伪装为实心墙体）
func _draw_titan_stage_floor(mid: Vector2, bid: String) -> void:
	match bid:
		"hive_sovereign":
			# 登舰甲板对接线 + 右侧巨舰警戒导轨 + 双机库起飞箭头走廊
			var dock_x := FIELD.end.x - 156.0
			draw_line(Vector2(dock_x, FIELD.position.y + 22.0), Vector2(dock_x, FIELD.end.y - 22.0), Color(Display.GOLD, 0.34), 1.6)
			draw_line(Vector2(dock_x - 10.0, FIELD.position.y + 34.0), Vector2(dock_x - 10.0, FIELD.end.y - 34.0), Color(Display.GOLD, 0.16), 1.0)
			Display.stripe_band(self, Rect2(dock_x + 2.0, FIELD.position.y + 26.0, 12.0, FIELD.size.y - 52.0), Color(Display.EF_YELLOW, 0.16), 14.0)
			for side_h in [-1, 1]:
				var lane_y := mid.y + float(side_h) * 175.0
				draw_rect(Rect2(FIELD.position.x + 76.0, lane_y - 24.0, dock_x - FIELD.position.x - 94.0, 48.0), Color(Display.GOLD, 0.045))
				draw_line(Vector2(FIELD.position.x + 76.0, lane_y - 24.0), Vector2(dock_x - 18.0, lane_y - 24.0), Color(Display.GOLD, 0.16), 1.0)
				draw_line(Vector2(FIELD.position.x + 76.0, lane_y + 24.0), Vector2(dock_x - 18.0, lane_y + 24.0), Color(Display.GOLD, 0.16), 1.0)
				for ci in 5:
					var cx := dock_x - 42.0 - fposmod(float(ci) * 116.0 + elapsed * 42.0, 560.0)
					if cx > FIELD.position.x + 96.0:
						draw_polyline(PackedVector2Array([Vector2(cx + 10.0, lane_y - 10.0), Vector2(cx, lane_y), Vector2(cx + 10.0, lane_y + 10.0)]), Color(Display.GOLD, 0.24), 1.5, true)
		"starfall_seraph":
			# 星穹观星廊：纵版弹幕圣域拱环 + 6 轨微光星瀑纵向引导线
			var apex := Vector2(mid.x, FIELD.position.y + 92.0)
			for rr in [210.0, 355.0, 505.0]:
				draw_arc(apex, float(rr), 0.14, PI - 0.14, 64, Color(Display.IRIS, 0.14 if float(rr) < 300.0 else 0.09), 1.4, true)
			for ox in [-360.0, -245.0, -130.0, 130.0, 245.0, 360.0]:
				var gx := mid.x + float(ox)
				draw_line(Vector2(gx, FIELD.position.y + 158.0), Vector2(gx, FIELD.end.y - 34.0), Color(Display.IRIS, 0.085), 1.0)
				Display.diamond(self, Vector2(gx, FIELD.end.y - 44.0), 4.5, Color(Display.GOLD, 0.22), false)
			# 底部机师圣域起跑刻度
			draw_arc(Vector2(mid.x, FIELD.end.y - 100.0), 44.0, 0.0, TAU, 36, Color(Display.GOLD, 0.18), 1.2, true)
		"chrono_monolith":
			# 日晷回廊：以右侧方碑星盘为圆心的巨幅半圆天文地坪刻度
			var dial_c := Vector2(FIELD.end.x - 104.0, mid.y)
			for rr in [248.0, 396.0, 552.0]:
				var a_span := 0.92 if float(rr) < 300.0 else 1.20
				draw_arc(dial_c, float(rr), PI - a_span, PI + a_span, 56, Color(Display.CYAN, 0.15 if float(rr) < 300.0 else 0.09), 1.3, true)
			for hk in range(-4, 5):
				var ha := PI + float(hk) * 0.25
				var p0 := dial_c + Vector2.from_angle(ha) * 190.0
				var p1 := dial_c + Vector2.from_angle(ha) * 545.0
				p1 = p1.clamp(FIELD.position + Vector2(24.0, 24.0), FIELD.end - Vector2(24.0, 24.0))
				draw_line(p0, p1, Color(Display.CYAN, 0.10), 1.0)
				Display.diamond(self, p0, 4.0, Color(Display.EF_YELLOW, 0.22), false)

# 特殊关卡在两侧边台喷涂对应图形。避开主通道，不与实弹、预警线和拾取物争亮度。
func _draw_special_stage_floor(mid: Vector2) -> void:
	var ink := Color(theme.stencil, 0.24)
	var accent := Color(special_stage.get("color", theme.conduit), 0.19)
	for side in [-1, 1]:
		var p := mid + Vector2(side * 549, 0)
		match special_stage.id:
			"mirror_labyrinth":
				for offset in [-12, 0, 12]:
					var top := p + Vector2(offset, -58)
					draw_polyline(PackedVector2Array([top, p + Vector2(offset - side * 25, 0), top + Vector2(0, 116)]), accent, 2.0, true)
			"powder_keg", "blast_workshop":
				var box := Rect2(p - Vector2(24, 47), Vector2(48, 94))
				Display.stripe_band(self, box, accent, 9)
				Display.brackets(self, box.grow(5), ink, 11, 2.0)
			"bounty_blitz", "bounty_hunt":
				draw_arc(p, 27, 0, TAU, 32, accent, 2.0, true)
				Display.crosshair_mark(self, p, 36, ink)
				Display.diamond(self, p, 13, accent, false)
			"laser_grid":
				for n in range(-2, 3):
					draw_line(p + Vector2(-25, n * 14), p + Vector2(25, n * 14), accent, 1.6)
					draw_line(p + Vector2(n * 11, -32), p + Vector2(n * 11, 32), ink)
			"overclock_arena":
				for n in range(-3, 4):
					var half := Vector2(24 - 4 * absi(n), 0)
					var c := p + Vector2(0, n * 12)
					draw_line(c - half, c + half, accent, 6.0)
			"swarm_tide":
				for d in [Vector2(0, -24), Vector2(-14, 0), Vector2(14, 0), Vector2(0, 24)]:
					draw_arc(p + d, 14, PI / 6, TAU + PI / 6, 7, ink, 1.4, true)
			"elite_frenzy":
				for n in range(-1, 2):
					var tip := p + Vector2(0, n * 16 - 7)
					draw_polyline(PackedVector2Array([tip + Vector2(-23, 14), tip, tip + Vector2(23, 14)]), accent, 5.0, true)
			"hyper_rush":
				for n in range(-2, 3):
					var c := p + Vector2(0, 30 * n)
					draw_line(c + Vector2(-18, 24), c + Vector2(18, -24), accent, 3.0, true)
			"titan_phalanx":
				for n in range(-1, 2):
					var c := p + Vector2(0, 47 * n)
					draw_polyline(PackedVector2Array([c + Vector2(19, -18), c + Vector2(19, 8), c + Vector2(0, 18),
						c + Vector2(-19, 8), c + Vector2(-19, -18), c + Vector2(19, -18)]), ink, 2.5, true)

# 只缓存绘制几何。碰撞、寻路和弹道仍使用原来的独立 Rect2。
var _cover_layout: Array = []
var _cover_shapes: Array = []
var _cover_by_index: Array[Dictionary] = []
var _cover_face_marks := PackedVector2Array()
const COVER_FACE := 8.0

func _offset_outline(poly: PackedVector2Array, distance: float) -> PackedVector2Array:
	var rings := Geometry2D.offset_polygon(poly, distance, Geometry2D.JOIN_MITER)
	if rings.is_empty():
		return PackedVector2Array()
	var ring: PackedVector2Array = rings[0]
	ring.append(ring[0])
	return ring

func _rebuild_cover_meshes() -> void:
	_cover_layout = obstacles.duplicate()
	_cover_shapes.clear()
	_cover_by_index.clear()
	_cover_by_index.resize(obstacles.size())
	_cover_face_marks.clear()
	var outlines: Array[PackedVector2Array] = []
	for ob in obstacles:
		var r: Rect2 = ob
		# 仅吸附投影有重叠的邻边，保留 T / Z 型接缝两端外露的部分。
		for other in obstacles:
			var b: Rect2 = other
			if absf(r.end.x - b.position.x) < 2.5 and r.position.y < b.end.y and r.end.y > b.position.y:
				r.end.x = b.position.x
			if absf(r.end.y - b.position.y) < 2.5 and r.position.x < b.end.x and r.end.x > b.position.x:
				r.end.y = b.position.y
		var poly := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		for i in range(outlines.size() - 1, -1, -1):
			var union := Geometry2D.merge_polygons(poly, outlines[i])
			if union.size() == 1:
				poly = union[0]
				outlines.remove_at(i)
		outlines.append(poly)
	for base in outlines:
		if Geometry2D.is_polygon_clockwise(base):
			base.reverse()
		# 在屏幕坐标中，向左的横边为迎光台面下沿，抬升后露出 8px 前壁。
		var roof := base.duplicate()
		var lip := PackedVector2Array()
		for i in base.size():
			var j := (i + 1) % base.size()
			if base[i].x > base[j].x:
				roof[i].y = base[i].y - COVER_FACE
				roof[j].y = base[j].y - COVER_FACE
				var mark := minf(9.0, (base[i].x - base[j].x) * 0.18)
				var left := base[j] + Vector2(4, -4)
				var right := base[i] + Vector2(-4, -4)
				_cover_face_marks.append_array(PackedVector2Array([left, left + Vector2(mark, 0), right, right - Vector2(mark, 0)]))
			elif base[i].x < base[j].x:
				lip.append(base[i] + Vector2(0, 2))
				lip.append(base[j] + Vector2(0, 2))
		var roof_fill := roof.duplicate()
		var crown_rings := Geometry2D.offset_polygon(roof_fill, -4.0, Geometry2D.JOIN_MITER)
		var crown_fill: PackedVector2Array = crown_rings[0] if not crown_rings.is_empty() else PackedVector2Array()
		var frame := _offset_outline(roof_fill, -8.0)
		var bay := _offset_outline(base, 16.0)
		base.append(base[0])
		roof.append(roof[0])
		_cover_shapes.append({"base": base, "roof": roof, "roof_fill": roof_fill, "lip": lip, "crown_fill": crown_fill, "frame": frame, "bay": bay})
		for oi in obstacles.size():
			if Geometry2D.is_point_in_polygon(obstacles[oi].get_center(), base):
				_cover_by_index[oi] = _cover_shapes[-1]

func _draw_cover() -> void:
	# 所有投影先落地，避免后一块的阴影覆盖前一块的屋顶。
	for r in obstacles:
		draw_rect(Rect2(r.position + Vector2(7, 10), r.size), Color(theme.shadow, 0.60))
	for r in obstacles:
		draw_rect(r, theme.wall_side)
	if not _cover_face_marks.is_empty():
		draw_multiline(_cover_face_marks, Color(theme.wall_trim, 0.44), 1.5)
	for block in _cover_shapes:
		draw_colored_polygon(block.roof_fill, theme.wall_fill)
		if not block.crown_fill.is_empty():
			draw_colored_polygon(block.crown_fill, theme.wall_top)
		draw_polyline(block.roof, Color(theme.wall_edge, 0.86), 1.5, true)
		match theme.id:
			"cryo_basin":
				draw_multiline(block.lip, Color(theme.wall_edge, 0.72), 2.2)
			"ochre_foundry":
				draw_multiline(block.lip, Color(theme.conduit, 0.82), 2.2)
			"astral_sanctum":
				if not block.frame.is_empty():
					draw_polyline(block.frame, Color(theme.wall_trim, 0.66), 1.3, true)
	# 构件内的细节保留拼装节奏，只有整体外轮廓发亮。
	for r in obstacles:
		var panel := Rect2(r.position + Vector2(8, 8), r.size - Vector2(16, 16 + COVER_FACE))
		if not panel.has_area():
			continue
		var c := panel.get_center()
		match theme.id:
			"cryo_basin":
				var louvers := PackedVector2Array()
				var horizontal := panel.size.x >= panel.size.y
				var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
				var span := maxf(panel.size.x, panel.size.y)
				var across := minf(panel.size.x, panel.size.y)
				var n := clampi(int(across / 10.0), 1, 5)
				for i in n:
					var offset := (float(i + 1) / (n + 1) - 0.5) * across
					var p := c + axis.orthogonal() * offset
					louvers.append(p - axis * span * 0.44)
					louvers.append(p + axis * span * 0.44)
				draw_multiline(louvers, Color(theme.shadow, 0.42), 2.4)
				draw_multiline(louvers, Color(theme.wall_edge, 0.34), 1.0)
			"ochre_foundry":
				Display.stripe_band(self, panel, Color(theme.wall_trim, 0.28), 10.0)
				for sx in [-1, 1]:
					for sy in [-1, 1]:
						draw_circle(c + panel.size * Vector2(sx, sy) * 0.5, 1.9, Color(theme.hazard, 0.75))
			"astral_sanctum":
				var radius := minf(11.0, minf(panel.size.x, panel.size.y) * 0.38)
				Display.diamond(self, c, radius, theme.wall_trim, false)
				Display.diamond(self, c, radius * 0.42, theme.wall_edge)

func _draw_obstacle_hits() -> void:
	for h in obstacle_hits:
		if h.ob < 0 or h.ob >= _cover_by_index.size():
			continue
		var p: Vector2 = h.p
		var col: Color = h.col
		var fade := clampf(float(h.life) / float(h.max_life), 0.0, 1.0)
		var block := _cover_by_index[h.ob]
		# 将真实着弹点映射到外轮廓的同一段屋檐，在转角处裁短闪光。
		if not block.is_empty():
			var base: PackedVector2Array = block.base
			var roof: PackedVector2Array = block.roof
			var best := INF
			var edge := 0
			for i in range(base.size() - 1):
				var d := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, base[i], base[i + 1]))
				if d < best:
					edge = i
					best = d
			var a := roof[edge]
			var b := roof[edge + 1]
			var center := Geometry2D.get_closest_point_to_segment(p, a, b)
			var delta := a.direction_to(b) * (12.0 + 14.0 * fade)
			var start := Geometry2D.get_closest_point_to_segment(center - delta, a, b)
			var end := Geometry2D.get_closest_point_to_segment(center + delta, a, b)
			draw_line(start, end, Color(col, 0.30 * fade), 6.0)
			draw_line(start, end, Color(col.lightened(0.45), fade), 2.0)
		# 细长的白热火星与圆形敌弹保持不同的轮廓。
		var back := Vector2.UP if h.dir.is_zero_approx() else -Vector2(h.dir).normalized()
		var wing := back.orthogonal() * (5.0 * fade)
		Display.glow(self, p, 10.0 * fade, Color(col, fade))
		draw_line(p - wing, p + wing, Color(col.lightened(0.55), fade), 2.0, true)
		draw_line(p - back * 2, p + back * (12 * fade), Color(1, 1, 1, fade), 1.6, true)

func enemy_telegraph_end(origin: Vector2, dir: Vector2, max_dist: float) -> Vector2:
	return raycast_arena(origin, dir, max_dist)

func _draw_enemy_telegraph(origin: Vector2, dir: Vector2, reach: float, boss: bool) -> void:
	var tip := enemy_telegraph_end(origin, dir, reach)
	var a := 0.35 + 0.45 * absf(sin(elapsed * (24.0 if boss else 26.0)))
	draw_line(origin, tip, Color(Display.IRIS if boss else Display.RED, a * 0.35), 7.0 if boss else 5.0, true)
	draw_line(origin, tip, Color(Display.RED, a), 2.0 if boss else 1.6, true)
	if origin.distance_to(tip) < reach - 0.01:
		Display.glow(self, tip, 8.0, Color("FF163E", a))
		draw_circle(tip, 2.6, Color("FF3251"))
		draw_circle(tip, 1.2, Color("FFE5EA"))

# 巨型铺屏泰坦首领机体绘制（右侧 580px 战舰巨壁 / 顶部 1060px 炽天使翼阵 / 右侧 576px 时轮方碑巨型星盘）
func _draw_titan_colossus(e: Dictionary, flash: bool) -> void:
	var bid := String(e.get("boss_id", ""))
	var p := Vector2(e.p)
	var hr := _titan_hull_rect(e)
	if hr.size.x <= 0.0:
		return
	var mid := FIELD.get_center()
	var ph2 := bool(e.get("phase2", false))
	var is_broken := float(e.get("break_t", 0.0)) > 0.0
	var pulse := 0.5 + 0.5 * sin(elapsed * (12.0 if is_broken else (5.2 if ph2 else 2.8)))
	var hot_fire := (not is_broken) and float(e.get("fire_cd", 1.0)) < 0.42
	match bid:
		"hive_sovereign":
			# 1) 满屏高度右侧装甲轨道母舰主舰体（584px 高，阶梯重甲前缘 + 投影）
			var hull_dark := Color("3A3324") if flash else Color("16181E")
			var hull_mid := Color("594E35") if flash else Color("232732")
			var trim_col := Color("FFF0B8") if flash else (Display.HOT if ph2 else Display.GOLD)
			draw_rect(Rect2(hr.position.x - 16.0, hr.position.y + 8.0, 22.0, hr.size.y - 16.0), Color("05070B", 0.46))
			var body_poly := PackedVector2Array([
				Vector2(hr.end.x, hr.position.y),
				Vector2(hr.position.x + 18.0, hr.position.y),
				Vector2(hr.position.x, hr.position.y + 28.0),
				Vector2(hr.position.x + 8.0, mid.y - 134.0),
				Vector2(hr.position.x - 10.0, mid.y - 98.0),
				Vector2(hr.position.x - 10.0, mid.y + 98.0),
				Vector2(hr.position.x + 8.0, mid.y + 134.0),
				Vector2(hr.position.x, hr.end.y - 28.0),
				Vector2(hr.position.x + 18.0, hr.end.y),
				Vector2(hr.end.x, hr.end.y),
			])
			draw_colored_polygon(body_poly, hull_dark)
			var body_rim := body_poly.duplicate(); body_rim.append(body_poly[0])
			draw_polyline(body_rim, Color(trim_col, 0.78), 2.2, true)
			# 内层装甲肋板与能源龙骨
			draw_rect(Rect2(hr.position.x + 28.0, hr.position.y + 16.0, hr.size.x - 36.0, hr.size.y - 32.0), hull_mid)
			draw_rect(Rect2(hr.position.x + 28.0, hr.position.y + 16.0, hr.size.x - 36.0, hr.size.y - 32.0), Color(trim_col, 0.30), false, 1.2)
			for rib in range(-3, 4):
				var ry := mid.y + float(rib) * 76.0
				draw_line(Vector2(hr.position.x + 10.0, ry), Vector2(hr.end.x - 8.0, ry), Color("3E4452", 0.75), 1.6)
			draw_line(Vector2(p.x + 22.0, hr.position.y + 26.0), Vector2(p.x + 22.0, hr.end.y - 26.0), Color(trim_col, 0.28), 8.0)
			draw_line(Vector2(p.x + 22.0, hr.position.y + 26.0), Vector2(p.x + 22.0, hr.end.y - 26.0), Color(Display.EF_YELLOW, 0.72 + 0.24 * pulse), 2.2)
			# 2) 上下双凹陷护卫机库出击舱（动态琥珀金导引箭头）
			for sy in [-1, 1]:
				var by := mid.y + float(sy) * 175.0
				var bay_r := Rect2(hr.position.x + 4.0, by - 26.0, 42.0, 52.0)
				draw_rect(bay_r, Color("0A0C10"))
				draw_rect(bay_r, Color(Display.EF_YELLOW, 0.65), false, 1.6)
				for ck in 3:
					var cx := bay_r.end.x - 8.0 - fposmod(float(ck) * 12.0 + elapsed * 34.0, 34.0)
					draw_polyline(PackedVector2Array([Vector2(cx + 6.0, by - 9.0), Vector2(cx, by), Vector2(cx + 6.0, by + 9.0)]), Color(Display.EF_YELLOW, 0.75), 1.8, true)
			# 3) 四门舷侧联装炮台（射击前炽白蓄能预警）
			for pt in _hive_ports(e):
				var tr := Rect2(pt.x - 10.0, pt.y - 11.0, 30.0, 22.0)
				draw_rect(tr, Color("1E222B"))
				draw_rect(tr, Color(trim_col, 0.85), false, 1.6)
				draw_rect(Rect2(pt.x - 18.0, pt.y - 5.0, 14.0, 10.0), Color("2D323E"))
				var mcol := Color("FFF6C8") if hot_fire else trim_col
				Display.glow(self, pt + Vector2(-14.0, 0.0), 14.0 if hot_fire else 9.0, mcol)
				draw_circle(pt + Vector2(-14.0, 0.0), 4.6 if hot_fire else 3.4, mcol)
				draw_circle(pt + Vector2(-14.0, 0.0), 2.0, Color.WHITE)
			# 4) 蜂巢护卫存活且未瘫痪时：整面满屏高度黄金六边形偏导力场壁（直观标识 -70% 减伤！）
			if not is_broken and not _hive_guards(e).is_empty():
				var sx := hr.position.x - 18.0
				var shield_pts := PackedVector2Array()
				var steps := 18
				for si in range(steps + 1):
					var t := float(si) / float(steps)
					var sy_w := lerpf(hr.position.y - 8.0, hr.end.y + 8.0, t)
					var bow := sin(t * PI) * 18.0
					shield_pts.append(Vector2(sx - bow, sy_w))
				var fill_pts := shield_pts.duplicate()
				fill_pts.append(Vector2(hr.position.x + 12.0, hr.end.y + 8.0))
				fill_pts.append(Vector2(hr.position.x + 12.0, hr.position.y - 8.0))
				draw_colored_polygon(fill_pts, Color(Display.GOLD, 0.10 + 0.05 * pulse))
				draw_polyline(shield_pts, Color(Display.GOLD, 0.36), 9.0, true)
				draw_polyline(shield_pts, Color(Display.EF_YELLOW, 0.92), 2.6, true)
				for hi in 9:
					var ht := (float(hi) + 0.5) / 9.0
					var hy := lerpf(hr.position.y + 12.0, hr.end.y - 12.0, ht)
					var hx := sx - sin(ht * PI) * 18.0 + 4.0
					var cell := PackedVector2Array()
					for hk in 6:
						cell.append(Vector2(hx, hy) + Vector2.from_angle(float(hk) * TAU / 6.0) * 14.0)
					cell.append(cell[0])
					draw_polyline(cell, Color(Display.EF_YELLOW, 0.38 + 0.18 * pulse), 1.2, true)
			# 5) 中央 100% 弱点核心瞄准框
			Display.brackets(self, Rect2(p - Vector2(66.0, 66.0), Vector2(132.0, 132.0)), Color(Display.EF_YELLOW, 0.52 + 0.25 * pulse), 14.0, 2.0)

		"starfall_seraph":
			# 1) 横跨顶部整屏的千像素机械天使三层光翼 + 宏伟双星穹光环
			var wing_col := Color("FFD6FA") if flash else (Color("FF5AE0") if ph2 else Display.IRIS)
			var gold_col := Color("FFF4CC") if flash else Color("F5D26B")
			var spar_dark := Color("3A2C47") if flash else Color("181426")
			var spar_mid := Color("503C63") if flash else Color("29213D")
			var flap := 0.0 if is_broken else sin(elapsed * (3.4 if ph2 else 2.1)) * 7.0
			# 顶部宏大双星穹光环（轻透圣域光轨，不与密集弹幕争亮度）
			draw_arc(Vector2(p.x, p.y - 32.0), 252.0, 0.18, PI - 0.18, 64, Color(gold_col, 0.08 + 0.06 * pulse), 9.0, true)
			draw_arc(Vector2(p.x, p.y - 32.0), 252.0, 0.18, PI - 0.18, 64, Color(gold_col, 0.38), 1.8, true)
			draw_arc(Vector2(p.x, p.y - 32.0), 212.0, 0.24, PI - 0.24, 52, Color(wing_col, 0.28), 1.4, true)
			# 左右对称三层机械光羽阵（外主翼 485px / 中副翼 350px / 内圣翼 215px）
			for side_s in [-1, 1]:
				var s := float(side_s)
				# 外层巨型主翼
				var outer_w := PackedVector2Array([
					p + Vector2(s * 68.0, -34.0),
					p + Vector2(s * 245.0, -48.0 - flap * 0.4),
					p + Vector2(s * 486.0, -32.0 - flap),
					p + Vector2(s * 444.0, 12.0 - flap * 0.5),
					p + Vector2(s * 288.0, 18.0 + flap * 0.2),
					p + Vector2(s * 96.0, 6.0),
				])
				draw_colored_polygon(outer_w, spar_dark)
				var outer_l := outer_w.duplicate(); outer_l.append(outer_w[0])
				draw_polyline(outer_l, Color(gold_col, 0.85), 2.2, true)
				# 中层光能羽片阵列（5 片发光羽刃）
				for fk in 5:
					var ft := float(fk) / 4.0
					var fx := lerpf(118.0, 428.0, ft)
					var fy := lerpf(4.0, -10.0 - flap * 0.75, ft)
					var blade_len := lerpf(52.0, 34.0, ft)
					var blade := PackedVector2Array([
						p + Vector2(s * (fx - 18.0), fy - 12.0),
						p + Vector2(s * (fx + 26.0), fy - 18.0),
						p + Vector2(s * (fx + 14.0), fy + blade_len),
						p + Vector2(s * (fx - 16.0), fy + blade_len * 0.72),
					])
					draw_colored_polygon(blade, spar_mid)
					var bl_l := blade.duplicate(); bl_l.append(blade[0])
					draw_polyline(bl_l, Color(wing_col, 0.78), 1.6, true)
					draw_line(p + Vector2(s * (fx + 2.0), fy - 10.0), p + Vector2(s * (fx + 4.0), fy + blade_len * 0.82), Color(gold_col, 0.72), 1.5, true)
				# 内层华丽圣盾肩甲翼
				var inner_w := PackedVector2Array([
					p + Vector2(s * 46.0, -32.0),
					p + Vector2(s * 212.0, -18.0),
					p + Vector2(s * 184.0, 30.0),
					p + Vector2(s * 68.0, 34.0),
				])
				draw_colored_polygon(inner_w, Color("221B35") if not flash else Color("4E3E66"))
				var in_l := inner_w.duplicate(); in_l.append(inner_w[0])
				draw_polyline(in_l, Color(gold_col, 0.90), 2.0, true)
			# 2) 六座横铺翼尖发射晶核（清晰指示满屏弹幕发射源；亮金过载态可被集火点爆灌入 +30 失衡！）
			var s_ems_d := _seraph_emitters(e)
			var ov_map: Dictionary = {}
			if float(e.get("seraph_over_t", 0.0)) > 0.0:
				for nd in e.get("seraph_over_nodes", []):
					if bool(nd.get("alive", false)):
						ov_map[int(nd.get("idx", -1))] = nd
			for em_i in s_ems_d.size():
				var em: Vector2 = s_ems_d[em_i]
				if ov_map.has(em_i):
					var nd_d: Dictionary = ov_map[em_i]
					var n_flash := float(nd_d.get("flash", 0.0)) > 0.0
					var n_hp_r := clampf(float(nd_d.hp) / maxf(1.0, float(nd_d.max_hp)), 0.0, 1.0)
					var ov_prog := clampf(float(e.seraph_over_t) / 4.5, 0.0, 1.0)
					var ocol := Color.WHITE if n_flash else Display.EF_YELLOW
					Display.glow(self, em, 28.0 + 6.0 * pulse, Display.EF_YELLOW)
					draw_circle(em, 18.0, Color(Display.EF_YELLOW, 0.22 + 0.12 * pulse))
					draw_arc(em, 22.0, -PI * 0.5, -PI * 0.5 + TAU * ov_prog, 24, Color(Display.GOLD, 0.90), 2.4, true)
					draw_arc(em, 16.0, -PI * 0.5, -PI * 0.5 + TAU * n_hp_r, 20, Color("FF5A7A"), 3.2, true)
					Display.brackets(self, Rect2(em - Vector2(24.0, 24.0), Vector2(48.0, 48.0)), Display.EF_YELLOW, 8.0, 2.0)
					draw_circle(em, 8.5, ocol)
					draw_circle(em, 4.0, Color.WHITE)
				else:
					var ecol := Color("4C4658") if is_broken else (Color("FFF2C4") if hot_fire else wing_col)
					Display.glow(self, em, 6.0 if is_broken else (16.0 if hot_fire else 11.0), ecol)
					draw_arc(em, 11.0, elapsed * 2.5, elapsed * 2.5 + TAU * 0.75, 16, Color(gold_col, 0.35 if is_broken else 1.0), 1.8, true)
					draw_circle(em, 3.2 if is_broken else (5.2 if hot_fire else 4.0), ecol)
					if not is_broken:
						draw_circle(em, 2.2, Color.WHITE)
			# 3) 中央圣核 100% 瞄准菱框
			Display.brackets(self, Rect2(p - Vector2(64.0, 64.0), Vector2(128.0, 128.0)), Color(gold_col, 0.56 + 0.24 * pulse), 13.0, 2.0)

		"chrono_monolith":
			# 1) 盘踞右侧整面天幕的 576px 时轮方尖碑巨壁 + 450px 巨型天文星盘钟面
			var is_stasis := is_broken or String(e.get("chrono_phase", "hyper")) == "stasis"
			var phase_col := Color("FFF4C8") if flash else (Color("707684") if is_broken else (Display.EF_YELLOW if is_stasis else Display.CYAN))
			var wall_dark := Color("2C3440") if flash else Color("11151D")
			var wall_mid := Color("424D5C") if flash else Color("1B2230")
			# 巨型 450px 直径天文钟盘（左侧半球完美嵌入战区内部，绝不溢出右屏边界！）
			var dial_r_outer := 224.0
			var dial_r_mid := 182.0
			var dial_r_inner := 134.0
			draw_arc(p, dial_r_outer, 1.12, TAU - 1.12, 64, Color(phase_col, 0.14 + 0.08 * pulse), 14.0, true)
			draw_arc(p, dial_r_outer, 1.12, TAU - 1.12, 64, Color(phase_col, 0.72), 2.4, true)
			draw_arc(p, dial_r_mid, 1.02, TAU - 1.02, 56, Color(phase_col, 0.42), 1.6, true)
			draw_arc(p, dial_r_inner, 0.86, TAU - 0.86, 44, Color(Display.EF_YELLOW if is_stasis else Color("8CF6FF"), 0.52), 1.8, true)
			# 旋转天文齿轮齿与 12 时辰刻度（凝滞态瞬间锁定！）
			var gear_spin := 0.0 if is_stasis else elapsed * (1.15 if ph2 else 0.72)
			for tk in 16:
				var ta := fposmod(gear_spin + float(tk) * TAU / 16.0, TAU)
				if ta >= 1.14 and ta <= TAU - 1.14:
					var d_vec := Vector2.from_angle(ta)
					var major := tk % 2 == 0
					draw_line(p + d_vec * (dial_r_mid + 4.0), p + d_vec * (dial_r_outer + (8.0 if major else 2.0)), Color(phase_col, 0.78 if major else 0.42), 2.8 if major else 1.5, true)
			# 巨型时钟指针（长分针 + 重时针，向战区左侧优雅扫掠，凝滞态定格泛金！）
			var min_a := PI + sin(elapsed * 0.85) * 0.82 if not is_stasis else PI - 0.36
			var hr_a := PI - cos(elapsed * 0.38) * 0.65 if not is_stasis else PI + 0.42
			var min_tip := (p + Vector2.from_angle(min_a) * 188.0).clamp(FIELD.position + Vector2(20, 20), FIELD.end - Vector2(12, 20))
			var hr_tip := (p + Vector2.from_angle(hr_a) * 132.0).clamp(FIELD.position + Vector2(20, 20), FIELD.end - Vector2(12, 20))
			draw_line(p, min_tip, Color(phase_col, 0.25), 8.0, true)
			draw_line(p, min_tip, Color(phase_col, 0.90), 2.6, true)
			draw_line(p, hr_tip, Color(Display.EF_YELLOW, 0.88), 4.0, true)
			Display.diamond(self, min_tip, 6.0, phase_col, true)
			# 2) 右侧 576px 竖贯黑曜石方尖碑主壁
			draw_rect(Rect2(hr.position.x - 14.0, hr.position.y + 10.0, 20.0, hr.size.y - 20.0), Color("04070D", 0.44))
			var mono_poly := PackedVector2Array([
				Vector2(hr.end.x, hr.position.y),
				Vector2(hr.position.x + 22.0, hr.position.y),
				Vector2(hr.position.x, hr.position.y + 38.0),
				Vector2(hr.position.x + 12.0, mid.y - 120.0),
				Vector2(hr.position.x - 6.0, mid.y),
				Vector2(hr.position.x + 12.0, mid.y + 120.0),
				Vector2(hr.position.x, hr.end.y - 38.0),
				Vector2(hr.position.x + 22.0, hr.end.y),
				Vector2(hr.end.x, hr.end.y),
			])
			draw_colored_polygon(mono_poly, wall_dark)
			var mono_rim := mono_poly.duplicate(); mono_rim.append(mono_poly[0])
			draw_polyline(mono_rim, Color(phase_col, 0.82), 2.2, true)
			draw_rect(Rect2(hr.position.x + 28.0, hr.position.y + 22.0, hr.size.x - 36.0, hr.size.y - 44.0), wall_mid)
			# 3) 上下两座棱晶方尖副塔（与主核双向时流导轨相连）
			for py in _chrono_pylons(e):
				draw_line(p, py, Color(phase_col, 0.28), 7.0, true)
				draw_line(p, py, Color(phase_col, 0.82), 2.0, true)
				var pr := 22.0
				var ob := PackedVector2Array([py + Vector2(0, -pr * 1.25), py + Vector2(pr * 0.88, 0), py + Vector2(0, pr * 1.25), py + Vector2(-pr * 0.88, 0)])
				draw_colored_polygon(ob, Color("0F1B28"))
				var ob_l := ob.duplicate(); ob_l.append(ob[0])
				draw_polyline(ob_l, phase_col, 2.4, true)
				Display.glow(self, py, 16.0 if is_stasis else 10.0, phase_col)
				draw_circle(py, 5.0 if is_stasis else 3.8, Color.WHITE)
			# 4) 中央 100% 弱点核心瞄准框
			Display.brackets(self, Rect2(p - Vector2(66.0, 66.0), Vector2(132.0, 132.0)), Color(phase_col, 0.56 + 0.24 * pulse), 14.0, 2.0)
	# 通用瘫痪过载视觉：暴露核心电弧脉冲与 BREAK 金环
	if is_broken:
		draw_circle(p, 74.0, Color(Display.EF_YELLOW, 0.12 + 0.10 * pulse))
		draw_arc(p, 76.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(float(e.break_t) / maxf(0.1, float(e.break_dur)), 0.0, 1.0), 36, Display.EF_YELLOW, 4.0, true)
		for sk in 6:
			var sa := elapsed * 4.2 + float(sk) * TAU / 6.0
			var sp0 := p + Vector2.from_angle(sa) * 52.0
			var sp1 := p + Vector2.from_angle(sa + 0.18) * 68.0
			var sp2 := p + Vector2.from_angle(sa - 0.08) * 84.0
			draw_polyline(PackedVector2Array([sp0, sp1, sp2]), Color(Display.EF_YELLOW, 0.85), 2.0, true)

func draw_enemy_unit(e: Dictionary) -> void:
	var p: Vector2 = e.p
	var r: float = float(e.radius)
	var flash: bool = float(e.flash) > 0.0
	var ratio: float = clampf(float(e.hp) / maxf(1.0, float(e.max_hp)), 0.0, 1.0)
	if e.kind == "sniper" and float(e.telegraph) > 0.0:
		_draw_enemy_telegraph(p, e.aim_dir, 720.0, false)
	if e.kind == "commander" and float(e.telegraph) > 0.0:
		var t_dir := Vector2.from_angle(float(e.sweep_angle))
		var t_end := raycast_arena(p, t_dir, 920.0)
		var a := 0.35 + 0.45 * absf(sin(elapsed * 26.0))
		draw_line(p, t_end, Color(Display.IRIS, a * 0.35), 8.0, true)
		draw_line(p, t_end, Color(Display.GOLD, a), 2.0, true)
		draw_arc(p, r + 24.0, float(e.sweep_angle), float(e.sweep_angle) + float(e.sweep_dir) * 0.96, 18, Color(Display.GOLD, a * 0.75), 2.0, true)
	if e.kind == "commander" and float(e.sweep_t) > 0.0:
		var s_dir := Vector2.from_angle(float(e.sweep_angle))
		var s_end := raycast_arena(p, s_dir, 920.0)
		draw_line(p, s_end, Color(Display.IRIS, 0.30), 22.0, true)
		draw_line(p, s_end, Color("FF5AE0", 0.90), 9.0, true)
		draw_line(p, s_end, Color.WHITE, 3.2, true)
		Display.glow(self, s_end, 14.0, Display.IRIS)
	if e.kind == "boss" and float(e.telegraph) > 0.0:
		for ang in [-0.30, 0.0, 0.30]:
			_draw_enemy_telegraph(p, e.aim_dir.rotated(ang), 880.0, true)
	if e.kind == "boss" and e.tp_telegraph > 0.0:
		var tprog := clampf(1.0 - float(e.tp_telegraph) / 0.75, 0.0, 1.0)
		var tr_r := lerpf(r * 1.65, r * 0.92, tprog)
		draw_circle(e.tp_target, r * 0.9, Color(e.boss_accent, 0.16 + 0.12 * tprog))
		draw_arc(e.tp_target, tr_r, elapsed * 4.0, elapsed * 4.0 + TAU * 0.78, 36, e.boss_accent, 2.4, true)
		draw_arc(e.tp_target, r * 0.62, -elapsed * 5.0, -elapsed * 5.0 + TAU * 0.65, 24, Color.WHITE, 1.4, true)
		draw_dashed_line(p, e.tp_target, Color(e.boss_accent, 0.48), 2.0, 9.0)
	if e.kind == "boss" and float(e.get("rush_warn", 0.0)) > 0.0:
		# 深渊熔炉「熔核冲撞」0.65s 橙红预警轨道（清晰躲避窗口）
		var rt: Vector2 = e.rush_target
		var rdir := p.direction_to(rt)
		var rside := rdir.orthogonal() * (r * 0.72)
		var rprog := clampf(1.0 - float(e.rush_warn) / 0.65, 0.0, 1.0)
		var lane := PackedVector2Array([p - rside, rt - rside, rt + rside, p + rside])
		draw_colored_polygon(lane, Color("FF5A2A", 0.12 + 0.14 * rprog))
		draw_dashed_line(p - rside, rt - rside, Color("FF7A32", 0.82), 2.0, 10.0)
		draw_dashed_line(p + rside, rt + rside, Color("FF7A32", 0.82), 2.0, 10.0)
		draw_arc(rt, lerpf(r * 1.35, r * 0.75, rprog), 0.0, TAU, 28, Color("FFB84D", 0.88), 2.2, true)
	if e.kind == "boss" and float(e.get("blink_warn", 0.0)) > 0.0:
		# 时律方碑「相位闪现」0.55s 青色菱形落点预警
		var bt: Vector2 = e.blink_target
		var bprog := clampf(1.0 - float(e.blink_warn) / 0.55, 0.0, 1.0)
		var bd_r := lerpf(r * 1.25, r * 0.72, bprog)
		var bdia := PackedVector2Array([bt + Vector2(0, -bd_r), bt + Vector2(bd_r * 0.85, 0), bt + Vector2(0, bd_r), bt + Vector2(-bd_r * 0.85, 0)])
		draw_colored_polygon(bdia, Color(Display.CYAN, 0.14 + 0.12 * bprog))
		bdia.append(bdia[0])
		draw_polyline(bdia, Display.CYAN, 2.2, true)
		draw_dashed_line(p, bt, Color(Display.CYAN, 0.45), 1.8, 8.0)
	if e.kind == "boss" and bool(e.get("titan", false)):
		_draw_titan_colossus(e, flash)
	if e.kind == "boss" and String(e.get("boss_id", "")) == "prism_weaver":
		# 棱镜织网者与伴生折光节点之间的青色减伤光链（直观告诉玩家先打节点破减伤！）
		for nd in _prism_nodes(e):
			var np: Vector2 = nd.p
			draw_line(p, np, Color(Display.CYAN, 0.22), 7.5, true)
			draw_line(p, np, Color("A8FCFF", 0.82), 2.0, true)
			var mid_t := p.lerp(np, fposmod(elapsed * 1.6, 1.0))
			draw_circle(mid_t, 3.2, Color.WHITE)
	elif e.kind == "boss" and String(e.get("boss_id", "")) == "hive_sovereign":
		# 蜂巢母舰与蜂巢护卫之间的琥珀金减伤联结光链（护卫存活时右侧满屏偏导壁 -70% 伤）
		var hgs := _hive_guards(e)
		for g in hgs:
			var gp: Vector2 = g.p
			draw_line(p, gp, Color(Display.GOLD, 0.24), 8.0, true)
			draw_line(p, gp, Color("FFE38A", 0.88), 2.2, true)
			var flow := gp.lerp(p, fposmod(elapsed * 1.8, 1.0))
			draw_circle(flow, 3.6, Color.WHITE)
	elif e.kind == "boss" and String(e.get("boss_id", "")) == "chrono_monolith":
		for anc in _chrono_anchors(e):
			var ap: Vector2 = anc.p
			draw_line(p, ap, Color(Display.CYAN, 0.18), 6.0, true)
			draw_line(p, ap, Color("A8F8FF", 0.72), 1.6, true)
		var is_stasis := String(e.get("chrono_phase", "hyper")) == "stasis"
		var ccol := Display.EF_YELLOW if is_stasis else Display.CYAN
		draw_arc(p, r * 1.40, elapsed * (0.4 if is_stasis else 2.2), elapsed * (0.4 if is_stasis else 2.2) + TAU * 0.82, 36, Color(ccol, 0.75), 2.4, true)
	var col := Display.RED
	if e.kind == "bastion":
		col = Color("FF984F")
	elif e.kind == "sniper":
		col = Display.IRIS
	elif e.kind == "warden":
		col = Display.CYAN
	elif e.kind == "commander":
		col = Color("DA7BFF")
	elif e.kind == "boss":
		col = Color("FF4D88") if e.phase2 else e.boss_accent
	elif e.kind == "prism_node":
		col = Display.CYAN
	elif e.kind == "hive_guard":
		col = Display.GOLD
	elif e.kind == "chrono_anchor":
		col = Display.CYAN
	if flash:
		col = Display.TEXT
	Display.status_particles(self, p, r, e.get("ailments", {}), elapsed)
	var elite_tag := String(e.get("elite", ""))
	if elite_tag != "":
		draw_arc(p, r + 8.5, elapsed * 2.4, elapsed * 2.4 + TAU * 0.72, 24, Color(Display.GOLD, 0.78), 2.0, true)
	if float(e.get("slow_t", 0.0)) > 0.0:
		var deep_frost: bool = float(e.get("slow_mult", 1.0)) <= 0.65
		var fcol: Color = Color("8EE6FF") if deep_frost else Color("6BCBFF")
		draw_circle(p, r + 4.0, Color(fcol, 0.14 if deep_frost else 0.09))
		draw_arc(p, r + 5.0, -elapsed * 1.6, -elapsed * 1.6 + TAU * 0.85, 20, Color(fcol, 0.72), 1.8 if deep_frost else 1.3, true)
		for fk in 4:
			var fa := elapsed * 1.2 + float(fk) * PI * 0.5
			var fp0 := p + Vector2.from_angle(fa) * (r + 2.0)
			var fp1 := p + Vector2.from_angle(fa) * (r + 8.0)
			draw_line(fp0, fp1, Color(fcol, 0.75), 1.5, true)
	Display.glow(self, p, r * 0.95, col)
	var sprite_key := "boss_" + String(e.boss_id) if e.kind == "boss" else String(e.kind)
	var etex := Roster.get_enemy_sprite(sprite_key)
	if etex != null:
		var hover_y := sin(elapsed * (3.2 if e.kind == "boss" else 5.2) + float(e.id % 97)) * (4.0 if e.kind == "boss" else 2.2)
		var draw_p := p + Vector2(0.0, hover_y)
		var flip_x := -1.0 if (e.kind not in ["boss", "commander"] and pilot.x > p.x + 14.0) else 1.0
		var sz := (r * 2.55) if bool(e.get("titan", false)) else ((r * 3.15) if e.kind == "boss" else ((r * 2.95) if e.kind == "commander" else (r * 2.65)))
		var tint := Color(1.9, 1.9, 1.9, 1.0) if flash else (Color(1.15, 0.85, 1.05, 1.0) if (e.kind == "boss" and e.phase2) else Color.WHITE)
		# 悬停底部投影 + Boss 二阶段脉冲环
		draw_set_transform(p + Vector2(0.0, r * 0.92), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, r * 0.95, Color("04070E", 0.52))
		draw_set_transform(Vector2.ZERO)
		if e.kind == "boss":
			var bid: String = String(e.get("boss_id", "overmind"))
			var spin := elapsed * (1.8 if e.phase2 else 0.95)
			draw_arc(draw_p, r * 1.18, spin, spin + TAU * 0.72, 32, Color(col, 0.52), 2.4, true)
			if e.phase2:
				draw_arc(draw_p, r * 1.34, -spin * 1.3, -spin * 1.3 + TAU * 0.55, 28, Color(Display.HOT, 0.60), 2.0, true)
			# 主脑核心：50% 锁血 1.0s 无敌相位屏障六边形
			if bid == "overmind" and float(e.get("phase_invuln", 0.0)) > 0.0:
				var inv_hex := PackedVector2Array()
				for hk in 6:
					inv_hex.append(draw_p + Vector2.from_angle(elapsed * 2.2 + float(hk) * TAU / 6.0) * (r * 1.48))
				draw_colored_polygon(inv_hex, Color(Display.GOLD, 0.14))
				inv_hex.append(inv_hex[0])
				draw_polyline(inv_hex, Display.GOLD, 3.0, true)
			# 深渊熔炉：物理呈现剩余 1..3 层可碎重甲盾片，破层重装期间绘制虚线充能环
			elif bid == "abyss_forge":
				var lay: int = int(e.get("armor_layers", 0))
				for li in lay:
					var base_a := elapsed * 1.1 + float(li) * TAU / 3.0
					var has_sh := float(e.get("shield_hp", 0.0)) > 0.0
					var acol := Color("FF9A3C") if has_sh else Color("FF6432", 0.45)
					draw_arc(draw_p, r * 1.32, base_a - 0.65, base_a + 0.65, 16, acol, 6.0 if has_sh else 2.5, true)
					draw_arc(draw_p, r * 1.37, base_a - 0.55, base_a + 0.55, 14, Color("FFE2A6", 0.85 if has_sh else 0.35), 1.8, true)
				if float(e.get("armor_cd", 0.0)) > 0.0 and lay > 0:
					draw_arc(draw_p, r * 1.44, -elapsed * 3.0, -elapsed * 3.0 + TAU * (1.0 - float(e.armor_cd) / 3.5), 24, Color("FFB84D", 0.78), 2.0, true)
			# 霜穹仲裁者：聚能冰冠蓄力六芒环与打断进度指示
			elif bid == "cryo_arbiter" and float(e.get("charge_t", 0.0)) > 0.0:
				var cprog := clampf(float(e.get("charge_dmg", 0.0)) / maxf(1.0, float(e.max_hp) * 0.08), 0.0, 1.0)
				draw_circle(draw_p, r * 1.46, Color("5AD4FF", 0.14))
				draw_arc(draw_p, r * 1.46, -PI * 0.5, -PI * 0.5 + TAU * cprog, 32, Display.GOLD, 4.2, true)
				for ck in 6:
					var ca := elapsed * 2.4 + float(ck) * TAU / 6.0
					var tip_c := draw_p + Vector2.from_angle(ca) * (r * 1.66)
					var base_c := draw_p + Vector2.from_angle(ca) * (r * 1.24)
					draw_line(base_c, tip_c, Color("B5F2FF", 0.92), 2.8, true)
			# 易伤窗口高亮光环（棱镜织网者破节点 / 霜穹打断冰冠 / 时律破锚点）
			if float(e.get("vuln_t", 0.0)) > 0.0:
				var vp := 0.55 + 0.45 * sin(elapsed * 14.0)
				draw_arc(draw_p, r * 1.42, 0.0, TAU, 32, Color("FF7298", 0.85 * vp), 3.0, true)
		draw_set_transform(draw_p, sin(elapsed * 2.8 + float(e.id % 31)) * 0.04, Vector2(flip_x, 1.0))
		draw_texture_rect(etex, Rect2(Vector2(-sz * 0.5, -sz * 0.5), Vector2(sz, sz)), false, tint)
		draw_set_transform(Vector2.ZERO)
		if e.kind == "warden":
			var sa: float = float(e.shield_angle)
			draw_arc(draw_p, r + 11.0, sa - 1.05, sa + 1.05, 22, Color(Display.CYAN, 0.92), 4.2, true)
			draw_arc(draw_p, r + 14.5, sa - 0.95, sa + 0.95, 18, Color(Color.WHITE, 0.65), 1.4, true)
	elif e.kind == "hive_guard":
		var hg_hex := PackedVector2Array()
		for k in 6:
			hg_hex.append(p + Vector2.from_angle(elapsed * 1.5 + float(k) * TAU / 6.0) * r)
		draw_colored_polygon(hg_hex, Color("2B220F") if not flash else Color.WHITE)
		var hg_o := hg_hex.duplicate(); hg_o.append(hg_hex[0])
		draw_polyline(hg_o, Display.EF_YELLOW, 2.4, true)
		draw_circle(p, r * 0.42, Display.GOLD)
		draw_circle(p, r * 0.18, Color.WHITE)
	elif e.kind == "chrono_anchor":
		var ca_dia := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.82, 0), p + Vector2(0, r), p + Vector2(-r * 0.82, 0)])
		draw_colored_polygon(ca_dia, Color("0F2430") if not flash else Color.WHITE)
		var ca_o := ca_dia.duplicate(); ca_o.append(ca_dia[0])
		draw_polyline(ca_o, Display.CYAN, 2.4, true)
		draw_arc(p, r * 1.25, elapsed * 3.0, elapsed * 3.0 + TAU * 0.72, 20, Color(Display.EF_YELLOW, 0.82), 1.6, true)
		draw_circle(p, 4.5, Color.WHITE)
	elif e.kind == "scout":
		var dir: Vector2 = (pilot - p).normalized()
		var pts := PackedVector2Array([p + dir * r, p + dir.rotated(2.2) * (r * 0.9), p - dir * (r * 0.45), p + dir.rotated(-2.2) * (r * 0.9)])
		draw_colored_polygon(pts, Color("201119"))
		var out := pts.duplicate()
		out.append(pts[0])
		draw_polyline(out, col, 2.2, true)
		draw_circle(p, 5.0, col)
	elif e.kind == "bastion":
		var oct := PackedVector2Array()
		for k in 8:
			oct.append(p + Vector2.from_angle(k * TAU / 8.0 + PI / 8.0) * r)
		draw_colored_polygon(oct, Color("241610"))
		oct.append(oct[0])
		draw_polyline(oct, col, 2.6, true)
		draw_arc(p, r * 0.62, 0, TAU, 24, Color(col, 0.7), 1.8, true)
		draw_circle(p, r * 0.26, col)
	elif e.kind == "prism_node":
		var spin_n := elapsed * 2.6 + float(e.id % 17)
		var dia := PackedVector2Array()
		for k in 4:
			dia.append(p + Vector2.from_angle(spin_n + float(k) * PI * 0.5) * (r * (1.15 if k % 2 == 0 else 0.88)))
		draw_colored_polygon(dia, Color("0A2D3E", 0.92))
		dia.append(dia[0])
		draw_polyline(dia, Color("90FAFF"), 2.4, true)
		draw_arc(p, r + 5.5, -spin_n, -spin_n + TAU * 0.72, 18, Color(Display.CYAN, 0.72), 1.6, true)
		draw_circle(p, 5.2, Color.WHITE)
	elif e.kind == "courier":
		# 黄金赏金运输机（带逃逸倒计时与金光拖尾）
		Display.glow(self, p, r * 1.4, Display.GOLD)
		var ship := PackedVector2Array([p + Vector2(r * 1.15, 0), p + Vector2(-r * 0.85, -r * 0.78), p + Vector2(-r * 0.45, 0), p + Vector2(-r * 0.85, r * 0.78)])
		draw_colored_polygon(ship, Color("3A280A") if not flash else Color.WHITE)
		ship.append(ship[0])
		draw_polyline(ship, Display.GOLD, 2.4, true)
		draw_circle(p, 5.5, Color("FFF4B8"))
		label(Vector2(p.x - 42, p.y + r + 13), "💰 赏金 %.0fs" % ceilf(float(e.get("escape_t", 0.0))), 10, Display.GOLD, 84)
	elif e.kind in ["sniper", "drone"]:
		var dia := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.85, 0), p + Vector2(0, r), p + Vector2(-r * 0.85, 0)])
		draw_colored_polygon(dia, Color("1F122B"))
		dia.append(dia[0])
		draw_polyline(dia, col, 2.2, true)
		draw_circle(p, 5.5, Display.HOT if float(e.telegraph) > 0 else col)
	elif e.kind == "warden":
		var hex := PackedVector2Array()
		for k in 6:
			hex.append(p + Vector2.from_angle(k * TAU / 6.0 + elapsed * 0.5) * r)
		draw_colored_polygon(hex, Color("0F2334"))
		hex.append(hex[0])
		draw_polyline(hex, col, 2.4, true)
		draw_circle(p, r * 0.36, col)
		draw_circle(p, r * 0.16, Color.WHITE)
		# 定向减伤光盾弧（清晰指示受保护面）
		var sa: float = float(e.shield_angle)
		draw_arc(p, r + 9.0, sa - 1.05, sa + 1.05, 22, Color(Display.CYAN, 0.90), 4.2, true)
		draw_arc(p, r + 12.5, sa - 0.95, sa + 0.95, 18, Color(Color.WHITE, 0.65), 1.4, true)
	elif e.kind == "boss":
		var spin := elapsed * (1.8 if e.phase2 else 0.95)
		draw_circle(p, r, Color("220E2E"))
		for k in 6:
			var a0 := spin + k * TAU / 6.0 + 0.08
			var a1 := spin + (k + 1) * TAU / 6.0 - 0.08
			draw_arc(p, r, a0, a1, 14, col, 4.0, true)
			var petal := p + Vector2.from_angle(spin + k * TAU / 6.0) * (r * 0.82)
			draw_circle(petal, 6.0, Display.HOT if e.phase2 else col)
		draw_arc(p, r * 0.64, -spin * 1.3, -spin * 1.3 + TAU * 0.75, 28, Display.CYAN, 2.4, true)
		draw_circle(p, r * 0.34, col)
		draw_circle(p, r * 0.16, Color.WHITE)
	if e.kind not in ["boss", "commander"]:
		var bw := r * 2.0
		var bar := Rect2(p.x - bw * 0.5, p.y - r - 10, bw, 4)
		draw_rect(bar, Color("2A1B22"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), col)
		if float(e.get("shield_max", 0.0)) > 0.0 and float(e.get("shield_hp", 0.0)) > 0.0:
			var sr := clampf(float(e.shield_hp) / float(e.shield_max), 0.0, 1.0)
			draw_rect(Rect2(bar.position.x, bar.position.y - 4.5, bw * sr, 3.0), Display.CYAN)
		if elite_tag != "":
			var etxt: String = String({"swift": "精英·急速", "shielded": "精英·强盾", "splitter": "精英·裂弹"}.get(elite_tag, "精英"))
			var ey_off := 12.0 if float(e.get("shield_max", 0.0)) > 0.0 else 7.0
			label(Vector2(p.x - 36, bar.position.y - ey_off), etxt, 10, Display.GOLD, 72)
		if float(e.get("stun_t", 0.0)) > 0.0:
			for sk in 3:
				var sa := elapsed * 7.5 + sk * TAU / 3.0
				draw_circle(p + Vector2(cos(sa) * 14.0, -r - 14.0 + sin(sa) * 4.5), 3.0, Display.GOLD)

func _draw_stats_button(box: Rect2) -> void:
	var enabled := not tutorial_bench_locked() and tutorial_allows_combat_action("stats")
	var hover := enabled and box.has_point(get_global_mouse_position())
	if enabled:
		var fg := Display.ef_button(self, box, hover, false, "secondary", Display.EF_YELLOW, 5.0)
		label(box.position + Vector2(3.0 if hover else 0.0, box.size.y * 0.5 + 5), "属性 I", 12, fg, box.size.x)
	else:
		draw_rect(box, Display.SURFACE_SUB)
		draw_rect(box, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		label(box.position + Vector2(0, box.size.y * 0.5 + 5), "属性 I", 12, Display.DIM, box.size.x)

# 保留濒死时的 1 HP，下取整避免把不足 25 的生命显示成可支付血契。
func _display_hp() -> int:
	return maxi(1, floori(player_hp)) if player_hp > 0.0 else 0

func _draw_vital_bar(box: Rect2, value: float, maximum: float, threshold: float, color: Color, pulse := 0.0) -> void:
	Display.segmented_bar(self, box, value / maxf(1.0, maximum), color, Color("242426"), 8, threshold, pulse)

func _draw_pilot_ammo_bar() -> void:
	var ax := pilot.x - 24.0
	var ay := pilot.y + 26.5
	var aw := 48.0
	var ah := 5.5
	draw_rect(Rect2(ax - 1.5, ay - 1.0, aw + 3.0, ah + 2.0), Color("0C0C0E", 0.90))
	var reloading := reload_left > 0.0
	var m_prog: float = 1.0 - reload_left / maxf(0.01, reload_duration) if reloading else (ammo - fuel_used / Circuit.SECONDS_PER_ROUND) / maxf(1.0, float(plan.capacity))
	m_prog = clampf(m_prog, 0.0, 1.0)
	var low_ammo := (not reloading and m_prog <= 0.25 and surge_free_ammo_t <= 0.0)
	var col := Display.MINT if surge_free_ammo_t > 0.0 else (Display.CYAN if reloading else (Display.RED if (low_ammo and int(elapsed * 10.0) % 2 == 0) else (Color("A78BFA") if plan.laser else Display.GOLD)))
	var segs := 1 if (reloading or plan.laser) else mini(10, maxi(4, int(plan.capacity)))
	Display.segmented_bar(self, Rect2(ax, ay, aw, ah), 1.0 if surge_free_ammo_t > 0.0 else m_prog, col, Color("242426"), segs, -1.0, elapsed if reloading else 0.0)
	if reloading:
		label(Vector2(ax - 8.0, ay - 3.0), "%.1fs" % reload_left, 9, Display.CYAN, aw + 16.0)
	elif surge_free_ammo_t > 0.0:
		label(Vector2(ax - 8.0, ay - 3.0), "∞", 10, Display.MINT, aw + 16.0)

func skill_hud_rect() -> Rect2:
	return Rect2(36, FIELD.end.y - 58, 308, 48)

func _skill_hover_lines() -> Dictionary:
	var info := active_skill_info()
	return {"basic": "[%s] %s · %s" % [String(info.branch).to_upper(), String(info.role), String(info.short)], "oc": String(info.desc)}

func _draw_skill_hover_tooltip(sk_r: Rect2, sk_col: Color) -> void:
	var tip_r := Rect2(sk_r.position.x, sk_r.position.y - 88, 396, 80)
	Display.porcelain_card(self, tip_r, sk_col)
	var info := active_skill_info()
	var lines := _skill_hover_lines()
	label(Vector2(tip_r.position.x + 12, tip_r.position.y + 20), "E · [%s] %s（纯技能独立机制 · 右键/E 释放）" % [String(info.branch).to_upper(), String(info.name)], 11, Display.EF_YELLOW)
	draw_string(font, Vector2(tip_r.position.x + 12, tip_r.position.y + 42), String(lines.basic), HORIZONTAL_ALIGNMENT_LEFT, tip_r.size.x - 24, 11, Display.INK_SLATE)
	draw_string(font, Vector2(tip_r.position.x + 12, tip_r.position.y + 64), String(lines.oc), HORIZONTAL_ALIGNMENT_LEFT, tip_r.size.x - 24, 10, Display.READ_BODY)

func draw_combat_hud() -> void:
	# 终末地纯中性深炭极简双轨顶栏（1px 结构线 + 暖黄焦点）
	draw_rect(Rect2(0, 0, 1280, 56), Color("141416", 0.96))
	draw_line(Vector2(0, 56), Vector2(1280, 56), Color(1.0, 1.0, 1.0, 0.14), 1.0)
	# 左上角机师双轨生命/护甲战术槽（点击或按 I 打开机师实时属性面板）
	var st_r := hud_stats_btn()
	var st_hov := st_r.has_point(get_global_mouse_position())
	var pod_border: Color = Display.RED if armor_break_flash > 0.0 else (Display.EF_YELLOW if st_hov else Color(1.0, 1.0, 1.0, 0.14))
	Display.chamfer_box(self, st_r, Color("242426") if st_hov else Display.PANEL, pod_border, 0.0, 1.3 if st_hov else 1.0, Display.EF_YELLOW if st_hov else char_data.accent)
	# 迷你立绘头像框
	var port_r := Rect2(st_r.position.x + 8, st_r.position.y + 5, 34, 34)
	draw_rect(port_r, Color("101012"))
	draw_rect(port_r, Color(Display.EF_YELLOW if st_hov else Display.CHAMPAGNE, 0.65), false, 1.0)
	var ptex := Roster.get_sprite(char_data)
	if ptex != null:
		draw_texture_rect(ptex, port_r.grow(-2), false)
	else:
		draw_circle(port_r.get_center(), 8.0, char_data.accent)
	# 上轨：青色脱战自动回甲（满甲/回甲中/等待倒计时）
	var vbar_x := st_r.position.x + 48.0
	var vbar_w := 136.0
	var armor_col := Color("76FFEA") if armor_regening else Display.CYAN
	_draw_vital_bar(Rect2(vbar_x, st_r.position.y + 8, vbar_w, 10), player_armor, player_max_armor, 0.80, armor_col, elapsed if armor_regening else 0.0)
	label(Vector2(vbar_x + vbar_w + 6, st_r.position.y + 18), "甲 %d/%d" % [ceili(player_armor), roundi(player_max_armor)], 11, armor_col)
	# 下轨：猩红核心生命条
	_draw_vital_bar(Rect2(vbar_x, st_r.position.y + 25, vbar_w, 10), player_hp, player_max_hp, 0.50, Display.RED, 0.0)
	label(Vector2(vbar_x + vbar_w + 6, st_r.position.y + 35), "血 %d/%d" % [_display_hp(), roundi(player_max_hp)], 11, Color("FF8A9A"))
	# 副状态微条（极简暗炭标签）
	var dash_ready := dash_cd <= 0.01
	if phase == "combat" and not tutorial_mode:
		var bx := 26.0
		var dpill := Rect2(bx, FIELD.position.y + 8.0, 74.0, 20.0)
		var dcol := Display.INK_SLATE if dash_ready else Display.DIM
		draw_rect(dpill, Color("171719", 0.92))
		draw_rect(dpill, Color(1.0, 1.0, 1.0, 0.13), false, 1.0)
		if dash_ready:
			draw_rect(Rect2(dpill.position.x, dpill.position.y, 2.5, dpill.size.y), Display.CYAN)
		label(Vector2(dpill.position.x, dpill.position.y + 14.0), "冲刺 ✓" if dash_ready else "冲刺 %.1fs" % dash_cd, 10, dcol, dpill.size.x)
		bx += dpill.size.x + 6.0
		if armor_regening or armor_regen_wait > 0.0:
			var rpill := Rect2(bx, FIELD.position.y + 8.0, 76.0, 20.0)
			draw_rect(rpill, Color("171719", 0.92))
			draw_rect(rpill, armor_col, false, 1.0)
			label(Vector2(rpill.position.x, rpill.position.y + 14.0), "◇ 回甲中" if armor_regening else "回甲 %.1fs" % armor_regen_wait, 10, armor_col, rpill.size.x)
			bx += rpill.size.x + 6.0
		if is_steady_state():
			var sp_r := Rect2(bx, FIELD.position.y + 8.0, 96.0, 20.0)
			draw_rect(sp_r, Color("171719", 0.92))
			draw_rect(Rect2(sp_r.position.x, sp_r.position.y, 2.5, sp_r.size.y), Display.MINT)
			draw_rect(sp_r, Color(1.0, 1.0, 1.0, 0.13), false, 1.0)
			label(Vector2(sp_r.position.x, sp_r.position.y + 14.0), "稳态 +8%伤", 10, Display.MINT, sp_r.size.x)
			bx += sp_r.size.x + 6.0
		if hp_dmg_per_10 > 0.0:
			var tp_txt := "血怒 +%s%%伤" % _buff_number(hp_to_dmg_bonus() * 100.0)
			var tp_w := clampf(font.get_string_size(tp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 18.0, 92.0, 148.0)
			var tp_r := Rect2(bx, FIELD.position.y + 8.0, tp_w, 20.0)
			draw_rect(tp_r, Color("1C1822", 0.92))
			draw_rect(Rect2(tp_r.position.x, tp_r.position.y, 2.5, tp_r.size.y), Display.IRIS)
			draw_rect(tp_r, Color(1.0, 1.0, 1.0, 0.13), false, 1.0)
			label(Vector2(tp_r.position.x, tp_r.position.y + 14.0), tp_txt, 10, Display.IRIS, tp_r.size.x)
			bx += tp_r.size.x + 6.0
		if surge_free_ammo_t > 0.0:
			var sf_r := Rect2(bx, FIELD.position.y + 8.0, 104.0, 20.0)
			draw_rect(sf_r, Display.EF_YELLOW)
			label(Vector2(sf_r.position.x, sf_r.position.y + 14.0), "无限弹 %.1fs" % surge_free_ammo_t, 10, Display.INK_DARK, sf_r.size.x)
			bx += sf_r.size.x + 6.0
		if not special_stage.is_empty():
			var sid := String(special_stage.get("id", ""))
			var ss_col: Color = special_stage.color
			var ss_meta := ""
			if sid == "bounty_blitz":
				var rem_c := 0
				for en in enemies:
					if String(en.get("kind", "")) == "courier" and float(en.hp) > 0.0:
						rem_c += 1
				ss_meta = " | 剩 %d 台" % rem_c if rem_c > 0 else " | 已清空"
			elif sid == "mirror_labyrinth":
				ss_meta = " | 折射+40%"
			elif sid == "laser_grid":
				ss_meta = " | 充能×2"
			elif sid == "overclock_arena":
				ss_meta = " | 充能球无限弹"
			elif sid == "swarm_tide":
				ss_meta = " | 2.5×清屏回弹"
			elif sid == "elite_frenzy":
				ss_meta = " | 掉率×2"
			elif sid == "hyper_rush":
				ss_meta = " | 疾速充能×1.8"
			elif sid == "titan_phalanx":
				ss_meta = " | 盾阵破爆"
			var ss_txt := "◇ %s%s" % [String(special_stage.name), ss_meta]
			var ss_w := clampf(font.get_string_size(ss_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 28.0, 152.0, 260.0)
			var ss_y := FIELD.position.y + (60.0 if (combo_count >= 2 and combo_timer > 0.0) else 12.0)
			var ss_r := Rect2(FIELD.end.x - ss_w - 14.0, ss_y, ss_w, 26.0)
			Display.chamfer_box(self, ss_r, Color("171719", 0.94), Color(1.0, 1.0, 1.0, 0.14), 0.0, 1.0, ss_col)
			label(Vector2(ss_r.position.x + 8.0, ss_r.position.y + 17.5), ss_txt, 11, Display.INK_SLATE, ss_r.size.x - 14.0)
	# 中央波次进度面板 + 万能核心 + 信用点 + 属性 I + 右上角难度等级
	var w_accent: Color = Display.EF_YELLOW if (endless_mode or phase == "shop") else (Display.MINT if phase == "hub" else diff_data.color)
	var w_box := Rect2(492, 8, 256, 40)
	Display.ef_panel(self, w_box, w_accent, false, 72.0, Display.CARD)
	var wave_lbl := "黑市安全屋 | 第 %d 波后" % wave if phase == "shop" else ("整备安全屋 | 第 %d 波后" % wave if phase == "hub" else ("新兵实战引导" if tutorial_mode else (("无尽 WAVE %d | 敌%d" % [wave, remaining_enemy_count()]) if endless_mode else ("WAVE %d/%d | 余敌 %d" % [wave, campaign_max_waves(), remaining_enemy_count()]))))
	label(Vector2(492, 33), wave_lbl, 14, Display.EF_YELLOW if (endless_mode or phase == "shop") else Display.INK_SLATE, 256)
	# 紫色万能核心计数 + 信用点计数器
	if wildcard_cores > 0 or phase == "shop":
		var wc_r := Rect2(780, 10, 88, 36)
		draw_rect(wc_r, Color("1D1924"))
		draw_rect(wc_r, Color(Display.IRIS, 0.72), false, 1.0)
		label(Vector2(780, 33), "✦ %d/%d" % [wildcard_cores, NlForge.WILDCARD_CORE_CAP], 13, Display.IRIS, 88)
	var g_r := Rect2(878, 10, 128, 36)
	draw_rect(g_r, Display.CARD)
	draw_rect(g_r, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	draw_rect(Rect2(g_r.position.x, g_r.position.y, 3.0, g_r.size.y), Display.EF_YELLOW)
	label(Vector2(878, 33), "%d G" % credits, 14, Display.EF_YELLOW, 128)
	# 属性入口 + 最右上角高对比难度标签
	_draw_stats_button(hud_stats_pill_btn())
	var df_r := Rect2(1116, 10, 144, 36)
	draw_rect(df_r, Display.CARD)
	draw_rect(df_r, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	draw_rect(Rect2(df_r.position.x, df_r.position.y, 3.5, df_r.size.y), diff_data.color)
	label(Vector2(1116, 33), diff_data.name, 12, Display.INK_SLATE, 144)
	# 前后双格主动技充能条（终末地暗炭仪 + 暖黄满能标识，绝不反白）
	if phase in ["combat", "hub", "shop"]:
		var sk_r := skill_hud_rect()
		var sk_full := skill_energy >= SKILL_COST_OVERCHARGE - SKILL_EPSILON
		var sk_basic := skill_energy >= SKILL_COST_BASIC - SKILL_EPSILON
		var sk_active := overdrive_t > 0.0 or not pylons.is_empty() or not skill_domes.is_empty() or not skill_vortexes.is_empty()
		var sk_col: Color = Display.EF_YELLOW if (sk_full or (sk_active and last_skill_overcharged)) else (char_data.accent if (sk_basic or sk_active) else Display.DIM)
		draw_rect(sk_r, Color("161618", 0.96))
		draw_rect(sk_r, sk_col if (sk_full or sk_basic) else Color(1.0, 1.0, 1.0, 0.14), false, 1.4 if sk_full else 1.0)
		draw_rect(Rect2(sk_r.position.x, sk_r.position.y, 3.5, sk_r.size.y), sk_col)
		var sk_prog := clampf(skill_energy / SKILL_ENERGY_MAX, 0.0, 1.0)
		var med_c := Vector2(sk_r.position.x + 26.0, sk_r.position.y + 24.0)
		draw_circle(med_c, 16.5, Color("1E1E21"))
		draw_arc(med_c, 16.5, 0.0, TAU, 24, Display.GRID, 2.0, true)
		var p1 := minf(sk_prog, 0.5)
		if p1 > 0.001:
			draw_arc(med_c, 16.5, -PI * 0.5, -PI * 0.5 + TAU * p1, 20, char_data.accent, 2.4, true)
		if sk_prog > 0.501:
			draw_arc(med_c, 16.5, PI * 0.5, PI * 0.5 + TAU * (sk_prog - 0.5), 20, Display.EF_YELLOW, 2.6, true)
		Display.skill_icon(self, String(char_data.get("id", "vanguard")), med_c, 9.5, sk_col if (sk_full or sk_basic or sk_active) else Display.DIM, elapsed)
		var kcap := Rect2(sk_r.position.x + 50.0, sk_r.position.y + 6.0, 20.0, 17.0)
		draw_rect(kcap, sk_col if (sk_full or sk_basic) else Display.CARD)
		label(Vector2(kcap.position.x, kcap.position.y + 12.5), "E", 10, Display.INK_DARK if (sk_full or sk_basic) else Display.DIM, kcap.size.x)
		var sk_info_hud := active_skill_info()
		label(Vector2(sk_r.position.x + 76.0, sk_r.position.y + 19.0), "[%s] %s" % [String(sk_info_hud.branch).to_upper(), String(sk_info_hud.name)], 13, Display.INK_SLATE)
		var st_pill := Rect2(sk_r.end.x - 76.0, sk_r.position.y + 5.0, 66.0, 18.0)
		var st_str := "超载 2/2" if sk_full else ("可放 1/2" if sk_basic else ("激活中" if sk_active else "%.0f%%" % (sk_prog * 100.0)))
		draw_rect(st_pill, Display.EF_YELLOW if sk_full else (Color("2A2616") if sk_basic else Display.CARD))
		if sk_basic and not sk_full:
			draw_rect(st_pill, Display.EF_YELLOW, false, 1.0)
		label(Vector2(st_pill.position.x, st_pill.position.y + 13.0), st_str, 10, Display.INK_DARK if sk_full else (Display.EF_YELLOW if sk_basic else Display.DIM), st_pill.size.x)
		# 前后两格充能条
		var bar_x := sk_r.position.x + 50.0
		var bar_y := sk_r.position.y + 28.0
		var gap_mid := 8.0
		var cell_w := (sk_r.size.x - 60.0 - gap_mid) * 0.5
		var cell_h := 11.0
		for ci in 2:
			var cx := bar_x + float(ci) * (cell_w + gap_mid)
			var cr := Rect2(cx, bar_y, cell_w, cell_h)
			var cfill: float = clampf((skill_energy - float(ci) * 2.0) * 0.5, 0.0, 1.0)
			var ccol: Color = Display.EF_YELLOW if (ci == 1 or sk_full) else char_data.accent
			var is_lit := cfill >= 0.999
			draw_rect(cr, Color("242426"))
			if cfill > 0.01:
				var fw := cell_w * cfill
				draw_rect(Rect2(cx, bar_y, fw, cell_h), Color(ccol, 1.0 if is_lit else 0.78))
		var mid_x := bar_x + cell_w + gap_mid * 0.5
		draw_line(Vector2(mid_x, bar_y - 2.0), Vector2(mid_x, bar_y + cell_h + 2.0), Display.EF_YELLOW if sk_basic else Display.DIM, 1.5)
		if sk_r.has_point(get_global_mouse_position()):
			_draw_skill_hover_tooltip(sk_r, sk_col)
		# 右上角连破计数脉冲条
		if phase == "combat" and combo_count >= 2 and combo_timer > 0.0:
			var cb_r := Rect2(FIELD.end.x - 196, FIELD.position.y + 12, 182, 42)
			var hot := combo_count >= 4
			var cb_col := Display.EF_YELLOW if hot else Display.INK_SLATE
			Display.chamfer_box(self, cb_r, Color("171719", 0.95), Color(1.0, 1.0, 1.0, 0.14), 0.0, 1.0, cb_col)
			label(Vector2(cb_r.position.x + 12, cb_r.position.y + 22), "×%d COMBO" % combo_count, 14, cb_col)
			label(Vector2(cb_r.end.x - 74, cb_r.position.y + 22), "速射+12%" if hot else "连破中", 11, Display.EF_YELLOW if hot else Display.DIM, 64)
			var cb_bar := Rect2(cb_r.position.x + 12, cb_r.end.y - 8, cb_r.size.x - 24, 4.0)
			draw_rect(cb_bar, Display.GRID)
			draw_rect(Rect2(cb_bar.position, Vector2(cb_bar.size.x * clampf(combo_timer / 4.2, 0.0, 1.0), cb_bar.size.y)), cb_col)
	# Boss / 指挥官专属顶栏血条
	for e in enemies:
		if e.kind == "boss":
			var br := Rect2(298, 72, 684, 48)
			var bcol: Color = Color("FF4D78") if e.phase2 else e.boss_accent
			Display.chamfer_box(self, br, Color("161618", 0.96), Color(1.0, 1.0, 1.0, 0.15), 0.0, 1.2, bcol)
			label(Vector2(316, 93), "%s  |  %s" % [e.boss_codename, e.boss_name], 13, Display.INK_SLATE, 276)
			var st_txt := _boss_status(e)
			var is_b_brk := bool(e.get("titan", false)) and float(e.get("break_t", 0.0)) > 0.0
			var st_col := Display.EF_YELLOW if (is_b_brk or float(e.get("charge_t", 0.0)) > 0.0 or float(e.get("phase_invuln", 0.0)) > 0.0 or float(e.get("vuln_t", 0.0)) > 0.0 or float(e.get("seraph_over_t", 0.0)) > 0.0) else Display.CHAMPAGNE_INK
			draw_rect(Rect2(598, 77, 214, 20), Color("2D2812") if is_b_brk else Color("222225"))
			label(Vector2(598, 91), st_txt, 11, st_col, 214)
			label(Vector2(822, 93), "%d / %d" % [ceili(e.hp), roundi(e.max_hp)], 13, Display.EF_YELLOW, 144)
			var fill_r := Rect2(316, 102, 648, 9)
			Display.segmented_bar(self, fill_r, clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0), bcol, Color("242426"), 20)
			if e.boss_id == "overmind" and not e.phase2:
				var hx := fill_r.position.x + fill_r.size.x * 0.5
				draw_line(Vector2(hx, fill_r.position.y - 2.0), Vector2(hx, fill_r.end.y + 2.0), Display.EF_YELLOW, 2.0)
			if bool(e.get("titan", false)):
				# 铺屏巨像专属失衡击破条（蓄满 100% 瘫痪停火 4.5s/6.0s，受击 +50%）
				var brk_r := Rect2(316, 114, 648, 4.5)
				draw_rect(brk_r, Color("1E1E22"))
				if is_b_brk:
					var rem_r := clampf(float(e.break_t) / maxf(0.1, float(e.break_dur)), 0.0, 1.0)
					draw_rect(Rect2(brk_r.position, Vector2(brk_r.size.x * rem_r, brk_r.size.y)), Display.EF_YELLOW)
				elif float(e.get("break_immune_t", 0.0)) > 0.0:
					draw_rect(Rect2(brk_r.position, Vector2(brk_r.size.x * clampf(float(e.break_immune_t) / 2.5, 0.0, 1.0), brk_r.size.y)), Color("5A5D66"))
				else:
					var b_ratio := clampf(float(e.get("break_val", 0.0)) / maxf(1.0, float(e.get("break_max", 100.0))), 0.0, 1.0)
					var b_col := Color("F5A623") if b_ratio < 0.78 else Display.EF_YELLOW
					draw_rect(Rect2(brk_r.position, Vector2(brk_r.size.x * b_ratio, brk_r.size.y)), b_col)
				for bk in range(1, 4):
					var bx := brk_r.position.x + brk_r.size.x * float(bk) * 0.25
					draw_line(Vector2(bx, brk_r.position.y), Vector2(bx, brk_r.end.y), Color("111113"), 1.2)
			else:
				var gauge := float(e.shield_hp) / maxf(1.0, float(e.shield_max))
				var gcol := Display.CYAN
				if float(e.get("charge_t", 0.0)) > 0.0:
					gauge = clampf(float(e.charge_dmg) / maxf(1.0, float(e.max_hp) * 0.08), 0.0, 1.0)
					gcol = Display.EF_YELLOW
				if gauge > 0.001 or float(e.get("charge_t", 0.0)) > 0.0:
					draw_rect(Rect2(316, 114, 648, 3.5), Display.GRID)
					draw_rect(Rect2(316, 114, 648.0 * clampf(gauge, 0.0, 1.0), 3.5), gcol)
		elif e.kind == "commander":
			var cr := Rect2(396, 74, 488, 36)
			Display.chamfer_box(self, cr, Color("161618", 0.95), Color(1.0, 1.0, 1.0, 0.14), 0.0, 1.1, Display.EF_YELLOW)
			label(Vector2(412, 92), "PRISM COMMANDER  |  重装棱镜指挥官", 12, Display.EF_YELLOW)
			label(Vector2(786, 92), "%d / %d" % [ceili(e.hp), roundi(e.max_hp)], 12, Display.INK_SLATE)
			var cfill := Rect2(412, 98, 456, 6)
			Display.segmented_bar(self, cfill, clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0), Display.IRIS, Color("242426"), 14)
			if e.shield_hp > 0:
				draw_rect(Rect2(412, 106, 456.0 * e.shield_hp / e.shield_max, 2.8), Display.CYAN)
	# 横幅提示（终末地暗炭页签提示条）
	if banner_timer > 0.0 and banner_text != "":
		var in_room := phase in ["hub", "shop"]
		var bw := clampf(font.get_string_size(banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13 if in_room else 14).x + 48.0, 280.0, 760.0)
		var by := 66.0 if in_room else (128.0 if (is_boss_wave(wave) or is_midboss_wave(wave)) else 98.0)
		var rect := Rect2(640.0 - bw * 0.5, by, bw, 32.0 if in_room else 34.0)
		Display.ef_panel(self, rect, Display.EF_YELLOW if in_room else Display.CERULEAN, true, 68.0, Display.SURFACE_ELEV)
		label(Vector2(rect.position.x, rect.position.y + (21 if in_room else 22)), banner_text, 13 if in_room else 14, Display.INK_SLATE, rect.size.x)

func draw_reward_overlay() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.88))
	Display.contours(self, Rect2(0, 0, 1280, 720), 2042, 0.75, true)
	Display.section_bar(self, font, 160.0, 1120.0, 114.0, "第 %d 回合清空  |  战利品 3 选 1" % wave, "SUPPLY DROP", Display.EF_YELLOW, 22)
	label(Vector2(160, 148), "选择一项战利品补给（1 / 2 / 3）", 14, Display.DIM)
	var mp := get_global_mouse_position()
	for i in reward_choices.size():
		var item: Dictionary = reward_choices[i]
		var r := reward_card_rect(i)
		var hov := r.has_point(mp)
		var col: Color = item.color
		Display.ef_panel(self, r, Display.EF_YELLOW if hov else col, hov, 74.0, Color("222225") if hov else Display.PANEL, 10.0)
		if hov:
			Display.brackets(self, r.grow(4.0), Display.EF_YELLOW, 12.0, 2.0)
		var rtag := Rect2(r.position.x + 20, r.position.y + 20, 72, 24)
		draw_rect(rtag, Display.EF_YELLOW if hov else Color("242427"))
		draw_rect(rtag, Display.EF_YELLOW if hov else col, false, 1.0)
		label(Vector2(rtag.position.x, rtag.position.y + 16), item.rarity, 12, Display.INK_DARK if hov else col, 72)
		label(Vector2(r.end.x - 52, r.position.y + 36), "键 %d" % (i + 1), 12, Display.EF_YELLOW if hov else Display.DIM)
		label(Vector2(r.position.x + 20, r.position.y + 84), item.title, 20, Display.EF_YELLOW if hov else Display.INK_SLATE)
		label(Vector2(r.position.x + 20, r.position.y + 116), item.subtitle, 14, col)
		draw_line(Vector2(r.position.x + 20, r.position.y + 136), Vector2(r.end.x - 20, r.position.y + 136), Color(1.0, 1.0, 1.0, 0.12), 1.0)
		var notice := Roster.reward_cap_notice(board, blueprints, item, wildcard_cores)
		if notice.badge != "":
			label(Vector2(r.position.x + 98, r.position.y + 36), notice.badge, 11, Display.EF_YELLOW)
		var desc: String = notice.detail if notice.detail != "" else item.desc
		var dy := r.position.y + 166
		var line_s := ""
		for ch in desc:
			line_s += ch
			if font.get_string_size(line_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > r.size.x - 44:
				label(Vector2(r.position.x + 20, dy), line_s, 14, Display.READ_BODY)
				dy += 24
				line_s = ""
		if line_s != "":
			label(Vector2(r.position.x + 20, dy), line_s, 14, Display.READ_BODY)
		var cta := Rect2(r.position.x + 24, r.end.y - 54, r.size.x - 48, 36)
		var fg_r := Display.ef_button(self, cta, hov, false, "primary" if hov else "secondary", Display.EF_YELLOW, 6.0)
		label(Vector2(cta.position.x + (5.0 if hov else 0.0), cta.position.y + 24), "选择此补给", 15, fg_r, cta.size.x)

func draw_intermission_left() -> void:
	draw_rect(Rect2(0, 0, 808, 720), Display.BASE)
	var mp := get_global_mouse_position()
	var box := weapon_button(board.model)
	draw_rect(box, Display.CARD)
	draw_rect(box, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	draw_rect(Rect2(box.position.x, box.position.y, 3.5, box.size.y), Display.EF_YELLOW if plan.laser else Display.MINT)
	label(box.position + Vector2(0, 22), "◇ 星弧 · 专属激光" if plan.laser else "◇ 星弧 · 突击实弹", 13, Display.INK_SLATE, box.size.x)
	_draw_stats_button(intermission_stats_btn())
	var stats_width: float = intermission_stats_btn().position.x - box.end.x
	label(Vector2(box.end.x, 36), "HP %d/%d  |  甲 %d/%d  |  弹匣 %02d/%02d" % [_display_hp(), roundi(player_max_hp), ceili(player_armor), roundi(player_max_armor), ammo, plan.capacity], 12, Display.TEXT, stats_width)
	if not inside:
		var fb := intermission_forge_btn()
		var fhov := fb.has_point(mp)
		var opened := can_use_forge()
		if opened:
			var fg_f := Display.ef_button(self, fb, fhov, false, "secondary", Display.IRIS, 5.0)
			label(fb.position + Vector2(4.0 if fhov else 0.0, 22), "商店制作台 N", 12, fg_f, fb.size.x)
		else:
			draw_rect(fb, Display.SURFACE_SUB)
			draw_rect(fb, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
			label(fb.position + Vector2(0, 22), "🔒 商店开放制作台", 12, Display.DIM, fb.size.x)
	if inside:
		return
	# 核心区 1：超大「即时试射调试舱」（A 骨哑光钛灰框 + 精密光学网格）
	Display.chamfer_box(self, TEST_BAY, Display.FIELD, Display.SOLAR if TEST_BAY.has_point(mp) else Display.BORDER, 0.0, 1.4)
	Display.grid(self, TEST_BAY.grow(-2), 32)
	# 试射舱顶部状态标牌 + 迷你靶场控靶钮（靶机数 / 巡逻开关）
	var bay_tag := Rect2(TEST_BAY.position.x + 12, TEST_BAY.position.y + 10, 188, 24)
	draw_rect(bay_tag, Color("18181A", 0.94))
	draw_rect(bay_tag, Display.BORDER, false, 1.0)
	draw_rect(Rect2(bay_tag.position.x, bay_tag.position.y, 3.0, bay_tag.size.y), Display.SOLAR)
	label(Vector2(bay_tag.position.x, bay_tag.position.y + 16), "试射舱 · WASD/Space/E/左键", 10, Display.PORCELAIN, 188)
	var bc_r := bench_target_count_rect()
	var bc_hov := bc_r.has_point(mp)
	var bc_fg := Display.ef_button(self, bc_r, bc_hov, false, "secondary", Display.EF_YELLOW, 3.0)
	label(Vector2(bc_r.position.x, bc_r.position.y + 16), "靶机:%d" % bench_target_count, 10, bc_fg, bc_r.size.x)
	var bm_r := bench_target_move_rect()
	var bm_hov := bm_r.has_point(mp)
	var bm_fg := Display.ef_button(self, bm_r, bm_hov, bench_targets_move, "tab", Display.EF_YELLOW, 0.0)
	label(Vector2(bm_r.position.x, bm_r.position.y + 16), "巡逻:%s" % ("开" if bench_targets_move else "关"), 10, bm_fg, bm_r.size.x)
	var dps_col := Display.SOLAR if bench_dps > 1.0 else Display.DIM
	var dps_tag := Rect2(TEST_BAY.end.x - 166, TEST_BAY.position.y + 10, 154, 24)
	draw_rect(dps_tag, Color("18181A", 0.94))
	draw_rect(dps_tag, Display.BORDER, false, 1.0)
	draw_rect(Rect2(dps_tag.position.x, dps_tag.position.y, 3.0, dps_tag.size.y), dps_col)
	label(Vector2(dps_tag.position.x, dps_tag.position.y + 16), "实时 DPS  %.1f" % bench_dps, 12, dps_col, 154)
	# 试射舱内迷你战术掩体柱 + 45° 折射镜（方便立刻测试反弹/偏折/索敌绕柱与平行红蓝光反弹合成超强紫光！）
	for ob in obstacles:
		var obr: Rect2 = ob
		draw_rect(Rect2(obr.position + Vector2(4, 6), obr.size), Color("07080A", 0.55))
		draw_rect(obr, Color("1E2228"))
		var top_r := Rect2(obr.position, Vector2(obr.size.x, maxf(6.0, obr.size.y - 6.0)))
		draw_rect(top_r, Color("292E36"))
		draw_rect(top_r.grow(-3.0), Color("323842"))
		draw_rect(top_r, Color(Display.EF_YELLOW, 0.62), false, 1.3)
	for m in mirrors:
		Roster.draw_mirror(self, m.a, m.b, elapsed, true)
	# 空闲时叠加轻柔实时弹道预览（严格裁剪在 TEST_BAY 内，绝不溢出下方卡片）
	if shots.is_empty() and beam_time <= 0.0 and is_instance_valid(panel_node):
		if plan.laser:
			var prev_beam := Beam.new()
			prev_beam.trace(plan, pilot, aim, 1.0, [], [], TEST_BAY, true, 1.0 / 60.0, obstacles, mirrors)
			Display.beam(self, prev_beam.paths, [], 6.5, elapsed, Vector2.ZERO, 1.0, 0.42, prev_beam.reflections)
		else:
			panel_node.sketch_gun(plan)
			var sk_shift := pilot - Vector2(199, 361)
			for pair in panel_node.sketch:
				var p_a: Vector2 = pair[0] + sk_shift
				var p_b: Vector2 = pair[1] + sk_shift
				if TEST_BAY.has_point(p_a) and TEST_BAY.has_point(p_b):
					var scol: Color = Fusion.COLORS.get(pair[2], Display.GOLD if plan.star else Display.MINT)
					draw_line(p_a, p_b, Color(scol, 0.36), 2.0, true)
	# 全息测试靶机与事件场域
	Display.draw_events(self, events, elapsed)
	for dm in skill_domes:
		Display.draw_skill_dome(self, dm.p, float(dm.radius), float(dm.life) / maxf(0.01, float(dm.max_life)), elapsed, bool(dm.overcharged))
	for vx in skill_vortexes:
		Display.draw_skill_vortex(self, pilot, float(vx.radius), float(vx.angle), float(vx.life) / maxf(0.01, float(vx.max_life)), bool(vx.overcharged))
	for e in enemies:
		var ep: Vector2 = e.p
		var fl: bool = float(e.flash) > 0.0
		Display.status_particles(self, ep, float(e.radius), e.get("ailments", {}), elapsed)
		Display.target(self, ep, float(e.radius), 75.0, fl, elapsed)
	# 试射舱内的实时激光/实弹/爆炸/链雷/飘字/技能特效
	for py in pylons:
		Roster.draw_prism_pylon(self, py, elapsed)
	for sl in slash_trails:
		var sa_b: float = clampf(float(sl.life) / maxf(0.01, float(sl.max_life)), 0.0, 1.0)
		var sl_oc_b: bool = bool(sl.get("overcharged", false))
		draw_line(sl.a, sl.b, Color(Display.GOLD if sl_oc_b else Display.RED, sa_b * 0.36), (32.0 if sl_oc_b else 22.0) * sa_b, true)
		draw_line(sl.a, sl.b, Color(Display.RED if sl_oc_b else Display.GOLD, sa_b * 0.90), (11.0 if sl_oc_b else 6.5) * sa_b, true)
		draw_line(sl.a, sl.b, Color(1, 1, 1, sa_b), 2.8 * sa_b, true)
	for burst in bursts:
		var bt: float = float(burst.time) / 0.25
		draw_circle(burst.p, BLAST_RADIUS, Color(Display.GOLD, bt * 0.14))
		draw_arc(burst.p, BLAST_RADIUS * (1.0 - bt * bt), 0, TAU, 36, Color(Display.GOLD, bt * 0.85), 2.2, true)
	if fade_t > 0.0 and not fade_paths.is_empty():
		Display.beam(self, fade_paths, [], fade_width, elapsed, Vector2.ZERO, 1.0, fade_t / 0.16)
	Display.beam(self, beam.paths, beam.contacts, beam_width, beam_time, Vector2.ZERO, 1.0, 1.0, beam.reflections)
	Display.beam_pulls(self, beam.pull_links, elapsed)
	Display.homing_pulls(self, shots, TEST_BAY, elapsed)
	_draw_pylon_beams()
	_draw_player_shots(TEST_BAY, true)
	_draw_sparks()
	for rip in ripples:
		var rf: float = 1.0 - float(rip.life) / float(rip.max_life)
		draw_arc(rip.p, lerpf(6.0, float(rip.radius), rf), 0, TAU, 20, Color(rip.color, (1.0 - rf) * 0.85), 1.8, true)
	for gh in dash_ghosts:
		var ga_b := clampf(float(gh.life) / maxf(0.01, float(gh.max_life)), 0.0, 1.0)
		Roster.draw_character(self, char_data, Vector2(gh.p), float(gh.angle), plan.laser, elapsed, 0.94, 0.0, false, Color(char_data.accent, ga_b * 0.45), false)
	if overdrive_t > 0.0:
		draw_arc(pilot, 32.0 + sin(elapsed * 14.0) * 2.2, elapsed * 3.0, elapsed * 3.0 + TAU * 0.8, 24, Color(Display.MINT, 0.72), 2.0, true)
	Roster.draw_character(self, char_data, pilot, aim.angle(), plan.laser, elapsed, 0.96, cooldown, pilot_moving, Color.WHITE, true)
	_draw_pilot_ammo_bar()
	var pb_x := pilot.x - 24.0
	var pb_y := pilot.y + 34.5
	var sk_full_b := skill_energy >= SKILL_COST_OVERCHARGE - SKILL_EPSILON
	draw_rect(Rect2(pb_x - 1.5, pb_y - 1.0, 51.0, 6.4), Color("0C0C0E", 0.86))
	for pci in 2:
		var pcx := pb_x + float(pci) * 26.0
		var pfill: float = clampf((skill_energy - float(pci) * 2.0) * 0.5, 0.0, 1.0)
		var pcol: Color = Display.EF_YELLOW if (pci == 1 or sk_full_b) else char_data.accent
		draw_rect(Rect2(pcx, pb_y, 22.0, 4.2), Color("242426"))
		if pfill > 0.01:
			draw_rect(Rect2(pcx, pb_y, 22.0 * pfill, 4.2), pcol)
	for pop in popups:
		var pa := clampf(float(pop.life) / maxf(0.01, float(pop.max_life)), 0.0, 1.0)
		draw_string(font, pop.p, String(pop.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(pop.get("size", 11)), Color(pop.color, pa))
	if TEST_BAY.has_point(mp):
		draw_arc(mp, 8.0, 0, TAU, 18, Color(char_data.accent, 0.72), 1.2, true)
		draw_circle(mp, 1.8, Color.WHITE)
	if return_to_tutorial:
		var tip_r := Rect2(TEST_BAY.position.x + 14, TEST_BAY.end.y - 30, TEST_BAY.size.x - 28, 22)
		Display.chamfer_box(self, tip_r, Color("20180C", 0.94), Color(Display.GOLD, 0.80), 6.0, 1.2, Display.GOLD)
		label(Vector2(tip_r.position.x, tip_r.position.y + 15), "① 点右侧闪金芯片装入电路 → ② 按住左键在这里当场试射！ → ③ 点底部绿色按钮返回清场！", 11, Display.GOLD, tip_r.size.x)

	# 核心区 2：A 骨哑光 4 目标智能预测 + 当前共振 + 撤销
	if advisor_brief.is_empty():
		refresh_advisor()
	var acard := Rect2(46, 340, 716, 144)
	Display.chamfer_box(self, acard, Display.PANEL, Display.BORDER, 0.0, 1.2, Display.CHAMPAGNE)
	var res_list: Array = plan.get("resonances", [])
	if res_list.is_empty():
		var alm_hint := "点右侧闪青「✦触发共振」或点右边看全部配方"
		for prog in board.resonance_progress():
			if bool(prog.almost):
				alm_hint = "◇ 差 1 枚凑「%s」：%s" % [String(prog.name), String(prog.need)]
				break
		label(Vector2(60, 366), alm_hint, 11, Display.PORCELAIN)
	else:
		var rx := 60.0
		for r in res_list.slice(0, 3):
			var bonus_pct := roundi(float(r.get("dmg_bonus", 0.0)) * 100.0)
			var txt_r := "◇ %s +%d%%" % [r.name, bonus_pct]
			var rw := float(font.get_string_size(txt_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) + 14.0
			if rx + rw > 534.0:
				break
			draw_rect(Rect2(rx, 350, rw, 22), Display.CARD)
			draw_rect(Rect2(rx, 350, rw, 22), r.color, false, 1.0)
			label(Vector2(rx, 365), txt_r, 11, r.color, rw)
			rx += rw + 6.0
	var rgbtn := res_guide_btn()
	var rghov := rgbtn.has_point(mp)
	var rgfg := Display.ef_button(self, rgbtn, rghov, false, "secondary", Display.CERULEAN, 5.0)
	label(Vector2(rgbtn.position.x + (3.0 if rghov else 0.0), rgbtn.position.y + 18), "羁绊 %d/%d" % [res_list.size(), Circuit.RESONANCE_RECIPES.size()], 11, rgfg, rgbtn.size.x)
	var ubtn := undo_btn()
	var has_undo := not undo_snapshot.is_empty()
	var uhov := has_undo and ubtn.has_point(mp)
	if has_undo:
		var ufg := Display.ef_button(self, ubtn, uhov, false, "secondary", Display.EF_YELLOW, 5.0)
		label(Vector2(ubtn.position.x + (3.0 if uhov else 0.0), ubtn.position.y + 18), "↩ 撤销", 12, ufg if uhov else Display.EF_YELLOW, ubtn.size.x)
	else:
		draw_rect(ubtn, Display.SURFACE_SUB)
		draw_rect(ubtn, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		label(Vector2(ubtn.position.x, ubtn.position.y + 18), "↩ 撤销", 12, Display.DIM, ubtn.size.x)
	# 4 种策略目标智能预测按钮（全员暖黄悬停，零反白）
	var adv_open := is_predict_unlocked()
	var rec_gi := recommended_goal_idx_for_wave(wave + 1)
	var g_cols := [Display.EF_YELLOW, Display.CYAN, Display.IRIS, Display.MINT]
	var g_subs := ["高伤暴击·分裂", "索敌反弹·穿甲", "链雷爆炸·命散", "快换扩容·速射"]
	for gi in Circuit.PREDICT_GOALS.size():
		var gd: Dictionary = Circuit.PREDICT_GOALS[gi]
		var gr := predict_goal_btn(gi)
		var gh := gr.has_point(mp) and adv_open
		var gcol: Color = g_cols[gi] if adv_open else Display.GRID
		var gsel := adv_open and (gi == predict_goal_idx)
		if adv_open:
			var gfg := Display.ef_button(self, gr, gh, false, "secondary", gcol, 5.0)
			if gsel and not gh:
				draw_rect(gr, Display.EF_YELLOW, false, 1.4)
			if gi == rec_gi:
				var rtag := Rect2(gr.end.x - 44, gr.position.y - 8, 42, 15)
				draw_rect(rtag, Display.EF_YELLOW)
				label(Vector2(rtag.position.x, rtag.position.y + 11), "推荐", 9, Display.INK_DARK, rtag.size.x)
			label(Vector2(gr.position.x, gr.position.y + 22), String(gd.label), 13, gfg, gr.size.x)
			label(Vector2(gr.position.x, gr.position.y + 41), g_subs[gi], 10, Color("3A3820") if gh else Display.DIM, gr.size.x)
		else:
			draw_rect(gr, Display.SURFACE_SUB)
			draw_rect(gr, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
			label(Vector2(gr.position.x, gr.position.y + 22), String(gd.label), 13, Display.DIM, gr.size.x)
			label(Vector2(gr.position.x, gr.position.y + 41), "解锁14模块开启", 10, Color("606064"), gr.size.x)
	var next_w_lbl := ("无尽第 %d 波" % (wave + 1)) if endless_mode else ("第 %d/%d 波" % [wave + 1, campaign_max_waves()])
	var rec_name: String = String(Circuit.PREDICT_GOALS[rec_gi].label)
	label(Vector2(60, 464), "下波预告（%s）：%s | 推荐「%s」" % [next_w_lbl, String(advisor_brief.get("threat", "常规敌群")), rec_name], 12, Display.CHAMPAGNE_INK)

	# 仅在触发状态提示或悬停锁定制作台时显示反馈卡，平时彻底留白
	var guide := ""
	if not can_use_forge() and (intermission_forge_btn().has_point(mp) or tip.begins_with("实验制品制作台")):
		guide = "制作台仅在每 3 波黑市安全屋开放"
	elif banner_timer > 0.0 and banner_text == tip and tip != "":
		guide = tip
	if guide != "":
		var tip_card := Rect2(46, 514, 716, 44)
		Display.ef_panel(self, tip_card, Display.EF_YELLOW, false, 64.0, Display.SURFACE_ELEV)
		label(tip_card.position + Vector2(0, 27), guide, 12, Display.CHAMPAGNE_INK, tip_card.size.x)
	# 底部主出击按钮（终末地暖黄主 CTA）
	var nb := next_wave_button()
	var can_go: bool = board.can_fire()
	var nhov := nb.has_point(mp) and can_go
	var tut_ready_go := return_to_tutorial and tutorial.modified_weapon and can_go
	var go_lbl := "返回黑市安全屋  ←" if return_to_shop else ("返回整备安全屋  ←" if return_to_hub else (("★ 改装完成！返回引导战区试射  ←" if tut_ready_go else "返回引导战区  ←") if return_to_tutorial else ("进入第 %d 回合  →" % (wave + 1))))
	if can_go:
		Display.solid_cta(self, nb, nhov or (tut_ready_go and int(elapsed * 4.0) % 2 == 0), Display.EF_YELLOW)
		label(Vector2(nb.position.x + (6.0 if nhov else 0.0), nb.position.y + 33), go_lbl, 15 if tut_ready_go else 17, Display.INK_DARK, nb.size.x)
	else:
		draw_rect(nb, Color("29181A"))
		draw_rect(nb, Display.RED, false, 1.4)
		label(Vector2(nb.position.x, nb.position.y + 33), "电力过载 · 请先减负", 16, Display.RED, nb.size.x)

func draw_end_overlay() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.90))
	var win := (phase == "victory")
	if debrief_report.is_empty():
		build_debrief(win)
	var accent := Display.EF_YELLOW if win else Display.RED
	var card := Rect2(226, 72, 828, 574)
	draw_rect(card, Display.PANEL)
	draw_rect(card, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	Display.tricolor_rule(self, Rect2(card.position.x, card.position.y, card.size.x, 3))
	Display.stripe_band(self, Rect2(card.position.x, card.position.y + 3, card.size.x, 98), Color(1.0, 1.0, 1.0, 0.035), 9.0)
	# 顶部标题 + 六角评级徽章
	label(Vector2(card.position.x + 34, 126), "行动完成 | %s已摧毁" % Roster.BOSS_ARCHETYPES[campaign_boss_id].name if win else "机体过载", 26, accent)
	label(Vector2(card.position.x + 34, 156), "%s   |   %s   |   用时 %.1fs" % [char_data.name, diff_data.name, run_time], 13, Display.DIM)
	var grade: String = String(debrief_report.get("grade", "A"))
	var gcol := Display.EF_YELLOW if grade in ["S+", "S"] else (Display.CYAN if grade == "A" else Display.TEXT)
	var gc := Vector2(card.end.x - 74, 128)
	var ghex := PackedVector2Array()
	for k in 6:
		ghex.append(gc + Vector2.from_angle(elapsed * 0.45 + k * TAU / 6.0) * 34.0)
	draw_colored_polygon(ghex, Color("1A1A1D", 0.96))
	ghex.append(ghex[0])
	draw_polyline(ghex, gcol, 2.0, true)
	draw_arc(gc, 40.0, -elapsed * 0.9, -elapsed * 0.9 + TAU * 0.72, 24, Color(gcol, 0.55), 1.3, true)
	label(Vector2(gc.x - 28, gc.y + 10), grade, 26 if grade.length() <= 1 else 22, gcol, 56)

	# 4 枚终末地遥测看板
	var stats := [
		["抵达回合", "%d / %d" % [wave, campaign_max_waves()], Display.INK_SLATE],
		["总计击破", "%d 台" % kills, Display.CYAN],
		["实时均伤", "%.1f DPS" % float(debrief_report.get("avg_dps", 0.0)), Display.MINT],
		["核心晶体", "+✦ %d" % last_shards_earned, Display.EF_YELLOW]
	]
	for i in 4:
		var tile := Rect2(260 + i * 194, 182, 180, 74)
		var scol: Color = stats[i][2]
		Display.ef_panel(self, tile, scol, false, 44.0, Display.SURFACE_ELEV)
		label(Vector2(tile.position.x, tile.position.y + 24), stats[i][0], 11, Display.DIM, tile.size.x)
		label(Vector2(tile.position.x, tile.position.y + 54), stats[i][1], 18, scol, tile.size.x)

	# 可视化输出构成条（实弹 / 激光 / 主动技）+ ECHO AI 复盘卡片
	var dbox := Rect2(260, 272, 760, 276)
	Display.ef_panel(self, dbox, Display.EF_YELLOW, false, 88.0, Display.SURFACE_ELEV)
	Display.section_bar(self, font, 280.0, 1000.0, 302.0, "战后复盘与伤害构成", "ECHO DEBRIEF", Display.EF_YELLOW, 14)
	var tot_d := maxf(1.0, total_damage)
	var p_pct := clampf(proj_damage / tot_d, 0.0, 1.0)
	var l_pct := clampf(laser_damage / tot_d, 0.0, 1.0)
	var s_pct := clampf(skill_damage / tot_d, 0.0, 1.0)
	var bar_r := Rect2(280, 316, 720, 14)
	draw_rect(bar_r, Color("2A2A2D"))
	var bx := bar_r.position.x
	for seg in [[p_pct, Display.MINT], [l_pct, Display.CYAN], [s_pct, Display.IRIS]]:
		var sw := bar_r.size.x * float(seg[0])
		if sw > 1.0:
			draw_rect(Rect2(bx, bar_r.position.y, sw, bar_r.size.y), seg[1])
			bx += sw
	label(Vector2(280, 348), "■ 实弹 %d%%    ■ 激光 %d%%    ■ 主动技 %d%%    |    总伤 %.0f" % [roundi(p_pct * 100), roundi(l_pct * 100), roundi(s_pct * 100), total_damage], 12, Display.READ_BODY)
	label(Vector2(280, 372), "沙盒遥测：  " + String(debrief_report.get("sandbox_line", "")), 12, Display.DIM)
	draw_line(Vector2(280, 388), Vector2(1000, 388), Color(1.0, 1.0, 1.0, 0.12), 1.0)
	label(Vector2(280, 412), "AI 战术改进建议", 13, Display.EF_YELLOW)
	var iy := 440
	for ins in debrief_report.get("insights", []):
		label(Vector2(288, iy), "▸  " + String(ins), 13, Display.TEXT)
		iy += 28
	if not newly_unlocked_achs.is_empty():
		draw_rect(Rect2(280, 506, 720, 30), Display.CHAMPAGNE_SOFT)
		draw_rect(Rect2(280, 506, 3.0, 30), Display.EF_YELLOW)
		label(Vector2(292, 526), "◆ 本局新解锁成就：" + " / ".join(newly_unlocked_achs), 12, Display.CHAMPAGNE_INK)

	var mp := get_global_mouse_position()
	if win:
		var btns := [["进入无尽过载 (%d+) →" % (campaign_max_waves() + 1), "primary", Display.EF_YELLOW], ["再来一局", "secondary", Display.MINT], ["返回主界面", "secondary", Display.DIM]]
		for i in 3:
			var br := end_button(i)
			var hov := br.has_point(mp)
			var fg_e := Display.ef_button(self, br, hov, false, btns[i][1], btns[i][2], 6.0)
			label(Vector2(br.position.x + (5.0 if hov else 0.0), br.position.y + 29), btns[i][0], 15, fg_e, br.size.x)
	else:
		for i in 2:
			var br := end_button(i)
			var hov := br.has_point(mp)
			var primary := (i == 0)
			var fg_d := Display.ef_button(self, br, hov, false, "primary" if primary else "secondary", Display.EF_YELLOW, 6.0)
			label(Vector2(br.position.x + (5.0 if hov else 0.0), br.position.y + 30), "再来一局" if primary else "返回主界面", 16, fg_d, br.size.x)

func draw_guide_bar(c: CanvasItem) -> void:
	var msg := ""
	var step_tag := ""
	if phase == "combat" and not guide_done.combat:
		step_tag = "引导 1/3"
		msg = "WASD 移动走位 · 左键射击 · R 换弹 · 善用障碍掩体挡住敌人狙击线与弹幕"
	elif phase == "intermission" and not inside and not guide_done.intermission:
		step_tag = "引导 2/3"
		msg = "右侧改完芯片直接在左上试射舱按住左键试枪！下方 4 种智能预测一键换构筑，Q 改整枪"
	elif phase == "intermission" and inside and not guide_done.gun:
		step_tag = "引导 3/3"
		msg = "右侧 12 枚枪械件直接单点一键自动归位（再点卸下，速射/慢射互换），Q 返回弹道板"
	if msg == "":
		return
	var bar := guide_bar_rect()
	Display.ef_panel(c, bar, Display.EF_YELLOW, false, 78.0, Color("171719", 0.96), 6.0)
	var py := bar.position.y + (bar.size.y - 22) * 0.5
	c.draw_rect(Rect2(bar.position.x + 10, py, 74, 22), Display.EF_YELLOW)
	c.draw_string(font, Vector2(bar.position.x + 10, py + 16), step_tag, HORIZONTAL_ALIGNMENT_CENTER, 74, 12, Display.INK_DARK)
	c.draw_string(font, Vector2(bar.position.x + 94, py + 16), msg, HORIZONTAL_ALIGNMENT_LEFT, bar.size.x - 196, 12, Display.TEXT)
	var db := guide_dismiss_btn()
	var hov := db.has_point(get_global_mouse_position())
	var fg_db := Display.ef_button(c, db, hov, false, "secondary", Display.EF_YELLOW, 4.0)
	c.draw_string(font, Vector2(db.position.x, db.position.y + 18), "知道了", HORIZONTAL_ALIGNMENT_CENTER, db.size.x, 12, fg_db)

func draw_stats_overlay(c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.88))
	var card := STATS_CARD
	var st: Dictionary = get_player_stats_snapshot()
	var is_tut_s3: bool = tutorial_mode and tutorial.stage == 3
	if is_tut_s3:
		var tbar := Rect2(268, 16, 744, 36)
		Display.ef_panel(c, tbar, Display.EF_YELLOW, true, 88.0, Display.SURFACE_ELEV)
		c.draw_string(font, Vector2(tbar.position.x, tbar.position.y + 23), "引导 4/6：查看下方暖金「主动技实时解析」与芯片加成，随后按 I / Esc 或点关闭继续！", HORIZONTAL_ALIGNMENT_CENTER, tbar.size.x, 12, Display.INK_SLATE)
	c.draw_rect(card, Display.PANEL)
	c.draw_rect(card, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	Display.tricolor_rule(c, Rect2(card.position.x, card.position.y, card.size.x, 3))
	var mp := get_global_mouse_position()
	var tabs := ["机师属性  &  主动技", "本局已选 Buff（%d 项）" % st.buff_entries.size()]
	for i in 2:
		var tab := stats_tab_btn(i)
		var active := i == stats_tab
		var locked := is_tut_s3 and i == 1
		var hov := not locked and tab.has_point(mp)
		var tfg := Display.ef_button(c, tab, hov, active, "tab", Display.EF_YELLOW, 0.0)
		c.draw_string(font, tab.position + Vector2(0, 22), ("🔒 " if locked else "") + tabs[i], HORIZONTAL_ALIGNMENT_CENTER, tab.size.x, 14, Display.DIM if locked else tfg)
	var wave_desc := ("无尽第 %d 波" % int(st.wave)) if endless_mode else ("第 %d / %d 波" % [int(st.wave), int(st.max_waves)])
	c.draw_string(font, Vector2(card.position.x, 126), "%s  ◇  %s  ◇  %s  ·  %d G  ·  万能核心 ×%d/%d" % [st.char_name, st.diff_name, wave_desc, int(st.credits), int(st.get("wildcard_cores", 0)), NlForge.WILDCARD_CORE_CAP], HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 12, Display.DIM)
	c.draw_line(Vector2(244, 140), Vector2(1036, 140), Display.BORDER, 1.0)
	var cb := stats_close_btn()
	var chov := cb.has_point(mp)
	Display.solid_cta(c, cb, chov, Display.SOLAR)
	c.draw_string(font, cb.position + Vector2(0, 25), "关闭面板  (I / Esc)", HORIZONTAL_ALIGNMENT_CENTER, cb.size.x, 14, Display.INK_DARK)
	if stats_tab == 1:
		_draw_buff_page(c, st)
		return
	# 左栏：B 润瓷白机师体能数据表
	var lbox := Rect2(244, 154, 386, 250)
	Display.porcelain_card(c, lbox, Display.CERULEAN, 36.0)
	c.draw_string(font, Vector2(lbox.position.x + 16, lbox.position.y + 24), "01  机师体能与局内增益", HORIZONTAL_ALIGNMENT_LEFT, 350, 13, Display.INK_SLATE)
	var regen_status := "回甲中" if st.armor_regening else ("剩 %.2fs" % st.armor_regen_wait if st.armor_regen_wait > 0 else "就绪")
	var left_rows := [
		["生命 / 护甲", "HP %d/%d  ·  甲 %d/%d" % [_display_hp(), roundi(st.max_hp), ceili(st.armor), roundi(st.max_armor)], Display.INK_SLATE],
		["回甲等待", "%.2fs  ·  %s" % [st.armor_regen_delay, regen_status], Display.CERULEAN],
		["移动速度", "%d px/s" % roundi(float(st.move_speed)), Display.INK_SLATE],
		["满甲稳态", "激活 (+8%伤/+5%移速)" if st.steady_state_active else "需护甲≥80% 且生命≥50%", Display.MINT if st.steady_state_active else Display.INK_MUTED],
		["耐久转伤（泰坦血怒）", "+%s%% 伤害 (每10耐久+%s%%)" % [_buff_number(st.hp_dmg_bonus_pct), _buff_number(st.hp_dmg_per_10 * 100.0)] if st.hp_dmg_per_10 > 0 else "未获取", Display.IRIS if st.hp_dmg_per_10 > 0 else Display.INK_MUTED],
		["有效伤害倍率", "%d%%" % int(st.damage_mult_pct), Display.CHAMPAGNE_INK],
		["射速 / 蓄能倍率", "%d%%" % int(st.fire_rate_pct), Display.CERULEAN],
		["实际换弹用时", "%.2f s" % float(st.reload_s), Display.INK_SLATE],
		["相位冲刺冷却", "%.2f s" % float(st.dash_cd_s), Display.CERULEAN],
		["主动技双格充能", "%.1f/2格 · 满充%.1fs" % [float(st.get("skill_energy", 4.0)) * 0.5, float(st.skill_cd_s)], Display.CHAMPAGNE_INK if float(st.get("skill_energy", 0.0)) >= 3.99 else Display.IRIS],
		["击破回血（纳米汲取）", "+%.0f HP / 击破" % float(st.lifesteal) if float(st.lifesteal) > 0.0 else "未获取", Display.MINT if float(st.lifesteal) > 0.0 else Display.INK_MUTED],
		["额外核心供电", "+%d W（上限 %d W）" % [int(st.bonus_watts), int(st.limit)], Display.CHAMPAGNE_INK]
	]
	for ri in left_rows.size():
		var ry := lbox.position.y + 54 + ri * 17
		c.draw_string(font, Vector2(lbox.position.x + 16, ry), left_rows[ri][0], HORIZONTAL_ALIGNMENT_LEFT, 146, 12, Display.INK_MUTED)
		c.draw_string(font, Vector2(lbox.position.x + 158, ry), left_rows[ri][1], HORIZONTAL_ALIGNMENT_RIGHT, 204, 12, left_rows[ri][2])
	# 右栏：B 润护眼雾钛武器参数表
	var rbox := Rect2(650, 154, 386, 250)
	Display.porcelain_card(c, rbox, Display.CHAMPAGNE, 36.0)
	c.draw_string(font, Vector2(rbox.position.x + 16, rbox.position.y + 24), "02  当前武装：%s" % String(st.weapon_name), HORIZONTAL_ALIGNMENT_LEFT, 350, 13, Display.INK_SLATE)
	var right_rows := [
		["理论综合 DPS", "%.1f / s" % float(st.eff_dps), Display.CHAMPAGNE_INK],
		["单发伤 / 齐射数", ("持续光束" if plan.laser else "%.1f 伤 × %d 发" % [float(st.shot_dmg), int(st.rays)]), Display.MINT],
		["射击间隔 / 弹匣", "%.2f s  ·  %d 发" % [float(st.interval_s), int(st.capacity)], Display.INK_SLATE],
		["有效射程", "%d px" % int(st.reach_px), Display.CERULEAN],
		["核心供电", "%d / %d W（%s核心）" % [int(st.power), int(st.limit), String(st.core_name)], Display.MINT if int(st.power) <= int(st.limit) else Display.RED],
		["暴击率 / 穿透", "%d%% 暴击  ·  穿透 %d 次" % [int(st.crit_pct), int(st.pierce)], Display.CHAMPAGNE_INK if int(st.crit_pct) > 0 else Display.INK_MUTED],
		["战术特效", "偏折%d · 穿甲%d · 反弹%d · 链雷%d" % [int(plan.get("turn_level", 0)), int(st.armor_pierce), int(st.ricochet), int(st.chain_lightning)], Display.CERULEAN],
		["已获取枪械配件", "%d / %d 件（其余靠掉落/黑市）" % [int(st.owned_gun_parts), int(st.total_gun_parts)], Display.INK_SLATE]
	]
	for ri in right_rows.size():
		var ry := rbox.position.y + 58 + ri * 21
		c.draw_string(font, Vector2(rbox.position.x + 16, ry), right_rows[ri][0], HORIZONTAL_ALIGNMENT_LEFT, 145, 12, Display.INK_MUTED)
		c.draw_string(font, Vector2(rbox.position.x + 158, ry), right_rows[ri][1], HORIZONTAL_ALIGNMENT_RIGHT, 212, 12, right_rows[ri][2])
	var res_arr: Array = st.resonances
	var rnames: Array[String] = []
	for r in res_arr:
		rnames.append("◇" + String(r.name))
	_stats_line(c, rbox.position.x + 16, rbox.end.y - 14, 354, "激活共振：" + (" ".join(rnames) if not rnames.is_empty() else "无（改装串联共振可大幅增伤）"), Display.MINT if not rnames.is_empty() else Display.INK_MUTED, 11)
	# 下栏：B 润暖香槟护眼主动技实时解析卡
	var detail := Rect2(244, 416, 792, 182)
	if is_tut_s3:
		Display.brackets(c, detail.grow(5.0), Display.SOLAR, 14.0, 2.4)
	Display.porcelain_card(c, detail, Display.CHAMPAGNE, 44.0, Display.SURFACE_WARM)
	var ic_c := Vector2(detail.position.x + 28, detail.position.y + 22)
	c.draw_circle(ic_c, 13.0, Color(Display.CHAMPAGNE, 0.22))
	Display.skill_icon(c, String(char_data.get("id", "vanguard")), ic_c, 9.0, Display.CHAMPAGNE_INK, elapsed)
	_stats_line(c, detail.position.x + 50, detail.position.y + 28, 310, "主动技实时解析  ◇  %s" % String(st.skill_name), Display.INK_SLATE, 15)
	var pills := [
		["伤害 ×%.2f" % float(st.skill_dmg_scale), Display.CHAMPAGNE_INK, float(st.skill_dmg_scale) > 1.01],
		["射程 ×%.2f" % float(st.skill_range_scale), Display.CERULEAN, float(st.skill_range_scale) > 1.01],
		["频率 ×%.2f" % float(st.skill_rate_scale), Display.MINT, float(st.skill_rate_scale) > 1.01]
	]
	for pi in 3:
		var pr := Rect2(detail.end.x - 366.0 + float(pi) * 118.0, detail.position.y + 10.0, 108.0, 24.0)
		var active_p: bool = bool(pills[pi][2])
		c.draw_rect(pr, Display.SURFACE_ELEV if active_p else Display.SURFACE_SUB)
		c.draw_rect(pr, pills[pi][1] if active_p else Display.PORCELAIN_BORDER, false, 1.1)
		c.draw_string(font, Vector2(pr.position.x, pr.position.y + 16.5), String(pills[pi][0]), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 11, pills[pi][1] if active_p else Display.INK_MUTED)
	var bcard := Rect2(detail.position.x + 16, detail.position.y + 52, 372, 36)
	var ocard := Rect2(detail.position.x + 404, detail.position.y + 52, 372, 36)
	c.draw_rect(bcard, Display.SURFACE_SUB)
	c.draw_rect(bcard, Display.PORCELAIN_BORDER, false, 1.0)
	c.draw_rect(Rect2(bcard.position.x, bcard.position.y, 3.5, bcard.size.y), Display.CERULEAN)
	c.draw_rect(ocard, Color("2E291E"))
	c.draw_rect(ocard, Color(Display.CHAMPAGNE, 0.72), false, 1.1)
	c.draw_rect(Rect2(ocard.position.x, ocard.position.y, 3.5, ocard.size.y), Display.CHAMPAGNE)
	_stats_line(c, bcard.position.x + 12, bcard.position.y + 23, bcard.size.x - 24, "前格基础：" + String(st.skill_basic_text), Display.INK_SLATE, 12)
	_stats_line(c, ocard.position.x + 12, ocard.position.y + 23, ocard.size.x - 24, "双格超载：" + String(st.skill_overcharge_text), Display.CHAMPAGNE_INK, 12)
	_stats_line(c, detail.position.x + 18, detail.position.y + 110, 420, "继承词条：" + String(st.skill_traits_label), Display.IRIS, 12)
	_stats_line(c, detail.position.x + 450, detail.position.y + 110, 328, CHARGE_RULE, Display.CHAMPAGNE_INK, 11)
	var src_rows: Array[String] = ["", ""]
	for source in st.skill_sources:
		if String(source).begins_with("继承"):
			continue
		var ridx: int = 0 if src_rows[0].length() <= src_rows[1].length() else 1
		var prefix := "芯片加成：" if ridx == 0 else "协同来源："
		src_rows[ridx] += ("   ｜   " if src_rows[ridx] != "" else prefix) + String(source)
	if src_rows[0] == "":
		src_rows[0] = "芯片加成：尚未激活强化（装入加速/重弹/分裂/暴击/穿甲/速射/高速等均可实时强化技能，不触发芯片特效）"
	_stats_line(c, detail.position.x + 18, detail.position.y + 136, 756, src_rows[0], Display.READ_BODY, 12)
	if src_rows[1] != "":
		_stats_line(c, detail.position.x + 18, detail.position.y + 160, 756, src_rows[1], Display.MINT, 12)

func _draw_buff_page(c: CanvasItem, st: Dictionary) -> void:
	var entries: Array = st.buff_entries
	var sums: Dictionary = st.buff_totals
	var summary := "共 %d 次  |  供电 +%dW  |  伤害 +%s%%  |  生命上限 +%d  |  护甲上限 +%d  |  回甲等待 %ss  |  移速 +%s%%" % [
		st.buff_total_picks, int(sums.get("watts", 0)), _buff_number(sums.get("dmg_pct", 0.0)),
		int(sums.get("max_hp", 0)), int(sums.get("max_armor", 0)), _buff_number(sums.get("armor_delay_delta", 0.0)),
		_buff_number(sums.get("move_pct", 0.0))]
	Display.ef_panel(c, Rect2(244, 152, 792, 36), Display.EF_YELLOW, false, 84.0, Display.SURFACE_ELEV)
	c.draw_string(font, Vector2(244, 175), summary, HORIZONTAL_ALIGNMENT_CENTER, 792, 13, Display.CHAMPAGNE_INK)
	if entries.is_empty():
		c.draw_string(font, Vector2(244, 372), "本局还没有选取强化", HORIZONTAL_ALIGNMENT_CENTER, 792, 19, Display.TEXT)
		c.draw_string(font, Vector2(244, 406), "领取战利品或购买黑市强化后，可在这里查看累计效果。", HORIZONTAL_ALIGNMENT_CENTER, 792, 14, Display.DIM)
		return
	var first := stats_buff_page * BUFF_PAGE_SIZE
	for i in mini(BUFF_PAGE_SIZE, entries.size() - first):
		var entry: Dictionary = entries[first + i]
		var box := Rect2(244 + (i % 2) * 406, 200 + (i / 2) * 95, 386, 85)
		var col: Color = entry.color
		Display.ef_panel(c, box, col, false, 56.0, Display.SURFACE_ELEV)
		_stats_line(c, box.position.x + 16, box.position.y + 30, 240, "%s ×%d" % [entry.title, entry.count], col, 16)
		var badge := Rect2(box.end.x - 116, box.position.y + 11, 102, 24)
		c.draw_rect(badge, Color("262629"))
		c.draw_rect(badge, Color(col, 0.65), false, 1.0)
		c.draw_string(font, badge.position + Vector2(0, 17), entry.rarity, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 11, col)
		_stats_line(c, box.position.x + 16, box.position.y + 62, 354, entry.summary, Display.READ_BODY, 13)
	var pages := _buff_pages()
	c.draw_string(font, Vector2(244, 597), "卡面累计  |  实际倍率见机师属性     %d / %d" % [stats_buff_page + 1, pages], HORIZONTAL_ALIGNMENT_CENTER, 792, 11, Display.DIM)
	if pages > 1:
		for forward in [false, true]:
			var btn := stats_buff_page_btn(forward)
			var enabled := stats_buff_page < pages - 1 if forward else stats_buff_page > 0
			var hover := enabled and btn.has_point(get_global_mouse_position())
			if enabled:
				var fg_bp := Display.ef_button(c, btn, hover, false, "secondary", Display.EF_YELLOW, 5.0)
				c.draw_string(font, btn.position + Vector2(0, 24), "下一页 ▶" if forward else "◀ 上一页", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 13, fg_bp)
			else:
				c.draw_rect(btn, Display.SURFACE_SUB)
				c.draw_rect(btn, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
				c.draw_string(font, btn.position + Vector2(0, 24), "下一页 ▶" if forward else "◀ 上一页", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 13, Display.DIM)

func _stats_line(c: CanvasItem, x: float, y: float, width: float, value: String, col: Color, size := 13) -> void:
	while size > 9 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	c.draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)

func _draw_cutout_scrim(c: CanvasItem, hole: Rect2, col: Color) -> void:
	var x0 := clampf(hole.position.x, 0.0, 1280.0)
	var y0 := clampf(hole.position.y, 0.0, 720.0)
	var x1 := clampf(hole.end.x, 0.0, 1280.0)
	var y1 := clampf(hole.end.y, 0.0, 720.0)
	if y0 > 0.0:
		c.draw_rect(Rect2(0.0, 0.0, 1280.0, y0), col)
	if y1 < 720.0:
		c.draw_rect(Rect2(0.0, y1, 1280.0, 720.0 - y1), col)
	if x0 > 0.0 and y1 > y0:
		c.draw_rect(Rect2(0.0, y0, x0, y1 - y0), col)
	if x1 < 1280.0 and y1 > y0:
		c.draw_rect(Rect2(x1, y0, 1280.0 - x1, y1 - y0), col)

func _draw_spot_arrow(c: CanvasItem, from_p: Vector2, to_p: Vector2, col: Color) -> void:
	var dir := from_p.direction_to(to_p)
	var bob := sin(elapsed * 7.0) * 5.0
	var tip := to_p - dir * (6.0 - bob)
	var start := from_p
	c.draw_dashed_line(start, tip - dir * 10.0, Color(col, 0.88), 2.6, 8.0)
	var side := dir.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([
		tip, tip - dir * 13.0 + side * 7.5, tip - dir * 13.0 - side * 7.5
	]), col)

# 首次改装全局方案 + 局部高亮聚光引导（仅新手引导关首次改装触发，不阻挡鼠标点击）
func draw_tutorial_spotlight(c: CanvasItem) -> void:
	var step: int = tutorial_spotlight_step()
	if step <= 0 or not is_instance_valid(panel_node):
		return
	var scrim := Color("080808", 0.72)
	var pulse := 0.5 + 0.5 * sin(elapsed * 6.5)

	# 1. 局部镂空暗幕 + 目标高亮框
	if step == 1 or step == 2:
		var part_name := "分裂" if step == 1 else "索敌"
		var shelf_idx: int = Circuit.FLIGHT_PARTS.find(part_name)
		var chip_r: Rect2 = panel_node.shelf(shelf_idx).grow(5.0)
		var slot_idx := 2 if step == 1 else 3
		var slot_r: Rect2 = panel_node.cell_box(slot_idx).grow(5.0)
		# 压暗左栏 + 右栏上下无关区域，保持右侧弹道电路板与货架清晰聚焦
		c.draw_rect(Rect2(0.0, 56.0, 808.0, 664.0), scrim)
		c.draw_rect(Rect2(808.0, 0.0, 472.0, 56.0), Color("080808", 0.60))
		c.draw_rect(Rect2(808.0, 474.0, 472.0, 246.0), Color("080808", 0.64))
		# 局部暖黄聚光框：待装芯片 + 目标电路槽
		Display.rounded_box(c, chip_r.grow(3.0 * pulse), Color(Display.EF_YELLOW, 0.08 + 0.08 * pulse), Display.EF_YELLOW, 2, 2.2)
		Display.brackets(c, chip_r.grow(4.0), Display.EF_YELLOW, 9.0, 2.2)
		Display.rounded_box(c, slot_r, Color(Display.CERULEAN, 0.06 + 0.06 * pulse), Color(Display.CERULEAN, 0.90), 2, 1.8)
		Display.brackets(c, slot_r.grow(3.0), Display.CERULEAN, 8.0, 1.8)
		# 从货架芯片指向目标槽位的引导流光箭头
		_draw_spot_arrow(c, Vector2(chip_r.get_center().x, chip_r.position.y - 2.0), Vector2(slot_r.get_center().x, slot_r.end.y + 4.0), Display.EF_YELLOW)
		var tag_r := Rect2(slot_r.get_center().x - 42.0, slot_r.position.y - 22.0, 84.0, 18.0)
		Display.pill(c, tag_r, Color("1A1A1D", 0.96), Display.EF_YELLOW)
		c.draw_string(font, Vector2(tag_r.position.x, tag_r.position.y + 13.0), "自动接入第%d格" % slot_idx, HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 10, Display.EF_YELLOW)
		# 左侧大卡片：纯中性终末地暗炭说明卡 + 暖黄焦点
		var callout := Rect2(86.0, 196.0, 624.0, 174.0)
		Display.ef_panel(c, callout, Display.EF_YELLOW, true, 110.0, Color("171719", 0.97), 8.0)
		var ic_box := Rect2(callout.position.x + 22.0, callout.position.y + 24.0, 58.0, 58.0)
		c.draw_rect(ic_box, Color("222225"))
		c.draw_rect(ic_box, Display.EF_YELLOW, false, 1.2)
		Display.module_icon(c, part_name, ic_box.get_center(), 18.0, Display.EF_YELLOW)
		var title_s := "步骤 1 / 4  |  装入核心芯片「分裂」" if step == 1 else "步骤 2 / 4  |  装入「索敌」激发回路共振！"
		var body1 := "点击右侧高亮闪烁的「分裂」（或鼠标拖入第 2 格）——" if step == 1 else "继续点击右侧高亮的「索敌」（或拖入第 3 格）——"
		var body2 := "子弹飞行后会一分为三，立刻体验「给子弹写程序」的核心乐趣！" if step == 1 else "与「分裂」串联自动激活【✦聚焦裂变】，3 枚分裂弹全自动追踪敌机！"
		c.draw_string(font, Vector2(callout.position.x + 96.0, callout.position.y + 46.0), title_s, HORIZONTAL_ALIGNMENT_LEFT, 504.0, 19, Display.EF_YELLOW)
		c.draw_string(font, Vector2(callout.position.x + 96.0, callout.position.y + 74.0), body1, HORIZONTAL_ALIGNMENT_LEFT, 504.0, 13, Display.TEXT)
		c.draw_string(font, Vector2(callout.position.x + 24.0, callout.position.y + 114.0), body2, HORIZONTAL_ALIGNMENT_LEFT, 576.0, 13, Display.CYAN)
		c.draw_string(font, Vector2(callout.position.x + 24.0, callout.position.y + 148.0), "引导步进锁定：仅可操作高亮芯片，按步骤一步步完成（不可跳过）。", HORIZONTAL_ALIGNMENT_LEFT, 576.0, 12, Display.DIM)
		_draw_spot_arrow(c, Vector2(callout.end.x + 8.0, callout.get_center().y + 56.0), Vector2(chip_r.position.x - 8.0, chip_r.get_center().y), Display.EF_YELLOW)
	elif step == 3:
		var bay_hole := TEST_BAY.grow(5.0)
		_draw_cutout_scrim(c, bay_hole, scrim)
		Display.brackets(c, bay_hole.grow(5.0), Display.EF_YELLOW, 14.0, 2.2)
		var callout3 := Rect2(86.0, 366.0, 624.0, 130.0)
		Display.ef_panel(c, callout3, Display.EF_YELLOW, true, 110.0, Color("171719", 0.97), 8.0)
		c.draw_string(font, Vector2(callout3.position.x + 24.0, callout3.position.y + 38.0), "步骤 3 / 4  |  ✦【聚焦裂变】共振已激活！快试试手感！", HORIZONTAL_ALIGNMENT_LEFT, 576.0, 18, Display.EF_YELLOW)
		c.draw_string(font, Vector2(callout3.position.x + 24.0, callout3.position.y + 70.0), "把鼠标移进上方高亮的「即时试射调试舱」，按住鼠标左键开火——", HORIZONTAL_ALIGNMENT_LEFT, 576.0, 13, Display.TEXT)
		c.draw_string(font, Vector2(callout3.position.x + 24.0, callout3.position.y + 98.0), "亲眼看看原本的直线子弹，如何先加速、再一分为三并自动拐弯锁定标靶！（试射后解锁返回）", HORIZONTAL_ALIGNMENT_LEFT, 576.0, 12, Display.CHAMPAGNE_INK)
		_draw_spot_arrow(c, Vector2(callout3.get_center().x, callout3.position.y - 6.0), Vector2(TEST_BAY.get_center().x, TEST_BAY.end.y - 24.0), Display.EF_YELLOW)
	else:
		var nb_hole := next_wave_button().grow(7.0)
		_draw_cutout_scrim(c, nb_hole, scrim)
		Display.brackets(c, nb_hole.grow(5.0), Display.EF_YELLOW, 12.0, 2.2)
		var callout4 := Rect2(142.0, 444.0, 524.0, 118.0)
		Display.ef_panel(c, callout4, Display.EF_YELLOW, true, 96.0, Color("171719", 0.97), 8.0)
		c.draw_string(font, Vector2(callout4.position.x + 22.0, callout4.position.y + 38.0), "步骤 4 / 4  |  ★ 改装大成功！准备实战清场", HORIZONTAL_ALIGNMENT_LEFT, 480.0, 18, Display.EF_YELLOW)
		c.draw_string(font, Vector2(callout4.position.x + 22.0, callout4.position.y + 70.0), "点击下方高亮按钮（或按 Esc）立刻返回引导战区，", HORIZONTAL_ALIGNMENT_LEFT, 480.0, 13, Display.TEXT)
		c.draw_string(font, Vector2(callout4.position.x + 22.0, callout4.position.y + 96.0), "用刚编好程序的「分裂+索敌」一枪引爆 TNT 完成毕业！", HORIZONTAL_ALIGNMENT_LEFT, 480.0, 13, Display.CHAMPAGNE_INK)
		_draw_spot_arrow(c, Vector2(callout4.get_center().x, callout4.end.y + 4.0), Vector2(nb_hole.get_center().x, nb_hole.position.y - 6.0), Display.EF_YELLOW)

	# 2. 顶部全局 4 步路线图（纯中性暗炭 + 暖黄当前步块，100% 不透明防透底）
	var plan_bar := Rect2(44.0, 10.0, 732.0, 42.0)
	Display.ef_panel(c, plan_bar, Display.EF_YELLOW, false, 92.0, Color("151517", 1.0))
	c.draw_string(font, Vector2(plan_bar.position.x + 14.0, plan_bar.position.y + 26.0), "首次改装路线：", HORIZONTAL_ALIGNMENT_LEFT, 130.0, 13, Display.EF_YELLOW)
	var step_names := ["① 装「分裂」", "② 装「索敌」", "③ 左上试射", "④ 返回清场"]
	var sx := plan_bar.position.x + 136.0
	for si in 4:
		var snum := si + 1
		var done := step > snum
		var active := step == snum
		var sw := 130.0
		var sr := Rect2(sx, plan_bar.position.y + 8.0, sw, 26.0)
		c.draw_rect(sr, Display.EF_YELLOW if active else (Color("1C2824") if done else Color("1F1F22")))
		c.draw_rect(sr, Display.EF_YELLOW if active else (Display.MINT if done else Color(1.0, 1.0, 1.0, 0.12)), false, 1.0)
		var slbl: String = ("✓ " if done else "") + step_names[si]
		c.draw_string(font, Vector2(sr.position.x, sr.position.y + 18.0), slbl, HORIZONTAL_ALIGNMENT_CENTER, sw, 11, Display.INK_DARK if active else (Display.MINT if done else Display.DIM))
		sx += sw + 14.0
		if si < 3:
			c.draw_string(font, Vector2(sx - 12.0, plan_bar.position.y + 26.0), "→", HORIZONTAL_ALIGNMENT_LEFT, 14.0, 12, Display.DIM)

func draw_settings_overlay(c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.88))
	var mp := get_global_mouse_position()
	if settings_page == 0:
		var card := Rect2(436, 188, 408, 316)
		Display.ef_panel(c, card, Display.EF_YELLOW, false, 96.0, Display.PANEL, 8.0)
		Display.section_bar(c, font, 464.0, 816.0, 224.0, "行动暂停", "PAUSED", Display.EF_YELLOW, 18)
		var rs_arm := (pause_confirm == "restart")
		var ti_arm := (pause_confirm == "title")
		var menu_items := [
			["▶   继续游戏  (Esc)", "primary", Display.EF_YELLOW, false],
			["偏好设置 →", "secondary", Display.CERULEAN, false],
			["⚠ 再次点击确认重开本局" if rs_arm else ("重新开始新手引导" if tutorial_mode else "重新开始本局"), "danger" if rs_arm else "secondary", Display.RED if rs_arm else Display.CHAMPAGNE, rs_arm],
			["⚠ 再次点击确认放弃并返回主标题" if ti_arm else "返回主标题", "danger", Display.RED, ti_arm]
		]
		for i in menu_items.size():
			var r := settings_menu_btn(i)
			var hov := r.has_point(mp)
			var armed: bool = bool(menu_items[i][3])
			var fg_m := Display.ef_button(c, r, hov or armed, armed, menu_items[i][1], menu_items[i][2], 6.0)
			c.draw_string(font, Vector2(r.position.x + (5.0 if hov and menu_items[i][1] != "danger" else 0.0), r.position.y + 27), menu_items[i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14 if i == 0 else 13, fg_m)
		var hbr := settings_handbook_btn()
		var hbh := hbr.has_point(mp)
		var hbfg := Display.ef_button(c, hbr, hbh, false, "secondary", Display.EF_YELLOW, 5.0)
		c.draw_string(font, Vector2(hbr.position.x + (4.0 if hbh else 0.0), hbr.position.y + 27), "机制手册 →", HORIZONTAL_ALIGNMENT_CENTER, hbr.size.x, 13, hbfg)
		return
	if settings_page == 2:
		var card_h := Rect2(160, 68, 960, 584)
		c.draw_rect(card_h, Display.PANEL)
		c.draw_rect(card_h, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
		Display.tricolor_rule(c, Rect2(card_h.position.x, card_h.position.y, card_h.size.x, 3))
		Display.section_bar(c, font, 188.0, 1092.0, 105.0, "玩家机制手册", "FIELD MANUAL", Display.EF_YELLOW, 18)
		var hstage := settings_handbook_stage()
		c.draw_rect(hstage, Color("131315"))
		c.draw_rect(hstage, Color(1.0, 1.0, 1.0, 0.10), false, 1.0)
		Handbook.draw_stage(c, font, hstage, handbook_cat, handbook_topic, mp)
		var hb_back := settings_handbook_back_btn()
		var hb_bh := hb_back.has_point(mp)
		Display.solid_cta(c, hb_back, hb_bh, Display.EF_YELLOW)
		c.draw_string(font, Vector2(hb_back.position.x + (5.0 if hb_bh else 0.0), hb_back.position.y + 24), "←  返回暂停菜单  (Esc)", HORIZONTAL_ALIGNMENT_CENTER, hb_back.size.x, 14, Display.INK_DARK)
		return
	# 二级偏好设置页（终末地暗炭面板 + 斜线纹带分组头 + 暖黄悬停）
	var card2 := Rect2(360, 114, 560, 492)
	Display.porcelain_card(c, card2, Display.EF_YELLOW, 52.0)
	c.draw_string(font, Vector2(card2.position.x, 148), "偏好设置  |  PREFERENCES", HORIZONTAL_ALIGNMENT_CENTER, card2.size.x, 18, Display.INK_SLATE)
	var cur_t: Dictionary = budget.current_tier()
	Display.section_bar(c, font, 394.0, 886.0, 196.0, "01 画面与性能", "DISPLAY", Display.EF_YELLOW, 12)
	Display.section_bar(c, font, 394.0, 886.0, 320.0, "02 音频与手感", "AUDIO & FEEL", Display.CHAMPAGNE, 12)
	Display.section_bar(c, font, 394.0, 886.0, 444.0, "03 辅助提示", "ASSIST", Display.DIM, 12)
	var pref_btns := [
		[settings_btn(1), "显示：" + ("全屏" if fullscreen else "窗口"), Display.EF_YELLOW],
		[settings_btn(3), "性能：" + String(cur_t.name), Display.EF_YELLOW],
		[settings_btn(4), "沙盒性能遥测 (F3)：" + ("开" if show_telemetry else "关"), Display.EF_YELLOW],
		[settings_btn(5), "战斗音效：" + ("静音" if Sfx.muted else "开"), Display.CHAMPAGNE],
		[settings_bgm_btn(), "配乐：静音" if Sfx.bgm_muted else ("♪ " + Sfx.track_label(Sfx.selected_bgm)), Display.CHAMPAGNE if not Sfx.bgm_muted else Display.INK_MUTED],
		[settings_btn(6), "总震屏顿帧：" + ("开" if shake_enabled else "关"), Display.EF_YELLOW],
		[settings_blast_shake_btn(), "爆炸抖动：" + ("开" if blast_shake_enabled else "关"), Display.CHAMPAGNE if (shake_enabled and blast_shake_enabled) else Display.INK_MUTED],
		[settings_btn(2), "瞄准引导线：" + ("开" if show_aim_guide else "关"), Display.EF_YELLOW],
		[settings_btn(7), "提示条：" + ("引导关专属" if tutorial_mode else ("开" if guide_enabled else "关")), Display.INK_MUTED if tutorial_mode else Display.EF_YELLOW]
	]
	for pb in pref_btns:
		var r: Rect2 = pb[0]
		var hov := r.has_point(mp)
		var fg_p := Display.ef_button(c, r, hov, false, "secondary", pb[2], 5.0)
		c.draw_string(font, Vector2(r.position.x + (4.0 if hov else 0.0), r.position.y + 23), pb[1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, fg_p)
	var bvm := settings_bgm_vol_btn(false)
	var bvp := settings_bgm_vol_btn(true)
	var bvm_h := bvm.has_point(mp)
	var bvp_h := bvp.has_point(mp)
	var bvm_fg := Display.ef_button(c, bvm, bvm_h, false, "secondary", Display.CHAMPAGNE, 4.0)
	var bvp_fg := Display.ef_button(c, bvp, bvp_h, false, "secondary", Display.CHAMPAGNE, 4.0)
	c.draw_string(font, Vector2(bvm.position.x, bvm.position.y + 22), "− 降低配乐", HORIZONTAL_ALIGNMENT_CENTER, bvm.size.x, 12, bvm_fg)
	c.draw_string(font, Vector2(bvp.position.x, bvp.position.y + 22), "+ 提高配乐", HORIZONTAL_ALIGNMENT_CENTER, bvp.size.x, 12, bvp_fg)
	var bv_txt := "配乐音量  静音" if Sfx.bgm_muted else ("配乐音量  %d%%" % roundi(Sfx.bgm_level * 100.0))
	c.draw_string(font, Vector2(512, 519), bv_txt, HORIZONTAL_ALIGNMENT_CENTER, 256, 12, Display.INK_MUTED if Sfx.bgm_muted else Display.CHAMPAGNE_INK)
	var back_r := settings_pref_back_btn()
	var back_h := back_r.has_point(mp)
	Display.solid_cta(c, back_r, back_h, Display.EF_YELLOW)
	c.draw_string(font, Vector2(back_r.position.x + (5.0 if back_h else 0.0), back_r.position.y + 24), "←  返回暂停菜单  (Esc)", HORIZONTAL_ALIGNMENT_CENTER, back_r.size.x, 14, Display.INK_DARK)

func _player_shot_color(b: Dictionary) -> Color:
	var tone := String(b.get("tone", ""))
	if tone != "":
		return Fusion.COLORS[tone]
	if b.star:
		return Display.GOLD
	if b.get("shard", false):
		return Display.CYAN
	if b.v.length() > Circuit.SPEED + 1:
		return Display.BLUE
	return Display.GOLD if b.source >= 0 or b.armed else Display.MINT

func _draw_player_shots(bounds_rect: Rect2, allow_lod: bool) -> void:
	# 玩家弹丸（高密弹幕自动切换单次 draw_polyline 绘制，保持流畅帧率）
	var lod_cut: int = budget.effective_lod_shots()
	var dense_shots := allow_lod and shots.size() > lod_cut
	var very_dense_shots := allow_lod and shots.size() > lod_cut + 20
	for b in shots:
		if b.get("burn_zone", false):
			Display.burn_zone(self, b.center, float(b.radius), float(b.life) / maxf(0.01, float(b.max_life)), float(b.phase), elapsed, int(b.get("count", 5)), int(b.get("merge_stacks", 1)), float(b.get("merge_flash", 0.0)))
			continue
		if b.has("center") and not bounds_rect.has_point(b.p):
			continue
		var is_skill_shot := bool(b.get("pure_skill", false)) or String(b.get("damage_src", "")) == "skill"
		var vis: Dictionary = b.get("visual", {})
		var color := _player_shot_color(b)
		if not is_skill_shot and not vis.is_empty() and String(b.get("tone", "")) == "":
			color = Display.visual_color(vis, color)
		if dense_shots:
			var tpts := PackedVector2Array()
			for tp in b.trail:
				if bounds_rect.has_point(tp):
					tpts.append(tp)
			if bounds_rect.has_point(b.p):
				tpts.append(b.p)
			if tpts.size() >= 2:
				draw_polyline(tpts, Color(color, 0.62), 3.2 if b.tone != "" else 2.4, false)
		else:
			var last: Vector2 = b.p
			for k in range(b.trail.size() - 1, -1, -1):
				if bounds_rect.has_point(b.trail[k]) and bounds_rect.has_point(last):
					var f: float = float(k + 1) / maxf(1.0, float(b.trail.size()))
					draw_line(last, b.trail[k], Color(color, f * 0.65), 1.6 + 3.2 * f, true)
				last = b.trail[k]
		var effect := clampf(float(b.get("effect", 0.0)) / 0.22, 0.0, 1.0)
		if effect > 0.0:
			draw_arc(b.p, lerpf(21.0, 6.0, effect), 0, TAU, 18, Color(color, effect * 0.9), 1.8, true)
		if not is_skill_shot and not vis.is_empty():
			Display.draw_custom_bullet(self, b.p, b.v, float(b.damage), vis, elapsed, dense_shots, Vector2.ZERO, b.trail)
			continue
		if is_skill_shot:
			# 纯技能能量针/离子震荡波专属菱锐造型，绝不与玩家子弹外观混淆
			var s_fwd: Vector2 = b.v.normalized() if Vector2(b.v).length_squared() > 0.1 else Vector2.RIGHT
			var s_side := s_fwd.orthogonal()
			var sr := 5.6
			var s_col: Color = Display.EF_YELLOW if last_skill_overcharged else Color(char_data.accent)
			var spoly := PackedVector2Array([b.p + s_fwd * (sr * 1.9), b.p + s_side * (sr * 0.72), b.p - s_fwd * (sr * 1.1), b.p - s_side * (sr * 0.72)])
			draw_colored_polygon(spoly, s_col)
			draw_circle(b.p + s_fwd * (sr * 0.2), sr * 0.42, Color.WHITE)
		elif b.star:
			var sz := 7.0 if b.has("center") else 12.0
			Display.glow(self, b.p, sz, Display.GOLD)
			draw_colored_polygon(Pattern.star_points(b.p, sz, b.get("phase", elapsed * 4.0)), Display.GOLD)
			draw_circle(b.p, sz * 0.3, Color.WHITE)
		else:
			var rad := 4.5 + minf(float(b.damage) / 6.0, 3.5)
			if not very_dense_shots:
				Display.glow(self, b.p, rad, color)
			draw_circle(b.p, rad, color)
			draw_circle(b.p, rad * 0.45, Color.WHITE)

func _draw_pylon_beams() -> void:
	for pb in pylon_beams:
		var ba: float = clampf(float(pb.life) / maxf(0.01, float(pb.max_life)), 0.0, 1.0)
		var pb_oc: bool = bool(pb.get("overcharged", false))
		draw_line(pb.a, pb.b, Color(Display.GOLD if pb_oc else Display.IRIS, ba * (0.45 if pb_oc else 0.35)), 12.0 if pb_oc else 9.0, true)
		draw_line(pb.a, pb.b, Color(Display.HOT if pb_oc else Display.CYAN, ba * 0.94), 4.0 if pb_oc else 3.0, true)
		draw_line(pb.a, pb.b, Color(1, 1, 1, ba), 1.6 if pb_oc else 1.2, true)

func _draw_sparks() -> void:
	for s in sparks:
		var a := clampf(float(s.life) / 0.34, 0.0, 1.0)
		draw_line(s.p, s.p - s.v * 0.036, Color(s.get("col", Display.HOT), a), 2.2 * a + 0.8, true)

func _draw_beam_emitter() -> void:
	if beam_time > 0.0:
		var emit_p: Vector2 = pilot + aim * 26.0
		var er: float = lerpf(4.5, 11.5, beam_ratio)
		Display.glow(self, emit_p, er * 1.4, Display.CYAN if plan.tone == "" else Fusion.COLORS.get(plan.tone, Display.CYAN))
		draw_arc(emit_p, er, elapsed * 5.0, elapsed * 5.0 + PI * 1.4, 20, Color("F0FFFF", 0.85), 1.6, true)
		draw_circle(emit_p, er * 0.4, Color.WHITE)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Display.BASE)
	if phase == "intermission":
		draw_intermission_left()
		return
	if phase in ["hub", "shop"]:
		ShopRoom.draw_room(self, self, elapsed)
		Display.draw_events(self, events, elapsed)
		Display.status_particles(self, ShopRoom.DUMMY_POS, ShopRoom.DUMMY_RADIUS, dummy_effects.get("ailments", {}), elapsed)
		if fade_t > 0.0 and not fade_paths.is_empty():
			Display.beam(self, fade_paths, [], fade_width, elapsed, Vector2.ZERO, 1.0, fade_t / 0.16)
		Display.beam(self, beam.paths, beam.contacts, beam_width, beam_time, Vector2.ZERO, 1.0, 1.0, beam.reflections)
		Display.beam_pulls(self, beam.pull_links, elapsed)
		Display.homing_pulls(self, shots, FIELD, elapsed)
		_draw_beam_emitter()
		for gh in dash_ghosts:
			var ga: float = clampf(float(gh.life) / maxf(0.01, float(gh.max_life)), 0.0, 1.0)
			Roster.draw_character(self, char_data, Vector2(gh.p), float(gh.angle), plan.laser, elapsed, 1.0, 0.0, true, Color(char_data.accent, ga * 0.42), false)
		for burst in bursts:
			var bt: float = float(burst.time) / 0.25
			draw_circle(burst.p, BLAST_RADIUS, Color(Display.GOLD, bt * 0.14))
			draw_arc(burst.p, BLAST_RADIUS * (1.0 - bt * bt), 0, TAU, 36, Color(Display.GOLD, bt * 0.85), 2.4, true)
		for dm in skill_domes:
			Display.draw_skill_dome(self, dm.p, float(dm.radius), float(dm.life) / maxf(0.01, float(dm.max_life)), elapsed, bool(dm.overcharged))
		for vx in skill_vortexes:
			Display.draw_skill_vortex(self, pilot, float(vx.radius), float(vx.angle), float(vx.life) / maxf(0.01, float(vx.max_life)), bool(vx.overcharged))
		for py in pylons:
			Roster.draw_prism_pylon(self, py, elapsed)
		_draw_pylon_beams()
		for sl in slash_trails:
			var sa: float = clampf(float(sl.life) / maxf(0.01, float(sl.max_life)), 0.0, 1.0)
			var sl_oc: bool = bool(sl.get("overcharged", false))
			draw_line(sl.a, sl.b, Color(Display.GOLD if sl_oc else Display.RED, sa * 0.36), (34.0 if sl_oc else 24.0) * sa, true)
			draw_line(sl.a, sl.b, Color(Display.RED if sl_oc else Display.GOLD, sa * 0.90), (12.0 if sl_oc else 7.0) * sa, true)
			draw_line(sl.a, sl.b, Color(1, 1, 1, sa), 3.0 * sa, true)
		_draw_player_shots(FIELD, true)
		_draw_sparks()
		for rip in ripples:
			var f: float = 1.0 - float(rip.life) / float(rip.max_life)
			draw_arc(rip.p, lerpf(8.0, float(rip.radius), f), 0, TAU, 24, Color(rip.color, (1.0 - f) * 0.85), 2.0, true)
		if overdrive_t > 0.0:
			draw_arc(pilot, 36.0 + sin(elapsed * 14.0) * 2.5, elapsed * 3.0, elapsed * 3.0 + TAU * 0.8, 28, Color(Display.MINT, 0.72), 2.2, true)
		Roster.draw_character(self, char_data, pilot, aim.angle(), plan.laser, elapsed, 1.0, cooldown, pilot_moving, Color.WHITE, false)
		_draw_pilot_ammo_bar()
		var p_bar_x_s := pilot.x - 24.0
		var p_bar_y_s := pilot.y + 34.5
		var sk_full_s := skill_energy >= SKILL_COST_OVERCHARGE - SKILL_EPSILON
		draw_rect(Rect2(p_bar_x_s - 1.5, p_bar_y_s - 1.0, 51.0, 6.8), Color("0C0C0E", 0.88))
		for pci in 2:
			var pcx := p_bar_x_s + float(pci) * 26.0
			var pfill: float = clampf((skill_energy - float(pci) * 2.0) * 0.5, 0.0, 1.0)
			var pcol: Color = Display.GOLD if (pci == 1 or sk_full_s) else char_data.accent
			draw_rect(Rect2(pcx, p_bar_y_s, 22.0, 4.6), Color("242426"))
			if pfill > 0.01:
				draw_rect(Rect2(pcx, p_bar_y_s, 22.0 * pfill, 4.6), pcol)
		for pop in popups:
			var pa := clampf(float(pop.life) / maxf(0.01, float(pop.max_life)), 0.0, 1.0)
			draw_string(font, pop.p, String(pop.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(pop.get("size", 12)), Color(pop.color, pa))
		draw_combat_hud()
		if transition_t > 0.0:
			var ta := clampf(transition_t / 0.26, 0.0, 1.0)
			draw_rect(Rect2(0, 0, 1280, 720), Color("080808", ta * 0.65))
		return
	var shake_off := Vector2.ZERO
	if shake_enabled and shake_trauma > 0.005:
		var mag := shake_trauma * shake_trauma * 7.5
		shake_off = Vector2(sin(elapsed * 73.0) * mag, cos(elapsed * 91.0) * mag)
	if not shake_off.is_zero_approx():
		draw_set_transform(shake_off)
	draw_scifi_map(shake_off)
	# 动态战区事件区域绘制（工业建筑地坪信号盘：走入不遮挡角色且轮廓鲜明）
	if not sector_event.is_empty() and exit_gate.is_empty():
		var ep: Vector2 = sector_event.p
		var er_z: float = float(sector_event.radius)
		if sector_event.kind == "overcharge":
			var zcol := Display.EF_YELLOW if in_overcharge_zone else Display.CYAN
			draw_circle(ep, er_z, Color(zcol, 0.13 if in_overcharge_zone else 0.05))
			# 外圈 4 段工业刻度弧 + 4 向校准角标
			for s_i in 4:
				var a0 := elapsed * 0.75 + float(s_i) * PI * 0.5 + 0.14
				var a1 := elapsed * 0.75 + float(s_i + 1) * PI * 0.5 - 0.14
				draw_arc(ep, er_z, a0, a1, 14, Color(zcol, 0.78 if in_overcharge_zone else 0.56), 2.2, true)
				var cv := Vector2.from_angle(float(s_i) * PI * 0.5 + PI * 0.25)
				draw_line(ep + cv * (er_z - 6.0), ep + cv * (er_z + 5.0), Color(zcol, 0.72), 1.6, true)
			draw_arc(ep, er_z * 0.62, -elapsed * 1.6, -elapsed * 1.6 + TAU * 0.70, 26, Color(zcol, 0.36), 1.4, true)
			# 中心嵌入工业增幅核心徽记
			draw_circle(ep, 14.0, Color("101318", 0.78))
			draw_arc(ep, 14.0, 0.0, TAU, 18, Color(zcol, 0.72), 1.4, true)
			draw_colored_polygon(PackedVector2Array([
				ep + Vector2(2.0, -9.0), ep + Vector2(-5.5, 0.5), ep + Vector2(0.0, 0.5),
				ep + Vector2(-2.0, 9.0), ep + Vector2(5.5, -0.5), ep + Vector2(0.0, -0.5)
			]), Color(zcol, 0.92 if in_overcharge_zone else 0.55))
			if in_overcharge_zone:
				var ztag := Rect2(ep.x - 28.0, ep.y + 18.0, 56.0, 15.0)
				draw_rect(ztag, Color("141416", 0.90))
				draw_rect(ztag, Display.EF_YELLOW, false, 1.0)
				label(Vector2(ztag.position.x, ztag.position.y + 11.5), "+25% 伤", 10, Display.EF_YELLOW, ztag.size.x)
		elif sector_event.kind == "bounty_beacon":
			var cap_req := maxf(0.1, float(sector_event.get("capture_req", 2.0)))
			var b_prog := clampf(float(sector_event.get("capture_t", 0.0)) / cap_req, 0.0, 1.0)
			var is_cap := bool(sector_event.get("capturing", false))
			var pulse_b := 0.5 + 0.5 * sin(elapsed * 8.0)
			draw_circle(ep, er_z, Color(Display.EF_YELLOW, (0.16 + 0.06 * pulse_b) if is_cap else 0.06))
			draw_arc(ep, er_z, 0.0, TAU, 32, Color(Display.EF_YELLOW, 0.65 if is_cap else 0.28), 1.8 if is_cap else 1.4, true)
			if b_prog > 0.005:
				draw_arc(ep, er_z, -PI * 0.5, -PI * 0.5 + TAU * b_prog, 36, Display.EF_YELLOW, 3.4, true)
			for t_i in 8:
				var tv := Vector2.from_angle(float(t_i) * (TAU / 8.0))
				draw_line(ep + tv * (er_z - 5.0), ep + tv * (er_z + 3.0), Color(Display.EF_YELLOW, 0.72 if is_cap else 0.42), 1.3, true)
			# 中心工业信用菱标 + 底部剩余次数圆点（零多余文字）
			var dm := PackedVector2Array([ep + Vector2(0, -11), ep + Vector2(11, 0), ep + Vector2(0, 11), ep + Vector2(-11, 0)])
			draw_colored_polygon(dm, Color("262210", 0.90) if is_cap else Color("181610", 0.86))
			var dm_o := dm.duplicate(); dm_o.append(dm[0])
			draw_polyline(dm_o, Display.EF_YELLOW, 1.8 if is_cap else 1.5, true)
			draw_circle(ep, 3.5 if is_cap else 2.8, Display.EF_YELLOW)
			var rem_n := int(sector_event.get("triggers_left", 1))
			var max_n := maxi(rem_n, int(sector_event.get("max_triggers", rem_n)))
			var pip_span := float(max_n - 1) * 10.0
			for pi_b in max_n:
				var px := ep.x - pip_span * 0.5 + float(pi_b) * 10.0
				var py := ep.y + er_z - 12.0
				draw_circle(Vector2(px, py), 2.8, Display.EF_YELLOW if pi_b < rem_n else Color(Display.EF_YELLOW, 0.22))
			if is_cap:
				var ctag := Rect2(ep.x - 28.0, ep.y - er_z - 18.0, 56.0, 15.0)
				draw_rect(ctag, Color("141416", 0.90))
				draw_rect(ctag, Display.EF_YELLOW, false, 1.0)
				label(Vector2(ctag.position.x, ctag.position.y + 11.5), "%.1fs" % maxf(0.0, cap_req - float(sector_event.get("capture_t", 0.0))), 10, Display.EF_YELLOW, ctag.size.x)
	_draw_boss_hazards()
	Display.draw_events(self, events, elapsed)
	# 趣味奇遇「过载光栅阵」扫描光栅预警带与激光
	for gl in grid_lasers:
		var band_r := Rect2(FIELD.position.x, float(gl.pos) - float(gl.half_w), FIELD.size.x, float(gl.half_w) * 2.0) if bool(gl.horiz) else Rect2(float(gl.pos) - float(gl.half_w), FIELD.position.y, float(gl.half_w) * 2.0, FIELD.size.y)
		if float(gl.warn_t) > 0.0:
			var wa := 0.12 + 0.16 * absf(sin(elapsed * 20.0))
			draw_rect(band_r, Color(Display.RED, wa))
			draw_rect(band_r, Color(Display.GOLD, 0.72), false, 1.6)
			label(band_r.get_center() - Vector2(28, -4), "%.1fs" % float(gl.warn_t), 11, Display.GOLD, 56)
		else:
			draw_rect(band_r, Color(Display.IRIS, 0.34))
			var core_r := band_r.grow(-10.0) if bool(gl.horiz) else band_r.grow(-10.0)
			draw_rect(core_r, Color("F0C8FF", 0.85))
	# 战区可破坏交互机关（风格化 2.5D 道具原画：TNT 爆裂桶 / 液氮罐 / 超导球 / 诱饵柱 / 电容柱 / 晶簇）
	for pr in props:
		Roster.draw_field_prop(self, pr, elapsed, font, shake_off)
	# 战场实体掉落物（信用芯片 / 工业模块卡匣 / 紫晶万能核心 / 试制蓝图板）
	for loot in pickups:
		var lc: Color = loot.color
		var lp: Vector2 = Vector2(loot.p)
		var ltype := String(loot.type)
		var bob_l := sin(elapsed * 5.2 + lp.x * 0.07) * 2.2
		var dp_l := lp + Vector2(0.0, bob_l)
		if ltype == "coin":
			var pulse_c := 1.0 + 0.10 * sin(elapsed * 9.0 + lp.x * 0.1)
			Display.glow(self, dp_l, 9.5, Display.EF_YELLOW)
			var hex_c := PackedVector2Array()
			for k in 6:
				hex_c.append(dp_l + Vector2.from_angle(k * TAU / 6.0 + PI / 6.0) * (7.2 * pulse_c))
			draw_colored_polygon(hex_c, Color("2A2310"))
			var hex_o := hex_c.duplicate(); hex_o.append(hex_c[0])
			draw_polyline(hex_o, Display.EF_YELLOW, 1.8, true)
			draw_circle(dp_l, 3.2 * pulse_c, Color("FFF4B8"))
		elif ltype == "wildcard":
			Display.glow(self, dp_l, 13.0, Display.IRIS)
			var pent := PackedVector2Array([
				dp_l + Vector2(0, -11), dp_l + Vector2(10, -3), dp_l + Vector2(6.5, 9.5),
				dp_l + Vector2(-6.5, 9.5), dp_l + Vector2(-10, -3)
			])
			draw_colored_polygon(pent, Color("26143D"))
			var pent_o := pent.duplicate(); pent_o.append(pent[0])
			draw_polyline(pent_o, Display.IRIS, 2.0, true)
			draw_circle(dp_l, 3.4, Color.WHITE)
			label(Vector2(dp_l.x - 40, dp_l.y - 16), loot.label, 11, Display.IRIS, 80)
		else:
			Display.glow(self, dp_l, 12.0, lc)
			var chip_r := Rect2(dp_l - Vector2(10.0, 10.0), Vector2(20.0, 20.0))
			Display.chamfer_box(self, chip_r, Color("14171D", 0.96), lc, 4.0, 1.8)
			for pin_x in [-4.0, 4.0]:
				draw_line(dp_l + Vector2(pin_x, 10.0), dp_l + Vector2(pin_x, 13.0), Display.EF_YELLOW, 1.5)
				draw_line(dp_l + Vector2(pin_x, -10.0), dp_l + Vector2(pin_x, -13.0), Display.EF_YELLOW, 1.5)
			if ltype == "part" and String(loot.get("kind", "")) != "":
				Display.module_icon(self, String(loot.kind), dp_l, 6.0, lc)
			else:
				Display.diamond(self, dp_l, 5.2, lc)
			label(Vector2(dp_l.x - 44, dp_l.y - 16), loot.label, 11, lc, 88)
	# 爆炸波、光束、收束余辉、枪口发射聚能环、涟漪
	for burst in bursts:
		var t: float = float(burst.time) / 0.25
		draw_circle(burst.p, BLAST_RADIUS, Color(Display.GOLD, t * 0.14))
		draw_arc(burst.p, BLAST_RADIUS * (1.0 - t * t), 0, TAU, 44, Color(Display.GOLD, t * 0.9), 2.6, true)
	if fade_t > 0.0 and not fade_paths.is_empty():
		Display.beam(self, fade_paths, [], fade_width, elapsed, Vector2.ZERO, 1.0, fade_t / 0.16)
	Display.beam(self, beam.paths, beam.contacts, beam_width, beam_time, Vector2.ZERO, 1.0, 1.0, beam.reflections)
	Display.beam_pulls(self, beam.pull_links, elapsed)
	Display.homing_pulls(self, shots, FIELD, elapsed)
	_draw_beam_emitter()
	for rip in ripples:
		var f: float = 1.0 - float(rip.life) / float(rip.max_life)
		draw_arc(rip.p, lerpf(8.0, float(rip.radius), f), 0, TAU, 24, Color(rip.color, (1.0 - f) * 0.85), 2.0, true)
	# 敌方跃迁增援传送门预警 & 波次清空后的中央跃迁黑洞
	_draw_exit_gate()
	for sp in spawn_portals:
		var prog: float = 1.0 - clampf(float(sp.t) / maxf(0.01, float(sp.max_t)), 0.0, 1.0)
		var r_p: float = lerpf(42.0, 18.0, prog)
		var scol: Color = sp.color
		draw_circle(sp.p, r_p, Color(scol, 0.14 + prog * 0.18))
		draw_arc(sp.p, r_p, elapsed * 4.5, elapsed * 4.5 + TAU * 0.78, 28, scol, 2.4, true)
		draw_arc(sp.p, r_p * 0.58, -elapsed * 6.0, -elapsed * 6.0 + TAU * 0.6, 20, Display.TEXT, 1.6, true)
		draw_line(sp.p - Vector2(0, 54 * (1.0 - prog)), sp.p, Color(scol, 0.55), 3.0, true)
	# 敌人
	for dm in skill_domes:
		Display.draw_skill_dome(self, dm.p, float(dm.radius), float(dm.life) / maxf(0.01, float(dm.max_life)), elapsed, bool(dm.overcharged))
	for e in enemies:
		draw_enemy_unit(e)
	_draw_player_shots(FIELD, true)
	# 敌方花式弹幕绘制（统一高对比深黑外描边 + 绯红/炽红敌对威胁色系，彻底区分于玩家弹幕）
	var dense_es := enemy_shots.size() > 36
	for s in enemy_shots:
		if s.delay > 0.0:
			draw_circle(s.p, s.r + 2.0, Color(Display.RED, 0.6), false, 1.5)
			continue
		if float(s.get("stasis_t", 0.0)) > 0.0:
			var st_dir: Vector2 = Vector2(s.p).direction_to(pilot)
			draw_line(s.p, s.p + st_dir * 68.0, Color(Display.EF_YELLOW, 0.58), 1.4, true)
			draw_arc(s.p, float(s.r) + 5.0, elapsed * 5.0, elapsed * 5.0 + TAU * 0.72, 16, Display.EF_YELLOW, 1.8, true)
		var scol: Color = s.color
		var sr: float = float(s.r)
		var st: String = String(s.style)
		if dense_es:
			if s.trail.size() >= 2:
				var epts := PackedVector2Array(s.trail)
				epts.append(s.p)
				draw_polyline(epts, Color("FF2D55", 0.44), maxf(1.6, sr * 0.65), false)
		else:
			var last_p: Vector2 = s.p
			for k in range(s.trail.size() - 1, -1, -1):
				var f: float = float(k + 1) / maxf(1.0, float(s.trail.size()))
				draw_line(last_p, s.trail[k], Color(scol, f * (0.68 if st in ["lance", "homing"] else 0.36)), sr * f * 0.9, true)
				last_p = s.trail[k]
		if not dense_es or st == "cluster":
			Display.glow(self, s.p, sr * (1.45 if st == "cluster" else 1.15), scol)
		# 深色高对比描边基底，防止叠加在玩家亮青/金色激光上时被吞色
		if st == "cluster":
			var pulse_r := sr * (1.0 + 0.16 * sin(elapsed * 22.0))
			draw_circle(s.p, pulse_r + 2.4, Color("26040A", 0.92))
			draw_circle(s.p, pulse_r, scol)
			draw_arc(s.p, pulse_r + 3.5, elapsed * 5.0, elapsed * 5.0 + PI * 1.4, 20, Color("FFD4D8"), 1.8, true)
			draw_circle(s.p, sr * 0.45, Color("FFF2F5"))
		elif st in ["lance", "homing", "petal"]:
			var fwd: Vector2 = s.v.normalized() if s.v.length_squared() > 0.1 else Vector2.LEFT
			var side := fwd.orthogonal()
			var len_f := 2.4 if st == "lance" else (1.85 if st == "homing" else 1.55)
			var wid_f := 0.55 if st == "lance" else 0.82
			var poly := PackedVector2Array([s.p + fwd * (sr * len_f), s.p + side * (sr * wid_f), s.p - fwd * (sr * 1.15), s.p - side * (sr * wid_f)])
			var rim := poly.duplicate(); rim.append(poly[0])
			draw_colored_polygon(poly, scol)
			draw_polyline(rim, Color("24040C", 0.92), 2.0, true)
			draw_circle(s.p + fwd * (sr * 0.35), sr * 0.38, Color("FFF2F5"))
		else:
			draw_circle(s.p, sr + 2.2, Color("26040A", 0.92))
			draw_circle(s.p, sr, scol)
			draw_circle(s.p, sr * 0.42, Color("FFF2F5"))
	# 火花、暴击/破盾光斩星芒与高对比战斗伤害飘字
	_draw_sparks()
	for isl in impact_slashes:
		var sa := clampf(float(isl.life) / maxf(0.01, float(isl.max_life)), 0.0, 1.0)
		var sp: Vector2 = isl.p
		var sc: Color = isl.col
		var sr: float = float(isl.rad) * (1.35 - 0.35 * sa)
		var d1 := Vector2.from_angle(float(isl.ang))
		var d2 := d1.orthogonal()
		draw_line(sp - d1 * sr, sp + d1 * sr, Color(sc, sa * 0.92), 3.6 * sa, true)
		draw_line(sp - d2 * (sr * 0.75), sp + d2 * (sr * 0.75), Color(sc, sa * 0.85), 2.8 * sa, true)
		draw_line(sp - d1 * (sr * 0.65), sp + d1 * (sr * 0.65), Color(1, 1, 1, sa), 1.6 * sa, true)
		draw_arc(sp, sr * 0.72, 0.0, TAU, 18, Color(sc, sa * 0.45), 1.4, true)
	for pop in popups:
		var pa := clampf(float(pop.life) / maxf(0.01, float(pop.max_life)), 0.0, 1.0)
		var psz: int = int(pop.get("size", 12))
		var ptxt := String(pop.text)
		draw_string(font, Vector2(pop.p) + Vector2(1.0, 1.2), ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, psz, Color(0.02, 0.04, 0.08, pa * 0.85))
		draw_string(font, pop.p, ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, psz, Color(pop.color, pa))
	# 全息折光塔、绯月回旋斩与协同射束、绯红闪刃轨（区分 1/2 基础 vs 2/2 金辉超载！）
	for vx in skill_vortexes:
		Display.draw_skill_vortex(self, pilot, float(vx.radius), float(vx.angle), float(vx.life) / maxf(0.01, float(vx.max_life)), bool(vx.overcharged))
	for py in pylons:
		Roster.draw_prism_pylon(self, py, elapsed, shake_off)
	_draw_pylon_beams()
	for sl in slash_trails:
		var sa: float = clampf(float(sl.life) / maxf(0.01, float(sl.max_life)), 0.0, 1.0)
		var sl_oc: bool = bool(sl.get("overcharged", false))
		draw_line(sl.a, sl.b, Color(Display.GOLD if sl_oc else Display.RED, sa * (0.42 if sl_oc else 0.32)), (36.0 if sl_oc else 26.0) * sa, true)
		draw_line(sl.a, sl.b, Color(Display.RED if sl_oc else Display.GOLD, sa * 0.90), (14.0 if sl_oc else 7.0) * sa, true)
		draw_line(sl.a, sl.b, Color(1, 1, 1, sa), (3.4 if sl_oc else 2.4) * sa, true)
	# 相位冲刺残影（使用角色真实 2D 小人透明幻影）
	if overdrive_t > 0.0:
		draw_arc(pilot, 36.0 + sin(elapsed * 14.0) * 2.5, elapsed * 3.0, elapsed * 3.0 + TAU * 0.8, 28, Color(Display.MINT, 0.72), 2.2, true)
	if combo_count >= 5:
		draw_arc(pilot + Vector2(0, 22), 24.0, elapsed * 2.5, elapsed * 2.5 + TAU * 0.85, 24, Color(Display.GOLD, 0.58), 2.0, true)
	for gh in dash_ghosts:
		var ga := clampf(float(gh.life) / maxf(0.01, float(gh.max_life)), 0.0, 1.0)
		Roster.draw_character(self, char_data, gh.p, float(gh.angle), plan.laser, elapsed, 0.96, 0.0, false, Color(char_data.accent, ga * 0.45), false)
	# 玩家 2D 机师小人（无敌帧改为高光半透明相移闪烁而非完全消失，保证观感清晰）
	var inv_tint := Color.WHITE
	if armor_break_flash > 0.0:
		# 六片盾面沿法线散开，复用破甲闪光计时，不额外创建粒子节点。
		var fade := armor_break_flash / ARMOR_BREAK_DURATION
		var center := player_core_pos()
		for side in 6:
			var normal := Vector2.RIGHT.rotated(side * TAU / 6.0)
			var mid := center + normal * lerpf(68.0, 26.0, fade)
			var edge := normal.orthogonal() * (8.0 + 7.0 * fade)
			draw_line(mid - edge, mid + edge, Color(Display.CYAN, fade), 1.0 + 2.0 * fade, true)
	if armor_regening and player_armor < player_max_armor:
		# 脱战青甲自动回充微光脉冲环（角色周身柔光上升，直观感知护甲回充）
		for ri in 2:
			var prog := fmod(elapsed * 1.4 + float(ri) * 0.5, 1.0)
			var ry := lerpf(24.0, -24.0, prog)
			var ra := sin(prog * PI) * 0.65
			draw_arc(pilot + Vector2(0, ry), 24.0 + prog * 4.0, PI * 0.15, PI * 0.85, 16, Color(Display.CYAN, ra), 1.8, true)
	if invuln > 0.0:
		if int(elapsed * 20.0) % 2 == 1:
			inv_tint = Color(0.85, 0.96, 1.0, 0.58)
		draw_arc(pilot, 30.0, 0, TAU, 24, Color(Display.CYAN, 0.42), 1.6, true)
	if tutorial_mode:
		tutorial.draw_world(self, self, elapsed)
	Roster.draw_character(self, char_data, pilot, aim.angle(), plan.laser, elapsed, 1.0, cooldown, pilot_moving, inv_tint)
	# 胸口核心源判定点（清晰标示真实受击范围 7.5px，仅击中此核心扣血）
	var cpos_d := player_core_pos()
	var core_pulse := 1.0 + 0.12 * sin(elapsed * 9.0)
	draw_circle(cpos_d, CORE_HIT_RADIUS + 1.8, Color("050C16", 0.88))
	draw_arc(cpos_d, CORE_HIT_RADIUS * core_pulse, 0.0, TAU, 18, Color("7AFBFF"), 1.9, true)
	var cdia := PackedVector2Array([cpos_d + Vector2(0, -4.8), cpos_d + Vector2(4.8, 0), cpos_d + Vector2(0, 4.8), cpos_d + Vector2(-4.8, 0)])
	draw_colored_polygon(cdia, Color.WHITE)
	# 角色脚下极简仪表组：上=分段弹匣/激光燃料条，中=前后两格技能条，下=青色冲刺细条
	_draw_pilot_ammo_bar()
	var sk_full_p := skill_energy >= SKILL_COST_OVERCHARGE - SKILL_EPSILON
	var sk_basic_p := skill_energy >= SKILL_COST_BASIC - SKILL_EPSILON
	var sk_pulse_p := 0.5 + 0.5 * sin(elapsed * 8.5)
	var p_bar_x := pilot.x - 24.0
	var p_bar_y := pilot.y + 34.5
	var p_cell_w := 22.0
	var p_mid := 4.0
	draw_rect(Rect2(p_bar_x - 1.5, p_bar_y - 1.0, 51.0, 6.8), Color("0C0C0E", 0.88))
	for pci in 2:
		var pcx := p_bar_x + float(pci) * (p_cell_w + p_mid)
		var pfill: float = clampf((skill_energy - float(pci) * 2.0) * 0.5, 0.0, 1.0)
		var pcol: Color = Display.GOLD if (pci == 1 or sk_full_p) else char_data.accent
		draw_rect(Rect2(pcx, p_bar_y, p_cell_w, 4.6), Color("242426"))
		if pfill > 0.01:
			var lit_c := pcol.lerp(Display.EF_YELLOW_HOVER, 0.25 * sk_pulse_p) if (sk_full_p and pfill >= 0.999) else pcol
			draw_rect(Rect2(pcx, p_bar_y, p_cell_w * pfill, 4.6), lit_c)
	var dash_prog := 1.0 - clampf(dash_cd / dash_cooldown_max(), 0.0, 1.0)
	var dbar := Rect2(p_bar_x, p_bar_y + 6.5, 48.0, 2.5)
	draw_rect(dbar, Color("141416", 0.88))
	draw_rect(Rect2(dbar.position, Vector2(dbar.size.x * dash_prog, dbar.size.y)), Display.CYAN if dash_cd > 0.0 else Color(Display.CYAN, 0.45))
	if sk_full_p or sk_basic_p:
		var pip_col: Color = Display.EF_YELLOW if sk_full_p else char_data.accent
		var pip_r := Rect2(p_bar_x + 51.5, p_bar_y - 4.0, 22.0, 13.0)
		Display.pill(self, pip_r, Color("18181A", 0.94), pip_col)
		label(Vector2(pip_r.position.x, pip_r.position.y + 9.5), "★E" if sk_full_p else "⚡E", 9, pip_col, pip_r.size.x)
	if skill_ready_flash > 0.0:
		var rf_s := clampf(skill_ready_flash / (1.8 if skill_ready_tier >= 2 else 1.2), 0.0, 1.0)
		if skill_ready_tier >= 2:
			draw_arc(pilot, 30.0 + (1.0 - rf_s) * 28.0, 0.0, TAU, 28, Color(Display.GOLD, rf_s * 0.95), 2.6, true)
			draw_arc(pilot, 24.0 + (1.0 - rf_s) * 16.0, 0.0, TAU, 24, Color(char_data.accent, rf_s * 0.85), 1.8, true)
		else:
			draw_arc(pilot, 26.0 + (1.0 - rf_s) * 18.0, 0.0, TAU, 24, Color(char_data.accent, rf_s * 0.85), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	var mouse := get_global_mouse_position()
	if phase == "combat" and not settings_open and FIELD.has_point(mouse):
		if show_aim_guide:
			draw_dashed_line(pilot + aim * 26, mouse - aim * 10, Color(char_data.accent, 0.2), 1.2, 8.0)
		draw_arc(mouse, 10.0, 0, TAU, 20, Color(char_data.accent, 0.6), 1.2, true)
		draw_circle(mouse, 2.0, Color.WHITE)
	draw_combat_hud()
	# 破甲瞬间青电边缘警报 + 低血量/胸口核心受击绯红边警报
	if armor_break_flash > 0.0:
		var ab_a := clampf(armor_break_flash / ARMOR_BREAK_DURATION, 0.0, 1.0) * 0.52
		var abc := Color("42E8FF", ab_a)
		draw_rect(Rect2(0, 56, 1280, 10), abc)
		draw_rect(Rect2(0, 710, 1280, 10), abc)
		draw_rect(Rect2(0, 56, 10, 664), abc)
		draw_rect(Rect2(1270, 56, 10, 664), abc)
	var hp_r_v := player_hp / maxf(1.0, player_max_hp)
	var vig_a := maxf(hurt_flash * 0.72, (0.28 * (0.55 + 0.45 * sin(elapsed * 7.0))) if (phase == "combat" and hp_r_v < 0.32) else 0.0)
	if vig_a > 0.01:
		var vc := Color("FF2244", vig_a)
		draw_rect(Rect2(0, 56, 1280, 14), vc)
		draw_rect(Rect2(0, 706, 1280, 14), vc)
		draw_rect(Rect2(0, 56, 14, 664), vc)
		draw_rect(Rect2(1266, 56, 14, 664), vc)
	if transition_t > 0.0:
		var ta := clampf(transition_t / 0.26, 0.0, 1.0)
		draw_rect(Rect2(0, 0, 1280, 720), Color("080808", ta * 0.65))
		var scan_y := lerpf(66.0, 694.0, 1.0 - ta)
		draw_line(Vector2(26, scan_y), Vector2(1254, scan_y), Color(Display.EF_YELLOW, ta * 0.85), 2.4)
	if tutorial_mode and phase == "combat":
		tutorial.draw_hud(self, self)
	if show_telemetry and phase == "combat":
		budget.draw_hud(self, font, Vector2(FIELD.end.x - 304, FIELD.end.y - 34))
	if phase == "reward":
		draw_reward_overlay()
	elif phase in ["victory", "defeat"]:
		draw_end_overlay()
