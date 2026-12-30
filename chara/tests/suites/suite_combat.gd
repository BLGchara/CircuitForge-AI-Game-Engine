extends RefCounted
# 首领战、双轨护甲经济、奇遇地形与 v0.56 / v0.61–v0.83 战斗回归测试套件

const Circuit = preload("res://scripts/circuit.gd")
static func test_v56(ctx: SceneTree) -> void:
	var arena: Node2D = preload("res://scripts/arena.gd").new()
	arena.skip_profile_save = true
	ctx.root.add_child(arena)
	arena.set_physics_process(false)
	_test_v56_bosses(ctx, arena)
	_test_v56_endless_balance(ctx, arena)
	_test_v56_skill_scaling(ctx, arena)
	_test_v56_burn_merge(ctx)
	_test_v56_deflect_rework(ctx, arena)
	_test_v56_tutorial_stats_panel(ctx, arena)
	arena.free()

static func _test_v56_bosses(ctx: SceneTree, a: Node2D) -> void:
	const Roster = preload("res://scripts/roster.gd")
	var pos = Vector2(680, 380)
	for level in range(1, 4):
		a.setup_run(0, level, 56 + level)
		ctx.check(a.campaign_boss_id == "overmind" and a.vanguard_boss_id == "overmind", "普通战役固定主脑 %d" % level)
	a.setup_run(0, 1, 561)
	for w in [3, 6]:
		a.wave = w
		var cmd: Dictionary = a.make_enemy("commander", pos)
		ctx.check(cmd.max_hp == (720.0 if w == 3 else 1195.0) and cmd.shield_hp == roundf(cmd.max_hp * 0.15), "指挥官成长与外盾 %d" % w)
	for level in [4, 5]:
		var pairs = {}
		for seed_val in range(1, 17):
			a.setup_run(0, level, seed_val)
			var pair: Array = [a.campaign_boss_id, a.vanguard_boss_id]
			ctx.check(pair[0] != pair[1] and not "overmind" in pair and Roster.BOSS_ARCHETYPES.has(pair[0]) and Roster.BOSS_ARCHETYPES.has(pair[1]), "高难首领互斥 %d/%d" % [level, seed_val])
			pairs[str(pair)] = true
		ctx.check(pairs.size() >= 4, "高难种子可产生多种配对")
		for w in [5 if level == 4 else 6, a.campaign_max_waves()]:
			a.wave = w - 1
			a.refresh_advisor()
			a.start_wave(w)
			a.advance_spawns(1.1)
			var unit: Dictionary = a.enemies[0]
			ctx.check(unit.boss_name in a.advisor_brief.threat and unit.boss_id == a.last_boss_id and unit.boss_id == (a.campaign_boss_id if w == a.campaign_max_waves() else a.vanguard_boss_id), "预告与传送门实际首领一致")
	a.endless_mode = true
	var picked = {}
	for i in range(1, 56):
		var last: String = a.last_boss_id
		var w: int = a.campaign_max_waves() + 5 * i
		var preview: String = a.boss_id_for_wave(w)
		a.start_wave(w)
		ctx.check(preview == a.last_boss_id and last != preview, "无尽第 %d 次首领抽签不连重" % i)
		picked[preview] = true
	ctx.check(picked.size() == 7, "无尽首领全池可达（含 3 名大型机械泰坦首领）")
	for mode in ["normal", "endless", "abyss"]:
		var e = ctx._v56_spawn(a, "overmind")
		if mode == "endless":
			a.endless_mode = true
		if mode == "abyss":
			a.diff_data = Roster.DIFFICULTIES[4]
		a.spawn_enemy_bullet(pos, Vector2.LEFT, 5, Color.RED)
		a.damage_enemy(0, 99999.0, e.p)
		var shield = roundf(2175.0 * (0.18 if mode == "normal" else 0.28))
		ctx.check(e.hp == 1087.5 and e.phase2 and e.phase_invuln == 1.0 and e.shield_hp == shield and a.enemy_shots.is_empty() and a.spawn_portals.size() == 2, "主脑锁血、清弹、护卫与过载盾 " + mode)
		a.advance_enemies(0.75)
		a.damage_enemy(0, 99999.0, e.p, "laser")
		ctx.check(e.hp == 1087.5 and e.shield_hp == shield and a.total_damage == 1087.5, "无敌不扣盾、不虚增伤害")
		a.advance_enemies(0.25)
		a.damage_enemy(0, 99999.0, e.p)
		ctx.check(e.hp == 0.0, "转场后不再锁血")
	var weaver = ctx._v56_spawn(a, "prism_weaver")
	a._advance_weaver(weaver, 3.0)
	a._advance_hazards(8.0)
	ctx.check(a.mirrors.all(func(m): return not m.has("ttl")), "临时折射镜在 8 秒后到期")
	weaver = ctx._v56_spawn(a, "prism_weaver")
	ctx.check(a.enemies.size() == 3 and a.enemies[1].kind == "prism_node" and a.enemies[1].hp == 305.0, "双节点随本体出场")
	a.damage_enemy(0, 100.0, pos)
	ctx.check(weaver.hp == 2103.0, "双节点减伤 28%")
	a.damage_enemy(1, 999.0, pos)
	a.damage_enemy(0, 100.0, pos)
	ctx.check(weaver.vuln_t == 4.0 and weaver.hp == 1995.5, "破节点后剩余减伤与易伤相乘")
	weaver.tp_cd = 0.01
	weaver.hazard_cd = 0.01
	a.advance_enemies(0.02)
	ctx.check(weaver.tp_telegraph == 0.75 and weaver.tp_target.distance_to(a.pilot) >= 210.0 and a.mirrors[-1].ttl == 8.0, "安全折跃提前预告与临时镜")
	a.pilot = weaver.tp_target
	a.advance_enemies(0.75)
	ctx.check(weaver.tp_telegraph == 0.75 and a.pilot.distance_to(weaver.tp_target) >= 210.0, "预警时冲到落点必须重新预警")
	var destination: Vector2 = weaver.tp_target
	a.advance_enemies(0.75)
	ctx.check(weaver.p.is_equal_approx(destination) and weaver.p.distance_to(a.pilot) >= 210.0 and weaver.tp_telegraph == 0.0, "织网者抵达预警点")
	a.advance_enemies(12.5)
	ctx.check(a._prism_nodes(weaver).size() == 2 and not a.mirrors[0].has("ttl"), "节点缺失约 13 秒后补足")
	a.damage_enemy(0, 99999.0, pos)
	a.advance_shots(0.01)
	ctx.check(a.enemies.is_empty() and a.mirrors.all(func(m): return not m.has("ttl")) and a.boss_hazards.is_empty(), "织网者无锁血，死亡清节点和临时镜")
	var forge = ctx._v56_spawn(a, "abyss_forge")
	a.damage_enemy(0, 99999.0, pos)
	ctx.check(forge.hp == 0.0 and not forge.phase2, "熔炉满甲可被单发穿盾击杀")
	forge = ctx._v56_spawn(a, "abyss_forge")
	ctx.check(forge.armor_layers == 3 and forge.shield_hp == roundf(2175.0 * 0.15), "三层熔炉外甲")
	for layer in [2, 1, 0]:
		var hp: float = forge.hp
		a.damage_enemy(0, forge.shield_hp + 10.0, pos)
		ctx.check(forge.hp == hp - 10.0 and forge.armor_layers == layer and is_equal_approx(forge.fire_boost, 1.0 + (3 - layer) * 0.12), "破盾溢出与永久狂暴")
		a.advance_enemies(3.0)
		ctx.check(forge.shield_hp == 0.0, "重装前裸核")
		a.advance_enemies(0.5)
		ctx.check((forge.shield_hp > 0) == (layer > 0), "仅有余甲时才重装")
	a.damage_enemy(0, 99999.0, pos)
	ctx.check(forge.hp == 0 and a.boss_hazards.is_empty(), "熔炉无锁血且死亡清场")
	forge = ctx._v56_spawn(a, "abyss_forge")
	a._forge_attack(forge, 0, Vector2.LEFT)
	a.advance_enemy_shots(4.0)
	ctx.check(a.boss_hazards.size() == 5 and a.boss_hazards[0].kind == "lava_zone" and a.boss_hazards[0].ttl == 3.5, "重炮落地生成熔岩")
	a.pilot = a.boss_hazards[2].p
	a.invuln = 0.0
	var hp0: float = a.player_hp
	var armor0: float = a.player_armor
	a._advance_hazards(1.0)
	ctx.check(a.player_hp == hp0 and a.player_armor == armor0 - 12.0, "熔岩每秒伤害优先扣甲")
	a.obstacles = [Rect2(810, 240, 40, 300)]
	a._forge_attack(forge, 1, Vector2.LEFT)
	var cross: Dictionary = a.boss_hazards[-1]
	a._advance_hazards(0.85)
	ctx.check(cross.lines.size() == 4 and is_equal_approx(cross.ttl, 1.8) and is_equal_approx(cross.lines[0][1].x, 850.0), "十字熔柱预警结束并被掩体挡住")
	var old_angle: float = cross.angle
	a._advance_hazards(0.3)
	ctx.check(cross.angle > old_angle, "熔柱慢速旋转")
	a._advance_hazards(1.51)
	ctx.check(a.boss_hazards.is_empty(), "熔柱与熔岩自然到期")
	var cryo = ctx._v56_spawn(a, "cryo_arbiter")
	a.damage_enemy(0, 1800.0, pos)
	ctx.check(cryo.hp == 375.0 and cryo.cryo_marks == 2 and a.boss_hazards.size() == 4, "单击跨双阈值完整触发冰域且不锁血")
	cryo = ctx._v56_spawn(a, "cryo_arbiter")
	a.damage_enemy(0, 750.0, pos)
	ctx.check(cryo.hp == 1425.0 and cryo.cryo_marks == 1 and a.boss_hazards.size() == 2, "冰域首阈值")
	a.damage_enemy(0, 750.0, pos)
	ctx.check(cryo.hp == 675.0 and cryo.cryo_marks == 2 and a.boss_hazards.size() == 4 and a.boss_hazards[0].ttl == 6.0, "冰域第二阈值不停伤")
	a.pilot = a.boss_hazards[0].p
	ctx.check(a._ice_speed() == 0.65, "冰域限速")
	cryo.charge_cd = 0.01
	a.advance_enemies(0.02)
	a.damage_enemy(0, 173.0, pos)
	ctx.check(cryo.charge_t == 2.4 and cryo.vuln_t == 0.0, "聚能不足 8% 不打断")
	a.damage_enemy(0, 1.0, pos)
	a.damage_enemy(0, 8.0, pos)
	ctx.check(cryo.charge_t == 0 and cryo.vuln_t == 3.2 and cryo.hp == 491.0, "冰冠累计打断并实装增伤")
	cryo.charge_cd = 0.0
	a.advance_enemies(0.01)
	a.advance_enemies(2.4)
	ctx.check(a.enemy_shots.size() == 42, "未打断释放六芒星爆")
	a.damage_enemy(0, 99999.0, pos)
	ctx.check(cryo.hp == 0 and a.boss_hazards.is_empty(), "仲裁者无锁血且清理冰域")
	for id in Roster.BOSS_ARCHETYPES:
		for pattern in (8 if id == "overmind" else 7):
			var unit = ctx._v56_spawn(a, id)
			unit.fire_cd = 0.0
			unit.pattern = pattern
			a.advance_enemies(0.016)
			ctx.check(unit.pattern == pattern + 1 and (unit.telegraph > 0 or unit.tp_telegraph > 0 or not a.enemy_shots.is_empty() or not a.boss_hazards.is_empty() or a.enemies[-1].kind == "drone"), "%s 招式 %d 产生实际威胁" % [id, pattern])

static func _test_v56_endless_balance(ctx: SceneTree, a: Node2D) -> void:
	const Roster = preload("res://scripts/roster.gd")
	a.setup_run(0, 4, 5602)
	a.endless_mode = true
	for n in [1, 5, 12]:
		a.wave = 10 + n
		var pos = Vector2(490, 360)
		ctx.check(a.make_enemy("scout", pos).hp == roundf(65.0 * 1.78 * 2.26 * pow(1.09, n) * pow(1.18, n / 6)), "无尽普通敌机成长")
		ctx.check(a.make_enemy("commander", pos).hp == roundf(720.0 * 1.78 * 2.54 * pow(1.10, n) * pow(1.18, n / 6)), "无尽指挥官成长")
		ctx.check(a.make_enemy("boss", pos).hp == roundf(2175.0 * 1.78 * 1.36 * pow(1.11, n) * pow(1.18, n / 6)), "无尽首领成长")
	a.wave = 300
	ctx.check(a.eff_enemy_speed_mult() == 2.15 and a.eff_enemy_fire_mult() == 2.45 and a.eff_enemy_dmg_mult() == 2.80, "无尽速度、频率与伤害硬封顶")
	a.spawn_enemy_bullet(a.pilot, Vector2.LEFT * 100, 10.0, Color.RED)
	ctx.check(is_equal_approx(a.enemy_shots[0].v.length(), 215.0) and is_equal_approx(a.enemy_shots[0].dmg, 28.0), "高波次弹速与伤害只乘一次")
	a.wave = 11
	var growth = {}
	for i in 30:
		for it in Roster.build_rewards(a.board, a.rng, 10, false, 10):
			ctx.check(not it.kind.begins_with("endless_"), "战役内无无尽奖励")
		for it in Roster.build_rewards(a.board, a.rng, 11, false, 10):
			growth[it.kind] = it
	ctx.check(growth.has("endless_core") and growth.has("endless_reactor"), "无尽两种成长奖励可抽取")
	for part in Circuit.all_modules():
		a.board.owned[part] = Circuit.module_collect_cap(part)
	a.enter_shop()
	for _ek in 24:
		if a.shop_stock[3].kind == "endless_core":
			break
		a.credits = 1000
		a.refresh_shop_stock()
	a.credits = 1000
	a.damage_mult = 1.9
	a.player_hp = 20
	var max_hp: float = a.player_max_hp
	ctx.check(a.shop_stock[3].kind == "endless_core" and a.buy_shop_item(3) and a.player_hp == 68 and a.player_max_hp == max_hp + 18 and is_equal_approx(a.damage_mult, 1.99), "满配黑市可消费并实际获得无尽微核")
	a.damage_mult = 2.1
	a.refresh_shop_stock()
	for _ek2 in 24:
		if a.shop_stock[3].kind == "endless_core":
			break
		a.credits = 1000
		a.refresh_shop_stock()
	ctx.check(a.buy_shop_item(3) and is_equal_approx(a.damage_mult, 2.15), "刷新仍有成长项且伤害边际收敛")
	for rate in [1.0, 2.0]:
		var watts: int = a.board.limit()
		var cd: float = a.dash_cd_mult
		a.fire_rate_bonus = rate
		a.reward_claimed = false
		a.reward_choices = [growth.endless_reactor]
		a.claim_reward(0)
		ctx.check(a.board.limit() == watts + 2 and is_equal_approx(a.fire_rate_bonus, rate * (1.06 if rate < 1.9 else 1.03)) and is_equal_approx(a.dash_cd_mult, cd * 0.95), "反应炉实发供电、射速和冷却")

static func _test_v56_skill_scaling(ctx: SceneTree, a: Node2D) -> void:
	for pilot in 3:
		a.setup_run(pilot, 1, 5603)
		var starter: Dictionary = a.weapon_skill_profile()
		ctx.check(starter.dmg_scale >= 1.0 and starter.dmg_scale <= 1.18, "初始主动技倍率 %d" % pilot)
		var b: Circuit = a.board
		b.unlimited = true
		b.grid = ["枪械","加速","分裂","分裂","延时","延时","索敌","减速","减速","偏折","偏折","偏折"]
		b.gun.fill("")
		b.gun[9] = "高速"
		b.upgrade(false, 1)
		b.upgrade(false, 9)
		b.upgrade(false, 10)
		a.start_wave(1)
		a.obstacles.clear()
		a.props.clear()
		var sp: Dictionary = a.weapon_skill_profile()
		ctx.check(sp.range_scale == 1.48 and sp.split_bonus == 2 and sp.turn_boosted == 0 and sp.turn_level == 0 and sp.slow_level == 0 and sp.seek_level == 0, "技能射程与数量封顶，不继承模块特效")
		ctx.check("射程" in str(sp.sources) and "聚焦裂变" in str(sp.sources) and sp.skill_summary.has("overcharge"), "来源覆盖射程与共振数值加成")
		for oc in [false, true]:
			var tier: Dictionary = sp.skill_summary.overcharge if oc else sp.skill_summary.basic
			a.pilot = Vector2(240, 300)
			a.shots.clear()
			a.enemies.clear()
			a.skill_energy = 4.0 if oc else 2.0
			ctx.check(a.trigger_skill(), "可施放强化技能")
			if pilot == 1:
				var tower: Dictionary = a.pylons[0]
				var far: Dictionary = a.make_enemy("scout", tower.p + Vector2.RIGHT * 540)
				a.enemies = [far]
				a.advance_pylons(0.2)
				ctx.check(far.hp == far.max_hp and is_equal_approx(tower.range, 360.0 * 1.48), "折光塔不会超射程锁定")
				far.p.x -= 40.0
				a.advance_pylons(0.2)
				ctx.check(far.slow_t == 0.0 and is_equal_approx(far.max_hp - far.hp, tier.damage) and is_equal_approx(tower.buff_radius, (62.0 if oc else 46.0) * lerpf(1.0, 1.48, 0.72)), "折光塔命中 500px 外目标仅结算数值伤与光环增幅，不触发减速特效")
			else:
				var shot: Dictionary = a.shots[0]
				var count: int = (10 if oc else 6) if pilot == 0 else (9 if oc else 6)
				ctx.check(a.shots.size() == count and tier.count == count and shot.turn_level == 0 and shot.slow_level == 0 and shot.blast == 0 and shot.chain_lightning == 0 and shot.seek == (1 if pilot == 0 else 0), "追猎针/火花仅吃数值加成，零模块特效")
				ctx.check(is_equal_approx(shot.remaining, (420 if pilot == 0 else 180) * 1.48) and shot.life * shot.v.length() >= shot.remaining - 0.001, "技能弹丸可飞完整射程")
				if pilot == 2:
					ctx.check(is_equal_approx(a.pilot.x - 240.0, (252 if oc else 196) * lerpf(1.0, 1.48, 0.85)) and shot.blast == 0, "实算突斩位移且火花不带爆炸特效")
	a.plan.crit_chance = 0.9
	ctx.check(a.weapon_skill_profile().crit_chance == 0.25, "极端暴击率封顶")

static func _test_v56_burn_merge(ctx: SceneTree) -> void:
	var zones = []
	var op = {"radius":80.0, "seconds":1.2, "rpm":100, "count":5}
	for x in [0.0, 200.0, 100.0]:
		Circuit.spawn_burn_zone(zones, 2, Vector2(x, 0), 10.0, op)
	var z: Dictionary = zones[0]
	ctx.check(zones.size() == 1 and z.merge_stacks == 3 and z.p == z.center and z.center.is_equal_approx(Vector2(100, 0)), "满弹预算下链式吞并")
	ctx.check(is_equal_approx(z.radius, sqrt(80.0 * 80.0 * 1.88)) and is_equal_approx(z.damage, z.base_damage * 2.20) and z.merge_flash == 0.36, "合并面积、层数和闪光")
	for i in 120:
		Circuit.spawn_burn_zone(zones, 2, z.center, 20.0 if i == 1 else 1.0, op)
	ctx.check(zones.size() == 1 and z.radius == 132.0 and z.merge_stacks == 4 and is_equal_approx(z.damage, 20.0 * 5 * 1.35 / 11.0 * 2.80) and z.life == 4.6, "多次合并封顶且不复乘增伤")
	Circuit.advance_burn_zone(z, 0.4)
	ctx.check(z.merge_flash == 0.0 and z.max_life == 4.6, "融合脉冲到期")
	zones.clear()
	op.radius = 40.0
	for i in 20:
		Circuit.spawn_burn_zone(zones, 6, Vector2.ZERO, 5.0, op)
	ctx.check(is_equal_approx(zones[0].radius, 40.0 * 1.88), "小星环按初始半径封顶")

static func _test_v56_deflect_rework(ctx: SceneTree, a: Node2D) -> void:
	a.setup_run(0, 1, 5605)
	a.obstacles.clear()
	a.props.clear()
	var pos = Vector2(540, 360)
	for level in range(1, 4):
		var b = ctx._v47_board("偏折", level)
		b.unlimited = true
		var p = b.compile_plan()
		var base: float = [1.0, 1.0, 1.18, 1.26][level]
		var flank: float = [1.0, 1.14, 1.28, 1.40][level]
		var shield: float = [1.0, 1.10, 1.55, 2.0][level]
		ctx.check(p.steps.is_empty() and p.timing[level] == 0 and p.turn_level == level, "偏折常驻 %d" % level)
		for seek in [0, 2]:
			p.seek = seek
			var unit: Dictionary = a.make_enemy("warden", pos)
			a.enemies = [unit]
			a.shots.clear()
			a.launch(pos - Vector2(180, 0), Vector2.RIGHT * 240.0, p, 10.0)
			var shot: Dictionary = a.shots[0]
			var max_y = 0.0
			for i in 100:
				a.advance_shots(1.0 / 60.0)
				max_y = maxf(max_y, absf(shot.p.y - pos.y))
				if a.shots.is_empty():
					break
			ctx.check(shot.flanked_shield and max_y > 32.0 and a.warden_blocks == 0 and is_equal_approx(unit.max_hp - unit.hp, 10.0 * base * flank * Circuit.seek_damage_mult(seek)), "绕盾轨迹与实算侧击 %d/%d" % [level, seek])
		for i in range(1, level + 1):
			ctx.check(b.upgrade(false, i) == (i <= 2), "偏折Ⅱ最多两枚")
		p = b.compile_plan()
		var upgrades = mini(level, 2)
		var elite: Dictionary = a.make_enemy("scout", pos, "shielded")
		elite.shield_hp = 100.0
		a.enemies = [elite]
		a.launch(pos, Vector2.RIGHT * 200, p, 10.0)
		a.advance_shots(0.01)
		ctx.check(p.turn_boosted == upgrades and is_equal_approx(100.0 - elite.shield_hp, 10.0 * (base + 0.10 * upgrades) * (shield + 0.20 * upgrades)), "偏折Ⅱ稳定增伤与破盾 %d" % level)
	var combo = ctx._v47_board("偏折", 2)
	combo.unlimited = true
	combo.equip(false, 3, "索敌")
	ctx.check(combo.evaluate_build_score("burst", true) > combo.evaluate_build_score(), "护盾波次提高偏折与索敌组合估值")
	var plan = ctx._v47_board("偏折", 3, true).compile_plan()
	var warden: Dictionary = a.make_enemy("warden", pos)
	a.enemies = [warden]
	a.plan = plan
	a.pilot = pos - Vector2(180, 0)
	a.aim = Vector2.RIGHT
	a.sustain_beam(2.0)
	ctx.check(a.beam.contacts.size() == 1 and a.beam.contacts[0].flanked_shield and warden.hp < warden.max_hp and a.warden_blocks == 0, "激光绕盾逐段切入")
	a.beam.trace(plan, a.pilot, a.aim, 2.0, [pos], [100.0], a.FIELD, true, 0.01, [Rect2(446, 260, 16, 200)], [], 0, {0:warden})
	ctx.check(a.beam.contacts.is_empty(), "绕盾激光仍由掩体截断")
	plan.seek = 2
	a.beam.trace(plan, a.pilot, a.aim, 2.0, [pos], [100.0], a.FIELD, true, 0.01, [], [], 0, {0:warden})
	ctx.check(a.beam.contacts.size() == 1 and a.beam.contacts[0].flanked_shield, "激光索敌不会覆盖偏折侧切航点")
	var spec = ctx._v47_board("偏折", 3).compile_plan()
	for src in ["proj", "laser", "skill"]:
		var shielded: Dictionary = a.make_enemy("scout", pos, "shielded")
		var near: Dictionary = a.make_enemy("scout", pos + Vector2(66, 0))
		var far: Dictionary = a.make_enemy("scout", pos + Vector2(72, 0))
		a.enemies = [shielded, near, far]
		shielded.shield_hp = 20.0
		a.damage_enemy(0, 10.0, pos, src, 0, 0.0, spec)
		a.damage_enemy(0, 1.0, pos, src, 0, 0.0, spec)
		if src == "skill":
			ctx.check(near.hp == near.max_hp and far.hp == far.max_hp, "skill 不触发偏折 68px 裂盾震荡模块特效")
		else:
			ctx.check(shielded.shield_hp == 0.0 and near.hp == near.max_hp - 18.0 and far.hp == far.max_hp, src + " 只触发一次 68px 裂盾震荡")
	a.enemies.clear()
	a.launch(pos, Vector2.RIGHT * 220, spec)
	var returning: Dictionary = a.shots[0]
	returning.remaining = 1.0
	a.advance_shots(0.01)
	ctx.check(returning.v.x < 0.0 and returning.boomerang_done and not Circuit.try_boomerang(returning), "满叠仅折返一次")
	var sim: Node2D = preload("res://scenes/lab.tscn").instantiate()
	sim.simulation = true
	sim.targets[0] = pos
	sim.hp = [75.0, 0.0, 0.0]
	sim.target_shields[0] = {"shield_angle":PI, "radius":18.0}
	sim.launch(pos - Vector2(180, 0), Vector2.RIGHT * 240, spec, 10.0)
	for i in 90:
		sim.advance_shots(1.0 / 60.0)
	ctx.check(is_equal_approx(sim.hp[0], 75.0 - 10.0 * 1.26 * 1.40), "靶场绕盾与实战倍率相同")
	sim.free()

static func _test_v56_tutorial_stats_panel(ctx: SceneTree, a: Node2D) -> void:
	for close in ["key", "escape", "click"]:
		a.setup_tutorial()
		a.tutorial._advance_to(a, 2)
		a.tutorial.modified_weapon = true
		a.tutorial.step(a, 0.0)
		var start: Vector2 = a.pilot
		a.skill_energy = 4.0
		a.bot_control = true
		a.bot_fire = true
		a.bot_move = Vector2.RIGHT
		for code in [KEY_E, KEY_R, KEY_Q, KEY_2, KEY_TAB, KEY_SPACE, KEY_ESCAPE]:
			ctx._v53_key(a, code)
		ctx._v53_click(a, a.FIELD.get_center())
		ctx._v53_click(a, a.FIELD.get_center(), MOUSE_BUTTON_RIGHT)
		a._physics_process(0.1)
		a.bot_control = false
		ctx.check(a.tutorial.stage == 3 and not a.tutorial.inspected_stats and not a.settings_open and a.shots.is_empty() and a.skills_used == 0 and a.pilot == start and a.phase == "combat", "第三阶段拦截乱点、冲刺、技能、开火与改装")
		if close == "click":
			ctx._v53_click(a, a.hud_stats_btn().get_center())
		else:
			ctx._v53_key(a, KEY_I)
		ctx._v53_click(a, Vector2(12, 603))
		ctx.check(a.stats_open and a.tutorial.inspected_stats and a.tutorial.stage == 3, "面板打开后误点不能提前推进")
		var snap: Dictionary = a.get_player_stats_snapshot()
		for field in ["skill_name", "skill_range_scale", "skill_dmg_scale", "skill_rate_scale", "skill_sources", "skill_basic_text", "skill_overcharge_text", "skill_traits_label"]:
			ctx.check(snap.has(field) and not str(snap[field]).is_empty(), "主动技快照 " + field)
		if close == "click":
			ctx._v53_click(a, a.stats_close_btn().get_center())
		else:
			ctx._v53_key(a, KEY_I if close == "key" else KEY_ESCAPE)
		ctx.check(a.tutorial.stage == 4 and a.props.is_empty() and a.enemies.is_empty() and not a.stats_open and a.require_fire_release, "关闭面板进入制作台且锁住残留左键 " + close)
		ctx._v57_buy_tutorial(a)
		a.damage_prop(0, 25.0, a.props[0].p)
		a.advance_props(0.45)
		a.advance_shots(0.01)
		a.tutorial.step(a, 0.01)
		ctx.check(a.tutorial.stage == 6 and a.enemies.is_empty(), "TNT 清场完成教学")

static func _test_v61_dual_hp_armor(ctx: SceneTree) -> void:
	var a: Node2D = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	a.bot_control = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	var pilots = [["vanguard", 55.0, 32.0], ["prism", 45.0, 32.0], ["striker", 45.0, 25.0]]
	var bonuses = [[10.0, 5.0], [0.0, 0.0], [0.0, 0.0], [-5.0, 0.0], [-5.0, 0.0]]
	for i in pilots.size():
		var ch: Dictionary = ctx.V57Roster.CHARACTERS[i]
		ctx.check(ch.id == pilots[i][0] and ch.max_hp == pilots[i][1] and ch.max_armor == pilots[i][2], ch.id + " 基础生命与护甲")
		for j in bonuses.size():
			var diff: Dictionary = ctx.V57Roster.DIFFICULTIES[j]
			a.setup_run(i, j + 1, 6101)
			var st: Dictionary = a.get_player_stats_snapshot()
			ctx.check(diff.player_hp_bonus == bonuses[j][0] and diff.player_armor_bonus == bonuses[j][1]
				and st.hp == ch.max_hp + bonuses[j][0] and st.armor == ch.max_armor + bonuses[j][1]
				and st.hp == st.max_hp and st.armor == st.max_armor and st.hp_total_ratio == 1.0, "%s 难度 %d 双轨满值开局" % [ch.id, j + 1])
	ctx.check("开局额外生命 +10 / 护甲 +5" in ctx.V57Roster.DIFFICULTIES[0].pros, "演习难度准确说明双轨加成")
	a.setup_run(0, 2, 6102)
	a.shake_enabled = false
	a.skill_energy = a.SKILL_ENERGY_MAX # 避免第 4.5 秒的满能提示混入回甲音效计数。
	var muted_before: bool = ctx.V510Audio.muted
	ctx.V510Audio.muted = false
	# 留一个远期传送门阻止切场，不让敌弹、击杀和音效干扰逐帧计时。
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a.queue_portal("scout", Vector2(900, 350), 99.0, "")
	a.invuln = 0.0
	a.hurt_player(10.0)
	ctx.check(a.player_hp == 55 and a.player_armor == 22 and a.hurt_flash == 0 and a.armor_regen_wait == 3.5 and not a.armor_regening, "护甲优先吸收并开始等待")
	ctx.check(a.popups[-1].text == "-10 甲" and a.sfx.last_played.has("shield_block"), "青色护甲吸收飘字与轻反馈")
	a._physics_process(1.0)
	a.hurt_player(22.0)
	ctx.check(a.player_armor == 0 and a.player_hp == 55 and a.armor_break_flash == 0 and not a.sfx.last_played.has("armor_break"), "伤害恰等于护甲时全吸收，不触发溢出保护")
	a.stats_open = true
	a._physics_process(1.0)
	a.stats_open = false
	ctx.check(a.armor_regen_wait == 3.5, "属性面板暂停回甲计时")
	var count: int = a.sfx.play_count
	for frame in 209:
		a._physics_process(1.0 / 60.0)
	ctx.check(a.player_armor == 0 and not a.armor_regening and a.armor_regen_wait > 0.0 and not a.sfx.last_played.has("armor_regen"), "3.5 秒前不能回甲")
	a._physics_process(1.0 / 60.0)
	ctx.check(a.armor_regening and a.armor_regen_wait == 0.0 and a.sfx.play_count == count + 1 and a.sfx.last_played.has("armor_regen"), "恰好 3.5 秒进入回甲并播放一次音效")
	a.sfx.last_played.erase("armor_regen")
	for frame in 30:
		a._physics_process(1.0 / 60.0)
	var regen: Dictionary = a.get_player_stats_snapshot()
	ctx.check(is_equal_approx(regen.armor, 5.5) and regen.hp == 55 and regen.armor_regening and regen.armor_regen_wait == 0 and regen.armor_regen_delay == 3.5, "半秒平滑回甲 5.5 点，快照同步")
	ctx.check(a.sfx.play_count == count + 1 and not a.sfx.last_played.has("armor_regen"), "持续回甲不重复触发音效")
	a.hurt_player(1.0)
	ctx.check(not a.armor_regening and a.armor_regen_wait == 3.5 and is_equal_approx(a.player_armor, 4.5), "回甲中再次受伤立刻打断并重置等待")
	a._physics_process(0.75)
	count = a.sfx.play_count
	a.hurt_player(14.5)
	ctx.check(a.player_armor == 0 and is_equal_approx(a.player_hp, 50.0) and a.invuln == 0.65 and a.armor_break_flash == 0.55, "破甲只对 10 点溢出减半并获得 0.65 秒保护")
	ctx.check(a.sfx.play_count == count + 1 and a.sfx.last_played.has("armor_break") and a.popups[-1].text == "护甲破碎!", "破甲音效与碎盾提示各一次")
	await ctx.process_frame
	a._physics_process(0.60)
	a.spawn_enemy_bullet(a.player_core_pos(), Vector2.ZERO, 20.0, Color.RED)
	a.advance_enemy_shots(0.01)
	ctx.check(is_equal_approx(a.player_hp, 50.0) and is_equal_approx(a.armor_regen_wait, 2.90) and a.armor_break_flash == 0, "保护期真实敌弹不扣血、不刷新等待，破甲波纹按时消失")
	a._physics_process(0.06)
	# 难度 2 首波敌弹倍率为 1.045，令实算伤害恰好为 10。
	a.spawn_enemy_bullet(a.player_core_pos(), Vector2.ZERO, 10.0 / 1.045, Color.RED)
	ctx.check(is_equal_approx(a.enemy_shots[-1].dmg, 10.0), "受击测试使用已计入难度的实算伤害")
	a.advance_enemy_shots(0.01)
	ctx.check(is_equal_approx(a.player_hp, 40.0) and a.armor_regen_wait == 3.5 and a.hurt_flash > 0 and a.sfx.last_played.has("hurt"), "无甲受击全额扣血、红闪并重置等待")
	a._physics_process(4.0)
	ctx.check(is_equal_approx(a.player_armor, 5.5) and a.sfx.last_played.has("armor_regen"), "跨过等待终点仅按余下半秒回甲")
	a._physics_process(3.2)
	ctx.check(a.player_armor == 32 and not a.armor_regening and is_equal_approx(a.player_hp, 40.0) and is_equal_approx(a.hp_total_ratio(), 72.0 / 87.0), "回满封顶且不回血，总耐久比例准确")
	a.hurt_player(37.0)
	a.spawn_portals.clear()
	a._physics_process(0.01)
	ctx.check(a.phase == "combat" and not a.exit_gate.is_empty() and a.player_armor == 32 and is_equal_approx(a.player_hp, 37.5) and a.armor_regen_wait == 0.0 and a.armor_break_flash == 0.0, "破甲后清波先刷黑洞并只补甲清等待闪光")
	a.pilot = Vector2(a.exit_gate.p)
	ctx.check(a.enter_exit_gate() and a.phase == "hub", "走近黑洞交互后进入安全屋")
	a.player_armor = 1.0
	a.enter_shop()
	ctx.check(a.player_armor == 32 and is_equal_approx(a.player_hp, 37.5), "进入黑市只补甲")
	a.player_armor = 0.0
	a.start_wave(2)
	ctx.check(a.player_armor == 32 and is_equal_approx(a.player_hp, 37.5), "进入下一波只补甲")
	a.player_armor = 0.0
	a.hurt_player(37.49)
	ctx.check(a.phase == "combat" and a.player_hp > 0.001 and a._display_hp() == 1, "极低生命仍可存活")
	a.hurt_player(0.0095)
	ctx.check(a.phase == "defeat" and a.player_hp == 0 and a._display_hp() == 0, "生命达到容差才战败")
	a.setup_tutorial()
	a.hurt_player(9999.0)
	ctx.check(a.phase == "combat" and a.player_hp == a.player_max_hp * 0.5, "教学致命溢出仍有半血护航")
	ctx.V510Audio.muted = muted_before
	var cards = _test_v61_hp_economy_and_mechanics(ctx, a)
	await ctx._test_v58_stats_buff_ledger_and_buttons(a, cards)
	a.free()

static func _test_v61_hp_economy_and_mechanics(ctx: SceneTree, a: Node2D) -> Dictionary:
	var cards = {"reward":{}, "shop":{}}
	var rng = RandomNumberGenerator.new()
	rng.seed = 5858
	for diff in ctx.V57Roster.DIFFICULTIES:
		a.setup_run(0, diff.level, 5803)
		a.player_hp = 41.0
		a.player_armor = 2.0
		a.enemies.clear()
		a.spawn_portals.clear()
		a.pending_spawns.clear()
		a._physics_process(0.01)
		ctx.check(a.phase == "combat" and not a.exit_gate.is_empty(), "难度 %d 清波生成中央跃迁黑洞" % diff.level)
		a.pilot = Vector2(a.exit_gate.p)
		a.enter_exit_gate()
		ctx.check(diff.wave_heal == 0.0 and "脱战自动回甲" in " ".join(diff.pros) and a.phase == "hub" and a.player_hp == 41.0 and a.player_armor == a.player_max_armor, "难度 %d 清波满甲不回血" % diff.level)
	a.player_armor = 0.0
	a.enter_endless_mode()
	ctx.check(a.player_hp == 41.0 and a.player_armor == a.player_max_armor, "进入无尽满甲不回血")
	a.setup_run(0, 1, 5804)
	a.start_wave(2)
	a.player_hp = 40.0
	a.pilot = Vector2(a.sector_event.p)
	a.advance_sector_event(1.9)
	ctx.check(a.sector_event.kind == "bounty_beacon" and a.pickups.is_empty(), "偶数波信用信标需站圈满 2.0 秒才产金")
	a.advance_sector_event(0.15)
	a.pilot = Vector2(a.sector_event.p)
	a.advance_sector_event(2.05)
	var gold: int = a.credits
	ctx.check(a.pickups.size() == 2 and a.pickups.all(func(it): return it.type == "coin" and it.amount == 10), "信用信标每次占点满 2 秒产一枚 10G")
	a.collect_drops(3.0)
	ctx.check(a.credits == gold + 20 and a.player_hp == 40.0, "信用信标金币实收且不回血")
	var cap_hits = 0
	for w in range(1, 9):
		var valid = true
		var reward_kinds = {}
		var shop_kinds = {}
		for _sample in 100:
			var rewards = ctx.V57Roster.build_rewards(a.board, rng, w, true, 7)
			var stock = ctx.V57Shop.generate_stock(a.board, rng, w, true, 7)
			valid = valid and rewards.size() == 3 and stock.size() == 5
			for card in rewards:
				cards.reward[card.kind] = card
				reward_kinds[card.kind] = true
				valid = valid and card.kind not in ["blood_pact", "shield_cap"]
				if w < 4:
					valid = valid and card.color not in [Color("B38CFF"), Color("FFC262")] and "紫" not in card.rarity and "金" not in card.rarity and "史诗" not in card.rarity
				elif w < 7:
					valid = valid and card.color != Color("FFC262") and "史诗" not in card.rarity
			for i in stock.size():
				var item: Dictionary = stock[i]
				cards.shop[item.kind] = item
				if item.kind == "shield_cap":
					cap_hits += 1
				if item.kind == "blood_pact":
					valid = valid and i == 3
				elif item.kind == "hp_to_dmg":
					valid = valid and i == 3 and w >= 4 and w <= 7
				elif item.kind == "shield_cap":
					valid = valid and i == 3 and w >= 3 and w <= 7
				if w < 3:
					valid = valid and item.color not in [Color("B38CFF"), Color("FFC262")]
				elif w < 6:
					valid = valid and item.color != Color("FFC262")
			shop_kinds[stock[3].kind] = true
		ctx.check(valid, "W%d 奖励与五件货架稀有度、血契来源和货位" % w)
		ctx.check(reward_kinds.has("hp_to_dmg") == (w >= 4) and reward_kinds.has("vamp_relic") == (w >= 4) and reward_kinds.has("power_cell") == (w <= 6), "W%d 紫色遗物及电芯刷新边界" % w)
		ctx.check(shop_kinds.has("blood_pact") and shop_kinds.has("hp_to_dmg") == (w >= 4 and w <= 7) and shop_kinds.has("endless_core") == (w == 8), "W%d 黑市第 4 格强化边界" % w)
	ctx.check(cap_hits > 0 and cap_hits < 75, "固定种子 500 次战役 W3+ 黑市仅第 4 格低概率出现相位护盾电容")
	var r: Dictionary = cards.reward
	var items: Dictionary = cards.shop
	ctx.check(r.hp_to_dmg.rarity == "紫色遗物" and r.hp_to_dmg.color == Color("B38CFF") and items.hp_to_dmg.color == r.hp_to_dmg.color and items.hp_to_dmg.price > 0, "泰坦血怒黑市与战利品品质一致")
	a.setup_run(0, 1, 5805)
	a.player_armor = 29.598
	var low: Dictionary = a.get_player_stats_snapshot()
	ctx.check(not low.steady_state_active and low.move_speed == 265 and low.damage_mult_pct == 115, "低于稳态容差不加成")
	a.player_armor = 29.599
	a.player_hp = 32.498
	ctx.check(not a.is_steady_state(), "护甲达标但生命低于 50% 容差无稳态")
	a.player_hp = 32.499
	ctx.check(a.is_steady_state() and is_equal_approx(a.effective_move_speed(), 278.25) and is_equal_approx(a.effective_damage_mult(), 1.23), "80% 容差内稳态同时强化输出与移速")
	a.player_hp = 65.0
	a.enter_hub(false, false)
	ctx._v58_claim(a, r.hp_to_dmg)
	var st: Dictionary = a.get_player_stats_snapshot()
	ctx.check(a.player_max_hp == 35 and a.player_max_armor == 37 and a.player_hp == 35 and a.player_armor == 37 and is_equal_approx(st.hp_dmg_bonus_pct, 36.0) and st.damage_mult_pct == 159, "泰坦献祭 30 最大生命上限，当前总耐久 72 每10耐久+5%增伤 36%")
	ctx.check("现 +36%" in st.buff_entries[0].summary and is_equal_approx(st.hp_dmg_per_10, 0.05) and st.eff_dps > low.eff_dps, "快照与明细实时显示泰坦增伤")
	a.fire()
	ctx.check(a.shots.size() > 0 and is_equal_approx(a.shots[0].damage, a.plan.damage * a.effective_damage_mult()), "泰坦与稳态共同作用于发射伤害")
	var strong: float = a.weapon_skill_profile().skill_summary.basic.damage
	a.player_armor = 15.0
	ctx.check(is_equal_approx(a.effective_damage_mult(), 1.40) and is_equal_approx(a.weapon_skill_profile().skill_summary.basic.damage / strong, 1.40 / 1.59), "失甲失去稳态，主动技同步按当前总耐久转伤")
	a.player_hp = 25
	ctx.check(is_equal_approx(a.hp_to_dmg_bonus(), 0.20), "只损失生命也会降低泰坦增伤")
	a.enter_shop()
	a.credits = 999
	a.shop_stock = [items.hp_to_dmg.duplicate(true), items.medkit.duplicate(true)]
	ctx.check(not a.buy_shop_item(0) and a.acquired_buffs.hp_to_dmg.count == 1, "生命上限不足 40 时拒绝再买泰坦防止自爆")
	a.player_max_hp = 80.0
	a.refresh_shop_advisor()
	ctx.check(a.shop_advisor.index == 1 and "53%" in a.shop_advisor.reason, "满甲但生命低时按总耐久提示并推荐急救")
	ctx.check(a.buy_shop_item(0) and a.player_max_hp == 50 and a.player_max_armor == 37 and a.acquired_buffs.hp_to_dmg.count == 2, "跨奖励与黑市合并两层泰坦（每次 -30 上限）")
	ctx.check(a.buy_shop_item(1) and a.player_hp == 47 and a.player_max_hp == 50 and a.player_max_armor == 41 and is_equal_approx(a.damage_mult, 1.19), "黑市试剂回复 22 生命、护甲上限 +4、伤害 +4%")
	a.player_hp = 48
	ctx.check(is_equal_approx(a.hp_to_dmg_bonus(), 0.85) and "现 +85%" in a.get_buff_entries()[0].summary, "两层泰坦当前耐久 85 转伤 +85%")
	a.player_hp = 15
	ctx._v58_claim(a, r.armor_kit)
	ctx.check(a.player_max_hp == 60 and a.player_max_armor == 45 and a.player_hp == 37 and is_equal_approx(a.effective_move_speed(), 265.0 * 1.04 * 1.05), "纳米生命修复 +10 生命上限、+4 护甲上限、回血 22 和移动 +4%（且触发稳态 +5%）")
	var watts: int = a.bonus_watts
	ctx._v58_claim(a, r.power_cell)
	ctx.check(a.player_hp == 51 and a.board.bonus_watts == watts + 1, "电芯恢复 14 生命并供电")
	ctx._v58_claim(a, r.gun_and_heal)
	ctx.check(a.player_hp == 60 and r.gun_and_heal.parts.size() == 1, "配件维护回血 12 且不超过上限")
	ctx._v58_claim(a, r.vamp_relic)
	a.start_wave(4)
	a.player_hp = 55.0
	a.player_armor = 12.0
	a.enemies = [a.make_enemy("scout", a.pilot)]
	a.damage_enemy(0, 1000.0, a.pilot)
	ctx.check(a.player_hp == 58 and a.player_armor == 12 and is_equal_approx(a.dash_cd_mult, 0.85) and a.skill_cd_mult == 1.0, "汲取核心击杀回复 3 生命，仅冲刺冷却 ×0.85")
	a.player_hp = 59.0
	a.enemies = [a.make_enemy("scout", a.pilot)]
	a.damage_enemy(0, 1000.0, a.pilot)
	ctx.check(a.player_hp == 60 and a.player_armor == 12, "击杀回血封顶，溢出不转化为护甲")
	a.setup_run(0, 1, 5806)
	a.wave = 3
	a.enter_shop()
	a.shop_stock = [items.blood_pact.duplicate(true)]
	var pact: Dictionary = a.shop_stock[0]
	ctx.check(pact.price == 0 and pact.hp_cost == 15.0 and pact.min_hp_after == 10.0 and ctx.V57Shop.price_label(pact) == "♥ -15 HP", "血契金额与标签")
	a.credits = 0
	a.player_hp = 24.999
	ctx.check(a._display_hp() == 24, "血契门槛下不把生命显示为 25 HP")
	a.refresh_shop_advisor()
	ctx.check(a.shop_advisor.index == -1 and not a.buy_shop_item(0) and not pact.sold and a.player_hp == 24.999 and a.shop_buys == 0 and a.acquired_buffs.is_empty() and "25 HP" in a.shop_speech, "不足 25 HP 即使满甲也不推荐、不扣血、不记账")
	a.player_hp = 25.0
	a.refresh_shop_advisor()
	ctx.check(a.shop_advisor.index == 0 and a.shop_advisor.affordable and a.buy_shop_item(0) and not a.buy_shop_item(0), "25 HP 零金币可成交一次")
	ctx.check(a.player_hp == 10.0 and a.player_armor == 37 and a.credits == 0 and is_equal_approx(a.damage_mult, 1.29) and a.board.bonus_watts == 2 and a.acquired_buffs.blood_pact.deltas.hp_spent == 15, "血契保留 10 生命，护甲不动，实发 14% 伤害和 1W")
	a.credits = 5000
	for i in 5:
		a.shop_stock = [items.shield_cap.duplicate(true)]
		ctx.check(a.buy_shop_item(0) and a.player_max_armor == 37 + 6 * (i + 1) and a.player_hp == 10 and is_equal_approx(a.effective_armor_regen_delay(), maxf(1.6, 3.5 - 0.45 * (i + 1))), "电容叠加且回甲等待保底 1.6s 第 %d 层" % (i + 1))
	a.start_wave(4)
	a.hurt_player(1.0)
	ctx.check(a.armor_regen_wait == 1.6 and a.player_armor == 66, "实际受击采用缩短后的等待")
	return cards

static func _test_v62_wave3(ctx: SceneTree) -> void:
	const TechTree = preload("res://scripts/tech_tree.gd")
	const Profile = preload("res://scripts/profile.gd")
	const ArenaScript = preload("res://scripts/arena.gd")

	# 1) 科技树 12 节点前置、扣晶、模块解锁、技能分支切换、chara 赠晶、save_settings 保护
	var tpath = "user://smoke_v62_tech_%d.json" % OS.get_process_id()
	var tbak = Profile.backup_for(tpath)
	if FileAccess.file_exists(tpath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tpath))
	var rec = Profile.record_run({"won": true, "wave": 7, "diff_level": 2, "avg_dps": 55.0, "kills": 20, "grade": "S", "special_clears": 2}, tpath)
	ctx.check(int(rec.get("shards_earned", 0)) >= 80 and int(Profile.load_profile(tpath).core_shards) == int(rec.shards_earned), "v6.2 战后结算发放核心晶体并持久化")
	ctx.check(not TechTree.can_unlock(Profile.load_profile(tpath), "arm_shop_free").ok, "v6.2 未解锁前置节点拦截")
	var u1 = TechTree.unlock_node("arm_watts_1", tpath)
	ctx.check(u1.ok and TechTree.is_unlocked(u1.profile, "arm_watts_1"), "v6.2 解锁武装 T1 供电 +1W")
	var p_cheat = Profile.activate_cheat_chara(tpath)
	ctx.check(int(p_cheat.core_shards) >= 999, "v6.2 chara 作弊码赠送 999 核心晶体")
	for nid in ["arm_shop_free", "arm_unlock_pack", "arm_watts_2", "def_armor_1", "def_regen_fast", "def_break_nova", "def_hp_1", "pilot_vanguard_mod", "pilot_prism_mod", "pilot_striker_mod", "pilot_skill_cap"]:
		var ur = TechTree.unlock_node(nid, tpath)
		ctx.check(ur.ok, "v6.2 解锁科技节点 " + nid)
	ctx.check(TechTree.set_skill_branch("vanguard", "b", tpath).ok, "v6.2 切换零式技能 B 分支")
	ctx.check(TechTree.set_skill_branch("prism", "b", tpath).ok, "v6.2 切换星织技能 B 分支")
	ctx.check(TechTree.set_skill_branch("striker", "b", tpath).ok, "v6.2 切换绯刃技能 B 分支")
	Profile.save_settings({"show_telemetry": true}, tpath)
	var after_set = Profile.load_profile(tpath)
	ctx.check(after_set.tech_nodes.size() == 12 and after_set.skill_branch.vanguard == "b", "v6.2 save_settings 绝不篡改科技树与晶体")
	var bonuses = TechTree.compute_bonuses(after_set)
	ctx.check(bonuses.bonus_watts == 2 and bonuses.bonus_capacity == 1 and bonuses.bonus_armor == 5.0 and bonuses.bonus_hp == 10.0 and bonuses.free_shop_refresh and bonuses.break_nova and bonuses.start_skill_energy == 1.0, "v6.2 全节点汇总属性精确")

	# 2) 局内接入科技树 + 破甲脉冲清弹 + 黑市首刷免费 + 3 机师 B 分支实战
	var a = Node2D.new()
	a.set_script(ArenaScript)
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.setup_run(0, 1, 6201)
	var base_w: int = int(a.bonus_watts)
	var base_arm: float = float(a.player_max_armor)
	var base_hp: float = float(a.player_max_hp)
	a.apply_tech_bonuses(after_set)
	ctx.check(a.bonus_watts == base_w + 2 and a.player_max_armor == base_arm + 5.0 and a.player_max_hp == base_hp + 10.0 and a.tech_break_nova and a.tech_free_shop_refresh, "v6.2 战役精确应用科技树加成")
	a.start_wave(1)
	ctx.check(a.skill_energy >= 3.0 - 0.01 and a.plan.capacity == a.board.compile_plan().capacity + 1, "v6.2 科技树开局 3/4 技能充能与弹匣 +1")
	# 破甲反击脉冲清 140px 敌弹
	a.player_armor = 10.0
	a.invuln = 0.0
	a.enemy_shots = [{"p": a.pilot + Vector2(60, 0), "v": Vector2.LEFT * 100.0, "dmg": 8.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.hurt_player(20.0)
	ctx.check(a.player_armor == 0.0 and a.enemy_shots.is_empty(), "v6.2 科技树破甲反击脉冲清除近身敌弹")
	# 黑市首刷免费
	a.wave = 3
	a.enter_hub(true, false)
	ctx.check(a.shop_refresh_cost == 0, "v6.2 科技树黑市首刷免费 0G")
	a.credits = 0
	ctx.check(a.refresh_shop_stock() and a.shop_refresh_cost == 8, "v6.2 零金币完成首刷后恢复 8G 阶梯起步")
	# 零式 B 分支：离子力场盾（清弹 + 回甲 + 径向纯技能冲击碎针）
	a.start_wave(2)
	a.shots.clear()
	a.player_armor = 10.0
	a.enemy_shots = [{"p": a.pilot + Vector2(60, 0), "v": Vector2.LEFT * 100.0, "dmg": 8.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and a.enemy_shots.is_empty() and a.player_armor > 10.0 and a.shots.size() >= 6 and bool(a.shots[0].get("pure_skill", false)) and a.shots[0].steps.is_empty(), "v6.2 零式 B 分支离子力场盾清弹回甲并发射纯技能冲击波")
	# 绯刃 B 分支：斩杀返还 1.5 格充能与冲刺刷新
	a.setup_run(2, 1, 6202)
	a.apply_tech_bonuses(after_set)
	a.start_wave(2)
	a.enemies = [a.make_enemy("scout", a.pilot + Vector2(80, 0))]
	a.enemies[0].hp = 5.0
	a.aim = Vector2.RIGHT
	a.dash_cd = 1.2
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill() and a.skill_energy >= 1.15 and a.dash_cd == 0.0, "v6.2 绯刃 B 分支疾风连斩击杀返还充能并刷新冲刺")

	# 3) Bug #5 + #11：敌我双伤炸药桶（敌弹触发/双刃伤玩家/撞墙晕眩/连锁引爆）+ 液氮桶清弹减速 + 诱饵柱牵引
	a.setup_run(0, 1, 6203)
	a.start_wave(2)
	a.obstacles = [Rect2(600, 260, 60, 200)]
	a.enemies = [a.make_enemy("scout", Vector2(560, 360))]
	a.enemies[0].hp = 200.0
	a.pilot = Vector2(460, 360)
	a.invuln = 0.0
	a.player_armor = 65.0
	a.props = [a._make_prop("barrel_tnt", Vector2(510, 360), 1), a._make_prop("barrel_tnt", Vector2(510, 420), 2)]
	# 敌弹命中并引燃 1 号红桶
	a.enemy_shots = [{"p": Vector2(510, 360), "v": Vector2.LEFT * 120.0, "dmg": 30.0, "r": 6.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.advance_enemy_shots(0.01)
	ctx.check(a.enemy_shots.is_empty() and float(a.props[0].fuse_t) > 0.3, "v6.2 敌方弹幕可打爆红黑炸药桶并进入 0.38s 引信预警")
	a.advance_props(0.40)
	ctx.check(a.player_armor < 65.0 and float(a.enemies[0].hp) < 100.0 and float(a.enemies[0].stun_t) > 0.0, "v6.2 炸药桶引爆同时伤敌（含击退撞墙晕眩）与波及未无敌玩家")
	ctx.check(a.props.size() == 1 and float(a.props[0].fuse_t) > 0.0, "v6.2 邻近炸药桶触发连锁引信")
	# 液氮桶清弹 + 重度减速
	a.props = [a._make_prop("barrel_cryo", Vector2(500, 360), 3)]
	a.enemy_shots = [{"p": Vector2(540, 360), "v": Vector2.LEFT * 100.0, "dmg": 10.0, "r": 5.0, "life": 2.0, "delay": 0.0, "trail": [], "turn_rate": 0.0, "accel": 0.0, "homing_t": 0.0, "split_t": 0.0, "split_n": 0, "bounces": 0, "lava": false}]
	a.damage_prop(0, 50.0, Vector2(500, 360))
	ctx.check(a.enemy_shots.is_empty() and float(a.enemies[0].slow_t) >= 3.0 and float(a.enemies[0].vuln_t) >= 3.0, "v6.2 液氮寒霜桶引爆清除敌弹并施加重度减速与易伤")
	# 电磁诱饵柱启动牵引
	a.props = [a._make_prop("decoy_beacon", Vector2(400, 360), 4)]
	a.damage_prop(0, 10.0, Vector2(400, 360))
	ctx.check(float(a.props[0].active_t) >= 4.0, "v6.2 电磁诱饵柱击打激活 4.5s 牵引")

	# 4) Bug #6：全部 4 种趣味特殊关卡验证
	a.start_special_wave(2, "mirror_labyrinth")
	ctx.check(a.special_stage.id == "mirror_labyrinth" and a.mirrors.size() == 6, "v6.2 趣味关「棱镜迷宫」部署 6 面折射镜")
	a.start_special_wave(2, "powder_keg")
	ctx.check(a.special_stage.id == "powder_keg" and a.props.size() == 7, "v6.2 趣味关「爆破工坊」满场铺设 7 只爆炸/液氮桶")
	a.start_special_wave(2, "bounty_blitz")
	var couriers: Array = a.enemies.filter(func(e): return e.kind == "courier")
	ctx.check(a.special_stage.id == "bounty_blitz" and couriers.size() == 2, "v6.2 趣味关「赏金追猎」刷出 2 台黄金运输机")
	a.start_special_wave(2, "laser_grid")
	a.special_timer = 0.05
	a._advance_special_stage(0.1)
	ctx.check(a.special_stage.id == "laser_grid" and a.grid_lasers.size() == 1 and float(a.grid_lasers[0].warn_t) > 1.0, "v6.2 趣味关「过载光栅阵」生成带预警的扫描光栅")
	a.start_special_wave(2, "overclock_arena")
	var orbs: Array = a.props.filter(func(p): return String(p.get("kind", "")) == "energy_orb")
	ctx.check(a.special_stage.id == "overclock_arena" and orbs.size() == 3, "v6.6 第5种趣味关「超导过载场」开局部署 3 枚金色超导球")
	a.ammo = 2
	a.damage_prop(0, 30.0, Vector2(a.props[0].p))
	var full_ammo = int(a.ammo)
	a.cooldown = 0.0
	a.fire()
	ctx.check(a.surge_free_ammo_t >= 3.0 and a.ammo == full_ammo, "v6.6 击破超导球满弹并触发 3.5s 无限弹药超导狂潮")

	# 5) 科技树弹窗打开/解锁/Esc 关闭
	var g: Node2D = load("res://scenes/main.tscn").instantiate()
	g.profile_path = tpath
	ctx.root.add_child(g)
	g.tech_modal.open_modal()
	ctx.check(g.tech_modal.is_open and g.tech_modal.visible, "v6.2 主页研发科技树弹窗正常开启")
	g.tech_modal.close_modal()
	ctx.check(not g.tech_modal.is_open, "v6.2 科技树弹窗正常关闭")
	g.audio_studio.open_studio()
	ctx.check(g.audio_studio.is_open, "v6.2 声画试听台正常开启")
	g.audio_studio.close_studio()
	ctx.check(not g.audio_studio.is_open, "v6.2 声画试听台正常关闭")
	g.queue_free()
	a.queue_free()
	await ctx.process_frame
	for fp in [tpath, tbak]:
		if FileAccess.file_exists(fp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(fp))

static func _test_v63_polish(ctx: SceneTree) -> void:
	const Roster = preload("res://scripts/roster.gd")
	const NlForge = preload("res://scripts/nl_forge.gd")
	const Beam = preload("res://scripts/beam.gd")
	const Pattern = preload("res://scripts/pattern.gd")
	const ArenaScript = preload("res://scripts/arena.gd")

	# 1) 4 枚差异化初始试制芯片 + 20 格自制仓库上限（不含 4 枚初始）
	var starters = Roster.starter_blueprints()
	ctx.check(starters.size() == 4, "v6.3 初始内置试制芯片精确为 4 枚")
	var starter_ops = {}
	for bp in starters:
		ctx.check(Pattern.validate(bp.spec) == "", "v6.3 初始试制通过白名单校验 " + String(bp.name))
		for st in bp.spec.steps:
			starter_ops[String(st.op)] = true
	ctx.check(starter_ops.has("orbit") and starter_ops.has("zone") and starter_ops.has("nova") and starter_ops.has("fusion"), "v6.3 4 枚初始试制覆盖火海/寒冰路径/环爆/紫光四种差异机制")
	ctx.check(NlForge.MAX_SAVED == 20, "v6.3 自制试制仓库上限扩展为 20 枚（不计 4 初始）")

	# 2) 激光紫色生成深度物理修复：顶墙/右墙/45°折射镜反弹后严格沿真实光学反射方向射出（绝不贴墙或贴镜侧滑！）+ 贴墙收束不哑火
	var b_board = Circuit.new(1)
	b_board.clear_layer(false)
	b_board.clear_layer(true)
	b_board.unlimited = true
	ctx.check(b_board.install(1, starters[3].spec) == "", "v6.3 装入紫晶裂变")
	var plan_par: Dictionary = b_board.compile_plan()
	var area = Rect2(26, 66, 1228, 628)
	var b = Beam.new()
	# 2a) 斜射右侧墙面：未修复前 da+db 会沿右墙竖直下滑，修复后应反射回场地左侧 (dir.x < -0.5)
	b.trace(plan_par, Vector2(400, 360), Vector2.from_angle(deg_to_rad(18.0)), 3.0, [], [], area, true)
	var p_right = b.paths.filter(func(p): return p.tone == "purple")
	var right_dir: Vector2 = (p_right[0].points[1] - p_right[0].points[0]).normalized() if not p_right.is_empty() else Vector2.ZERO
	ctx.check(not b.fused_events.is_empty() and bool(b.fused_events[0].super_fused) and right_dir.x < -0.5, "v6.3 右墙斜射反弹合成超强紫光精准反射回场内（不贴墙竖直滑行）")
	# 2b) 斜射顶墙：应斜向下反射回场内 (dir.y > 0.25)
	b.reset()
	b.trace(plan_par, Vector2(300, 260), Vector2.from_angle(deg_to_rad(-24.0)), 3.0, [], [], area, true)
	var p_top = b.paths.filter(func(p): return p.tone == "purple")
	var top_dir: Vector2 = (p_top[0].points[1] - p_top[0].points[0]).normalized() if not p_top.is_empty() else Vector2.ZERO
	ctx.check(not p_top.is_empty() and top_dir.y > 0.25, "v6.3 顶墙斜射反弹合成超强紫光精准向场内下折")
	# 2c) 水平直射 45° 折射镜：应以精确 90° 向下反射 (|dir.x| < 0.2, dir.y > 0.9)
	b.reset()
	var mirror45 = [{"a": Vector2(560, 290), "b": Vector2(660, 390), "n": Vector2(-1, 1).normalized()}]
	b.trace(plan_par, Vector2(240, 340), Vector2.RIGHT, 3.0, [], [], area, true, 1.0 / 60.0, [], mirror45)
	var p_mir = b.paths.filter(func(p): return p.tone == "purple")
	var mir_dir: Vector2 = (p_mir[0].points[1] - p_mir[0].points[0]).normalized() if not p_mir.is_empty() else Vector2.ZERO
	ctx.check(not p_mir.is_empty() and absf(mir_dir.x) < 0.2 and mir_dir.y > 0.9, "v6.3 45°折射镜反弹合成超强紫光以精确 90° 折向场内（绝不沿镜面45°侧滑）")
	# 2d) 贴掩体收束模式：依然稳定合成紫光，绝不出现 44px 红蓝断桩
	b_board.equip(true, 0, "收束")
	var plan_foc: Dictionary = b_board.compile_plan()
	b.reset()
	var tight_ob = [Rect2(240, 300, 20, 44)]
	b.trace(plan_foc, Vector2(236, 360), Vector2.RIGHT, 2.0, [], [], area, true, 1.0 / 60.0, tight_ob)
	ctx.check(not b.fused_events.is_empty() and b.paths.any(func(p): return p.tone == "purple"), "v6.3 贴近掩体边缘开启收束仍稳定合成紫光")
	# 2e) v6.8 扇射 + 紫晶裂变（未装收束）：相邻扇射光束的红光与蓝光在空中重合/交叉时，立刻在重合点融合成紫光！
	var fan_board = Circuit.new(1)
	fan_board.clear_layer(false)
	fan_board.clear_layer(true)
	fan_board.unlimited = true
	fan_board.owned["扇射"] = 1
	fan_board.equip(true, 0, "扇射")
	ctx.check(fan_board.install(1, starters[3].spec) == "", "v6.8 扇射+紫晶裂变装入")
	var plan_fan: Dictionary = fan_board.compile_plan()
	b.reset()
	b.trace(plan_fan, Vector2(180, 360), Vector2.from_angle(deg_to_rad(-14.0)), 2.5, [], [], area, true)
	var fan_purples = b.paths.filter(func(p): return p.tone == "purple")
	ctx.check(not b.fused_events.is_empty() and not fan_purples.is_empty(), "v6.8 扇射下未装收束的红蓝激光在空中交叉重合时即刻融合成紫光")

	# 3) 回合清空不瞬切，场地中央生成可交互「跃迁黑洞」：远处点/F拦截，靠近 F / 左键进入对应场景（安全屋/黑市/凯旋）
	var a = Node2D.new()
	a.set_script(ArenaScript)
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.setup_run(0, 1, 6301)
	a.start_wave(1)
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.02)
	ctx.check(a.phase == "combat" and not a.exit_gate.is_empty() and a.exit_gate.next_kind == "hub", "v6.3 第1波清场不瞬切，中央生成安全屋跃迁黑洞")
	a.pilot = Vector2(120, 360)
	ctx.check(not a.is_near_exit_gate() and not a.try_interact_exit_gate() and a.phase == "combat", "v6.3 远处交互黑洞被严格拦截")
	a.pilot = Vector2(a.exit_gate.p) + Vector2(-40, 0)
	ctx._v53_key(a, KEY_F)
	ctx.check(a.phase == "hub" and a.exit_gate.is_empty(), "v6.3 走近黑洞按 F 顺利进入整备安全屋")
	# 第 3 波清场黑洞通向黑市，支持左键点击进入
	a.start_wave(3)
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.02)
	ctx.check(a.phase == "combat" and a.exit_gate.next_kind == "shop", "v6.3 第3波清场生成黑市跃迁黑洞")
	a.pilot = Vector2(a.exit_gate.p) + Vector2(36, 0)
	ctx._v53_click(a, Vector2(a.exit_gate.p))
	ctx.check(a.phase == "shop" and a.exit_gate.is_empty(), "v6.3 走近左键点击黑洞进入黑市安全屋")
	# 终波清场黑洞通向凯旋结算
	a.start_wave(a.campaign_max_waves())
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.02)
	ctx.check(a.phase == "combat" and a.exit_gate.next_kind == "victory", "v6.3 终波Boss清场生成凯旋黑洞")
	a.pilot = Vector2(a.exit_gate.p)
	ctx.check(a.enter_exit_gate() and a.phase == "victory", "v6.3 进入凯旋黑洞触发通关结算")
	a.queue_free()
	await ctx.process_frame

static func _test_v70_polish_and_economy(ctx: SceneTree) -> void:
	const Roster = preload("res://scripts/roster.gd")
	const NlForge = preload("res://scripts/nl_forge.gd")
	const ArenaScript = preload("res://scripts/arena.gd")

	# 1) 文本净化：Prism 简介去除开发日志式括号说明
	ctx.check(not ("激光已设为角色专属" in String(Roster.CHARACTERS[1].desc)), "v7.0 星织角色简介不含开发注解")

	# 2) TNT 与晶簇取舍：常规波次统一为 TNT 爆裂桶，不再生成冗余晶簇
	var a = Node2D.new()
	a.set_script(ArenaScript)
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.setup_run(0, 1, 7001)
	for w_chk in [1, 2, 3, 4]:
		a.start_wave(w_chk)
		ctx.check(a.props.all(func(pr): return String(pr.kind) != "crystal"), "v7.0 第 %d 波常规战区不再刷出冗余晶簇" % w_chk)

	# 3) 清场后信用信标立即停止并清除，绝不在跃迁黑洞旁继续倒计时或产金
	a.start_wave(2)
	ctx.check(a.sector_event.get("kind", "") == "bounty_beacon", "v7.0 第2波激活信用信标")
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a._physics_process(0.02)
	ctx.check(not a.exit_gate.is_empty() and a.sector_event.is_empty(), "v7.0 清场刷出跃迁黑洞同时清除信用信标")
	a.pickups.clear()
	a.advance_sector_event(20.0)
	ctx.check(a.pickups.is_empty() and a.sector_event.is_empty(), "v7.0 黑洞阶段推进 20 秒零信标产金复活")

	# 4) 环爆芯真实 360° 向外散射验证：击中敌机时 5 枚环爆子弹跳过已命中的原敌机并全部存活向外飞行！
	a.start_wave(1)
	a.obstacles.clear()
	a.mirrors.clear()
	a.props.clear()
	a.shots.clear()
	var tgt_p = Vector2(540, 360)
	a.enemies = [a.make_enemy("bastion", tgt_p)]
	a.enemies[0].hp = 9999.0
	a.enemies[0].max_hp = 9999.0
	a.launch(tgt_p - Vector2(18, 0), Vector2.RIGHT * 240.0, {"nova": {"op":"nova","count":5,"ratio":0.38}})
	a.advance_shots(0.08)
	ctx.check(a.shots.size() == 5, "v7.0 环爆芯击中敌机时瞬间炸出 5 枚环爆弹")
	a.advance_shots(0.18)
	ctx.check(a.shots.size() == 5 and a.shots.all(func(s): return Vector2(s.p).distance_to(tgt_p) > 28.0), "v7.0 环爆 5 枚子弹全部跳过原目标并向外扩散飞行")

	# 5) 试制芯片组件定瓦 + 紫色万能核心替代 1–2 个独有效果 + 消耗模块/万能核心/金币合成（含自动卸下溢出已装芯片）
	var r_std = NlForge.crafting_recipe({"name":"裂爆","watts":6,"steps":[{"op":"split","count":3,"angle":40,"ratio":0.4},{"op":"blast"},{"op":"seek"}]}, 3)
	ctx.check(r_std.modules.get("分裂", 0) == 1 and r_std.modules.get("爆炸", 0) == 1 and r_std.modules.get("索敌", 0) == 1 and r_std.wildcards == 0 and r_std.component_watts == 9, "v7.0 纯普通模块配方准确累加功耗 4+3+2=9W 且 0 万能核心")
	var eval_std = NlForge.evaluate_balance({"name":"裂爆","watts":6,"steps":[{"op":"split","count":3,"angle":40,"ratio":0.4},{"op":"blast"},{"op":"seek"}]}, 3)
	ctx.check(eval_std.watts >= 9, "v7.0 引用模块总功耗切实计入最终 AI 定瓦")
	var r_u1 = NlForge.crafting_recipe({"name":"冰环","watts":6,"steps":[{"op":"orbit","count":4,"radius":50,"rpm":90,"seconds":1.0,"ratio":0.3}]}, 3)
	var r_u2 = NlForge.crafting_recipe({"name":"毒环","watts":6,"steps":[{"op":"orbit","count":4,"radius":50,"rpm":90,"seconds":1.0,"ratio":0.3},{"op":"status","kind":"poison","seconds":2.0,"strength":0.25}]}, 3)
	var r_u3 = NlForge.crafting_recipe({"name":"三绝","watts":6,"steps":[{"op":"orbit","count":4,"radius":50,"rpm":90,"seconds":1.0,"ratio":0.3},{"op":"status","kind":"poison","seconds":2.0,"strength":0.25},{"op":"nova","count":4,"ratio":0.3}]}, 3)
	ctx.check(r_u1.wildcards == 1 and r_u2.wildcards == 1 and r_u3.wildcards == 2, "v7.0 每枚紫色万能核心替代 1–2 个独有效果（1→1枚，2→1枚，3→2枚）")

	# 6) 真实黑市合成扣除已装入电路板的模块（自动卸除溢出槽位）+ 扣除万能核心 + 永久常驻
	a.wave = 3
	a.enter_hub(true, false)
	a.credits = 500
	a.wildcard_cores = 1
	a.board.owned["穿甲"] = 1
	a.board.grid[1] = "穿甲"
	var frost_spec: Dictionary = Roster.STARTER_BLUEPRINTS[1].spec.duplicate(true) # 霜痕：zone(1万能) + pierce(穿甲×1)
	var frost_bal = NlForge.evaluate_balance(frost_spec, 3)
	frost_spec.watts = frost_bal.watts
	a.wildcard_cores = 0
	ctx.check(not a.blueprint_craft_status(frost_spec).ok and not a.purchase_custom_blueprint(frost_spec, frost_bal.price), "v7.0 缺少紫色万能核心时拒绝合成")
	a.wildcard_cores = 1
	ctx.check(a.blueprint_craft_status(frost_spec).ok and a.purchase_custom_blueprint(frost_spec, frost_bal.price), "v7.0 备齐穿甲+万能核心+金币成功合成霜痕")
	ctx.check(a.wildcard_cores == 0 and int(a.board.owned.get("穿甲", 0)) == 0 and not a.board.grid.has("穿甲") and a.blueprints.size() == 1, "v7.0 合成精准扣除万能核心与已装穿甲模块并自动同步电路板")
	_test_pure_energy(ctx, a)
	a.queue_free()
	await ctx.process_frame

static func _test_pure_energy(ctx: SceneTree, a: Node2D) -> void:
	const ShopRoom = preload("res://scripts/shop_room.gd")
	const Advisor = preload("res://scripts/advisor.gd")
	const Display = preload("res://scripts/instruments.gd")
	var gold := ShopRoom.pure_energy_item(3)
	ctx.check(gold.name == "纯电能" and gold.kind == "watts" and gold.watts == 6 and gold.color == Display.GOLD
		and gold.tag == "金色稀品" and gold.rarity == gold.tag and gold.price == 85 and not gold.sold, "纯电能第 3 波默认价格与金色品质")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6406
	var rolls := 0
	var valid := true
	for i in 120:
		var slot: Dictionary = ShopRoom.generate_stock(a.board, rng, 3)[3]
		if slot.name == "纯电能":
			rolls += 1
			valid = valid and slot.pos == ShopRoom.ITEM_SPOTS[3] and slot.price >= 76 and slot.price <= 94
		valid = valid and ShopRoom.generate_stock(a.board, rng, 2)[3].name != "纯电能"
		valid = valid and ShopRoom.generate_stock(a.board, rng, 8)[3].kind in ["blood_pact", "endless_core"]
	ctx.check(rolls > 0 and rolls < 120 and valid, "纯电能按波次进入第四货位，保留无尽与血契优先级")
	var battery := {"kind":"watts","watts":2,"price":36}
	var advice := Advisor.recommend_shop(a.board, [battery, gold], 200, 1.0, 3)
	ctx.check(advice.index == 1 and advice.affordable and "纯电能" in advice.reason and "+6W" in advice.reason, "ECHO 优先推荐金色扩容")
	ctx.check("+2W" in Advisor.recommend_shop(a.board, [battery], 200, 1.0, 3).reason, "普通电池仍显示自身扩容量")
	a.shop_stock[3] = gold
	var before: int = a.bonus_watts
	var limit: int = a.board.limit()
	var credits: int = a.credits
	ctx.check(a.buy_shop_item(3) and a.bonus_watts == before + 6 and a.board.limit() == limit + 6
		and gold.sold and a.credits == credits - gold.price and not a.buy_shop_item(3), "战役实购纯电能同步提升 6W 并防重复扣款")

static func _v81_board(ctx: SceneTree, parts: Array, laser := false) -> Circuit:
	var board = Circuit.new(int(laser))
	board.unlimited = true
	board.clear_layer(false)
	var slots = [1, 2, 3, 7, 6, 5, 4, 8, 9, 10, 11]
	for i in parts.size():
		var part = parts[i]
		if part is Dictionary:
			ctx.check(board.install(slots[i], part) == "", "v8.1 装入默认蓝图 " + part.name)
		else:
			board.owned[part] = 3
			ctx.check(board.equip(false, slots[i], part), "v8.1 串联 " + part)
	return board

static func _v81_dual_beams(ctx: SceneTree) -> void:
	var beam = preload("res://scripts/beam.gd").new()
	var area = Rect2(0, 0, 1600, 1000)
	var origin = Vector2(230, 500)
	for config in [[1, false, false, 24], [2, false, false, 24], [2, true, false, 24],
			[2, true, false, 14], [2, false, true, 24], [2, true, true, 24]]:
		var board = _v81_board(ctx, [ctx.V57Roster.STARTER_BLUEPRINTS[3].spec, "分裂"], true)
		if config[0] == 2:
			board.equip(false, 3, "分裂")
			board.upgrade(false, 2)
		if config[1]:
			board.equip(true, 0, "扇射")
		if config[2]:
			board.equip(true, 1, "收束")
		var p = board.compile_plan()
		beam.max_paths = config[3]
		beam.trace(p, origin, Vector2.RIGHT, 3.0, [], [], area, true)
		# 融合会裁掉部分支路。按追迹原始记录的根对与分支 ID 去重，不能以光段数代替。
		for pair in range(1, p.rays.size() + 1):
			var red = {}
			var blue = {}
			for path in beam.raw_paths:
				if path.pair == pair and path.tone == "red":
					red[path.branch_id] = true
				if path.pair == pair and path.tone == "blue":
					blue[path.branch_id] = true
			var expected = 1 if config[2] else (3 if config[0] == 1 else 9)
			var half = beam.max_paths >> 1
			expected = mini(expected, int(half / p.rays.size()) + int(pair <= half % p.rays.size()))
			ctx.check(red.size() == expected and blue.size() == expected, "v8.1 红蓝分支对称 %s 根%d 红%d 蓝%d" % [config, pair, red.size(), blue.size()])
		ctx.check(beam.branches <= beam.max_paths and beam.segments_used <= beam.MAX_SEGMENTS and beam.branch_cap == beam.max_paths and beam.seg_cap == beam.MAX_SEGMENTS, "v8.1 紫光恢复完整预算且总量受限")
		if config[2]:
			ctx.check(beam.paths.any(func(path): return path.tone == "purple" and path.split), "v8.1 收束在融合后分裂")
		var cold = preload("res://scripts/beam.gd").new()
		cold.max_paths = beam.max_paths
		for dir in [Vector2.RIGHT, Vector2.from_angle(0.15)]:
			cold.reset()
			for solver in [beam, cold]:
				solver.trace(p, origin, dir, 3.0, [origin + Vector2(10, 20)], [75.0], area, true)
			ctx.check(not beam.contacts.is_empty() and beam.contacts == cold.contacts and beam.paths == cold.paths and beam.fused_events == cold.fused_events, "v8.1 换靶和转向后交点复用与冷启动一致")
	# 专项验证：红蓝中央续束在远处融合时，按时间因果截断，绝不误杀早已分叉出去的同色兄弟光束！
	var diag_b = _v81_board(ctx, ["分裂", "分裂", ctx.V57Roster.STARTER_BLUEPRINTS[3].spec], true)
	var diag_bm = preload("res://scripts/beam.gd").new()
	diag_bm.trace(diag_b.compile_plan(), Vector2(180, 260), Vector2(0.86, 0.50).normalized(), 0.85, [], [], Rect2(48, 126, 726, 470))
	var vis_r = 0
	var vis_bl = 0
	for vp in diag_bm.paths:
		if vp.tone == "red": vis_r += 1
		elif vp.tone == "blue": vis_bl += 1
	ctx.check(vis_r >= 10 and vis_bl >= 10 and abs(vis_r - vis_bl) <= 2, "v8.1 融合时间因果截断保留全部前置同色分支（可见红%d 蓝%d）" % [vis_r, vis_bl])

static func _v81_resonances(ctx: SceneTree, a: Node2D, t: Node2D) -> void:
	var ice = _v81_board(ctx, ["寒霜", "灼烧"])
	var guide = ice.resonance_progress()
	ctx.check(guide.filter(func(r): return r.tier == 1).size() == 8 and guide.filter(func(r): return r.tier == 2).size() == 4, "v8.1 图鉴 8 基础 + 4 高阶")
	ctx.check(guide[3].active and guide[3].id == "thermal_shock" and guide[8].almost and "焦土余烬" in guide[8].need and not guide[10].almost, "v8.1 高阶缺件只列缺失的基础羁绊")
	ctx.check(_v81_board(ctx, ["减速", "链雷"]).compile_plan().resonances.is_empty(), "v8.1 减速不能代替寒霜")
	var cat = _v81_board(ctx, ["寒霜", "灼烧", "爆炸"])
	var ids: Array = cat.compile_plan().resonances.map(func(r): return r.id)
	ctx.check(ids == ["thermal_shock", "scorch_earth", "elemental_cataclysm"] and cat.resonance_progress()[8].active, "v8.1 两个指定基础羁绊解锁极寒焚天")
	var thunder = _v81_board(ctx, ["寒霜", "灼烧", "链雷"])
	var vortex = _v81_board(ctx, ["引力", "反弹", "分裂", "索敌"])
	var charge = _v81_board(ctx, ["汲取", "穿甲", "加速"])
	var barrage = _v81_board(ctx, ["汲取", "命散"])
	barrage.equip(true, 6, "速射")
	ctx.check(charge.resonance_progress()[11].active and barrage.resonance_progress()[11].active, "v8.1 永动超频的动能和弹幕两种前置均可用")
	for world in [a, t]:
		world.res_guide_open = true
		ctx._v53_key(world, KEY_RIGHT)
		ctx.check(world.res_guide_page == 1, "v8.1 图鉴方向键翻到高阶")
		ctx._v53_key(world, KEY_A)
		ctx.check(world.res_guide_page == 0, "v8.1 图鉴 A 返回基础")
		world.res_guide_open = false
		world.board = vortex
		world.plan = vortex.compile_plan()
		world.ammo = 0
		world._trigger_vortex_rebound(Vector2(408, 320))
		ctx.check(world.resonance_mods().singularity_barrage and is_equal_approx(world.vortex_rebound_cd, 0.38) and world.ammo == 1 and is_equal_approx(world.events.zones[-1].radius, 78.3), "v8.1 奇点星爆漩涡扩大且回弹冷却减半")
		world.events.reset()
		world.board = thunder
		world.plan = thunder.compile_plan()
		ctx.check(world.resonance_mods().thunder_freeze and world.resonance_mods().chain_bonus == 2, "v8.1 绝零雷狱额外增加链跃")
	a.phase = "combat"
	a.props.clear()
	a.obstacles.clear()
	a.enemies = [a.make_enemy("scout", Vector2(500, 350)), a.make_enemy("scout", Vector2(550, 350))]
	a.enemies[1].slow_t = 1.0
	t.set_target_count(2)
	t._target_state(1).slow_t = 1.0
	a.on_hit(0, Vector2.RIGHT, 10.0, false, 0, false, 1)
	t.on_hit(0, Vector2.RIGHT, 10.0, false, 0, false, 0, 0, 1)
	ctx.check(is_equal_approx(a.enemies[1].stun_t, 0.95) and is_equal_approx(t.target_effects[1].stun_t, 0.95), "v8.1 战役与靶场冻晕均延长至 0.95 秒")
	a.enemies[0].hp = 500.0
	a.board = ice
	a.plan = ice.compile_plan()
	a.damage_enemy(0, 50.0, a.enemies[0].p, "proj", 0, 0.0, a.plan)
	ctx.check(is_equal_approx(a.enemies[0].hp, 441.0) and is_equal_approx(a.enemies[0].ailments.vuln.strength, 0.15), "v8.1 实战热震额外 18% 并施加易伤")
	a.damage_enemy(0, 20.0, a.enemies[0].p, "proj", 0, 0.0, a.plan)
	ctx.check(is_equal_approx(a.enemies[0].hp, 418.0), "v8.1 实战热震冷却中只结算易伤")
	a.advance_weapon(0.61)
	a.board = cat
	a.plan = cat.compile_plan()
	a.damage_enemy(0, 10.0, a.enemies[0].p, "proj", 0, 0.0, a.plan)
	ctx.check(a.events.zones.any(func(z): return z.element == "fire" and z.radius == 82.0 and is_equal_approx(z.power, 1.35) and is_equal_approx(z.life, 2.6)), "v8.1 极寒焚天在爆心留下强化火海")
	a.board = charge
	a.plan = charge.compile_plan()
	a.skill_energy = 0.0
	a.player_armor = 0.0
	a.damage_enemy(0, 1.0, a.enemies[0].p, "proj", 1, 0.0, a.plan)
	ctx.check(is_equal_approx(a.skill_energy, 0.45) and is_equal_approx(a.player_armor, 4.0), "v8.1 永动超频穿甲回复受上限限制")
	t.board = cat
	t.plan = cat.compile_plan()
	t.set_target_count(2)
	for j in 2:
		t.strike(j, t.targets[j], Vector2.RIGHT, 50.0, false, 0, t.plan)
		ctx.check(is_equal_approx(t.hp[j], t.MAX_HP - 59.0) and is_equal_approx(t.target_effects[j].ailments.vuln.life, 2.5), "v8.1 靶场每靶独立触发融爆及易伤")
	ctx.check(t.events.zones.size() == 2 and t.events.zones[0].radius == 82.0, "v8.1 靶场强化火海")
	t.board = barrage
	t.plan = barrage.compile_plan()
	t.ammo = 0
	t.start_reload()
	ctx.check(is_equal_approx(t.reload_duration, t.plan.reload * 0.75 * 0.85), "v8.1 连环弹幕与永动超频换弹叠乘")

static func _v81_dummy_and_mirror(ctx: SceneTree, a: Node2D) -> void:
	var center: Vector2 = ctx.V57Shop.DUMMY_POS
	a.setup_run(0, 1, 8102)
	a.wave = 3
	a.enter_hub(false, false)
	a.board = _v81_board(ctx, [ctx.V57Roster.STARTER_BLUEPRINTS[2].spec, "寒霜", "灼烧", "引力", "命散", "链雷"])
	a.plan = a.board.compile_plan()
	var shot: Dictionary = a.plan.duplicate()
	shot.frost_level = 3
	shot.burn_boosted = 1
	shot.gravity_level = 3
	shot.status = {"kind": "poison", "strength": 0.1, "seconds": 1.0}
	a.launch(center - Vector2(2, 0), Vector2.RIGHT * 200.0, shot, 50.0)
	a.advance_shots(0.01)
	ctx.check(a.dummy_effects.ailments.has_all(["chill", "burn", "vuln", "poison"]) and a.dummy_effects.slow_t > 0.0 and is_equal_approx(a.dummy_effects.ailments.burn.strength, 0.25 * 1.4), "v8.1 沙袋附着冰火、易伤与试制异常")
	ctx.check(a.proc_wait.has_all(["dummy_grav", "dummy_shock"]) and a.events.zones.any(func(z): return z.element == "void") and a.events.zones.any(func(z): return z.element == "ice") and a.events.zones.any(func(z): return z.element == "fire" and z.radius == 82.0), "v8.1 沙袋冰区、引力场、极寒焚天")
	ctx.check(a.shop_dummy_total > 59.0 and a.sparks.size() >= 5 and not a.pylon_beams.is_empty() and not a.bursts.is_empty() and a.ripples.any(func(r): return r.radius == 76.0), "v8.1 沙袋融爆、溅射、命中火花与链雷反馈")
	ctx.check(a.shots.size() == 8 and a.shots.all(func(b): return b.source == -999) and a.shots.filter(func(b): return b.nova_child).size() == 5, "v8.1 命散与风铃同时生成三枚碎片和五枚环爆弹")
	a.advance_shots(0.02)
	ctx.check(a.shots.size() == 8 and a.shots.all(func(b): return not a._homing_target(b, 999.0).found and b.p.distance_to(center) > 1.0), "v8.1 沙袋派生弹不回撞、不锁回")
	a.shots.clear()
	a.launch(center, Vector2.RIGHT * 200, {"pierce": 1, "seek": 3}, 6.0)
	a.advance_shots(0.01)
	ctx.check(a.shots.size() == 1 and "dummy" in a.shots[0].seen and not a._homing_target(a.shots[0], 999.0).found, "v8.1 三级穿透索敌不会重锁已命中沙袋")
	a.shots.clear()
	a.launch(center, Vector2.ZERO, {"star": true}, 8.0)
	a.shots[0].merge({"center": center, "phase": 0.0, "omega": 1.0, "radius": 10.0})
	var prev_total: float = a.shop_dummy_total
	a.advance_shots(0.01)
	ctx.check(a.shop_dummy_total > prev_total and "dummy" in a.shots[0].seen, "v8.1 环绕星命中沙袋")
	prev_total = a.shop_dummy_total
	a.advance_shots(0.01)
	ctx.check(is_equal_approx(a.shop_dummy_total, prev_total), "v8.1 同一环绕星不重复命中")
	a.shots.clear()
	a.phase = "shop"
	a.board = _v81_board(ctx, [ctx.V57Roster.STARTER_BLUEPRINTS[2].spec, "寒霜", "灼烧", "命散"], true)
	a.plan = a.board.compile_plan()
	a.dummy_effects.clear()
	a.proc_wait.clear()
	a.pilot = center - Vector2(130, 0)
	a.aim = Vector2.RIGHT
	a.ammo = a.plan.capacity
	a.beam_time = 2.0
	a.sustain_beam(0.016)
	ctx.check(not a.beam.contacts.is_empty() and a.proc_wait.get("dummy", 0.0) == 0.45 and a.dummy_effects.get("ailments", {}).has_all(["burn", "chill"]), "v8.1 黑市激光附着元素并触发满蓄命散")
	ctx.check(a.shots.size() == 8 and a.shots.all(func(b): return b.source == -999 and b.shard) and a.shots.filter(func(b): return b.nova_child).size() == 5, "v8.1 黑市激光风铃五向环爆继承沙袋来源")
	a.sustain_beam(0.016)
	a.advance_shots(0.016)
	ctx.check(a.shots.size() == 8, "v8.1 激光命散和环爆遵守冷却且飞离沙袋")
	a.stop_beam()
	a.phase = "combat"
	a.obstacles.clear()
	a.enemy_shots.clear()
	a.sparks.clear()
	a.ripples.clear()
	var mid = Vector2(480, 360)
	var axis = Vector2(40, 40)
	a.mirrors = [{"a": mid - axis, "b": mid + axis, "n": axis.orthogonal().normalized()}]
	a.spawn_enemy_bullet(mid - Vector2(12, 0), Vector2.RIGHT * 200, 5.0, Color.RED)
	var bullet: Dictionary = a.enemy_shots[0]
	for attempt in 3:
		bullet.p = mid - Vector2(12, 0)
		bullet.v = Vector2.RIGHT * 200
		a.advance_enemy_shots(0.1)
		var expected = Vector2.DOWN if attempt < 2 else Vector2.RIGHT
		ctx.check(bullet.v.is_equal_approx(expected * 200) and bullet.get("mirror_bounces", 0) == mini(attempt + 1, 2), "v8.1 敌弹折射方向、速度及两次上限 %d" % attempt)
	ctx.check(a.ripples.size() == 2 and a.sparks.size() == 6, "v8.1 每次敌弹折射一圈三火花")

static func _v81_warehouses(ctx: SceneTree, a: Node2D, t: Node2D) -> void:
	var path = "user://smoke_v81_%d.json" % Time.get_ticks_usec()
	var defaults = ctx.V57Forge.default_library()
	ctx.check(defaults.size() == 4 and defaults.is_read_only() and defaults.all(func(item): return item.is_default and item.locked and item.spec.is_read_only() and ctx.V57Forge.is_entry_usable(item)), "v8.1 默认库四枚独立只读蓝图")
	for item in defaults:
		ctx.check(ctx.V57Forge.is_default_name(item.name) and ctx.V57Forge.delete_blueprint(item.name, path).is_empty() and not FileAccess.file_exists(path), "v8.1 默认蓝图不可删除且不写玩家文件 " + item.name)
	for k in 20:
		var spec = {"name": "星环" if k == 0 else "自制%d" % k, "watts": 6, "steps": [{"op": "blast"}]}
		ctx.check(ctx.V57Forge.save_blueprint(spec, "", path).ok, "v8.1 保存独立自制芯片 %d" % k)
	var saved = ctx.V57Forge.load_library(path)
	t.refresh_blueprints(saved)
	ctx.check(saved.size() == 20 and t.default_blueprints.size() == 4 and t.player_blueprints.size() == 20 and t.blueprints.size() == 24 and ctx.V57Forge.default_library().size() == 4, "v8.1 玩家 20 枚与默认 4 枚互不占位")
	var modal: CanvasLayer = t.nl_modal
	modal.library_path = path
	modal.open_modal("lab")
	modal.default_tab.pressed.emit()
	var buttons = ctx._v59_buttons(modal.lib_row)
	ctx.check(modal.warehouse_room == "default" and buttons.has_all(["查看详情", "装入试射"]) and not buttons.has("删除") and not buttons.has("载入编辑"), "v8.1 默认试制库无删除和编辑")
	modal._delete_item("星环")
	modal._delete_item("星环")
	ctx.check(ctx.V57Forge.load_library(path).size() == 20, "v8.1 默认页拒绝删除同名玩家作品")
	modal.show_details(modal.default_library[0])
	ctx.check("默认试制" in modal.detail_lbl.text, "v8.1 默认蓝图只读报告")
	modal.handle_escape()
	modal.library_tab.pressed.emit()
	ctx.check(modal.warehouse_room == "player" and modal._sorted_library_view().size() == 20 and ctx._v59_buttons(modal.lib_row).has_all(["删除", "载入编辑", "装入试射"]), "v8.1 玩家仓库独立操作")
	modal._delete_item("星环")
	modal._delete_item("星环")
	ctx.check(ctx.V57Forge.load_library(path).size() == 19 and ctx.V57Forge.default_library()[0].name == "星环", "v8.1 玩家可删除同名作品而不影响默认库")
	modal.show_default_library()
	t.board = _v81_board(ctx, [])
	t.plan = t.board.compile_plan()
	modal._load_item(modal.default_library[2], true)
	ctx.check(not modal.is_open and t.board.design.get("name") == "风铃", "v8.1 靶场默认蓝图装入试射")
	a.setup_run(0, 1, 8103)
	a.wave = 3
	a.enter_hub(true, false)
	a.nl_modal.library_path = path
	for item in defaults:
		a.credits = 1000
		a.wildcard_cores = 6
		a.open_shop_forge()
		a.nl_modal.show_default_library()
		var cs: Dictionary = a.blueprint_craft_status(item.spec)
		ctx.check(cs.ok and a.shop_blueprints.size() == 23 and item.spec in a.shop_blueprints, "v8.1 黑市双库可合成 " + item.name)
		a.nl_modal._load_item(a.nl_modal.default_library[defaults.find(item)], true)
		ctx.check(not a.nl_modal.is_open and a.credits == 1000 - cs.price and a.blueprint_craft_status(item.spec).already_owned and item.spec in a.blueprints, "v8.1 默认合成按配方扣费并禁止重复购买 " + item.name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func _v81_lab(ctx: SceneTree, t: Node2D) -> void:
	t.board = _v81_board(ctx, ["分裂", "索敌"])
	t.plan = t.board.compile_plan()
	t.reset_lab()
	t.fire()
	var boosted: float = t.shots[0].damage
	t.simulation = true
	t.reset_lab()
	t.fire()
	ctx.check(is_equal_approx(boosted, t.shots[0].damage * 1.24) and is_equal_approx(t.shots[0].damage, t.plan.damage), "v8.1 交互靶场吃聚焦裂变，模拟标定保持裸枪倍率")
	t.simulation = false
	t.reset_lab()
	t.set_targets_moving(false)
	for count in [1, 2, 3, 5]:
		t.set_target_count(count)
		t.elapsed += 0.5
		t.patrol_targets()
		ctx.check(t.targets.size() == count and t.target_dps.size() == count and t.target_hits.size() == count and t.hp.size() == count and t.proc_wait.size() == count, "v8.1 换靶所有数组同步 %d" % count)
		ctx.check(t.targets == t.target_bases and t.targets.all(func(p): return t.FIELD.has_point(p)), "v8.1 固定靶位不巡逻 %d" % count)
		t.apply_damage(count - 1, 7.5)
		t._physics_process(0.016)
		ctx.check(is_equal_approx(t.lab_dps, 3.0) and is_equal_approx(t.target_dps[count - 1], 3.0) and (count == 1 or t.target_dps[0] == 0.0), "v8.1 分靶与总 DPS 一致、记录不串靶")
	t.set_target_count(4)
	ctx.check(t.target_count == 5, "v8.1 非法人数不改变现有布局")
	for rect in [t.lab_target_count_rect(), t.lab_inf_hp_rect(), t.lab_move_rect()]:
		var press = InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = t.get_canvas_transform() * rect.get_center()
		t._input(press)
		ctx.check(t.blocked_click, "v8.1 靶机按钮不触发射击")
	ctx.check(t.target_count == 1 and t.targets_infinite_hp and t.targets_moving, "v8.1 三个靶机控制按钮生效")
	t.toggle_targets_moving()
	t.apply_damage(0, 500.0)
	t._physics_process(0.016)
	ctx.check(t.hp[0] == t.MAX_HP and t.reboot[0] == 0.0 and t.destroyed == 0 and is_equal_approx(t.target_dps[0], 200.0) and is_equal_approx(t.lab_dps, 200.0), "v8.1 无限血不重启仍记录全部伤害")
	t._target_state(0).offset = Vector2(5, 0)
	t.patrol_targets()
	ctx.check(t.targets[0] == Vector2(581, 361), "v8.1 静止靶仍受引力偏移")
	t.elapsed += 2.51
	t._physics_process(0.016)
	ctx.check(t.lab_dps == 0.0 and t.target_dps[0] == 0.0, "v8.1 总计与分靶伤害同步过期")
	t.toggle_targets_infinite_hp()
	t.apply_damage(0, 100.0)
	ctx.check(t.hp[0] == 0.0 and t.reboot[0] > 0.0, "v8.1 关闭无限血恢复正常击破")
	t.board = _v81_board(ctx, ["引力", "反弹", "分裂", "索敌"], true)
	t.plan = t.board.compile_plan()
	t.reset_lab()
	t.pilot = Vector2(t.FIELD.end.x - 16, 361)
	t.aim = Vector2.RIGHT
	t.ammo = 2
	t.sustain_beam(0.1)
	ctx.check(t.ammo == 3 and t.events.zones.any(func(z): return z.element == "void" and is_equal_approx(z.radius, 78.3)), "v8.1 激光反射触发奇点星爆")
	t.vortex_rebound_cd = 0.0
	t.sustain_beam(0.01)
	ctx.check(t.ammo == 3, "v8.1 同一个激光反射点不会逐帧重复回弹")
	t.board = _v81_board(ctx, ["加速", "爆炸"], true)
	t.plan = t.board.compile_plan()
	t.plan.resonances.append({"charge_mult": 0.75})
	for raw in [false, true]:
		t.simulation = raw
		t.reset_lab()
		t.pilot = Vector2(476, 361)
		t.aim = Vector2.RIGHT
		t.proc_wait[0] = 0.45 # 单独核对持续伤害，不叠加满蓄溅射。
		t.beam_time = t.plan.charge * 0.75 - 0.01
		t.sustain_beam(0.01)
		var expected: float = Circuit.beam_dps(t.plan, t.beam_ratio) * t.beam_power * 0.01 * (1.0 if raw else 1.22)
		ctx.check(is_equal_approx(t.beam_ratio, 0.75 if raw else 1.0) and not t.beam.contacts.is_empty() and is_equal_approx(t.hp[0], t.MAX_HP - expected), "v8.1 靶场激光伤害与蓄能区分模拟和实射")
	t.simulation = false

static func _test_v83_balance_dot_terrains(ctx: SceneTree) -> void:
	var a = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	for level in range(1, 6):
		a.setup_run(0, level, 8300 + level)
		if level == 5:
			ctx.check(a.diff_wave_ramp(1) == 0.82 and a.credits == 44, "v8.3 深渊起步 82% 和额外 10G")
		elif level == 4:
			ctx.check(a.diff_wave_ramp(1) == 0.65 and a.credits == 28, "v8.3 裂变起步 65%")
		for w in range(1, 4):
			for stage in [""] + a.SPECIAL_STAGES.keys():
				a.start_special_wave(w, stage)
				var all: Array = a.spawn_portals + a.pending_spawns + a.enemies
				ctx.check(all.all(func(e): return e.kind != "warden" and e.elite != "shielded"),
					"v8.3 全入口护盾门槛 %d/W%d/%s" % [level, w, stage])
				if level == 5 and w < 3:
					ctx.check(all.size() >= 7 + w and not a.pending_spawns.is_empty(), "v8.3 深渊增援分批 W%d/%s" % [w, stage])
	a.setup_run(0, 5, 8309)
	a.wave_timer = 12.0
	a.advance_spawns(1.1)
	ctx.check(a.enemies.size() == 3 and a.pending_spawns.size() == 5 and a.pending_spawns[-1].elite == "swift",
		"v8.3 深渊首波保留末批急速侦察蜂，同场至多 3 名")
	a.enemies.clear()
	a.advance_spawns(1.1)
	ctx.check(a.enemies.size() == 3 and a.pending_spawns.size() == 2 and a.enemies.all(func(e): return e.elite == ""), "v8.3 深渊中批按序补员")
	a.enemies.clear()
	a.advance_spawns(1.1)
	ctx.check(a.enemies.size() == 2 and a.enemies.any(func(e): return e.elite == "swift" and e.kind == "scout"), "v8.3 空出名额后末批可正常入场")
	a.setup_run(0, 1, 8310)
	var p = Vector2(640, 380)
	var bases = {"scout":65, "sniper":80, "warden":110, "bastion":135, "courier":90, "commander":720, "boss":2175}
	for kind in bases:
		ctx.check(a.make_enemy(kind, p).hp == bases[kind], "v8.3 标准基础血量 " + kind)
	ctx.check(a.make_enemy("scout", p, "swift").hp == roundf(65 * 1.62), "v8.3 精英倍率与整数化")
	a.endless_mode = true
	var last = a.campaign_max_waves()
	for n in 18:
		ctx.check(a.endless_tier(last + n) == n / 6, "v8.3 无尽分阶 +%d" % n)
	a.wave = last + 5
	var hp = float(a.make_enemy("scout", p).hp)
	var speed = a.eff_enemy_speed_mult()
	var rate = a.eff_enemy_fire_mult()
	var dmg = a.eff_enemy_dmg_mult()
	a.start_wave(last + 6)
	var growth = 1.0 - pow(0.95, 6)
	ctx.check(a.endless_tier() == 1 and a.make_enemy("scout", p).hp > hp and a.eff_enemy_speed_mult() > speed
		and a.eff_enemy_fire_mult() > rate and a.eff_enemy_dmg_mult() > dmg, "v8.3 跃迁四维成长")
	ctx.check(is_equal_approx(a.eff_enemy_speed_mult(), lerpf(1.0, 1.80, growth) * 1.04)
		and is_equal_approx(a.eff_enemy_fire_mult(), lerpf(1.0, 2.05, growth) * 1.04)
		and is_equal_approx(a.eff_enemy_dmg_mult(), lerpf(1.0, 2.20, growth) + 0.08)
		and is_equal_approx(a._extra_elite_chance(a.wave, 10, 2) * 0.8, 0.08), "v8.3 跃迁在无尽基础曲线上增加倍率与精英率")
	ctx.check("深渊跃迁 · 第 1 阶" in a.banner_text, "v8.3 里程碑播报")
	var gold = a.credits
	var extra = 15 if not a.special_stage.is_empty() else 0
	a._spawn_exit_gate()
	a._spawn_exit_gate()
	ctx.check(a.credits == gold + extra + 15 and a.milestone_shards == 12, "v8.3 清场奖励独立于奇遇且仅发一次")
	a.start_wave(last + 12)
	gold = a.credits
	extra = 15 if not a.special_stage.is_empty() else 0
	a._spawn_exit_gate()
	ctx.check(a.credits == gold + extra + 30 and a.milestone_shards == 36, "v8.3 二阶晶体与金币累加")
	a.build_debrief(false)
	ctx.check(a.last_shards_earned == a.TechTree.calc_run_shards({"diff_level":1, "wave":a.wave, "special_clears":a.special_clears}) + 36,
		"v8.3 结算含已发里程碑晶体")
	_v83_dot(ctx, a)
	_v83_terrains(ctx, a)
	_v83_pity(ctx, a)
	a.free()

static func _v83_dot(ctx: SceneTree, a: Node2D) -> void:
	var p = Vector2(640, 380)
	var events = Circuit.Events.new()
	var expected = {"dot":28.0, "shock":12.0, "slow":8.0, "pull":4.125}
	var previous = INF
	for effect in expected:
		var tick: Array = Circuit.Events.TICKS[effect]
		var dps = float(tick[1]) / float(tick[0])
		ctx.check(is_equal_approx(dps, expected[effect]) and dps < previous, "v8.3 场域 DPS " + effect)
		previous = dps
	var rings = []
	var op: Dictionary = ctx.V57Roster.starter_blueprints()[0].spec.steps[2]
	var base = 15.0 * float(op.ratio) * int(op.count) * 1.35 / 11.0
	for i in 5:
		Circuit.spawn_burn_zone(rings, 6, p, 15.0 * float(op.ratio), op)
		ctx.check(rings.size() == 1 and rings[0].merge_stacks == mini(i + 1, 4)
			and is_equal_approx(rings[0].damage, base * [1.0, 1.6, 2.2, 2.8, 2.8][i]), "v8.3 星环吸收 %d" % (i + 1))
	var ring_dps = base / Circuit.BURN_INTERVAL
	ctx.check(ring_dps >= 12.0 and ring_dps <= 15.0 and absf(ring_dps - 8.0 * 0.25 * 1.75 / 0.30) < 1.5, "v8.3 标准单环与持续灼烧同档")
	var fire = {"effect":"dot", "element":"fire", "power":1.0, "radius":90.0, "seconds":3.0}
	for i in 4:
		var weight: float = [1.0, 1.5, 1.75, 1.75][i]
		events.spawn_zone(p + Vector2(i * 36 - 54, 0), fire)
		ctx.check(is_equal_approx(events.advance_target({}, p, 0.0, 0.01).damage, 8.4 * weight), "v8.3 火域衰减 %d" % (i + 1))
		for kind in ["burn", "poison"]:
			var afflicted = {}
			for j in i + 1:
				if j > 0:
					events.advance_target(afflicted, Vector2.ZERO, 0.0, 0.30)
				events.inflict(a, afflicted, {"kind":kind, "seconds":3.0, "strength":1.0})
			var hit = events.advance_target(afflicted, Vector2.ZERO, 0.0, 0.01)
			ctx.check(afflicted.ailments[kind].stacks.size() == mini(i + 1, 3)
				and is_equal_approx(hit.damage, weight * (8.0 if kind == "burn" else 6.8)), "v8.3 %s 叠层 %d" % [kind, i + 1])
	events.reset()
	var continuous = {}
	for frame in 30:
		events.apply_elements(a, continuous, p, {"burn_level":1})
		events.advance_target(continuous, p, 0.0, 1.0 / 60.0)
		if frame in [0, 13, 14, 27, 28]:
			ctx.check(continuous.ailments.burn.stacks.size() == 1 + frame / 14, "v8.3 激光叠层节流 %d 帧" % frame)
	var mixed = {}
	events.inflict(a, mixed, {"kind":"burn", "seconds":0.50, "strength":1.0})
	events.advance_target(mixed, p, 0.0, 0.22)
	events.inflict(a, mixed, {"kind":"burn", "seconds":2.0, "strength":0.4})
	var sum_hit = events.advance_target(mixed, p, 0.0, 0.40)
	ctx.check(is_equal_approx(sum_hit.damage, 8.0 * (1.2 + 0.4)) and mixed.ailments.burn.stacks.size() == 1
		and mixed.ailments.burn.strength == 0.4 and is_equal_approx(mixed.ailments.burn.life, 1.6), "v8.3 跨步到期按跳剔除、同步上层状态")
	var target = {}
	for i in 4:
		events.spawn_zone(p + Vector2(0, i * 36 - 54), {"effect":"slow", "element":"ice", "radius":90.0, "seconds":3.0, "power":[0.2, 0.4, 0.1, 0.3][i]})
	var ice = events.advance_target(target, p, 0.0, 0.01)
	ctx.check(is_equal_approx(ice.damage, 2.8 * (0.4 + 0.15 + 0.05)) and is_equal_approx(target.slow_mult, 0.6), "v8.3 取最强三域衰减，减速仅取最强")
	events.reset()
	events.spawn_void(p + Vector2(65, 0), 80.0, 2.0, 0.8, true)
	var strongest = events.advance_target({}, p, 0.0, 0.01)
	events.spawn_void(p - Vector2(65, 0), 80.0, 2.0, 0.5, true)
	var dual = events.advance_target({}, p, 0.0, 0.01)
	ctx.check(dual.shift.is_equal_approx(strongest.shift) and is_equal_approx(dual.damage, 1.65 * 1.05), "v8.3 双黑洞仅最强牵引")
	events.reset()
	target = {}
	events.inflict(a, target, {"kind":"burn", "seconds":3.0, "strength":0.6})
	events.spawn_zone(p, fire)
	events.spawn_zone(p, {"effect":"slow", "element":"ice", "power":0.4, "radius":60.0, "seconds":3.0})
	events.spawn_void(p, 60.0, 3.0, 0.8, true)
	var first = events.advance_target(target, p, 0.0, 0.01)
	ctx.check(is_equal_approx(first.damage, 8.0 * 0.6 + 8.4 + 2.8 * 0.4 + 1.65 * 0.8), "v8.3 异源四路全额相加")
	events.inflict(a, target, {"kind":"poison", "seconds":3.0, "strength":0.5})
	events.spawn_zone(p, {"effect":"shock", "element":"volt", "power":1.0, "radius":60.0, "seconds":3.0})
	var after = events.advance_target(target, p, 0.0, 0.90)
	ctx.check(is_equal_approx(after.damage, (8.0 * 0.6 + 8.4 + 6.8 * 0.5) * 3 + (2.8 * 0.4 + 1.65 * 0.8 + 5.4) * 2), "v8.3 六路独立计时与持续跳伤")

static func _v83_terrains(ctx: SceneTree, a: Node2D) -> void:
	a.setup_run(0, 1, 8320)
	ctx.check(a.terrain_name != "" and not ("地形：" in a.banner_text), "v0.92 极简波次播报剔除冗余地形小字")
	var seen = {}
	var previous = int(a.terrain_id)
	var sequence = []
	var bounds: Rect2 = a.FIELD.grow_individual(-30, -26, -30, -26)
	for sample in 100:
		a.build_obstacles(4)
		var id = int(a.terrain_id)
		sequence.append(id)
		ctx.check(id >= 0 and id < 10 and id != previous, "v8.3 地形无连抽 %d" % sample)
		previous = id
		if seen.has(id):
			continue
		seen[id] = a.terrain_name
		var valid: bool = not a.obstacles.is_empty() and a.terrain_name == a.TERRAIN_NAMES[id]
		for i in a.obstacles.size():
			var ob: Rect2 = a.obstacles[i]
			valid = valid and bounds.encloses(ob) and ob.has_area() and a.FIELD.grow(-68).encloses(ob)
			for pos in [Vector2(210, 360), a.pilot]:
				valid = valid and pos.distance_to(pos.clamp(ob.position, ob.end)) >= 56.0
			for j in i:
				var other: Rect2 = a.obstacles[j]
				var gap = (ob.position - other.end).max(other.position - ob.end).max(Vector2.ZERO)
				# 零间距为同一组拼接墙体，其余间隙至少 68px。
				valid = valid and (gap.is_zero_approx() or gap.length() >= (72.0 if id == 8 else 68.0))
		ctx.check(valid, "v8.3 边界、出生点与安全通道 " + a.terrain_name)
		var path: PackedVector2Array = a._detour_path(Vector2(1160, 380))
		var reachable = not path.is_empty() and path[-1].distance_to(a.pilot) < 6.0
		for waypoint in path:
			for ob in a.obstacles:
				reachable = reachable and waypoint.distance_to(waypoint.clamp(ob.position, ob.end)) >= 29.0
		ctx.check(reachable, "v8.3 精英堡垒能绕掩体到出生区 " + a.terrain_name)
		if id == 2:
			ctx.check(a.mirrors.size() == 4 and a.mirrors.all(func(m): return is_equal_approx(absf(m.n.x), absf(m.n.y))), "v8.3 斜廊额外两面 45° 镜")
	ctx.check(seen.size() == 10, "v8.3 十个地形均可抽到")
	a.setup_run(0, 1, 8320)
	var repeat = []
	for i in sequence.size():
		a.build_obstacles(4)
		repeat.append(a.terrain_id)
	ctx.check(sequence == repeat, "v8.3 种子重放地形序列")
	a.start_special_wave(2, "mirror_labyrinth")
	ctx.check(a.obstacles.size() == 2 and a.mirrors.size() == 6 and a.terrain_name == "", "v8.3 迷宫独立布局")
	a.start_wave(7)
	ctx.check(a.obstacles.size() == 4 and a.mirrors.size() == 2 and a.terrain_name == "", "v8.3 首领独立布局")
	# 一枚敌弹命中液氮桶时，未推进的弹丸可被同步清除；幸存者只前进一次。
	a.obstacles.clear()
	a.mirrors.clear()
	var pos = Vector2(600, 300)
	a.props = [a._make_prop("barrel_cryo", pos, 0)]
	a.spawn_enemy_bullet(pos, Vector2.ZERO, 10.0, Color.RED)
	a.spawn_enemy_bullet(pos, Vector2.ZERO, 999.0, Color.RED)
	a.spawn_enemy_bullet(pos + Vector2(200, 0), Vector2.RIGHT * 100, 10.0, Color.RED)
	a.advance_enemy_shots(0.01)
	ctx.check(a.enemy_shots.size() == 1 and a.enemy_shots[0].p == Vector2(801, 300), "v8.3 液氮清弹不越界或重复推进")

static func _v83_pity(ctx: SceneTree, a: Node2D) -> void:
	a.setup_run(0, 1, 8330)
	for w in [1, 2]:
		a.start_wave(w)
		a._spawn_exit_gate()
		a.enter_exit_gate()
		if w == 1:
			for i in a.reward_choices.size():
				if a.reward_choices[i].kind != "flight_pack":
					a.claim_reward(i)
					break
			ctx.check(a.build_pity_waves == 1, "v8.3 清场与领奖只计一次")
	var packs: Array = a.reward_choices.filter(func(c): return c.get("pity_guaranteed", false))
	ctx.check(a.build_pity_waves == 2 and a.reward_choices.size() == 3 and packs.size() == 1
		and packs[0].kind == "flight_pack" and "✦ 保底共振" in packs[0].subtitle
		and "重弹" in packs[0].parts and a.board.owned["重弹"] == 0, "v8.3 零库存预演加速+重弹，第二波保底共振")
	if not packs.is_empty():
		a.claim_reward(a.reward_choices.find(packs[0]))
		ctx.check(a.build_pity_waves == 0 and a.board.would_trigger_new_resonance(false, 2, "重弹") != "", "v8.3 领取共振包重置保底")
	a.start_wave(3)
	a.build_pity_waves = 1
	a.pickups = [{"type":"part", "kind":"灼烧"}]
	a._spawn_exit_gate()
	a.enter_exit_gate()
	ctx.check(a.build_pity_waves == 0, "v8.3 离场回收核心重置保底")
	a.build_pity_waves = 2
	a.shop_stock[0] = {"kind":"flight_part", "name":"穿甲", "part":"穿甲", "price":1, "sold":false, "pos":a.pilot}
	ctx.check(a.buy_shop_item(0) and a.build_pity_waves == 0, "v8.3 商店获得核心重置保底")
	a.build_pity_waves = 2
	a.board.owned["重弹"] = 3
	ctx.check(a.grant_module_or_gold("重弹").converted and a.build_pity_waves == 2, "v8.3 满配折金不清保底")
	var bare = Circuit.new()
	bare.grid.fill("")
	bare.grid[0] = "枪械"
	for w in [2, 4, 7]:
		var cards = ctx.V57Roster.build_rewards(bare, a.rng, w, false, 7, true)
		var pack: Dictionary = cards[0]
		var tier = int(Circuit.MODULE_TIER[pack.parts[0]])
		ctx.check(cards.size() == 3 and pack.pity_guaranteed and "✦ 保底核心" in pack.subtitle
			and tier <= ctx.V57Roster.max_module_tier_for_wave(w) and (w < 4 or tier >= 2)
			and (w != 4 or cards.any(func(c): return c.kind == "wildcard_core")), "v8.3 无可触发共振时按阶保底并保留万能核心 W%d" % w)
	for part in Circuit.FLIGHT_PARTS:
		bare.owned[part] = Circuit.module_collect_cap(part)
	var full_pack: Dictionary = ctx.V57Roster.build_rewards(bare, a.rng, 7, false, 7, true)[0]
	ctx.check(full_pack.get("pity_guaranteed", false) and "折现" in full_pack.subtitle
		and ctx.V57Roster.reward_cap_notice(bare, [], full_pack).gold > 0, "v8.3 满配核心包明确标注折现")
	a.setup_run(0, 1, 8331)
	ctx.check(a.build_pity_waves == 0 and a.milestone_shards == 0, "v8.3 新局重置保底与里程碑")
	# v0.84 / v0.90 三核心铁三角平衡 + 泰坦上限5扣30上限 + 血契固定左下10% + 冰火W2掉落 + 信标总量随机防赖皮 + 三栏机制手册
	var cb = Circuit.new(0, 0)
	cb.clear_layer(false); cb.clear_layer(true)
	cb.core = 0; var p_std = cb.compile_plan()
	cb.core = 1; var p_hv = cb.compile_plan()
	cb.core = 2; var p_lt = cb.compile_plan()
	ctx.check(cb.WATTS == [18, 24, 14] and p_hv.damage > p_std.damage and p_std.damage > p_lt.damage
		and p_hv.interval > p_std.interval and p_std.interval > p_lt.interval
		and p_hv.reload > p_std.reload and p_std.reload > p_lt.reload
		and (p_hv.damage / p_hv.interval) < (p_std.damage / p_std.interval)
		and (p_lt.damage / p_lt.interval) > (p_std.damage / p_std.interval), "v0.90 枪械三核心铁三角：增压裸爆发低于标准（换+6W上限），轻量高频持续反超")
	var cb_l = Circuit.new(1, 1)
	cb_l.clear_layer(false); cb_l.clear_layer(true)
	cb_l.core = 0; var lp_std = cb_l.compile_plan()
	cb_l.core = 1; var lp_hv = cb_l.compile_plan()
	cb_l.core = 2; var lp_lt = cb_l.compile_plan()
	ctx.check(lp_lt.dps > lp_std.dps and lp_std.dps > lp_hv.dps
		and lp_hv.charge > lp_std.charge and lp_std.charge > lp_lt.charge, "v0.90 激光响应三核心平衡：轻量快蓄高裸DPS，增压慢蓄低裸DPS换+6W大回路")

	# 冰火模块（寒霜/灼烧）第 2 回合起才掉落与进池
	var w1_board = Circuit.new(0, 0)
	for part in Circuit.FLIGHT_PARTS:
		w1_board.owned[part] = 0
	var w1_drop = ctx.V57Roster.module_pool(w1_board, Circuit.FLIGHT_PARTS, 1, ctx.V57Roster.ModuleSource.DROP, 1)
	var w1_rew = ctx.V57Roster.module_pool(w1_board, Circuit.FLIGHT_PARTS, 1, ctx.V57Roster.ModuleSource.REWARD, 1)
	var w1_shop = ctx.V57Roster.module_pool(w1_board, Circuit.FLIGHT_PARTS, 1, ctx.V57Roster.ModuleSource.SHOP, 1)
	var w2_drop = ctx.V57Roster.module_pool(w1_board, Circuit.FLIGHT_PARTS, 1, ctx.V57Roster.ModuleSource.DROP, 2)
	ctx.check(not ("寒霜" in w1_drop) and not ("灼烧" in w1_drop) and not ("寒霜" in w1_rew) and not ("灼烧" in w1_rew)
		and not ("寒霜" in w1_shop) and not ("灼烧" in w1_shop)
		and ("寒霜" in w2_drop) and ("灼烧" in w2_drop), "v8.4 寒霜与灼烧严格从第 2 回合起掉落与进商店/战利品池")

	# 泰坦血怒上限 5 层，每枚扣 30 最大生命上限
	a.setup_run(0, 1, 8401)
	a.player_max_hp = 200.0
	a.player_hp = 200.0
	a.enter_shop()
	a.credits = 9999
	for tk in 5:
		var t_it = ctx.V57Roster.titan_reactor()
		t_it.name = t_it.title; t_it.tag = t_it.rarity; t_it.price = 10; t_it.pos = a.pilot; t_it.sold = false
		a.shop_stock = [t_it]
		ctx.check(a.buy_shop_item(0) and a.titan_stack_count() == tk + 1 and is_equal_approx(a.player_max_hp, 200.0 - 30.0 * float(tk + 1)), "v8.4 泰坦血怒第 %d 层扣 30 最大生命上限" % (tk + 1))
	var t_extra = ctx.V57Roster.titan_reactor()
	t_extra.name = t_extra.title; t_extra.tag = t_extra.rarity; t_extra.price = 10; t_extra.pos = a.pilot; t_extra.sold = false
	a.shop_stock = [t_extra]
	ctx.check(not a.buy_shop_item(0) and a.titan_stack_count() == 5, "v8.4 泰坦血怒达到 5 层上限后拒绝继续购买")
	var rew_capped = ctx.V57Roster.build_rewards(a.board, a.rng, 5, false, 7, false, 5, 200.0)
	ctx.check(not rew_capped.any(func(c): return c.kind == "hp_to_dmg"), "v8.4 满 5 层泰坦血怒后战利品池不再刷新")

	# 黑市血契固定左下角摊位（ITEM_SPOTS[3]）且 10% 低概率刷新，否则正常售卖
	var pact_rng = RandomNumberGenerator.new()
	pact_rng.seed = 8402
	var pact_hits = 0
	var wrong_slot = false
	for sample in 1000:
		var st_s = ctx.V57Shop.build_stock(a.board, pact_rng, 3, false, 7, 0, 100.0)
		for si in st_s.size():
			if String(st_s[si].kind) == "blood_pact":
				if si != 3 or Vector2(st_s[si].pos) != ctx.V57Shop.ITEM_SPOTS[3]:
					wrong_slot = true
				pact_hits += 1
	ctx.check(not wrong_slot and pact_hits >= 65 and pact_hits <= 135, "v8.4 黑市血契固定左下角摊位且实测约 10%% 概率刷新（%d/1000）" % pact_hits)

	# 战斗信标总次数上限 + 站圈占点（2s 累计）
	a.setup_run(0, 1, 8403)
	a.start_wave(2)
	ctx.check(a.sector_event.kind == "bounty_beacon" and int(a.sector_event.triggers_left) == 3
		and is_equal_approx(float(a.sector_event.capture_req), 2.0), "v0.92 常规波信用信标上限 3 次且需 2.0s 占点")
	a.pickups.clear()
	for _step in 3:
		a.pilot = Vector2(a.sector_event.p)
		a.advance_sector_event(2.05)
	ctx.check(a.sector_event.is_empty() and a.pickups.size() == 3, "v8.4 信用信标产满 3 次后自动下线，彻底杜绝无限刷钱")
	a.start_wave(6)
	a.setup_sector_event(6)
	ctx.check(a.sector_event.kind == "bounty_beacon" and int(a.sector_event.triggers_left) == 4, "v8.4 指挥官波次信用信标上限 4 次")

	# v0.92 三栏玩家机制手册（8 大一级分类，含带立绘机师图鉴 + 敌机与 7 大首领图鉴）
	const V84Handbook = preload("res://scripts/handbook.gd")
	ctx.check(V84Handbook.CATEGORIES.size() == 8, "v0.92 三栏机制手册扩展至 8 大分类（含机师与敌机图鉴）")
	var has_internal_jargon = false
	var has_three_cores = false
	for cat in V84Handbook.CATEGORIES:
		for tp in cat.topics:
			var dump = String(tp.title) + String(tp.summary) + String(tp.tip) + str(tp.points)
			if "防卡手" in dump or "45/70/90" in dump or "微虚拟机" in dump:
				has_internal_jargon = true
			if "三种核心模式" in String(tp.title):
				has_three_cores = true
	ctx.check(not has_internal_jargon and has_three_cores, "v8.4 手册剔除 5.5 与内部术语，且详述枪械三种核心模式")
	a.settings_open = false
	a.settings_page = 0
	a.handbook_cat = 0
	a.handbook_topic = 0
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(a.settings_open and a.settings_page == 0, "v8.4 局内按 Esc 打开暂停菜单")
	ctx.check(not a.settings_menu_btn(1).intersects(a.settings_handbook_btn()), "v8.4 偏好设置与机制手册按钮左右并列零重叠")
	ctx._v53_click(a, a.settings_handbook_btn().get_center())
	ctx.check(a.settings_open and a.settings_page == 2, "v8.4 局内点击机制手册进入三栏手册页")
	ctx._v53_click(a, V84Handbook.cat_rect(a.settings_handbook_stage(), 2).get_center())
	ctx.check(a.handbook_cat == 2 and a.handbook_topic == 0, "v8.4 局内手册点击一级目录切换至「武器改装」")
	ctx._v53_click(a, V84Handbook.topic_rect(a.settings_handbook_stage(), 2, 1).get_center())
	ctx.check(a.handbook_topic == 1, "v8.4 局内手册点击二级目录切换具体条目")
	ctx._v53_key(a, KEY_DOWN)
	ctx.check(a.handbook_topic == 2, "v8.4 局内手册下方向键切换下一二级条目")
	ctx._v53_key(a, KEY_RIGHT)
	ctx.check(a.handbook_cat == 3 and a.handbook_topic == 0, "v8.4 局内手册右方向键切换下一一级目录")
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(a.settings_open and a.settings_page == 0, "v8.4 局内机制手册按 Esc 返回暂停菜单")
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(not a.settings_open, "v8.4 暂停菜单按 Esc 关闭")
	var hg: Node2D = preload("res://scenes/main.tscn").instantiate()
	hg.profile_path = "user://v84_handbook_test.json"
	ctx.root.add_child(hg)
	hg.set_process(false)
	hg.settings_open = true
	ctx.check(hg.SETTINGS_TABS.size() == 5 and hg.SETTINGS_NAV_RECT.encloses(hg.settings_tab_rect(4)) and not hg.settings_tab_rect(4).intersects(hg.settings_item_rect("studio")), "v8.4 主设置新增第 5 栏机制手册且与试听台零重叠")
	ctx._v53_click(hg, hg.settings_tab_rect(4).get_center())
	ctx.check(hg.settings_tab == 4, "v8.4 主设置点击切至第 5 栏机制手册")
	ctx._v53_click(hg, V84Handbook.cat_rect(hg.SETTINGS_STAGE_RECT, 3).get_center())
	ctx.check(hg.handbook_cat == 3 and hg.handbook_topic == 0, "v8.4 主设置机制手册点击一级目录切换至「持续伤害」")
	ctx._v53_click(hg, V84Handbook.topic_rect(hg.SETTINGS_STAGE_RECT, 3, 3).get_center())
	ctx.check(hg.handbook_topic == 3, "v8.4 主设置机制手册点击二级目录切换至「试制星环专属叠加」")
	ctx._v53_key(hg, KEY_UP)
	ctx.check(hg.handbook_topic == 2, "v8.4 主设置机制手册上方向键切至上一二级条目")
	ctx._v53_key(hg, KEY_ESCAPE)
	ctx.check(not hg.settings_open, "v8.4 主设置机制手册按 Esc 关闭设置")
	ctx._v53_click(hg, hg.handbook_btn().get_center())
	ctx.check(hg.settings_open and hg.settings_tab == 4, "v8.4.1 主界面顶栏点击「机制介绍」直达三栏机制手册")
	ctx._v53_key(hg, KEY_ESCAPE)
	ctx._v53_click(hg, hg.title_btn(2).get_center())
	ctx.check(hg.settings_open and hg.settings_tab == 0, "v8.4.1 关闭直达手册后点「游戏设置」正常落回设置首栏")
	hg.queue_free()

	# v8.4.1 进场哒哒哒异常音效修复：敌机贴身蹭炸药桶静默磨损 + 敌机出生点避开道具
	a.start_wave(1)
	a.enemies.clear()
	a.spawn_portals.clear()
	a.pending_spawns.clear()
	a.props = [a._make_prop("barrel_tnt", Vector2(760.0, 360.0), 0)]
	var tnt_e: Dictionary = a.make_enemy("scout", Vector2(764.0, 360.0))
	tnt_e.fire_cd = 99.0
	a.enemies = [tnt_e]
	var sfx_before = int(a.sfx.play_count)
	for _fr in 12:
		a.advance_enemies(0.05)
	ctx.check(float(a.props[0].hp) < float(a.props[0].max_hp) and int(a.sfx.play_count) == sfx_before, "v8.4.1 敌机擦碰炸药桶静默磨损不刷屏哒哒音效")
	var far_ok = true
	for _sp in 24:
		var cand: Vector2 = a.free_spawn_pos(640.0, 900.0, 22.0)
		if cand.distance_to(Vector2(a.props[0].p)) < 22.0 + float(a.props[0].radius) + 27.5:
			far_ok = false
			break
	ctx.check(far_ok, "v8.4.1 free_spawn_pos 采样自动避开场上道具，防止进场重合")

static func _test_v81_milestone(ctx: SceneTree) -> void:
	_v81_dual_beams(ctx)
	var a: Node2D = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	var t: Node2D = preload("res://scenes/lab.tscn").instantiate()
	ctx.root.add_child(a)
	ctx.root.add_child(t)
	a.set_physics_process(false)
	t.set_physics_process(false)
	a.setup_run(0, 1, 8101)
	_v81_resonances(ctx, a, t)
	_v81_dummy_and_mirror(ctx, a)
	_v81_lab(ctx, t)
	_v81_warehouses(ctx, a, t)
	# UI 布局与交互验收：左下固定技能栏零重叠 + 双台间单一焦点 + 羁绊图鉴双页点击切换
	const V81Shop = preload("res://scripts/shop_room.gd")
	const V81Panel = preload("res://scripts/panel.gd")
	var skr: Rect2 = a.skill_hud_rect()
	ctx.check(skr.position.x < 100.0 and not skr.intersects(V81Shop.FORGE_STATION_RECT) and not skr.intersects(V81Shop.FOCUS_CARD_RECT), "v8.1 主动技条保持左下角且与制作台及底栏零重叠")
	var mid_near: Dictionary = V81Shop.nearest_interactable(Vector2(284, 396), [], 15, true, [], true)
	ctx.check(String(mid_near.get("kind", "")) in ["workbench", "forge_station"], "v8.1 站立于双台之间仅解算单一最近交互焦点")
	a.res_guide_open = true
	a.res_guide_page = 0
	ctx._v53_click(a, V81Panel.RES_CODEX_TAB_2.get_center())
	ctx.check(a.res_guide_open and a.res_guide_page == 1, "v8.1 点击高阶羁绊页签切换至第 2 页")
	ctx._v53_click(a, V81Panel.RES_CODEX_TAB_1.get_center())
	ctx.check(a.res_guide_open and a.res_guide_page == 0, "v8.1 点击基础羁绊页签切回第 1 页")
	a.res_guide_open = false
	# v8.2 专项回归：技能弹禁特效只吃数值加成 + 引力黑洞智能合并/上限2座/事件视界防抖/Boss抗性 + 敌方伤害提升
	a.setup_run(2, 1, 8201)
	a.board = _v81_board(ctx, ["寒霜", "灼烧", "引力", "爆炸", "链雷", "命散", "反弹"])
	a.plan = a.board.compile_plan()
	a.start_wave(1)
	a.obstacles.clear(); a.props.clear()
	var sk_e1: Dictionary = a.make_enemy("boss", a.pilot + Vector2(90, 0))
	var sk_e2: Dictionary = a.make_enemy("boss", a.pilot + Vector2(150, 75))
	a.enemies = [sk_e1, sk_e2]
	a.bursts.clear(); a.pylon_beams.clear(); a.events.reset()
	a.skill_energy = 2.0
	ctx.check(a.trigger_skill(), "v8.2 满特效配装下释放绯刃主动技")
	for _sk in 8:
		a.advance_shots(0.02)
	ctx.check(sk_e1.hp < sk_e1.max_hp and sk_e1.get("ailments", {}).is_empty() and a.bursts.is_empty() and a.pylon_beams.is_empty() and a.events.zones.is_empty(), "v8.2 技能斩击与技能弹丸不触发冰/火/引力/爆炸/链雷/命散等任何模块特效")
	t.select_character(0)
	t.board = _v81_board(ctx, ["寒霜", "灼烧", "引力", "爆炸", "链雷"])
	t.plan = t.board.compile_plan()
	t.reset_lab()
	t.set_target_count(2)
	t.skill_energy = 2.0
	t.aim = t.pilot.direction_to(t.targets[0])
	t.trigger_skill()
	ctx.check(t.shots.all(func(b): return b.damage_src == "skill" and b.blast == 0 and b.chain_lightning == 0), "v8.2 靶场技能弹丸同样零特效标记")
	# 引力黑洞优化：重叠吞并叠层、同屏最多2座不挤出火海/冰域、事件视界防抖、Boss 0.28x 抗拉
	a.events.reset()
	a.events.spawn_zone(Vector2(200, 200), {"element": "fire", "effect": "dot", "radius": 70.0, "seconds": 3.0, "power": 1.1})
	var ev_e1: Dictionary = a.make_enemy("scout", Vector2(400, 300))
	var ev_e2: Dictionary = a.make_enemy("scout", Vector2(450, 300))
	var ev_boss: Dictionary = a.make_enemy("boss", Vector2(450, 300))
	a.enemies = [ev_e1, ev_e2]
	var gspec = {"gravity_level": 2, "gravity_boosted": 0}
	a.events.apply_elements(a, ev_e1, Vector2(380, 300), gspec, a._gravity_anchor(ev_e1))
	ctx.check(a.events.zones.filter(func(z): return z.element == "void").size() == 1 and a.events.zones[-1].p.x > 405.0, "v8.2 引力黑洞锚定敌群质心而非碰撞边缘")
	a.events.advance(a, 0.40)
	a.events.apply_elements(a, ev_e2, Vector2(440, 300), gspec, a._gravity_anchor(ev_e2))
	var vzs: Array = a.events.zones.filter(func(z): return z.element == "void")
	ctx.check(vzs.size() == 1 and int(vzs[0].stacks) == 2 and float(vzs[0].radius) > 68.0 and float(vzs[0].life) <= 2.6, "v8.2 重叠引力黑洞冷却后自动吞并叠层并扩大半径")
	a.events.void_wait = 0.0
	a.events.spawn_void(Vector2(800, 300), 68.0, 1.5, 1.0, false)
	a.events.void_wait = 0.0
	a.events.spawn_void(Vector2(1000, 500), 68.0, 2.0, 1.0, false)
	ctx.check(a.events.zones.filter(func(z): return z.element == "void").size() == Circuit.MAX_VOID_ZONES and a.events.zones.any(func(z): return z.element == "fire"), "v8.2 同屏引力黑洞严格上限 2 座且绝不挤出火海/冰域")
	var pull_sc: Vector2 = a.events.advance_target(ev_e2, vzs[0].p + Vector2(50, 0), 19.0, 0.1).shift
	var pull_bs: Vector2 = a.events.advance_target(ev_boss, vzs[0].p + Vector2(50, 0), 46.0, 0.1).shift
	var pull_core: Vector2 = a.events.advance_target(ev_e2, vzs[0].p + Vector2(8, 0), 19.0, 0.1).shift
	ctx.check(pull_sc.length() > pull_bs.length() * 3.0 and pull_core.is_zero_approx(), "v8.2 Boss 具备重型抗拉且事件视界 14px 内平滑防抖")
	# 敌方伤害上调校验
	a.start_wave(1)
	a.enemy_shots.clear()
	var sc_u: Dictionary = a.make_enemy("scout", Vector2(600, 360))
	sc_u.fire_cd = 0.0
	a.enemies = [sc_u]
	a.advance_enemies(0.02)
	ctx.check(not a.enemy_shots.is_empty() and is_equal_approx(float(a.enemy_shots[0].dmg), 12.0), "v8.2 侦察蜂基础弹伤适度上调至 12")
	t.queue_free()
	a.queue_free()
	await ctx.process_frame

static func _test_v80_milestone(ctx: SceneTree) -> void:
	const Shop = preload("res://scripts/shop_room.gd")
	const Roster = preload("res://scripts/roster.gd")
	const NlForge = preload("res://scripts/nl_forge.gd")
	const Display = preload("res://scripts/instruments.gd")

	# 1) 黑市对称居中对齐 + 实体试制制作台精灵 + 严禁黑市货架售卖试制蓝图
	ctx.check(is_equal_approx(Shop.MERCHANT_POS.x, 653.0) and is_equal_approx(Shop.FOCUS_CARD_RECT.get_center().x, 653.0), "v8.0 黑市商人与底部焦点卡严格居中对齐 cx=653")
	for spots in [Shop.HUB_LOOT_SPOTS, Shop.SHOP_LOOT_SPOTS]:
		ctx.check(is_equal_approx(spots[1].x, 653.0) and is_equal_approx(spots[1].x - spots[0].x, spots[2].x - spots[1].x), "v8.0 三联掉落舱居中对称对齐")
	ctx.check(is_equal_approx(Shop.ITEM_SPOTS[1].x, 653.0) and is_equal_approx(Shop.ITEM_SPOTS[4].x, 653.0) and is_equal_approx(Shop.ITEM_SPOTS[1].x - Shop.ITEM_SPOTS[0].x, Shop.ITEM_SPOTS[2].x - Shop.ITEM_SPOTS[1].x) and is_equal_approx(Shop.ITEM_SPOTS[4].x - Shop.ITEM_SPOTS[3].x, Shop.REFRESH_POS.x - Shop.ITEM_SPOTS[4].x), "v8.0 黑市 3x2 商品与刷新座严格居中对称")
	ctx.check(Roster.get_forge_station_sprite() != null, "v8.0 试制制作台专属 2D 全息晶簇立绘资源加载正常")

	# 2) 万能核心上限 6 溢出折现 + 1:1 灵活抵扣任意缺失模块 + AI 购买条件校验
	var a: Node2D = preload("res://scripts/arena.gd").new()
	a.skip_profile_save = true
	ctx.root.add_child(a)
	a.set_physics_process(false)
	a.setup_run(0, 1, 8001)
	a.wave = 3
	a.enter_hub(true, false)
	a.credits = 200
	a.wildcard_cores = 5
	var wc1: Dictionary = a.grant_wildcard_or_gold(2, a.pilot, false)
	ctx.check(a.wildcard_cores == NlForge.WILDCARD_CORE_CAP and wc1.added == 1 and wc1.overflow == 1 and wc1.gold == NlForge.WILDCARD_OVERFLOW_GOLD and a.credits == 200 + NlForge.WILDCARD_OVERFLOW_GOLD, "v8.0 万能核心上限 6，超出部分自动折现 +28G")
	# 缺普通模块时，多余万能核心 1:1 抵扣缺件完成合成
	var frost_spec: Dictionary = Roster.STARTER_BLUEPRINTS[1].spec.duplicate(true) # 需穿甲×1 + 1万能核心
	var frost_bal = NlForge.evaluate_balance(frost_spec, 3)
	frost_spec.watts = frost_bal.watts
	a.board.owned["穿甲"] = 0
	a.wildcard_cores = 2
	a.credits = 500
	var cs_sub: Dictionary = a.blueprint_craft_status(frost_spec, 3)
	ctx.check(cs_sub.ok and cs_sub.wildcards_unique == 1 and cs_sub.wildcards_for_mods == 1 and cs_sub.wildcards_total == 2, "v8.0 多余万能核心自动 1:1 抵扣缺失模块「穿甲」")
	ctx.check(a.purchase_custom_blueprint(frost_spec, frost_bal.price) and a.wildcard_cores == 0 and a.blueprints.size() == 1, "v8.0 扣抵万能核心成功合成试制芯片")
	# 黑市拒绝蓝图商品 + AI 购买条件校验拦截超上限配方
	a.shop_stock = [{"id":"bad_bp","kind":"blueprint","name":"非法","price":10,"sold":false,"pos":Shop.ITEM_SPOTS[4],"spec":frost_spec}]
	ctx.check(not a.buy_shop_item(0), "v8.0 黑市货架拒绝任何蓝图商品直购")
	var bad_audit = NlForge.audit_purchase_conditions({"modules":{}, "wildcards":7, "price":50}, 10, 3)
	ctx.check(not bad_audit.ok and "6" in String(bad_audit.reason), "v8.0 AI 购买条件校验拦截超出 6 枚万能核心上限的不可达配方")
	var std_burn = NlForge.crafting_recipe({"name":"灼烧试验","watts":6,"steps":[{"op":"status","kind":"burn","seconds":2.0,"strength":0.3},{"op":"status","kind":"chill","seconds":2.0,"strength":0.3},{"op":"zone","element":"void","effect":"pull","trigger":"end","radius":68,"seconds":1.2,"power":0.8}]}, 3)
	ctx.check(std_burn.modules.get("灼烧", 0) == 1 and std_burn.modules.get("寒霜", 0) == 1 and std_burn.modules.get("引力", 0) == 1 and std_burn.wildcards == 0, "v8.0 灼烧/寒霜/引力词条精准映射至新基础模块且不消耗万能核心")

	# 3) 安全屋试放主动技 + 制作台按可购买程度智能排序
	a.setup_run(1, 1, 8002) # 星织·棱镜
	a.wave = 3
	a.enter_hub(true, false)
	a.skill_energy = 4.0
	a.pilot = Vector2(260, 220)
	a.aim = a.pilot.direction_to(Shop.DUMMY_POS)
	ctx.check(a.trigger_skill() and a.pylons.size() == 1, "v8.0 整备/黑市安全屋可释放星织折光塔主动技")
	var modal: CanvasLayer = a.nl_modal
	modal.saved_library = [
		{"audit_status": "unaudited", "spec": {"name": "未审草稿", "watts": 6, "steps": [{"op": "blast"}]}},
		{"audit_status": "approved", "spec": Roster.STARTER_BLUEPRINTS[2].spec.duplicate(true)},
		{"audit_status": "approved", "spec": {"name": "极简爆弹", "watts": 6, "steps": [{"op": "blast"}]}}
	]
	a.board.owned["爆炸"] = 1
	a.credits = 500
	a.wildcard_cores = 0
	modal.mode = "shop"
	var sorted_lib: Array = modal._sorted_library_view()
	ctx.check(String(sorted_lib[0].spec.name) == "极简爆弹" and String(sorted_lib[-1].spec.name) == "未审草稿", "v8.0 黑市制作台列表按距可购买程度智能排序（可立即购买居首，未审草稿置底）")

	# 4) 2/3 反弹通用增伤 + 星环灼烧吃全倍率加成
	ctx.check(is_equal_approx(Circuit.ricochet_base_damage_mult(1), 1.0) and is_equal_approx(Circuit.ricochet_base_damage_mult(2), 1.10) and is_equal_approx(Circuit.ricochet_base_damage_mult(3), 1.20), "v8.0 反弹 ×2/+10%、×3/+20% 通用增伤")
	a.setup_run(0, 1, 8003)
	a.board.clear_layer(false)
	a.board.clear_layer(true)
	a.board.owned["反弹"] = 3
	a.board.equip(false, 1, "反弹")
	a.board.equip(false, 2, "反弹")
	a.board.install(3, Roster.CUSTOM_BLUEPRINTS[1].spec) # 星环
	a.plan = a.board.compile_plan()
	a.phase = "combat"
	a.damage_mult = 2.0
	a.in_overcharge_zone = false
	a.enemies.clear(); a.props.clear(); a.obstacles.clear(); a.shots.clear()
	a.cooldown = 0.0; a.ammo = a.plan.capacity
	a.fire()
	var base_b_dmg: float = float(a.shots[0].damage)
	a.end_shot(0)
	ctx.check(a.shots.size() == 1 and a.shots[0].get("burn_zone", false), "v8.0 星环实弹末端生成燃烧区")
	var dmg_2x: float = float(a.shots[0].damage)
	ctx.check(dmg_2x > base_b_dmg * 0.30 * 5.0 * 1.35 / 11.0 * 1.05, "v8.0 星环灼烧完整继承 2× 角色倍率与反弹 ×2 通用 1.10× 增伤")
	a.shots.clear()
	a.damage_mult = 1.0
	a.cooldown = 0.0; a.ammo = a.plan.capacity
	a.fire()
	a.end_shot(0)
	var dmg_1x: float = float(a.shots[0].damage)
	ctx.check(is_equal_approx(dmg_2x / dmg_1x, (2.0 + 0.08) / (1.0 + 0.08)), "v8.0 星环灼烧与角色倍率成严格正比")

	# 5) 4 枚新基础效果模块（寒霜/灼烧/汲取/引力）+ 4 组非纯增伤机制羁绊
	var rb = Circuit.new(0, 0)
	rb.unlimited = true
	rb.clear_layer(false); rb.clear_layer(true)
	rb.equip(false, 1, "寒霜"); rb.equip(false, 2, "链雷")
	ctx.check(rb.compile_plan().resonances.any(func(r): return r.id == "cryo_arc"), "v8.0 寒霜+链雷激活「超导冻雷」机制羁绊")
	rb.clear_layer(false); rb.equip(false, 1, "引力"); rb.equip(false, 2, "反弹")
	ctx.check(rb.compile_plan().resonances.any(func(r): return r.id == "vortex_rebound"), "v8.0 引力+反弹激活「折射奇点」机制羁绊")
	rb.clear_layer(false); rb.equip(false, 1, "灼烧"); rb.equip(false, 2, "爆炸")
	ctx.check(rb.compile_plan().resonances.any(func(r): return r.id == "scorch_earth"), "v8.0 灼烧+爆炸激活「焦土余烬」机制羁绊")
	rb.clear_layer(false); rb.equip(false, 1, "汲取"); rb.equip(false, 2, "穿甲")
	ctx.check(rb.compile_plan().resonances.any(func(r): return r.id == "siphon_overcharge"), "v8.0 汲取+穿甲激活「虹吸超频」机制羁绊")
	# 实战验证超导冻雷触发麻痹冻晕
	a.board = Circuit.new(0, 0); a.board.unlimited = true
	a.board.clear_layer(false); a.board.clear_layer(true)
	a.board.equip(false, 1, "寒霜"); a.board.equip(false, 2, "链雷")
	a.plan = a.board.compile_plan()
	a.enemies = [a.make_enemy("bastion", Vector2(460, 360)), a.make_enemy("bastion", Vector2(540, 360))]
	a.enemies[1].slow_t = 2.0
	a.on_hit(0, Vector2.RIGHT, 20.0, false, 0, false, 1)
	ctx.check(float(a.enemies[1].get("stun_t", 0.0)) >= 0.50, "v8.0 超导冻雷链跃命中寒缓敌机触发 0.55s 麻痹冻晕")

	# 6) 简化两级局内暂停菜单（一级 5 键暂停 → 二级分类偏好 → Esc 逐级返回）
	a.settings_open = false
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(a.settings_open and a.settings_page == 0, "v8.0 按 Esc 打开极简一级暂停菜单")
	ctx._v53_click(a, a.settings_menu_btn(1).get_center())
	ctx.check(a.settings_open and a.settings_page == 1, "v8.0 点击偏好设置进入二级分类页")
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(a.settings_open and a.settings_page == 0, "v8.0 二级页按 Esc 返回一级暂停菜单")
	ctx._v53_key(a, KEY_ESCAPE)
	ctx.check(not a.settings_open, "v8.0 一级页按 Esc 关闭暂停菜单")

	# 7) 4 个全新高爽感趣味关卡（蜂群潮汐 / 精英狂潮 / 极速过载 / 巨像盾阵）
	ctx.check(a.SPECIAL_STAGES.size() == 9, "v8.0 趣味关卡扩容至 9 种")
	a.start_special_wave(2, "swarm_tide")
	ctx.check(a.remaining_enemy_count() >= 14, "v8.0 蜂群潮汐生成 2.5× 密集蜂群")
	a.start_special_wave(2, "hyper_rush")
	ctx.check(a.dash_cooldown_max() < 0.90, "v8.0 极速过载冲刺冷却减半")
	a.start_special_wave(2, "titan_phalanx")
	ctx.check(a.props.size() == 5, "v8.0 巨像盾阵额外投放 5 枚战术炸药/液氮桶")
	a.start_special_wave(2, "elite_frenzy")
	var el_n = 0
	for sp in a.spawn_portals:
		if String(sp.get("elite", "")) != "": el_n += 1
	for ps in a.pending_spawns:
		if String(ps.get("elite", "")) != "": el_n += 1
	ctx.check(el_n >= 3, "v8.0 精英狂潮高密度刷新精英小队")

	# 8) 自由靶场升级：3 角色切换 + 主动技释放 + 无 Tab 暂停 + 16 模块 6×3 货架零重叠
	var tlab = load("res://scenes/lab.tscn").instantiate()
	ctx.root.add_child(tlab)
	tlab.set_physics_process(false)
	tlab.select_character(1)
	ctx.check(tlab.char_index == 1 and tlab.plan.laser and tlab.trigger_skill() and tlab.pylons.size() == 1, "v8.0 靶场切换星织·棱镜进入专属激光并释放折光塔")
	tlab.select_character(2)
	ctx.check(tlab.char_index == 2 and not tlab.plan.laser and tlab.trigger_skill() and tlab.slash_trails.size() == 1, "v8.0 靶场切换绯刃·过载并释放绯红闪刃")
	ctx._v53_key(tlab, KEY_TAB)
	ctx.check(not tlab.editing, "v8.0 靶场按 Tab 不暂停")
	var tpanel = tlab.get_node("CircuitPanel")
	ctx.check(tpanel.shelf(15).end.y < tpanel.blueprint_arrow(false).position.y, "v8.0 16 模块 6×3 货架底边与下方实验制品仓库零重叠")
	tlab.queue_free()
	a.queue_free()
	await ctx.process_frame
