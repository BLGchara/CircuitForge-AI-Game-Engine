extends RefCounted
# v0.90–v0.95 测绘地图、铺屏泰坦击破、满上限开火与高弹幕优化回归测试套件

const Circuit = preload("res://scripts/circuit.gd")
static func _test_v090_maps(ctx: SceneTree) -> void:
	var a = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	a.bot_control = true
	a.setup_run(0, 1, 9001)
	var ids = ["cryo_basin", "ochre_foundry", "astral_sanctum"]
	var keys = ["id", "code", "name", "floor_a", "floor_b", "ambient", "plate_line", "conduit", "hazard",
		"wall_fill", "wall_side", "wall_top", "wall_edge", "wall_trim", "shadow", "accent_soft", "stencil"]
	ctx.check(ctx.V57Roster.MAP_THEMES.size() == 3 and a.TERRAIN_NAMES.size() == 10, "v0.90 三战区与十地形")
	var merged_counts = [5, 4, 8, 2, 8, 2, 3, 4, 6, 8]
	for i in ids.size():
		var w: int = [1, 3, 7][i]
		a.start_wave(w)
		var sector = ctx.V57Roster.theme_for_wave(w, a.is_boss_wave(w))
		ctx.check(sector.has_all(keys) and sector.id == ids[i] and sector.code == "0%d" % (i + 1)
			and a.theme == sector and not a.obstacles.is_empty(), "v0.90 波次色板与障碍物 " + ids[i])
		# 首领使用专属四柱，额外用圣殿色板逐一重绘普通地形，覆盖全部 30 种组合。
		for tid in 10:
			a.obstacles.clear()
			a.terrain_id = tid
			a.terrain_name = a.TERRAIN_NAMES[tid]
			a._build_terrain()
			a.spawn_mirrors(w)
			var layout = a.obstacles.duplicate()
			a.queue_redraw()
			await ctx.process_frame
			ctx.check(a.obstacles == layout and a._cover_layout == layout and a._cover_shapes.size() == merged_counts[tid]
				and a._cover_by_index.size() == layout.size() and a._cover_by_index.all(func(block): return block.has("roof")),
				"v0.90 拼接外轮廓且碰撞不变 " + sector.code + " " + a.terrain_name)
	# 两块仅部分相接，2px 的缝合并，3px 的间隙保持独立。
	a.obstacles = [Rect2(400, 300, 80, 40), Rect2(482, 310, 40, 80), Rect2(525, 310, 40, 80)]
	a._rebuild_cover_meshes()
	ctx.check(a._cover_shapes.size() == 2 and a._cover_by_index[0] == a._cover_by_index[1]
		and a.obstacles[0].end.x == 480 and a.obstacles[1].position.x == 482, "v0.90 邻边 2.5px 容差仅用于视觉拼接")
	ctx.check(a.SPECIAL_STAGES.size() == 9, "v0.90 九种奇遇地面标记")
	for stage in a.SPECIAL_STAGES:
		a.start_special_wave(2, stage)
		a.queue_redraw()
		await ctx.process_frame
		ctx.check(a.special_stage.id == stage and not a.obstacles.is_empty() and a._cover_layout == a.obstacles
			and a.theme == ctx.V57Roster.theme_for_wave(2), "v0.90 奇遇场地初始化 " + stage)
	await _v090_cover_hits(ctx, a)
	a.free()

static func _v090_cover_hits(ctx: SceneTree, a: Node2D) -> void:
	a.setup_run(0, 1, 9010)
	var p = Vector2(480, 340)
	a.obstacles = [Rect2(480, 300, 48, 80)]
	a.mirrors.clear()
	a.props.clear()
	a.spawn_obstacle_hit(0, p, Color.PINK, Vector2.RIGHT)
	ctx.check(a.obstacle_hits.size() == 1 and a.obstacle_hits[0].ob == 0 and a.obstacle_hits[0].p == p
		and a.obstacle_hits[0].dir == Vector2.RIGHT and a.obstacle_hits[0].col == Color.PINK
		and a.obstacle_hits[0].life == 0.20 and a.obstacle_hits[0].max_life == 0.20
		and a.sparks.size() in [2, 3] and a.sparks[0].v.x < 0.0, "v0.90 掩体着弹坐标、方向、颜色与火花")
	for i in 40:
		a.spawn_obstacle_hit(0, p + Vector2(0, i), Color.SKY_BLUE)
	ctx.check(a.obstacle_hits.size() == a.MAX_OBSTACLE_HITS and a.MAX_OBSTACLE_HITS == 24
		and a.obstacle_hits[-1].p == p + Vector2(0, 39) and a.sparks.size() <= a.budget.effective_max_sparks(),
		"v0.90 保留最近 24 次命中且火花不超预算")
	a._physics_process(0.10)
	ctx.check(a.obstacle_hits.size() == 24 and is_equal_approx(a.obstacle_hits[0].life, 0.10), "v0.90 掩体高光寿命递减")
	a._physics_process(0.11)
	ctx.check(a.obstacle_hits.is_empty(), "v0.90 掩体高光在 0.20s 后消失")
	a.launch(p - Vector2(3, 0), Vector2(200, 0), {})
	a.advance_shots(0.04)
	ctx.check(a.shots.is_empty() and a.obstacle_hits.size() == 1 and a.obstacle_hits[0].p.is_equal_approx(p)
		and a.obstacle_hits[0].col == a.Display.MINT, "v0.90 玩家实弹终止时回溯至掩体边缘")
	a.launch(p - Vector2(3, 0), Vector2(200, 0), {"ricochet": 1})
	a.advance_shots(0.04)
	ctx.check(a.shots.size() == 1 and a.shots[0].v.x < 0 and a.obstacle_hits.size() == 2
		and a.obstacle_hits[-1].col == a.Display.CYAN, "v0.90 弹射保留反弹与青色闪光")
	a.spawn_enemy_bullet(p - Vector2(1, 0), Vector2(240, 0), 3.0, Color.RED)
	var enemy_color: Color = a.enemy_shots[-1].color
	a.advance_enemy_shots(0.04)
	ctx.check(a.enemy_shots.is_empty() and a.obstacle_hits.size() == 3 and a.obstacle_hits[-1].col == enemy_color
		and a.obstacle_hits[-1].p.is_equal_approx(p), "v0.90 敌弹命中使用实际威胁色")
	a.queue_redraw()
	await ctx.process_frame
	a.setup_run(1, 1, 9011)
	ctx.check(a.obstacle_hits.is_empty(), "v0.90 新局清除掩体命中")
	a.board.clear_layer(false)
	a.board.clear_layer(true)
	a.start_wave(1)
	a.obstacles = [Rect2(480, 300, 48, 80)]
	a.mirrors.clear()
	a.props.clear()
	a.pilot = p - Vector2(132, 0)
	a.aim = Vector2.RIGHT
	a.sustain_beam(0.8)
	a.sustain_beam(0.01)
	ctx.check(a.obstacle_hits.size() == 1 and a.obstacle_hits[0].p.is_equal_approx(p)
		and is_equal_approx(a._beam_ob_hit_cd, 0.07), "v0.90 持续光束只在掩体末端触发且节流")
	a.bot_fire = true
	a._physics_process(0.08)
	a.bot_fire = false
	ctx.check(a.obstacle_hits.size() == 2, "v0.90 持续照射在冷却结束后再次闪光")
	a.start_wave(2)
	ctx.check(a.obstacle_hits.is_empty() and a._beam_ob_hit_cd == 0.0, "v0.90 换波清除掩体命中与激光冷却")
	a.spawn_obstacle_hit(0, a.obstacles[0].position, Color.WHITE)
	a.enter_hub(false, false)
	ctx.check(a.obstacle_hits.is_empty(), "v0.90 进入安全屋清除掩体命中")

static func _test_v091(ctx: SceneTree) -> void:
	const GameScript = preload("res://scripts/game.gd")
	const ArenaScript = preload("res://scripts/arena.gd")
	const Display = preload("res://scripts/instruments.gd")
	const TechTree = preload("res://scripts/tech_tree.gd")
	const Pattern = preload("res://scripts/pattern.gd")
	const NlForge = preload("res://scripts/nl_forge.gd")
	const ApiAuditor = preload("res://scripts/api_auditor.gd")
	const Circuit = preload("res://scripts/circuit.gd")

	# 1) 备战页左下角自由切换 A/B 技能（不依赖科技节点解锁）
	var g = GameScript.new()
	var ppath = "user://smoke_v091_profile_%d.json" % OS.get_process_id()
	g.profile_path = ppath
	ctx.root.add_child(g)
	g.mode_name = "setup"
	g.selected_char = 0
	var r_a: Rect2 = g.setup_skill_branch_btn(0)
	var r_b: Rect2 = g.setup_skill_branch_btn(1)
	ctx.check(r_a.size.x > 160.0 and r_b.size.x > 160.0 and not r_a.intersects(r_b), "v0.91 备战页左下角 A/B 技能切换卡互不重叠")
	ctx.check(String(TechTree.compute_bonuses(g.profile_data).skill_branch.get("vanguard", "a")) == "a", "v0.91 默认装配 A 技能")
	var sw_v = TechTree.set_skill_branch("vanguard", "b", ppath)
	var sw_p = TechTree.set_skill_branch("prism", "b", ppath)
	var sw_s = TechTree.set_skill_branch("striker", "b", ppath)
	ctx.check(bool(sw_v.ok) and String(sw_v.profile.skill_branch.vanguard) == "b", "v0.91 零科技点也可自由切换至 B 技能分支")
	ctx.check(bool(sw_p.ok) and bool(sw_s.ok) and String(sw_s.profile.skill_branch.prism) == "b" and String(sw_s.profile.skill_branch.striker) == "b", "v0.91 全三名机师均开放 A/B 自由切换")
	g.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ppath))

	# 2) 全六套 A/B 纯技能机制侧重（完全独立于武器子弹与芯片触发）
	var a = ArenaScript.new()
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	a.bot_control = true
	# 2a) 零式 A vs B
	a.setup_run(0, 1, 9101)
	a.board.unlimited = true
	a.board.equip(false, 1, "分裂")
	a.board.equip(false, 2, "爆炸")
	a.plan = a.board.compile_plan()
	a.start_wave(2)
	a.tech_skill_branch["vanguard"] = "a"
	a.shots.clear()
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and a.overdrive_t > 1.5 and a.shots.size() >= 5 and bool(a.shots[0].get("pure_skill", false)) and a.shots[0].steps.is_empty(), "v0.91 零式 A 相位过载纯技能针零子弹词条污染")
	a.tech_skill_branch["vanguard"] = "b"
	a.shots.clear()
	a.overdrive_t = 0.0
	a.player_armor = 6.0
	a.enemy_shots = [{"p": a.pilot + Vector2(72, 0), "v": Vector2.LEFT * 140.0, "dmg": 10.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and a.enemy_shots.is_empty() and a.player_armor > 6.0 and a.overdrive_t == 0.0 and a.shots.size() >= 6 and bool(a.shots[0].get("pure_skill", false)), "v0.91 零式 B 离子力场盾与 A 形成真实机制分野")
	# 2b) 棱镜 A vs B
	a.setup_run(1, 1, 9102)
	a.start_wave(2)
	a.tech_skill_branch["prism"] = "a"
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and a.pylons.size() == 1 and a.skill_domes.is_empty(), "v0.91 棱镜 A 部署全息折光塔")
	a.tech_skill_branch["prism"] = "b"
	a.pylons.clear()
	a.aim = Vector2.RIGHT
	a.enemies = [a.make_enemy("shielder", a.pilot + Vector2(132, 0))]
	a.enemies[0].shield_hp = 50.0
	a.enemy_shots = [{"p": a.pilot + Vector2(132, 0), "v": Vector2.RIGHT * 200.0, "dmg": 10.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	var b_x0: float = float(a.enemy_shots[0].p.x)
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and a.skill_domes.size() == 1 and a.pylons.is_empty(), "v0.91 棱镜 B 展开寒光折跃穹顶")
	a._physics_process(0.16)
	var b_travel: float = float(a.enemy_shots[0].p.x) - b_x0 if not a.enemy_shots.is_empty() else 999.0
	ctx.check(float(a.enemies[0].shield_hp) < 50.0 and b_travel < 24.0, "v0.91 寒光折跃穹顶减速敌弹并脉冲破盾")
	# 2c) 绯刃 A vs B
	a.setup_run(2, 1, 9103)
	a.start_wave(2)
	a.tech_skill_branch["striker"] = "a"
	var p0_a: Vector2 = a.pilot
	a.aim = Vector2.RIGHT
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and a.pilot.distance_to(p0_a) > 60.0 and a.invuln >= 0.4, "v0.91 绯刃 A 线性瞬斩位移")
	a.tech_skill_branch["striker"] = "b"
	var p0_b: Vector2 = a.pilot
	a.enemies = [a.make_enemy("scout", p0_b + Vector2(50, 0))]
	a.enemies[0].hp = 4.0
	a.enemy_shots = [{"p": p0_b + Vector2(45, 0), "v": Vector2.LEFT * 120.0, "dmg": 8.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.dash_cd = 1.1
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and a.pilot.distance_to(p0_b) < 0.5 and a.skill_vortexes.size() == 1 and a.enemy_shots.is_empty() and a.skill_energy >= 1.15 and a.dash_cd == 0.0, "v0.91 绯刃 B 原地绯月回旋斩削弹斩杀返能刷冲刺")

	# 3) 三名大型机械泰坦首领 + 加速指挥官
	a.setup_run(0, 4, 9104)
	a.wave = 3
	var fast_cmd: Dictionary = a.make_enemy("commander", a.FIELD.get_center())
	ctx.check(float(fast_cmd.speed) >= 110.0, "v0.91 战区指挥官移速提升至 112+")
	# 3a) 蜂巢母舰（护卫在场 70% 减伤，清完护卫恢复 100%）
	var hive = ctx._v56_spawn(a, "hive_sovereign")
	ctx.check(float(hive.radius) == 60.0 and float(hive.max_hp) > 2900.0, "v0.91 蜂巢母舰为 60px 核心巨型高耐久泰坦首领")
	a._spawn_hive_guards(hive, 2)
	ctx.check(a._hive_guards(hive).size() == 2, "v0.91 蜂巢母舰召唤 2 架蜂巢护卫")
	var hp_before_dr: float = float(hive.hp)
	a.damage_enemy(0, 100.0, hive.p)
	ctx.check(is_equal_approx(hp_before_dr - float(hive.hp), 30.0), "v0.91 护卫在场时蜂巢母舰精确享受 70% 减伤")
	for gi in range(a.enemies.size() - 1, -1, -1):
		if a.enemies[gi].kind == "hive_guard":
			a.damage_enemy(gi, 99999.0, a.enemies[gi].p)
	ctx.check(a._hive_guards(hive).is_empty(), "v0.91 清空所有蜂巢护卫")
	var hp_after_clear: float = float(hive.hp)
	a.damage_enemy(0, 100.0, hive.p)
	ctx.check(is_equal_approx(hp_after_clear - float(hive.hp), 100.0), "v0.91 清完护卫后蜂巢母舰恢复 100% 正常伤害")
	# 3b) 星瀑炽天使（8 套花式几何弹幕 + 50% 终幕强化）
	var seraph = ctx._v56_spawn(a, "starfall_seraph")
	ctx.check(float(seraph.radius) == 60.0 and float(seraph.max_hp) > 2800.0, "v0.91 星瀑炽天使 60px 核心高血量")
	var seraph_shots = 0
	for pat in 8:
		a.enemy_shots.clear()
		seraph.boss_pattern = pat
		seraph.hp = float(seraph.max_hp) * (0.45 if pat >= 4 else 0.90)
		a._seraph_attack(seraph, pat, Vector2.LEFT)
		seraph_shots += a.enemy_shots.size()
	ctx.check(seraph_shots >= 100, "v0.91 星瀑炽天使 8 套花式弹幕高频齐发")
	# 3c) 时律方尖碑（超频锚点破甲减速 + 停滞定格折返弹幕）
	var chrono = ctx._v56_spawn(a, "chrono_monolith")
	ctx.check(float(chrono.radius) == 60.0 and float(chrono.max_hp) > 2800.0, "v0.91 时律方尖碑 60px 核心高血量")
	a._spawn_chrono_anchors(chrono)
	ctx.check(a._chrono_anchors(chrono).size() == 2, "v0.91 时律方尖碑部署时律锚点弱点")
	a.spawn_enemy_bullet(a.pilot + Vector2(180, 0), Vector2.LEFT * 200.0, 10.0, Display.RED)
	for ai in range(a.enemies.size() - 1, -1, -1):
		if a.enemies[ai].kind == "chrono_anchor":
			a.damage_enemy(ai, 99999.0, a.enemies[ai].p)
			break
	ctx.check(float(chrono.get("vuln_t", 0.0)) >= 3.0, "v0.91 击破时律锚点对首领施加易伤破防")
	chrono.chrono_phase = "hyper"
	chrono.chrono_t = 0.05
	a.enemy_shots = [{"p": Vector2(600, 260), "v": Vector2.UP * 180.0, "dmg": 10.0, "r": 5.0, "life": 4.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.advance_enemies(0.10)
	ctx.check(chrono.chrono_phase == "stasis" and float(a.enemy_shots[0].get("stasis_t", 0.0)) > 0.5, "v0.91 时律停滞阶段冻结在场敌弹")
	a.advance_enemy_shots(0.95)
	var redir_dir: Vector2 = Vector2(a.enemy_shots[0].v).normalized()
	var expect_dir: Vector2 = Vector2(a.enemy_shots[0].p).direction_to(a.pilot)
	ctx.check(redir_dir.dot(expect_dir) > 0.85, "v0.91 时律停滞解冻后敌弹朝机师位置折返急射")

	# 4) 改装间可走位·可闪避·可放技能迷你靶场 + 严防带能回战
	a.setup_run(0, 1, 9105)
	a.start_wave(2)
	a.enter_hub(false, false)
	a.skill_energy = 1.25
	a.enter_intermission()
	ctx.check(a.phase == "intermission" and a.active_field() == a.TEST_BAY, "v0.91 改装间激活可移动 TEST_BAY 靶场")
	var bp0: Vector2 = a.pilot
	a.bot_move = Vector2.RIGHT
	a._physics_process(0.12)
	a.bot_move = Vector2.ZERO
	ctx.check(a.pilot.x > bp0.x + 12.0, "v0.91 改装间靶场支持 WASD 自由走位")
	ctx.check(a.trigger_dash() and a.dash_t > 0.0, "v0.91 改装间靶场支持冲刺闪避")
	a.skill_energy = 4.0
	ctx.check(a.trigger_skill(), "v0.91 改装间靶场支持施放机师技能")
	a.bench_target_count = 5
	a.bench_targets_move = true
	a._rebuild_bench_dummies()
	ctx.check(a.enemies.size() == 5, "v0.91 改装间支持切换 1/3/5 靶机与巡逻开关")
	a._restore_pre_bench_state()
	ctx.check(is_equal_approx(a.skill_energy, 1.25), "v0.91 退出改装间精确还原进台前技能充能防白嫖")

	# 5) 试制外观的尺寸定瓦、矢量烘焙、多状态与滑条重测。
	var sakura = NlForge.parse("樱花子弹")
	ctx.check(sakura.ok and sakura.spec.steps.size() == 1 and sakura.spec.steps[0].op == "visual" and sakura.spec.steps[0].shape == "petal" and sakura.spec.steps[0].palette == "sakura" and sakura.watts == 4, "樱花子弹按基础功耗核定")
	var fist = NlForge.parse("拳头型子弹")
	ctx.check(fist.ok and fist.spec.steps.size() == 1 and fist.spec.steps[0].op == "visual" and fist.spec.steps[0].shape == "custom"
		and fist.spec.steps[0].label == "铁拳" and ctx.V59Pattern.validate_primitives(fist.spec.steps[0].primitives) == "", "离线铁拳由安全矢量图元构成")
	var fist_layer: Dictionary = fist.spec.steps[0]
	var texture := Display.get_custom_visual_texture(fist_layer)
	# 无头驱动不支持纹理回读，直接验证同一烘焙器的源图。窗口回归另验 GPU 纹理。
	var pixels := Display._bake_visual_image(fist_layer)
	ctx.check(texture != null and texture.get_size() == Vector2(64, 64) and pixels.get_pixel(32, 32).a > 0.99
		and pixels.get_used_rect().size.x > 24 and pixels.get_pixel(0, 0).a == 0.0, "铁拳纹理为 64×64，轮廓外透明且中心不透明")
	var small: Dictionary = fist.spec.duplicate(true)
	var large: Dictionary = fist.spec.duplicate(true)
	small.steps[0].scale = 0.85
	large.steps[0].scale = 1.50
	ctx.check(Circuit.shot_hit_radius({"visuals":large.steps}) > Circuit.shot_hit_radius({"visuals":small.steps})
		and NlForge.evaluate_balance(large).watts > NlForge.evaluate_balance(small).watts, "放大矢量铁拳同时扩大判定与功耗")
	var base_ps = NlForge.parse("穿透2个，索敌")
	var sword_ps = NlForge.parse("像剑一样的青色剑气，穿透2个，索敌")
	ctx.check(sword_ps.ok and sword_ps.spec.steps.any(func(s): return s.op == "visual" and s.shape == "sword" and s.palette == "jade" and s.accent == "aura_arc")
		and sword_ps.recipe.size_watts == 1 and sword_ps.watts > base_ps.watts and sword_ps.price > base_ps.price
		and sword_ps.recipe.wildcards == base_ps.recipe.wildcards, "大号青色剑气按尺寸增加功耗和价格，无额外核心")
	var user_zone = NlForge.parse("子弹路径生成场域，寒缓，剧毒，易伤，持续4秒，减速40%，混乱敌人")
	ctx.check(user_zone.ok and user_zone.spec.steps.size() == 4 and user_zone.spec.steps[0].op == "zone" and is_equal_approx(float(user_zone.spec.steps[0].seconds), 3.5) and is_equal_approx(float(user_zone.spec.steps[0].power), 0.40) and "3.5" in user_zone.ai_note, "v0.91 泛型场域总-分语法与三状态组合本地完美过审并自动 4.0→3.5 软钳制")
	var api_clamp_resp = ctx._v59_response(JSON.stringify({"approved":true,"spec":{"name":"霜径","watts":6,"steps":[{"op":"zone","trigger":"trail","element":"ice","effect":"slow","radius":36,"seconds":4.0,"power":0.40}]},"rationale":"沿途生成寒冰路径"}))
	var api_clamped = ApiAuditor.parse_and_verify_audit_response(0, 200, api_clamp_resp, "霜径", "寒冰路径持续4秒", 3)
	ctx.check(api_clamped.ok and is_equal_approx(float(api_clamped.spec.steps[0].seconds), 3.5) and "3.5" in api_clamped.ai_note, "v0.91 外接审核数值微超限 4.0→3.5 软钳制不冷漠拒单")
	# 滑条微调 + 外观切换 + 实时重测 + 保存校验
	var lab_scene = load("res://scenes/lab.tscn").instantiate()
	ctx.root.add_child(lab_scene)
	var fm: CanvasLayer = lab_scene.nl_modal
	var tmp_lib = "user://smoke_v091_lib_%d.json" % OS.get_process_id()
	fm.library_path = tmp_lib
	fm.open_modal("lab")
	fm._use_prompt("分裂3发，48度，每发45%")
	ctx.check(fm.tune_panel.visible and fm.review.ok, "v0.91 试制工坊展开实时参数微调面板")
	var w_before_vis: int = int(fm.review.watts)
	ctx.check(fm.toggle_visual_step() and fm.working_spec.steps[-1].scale == 1.0 and int(fm.review.watts) == w_before_vis, "标准尺寸棱晶不改变功耗")
	ctx.check(fm.cycle_visual_attr("shape") and fm.cycle_visual_attr("palette") and fm.review.ok, "v0.91 实时轮换外观外形与配色即时生效")
	ctx.check(fm.tune_param(0, "count", 9) and fm.tune_param(0, "angle", 1) and fm.tune_param(0, "ratio", 1.0) and fm.review.ok, "密集九发在新功耗上限内可试射")
	fm.core_sliders.mult.slider.value = 3.0
	ctx.check(fm.review.audit_status == "overpowered" and fm.review.unclamped_watts > 64 and "上限" in fm.preview_lbl.text
		and ("%d W" % fm.review.unclamped_watts) in fm.watts_lbl.text and fm.watts_lbl.get_theme_color("font_color") == Display.RED, "滑条超瓦立即标红并显示实际功耗")
	fm._trigger_rebalance()
	ctx.check(fm.review.ok and fm.save_current_to_library(), "v0.91 一键 AI 自动调平并成功持久化至仓库")
	var saved_v091 = NlForge.load_library(tmp_lib)
	ctx.check(saved_v091.size() == 1 and NlForge.is_entry_usable(saved_v091[0]), "v0.91 滑条微调后蓝图指纹完整可用")
	fm.close_modal()
	lab_scene.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_lib))
	a.free()

static func _test_v092(ctx: SceneTree) -> void:
	const ArenaScript = preload("res://scripts/arena.gd")
	const Handbook = preload("res://scripts/handbook.gd")
	var a = ArenaScript.new()
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	a.bot_control = true

	# 1) 信用信标方案 A：离开暂停不清空进度 + 速通红线内剩余信标 +20% 增值自动结算 + 超时清场不白送
	a.setup_run(0, 1, 9201)
	a.start_wave(2)
	ctx.check(a.sector_event.kind == "bounty_beacon" and int(a.sector_event.triggers_left) == 3, "v0.92 偶数波生成 3 次占点信标")
	a.pilot = Vector2(a.sector_event.p) + Vector2(260, 0)
	a.advance_sector_event(5.0)
	ctx.check(is_equal_approx(float(a.sector_event.capture_t), 0.0) and a.pickups.is_empty(), "v0.92 站在圈外不自动倒计时产金")
	a.pilot = Vector2(a.sector_event.p)
	a.advance_sector_event(1.1)
	a.pilot = Vector2(a.sector_event.p) + Vector2(260, 0)
	a.advance_sector_event(2.0)
	ctx.check(is_equal_approx(float(a.sector_event.capture_t), 1.1) and not bool(a.sector_event.capturing), "v0.92 躲弹离开圆环进度暂停不清空")
	a.pilot = Vector2(a.sector_event.p)
	a.advance_sector_event(0.95)
	ctx.check(int(a.sector_event.triggers_left) == 2 and a.pickups.size() == 1 and int(a.pickups[0].amount) == 10, "v0.92 累计站圈 2.0s 产出 10G 并刷新下一枚")
	# 速通红线（10.0s <= 18.0s）清场：剩余 2 枚按 +20%（12G/枚）= +24G 结算！
	a.pickups.clear()
	a.special_stage.clear()
	a.wave_timer = 10.0
	var g_before_sr: int = a.credits
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.016)
	ctx.check(a.credits == g_before_sr + 24 and a.sector_event.is_empty() and "速通" in a.banner_text, "v0.92 速通清场将剩余 2 枚未结算信标按 +20% 增值结算 +24G")
	# 超出速通红线（25.0s > 18.0s）清场：不发放速通溢价
	a.start_wave(2)
	a.pickups.clear()
	a.special_stage.clear()
	a.wave_timer = 25.0
	var g_before_slow: int = a.credits
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.016)
	ctx.check(a.credits == g_before_slow and a.sector_event.is_empty(), "v0.92 超出速通线清场不白送速通溢价，鼓励前期主动占点")

	# 2) 极简新波次播报（不含地形/信标长串后缀）
	a.start_wave(4)
	ctx.check(not ("地形：" in a.banner_text) and not ("信用信标" in a.banner_text) and "第 4" in a.banner_text, "v0.92 新波次播报精炼去噪")

	# 3) 暂停菜单极简 4 键 + 移除「角色与难度」 + 危险键二次点击防误触确认
	a.setup_run(0, 1, 9202)
	a.start_wave(3)
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(a.settings_open and a.settings_page == 0 and a.settings_btn(9) == Rect2(), "v0.92 暂停菜单彻底移除易误触的「角色与难度」")
	# 首次点击「重新开始本局」仅武装确认，不销毁第 3 波进度
	ctx._v53_click(a, a.settings_menu_btn(2).get_center())
	ctx.check(a.settings_open and a.pause_confirm == "restart" and a.wave == 3, "v0.92 首击重开武装防误触确认，保留本局进度")
	# 超时 3 秒自动取消确认
	a._physics_process(3.0)
	ctx.check(a.pause_confirm == "" and a.wave == 3, "v0.92 暂停确认超时自动归零")
	# 连续两次点击才真正重开至第 1 波
	ctx._v53_click(a, a.settings_menu_btn(2).get_center())
	ctx._v53_click(a, a.settings_menu_btn(2).get_center())
	ctx.check(not a.settings_open and a.wave == 1 and a.pause_confirm == "", "v0.92 二次点击确认后重开本局")
	# 首次点击「返回主标题」仅武装确认，不触发信号
	var returned_title = [false]
	a.return_to_title.connect(func(): returned_title[0] = true)
	ctx._v53_key(a, KEY_ESCAPE)
	ctx._v53_click(a, a.settings_menu_btn(3).get_center())
	ctx.check(a.settings_open and a.pause_confirm == "title" and not returned_title[0], "v0.92 首击返回主标题武装确认不误退")
	ctx._v53_click(a, a.settings_menu_btn(3).get_center())
	ctx.check(not a.settings_open and returned_title[0], "v0.92 二次点击确认后安全返回主标题")

	# 4) 带立绘的「机师图鉴」与「敌机与 7 大首领图鉴」完整覆盖并可无错绘制
	ctx.check(Handbook.CATEGORIES.size() == 8 and Handbook.CATEGORIES[6].name == "机师图鉴" and Handbook.CATEGORIES[7].name == "敌机图鉴", "v0.92 手册新增 07 机师图鉴 与 08 敌机图鉴")
	ctx.check(Handbook.CATEGORIES[6].topics.size() == 3 and Handbook.CATEGORIES[7].topics.size() == 9, "v0.92 覆盖 3 名机师与常规敌机+指挥官+7 大首领")
	var topics := {}
	for category in Handbook.CATEGORIES:
		for topic in category.topics:
			topics[topic.title] = topic
	var limits: Array = topics["全场场域数量限制"].points
	ctx.check("14 块" in limits[0][1] and "最早" in limits[0][1] and "引力黑洞" in limits[1][0] and "2 座" in limits[1][1]
		and "3 层" in limits[1][1] and "星焰燃烧区" in limits[2][0] and "6 座" in limits[2][1] and "4 层" in limits[2][1], "手册区分全场场域名额和叠层上限")
	var forge_text := str(topics["试制工坊与高瓦构筑"])
	for term in ["12 个玩法动作", "2 层外观", "3 种不同子效果", "36 帧", "真实命中", "64W", "纯电能", "+6W"]:
		ctx.check(term in forge_text, "手册试制说明包含 " + term)
	for ci in [6, 7]:
		for tp in Handbook.CATEGORIES[ci].topics:
			ctx.check(tp.has("portrait") and not Dictionary(tp.portrait).is_empty(), "v0.92 图鉴条目携带 2D 立绘引用 " + String(tp.title))
	a.settings_open = true
	a.settings_page = 2
	for ci in [6, 7]:
		a.handbook_cat = ci
		a.handbook_topic = 0 if ci == 6 else 6
		a.queue_redraw()
		await ctx.process_frame

	# 5) 七大首领差异化机动 AI、距离感知招式选池与熔核冲撞/相位闪现预警技能
	a.settings_open = false
	a.setup_run(0, 4, 9205)
	a.pilot = Vector2(360, 360)
	var b_forge = ctx._v56_spawn(a, "abyss_forge")
	b_forge.p = Vector2(820, 360)
	var b_weaver = a.make_enemy("boss", Vector2(820, 360))
	b_weaver.boss_id = "prism_weaver"
	b_weaver.p = Vector2(560, 360)
	var v_forge: Vector2 = a._boss_desired_velocity(b_forge, 0.05, Vector2.LEFT, 460.0)
	var v_weaver: Vector2 = a._boss_desired_velocity(b_weaver, 0.05, Vector2.LEFT, 200.0)
	ctx.check(v_forge.x < -10.0 and v_weaver.x > 10.0, "v0.92 深渊熔炉主动压迫逼近，折光织网者贴脸主动风筝拉开")
	# 招式距离感知不连重
	b_forge.last_pat = 0
	var p_pick: int = a._pick_boss_pattern(b_forge, 7, 150.0)
	ctx.check(p_pick != 0 and p_pick >= 0 and p_pick < 7, "v0.92 首领招式按距离加权且绝不连续重复同招")
	# 深渊熔炉带 0.65s 预警轨道的熔核冲撞 + 熔岩尾迹
	b_forge.rush_cd = 0.01
	b_forge.fire_cd = 1.0
	a.boss_hazards.clear()
	a._boss_desired_velocity(b_forge, 0.05, Vector2.LEFT, 360.0)
	ctx.check(float(b_forge.rush_warn) > 0.5, "v0.92 深渊熔炉先进入 0.65s 冲撞预警轨道")
	a._boss_desired_velocity(b_forge, 0.70, Vector2.LEFT, 360.0)
	var rush_v: Vector2 = a._boss_desired_velocity(b_forge, 0.10, Vector2.LEFT, 300.0)
	ctx.check(rush_v.length() > float(b_forge.speed) * 2.5 and a.boss_hazards.any(func(h): return h.kind == "lava_zone"), "v0.92 预警结束后高速熔核冲撞并铺设熔岩尾迹")
	# 6) 三大铺屏巨型泰坦首领：专属战区地形 + 满屏舰体/翼展碰撞区 + 机师防穿模 + 核心 100% / 装甲翼体 80% 双区受击
	for pair in [["hive_sovereign", 3, "right"], ["starfall_seraph", 2, "top"], ["chrono_monolith", 4, "right"]]:
		var t_bid: String = String(pair[0])
		var want_obs: int = int(pair[1])
		var side_kind: String = String(pair[2])
		a.setup_run(0, 4, 9206)
		a.campaign_boss_id = t_bid
		a.start_wave(10)
		ctx.check(a.obstacles.size() == want_obs, "v0.92 巨型泰坦首领 %s 启用专属地形 (%d 掩体)" % [t_bid, want_obs])
		if side_kind == "top":
			ctx.check(a.pilot.y >= a.FIELD.end.y - 130.0 and absf(a.pilot.x - a.FIELD.get_center().x) < 20.0, "v0.92 星瀑炽天使纵版战区机师于底部正中出场仰攻")
		var tb = ctx._v56_spawn(a, t_bid)
		tb.p = Vector2(a.FIELD.get_center().x, a.FIELD.position.y + 126.0) if side_kind == "top" else Vector2(a.FIELD.end.x - 104.0, a.FIELD.get_center().y)
		var hr: Rect2 = a._titan_hull_rect(tb)
		if side_kind == "top":
			ctx.check(hr.size.x >= 900.0 and hr.position.y >= 120.0, "v0.92 星瀑炽天使横跨顶部千像素翼展且避开顶栏血条")
		else:
			ctx.check(hr.size.y >= 500.0 and hr.end.x <= a.FIELD.end.x + 2.0, "v0.92 巨型泰坦 %s 竖贯右侧整面屏幕高度" % t_bid)
		var pushed: Vector2 = a._push_out_of_titan_hulls(hr.get_center(), 18.0)
		ctx.check(not hr.has_point(pushed), "v0.92 机师被安全推离巨型首领舰体不穿模 (%s)" % t_bid)
		# 双区弹丸受击：命中核心 100% 伤害 vs 命中远处翼展/舰体 80% 伤害
		a.shots.clear()
		var core_hp0: float = float(tb.hp)
		a.launch(tb.p, Vector2.RIGHT * 10.0, {}, 100.0)
		a.advance_shots(0.01)
		var core_dmg: float = core_hp0 - float(tb.hp)
		var hull_pt: Vector2 = Vector2(hr.position.x + 30.0, hr.get_center().y) if side_kind == "top" else Vector2(hr.get_center().x, hr.position.y + 28.0)
		var hull_hp0: float = float(tb.hp)
		a.launch(hull_pt, Vector2.RIGHT * 10.0, {}, 100.0)
		a.advance_shots(0.01)
		var hull_dmg: float = hull_hp0 - float(tb.hp)
		ctx.check(is_equal_approx(core_dmg, 100.0) and is_equal_approx(hull_dmg, 80.0), "v0.92 巨型首领 %s 双区命中精度：核心 100%% / 装甲舰体 80%%" % t_bid)
		# 验证三巨像专属地面与机体绘制全程无错
		a.queue_redraw()
		await ctx.process_frame
	# 验证激光照射星瀑炽天使远端翼展同样结算 80% 装甲伤害
	a.setup_run(1, 4, 9207)
	a.campaign_boss_id = "starfall_seraph"
	a.start_wave(10)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var ser_l: Dictionary = a.enemies[0]
	ser_l.p = Vector2(a.FIELD.get_center().x, a.FIELD.position.y + 126.0)
	var wing_l = Vector2(a._titan_hull_rect(ser_l).position.x + 48.0, a._titan_hull_rect(ser_l).get_center().y)
	a.pilot = wing_l + Vector2(0.0, 180.0)
	a.aim = Vector2.UP
	var l_hp0: float = float(ser_l.hp)
	for _bi in 20:
		a.sustain_beam(0.05)
	ctx.check(float(ser_l.hp) < l_hp0 and a.plan.laser, "v0.92 专属激光照射炽天使远端翼展同样有效造成 80% 伤害")
	a.free()

static func _test_v093(ctx: SceneTree) -> void:
	const ArenaScript = preload("res://scripts/arena.gd")
	var a = ArenaScript.new()
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	a.bot_control = true

	# 1) 时律方碑连续两轮全清双锚点 → 触发 6.0s 深度击破（停移动/停火/+50% 不与 vuln 叠乘/35% 单次承伤重启/恢复后上限 125 & 2.5s 免疫）
	a.setup_run(0, 4, 9301)
	a.campaign_boss_id = "chrono_monolith"
	a.start_wave(10)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var chrono: Dictionary = a.enemies[0]
	for round_i in 2:
		a._spawn_chrono_anchors(chrono)
		for ai in range(a.enemies.size() - 1, -1, -1):
			if a.enemies[ai].kind == "chrono_anchor":
				a.damage_enemy(ai, 99999.0, a.enemies[ai].p)
	ctx.check(float(chrono.break_t) >= 5.9 and bool(chrono.break_deep) and int(chrono.break_count) == 1, "v0.93 时律方碑连续两轮清双锚点触发 6.0s 深度击破瘫痪")
	ctx.check(a._boss_desired_velocity(chrono, 0.1, Vector2.LEFT, 320.0) == Vector2.ZERO, "v0.93 击破瘫痪期首领完全停止移动")
	var c_shots0: int = a.enemy_shots.size()
	chrono.fire_cd = 0.01
	a._advance_boss(chrono, 0.5, 0.5, Vector2.LEFT)
	ctx.check(a.enemy_shots.size() == c_shots0 and is_equal_approx(float(chrono.break_t), 5.5), "v0.93 击破瘫痪期首领完全停止攻击与召唤")
	# 击破 +50% 与 vuln +25% 取高值不叠乘
	chrono.vuln_t = 3.0
	var hp_b0: float = float(chrono.hp)
	a.damage_enemy(0, 100.0, chrono.p)
	ctx.check(is_equal_approx(hp_b0 - float(chrono.hp), 150.0), "v0.93 击破期全机体精确承受 +50% 易伤且不与小易伤叠乘")
	# 单次瘫痪承伤触及 35% MaxHP 提前触发 0.5s 紧急重启安全阀
	a.damage_enemy(0, float(chrono.max_hp) * 0.30, chrono.p)
	ctx.check(bool(chrono.break_rebooted) and float(chrono.break_t) <= 0.51, "v0.93 单次击破承伤达 35% MaxHP 触发过载保护紧急重启")
	# 恢复后抗性递进 100→125 且附带 2.5s 击破免疫
	a._advance_boss(chrono, 0.6, 0.6, Vector2.LEFT)
	ctx.check(float(chrono.break_t) == 0.0 and is_equal_approx(float(chrono.break_max), 125.0) and float(chrono.break_immune_t) >= 2.4, "v0.93 击破恢复后上限递进至 125 且获得 2.5s 免疫")

	# 2) 蜂巢母舰护卫全灭护盾崩解 +47 失衡，瘫痪期间无视 -70% 护卫减伤
	a.setup_run(0, 4, 9302)
	a.campaign_boss_id = "hive_sovereign"
	a.start_wave(10)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var hive: Dictionary = a.enemies[0]
	a._spawn_hive_guards(hive, 2)
	for gi in range(a.enemies.size() - 1, -1, -1):
		if a.enemies[gi].kind == "hive_guard":
			a.damage_enemy(gi, 99999.0, a.enemies[gi].p)
	ctx.check(is_equal_approx(float(hive.break_val), 69.0) and int(hive.mech_streak) == 1, "v0.93 蜂巢母舰清双护卫合计灌入 22+47=69 失衡并累积连破")
	a._spawn_hive_guards(hive, 1)
	a._trigger_titan_break(hive)
	var h_hp0: float = float(hive.hp)
	a.damage_enemy(0, 100.0, hive.p)
	ctx.check(is_equal_approx(h_hp0 - float(hive.hp), 150.0), "v0.93 母舰击破瘫痪期黄金护盾壁失效直接承受 +50% 易伤")

	# 3) 星穹炽天使（方案 A）过载翼核点射 + 核心 100% 削韧 vs 巨翼 20% 削韧 + A 分支技能 +35% 削韧
	a.setup_run(0, 4, 9303)
	a.campaign_boss_id = "starfall_seraph"
	a.start_wave(10)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var ser: Dictionary = a.enemies[0]
	a._seraph_spawn_over_nodes(ser)
	ctx.check(float(ser.seraph_over_t) >= 4.4 and ser.seraph_over_nodes.size() == 2, "v0.93 星穹炽天使点亮 2 座亮金过载翼核")
	var em0: Vector2 = a._seraph_emitters(ser)[int(ser.seraph_over_nodes[0].idx)]
	a.shots.clear()
	a.launch(em0, Vector2.UP * 10.0, {}, 9999.0)
	a.advance_shots(0.01)
	ctx.check(not bool(ser.seraph_over_nodes[0].alive) and is_equal_approx(float(ser.break_val), 30.0), "v0.93 点爆 1 座过载翼核立灌 +30 失衡")
	# 核心削韧 100% vs 翼展削韧 20%（精确 5 倍差距）
	ser.break_val = 0.0
	a.damage_enemy(0, 500.0, ser.p, "proj", 0, 0.0, {}, "core")
	var st_core: float = float(ser.break_val)
	ser.break_val = 0.0
	a.damage_enemy(0, 500.0, ser.p + Vector2(200, 0), "proj", 0, 0.0, {}, "hull")
	var st_hull: float = float(ser.break_val)
	ctx.check(st_core > 0.0 and is_equal_approx(st_core, st_hull * 5.0), "v0.93 核心削韧效率精确为远端巨翼的 5 倍（100% vs 20%）")
	# A 分支主动技额外 +35% 削韧
	ser.break_val = 0.0
	a.tech_skill_branch["vanguard"] = "a"
	a.damage_enemy(0, 500.0, ser.p, "skill", 0, 0.0, {}, "core")
	var st_sk_a: float = float(ser.break_val)
	ser.break_val = 0.0
	a.tech_skill_branch["vanguard"] = "b"
	a.damage_enemy(0, 500.0, ser.p, "skill", 0, 0.0, {}, "core")
	var st_sk_b: float = float(ser.break_val)
	ctx.check(is_equal_approx(st_sk_a, st_sk_b * 1.35), "v0.93 进攻型 A 分支技能对巨像失衡条精确享 +35% 额外削韧")

	# 4) 黑市刷新费阶梯递增（8 → 12 → 18 → 26）
	a.setup_run(0, 1, 9304)
	a.wave = 3
	a.enter_hub(true, false)
	a.credits = 200
	ctx.check(a.shop_refresh_cost == 8, "v0.93 黑市初始刷新费 8G")
	a.refresh_shop_stock()
	ctx.check(a.shop_refresh_cost == 12, "v0.93 第二次刷新升至 12G")
	a.refresh_shop_stock()
	ctx.check(a.shop_refresh_cost == 18, "v0.93 第三次刷新升至 18G")
	a.refresh_shop_stock()
	ctx.check(a.shop_refresh_cost == 26, "v0.93 第四次起按 +8G 递进防无脑刷空黑市")

	# 5) 无尽首领击破触发「无尽超限跃升」（独立全伤 ×1.18 + 2W 供电）
	a.setup_run(0, 5, 9305)
	a.endless_mode = true
	a.start_wave(17)
	a.obstacles.clear()
	a.props.clear()
	a.advance_spawns(1.1)
	var dmg_before_oc: float = a.effective_damage_mult()
	var w_before_oc: int = a.bonus_watts
	a.damage_enemy(0, 999999.0, a.enemies[0].p)
	ctx.check(is_equal_approx(a.endless_overclock_mult, 1.18) and is_equal_approx(a.effective_damage_mult(), dmg_before_oc * 1.18) and a.bonus_watts == w_before_oc + 2, "v0.93 无尽首领击破自动触发独立超限增伤 ×1.18 与 +2W 供电")
	a.free()

static func _test_v094_cap_fire_and_validation(ctx: SceneTree) -> void:
	const ArenaScript = preload("res://scripts/arena.gd")
	const LabScene = preload("res://scenes/lab.tscn")
	const PatternScript = preload("res://scripts/pattern.gd")

	# 1) 同时抵达动作、外观和功耗边界，再逐项越界。
	var vis = {"op": "visual", "shape": "sword", "accent": "aura_arc", "palette": "jade", "trail_fx": "ribbon", "scale": 1.1, "spin": 0.0}
	var six_ops = [
		{"op": "star"}, {"op": "ammo", "cost": 2}, {"op": "speed", "factor": 1.3},
		{"op": "turn", "degrees": 15}, {"op": "seek"}, {"op": "blast"}
	]
	var full_ops = six_ops + [{"op":"damage","mult":1.6},{"op":"heavy"},{"op":"wait"},{"op":"pierce","count":1},{"op":"bounce","count":2},ctx.V60Ice]
	ctx.check(PatternScript.validate({"name":"满配","watts":64,"steps":full_ops + [vis, vis]}) == "", "12 玩法 + 2 外观与 64W 同时合法")
	ctx.check(PatternScript.validate({"name": "纯外观", "watts": 1, "steps": [vis]}) == "", "v0.94 单纯外观通过 Pattern.validate")
	ctx.check("12 步" in PatternScript.validate({"name":"十三步","watts":64,"steps":full_ops + [{"op":"wait"}]}), "第 13 个玩法动作越界")
	ctx.check("2 层" in PatternScript.validate({"name":"三外观","watts":4,"steps":[vis, vis, vis]}), "第 3 层外观越界")
	ctx.check("功耗" in PatternScript.validate({"name":"超瓦","watts":65,"steps":full_ops}), "65W 原始配方越界")

	# 2) 满 84 发上限时主发优先挤出次生残弹 + 零出膛不扣弹药/不触发换弹/不播枪声（战役 & 靶场双端）
	var a = ArenaScript.new()
	a.skip_profile_save = true
	a.bot_control = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	var training = LabScene.instantiate()
	ctx.root.add_child(training)
	training.set_physics_process(false)

	var muted_before: bool = ctx.V510Audio.muted
	ctx.V510Audio.muted = false
	for world in [a, training]:
		var is_arena: bool = world == a
		var tag = "v0.94 战役" if is_arena else "v0.94 靶场"
		if is_arena:
			world.setup_run(0, 1, 9401)
			world.obstacles.clear()
			world.props.clear()
		else:
			world.simulation = false
			world.board = Circuit.new(0, 0)
			world.board.clear_layer(false)
			world.plan = world.board.compile_plan()
			world.reset_lab()
		world.budget.set_tier(1)
		var cap: int = world.budget.effective_max_shots()
		ctx.check(cap == 160, tag + " 标准预算上限 160 发")

		# 2a) 满 84 发混合池：3 枚保护弹（burn_zone / pure_skill / purple，life 极短 0.05s）+ 1 枚次生残弹（life 0.6s）+ 80 枚常规弹
		world.shots.clear()
		world.pilot = world.FIELD.get_center() if not is_arena else world.active_field().get_center()
		world.aim = Vector2.RIGHT
		world.cooldown = 0.0
		world.reload_left = 0.0
		world.ammo = world.plan.capacity
		world.shots.append({"p": world.pilot, "v": Vector2.ZERO, "burn_zone": true, "life": 0.05, "max_life": 2.0, "center": world.pilot, "radius": 40.0, "damage": 5.0, "phase": 0.0, "omega": 1.0, "count": 5, "tick_cd": 0.2, "tick_interval": 0.25, "remaining": 999.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "pure_skill": true, "shard": true, "life": 0.05, "remaining": 100.0, "damage": 20.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "tone": "purple", "life": 0.05, "remaining": 100.0, "damage": 30.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 0.20, "remaining": 100.0, "damage": 15.0, "flight_time": 1.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 0.60, "remaining": 100.0, "damage": 1234.0, "flight_time": 0.5, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 1})
		while world.shots.size() < cap:
			world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 1.50, "remaining": 300.0, "damage": 15.0, "flight_time": 0.3, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})

		# 非优先 launch 严守上限不挤出
		ctx.check(not world.launch(world.pilot, Vector2.RIGHT * 200.0, {}, 10.0) and world.shots.size() == cap, tag + " 常规 launch 达上限不挤出既有弹丸")

		var ammo0: int = world.ammo
		world.fire()
		var has_secondary: bool = world.shots.any(func(s): return is_equal_approx(float(s.get("damage", 0.0)), 1234.0))
		var has_burn: bool = world.shots.any(func(s): return bool(s.get("burn_zone", false)))
		var has_skill: bool = world.shots.any(func(s): return bool(s.get("pure_skill", false)))
		var has_purple: bool = world.shots.any(func(s): return String(s.get("tone", "")) == "purple")
		ctx.check(world.shots.size() == cap and world.ammo == ammo0 - world.plan.cost, tag + " 满上限开火优先挤出并正常出膛扣弹")
		ctx.check(not has_secondary and has_burn and has_skill and has_purple, tag + " 优先回收次生残弹，严守星焰/技能弹/紫弹保护")
		ctx.check(is_equal_approx(float(world.shots[-1].get("flight_time", -1.0)), 0.0) and world.cooldown > 0.06, tag + " 新主发弹丸确实生成于队尾且进入正常射击冷却")

		# 2b) 多射线齐射（扇射 3 弹）在仅剩 2 个可回收槽位时，后发射线绝不挤出同轮已生成弹丸
		world.board.owned["扇射"] = 1
		world.board.equip(true, 0, "扇射")
		world.plan = world.board.compile_plan()
		world.shots.clear()
		for _bi in (cap - 2):
			world.shots.append({"p": world.pilot, "v": Vector2.ZERO, "burn_zone": true, "life": 1.0, "max_life": 2.0, "center": world.pilot, "radius": 40.0, "damage": 5.0, "phase": 0.0, "omega": 1.0, "count": 5, "tick_cd": 0.2, "tick_interval": 0.25, "remaining": 999.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 0.40, "remaining": 100.0, "damage": 15.0, "flight_time": 0.8, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.shots.append({"p": world.pilot, "v": Vector2.RIGHT * 100.0, "life": 0.80, "remaining": 100.0, "damage": 15.0, "flight_time": 0.4, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.cooldown = 0.0
		world.reload_left = 0.0
		world.ammo = world.plan.capacity
		world.fire()
		var fresh_count = 0
		var burn_count = 0
		for s in world.shots:
			if bool(s.get("burn_zone", false)):
				burn_count += 1
			elif is_equal_approx(float(s.get("flight_time", -1.0)), 0.0):
				fresh_count += 1
		ctx.check(world.shots.size() == cap and burn_count == cap - 2 and fresh_count == 2 and world.ammo == world.plan.capacity - world.plan.cost, tag + " 扇射多弹只占可用槽位且同轮齐射互不挤出")

		# 2c) 84 槽全部为保护弹（零可回收槽）→ 零出膛兜底：不扣弹药、不进换弹、不播枪声、只给 0.06s 重试冷却
		world.shots.clear()
		for _pi in cap:
			world.shots.append({"p": world.pilot, "v": Vector2.ZERO, "burn_zone": true, "life": 1.5, "max_life": 2.0, "center": world.pilot, "radius": 40.0, "damage": 5.0, "phase": 0.0, "omega": 1.0, "count": 5, "tick_cd": 0.2, "tick_interval": 0.25, "remaining": 999.0, "trail": [], "seen": [], "hit_wait": {}, "steps": [], "index": 0, "split_depth": 0})
		world.cooldown = 0.0
		world.reload_left = 0.0
		world.ammo = world.plan.cost
		var sfx_before: int = world.sfx.play_count
		var pair_before: int = world.pair_id
		world.fire()
		ctx.check(world.shots.size() == cap and world.ammo == world.plan.cost and world.reload_left == 0.0, tag + " 零可回收槽时不空耗弹药、不误触发换弹")
		ctx.check(is_equal_approx(world.cooldown, 0.06) and world.sfx.play_count == sfx_before and world.pair_id == pair_before, tag + " 零出膛仅给 0.06s 重试冷却且不播空枪声")

		# 2d) 贴墙枪口越界导致零出膛 → 同样不空耗弹药、不播枪声
		world.shots.clear()
		var fld: Rect2 = world.active_field() if is_arena else world.FIELD
		world.pilot = Vector2(fld.end.x - 2.0, fld.get_center().y)
		world.aim = Vector2.RIGHT
		world.cooldown = 0.0
		world.reload_left = 0.0
		world.ammo = world.plan.cost
		sfx_before = world.sfx.play_count
		world.fire()
		ctx.check(world.shots.is_empty() and world.ammo == world.plan.cost and world.reload_left == 0.0 and is_equal_approx(world.cooldown, 0.06) and world.sfx.play_count == sfx_before, tag + " 贴墙枪口越界零出膛时不空耗弹药")

	ctx.V510Audio.muted = muted_before
	training.free()
	a.free()

static func _test_v095_perf_and_modularization(ctx: SceneTree) -> void:
	const ArenaScript = preload("res://scripts/arena.gd")
	const LabScene = preload("res://scenes/lab.tscn")
	const DisplayScript = preload("res://scripts/instruments.gd")
	const PatternScript = preload("res://scripts/pattern.gd")

	# 1) SpatialGrid 80px 均匀网格插入、O(1) 桶查询与脏格清空
	var grid = Circuit.SpatialGrid.new()
	grid.insert(7, Vector2(200, 160), 22.0)
	grid.insert(9, Vector2(960, 520), 18.0)
	ctx.check(7 in grid.bucket(Vector2(215, 170)) and 9 not in grid.bucket(Vector2(215, 170)), "v0.95 SpatialGrid 精准命中所在格并隔离远距格")
	ctx.check(9 in grid.bucket(Vector2(960, 520)), "v0.95 SpatialGrid 命中远距目标格")
	grid.clear()
	ctx.check(grid.bucket(Vector2(215, 170)).is_empty() and grid.dirty.is_empty(), "v0.95 SpatialGrid 仅清理脏格且彻底归零")

	# 2) Display 预烘焙弹丸/星形贴图 + fast_star_points 顶点与 Pattern.star_points 精确一致
	var btex: ImageTexture = DisplayScript._ensure_bullet_tex()
	var stex: ImageTexture = DisplayScript._ensure_star_tex()
	ctx.check(btex != null and btex.get_width() == 32 and stex != null and stex.get_width() == 40, "v0.95 预烘焙圆弹与星弹 GPU 贴图就绪")
	var p_ref = PatternScript.star_points(Vector2(300, 200), 12.0, 1.37)
	var p_fast = DisplayScript.fast_star_points(Vector2(300, 200), 12.0, 1.37)
	var star_match = p_ref.size() == p_fast.size()
	for si in p_ref.size():
		if p_ref[si].distance_to(p_fast[si]) > 0.002:
			star_match = false
	ctx.check(star_match, "v0.95 fast_star_points 查表旋转与 Pattern.star_points 误差 < 0.002px")

	# 3) Fusion.resolve() 空间分桶与配对哈希：25 对（625 组合 > 旧 320 截断）全部精准融合零漏判
	var a = ArenaScript.new()
	a.skip_profile_save = true
	a.bot_control = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	a.setup_run(0, 1, 9501)
	a.budget.set_tier(2)
	ctx.check(a.budget.effective_max_shots() == 240, "v0.95 高配档支持 240 发同屏弹幕")
	a.shots.clear()
	a.fusions = 0
	var f_rule = {"contact": "body", "scope": "pair", "gain": 1.5, "range_scale": 3.0}
	for pk in range(1, 26):
		var fp = Vector2(180.0 + float(pk % 5) * 160.0, 180.0 + float(pk / 5) * 90.0)
		a.launch(fp, Vector2.RIGHT * 240.0, {"tone": "red", "pair": pk, "rule": f_rule}, 10.0)
		a.shots[-1].trail = [fp - Vector2(6, 0)]
		a.launch(fp + Vector2(2, 0), Vector2.LEFT * 240.0, {"tone": "blue", "pair": pk, "rule": f_rule}, 10.0)
		a.shots[-1].trail = [fp + Vector2(8, 0)]
	a.Fusion.resolve(a)
	ctx.check(a.fusions == 25 and a.shots.size() == 25 and a.shots[0].tone == "purple", "v0.95 25 对红蓝弹（625 组合）零漏判 100% 融合")

	# 4) 180 发混合弹幕（普通弹/星弹/自定义外观/拖尾）在战役与靶场双端高密合批绘制零报错
	var training = LabScene.instantiate()
	ctx.root.add_child(training)
	training.set_physics_process(false)
	training.simulation = false
	training.budget.set_tier(2)
	var vis = {"shape": "sword", "accent": "aura_arc", "palette": "jade", "trail_fx": "ribbon", "scale": 1.0, "spin": 0.0}
	for world in [a, training]:
		world.shots.clear()
		var fld: Rect2 = world.active_field() if world == a else world.FIELD
		for k in 180:
			var pt = Vector2(fld.position.x + 60.0 + float(k % 18) * 32.0, fld.position.y + 40.0 + float(k / 18) * 20.0)
			var spec = {"star": k % 5 == 0, "visual": vis if k % 7 == 0 else {}}
			world.launch(pt, Vector2.RIGHT * 260.0, spec, 14.0)
			world.shots[-1].trail = [pt - Vector2(18, 0), pt - Vector2(9, 0)]
		world.sparks.append({"p": fld.get_center(), "v": Vector2(40, -60), "life": 0.2})
		world.queue_redraw()
	await ctx.process_frame
	ctx.check(a.shots.size() == 180 and training.shots.size() == 180, "v0.95 战役与靶场 180 发高密混合弹幕合批渲染无错通过")

	# 5) 静态地图缓存 key 必须包含 terrain_id 与 DPI 缩放，防止同地形名或缩放变化复用脏贴图
	const ArenaRender = preload("res://scripts/arena_render.gd")
	const ArenaWave = preload("res://scripts/arena_wave.gd")
	a.terrain_id = 1
	a.terrain_name = "测试地形"
	var key_t1 := ArenaRender._static_map_cache_key(a, 1.0)
	a.terrain_id = 2
	var key_t2 := ArenaRender._static_map_cache_key(a, 1.0)
	var key_dpi := ArenaRender._static_map_cache_key(a, 1.5)
	ctx.check(key_t1 != key_t2 and key_t2 != key_dpi, "v0.95 静态地图缓存键纳入 terrain_id 与 DPI 缩放")

	# 6) 炸药桶同帧击退同步更新 SpatialGrid，防止后续弹丸同帧漏判新坐标
	a.obstacles.clear()
	a.props.clear()
	a.enemies.clear()
	var old_ep := Vector2(460.0, 360.0)
	a.enemies.append({"kind": "drone", "p": old_ep, "v": Vector2.ZERO, "hp": 400.0, "max_hp": 400.0, "radius": 18.0, "elite": "", "flash": 0.0, "burn_t": 0.0, "burn_dps": 0.0, "slow_t": 0.0, "slow_mult": 1.0, "stun_t": 0.0, "titan": false})
	a._enemy_grid.clear()
	a._enemy_grid.insert(0, old_ep, 25.0)
	a.advancing_shots = true
	ArenaWave._detonate_barrel_tnt(a, old_ep - Vector2(36.0, 0.0))
	a.advancing_shots = false
	var new_ep: Vector2 = a.enemies[0].p
	ctx.check(new_ep.distance_to(old_ep) > 50.0 and (0 in a._enemy_grid.bucket(new_ep)), "v0.95 炸药桶击退同步刷新 SpatialGrid 桶索引")
	ctx.check(training.CAP == 160 and not a.CHARGE_RULE.is_empty(), "v0.95 保留活常量并清理冗余死常量")

	# 7) 方案 2 特效池扩容 + push_ripple 满池挤出最老残影（绝不丢大特效且严守上限）
	const BudgetScript = preload("res://scripts/sandbox_budget.gd")
	a.budget.set_tier(1)
	ctx.check(a.budget.effective_max_sparks() == 96 and a.budget.effective_max_ripples() == 28, "v0.95 标准档特效预算扩容至 96 火星 / 28 波纹")
	a.budget.set_tier(2)
	ctx.check(a.budget.effective_max_sparks() == 144 and a.budget.effective_max_ripples() == 40, "v0.95 高配档特效预算扩容至 144 火星 / 40 波纹")
	var test_rips: Array = [
		{"p": Vector2.ZERO, "life": 0.30, "tag": "mid"},
		{"p": Vector2.ZERO, "life": 0.05, "tag": "oldest"},
		{"p": Vector2.ZERO, "life": 0.40, "tag": "fresh"}
	]
	BudgetScript.push_ripple(test_rips, 3, {"p": Vector2.ONE, "life": 0.38, "tag": "boss_shock"}, true)
	ctx.check(test_rips.size() == 3 and String(test_rips[1].tag) == "boss_shock", "v0.95 关键波纹满池顶替剩余寿命最短残影且总数不超限")

	# 8) 敌方子母弹进度环/撞墙消散(方案 A)、凝滞 stasis_t 透传、delay 防卡掩体与墙面法向定向反弹
	a.obstacles = [Rect2(540, 310, 120, 80)]
	a.enemy_shots.clear()
	a.ripples.clear()
	a.sparks.clear()
	# 8a. 贴掩体 delay 弹自动推出掩体并保存 delay_max
	a.spawn_enemy_bullet(Vector2(600, 350), Vector2.LEFT * 180.0, 12.0, Color.RED, 6.0, {"delay": 0.45, "style": "lance"})
	ctx.check(a.enemy_shots.size() == 1 and not Rect2(540, 310, 120, 80).has_point(a.enemy_shots[0].p) and is_equal_approx(float(a.enemy_shots[0].delay_max), 0.45), "v0.95 延迟敌弹不卡在掩体内部且记录 delay_max")
	# 8b. stasis_t 与 stasis_redirect 正确从 opts 透传并记录 stasis_max_t
	a.spawn_enemy_bullet(Vector2(760, 350), Vector2.LEFT * 200.0, 12.0, Color.RED, 6.0, {"style": "lance", "stasis_t": 0.72, "stasis_redirect": true})
	ctx.check(is_equal_approx(float(a.enemy_shots[-1].stasis_t), 0.72) and is_equal_approx(float(a.enemy_shots[-1].stasis_max_t), 0.72) and bool(a.enemy_shots[-1].stasis_redirect), "v0.95 凝滞敌弹正确透传 stasis_t / stasis_max_t / stasis_redirect")
	# 8c. 子母重弹未转满先撞掩体按方案 A 撞碎消散+留火星与波纹，不炸出穿墙子母弹
	a.enemy_shots.clear()
	a.sparks.clear()
	a.ripples.clear()
	a.spawn_enemy_bullet(Vector2(532, 350), Vector2.RIGHT * 240.0, 16.0, Color.GOLD, 10.0, {"split_t": 0.72, "split_n": 6, "style": "cluster"})
	ctx.check(is_equal_approx(float(a.enemy_shots[0].split_max_t), 0.72), "v0.95 子母重弹记录 split_max_t 对齐真实进度环")
	a.advance_enemy_shots(1.0 / 60.0)
	ctx.check(a.enemy_shots.is_empty() and a.sparks.size() > 0 and a.ripples.size() > 0, "v0.95 子母重弹撞掩体撞碎消散不隔墙分裂且迸出火星与波纹")
	# 8d. 反弹敌弹贴右墙且已朝场内飞时，不会反向吸墙抽搐
	a.obstacles.clear()
	a.enemy_shots.clear()
	a.spawn_enemy_bullet(Vector2(a.FIELD.end.x + 12.0, 350.0), Vector2(-180.0, 0.0), 10.0, Color.RED, 6.0, {"bounces": 1, "style": "petal"})
	a.advance_enemy_shots(1.0 / 60.0)
	ctx.check(a.enemy_shots.size() == 1 and float(a.enemy_shots[0].v.x) < 0.0 and a.FIELD.has_point(a.enemy_shots[0].p), "v0.95 贴墙反弹敌弹强制朝场内飞行杜绝反向吸墙")
	# 8e. 连锁 TNT 记录 fuse_max_t == 0.14（常规为 0.38）
	a.props = [
		{"id": 1, "kind": "barrel_tnt", "p": Vector2(460, 360), "hp": 10.0, "max_hp": 10.0, "radius": 19.0, "flash": 0.0, "fuse_t": 0.0, "fuse_max_t": 0.38, "active_t": 0.0},
		{"id": 2, "kind": "barrel_tnt", "p": Vector2(530, 360), "hp": 10.0, "max_hp": 10.0, "radius": 19.0, "flash": 0.0, "fuse_t": 0.0, "fuse_max_t": 0.38, "active_t": 0.0}
	]
	ArenaWave._detonate_barrel_tnt(a, Vector2(460, 360))
	ctx.check(a.props.size() >= 1 and is_equal_approx(float(a.props[-1].get("fuse_max_t", 0.0)), 0.14), "v0.95 连锁引爆 TNT 记录 fuse_max_t=0.14 消除引信环跳变")
	# 8f. 玩家反弹弹生在掩体内部时自动逃逸推出并定向反弹，不卡死掩体内部
	a.obstacles = [Rect2(500, 300, 100, 80)]
	a.shots.clear()
	a.launch(Vector2(508, 340), Vector2.RIGHT * 240.0, {"ricochet": 2}, 15.0)
	a.advance_shots(1.0 / 60.0)
	ctx.check(a.shots.size() == 1 and not Rect2(500, 300, 100, 80).has_point(a.shots[0].p) and float(a.shots[0].v.x) < 0.0, "v0.95 玩家弹射弹陷入掩体自动最短轴逃逸推出")
	# 8g. 120 发混合敌弹合批绘制 + 10 种自定义外观弹静态缓存绘制零报错
	a.obstacles.clear()
	a.enemies.clear()
	a.enemy_shots.clear()
	for ei_s in 120:
		var est := "cluster" if ei_s % 20 == 0 else ("lance" if ei_s % 11 == 0 else ("petal" if ei_s % 7 == 0 else "orb"))
		var eopts := {"style": est, "split_t": 0.72, "split_n": 6} if est == "cluster" else ({"style": est, "delay": 0.45} if ei_s % 29 == 0 else ({"style": est, "stasis_t": 0.72, "stasis_redirect": true} if ei_s % 23 == 0 else {"style": est}))
		a.spawn_enemy_bullet(Vector2(200.0 + float(ei_s % 15) * 60.0, 160.0 + float(ei_s / 15) * 55.0), Vector2.LEFT * 180.0, 12.0, Color.RED, 9.5 if est == "cluster" else 5.5, eopts)
		a.enemy_shots[-1].trail = [a.enemy_shots[-1].p + Vector2(12, 0), a.enemy_shots[-1].p + Vector2(6, 0)]
	a.shots.clear()
	var all_shapes := ["petal", "sword", "crescent", "blade", "crystal", "ring", "butterfly", "note", "shuriken", "trident"]
	for sh_i in all_shapes.size():
		a.launch(Vector2(220.0 + float(sh_i) * 52.0, 480.0), Vector2.RIGHT * 240.0, {"visual": {"shape": all_shapes[sh_i], "accent": "twin_wings", "palette": "sakura", "trail_fx": "petals", "scale": 1.0, "spin": 1.2}}, 14.0)
	a.queue_redraw()
	await ctx.process_frame
	ctx.check(a.enemy_shots.size() == 120 and DisplayScript._ensure_disc_tex() != null, "v0.95 120 发混合敌弹两趟合批与全 10 种外观弹静态缓存渲染零报错")

	# 9) 原版无缝激光持续底鸣与连续激光命中静音（不触发周期性鼓点）
	const SfxScript = preload("res://scripts/sfx.gd")
	SfxScript.ensure_samples()
	ctx.check(SfxScript._builtin_beam_loop != null, "v0.95 原版激光无缝循环底鸣流就绪")
	var loop_bytes: PackedByteArray = SfxScript._builtin_beam_loop.data
	var first_s: int = loop_bytes.decode_s16(0)
	var last_s: int = loop_bytes.decode_s16(loop_bytes.size() - 2)
	var peak_abs := 0
	for bi in range(0, loop_bytes.size(), 2):
		peak_abs = maxi(peak_abs, absi(loop_bytes.decode_s16(bi)))
	ctx.check(absi(first_s - last_s) < 1200 and peak_abs > 1500 and peak_abs < 32000, "v0.95 原版激光循环首尾无缝且零削波")
	var prev_muted := SfxScript.muted
	SfxScript.muted = false
	a.enemies.clear()
	a.enemies.append({"id": 9901, "kind": "scout", "p": Vector2(420.0, 260.0), "v": Vector2.ZERO, "hp": 500.0, "max_hp": 500.0, "radius": 14.0, "flash": 0.0, "effects": {}})
	a.beam_ratio = 1.0
	a.sfx.last_played.clear()
	a.damage_enemy(0, 18.0, Vector2(420.0, 260.0), "laser")
	ctx.check(not a.sfx.last_played.has("laser_hit") and not a.sfx.last_played.has("laser_hit_full") and not a.sfx.last_played.has("hit"), "v0.95 激光持续命中敌人静默不播周期性鼓点")
	a.damage_enemy(0, 18.0, Vector2(420.0, 260.0), "shot")
	ctx.check(a.sfx.last_played.has("hit"), "v0.95 实弹命中仍保留正常击中音效")
	SfxScript.muted = prev_muted

	# 10) 双阶段子弹外观语义（主弹 visuals[0] -> 分裂/环爆/命散后切换为 visuals[1]，绝不叠绘）
	const NlForge = preload("res://scripts/nl_forge.gd")
	var dual_split := NlForge.parse("金色拳头，分裂3发，36度，每发45%，分裂后变成冰蓝飞剑")
	var split_vis: Array = dual_split.spec.steps.filter(func(s): return s.op == "visual")
	var split_ops: Array = dual_split.spec.steps.filter(func(s): return s.op == "split")
	ctx.check(dual_split.ok and split_vis.size() == 2 and split_ops.size() == 1 and split_vis[0].shape == "custom" and split_vis[0].label == "铁拳"
		and split_vis[1].shape == "sword" and split_vis[1].palette == "ice", "v0.95 离线解析双阶段造型：主弹铁拳 → 分裂冰剑（不误生成重复分裂）")
	var dual_nova := NlForge.parse("樱花瓣，环爆4颗后变成月牙")
	var nova_vis: Array = dual_nova.spec.steps.filter(func(s): return s.op == "visual")
	ctx.check(dual_nova.ok and nova_vis.size() == 2 and nova_vis[0].shape == "petal" and nova_vis[1].shape == "crescent", "v0.95 离线解析环爆双阶段造型：樱花瓣 → 月牙")
	for world in [training, a]:
		var wtag := "靶场" if world == training else "战役"
		world.board = Circuit.new()
		world.board.unlimited = true
		world.board.clear_layer(false)
		world.board.clear_layer(true)
		ctx.check(world.board.install(1, dual_split.spec) == "", wtag + "双阶段分裂配方装入")
		var sp_plan: Dictionary = world.board.compile_plan()
		world.shots.clear()
		world.launch(Vector2(260, 260), Vector2.RIGHT * 240.0, sp_plan, sp_plan.damage)
		var primary: Dictionary = world.shots[0]
		ctx.check(primary.visuals.size() == 1 and primary.visuals[0].label == "铁拳" and primary.child_visual.shape == "sword", wtag + "主弹单层显示铁拳并携带冰剑子造型")
		world.process_chip(primary)
		ctx.check(world.shots.size() == 3 and world.shots.all(func(s): return s.visuals.size() == 1 and s.visuals[0].shape == "sword" and s.visuals[0].palette == "ice"), wtag + "分裂后全部三发切换为冰蓝飞剑")
		# 环爆切换验证
		world.shots.clear()
		ctx.check(world.board.install(1, dual_nova.spec) == "", wtag + "双阶段环爆配方装入")
		var nv_plan: Dictionary = world.board.compile_plan()
		world.launch(Vector2(360, 260), Vector2.RIGHT * 200.0, nv_plan, nv_plan.damage)
		ctx.check(world.shots[0].visuals.size() == 1 and world.shots[0].visuals[0].shape == "petal", wtag + "环爆前主弹单层显示樱花瓣")
		world.end_shot(0)
		ctx.check(world.shots.size() == 4 and world.shots.all(func(s): return s.visuals.size() == 1 and s.visuals[0].shape == "crescent"), wtag + "环爆后四发子弹全部切换为月牙")
		world.shots.clear()

	# 11) 方案 A 语义联动激光造型（主束 visuals[0] 配色/尺寸/末端印记 + 分叉子束 visuals[1]）与冰圈防频闪淡入淡出
	training.board = Circuit.new(1)
	training.board.unlimited = true
	training.board.clear_layer(false)
	training.board.clear_layer(true)
	ctx.check(training.board.install(1, dual_split.spec) == "", "v0.95 激光装入双阶段造型配方")
	training.plan = training.board.compile_plan()
	training.pilot = Vector2(180, 320)
	training.aim = Vector2.RIGHT
	training.beam_time = 2.0
	training.beam_ratio = 1.0
	training.beam.trace(training.plan, training.pilot, training.aim, 2.0, training.targets, training.hp, training.FIELD, true, 1.0 / 60.0)
	var root_beams: Array = training.beam.paths.filter(func(p): return int(p.depth) == 0)
	var child_beams: Array = training.beam.paths.filter(func(p): return int(p.depth) > 0)
	ctx.check(not root_beams.is_empty() and root_beams[0].visual.label == "铁拳" and root_beams[0].visual.palette == "gold", "v0.95 激光主束继承主弹暖金铁拳造型语义")
	ctx.check(not child_beams.is_empty() and child_beams.all(func(p): return p.visual.shape == "sword" and p.visual.palette == "ice"), "v0.95 激光分叉子束切换为第二阶段冰蓝飞剑造型")
	training.queue_redraw()
	await ctx.process_frame
	# 冰圈防频闪：出生平滑淡入 + 满上限顶替进入柔和消融队列 + 大号冰圈自适应合并防叠白
	var ev := Circuit.Events.new()
	var big_ice := {"element": "ice", "effect": "slow", "radius": 68.0, "seconds": 2.4, "power": 0.45}
	ev.spawn_zone(Vector2(300, 300), big_ice)
	ctx.check(ev.zones.size() == 1 and is_equal_approx(float(ev.zones[0].born_t), 0.0), "v0.95 新生冰圈从 born_t=0 平滑淡入")
	ctx.check(not ev.spawn_zone(Vector2(336, 300), big_ice, 14.0) and ev.zones.size() == 1, "v0.95 连续命中/激光 68px 冰圈在 36px 内原地合并续时防重影叠白")
	for zi in 16:
		ev.spawn_zone(Vector2(100 + zi * 50, 300), {"element": "ice", "effect": "slow", "radius": 34.0, "seconds": 2.0, "power": 0.4})
	ctx.check(ev.zones.size() == Circuit.MAX_ZONES and ev.fading_zones.size() >= 2, "v0.95 超 14 块顶替旧场域转入视觉柔和消融队列，不瞬灭频闪")
	ev.advance(training, 0.25)
	ctx.check(ev.fading_zones.is_empty() and float(ev.zones[0].born_t) >= 0.24, "v0.95 消融残影 0.22s 后干净退场且存活场域完成淡入")

	# 12) v0.96 离子力场盾与破甲反击平滑物理击退（告别瞬移，附带拖尾残影与撞墙止滑）
	a.setup_run(0, 1, 9601)
	a.start_wave(2)
	a.obstacles.clear()
	a.tech_skill_branch["vanguard"] = "b"
	a.pilot = Vector2(360, 340)
	var kb_enemy := a.make_enemy("scout", Vector2(430, 340))
	kb_enemy.hp = 999.0
	kb_enemy.max_hp = 999.0
	a.enemies = [kb_enemy]
	a.skill_energy = 2.0
	var kb_start: Vector2 = kb_enemy.p
	ctx.check(a.trigger_skill(), "v0.96 零式 B 离子力场盾触发")
	var kb_frame0: float = Vector2(kb_enemy.p).distance_to(kb_start)
	ctx.check(float(kb_enemy.get("knock_t", 0.0)) > 0.15 and kb_frame0 < 22.0, "v0.96 离子力场盾首帧仅施加微冲量而非瞬移出屏")
	a.advance_enemies(0.10)
	var kb_mid: float = Vector2(kb_enemy.p).distance_to(kb_start)
	ctx.check(kb_mid > kb_frame0 + 20.0 and float(kb_enemy.get("knock_t", 0.0)) > 0.05 and not kb_enemy.get("knock_trail", []).is_empty(), "v0.96 击退中段平滑减速滑行并保留动态残影轨迹")
	a.advance_enemies(0.25)
	var kb_end: float = Vector2(kb_enemy.p).distance_to(kb_start)
	ctx.check(kb_end > 55.0 and is_equal_approx(float(kb_enemy.get("knock_t", 0.0)), 0.0), "v0.96 击退自然减速收尾且总推距达标")
	a.queue_redraw()
	await ctx.process_frame

	# 13) v0.96 浮游炮与衍生子弹共享第二阶段子造型视觉
	var turret_vis_spec := NlForge.parse("暖金拳头，分裂后变成冰蓝飞剑，召唤浮游炮")
	ctx.check(turret_vis_spec.ok, "v0.96 离线解析铁拳+冰剑子造型+浮游炮配方")
	training.board = Circuit.new(0)
	training.board.unlimited = true
	training.board.clear_layer(false)
	training.board.clear_layer(true)
	ctx.check(training.board.install(1, turret_vis_spec.spec) == "", "v0.96 实弹装入双造型浮游炮配方")
	var tv_plan: Dictionary = training.board.compile_plan()
	training.shots.clear()
	training.events.reset()
	training.launch(Vector2(280, 280), Vector2.RIGHT * 220.0, tv_plan, tv_plan.damage)
	training.events.impact(training, training.shots[0], "hit", tv_plan.damage)
	ctx.check(training.events.turrets.size() == 1 and training.events.turrets[0].get("visual", {}).get("shape", "") == "sword" and training.events.turrets[0].get("visual", {}).get("palette", "") == "ice", "v0.96 浮游炮继承第二阶段冰蓝飞剑造型")
	training.shots.clear()
	training.events.advance(training, 0.45)
	ctx.check(not training.shots.is_empty() and training.shots[0].get("visual", {}).get("shape", "") == "sword", "v0.96 浮游炮发射的子弹同步继承冰蓝飞剑外观")

	# 14) v0.96 智能预测现代化：识别新元素模块、3 叠满质变与二阶羁绊，并自动填满空槽
	var pred_b := Circuit.new(0)
	pred_b.unlimited = true
	var pred_res: Dictionary = pred_b.predict_best([], "aoe")
	var filled_n := 0
	for s_i in range(1, pred_b.grid.size()):
		if pred_b.grid[s_i] != "":
			filled_n += 1
	ctx.check(filled_n >= 10 and pred_res.score > 5000.0 and not pred_b.compile_plan().resonances.is_empty(), "v0.96 无限电力智能预测自动铺满槽位并激活现代羁绊共振")
	var pred_lim := Circuit.new(0)
	pred_lim.unlimited = false
	var pred_lim_res: Dictionary = pred_lim.predict_best([], "burst")
	var lim_filled := 0
	for s_i in range(1, pred_lim.grid.size()):
		if pred_lim.grid[s_i] != "":
			lim_filled += 1
	var lim_plan: Dictionary = pred_lim.compile_plan()
	var lim_has_t2: bool = lim_plan.resonances.any(func(r): return int(r.get("tier", 1)) >= 2)
	ctx.check(pred_lim.power() == pred_lim.limit() and lim_filled >= 3 and lim_has_t2 and pred_lim_res.score > 300.0, "v0.96 限电智能预测精准用满 18/18W 预算并激活二阶现代羁绊")

	# 15) v0.97 自由靶场靶机与战役改装台靶子同步离子力场盾平滑击退 + 停顿后弹性回位
	training.select_character(0)
	training.profile_data["skill_branch"]["vanguard"] = "b"
	training.targets_moving = false
	training.target_effects.clear()
	training.patrol_targets()
	training.pilot = training.targets[0] - Vector2(70, 0)
	training.skill_energy = 2.0
	var lab_t0_start: Vector2 = training.targets[0]
	ctx.check(training.trigger_skill(), "v0.97 自由靶场零式 B 离子力场盾触发")
	var lab_st0: Dictionary = training.target_effects.get(0, {})
	ctx.check(float(lab_st0.get("knock_t", 0.0)) > 0.20 and training.targets[0].distance_to(lab_t0_start) < 22.0, "v0.97 靶场靶机同步获得平滑击退冲量而非瞬移")
	for _lk in 12:
		training.advance_target_knockbacks(0.025)
		training.patrol_targets()
	var lab_t0_pushed: float = training.targets[0].distance_to(lab_t0_start)
	ctx.check(lab_t0_pushed > 48.0 and is_equal_approx(float(training.target_effects[0].get("knock_t", 0.0)), 0.0), "v0.97 靶场靶机平滑滑行到位并短暂停留")
	for _rk in 40:
		training.advance_target_knockbacks(0.05)
		training.patrol_targets()
	ctx.check(training.targets[0].distance_to(lab_t0_start) < 4.0, "v0.97 靶场靶机停顿后平滑缓回原靶位，不挤死墙角")

	# 战役改装台迷你靶场靶子与黑市安全屋沙袋同步击退
	a.setup_run(0, 1, 9701)
	a.tech_skill_branch["vanguard"] = "b"
	a.enter_intermission()
	a.bench_targets_move = false
	var bench_d0: Dictionary = a.enemies[0]
	var bench_start: Vector2 = Vector2(bench_d0.p)
	a.pilot = bench_start - Vector2(72, 0)
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and float(bench_d0.get("knock_t", 0.0)) > 0.20, "v0.97 关卡改装台靶子同步接收离子力场盾击退")
	a.enter_hub(true, false)
	a.pilot = Vector2(220, 118)
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and a.shop_dummy_jolt.length() > 8.0, "v0.97 黑市试枪沙袋同步产生弹性震退回弹")

	# 16) v0.98 自绘轨迹微DSL（Pattern 白名单校验 + Circuit 平滑闭合采样物理运动 + 6 种原型全通过）
	for mk in NlForge.CUSTOM_MOTIONS:
		var mp: Dictionary = NlForge.CUSTOM_MOTIONS[mk]
		var mspec := {"name": "轨迹芯", "watts": 6, "steps": [{"op": "motion", "style": "custom", "label": mp.label, "amp": mp.amp, "freq": mp.freq, "waypoints": mp.waypoints.duplicate(true)}]}
		ctx.check(PatternScript.validate(mspec) == "", "v0.98 自绘轨迹原型校验通过：" + mk)
	ctx.check(PatternScript.validate({"name": "缺航点", "watts": 6, "steps": [{"op": "motion", "style": "custom", "amp": 28, "freq": 2.0}]}) != "", "v0.98 自绘轨迹缺少 waypoints 被拦截")
	ctx.check(PatternScript.validate({"name": "越界航点", "watts": 6, "steps": [{"op": "motion", "style": "custom", "amp": 28, "freq": 2.0, "waypoints": [[2.2, 0.0], [0.0, 0.5]]}]}) != "", "v0.98 自绘轨迹越界 [-1.5,1.5] 被拦截")
	ctx.check(PatternScript.validate({"name": "非法附带", "watts": 6, "steps": [{"op": "motion", "style": "wave", "amp": 28, "freq": 2.0, "waypoints": [[0.5, 0.5], [0.0, 0.0]]}]}) != "", "v0.98 非自绘轨迹禁止附带 waypoints")
	var fig8_wp: Array = NlForge.CUSTOM_MOTIONS["figure8"].waypoints
	var p0: Vector2 = Circuit._sample_custom_motion(fig8_wp, 0.0)
	var p_wrap: Vector2 = Circuit._sample_custom_motion(fig8_wp, 1.0)
	var p_mid: Vector2 = Circuit._sample_custom_motion(fig8_wp, 0.20)
	ctx.check(p0.length() < 0.001 and p_wrap.length() < 0.001 and p_mid.length() > 0.3, "v0.98 自绘轨迹从零平滑启停闭合且中段产生真实偏移")
	var custom_spec := {"name": "八字芯", "watts": 6, "steps": [{"op": "motion", "style": "custom", "label": "8字绕飞", "amp": 32, "freq": 2.2, "waypoints": fig8_wp.duplicate(true)}]}
	training.board = Circuit.new(0)
	training.board.unlimited = true
	training.board.clear_layer(false)
	training.board.clear_layer(true)
	ctx.check(training.board.install(1, custom_spec) == "", "v0.98 实弹电路板装入 8字绕飞自绘轨迹芯片")
	var cm_plan: Dictionary = training.board.compile_plan()
	training.shots.clear()
	training.targets = [Vector2(900, 900)]
	training.launch(Vector2(200, 300), Vector2.RIGHT * 240.0, cm_plan, cm_plan.damage)
	var lat_max := 0.0
	for _fi in 30:
		training.advance_shots(1.0 / 60.0)
		if not training.shots.is_empty():
			ctx.check(is_finite(training.shots[0].p.x) and is_finite(training.shots[0].p.y), "v0.98 自绘轨迹逐帧推进无 NaN")
			lat_max = maxf(lat_max, absf(training.shots[0].p.y - 300.0))
	ctx.check(not training.shots.is_empty() and training.shots[0].p.x > 280.0 and lat_max > 12.0, "v0.98 8字绕飞在前进过程中平滑产生横向起伏位移")

	training.free()
	a.free()
