extends RefCounted

# 强制性实战「新兵引导关」（6 个短促上手环节，约 45 秒完成，过关后永久解锁正式战役，也可随时重玩）
# Stage 0: WASD 走位 + 认识胸口白色受击核心 + 按 Space 施展无敌相位冲刺躲避红色敌弹
# Stage 1: 左键射击击破 2 台训练靶机 + R 换弹 + E/右键释放专属主动技
# Stage 2: 走上战场内发光「武器改装台」打开电路板完成一次芯片/流派改装
# Stage 3: 打开机师面板并查看主动技加成
# Stage 4: 亲手制作并购买实验制品
# Stage 5: 引爆金色晶簇，清空 3 台侦察机

const Display = preload("res://scripts/instruments.gd")
const Circuit = preload("res://scripts/circuit.gd")
const Roster = preload("res://scripts/roster.gd")

const BENCH_RECT := Rect2(320, 290, 176, 176)

const FORGE_CTA := Rect2(36, 146, 412, 92)
var stage := 0 # 0..5, 6 = done
var forged_blueprint := false
var near_forge := false
var inspected_stats := false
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
	inspected_stats = false
	forged_blueprint = false
	near_forge = false
	moved_dist = 0.0
	did_dash = false
	did_reload = false
	did_skill = false
	arena.skills_used = 0
	killed_targets = 0
	modified_weapon = false
	turret_cd = 0.55
	finish_delay = 0.0
	bench_open = false
	skill_bonus_spawned = false
	arena.obstacles = [Rect2(560, 168, 52, 118), Rect2(560, 466, 52, 118)]
	arena.mirrors.clear()
	arena.enemies.clear()
	arena.pending_spawns.clear()
	arena.spawn_portals.clear()
	arena.enemy_shots.clear()
	arena.props.clear()
	arena.sector_event = {}
	arena.pilot = Vector2(220, 380)
	last_pilot = arena.pilot
	arena.announce("【新兵引导 1/6】看准胸口白色核心源！仅核心受击扣血，WASD 走位并按 Space 无敌冲刺", 3.6)

func _advance_to(arena, next_stage: int) -> void:
	stage = next_stage
	arena.enemy_shots.clear()
	arena.enemies.clear()
	arena.props.clear()
	arena.play_sfx("buy", 1.05, 80)
	if stage == 1:
		arena.skill_energy = arena.SKILL_ENERGY_MAX
		arena.skill_ready_flash = 1.4
		arena.skill_ready_tier = 2
		arena.latch_fire_release()
		var d1: Dictionary = arena.make_enemy("scout", Vector2(830, 270))
		d1.hp = 34.0; d1.max_hp = 34.0; d1.speed = 22.0; d1.fire_cd = 2.8
		var d2: Dictionary = arena.make_enemy("scout", Vector2(860, 490))
		d2.hp = 34.0; d2.max_hp = 34.0; d2.speed = 22.0; d2.fire_cd = 3.0
		arena.enemies.append(d1)
		arena.enemies.append(d2)
		arena.announce("【引导 2/6】左键摧毁训练机 + 按 E/右键释放大招！（提示：激光为「星织」专属）", 3.6)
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
		arena.announce("【核心亮点 3/6】走上改装台（或按 Tab），点闪金芯片装入「分裂→索敌」感受子弹编程魔力！", 4.0)
	elif stage == 3:
		inspected_stats = false
		arena.dash_t = 0.0
		arena.latch_fire_release()
		arena.announce("按 I 键或点击左上角色卡，查看刚装的芯片如何强化武器与主动技！", 4.0)
	elif stage == 4:
		forged_blueprint = false
		near_forge = false
		arena.credits = maxi(arena.credits, 350)
		arena.wildcard_cores = maxi(arena.wildcard_cores, 2)
		for sample_part in ["加速", "减速", "偏折", "重弹", "延时", "索敌", "反弹", "穿甲", "爆炸", "分裂"]:
			arena.board.owned[sample_part] = maxi(1, int(arena.board.owned.get(sample_part, 0)))
		arena.latch_fire_release()
		arena.stop_beam()
		arena.shots.clear()
		arena.announce("【引导 5/6】已发体验金与紫色万能核心 · 按 N 打开制作台合成一枚常驻试制芯片", 4.0)
	elif stage == 5:
		arena.latch_fire_release()
		# 高光毕业清场：3 台侦察机围在 TNT 爆裂桶旁，一枪引爆全清！同时教学地面青/金信标作用。
		for off in [Vector2(48, -62), Vector2(72, 0), Vector2(48, 62)]:
			var sc: Dictionary = arena.make_enemy("scout", Vector2(775, 380) + off)
			sc.hp = 40.0; sc.max_hp = 40.0; sc.speed = 26.0; sc.fire_cd = 2.3
			arena.enemies.append(sc)
		arena.props = [
			{"id": -9001, "kind": "barrel_tnt", "p": Vector2(775, 380), "hp": 16.0, "max_hp": 16.0, "radius": 19.0, "flash": 0.0, "fuse_t": 0.0, "active_t": 0.0}
		]
		arena.announce("【高光清场 6/6】射击红色「TNT 爆裂桶」引爆清场！提示：实战青圈站位 +25% 伤速、金圈周期产金", 4.2)
	elif stage == 6:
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
			# 补充靶机，供玩家练习超载与后续射击。
			if not skill_bonus_spawned:
				skill_bonus_spawned = true
				for off in [Vector2(0, -48), Vector2(36, 0), Vector2(0, 48)]:
					var bd: Dictionary = arena.make_enemy("scout", Vector2(760, 380) + off)
					bd.hp = 24.0; bd.max_hp = 24.0; bd.speed = 14.0; bd.fire_cd = 3.5
					arena.enemies.append(bd)
				arena.announce("全息靶群已投放！按 E 或右键释放「相位过载」，再用星弧清场！", 2.8)
			elif float(arena.banner_timer) <= 0.05:
				arena.announce("按 E 或鼠标右键释放大招即可进入下一步~", 2.0)
	elif stage == 2:
		if modified_weapon and not bench_open:
			_advance_to(arena, 3)
	elif stage == 3:
		if inspected_stats and not arena.stats_open:
			_advance_to(arena, 4)
	elif stage == 4:
		if forged_blueprint:
			_advance_to(arena, 5)
		else:
			var on_bench := BENCH_RECT.has_point(arena.pilot)
			if on_bench and not near_forge:
				arena.open_shop_forge()
			near_forge = on_bench
	elif stage == 5:
		if arena.enemies.is_empty() and arena.props.is_empty():
			_advance_to(arena, 6)
	elif stage == 6:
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
		var zone_titles := ["ZONE 01 · 核心受击与相位冲刺", "ZONE 02 · 射击、换弹与满能大招", "ZONE 03 · 芯片改装台（分裂+索敌）", "ZONE 04 · 机师面板与主动技", "ZONE 05 · 试制合成制作台", "ZONE 06 · TNT 引爆与信标认知", "★ 新兵毕业传送门已开启"]
		var zt: String = zone_titles[clampi(stage, 0, zone_titles.size() - 1)]
		var zr := Rect2(440.0, 78.0, 400.0, 26.0)
		Display.pill(c, zr, Color("071522", 0.86), Color(Display.MINT if stage < 6 else Display.GOLD, 0.55))
		c.draw_string(font, Vector2(zr.position.x, zr.position.y + 18.0), zt, HORIZONTAL_ALIGNMENT_CENTER, zr.size.x, 12, Display.MINT if stage < 6 else Display.GOLD)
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
		_draw_pilot_cue(c, arena, "走上改装台按 F / Tab / 点击打开", Display.MINT, elapsed)
		_draw_guide_arrow(c, arena.pilot, BENCH_RECT.get_center(), Display.MINT, elapsed)
		var near := BENCH_RECT.grow(28.0).has_point(arena.pilot)
		Display.rounded_box(c, BENCH_RECT, Color("091724", 0.86), Display.MINT if near else Color(Display.CYAN, 0.68), 14, 2.2 if near else 1.5, true)
		Display.brackets(c, BENCH_RECT, Display.GOLD if near else Display.MINT, 12.0, 2.2)
		Display.pill(c, Rect2(BENCH_RECT.position.x + 26, BENCH_RECT.position.y - 12, BENCH_RECT.size.x - 52, 22), Color("081F2C", 0.96), Display.GOLD if near else Display.MINT)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 3), "武器改装台", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 12, Display.GOLD if near else Display.MINT)
		Roster.draw_workbench(c, BENCH_RECT.get_center() + Vector2(0.0, -4.0), 144.0, elapsed, near)
		var bcta := Rect2(BENCH_RECT.position.x + 14, BENCH_RECT.end.y - 30, BENCH_RECT.size.x - 28, 24)
		Display.rounded_box(c, bcta, Display.MINT if near else Color("112333", 0.92), Display.MINT if near else Color(Display.CYAN, 0.65), 6, 1.3)
		c.draw_string(font, Vector2(bcta.position.x, bcta.position.y + 16.5), "[F / 点击] 立即改装" if near else "走近按 F 或按 Tab", HORIZONTAL_ALIGNMENT_CENTER, bcta.size.x, 11, Display.BASE if near else Display.CYAN)
	elif stage == 4:
		_draw_guide_arrow(c, arena.pilot, BENCH_RECT.get_center(), Display.IRIS, elapsed)
		Display.rounded_box(c, BENCH_RECT, Color("140E24", 0.92), Display.IRIS, 14, 2.0, true)
		Display.brackets(c, BENCH_RECT, Display.GOLD, 11.0, 2.2)
		Roster.draw_workbench(c, BENCH_RECT.get_center(), 136.0, elapsed, true)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.end.y - 14), "✨ 试制制作台  [N]", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 14, Display.GOLD)
	elif stage == 5:
		_draw_pilot_cue(c, arena, "射击 TNT 爆裂桶引爆清场！" if not arena.props.is_empty() else "清空残余敌机即可毕业！", Display.GOLD, elapsed)
		if not arena.props.is_empty():
			var cp_cry: Vector2 = Vector2(arena.props[0].p)
			_draw_guide_arrow(c, arena.pilot, cp_cry, Display.GOLD, elapsed)
			c.draw_arc(cp_cry, 28.0 + sin(elapsed * 7.0) * 3.0, 0.0, TAU, 24, Color(Display.GOLD, 0.78), 1.8, true)
	elif stage == 6:
		var gp := Vector2(880.0, 380.0)
		c.draw_circle(gp, 60.0, Color(Display.MINT, 0.16))
		c.draw_arc(gp, 58.0, elapsed * 2.5, elapsed * 2.5 + TAU * 0.8, 32, Display.MINT, 3.0, true)
		c.draw_arc(gp, 40.0, -elapsed * 3.6, -elapsed * 3.6 + TAU * 0.7, 24, Display.GOLD, 2.2, true)
		c.draw_circle(gp, 16.0 + sin(elapsed * 6.0) * 3.0, Color("E8FFF8", 0.90))
		c.draw_string(font, Vector2(gp.x - 86.0, gp.y - 72.0), "★ 毕业传送门 · 即将出击", HORIZONTAL_ALIGNMENT_CENTER, 172.0, 13, Display.GOLD)

func draw_hud(c: CanvasItem, arena) -> void:
	var font: Font = arena.font
	var t_now: float = float(arena.elapsed)
	# 阶段 1 专属「初始机师 · 零式·霓虹」主动技图解卡片 + 指向左下四格技能槽的动态箭头
	if stage == 1:
		var ch: Dictionary = arena.char_data
		var accent: Color = ch.accent
		if not did_skill:
			var scard := Rect2(36.0, 118.0, 412.0, 206.0)
			Display.rounded_box(c, scard, Color("081422", 0.95), Display.GOLD, 11, 1.8, true)
			Display.brackets(c, scard, accent, 10.0, 2.0)
			# 左上初始机师立绘头像框
			var pbox := Rect2(scard.position.x + 14.0, scard.position.y + 14.0, 68.0, 68.0)
			Display.rounded_box(c, pbox, Color("0F2132"), accent, 9, 1.4, true)
			Roster.draw_character(c, ch, pbox.get_center() + Vector2(2.0, 4.0), 0.0, false, t_now, 0.92, 0.0, false, Color.WHITE, false)
			# 机师名称 + 主动技矢量徽章
			c.draw_string(font, Vector2(scard.position.x + 94.0, scard.position.y + 34.0), "初始机师 · %s（%s）" % [String(ch.name), String(ch.role)], HORIZONTAL_ALIGNMENT_LEFT, 304.0, 14, accent)
			var sk_ic := Vector2(scard.position.x + 105.0, scard.position.y + 58.0)
			c.draw_circle(sk_ic, 12.0, Color(Display.GOLD, 0.18))
			Display.skill_icon(c, String(ch.id), sk_ic, 8.5, Display.GOLD, t_now)
			c.draw_string(font, Vector2(scard.position.x + 124.0, scard.position.y + 64.0), "专属技「%s」 · 按 E 或 鼠标右键" % String(ch.skill_name), HORIZONTAL_ALIGNMENT_LEFT, 276.0, 13, Display.GOLD)
			c.draw_line(Vector2(scard.position.x + 14.0, scard.position.y + 92.0), Vector2(scard.end.x - 14.0, scard.position.y + 92.0), Display.GRID, 1.0)
			var basic := "瞬间满弹 + 至少 2.2s 速射 + 5 发追猎针"
			var charged := "至少 3.2s 速射 + 双扇 8 发追猎针"
			if ch.id == "striker":
				basic = "突进斩击 + 4 枚爆炸火花"
				charged = "远距斩击 + 7 枚爆炸火花"
			elif ch.id == "prism":
				basic = "部署一座单束折光塔，增幅友弹"
				charged = "部署双束折光塔，同时锁定两个目标"
			c.draw_string(font, Vector2(scard.position.x + 16.0, scard.position.y + 116.0), "⚡ 前格基础技：%s" % basic, HORIZONTAL_ALIGNMENT_LEFT, 382.0, 12, Display.CYAN)
			c.draw_string(font, Vector2(scard.position.x + 16.0, scard.position.y + 142.0), "★ 双格满能超载：%s" % charged, HORIZONTAL_ALIGNMENT_LEFT, 382.0, 12, Display.GOLD)
			c.draw_string(font, Vector2(scard.position.x + 16.0, scard.position.y + 166.0), arena.CHARGE_RULE, HORIZONTAL_ALIGNMENT_LEFT, 382.0, 11, Display.DIM)
			var cta_s := Rect2(scard.position.x + 14.0, scard.end.y - 30.0, scard.size.x - 28.0, 22.0)
			Display.pill(c, cta_s, Color(Display.GOLD, 0.20), Display.GOLD)
			c.draw_string(font, Vector2(cta_s.position.x, cta_s.position.y + 15.0), "★ 当前已 2/2 满能！现在按 E 或 鼠标右键 体验超载大招！", HORIZONTAL_ALIGNMENT_CENTER, cta_s.size.x, 11, Display.GOLD)
			# 指向左下 4 格充能仪表盘的动态金光指示箭头（绕开任务框左侧边缘清晰直达）
			var pulse_sk := 0.55 + 0.45 * sin(t_now * 7.0)
			var a_from := Vector2(20.0, scard.end.y - 12.0)
			var a_mid := Vector2(20.0, 654.0)
			var a_to := Vector2(34.0, 654.0)
			c.draw_dashed_line(a_from, a_mid, Color(Display.GOLD, pulse_sk), 2.4, 8.0)
			c.draw_colored_polygon(PackedVector2Array([a_to, a_to + Vector2(-10.0, -6.0), a_to + Vector2(-10.0, 6.0)]), Color(Display.GOLD, pulse_sk))
		else:
			var done_pill := Rect2(36.0, 118.0, 368.0, 30.0)
			Display.pill(c, done_pill, Color("0A1D28", 0.92), Display.MINT)
			c.draw_string(font, Vector2(done_pill.position.x, done_pill.position.y + 20.0), "✓ 已掌握初始技「%s」！清空剩余靶机即可前往改装台" % String(ch.skill_name), HORIZONTAL_ALIGNMENT_CENTER, done_pill.size.x, 12, Display.MINT)
	if stage == 3:
		var target: Rect2 = arena.hud_stats_btn().grow(5.0)
		var pulse_st := 0.5 + 0.5 * sin(t_now * 7.0)
		Display.rounded_box(c, target.grow(2.5 * pulse_st), Color(Display.GOLD, 0.10 + 0.08 * pulse_st), Display.GOLD, 9, 2.4)
		Display.brackets(c, target.grow(4.0), Display.GOLD, 9.0, 2.2)
		var callout_st := Rect2(36.0, 146.0, 412.0, 118.0)
		Display.rounded_box(c, callout_st, Color("081422", 0.96), Display.GOLD, 11, 1.8, true)
		Display.brackets(c, callout_st, Display.CYAN, 10.0, 2.0)
		c.draw_string(font, Vector2(callout_st.position.x + 18.0, callout_st.position.y + 30.0), "📊 打开机师面板  ·  查看主动技吃到的芯片加成", HORIZONTAL_ALIGNMENT_LEFT, 376.0, 14, Display.GOLD)
		c.draw_string(font, Vector2(callout_st.position.x + 18.0, callout_st.position.y + 58.0), "按键盘 [I] 键，或直接点击上方金框高亮的角色属性卡！", HORIZONTAL_ALIGNMENT_LEFT, 376.0, 12, Display.TEXT)
		c.draw_string(font, Vector2(callout_st.position.x + 18.0, callout_st.position.y + 82.0), "改装芯片不仅强化枪械，还会直接加成主动技伤害、射程与词条。", HORIZONTAL_ALIGNMENT_LEFT, 376.0, 11, Display.CYAN)
		c.draw_string(font, Vector2(callout_st.position.x + 18.0, callout_st.position.y + 104.0), "🔒 引导步进锁定：打开并浏览面板后解锁试制制作台。", HORIZONTAL_ALIGNMENT_LEFT, 376.0, 11, Display.DIM)
		var ar_from := Vector2(150.0, callout_st.position.y - 6.0)
		var ar_to := Vector2(150.0, target.end.y + 8.0)
		var bob_st := sin(t_now * 7.0) * 4.0
		c.draw_dashed_line(ar_from, ar_to + Vector2(0.0, 12.0 + bob_st), Color(Display.GOLD, 0.92), 2.6, 8.0)
		c.draw_colored_polygon(PackedVector2Array([ar_to + Vector2(0.0, bob_st), ar_to + Vector2(-8.0, 14.0 + bob_st), ar_to + Vector2(8.0, 14.0 + bob_st)]), Display.GOLD)
	if stage == 4:
		Display.rounded_box(c, FORGE_CTA, Color("120D24", 0.97), Display.GOLD, 10, 1.8, true)
		Display.brackets(c, FORGE_CTA, Display.IRIS, 10, 2)
		c.draw_string(font, FORGE_CTA.position + Vector2(16, 28), "✨ 试制制作台  [N / 点击打开]   ·   🪙 %dG · ✦×%d" % [arena.credits, arena.wildcard_cores], HORIZONTAL_ALIGNMENT_LEFT, 380, 14, Display.GOLD)
		c.draw_string(font, FORGE_CTA.position + Vector2(16, 54), "引用模块累加功耗并消耗对应模块，独有效果用紫色万能核心替代。", HORIZONTAL_ALIGNMENT_LEFT, 380, 12, Display.TEXT)
		c.draw_string(font, FORGE_CTA.position + Vector2(16, 76), "合成后本局永久复用，正式局可在第 3 波后的黑市回购。", HORIZONTAL_ALIGNMENT_LEFT, 380, 12, Display.IRIS)
		var f_bob := sin(t_now * 7.0) * 3.5
		var f_from := Vector2(BENCH_RECT.get_center().x, FORGE_CTA.end.y + 4.0)
		var f_tip := Vector2(BENCH_RECT.get_center().x, BENCH_RECT.position.y - 8.0 + f_bob)
		c.draw_dashed_line(f_from, f_tip - Vector2(0.0, 10.0), Color(Display.GOLD, 0.92), 2.4, 7.0)
		c.draw_colored_polygon(PackedVector2Array([f_tip, f_tip + Vector2(-8.0, -12.0), f_tip + Vector2(8.0, -12.0)]), Display.GOLD)
	var box := Rect2(36, 482, 410, 128)
	Display.rounded_box(c, box, Color("08121E", 0.92), Color(Display.MINT, 0.78), 10, 1.5, true)
	c.draw_string(font, Vector2(box.position.x + 14, box.position.y + 24), "🎓 新兵实战引导  (%d / 6)  ·  温柔护航模式" % mini(6, stage + 1), HORIZONTAL_ALIGNMENT_LEFT, 380, 13, Display.MINT)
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
			[modified_weapon, "走上改装台按 F / Tab，按高亮步骤装入「分裂→索敌」并试射"],
			[modified_weapon and not bench_open, "完成后点击「返回引导战区」查看技能加成"]
		]
	elif stage == 3:
		lines = [[inspected_stats, "按 I 或点击左上角色卡，查看武器和主动技加成"],
			[false, "看完主动技实时解析后，关闭面板进入试制制作台"]]
	elif stage == 4:
		lines = [[false, "按 N、点高亮卡片或走进制作台，亲手合成一枚实验制品"],
			[forged_blueprint, "确认模块+万能核心+金币成本，点击「合成并入库」"]]
	elif stage == 5:
		lines = [
			[arena.props.is_empty(), "射击红色「TNT 爆裂桶」引爆清场（青圈+25%伤速 · 金圈产金）"],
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
