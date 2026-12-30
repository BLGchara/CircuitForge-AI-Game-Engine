extends RefCounted
# v0.51–v0.55 四段主动技、严格新手锁、激光光学与镜面回归测试套件

const Circuit = preload("res://scripts/circuit.gd")
static func test_v51_ux_and_balance(ctx: SceneTree) -> void:
	var esc = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	_test_v51_lab_escape(ctx, esc)
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	arena.bot_control = true
	ctx.root.add_child(arena)
	arena.set_physics_process(false)
	_test_v51_arena_escape(ctx, arena, esc)
	_test_v51_starters(ctx, arena)
	_test_v51_drops(ctx, arena)
	_test_v51_tutorial(ctx, arena, esc)
	_test_v51_skill_ready(ctx, arena)
	arena.queue_free()

static func _test_v51_lab_escape(ctx: SceneTree, esc: InputEventKey) -> void:
	var game: Node2D = preload("res://scenes/main.tscn").instantiate()
	ctx.root.add_child(game)
	game.launch_lab()
	var training: Node2D = game.active_mode
	var panel: Node2D = training.get_node("CircuitPanel")
	var modal: CanvasLayer = training.nl_modal
	modal.open_modal()
	ctx.check(modal.input.has_focus() and training.editing, "工坊打开时输入框持有焦点")
	esc.echo = true
	modal._input(esc)
	esc.echo = false
	ctx.check(modal.is_open, "Esc 长按重复事件不会误关工坊")
	modal._input(esc)
	ctx.check(not modal.is_open and not modal.input.has_focus() and not training.editing, "Esc 在输入框之前关闭工坊、释放焦点并恢复靶场")
	modal.open_modal()
	ctx.root.push_input(esc, true)
	ctx.check(not modal.is_open and not game.lab_menu, "真实视口分发一次 Esc 只关闭工坊，不穿透到暂停菜单")

	panel.begin_pointer(panel.cell(1))
	panel.update_drag(panel.cell(2))
	training.res_guide_open = true
	game._input(esc)
	ctx.check(not game.lab_menu and panel.is_dragging(), "靶场图鉴与拖动均优先于暂停菜单")
	training._unhandled_input(esc)
	ctx.check(not training.res_guide_open and panel.is_dragging(), "Esc 先关图鉴，保留下层拖动")
	training.blocked_click = false
	game._input(esc)
	ctx.check(not game.lab_menu, "未暂停时拖动芯片也不弹出菜单")
	training._unhandled_input(esc)
	ctx.check(not panel.has_pointer() and training.blocked_click, "靶场 Esc 取消拖动并拦截误射")
	training.res_guide_open = true
	game._input(esc)
	ctx.check(not game.lab_menu, "仅图鉴打开时也不弹出暂停菜单")
	training._unhandled_input(esc)
	training.modify("open")
	game._input(esc)
	training._unhandled_input(esc)
	ctx.check(not game.lab_menu and not training.inside and not training.editing, "靶场 Esc 从整枪层退到外层（且不触发暂停）")
	game._input(esc)
	ctx.check(game.lab_menu and not training.is_physics_processing(), "靶场外层空闲时 Esc 打开菜单并暂停模拟")
	game._input(esc)
	ctx.check(not game.lab_menu and training.is_physics_processing(), "再次 Esc 恢复靶场模拟")
	game.queue_free()

static func _test_v51_arena_escape(ctx: SceneTree, arena: Node2D, esc: InputEventKey) -> void:
	arena.enter_hub(false, false)
	arena.execute_room_target({"kind": "workbench"})
	arena.modify("open")
	var panel: Node2D = arena.panel_node
	panel.begin_pointer(panel.cell(6))
	panel.update_drag(panel.cell(7))
	ctx.check(panel.is_dragging(), "改装台已拖动整枪配件")
	arena.settings_open = true
	arena.stats_open = true
	arena.res_guide_open = true
	arena.wave = 3
	arena.return_to_shop = true
	arena.nl_modal.open_modal("shop")
	ctx.check(arena.nl_modal.is_open, "黑市改装台打开工坊")
	arena.return_to_shop = false
	arena._unhandled_input(esc)
	ctx.check(not arena.nl_modal.is_open and arena.res_guide_open, "战役 Esc 优先关闭工坊")
	arena._unhandled_input(esc)
	ctx.check(not arena.res_guide_open and arena.stats_open, "战役 Esc 只关闭图鉴")
	arena._unhandled_input(esc)
	ctx.check(not arena.stats_open and arena.settings_open, "战役 Esc 只关闭属性面板")
	arena._unhandled_input(esc)
	ctx.check(not arena.settings_open and panel.is_dragging(), "战役 Esc 只关闭设置")
	arena.require_fire_release = false
	arena._unhandled_input(esc)
	ctx.check(not panel.has_pointer() and arena.require_fire_release and arena.inside and arena.phase == "intermission", "改装台 Esc 先取消拖动，保留整枪层并等待松开左键")
	arena._unhandled_input(esc)
	ctx.check(not arena.inside and arena.editing and not arena.settings_open, "改装台 Esc 返回外层电路板")
	arena._unhandled_input(esc)
	ctx.check(arena.phase == "hub" and not arena.settings_open and not panel.visible, "改装台 Esc 返回安全屋")
	arena.enter_hub(true, false)
	arena.execute_room_target({"kind": "workbench"})
	arena._unhandled_input(esc)
	ctx.check(arena.phase == "shop" and not arena.settings_open and not panel.visible, "改装台 Esc 返回黑市")

	arena.enter_hub(false, false)
	arena.execute_room_target({"kind": "workbench"})
	arena.undo_snapshot = arena.board.snapshot()
	arena.board.bonus_watts = -18
	arena._unhandled_input(esc)
	ctx.check(arena.overload_esc_warned and not arena.settings_open and arena.tip.contains("Ctrl+Z"), "过载时首次 Esc 提示如何撤销")
	arena._unhandled_input(esc)
	ctx.check(not arena.overload_esc_warned and arena.settings_open and arena.phase == "intermission", "过载时第二次 Esc 允许打开设置")
	arena._unhandled_input(esc)
	arena._unhandled_input(esc)
	arena.modify("slot:1")
	ctx.check(not arena.overload_esc_warned, "改装操作重置过载警告")
	arena._unhandled_input(esc)
	arena.undo_last_build()
	ctx.check(not arena.overload_esc_warned and arena.board.can_fire(), "撤销重置过载警告并恢复供电")
	arena._unhandled_input(esc)
	ctx.check(arena.phase == "hub", "解除过载后 Esc 可正常返回")
	arena.enter_intermission()
	arena._unhandled_input(esc)
	ctx.check(arena.settings_open and arena.phase == "intermission", "无返回目的地的波间整备按 Esc 打开设置")
	arena._unhandled_input(esc)
	for phase in ["combat", "hub", "shop", "reward", "victory", "defeat"]:
		arena.phase = phase
		arena.beam_time = 0.5
		arena._unhandled_input(esc)
		ctx.check(arena.settings_open and arena.beam_time == 0.0, "%s 按 Esc 停止光束并打开设置" % phase)
		arena._unhandled_input(esc)

static func _test_v51_starters(ctx: SceneTree, arena: Node2D) -> void:
	const Roster = preload("res://scripts/roster.gd")
	const RATES := [0.18, 0.20, 0.22, 0.25, 0.28]
	const GOLD := [0, 12, 14, 18, 24]
	for i in Roster.DIFFICULTIES.size():
		var diff: Dictionary = Roster.DIFFICULTIES[i]
		ctx.check(is_equal_approx(diff.drop_chance, RATES[i]) and diff.start_gold_bonus == GOLD[i] and diff.extra_starter_chips == 0, "难度 %d 掉落率、开局金币与零额外芯片" % (i + 1))
		for char_index in Roster.CHARACTERS.size():
			arena.guide_enabled = true
			arena.setup_run(char_index, i + 1, 5100 + i * 3 + char_index)
			var label: String = "%s 难度 %d" % [arena.char_data.name, i + 1]
			var flight: Array = arena.char_data.starter_parts
			var gun: Array = arena.char_data.starter_gun_parts
			var expected: Dictionary = {}
			for part in Circuit.all_modules():
				expected[part] = flight.count(part) + gun.count(part)
			ctx.check(not arena.guide_enabled and arena.credits == 10 + GOLD[i] + (10 if diff.level == 5 else 0) and arena.stored.is_empty(), label + " 新局重置提示与金币，无备用武器")
			var first_model: int = arena.board.model
			if diff.level == 5:
				arena.apply_profile_progression({"cheat_unlocked": true, "unlocked_modules": Circuit.all_modules()})
			# 两种型号的切换请求都应保持当前配置。
			for model in [first_model, 1 - first_model]:
				arena.switch_weapon(model)
				var board: Circuit = arena.board
				var mounted: Array = board.gun.filter(func(p: String) -> bool: return p != "")
				var tag: String = "%s 请求型号 %d" % [label, model + 1]
				ctx.check(board.model == first_model and arena.stored.is_empty() and board.owned == expected and board.verify_invariants() == "", tag + " 严格只持有角色初始件且无幽灵芯片")
				ctx.check(board.grid.slice(1, 1 + flight.size()) == flight and board.grid.count("") == 11 - flight.size() and mounted == gun, tag + " 按角色顺序挂载弹道与整枪件")
			if diff.level == 5:
				ctx.check(arena.predict_unlocked and arena.board.owned == expected, label + " 全解锁只开放权限")
			else:
				arena.apply_profile_progression({"unlocked_modules": Circuit.STARTER_UNLOCKED})
				ctx.check(not arena.predict_unlocked and arena.board.owned == expected, label + " 新人档限制预测且不发放已解锁芯片")
			# 将已拾取的模块留在本局，下一次 setup_run 必须清空它。
			arena.grant_module_or_gold("爆炸")

static func _test_v51_drops(ctx: SceneTree, arena: Node2D) -> void:
	arena.setup_run(0, 5, 5125)
	arena.rng.seed = 51
	var elite_misses = 0
	for i in 25:
		var elite: bool = i % 2 == 1
		var enemy: Dictionary = arena.make_enemy("scout", arena.pilot, "swift" if elite else "")
		var before: int = arena.pickups.size()
		arena.maybe_drop(enemy)
		if elite and arena.pickups.size() == before:
			elite_misses += 1
	var parts = 0
	var heals = 0
	var coins = 0
	var valid_coins = true
	for loot in arena.pickups:
		match loot.type:
			"part": parts += 1
			"heal": heals += 1
			"coin":
				coins += 1
				valid_coins = valid_coins and loot.amount >= 4 and loot.amount <= 7
	ctx.check(parts == 3 and arena.wave_part_drops == parts, "同波 25 台普通与精英敌机合计掉落三枚模块（v8.0 掉率与上限提升）")
	ctx.check(heals == 0 and coins > 0 and valid_coins and elite_misses > 0, "精英有概率空掉落，不再掉修复包，超额模块转为 4–7G")
	var count: int = arena.pickups.size()
	arena.maybe_drop(arena.make_enemy("boss", arena.pilot))
	ctx.check(arena.pickups.size() == count, "第1波主脑不额外掉落模块或修复包")
	arena.maybe_drop(arena.make_enemy("commander", arena.pilot))
	ctx.check(arena.wave_part_drops == 4 and arena.pickups.size() == count + 2 and arena.pickups[-2].type == "coin" and arena.pickups[-2].amount > 0 and arena.pickups[-1].kind in Circuit.FLIGHT_PARTS, "普通配额用尽后指挥官仍保底掉落金币与弹道芯片")
	arena.start_wave(2)
	ctx.check(arena.wave_part_drops == 0 and arena.pickups.is_empty(), "新波次重置掉落配额与拾取物")
	arena.maybe_drop(arena.make_enemy("commander", arena.pilot))
	ctx.check(arena.wave_part_drops == 1, "先击破指挥官也计入本波配额")

static func _test_v51_tutorial(ctx: SceneTree, arena: Node2D, esc: InputEventKey) -> void:
	arena.setup_tutorial()
	ctx.check(arena.credits == 20 and arena.wave_part_drops == 0 and arena.tutorial_spotlight_step() == 0, "教学开局重置掉落计数且不显示改装指引")
	arena.apply_profile_progression({"unlocked_modules": Circuit.STARTER_UNLOCKED})
	arena.switch_weapon(1)
	arena.board.owned["重弹"] = 2
	arena.board.owned["扩容"] = 1
	arena.pickups.append({"type": "part", "kind": "重弹"})
	arena.tutorial._advance_to(arena, 2)
	arena.switch_weapon(0)
	ctx.check(arena.board.is_unlocked("分裂") and arena.board.is_unlocked("索敌") and not arena.unlocked_modules_cache.has("分裂"), "教学中忽略切换请求，仍可借用分裂索敌，不改变档案解锁池")
	var expected: Dictionary = {}
	for part in Circuit.all_modules():
		expected[part] = 1 if part in ["加速", "分裂", "索敌", "速射"] else 0
	ctx.check(arena.board.owned == expected and arena.pickups.is_empty(), "教学改装仅保留四枚指定组件，无重弹与延迟拾取")
	ctx.check(arena.selected == 2 and arena.board.grid[1] == "加速" and arena.board.gun.has("速射") and arena.board.available("分裂") == 1 and arena.board.available("索敌") == 1, "教学仅预装加速与速射，分裂索敌各一枚待装")
	var tab = InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	arena._unhandled_input(tab)
	ctx.check(arena.tutorial_spotlight_step() == 1, "教学改装第一步提示安装分裂")
	arena.modify("open")
	ctx.check(not arena.inside and arena.tutorial_spotlight_step() == 1, "教学第一步禁止进入整枪内层")
	arena._unhandled_input(esc)
	arena.modify("fpart:分裂")
	ctx.check(arena.board.grid[2] == "分裂" and arena.tutorial_spotlight_step() == 2, "分裂装入第 2 格后提示索敌")
	arena.modify("fpart:索敌")
	ctx.check(arena.board.grid[3] == "索敌" and arena.plan.resonances.any(func(r): return r.id == "cascade") and arena.tutorial_spotlight_step() == 3, "索敌装入第 3 格后触发聚焦裂变并提示试射")
	arena.cooldown = 0.1
	arena.fire()
	ctx.check(not arena.tutorial_test_fired, "冷却中未发射不算完成试射")
	arena.cooldown = 0.0
	arena.fire()
	ctx.check(not arena.shots.is_empty() and arena.tutorial_spotlight_step() == 4, "实弹试射后提示返回")
	arena._unhandled_input(esc)
	ctx.check(arena.phase == "combat" and not arena.settings_open and not arena.tutorial.bench_open and arena.tutorial_spotlight_step() == 0, "教学改装台 Esc 恢复实战，关闭指引")
	arena.tutorial.step(arena, 0.016)
	ctx.check(arena.tutorial.stage == 3 and arena.props.is_empty(), "返回后进入面板教学")

	arena.setup_run(1, 1, 5151)
	arena.tutorial._advance_to(arena, 2)
	arena.return_to_tutorial = true
	arena.enter_intermission()
	arena.sustain_beam(0.02)
	ctx.check(not arena.tutorial_test_fired and arena.beam.paths.is_empty(), "教学装配完成前激光也不能提前试射")
	arena.modify("fpart:分裂")
	arena.modify("fpart:索敌")
	arena.sustain_beam(0.02)
	ctx.check(arena.tutorial_test_fired and not arena.beam.paths.is_empty(), "激光实际发射同样记录教学试射")
	arena.enter_intermission()
	ctx.check(not arena.tutorial_test_fired, "重新进入改装台清除上一次试射状态")

static func _test_v51_skill_ready(ctx: SceneTree, arena: Node2D) -> void:
	arena.setup_run(0, 1, 5152)
	arena.skill_cd = 0.01
	arena._physics_process(0.02)
	ctx.check(arena.skill_cd == 0.0 and arena.skill_ready_flash > 1.5, "技能冷却归零触发就绪闪光")
	ctx.check(arena.popups.size() == 1 and arena.popups[0].text == "★ 满能超载 [E] (2/2)!" and arena.ripples.size() == 1, "满能超载触发提示与光环")
	arena._physics_process(0.02)
	ctx.check(is_equal_approx(arena.skill_ready_flash, 1.78) and arena.popups.size() == 1 and arena.ripples.size() == 1, "就绪状态自然衰减，不重复触发")
	ctx.check(arena.trigger_skill() and arena.skill_ready_flash == 0.0, "立即使用技能后结束就绪闪光")
	arena.skill_cd = 0.5
	arena.props = [{"kind": "capacitor", "p": arena.pilot, "hp": 1.0}]
	arena.damage_prop(0, 1.0, arena.pilot)
	ctx.check(arena.skill_cd == 0.0 and arena.skill_ready_flash > 1.5, "电容柱使冷却提前归零同样提示技能就绪")
	arena.start_wave(2)
	ctx.check(arena.skill_ready_flash == 0.0 and arena.popups.is_empty(), "新波次清除技能就绪提示")
	var ripple_cap: int = arena.budget.effective_max_ripples()
	for _i in ripple_cap:
		arena.ripples.append({"p": arena.pilot, "life": 0.5, "max_life": 0.5, "radius": 52.0, "color": arena.char_data.accent})
	arena.skill_cd = 0.01
	arena._physics_process(0.02)
	ctx.check(arena.ripples.size() == ripple_cap and arena.skill_ready_flash > 1.5, "光环预算用尽时仍提示就绪且不超额生成光环")

static func test_v52_four_segment_skill(ctx: SceneTree) -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	arena.bot_control = true
	ctx.root.add_child(arena)
	arena.set_physics_process(false)
	arena.setup_run(0, 1, 5200)
	# 延后敌机入场，单独测量自然回复。
	arena.pending_spawns.clear()
	arena.spawn_portals.clear()
	arena.queue_portal("scout", Vector2(900, 300), 30.0)
	var mx: float = arena.skill_cooldown_max()
	arena.skill_cd = mx * 0.75
	ctx.check(is_equal_approx(arena.skill_energy, 1.0) and is_equal_approx(arena.skill_cd, mx * 0.75), "写入旧冷却秒数同步换算为技能能量")
	arena.skill_energy = 2.65
	ctx.check(is_equal_approx(arena.skill_cd, mx * 1.35 / 4.0), "剩余小数能量同步换算为距满能秒数")
	arena.skill_cd = -1.0
	ctx.check(arena.skill_energy == 4.0 and arena.skill_cd == 0.0, "负冷却钳制为满能")
	arena.skill_cd = mx + 1.0
	ctx.check(arena.skill_energy == 0.0 and arena.skill_cd == mx, "超过最大冷却时能量归零")
	for segment in range(1, 5):
		for _tick in 16:
			arena._physics_process(mx / 64.0)
		ctx.check(is_equal_approx(arena.skill_energy, float(segment)), "自然回复精确到第 %d 段" % segment)
		if segment == 2:
			ctx.check(arena.skill_ready_tier == 1 and arena.skill_ready_flash > 1.0, "跨过 2 段触发基础技就绪")
			ctx.check(arena.popups.size() == 1 and arena.popups[0].text == "⚡ 技能可用 [E] (1/2)" and arena.ripples.size() == 1, "基础技仅提示一次")
		elif segment == 4:
			ctx.check(arena.skill_ready_tier == 2 and arena.skill_ready_flash > 1.5, "跨过 4 段触发超载就绪")
		else:
			ctx.check(arena.skill_ready_tier == 0 and arena.skill_ready_flash == 0.0, "第 %d 段不触发或保留就绪提示" % segment)
	_test_v52_charge_sources(ctx, arena)
	_test_v52_vanguard(ctx, arena)
	_test_v52_prism(ctx, arena)
	_test_v52_striker(ctx, arena)
	arena.queue_free()

static func _test_v52_charge_sources(ctx: SceneTree, arena: Node2D) -> void:
	arena.setup_run(0, 1, 5201)
	var pos = Vector2(450, 360)
	arena.skill_energy = 0.0
	arena.enemies = [arena.make_enemy("boss", pos), arena.make_enemy("dummy", pos)]
	arena.damage_enemy(0, 13.0, pos, "proj")
	ctx.check(arena.skill_energy == 0.0, "实弹伤害不充能")
	arena.damage_enemy(0, 1.0, pos, "laser")
	ctx.check(arena.skill_energy == 0.0, "激光小额命中无充能")
	arena.damage_enemy(0, 90.0, pos, "laser")
	ctx.check(arena.skill_energy == 0.0, "高伤害命中不充能")
	arena.damage_enemy(0, 0.0, pos, "proj")
	arena.damage_enemy(1, 18.0, pos, "laser")
	arena.damage_enemy(0, 18.0, pos, "skill")
	arena.damage_enemy(0, 9999.0, pos, "skill")
	ctx.check(is_equal_approx(arena.skill_energy, 0.0), "零伤害、假人、技能命中与技能击杀均不充能")
	for kind in ["scout", "swift", "commander", "boss"]:
		var victim: Dictionary = arena.make_enemy("scout", pos, "swift") if kind == "swift" else arena.make_enemy(kind, pos)
		victim.hp = 9.0
		victim.phase2 = kind == "boss"
		arena.enemies = [victim]
		arena.skill_energy = 0.0
		arena.damage_enemy(0, 999.0, pos, "proj")
		arena.damage_enemy(0, 999.0, pos, "proj")
		ctx.check(arena.skill_energy == 1.0, "%s 击杀统一加一格，仅结算一次" % kind)
	arena.phase = "hub"
	arena.enemies = [arena.make_enemy("scout", pos)]
	arena.skill_energy = 2.0
	arena.damage_enemy(0, 999.0, pos, "laser")
	ctx.check(arena.skill_energy == 2.0 and arena.trigger_skill(), "v8.0 安全屋允许试放主动技，但击杀充能仅在战斗阶段生效")
	arena.phase = "victory"
	arena.skill_energy = 2.0
	ctx.check(not arena.trigger_skill() and arena.skill_energy == 2.0, "结算阶段禁止技能施放")
	arena.start_wave(1)
	arena.skill_energy = -1.0
	arena.add_skill_energy(-1.0)
	ctx.check(arena.skill_energy == 0.0, "能量不低于零")
	for tier in [1, 2]:
		arena.skill_energy = 2.0 * tier - 1.0
		arena.props = [{"kind": "capacitor", "p": pos, "hp": 1.0}]
		arena.damage_prop(0, 1.0, pos)
		var expected: float = 2.0 * tier
		ctx.check(is_equal_approx(arena.skill_energy, expected) and arena.skill_ready_tier == tier and arena.skill_ready_flash > 0.0, "电容柱补充 1 段，触发第 %d 档提示" % tier)
	arena.start_wave(1)
	arena.skill_energy = 3.7
	arena.props = [{"kind": "capacitor", "p": pos, "hp": 1.0}]
	arena.damage_prop(0, 1.0, pos)
	ctx.check(arena.skill_ready_tier == 2 and arena.popups.size() == 2 and arena.popups[0].text == "★ 满能超载 [E] (2/2)!", "溢出封顶，只产生满能提示及电容柱反馈")
	arena.skill_energy = 2.0
	arena.hurt_player(1.0)
	ctx.check(arena.echo_tips_shown.has("skill"), "基础技可用时受击即可触发 ECHO 提醒")

static func _test_v52_vanguard(ctx: SceneTree, arena: Node2D) -> void:
	arena.setup_run(0, 1, 5202)
	arena.obstacles.clear()
	arena.skill_energy = 1.99
	ctx.check(not arena.trigger_skill() and is_equal_approx(arena.skill_energy, 1.99) and arena.skills_used == 0, "不足两段拒绝施放且不扣费")
	arena.add_skill_energy(0.66)
	var snap: Dictionary = arena.get_player_stats_snapshot()
	ctx.check(is_equal_approx(snap.skill_energy, 2.65) and snap.skill_segments == 2 and snap.skill_cd_s == 9.0, "属性快照同时保留小数能量、整段数与满充时间")
	arena.ammo = 0
	arena.reload_left = 0.5
	arena.fuel_used = 0.1
	arena.plan.chain_lightning = 1
	var scale: float = (arena.damage_mult + 0.08) * arena.weapon_skill_profile().dmg_scale
	ctx.check(arena.trigger_skill() and not arena.last_skill_overcharged and is_equal_approx(arena.skill_energy, 0.65), "2.65 段施放基础技保留 0.65 段")
	ctx.check(arena.skill_ready_tier == 0 and arena.skill_ready_flash == 0.0 and arena.skill_overcharge_count == 0, "基础技消除就绪提示且不计超载")
	ctx.check(arena.ammo == arena.plan.capacity and arena.reload_left == 0.0 and arena.fuel_used == 0.0, "零式基础技立即装满并清空换弹与燃料计时")
	var basic_time: float = arena.overdrive_t
	ctx.check(arena.shots.size() == 5 and is_equal_approx(arena.shots[0].damage, 10.0 * scale), "零式基础技发射 5 枚追猎针")
	arena.enemies = [arena.make_enemy("boss", arena.pilot + Vector2(40, 0)), arena.make_enemy("boss", arena.pilot + Vector2(160, 0))]
	arena.advance_shots(0.01)
	ctx.check(arena.shots.is_empty() and arena.enemies[0].hp < arena.enemies[0].max_hp and arena.enemies[1].hp == arena.enemies[1].max_hp and is_equal_approx(arena.skill_energy, 0.65), "追猎针命中不回充且绝不触发链雷特效")
	arena.skill_energy = 5.0
	ctx.check(arena.skill_energy == 4.0 and arena.trigger_skill() and arena.last_skill_overcharged and arena.skill_energy == 0.0, "能量上限 4 段，满能必定施放超载并耗尽")
	ctx.check(arena.skills_used == 2 and arena.skill_overcharge_count == 1 and arena.get_player_stats_snapshot().skill_overcharge_count == 1, "两次施放中仅超载计入快照的超载次数")
	ctx.check(arena.overdrive_t > basic_time and arena.shots.size() == 8 and is_equal_approx(arena.shots[0].damage, 13.0 * scale), "零式超载延长爆发并发射 8 枚强化追猎针")
	arena.start_wave(2)
	ctx.check(arena.skill_energy == 2.0 and arena.skill_ready_tier == 0 and not arena.last_skill_overcharged and arena.skill_overcharge_count == 1, "换波设为两段并清除上次档位，保留本局超载次数")

static func _test_v52_prism(ctx: SceneTree, arena: Node2D) -> void:
	var basic_life = 0.0
	var basic_interval = 0.0
	for energy in [2.0, 4.0]:
		var oc: bool = energy == 4.0
		arena.setup_run(1, 1, 5203)
		arena.obstacles.clear()
		arena.skill_energy = energy
		ctx.check(arena.skill_overcharge_count == 0 and arena.trigger_skill() and arena.pylons.size() == 1, "新局重置超载次数，星织每次只部署一座塔")
		var py: Dictionary = arena.pylons[0]
		ctx.check(py.overcharged == oc and py.life == py.max_life and py.fire_cd == (0.10 if oc else 0.15), "折光塔记录档位、初始寿命与首发间隔")
		var sp: Dictionary = arena.weapon_skill_profile()
		var near: Dictionary = arena.make_enemy("boss", py.p + Vector2(70, 0))
		var far: Dictionary = arena.make_enemy("boss", py.p + Vector2(140, 0))
		arena.enemies = [far, near]
		arena.launch(py.p, Vector2.RIGHT, {}, 10.0)
		arena.launch(py.p + Vector2(54, 0), Vector2.RIGHT, {}, 10.0)
		arena.advance_pylons(0.16)
		var boost: float = minf(1.38, 1.26 + (sp.dmg_scale - 1.0) * 0.16) if oc else minf(1.28, 1.18 + (sp.dmg_scale - 1.0) * 0.14)
		ctx.check(is_equal_approx(arena.shots[0].damage, 10.0 * boost) and is_equal_approx(arena.shots[1].damage, 10.0 * boost if py.buff_radius >= 54.0 else 10.0), "折光塔按档位增幅，54px 处按当前射程结算")
		var dmg: float = (11.5 if oc else 8.5) * (arena.damage_mult + 0.08) * sp.dmg_scale
		ctx.check(is_equal_approx(near.max_hp - near.hp, dmg) and is_equal_approx(far.max_hp - far.hp, dmg if oc else 0.0), "单束命中最近敌人，双束各命中一名不同敌人")
		ctx.check(arena.pylon_beams.size() == (2 if oc else 1) and arena.pylon_beams[0].overcharged == oc and arena.skill_energy == 0.0, "光束标记施放档位且不回充")
		if not oc:
			basic_life = py.max_life
			basic_interval = py.fire_cd
		else:
			ctx.check(py.max_life > basic_life and py.fire_cd < basic_interval and arena.pylon_beams[1].overcharged, "超载折光塔寿命更长且射速更快")
	var tower: Dictionary = arena.pylons[0]
	arena.enemies.resize(1)
	arena.pylon_beams.clear()
	arena.advance_pylons(0.65)
	ctx.check(arena.pylon_beams.size() == 1, "场上仅一个目标时双束塔不重复命中")
	arena.pylon_beams.clear()
	var prop_pos: Vector2 = tower.p + Vector2(390, 0)
	arena.props = [{"kind": "crystal", "hp": 1.0, "p": prop_pos}]
	arena.advance_pylons(0.65)
	ctx.check(arena.props.is_empty() and arena.pylon_beams.size() == 2 and arena.pylon_beams[0].b == prop_pos and arena.pylon_beams[1].b == arena.enemies[0].p, "双束优先击碎远处道具，第二束锁定剩余敌机")

static func _test_v52_striker(ctx: SceneTree, arena: Node2D) -> void:
	var basic_dmg = 0.0
	for energy in [2.0, 4.0]:
		var oc: bool = energy == 4.0
		arena.setup_run(2, 1, 5204)
		arena.obstacles.clear()
		arena.skill_energy = energy
		arena.invuln = 0.0
		var start: Vector2 = arena.pilot
		var target: Dictionary = arena.make_enemy("boss", start + Vector2(100, 0))
		var edge: Dictionary = arena.make_enemy("scout", start + Vector2(100, 62))
		arena.enemies = [target, edge]
		var scale: float = (arena.damage_mult + 0.08) * arena.weapon_skill_profile().dmg_scale
		ctx.check(arena.trigger_skill() and arena.slash_trails[0].overcharged == oc and arena.invuln == (0.44 if oc else 0.30), "绯刃按档位记录斩痕和无敌时间")
		ctx.check(start.distance_to(arena.pilot) == (252.0 if oc else 196.0) and (edge.hp < edge.max_hp) == oc, "绯刃位移由 196px 增至 252px，超载命中更宽范围")
		var dealt: float = target.max_hp - target.hp
		ctx.check(is_equal_approx(dealt, (52.0 if oc else 34.0) * scale) and dealt > basic_dmg, "绯刃斩击按档位与武器倍率增伤")
		if not oc:
			basic_dmg = dealt
		ctx.check(arena.shots.size() == (7 if oc else 4) and is_equal_approx(arena.shots[0].damage, (10.0 if oc else 8.0) * scale), "绯刃落点火花由 4 枚升级为 7 枚强化弹")
		var before: float = arena.skill_damage
		arena.enemies = [arena.make_enemy("boss", arena.pilot)]
		arena.advance_shots(0.01)
		ctx.check(arena.skill_damage > before and arena.proj_damage == 0.0 and arena.skill_energy == 0.0, "斩击、火花及其爆炸均计入技能伤害且不回充")

static func _v53_bench_state(ctx: SceneTree, arena: Node2D) -> Array:
	return [
		arena.phase, arena.return_to_tutorial, arena.tutorial_spotlight_step(), arena.tutorial_test_fired,
		arena.tutorial.bench_open, arena.tutorial.modified_weapon, arena.inside, arena.settings_open,
		arena.res_guide_open, arena.stats_open, arena.nl_modal.is_open, arena.show_telemetry,
		arena.board.snapshot(), arena.board.owned.duplicate(), arena.board.reason, arena.undo_snapshot.duplicate(true),
		arena.selected, arena.selected_gun, arena.predict_goal_idx, arena.tip, arena.banner_text,
		arena.overload_esc_warned, arena.ammo, arena.shots.size(), arena.sfx.play_count, arena.panel_node.has_pointer()
	]

static func _v53_check_bench_lock(ctx: SceneTree, arena: Node2D, step: int) -> void:
	var panel: Node2D = arena.panel_node
	var before: Array = _v53_bench_state(ctx, arena)
	var label: String = "教学工作台第 %d 步" % step
	ctx.check(arena.tutorial_bench_locked() and arena.tutorial_spotlight_step() == step and not arena.inside and not arena.settings_open and not arena.res_guide_open and not arena.nl_modal.is_open, label + "只显示外层电路")
	var allowed: String = ["", "fpart:分裂", "fpart:索敌", "", "play"][step]
	for action in ["fpart:分裂", "fpart:索敌", "fpart:加速", "part:分裂", "slot:0", "slot:4", "open", "clear", "remove", "upgrade", "rotate", "core", "predict", "play", "pause", "weapon:1"]:
		if action != allowed:
			arena.modify(action)
			ctx.check(_v53_bench_state(ctx, arena) == before, label + "静默拦截 " + action)
	var keys: Array[Key] = [KEY_I, KEY_1, KEY_2, KEY_Q, KEY_X, KEY_U, KEY_R, KEY_C, KEY_G, KEY_H, KEY_N, KEY_Z, KEY_DELETE, KEY_BACKSPACE, KEY_F3]
	if step < 4:
		keys.append_array([KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_TAB])
	for code in keys:
		ctx._v53_key(arena, code)
		ctx.check(_v53_bench_state(ctx, arena) == before, label + "静默拦截按键 " + OS.get_keycode_string(code))
	var buttons: Array[Rect2] = [
		arena.res_guide_btn(), arena.undo_btn(), arena.intermission_forge_btn(), arena.predict_goal_btn(0),
		panel.blueprint_card(0), arena.weapon_button(1), panel.layer_tab(true), panel.layer_tab(false),
		panel.button(0), panel.button(1), panel.button(2), panel.cell_box(0), panel.cell_box(1), panel.cell_box(4)
	]
	if step < 4:
		buttons.append(arena.next_wave_button())
	for rect in buttons:
		ctx._v53_click(arena, rect.get_center())
		ctx.check(_v53_bench_state(ctx, arena) == before, label + "静默拦截点击 " + str(rect.get_center()))
	ctx._v53_click(arena, panel.cell(1), MOUSE_BUTTON_RIGHT)
	ctx.check(_v53_bench_state(ctx, arena) == before, label + "右键不选槽、不旋转")
	ctx.check(not panel.begin_blueprint_pointer(Vector2.ZERO, 0, arena.blueprints[0]), label + "禁拖蓝图")
	for i in Circuit.FLIGHT_PARTS.size():
		if "fpart:" + Circuit.FLIGHT_PARTS[i] != allowed:
			ctx.check(not panel.begin_pointer(panel.shelf(i).get_center()), label + "禁止拖动 " + Circuit.FLIGHT_PARTS[i])
	ctx.check(not panel.begin_pointer(panel.cell(1)) and not panel.begin_pointer(panel.cell(2)) and _v53_bench_state(ctx, arena) == before, label + "禁止拖出已装芯片或更改选中槽")

static func _v53_install_chip(ctx: SceneTree, arena: Node2D, part: String, slot: int, by_drag: bool) -> void:
	var panel: Node2D = arena.panel_node
	var source: Vector2 = panel.shelf(Circuit.FLIGHT_PARTS.find(part)).get_center()
	var target: Vector2 = panel.cell(slot)
	ctx.check(arena.tutorial_expected_part() == part and arena.tutorial_expected_slot() == slot and not arena.tutorial_allows_bench_fire(), "高亮目标与试射锁一致 " + part)
	var before: Array = _v53_bench_state(ctx, arena)
	arena.fire()
	ctx._v53_hold_fire(arena, arena.TEST_BAY.get_center())
	ctx.check(_v53_bench_state(ctx, arena) == before and arena.board.grid[slot] == "" and not arena.tutorial_test_fired, "装入前禁止试射 " + part)
	ctx._v53_mouse(arena, source, true)
	ctx._v53_drag_to(arena, panel.cell(4))
	ctx.check(panel.is_dragging() and panel.can_drop_on_slot(panel.drag, slot) and not panel.can_drop_on_slot(panel.drag, 4), "仅目标槽允许落下 " + part)
	ctx.check(not panel.can_drop_on_slot({"kind": "slot", "part": part}, slot) and not panel.can_drop_on_slot({"kind": "fpart", "part": "加速"}, slot), "目标槽拒绝非指定来源和芯片")
	ctx._v53_mouse(arena, panel.cell(4), false)
	ctx.check(_v53_bench_state(ctx, arena) == before, "拖错到第 4 格保持原状 " + part)
	ctx._v53_mouse(arena, source, true)
	ctx._v53_drag_to(arena, target)
	ctx._v53_key(arena, KEY_ESCAPE)
	ctx._v53_mouse(arena, target, false)
	ctx.check(_v53_bench_state(ctx, arena) == before and arena.require_fire_release, "Esc 仅取消拖动，松开不安装 " + part)
	ctx._v53_mouse(arena, source, true)
	ctx._v53_mouse(arena, Vector2.ZERO, false)
	ctx.check(_v53_bench_state(ctx, arena) == before, "无移动事件的快速拖出不算点击 " + part)
	if by_drag:
		ctx._v53_mouse(arena, source, true)
		ctx._v53_drag_to(arena, target)
		ctx._v53_mouse(arena, target, false)
	else:
		ctx._v53_click(arena, source)
	ctx.check(arena.board.grid[slot] == part and arena.tutorial_spotlight_step() == slot and not panel.has_pointer(), "指定槽安装成功并推进一步 " + part)

static func _v53_combat_controls(ctx: SceneTree, arena: Node2D, stage: int) -> void:
	var label: String = "教学战斗阶段 %d " % stage
	var banner: String = arena.banner_text
	var tip: String = arena.tip
	var allowed: bool = stage in [1, 5]
	ctx.check(arena.tutorial.stage == stage and arena.tutorial_allows_combat_action("shoot") == allowed and arena.tutorial_allows_combat_action("skill") == allowed and arena.tutorial_allows_combat_action("reload") == allowed, label + "射击、技能和换弹权限")
	ctx.check(not arena.tutorial_allows_combat_action("stats") and not arena.tutorial_allows_combat_action("weapon_switch") and arena.tutorial_allows_combat_action("open_bench") == (stage == 2), label + "统计、切枪和改装权限")
	ctx._v53_key(arena, KEY_1)
	ctx._v53_key(arena, KEY_2)
	ctx._v53_key(arena, KEY_I)
	ctx.check(not arena.stats_open and arena.board.model == 0, label + "按键不能切枪或查属性")
	ctx._v53_click(arena, arena.hud_stats_btn().get_center())
	if stage != 2:
		ctx._v53_key(arena, KEY_Q)
		ctx._v53_key(arena, KEY_TAB)
	ctx.check(not arena.stats_open and arena.phase == "combat" and arena.banner_text == banner and arena.tip == tip, label + "误触无弹窗和横幅")
	# 令武器可立即发射，避免上次开火的冷却掩盖输入错误。
	arena.cooldown = 0.0
	if allowed:
		var prior_ammo: int = arena.ammo
		ctx._v53_hold_fire(arena, Vector2(980, 380))
		ctx.check(arena.ammo < prior_ammo and not arena.shots.is_empty(), label + "允许持续左键开火")
		ctx._v53_key(arena, KEY_R if stage == 1 else KEY_F)
		ctx.check(arena.reload_left > 0.0, label + "开火后允许换弹")
	else:
		arena.skill_energy = 4.0
		arena.ammo -= 1
		var ammo: int = arena.ammo
		var used: int = arena.skills_used
		var count: int = arena.shots.size()
		ctx.check(not arena.trigger_skill(), label + "直接施放失败")
		ctx._v53_key(arena, KEY_E)
		ctx._v53_click(arena, arena.FIELD.get_center(), MOUSE_BUTTON_RIGHT)
		ctx._v53_key(arena, KEY_R)
		ctx._v53_key(arena, KEY_F)
		ctx.check(arena.skill_energy == 4.0 and arena.skills_used == used and arena.reload_left == 0.0 and arena.phase == "combat", label + "禁止施放、换弹和远处 F 开台")
		ctx._v53_hold_fire(arena, arena.FIELD.get_center())
		ctx.check(arena.shots.size() == count and arena.ammo == ammo and arena.cooldown == 0.0, label + "持续按住左键不消耗弹药")
	ctx._v53_key(arena, KEY_ESCAPE)
	ctx.check(arena.settings_open and arena.tutorial.stage == stage, label + "Esc 仍可暂停")
	ctx._v53_click(arena, arena.settings_btn(9).get_center())
	ctx.check(arena.settings_open and arena.tutorial_mode, label + "设置不能跳到角色选择")
	ctx._v53_key(arena, KEY_ESCAPE)
	ctx.check(not arena.settings_open and arena.tutorial.stage == stage, label + "Esc 恢复当前阶段")

static func test_v53_strict_tutorial_lock(ctx: SceneTree) -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	ctx.root.add_child(arena)
	arena.set_physics_process(false)
	arena.setup_tutorial()
	ctx.check(arena.skills_used == 0 and arena.skill_energy == 2.0, "新兵开局两段能量且未施放")
	_v53_combat_controls(ctx, arena, 0)
	arena.skill_energy = 0.25
	arena.tutorial.moved_dist = 90.0
	ctx._v53_key(arena, KEY_SPACE)
	arena.tutorial.step(arena, 0.016)
	ctx.check(arena.tutorial.stage == 1 and arena.skill_energy == 4.0 and arena.skill_ready_tier == 2 and is_equal_approx(arena.skill_ready_flash, 1.4), "阶段 1 强制充满并提示超载技")
	_v53_combat_controls(ctx, arena, 1)
	arena.enemies.clear()
	arena.tutorial.step(arena, 0.016)
	ctx.check(arena.tutorial.stage == 1 and not arena.tutorial.did_skill, "清场不能跳过首次技能教学")
	ctx._v53_key(arena, KEY_E)
	ctx.check(arena.skills_used == 1 and arena.last_skill_overcharged, "E 成功释放零式满能超载")
	arena.enemies.clear()
	arena.shots.clear()
	arena.tutorial.step(arena, 0.016)
	arena.pilot = Vector2(120, 380)
	_v53_combat_controls(ctx, arena, 2)
	var bench: Rect2 = arena.TutorialStage.BENCH_RECT
	ctx._v53_click(arena, bench.get_center())
	ctx.check(arena.phase == "combat" and not arena.tutorial.bench_open, "远处点教学台不能打开")
	ctx._v53_key(arena, KEY_TAB)
	arena.blueprints.append(preload("res://scripts/roster.gd").CUSTOM_BLUEPRINTS[0].spec)
	_v53_check_bench_lock(ctx, arena, 1)
	_v53_install_chip(ctx, arena, "分裂", 2, true)
	_v53_check_bench_lock(ctx, arena, 2)
	_v53_install_chip(ctx, arena, "索敌", 3, false)
	ctx.check(arena.plan.resonances.any(func(r): return r.id == "cascade") and arena.tutorial_allows_bench_fire(), "分裂和索敌串联激活聚焦裂变并解锁试射")
	_v53_check_bench_lock(ctx, arena, 3)
	ctx._v53_hold_fire(arena, arena.next_wave_button().get_center())
	ctx.check(not arena.tutorial_test_fired and arena.shots.is_empty(), "试射舱外按住左键不能推进")
	ctx._v53_hold_fire(arena, arena.TEST_BAY.get_center())
	ctx.check(arena.tutorial_test_fired and not arena.shots.is_empty(), "试射舱内实际发射后才解锁返回")
	_v53_check_bench_lock(ctx, arena, 4)
	ctx._v53_click(arena, arena.next_wave_button().get_center())
	ctx.check(arena.phase == "combat" and not arena.tutorial.bench_open and arena.tutorial.stage == 3 and arena.props.is_empty(), "点击返回进入强制面板教学")
	var snapshot: Dictionary = arena.get_player_stats_snapshot()
	ctx.check("分裂" in str(snapshot.skill_sources) and "不触发" in snapshot.skill_traits_label and "6 枚" in snapshot.skill_basic_text and "9 枚" in snapshot.skill_overcharge_text, "实际教学装配后显示两档追猎针与纯数值加成说明")
	ctx._v53_key(arena, KEY_I)
	ctx._v53_key(arena, KEY_I)
	ctx._v57_buy_tutorial(arena)
	_v53_combat_controls(ctx, arena, 5)
	ctx._v53_click(arena, arena.FIELD.get_center(), MOUSE_BUTTON_RIGHT)
	ctx.check(arena.skills_used == 2, "毕业演练可右键施放技能")
	ctx._v53_key(arena, KEY_ESCAPE)
	ctx._v53_click(arena, arena.settings_btn(8).get_center())
	ctx.check(arena.pause_confirm == "restart" and arena.tutorial.stage == 5, "首击重开先进入二次防误触确认")
	ctx._v53_click(arena, arena.settings_btn(8).get_center())
	ctx.check(arena.tutorial_mode and arena.tutorial.stage == 0 and arena.skills_used == 0, "二次确认重开仍从新兵阶段 0 开始")
	for exit_key in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_TAB]:
		arena.setup_tutorial()
		arena.tutorial._advance_to(arena, 2)
		arena.pilot = bench.get_center()
		if exit_key == KEY_ESCAPE:
			arena.pilot.x = bench.position.x - 35.0
			ctx._v53_click(arena, bench.get_center())
		else:
			ctx._v53_key(arena, KEY_F if exit_key == KEY_ENTER else KEY_Q)
		ctx.check(arena.tutorial_spotlight_step() == 1, "近处点击、F 或 Q 可进入教学装配")
		var panel: Node2D = arena.panel_node
		ctx._v53_click(arena, panel.shelf(Circuit.FLIGHT_PARTS.find("分裂")).get_center())
		ctx._v53_mouse(arena, panel.shelf(Circuit.FLIGHT_PARTS.find("索敌")).get_center(), true)
		ctx._v53_drag_to(arena, panel.cell(3))
		ctx._v53_mouse(arena, panel.cell(3), false)
		arena.fire()
		ctx._v53_key(arena, exit_key)
		ctx.check(arena.phase == "combat" and arena.tutorial.stage == 3 and not arena.settings_open and not arena.return_to_tutorial and arena.require_fire_release, "第 4 步可安全返回 " + OS.get_keycode_string(exit_key))
	arena.queue_free()

static func test_v54_laser(ctx: SceneTree) -> void:
	var sim: Node2D = preload("res://scenes/lab.tscn").instantiate()
	sim.simulation = true
	var custom_bps: Array = []
	for bp in preload("res://scripts/roster.gd").CUSTOM_BLUEPRINTS:
		custom_bps.append(bp.spec)
	# v8.1 移除激光专属、跳弹追猎、雷暴链裂和任意双羁绊加成后，按相同库存与目标重测。
	var base_scores = {"aoe": 3554.698, "burst": 1391.057, "seek": 2531.321, "sustain": 984.440}
	var custom_scores = {"aoe": 20324.061, "burst": 9701.926, "seek": 13169.003, "sustain": 5373.351}
	for specs in [[], custom_bps]:
		for goal in ["aoe", "burst", "seek", "sustain"]:
			sim.board = Circuit.new(1)
			sim.grant_lab_stock()
			sim.board.unlimited = true
			var start: int = Time.get_ticks_usec()
			var result: Dictionary = sim.board.predict_best(specs, goal)
			var predict_ms: float = (Time.get_ticks_usec() - start) / 1000.0
			sim.plan = sim.board.compile_plan()
			sim.reset_lab()
			var label: String = "v5.4 %s / %s" % [goal, "base" if specs.is_empty() else result.custom]
			print("%s predict %.2fms score %.6f" % [label, predict_ms, result.score])
			var baseline: float = base_scores[goal] if specs.is_empty() else custom_scores[goal]
			ctx.check(sim.board.verify_invariants() == "" and is_equal_approx(result.score, sim.board.evaluate_build_score(goal))
				and result.score >= baseline, label + " 配装合法且评分不低于 v8.1 基线")
			if goal not in ["aoe", "burst"]:
				continue
			var beam: RefCounted = sim.beam
			var max_pts: int = 0
			var max_paths: int = 0
			var max_segments: int = 0
			var elapsed_us: int = 0
			var complete = true
			var valid_paths = true
			var total_pts = 0
			for frame in 60:
				sim.elapsed = float(frame) / 60.0
				sim.patrol_targets()
				start = Time.get_ticks_usec()
				beam.trace(sim.plan, sim.pilot, sim.aim, 3.0 + sim.elapsed, sim.targets, sim.hp, sim.FIELD, false, 1.0 / 60.0)
				elapsed_us += Time.get_ticks_usec() - start
				var pts: int = 0
				for path in beam.paths:
					pts += path.points.size()
				total_pts += pts
				complete = complete and pts > 0 and beam.branches <= beam.max_paths and not beam.contacts.is_empty()
				for raw in beam.raw_paths:
					valid_paths = valid_paths and raw.times.size() == raw.points.size() and raw.seg_bounced.size() + 1 == raw.points.size()
					valid_paths = valid_paths and raw.has_bounced == raw.seg_bounced.has(1)
				max_pts = maxi(max_pts, pts)
				max_paths = maxi(max_paths, beam.paths.size())
				max_segments = maxi(max_segments, beam.segments_used)
			print("%s trace %.3f ms/frame pts=%.1f peak=%d paths=%d segments=%d" % [label, elapsed_us / 60000.0, total_pts / 60.0, max_pts, max_paths, max_segments])
			ctx.check(complete and max_paths <= 96 and max_segments < beam.MAX_SEGMENTS, label + " 满蓄分支完整且未触及光段上限")
			ctx.check(valid_paths and max_pts <= 420, label + " 合并后时间、反弹标志与顶点数匹配")
			# 耗时受机器和后台负载影响，另以段数和顶点数作为确定性的工作量门槛。
			ctx.check(elapsed_us < 60 * 6500, label + " 三靶追迹均值低于旧基线下限 6.5ms")
			sim.reset_lab()
			sim.beam_time = 3.0
			var peak_zones = 0
			var sustain_us = 0
			var stable = true
			for frame in 60:
				sim.elapsed = float(frame) / 60.0
				sim.patrol_targets()
				sim.advance_weapon(1.0 / 60.0)
				start = Time.get_ticks_usec()
				sim.sustain_beam(1.0 / 60.0)
				sustain_us += Time.get_ticks_usec() - start
				sim.advance_shots(1.0 / 60.0)
				var zones = 0
				for shot in sim.shots:
					if shot.get("burn_zone", false):
						zones += 1
				peak_zones = maxi(peak_zones, zones)
				stable = stable and sim.beam_ratio == 1.0 and not beam.paths.is_empty() and beam.segments_used < beam.MAX_SEGMENTS
			print("%s sustain %.3f ms/frame peak zones=%d" % [label, sustain_us / 60000.0, peak_zones])
			ctx.check(stable and peak_zones <= 6 and (sim.plan.orbit.is_empty() or peak_zones > 0), label + " 持续开火 60 帧不超燃烧区上限")
	sim.free()

static func test_v54_optics(ctx: SceneTree) -> void:
	var Beam = preload("res://scripts/beam.gd")
	var beam: RefCounted = Beam.new()
	var board = Circuit.new(1)
	board.clear_layer(false)
	board.unlimited = true
	var plan: Dictionary = board.compile_plan()
	plan.seek = 2
	plan.pierce = 2
	plan.stages = [{"length": 500.0, "speed": 240.0, "chip": ""}]
	var origin = Vector2(160, 360)
	var area = Rect2(48, 126, 726, 470)
	var far = origin + Vector2.RIGHT * 450.0
	beam.trace(plan, origin, Vector2.RIGHT, 3.0, [far], [0.0], area, true)
	ctx.check(beam.segments_used == 1 and beam.paths[0].points.size() == 2 and beam.pull_links.is_empty(),
		"无可用目标时一次走完直线")
	beam.trace(plan, origin, Vector2.RIGHT, 3.0, [far], [100.0], area, true)
	ctx.check(beam.pull_links.size() == 1 and beam.pull_links[0].from == origin + Vector2.RIGHT * 112.0
		and beam.contacts.size() == 1 and is_equal_approx(beam.contacts[0].time, 426.0 / 435.0)
		and is_equal_approx(beam.raw_paths[0].times[-1], 500.0 / 435.0), "跳过空段后入圈、命中与终点时刻精确")
	beam.trace(plan, origin, Vector2.RIGHT, 3.0, [Vector2(300, 360), Vector2(450, 260)], [100.0, 100.0], area, true)
	ctx.check(beam.contacts.size() == 2 and beam.contacts[0].target == 0 and beam.contacts[1].target == 1
		and beam.contacts[1].time > beam.contacts[0].time and beam.contacts[1].dir.y < 0.0, "直段穿透后重新锁定并转弯")

	var nova: Dictionary = preload("res://scripts/roster.gd").CUSTOM_BLUEPRINTS[5].spec
	board.install(1, nova)
	board.equip(true, 2, "收束")
	plan = board.compile_plan()
	beam.trace(plan, origin, Vector2.RIGHT, 3.0, [], [], area, true)
	var cold: RefCounted = Beam.new()
	for scenario in ["复用", "近靶", "掩体", "未满长", "增益改变", "转向"]:
		var aim: Vector2 = Vector2.RIGHT.rotated(0.3) if scenario == "转向" else Vector2.RIGHT
		var pos: Vector2 = origin + Vector2.RIGHT * 20.0 if scenario == "近靶" else far
		var blocks: Array = [Rect2(173, 320, 8, 80)] if scenario == "掩体" else []
		var duration: float = 0.02 if scenario == "未满长" else 3.0
		if scenario == "增益改变":
			plan.rule.gain = 1.5
		cold.reset()
		for solver in [beam, cold]:
			solver.trace(plan, origin, aim, duration, [pos], [100.0], area, false, 1.0 / 60.0, blocks)
		ctx.check(beam.paths == cold.paths and beam.contacts == cold.contacts and beam.tips == cold.tips
			and beam.fused_events == cold.fused_events and beam.reflections == cold.reflections
			and beam.segments_used == cold.segments_used and beam.branches == cold.branches,
			"收束枪口缓存与独立追迹一致 · " + scenario)

static func test_v54_feedback(ctx: SceneTree) -> void:
	var Advisor = preload("res://scripts/advisor.gd")
	var sim: Node2D = preload("res://scenes/lab.tscn").instantiate()
	sim.simulation = true
	for wave in range(1, 5):
		var report: Dictionary = Advisor.debrief({}, sim.board, false, wave, 1)
		var hint: String = report.insights[0]
		var full_text: String = str(report)
		ctx.check(("第 %d 回合失守" % wave) in hint and "60% 减伤" in hint and "4 目标智能预测" in hint
			and "一键应用参谋" not in hint and "%d" not in full_text and "%s" not in full_text and "%f" not in full_text,
			"第 %d 回合复盘无残留占位符且指向当前预测按钮" % wave)
	ctx.check(sim.is_predict_unlocked() and sim.unlocked_module_count() == Circuit.all_modules().size(), "离线模拟开放全部模块")
	ctx.check(sim._panel_needs_redraw(0.0, false, false) and not sim._panel_needs_redraw(0.1, false, false)
		and sim._panel_needs_redraw(0.021, false, false), "闲置面板 0.12 秒刷新")
	sim.board.boosted[0][1] = true
	ctx.check(sim._panel_needs_redraw(0.0, false, false), "原地修改升级状态立即刷新面板")
	ctx.check(sim._panel_needs_redraw(0.0, true, false) and sim._panel_needs_redraw(0.0, true, false)
		and sim._panel_needs_redraw(0.0, false, false) and sim._panel_needs_redraw(0.0, false, true)
		and sim._panel_needs_redraw(0.0, false, true), "悬停、离开和拖动面板及时刷新")
	sim.free()

static func test_v54_burn(ctx: SceneTree) -> void:
	var Roster = preload("res://scripts/roster.gd")
	var sim: Node2D = preload("res://scenes/lab.tscn").instantiate()
	sim.simulation = true
	for mode in ["星环", "双星平行", "双星收束"]:
		var bp: Dictionary = Roster.CUSTOM_BLUEPRINTS[1 if mode == "星环" else 5].spec
		sim.board = Circuit.new(1)
		sim.board.clear_layer(false)
		sim.board.unlimited = true
		ctx.check(sim.board.install(1, bp) == "", mode + " 安装")
		if mode == "双星收束":
			sim.board.equip(true, 2, "收束")
		sim.plan = sim.board.compile_plan()
		sim.reset_lab()
		sim.hp.fill(0.0)
		sim.beam_time = 3.0
		sim.sustain_beam(1.0 / 60.0)
		var parallel: bool = mode == "双星平行"
		ctx.check(sim.shots.size() == 1 and sim.beam.fused_events.size() == int(mode == "双星收束"), mode + " 激光末端点燃")
		if sim.shots.is_empty():
			continue
		var zone: Dictionary = sim.shots[0]
		var op: Dictionary = sim.plan.orbit
		var ticks: int = 11 if mode == "星环" else 10
		var scale: float = 3.6 if mode == "双星收束" else 1.0
		var expected: float = 24.0 * 0.72 * scale * 0.35 * float(op.count) * 1.35
		ctx.check(zone.tick_interval == 0.25 and zone.tick_cd == 0.0 and float(zone.damage) >= 2.0
			and is_equal_approx(zone.damage, expected / ticks * (1.60 if parallel else 1.0)), mode + " 每跳按满蓄末端威力结算")
		if parallel:
			ctx.check(zone.merge_stacks == 2, "双星平行落点合并")
			expected *= 1.60 * 12.0 / ticks
			ticks = 12
		sim.targets[0] = zone.center
		sim.hp[0] = 250.0
		for _frame in 180:
			sim.advance_shots(1.0 / 60.0)
		ctx.check(sim.shots.is_empty() and sim.hits == ticks and is_equal_approx(250.0 - sim.hp[0], expected), mode + " 单区跳数、总伤和消散")
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	ctx.root.add_child(arena)
	arena.set_physics_process(false)
	arena.enemies.clear()
	arena.enemies.append({"kind": "scout", "p": Vector2(320, 360), "hp": 100.0, "flash": 0.0})
	arena.popups.clear()
	arena.damage_enemy(0, 2.0, Vector2(320, 360))
	arena.damage_enemy(0, 1.99, Vector2(320, 360))
	arena.damage_enemy(0, 2.0, Vector2(320, 360), "laser")
	ctx.check(arena.popups.size() == 1 and arena.popups[0].text == "−2", "实战非激光伤害从 2.0 开始飘字，直射激光阈值不变")
	var orbit: Dictionary = Roster.CUSTOM_BLUEPRINTS[1].spec.steps[2]
	for world in [sim, arena]:
		var center = Vector2(320, 360)
		world.spawn_orbit_ring(center, 5.25, orbit)
		var zone: Dictionary = world.shots[0]
		var damage: float = zone.damage
		ctx.check(is_equal_approx(damage * 11.0, 35.4375), "实弹星环单区总伤")
		Circuit.advance_burn_zone(zone, 0.1)
		var cd: float = zone.tick_cd
		world.spawn_orbit_ring(center + Vector2.RIGHT * 24.0, 5.25, orbit)
		ctx.check(world.shots.size() == 1 and is_equal_approx(zone.life, 3.09) and zone.tick_cd == cd
			and is_equal_approx(zone.damage, damage * 1.60), "重叠后延长寿命和伤害，保留跳伤时钟")
		for _i in 5:
			world.spawn_orbit_ring(center, 5.25, orbit)
		world.spawn_orbit_ring(center, 1.0, orbit)
		ctx.check(world.shots.size() == 1 and is_equal_approx(zone.damage, damage * 2.80), "连续添焰有上限，弱焰不稀释强焰")
		for i in range(1, 7):
			world.spawn_orbit_ring(center + Vector2.RIGHT * 200.0 * i, 5.25, orbit)
		ctx.check(world.shots.size() == 6 and world.shots[0].center == center + Vector2.RIGHT * 200.0, "相距 200px 独立点燃，第七区替换最早一区")
	arena.free()
	sim.free()

static func test_v55(ctx: SceneTree) -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	ctx.root.add_child(arena)
	arena.set_physics_process(false)
	_test_v55_weapon(ctx, arena)
	_test_v55_mirrors(ctx, arena)
	_test_v55_schedule(ctx, arena)
	_test_v55_loot(ctx, arena)
	_test_v55_skills(ctx, arena)
	arena.free()

static func _test_v55_weapon(ctx: SceneTree, arena: Node2D) -> void:
	ctx.check(arena.single_weapon_mode() and Circuit.GUN_NAMES == ["星弧", "星弧"], "战役统一星弧")
	for pilot in 3:
		arena.setup_run(pilot, 1, 5500 + pilot)
		var board: Circuit = arena.board
		ctx.check(board.model == int(pilot == 1) and arena.plan.laser == (pilot == 1), "只有星织配备激光")
		for phase in ["combat", "hub", "shop", "intermission"]:
			arena.phase = phase
			for model in 2:
				ctx._v53_key(arena, KEY_1 if model == 0 else KEY_2)
				arena.switch_weapon(model)
				ctx.check(arena.board == board and arena.stored.is_empty() and arena.quick_swap_t == 0.0,
					"%s 机师 %d 忽略型号 %d" % [phase, pilot, model])
		for x in [125, 293]:
			ctx.check(not arena.panel_node.action_at(Vector2(x, 31)).begins_with("weapon:"), "战役旧页签没有切换热区")
		var pill: Rect2 = arena.weapon_button(board.model)
		var gap: float = arena.intermission_stats_btn().position.x - pill.end.x
		var stats_size: Vector2 = arena.font.get_string_size("HP 999/999  ·  甲 999/999  ·  弹匣 24/24", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		ctx.check(stats_size.x + 24 <= gap, "星弧与属性入口之间可容纳三位生命、护甲和两位弹匣")
	arena.start_wave(1)
	var rule = {"scope": "pair", "contact": "cross", "gain": 1.6, "range_scale": 3.5}
	for side in [-1, 1]:
		arena.launch(Vector2(200, 360 + side * 8), Vector2(200, -side * 100),
			{"tone": "red" if side < 0 else "blue", "pair": 1, "rule": rule})
	arena.advance_shots(0.1)
	ctx.check(arena.shots.size() == 1 and arena.shots[0].tone == "purple" and is_equal_approx(arena.shots[0].damage, 48.0),
		"单武器仍可依照弹对规则融合红蓝实弹")
	var bench: Node2D = preload("res://scenes/lab.tscn").instantiate()
	bench.simulation = true
	ctx.root.add_child(bench)
	var panel: Node2D = bench.get_node("CircuitPanel")
	for mode in [1, 0]:
		var action: String = panel.action_at(bench.weapon_button(mode).get_center())
		ctx.check(action == "weapon:%d" % mode, "自由靶场模式页签仍可点击")
		ctx._v53_key(bench, KEY_2 if mode == 1 else KEY_1)
		ctx.check(bench.board.model == mode and bench.plan.laser == (mode == 1) and "星弧" in bench.tip, "按键切换星弧试射模式")
		bench.board.clear_layer(false)
		bench.board.clear_layer(true)
		var plan: Dictionary = bench.board.compile_plan()
		if mode == 1:
			ctx.check(plan.speed == 240 and plan.capacity == 12 and plan.reach == 360 and plan.dps == 24, "激光裸枪参数")
		else:
			ctx.check(plan.speed == 200 and plan.capacity == 8 and plan.base_reach == 300 and plan.damage == 15 and is_equal_approx(plan.interval, 0.43), "实弹裸枪参数")
	bench.free()

static func _v55_straight_beam(ctx: SceneTree, arena: Node2D, context: String) -> void:
	arena.stop_beam()
	arena.pilot = Vector2(230, 108)
	arena.aim = Vector2.RIGHT
	arena.sustain_beam(0.8)
	var beam: RefCounted = arena.beam
	ctx.check(beam.reflections.is_empty() and beam.paths.size() == 1 and beam.paths[0].points.size() == 2
		and beam.paths[0].points[0] == arena.pilot and beam.paths[0].points[1].x > 368
		and is_equal_approx(beam.paths[0].points[1].y, 108.0), context + " 裸激光直穿试射镜原位置")

static func _test_v55_mirrors(ctx: SceneTree, arena: Node2D) -> void:
	arena.setup_run(1, 1, 5510)
	arena.board.clear_layer(false)
	arena.board.clear_layer(true)
	for shop in [false, true]:
		arena.wave = 3 if shop else 1
		arena.enter_hub(shop, false)
		var room: String = arena.phase
		arena.execute_room_target({"kind": "workbench"})
		var mirror: Array = arena.mirrors.duplicate(true)
		arena.pilot = Vector2(230, 108)
		arena.sustain_beam(0.8)
		ctx.check(arena.phase == "intermission" and arena.beam.reflections.size() == 1
			and Vector2(arena.beam.reflections[0].p).is_equal_approx(Vector2(368, 108)), "试射舱内真实镜面仍可反射")
		arena.modify("play")
		ctx.check(arena.phase == room and arena.mirrors.is_empty() and arena.fade_paths.is_empty(), room + " 返回后清除镜面与光路余辉")
		_v55_straight_beam(ctx, arena, room)
		arena.mirrors = mirror
		_v55_straight_beam(ctx, arena, room + " 残留镜面防御")
		arena.launch(Vector2(358, 108), Vector2(200, 0), {})
		arena.advance_shots(0.10)
		ctx.check(arena.shots.size() == 1 and arena.shots[0].p == Vector2(378, 108) and arena.shots[0].v == Vector2(200, 0), room + " 实弹忽略残留镜面")
	arena.setup_tutorial()
	ctx.check(arena.mirrors.is_empty(), "重开战役清除镜面")
	arena.start_wave(2)
	arena.tutorial.reset(arena)
	ctx.check(arena.mirrors.is_empty(), "重置教学即使上一波有镜面也能清场")
	arena.tutorial._advance_to(arena, 2)
	arena._open_tutorial_bench()
	arena.modify("fpart:分裂")
	arena.modify("fpart:索敌")
	arena.fire()
	arena.modify("play")
	ctx.check(arena.phase == "combat" and arena.tutorial.stage == 3 and arena.mirrors.is_empty(), "完成教学改装后清除试射镜")
	ctx._v53_key(arena, KEY_I)
	ctx._v53_key(arena, KEY_I)
	ctx._v57_buy_tutorial(arena)
	# 教学默认实弹，直接注入裸激光计划复测同一路径。
	var bare = Circuit.new(1)
	bare.clear_layer(false)
	arena.plan = bare.compile_plan()
	_v55_straight_beam(ctx, arena, "教学")
	var beam: RefCounted = arena.beam
	var origin = Vector2(160, 360)
	var wall = [Rect2(390, 300, 16, 120)]
	for blocks in [[], wall]:
		beam.trace(arena.plan, origin, Vector2.RIGHT, 2.0, [Vector2(302, 310)], [100], Rect2(80, 100, 360, 470), true, 0.016, blocks)
		var end_x = 440.0 if blocks.is_empty() else 390.0
		ctx.check(beam.reflections.is_empty() and beam.paths[0].points == PackedVector2Array([origin, Vector2(end_x, 360)]), "无镜面时裸激光遇边界或掩体只截断")
	var distant = [{"a": Vector2(410, 320), "b": Vector2(410, 400), "n": Vector2.LEFT}]
	var seek: Dictionary = bare.compile_plan()
	seek.seek = 1
	seek.pierce = 1
	beam.trace(seek, origin, Vector2.RIGHT, 2.0, [Vector2(260, 360), Vector2(320, 300)], [100, 100], arena.FIELD, true, 0.016, [], distant)
	ctx.check(beam.contacts.size() == 2 and beam.reflections.is_empty(), "穿透近靶后改锁侧靶，不在远镜前凭空反射")
	# 当前有镜面时求解器逐步推进。单测合并长段被近靶截短时的镜面标记。
	beam.ray_p = origin
	beam.ray_dir = Vector2.RIGHT
	beam.ray_targets.clear()
	beam.ray_targets.append(0)
	beam.ray_left = 2
	beam.seek_quantum = 14.0
	var clipped: float = beam.clip_surfaces(origin.x, origin.y, 1.0, 0.0, 360.0)
	ctx.check(beam.seg_hit_mirror and clipped == 250.0, "候选光段先与远镜相交")
	var shortened: float = beam.hit_targets(clipped, 300.0, 0.0, 1.0, 0.0, 1)
	ctx.check(shortened == 84.0 and beam.ray_left == 1 and not beam.seg_hit_mirror and beam.seg_wall_axis == -1, "截短到近靶所在步末后清除镜面与墙标记")
	for side in [-1.0, 1.0]:
		var direction = Vector2(1, side * 0.002).normalized()
		var grazing = [{"a": Vector2(200, 360), "b": Vector2(480, 360), "n": Vector2.UP}]
		beam.trace(arena.plan, Vector2(320, 360) - direction * 120.0, direction, 2.0, [], [], arena.FIELD, true, 0.016, [], grazing)
		ctx.check(beam.reflections.size() == 1 and (360.0 - beam.paths[0].points[-1].y) * side > 1.4, "双侧掠射只反射一次且法线推离镜面")

static func _test_v55_schedule(ctx: SceneTree, arena: Node2D) -> void:
	const Advisor = preload("res://scripts/advisor.gd")
	const LENGTHS := [7, 8, 9, 10, 12]
	const BOSSES := [[7], [8], [9], [5, 10], [6, 12]]
	for i in LENGTHS.size():
		arena.setup_run(0, i + 1, 5520 + i)
		var last: int = LENGTHS[i]
		ctx.check(arena.campaign_max_waves() == last, "难度 %d 共 %d 波" % [i + 1, last])
		for w in range(1, last + 1):
			var boss: bool = w in BOSSES[i]
			var commander: bool = w % 3 == 0 and not boss
			var context = "难度 %d 第 %d 波" % [i + 1, w]
			arena.start_wave(w)
			ctx.check(arena.skill_energy == 2.0 and arena.is_boss_wave(w) == boss and arena.is_midboss_wave(w) == commander, context + " 开局两段，主脑与指挥官不重叠")
			var info: Dictionary = Advisor.wave_profile(w, last)
			var review: Dictionary = Advisor.debrief({}, arena.board, false, w, i + 1, last)
			ctx.check((info.kind == "boss") == boss and ("首领" in review.insights[0]) == boss, context + " 预告与复盘一致")
			if boss:
				var enemy: Dictionary = arena.make_enemy("boss", arena.pilot)
				var arch_m: float = float(ctx.V57Roster.BOSS_ARCHETYPES.get(enemy.boss_id, {}).get("hp_mult", 1.0))
				var hp: float = 2175.0 * arena.diff_data.enemy_hp_mult * (1.0 + maxi(0, w - 7) * 0.12) * (0.72 if w < last else 1.0) * arch_m
				ctx.check(arena.spawn_portals[0].kind == "boss" and enemy.hp == roundf(hp) and arena.sector_event.kind == "overcharge", context + " 主脑血量及充能圈")
			elif commander:
				ctx.check(arena.spawn_portals[0].kind == "commander", context + " 指挥官出场")
			else:
				var extra: int = arena.diff_data.extra_enemies
				if w == 1 and i < 4:
					extra = 1 if i == 3 else 0
				elif w == 2 and i < 4:
					extra = mini(1, extra)
				var sid_s = String(arena.special_stage.get("id", ""))
				if sid_s == "swarm_tide":
					ctx.check(arena.remaining_enemy_count() >= 14 and arena.remaining_enemy_count() <= 24, context + " 蜂群潮汐 2.5× 敌机数")
				elif sid_s == "titan_phalanx":
					ctx.check(arena.remaining_enemy_count() >= 5 and arena.remaining_enemy_count() <= 11, context + " 巨像盾阵敌机数")
				else:
					ctx.check(arena.remaining_enemy_count() == mini(14, 5 + mini(w, 6) + extra), context + " 常规敌机数封顶")
		arena.endless_mode = true
		for offset in range(1, 11):
			var w: int = last + offset
			ctx.check(arena.is_boss_wave(w) == (offset % 5 == 0) and (Advisor.wave_profile(w, last).kind == "boss") == arena.is_boss_wave(w), "无尽按各难度终波起每五波刷新主脑")
		arena.start_wave(last + 5)
		var endless_boss: Dictionary = arena.make_enemy("boss", arena.pilot)
		var e_arch_m: float = float(ctx.V57Roster.BOSS_ARCHETYPES.get(endless_boss.boss_id, {}).get("hp_mult", 1.0))
		ctx.check(endless_boss.hp == roundf(2175.0 * arena.diff_data.enemy_hp_mult * (1.0 + (last - 7) * 0.12) * pow(1.11, 5) * e_arch_m), "无尽首领耐久从终波起计算")
	const Profile = preload("res://scripts/profile.gd")
	var path = "user://smoke_v59_smoke_v55_%d.json" % OS.get_process_id()
	var loss: Dictionary = Profile.record_run({"wave": 10, "diff_level": 5}, path)
	ctx.check(loss.newly_unlocked.is_empty(), "深渊第十波失守不能误领主脑或无尽成就")
	var clear: Dictionary = Profile.record_run({"wave": 12, "diff_level": 5, "won": true}, path)
	ctx.check(clear.newly_unlocked.size() == 2 and not clear.profile.achievements.has("endless_push"), "通关只获得主脑与深渊成就")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func _test_v55_loot(ctx: SceneTree, arena: Node2D) -> void:
	const Roster = preload("res://scripts/roster.gd")
	const Shop = preload("res://scripts/shop_room.gd")
	const Advisor = preload("res://scripts/advisor.gd")
	const BASIC := ["棱镜", "星环", "折光追击", "极光折跃"]
	arena.setup_run(0, 1, 5530)
	var board: Circuit = arena.board
	var rng: RandomNumberGenerator = arena.rng
	var rare_reward = false
	var rare_shop = false
	var t3_drop = false
	var t3_reward = false
	for w in range(1, 8):
		arena.start_wave(w)
		var tier: int = [1, 1, 1, 2, 2, 2, 3][w - 1]
		var shop_tier: int = [1, 1, 2, 2, 2, 3, 3][w - 1]
		ctx.check(Roster.max_module_tier_for_wave(w) == tier, "第 %d 波掉落等级上限" % w)
		for shop in [false, true]:
			var pool: Array = Roster.available_blueprints_for_wave(w, true, shop)
			if w < (3 if shop else 4):
				ctx.check(pool.is_empty(), "商店/战利品开放前拒绝试制蓝图")
			elif w < (6 if shop else 7):
				var names: Array = []
				for bp in pool:
					if bp.watts <= 8 and not Roster.is_single_use_blueprint(bp.spec):
						names.append(bp.name)
				ctx.check(pool.size() == 4 and names == BASIC, "过渡期只有四张可复用基础蓝图")
			else:
				ctx.check(pool == Roster.all_blueprints(true) and Roster.available_blueprints_for_wave(w, false, shop) == Roster.all_blueprints(false), "高阶蓝图按成就开放")
		for trial in range(1, 21):
			rng.seed = trial
			var context = "第 %d 波 种子 %d" % [w, trial]
			for part in Circuit.all_modules():
				board.owned[part] = 0
			var choices: Array = Roster.build_rewards(board, rng, w, true)
			var stock: Array = Shop.generate_stock(board, rng, w, true)
			var valid: bool = choices.size() == 3 and stock.size() == 5
			var offered = false
			for card in choices:
				for part in card.get("parts", []):
					valid = valid and Circuit.MODULE_TIER[part] <= tier
					if w == 7 and Circuit.MODULE_TIER[part] == 3:
						t3_reward = true
				valid = valid and card.kind != "blueprint"
				if card.kind == "wildcard_core":
					offered = true
					valid = valid and w >= 4
					if w == 7:
						rare_reward = true
			ctx.check(valid and (w != 4 or offered), context + " 奖励等级与万能核心门控（零蓝图免费掉落）")
			var fifth: Dictionary = stock[4]
			valid = Circuit.MODULE_TIER[stock[0].part] <= shop_tier and Circuit.MODULE_TIER[stock[1].part] <= shop_tier
			if w < 3:
				valid = valid and fifth.kind == "armor_dmg" and fifth.kind != stock[3].kind and fifth.price >= 32 and fifth.price <= 42
			else:
				# v8.0：黑市商摊严禁售卖试制蓝图（仅左下制作台开放），5 号货位改为售卖紫色万能核心
				valid = valid and fifth.kind == "wildcard_core" and int(fifth.get("wildcards", 0)) == 1
				if w == 6:
					rare_shop = true
			ctx.check(valid and fifth.pos == Shop.ITEM_SPOTS[4] and stock.all(func(it): return String(it.kind) != "blueprint"), context + " 商店货位与等级（严禁直售蓝图）")
			for at_cap in [false, true]:
				if at_cap:
					for part in Circuit.all_modules():
						if Circuit.MODULE_TIER[part] <= shop_tier:
							board.owned[part] = Circuit.module_collect_cap(part)
					stock = Shop.generate_stock(board, rng, w, true)
					valid = stock[0].kind == "rate" and stock[1].kind == "dmg"
					for card in Roster.build_rewards(board, rng, w, true):
						for part in card.get("parts", []):
							valid = valid and Circuit.MODULE_TIER[part] <= tier
					ctx.check(valid, context + " 当前等级全满只售属性强化，奖励不越级")
				arena.pickups.clear()
				arena.wave_part_drops = 0
				for j in 24:
					arena.maybe_drop({"kind": "scout", "elite": "swift" if j % 2 else "", "p": arena.pilot})
				arena.maybe_drop({"kind": "commander", "p": arena.pilot})
				valid = arena.wave_part_drops >= 1
				for loot in arena.pickups:
					valid = valid and loot.type in ["coin", "part", "wildcard"]
					if loot.type == "wildcard":
						valid = valid and w >= 3
					if loot.type == "part":
						valid = valid and Circuit.MODULE_TIER[loot.kind] <= tier
						if w == 7 and Circuit.MODULE_TIER[loot.kind] == 3:
							t3_drop = true
				ctx.check(valid, context + " 击杀掉落不越级，满配 %s" % str(at_cap))
	ctx.check(t3_drop and t3_reward and rare_reward and rare_shop, "第 7 波实掉 T3 与万能核心，第 6 波黑市出现高阶合成蓝图")
	arena.wave = 3
	arena.enter_hub(true, false)
	arena.credits = 100
	ctx.check(arena.refresh_shop_stock() and arena.shop_stock[4].kind == "wildcard_core" and arena.shop_stock.all(func(it): return String(it.kind) != "blueprint"), "首轮黑市刷新不售蓝图，5 号位售卖万能核心")
	arena.shop_stock = Shop.generate_stock(board, rng, 2)
	var core: Dictionary = arena.shop_stock[4]
	var rec: Dictionary = Advisor.recommend_shop(board, [core], arena.credits, 0.7, 3)
	ctx.check(rec.index == 0 and "护甲" in rec.reason and "8%" in rec.reason, "导购说明战术核心两种效果")
	var hp: float = arena.player_hp
	var armor: float = arena.player_max_armor
	var dmg: float = arena.damage_mult
	ctx.check(arena.buy_shop_item(4) and not arena.buy_shop_item(4) and arena.credits == 92 - core.price
		and arena.player_max_hp == hp and arena.player_hp == hp and arena.player_max_armor == armor + 5 and is_equal_approx(arena.damage_mult, dmg + 0.08), "复合护甲板仅扣款一次，最大护甲 +5、伤害 +8%，不改生命")

static func _test_v55_skills(ctx: SceneTree, arena: Node2D) -> void:
	for pilot in 3:
		arena.setup_run(pilot, 5, 5540 + pilot)
		var board: Circuit = arena.board
		board.clear_layer(false)
		board.clear_layer(true)
		board.bonus_watts = 50
		for part in Circuit.all_modules():
			board.owned[part] = Circuit.module_collect_cap(part)
		board.grid = ["枪械", "分裂", "分裂", "穿甲", "穿甲", "穿甲", "链雷", "链雷", "爆炸", "爆炸", "反弹", "反弹"]
		for part in ["扇射", "收束", "暴击", "速射"]:
			board.smart_toggle_gun_part(part)
		arena.fire_rate_bonus = 2.0
		arena.start_wave(1)
		arena.obstacles.clear()
		var sp: Dictionary = arena.weapon_skill_profile()
		ctx.check(board.verify_invariants() == "" and arena.plan.path.size() == 12 and arena.plan.crit_chance == 0.25, "满板高射速构筑合法")
		ctx.check(sp.dmg_scale == 1.85 and sp.rate_scale == 1.45 and is_equal_approx(sp.crit_chance, 0.1625) and sp.blast == 0
			and sp.chain_lightning == 0 and sp.armor_pierce == 3 and sp.ricochet == 0 and "暴击16%" in sp.traits_label, "高输出武器仅继承封顶数值加成（零模块特效）且与属性面板一致")
		for energy in [2.0, 4.0]:
			var oc: bool = energy == 4.0
			arena.skill_energy = energy
			arena.shots.clear()
			ctx.check(arena.trigger_skill() and arena.last_skill_overcharged == oc, "按当前能量施放对应技能")
			if pilot == 0:
				var duration: float = 3.2 + 0.85 * 0.90 if oc else 2.2 + 0.85 * 0.70
				ctx.check(is_equal_approx(arena.overdrive_t, duration), "零式爆发持续时间")
			if pilot == 1:
				ctx.check(arena.pylons.size() == 1 and arena.pylons[0].overcharged == oc, "重复施放替换上一座折光塔")
				var tower: Dictionary = arena.pylons[0]
				var life: float = 5.0 + 0.85 * 1.15 if oc else 3.8 + 0.85 * 0.90
				ctx.check(is_equal_approx(tower.life, life), "折光塔实际持续时间符合上限")
				arena.enemies = [arena.make_enemy("boss", tower.p + Vector2(100, 0))]
				arena.advance_pylons(0.16)
				ctx.check(is_equal_approx(tower.fire_cd, (0.62 if oc else 0.72) / 1.45), "折光塔射速继承上限")
			else:
				var count: int = (10 if oc else 6) if pilot == 0 else (9 if oc else 6)
				var base: float = (13.0 if oc else 10.0) if pilot == 0 else (10.0 if oc else 8.0)
				var valid: bool = arena.shots.size() == count
				for shot in arena.shots:
					valid = valid and is_equal_approx(shot.damage, base * (arena.damage_mult + 0.08) * 1.85) and shot.blast == 0 and shot.chain_lightning == 0 and shot.ricochet == 0 and is_equal_approx(shot.crit_chance, 0.1625)
				ctx.check(valid, "追猎针与火花的数量、伤害和数值加成封顶且零特效触发")
	arena.setup_run(0, 1, 5544)
	arena.overdrive_t = 1.0
	arena.fire()
	ctx.check(is_equal_approx(arena.cooldown, arena.plan.interval / 1.22) and is_equal_approx(arena.shots[0].damage, arena.plan.damage * (arena.damage_mult + 0.08) * 1.15), "过载实弹伤害 +15%，射速 +22%")
	arena.setup_run(1, 1, 5545)
	arena.board.clear_layer(false)
	arena.board.clear_layer(true)
	arena.start_wave(1)
	arena.obstacles.clear()
	arena.enemies = [arena.make_enemy("boss", arena.pilot + Vector2(100, 0))]
	arena.overdrive_t = 2.0
	arena.sustain_beam(0.5)
	var ratio: float = 0.5 * 1.22 / arena.plan.charge
	var damage: float = Circuit.beam_dps(arena.plan, ratio) * (arena.damage_mult + 0.08) * 1.15 * lerpf(0.25, 1.0, ratio) * 0.5
	ctx.check(is_equal_approx(arena.beam_ratio, ratio) and is_equal_approx(arena.laser_damage, damage), "过载激光伤害 +15%，充能 +22%")
