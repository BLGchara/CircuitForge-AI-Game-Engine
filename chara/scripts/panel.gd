extends Node2D

const Display = preload("res://scripts/instruments.gd")
const MINT := Display.MINT
const GOLD := Display.GOLD
const TEXT := Display.TEXT
const DIM := Display.DIM
const LINE := Display.GRID
const DARK := Display.FIELD
const BLUE := Display.BLUE
const DRAG_THRESHOLD := 7.0
const NlForge = preload("res://scripts/nl_forge.gd")
const Roster = preload("res://scripts/roster.gd")
const WAREHOUSE_SIZE := 3
var blueprint_page := 0
var warehouse_room := "default"
var _warehouse_user_picked := false
@onready var lab = get_parent()

var drag := {}

func board_panel_rect() -> Rect2:
	return Rect2(827, 93, 435, 237) if lab.inside else Rect2(827, 97, 435, 241)

func slot_at(p: Vector2) -> int:
	for i in 12:
		if cell_box(i).has_point(p):
			return i
	return -1

func has_pointer() -> bool:
	if not drag.is_empty() and drag.get("board_ref") != lab.board:
		drag.clear()
	return not drag.is_empty()

func is_dragging() -> bool:
	return has_pointer() and bool(drag.get("active", false))

func cancel_drag() -> void:
	drag.clear()

func _tutorial_bench_locked() -> bool:
	return lab.has_method("tutorial_bench_locked") and bool(lab.tutorial_bench_locked())

func can_drop_on_slot(d: Dictionary, idx: int) -> bool:
	if d.is_empty() or idx < 0 or idx >= 12:
		return false
	var d_inside: bool = bool(d.get("inside", false))
	var kind: String = String(d.get("kind", ""))
	if _tutorial_bench_locked():
		return idx == int(lab.tutorial_expected_slot()) and kind == "fpart" and String(d.get("part", "")) == String(lab.tutorial_expected_part())
	if not d_inside:
		if idx == 0:
			return false
		if kind == "slot" and idx == int(d.get("from_slot", -1)):
			return false
		return true
	if kind == "slot":
		var fslot: int = int(d.get("from_slot", -1))
		return idx != fslot and (idx / 3 == fslot / 3)
	if kind == "gpart":
		var g_idx: int = lab.board.GUN_PARTS.find(String(d.get("part", "")))
		return g_idx >= 0 and (idx / 3 == g_idx / 3)
	return false

func _chip_accent(part: String, is_inner: bool) -> Color:
	if part == lab.board.CUSTOM:
		return Display.IRIS
	if is_inner:
		var sec_cols := [MINT, GOLD, Display.IRIS, Display.CYAN]
		var gi: int = lab.board.GUN_PARTS.find(part)
		return sec_cols[gi / 3] if gi >= 0 else GOLD
	var tier: int = int(lab.board.MODULE_TIER.get(part, 1))
	return GOLD if tier == 3 else (BLUE if tier == 2 else MINT)

func begin_pointer(mp: Vector2) -> bool:
	var act: String = action_at(mp)
	if _tutorial_bench_locked():
		var expected: String = String(lab.tutorial_expected_part())
		if expected == "" or act != "fpart:" + expected:
			return false
	drag.clear()
	if act == "":
		return false
	if act in ["bp:room_default", "bp:room_player"]:
		warehouse_room = "default" if act == "bp:room_default" else "player"
		_warehouse_user_picked = true
		blueprint_page = 0
		return true
	if act in ["bp:prev", "bp:next"]:
		blueprint_page = posmod(blueprint_page + (-1 if act == "bp:prev" else 1), blueprint_pages())
		return true
	if act.begins_with("blueprint:"):
		var index := int(act.get_slice(":", 1))
		return begin_blueprint_pointer(mp, index, lab.blueprints[index])
	if act.begins_with("slot:"):
		var idx: int = int(act.get_slice(":", 1))
		if lab.inside:
			lab.selected_gun = idx
			var gp: String = lab.board.gun[idx]
			if gp == "":
				return false
			drag = {
				"board_ref": lab.board,
				"kind": "slot", "inside": true, "from_slot": idx, "part": gp,
				"label": gp, "upgraded": lab.board.upgraded(true, idx),
				"color": _chip_accent(gp, true),
				"start_pos": mp, "pos": mp, "active": false
			}
			return true
		if idx == 0:
			return false
		lab.selected = idx
		var fp: String = lab.board.grid[idx]
		if fp == "":
			return false
		var lbl: String = String(lab.board.design.get("name", fp)) if fp == lab.board.CUSTOM else fp
		drag = {
			"board_ref": lab.board,
			"kind": "slot", "inside": false, "from_slot": idx, "part": fp,
			"label": lbl, "upgraded": lab.board.upgraded(false, idx),
			"color": _chip_accent(fp, false),
			"start_pos": mp, "pos": mp, "active": false
		}
		return true
	if act.begins_with("fpart:") and not lab.inside:
		var part_f: String = act.get_slice(":", 1)
		if not lab.board.is_unlocked(part_f) or lab.board.available(part_f) <= 0 or lab.board.grid.count(part_f) >= lab.board.MAX_SAME_MODULE:
			return false
		drag = {
			"board_ref": lab.board,
			"kind": "fpart", "inside": false, "from_slot": -1, "part": part_f,
			"label": part_f, "upgraded": false,
			"color": _chip_accent(part_f, false),
			"start_pos": mp, "pos": mp, "active": false
		}
		return true
	if act.begins_with("gpart:") and lab.inside:
		var part_g: String = act.get_slice(":", 1)
		if not lab.board.is_unlocked(part_g) or lab.board.available(part_g) <= 0 or lab.board.gun.has(part_g):
			return false
		drag = {
			"board_ref": lab.board,
			"kind": "gpart", "inside": true, "from_slot": -1, "part": part_g,
			"label": part_g, "upgraded": false,
			"color": _chip_accent(part_g, true),
			"start_pos": mp, "pos": mp, "active": false
		}
		return true
	return false

func begin_blueprint_pointer(mp: Vector2, bp_index: int, bp_spec: Dictionary) -> bool:
	if _tutorial_bench_locked():
		return false
	drag.clear()
	if lab.inside or bp_spec.is_empty():
		return false
	drag = {
		"board_ref": lab.board,
		"kind": "blueprint", "inside": false, "from_slot": -1,
		"bp_index": bp_index, "bp_spec": bp_spec.duplicate(true),
		"part": lab.board.CUSTOM, "label": String(bp_spec.get("name", "试制")),
		"upgraded": false, "color": Display.IRIS,
		"start_pos": mp, "pos": mp, "active": false
	}
	return true

func update_drag(mp: Vector2) -> void:
	if not has_pointer():
		return
	if not visible or bool(drag.inside) != bool(lab.inside):
		drag.clear()
		return
	drag.pos = mp
	if not bool(drag.active) and Vector2(drag.start_pos).distance_to(mp) >= DRAG_THRESHOLD:
		drag.active = true
		if lab.has_method("stop_beam"):
			lab.stop_beam()
		if not _tutorial_bench_locked() and lab.has_method("play_sfx"):
			lab.play_sfx("ui", 1.16, 30)

func _commit_board_change(snap: Dictionary, prev_rn: int, ok_tip: String, is_remove := false) -> void:
	lab.undo_snapshot = snap
	lab.plan = lab.board.compile_plan()
	lab.ammo = mini(int(lab.ammo), int(lab.plan.capacity))
	if lab.get("tutorial_mode") == true and lab.get("tutorial") != null:
		lab.tutorial.modified_weapon = true
	if lab.has_method("refresh_advisor"):
		lab.refresh_advisor()
	var new_res: Array = lab.plan.get("resonances", [])
	if not is_remove and new_res.size() > prev_rn:
		var rn_d: Dictionary = new_res[-1]
		lab.tip = "✦ 回路共振激活：【%s】（%s）！" % [String(rn_d.name), String(rn_d.short)]
		if lab.has_method("play_sfx"):
			lab.play_sfx("combo", 1.12, 60)
	else:
		lab.tip = ok_tip
		if lab.has_method("play_sfx"):
			lab.play_sfx("ui", 0.88 if is_remove else 1.10, 40)

func end_pointer(mp: Vector2) -> bool:
	if not has_pointer():
		return false
	var d: Dictionary = drag.duplicate(true)
	drag.clear()
	# 低帧率下按下和松开之间可能没有鼠标移动事件。
	var active: bool = bool(d.get("active", false)) or Vector2(d.start_pos).distance_to(mp) >= DRAG_THRESHOLD
	if _tutorial_bench_locked():
		if active:
			if not can_drop_on_slot(d, slot_at(mp)):
				return true
		elif action_at(mp) != "fpart:" + String(d.part):
			return true
	if not active:
		# 短点击（位移 < 7px）：完整保留原有「点一下自动串联/装卸」快捷体验
		var kind_c: String = String(d.get("kind", ""))
		if kind_c == "fpart":
			lab.modify("fpart:" + String(d.part))
		elif kind_c == "gpart":
			lab.modify("gpart:" + String(d.part))
		elif kind_c == "blueprint" and lab.has_method("install_blueprint"):
			lab.install_blueprint(int(d.bp_index))
		return true
	# 正式拖放落点结算
	var d_inside: bool = bool(d.get("inside", false))
	var kind: String = String(d.get("kind", ""))
	var target_slot: int = slot_at(mp)
	var snap: Dictionary = lab.board.snapshot()
	var prev_rn: int = lab.plan.get("resonances", []).size()
	if kind == "slot":
		var fslot: int = int(d.from_slot)
		if target_slot >= 0:
			if target_slot == fslot:
				return true
			var res_m: Dictionary = lab.board.move_or_swap_slot(d_inside, fslot, target_slot)
			if bool(res_m.ok):
				if d_inside:
					lab.selected_gun = target_slot
				else:
					lab.selected = target_slot
				var m_str: String = String(res_m.mode)
				var msg_m := ""
				if d_inside:
					msg_m = "已调整%s槽位顺序：「%s」（Ctrl+Z 撤销）。" % [lab.board.SECTIONS[target_slot / 3], String(d.label)]
				elif m_str == "swap":
					msg_m = "已互换第 %d 格与第 %d 格芯片（Ctrl+Z 撤销）。" % [fslot, target_slot]
				else:
					msg_m = "已将「%s」拖移至第 %d 格（Ctrl+Z 撤销）。" % [String(d.label), target_slot]
				_commit_board_change(snap, prev_rn, msg_m, false)
			else:
				lab.tip = String(res_m.reason)
				if lab.has_method("play_sfx"):
					lab.play_sfx("deny", 1.0, 60)
		elif not board_panel_rect().has_point(mp):
			if lab.board.equip(d_inside, fslot, ""):
				_commit_board_change(snap, prev_rn, "已拖出拆下「%s」（Ctrl+Z 可撤销）。" % String(d.label), true)
		return true
	if kind in ["fpart", "gpart"]:
		if target_slot >= 0:
			var part_s: String = String(d.part)
			var res_d: Dictionary = lab.board.drop_shelf_part(d_inside, part_s, target_slot)
			if bool(res_d.ok):
				if d_inside:
					lab.selected_gun = target_slot
				else:
					lab.selected = target_slot
				var verb := "替换入" if String(res_d.mode) == "replace" else "拖入"
				var where_s: String = String(lab.board.SECTIONS[target_slot / 3]) if d_inside else ("第 %d 格" % target_slot)
				_commit_board_change(snap, prev_rn, "已将「%s」%s%s：%s" % [part_s, verb, where_s, lab.board.HELP[part_s]], false)
			else:
				lab.tip = String(res_d.reason)
				if lab.has_method("play_sfx"):
					lab.play_sfx("deny", 1.0, 60)
		return true
	if kind == "blueprint":
		if target_slot >= 1 and not lab.inside:
			var bp_spec: Dictionary = d.bp_spec
			var res_b: Dictionary = lab.board.drop_blueprint(target_slot, bp_spec)
			if bool(res_b.ok):
				lab.selected = target_slot
				var bp_tip := "已将试制芯片「%s」拖入第 %d 格！（Ctrl+Z 撤销）" % [String(bp_spec.name), target_slot]
				_commit_board_change(snap, prev_rn, bp_tip, false)
			else:
				lab.tip = String(res_b.reason)
				if lab.has_method("play_sfx"):
					lab.play_sfx("deny", 1.0, 60)
		return true
	return true

func cell(i: int) -> Vector2:
	if lab.inside:
		return Vector2(951+i%3*118,125+((i/3+3)%4)*58)
	return Vector2(880+(i%4)*105,137+(i/4)*80)

func cell_box(i: int) -> Rect2:
	var half := Vector2(53,24) if lab.inside else Vector2(40,31)
	return Rect2(cell(i)-half,half*2)

func shelf(i: int) -> Rect2:
	if lab.inside:
		# 整枪 12 配件保持 6 列 × 2 行宽卡
		return Rect2(831 + (i % 6) * 72, 372 + (i / 6) * 50, 68, 46)
	# 弹道 16 模块采用紧凑 6 列 × 3 行（底边 462 < 471，与下方实验制品仓库零重叠）
	return Rect2(831 + (i % 6) * 72, 354 + (i / 6) * 37, 68, 34)

func _warehouse_split() -> Dictionary:
	var def_idx: Array[int] = []
	var ply_idx: Array[int] = []
	if lab.get("default_blueprints") is Array and lab.get("player_blueprints") is Array:
		var dn: int = lab.default_blueprints.size()
		for i in dn:
			if i < lab.blueprints.size():
				def_idx.append(i)
		for i in range(dn, lab.blueprints.size()):
			ply_idx.append(i)
	else:
		for i in lab.blueprints.size():
			if NlForge.is_default_spec(lab.blueprints[i]):
				def_idx.append(i)
			else:
				ply_idx.append(i)
	return {"default": def_idx, "player": ply_idx}

func _active_warehouse_indices() -> Array[int]:
	var split := _warehouse_split()
	var def_idx: Array[int] = split["default"]
	var ply_idx: Array[int] = split["player"]
	if not _warehouse_user_picked:
		if def_idx.is_empty() and not ply_idx.is_empty():
			warehouse_room = "player"
		elif not def_idx.is_empty():
			warehouse_room = "default"
	return def_idx if warehouse_room == "default" else ply_idx

func warehouse_tab_rect(room: String) -> Rect2:
	return Rect2(831, 471, 114, 21) if room == "default" else Rect2(951, 471, 148, 21)

func blueprint_pages() -> int:
	return maxi(1, ceili(float(_active_warehouse_indices().size()) / WAREHOUSE_SIZE))

func focus_blueprint(spec: Dictionary) -> void:
	warehouse_room = "default" if NlForge.is_default_spec(spec) else "player"
	_warehouse_user_picked = true
	blueprint_page = blueprint_pages() - 1

func blueprint_card(i: int) -> Rect2:
	return Rect2(831 + i * 145, 496, 139, 36)

func blueprint_arrow(next: bool) -> Rect2:
	return Rect2(1228 if next else 1144, 471, 30, 22)

func _draw_warehouse(hover: String) -> void:
	var split := _warehouse_split()
	var def_idx: Array[int] = split["default"]
	var ply_idx: Array[int] = split["player"]
	var active_idx := _active_warehouse_indices()
	var pages := maxi(1, ceili(float(active_idx.size()) / WAREHOUSE_SIZE))
	blueprint_page = clampi(blueprint_page, 0, pages - 1)
	var is_lab_mode := lab.get("default_blueprints") is Array
	# 明确分舱：默认试制库（不可删除） vs 玩家自制库（独立 20 格，互不冲突）
	var t_def := warehouse_tab_rect("default")
	var t_ply := warehouse_tab_rect("player")
	var def_act := warehouse_room == "default"
	var ply_act := warehouse_room == "player"
	var def_fg := Display.ef_button(self, t_def, hover == "bp:room_default", def_act, "tab", Display.EF_YELLOW, 0.0)
	label(t_def.position + Vector2(0, 14.5), "🏛 默认库 %d" % def_idx.size(), 10, def_fg, t_def.size.x)
	var ply_fg := Display.ef_button(self, t_ply, hover == "bp:room_player", ply_act, "tab", Display.EF_YELLOW, 0.0)
	var ply_lbl := ("📦 自制库 %d/%d" % [ply_idx.size(), NlForge.MAX_SAVED]) if is_lab_mode else ("📦 自制库 %d" % ply_idx.size())
	label(t_ply.position + Vector2(0, 14.5), ply_lbl, 10, ply_fg, t_ply.size.x)
	if pages > 1:
		for forward in [false, true]:
			var arrow := blueprint_arrow(forward)
			var ahov := hover == ("bp:next" if forward else "bp:prev")
			var afg := Display.ef_button(self, arrow, ahov, false, "secondary", Display.EF_YELLOW, 3.0)
			label(arrow.position + Vector2(0, 16), "▶" if forward else "◀", 12, afg, arrow.size.x)
		label(Vector2(1175, 487), "%d/%d" % [blueprint_page + 1, pages], 11, DIM, 52)
	if active_idx.is_empty():
		draw_rect(Rect2(831, 496, 429, 36), Display.SURFACE_SUB)
		draw_rect(Rect2(831, 496, 429, 36), Color(1.0, 1.0, 1.0, 0.10), false, 1.0)
		var empty_txt := "自制仓库尚空 · 在试制工坊打造后独立存放（上限 20 枚）" if (ply_act and is_lab_mode) else ("尚未合成此舱试制 · 黑市试制制作台可消耗模块+信用点合成" if not is_lab_mode else "默认试制库为空")
		label(Vector2(831, 519), empty_txt, 11, DIM, 429)
		return
	var first := blueprint_page * WAREHOUSE_SIZE
	var installed: int = lab.blueprints.find(lab.board.design) if lab.board.grid.has(lab.board.CUSTOM) else -1
	for pos_i in range(mini(WAREHOUSE_SIZE, active_idx.size() - first)):
		var index: int = active_idx[first + pos_i]
		var spec: Dictionary = lab.blueprints[index]
		var box := blueprint_card(pos_i)
		var meta: Dictionary = Roster.starter_blueprint_meta(String(spec.get("name", ""))) if def_act else {}
		var base_col: Color = meta.get("color", GOLD if def_act else Display.IRIS)
		var bp_hov: bool = (hover == "blueprint:%d" % index)
		var color := Display.EF_YELLOW if bp_hov else (MINT if index == installed else base_col)
		chip_rect(box, color, bp_hov or index == installed, 2)
		draw_rect(Rect2(box.position.x + 6, box.position.y + 2, box.size.x - 12, 2.2), Color(color, 0.90))
		Display.module_icon(self, lab.board.CUSTOM, Vector2(box.position.x + 14.0, box.position.y + 19.0), 5.6, color)
		var prefix := "★" if def_act else ""
		var suffix := " ✓" if index == installed else ""
		var fsize := 10 if (def_act or index == installed or String(spec.name).length() >= 5) else 11
		label(box.position + Vector2(23, 23), "%s%s %dW%s" % [prefix, spec.name, spec.watts, suffix], fsize, color, box.size.x - 26)

# 说明只在内容变化时重新测宽换行，避免逐帧重复排版。
var _detail_cache := {}
var _detail_spec := {}
var _detail_view := {}

func _description_lines(value: String, size_px: int) -> PackedStringArray:
	var key := "%d/%s" % [size_px, value]
	if _detail_cache.has(key):
		return _detail_cache[key]
	var lines := PackedStringArray()
	var line := ""
	for ch in value:
		if lab.font.get_string_size(line + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > 407:
			lines.append(line)
			line = ""
		line += ch
	lines.append(line)
	if _detail_cache.size() >= 32:
		_detail_cache.clear()
	_detail_cache[key] = lines
	return lines

const UPGRADE_EFFECT := {
	"加速": "速度 ×2", "偏折": "伤害 +10% · 破盾 +20%", "分裂": "每支伤害 47%",
	"索敌": "牵引提高一阶", "扩容": "弹匣 +12", "反弹": "弹射 2 次",
	"穿甲": "额外穿透 2 个目标", "链雷": "链跃 2 跳",
	"寒霜": "寒缓延长至 3.2s", "灼烧": "灼伤 +40%", "引力": "漩涡半径 88px"
}

func inspect_card_rect() -> Rect2:
	if not lab.inside:
		return Rect2(827, 580, 435, 130)
	return Rect2(827, 536, 435, 166) if is_campaign_bench() else Rect2(827, 631, 435, 73)

func _inspect_feedback(hover: String) -> String:
	if lab.board.reason != "":
		return lab.board.reason
	if not lab.board.can_fire():
		return "电力过载 · 拆下芯片或切换增压核心后再开火"
	if hover == "predict" and not predict_is_open():
		return "解锁满 14 枚模块后开放 AI 智能预测"
	if hover == "power":
		return "自由靶场可切换无限电力"
	if lab.tip != "":
		# 兼容旧提示里附带的 HELP，避免底栏重复一整段效果。
		var tip: String = lab.tip
		var suffix := tip.get_slice("：", 1)
		if suffix.begins_with("[T"):
			tip = tip.get_slice("：", 0)
		if not tip.begins_with("[T"):
			return tip
	if lab.plan.idle > 0:
		return "有 %d 枚芯片未接通主路，右键旋转前格箭头接通" % lab.plan.idle
	if lab.plan.get("condensed", false):
		return "⚡ 超过 2 层分裂自动合束增伤"
	if not lab.plan.resonances.is_empty():
		var r: Dictionary = lab.plan.resonances[0]
		return "✦ 已激活共振【%s】 · %s" % [r.name, r.short]
	return ""

# 只从命中对象和当前电路读取模块数据。操作结果始终走独立的反馈栏。
func inspect_card_info(hover: String) -> Dictionary:
	var inner: bool = lab.inside
	var slots: Array = lab.board.gun if inner else lab.board.grid
	var slot: int = lab.selected_gun if inner else lab.selected
	var action := hover.get_slice(":", 0)
	var arg := hover.get_slice(":", 1)
	var index := int(arg) if arg.is_valid_int() else -1
	var spec: Dictionary = {}
	var part := ""
	if action == "blueprint" and index >= 0 and index < lab.blueprints.size():
		spec = lab.blueprints[index]
		part = lab.board.CUSTOM
		slot = -1
	elif action in ["fpart", "gpart", "part"] and lab.board.HELP.has(arg):
		part = arg
		inner = part in lab.board.GUN_PARTS
		slots = lab.board.gun if inner else lab.board.grid
		slot = -1
	else:
		if action == "slot" and index >= 0 and index < slots.size() and slots[index] != "":
			slot = index
		if slot >= 0 and slot < slots.size():
			part = String(slots[slot])
			if part == lab.board.CUSTOM:
				spec = lab.board.design

	var info := {
		"part": part, "slot": slot, "is_upgraded": false, "watts": 0, "spec": spec,
		"header": "改装指引", "status": "等待装入", "color": MINT,
		"effect": "点击枪械配件装入对应部位，或拖到指定槽位。" if inner else "点击库存芯片沿主路串联，或拖到指定槽位。右键旋转箭头。",
		"bonus": "", "footer": _inspect_feedback(hover),
		"warning": lab.board.reason != "" or not lab.board.can_fire()
	}
	if not spec.is_empty():
		if _detail_spec != spec:
			_detail_spec = spec.duplicate(true)
			_detail_view = NlForge.describe_spec(spec)
		var d := _detail_view
		info.header = "%s · %dW" % [d.name, d.watts]
		info.watts = d.watts
		info.color = GOLD if d.single_use else Display.IRIS
		info.status = d.rarity
		info.effect = d.chain_text + "\n" + d.effect_text
		info.bonus = d.usage
		return info
	if not lab.board.HELP.has(part):
		if part == "枪械":
			info.header = "星弧 · 整枪改装"
			info.status = "枪械核心"
			info.effect = "点击枪械核心或按 Q 进入整枪层，配置枪口、弹匣、顶针与枪管。"
		return info

	var count := slots.count(part)
	var extra := int(lab.board.EXTRA.get(part, 0))
	var laser_seek: bool = part == "索敌" and lab.plan.laser
	var upgraded: bool = slot >= 0 and lab.board.upgraded(inner, slot)
	var watts := int(lab.board.COST[part]) + (extra if upgraded and not laser_seek else 0)
	info.color = _chip_accent(part, inner)
	info.watts = watts
	info.is_upgraded = upgraded
	info.header = "%s · Ⅱ级 · 总功耗 %dW" % [part, watts] if upgraded else "%s · %dW · T%d" % [part, watts, lab.board.MODULE_TIER[part]]
	info.effect = lab.board.HELP[part]
	if laser_seek:
		info.effect += " 激光自带强化，1 枚 340px（+12%伤），2 枚 460px（+24%伤，穿透瞬转锁）。"
	elif part == "偏折":
		info.effect += " 侧击 +14/28/40%，最多强化两枚。"

	var bonuses := PackedStringArray()
	if upgraded:
		bonuses.append("Ⅱ级 · " + String(UPGRADE_EFFECT[part]))
	var stacks := int(lab.plan.stack_counts.get(part, 0))
	var mastered: bool = stacks >= 3 or (part == "索敌" and int(lab.plan.seek) >= 3)
	if mastered:
		var mastery: Dictionary = lab.board.STACK_MASTERIES[part]
		bonuses.append("★ 满叠专精【%s】%s" % [mastery.name, mastery.short])
	elif stacks == 2 or (laser_seek and stacks == 1):
		bonuses.append("×2 叠层强化 · 再装 1 枚激活【%s】" % lab.board.STACK_MASTERIES[part].name)
	var unlocked: bool = lab.board.is_unlocked(part)
	var available: int = lab.board.available(part)
	var resonance := ""
	if slot < 0 and unlocked and available > 0 and inner == lab.inside and count < (1 if inner else lab.board.MAX_SAME_MODULE):
		_refresh_res_hints()
		resonance = String(res_hint_cache.get(part, ""))
		if resonance != "":
			bonuses.append("✦ 装入触发【%s】" % resonance)
	info.bonus = " · ".join(bonuses)
	if not unlocked:
		info.status = "🔒 待解锁"
	elif mastered:
		info.status = "★ 满叠质变"
	elif resonance != "":
		info.status = "✦ 可触发共振"
	elif count > 0:
		info.status = "✓ 已装 ×%d" % count
	elif available <= 0:
		info.status = "未获取"
	elif extra > 0 and not laser_seek:
		info.status = "可升级 +%dW" % extra
	else:
		info.status = "可用 ×%d" % available
	return info

func _inspect_lines(text: String, size_px: int) -> PackedStringArray:
	var lines := PackedStringArray()
	for paragraph in text.split("\n", false):
		lines.append_array(_description_lines(paragraph, size_px))
	return lines

func inspect_layout(info: Dictionary) -> Dictionary:
	var box := inspect_card_rect()
	var compact := box.size.y < 80.0
	var size_px := 11 if compact else (13 if lab.inside else 12)
	var top := 19.0 if compact else 32.0
	var bottom := box.size.y - (17.0 if compact else 28.0)
	var effect: PackedStringArray
	var bonus: PackedStringArray
	var step: int
	while true:
		effect = _inspect_lines(info.effect, size_px)
		bonus = _inspect_lines(info.bonus, size_px)
		step = size_px + (1 if compact else 3)
		if (effect.size() + bonus.size()) * step <= bottom - top or size_px <= 8:
			break
		size_px -= 1
	return {"effect": effect, "bonus": bonus, "size_px": size_px, "step": step, "top": top, "bottom": bottom}

func _inspect_label(text: String, p: Vector2, width: int, size_px: int, color: Color) -> void:
	var value := text.replace("\n", " ")
	while size_px > 10 and lab.font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
		size_px -= 1
	if lab.font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
		var lines := _description_lines(value, size_px)
		value = lines[0]
		while value.length() > 0 and lab.font.get_string_size(value + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
			value = value.left(-1)
		value += "…"
	label(p, value, size_px, color)

func _draw_inspect_card(hover: String) -> void:
	var info := inspect_card_info(hover)
	var rect := inspect_card_rect()
	var layout := inspect_layout(info)
	var compact := rect.size.y < 80.0
	var col: Color = info.color
	# B 润暗房护眼雾钛芯片检视卡：柔象牙正文 + 香槟金满叠/强化行，改装久看不刺眼
	Display.porcelain_card(self, rect, col)
	var head_y := rect.position.y + (10.0 if compact else 16.0)
	Display.module_icon(self, info.part if info.part != "" else "枪口", Vector2(849, head_y), 5.5 if compact else 7.0, col)
	_inspect_label(info.header, Vector2(865, head_y + 5), 264, 12 if compact else 14, Display.INK_SLATE)
	var badge_h := 16.0 if compact else 21.0
	var badge := Rect2(1139, head_y - badge_h * 0.5, 111, badge_h)
	draw_rect(badge, Display.SURFACE_SUB)
	draw_rect(badge, Color(col, 0.55), false, 1.0)
	label(Vector2(badge.position.x, head_y + 4), info.status, 10 if compact else 11, col, badge.size.x)
	var y: float = rect.position.y + layout.top + layout.size_px
	for line in layout.effect:
		label(Vector2(841, y), line, layout.size_px, Display.READ_BODY)
		y += layout.step
	var bonus_y: float = rect.position.y + layout.bottom - layout.bonus.size() * layout.step + layout.size_px
	for line in layout.bonus:
		label(Vector2(841, bonus_y), line, layout.size_px, Display.CHAMPAGNE_INK)
		bonus_y += layout.step
	var sep: float = rect.position.y + layout.bottom + (1 if compact else 3)
	draw_line(Vector2(841, sep), Vector2(1248, sep), Display.PORCELAIN_BORDER, 1.0)
	_inspect_label(info.footer, Vector2(841, rect.end.y - (5 if compact else 9)), 407, 10 if compact else 11, Display.RED if info.warning else Display.INK_MUTED)

func power_box() -> Rect2:
	return Rect2(1095, 10, 155, 46)

func is_campaign_bench() -> bool:
	return lab.get("phase") == "intermission"

func layer_tab(inner: bool) -> Rect2:
	return Rect2(960 if inner else 827, 14, 128, 36)

func button(i: int) -> Rect2:
	if not lab.inside:
		if is_campaign_bench():
			return Rect2(831 + i * 145, 540, 139, 32)
		return Rect2(831 + i * 86, 540, 82, 32)
	if is_campaign_bench():
		return Rect2(831 + i * 145, 480, 138, 38)
	return Rect2(835+i%2*212,481+(i/2)*48,200,40)

func parts() -> Array:
	return lab.board.GUN_PARTS if lab.inside else lab.board.FLIGHT_PARTS

func predict_is_open() -> bool:
	if lab.has_method("is_predict_unlocked"):
		return bool(lab.is_predict_unlocked())
	return true

func actions() -> Dictionary:
	if is_campaign_bench():
		var part_sel: String = lab.board.gun[lab.selected_gun] if lab.inside else lab.board.grid[lab.selected]
		var can_up: bool = lab.board.EXTRA.has(part_sel) and not (part_sel == "索敌" and lab.plan.laser)
		var up_lbl := "升级芯片 U"
		if can_up:
			var plus: int = lab.board.EXTRA[part_sel]
			up_lbl = ("降级 -%dW" if lab.board.upgraded(lab.inside, lab.selected_gun if lab.inside else lab.selected) else "升级 +%dW") % plus
		return {"upgrade": up_lbl, "remove": "拆下芯片 X", "clear": "清空重搭"}
	var pred_lbl := "G   智能预测"
	if predict_is_open() and lab.has_method("current_predict_goal"):
		pred_lbl = "G " + lab.board.goal_label(String(lab.current_predict_goal()))
	elif not predict_is_open():
		var cnt: int = int(lab.unlocked_module_count()) if lab.has_method("unlocked_module_count") else 0
		pred_lbl = "🔒 预测 (%d/14)" % cnt
	if lab.inside:
		return {"remove":"X   快拆","predict":pred_lbl,"back":"Q   返回弹道板","clear":"清空整枪"}
	return {"remove":"X 快拆","rotate":"R 旋转","predict":"G 预测" if predict_is_open() else "🔒 G 预测","clear":"清空重搭"}

func _single_weapon_mode() -> bool:
	return lab.has_method("single_weapon_mode") and bool(lab.single_weapon_mode())

func action_at(p: Vector2) -> String:
	if not _single_weapon_mode():
		var w_count := 3 if lab.has_method("pilot_button") else 2
		for index in w_count:
			if lab.weapon_button(index).has_point(p):
				return "weapon:"+str(index)
	if layer_tab(false).has_point(p):
		return "tab:outer"
	if layer_tab(true).has_point(p):
		return "tab:inner"
	if not is_campaign_bench() and power_box().has_point(p):
		return "power"
	if not lab.inside:
		if warehouse_tab_rect("default").has_point(p):
			return "bp:room_default"
		if warehouse_tab_rect("player").has_point(p):
			return "bp:room_player"
		var active_idx := _active_warehouse_indices()
		var pages := maxi(1, ceili(float(active_idx.size()) / WAREHOUSE_SIZE))
		blueprint_page = clampi(blueprint_page, 0, pages - 1)
		if pages > 1:
			if blueprint_arrow(false).has_point(p):
				return "bp:prev"
			if blueprint_arrow(true).has_point(p):
				return "bp:next"
		for i in WAREHOUSE_SIZE:
			var pos_idx := blueprint_page * WAREHOUSE_SIZE + i
			if pos_idx < active_idx.size() and blueprint_card(i).has_point(p):
				return "blueprint:%d" % active_idx[pos_idx]
	if lab.inside:
		for i in 3:
			if core_box(i).has_point(p):
				return "core:"+str(i)
	if not is_campaign_bench() and upgrade_box().has_point(p):
		return "upgrade"
	for i in 12:
		if cell_box(i).has_point(p):
			return "slot:"+str(i)
	for i in parts().size():
		if shelf(i).has_point(p):
			return ("gpart:" if lab.inside else "fpart:") + parts()[i]
	var act_keys := actions().keys()
	for i in act_keys.size():
		if button(i).has_point(p):
			return act_keys[i]
	return ""

func label(p: Vector2, s: String, sz: int, color: Color, w: float=-1) -> void:
	draw_string(lab.font,p,s,HORIZONTAL_ALIGNMENT_CENTER if w>0 else HORIZONTAL_ALIGNMENT_LEFT,w,sz,color)

func chip_rect(box: Rect2, accent: Color, selected: bool, radius:=2) -> void:
	var fill := Color("2A271A") if (selected and accent == GOLD) else (Color(accent, 0.16) if selected else Color("1C1C1F"))
	var border := Display.EF_YELLOW if (selected and accent == GOLD) else (Color(accent, 0.88) if selected else Color(accent, 0.34))
	Display.rounded_box(self, box, fill, border, mini(radius, 3), 1.4 if selected else 1.0, false)
	if selected:
		Display.brackets(self, box, Display.EF_YELLOW if accent == GOLD else accent, 7.0, 1.8)

func draw_layer_tabs() -> void:
	var hover := action_at(get_global_mouse_position())
	for inner in [false, true]:
		var r := layer_tab(inner)
		var active: bool = (lab.inside == inner)
		var hov: bool = (hover == ("tab:inner" if inner else "tab:outer"))
		var fg := Display.ef_button(self, r, hov, active, "tab", Display.EF_YELLOW, 0.0)
		label(r.position + Vector2(0, 23), "② 整枪改装 Q" if inner else "① 弹道电路", 13, fg, r.size.x)

func draw_grid() -> void:
	draw_layer_tabs()
	draw_rect(Rect2(827,59,435,28), Display.FIELD)
	draw_rect(Rect2(827,59,435,28), Display.GRID, false, 1.0)
	var top_cond: bool = lab.plan.get("condensed", false)
	var sep := " · " if top_cond else "  ·  "
	if lab.plan.laser:
		label(Vector2(839,78),"专属光束 · 蓄能 %.1fs%s射程 %dpx%s初始 %d 束" % [lab.plan.charge,sep,roundi(lab.plan.reach),sep,lab.plan.rays.size()*(2 if lab.plan.tone=="dual" else 1)],12,MINT)
	else:
		label(Vector2(839,78),"每次齐射 %d 发%s射速 %.2fs%s射程 %dpx" % [
		lab.plan.rays.size()*(2 if lab.plan.tone=="dual" else 1),sep,lab.plan.interval,sep,roundi(lab.plan.reach)],12,MINT)
	if top_cond:
		Display.pill(self, Rect2(1176, 62, 82, 22), Color(GOLD, 0.16), Color(GOLD, 0.78))
		label(Vector2(1176, 77), "⚡ 过载合束", 11, GOLD, 82)
	Display.rounded_box(self,Rect2(827,97,435,241),DARK,Display.BORDER,8,1.2,true)
	var board = lab.board
	var next_open: int = board.next_open_flight_slot(lab.selected)
	var dragging: bool = is_dragging() and not bool(drag.get("inside", false))
	var hover_slot: int = slot_at(drag.pos) if dragging else -1
	for i in 12:
		var p := cell(i)
		var target: int = board.next_slot(i)
		if target>=0 and board.grid[target]!="":
			var v := p.direction_to(cell(target))
			var pad := Vector2(40,31)
			var tail := p+v*pad
			var head := cell(target)-v*pad
			var active_link: bool = i in lab.plan.path
			var col := MINT if active_link else Color("34495C")
			draw_line(tail,head,Color(col,0.16 if active_link else 0.08),7.5,true)
			draw_line(tail,head,col,2.2 if active_link else 1.5,true)
			draw_circle(tail,2.6,col)
			if active_link:
				var pulse := tail.lerp(head,fposmod(lab.elapsed*1.6,1.0))
				draw_circle(pulse,4.5,Color(Display.CYAN,0.28))
				draw_circle(pulse,2.3,TEXT)
			draw_colored_polygon(PackedVector2Array([head,head-v*8+v.orthogonal()*4.2,head-v*8-v.orthogonal()*4.2]),col)
	for i in 12:
		var p := cell(i)
		var box := cell_box(i)
		var kind: String = board.grid[i]
		var is_custom: bool = (kind == board.CUSTOM)
		if is_custom:
			kind = board.design.name
		var k: int = lab.plan.timing.get(i,-1)
		var color := MINT if k>=0 else DIM
		if i==0 or k==0:
			color = GOLD
		elif is_custom and k>=0:
			color = Display.IRIS
		if k>0 and lab.plan.laser and lab.beam_time>0 and k<=lab.beam.stage_reached:
			color = Display.CYAN
		elif k>0 and lab.shot_clock>=k*board.INTERVAL and lab.shot_clock<(k+1)*board.INTERVAL:
			color = Display.CYAN
		var selected: bool = i==lab.selected
		var is_next_open: bool = (kind == "" and i == next_open)
		var is_drag_origin: bool = dragging and String(drag.kind) == "slot" and i == int(drag.from_slot)
		var is_drop_hover: bool = dragging and hover_slot == i and can_drop_on_slot(drag, i)
		if kind == "" and not selected and not is_next_open and not dragging:
			# 远端未用空槽降噪淡化，让新手一眼聚焦在当前的连招路径上！
			draw_rect(box, Color("161618", 0.65))
			draw_rect(box, Color(1.0, 1.0, 1.0, 0.07), false, 1.0)
			draw_rect(Rect2(p.x - 1.5, p.y - 1.5, 3.0, 3.0), Color(1.0, 1.0, 1.0, 0.22))
			continue
		if kind == "" and dragging and not is_drop_hover and not selected and not is_next_open:
			Display.rounded_box(self, box, Color(MINT, 0.06), Color(MINT, 0.42), 6, 1.1, false)
			label(p + Vector2(-40, 6), "+", 16, Color(MINT, 0.60), 80)
			continue
		var box_col: Color = Display.EF_YELLOW if is_drop_hover else (Display.EF_YELLOW if (selected or is_next_open) and kind == "" else (Color(color, 0.32) if is_drag_origin else (color if kind != "" else Color("58585C"))))
		chip_rect(box, box_col, selected or is_next_open or is_drop_hover, 2)
		if is_drop_hover:
			var drop_tag := ("互换" if kind != "" else "移入") if String(drag.kind) == "slot" else ("替换" if kind != "" else "放入")
			if String(drag.kind) == "fpart" and board.would_trigger_new_resonance(false, i, String(drag.part)) != "":
				drop_tag = "✦共振"
			Display.pill(self, Rect2(box.position.x + 14, box.position.y - 10, 52, 16), Display.EF_YELLOW, Display.EF_YELLOW)
			label(Vector2(box.position.x + 14, box.position.y + 2), drop_tag, 10, Display.INK_DARK, 52)
		var raw_part: String = board.grid[i]
		var stack_n: int = int(lab.plan.get("stack_counts", {}).get(raw_part, 0))
		var is_mastered: bool = k >= 0 and (stack_n >= 3 or (raw_part == "索敌" and int(lab.plan.get("seek", 0)) >= 3))
		if kind!="" and i>0:
			var top_bar_col: Color = GOLD if is_mastered else color
			draw_rect(Rect2(box.position.x+8,box.position.y+2,box.size.x-16,2.6 if is_mastered else 2.2),Color(top_bar_col,0.22 if is_drag_origin else (0.92 if is_mastered else (0.65 if k>=0 else 0.25))))
			if k > 0:
				draw_circle(box.position+Vector2(10,10),6.5,Color(color,0.10 if is_drag_origin else 0.20))
				label(box.position+Vector2(4,14),str(k),10,Color(color,0.35 if is_drag_origin else 1.0),12)
			if is_mastered and not is_drag_origin:
				Display.pill(self, Rect2(box.end.x - 24, box.position.y + 4, 21, 13), Display.SURFACE_WARM, Color(Display.EF_YELLOW, 0.88))
				label(Vector2(box.end.x - 24, box.position.y + 14), "★%d" % maxi(stack_n, 3 if raw_part == "索敌" else stack_n), 9, Display.EF_YELLOW, 21)
		if kind == "":
			label(p + Vector2(-40, -2), "+", 18, Display.CYAN if is_drop_hover else MINT, 80)
			label(p + Vector2(-40, 19), "松手放入" if is_drop_hover else ("点下方装入" if is_next_open else "已选空槽"), 10, Color(Display.CYAN if is_drop_hover else MINT, 0.88), 80)
			continue
		if i==0:
			Display.module_icon(self, "枪口", p + Vector2(0, -13), 7.5, color)
			label(p+Vector2(-40,9),"枪口",14,color,80)
			label(p+Vector2(-40,23),"发射起点",10,Color(GOLD,0.82),80)
			continue
		var boosted: bool = board.upgraded(false,i) or (kind=="索敌" and lab.plan.laser)
		if boosted:
			kind += "Ⅱ"
			if not is_mastered:
				draw_circle(box.position+Vector2(box.size.x-8,9),2.8,Color(GOLD, 0.35 if is_drag_origin else 1.0))
		var t_col: Color = Color(color, 0.35) if is_drag_origin else color
		var icon_key: String = lab.board.CUSTOM if is_custom else raw_part
		Display.module_icon(self, icon_key, p + Vector2(0, -13), 7.4, t_col, 0.40 if is_drag_origin else 1.0)
		label(p+Vector2(-40,9),kind,12 if kind.length()>=5 else 13,t_col,80)
		var sub := board.ARROW[board.dirs[i]] as String
		if is_drag_origin:
			sub = "拖动中…"
		elif k>0:
			sub = "第%d步 %s" % [k, sub]
		elif k==0:
			var full_charge_only: bool = bool(lab.plan.laser) and (board.grid[i] in ["命散", "爆炸"])
			sub = ("满蓄 " if full_charge_only else "常驻 ")+sub
		elif kind!="":
			sub = "未连通 "+sub
		label(p+Vector2(-40,23),sub,10,Color(t_col,0.88),80)

func core_box(i: int) -> Rect2:
	return Rect2(128+190*i,454,178,67)

func upgrade_box() -> Rect2:
	return Rect2(1050,594,196,36) if lab.inside else button(4)

var last_plan := {}
var sketch := []
var paths := []
var bounds := Rect2()
var res_hint_cache := {}
var res_hint_sig := -1

func _refresh_res_hints() -> void:
	# 即使槽位未动，拾取、解锁或变更供电也会影响可装入的共振。
	var sig := hash([lab.board.model, lab.plan.laser, lab.board.grid, lab.board.gun, lab.board.dirs,
		lab.board.boosted, lab.board.design, lab.board.owned, lab.board.unlocked_set, lab.board.limit(),
		lab.board.unlimited, lab.inside, lab.selected_gun if lab.inside else lab.selected])
	if sig == res_hint_sig:
		return
	res_hint_sig = sig
	res_hint_cache.clear()
	var slot_i: int = lab.selected_gun if lab.inside else lab.board.next_open_flight_slot(lab.selected)
	for p in parts():
		var p_s := String(p)
		var target_s := slot_i
		if lab.inside:
			var g_idx: int = lab.board.GUN_PARTS.find(p_s)
			if g_idx >= 0:
				var bs := (g_idx / 3) * 3
				var em: int = lab.board.gun.find("", bs)
				target_s = em if (em >= bs and em < bs + 3) else bs
		var rn: String = lab.board.would_trigger_new_resonance(lab.inside, target_s, p_s)
		if rn != "":
			res_hint_cache[p_s] = rn

# 通用实时迷你弹道示波器（复用缓存的 sketch_gun 数据，支持回合整备页外层弹道板即时可视化预览！）
func draw_mini_preview(c: CanvasItem, vp: Rect2, spec: Dictionary, t_now: float) -> void:
	sketch_gun(spec)
	Display.rounded_box(c, vp, Display.BASE, Color(Display.BORDER_STRONG, 0.85), 2, 1.0)
	Display.grid(c, vp.grow(-2), 20)
	var b_size: Vector2 = bounds.size
	var z := minf(1.5, minf((vp.size.x - 36.0) / maxf(b_size.x, 1.0), (vp.size.y - 24.0) / maxf(b_size.y, 1.0)))
	var shift := vp.get_center() - bounds.get_center() * z
	var p := Vector2(199, 361) * z + shift
	if spec.laser:
		Display.beam(c, paths, [], clampf(3.6 / maxf(0.2, z), 5.0, 14.0), t_now, shift, z)
		p.x -= 8.0
	else:
		var pulse_phase := fposmod(t_now * 1.4, 1.0)
		var n_seg := sketch.size()
		for si in n_seg:
			var pair = sketch[si]
			var col: Color = lab.Fusion.COLORS.get(pair[2], GOLD if spec.star else MINT)
			var a_pt: Vector2 = pair[0] * z + shift
			var b_pt: Vector2 = pair[1] * z + shift
			c.draw_line(a_pt, b_pt, Color(col, 0.24), 4.0, true)
			c.draw_line(a_pt, b_pt, col, 1.7, true)
			if pair[3]:
				c.draw_circle(b_pt, 2.6, TEXT)
		if n_seg > 0:
			var hi_i := mini(n_seg - 1, int(pulse_phase * float(n_seg)))
			var hp_pt: Vector2 = sketch[hi_i][1] * z + shift
			Display.glow(c, hp_pt, 6.0, Display.CYAN)
			c.draw_circle(hp_pt, 3.0, Color.WHITE)
	Display.glow(c, p, 5.0, MINT)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(9, 0), p + Vector2(-6, -5), p - Vector2(3, 0), p + Vector2(-6, 5)]), TEXT)
	c.draw_string(lab.font, Vector2(vp.position.x + 8, vp.position.y + 15), "⚡ 实时弹道预览（改芯即变）", HORIZONTAL_ALIGNMENT_LEFT, vp.size.x - 16, 10, Display.CYAN)

# 枪械改装时用独立弹丸实例计算无目标的出膛轨迹。只在配置改变后重建。
func sketch_gun(spec:Dictionary) -> void:
	if last_plan==spec:
		return
	last_plan = spec
	sketch.clear()
	paths = []
	var o := Vector2(199,361)
	bounds = Rect2(o,Vector2.ZERO)
	if spec.laser:
		var beam := preload("res://scripts/beam.gd").new()
		beam.trace(spec,o,Vector2.RIGHT,1.0,[],[],lab.FIELD,true)
		paths = beam.paths
		for path in paths:
			for p in path.points:
				bounds = bounds.expand(p)
	else:
		var sim = preload("res://scripts/lab.gd").new()
		sim.simulation = true
		sim.board = lab.board.copy_board()
		sim.plan = spec
		sim.reset_lab()
		sim.hp.fill(0.0)
		sim.fire()
		for i in 36:
			sim.advance_shots(1.0/60)
			for b in sim.shots:
				bounds = bounds.expand(b.p)
				if not b.trail.is_empty():
					sketch.append([b.trail[-1],b.p,b.tone,i==35])
		sim.free()

func draw_sketch(spec:Dictionary) -> void:
	sketch_gun(spec)
	var vp := Rect2(124,196,570,152)
	Display.grid(self,vp,28)
	var z := minf(2.0,minf(472.0/maxf(bounds.size.x,1),128.0/maxf(bounds.size.y,1)))
	var shift := Vector2(409,272)-bounds.get_center()*z
	var p := Vector2(199,361)*z+shift
	if spec.laser:
		Display.beam(self,paths,[],clampf(4.8/z,8,26),lab.elapsed,shift,z)
		p.x -= 12
	else:
		var pulse_ph := fposmod(lab.elapsed * 1.4, 1.0)
		var seg_n := sketch.size()
		for si in seg_n:
			var pair = sketch[si]
			var col:Color = lab.Fusion.COLORS.get(pair[2],GOLD if spec.star else MINT)
			draw_line(pair[0]*z+shift,pair[1]*z+shift,Color(col,0.22),5.0,true)
			draw_line(pair[0]*z+shift,pair[1]*z+shift,col,2.1,true)
			if pair[3]:
				Display.glow(self,pair[1]*z+shift,4.0,col)
				draw_circle(pair[1]*z+shift,3.2,TEXT)
		if seg_n > 0:
			var pi := mini(seg_n - 1, int(pulse_ph * float(seg_n)))
			var pp: Vector2 = sketch[pi][1] * z + shift
			Display.glow(self, pp, 6.5, Display.CYAN)
			draw_circle(pp, 3.2, Color.WHITE)
	Display.glow(self,p,7.0,MINT)
	draw_colored_polygon(PackedVector2Array([p+Vector2(13,0),p+Vector2(-9,-8),p-Vector2(5,0),p+Vector2(-9,8)]),TEXT)

func _gun_archetype_badge(spec: Dictionary) -> Array:
	var g: Array = lab.board.gun
	if spec.laser:
		return ["✦ 专属折射光束", Display.CYAN]
	if g.has("扇射") and g.has("并排"):
		return ["✦ 广域齐射风暴", Display.GOLD]
	if g.has("慢射") and (g.has("暴击") or g.has("首击")):
		return ["✦ 重炮会心狙击", Color("FF7184")]
	if g.has("速射") and (g.has("扇射") or g.has("并排")):
		return ["✦ 高频弹幕压制", Display.IRIS]
	if g.has("暴击") or g.has("穿透"):
		return ["✦ 穿甲暴击特化", GOLD]
	if g.has("扩容") or g.has("快换"):
		return ["✦ 轻快续航构型", MINT]
	return ["标准制式枪械", DIM]

func draw_specs() -> void:
	var spec: Dictionary = lab.plan
	var card := Rect2(93,134,633,438)
	Display.ef_panel(self, card, Display.EF_YELLOW, false, 108.0, Display.PANEL, 8.0)
	label(Vector2(124,173),lab.Circuit.GUN_NAMES[lab.board.model]+("  |  专属光路" if spec.laser else "  |  实弹枪械"),20,Display.INK_SLATE)
	var arch: Array = _gun_archetype_badge(spec)
	var acol: Color = arch[1]
	draw_rect(Rect2(336, 151, 146, 26), Color("242427"))
	draw_rect(Rect2(336, 151, 146, 26), Color(acol, 0.72), false, 1.0)
	draw_rect(Rect2(336, 151, 3.0, 26), acol)
	label(Vector2(336, 169), String(arch[0]), 12, acol, 146)
	draw_sketch(spec)
	var base_cap: int = 12 if lab.board.model == 1 else 8
	var base_int: float = 0.35 if lab.board.model == 1 else 0.43
	var cap_txt := ("%d → %d 发" % [base_cap, spec.capacity]) if spec.capacity != base_cap else ("%d 发" % spec.capacity)
	var int_txt := ("%.1f s/匣" % (spec.capacity*lab.Circuit.SECONDS_PER_ROUND/maxf(1.0,float(spec.cost)))) if spec.laser else (("%.2f→%.2fs" % [base_int, spec.interval]) if absf(float(spec.interval) - base_int) > 0.01 else ("%.2f s" % spec.interval))
	var kpis := [
		["弹匣容量", cap_txt, MINT if spec.capacity > base_cap else TEXT],
		["续航 / 射速", int_txt, Display.CYAN if (not spec.laser and float(spec.interval) < base_int) else MINT],
		["换弹耗时", "%.2f s" % spec.reload, Display.EF_YELLOW],
		["基准 / 暴击", ("%.1f/s" % spec.dps if spec.laser else "%d伤" % roundi(spec.damage)) + (" · 25%暴" if float(spec.get("crit_chance", 0.0)) > 0.0 else ""), Display.EF_YELLOW if float(spec.get("crit_chance", 0.0)) > 0.0 else Display.CYAN]
	]
	for k in 4:
		var tile := Rect2(124+k*145,358,136,44)
		Display.ef_panel(self, tile, kpis[k][2], false, 32.0, Display.SURFACE_ELEV)
		label(tile.position+Vector2(10,17),kpis[k][0],11,DIM)
		label(tile.position+Vector2(10,36),kpis[k][1],14,kpis[k][2])
	var ammo_type := "光头 %d px/s" % (spec.speed*lab.Circuit.HEAD_SCALE) if spec.laser else "初速 %d px/s" % spec.speed
	var ray_n: int = spec.rays.size() * (2 if spec.tone == "dual" else 1)
	var extra_laser := ""
	if spec.laser and spec.tone == "dual":
		extra_laser = "收束直融紫光（反弹+35%）" if spec.get("focused", false) else "红蓝重合即融紫光（反弹+35%）"
	else:
		extra_laser = "持续穿透" if spec.tone != "" else "穿透 %d 次" % spec.pierce
	label(Vector2(126,424),"%s | 齐射 ×%d | %s" % [ammo_type, ray_n, extra_laser],12 if spec.laser and spec.tone == "dual" else 13,MINT)
	label(Vector2(126,447),"电源核心 (C)",13,Display.EF_YELLOW)
	for i in 3:
		var box := core_box(i)
		var active: bool = lab.board.core==i
		var c := Display.EF_YELLOW if active else DIM
		chip_rect(box,c,active,2)
		label(box.position+Vector2(0,22),"%s   %d W" % [lab.board.CORE_NAMES[i],lab.board.WATTS[i]],15,c,178)
		label(box.position+Vector2(0,41),lab.board.CORE_SHORT[i],11,TEXT if active else DIM,178)
		var bar := Rect2(box.position+Vector2(18,54),Vector2(142,4))
		draw_rect(bar,Display.GRID)
		draw_rect(Rect2(bar.position,Vector2(bar.size.x*(float(lab.board.WATTS[i])/float(lab.board.WATTS[1])),bar.size.y)),Display.EF_YELLOW if active else Color("4A4A4E"))

func draw_gun() -> void:
	draw_specs()
	draw_layer_tabs()
	Display.pill(self,Rect2(827,59,435,28),Color("1B1810"),Color(GOLD,0.45))
	var limits := "已装 %d / %d 件 · 每部位限 %d 件 · 互斥：扇射/并排 · 速射/慢射 · 首击/尾弹" % [
		lab.board.gun_count(), lab.board.MAX_GUN_PARTS, lab.board.MAX_PER_GUN_SECTION]
	label(Vector2(827, 78), limits, 11, GOLD, 435)
	Display.rounded_box(self,Rect2(827,93,435,237),DARK,Display.BORDER,8,1.2,true)
	var sec_cols := [MINT, GOLD, Display.IRIS, Display.CYAN]
	var sec_subs := ["枪口·弹型", "弹匣·续航", "顶针·节拍", "枪管·特效"]
	var dragging_g: bool = is_dragging() and bool(drag.get("inside", false))
	var hover_g: int = slot_at(drag.pos) if dragging_g else -1
	for i in 12:
		var p := cell(i)
		var box := cell_box(i)
		var part: String = lab.board.gun[i]
		var sec_i: int = i / 3
		var scol: Color = sec_cols[sec_i]
		var selected: bool = i==lab.selected_gun
		var is_orig_g: bool = dragging_g and String(drag.kind) == "slot" and i == int(drag.from_slot)
		var can_drop_g: bool = dragging_g and can_drop_on_slot(drag, i)
		var is_hov_g: bool = can_drop_g and hover_g == i
		var c := Display.CYAN if is_hov_g else (GOLD if selected else (scol if (part != "" or can_drop_g) else DIM))
		if is_orig_g:
			c = Color(c, 0.35)
		elif dragging_g and not can_drop_g:
			c = Color(DIM, 0.35)
		chip_rect(box, c, selected or is_hov_g, 6)
		if is_hov_g:
			var gtag := ("互换" if part != "" else "移入") if String(drag.kind) == "slot" else ("替换" if part != "" else "放入")
			Display.pill(self, Rect2(box.position.x + 28, box.position.y - 9, 50, 15), Color("071A26", 0.96), Display.CYAN)
			label(Vector2(box.position.x + 28, box.position.y + 2), gtag, 10, Display.CYAN, 50)
		if i%3==0:
			draw_circle(Vector2(834, p.y), 3.0, scol)
			label(Vector2(842, p.y - 2), lab.board.SECTIONS[sec_i], 13, scol)
			label(Vector2(842, p.y + 14), sec_subs[sec_i].get_slice("·", 1), 10, DIM)
		if part=="":
			label(p+Vector2(-53,6),"松手装入" if is_hov_g else "+",12 if is_hov_g else 18,c if (selected or can_drop_g) else Color("485C72"),106)
		else:
			var level: bool = lab.board.upgraded(true,i)
			var ic_c := Vector2(box.position.x + 20.0, p.y)
			draw_circle(ic_c, 12.0, Color(c, 0.12 if not is_orig_g else 0.05))
			Display.module_icon(self, part, ic_c, 7.6, c, 0.35 if is_orig_g else 1.0)
			label(Vector2(box.position.x + 36.0, p.y - 1.0), part + ("Ⅱ" if level else ""), 14, c, 64.0)
			var cost: int = lab.board.COST[part]+(lab.board.EXTRA[part] if level else 0)
			label(Vector2(box.position.x + 36.0, p.y + 16.0), "拖动中…" if is_orig_g else ("%d W" % cost), 11, Color(TEXT, 0.35) if is_orig_g else TEXT, 64.0)

func _draw() -> void:
	draw_rect(Rect2(808,0,472,720),Display.PANEL)
	draw_line(Vector2(808,0),Vector2(808,720),Display.BORDER,1.6)
	var hover := action_at(get_global_mouse_position())
	if lab.inside:
		draw_gun()
	else:
		draw_grid()
	var title := "弹道模块（共 %d 种 · 同款最多装 %d 枚 · 点击/拖拽装入）" % [lab.board.FLIGHT_PARTS.size(), lab.board.MAX_SAME_MODULE]
	if lab.inside:
		title = "枪械配件（点击或拖拽装入对应部位）"
	label(Vector2(835, 361 if lab.inside else 349), title, 11 if not lab.inside else 12, DIM)
	_refresh_res_hints()
	var in_tut_bench: bool = (lab.get("return_to_tutorial") == true) and not lab.inside
	var tut_pick := ""
	if in_tut_bench:
		if lab.board.available("分裂") > 0 and not lab.board.grid.has("分裂"):
			tut_pick = "分裂"
		elif lab.board.available("索敌") > 0 and not lab.board.grid.has("索敌"):
			tut_pick = "索敌"
	var sec_cols_s := [MINT, GOLD, Display.IRIS, Display.CYAN]
	for i in parts().size():
		var part: String = parts()[i]
		var unlocked: bool = lab.board.is_unlocked(part)
		var tier: int = int(lab.board.MODULE_TIER.get(part, 1))
		var left: int = lab.board.available(part)
		var equipped: int = lab.board.gun.count(part) if lab.inside else lab.board.grid.count(part)
		var cap_n: int = 1 if lab.inside else lab.board.MAX_SAME_MODULE
		var at_cap: bool = equipped >= cap_n
		var usable: bool = unlocked and ((equipped > 0) if lab.inside else (left > 0 and not at_cap))
		var res_new: String = String(res_hint_cache.get(part, ""))
		var is_tut_hi := (tut_pick != "" and part == tut_pick and usable)
		var tut_dimmed := in_tut_bench and not (part in ["加速", "分裂", "索敌"])
		var box := shelf(i)
		var cat_col: Color = sec_cols_s[i / 3] if lab.inside else (GOLD if tier == 3 else (Display.IRIS if tier == 2 else MINT))
		var color := cat_col if (usable or (lab.inside and unlocked and left > 0)) else Color("495C6E")
		if tut_dimmed:
			draw_rect(box, Color("141416", 0.72))
			draw_rect(box, Color(1.0, 1.0, 1.0, 0.06), false, 1.0)
			Display.module_icon(self, part, box.position + Vector2(12.0, 12.0), 4.6, Color("505054"), 0.38)
			label(box.position + Vector2(21.0, 15.5), part, 10, Color("505054"))
			label(box.position + Vector2(0.0, 29.5), "正式局", 9, Color("444448"), box.size.x)
			continue
		var pulse_border := is_tut_hi or (res_new != "" and left > 0 and not at_cap and unlocked)
		var is_hov: bool = (hover == ("gpart:" if lab.inside else "fpart:") + part)
		chip_rect(box, Display.EF_YELLOW if (is_hov or is_tut_hi) else (Display.CYAN if (res_new != "" and not at_cap and unlocked and left > 0) else color), is_hov or is_tut_hi or (lab.inside and at_cap), 2)
		if unlocked and (usable or left > 0):
			draw_rect(Rect2(box.position.x + 5, box.position.y + 2, box.size.x - 10, 2.0), Color(GOLD if pulse_border else cat_col, 0.85 if pulse_border else 0.72))
		var icon_col := GOLD if (is_tut_hi or (lab.inside and at_cap)) else color
		var icon_y := 16.5 if lab.inside else 12.5
		var icon_s := 5.4 if lab.inside else 4.6
		Display.module_icon(self, part, box.position + Vector2(11.5, icon_y), icon_s, icon_col, 0.38 if not unlocked else (1.0 if (usable or left > 0 or at_cap) else 0.50))
		if not unlocked:
			label(box.position + Vector2(20.5, 21.0 if lab.inside else 16.0), part, 11 if lab.inside else 10, Color("5B6E82"))
			label(box.position + Vector2(0.0, 38.0 if lab.inside else 30.0), "🔒 待解锁", 10 if lab.inside else 9, Color("4C5D6F"), box.size.x)
		elif lab.inside:
			var sec_tags := ["口", "匣", "顶", "管"]
			label(box.position + Vector2(22.0, 21.0), part, 11, GOLD if at_cap else color)
			if at_cap:
				label(box.position + Vector2(52.0, 20.0), "✓", 11, GOLD)
			var gsub := "已装·点拆" if at_cap else (("✦ 触发共振" if (res_new != "" and left > 0) else "%s·%dW" % [sec_tags[i / 3], lab.board.COST[part]]) if left > 0 else "未获取")
			var gsub_col := GOLD if at_cap else (Display.CYAN if (res_new != "" and left > 0) else (DIM if left > 0 else Color("495A6B")))
			label(box.position + Vector2(0.0, 39.0), gsub, 10, gsub_col, box.size.x)
		else:
			label(box.position + Vector2(20.0, 16.0), part, 10, GOLD if is_tut_hi else color)
			if left > 0:
				label(box.position + Vector2(48.0, 15.5), "×%d" % left, 9, GOLD if is_tut_hi else Color(TEXT, 0.82))
			var sub_txt := "%dW" % lab.board.COST[part]
			var sub_col := DIM if usable else Color("495A6B")
			if is_tut_hi:
				sub_txt = "★ 点我装!"
				sub_col = GOLD
			elif res_new != "" and usable:
				sub_txt = "✦ 触发共振"
				sub_col = Display.CYAN
			elif at_cap:
				sub_txt = "★ 满叠质变"
				sub_col = GOLD
			elif usable and (equipped == 2 or (part == "索敌" and lab.plan.laser and equipped == 1)):
				sub_txt = "★ 叠满质变!"
				sub_col = GOLD
			elif usable and part == "偏折" and equipped == 1:
				sub_txt = "破盾 +55%"
				sub_col = Display.CYAN
			elif usable and part == "反弹" and equipped == 1:
				sub_txt = "通伤 +10%"
				sub_col = Display.CYAN
			elif usable and equipped == 1 and part in ["索敌", "命散", "减速", "寒霜", "灼烧", "汲取", "引力"]:
				sub_txt = "✦ 叠2强化"
				sub_col = Display.CYAN
			elif left <= 0:
				sub_txt = "无库存"
			label(box.position + Vector2(0.0, 30.0), sub_txt, 9, sub_col, box.size.x)
	# 右上角电力指示：战役整备显示清爽功耗进度条（无死按钮），自由靶场保留 P 无限电力切换！
	var toggle := power_box()
	var in_camp := is_campaign_bench()
	if in_camp:
		var p_used: int = lab.board.power()
		var p_lim: int = lab.board.limit()
		var p_ok: bool = lab.board.can_fire()
		var p_col := MINT if p_ok else Display.RED
		draw_rect(toggle, Display.CARD)
		draw_rect(toggle, p_col if not p_ok else Display.BORDER, false, 1.2)
		draw_rect(Rect2(toggle.position.x, toggle.position.y, 3.0, toggle.size.y), p_col)
		label(toggle.position + Vector2(0, 19), "电力 %d / %d W" % [p_used, p_lim], 13, p_col, toggle.size.x)
		var pbar := Rect2(toggle.position.x + 12, toggle.position.y + 30, toggle.size.x - 24, 6)
		draw_rect(pbar, Display.GRID)
		draw_rect(Rect2(pbar.position, Vector2(pbar.size.x * clampf(float(p_used) / maxf(1.0, float(p_lim)), 0.0, 1.0), pbar.size.y)), p_col)
	else:
		var accent := Display.EF_YELLOW if lab.board.unlimited else Display.CERULEAN
		var p_hov := (hover == "power")
		var p_fg := Display.ef_button(self, toggle, p_hov, lab.board.unlimited, "secondary", accent, 5.0)
		label(toggle.position + Vector2(0, 20), "P  电力", 14, p_fg if (p_hov or lab.board.unlimited) else accent, toggle.size.x)
		label(toggle.position + Vector2(0, 38), "无限模式" if lab.board.unlimited else "限 %d W" % lab.board.limit(), 12, Color("3A3820") if (p_hov or lab.board.unlimited) else TEXT, toggle.size.x)

	var res_list: Array = lab.plan.get("resonances", [])
	var mastery_list: Array = lab.plan.get("masteries", [])
	var part: String = lab.board.gun[lab.selected_gun] if lab.inside else lab.board.grid[lab.selected]
	var can_boost: bool = lab.board.EXTRA.has(part) and not (part == "索敌" and lab.plan.laser)
	if not lab.inside:
		_draw_warehouse(hover)
	var keys := actions()
	var key_arr := keys.keys()
	for i in key_arr.size():
		var key: String = key_arr[i]
		var box := button(i)
		var pred_locked := (key == "predict" and not predict_is_open())
		var disabled_btn := pred_locked or (key == "upgrade" and not can_boost)
		var bcol := Display.EF_YELLOW if (key == "play" or (key == "upgrade" and can_boost)) else (Display.IRIS if key == "predict" else (Display.RED if key == "clear" else (MINT if key == "pause" and lab.editing else Display.CERULEAN)))
		var bhov := (hover == key) and not disabled_btn
		if disabled_btn:
			draw_rect(box, Display.SURFACE_SUB)
			draw_rect(box, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
			label(box.position + Vector2(0, box.size.y * 0.5 + 5), keys[key], 13 if in_camp or not lab.inside else 14, DIM, box.size.x)
		else:
			var variant := "danger" if key == "clear" else ("primary" if key == "play" else "secondary")
			var bfg := Display.ef_button(self, box, bhov, false, variant, bcol, 5.0)
			label(box.position + Vector2(0, box.size.y * 0.5 + 5), keys[key], 13 if in_camp or not lab.inside else 14, bfg, box.size.x)

	if not in_camp and not lab.inside:
		var up_box := upgrade_box()
		if can_boost:
			var up_hov := hover == "upgrade"
			var up_fg := Display.ef_button(self, up_box, up_hov, false, "secondary", Display.EF_YELLOW, 5.0)
			label(up_box.position + Vector2(0, 21), "U 降级" if lab.board.upgraded(false, lab.selected) else "U 升级", 13, up_fg, up_box.size.x)
		else:
			draw_rect(up_box, Display.SURFACE_SUB)
			draw_rect(up_box, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
			label(up_box.position + Vector2(0, 21), "U 升级", 13, DIM, up_box.size.x)
	if not in_camp and lab.inside:
		var badges: Array = []
		for r in res_list:
			badges.append({"txt": "✦ " + String(r.name), "col": r.color})
		for m in mastery_list:
			badges.append({"txt": "★ " + String(m.name), "col": m.color})
		if not badges.is_empty():
			var rx := 835.0
			for b_it in badges:
				var rtxt: String = String(b_it.txt)
				var rw: float = float(lab.font.get_string_size(rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) + 16.0
				if rx + rw > 1258.0:
					break
				var rcol: Color = b_it.col
				Display.pill(self, Rect2(rx, 572, rw, 19), Color(rcol, 0.16), Color(rcol, 0.74))
				label(Vector2(rx, 585), rtxt, 11, rcol, rw)
				rx += rw + 6.0
		draw_line(Vector2(827,593),Vector2(1262,593),Display.GRID,1.0)
		draw_rect(Rect2(835, 608, 6, 6), Display.EF_YELLOW if lab.board.can_fire() else Display.RED)
		label(Vector2(848,618),"芯片说明",15,Display.EF_YELLOW)
		var up := "U   升降级"
		if part == "索敌" and lab.plan.laser:
			up = "激光自动索敌Ⅱ"
		elif can_boost:
			var plus: int = lab.board.EXTRA[part]
			up = ("U   降级  −%d W" if lab.board.upgraded(lab.inside, lab.selected_gun if lab.inside else lab.selected) else "U   升级  +%d W") % plus
		var u2_box := upgrade_box()
		if can_boost:
			var u2_hov := hover == "upgrade"
			var u2_fg := Display.ef_button(self, u2_box, u2_hov, false, "secondary", Display.EF_YELLOW, 5.0)
			label(u2_box.position + Vector2(0, 24), up, 14, u2_fg, 196)
		else:
			draw_rect(u2_box, Display.SURFACE_SUB)
			draw_rect(u2_box, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
			label(u2_box.position + Vector2(0, 24), up, 14, DIM, 196)

	_draw_inspect_card(hover)
	if is_dragging():
		draw_drag_ghost()

func draw_drag_ghost() -> void:
	if not is_dragging():
		return
	if bool(drag.get("inside", false)) != bool(lab.inside):
		drag.clear()
		return
	var pos: Vector2 = drag.pos
	var d_inside: bool = bool(drag.get("inside", false))
	var kind: String = String(drag.get("kind", ""))
	var target_slot: int = slot_at(pos)
	var will_remove: bool = (kind == "slot") and (target_slot < 0) and (not board_panel_rect().has_point(pos))
	var invalid_hover: bool = (target_slot >= 0) and (not can_drop_on_slot(drag, target_slot)) and not (kind == "slot" and target_slot == int(drag.from_slot))
	var col: Color = Display.RED if (will_remove or invalid_hover) else (drag.color as Color)
	var sz := Vector2(108, 48) if d_inside else Vector2(86, 62)
	var box := Rect2(pos - sz * 0.5 + Vector2(0, -3), sz)
	# 悬浮阴影 + 终末地暗炭抬起芯片卡
	draw_rect(Rect2(box.position + Vector2(4, 6), box.size), Color("050506", 0.62))
	Display.rounded_box(self, box, Color("1E1E21", 0.96), col, 3, 1.8, false)
	Display.brackets(self, box, Display.EF_YELLOW if not (will_remove or invalid_hover) else Display.RED, 8.0, 2.0)
	draw_rect(Rect2(box.position.x + 8, box.position.y + 2, box.size.x - 16, 2.5), Color(col, 0.90))
	var lbl: String = String(drag.get("label", "")) + ("Ⅱ" if bool(drag.get("upgraded", false)) else "")
	var gpart_icon: String = String(drag.get("part", ""))
	if d_inside:
		Display.module_icon(self, gpart_icon, Vector2(box.position.x + 19.0, box.position.y + 24.0), 7.2, col)
		label(Vector2(box.position.x + 32.0, box.position.y + 23.0), lbl, 13, TEXT, box.size.x - 36.0)
	else:
		Display.module_icon(self, gpart_icon, Vector2(box.get_center().x, box.position.y + 16.0), 7.0, col)
		label(Vector2(box.position.x, box.position.y + 36.0), lbl, 12 if lbl.length() >= 5 else 13, TEXT, box.size.x)
	var sub := "松手拖入"
	if will_remove:
		sub = "✕ 松手拆下"
	elif invalid_hover:
		if not d_inside and target_slot == 0:
			sub = "枪口不可覆盖"
		elif d_inside:
			var want_s: int = (int(drag.from_slot) / 3) if kind == "slot" else (lab.board.GUN_PARTS.find(String(drag.part)) / 3)
			sub = "请拖入「%s」行" % lab.board.SECTIONS[clampi(want_s, 0, 3)]
	elif target_slot >= 0 and can_drop_on_slot(drag, target_slot):
		var occ: bool = (lab.board.gun[target_slot] != "") if d_inside else (lab.board.grid[target_slot] != "")
		sub = ("松手互换" if occ else "松手移入") if kind == "slot" else ("松手替换" if occ else "松手装入")
	elif kind == "slot":
		sub = "拖至目标格或拖出拆"
	label(Vector2(box.position.x, box.position.y + (41 if d_inside else 49)), sub, 10, Display.RED if (will_remove or invalid_hover) else col, box.size.x)
	if not will_remove and not invalid_hover and target_slot >= 0 and kind == "fpart":
		var rname: String = lab.board.would_trigger_new_resonance(false, target_slot, String(drag.part))
		if rname != "":
			var pr := Rect2(pos.x - 62, box.end.y + 6, 124, 20)
			Display.pill(self, pr, Color("071D28", 0.96), Display.CYAN)
			label(Vector2(pr.position.x, pr.position.y + 14), "✦ 激活「%s」" % rname, 10, Display.CYAN, pr.size.x)

const RES_CODEX_CARD := Rect2(198, 60, 884, 600)
const RES_CODEX_TAB_1 := Rect2(224, 114, 214, 32)
const RES_CODEX_TAB_2 := Rect2(448, 114, 236, 32)
const RES_CODEX_PREV := Rect2(364, 608, 152, 36)
const RES_CODEX_CLOSE := Rect2(534, 608, 212, 36)
const RES_CODEX_NEXT := Rect2(764, 608, 152, 36)

static func _codex_wrap(font: Font, text: String, max_w: float, sz: int) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for ch in text:
		if font.get_string_size(line + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
			out.append(line)
			line = ""
		line += ch
	if line != "":
		out.append(line)
	return out

static func draw_resonance_codex(c: CanvasItem, font: Font, board, mp: Vector2, page := 0) -> void:
	c.draw_rect(Rect2(0, 0, 1280, 720), Color("080808", 0.88))
	var cur_page := clampi(page, 0, 1)
	var card := RES_CODEX_CARD
	var accent := Display.EF_YELLOW
	c.draw_rect(card, Display.PANEL)
	c.draw_rect(card, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)
	Display.tricolor_rule(c, Rect2(card.position.x, card.position.y, card.size.x, 3))
	var all_list: Array = board.resonance_progress()
	var t1_list: Array = []
	var t2_list: Array = []
	var t1_active := 0
	var t2_active := 0
	var by_id := {}
	for it in all_list:
		by_id[String(it.id)] = it
		if int(it.get("tier", 1)) == 2:
			t2_list.append(it)
			if bool(it.active):
				t2_active += 1
		else:
			t1_list.append(it)
			if bool(it.active):
				t1_active += 1
	Display.section_bar(c, font, 224.0, 1056.0, 96.0, "回路羁绊图鉴（已激活 %d / %d）" % [t1_active + t2_active, all_list.size()], "RESONANCE", Display.EF_YELLOW, 18)

	# 顶部双页签切换条（暖黄选中 + 暗炭悬停，绝不反白）
	for tab_i in 2:
		var tr := RES_CODEX_TAB_1 if tab_i == 0 else RES_CODEX_TAB_2
		var is_cur := cur_page == tab_i
		var thov := tr.has_point(mp)
		var tfg := Display.ef_button(c, tr, thov, is_cur, "tab", Display.EF_YELLOW, 0.0)
		var tlbl := ("基础羁绊（%d/%d）" % [t1_active, t1_list.size()]) if tab_i == 0 else ("★ 高阶组合羁绊（%d/%d）" % [t2_active, t2_list.size()])
		c.draw_string(font, Vector2(tr.position.x, tr.position.y + 21), tlbl, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 12, tfg)
	c.draw_string(font, Vector2(704, 134), "第 %d / 2 页 | ←/→ 或点击切换" % (cur_page + 1), HORIZONTAL_ALIGNMENT_RIGHT, 352, 11, Display.DIM)
	c.draw_line(Vector2(224, 154), Vector2(1056, 154), Color(1.0, 1.0, 1.0, 0.12), 1.0)

	if cur_page == 0:
		var rows_total := ceili(float(t1_list.size()) / 2.0)
		var row_h := minf(106.0, 434.0 / maxf(1.0, float(rows_total)))
		var card_h := row_h - 10.0
		for i in t1_list.size():
			var item: Dictionary = t1_list[i]
			var col: Color = item.color
			var is_act: bool = bool(item.active)
			var is_alm: bool = bool(item.almost)
			var col_i := i % 2
			var row_i := i / 2
			var rw := 832.0 if (i == t1_list.size() - 1 and t1_list.size() % 2 == 1) else 408.0
			var rx := 224.0 + (0.0 if rw > 500.0 else float(col_i) * 424.0)
			var ry := 166.0 + float(row_i) * row_h
			var r := Rect2(rx, ry, rw, card_h)
			Display.ef_panel(c, r, Display.EF_YELLOW if is_act else (Display.CYAN if is_alm else col), is_act or is_alm, 52.0, Color("242218") if is_act else (Color("1C2022") if is_alm else Display.SURFACE_ELEV))
			var st_r := Rect2(r.end.x - 74, r.position.y + 8, 64, 18)
			c.draw_rect(st_r, Display.EF_YELLOW if is_act else (Color("1E2A2E") if is_alm else Display.SURFACE_SUB))
			c.draw_string(font, Vector2(st_r.position.x, st_r.position.y + 13), "✓ 激活" if is_act else ("⚡ 差1" if is_alm else "未激活"), HORIZONTAL_ALIGNMENT_CENTER, st_r.size.x, 9, Display.INK_DARK if is_act else (Display.CYAN if is_alm else Display.DIM))
			c.draw_string(font, Vector2(r.position.x + 12, r.position.y + 22), "✦ %s | %s" % [String(item.name), String(item.bonus)], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 94, 12, Display.EF_YELLOW if is_act else (col if is_alm else Display.INK_SLATE))
			c.draw_string(font, Vector2(r.position.x + 12, r.position.y + 42), "配方：" + String(item.recipe), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 11, Display.TEXT if (is_act or is_alm) else Display.DIM)
			c.draw_string(font, Vector2(r.position.x + 12, r.position.y + 62), String(item.tip), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 10, Display.READ_BODY)
			var guide_s := "✓ 当前武装已享受此基础羁绊增益" if is_act else ("→ " + String(item.need))
			c.draw_string(font, Vector2(r.position.x + 12, r.end.y - 10), guide_s, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 10, MINT if is_act else (Display.EF_YELLOW if is_alm else Display.DIM))
	else:
		Display.ef_panel(c, Rect2(224, 164, 832, 30), Display.EF_YELLOW, false, 72.0, Display.CHAMPAGNE_SOFT)
		c.draw_string(font, Vector2(224, 183), "★ 同时激活 2 条指定基础羁绊自动触发高阶升华 | 带来高门槛质变机制与额外倍伤", HORIZONTAL_ALIGNMENT_CENTER, 832, 11, Display.CHAMPAGNE_INK)
		for i in t2_list.size():
			var item: Dictionary = t2_list[i]
			var col: Color = item.color
			var is_act: bool = bool(item.active)
			var is_alm: bool = bool(item.almost)
			var col_i := i % 2
			var row_i := i / 2
			var r := Rect2(224.0 + float(col_i) * 424.0, 206.0 + float(row_i) * 196.0, 408.0, 184.0)
			Display.ef_panel(c, r, Display.EF_YELLOW if is_act else col, is_act or is_alm, 68.0, Color("252216") if is_act else (Color("1F1D24") if is_alm else Display.SURFACE_ELEV), 6.0)
			if is_act:
				Display.brackets(c, r.grow(2.5), Display.EF_YELLOW, 9.0, 1.8)
			var st_r := Rect2(r.end.x - 86, r.position.y + 10, 74, 20)
			c.draw_rect(st_r, Display.EF_YELLOW if is_act else (Color("1E2A2E") if is_alm else Display.SURFACE_SUB))
			c.draw_string(font, Vector2(st_r.position.x, st_r.position.y + 14), "★ 已升华" if is_act else ("⚡ 差1羁绊" if is_alm else "未激活"), HORIZONTAL_ALIGNMENT_CENTER, st_r.size.x, 9, Display.INK_DARK if is_act else (Display.CYAN if is_alm else Display.DIM))
			c.draw_string(font, Vector2(r.position.x + 14, r.position.y + 26), "★ " + String(item.name), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 108, 15, Display.EF_YELLOW if is_act else col)
			c.draw_string(font, Vector2(r.position.x + 14, r.position.y + 47), String(item.bonus), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28, 12, Display.CHAMPAGNE_INK if (is_act or is_alm) else Display.TEXT)
			var reqs: Array = item.get("requires", [])
			var bx := r.position.x + 14.0
			var by := r.position.y + 60.0
			for rk in reqs.size():
				var opts := String(reqs[rk]).split("|")
				var met := false
				var names := PackedStringArray()
				for opt_id in opts:
					var ref_it: Dictionary = by_id.get(opt_id, {})
					if bool(ref_it.get("active", false)):
						met = true
					names.append(String(ref_it.get("name", opt_id)))
				var btxt := ("%s %s" % ["✓" if met else "○", "/".join(names)])
				var bw := clampf(font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 18.0, 76.0, 182.0)
				var bcol := MINT if met else Display.DIM
				c.draw_rect(Rect2(bx, by, bw, 22), Color("192622") if met else Display.SURFACE_SUB)
				c.draw_rect(Rect2(bx, by, bw, 22), Color(bcol, 0.80 if met else 0.35), false, 1.0)
				c.draw_string(font, Vector2(bx, by + 15), btxt, HORIZONTAL_ALIGNMENT_CENTER, bw, 10, MINT if met else Display.TEXT)
				bx += bw + 6.0
				if rk == 0:
					c.draw_string(font, Vector2(bx, by + 15), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Display.EF_YELLOW)
					bx += 14.0
			var tip_lines := _codex_wrap(font, String(item.tip), r.size.x - 28.0, 11)
			for li in mini(2, tip_lines.size()):
				c.draw_string(font, Vector2(r.position.x + 14, r.position.y + 106 + float(li) * 18.0), tip_lines[li], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28, 11, Display.READ_BODY)
			var guide_s := "★ 双基础羁绊已就绪 | 当前武装已触发高阶升华！" if is_act else ("→ " + String(item.need))
			c.draw_string(font, Vector2(r.position.x + 14, r.end.y - 14), guide_s, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28, 11, Display.EF_YELLOW if is_act else (Display.CYAN if is_alm else Display.DIM))

	# 底部翻页与关闭按钮栏（全员暖黄悬停）
	var pb := RES_CODEX_PREV
	var nb := RES_CODEX_NEXT
	var cb := RES_CODEX_CLOSE
	var phov := cur_page > 0 and pb.has_point(mp)
	var nhov := cur_page < 1 and nb.has_point(mp)
	var chov := cb.has_point(mp)
	if cur_page > 0:
		var pfg := Display.ef_button(c, pb, phov, false, "secondary", Display.EF_YELLOW, 5.0)
		c.draw_string(font, Vector2(pb.position.x, pb.position.y + 23), "◀ 基础羁绊", HORIZONTAL_ALIGNMENT_CENTER, pb.size.x, 12, pfg)
	else:
		c.draw_rect(pb, Display.SURFACE_SUB)
		c.draw_rect(pb, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		c.draw_string(font, Vector2(pb.position.x, pb.position.y + 23), "◀ 基础羁绊", HORIZONTAL_ALIGNMENT_CENTER, pb.size.x, 12, Display.DIM)
	Display.solid_cta(c, cb, chov, accent)
	c.draw_string(font, Vector2(cb.position.x + (5.0 if chov else 0.0), cb.position.y + 23), "关闭图鉴  (H / Esc)", HORIZONTAL_ALIGNMENT_CENTER, cb.size.x, 13, Display.INK_DARK)
	if cur_page < 1:
		var nfg := Display.ef_button(c, nb, nhov, false, "secondary", Display.EF_YELLOW, 5.0)
		c.draw_string(font, Vector2(nb.position.x, nb.position.y + 23), "高阶羁绊 ▶", HORIZONTAL_ALIGNMENT_CENTER, nb.size.x, 12, nfg)
	else:
		c.draw_rect(nb, Display.SURFACE_SUB)
		c.draw_rect(nb, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
		c.draw_string(font, Vector2(nb.position.x, nb.position.y + 23), "高阶羁绊 ▶", HORIZONTAL_ALIGNMENT_CENTER, nb.size.x, 12, Display.DIM)
