extends RefCounted

const Display = preload("res://scripts/instruments.gd")

const PAGES := [
	{
		"tab": "生存护甲",
		"color": Display.CYAN,
		"cards": [
			{
				"title": "红血 HP × 青色薄甲双轨制",
				"badge": "护甲优先承伤",
				"line1": "受击优先扣除青色护甲；护甲击破瞬间提供 50% 穿透减免与短暂无敌，脱战 3.5 秒自动回充。",
				"line2": "局内不自动恢复红血，仅靠医疗/纳米汲取/技能或黑市补给回复；安全屋进场满甲不白嫖红血。"
			},
			{
				"title": "血量博弈增益（稳态 · 血怒 · 血契）",
				"badge": "高风险高回报",
				"line1": "满甲稳态：护甲 ≥ 80% 且生命 ≥ 50% 时常驻 +8% 伤害、+5% 移速。",
				"line2": "泰坦血怒将当前耐久按比例转化为增伤；黑市血契可消耗红血换取强力成长。"
			},
			{
				"title": "胸口核心判定与相位冲刺",
				"badge": "7.5 px 精准核",
				"line1": "仅机身胸口高亮核心源（7.5 px）受弹才会扣血，便于在高密绯红弹幕中精准擦身穿梭。",
				"line2": "按 Space / Shift 触发相位冲刺，提供短暂无敌帧与位移拉扯；击杀连破可加速节奏。"
			},
			{
				"title": "场内战术机关与双向折射镜",
				"badge": "敌我通用互动",
				"line1": "红黑炸药桶敌我双伤（可链爆并击退撞墙晕眩）；液氮桶冻结清弹；诱饵柱吸引敌机火力。",
				"line2": "45° 光学折射镜对敌我双方弹道通用（敌弹最多反射 2 次），配合平行红蓝光反弹合成 +35% 超强紫光。"
			}
		]
	},
	{
		"tab": "技能芯片",
		"color": Display.GOLD,
		"cards": [
			{
				"title": "前后双格主动技（1/2 基础 · 2/2 超载）",
				"badge": "击杀 +1 格充能",
				"line1": "能量满 1 格即可按 E / 右键释放基础技；蓄满 2 格释放强化超载大招，安全屋与靶场均可自由试放。",
				"line2": "自然充能加速上限 3×；击杀敌机直接回复 +1 格能量，单纯造成伤害不会充能。"
			},
			{
				"title": "主动技「纯数值加成 · 零芯片特效」",
				"badge": "机制严格隔离",
				"line1": "技能弹幕、闪刃与折光塔仅继承武器数值倍率（伤害/射程/频率/暴击/穿甲/裂变），上限清晰可控。",
				"line2": "技能攻击绝不触发爆炸、链雷、反弹、减速、偏折、命散、元素异常、黑洞、星环或风铃等芯片特效。"
			},
			{
				"title": "整枪构筑与弹道芯片上限",
				"badge": "满配自动折现",
				"line1": "整枪最多装 5 件配件、每部位限 2 件，且存在「速射/慢射」「扇射/并排」「首击/尾弹」三组互斥。",
				"line2": "16 种弹道芯片同款最多装 3 枚（满 3 枚激活专属专精质变）；收集满配后再次拾取自动折算为金币。"
			},
			{
				"title": "两页双层回路羁绊（H 键图鉴）",
				"badge": "8 基础 + 4 高阶",
				"line1": "第 1 页含 8 组基础/元素羁绊（如寒霜+灼烧「冰火热震」、折射奇点、焦土余烬、虹吸超频等）。",
				"line2": "第 2 页含 4 组高阶组合羁绊：同时激活两条指定基础羁绊后自动升华，触发质变协同效果。"
			}
		]
	},
	{
		"tab": "持续伤害",
		"color": Display.HOT,
		"cards": [
			{
				"title": "功能换数值：纯持续伤 > 弱控 > 强控",
				"badge": "严格梯队分层",
				"line1": "纯伤害持续最高：火焰场域 28/s · 灼烧 26.7/s · 中毒 22.7/s（单位强度基准）。",
				"line2": "附带控制/聚怪的持续伤害显著低于纯伤：雷电 12/s · 冰域 8/s · 引力黑洞 4.1/s。"
			},
			{
				"title": "同种持续伤害叠加：1 + 0.5 + 0.25",
				"badge": "上限 3 层 · 1.75×",
				"line1": "同一目标同时吃到多个同源持续效果（多块同类场域或多层灼烧/中毒）时，取最强 3 份按 1/0.5/0.25 叠加。",
				"line2": "减速、牵引等控制效果仅取最强单区，避免多层叠出 100% 定身锁死；引力黑洞同屏上限 2 座不挤占火冰域。"
			},
			{
				"title": "不同持续效果完全独立（零衰减）",
				"badge": "多元素混伤红利",
				"line1": "灼烧异常、中毒异常、火焰场域、寒冰场域、引力黑洞、雷电场域与星环燃烧区各自独立 100% 结算。",
				"line2": "异源持续伤害互不衰减，搭配「冰火热震」「焦土余烬」等多元素混伤构筑收益拉满。"
			},
			{
				"title": "试制「星环」专属吞并机制",
				"badge": "持平灼烧 · 最高 4 层",
				"line1": "星环作为试制核心，单环持续输出持平纯灼烧，穿透途经与命中末端均可触发燃烧区。",
				"line2": "星环不走 1+0.5+0.25 衰减：重叠时物理吞并扩大范围，每吞并 1 个增伤 +60%，最多 4 层（2.8×）。"
			}
		]
	},
	{
		"tab": "难度地形",
		"color": Display.MINT,
		"cards": [
			{
				"title": "五档难度与前 3 波渐进坡度",
				"badge": "难度 Ⅴ 开局 +10G",
				"line1": "前 3 波难度增量坡度：Ⅰ 100% · Ⅱ–Ⅲ 45/70/90% · Ⅳ 65/82/95% · Ⅴ 82/92/100%（W4 起全满）。",
				"line2": "高难前期压迫显著提升（难度 Ⅴ 开局 8–9 怪并赠 10G 军费）；全模式普通/精英/首领血量均已强韧化。"
			},
			{
				"title": "波次解锁节奏与无尽每 6 层跃迁",
				"badge": "W4+ 机制怪 · 每 6 层一阶",
				"line1": "正面减伤的「棱镜护卫」与「强盾精英」严格在 W4 及以后解锁，前期专注走位与基础成型。",
				"line2": "无尽模式每满 6 层触发「深渊跃迁」：全敌血量再 ×1.18^阶、敌伤/移速/射频与精英率阶梯抬升并附额外奖励。"
			},
			{
				"title": "10 种特色地形（战术 × 抽象几何）",
				"badge": "防连抽重复",
				"line1": "内置 5 种战术实景（双翼/十字街区/斜向棱镜走廊/环形岛/散柱阵）与 5 种抽象几何地形。",
				"line2": "太极旋臂、俄罗斯方块断层、回字核心井、琴键韵律、星门菱阵轮换登场，斜向走廊自带额外折射镜。"
			},
			{
				"title": "构筑防卡手保底（Pity Guard）",
				"badge": "连续 2 波必出核心",
				"line1": "若连续 2 波掉落/奖励/商店均未获得核心弹道或共振芯片，下波三选一必保底出现 1 枚核心芯片包。",
				"line2": "保底优先提供可立刻点亮新共振的芯片（标注「✦ 保底共振」），彻底杜绝非酋卡手坐牢。"
			}
		]
	},
	{
		"tab": "试制万能",
		"color": Display.IRIS,
		"cards": [
			{
				"title": "默认库 × 自制库双舱分离",
				"badge": "4 默认 + 20 自制",
				"line1": "🏛 默认试制库固定收录 4 枚官方试制（星环/霜痕/风铃/紫晶裂变），只读且永不可删除。",
				"line2": "📦 玩家自制库独立容纳 20 枚自造试制芯片，与默认库零占位冲突，跨局永久保存。"
			},
			{
				"title": "实体试制制作台合成经济",
				"badge": "黑市商摊严禁直售",
				"line1": "试制芯片不再随机免费掉落，黑市商摊也严禁直接售卖蓝图，仅可前往左下角实体制作台合成。",
				"line2": "合成按距可购度智能排序，需消耗配方引用的普通模块 + 万能核心 + 信用点，合成后本局永久复用。"
			},
			{
				"title": "紫色万能核心（上限 6 · 1:1 抵扣）",
				"badge": "溢出自动 +28G",
				"line1": "指挥官、首领、高波精英与黑市产出万能核心；携带上限 6 枚，超出上限拾取自动折现 +28G。",
				"line2": "合成试制时，万能核心除替代非普通独有效果外，余量可自动 1:1 抵扣任意缺失的普通模块。"
			},
			{
				"title": "双审核工坊与通用微虚拟机",
				"badge": "4 族 19 原语",
				"line1": "工坊内置 4 族 19 原语安全微虚拟机（场域/状态/轨迹/装置），支持自然语言或外接 API 编译。",
				"line2": "所有自造配方均经 36 帧无头物理沙盒实射终审定瓦与一键自动调平，兼顾脑洞创意与实战平衡。"
			}
		]
	}
]

static func tab_rect(stage: Rect2, idx: int) -> Rect2:
	var pad_x := 18.0
	var gap := 8.0
	var count := PAGES.size()
	var w := (stage.size.x - pad_x * 2.0 - gap * float(count - 1)) / float(count)
	return Rect2(stage.position.x + pad_x + float(idx) * (w + gap), stage.position.y + 14.0, w, 34.0)

static func hit_tab(stage: Rect2, mp: Vector2) -> int:
	for i in PAGES.size():
		if tab_rect(stage, i).has_point(mp):
			return i
	return -1

static func draw_stage(c: CanvasItem, font: Font, stage: Rect2, page_idx: int, mp: Vector2) -> void:
	var idx := clampi(page_idx, 0, PAGES.size() - 1)
	var page: Dictionary = PAGES[idx]
	var accent: Color = page.color
	# 顶部 5 枚紧凑章节胶囊
	for i in PAGES.size():
		var p: Dictionary = PAGES[i]
		var col: Color = p.color
		var r := tab_rect(stage, i)
		var sel := i == idx
		var hov := r.has_point(mp)
		Display.chamfer_box(c, r, col if sel else Color(col, 0.16 if hov else 0.05), col if (sel or hov) else Color(col, 0.36), 6.0, 1.4 if sel else 1.0)
		c.draw_string(font, Vector2(r.position.x, r.position.y + 22.0), "%d · %s" % [i + 1, String(p.tab)], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Display.BASE if sel else (col if hov else Color("B8CCE0")))
	# 4 张高可读机制说明卡片（留白充足，零小字拥挤）
	var cards: Array = page.cards
	var card_x := stage.position.x + 18.0
	var card_w := stage.size.x - 36.0
	var card_y0 := stage.position.y + 62.0
	var card_h := 88.0
	var card_gap := 10.0
	for ci in cards.size():
		var item: Dictionary = cards[ci]
		var cr := Rect2(card_x, card_y0 + float(ci) * (card_h + card_gap), card_w, card_h)
		Display.chamfer_box(c, cr, Color("0C1625", 0.96), Color(accent, 0.34), 8.0, 1.1, accent)
		c.draw_string(font, Vector2(cr.position.x + 18.0, cr.position.y + 26.0), String(item.title), HORIZONTAL_ALIGNMENT_LEFT, card_w - 190.0, 14, Display.TEXT)
		var btxt := String(item.badge)
		var bw := clampf(float(btxt.length()) * 11.5 + 24.0, 96.0, 168.0)
		var br := Rect2(cr.end.x - bw - 14.0, cr.position.y + 10.0, bw, 22.0)
		Display.pill(c, br, Color(accent, 0.16), Color(accent, 0.72))
		c.draw_string(font, Vector2(br.position.x, br.position.y + 15.5), btxt, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 11, accent)
		c.draw_string(font, Vector2(cr.position.x + 18.0, cr.position.y + 52.0), String(item.line1), HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 12, Color("C8DAEC"))
		c.draw_string(font, Vector2(cr.position.x + 18.0, cr.position.y + 73.0), String(item.line2), HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 12, Color("8EA5BC"))
