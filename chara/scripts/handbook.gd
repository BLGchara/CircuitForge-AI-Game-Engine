extends RefCounted

const Display = preload("res://scripts/instruments.gd")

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
				"summary": "三位机师拥有独立体能、专属武器与主动技。",
				"points": [
					["零式 · 霓虹", "均衡实弹突击，血厚甲稳，自带「加速」「速射」；主动技「相位过载」满弹速射并齐射追猎针。"],
					["星织 · 棱镜", "唯一拥有「角色专属光学激光」的机师，开局 +2W 供电；主动技部署「全息折光塔」增幅友弹并锁敌。"],
					["绯刃 · 过载", "最高移速与换弹速度、高爆发实弹，自带「重弹」「速射」；主动技「绯红闪刃」突进斩击清弹。"]
				],
				"tip": "新手推荐用「零式」稳步熟悉回路，想玩红蓝激光与折射镜反射光学首选「星织」。"
			},
			{
				"title": "星图科技与分支", "tag": "局外永久成长",
				"summary": "每局结算获得核心晶体，在主界面 F7 星图解锁永久强化。",
				"points": [
					["三线研发树", "涵盖火力供电、护甲生存、黑市经济三条科技线，解锁后对全模式永久生效。"],
					["A / B 技能分支", "在星图界面可随时免费切换三位机师的 A / B 两种主动技战术形态。"],
					["核心晶体来源", "推进波次、通关趣味奇遇关卡与无尽深渊跃迁均可获得大量核心晶体。"]
				],
				"tip": "前期优先点出开局 +1W 供电与黑市首刷免费，能显著提升前 3 波的发育顺滑度。"
			}
		]
	},
	{
		"code": "03", "name": "武器改装", "color": Display.MINT,
		"topics": [
			{
				"title": "枪械三种核心模式", "tag": "四维差异化",
				"summary": "改装台按 C 键或点击切换核心，自由定义枪械基础手感与上限。",
				"points": [
					["标准核心（均衡全能）", "18 W 供电 ｜ 伤害 100% ｜ 射速 100% ｜ 换弹 1.5 s。各项均衡，适合大多数双羁绊构筑。"],
					["增压核心（重炮大回路）", "26 W 供电 ｜ 伤害 +24%（激光 +15%）｜ 射速 -18% ｜ 换弹 2.2 s。超高瓦数，可塞多枚高耗芯片与试制打核爆。"],
					["轻量核心（极速高频流）", "14 W 供电 ｜ 伤害 -16%（激光 -10%）｜ 射速 +28% ｜ 换弹 0.9 s。超快倾泻与极短换弹，适合高频叠暴击/冰火/星环。"]
				],
				"tip": "前期芯片少时切「轻量核心」手感飞起；中后期高耗芯片与试制齐备后切「增压核心」释放满额火力。"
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
				"summary": "自动瞄准敌群中心聚怪，同屏上限 2 座且不挤占火冰域。",
				"points": [
					["敌群质心吸附", "命中后优先在附近敌群中心展开黑洞，相邻黑洞会自动吞并扩大范围并增强牵引力。"],
					["独立同屏上限", "场上最多同时存在 2 座引力黑洞，新生成时只替换快消失的黑洞，绝不会顶掉火海与冰域。"],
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
					["黑市刷新与推荐", "黑市右下可花金币刷新货架；ECHO 会结合你的当前配装与血量标出实用推荐商品。"]
				],
				"tip": "走进右侧传送门前会预览下一波是否是指挥官、首领或趣味奇遇，记得据此微调配装。"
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
				"summary": "善用场内红黑炸药桶、液氮桶与电磁诱饵柱，四两拨千斤。",
				"points": [
					["敌我双伤炸药桶", "打爆引发大范围高伤爆破、连锁引爆并击退撞墙晕眩；注意敌弹也能点爆，别贴桶站桩！"],
					["液氮寒霜桶", "引爆瞬间冻结周围敌机并直接清除大范围敌方弹幕，绝境保命神物。"],
					["诱饵柱与超导球", "打亮电磁诱饵柱可吸引周边敌机火力；奇遇超导球触发 3.5 秒无限弹药狂潮。"]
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
				"title": "战区信标规则", "tag": "随机刷新 · 单波限量",
				"summary": "战场周期出现增益圈与信用信标，有总次数上限不可无限刷钱。",
				"points": [
					["过载充能圈", "站入发光青金圈内立刻获得 +25% 伤害与射速加成，每间隔随机时间换位，单波存在上限。"],
					["信用信标（限量）", "随机间隔（6.5–11.5 秒）在场内刷新产金 +10G，普通波最多触发 3 次、首领波最多 4 次，用完自动消失。"],
					["清场自动停机", "波次清场出现中央跃迁黑洞后，场上剩余信标立刻停机回收。"]
				],
				"tip": "看到信用信标倒计时快满时顺路收金币即可，不用刻意留怪拖时间。"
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
					["无尽每 6 层深渊跃迁", "进入无尽模式后每满 6 层触发一次「深渊跃迁」：全敌强韧与攻势阶梯跃升，并附赠丰厚额外金币与核心晶体。"]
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
	var gap := 8.0
	var pad_y := 10.0
	var h := minf(60.0, (l1.size.y - pad_y * 2.0 - gap * float(count - 1)) / float(count))
	return Rect2(l1.position.x + 6.0, l1.position.y + pad_y + float(ci) * (h + gap), l1.size.x - 12.0, h)

static func topic_rect(stage: Rect2, cat_idx: int, ti: int) -> Rect2:
	var l2: Rect2 = _pane_rects(stage).l2
	var topics: Array = CATEGORIES[clampi(cat_idx, 0, CATEGORIES.size() - 1)].topics
	var count := maxi(1, topics.size())
	var top_y := l2.position.y + 42.0
	var avail_h := l2.end.y - top_y - 10.0
	var gap := 7.0
	var h := minf(52.0, (avail_h - gap * float(count - 1)) / float(count))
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

	# 1. 最左：一级目录（A 骨哑光钛灰工业索引栏 · 选中态实心警示黄反相）
	c.draw_rect(l1, Color("15181E"))
	c.draw_rect(l1, Display.BORDER, false, 1.0)
	for i in CATEGORIES.size():
		var item: Dictionary = CATEGORIES[i]
		var r := cat_rect(stage, i)
		var sel := i == ci
		var hov := r.has_point(mp)
		if sel:
			c.draw_rect(r, Display.SOLAR)
			c.draw_rect(Rect2(r.position.x, r.position.y, 4.0, r.size.y), Color.WHITE)
		elif hov:
			c.draw_rect(r, Display.PORCELAIN)
		else:
			c.draw_rect(r, Color("1D2129"))
			c.draw_rect(r, Display.GRID, false, 1.0)
		var code_col := Display.INK_DARK if (sel or hov) else Display.DIM
		var name_col := Display.INK_DARK if (sel or hov) else Display.TEXT
		c.draw_string(font, Vector2(r.position.x + 12.0, r.position.y + r.size.y * 0.40), String(item.code), HORIZONTAL_ALIGNMENT_LEFT, 32.0, 10, code_col)
		c.draw_string(font, Vector2(r.position.x + 12.0, r.position.y + r.size.y * 0.78), String(item.name), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18.0, 13, name_col)

	# 2. 中间：二级目录（A→B 过渡浅银瓷灰栏 · 选中态纯白卡 + 冰晶蓝左标）
	c.draw_rect(l2, Display.PORCELAIN_SOFT)
	c.draw_rect(l2, Display.PORCELAIN_BORDER, false, 1.2)
	c.draw_rect(Rect2(l2.position.x, l2.position.y, l2.size.x, 2.5), Display.CHAMPAGNE)
	c.draw_string(font, Vector2(l2.position.x + 12.0, l2.position.y + 25.0), "%s · %d 项" % [String(cat.name), topics.size()], HORIZONTAL_ALIGNMENT_LEFT, l2.size.x - 24.0, 12, Display.INK_SLATE)
	c.draw_line(Vector2(l2.position.x + 10.0, l2.position.y + 34.0), Vector2(l2.end.x - 10.0, l2.position.y + 34.0), Display.PORCELAIN_BORDER, 1.0)
	for i in topics.size():
		var tp: Dictionary = topics[i]
		var r := topic_rect(stage, ci, i)
		var sel := i == ti
		var hov := r.has_point(mp)
		if sel:
			c.draw_rect(r, Color.WHITE)
			c.draw_rect(r, Display.CERULEAN, false, 1.3)
			c.draw_rect(Rect2(r.position.x, r.position.y, 3.5, r.size.y), Display.CERULEAN)
		elif hov:
			c.draw_rect(r, Color("F8FAFD"))
			c.draw_rect(r, Display.PORCELAIN_BORDER, false, 1.0)
		else:
			c.draw_rect(r, Color("EDF2F8"))
			c.draw_rect(r, Color(Display.PORCELAIN_BORDER, 0.72), false, 1.0)
		var ty := r.position.y + r.size.y * 0.5 + 4.5
		if sel:
			Display.diamond(c, Vector2(r.position.x + 12.0, r.get_center().y), 3.0, Display.CERULEAN, true)
		var tx := r.position.x + (21.0 if sel else 12.0)
		var tw := r.size.x - (34.0 if sel else 20.0)
		c.draw_string(font, Vector2(tx, ty), String(tp.title), HORIZONTAL_ALIGNMENT_LEFT, tw, 12, Display.INK_SLATE if sel else (Display.CERULEAN if hov else Color("3B4B64")))
		if sel:
			c.draw_string(font, Vector2(r.end.x - 16.0, ty), "›", HORIZONTAL_ALIGNMENT_CENTER, 12.0, 14, Display.CERULEAN)

	# 3. 右侧大块：B 润「星穹瓷白」高对比阅读白皮书（墨蓝正字 + 香槟星轨分隔 + 暖金建议卡）
	Display.porcelain_card(c, det, Display.CERULEAN, 0.0, Display.PORCELAIN)
	var pad_d := 20.0
	var dx := det.position.x + pad_d
	var dw := det.size.x - pad_d * 2.0
	var tag_txt := "◇ " + String(topic.tag)
	var tag_w := clampf(font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22.0, 86.0, 174.0)
	c.draw_string(font, Vector2(dx, det.position.y + 34.0), String(topic.title), HORIZONTAL_ALIGNMENT_LEFT, dw - tag_w - 10.0, 18, Display.INK_SLATE)
	var tag_r := Rect2(det.end.x - pad_d - tag_w, det.position.y + 15.0, tag_w, 24.0)
	c.draw_rect(tag_r, Display.CERULEAN_SOFT)
	c.draw_rect(tag_r, Color(Display.CERULEAN, 0.45), false, 1.0)
	c.draw_string(font, Vector2(tag_r.position.x, tag_r.position.y + 16.5), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 11, Display.CERULEAN)
	var y_cur := _draw_wrapped(c, font, Vector2(dx, det.position.y + 58.0), dw, String(topic.summary), 12, Display.INK_MUTED, 18.0)
	# B 润香槟星轨细线 + 菱形中点
	var rule_y := y_cur - 3.0
	c.draw_line(Vector2(dx, rule_y), Vector2(det.end.x - pad_d, rule_y), Display.PORCELAIN_BORDER, 1.0)
	Display.diamond(c, Vector2(dx + 4.0, rule_y), 3.2, Display.CHAMPAGNE, true)
	y_cur += 16.0

	# 核心规则要点列表（自动换行，深墨蓝高对比零眼累）
	var points: Array = topic.points
	for pt in points:
		var head := String(pt[0])
		var body := String(pt[1])
		Display.diamond(c, Vector2(dx + 4.5, y_cur - 4.5), 3.2, Display.CERULEAN, true)
		c.draw_string(font, Vector2(dx + 15.0, y_cur), head, HORIZONTAL_ALIGNMENT_LEFT, dw - 15.0, 13, Display.INK_SLATE)
		y_cur += 19.5
		y_cur = _draw_wrapped(c, font, Vector2(dx + 15.0, y_cur), dw - 15.0, body, 12, Color("384862"), 17.8)
		y_cur += 10.0

	# 底部实战建议卡（B 润香槟暖白底 + 金左标）
	var tip_txt := String(topic.get("tip", ""))
	if tip_txt != "":
		var tip_full := "◇ 实战建议：" + tip_txt
		var tip_lines := _wrap_lines(font, tip_full, dw - 26.0, 12)
		var tip_h := 16.0 + float(tip_lines.size()) * 17.8
		var tip_r := Rect2(dx, det.end.y - pad_d - tip_h, dw, tip_h)
		c.draw_rect(tip_r, Display.CHAMPAGNE_SOFT)
		c.draw_rect(tip_r, Color(Display.CHAMPAGNE, 0.55), false, 1.0)
		c.draw_rect(Rect2(tip_r.position.x, tip_r.position.y, 3.5, tip_r.size.y), Display.CHAMPAGNE)
		_draw_wrapped(c, font, Vector2(tip_r.position.x + 13.0, tip_r.position.y + 20.0), dw - 26.0, tip_full, 12, Display.CHAMPAGNE_INK, 17.8)
