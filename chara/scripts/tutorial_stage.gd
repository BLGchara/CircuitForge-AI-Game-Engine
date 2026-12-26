extends RefCounted

# 强制性实战「新兵引导关」（4 个短促上手环节，约 45 秒完成，过关后永久解锁正式战役，也可随时重玩）
# Stage 0: WASD 走位 + 认识胸口白色受击核心 + 按 Space 施展无敌相位冲刺躲避红色敌弹
# Stage 1: 左键射击击破 2 台训练靶机 + R 换弹 + E/右键释放专属主动技
# Stage 2: 走上战场内发光「武器改装台」打开电路板完成一次芯片/流派改装
# Stage 3: 引爆战区「过载晶簇」并清空 2 台侦察机完成实战毕业认证

const Display = preload("res://scripts/instruments.gd")
const Circuit = preload("res://scripts/circuit.gd")

const BENCH_RECT := Rect2(320, 290, 176, 176)

var stage := 0 # 0..3, 4 = done
var moved_dist := 0.0
var did_dash := false
var did_reload := false
var did_skill := false
var killed_targets := 0
var modified_weapon := false
var turret_cd := 0.4
var finish_delay := 0.0
var last_pilot := Vector2.ZERO
var bench_open := false
var skill_bonus_spawned := false

func reset(arena) -> void:
	stage = 0
	moved_dist = 0.0
	did_dash = false
	did_reload = false
	did_skill = false
	killed_targets = 0
	modified_weapon = false
	turret_cd = 0.55
	finish_delay = 0.0
	bench_open = false
	skill_bonus_spawned = false
	arena.obstacles = [Rect2(560, 168, 52, 118), Rect2(560, 466, 52, 118)]
	arena.enemies.clear()
	arena.pending_spawns.clear()
	arena.spawn_portals.clear()
	arena.enemy_shots.clear()
	arena.props.clear()
	arena.sector_event = {}
	arena.pilot = Vector2(220, 380)
	last_pilot = arena.pilot
	arena.announce("【新兵引导 1/4】看准胸口白色核心源！仅核心受击扣血，WASD 走位并按 Space 无敌冲刺", 3.6)

func _advance_to(arena, next_stage: int) -> void:
	stage = next_stage
	arena.enemy_shots.clear()
	arena.enemies.clear()
	arena.props.clear()
	arena.play_sfx("buy", 1.05, 80)
	if stage == 1:
		var d1: Dictionary = arena.make_enemy("scout", Vector2(830, 270))
		d1.hp = 34.0; d1.max_hp = 34.0; d1.speed = 22.0; d1.fire_cd = 2.8
		var d2: Dictionary = arena.make_enemy("scout", Vector2(860, 490))
		d2.hp = 34.0; d2.max_hp = 34.0; d2.speed = 22.0; d2.fire_cd = 3.0
		arena.enemies.append(d1)
		arena.enemies.append(d2)
		arena.announce("【引导 2/4】左键摧毁训练机 + 按 E/右键释放大招！（提示：激光为「星织」专属）", 3.6)
	elif stage == 2:
		# 教学高光试用：临时借给新人「分裂 + 索敌」（仅本教学有效，不写入正式解锁表），2 次点击体验「聚焦裂变」核心魔力！
		# 避免上一阶段尚未吸取的模块混入试装库存。
		arena.pickups = arena.pickups.filter(func(loot: Dictionary) -> bool: return loot.type != "part")
		var board: Circuit = arena.board
		board.clear_layer(false)
		board.clear_layer(true)
		for part in Circuit.all_modules():
			board.owned[part] = 0
		for part in ["加速", "分裂", "索敌", "速射"]:
			board.owned[part] = 1
			if not board.unlocked_set.is_empty():
				board.unlocked_set[part] = true
		board.grid[1] = "加速"
		board.smart_toggle_gun_part("速射")
		arena.tutorial_test_fired = false
		arena.selected = 2
		arena.plan = board.compile_plan()
		arena.announce("【核心亮点 3/4】走上改装台（或按 Tab），点闪金芯片装入「分裂→索敌」感受子弹编程魔力！", 4.0)
	elif stage == 3:
		# 高光毕业清场：3 台侦察机围在金色过载晶簇旁，用刚装好的分裂索敌一枪引爆全清！
		for off in [Vector2(48, -62), Vector2(72, 0), Vector2(48, 62)]:
			var sc: Dictionary = arena.make_enemy("scout", Vector2(775, 380) + off)
			sc.hp = 40.0; sc.max_hp = 40.0; sc.speed = 26.0; sc.fire_cd = 2.3
			arena.enemies.append(sc)
		arena.props = [
			{"id": -9001, "kind": "crystal", "p": Vector2(775, 380), "hp": 16.0, "max_hp": 16.0, "radius": 18.0, "flash": 0.0}
		]
		arena.announce("【高光清场 4/4】对着金色「⚡过载晶簇」开火！看分裂索敌子弹引爆晶簇一波全清！", 3.8)
	elif stage == 4:
		finish_delay = 1.4
		arena.play_sfx("victory", 1.0, 100)
		arena.announce("★ 太棒了！你已掌握「子弹编程」核心玩法，正式战役从基础芯片一路升级！", 3.0)

func step(arena, dt: float) -> void:
	# 教学关温柔护航：护甲绝不低于 50%，零挫败安心上手
	if float(arena.player_hp) < float(arena.player_max_hp) * 0.50:
		arena.player_hp = float(arena.player_max_hp) * 0.50
	moved_dist += arena.pilot.distance_to(last_pilot)
	last_pilot = arena.pilot

	if stage == 0:
		turret_cd -= dt
		if turret_cd <= 0.0:
			turret_cd = 0.95
			var origin := Vector2(1010, 380)
			var c_tgt: Vector2 = arena.player_core_pos()
			var dir: Vector2 = (c_tgt - origin).normalized()
			for ang in [-0.22, 0.0, 0.22]:
				var d: Vector2 = dir.rotated(float(ang))
				arena.spawn_enemy_bullet(origin, d * 175.0, 5.0, Display.RED, 6.5, {"style": "orb", "life": 5.0})
		if int(arena.dashes_used) >= 1:
			did_dash = true
		if moved_dist >= 85.0 and did_dash:
			_advance_to(arena, 1)
	elif stage == 1:
		if int(arena.skills_used) >= 1:
			did_skill = true
		if float(arena.reload_left) > 0.0 or int(arena.ammo) < int(arena.plan.capacity):
			did_reload = true
		if arena.enemies.is_empty() and did_skill:
			_advance_to(arena, 2)
		elif arena.enemies.is_empty() and not did_skill:
			# 消除空场尴尬等待：自动投放 3 台全息靶机供玩家一招大招爽快全清！
			if not skill_bonus_spawned:
				skill_bonus_spawned = true
				for off in [Vector2(0, -48), Vector2(36, 0), Vector2(0, 48)]:
					var bd: Dictionary = arena.make_enemy("scout", Vector2(760, 380) + off)
					bd.hp = 24.0; bd.max_hp = 24.0; bd.speed = 14.0; bd.fire_cd = 3.5
					arena.enemies.append(bd)
				arena.announce("全息靶群已投放！按 E 或右键释放大招「相位过载」一举清场！", 2.8)
			elif float(arena.banner_timer) <= 0.05:
				arena.announce("按 E 或鼠标右键释放大招即可进入下一步~", 2.0)
	elif stage == 2:
		if modified_weapon and not bench_open:
			_advance_to(arena, 3)
	elif stage == 3:
		if arena.enemies.is_empty():
			_advance_to(arena, 4)
	elif stage == 4:
		finish_delay -= dt
		if finish_delay <= 0.0:
			arena.complete_tutorial()

func _draw_guide_arrow(c: CanvasItem, from_p: Vector2, to_p: Vector2, col: Color, elapsed: float) -> void:
	var dist := from_p.distance_to(to_p)
	if dist < 72.0:
		return
	var dir := from_p.direction_to(to_p)
	var a := from_p + dir * 42.0
	var b := to_p - dir * 56.0
	var pulse := 0.55 + 0.35 * sin(elapsed * 6.0)
	c.draw_dashed_line(a, b, Color(col, pulse * 0.75), 2.4, 9.0)
	var tip := b + dir * (6.0 * sin(elapsed * 6.0))
	var side := dir.orthogonal()
	var head := PackedVector2Array([tip + dir * 10.0, tip - dir * 4.0 + side * 7.0, tip - dir * 4.0 - side * 7.0])
	c.draw_colored_polygon(head, Color(col, pulse))

func _draw_pilot_cue(c: CanvasItem, arena, txt: String, col: Color, elapsed: float) -> void:
	var font: Font = arena.font
	var w := clampf(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22.0, 110.0, 240.0)
	var p: Vector2 = arena.pilot + Vector2(-w * 0.5, -58.0 + sin(elapsed * 5.0) * 2.5)
	var r := Rect2(p, Vector2(w, 22.0))
	Display.pill(c, r, Color("07131E", 0.92), Color(col, 0.85))
	c.draw_string(font, Vector2(r.position.x, r.position.y + 15.0), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, col)

func draw_world(c: CanvasItem, arena, elapsed: float) -> void:
	var font: Font = arena.font
	# 元气骑士风地面分区指示牌（有顶部播报横幅时自动避让，零重叠）
	if float(arena.banner_timer) <= 0.0:
		var zone_titles := ["ZONE 01 · 核心受击与相位冲刺", "ZONE 02 · 射击、换弹与满能大招", "ZONE 03 · 芯片改装台（分裂+索敌）", "ZONE 04 · 晶簇引爆毕业实测", "★ 新兵毕业传送门已开启"]
		var zt: String = zone_titles[clampi(stage, 0, zone_titles.size() - 1)]
		var zr := Rect2(440.0, 78.0, 400.0, 26.0)
		Display.pill(c, zr, Color("071522", 0.86), Color(Display.MINT if stage < 4 else Display.GOLD, 0.55))
		c.draw_string(font, Vector2(zr.position.x, zr.position.y + 18.0), zt, HORIZONTAL_ALIGNMENT_CENTER, zr.size.x, 12, Display.MINT if stage < 4 else Display.GOLD)
	if stage == 0:
		var cue0 := "按 Space 施展无敌冲刺！" if moved_dist >= 85.0 else "WASD 移动 + Space 冲刺"
		_draw_pilot_cue(c, arena, cue0, Display.MINT, elapsed)
		# 胸口核心源聚焦光环标注
		var cp: Vector2 = arena.player_core_pos()
		var pr := 15.0 + sin(elapsed * 6.0) * 2.5
		c.draw_arc(cp, pr, 0.0, TAU, 24, Color(Display.CYAN, 0.75), 1.6, true)
		c.draw_string(font, cp + Vector2(20, 4), "← 仅此核心受击", HORIZONTAL_ALIGNMENT_LEFT, 120, 11, Display.CYAN)
		# 训练发球机
		var tp := Vector2(1010, 380)
		Display.glow(c, tp, 24.0, Display.RED)
		c.draw_circle(tp, 20.0, Color("29101A"))
		c.draw_arc(tp, 22.0, elapsed * 2.0, elapsed * 2.0 + TAU * 0.75, 24, Display.RED, 2.4, true)
		c.draw_circle(tp, 7.0, Display.HOT)
		c.draw_string(font, Vector2(tp.x - 54, tp.y - 32), "弹幕训练发射器", HORIZONTAL_ALIGNMENT_CENTER, 108, 12, Display.RED)
	elif stage == 1:
		var cue1 := "按 E / 右键 释放大招！" if not did_skill else "左键击破剩余训练机"
		_draw_pilot_cue(c, arena, cue1, Display.GOLD if not did_skill else Display.CYAN, elapsed)
	elif stage == 2:
		_draw_pilot_cue(c, arena, "走上改装台或按 Tab 拼装芯片", Display.MINT, elapsed)
		_draw_guide_arrow(c, arena.pilot, BENCH_RECT.get_center(), Display.MINT, elapsed)
		var near := BENCH_RECT.grow(18.0).has_point(arena.pilot)
		Display.rounded_box(c, BENCH_RECT, Color("0D202C", 0.90), Display.MINT if near else Color(Display.CYAN, 0.72), 12, 2.2, true)
		Display.brackets(c, BENCH_RECT, Display.MINT, 12.0, 2.0)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 62), "🔧 武器改装台", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 17, Display.MINT)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 92), "按 F / Tab / 点击打开", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 12, Display.TEXT)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 118), "点闪金「分裂/索敌」体验共振", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 11, Display.GOLD)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 138), "装完点「返回引导战区」试射", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 11, Display.CYAN)
	elif stage == 3:
		_draw_pilot_cue(c, arena, "射击金色晶簇引爆清场！" if not arena.props.is_empty() else "清空残余敌机即可毕业！", Display.GOLD, elapsed)
		if not arena.props.is_empty():
			var cp_cry: Vector2 = Vector2(arena.props[0].p)
			_draw_guide_arrow(c, arena.pilot, cp_cry, Display.GOLD, elapsed)
			c.draw_arc(cp_cry, 28.0 + sin(elapsed * 7.0) * 3.0, 0.0, TAU, 24, Color(Display.GOLD, 0.78), 1.8, true)
	elif stage == 4:
		var gp := Vector2(880.0, 380.0)
		c.draw_circle(gp, 60.0, Color(Display.MINT, 0.16))
		c.draw_arc(gp, 58.0, elapsed * 2.5, elapsed * 2.5 + TAU * 0.8, 32, Display.MINT, 3.0, true)
		c.draw_arc(gp, 40.0, -elapsed * 3.6, -elapsed * 3.6 + TAU * 0.7, 24, Display.GOLD, 2.2, true)
		c.draw_circle(gp, 16.0 + sin(elapsed * 6.0) * 3.0, Color("E8FFF8", 0.90))
		c.draw_string(font, Vector2(gp.x - 86.0, gp.y - 72.0), "★ 毕业传送门 · 即将出击", HORIZONTAL_ALIGNMENT_CENTER, 172.0, 13, Display.GOLD)

func draw_hud(c: CanvasItem, arena) -> void:
	var font: Font = arena.font
	var box := Rect2(36, 482, 410, 128)
	Display.rounded_box(c, box, Color("08121E", 0.92), Color(Display.MINT, 0.78), 10, 1.5, true)
	c.draw_string(font, Vector2(box.position.x + 14, box.position.y + 24), "🎓 新兵实战引导  (%d / 4)  ·  温柔护航模式" % mini(4, stage + 1), HORIZONTAL_ALIGNMENT_LEFT, 380, 13, Display.MINT)
	c.draw_line(Vector2(box.position.x + 12, box.position.y + 34), Vector2(box.end.x - 12, box.position.y + 34), Display.GRID, 1.0)
	var lines: Array = []
	if stage == 0:
		lines = [
			[moved_dist >= 85.0, "WASD 移动躲避红弹（仅胸口白色核心源受击）"],
			[did_dash, "按 Space 或 Shift 施展 1 次无敌相位冲刺"]
		]
	elif stage == 1:
		lines = [
			[arena.enemies.is_empty(), "左键射击摧毁 2 台训练敌机（R 换弹）"],
			[did_skill, "按 E 或鼠标右键释放 1 次专属主动技"]
		]
	elif stage == 2:
		lines = [
			[modified_weapon, "按 Tab / 走上改装台，亲手点击槽位装入 1 枚芯片"],
			[modified_weapon and not bench_open, "点「返回引导战区」感受改装后的弹道变化"]
		]
	elif stage == 3:
		lines = [
			[arena.props.is_empty(), "射击金色「⚡过载晶簇」引爆范围高伤冲击波"],
			[arena.enemies.is_empty(), "清空场上敌机完成新兵毕业演练"]
		]
	else:
		lines = [[true, "★ 全部引导已完成！即将进入出击整备界面…"]]
	var y := box.position.y + 58
	for ln in lines:
		var ok: bool = bool(ln[0])
		c.draw_string(font, Vector2(box.position.x + 14, y), ("✓ " if ok else "○ ") + String(ln[1]), HORIZONTAL_ALIGNMENT_LEFT, 382, 12, Display.MINT if ok else Display.TEXT)
		y += 26
	c.draw_string(font, Vector2(box.position.x + 14, box.end.y - 12), "提示：模块随关卡逐步解锁；主界面输入 chara 可直接全解锁", HORIZONTAL_ALIGNMENT_LEFT, 384, 11, Display.DIM)
