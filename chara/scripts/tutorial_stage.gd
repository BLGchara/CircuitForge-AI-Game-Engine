extends RefCounted

# 强制性实战「新兵引导关」（4 个短促上手环节，约 45 秒完成，过关后永久解锁正式战役，也可随时重玩）
# Stage 0: WASD 走位 + 认识胸口受击核心 + 贴近红色擦弹区完成 1 次极限擦弹（或 Space 冲刺）
# Stage 1: 左键射击击破 2 台训练靶机 + R 换弹 + E/右键释放专属主动技
# Stage 2: 走上战场内发光「武器改装台」打开电路板完成一次芯片/流派改装
# Stage 3: 引爆战区「过载晶簇」并清空 2 台侦察机完成实战毕业认证

const Display = preload("res://scripts/instruments.gd")

const BENCH_RECT := Rect2(320, 290, 176, 176)

var stage := 0 # 0..3, 4 = done
var moved_dist := 0.0
var did_graze_or_dash := false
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
	did_graze_or_dash = false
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
	arena.announce("【新兵必修引导 1/4】看准胸口发光核心！WASD 走位，贴近红圈触发「极限擦弹」或按 Space 冲刺", 3.4)

func _advance_to(arena, next_stage: int) -> void:
	stage = next_stage
	arena.enemy_shots.clear()
	arena.enemies.clear()
	arena.props.clear()
	arena.play_sfx("buy", 1.05, 80)
	if stage == 1:
		var d1: Dictionary = arena.make_enemy("scout", Vector2(830, 270))
		d1.hp = 38.0; d1.max_hp = 38.0; d1.speed = 24.0; d1.fire_cd = 2.6
		var d2: Dictionary = arena.make_enemy("scout", Vector2(860, 490))
		d2.hp = 38.0; d2.max_hp = 38.0; d2.speed = 24.0; d2.fire_cd = 2.8
		arena.enemies.append(d1)
		arena.enemies.append(d2)
		arena.announce("【引导 2/4】左键摧毁 2 台训练机，并体验 R 换弹 与 E/右键 专属主动技！", 3.2)
	elif stage == 2:
		arena.board.owned["分裂"] = maxi(int(arena.board.owned.get("分裂", 0)), 1)
		arena.board.owned["爆炸"] = maxi(int(arena.board.owned.get("爆炸", 0)), 1)
		arena.announce("【引导 3/4】走上发光「武器改装台」（或按 Tab）装入 1 枚芯片后关闭即可！", 3.2)
	elif stage == 3:
		var s1: Dictionary = arena.make_enemy("scout", Vector2(820, 310))
		s1.hp = 46.0; s1.max_hp = 46.0; s1.fire_cd = 1.9
		var s2: Dictionary = arena.make_enemy("scout", Vector2(850, 450))
		s2.hp = 46.0; s2.max_hp = 46.0; s2.fire_cd = 2.1
		arena.enemies.append(s1)
		arena.enemies.append(s2)
		arena.props = [
			{"kind": "crystal", "p": Vector2(780, 380), "hp": 22.0, "max_hp": 22.0, "radius": 18.0, "flash": 0.0}
		]
		arena.announce("【最终毕业演练 4/4】射击金色「⚡过载晶簇」引爆范围冲击波并清空敌机！", 3.2)
	elif stage == 4:
		finish_delay = 1.4
		arena.play_sfx("victory", 1.0, 100)
		arena.announce("★ 新手训练全部通过！正式战役与黑市商店已永久解锁！", 2.5)

func step(arena, dt: float) -> void:
	# 教学关保护玩家不会死亡，安心练习擦弹与走位
	if float(arena.player_hp) < float(arena.player_max_hp) * 0.30:
		arena.player_hp = float(arena.player_max_hp) * 0.30
	moved_dist += arena.pilot.distance_to(last_pilot)
	last_pilot = arena.pilot

	if stage == 0:
		turret_cd -= dt
		if turret_cd <= 0.0:
			turret_cd = 0.85
			var origin := Vector2(1010, 380)
			var c_tgt: Vector2 = arena.player_core_pos()
			var dir: Vector2 = (c_tgt - origin).normalized()
			for ang in [-0.22, 0.0, 0.22]:
				var d: Vector2 = dir.rotated(float(ang))
				arena.spawn_enemy_bullet(origin, d * 195.0, 6.0, Display.RED, 6.5, {"style": "orb", "life": 4.8})
		if int(arena.graze_count) >= 1 or int(arena.dashes_used) >= 1:
			did_graze_or_dash = true
		if moved_dist >= 85.0 and did_graze_or_dash:
			_advance_to(arena, 1)
	elif stage == 1:
		if int(arena.skills_used) >= 1:
			did_skill = true
		if float(arena.reload_left) > 0.0 or int(arena.ammo) < int(arena.plan.capacity):
			did_reload = true
		if arena.enemies.is_empty() and did_skill:
			_advance_to(arena, 2)
		elif arena.enemies.is_empty() and not did_skill:
			# 提示按 E 放一次主动技
			if float(arena.banner_timer) <= 0.05:
				arena.announce("敌机已清空！按 E 或右键释放一次角色专属主动技即可进入下一步！", 2.0)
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

func draw_world(c: CanvasItem, arena, elapsed: float) -> void:
	var font: Font = arena.font
	if stage == 0:
		# 训练发球机
		var tp := Vector2(1010, 380)
		Display.glow(c, tp, 24.0, Display.RED)
		c.draw_circle(tp, 20.0, Color("29101A"))
		c.draw_arc(tp, 22.0, elapsed * 2.0, elapsed * 2.0 + TAU * 0.75, 24, Display.RED, 2.4, true)
		c.draw_circle(tp, 7.0, Display.HOT)
		c.draw_string(font, Vector2(tp.x - 54, tp.y - 32), "弹幕训练发射器", HORIZONTAL_ALIGNMENT_CENTER, 108, 12, Display.RED)
	elif stage == 2:
		var near := BENCH_RECT.grow(18.0).has_point(arena.pilot)
		Display.rounded_box(c, BENCH_RECT, Color("0D202C", 0.90), Display.MINT if near else Color(Display.CYAN, 0.72), 12, 2.2, true)
		Display.brackets(c, BENCH_RECT, Display.MINT, 12.0, 2.0)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 66), "🔧 武器改装台", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 17, Display.MINT)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 96), "按 F / Tab / 点击打开", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 12, Display.TEXT)
		c.draw_string(font, Vector2(BENCH_RECT.position.x, BENCH_RECT.position.y + 122), "装入芯片后关闭即通关本步", HORIZONTAL_ALIGNMENT_CENTER, BENCH_RECT.size.x, 11, Display.GOLD)

func draw_hud(c: CanvasItem, arena) -> void:
	var font: Font = arena.font
	var box := Rect2(36, 518, 386, 116)
	Display.rounded_box(c, box, Color("08121E", 0.92), Color(Display.MINT, 0.78), 10, 1.5, true)
	c.draw_string(font, Vector2(box.position.x + 14, box.position.y + 24), "🎓 新兵实战引导  (%d / 4)" % mini(4, stage + 1), HORIZONTAL_ALIGNMENT_LEFT, 340, 14, Display.MINT)
	c.draw_line(Vector2(box.position.x + 12, box.position.y + 34), Vector2(box.end.x - 12, box.position.y + 34), Display.GRID, 1.0)
	var lines: Array = []
	if stage == 0:
		lines = [
			[moved_dist >= 85.0, "WASD 移动（仅胸口白色核心受击）"],
			[did_graze_or_dash, "擦过红圈触发「极限擦弹」或 Space 冲刺"]
		]
	elif stage == 1:
		lines = [
			[arena.enemies.is_empty(), "左键射击摧毁 2 台训练敌机（R 换弹）"],
			[did_skill, "按 E 或右键释放一次专属主动技"]
		]
	elif stage == 2:
		lines = [
			[modified_weapon, "走上「武器改装台」/ 按 Tab 装入任意芯片"],
			[modified_weapon and not bench_open, "关闭改装界面继续实战演练"]
		]
	elif stage == 3:
		lines = [
			[arena.props.is_empty(), "（推荐）击破金色「⚡过载晶簇」引爆范围伤"],
			[arena.enemies.is_empty(), "清空场上敌机完成毕业演练"]
		]
	else:
		lines = [[true, "★ 全部新兵考核已完成！即将进入出击整备…"]]
	var y := box.position.y + 60
	for ln in lines:
		var ok: bool = bool(ln[0])
		c.draw_string(font, Vector2(box.position.x + 14, y), ("✓ " if ok else "○ ") + String(ln[1]), HORIZONTAL_ALIGNMENT_LEFT, 346, 12, Display.MINT if ok else Display.TEXT)
		y += 26
