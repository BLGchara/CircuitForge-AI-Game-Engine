extends RefCounted

# 强制性实战「新兵引导关」（4 个短促上手环节，约 45 秒完成，过关后永久解锁正式战役，也可随时重玩）
# Stage 0: WASD 走位 + 认识胸口白色受击核心 + 按 Space 施展无敌相位冲刺躲避红色敌弹
# Stage 1: 左键射击击破 2 台训练靶机 + R 换弹 + E/右键释放专属主动技
# Stage 2: 走上战场内发光「武器改装台」打开电路板完成一次芯片/流派改装
# Stage 3: 引爆战区「过载晶簇」并清空 2 台侦察机完成实战毕业认证

const Display = preload("res://scripts/instruments.gd")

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
		arena.announce("【引导 2/4】左键摧毁 2 台训练机 + 按 E/右键释放专属主动技！（提示：激光为「星织」专属）", 3.6)
	elif stage == 2:
		arena.board.owned["加速"] = maxi(int(arena.board.owned.get("加速", 0)), 2)
		arena.board.owned["偏折"] = maxi(int(arena.board.owned.get("偏折", 0)), 2)
		arena.board.owned["重弹"] = maxi(int(arena.board.owned.get("重弹", 0)), 1)
		arena.announce("【引导 3/4】跟着青色箭头走进「武器改装台」（或按 Tab），亲手拼装 1 枚基础芯片感受弹道变化！", 3.8)
	elif stage == 3:
		var s1: Dictionary = arena.make_enemy("scout", Vector2(810, 325))
		s1.hp = 42.0; s1.max_hp = 42.0; s1.fire_cd = 2.2
		var s2: Dictionary = arena.make_enemy("scout", Vector2(830, 435))
		s2.hp = 42.0; s2.max_hp = 42.0; s2.fire_cd = 2.4
		arena.enemies.append(s1)
		arena.enemies.append(s2)
		arena.props = [
			{"kind": "crystal", "p": Vector2(775, 380), "hp": 18.0, "max_hp": 18.0, "radius": 18.0, "flash": 0.0}
		]
		arena.announce("【毕业演练 4/4】跟着箭头射击金色「⚡过载晶簇」引爆范围冲击波，轻松清空敌机！", 3.6)
	elif stage == 4:
		finish_delay = 1.4
		arena.play_sfx("victory", 1.0, 100)
		arena.announce("★ 新兵引导圆满毕业！模块库将随关卡渐进升级，祝你玩得开心！", 2.8)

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
			if float(arena.banner_timer) <= 0.05:
				arena.announce("靶机已清空！按 E 或鼠标右键释放一次专属主动技即可继续~", 2.2)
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

func draw_world(c: CanvasItem, arena, elapsed: float) -> void:
	var font: Font = arena.font
	if stage == 0:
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
	elif stage == 2:
		_draw_guide_arrow(c, arena.pilot, BENCH_RECT.get_center(), Display.MINT, elapsed)
		var near := BENCH_RECT.grow(18.0).has_point(arena.pilot)
		Display.rounded_box(c, BENCH_RECT, Color("0D202C", 0.90), Display.MINT if near else Color(Display.CYAN, 0.72), 12, 2.2, true)
		Display.brackets(c, BENCH_RECT, Display.MINT, 12.0, 2.0)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 62), "🔧 武器改装台", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 17, Display.MINT)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 92), "按 F / Tab / 点击打开", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 12, Display.TEXT)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 118), "亲手点选空槽装 1 枚芯片", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 11, Display.GOLD)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 138), "装完点「返回引导战区」", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 11, Display.CYAN)
	elif stage == 3 and not arena.props.is_empty():
		var cp_cry: Vector2 = Vector2(arena.props[0].p)
		_draw_guide_arrow(c, arena.pilot, cp_cry, Display.GOLD, elapsed)
		c.draw_arc(cp_cry, 28.0 + sin(elapsed * 7.0) * 3.0, 0.0, TAU, 24, Color(Display.GOLD, 0.78), 1.8, true)

func draw_hud(c: CanvasItem, arena) -> void:
	var font: Font = arena.font
	var box := Rect2(36, 502, 410, 128)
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
