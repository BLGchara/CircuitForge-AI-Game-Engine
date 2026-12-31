extends RefCounted

const Display = preload("res://scripts/instruments.gd")
const Roster = preload("res://scripts/roster.gd")

# 玩家视角三栏机制手册（一级目录 -> 二级目录 -> 右侧详述）
# 仅收录玩家实战与构筑真正用得到的规则，彻底剔除内部参数与后台机制。
const CATEGORIES := [
	{
		"code": "01", "name": "战斗生存", "color": Display.CYAN,
		"topics": [
			{
				"title": "红血与青色护甲", "tag": "双轨生存",
				"summary": "护甲负责短线容错，红血是稀缺战略资源。",
				"points": [
					["护甲优先承伤", "受击优先扣除青色护甲；脱战 3.5 秒未受伤即开始自动回充。"],
					["破甲缓冲保护", "护甲击破瞬间提供 50% 穿透减免与短暂无敌帧，防止单发直接秒杀。"],
					["红血珍贵机制", "战斗结束与进出安全屋不会免费回红血，仅能靠医疗、纳米汲取或黑市补给回复。"]
				],
				"tip": "掉甲立刻拉扯躲避 3.5 秒即可满甲重来，切忌顶着空甲硬吃伤害损耗红血。"
			},
			{
				"title": "核心判定与冲刺", "tag": "走位技巧",
				"summary": "仅机身胸口核心受弹扣血，灵活穿梭高密弹幕。",
				"points": [
					["胸口核心源", "机师胸口高亮的 7.5 px 光点才是真实受弹判定区，边缘擦过不扣血。"],
					["相位冲刺", "按 Space 或 Shift 向移动方向冲刺，附带短暂无敌帧，可穿过致命弹幕与光束。"],
					["连破节奏", "连续击破敌机保持高连击状态，可加快清场节奏并扩大爆发收益。"]
				],
				"tip": "面对狙击红线或首领扫射时，看准胸口核心位置斜向冲刺最稳妥。"
			},
			{
				"title": "血量博弈增益", "tag": "高风险高回报",
				"summary": "满状态享稳态加成，献祭血量换取极限爆发。",
				"points": [
					["满甲稳态", "护甲 ≥ 80% 且生命 ≥ 50% 时常驻 +8% 全局伤害、+5% 移速。"],
					["泰坦血怒反应炉", "上限 5 层；每次拾取扣除 30 最大生命上限（至少留 10 上限），每 10 点当前总耐久提供 +5% 伤害！"],
					["黑市血契", "仅在黑市左下角摊位以 10% 低概率刷新；需 ≥ 25 生命，耗 15 生命换 +14% 伤与 +1W 供电。"]
				],
				"tip": "想玩「泰坦血怒」流派，可先堆高生命与护甲上限再连续献祭，中后期爆发极高。"
			},
			{
				"title": "脚下仪表与换弹", "tag": "战况直读",
				"summary": "所有核心战斗状态集中在机师脚下与左下角。",
				"points": [
					["脚下双条", "机师脚下上排为实时弹匣/激光燃料条，下排为双格主动技能量条。"],
					["手动换弹", "按 R 键可在空窗期提前换弹；空弹时自动进入换弹状态。"],
					["实时属性面板", "随时按 I 键或点右上角「属性 I」查看当前 DPS、射速、技能倍率与全部累计增益。"]
				],
				"tip": "战斗中视线无需频繁离开角色，盯紧脚下弹条与胸口核心即可轻松掌控节奏。"
			}
		]
	},
	{
		"code": "02", "name": "技能角色", "color": Display.GOLD,
		"topics": [
			{
				"title": "双格主动技充能", "tag": "1/2 基础 · 2/2 超载",
				"summary": "前后双格蓄能，基础技保节奏、满能超载打爆发。",
				"points": [
					["两档释放", "按 E 或鼠标右键释放：满 1 格触发基础技，蓄满 2 格释放强化超载大招。"],
					["充能途径", "随时间自然回复（加速上限 3×），每次击杀敌机直接 +1 格能量。"],
					["纯伤害不充能", "仅造成伤害不会回复技能条，清杂兵是最快的回能手段；安全屋与靶场可自由试放。"]
				],
				"tip": "首领战召唤小怪时优先清杂，可快速攒满 2 格超载打出一波高额清屏与爆发。"
			},
			{
				"title": "技能加成边界", "tag": "纯数值 · 零特效",
				"summary": "主动技吃武器数值强化，但不触发芯片与共振特效。",
				"points": [
					["吃到的加成", "技能弹幕、闪刃与折光塔继承武器伤害倍率、射程、频率、暴击、穿甲与额外裂变加成。"],
					["不触发特效", "技能攻击绝不触发爆炸、链雷、反弹、减速、偏折、命散、冰火异常、黑洞、星环或风铃等特效。"],
					["实时查看", "在 I 键属性面板底部可实时查看当前武器为技能提供的伤害、射程、频率具体倍率。"]
				],
				"tip": "主动技定位是前期清场利器与后期补充爆发，真正毁天灭地的联动仍靠主武器弹道回路。"
			},
			{
				"title": "三位机师特性", "tag": "流派起点",
				"summary": "三位机师拥有独立体能、专属武器与 A/B 双形态纯技能。",
				"points": [
					["零式 · 霓虹", "均衡实弹突击，血厚甲稳，自带「加速」「速射」；A「相位过载」速射追猎 / B「离子力场盾」清弹回甲。"],
					["星织 · 棱镜", "唯一拥有「角色专属光学激光」的机师，开局 +2W 供电；A「全息折光塔」炮台增伤 / B「寒光折跃穹顶」减速破盾。"],
					["绯刃 · 过载", "最高移速与高爆发实弹，自带「重弹」「速射」；A「绯红闪刃」线性瞬斩 / B「绯月回旋斩」原地清弹斩杀返能。"]
				],
				"tip": "详细立绘与 1/2 格超载对照请直接查阅左侧「07 机师图鉴」，备战页左下角可按 Q 自由切换 A/B 技能。"
			},
			{
				"title": "星图科技与分支", "tag": "局外永久成长",
				"summary": "每局结算获得核心晶体，在主界面 F7 星图解锁永久强化。",
				"points": [
					["三线研发树", "涵盖火力供电、护甲生存、黑市经济三条科技线，解锁后对全模式永久生效。"],
					["自由 A/B 技能", "全部机师的 A / B 两套纯技能默认全开放，可在出击备战页左下角或靶场底栏随时免费切换。"],
					["双形态技能专精", "点亮对应机师的星图专精节点，可同时强化该机师 A 与 B 两套主动技的威力与覆盖范围。"]
				],
				"tip": "前期优先点出开局 +1W 供电与黑市首刷免费，能显著提升前 3 波的发育顺滑度。"
			}
		]
	},
	{
		"code": "03", "name": "武器改装", "color": Display.MINT,
		"topics": [
			{
				"title": "枪械三种核心模式", "tag": "铁三角取舍",
				"summary": "改装台按 C 键或点击切换核心：用射速、蓄能与换弹去换取供电容量，三者各有鲜明流派定位。",
				"points": [
					["标准核心（均衡基准）", "18 W 供电 ｜ 实弹/激光伤害 100% ｜ 射速与蓄能 100% ｜ 换弹 1.5 s。全时期平滑无短板。"],
					["增压核心（大回路上限）", "24 W 供电（+6 W）｜ 实弹伤害 +15%、射速 -28% ｜ 激光 DPS -5%、蓄能慢 +20% ｜ 换弹 2.4 s。裸枪较笨重，专供高瓦试制与满叠双羁绊突破构筑天花板。"],
					["轻量核心（高频快蓄流）", "14 W 供电（-4 W）｜ 实弹伤害 -12%、射速 +35% ｜ 激光 DPS +5%、蓄能快 +25% ｜ 换弹 0.85 s。触发效率与游击手感拉满，极配冰火/链雷/暴击/快蓄激光。"]
				],
				"tip": "前中期或玩高频触发/快蓄激光时「轻量核心」与「标准核心」更顺手；中后期拿到高瓦试制与多枚核心芯片后再切「增压核心」释放大回路威力。"
			},
			{
				"title": "电路串联与供电", "tag": "弹道编程",
				"summary": "外层弹道板按箭头串联执行，内层整枪板决定基础弹型。",
				"points": [
					["串联时序", "子弹从「枪械」出发沿箭头依次执行芯片动作，点击或拖拽装入，按 R 旋转出口方向。"],
					["供电上限", "全部已装芯片与配件功耗之和不可超过核心上限（超载时无法开火）。"],
					["Ⅱ 级芯片升级", "选中槽位点「升级」可花费额外功耗将其升至 Ⅱ 级，显著强化单枚效果。"]
				],
				"tip": "把「分裂」放在「加速 / 爆炸」前面或后面会产生截然不同的飞行节奏，改装台左上可边改边试射。"
			},
			{
				"title": "整枪限制与互斥", "tag": "构筑取舍",
				"summary": "整枪配件最多装 5 件，同部位与互斥件需要策略取舍。",
				"points": [
					["数量上限", "整把武器最多装配 5 件枪械配件，且每个部位（枪口/弹匣/顶针/枪管）最多 2 件。"],
					["三组互斥配件", "「速射 vs 慢射」、「扇射 vs 并排」、「首击 vs 尾弹」不可同时装配，点击互斥件可直接原地替换。"],
					["成长解锁", "每局开局仅携带角色默认配件，其余强力配件通过战斗掉落与黑市搜集获得。"]
				],
				"tip": "「扇射 + 收束」或「并排 + 穿透」是极强的整枪底子，换弹压力大时补一件「快换」非常舒服。"
			},
			{
				"title": "同款堆叠与满叠质变", "tag": "×3 专精觉醒",
				"summary": "16 种弹道芯片同款最多装 3 枚，叠满 3 枚触发专属质变。",
				"points": [
					["阶梯强化", "多数弹道芯片叠放 2/3 枚均有额外成长（如反弹 ×2/×3 附带 +10%/+20% 通用增伤）。"],
					["×3 满叠专精", "同款装满 3 枚自动觉醒专属专精（如索敌 460px 瞬转锁、命散 360° 7 发环爆、偏折回旋震荡等）。"],
					["满配自动折现", "当某枚芯片收集达到上限（弹道 3 枚 / 整枪 1 枚）后，再次拾取或掉落会自动折算为金币。"]
				],
				"tip": "既可以多芯片混搭凑「双层羁绊」，也可以单芯叠满 3 枚走极致专精流。"
			},
			{
				"title": "两页双层回路羁绊", "tag": "H 键随时查阅",
				"summary": "8 组基础羁绊 + 4 组高阶升华羁绊，改装时亮起金光提示。",
				"points": [
					["第 1 页 · 8 基础羁绊", "凑齐指定芯片组合即可激活（如冰火热震、聚焦裂变、动能过载、超导冻雷、焦土余烬、折射奇点、虹吸超频等）。"],
					["第 2 页 · 4 高阶升华", "同时激活两条指定基础羁绊后自动升华（极寒焚天 / 绝零雷狱 / 奇点星爆 / 永动超频）。"],
					["羁绊图鉴", "随时按 H 键打开两页羁绊图鉴，实时高亮已拥有的芯片与还差的最后一块拼图。"]
				],
				"tip": "改装货架上带金色「✦」标记的芯片表示装上即可立刻点亮一条新羁绊，优先留意！"
			},
			{
				"title": "激光光学融合", "tag": "星织专属进阶",
				"summary": "红蓝双光束任意交叉重合生紫光，反弹合束额外 +35% 伤。",
				"points": [
					["默认红蓝平行光", "装入紫晶裂变等双光束试制时，默认射出平行红蓝双光，不装收束时需借交叉或反射融合。"],
					["反弹超强紫光", "利用墙面或 45° 折射镜让红蓝光束交叉融合，生成穿透极强的超载紫光（伤害额外 +35%）。"],
					["收束直融紫光", "在枪口装入「收束」配件，可让红蓝光出膛即汇聚为稳定紫光，上手更简单直接。"]
				],
				"tip": "装「反弹 + 折射镜」打折角合成超强紫光，是星织上限最高的爆发技巧。"
			},
			{
				"title": "破盾与绕盾机制", "tag": "克制护盾怪",
				"summary": "第 4 波起出现高减伤盾卫与强盾精英，善用偏折与穿甲轻松破局。",
				"points": [
					["正面护盾", "棱镜护卫正面盾牌可大幅减免正面常规弹幕伤害，强盾精英拥有厚重青色能量盾。"],
					["偏折绕盾破盾", "「偏折」1 级即可自动绕过正面护盾攻击侧后方，叠 2/3 枚大幅提升通用伤害与破盾倍率（最高 ×2）。"],
					["穿甲破盾", "「穿甲」额外增加穿透次数并大幅无视正面护盾减伤，满叠 3 枚护卫盾穿透率高达 85%。"]
				],
				"tip": "如果第 4 波以后觉得盾卫太硬，装 1–2 枚「偏折」或「穿甲」立刻豁然开朗。"
			}
		]
	},
	{
		"code": "04", "name": "持续伤害", "color": Display.HOT,
		"topics": [
			{
				"title": "持续伤害梯队分层", "tag": "功能换数值",
				"summary": "纯伤害持续效果输出最高，附带强控制/聚怪的持续伤害更低。",
				"points": [
					["纯伤害第一梯队", "不带控制的纯持续伤害输出最高：火焰场域 > 灼烧异常 > 中毒异常（中毒更持久）。"],
					["控制/功能梯队", "附带减速、眩晕或聚怪功能的持续区伤害显著更低：雷电场域 > 寒冰场域 > 引力黑洞。"],
					["冰火模块掉落波次", "「寒霜」与「灼烧」模块自第 2 回合起才进入战斗掉落、战利品与黑市商店池。"]
				],
				"tip": "打输出优先选纯火/灼烧/星环，选冰域和黑洞的核心价值在于控场、易伤与把怪聚成一团。"
			},
			{
				"title": "同源叠加衰减规则", "tag": "1 + 0.5 + 0.25",
				"summary": "同类持续效果叠加遵循等比衰减，最多叠加 3 层（封顶 1.75×）。",
				"points": [
					["伤害衰减公式", "同一目标同时吃到多块同类场域或多层同类异常（如多层灼烧/中毒）时，按最强 3 份以 1 + 0.5 + 0.25 叠加。"],
					["最高 1.75 倍", "第 4 份及以上的同源持续伤害不再额外叠加，避免单一效果无限滚雪球。"],
					["控制不叠加锁死", "减速与黑洞牵引只取最强单区生效，确保控制手感稳定不出现 100% 定身异常。"]
				],
				"tip": "单靠一种持续伤害叠满 3 层就会触顶，想进一步抬高持续秒伤需要搭配多种不同元素。"
			},
			{
				"title": "异源独立零衰减", "tag": "多元素混伤",
				"summary": "不同种类的持续伤害各自独立计算，互不稀释衰减。",
				"points": [
					["全额并行跳伤", "灼烧异常、中毒异常、火焰场域、寒冰场域、引力黑洞、雷电场域与星环燃烧区彼此独立 100% 结算。"],
					["羁绊放大收益", "同时挂载寒霜与灼烧不仅两路伤害全额生效，还会触发「冰火热震」融爆与 15% 易伤。"],
					["易伤乘区联动", "寒霜 ×2、冰域与引力 ×2 施加的易伤可同步放大全部持续伤害。"]
				],
				"tip": "黑洞聚怪 + 冰火热震挂易伤 + 火海/星环烧烤，是中后期融化厚血精英与首领的绝配。"
			},
			{
				"title": "全场场域数量限制", "tag": "场域与叠层",
				"summary": "场域达到上限后，继续铺设会替换旧场域。靠近的黑洞和重叠的星焰会优先合并。",
				"points": [
					["元素场域", "寒冰、火海、毒雾、雷池等全场同时最多存在 14 块，超出时自动淘汰最早生成的场域。"],
					["引力黑洞", "独立上限 2 座。已有 2 座时只替换旧黑洞，不挤占火海与冰域名额。相邻黑洞自动吞并，最多叠 3 层，扩大范围并增强引力。"],
					["星焰燃烧区", "全场上限 6 座。重叠时自动合并，每叠一层都会增伤，最多叠 4 层。"]
				],
				"tip": "想集中火力时，朝同一群敌人连续发射星环，让燃烧区叠层。"
			},
			{
				"title": "试制「星环」专属叠加", "tag": "持平灼烧 · 最高 4 层",
				"summary": "星环不走 1+0.5+0.25 衰减，拥有独一无二的物理吞并成长机制。",
				"points": [
					["单环持平纯灼烧", "作为试制核心，单座星环燃烧区的持续输出持平纯灼烧，穿透途经与命中末端均可触发。"],
					["吞并每层 +60%", "重叠的星环会自动吞并融合为更大范围的超级星环，每吞并 1 个增伤 +60%！"],
					["上限 4 层（2.8×）", "最多吞并至 4 层（1.0× → 1.6× → 2.2× → 2.8×），且完整继承角色与羁绊伤害倍率。"]
				],
				"tip": "配合「轻量核心」高频射速或「穿透 / 扇射」，能瞬间把星环叠满 4 层烧穿全场！"
			},
			{
				"title": "引力黑洞规则", "tag": "聚怪控场",
				"summary": "自动瞄准敌群中心聚怪，最多同时存在 2 座，靠近时最多叠 3 层。",
				"points": [
					["敌群质心吸附", "命中后优先在附近敌群中心展开黑洞，相邻黑洞会自动吞并扩大范围并增强牵引力。"],
					["独立同屏上限", "已有 2 座时，新黑洞只替换快消失的黑洞。未满 2 座时，若全场 14 块场域已满，仍会替换最早生成的场域。"],
					["重型抗性", "黑洞中心留有柔和视界区防敌机抖动；指挥官与首领自带重型抗性，不会被轻易拖走。"]
				],
				"tip": "黑洞把散开的小怪聚成一团后，搭配「爆炸」「穿甲」或「星环」可打出成倍清屏效率。"
			},
			{
				"title": "常见异常状态速查", "tag": "状态图标",
				"summary": "命中附着的各类状态效果一目了然。",
				"points": [
					["寒霜 / 易伤", "大幅降低敌机移速，叠加 2 枚或冰域附加 15%–18% 受到伤害提升。"],
					["灼烧 / 中毒", "持续造成火焰或毒素跳伤；灼烧满叠 3 枚时击杀燃烧敌机会引爆大范围炎浪。"],
					["感电 / 混乱 / 汲取", "超导冻雷可对寒缓敌机触发麻痹定身；汲取命中按冷却回复生命与护甲。"]
				],
				"tip": "敌机血条旁会浮现对应颜色的状态粒子，方便判断何时切入爆发收割。"
			}
		]
	},
	{
		"code": "05", "name": "黑市试制", "color": Display.IRIS,
		"topics": [
			{
				"title": "安全屋与黑市交互", "tag": "靠近按 F / 左键",
				"summary": "每清场一波进入安全屋，每 3 回合开启黑市商店。",
				"points": [
					["严格靠近交互", "地面 3 选 1 战利品、武器改装台、试制制作台、黑市商品与传送门均需走近后按 F 或左键交互。"],
					["自由试枪试技", "安全屋左上角提供全息沙袋，可随时开火或按 E 放技能实测伤害与全套特效。"],
					["黑市阶梯刷新与推荐", "黑市右下可刷新货架（单次商店内首刷 8G → 12G → 18G 阶梯递增，科技可首刷免费）；ECHO 会自动标出实用推荐商品。"]
				],
				"tip": "走进右侧传送门前会预览下一波是否是指挥官、首领或趣味奇遇，记得据此微调配装。"
			},
			{
				"title": "试制工坊与高瓦构筑", "tag": "单枚上限 64W",
				"summary": "每枚试制模块最多容纳 12 个玩法动作和 2 层外观。拖动滑条后，本机 AI 会实射 36 帧，实时核定功耗。",
				"points": [
					["同级效果", "元素场域、附加状态、特殊轨迹各可叠加最多 3 种不同子效果。例如沿途铺寒冰路径和牵引路径，在终点生成雷池。"],
					["安全矢量造型", "可选拳头、猫爪、盾牌、闪电等原型，或由外接 AI 用安全图形现场拼出造型。子弹越大，真实命中范围越广，功耗也越高。"],
					["金色稀品「纯电能」", "正式战役第 3 波起，黑市左下摊位有机会出售。购买后，本局供电上限永久 +6W。"]
				],
				"tip": "核定功耗超过当前可用供电时，可以先缩小子弹或降低伤害倍率。"
			},
			{
				"title": "实体试制制作台", "tag": "合成永久复用",
				"summary": "试制芯片不在黑市直售，须前往左下角实体制作台合成。",
				"points": [
					["唯一获取途径", "试制芯片不再随机掉落，黑市货架也不直接售卖；每 3 回合黑市左下角开放实体试制制作台。"],
					["配方消耗规则", "合成消耗配方引用的普通模块 + 紫色万能核心 + 信用点；合成后本局永久复用，不再单次熔毁。"],
					["智能可购排序", "制作台列表会自动按离可合成最近的距离排序，一眼看出哪张试制马上能做出来。"]
				],
				"tip": "如果瞄准了某张试制蓝图，前几波记得留意并保留它所需的普通弹道模块。"
			},
			{
				"title": "紫色万能核心", "tag": "上限 6 · 1:1 抵扣",
				"summary": "合成强力试制芯片的万能耗材，还能替补任意缺失模块。",
				"points": [
					["获取来源", "指挥官、首领、高波精英掉落、第 4 波起战利品及第 3 波起黑市底部中位固定供应。"],
					["携带上限折现", "最多携带 6 枚万能核心，满 6 枚后再次拾取或获得会自动折算为 +28G 信用点。"],
					["双重用途", "合成试制时，既用于支付非普通独有效果，多余万能核心还会自动 1:1 抵扣任意缺失的普通模块！"]
				],
				"tip": "差 1 枚稀有模块合不出试制时不用硬刷商店，直接用富余的万能核心 1:1 顶上即可。"
			},
			{
				"title": "默认库与自制库", "tag": "4 默认 + 20 自制",
				"summary": "官方试制与玩家自造试制彻底分舱管理，零占位冲突。",
				"points": [
					["🏛 默认试制库", "固定收录 4 枚风格迥异的官方试制（星环 / 霜痕 / 风铃 / 紫晶裂变），只读且永不可删除。"],
					["📦 玩家自制库", "独立容纳 20 枚自造试制芯片，在自由靶场打造保存后即可在战役制作台中合成使用。"],
					["快捷切换", "改装面板右下仓库与制作台弹窗顶部均提供「默认库 / 自制库」一键切舱按钮。"]
				],
				"tip": "在主界面或自由靶场可随时设计自己的专属试制芯片，并在实战中亲手合成爽玩。"
			}
		]
	},
	{
		"code": "06", "name": "战场成长", "color": Color("65AEFF"),
		"topics": [
			{
				"title": "战区战术机关", "tag": "借力清屏",
				"summary": "善用场内红黑炸药桶、液氮罐、电容柱、晶簇与诱饵柱，四两拨千斤。",
				"points": [
					["TNT 桶 & 液氮罐", "TNT 桶爆破伤敌我双方并击退撞墙晕眩（敌弹也会引爆）；液氮罐瞬间冻结周遭敌机并清除大范围敌弹。"],
					["电容柱 & 星能晶簇", "击碎高压电容柱释放连锁落雷麻痹周围敌群；击碎星能晶簇爆发大范围星能冲击波重创强敌。"],
					["诱饵柱 & 超导球", "打亮电磁诱饵柱吸引敌火 6 秒；奇遇超导球触发 3.5 秒无限弹药狂潮。"]
				],
				"tip": "把重装堡垒或精英群拉到炸药桶旁边一枪点爆，前期就能打出瞬间清屏的快感。"
			},
			{
				"title": "双向 45° 折射镜", "tag": "敌我通用",
				"summary": "场上棱镜可反射激光与子弹，同时对敌方弹幕生效。",
				"points": [
					["玩家借镜进攻", "激光与实弹击中 45° 折射镜自动按光学角度反弹，红蓝双光借镜融合可触发 +35% 超强紫光。"],
					["敌弹同样折射", "敌方子弹撞到折射镜也会发生反射（每发最多反射 2 次），切勿躲在镜子折角盲区吃暗箭。"],
					["棱镜迷宫与斜廊", "「棱镜迷宫」奇遇自带 6 面折射镜且折射增伤 +40%，「斜向棱镜走廊」地形也自带额外镜面。"]
				],
				"tip": "面对躲在柱子后面的狙击手，直接打折射镜拐弯狙杀非常解压。"
			},
			{
				"title": "战区信标规则", "tag": "占点 + 速通 +20%",
				"summary": "踩圈 2 秒占领赚外快；速通清场更可把剩余信标按 +20% 增值直接清算。",
				"points": [
					["过载充能圈", "奇数波与首领波刷新；站入发光青金圈内立刻获得 +25% 伤害与射速加成，每间隔随机时间换位。"],
					["信用信标（2s 占点）", "偶数波刷新（常规波 3 枚 / 指挥官波 4 枚）；站入黄圈累计 2.0 秒即爆出 +10G 并换位，中途躲弹离开仅暂停不清空。"],
					["速通 +20% 清算", "普通波 ≤18 秒 / 指挥官波 ≤28 秒清场时，剩余未占领信标自动按 +20%（12G/枚）增值直接结算，绝不惩罚清屏过快！"]
				],
				"tip": "前期火力不足时主动踩圈补经济；后期成型直接极速秒清拿 +20% 速通溢价，收益更高！"
			},
			{
				"title": "奇遇关卡与特色地形", "tag": "9 奇遇 · 10 地形",
				"summary": "丰富奇遇玩法与 10 套战术/抽象几何地形轮换登场。",
				"points": [
					["9 种趣味奇遇", "含蜂群潮汐（2.5× 轻甲清屏回弹）、精英狂潮（双倍掉率）、极速过载、超导过载场、棱镜迷宫、爆破工坊、赏金追猎、光栅阵与巨像盾阵。"],
					["10 种特色地形", "5 套战术实景（双翼/十字/斜廊/双核岛/散柱）+ 5 套抽象几何（太极旋臂/俄罗斯方块/回字井/琴键阵/星门菱阵），绝不连续重复。"],
					["高额奇遇回报", "顺利通关奇遇关卡额外奖励金币与核心晶体，是快速成型的捷径。"]
				],
				"tip": "「琴键韵律阵」适合反弹/穿甲，「回字核心井」适合黑洞聚怪炸桶，因地制宜更爽。"
			},
			{
				"title": "难度、波次与无尽", "tag": "五档挑战 · 每 6 层跃迁",
				"summary": "五档难度递增波数与压迫感，通关后可进入无尽模式冲层。",
				"points": [
					["五档战役规模", "Ⅰ 标准（7波）→ Ⅱ 高压（8波）→ Ⅲ 过载（9波）→ Ⅳ 裂变（10波·双首领）→ Ⅴ 深渊（12波·双首领·开局额外军费）。"],
					["机制怪解锁波次", "正面减伤的「棱镜护卫」与「强盾精英」严格自第 4 波起登场，前 3 波专注建立基础火力。"],
					["无尽曲线与超限成长", "无尽每满 6 层触发「深渊跃迁」全敌阶梯强化并赠额外金/晶体；每击破 1 位无尽首领更自动获得「无尽超限」（独立全伤 ×1.18 与 +2W 供电）助你冲刺高层！"]
				],
				"tip": "难度 Ⅳ/Ⅴ 分别在第 5/10 波与第 6/12 波迎战两位不同机制的随机首领，记得提前备好保命与破盾手段。"
			},
			{
				"title": "自由靶场与快捷键", "tag": "随时调试与切档",
				"summary": "熟练运用靶场与快捷键，调枪体验更丝滑。",
				"points": [
					["自由靶场全控", "支持顶部 1/2/3 切换三机师、按 E 试放技能、设置 1/2/3/5 靶机、无限血与移动开关，实时查看分靶与总 DPS。"],
					["常用快捷键", "I 属性面板 · H 羁绊图鉴 · N 试制工坊 · C 切换核心 · R 换弹/旋转 · F 靠近交互 · F7 星图 · F8 声画试听台。"],
					["切到新人档", "想重温新手教程可在设置或标题页一键切换新人体验档，原存档自动备份随时还原。"]
				],
				"tip": "拿不准某套芯片强不强时，先到自由靶场开「3 靶 + 无限血」实测 DPS 再进高难战役。"
			}
		]
	},
	{
		"code": "07", "name": "机师图鉴", "color": Display.EF_YELLOW,
		"topics": [
			{
				"title": "零式 · 霓虹", "tag": "均衡突击 · 星弧实弹",
				"portrait": {"kind": "char", "id": "vanguard"},
				"summary": "生命 55 · 护甲 32 · 移速 265 · +1W 供电 · 自带「加速」「速射」。",
				"points": [
					["A · 相位过载（机动爆发）", "1 格：瞬间满弹并进入 2.2s 相位加速，齐射 5 枚纯能量追猎针；2 格超载：3.2s 极限爆发 + 8 枚双扇追猎针。"],
					["B · 离子力场盾（清弹反制）", "1 格：展开 125px 脉冲盾清除近身敌弹、平滑震退敌机并回 +10 护甲，释放 8 道冲击波；2 格超载：165px 广域清弹 + 16 甲与 14 道冲击波。"],
					["纯技能独立规则", "两套主动技均继承武器伤害/射程/暴击等纯数值加成，但绝不触发子弹芯片特效。"]
				],
				"tip": "追求极速清屏与弹匣续航选 A「相位过载」；面对高密弹幕泰坦首领换 B「离子力场盾」容错极高。"
			},
			{
				"title": "星织 · 棱镜", "tag": "专属光束 · +2W 供电",
				"portrait": {"kind": "char", "id": "prism"},
				"summary": "生命 45 · 护甲 32 · 移速 255 · +2W 供电 · 唯一专属光学激光，自带「偏折」「加速」「高速」。",
				"points": [
					["A · 全息折光塔（炮台增伤）", "1 格：部署自动锁敌光束炮台（3.8s），站近塔圈内友方弹幕大幅增伤；2 格超载：双束高能折光塔（5.0s）与更大增幅光环。"],
					["B · 寒光折跃穹顶（控场破盾）", "1 格：展开 98px 寒光穹顶（4.2s），敌机减速 −42%、敌弹减速 −45%、附加易伤并周期脉冲破盾；2 格超载：132px 巨型穹顶（5.6s）。"],
					["光学构筑优势", "自带 +2W 供电与角色专属激光，可直玩红蓝折射融合紫光与高阶光束羁绊。"]
				],
				"tip": "站桩打桩输出选 A「全息折光塔」；高难弹幕密集或重盾波次切 B「寒光折跃穹顶」把敌弹压成慢动作。"
			},
			{
				"title": "绯刃 · 过载", "tag": "高机动爆发 · 星弧实弹",
				"portrait": {"kind": "char", "id": "striker"},
				"summary": "生命 45 · 护甲 25 · 移速 305 · 伤害 +24% · +1W 供电 · 最高移速与换弹速率，自带「重弹」「速射」。",
				"points": [
					["A · 绯红闪刃（线性瞬斩）", "1 格：无敌突进 190px 斩裂沿途敌机并释放 5 道飞刃；2 格超载：265px 广域穿刺瞬斩 + 8 道高伤飞刃，直穿致密弹幕。"],
					["B · 绯月回旋斩（原地清弹）", "1 格：原地展开 124px 绯月刃轮旋转 0.9s，劈碎近身敌弹并多段环斩，斩杀刷新冲刺并返 1.2 格充能；2 格超载：162px 双环旋风（1.3s）。"],
					["高速游击节奏", "护甲较薄但机动顶尖，善用冲刺与技能斩杀连动可在枪林弹雨中持续收割。"]
				],
				"tip": "需要长距离位移突袭狙击手/弱点选 A；面对蜂群潮汐或近身包围圈换 B 可连斩刷充能不断档。"
			}
		]
	},
	{
		"code": "08", "name": "敌机图鉴", "color": Display.RED,
		"topics": [
			{
				"title": "常规敌机群", "tag": "基础编制 · 6 类兵种",
				"portrait": {"kind": "squad", "id": "scout"},
				"summary": "战场主力编制，前 3 波为基础兵种，第 4 波起加入护盾机制怪与强盾精英。",
				"points": [
					["侦察蜂 & 棱镜护卫", "侦察蜂保持侧翼包夹间距齐射；棱镜护卫（W4+）正面持高减伤光盾，须用「偏折」绕盾/破盾或爆炸溅射破解。"],
					["重装堡垒 & 光棱狙击", "重装堡垒高耐久高射频扇幕压制；光棱狙击先拉出红线锁定再瞬发高伤射线（可借掩体截断红线）。"],
					["自爆机 & 赏金逃逸机", "自爆机高速冲撞近身自爆；赏金逃逸机现身于奇遇「赏金追猎」，倒计时归零前击毁掉落巨额信用点。"]
				],
				"tip": "优先点杀光棱狙击与贴脸自爆机；遇上棱镜护卫群直接带一枚「偏折」即可正面破盾绕后。"
			},
			{
				"title": "重装指挥官", "tag": "战区中 Boss · 高速机动",
				"portrait": {"kind": "enemy", "id": "commander"},
				"summary": "每 3 回合（非终波）登场；拥有 15% 外层护盾与 112 高巡航移速。",
				"points": [
					["高速巡航压迫", "持续横向高速拉扯并围绕玩家走位，切忌直线站桩对射。"],
					["三段交替火力", "轮番施放追踪扇幕、高速连射与交叉弹网，考验走位与冲刺无敌帧。"],
					["高价值战利品", "击破必定掉落紫色万能核心与丰厚信用点，并在本波后开启黑市安全屋。"]
				],
				"tip": "备好「索敌」或「寒霜」限制其高速走位，破除 15% 外盾后迅速交 2 格超载技能收尾。"
			},
			{
				"title": "星网主脑", "tag": "首领 · 相位转场",
				"portrait": {"kind": "boss", "id": "boss"},
				"summary": "难度 Ⅰ–Ⅲ 终波镇守首领，亦在无尽首领池轮换出场。",
				"points": [
					["50% 锁血转场", "耐久降至 50% 时触发 1.0 秒金色无敌相位屏障，清除场上弹幕、生成过载护盾并召唤 2 架护卫。"],
					["双阶段弹幕进化", "二阶段射频与螺旋/扇形弹幕全面提速，同时配合战区过载充能圈压迫走位。"],
					["反制要点", "无敌转场期间勿浪费爆发技能，优先清理召唤出的 2 架护卫快速回满技能能量。"]
				],
				"tip": "留 2 格技能到过载护盾开启瞬间破盾，避免在 50% 锁血无敌帧把大招打空。"
			},
			{
				"title": "折光织网者", "tag": "首领 · 节点光链",
				"portrait": {"kind": "boss", "id": "boss_prism_weaver"},
				"summary": "难度 Ⅳ/Ⅴ 与无尽高阶首领，依赖伴生棱镜节点构筑光学减伤网。",
				"points": [
					["折光节点减伤链", "场上每存活 1 座「折光节点」均通过青色光链大幅削减首领承伤，强打本体收益极低。"],
					["破节点 +25% 易伤", "击毁全部折光节点立即破链并令首领陷入短暂「+25% 破绽易伤」窗口。"],
					["反射狙击与折跃", "会布置临时折射镜发射拐弯激光并闪烁折跃，留意地面准星环及时撤离落点。"]
				],
				"tip": "永远第一时间集火打碎青色折光节点，随后趁易伤红环亮起倾泻全额火力！"
			},
			{
				"title": "深渊熔炉", "tag": "首领 · 熔岩与三层重甲",
				"portrait": {"kind": "boss", "id": "boss_abyss_forge"},
				"summary": "难度 Ⅳ/Ⅴ 与无尽高阶首领，三层重甲愈碎愈狂暴。",
				"points": [
					["熔岩冲撞与灼烧池", "周期亮起 0.65 秒橙红轨道后发起「熔核冲撞」并留下熔岩尾迹；熔岩池持续 3.5 秒，站入每秒承受 12 点灼烧伤。"],
					["三层重甲盾片", "周身环绕 3 层可碎橙金重甲，每击碎一层首领射频提升并触发旋转熔柱十字激光。"],
					["反制要点", "保持大范围绕圈走位，把熔岩池引向场地边缘，留出中央通道躲避旋转熔柱。"]
				],
				"tip": "用冲刺无敌帧横穿旋转熔柱比绕远路安全得多；带「偏折 / 穿甲」可更快剥离三层重甲。"
			},
			{
				"title": "极寒裁决", "tag": "首领 · 冰域与聚能冰冠",
				"portrait": {"kind": "boss", "id": "boss_cryo_arbiter"},
				"summary": "难度 Ⅳ/Ⅴ 与无尽高阶首领，大范围控场减速并可被打断蓄力。",
				"points": [
					["双阈值极寒冰域", "血量跌破关键阈值时在场内铺设六角寒冰领域（持续 6 秒），踏入者移速降低 −35%。"],
					["聚能冰冠打断机制", "周期展开旋转六芒冰冠蓄力；蓄力期间对其造成 ≥8% 最大耐久伤害即可强行打断！"],
					["打断破绽收益", "成功打断冰冠不但中止全屏冰暴，还令首领进入 +25% 破绽易伤状态。"]
				],
				"tip": "看到首领周身亮起金色进度圆环与六芒冰刺时，立刻交主动技和满弹爆发打断！"
			},
			{
				"title": "蜂巢母舰 · 赫拉", "tag": "整屏泰坦 · 右侧巨壁",
				"portrait": {"kind": "boss", "id": "boss_hive_sovereign"},
				"summary": "盘踞整个右侧战区的 584px 重装轨道母舰（1.55× 耐久），专属「登舰甲板掩体」与失衡击破条。",
				"points": [
					["双区受击与削韧分工", "命中右侧舰体造成 80% 伤 / 20% 削韧，直击发光中央核心造成 100% 伤 / 100% 削韧（进攻型 A 技能额外 +35% 削韧）！"],
					["护卫联结 −70% 与击破条", "护卫存活时张开满屏黄金护盾墙（−70% 伤）；击毁护卫 +22 失衡、清光整波额外 +25 失衡，连续两轮全清触发 6 秒深度瘫痪（全机停火 +50% 易伤）！"],
					["全舷四炮位横扫", "四座垂列副炮轮番横扫全屏，配合双机库光束与追踪蜂刺，善用左中三座防爆隔舱掩体拉扯。"]
				],
				"tip": "铁律：护卫一出立刻转火全清破除黄金护盾墙并暴涨失衡条，趁瘫痪 4.5–6 秒贴核倾泻大招！"
			},
			{
				"title": "星瀑炽天使", "tag": "整屏泰坦 · 顶部巨翼",
				"portrait": {"kind": "boss", "id": "boss_starfall_seraph"},
				"summary": "横跨屏幕顶部的 1060px 机械羽翼圣机（1.50× 耐久），专属纵版「星穹观星廊」与过载翼核击破。",
				"points": [
					["过载翼核点射破防", "每 10 秒点亮 2 座亮金「过载翼核」（持续 4.5 秒），点爆每座立灌 +30 失衡；连续两轮双破可打进 6 秒深度折翼瘫痪（停火 +50% 易伤）！"],
					["全翼命中与核心弱点", "扫射千像素机械羽翼造成 80% 伤（20% 削韧），穿弹直击顶部中央圣核享 100% 全额伤害与 100% 高效削韧。"],
					["半血星幕终章", "血量低于 50% 后无锁血直入终章，顶部天穹光环点亮，八重星瀑与双翼浪潮显著提速。"]
				],
				"tip": "纵版弹幕思路：平时站底部中央稳步穿缝，亮金过载翼核一出现立刻集火点爆抢打瘫痪窗口！"
			},
			{
				"title": "时律方尖碑", "tag": "整屏泰坦 · 右侧星盘",
				"portrait": {"kind": "boss", "id": "boss_chrono_monolith"},
				"summary": "盘踞整个右侧天幕的 576px 时轮方碑星盘（1.52× 耐久），专属「日晷回廊」与锚点连破瘫痪。",
				"points": [
					["极速相位 · 锚点连破瘫痪", "每击破 1 座青色「时律锚点」缓速敌弹、给 3.5 秒小易伤并灌入 +28 失衡；连续两轮全清双锚点直触发 6 秒深度停机瘫痪（+50% 易伤）！"],
					["凝滞反演 · 敌弹折返", "巨型指针化金定格，冻结全场敌弹 0.85 秒并拉出金线瞄准机师，解冻瞬间全屏敌弹折返急射！"],
					["上下方碑协同火力", "表盘主炮与上下方碑同步释放十二时辰弹幕与回弹波；命中方碑壁 80% 伤，中央核心 100% 伤并全额削韧。"]
				],
				"tip": "优先连清两轮青色锚点把方碑直接打入 6 秒大停机，凝滞金线亮起瞬间横向冲刺轻松规避折返！"
			}
		]
	}
]

static func _pane_rects(stage: Rect2) -> Dictionary:
	var pad := 12.0
	var gap := 10.0
	var inner_w := stage.size.x - pad * 2.0 - gap * 2.0
	var inner_h := stage.size.y - pad * 2.0
	var w1 := clampf(inner_w * 0.175, 114.0, 148.0)
	var w2 := clampf(inner_w * 0.255, 166.0, 214.0)
	var w3 := inner_w - w1 - w2
	var y0 := stage.position.y + pad
	var x1 := stage.position.x + pad
	var x2 := x1 + w1 + gap
	var x3 := x2 + w2 + gap
	return {
		"l1": Rect2(x1, y0, w1, inner_h),
		"l2": Rect2(x2, y0, w2, inner_h),
		"detail": Rect2(x3, y0, w3, inner_h)
	}

static func cat_rect(stage: Rect2, ci: int) -> Rect2:
	var l1: Rect2 = _pane_rects(stage).l1
	var count := CATEGORIES.size()
	var gap := 5.0
	var pad_y := 8.0
	var h := minf(52.0, (l1.size.y - pad_y * 2.0 - gap * float(count - 1)) / float(count))
	return Rect2(l1.position.x + 6.0, l1.position.y + pad_y + float(ci) * (h + gap), l1.size.x - 12.0, h)

static func topic_rect(stage: Rect2, cat_idx: int, ti: int) -> Rect2:
	var l2: Rect2 = _pane_rects(stage).l2
	var topics: Array = CATEGORIES[clampi(cat_idx, 0, CATEGORIES.size() - 1)].topics
	var count := maxi(1, topics.size())
	var top_y := l2.position.y + 40.0
	var avail_h := l2.end.y - top_y - 8.0
	var gap := 4.0 if count >= 7 else 6.0
	var h := minf(50.0, (avail_h - gap * float(count - 1)) / float(count))
	return Rect2(l2.position.x + 8.0, top_y + float(ti) * (h + gap), l2.size.x - 16.0, h)

# 返回 {"kind": "cat"/"topic"/"" , "index": int}
static func hit_test(stage: Rect2, cat_idx: int, mp: Vector2) -> Dictionary:
	for ci in CATEGORIES.size():
		if cat_rect(stage, ci).has_point(mp):
			return {"kind": "cat", "index": ci}
	var c_i := clampi(cat_idx, 0, CATEGORIES.size() - 1)
	var topics: Array = CATEGORIES[c_i].topics
	for ti in topics.size():
		if topic_rect(stage, c_i, ti).has_point(mp):
			return {"kind": "topic", "index": ti}
	return {"kind": "", "index": -1}

static func _wrap_lines(font: Font, text: String, max_w: float, size: int) -> Array[String]:
	var lines: Array[String] = []
	var cur := ""
	for i in text.length():
		var ch := text.substr(i, 1)
		if ch == "\n":
			lines.append(cur)
			cur = ""
			continue
		var cand := cur + ch
		if cur != "" and font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
			lines.append(cur)
			cur = ch
		else:
			cur = cand
	if cur != "" or lines.is_empty():
		lines.append(cur)
	return lines

static func _draw_wrapped(c: CanvasItem, font: Font, pos: Vector2, max_w: float, text: String, size: int, col: Color, line_h: float) -> float:
	var lines := _wrap_lines(font, text, max_w, size)
	var y := pos.y
	for ln in lines:
		c.draw_string(font, Vector2(pos.x, y), ln, HORIZONTAL_ALIGNMENT_LEFT, max_w + 4.0, size, col)
		y += line_h
	return y

static func draw_stage(c: CanvasItem, font: Font, stage: Rect2, cat_idx: int, topic_idx: int, mp: Vector2) -> void:
	var ci := clampi(cat_idx, 0, CATEGORIES.size() - 1)
	var cat: Dictionary = CATEGORIES[ci]
	var topics: Array = cat.topics
	var ti := clampi(topic_idx, 0, topics.size() - 1)
	var topic: Dictionary = topics[ti]
	var accent: Color = cat.color
	var panes := _pane_rects(stage)
	var l1: Rect2 = panes.l1
	var l2: Rect2 = panes.l2
	var det: Rect2 = panes.detail

	# 1. 最左：一级目录（终末地无框瑞士索引栏 · 选中态暖黄实心黑字 · 悬停左暖黄 trace，绝不反白）
	c.draw_rect(l1, Color("151517"))
	c.draw_line(Vector2(l1.end.x, l1.position.y), Vector2(l1.end.x, l1.end.y), Color(1.0, 1.0, 1.0, 0.10), 1.0)
	for i in CATEGORIES.size():
		var item: Dictionary = CATEGORIES[i]
		var r := cat_rect(stage, i)
		var sel := i == ci
		var hov := r.has_point(mp)
		var shift_x := 0.0
		if sel:
			c.draw_rect(r, Display.EF_YELLOW)
			Display.stripe_band(c, r, Color(Display.INK_DARK, 0.07), 8.5)
			c.draw_rect(Rect2(r.position.x, r.position.y, 3.5, r.size.y), Display.INK_DARK)
		else:
			shift_x = Display.ef_list_row(c, r, hov, false, Display.EF_YELLOW)
		var code_col := Color("3A3820") if sel else (Display.EF_YELLOW if hov else Display.DIM)
		var name_col := Display.INK_DARK if sel else (Display.EF_YELLOW if hov else Display.TEXT)
		c.draw_string(font, Vector2(r.position.x + 12.0 + shift_x, r.position.y + r.size.y * 0.40), String(item.code), HORIZONTAL_ALIGNMENT_LEFT, 32.0, 10, code_col)
		c.draw_string(font, Vector2(r.position.x + 12.0 + shift_x, r.position.y + r.size.y * 0.78), String(item.name), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18.0, 13, name_col)

	# 2. 中间：二级目录（无竖框瑞士列表线 · 悬停/选中左侧暖黄 trace + 微右移）
	c.draw_rect(l2, Display.SURFACE_SUB)
	c.draw_line(Vector2(l2.end.x, l2.position.y), Vector2(l2.end.x, l2.end.y), Color(1.0, 1.0, 1.0, 0.10), 1.0)
	c.draw_rect(Rect2(l2.position.x, l2.position.y, 64.0, 2.2), Display.EF_YELLOW)
	c.draw_string(font, Vector2(l2.position.x + 12.0, l2.position.y + 25.0), "%s  |  %d 项" % [String(cat.name), topics.size()], HORIZONTAL_ALIGNMENT_LEFT, l2.size.x - 24.0, 12, Display.CHAMPAGNE_INK)
	c.draw_line(Vector2(l2.position.x + 10.0, l2.position.y + 34.0), Vector2(l2.end.x - 10.0, l2.position.y + 34.0), Display.BORDER_STRONG, 1.0)
	for i in topics.size():
		var tp: Dictionary = topics[i]
		var r := topic_rect(stage, ci, i)
		var sel := i == ti
		var hov := r.has_point(mp)
		var shift2 := Display.ef_list_row(c, r, hov, sel, Display.EF_YELLOW)
		var ty := r.position.y + r.size.y * 0.5 + 4.5
		if sel:
			c.draw_rect(Rect2(r.position.x + 10.0, r.get_center().y - 2.5, 5.0, 5.0), Display.EF_YELLOW)
		var tx := r.position.x + (21.0 if sel else 12.0 + shift2)
		var tw := r.size.x - (34.0 if sel else 20.0)
		c.draw_string(font, Vector2(tx, ty), String(tp.title), HORIZONTAL_ALIGNMENT_LEFT, tw, 12, Display.EF_YELLOW if sel else (Display.INK_SLATE if hov else Display.READ_BODY))
		if sel:
			c.draw_string(font, Vector2(r.end.x - 16.0, ty), "▸", HORIZONTAL_ALIGNMENT_CENTER, 12.0, 13, Display.EF_YELLOW)

	# 3. 右侧大块：终末地中性深炭阅读区（含机师/敌机/首领 2D 实绘立绘框 + 暖黄小块标签 + 1px 瑞士横线）
	Display.ef_panel(c, det, Display.EF_YELLOW, false, 96.0, Display.SURFACE_ELEV)
	var pad_d := 18.0
	var dx := det.position.x + pad_d
	var dw := det.size.x - pad_d * 2.0
	var portrait: Dictionary = topic.get("portrait", {})
	var has_p := not portrait.is_empty()
	var head_x := dx + (86.0 if has_p else 0.0)
	var head_w := dw - (86.0 if has_p else 0.0)
	if has_p:
		var pbox := Rect2(dx, det.position.y + 14.0, 74.0, 74.0)
		c.draw_rect(pbox, Color("121316"))
		c.draw_rect(pbox, Color(accent, 0.45), false, 1.0)
		Display.brackets(c, pbox.grow(1.5), Display.EF_YELLOW, 7.0, 1.4)
		var pkind := String(portrait.get("kind", ""))
		var pid := String(portrait.get("id", ""))
		if pkind == "char":
			for ch in Roster.CHARACTERS:
				if String(ch.id) == pid:
					Roster.draw_character(c, ch, pbox.get_center() + Vector2(0.0, 5.0), 0.0, false, 0.0, 1.18, 0.0, false, Color.WHITE, false)
					break
		elif pkind == "squad":
			var sq_keys := ["scout", "warden", "bastion", "sniper"]
			for si in 4:
				var stex := Roster.get_enemy_sprite(sq_keys[si])
				if stex != null:
					var cell_p := pbox.position + Vector2(4.0 + float(si % 2) * 34.0, 4.0 + float(si / 2) * 34.0)
					c.draw_texture_rect(stex, Rect2(cell_p, Vector2(32.0, 32.0)), false)
		else:
			var etex := Roster.get_enemy_sprite(pid)
			if etex != null:
				c.draw_texture_rect(etex, pbox.grow(-4.0), false)
	var tag_txt := String(topic.tag)
	var tag_w := clampf(font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 20.0, 74.0, minf(168.0, head_w * 0.50))
	c.draw_string(font, Vector2(head_x, det.position.y + 32.0), String(topic.title), HORIZONTAL_ALIGNMENT_LEFT, head_w - tag_w - 8.0, 17 if has_p else 18, Display.INK_SLATE)
	var tag_r := Rect2(det.end.x - pad_d - tag_w, det.position.y + 14.0, tag_w, 22.0)
	c.draw_rect(tag_r, Display.EF_YELLOW)
	c.draw_string(font, Vector2(tag_r.position.x, tag_r.position.y + 15.5), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 10 if has_p else 11, Display.INK_DARK)
	var sum_lh := 16.5 if has_p else 18.0
	var y_cur := _draw_wrapped(c, font, Vector2(head_x, det.position.y + 54.0), head_w, String(topic.summary), 11 if has_p else 12, Display.INK_MUTED, sum_lh)
	var rule_y := maxf(y_cur - 3.0, det.position.y + (96.0 if has_p else 66.0))
	c.draw_line(Vector2(dx, rule_y), Vector2(det.end.x - pad_d, rule_y), Display.BORDER_STRONG, 1.0)
	y_cur = rule_y + (22.0 if has_p else 20.0)

	var body_sz := 11 if has_p else 12
	var body_lh := 15.8 if has_p else 17.5
	var pt_gap := 6.5 if has_p else 9.0
	var points: Array = topic.points
	for pt in points:
		var head := String(pt[0])
		var body := String(pt[1])
		c.draw_rect(Rect2(dx + 1.0, y_cur - 8.0, 5.0, 5.0), Display.EF_YELLOW)
		c.draw_string(font, Vector2(dx + 14.0, y_cur), head, HORIZONTAL_ALIGNMENT_LEFT, dw - 14.0, 12 if has_p else 13, Display.INK_SLATE)
		y_cur += 17.0 if has_p else 19.0
		y_cur = _draw_wrapped(c, font, Vector2(dx + 14.0, y_cur), dw - 14.0, body, body_sz, Display.READ_BODY, body_lh)
		y_cur += pt_gap

	var tip_txt := String(topic.get("tip", ""))
	if tip_txt != "":
		var tip_full := "实战建议  |  " + tip_txt
		var tip_lines := _wrap_lines(font, tip_full, dw - 24.0, 11 if has_p else 12)
		var tip_lh := 15.8 if has_p else 17.5
		var tip_h := 14.0 + float(tip_lines.size()) * tip_lh
		var tip_r := Rect2(dx, det.end.y - pad_d - tip_h, dw, tip_h)
		c.draw_rect(tip_r, Display.CHAMPAGNE_SOFT)
		c.draw_rect(tip_r, Color(Display.EF_YELLOW, 0.36), false, 1.0)
		c.draw_rect(Rect2(tip_r.position.x, tip_r.position.y, 3.5, tip_r.size.y), Display.EF_YELLOW)
		_draw_wrapped(c, font, Vector2(tip_r.position.x + 12.0, tip_r.position.y + 18.0), dw - 24.0, tip_full, 11 if has_p else 12, Display.CHAMPAGNE_INK, tip_lh)
