# HANDOFF.md · 多助手交接单（GPT ↔ Antigravity）

> **交接原则**：每次切换 AI 助手（例如桌面版 GPT 的 5 小时额度低于 10%）前更新本文件；接棒方先读 `AGENTS.md` 和本文件，再结合 `git status` / `git diff` 继续开发。

---

## 快捷交接口令（直接复制使用）

- **当桌面版 GPT 额度快低于 10% 时，发给 GPT**：
  > 你的额度快不够了，我们准备交接给 Antigravity。请严格按根目录 `HANDOFF.md` 的格式，整理并输出（或直接更新）本次的「当前目标、已改动文件、未完成清单、关键设计与踩坑、当前测试状态、下一步第一步该做什么」。不要遗漏刚改完但还没测的细节。

- **切到 Antigravity 接棒时，发给 Antigravity**：
  > 请读取 `F:\godot\AGENTS.md` 和 `F:\godot\HANDOFF.md`，再看下 `git status` 和 `git diff`，从当前进度接棒继续开发。

- **从 Antigravity 交回给桌面版 GPT 时，发给 GPT**：
  > 我刚才让 Antigravity 接棒推进了一段，请先阅读 `F:\godot\AGENTS.md` 和 `F:\godot\HANDOFF.md`，查看最新进度后继续下一步。

---

## 1. 当前版本与基线状态

- **更新日期**：2026-12-31
- **当前更新者**：Antigravity (Gemini 接棒全栈收口交付 `v0.95` 停靠式终末地试制工坊并推送 GitHub)
- **当前版本**：`v0.95`（架构深度拆分 + 引擎级高弹幕性能优化、上限扩容、4 处边界修复、30 场双人格平衡复审、安全矢量微 DSL 12+2/64W 试制工坊、终末地风格自由靶场一体化停靠工坊、主弹→分裂/环爆双阶段造型切换、超电无限模式确认、未保存退出守卫与无头化收口）
- **目标方向**：对标 **TapTap AI 游戏引擎开发实习生**（引擎↔AI 通信模块、动态资源隔离与安全沙盒、AI 辅助开发工具链、开源引擎二次开发/C++ 原型）

## 2. 本次已完成工作

- **第 70 波 · `v0.95` 收口：第二轮大文件拆分（`arena.gd` 降至 4,967 行 + `smoke.gd` 五套件化）、4 处边界修复与新上限 30 场双人格平衡审计（Gemini 独立全栈交付）**：
  - **大文件第二轮拆分（提交 `594fda0`）**：
    - `chara/scripts/arena.gd` 再抽出 `arena_input.gd`（568 行，输入/Esc/教学/按钮交互）与 `arena_wave.gd`（863 行，波次/地形/奇遇/道具引爆），`arena.gd` 降至 **`4,967` 行**（相对原 `10,016` 行瘦身 **-50.4%**）；
    - `chara/tests/smoke.gd`（原 `8,420` 行）拆分为 `616` 行调度入口 + `chara/tests/suites/{suite_core,suite_mid,suite_ui_forge,suite_combat,suite_modern}.gd`（781–2,198 行），100% 保留原有参数并新增 `--only <core|mid|ui|combat|modern>` 分套件秒测。
  - **4 处边界修复与代码清理**：
    - **外挂工作台对齐 20 动作/7 步**：`CircuitForge/main.gd` 补齐 `visual/zone/status/motion/utility/nova/bounce/pierce` 表单控件与 7 步紧凑排版；`CircuitForge/viewer.gd` 接入自定义外观弹 `draw_custom_bullet()` 与星环融合层数/闪光渲染；`CircuitForge/forge.py` 更新 `SCHEMA` 至 20 动作 + `1–6` 玩法 + 最多 `1` 外观；`CircuitForge/ai_evolver.py` 将 `nova` 纳入 `_estimate_branches()` 与变异裁剪循环（并加防死循环守卫）；
    - **静态地图 `SubViewport` 缓存升级**：`arena_render.gd` 提取 `_static_map_cache_key(host, dpi)` 纳入 `terrain_id` 与 DPI 缩放（`1.0×–2.0×` 按 0.25 档对齐），1080p 下以 `1842×942` 锐利烘焙；`arena.gd` `_exit_tree()` 移除子节点冗余 `queue_free()`；
    - **炸药桶同帧击退同步空间网格**：`arena_wave.gd` `_detonate_barrel_tnt()` 在 `advancing_shots` 期间对击退后的敌机即时刷新 `host._enemy_grid.insert(...)`；
    - **清理死常量与补齐回归**：移除 `arena.gd` 未使用的 `CAP`/`MAX_SPARKS`/`MAX_RIPPLES` 与 `lab.gd` 未使用的 `MAX_SPARKS`/`MAX_RIPPLES`（保留 `arena.CHARGE_RULE` 与 `lab.CAP`）；在 `suite_modern.gd`、`CircuitForge/verify.gd` 与 `test_mcp.py` 补充全部专项回归。
  - **敌我子弹防卡墙、真倒计时进度环、敌弹两趟合批与方案 2 特效池扩容（v0.95 深度精修）**：
    - **倒计时与预警 100% 同步**：`arena.gd` `spawn_enemy_bullet()` 记录 `split_max_t` / `delay_max` / `stasis_max_t`（并顺带修复原先 `opts` 漏透传 `stasis_t`/`stasis_redirect` 的隐性缺陷）；`arena_render.gd` 将子母重弹（`cluster`）与时律凝滞敌弹（`stasis_t`）由固定空转弧改为真实 `0° → 360°` 进度环（临爆前 `0.18s` 金白快闪），`delay > 0` 蓄力弹升级为平滑收缩红色跃迁预警环；`arena_wave.gd` + `roster.gd` 为连锁 TNT 补 `fuse_max_t = 0.14` 消除引信跳变；`boss_director.gd` 统一织光者子母弹为 `9.5px` 大球并为 `frost_fan`（寒冰青蓝）/ `prism_fan`（棱镜紫青）区分专属光束色与预警收紧梯度，`laser_grid` 补齐两头 `10px` 核心条；
    - **敌我弹幕彻底根治卡墙/嵌墙/贴镜**：敌弹出生越界自动拉回安全边距、延迟弹落掩体内自动外推，墙面反弹（含玩家 `ricochet` 与 `Fusion.reflect()`）全线改用 `absf / -absf` 法向定向反射，大球（`≥8px`）按半径余量判撞墙/掩体防半嵌入，子母弹未转满撞墙/掩体按方案 A 撞碎消散+留火星与波纹（不隔墙背刺），爆裂点避开掩体；玩家弹射弹陷入掩体自动最短轴逃逸推出；敌我折射镜均改用「法线+反射方向」双重推出；
    - **热路径加速与方案 2 特效保真扩容**：`arena_render.gd` + `instruments.gd`（新增 `_ensure_disc_tex()`）为 `>36` 发高密敌弹实现两趟合批（Pass 1 单次 `draw_multiline_colors` 按弹种渐隐尾迹 + Pass 2A 锐利圆盘贴图保留暗黑高对比描边与亮白核 + Pass 2B 保留全部花式矢量造型），补齐自定义外观弹全 10 种外形静态顶点缓存；`arena.gd` 敌机/敌弹热循环去开方并修复 `tech_break_nova` 击退网格同步；`sandbox_budget.gd` 扩容标准/高配特效池（`96/144` 火星、`28/40` 波纹）并新增 `push_ripple(..., important=true)` 满池挤出最老残影绝不丢大特效；清理 5 处死常量，全量门禁 `5927 + 275 + 209 + 16` 全绿零脚本报错 + RTX 4060 实机对比图全绿。
    - **激光音效回退原版无缝底鸣并移除命中鼓点（`sfx.gd` / `arena.gd` / `arena_wave.gd` / `lab.gd`）**：按玩家实机手感反馈完整恢复初代 `180 / 270 / 360 Hz` 纯五度无缝循环激光底鸣（`beam_player` 随蓄能平滑滑升音高），同时移除激光持续照射敌机、护盾、试枪木桩与战场道具时每 `160 ms` 触发的 `laser_hit` / `laser_hit_full` 周期性鼓点（保留音频目录 29 项与棱镜塔/连锁闪电单次音效），并在 `suite_modern.gd` 补齐防鼓点回归校验。
    - **三机师同画风 Q 版新皮肤实装、主界面配乐文艺命名与主页/战斗配乐独立静音（`chara/assets/chars/*.png` / `sfx.gd` / `profile.gd` / `game.gd` / `arena*.gd` / `audio_studio.gd`）**：生成并精抠对齐 3 位同画风 `256×256 RGBA` Q 版小人覆盖 1/2/3 号机师（1 号位迷迭香持步枪+双浮游盾、2 号位爱丽丝持超新星光束炮+镂空几何光环、3 号位洛茜持战术长刃）；按实听曲风为主界面 3 曲文艺命名为「星尘余弦 / 微光琴匣 / 极夜频率」；拆分 `bgm_muted`（主界面配乐）与 `combat_bgm_muted`（战斗/首领/安全屋局内配乐，白名单扩至 14 项）并在主页设置页、战内暂停偏好页与试听台同步独立控制，静音主界面配乐不再中断战斗音乐。
    - **安全矢量图元微 DSL、12+2 / 同层最多 3 效果、64W 连续平衡、直观工坊滑块与黑市金色「纯电能 +6W」（Gemini 架构把关 + GPT `gpt-6.3-astra / ultra` 协同交付）**：
      - **引擎白名单与沙盒双端同步（`pattern.gd` / `CircuitForge/sandbox.py` / `mcp_runner.gd` / `prompt_parser.py`）**：单试制模块放宽至 **`12` 玩法 + `2` 外观层**、功耗上限扩至 **`64W`**（连续 `4–64W` AI 36 帧实射定瓦）；`zone` / `status` / `motion` 同层最多 **3 种不同子效果**共存（`utility` 2 种共存）；新增 `damage`（`0.5×–3.0×` 实弹/激光通用威能倍率）动作；`visual` 新增 `shape = "custom"` 安全矢量图元微 DSL（1–8 块 `circle/rect/capsule/poly`、`mirror_y` 对称、严格 `[-12,12]` 安全盒与敌弹隔离 4 色槽、零 `eval`）。
      - **64×64 SDF 自动描边烘焙 + 尺寸联动判定与功耗（`instruments.gd` / `circuit.gd` / `arena.gd` / `lab.gd` / `arena_render.gd`）**：纯 CPU 抗锯齿 SDF 并集光栅化 + 自动深色外轮廓描边 + 规范字符串键 64 项 FIFO 缓存（无头可用，240 发双层提交 `3.964 ms`）；子弹缩放（`0.75–1.55×`）联动真实碰撞半径（`4.5–9.3 px`，空间网格同步扩至 `+12 px`）并计入 AI 定瓦，移除外观 `0W` 标示。
      - **离线/外接 AI + 工坊体验升级（`nl_forge.gd` / `api_auditor.gd` / `forge_modal.gd`）**：内置拳头/猫爪/爱心/闪电/盾牌/齿轮/火箭/折扇/十字星/皇冠/骨刺/钥匙等 12 种矢量原型 + 模糊词自动补全 + `ECHO 创意随机` 多维预输入；外接 API 提示词升级画板语法与拳头范例；工坊新增顶部醒目 `W / 64W` 标牌、右侧 `104×104` 实时动画预览窗、常驻 5 根核心手感滑块（伤害/弹速/耗弹/子弹尺寸/自转）、11 个一键加积木按钮与动态专属效果滑块。
      - **黑市金色稀品「⚡ 纯电能（+6W）」与机制手册补全（`shop_room.gd` / `advisor.gd` / `handbook.gd`）**：战役第 3 波起黑市左下摊位 18% 概率刷新金色稀品「纯电能」（永久 `+6W` 供电上限，ECHO 导购优先级 92）；机制手册新增「全场场域数量限制」（14 元素场域 / 2 引力黑洞 / 6 星焰区）与「试制工坊与高瓦构筑（12+2 / 64W / 纯电能）」条目。
    - **终末地风格（`endfield-ui`）自由靶场一体化停靠工坊、主弹→分裂/环爆双阶段造型切换、超电无限模式引导与未保存退出守卫（GPT 搭骨架 → 额度耗尽由 Gemini 无缝接棒排障、视觉精修、补全回归并推送 GitHub）**：
      - **自由靶场停靠一体化工作台（`lab.gd` / `forge_modal.gd`）**：靶场按 `N` 或点 `✦ 试制工坊 N` 不再弹窗遮屏，而是无缝停靠融合——左上自动切换半高实时可射靶区 `DOCK_FIELD`（`236px` 高，支持边调滑条边开火/走位/换机师/`P` 切电）、中左保留并上移主动技/分支切换/羁绊条、左下铺开 `SLIDER_DOCK` 双列宽敞大字号（`13–14px`）实时热同步滑条区、右侧 `DOCK_CARD` 承接完整工坊主面板（内嵌 `-45°` 顶栏斜纹、终末地暖黄主行动键、全控件 `≥13px` 无 `11px` 挤字）；黑市/局外仓库模态窗同步升级终末地大字号与双页签布局。
      - **主弹 ➔ 分裂/环爆 双阶段造型语义（`circuit.gd` / `arena.gd` / `arena_render.gd` / `lab.gd` / `instruments.gd` / `nl_forge.gd` / `api_auditor.gd`）**：两枚 `visual` 槽位明确为主弹造型（`visuals[0]`）与分裂/环爆/命散后子弹造型（`visuals[1]`），主弹单层纯净绘制不叠绘，分支出膛瞬间切换至第二阶段造型与尺寸；工坊预览盒升级为 `主弹 ➔ 分裂/环爆` 并排动态演进预览；修复「分裂3发，…分裂后变成…」触发重复二次分裂的自然语言解析细节。
      - **超电无限模式引导 + 未保存退出守卫（`forge_modal.gd` / `lab.gd`）**：限电模式下点击 `⚡ 装入试用` 若超限则弹出确认窗询问是否一键切入无限电力并试用；存在未保存改动时退出工坊自动弹出「💾 保存并退出 / 不保存直接退出 / 继续编辑」三选确认，无改动或已保存时静默直接关闭。
      - **全量验收与远端同步**：扩充 `suite_ui_forge.gd`、`suite_modern.gd` 与 `verify.gd` 回归，4 门禁全部 `0` 失败——`smoke.gd` 无头 **`6093 / 6093`**、`--v510-window` 实机窗口 **`305 / 305`**、`verify.gd` **`370 / 370`**、`test_mcp.py` **`18 / 18`** + RTX 4060 四屏实机截屏审图全绿。
    - **工坊交互精修、全界面去顶部三色彩条、方案 A 语义联动激光造型与冰圈护眼防频闪（Gemini 全面体检与独立交付）**：
      - **上下防截断与一键删除模块（`forge_modal.gd` / `lab.gd`）**：配方框升级为两行换行 `PromptBox`（`TextEdit` 兼容封装，回车刷新不插换行且打字自动屏蔽靶区走位与开火），底部状态/报错栏放开两行完整显示，预览摘要增高防截断；左下 `SLIDER_DOCK` 顶部新增 `已装积木(点×删)` 快捷删除条（支持删除任意文本/按钮加入的积木，仅剩 1 步防清空），右侧「＋ 添玩法积木」同步升级为开关态（已装显示 `✓ 名称 ×`，再点即卸）。
      - **全界面移除顶部三色彩条（`game.gd` / `lab.gd` / `arena_render.gd` / `panel.gd` / `tech_modal.gd` / `audio_studio.gd`）**：彻底清理全部 9 处 `Display.tricolor_rule(...)`，回归干练纯深炭与细边框。
      - **方案 A 语义联动激光造型（`beam.gd` / `instruments.gd` / `lab.gd` / `arena_render.gd`）**：激光主束自动继承 `visuals[0]` 配色与粗细微调，按尾迹/叠饰渲染双股螺旋丝带、流光剑气/花瓣/星火与枪口聚能装饰环，在光束末端投射半透明主题造型印记；分叉子光束自动切换至 `visuals[1]` 第二阶段造型，工坊预览盒同步支持激光语义预览（`主束 ➔ 分叉/环爆`）。
      - **冰圈与地面场域防频闪护眼重做（`circuit.gd` / `beam.gd` / `instruments.gd`）**：所有地面场域新增 `0.16s` 出生淡入与超限顶替 `0.22s` 柔和消融残影队列（`fading_zones`，零伤害/减速副作用）；激光 `zone_points("trail")` 改为 16px 分档步长 + 分支独立起算，配合连续激光/寒霜原地续时（`renew_pad`）彻底消除 5Hz 搬家频闪；柔化 `_ice_crystal` 磨砂冰晶质感与 `volt`/`burn_zone`/波纹高频闪动。全量 4 门禁 `6105 + 305 + 370 + 18` 零失败 + RTX 4060 三屏实机复审全绿，已提交推送至 `origin/main`。
  - **移除旧外挂 GUI 工作台与 `Forge.cmd`（按方案 A 零依赖无头化）**：
    - 彻底删除 `chara/Forge.cmd`、`CircuitForge/{forge.py,main.gd,viewer.gd,dialogs.gd,keys.gd,test_forge.py,requirements.txt}`、`CircuitForge/vendor/` 与旧版工作台截图目录 `CircuitForge/docs/`；游戏本体 `chara/` 与游戏内试制工坊/黑市制作台 100% 完整保留；
    - 抽取零第三方依赖的 `CircuitForge/prompt_parser.py` 与纯无头 `CircuitForge/presets.gd`，无缝承接 `mcp_server.py` / `mcp_runner.gd` / `verify.gd` 共享逻辑，并在 `test_mcp.py` 补齐离线解析与多轮澄清单测，整个 `CircuitForge/` 现为 100% Python 标准库零外部包依赖。
  - **新弹幕上限（96/160/240）30 场双人格平衡复审 + RTX 4060 实拍**：
    - `python CircuitForge/balance_auditor.py --write-report` 全量 30 场复测判定 **`HEALTHY`（0 异常 · 16/16 飞行模块全 `OK` · 8 蓝图 `5.7–12.4 dmg/W` · 三机师拟人 DPS 极差 `16.4%` · 拟人 Diff 3 胜率平滑升至 `33.3%` · 黑市均持 `190.4 G`）**；
    - RTX 4060 1080p（`1.5×` DPI，`SubViewport 1842×942`）实拍验收地图边框、地形等高线与 201 发合批弹幕像素对齐锐利无偏移。
- **第 69 波 · `v0.95` 跨端配方校验对齐、满上限防空耗、万行 `arena.gd` 三模块拆分、高弹幕热循环/渲染合批优化与 `96/160/240` 上限扩容（Gemini 独立全栈交付，按 A→B→C 三节点推进）**：
  - **节点 A · 跨端校验与满上限开火根治（提交 `a35b23e`）**：
    - `CircuitForge/sandbox.py` + `mcp_runner.gd` + `test_mcp.py`：`precheck_spec()` 与 `pattern.gd` 完全对齐（允许 `1..6` 玩法 + 最多 `1` 枚 `visual` 总长 `≤7`，兼容单纯 `visual` 芯片，拒绝 7 玩法/双外观），Schema 补齐 `max_dsl_visual_steps: 1` 与 `nova` 分支估算；
    - `circuit.gd` + `arena.gd` + `lab.gd` + `smoke.gd`：新增 `Circuit.make_room_for_primary_shot()`（按「次生残弹 > 旧常规弹」与「剩余寿命最短 > 更早生成」原子腾位，严格保护星焰燃烧区、主动技弹丸、已融合紫弹及本轮齐射尾部），`fire()` 先统计实际出膛数 `spawned` 再扣弹/换弹/播枪声，零出膛时零空耗仅给 `0.06s` 重试冷却。
  - **节点 B · `arena.gd` 无状态三模块渐进拆分（提交 `4fc0a64`）**：
    - 抽出 `chara/scripts/arena_render.gd`（2,593 行）、`chara/scripts/boss_director.gd`（1,023 行）与 `chara/scripts/arena_skills.gd`（424 行），`arena.gd` 从 `10,016` 行精简至 `6,277` 行（**-3,739 行**），保留全部公开方法转发与 `V58DrawProbe` 子类钩子兼容，全量 5 门禁首跑 0 回归。
  - **节点 C · 高弹幕引擎级性能优化、地图缓存、上限提至 `96/160/240` 与版本更新 `v0.95`**：
    - **物理热循环 + 空间网格 + 融合加速（`circuit.gd` + `fusion.gd` + `arena.gd` + `lab.gd`）**：新增 `Circuit.SpatialGrid`（80px 均匀网格 O(1) 单格查敌 + 脏格清空）与共用 `Circuit.split_shot_into()`；3 帧索敌目标缓存；`distance_squared_to` 取代热循环开方、高密尾迹节流采样、内联无轨迹移动与非空 `hit_wait` 守卫；`Fusion.resolve()` 改配对哈希 + 420px 空间分桶并将上限扩至 `2048` 根治大弹幕漏融（25 对/625 组合 100% 融合）；
    - **静态地图 `SubViewport` 缓存 + 两趟 GPU 合批渲染（`arena_render.gd` + `lab.gd` + `instruments.gd`）**：战斗静帧底图/等高线/地形地标/奇遇纹饰烘焙至每波一次的 `SubViewport` 纹理（前 2 帧实时渲染保首帧清晰，第 3 帧起单次贴图）；预烘焙 `_bullet_tex`/`_star_tex` 与查表 `fast_star_points()` + 模板常量；高密弹幕两趟合批（先底绘单次 `draw_multiline_colors` 全量尾迹，再连续绘制同贴图外彩晕 + 亮白核）；
    - **三档子弹上限扩容与压测验收（`sandbox_budget.gd` + `game.gd` + `bench_runner.gd` + `benchmark_suite.py` + `.gitattributes`）**：三档弹丸上限由 `56 / 84 / 108` 提升至 **`96 / 160 / 240`**（`lab.CAP = 160`），封面更新为 **`VER 0.95`**；真实战场 240 发满弹幕（20 敌 + 索敌 + 红蓝融合）`advance_shots` P95 从 **`17.532 ms`** 降至 **`9.293–13.436 ms`**（60 FPS 留余 `7.55 ms`）；全量 7 门禁（`smoke.gd` 无头 **`5913/5913`** + `--v510-window` 窗口 **`275/275`** + `verify.gd` **`206/206`** + `test_forge.py` **`8/8`** + `test_mcp.py` **`14/14`** + `forge.py --check` **`4/4`** + `benchmark_suite.py` **`10/10`**）全部 `0` 失败 + RTX 4060 GPU 201 发合批与 `VER 0.95` 实拍复审全绿。
- **第 68 波 · `v0.94` 9 轨情境自适应配乐引擎、三机师专属技能实录音效、激光/受击音量调优与主界面右上极简减负（Gemini 独立全栈交付）**：
  - **12 轨正式音频处理与打包（`chara/assets/audio/bgm/*.ogg` × 9 + `sfx/skill_*.ogg` × 3，总计仅 `37.68 MB`）**：全 9 曲统一 `-16 LUFS / -1.5 dBTP` 消除跨曲音量跳变与削波；`boss_1` 从 `11.70s` 重拍切入保留完整 `18.5s` 重型前奏后直入高潮，`boss_2` 完整保留 `14.5s` 电吉他前奏；`skill_striker.ogg` 精准卡在 `-34.9 dB` 谷底截取前半段 `0.00–0.72s` 单次斩击，`skill_prism.ogg` 去尾静音并增益 `+8.8 dB`；
  - **专业双声道 Crossfade + Ducking + 战区断点续播（`sfx.gd` + `profile.gd` + `arena.gd` + `lab.gd` + `audio_studio.gd`）**：主界面 3 曲支持「顺序轮播 ⇄ / 单曲循环 ↻」持久化；战斗按前/中/终三大阶段（无尽每 3 波）演进且进出安全屋自动保存并续播战区曲；首领双曲按巨像/高速分流；菜单/暂停自动 `-6.5 dB` Ducking；默认配乐音量柔和设定为 `60%`（`-19 dB`）且支持主页设置与局内暂停即时调节；温和抬升激光无缝底鸣、激光灼烧与实弹受击音量（`+3.8–5.5 dB`）保持耐听清晰；
  - **主界面右上角减负与审图精修（`game.gd` + `arena.gd`）**：顶部右上 5 枚胶囊精简为 3 组利落控件（`机制图鉴` / `试制仓库` / `♪ 曲名 ▸ [⇄ 轮播]`），`成就` 与 `新兵引导` 优雅收纳进底部瑞士遥测栏，封面标更新为 `VER 0.94`；
  - **验收**：全量 6 门禁（`smoke.gd` 无头 `5862/5862` + `--v510-window` 窗口 `275/275` + `verify.gd` `206/206` + `test_forge.py` `8/8` + `test_mcp.py` `13/13` + `demo_mcp_pipeline.py --check` `8/8`）全 `0` 失败，4 屏 RTX 4060 实机审图全绿。
- **第 67 波 · `v0.93` 铺屏巨像失衡击破条、炽翼过载翼核、无尽平滑曲线×超限成长与全盘数值平衡（Gemini 独立全栈交付）**：
  - **巨像失衡击破条（`arena.gd` + `roster.gd` + `handbook.gd`）**：三大铺屏泰坦专属顶栏分段击破条，蓄满进入 **4.5s 常规 / 6.0s 连破** 全机停移停火瘫痪（清危急光束、消散贴脸弹幕、全机体 `+50%` 易伤不与 `+25%` 叠乘）；内置单次瘫痪 `35% MaxHP` 紧急重启安全阀与 `100→125→150` 上限递进 + `2.5s` 免疫；方碑双锚点连清、母舰护卫护盾崩解与炽翼每 `10s` 亮金 2 座可点爆「过载翼核」（每座 `+30` 失衡）各具机制特色；
  - **削韧分工 & A/B 技能对称**：直击核心 `100%` 削韧 vs 扫射舰体 `20%` 削韧；进攻型 A 分支技能对巨像额外 `+35%` 削韧，同步校准零式 B 回甲（`10/16`）与绯刃 B 返能（`1.2 格`）；
  - **耐玩型无尽曲线 + 无尽超限成长**：无尽基础底数放缓至 `1.09 / 1.10 / 1.11`（保留每 6 层 `1.18×` 深渊跃迁），击破无尽首领自动授予独立乘区全伤 `×1.18` 与 `+2W` 供电；同步微调泰坦血量至 `1.50–1.55×`、黑市阶梯刷新 `8→12→18→+8G` 与动态速通红线（`18/20/22s`）；
  - **验收**：全量 5 套件 **`5820 + 206 + 8 + 13 + 4 = 6051`** 项 `0` 失败；30 场双人格平衡审计 **`HEALTHY (0 异常 · 16/16 模块全 OK · 三机师拟人 DPS 极差 13.3%)`**；RTX 4060 实机复拍验收过载翼核与 6 秒深度击破全绿，封面更新为 `VER 0.93`。
- **第 66 波 · `v0.92` 铺屏级巨型泰坦首领×专属地形、7 首领差异化 AI、信标速通 +20%、全局极简化与带立绘双图鉴（Gemini 独立全栈交付）**：
  - **铺屏级巨型泰坦首领与专属战区**（`arena.gd`）：将 `hive_sovereign`（右侧 `584px` 巨舰+双机库+4 炮台+满屏黄金六角力场，专属「登舰甲板掩体」3 隔舱）、`starfall_seraph`（顶部 `1060px` 三层呼吸光翼+6 发射核，专属纵版「星穹观星廊」底部居中仰攻+2 庇护墩+中段双侧镜）与 `chrono_monolith`（右侧 `576px` 方碑壁+`450px` 旋转天文钟盘+凝滞泛金指针，专属「日晷回廊」4 石柱）升级为铺屏级 Boss 战，实现 `60px` 核心 `100%` + 满屏舰体/翼展 `80%`（实弹与专属激光双通）受击判定、机师防穿模推离、专属低对比地坪与道具避让区；
  - **七大首领差异化机动 AI 与招式调度**（`arena.gd`）：实装 `_boss_desired_velocity()` 专属走位、`_pick_boss_pattern()` 距离感知不连重招式调度、`_lead_dir()` 38% 轻预判、深渊熔炉 `0.65s` 预警熔核冲撞+熔岩尾迹+硬直窗口及蜂巢护卫前置拦截阵位；
  - **信用信标方案 A + 速通 +20% 增值自动清算**（`arena.gd` + `handbook.gd`）：累计站圈 `2.0s` 落 `10G` 并随机换位，躲弹离开暂停进度不重置；波次在速通线内（普通 `≤18s` / 中 Boss `≤28s`）清空时，剩余信标自动按 `+20%`（`12G/枚`）直发账户；
  - **全局极简化 + 防误触暂停菜单 + 熔炉地坪去伪墙**（`arena.gd` + `roster.gd` + `shop_room.gd` + `lab.gd` + `game.gd`）：清除 Boss 熔岩 `-10/s` 等全场冗余小字及新波次地形/信标后缀；移除暂停菜单「角色与难度」，精简为 4 键并为「重新开始本局」「返回主标题」增加 `2.8s` 原地二次点击防误触确认；将「赭红锈铁熔炉」左右伪墙竖栅格改为低对比热流导向轨线；
  - **带 2D 立绘的「07 机师图鉴」与「08 敌机图鉴」**（`handbook.gd`）：扩充三栏手册至 8 大类，内置 3 机师 + 常规敌机/指挥官/7 首领的实时 2D 精灵立绘与机制反制指南；
  - **验收**：全量 5 套件 **`5783 + 206 + 8 + 13 + 4 = 6014`** 项 `0` 失败、零脚本报错；8 屏 RTX 4060 GPU 审图（含 3 大铺屏泰坦复拍）全绿，封面更新为 `VER 0.92`。
- **第 65 波 · `v0.91` A/B 纯技能切换与机制重构、三大机械泰坦首领、可走位改装靶场与 0W 外观/滑条试制工坊（Gemini 独立全栈交付）**：
  - **备战页左下角自由切换 A/B 技能 & 真机制纯技能**（`tech_tree.gd` + `profile.gd` + `game.gd` + `tech_modal.gd` + `arena.gd` + `lab.gd` + `instruments.gd`）：开放全机师零门槛切换 A/B 技能（备战页双卡 + `Q` 热切 + 靶场切换按钮，修复 `profile.gd` 读档覆写 `"b"` 分支 Bug）；重构 6 套纯技能（零式相位过载 vs 离子力场盾、星织折光塔 vs 寒光折跃穹顶、绯刃线性瞬斩 vs 绯月回旋斩），彻底脱离武器子弹外观与模块特效；
  - **3 位 54px 高耐久大型机械泰坦首领 + 指挥官提速**（`chara/assets/enemies/boss_{hive_sovereign,starfall_seraph,chrono_monolith}.png` + `roster.gd` + `arena.gd`）：实装蜂巢母舰（护卫在场 70% 减伤，全清恢复 100%）、星瀑炽天使（8 套几何弹幕 + 50% 终幕强化）、时律方尖碑（超频锚点弱点破防减速 ↔ 停滞 `0.85s` 冻结并向机师折返敌弹）；纳入难度 4/5 与无尽 7 首领池；战区指挥官移速 `72 → 112`；
  - **改装间可走位迷你靶场**（`arena.gd`）：`intermission` 开放 WASD 走位、`Space/Shift` 闪避、`E/右键` 放技、`R` 换弹与 `靶机: 1/3/5` / `巡逻: 开/关` 控靶钮，并严格在进出改装台时快照还原技能充能防白嫖；
  - **AI 试制工坊 20 原语升级**（`pattern.gd` + `nl_forge.gd` + `api_auditor.gd` + `forge_modal.gd` + `circuit.gd` + `fusion.gd` + `instruments.gd` + `CircuitForge/sandbox.py`）：新增 `visual` 0W 免费纯外观 IR（10×6×10×5 矢量渲染，支持「樱花子弹」「像剑一样的青色剑气」等离线直编）、单芯片最多 3 种不同 `status`、修复 `FILLER` 切碎中文词并支持泛型场域总-分语法、`Pattern.clamp_spec()` 外接微超限软钳制、Endfield 风格实时参数滑条与 0W 外观轮换面板及清晰边界报错；
  - **验收**：全量 5 套件 **`5757 + 206 + 8 + 13 + 4 = 5988`** 项 `0` 失败，4 屏 RTX 4060 GPU 审图全绿，封面更新为 `VER 0.91`。
- **第 64 波 · `v0.90` 风格化三大战区建筑地图、2.5D 无缝掩体与受击火花、三核心铁三角平衡与 Pre-1.0 版本号统一（GPT 核心渲染 × Gemini 主美审校与收口）**：
  - **Gemini 三核心平衡重构**（`circuit.gd` + `panel.gd` + `handbook.gd` + `smoke.gd`）：根治增压模式超模（`26W→24W`，实弹 `+15%` 伤 / `-28%` 射速 / 换弹 `2.4s`，激光 DPS `-5%` / 蓄能慢 `+20%`），同步强化轻量核心（`14W`，实弹 `-12%` 伤 / `+35%` 射速 / 换弹 `0.85s`，激光 DPS `+5%` / 蓄能快 `+25%`）并接入 `CORE_CHARGE_MULT` 与智能预测评分；
  - **GPT 核心地图与掩体实现（4 文件白名单零越界，跑完后 5h 剩余额度 `10.0%` 触线停调）**（`roster.gd` + `arena.gd` + `game.gd` + `smoke.gd`）：实装三大战区建筑主题、10 地形地标、9 奇遇侧台标识、`Geometry2D.merge_polygons` 2.5D 无缝拼接掩体、实弹/弹射/敌弹/节流激光掩体边缘受击闪光与火花、`VER 0.90` 标题标及 30 组战区×地形实绘回归测试；
  - **Gemini 主美实机审图与精修**（`roster.gd` + `arena.gd`）：逐屏审检 RTX 4060 三战区渲染图后，将统一地坪拆分为 3 套完全独立建筑平面（冰川切面台地 / 重工双通道厂坪 / 八角星穹圣坛）、提升三战区色温与氛围分离度（与中性暖黄 UI 形成鲜明对比且弹幕锐利）、修正 `draw_colored_polygon` 闭合重复顶点、优化掩体顶纹疏密并上移 `SEC-0x` 水印消除底部重叠；
  - **Gemini 风格化战场道具全套原画绘制并入 `v0.90`**（`chara/assets/props/*.png` × 8 + `roster.gd` + `arena.gd`）：绘制并精细抠图接入 8 款透明 PNG 风格化道具原画（`barrel_tnt` / `barrel_cryo` / `energy_orb` / `decoy_beacon` / `capacitor` / `crystal` / `mirror_prism` / `prism_pylon`），实现 90° 俯视任意角度折射镜（战斗+试射舱通用 + 动态扫光与双面法向标）、统一 2.5D 落地阴影与三分段功能底环（含震屏偏移同步）、工业地坪信标盘、模块卡匣/六角信用芯片掉落物及跃迁黑洞终末地刻度，单轮 `smoke.gd 5642/5642` 0 失败验收；
  - **全量 Pre-1.0 版本重编与验收**：统一重编 `DEVLOG.md` / `HANDOFF.md` / `README.md` / `chara/README.md` 至 `v0.08 → v0.90`。
- **第 63 波 · `v0.89` 终末地（Endfield）瑞士工业线条体系 × 暖黄护眼深炭（`#E8D422`）全量 UI 重塑（Gemini 独立主美 + 主程全栈交付，覆盖全部 12 个 UI 脚本）**：
  - **规范学习**：拉取并研读 `hhikr/endfield-ui-skill`（含 `design-system-spec.md`、`rules/tokens/components/patterns/motion`、`marks.dart` 及暗色样板），提炼「无框瑞士线、唯一焦点 `[ ]` 括号、单右下切角标识可点击、左竖条→`▸` 暖黄悬停变形、危险红仅悬停显现、`1:1:4` 印刷三色标尺、缓存域扭曲地形等高线、AIC 正交 90° 回路图、去伪条形码」九大工业视觉纪律；
  - **`instruments.gd`（底层绘引擎重构）**：建立无蓝调纯中性深炭阶梯（`#101010–#383838`）与校准暖黄三态（`EF_YELLOW #E8D422` / `EF_YELLOW_HOVER #F2E258` / `EF_YELLOW_PRESSED #A69614` + `INK_DARK #141414`）；新增 `tricolor_rule`、`stripe_band`、`section_bar`、`ef_panel`、`ef_button`、`ef_list_row` 与缓存 Marching Squares `contours()`；
  - **全部 11 个上层 UI 脚本全覆盖**：`game.gd`（封面/出击/左导航设置/成就/口令/退出/靶场暂停）、`handbook.gd`（三栏手册瑞士无框目录）、`arena.gd`（战斗 HUD/双格技能/Boss 条/3 选 1/局间左栏/试射舱/复盘/属性 Buff/3 页暂停/4 步聚光教学/脚下弹匣技能条）、`shop_room.gd`（安全屋暗岩等高线与单焦点设施）、`tech_modal.gd`（AIC 正交 90° 电路树 + 4.5% 幽灵阶号）、`forge_modal.gd`（清除原生 Godot `Button` 刺眼白 `StyleBoxFlat` 悬停改暖黄黑字，删除键悬停显红）、`panel.gd`（电路板/拖放/迷你示波器/两页羁绊图鉴）、`lab.gd`（靶场顶栏/3 机师/控靶坞/分靶 DPS）、`audio_studio.gd`（声画台瑞士列表）、`tutorial_stage.gd` & `sandbox_budget.gd`（清除全部 `#07131E` 旧深蓝残留）；
  - **验收**：全仓 0 处刺眼纯白悬停；全量 5 套件 **`5585 + 206 + 8 + 13 + 4 = 5816`** 项零失败；无头 `draw_sanity_v91.gd` 遍历全部 12 脚本 20+ 界面/弹窗零报错（按用户要求免交审图）。
- **第 62 波 · `v0.88 / v0.88.1` 全游戏「A 为骨 + B 为润（暗房护眼雾钛星穹版）」科幻 UI 视觉体系重构（Gemini 独立主美+主程交付）**：
  - `instruments.gd`：重塑全游戏设计 Token（A 骨哑光冷钛 `#121419 / #181C23 / #1F242D` + 柔哑阳极金 `#E5BC38`；B 润暗房护眼雾钛星穹抬升面 `#212632 / #292F3E` + 暖香槟暗羊皮纸 `#27231B` + 柔象牙正字 `#EDF1F7` + 雾银副字 `#C5CEDD` + 香槟星轨金 `#D4B36A` + 柔冰蓝 `#6CB4FF`，彻底消除大面积纯白屏眩光与旧暗蓝荧光切角模板味）；
  - `game.gd` + `handbook.gd` + `arena.gd` + `shop_room.gd` + `panel.gd` + `lab.gd` + `tech_modal.gd` + `forge_modal.gd` + `audio_studio.gd`：全部 10 个核心 UI 脚本统一落地低眩光暗房护眼层次；
  - 验收：`smoke.gd` **`5604 / 5604`** + `verify.gd` **`206 / 206`** 零失败，8 屏 RTX 4060 实机 GPU 复拍逐屏审图全绿。
- **第 61 波 · `v0.84.1` 进场「哒哒哒」异常音效根治、主界面直达机制介绍入口与 4 套非模板科幻 UI 参考方案**：
  - `arena.gd`：根治进场有时发出高频「哒哒哒哒哒」声音的 Bug——定位为 `advance_enemies()` 中敌机擦碰 `barrel_tnt` 时 60Hz 连续调用 `damage_prop(pi, 20.0 * dt, ...)` 触发 14.3Hz 高音 `ui` 点击音，且 `free_spawn_pos()` 未避开 `props` 导致敌机可能与炸药桶重合刷新；现为 `damage_prop()` 增加 `silent` 参数（敌机被动擦碰与燃烧区跳伤静默磨损，实弹命中改用沉稳 `hit` 音），并在 `free_spawn_pos()` 中排斥与道具重叠的落点；
  - `game.gd`：主标题顶栏左侧（`Rect2(552, 28, 110, 34)`）新增「机制介绍」胶囊按钮，点击直达三栏机制手册（`settings_open = true; settings_tab = 4`），关闭后点「游戏设置」自动落回设置首栏；同步标题版本号为 `v0.84`；
  - `smoke.gd`：新增 4 项 `v0.84.1` 回归断言，并加固满配黑市测试以适配 10% 黑市血契概率；回归 **`5604 + 206` 零失败**，RTX 4060 GPU 实拍主界面与直达手册页均通过；
  - 交付独立交互式 HTML 艺术参考模板 `ui_style_templates.html`（方案 A 工业机能白灰 / 方案 B 星穹银白光洁 / 方案 C 街头酸性机能 / 方案 D 军工火控雷达 + 四套横评），待用户选定方向后开展全 UI 美术重构。
- **第 60 波 · `v0.84` 战斗信标总量防赖皮、泰坦血怒与黑市血契重做、冰火 W2+ 掉落、枪械三核心四维差异化与三栏玩家机制手册（Gemini 独立全栈交付，零 GPT 调用）**：
  - `arena.gd`：信用信标改为单波总量上限（普通波 3 次 / 指挥官与首领波 4 次）与随机刷新间隔（`6.5–11.5s`），产满即下线；过载充能圈同步随机换位与次数上限；精简波次横幅防右侧裁切；
  - `roster.gd` + `shop_room.gd` + `arena.gd` + `advisor.gd`：泰坦血怒设本局上限 5 层，每枚扣 30 最大生命上限（需上限 ≥40 至少保留 10）换取每 10 总耐久 `+5%` 伤；黑市血契固定于左下角摊位（`ITEM_SPOTS[3]`）且精确 `10%` 概率出现（其余 90% 正常售卖）；`寒霜` / `灼烧` 严格从第 2 回合起进掉落/战利品/商店池；
  - `circuit.gd` + `panel.gd` + `arena.gd` + `lab.gd`：重构标准（18W/均衡/1.5s）、增压（26W/伤+24%/射速-18%/2.2s/激光+15%）、轻量（14W/伤-16%/射速+28%/0.9s/激光-10%）三核心四维差异化，并更新改装台核心卡展示；
  - `handbook.gd` + `game.gd` + `arena.gd`：重塑为纯玩家视角**三栏机制手册**（最左 6 项一级目录 → 中间二级目录 → 右侧大块自动换行详述与实战建议），剔除内部参数与 5.5 保底说明；
  - 全量 **`5588 + 206 + 8 + 13 + 4 = 5819`** 项 0 失败 · 双人格 30 场 **`HEALTHY`（0 异常 · 三角色拟人 DPS 极差 `7.2%`）** · 5 屏 RTX 4060 实机 GPU 截图全绿。
- **第 59 波 · `v0.83` 深度平衡体系重塑、10 种特色地形、构筑防卡手保底与设置机制手册（GPT 核心 5 文件 → 额度降至 4.0% 触线自动交棒 Gemini 完成手册 UI、调平与全量验收）**：
  - **GPT 核心实现（5 文件白名单零越界）**：`circuit.gd` + `arena.gd` + `lab.gd` + `roster.gd` + `smoke.gd` 完成分难度前期坡度（Ⅴ 82/92/100%+10G，机制怪严守 W4+）、全模式血量 `+25%/+40%/+50%`、DoT 功能分层与同源 `1+0.5+0.25` 衰减/异源零衰减、星环 `+60%` 最多 4 层合并（修复 `origin_mult` 绑定）、无尽每 6 层深渊跃迁、10 种特色地形（含 `AStarGrid2D` 隔墙绕行与液氮桶数组越界修复）及构筑防卡手保底；执行后检测到 GPT 本机 5h 剩余额度为 `4.0%`（≤10% 护栏），立刻停调 GPT；
  - **Gemini 无缝接棒（审美 UI + 平衡调优 + 全量验收）**：新建 `chara/scripts/handbook.gd` 并接入 `game.gd` 主设置第 5 栏与 `arena.gd` 局内暂停菜单双入口（5 章节 20 张结构化速查卡 + 方向键/分层 `Esc`）；在完整 30 场双人格审计捕获零式·霓虹偏弱后微调 `roster.gd`（`damage_mult 1.10→1.15` / `reload_mult 0.94→0.90`）使三角色 DPS 极差降至 `17.8%` 并达成 **`HEALTHY`（0 异常 · 16/16 模块全 `OK`）**；全量 **`5574 + 206 + 8 + 13 + 4 = 5805`** 项 0 失败 + 5 屏 RTX 4060 GPU 实拍全绿。
- **第 58 波 · `v0.82` 主动技严禁触发芯片特效、引力黑洞智能吞并/质心锚定与奇点视效、敌伤适度上调（Gemini 独立全栈交付，零 GPT 调用）**：
  - `arena.gd` + `lab.gd`：`weapon_skill_profile()` 仅保留纯数值倍率（伤害/频率/射程/裂变/暴击/穿甲），归零全部词条继承并在战斗/沙袋/靶场全链路对 `damage_src == "skill"` 拦截所有芯片与共振特效触发（爆炸/链雷/反弹/减速/偏折/命散/元素/星环/风铃等）；同步修正 `I` 面板与空状态来源提示文案；
  - `circuit.gd` + `arena.gd` + `lab.gd` + `instruments.gd`：重做引力黑洞为敌群 `110px` 加权质心落点 + `spawn_void()` 覆盖吞并叠层（1→3 层、`merge_cd=0.38s` 防激光瞬叠、`pull_mult +20%/层`、独立 `0.42s` 节流与 `MAX_VOID_ZONES=2` 绝不挤出火/冰域）+ `14px` 事件视界死区消除中心抖动 + Boss/指挥官 `0.28×` 抗性 + `_void_singularity()` 视界光子环与旋臂渲染；RTX 4060 实机审图捕获并修复 `arena.gd` `Display.draw_events()` 遮挡敌机的图层顺序；
  - `arena.gd`：全谱系敌方基础伤害上调约 +15–20%（侦察蜂 `10→12`、护卫 `11→13`、堡垒 `12→14`、狙击 `18→21`、无人机 `13→15`、指挥官 `16/12/10→19/14/12`、碰撞 `14→16`、4 Boss 全招式与熔岩 `+2`）；
  - `smoke.gd` + `BALANCE_REPORT.md`：更新旧技能特效断言并新增全套 `v0.82` 回归项；全量 **`5172 + 206 + 8 + 13 + 4 = 5403`** 项 0 失败、双人格 30 场 **`HEALTHY (0 异常 · 16/16 模块全 OK)`**、RTX 4060 实机 GPU 截图验收通过。
- **第 57 波 · `v0.81` 双光束对称与时间因果修复、安全屋沙袋全特效、双向折射镜、两页双层羁绊、默认/自制双舱仓库与靶场全控升级（GPT 核心引擎 × Gemini 视觉审图与 UI 美术协同）**：
  - **GPT 核心逻辑交付（7 文件白名单，执行后 5h 剩余额度 `53.0%` 严守 `≥20%` 红线）**：
    - `beam.gd`：双光束按根光束 50/50 分配 `branch_cap`/`seg_cap` 并在融合后恢复完整紫光预算 + 未收束候选交点帧间缓存（`1.078 ms/帧`）；
    - `arena.gd`：补全安全屋沙袋全套元素/热震/命散/风铃 `beam_nova`/环绕星/火花/状态粒子/激光发射环及 `source = -999` 防回撞；`advance_enemy_shots()` 接入 45° 折射镜敌我通用反射（上限 2 次）；
    - `circuit.gd` + `arena.gd` + `lab.gd`：重构为 8 基础（新增 `寒霜+灼烧`「冰火热震」，收紧「超导冻雷」）+ 4 高阶双羁绊升华（`极寒焚天`/`绝零雷狱`/`奇点星爆`/`永动超频`），共享 `Circuit.resonance_mods()`；
    - `nl_forge.gd` + `forge_modal.gd`：新增只读不可删 `NlForge.default_library()`（4 枚官方默认试制），与玩家 20 格自制库物理分舱与三页签隔离；
    - `lab.gd`：非模拟态恢复真实羁绊倍率，新增靶数 `1/2/3/5`、无限血、移动开关与每靶 2.5s 滚动 `target_dps[i]`。
  - **Gemini 审图捕获深修 & UI 美术统一**：
    - **实机审图根修**：RTX 4060 实拍发现 `beam.gd` 中央蓝束远处融合时 `truncate_branch()` 因共用父 `branch_id` 误杀上游 10 段同色兄弟蓝光，改为时间因果 `dead_times[bid]` 精准裁剪并补回归测试，实现可见红蓝光束 100% 对称；
    - `arena.gd` + `shop_room.gd` + `lab.gd`：主动技双格条全场景固定左下角并新增悬浮简明技能卡；`ShopRoom.draw_room()` 先解算唯一焦点 `active_near` 根治双台同亮，全设施统一标题/边框/底栏 CTA 样式；美化靶场控靶坞与分靶 DPS 徽章；
    - `panel.gd`：升级 `H` 键两页羁绊图鉴（第 1 页基础 8 条 / 第 2 页高阶 4 条实时前置徽章 + 页签点击），升级右下实验制品仓库为 `🏛 默认库` / `📦 自制库` 双舱切换，明确货架标题为 `弹道模块（共 16 种 · 同款最多装 3 枚 · 点击/拖拽装入）`；
    - 全量 **`5152 + 206 + 8 + 13 + 4 = 5383`** 项 0 失败 · 双人格 30 场 `HEALTHY` · 7 屏 RTX 4060 GPU 实拍全绿。
- **第 56 波 · `v0.80` 黑市实体制作台、万能核心 1:1 抵扣、4 效果模块/4 机制羁绊、靶场全面重做与 9 种高爽感奇遇（Gemini 全栈接棒交付 — Codex CLI 15:46 因本机代理 `chatgpt.com` 路由发现超时触发无缝兜底）**：
  - **黑市居中与物理试制制作台**：`shop_room.gd` 全面对齐至 `cx = 653`（469/653/837），严禁商摊售卖试制蓝图（5 号位改为 W3+ 售 `✦ 万能核心`）；新增 `chara/assets/props/forge_station.png` 与左下物理交互区 `FORGE_STATION_RECT`（严格靠近 `F`/点击打开）；`forge_modal.gd` 黑市仓库按距可购程度排序；`nl_forge.gd` 新增 `audit_purchase_conditions()` AI 购买条件校验与 `WILDCARD_CORE_CAP := 6`；
  - **万能核心 1:1 抵扣与上限折现**：`arena.gd` 新增 `grant_wildcard_or_gold()`（满 6 溢出自动 `+28G`），`blueprint_craft_status()` 多余万能核心自动 1:1 抵扣任意缺失普通模块（界面直显 `✦抵N芯`）；
  - **安全屋放技 + 星环全倍率 + 2/3 反弹通用增伤**：`hub`/`shop` 开放 `E`/右键放技（折光塔/闪刃/追猎针可实测沙袋，右下 2 格技能条零重叠）；星环末端与途经完整继承全倍率且零双乘；`反弹` ×2/×3 附带 `+10%/+20%` 通用增伤；
  - **28 模块 / 11 机制羁绊**：`circuit.gd` + `instruments.gd` + `panel.gd` + `arena.gd` + `lab.gd` 新增 `寒霜/灼烧/汲取/引力`（6×3 紧凑货架 + 自定义矢量图标）与 `超导冻雷/折射奇点/焦土余烬/虹吸超频` 4 组机制型羁绊（`H` 键 2×6 展示全 11 组）；
  - **两级极简暂停菜单 + 自由靶场重做 + 9 种奇遇与多批次增援**：局内 `Esc` 改为一级 5 键暂停 → 二级分类偏好；靶场新增 3 机师切换、主动技释放、移除 `Tab` 暂停、同步脚下弹匣/技能条与底部 2 格技能 HUD；新增 `蜂群潮汐 (2.5×清屏回弹)` / `精英狂潮 (掉率×2)` / `极速过载 (冲刺半CD/充能×1.8)` / `巨像盾阵 (重盾+5桶)` 共 9 种奇遇，常规波次多批次出怪且 `≤2` 提前拉怪，掉率升至 `18–28%` / 单波上限 3；
  - **闭环验证**：双人格平衡审计初跑捕获 `灼烧` DoT 偏强与 `蜂群潮汐` 掉金偏高，即刻调平后复跑达成 **`HEALTHY (0 异常 · 16/16 模块全 OK)`**；9 屏 RTX 4060 GPU 审图捕获并修复靶场 `U 升级` 按钮溢出与制作台顶栏换行；统一全游戏 `28 模块` 与双格 `[1/2]/[2/2]` 文案；全量 **`4939 + 206 + 8 + 13 + 4 = 5170`** 项 0 失败。
- **第 55 波 · `v0.70` HUD 极简重构、薄甲节奏、环爆芯修复与「万能核心 + 模块合成」试制经济（Gemini 交付）**：
  - **界面减法与 HUD 重排**：删除星织开发备注、黑洞顶部/远处文字、左下 `CHARGE_RULE`、安全屋 `局间整备安全屋` 与 `试枪沙袋`；顶栏去弹匣框并重排 `✦ 万能核心 | 🪙 金币 | 属性 I（去图标）| 右上角难度`；弹匣/燃料条移至机师脚下，左下与脚下技能条统一改为**前后双格（`1/2` / `2/2`）**；奇遇关卡牌升级为右上角精炼动态斜切胶囊；
  - **护甲减半、TNT 统一与信标修复**：三机师基础护甲减半（`32/32/25`）、难度 1 护甲 `+5`、回甲 `11/s` 及全商店/奖励/科技护甲等比缩放；常规波次移除冗余晶簇统一为 TNT 爆裂桶；简化地面信标（新手关一次性教学）并在清场生成黑洞时立刻清除/停止 `sector_event` 根治战后信标反复产金；
  - **「环爆芯」360° 外射根修**：`circuit.gd` + `arena.gd` + `lab.gd` 透传 `source` 跳过刚命中目标并场内收束 `12px` + 偏置 `6px` 发射，彻底消除首帧撞原敌/出界自毁；
  - **试制芯片合成新经济**：`nl_forge.gd` 新增 `crafting_recipe()`（引用普通模块累加真实瓦数并计入定瓦；非普通独有效果由紫色 `✦ 万能核心` 按 1 枚代 1–2 个效果换算）；`roster.gd` + `arena.gd` + `shop_room.gd` + `forge_modal.gd` + `panel.gd` + `tutorial_stage.gd` + `playtest_runner.gd` 取消试制芯片免费掉落与单次熔毁限制，全面改为黑市/制作台消耗「引用模块 + 万能核心 + 金币」永久合成，指挥官/首领/W4+精英/奖励/黑市产出 `✦ 万能核心`；全量 **`4867 + 206 + 8 + 13 + 4 = 5098`** 项 0 失败 + 7 屏 RTX 4060 GPU 实拍全绿。
- **第 54 波 · `v0.68` 红蓝激光任意重合即融紫光 + 全界面精准大减法（Gemini 交付）**：
  - `beam.gd` + `roster.gd` + `smoke.gd`：移除 `resolve_fusion()` 中非收束必须反弹才能融合的硬限制、非收束下开放同武器跨光束（如扇射/分裂）红蓝匹配、补齐 `seg_contact()` 近距重合检测（`≤6.5px`），让任意红蓝激光重合/交叉瞬间合成紫光（反弹仍享 `+35%` 超强紫光红利，纯平行直射不误融，扇射+收束仍稳出 3 束紫光）；
  - `shop_room.gd` + `game.gd` + `arena.gd` + `lab.gd` + `panel.gd` + `tech_modal.gd` + `audio_studio.gd`：按用户标注逐项并全域清理冗余英文副标、重复操作提示、底栏快捷键墙与远处“走近拾取”灰字；全量 **`4852 + 206 + 8 + 13 + 4 = 5083`** 项 0 失败 + 4 屏 RTX 4060 GPU 实拍全绿。
- **第 50–53 波 · `v0.64` → `v0.67` 1 小时多轮自主优化马拉松（Gemini 全栈主导，GPT 额度 15:32 恢复前零停顿完成）**：
  - **`v0.64`（`1ace8bc`）**：重塑出击准备页、自由靶场（新增 2.5s 滚动实时 DPS 追踪与单行极简底栏）、`I` 键属性面板与电影级战后复盘控制台（旋转六角评级徽章 + 三色伤害构成横条 + 核心晶体高亮卡片）；3 屏 GPU 实拍全绿。
  - **`v0.65`（`a9dea50`）**：新增暴击/破盾/精英击杀十字斩击星芒（`impact_slashes`）、20 段斜角无畏舰 Boss 血条（含 50% 转场刻度与机制胶囊）、碎甲电青全屏警戒框、回甲能量弧与伤害数字投影；2 屏 GPU 实拍全绿。
  - **`v0.66`（`f2c5629`）**：安全屋/黑市斜角 UI 升级并新增传送门「下波情报预测徽章」；新增第 5 种趣味奇遇关卡 **`overclock_arena`（「⚡ 超导过载场」——能量球触发 `3.5s` 无限弹/零耗能狂潮）**、炸药桶金色收缩引信环，并修复波次横幅与状态胶囊重叠；2 屏 GPU 实拍全绿。
  - **`v0.67`（本提交）**：收口整备改装工作台左区与局内暂停设置模态框为统一斜角 UI（并微调右上靶机防贴边）；根治 `CircuitForge/playtest_runner.gd` 黑洞直线撞柱卡死 600s Bug（`_steer_to_point()` 绕障 + TNT/光栅避险 + 能量球抢夺 + `skill_energy`）及 `mcp_runner.gd` `命散` 纵深阵型 ROI 评估；全量 **`4850 + 206 + 8 + 13 + 4 = 5081`** 项 0 失败、双人格 30 场 **`HEALTHY`（0 异常，三角色拟人 DPS 极差 `2.7%`，12/12 弹道模块全 `OK`）**、`benchmark_suite.py` `10/10` 拦截 + `0.000%` 能量守恒 + `384.4×` Live RPC、3 屏 GPU 实拍全绿。
- **第 49 波 · v0.63 极简三棱镜主界面、紫光生成深修、4 差异初始试制 + 20 格自制仓库与清场跃迁黑洞（Gemini 交付）**：
  - `game.gd`：剔除冗余标语、三徽章、底栏快捷键、右侧小人/立绘卡与多余按钮，右侧恢复经典动态旋转全息三棱镜折射主视觉；
  - `beam.gd`：彻底修复单侧反弹紫光方向贴墙/贴镜侧滑 Bug（严格沿反弹光学方向射出）、全局按融合时间升序结算并按 `ta/tb` 精确截断去幽灵命中/反射、延长非收束红蓝触壁射程至场宽 84%、增强贴障收束稳健性；
  - `roster.gd` + `nl_forge.gd` + `forge_modal.gd` + `lab.gd` + `panel.gd`：新增 4 枚差异化初始试制（`星环` / `霜痕` / `风铃` / `紫晶裂变`）并配独立色标，自制试制仓库上限扩至 `20`（不计 4 初始）；
  - `arena.gd` + `CircuitForge/playtest_runner.gd`：每波清场不瞬切，中央生成动态「跃迁黑洞」（安全屋/黑市/凯旋三态），须走近按 `F` 或左键进入并适配 AI 试玩器；全量 **`4867 + 206 + 8 + 13 + 4 = 5098`** 项 0 失败 + 4 屏 GPU 实拍全绿。
- **第 48 波 · v0.62 第三刀：敌我双伤机关、4 种趣味特殊关卡与局外星图研发科技树（Gemini 接棒全栈交付）**：
  - GPT 于 11:48 触达 5h ChatGPT Plus 额度后（15:32 恢复），按用户授权由 Gemini 无缝接棒完成第三刀全部编码、回归与 GPU 验收：
  - **新建** `chara/scripts/tech_tree.gd`（3 线 12 节点与三机师 A/B 技能分支元数据与汇总计算）与 `chara/scripts/tech_modal.gd`（赛博星图研发控制台 UI，发光导流回路 + A/B 技能形态热切）；
  - **改动** `profile.gd`（`core_shards` / `tech_nodes` / `skill_branch` 持久化与 `chara` 赠 999 晶体）、`game.gd`（标题页 2×2 战术格接入 `🔬 研发科技树`、`F7` 快捷键与右上 4 胶囊停靠栏）、`arena.gd`（全 12 科技效果、三机师 B 分支、敌我双伤红黑炸药桶含 4 子步防穿墙击退撞墙眩晕、液氮寒霜桶、电磁诱饵柱、4 种趣味奇遇关卡含棱镜迷宫专属中央双柱与赏金追猎替位严守敌数封顶、安全道具索敌隔离防误炸）与 `smoke.gd`（新增 `_test_v62_wave3()`）；
  - **验收**：全 5 套件 **`4850 + 206 + 8 + 13 + 4 = 5081`** 项 0 失败 + 4 屏 RTX 4060 GPU 实拍全绿（含奇遇角标移至右下对称位与 6 面镜无遮挡精修）。
- **第 47 波 · v0.61 第二刀：红血+自动回充青色护甲双轨生存 + 赛博二次元旗舰 UI 重塑（Gemini × GPT 协同，提交 `a6d0b8c`）**：
  - **GPT 双轨生存核心**（`roster.gd` + `arena.gd` + `shop_room.gd` + `game.gd` + `smoke.gd` + `CircuitForge/playtest_runner.gd`）：拆分三机师独立生命/护甲上限（`55/65`、`45/65`、`45/50`），破甲 50% 穿透减免 + `0.65s` 无敌 + `3.5s` 后 `18/s` 自动回甲，进安全屋满甲不白嫖回红血，血契/稳态/泰坦血怒/全补给卡与 AI 试玩器全面适配；
  - **Gemini 旗舰 UI 重构**（`instruments.gd` + `game.gd` + `arena.gd`）：新增 `chamfer_box` / `segmented_bar` / `diagonal_bg`；重构非对称全息立绘封面（2.55× 机师展示台 + 切换器）、左导航 4 分区设置控制台（取代旧 2×2 表单）、出击整备页与战斗左上角双轨 HUD；全量 **`4815 + 206 + 8 + 13 + 4 = 5046`** 项 0 失败 + 5 屏 GPU 实拍全绿。
- **第 46 波 · v0.60 第一刀：4 族 19 原语通用事件-动作微虚拟机（Micro-VM）、声画联动试听台与实战修复（Gemini × GPT 协同，提交 `d88b124`）**：
  - **GPT 核心架构与修复**（`pattern.gd` + `circuit.gd` + `fusion.gd` + `nl_forge.gd` + `api_auditor.gd` + `forge_modal.gd` + `beam.gd` + `arena.gd` + `lab.gd` + `roster.gd` + `smoke.gd` + `CircuitForge/sandbox.py`）：移除寒冰特例，实装 `zone/status/motion/utility` 4 族通用可组合安全原语（19 原语同步 `sandbox.py`）与三段永不死胡同审核 + `sanitize_player_text()` 零英文泄露；修复紫晶融合星环继承、狙击/Boss 红线 `raycast_arena()` 墙壁截断、高难 1–3 波渐进曲线；
  - **Gemini 声画联动试听台与素材热重载接口**（新建 `audio_studio.gd` + `chara/AUDIO_AND_ASSET_GUIDE.md`，改 `sfx.gd` + `roster.gd` + `game.gd`）：开放 `.ogg`/`.wav` 与 ComfyUI 角色 PNG 零重编译热加载（26 音效 + 4 配乐），内置 `F8` 声画同步试听台；全量 **`4753 + 206 + 8 + 13 + 4 = 4984`** 项 0 失败 + 2 屏 GPU 实拍全绿。
- **第 45 波 · v0.59b 主界面「⚙ 游戏设置中心」、12 项全局偏好持久化与全模式双向同步（Gemini × GPT 协同）**：
  - **GPT 核心实现与 497 项回归 + 275 项窗口验证（7 文件白名单）**（`profile.gd` + `sfx.gd` + `forge_modal.gd` + `game.gd` + `arena.gd` + `lab.gd` + `smoke.gd`）：① `profile.gd` 持久化 12 项 `SETTINGS_KEYS` 白名单设置，新增 `save_settings` / `reset_settings_to_default` / `apply_display_mode` / `runtime_path`（无头隔离），切新人/恢复原档完整保留 12 项偏好；② `sfx.gd` 新增 5 档独立音量曲线与 `apply_audio_prefs` / `cycle_bgm` 实时同步；③ `forge_modal.gd` 新增 `open_api_config_standalone()` 支持主页设置直开外接 API 配置并分层 `Esc` 返回；④ `game.gd` 主标题扩为 4 按钮（新增「游戏设置」）并落地单屏 2×2 四大分类设置中心（画面性能 / 音频配乐 / 手感辅助 / 档位 API 与重置）；⑤ `arena.gd` 与 `lab.gd` 全生命周期读写同步全部 12 项偏好；GPT 跑通 `smoke.gd` **4,470/4,470** + 其余 4 套件（总计 **4,701 项**）及 275 项窗口实机测试。
  - **Gemini 架构规划、全量 7 文件 diff 逐行审计与文档/仓库同步**：核验白名单零越界、坐标零重叠、分层 `Esc` 闭环与离线存盘防覆盖保护，按用户指示跳过重复复跑与摄屏，同步更新文档并提交推送仓库。
- **第 44 波 · v0.59 纯只读局外仓库、双审核工坊（36 帧实射 + 外接 API 双锁）、AI 自动调平、新原语与术语手册（Gemini × GPT 协同）**：
  - **GPT 核心实现与 233 项回归测试（10 文件白名单，新建 `api_auditor.gd`）**（`pattern.gd` + `circuit.gd` + `nl_forge.gd` + `api_auditor.gd` + `forge_modal.gd` + `lab.gd` + `arena.gd` + `roster.gd` + `smoke.gd` + `CircuitForge/sandbox.py`）：① 扩充 `nova`（原地 360° 环爆防递归）/ `bounce` / `pierce` 至 15 动作白名单并同步 `CircuitForge/sandbox.py`；② 口语解析原生支持「子弹过去后原地变成五颗子弹向外射击」，实装残余未识别词拦截；③ 36 帧隔离 `Lab` 实射 4 关审核、动态定瓦定价、超标迭代自动调平与 SHA-256 防篡改；④ 新增零 SDK 纯 GDScript `api_auditor.gd`（5 厂商预设、`⚡ 测试连接` 与外接编译+本地物理双锁终审）；⑤ 权限收口（`library` 纯只读、`lab` 完整工坊、`shop` 无改删且禁买未审核草稿）、独立命名框、15 术语手册与 3 层 `Esc` 子弹窗；`smoke.gd` 跃升至 **3,972/3,972**（含回环 HTTP 测试）。
  - **Gemini 审 diff、9 屏 GPU 实拍抓虫修复与全量验收**（`nl_forge.gd` + `forge_modal.gd` + `smoke.gd`）：GPU 实拍捕获「重弹低速导致 36 帧未触靶使高阶融合压价至 6W」的实战漏洞，补齐 85% 结构保底防压价机制与专项回归（`smoke.gd` → **3,973/3,973**），并高亮术语手册选中项；全量 **`3973 + 206 + 8 + 13 + 4 = 4204`** 项 0 失败 + 9 屏 GPU 实拍全绿。
- **第 43 波 · v0.58 仓库前置、星环穿透与外形同步、中压血量构筑、I 面板 Buff 明细与芯片说明整块重构（Gemini × GPT 协同）**：
  - **GPT 核心实现与 236 项回归测试（9 文件白名单，会话 `01a2b73f-14da-7091-8fb0-8198f8427cf5` 额度恢复后无缝续接完成）**（`forge_modal.gd` + `arena.gd` + `lab.gd` + `roster.gd` + `shop_room.gd` + `advisor.gd` + `panel.gd` + `smoke.gd` + `CircuitForge/playtest_runner.gd`）：① 制作台仓库页签移至左一且黑市有存货默认直达仓库；② 抽离统一 `_draw_player_shots()` 修复试射舱与安全屋换星环不显五角星及缺特效的问题，并为实弹/光幕/激光补齐穿透途经触发星焰燃烧区；③ 取消无条件白嫖回血（5 档难度 `wave_heal=0`、移血包与电容柱回血、`repair_beacon→bounty_beacon`），所有主动回血卡附带小强化，实装 80% 满甲稳态、紫色「泰坦血怒反应炉」（每 10 当前护甲 `+2%` 伤）与黑市「血契超频」（`-25 HP` 换 `+14% 伤 +1W`）；④ 新增结构化 `acquired_buffs` 累计账本、`I` 面板双页签与战斗/安全屋/黑市/改装台全场景 **`📊 属性 I`** 按钮；⑤ 重构 `panel.gd` `inspect_card_info()` 四层解耦彻底杜绝 `lab.tip` 覆盖模块效果并支持悬停电路板槽位查看；`smoke.gd` 跃升至 **3,739/3,739**。
  - **Gemini 审 diff、8 屏 GPU 实拍 QA、2 项 HUD/黑市精修与全量验收**（`arena.gd` + `shop_room.gd`）：实拍检查 8 屏并补齐战斗血条 80% 满甲稳态刻度线、战斗左上实时 `⚡ 稳态 +8%伤` / `🔥 血怒 +XX%伤` 状态胶囊，并提亮血契缺血价签对比度；独立复跑全量 **`3739 + 206 + 8 + 13 + 4 = 3970`** 项 0 失败 + 8 屏 GPU 实拍全绿。
- **第 42 波 · v0.57 上限提示、整枪限制、实验制品仓库与制作台黑市闭环、AI 定瓦/定价、紫金门槛与击杀充能重做（Gemini × GPT 协同）**：
  - **GPT 核心实现与 365 项回归测试（12 文件白名单）**（`circuit.gd` + `nl_forge.gd` + `forge_modal.gd` + `roster.gd` + `shop_room.gd` + `panel.gd` + `arena.gd` + `lab.gd` + `game.gd` + `tutorial_stage.gd` + `advisor.gd` + `smoke.gd`）：① 模块满上限与紫色实验制品已拥有前后双提示并折现金币；② 整枪层新增 `MAX_GUN_PARTS=5` / `MAX_PER_GUN_SECTION=2` / 3 组互斥（`速射/慢射`、`扇射/并排`、`首击/尾弹`）；③ 右侧集成「✨ 实验制品仓库」与 `NlForge.describe_spec()` 详细紫/紫晶说明；④ 重建双页签 `ForgeModal`（打造 + 2×3 分页仓库 UI），标题/整备增设 `📦 试制仓库`，战役限定仅黑市可用制作台花 AI 估价购买；⑤ `NlForge.evaluate_balance()` 自动定瓦（`6–14W`）与估价，官方紫/紫晶功耗上调至 `6–10W`；⑥ 紫色自 W3 黑市/W4 掉落、金色自 W6 黑市/W7 掉落开放且金权重 `0.35×`；⑦ 主动技改为仅击杀回复 `+1.0` 格、伤害 0 充能、自然回复上限 `≤3.0×`；⑧ 新手引导扩至 6 阶段新增 Stage 4 体验金制作台教学；`smoke.gd` 跃升至 **2,865/2,865**。
  - **Gemini 审 diff、4 项 UI 视觉精修、全游戏稀有度波次门控统一（方案 A）与全量验收**（`forge_modal.gd` + `panel.gd` + `shop_room.gd` + `tutorial_stage.gd` + `roster.gd` + `arena.gd` + `smoke.gd` + `CircuitForge/playtest_runner.gd`）：8 屏 RTX 4060 GPU 实拍检查并精修 4 处细节；接用户反馈彻底收口「稀有度颜色 = 波次门槛」（1–3 波零紫零金零史诗，新增精良「便携储能电芯 +1W/回甲 25」，T2 模块与紫色「纳米汲取核心」延至 W3 黑市/W4 常规，金色史诗「反应堆超频」延至 W7 并按 `0.35×` 低权重刷新，黑市常规强化卡改青蓝边框）；独立复跑全量 **`3503 + 206 + 8 + 13 + 4 = 3734`** 项 0 失败。
- **第 41 波 · v0.56 四 Boss 差异化机制、无尽成长平衡、主动技射程/芯片加成、星环合并、激光等宽与破盾「偏折」重做（Gemini × GPT × Image-Generator 协同）**：
  - **GPT 核心实现与 348 项回归测试（11 文件白名单，提交 `72240f7`）**（`roster.gd` + `circuit.gd` + `beam.gd` + `arena.gd` + `lab.gd` + `shop_room.gd` + `advisor.gd` + `tutorial_stage.gd` + `panel.gd` + `profile.gd` + `smoke.gd`）：① 指挥官 480 HP + 15% 盾，终波 Boss 基础 1450 HP，实装 4 种差异化 Boss（仅主脑核心有 50% 锁血转场，棱镜织网者双节点折跃、深渊熔炉 3 层可碎装甲狂暴、霜穹仲裁者冰域与可打断冰冠）及难度 1–3/4–5/无尽随机池；② 无尽平滑敌方指数与弹速/射频软封顶 + 无尽过载微核/超限反应炉/无尽黑市保底成长；③ `weapon_skill_profile()` 吃 `range_scale (≤1.48)`、软放宽伤害/频次（`1.85/1.45`）与多芯片词条继承并输出结构化来源明细；④ `Circuit.spawn_burn_zone()` 实现重叠自动合并与链式吞并（半径上限 `1.88× / 132px`、4 层增伤上限 `1.54×`、时长封顶 `4.6s`）；⑤ 「偏折」升级为常驻绕盾+破盾+稳定增伤核心（1 枚绕盾 `+14%`、2 枚 `+18%` 伤 & `+55%` 对盾、3 枚 `+26%` 伤 & `2.0×` 碎盾 + 回旋 + 68px 裂盾震荡，`Ⅱ` 级再加 `+10%` 伤 / `+20%` 对盾）；⑥ 新手引导扩至 5 阶段新增严格锁定 Stage 3 `I` 键面板教学；`smoke.gd` 跃升至 **2,500/2,500**。
  - **Image-Generator + Gemini 视觉渲染、激光等宽修复、AI 试玩校准与全量验收**（`chara/assets/enemies/boss_{prism_weaver,abyss_forge,cryo_arbiter}.png` + `instruments.gd` + `arena.gd` + `lab.gd` + `tutorial_stage.gd` + `smoke.gd`）：① 生成并抠图 3 套新 Boss 2D 机甲立绘；② `instruments.gd` 新增 `_draw_beam_ribbon()` GPU 三角光带等宽渲染 + 高密外晕桶与 `0.5px` 档位根治激光转圈粗细不一致，并升级 `Display.burn_zone()` 4 层紫金超新星火海与融合脉冲波；③ 精修 4 Boss 战斗特效（折光节点光链、3 层环绕熔炉盾片、三层灼热熔柱、六角冰域与冰冠打断环、半血相位屏障）、宽幅 `I` 面板主动技实时解析卡与引导 Stage 3 金框动态箭头；④ 依据战役+无尽 AI 试玩将星织折光塔（`54.6% → 38.6%`）与绯刃火花校准至健康占比，全量 **`2500 + 206 + 8 + 13 + 4 = 2731`** 项 0 失败 + 7 张 RTX 4060 GPU 实拍全绿。
- **第 40 波 · v0.55 无模块激光异常折射根治、单武器「星弧」统一、7–12 波扩容与阶梯发育池、主动技上限收敛（Gemini × GPT 协同）**（提交 `0fe1e1c`）：
  - **GPT 核心实现与 913 项回归测试（12 文件白名单）**（`beam.gd` + `circuit.gd` + `roster.gd` + `shop_room.gd` + `arena.gd` + `lab.gd` + `panel.gd` + `advisor.gd` + `tutorial_stage.gd` + `game.gd` + `profile.gd` + `smoke.gd`）：① 清理试射舱泄漏的幽灵折射镜、修复 `hit_targets()` 截断漏清 `seg_hit_mirror` 并按入射法线推出掠射光束；② 移除「折线」与战役双枪切换，统一为「星弧 · 突击实弹 / 专属激光」（靶场切实弹/激光模式，底层 `model=0/1` 兼容 `verify.gd`）；③ 5 档难度扩容至 `7/8/9/10/12` 波并落地严格阶梯掉落/黑市池（Wave 1 仅 T1、Wave 2–3 仅 T1–T2 且首家黑市 5 号位换为重装护盾增幅核、Wave 4 解锁 T3/基础试制、Wave 5+/6+ 解锁高阶试制）；④ 收敛 `weapon_skill_profile()`（`dmg<=1.55`、`rate<=1.30`、限制暴击/爆炸/链雷/穿甲/反弹继承）、下调三机师主动技与星织 1 塔上限、波次起手 `2/4` 能量；完成全部编辑并通过 5 套件后触达 ChatGPT Plus 5h 额度（15:16 恢复），无缝交棒 Gemini 收尾。
  - **Gemini 全量审 diff、独立验证、GPU 实拍抓虫修复与交付**（`game.gd` + `lab.gd` + `arena.gd`）：实机 GPU 截图意外捕获 `v0.54` 遗留的标题页切靶场画布残留遮盖 `_static_bg` 的真 Bug，以 `show_behind_parent = true` + `move_child(_static_bg, 0)` 及 `game.gd` 切模式主动 `queue_redraw()` 根治，并微调整备试射舱左上胶囊宽度避免与 `◇折射镜` 标签贴边；独立复跑全量 **`2152 + 206 + 8 + 13 + 4 = 2383`** 项 0 失败 + 3 机师试玩均衡 + 4 张 GPU 实拍全通过。
- **第 39 波 · v0.54 战后复盘 `%d` 修复、无限制预测激光全链路优化与星焰燃烧区 DoT 平衡（Gemini × GPT 协同）**（提交 `fa36d18`）：
  - **GPT 核心修复、光路求解与 63 项回归测试（6 文件白名单）**（`advisor.gd` + `beam.gd` + `circuit.gd` + `lab.gd` + `arena.gd` + `smoke.gd`）：转义 `60%%` 并更新「4 目标智能预测」文案修复 `%d` 漏洞；`beam.gd` 实现空白直跳、共线合点（`694 → 156` 顶点）、成员热字段与收束枪口缓存使 CPU 仿真降至 `2.3–3.5 ms/帧`；`lab.gd` 缓存档案解锁、单帧音效去重、闲置面板脏标 8 Hz 节流；`circuit.gd` 优化 `predict_best()` 并抽离 `spawn_burn_zone` / `advance_burn_zone`（`0.25s` 跳伤、`1.35×` 系数、激光 `0.72×`、24px 重叠续时增温、`≤6` 区上限），`smoke.gd` 跃升至 **1,239/1,239**。
  - **Gemini 全链路剖析、2D 渲染重构与 GPU 验收**（`instruments.gd` + `lab.gd`）：`Display.glow()` 单贴图 GPU 四边形、`Display.grid()` `draw_multiline` 合批（22×）、`Display.module_icon()` 小图标去 CPU AA 羽化（43×）、`Display.rounded_box()` 复用低面数样式、`Display.beam()` 高密多分支合批与 `Display.burn_zone()` 6 火舌轻量化、`lab.gd` 拆出静态底图节点与合批火花；RTX 4060 实测 `idle 26→151.8 FPS`、63 束无限制双星超新星 AoE `19.2→71.7 FPS`；全量 **`1239 + 206 + 8 + 13 + 4 = 1470`** 项 0 失败 + `BENCHMARK_REPORT.md` 刷新 + 2 张 GPU 实拍全通过。
- **第 38 波 · v0.53 严格分步锁定新手引导、初始机师技能图解与 2D 赛博武器改装台形象（Gemini × GPT × Image-Generator 协同）**（提交 `115da22`）：
  - **GPT 严格教学输入锁与 336 项回归测试（4 文件白名单）**（`arena.gd` + `panel.gd` + `tutorial_stage.gd` + `smoke.gd`）：改装台 4 步与战斗 Stage 0–3 全面限制仅允许当前引导目标生效，静默拦截误点、错误拖放、快捷键与设置跳过，Stage 1 入场保底 4/4 满能；`smoke.gd` 跃升至 **1,176/1,176**。
  - **Image-Generator + Gemini 视觉集成与 GPU 验收**（`chara/assets/props/workbench.png` + `roster.gd` + `shop_room.gd` + `tutorial_stage.gd` + `arena.gd`）：生成并反白底抠图 2D 赛博全息武器改装台贴图接入安全屋/黑市/教学关；新增 Stage 1「零式·霓虹」立绘与双档主动技图解卡 + 指向左下 4 格槽的金光箭头；全量 **`1176 + 206 + 8 + 13 + 4 = 1407`** 项 0 失败 + 3 张 GPU 实拍全通过。
- **第 37 波 · v0.52 真·四段式主动技充能与二/四段超载释放系统（Gemini × GPT 混合分工）**（提交 `cff2858`）：
  - **GPT 核心逻辑与 61 项回归测试（3 文件白名单）**（`arena.gd` + `roster.gd` + `smoke.gd`）：新增 `skill_energy (0..4)`、`add_skill_energy()`、命中/击破/电容柱加速充能与技能伤害防自充、2 段基础技（保余量）vs 4 段满能超载大招（含星织双目标折光塔对象级去重）、兼容 `skill_cd` 属性同步，全量 840/840 + 3/3 五波 AI 试玩全胜。
  - **Gemini 审 diff + 四格双色充能仪与超载 VFX + GPU 验收**（`arena.gd` + `game.gd`）：升级左下 4 格实体槽（前 2 格角色色｜中线 2/4 门槛｜后 2 格流金色 + 双色 360° 徽章环）、角色脚底 4 格微条与 `⚡E / ★E` 标识、金辉双束折光圣塔与超载斩轨；全量 **`840 + 206 + 8 + 13 + 4 = 1071`** 项 0 失败 + 2 张 GPU 实拍验收。
- **第 36 波 · v0.51 全界面 `Esc` 修复、独立芯片开局、精简引导与首次改装聚光、24 模块图标、技能读条与黑市/空投视觉区分（Gemini × GPT 混合分工）**（提交 `c57c854`）：
  - **GPT 核心逻辑与 156 项回归测试（7 文件白名单）**（`forge_modal.gd` + `game.gd` + `lab.gd` + `roster.gd` + `tutorial_stage.gd` + `arena.gd` + `smoke.gd`）：修复全界面 `Esc` 链路、每局每难度严格独立初始芯片与切枪零泄漏、正式局默认关闭重复 Tips、平衡掉落概率（`12%–22%` + 精英 `45%` + 每波 `≤2` 模块软上限）、精简引导关芯片池（`加速/分裂/索敌/速射`）并暴露 `tutorial_spotlight_step()` 与 `skill_ready_flash` 状态。
  - **Gemini 审 diff + 4 项视觉美术升级 + GPU 验收**（`instruments.gd` + `panel.gd` + `arena.gd` + `shop_room.gd` + `tutorial_stage.gd`）：新增全 24 模块 + 枪口 + 试制 + 3 角色主动技矢量图标并接入改装台全区域；实现首次改装 4 步路线图 + 局部暗幕镂空聚光引导；升级角色脚底冲刺/技能双读条与左下 52px 矢量技能满能仪表盘；彻底分离冷青六角全息空投舱与暖金黑市木箱地摊；全 6 套件 **`779 + 206 + 8 + 13 + 4 = 1010`** 项 + 8/8 Live MCP + 5 张 GPU 实拍全通过。
- **第 35 波 · v0.50 常驻低延迟 Live Engine RPC + Windows Job Object OS 级沙盒隔离 + GitHub 门面整理**（提交 `2ef70f7`）：
  - **GPT 核心实现（`CircuitForge/` 8 文件，`chara/` 零改动）**：新增 `live_engine_host.gd` / `live_rpc.py` 实现本地鉴权 TCP NDJSON 常驻 RPC 与 `hot_patch` / `hot_rollback`（`validate` 提速 **455.7×** 至 `2.59 ms`、`simulate` 提速 **363.8×** 至 `4.24 ms`）；升级 `sandbox.py` 以 `CREATE_SUSPENDED → AssignProcessToJobObject → ResumeThread` 零竞态实施 Windows Job Object 内核级内存/进程配额与 `SandboxSlotGuard` 并发池；MCP 服务端扩至 **15 工具**、`benchmark_suite.py` 达成 **10/10** 攻防拦截、`demo_mcp_pipeline.py` 扩至 **8 阶段**、`test_mcp.py` 扩至 **13/13**。
  - **Gemini 审 diff + 仓库整理 + 全量 7 套件验收**：收纳 `CircuitForge/` 根目录 16 张历史 PNG 至 `CircuitForge/docs/legacy_screenshots/` 并同步修复全部链接，刷新 `README.md` / `MCP_README.md` / `DEVLOG.md` / `HANDOFF.md` 简历与面试展示内容，独立实跑全量回归验证零失败与零孤儿进程。
- **第 34 波 · v0.47 全 12 枚弹道模块「多重堆叠阶梯强化 & ×3 满叠专精质变」（Gemini × GPT 混合分工）**（提交 `bac647e`）：
  - **GPT 核心逻辑与 113 项测试**（`circuit.gd` + `beam.gd` + `arena.gd` + `lab.gd` + `smoke.gd`）：统一 12 枚弹道模块 3 枚收集上限与 `STACK_MASTERIES` 表，实装 `索敌`（220/340/460px +0/+12/+24% + 瞬转锁）、`命散`（3/5/7 破片 + 继承 + 360° 溅射）、`减速`（敌机迟缓 +25% 增伤）、`偏折`（侧击 + 回旋折返）及 8 项 ×3 满叠红利。
  - **Gemini 审 diff + 满叠徽章/特效 + GPU 验收**（`panel.gd` + `instruments.gd` + `arena.gd`）：新增电路板 `★3` 满叠角标、货架 `✦ 叠2强化 / ★ 叠满质变! / ★ 满叠质变`、专精胶囊条、3 阶金青磁暴锁链牵引与寒霜迟缓冰环；全量 5 套件 **`623 + 206 + 8 + 11 + 4 = 852`** 项 0 失败 + GPU 实拍通过。
- **第 33 波 · v0.46 实弹与星织激光「近距感知牵引式索敌」（Gemini × GPT 混合分工）**（提交 `8515f02`）：
  - **GPT 核心物理与测试**（`circuit.gd` + `beam.gd` + `arena.gd` + `lab.gd` + `smoke.gd`）：新增 `SEEK_RANGE_T1 = 220px` / `SEEK_RANGE_T2 = 340px` 与渐强角速度/曲率曲线，范围外直飞杜绝出膛 180° 乱拐，入圈后越近吸力越强；保留圈内道具优先、索敌大于偏折、绕柱与穿透链锁，新增 `pull_links` / `homing_*` 视觉元数据及 43 项专项断言。
  - **Gemini 审 diff + 审美特效 + 实机验收**（`instruments.gd` + `arena.gd` + `lab.gd` + `panel.gd`）：新增 `Display.homing_pulls()`（弹头磁力收口环 + 弯曲引力弧丝 + 去重捕获括弧）与 `Display.beam_pulls()`（激光半路入圈起弯菱点与柔光锁敌弧）；全量 5 套件 **`510 + 206 + 8 + 11 + 4 = 739`** 项 0 失败 + 2 张 GPU 实拍目视通过。
- **第 32 波 · v0.45.1 双模型协同查修闭环（3 项高/中危 Bug 修复 + 分工文档）**（提交 `7f9c105`）：
  - **GPT 只读诊断 + 白名单编码修复**（`profile.gd` + `game.gd` + `lab.gd` + `arena.gd` + `panel.gd` + `smoke.gd`）：① 保护原档备份不被完成引导后的二次切新人覆盖，按钮存在备份时始终优先「↩ 恢复原档」；② `lab.switch_weapon()` 清空 `undo_snapshot` 且双端 `undo_last_build()` 校验 `model` 防跨枪篡改；③ 切枪立即 `cancel_drag()` 并在 `panel.gd` 绑定 `board_ref` 于 `has_pointer()` 统一拦截跨板拖放。
  - **Gemini 审 diff + 全量验收 + 协作文档**：逐行审完 6 文件 diff，全量 5 套件 **`467 + 206 + 8 + 11 + 4 = 696`** 项 0 失败，新建 [MULTI_AGENT_WORKFLOW.md](MULTI_AGENT_WORKFLOW.md) 清晰定义 Gemini（主代理/审美/QA）与 GPT（主力编码/排错）分工及本次实战全记录。
- **第 31 波 · v0.45 电路板全场景鼠标直接拖放交互**（提交 `6b9a684`）：
  - **原子拖放逻辑**（`chara/scripts/circuit.gd`）：新增 `move_or_swap_slot()`、`drop_shelf_part()`、`drop_blueprint()`，支持槽位互换（保留 `Ⅱ` 级升级与链路）、空槽拖移自动续接箭头、货架拖入替换、整枪同部位排序与速射/慢射无缝互斥互换、蓝图直拖指定槽位。
  - **拖放状态机与浮空视觉**（`chara/scripts/panel.gd` + `lab.gd` + `arena.gd`）：在靶场与战役改装台同步接入指针拖放（`<7px` 保留单点串联，`≥7px` 启动拖放并锁死开火防走火），绘制源槽淡化、合法落点高亮、霓虹浮空幽灵芯片、实时 `✦ 激活共振` 胶囊与拖出板外 `✕ 松手拆下`，全动作接入 `Ctrl+Z` 撤销。
  - **全量回归与实拍验收**：`smoke.gd` 444/444、`verify.gd` 206/206、`test_forge.py` 8/8、`test_mcp.py` 11/11、`forge.py --check` 4/4（共 673 项 0 失败）+ 2 张 GPU 拖放实拍验收通过。
- **第 30 波 · v0.44 「星环」改版为持久星焰燃烧区 & 一键无损切新人档**（提交 `82cb63f`）：
  - **星焰燃烧区改版**（`chara/scripts/instruments.gd` + `arena.gd` + `lab.gd` + `roster.gd` + `pattern.gd` + `nl_forge.gd` + `CircuitForge/bench.gd` + `viewer.gd` + `main.gd`）：保留 `op: "orbit"` DSL 兼容性；主弹命中/到期或激光末端改为在原位置生成圆形「星焰燃烧区」（持续 `max(seconds × 2.2, 2.4s)`，每 `0.30s` 对全圆盘内敌机/道具/沙袋灼烧，总伤按原小星星总伤 `× 0.68` 均摊保持平衡），新增 `Display.burn_zone()` 四层火床 + 12 簇摇曳火舌 + 剩余时长火环 + 升腾星焰视觉。
  - **一键切到新人 / 恢复原档**（`chara/scripts/profile.gd` + `game.gd`）：新增 `BACKUP_PATH`、`is_newcomer_state()`、`has_veteran_backup()`、`switch_to_newcomer()`、`restore_veteran_backup()`；标题页与出击整备页顶部同步提供 `✦ 切到新人` / `↩ 恢复原档` 按钮（切新人自动备份原档并保留配乐与震动偏好，1 键无损恢复），同时补齐整备页 Toast 提示并修正角色卡技能说明宽度防溢出。
  - **全量回归与实拍验收**：`smoke.gd` 427/427、`verify.gd` 206/206、`test_forge.py` 8/8、`test_mcp.py` 11/11、`forge.py --check` 4/4（共 656 项 0 失败）+ 3 张 GPU 实拍验收通过。
- **第 29 波 · v0.43 平行红蓝光默认态 + 反弹超强紫光（+35%）/ 收束直融 + 全激光联动升级**（提交 `c2ad74b` / `0e1c82e`）：
  - **双轨红蓝融合重构**（`chara/scripts/beam.gd` + `instruments.gd`）：未装「收束」默认射出平行红蓝双光（延长前段触壁射程与推进速度），仅借墙/柱/折射镜反弹后交叉才能合成**超强紫光（`+35%` 伤、叠 `反弹` 再 `+15%/级`、`+20%` 射程、金紫双辉与金边融合晶核）**；装「收束」可直接出膛收敛直融标准紫光。
  - **假反射白圈清理 & 关联系统同步**（`chara/scripts/beam.gd` + `instruments.gd` + `arena.gd` + `lab.gd` + `panel.gd` + `circuit.gd` + `roster.gd`）：`truncate_branch()` 级联清理被裁剪分支反射点并改用去重柔光光核；整备试射舱内置 45° 折射镜；同步飘字、靶场状态栏、整枪预览、蓝图/配件说明与 AI 评分。
  - **全量回归与实拍验收**：`smoke.gd` 420/420、`verify.gd` 209/209、`test_forge.py` 8/8、`test_mcp.py` 11/11、`forge.py --check` 4/4（共 652 项 0 失败）。
- **第 28 波 · v0.42 「索敌」常驻属性化 + 索敌逻辑优先级高于「偏折」+ 红蓝合成紫光 7 处 Bug 修复**（提交 `c77a3fb` / `fbfb76b` / `af84f75`）：
  - **「索敌」转为常驻属性模块**（`chara/scripts/circuit.gd` + `panel.gd` + `advisor.gd`）：`timing[slot] == 0` 不占时序步，`plan.seek = 1/2`；`分裂 + 索敌` 任意连通顺序激活 `聚焦裂变`；实弹 `索敌Ⅰ` 出膛即锁敌并持续弧线追击、`索敌Ⅱ` 全程紧追；激光出膛即平滑锁敌并在分叉时自动释放主干占靶。
  - **索敌逻辑大于偏折**（`chara/scripts/arena.gd` + `lab.gd` + `beam.gd`）：实弹与激光在具备索敌且场上有有效目标时，经过「偏折」节点保持锁敌不被 +20° 打偏；无目标或未装索敌时仍正常偏折。
  - **红蓝激光合成紫色激光 7 处 Bug 根治**（`chara/scripts/beam.gd`）：融合前红蓝束暂不启用索敌避免被拆散、合成紫光束后再开索敌；`truncate_branch()` 级联清理融合后分叉子分支与残留 `tips` 并释放分支额度杜绝高分支吞紫光；提升紫光束推进速度匹配 3.5× 射程使满蓄即可横扫全场并稳定触发双星超新星末端环绕星；固定 `root_key` 防抖动并修复贴墙/贴柱交汇角与反射脱离。
  - **全量回归验收**：`smoke.gd` 416/416、`verify.gd` 207/207、`test_forge.py` 8/8、`test_mcp.py` 11/11、`forge.py --check` 4/4（共 646 项 0 失败且 0 泄漏）。
- **第 27 波 · v0.41 全装备满配自动转金币、激光专属灼烧命中音效、武器赋能主动技与场上道具优先索敌**（提交 `3345b5f` / `d099f6a`）：
  - **全装备满配溢出自动转金币**（`chara/scripts/circuit.gd` + `arena.gd` + `roster.gd` + `shop_room.gd`）：新增 `Circuit.module_collect_cap()`（叠加弹道件 3、索敌/命散与 12 枪械件 1）与 `module_gold_value()`（14/20/28G）；`grant_module_or_gold()` / `grant_blueprint_or_gold()` 统一接入掉落拾取、波次 3 选 1 与黑市商店，满配溢出自动折现金币（重复常驻蓝图 +36G，紫晶单次芯片仍可多枚囤积），黑市全满自动转射速件。
  - **专属高能激光灼烧命中音效**（`chara/scripts/sfx.gd` + `arena.gd` + `lab.gd`）：程序化合成 `laser_hit` / `laser_hit_full`（晶透光棱 FM 泛音 + 高通等离子滋滋声）与温润 `laser_tick`，覆盖实战、试射舱、黑市沙袋、靶场与折光塔命中反馈。
  - **武器赋能角色主动技**（`chara/scripts/arena.gd` + `roster.gd`）：新增 `weapon_skill_profile()`，随当前改装武器 DPS/射速/共振温和缩放 3 位角色主动技（`×1.00–×2.60` 伤、`×1.00–×1.70` 频）并继承暴击/穿甲/链雷/爆炸/反弹词条；在 `I` 键机师属性面板新增 `武器赋能主动技` 与 `技能继承` 实时展示，同步优化右栏多共振双行折行。
  - **场上道具优先索敌**（`chara/scripts/beam.gd` + `arena.gd` + `circuit.gd` + `tutorial_stage.gd`）：实弹索敌（含零式追踪针）、激光索敌（含绕柱与穿透链锁）与星织全息折光塔均优先锁定场上「✦充能」电容球与「⚡引爆」过载晶簇，穿透击中后无缝转锁敌机。
  - **全量回归与实机验收**：`smoke.gd` 409/409、`verify.gd` 207/207、`test_forge.py` 8/8、`test_mcp.py` 11/11、`forge.py --check` 4/4（共 639 项 0 失败且 0 RID 泄漏）+ 更新 GPU 实拍 `docs/screenshots/10_player_stats_panel.png`。
- **第 26 波 · v0.40 智能推荐去重、7 组羁绊配方图鉴（H）与激光索敌重构**（提交 `f9c6900`）：
  - **修复智能推荐乱堆「索敌/命散」**（`chara/scripts/circuit.gd` + `panel.gd`）：`predict_best()` / `apply_style()` 改为两阶段去重凑羁绊算法，非叠加件严格封顶 1 枚并在评分中惩罚冗余；货架标注 `已生效·勿重` 提醒新手。
  - **回路羁绊配方图鉴**（`chara/scripts/circuit.gd` + `panel.gd` + `arena.gd` + `lab.gd`）：新增 `RESONANCE_RECIPES` 与 `resonance_progress()`，整备页与靶场按 `H` / 点 `📖 羁绊` 查看 7 组完整配方、实时 `✓ 已激活` / `⚡ 差1枚` 与顺序装反提醒。
  - **激光索敌算法重构**（`chara/scripts/beam.gd`）：新增 `_steer_dir()` 安全柱角绕行、近距自适应收口防绕圈、穿透命中即刻清锁链锁下一目标，并保留切靶高速平滑扫射过程；同步修复 `lab.gd` 仿真孤儿节点与试射舱激光空闲预览裁剪。
  - **全量回归与实机验收**：`smoke.gd` 394/394、`verify.gd` 207/207、`test_forge.py` 8/8、`test_mcp.py` 11/11、`forge.py --check` 4/4（共 624 项 0 失败且 0 RID 泄漏）+ 2 张 GPU 截图验收通过。
- **第 25 波 · v0.39 机师属性面板、默认枪械配件开局、难度波次扩容与商店 7 处 Bug 根治**（提交 `cd91e75`）：
  - **机师实时属性 & 武装面板**（`chara/scripts/arena.gd`）：按 `I` 或点击左上角角色卡随时查看双栏实时面板（护甲、移速、伤害/射速倍率、换弹/冲刺/技能 CD、理论综合 DPS、暴击/穿甲/反弹/链雷、共振与配件收集进度）。
  - **枪械配件开局仅持默认件**（`chara/scripts/roster.gd` + `arena.gd` + `panel.gd`）：战役开局仅持有角色自带默认枪械件（零式/绯刃 `速射`、星织 `高速`），其余 11 件标为 `未获取`，靠战利品/精英掉落/黑市逐步收集。
  - **难度波次扩容**（`chara/scripts/roster.gd` + `arena.gd` + `game.gd`）：1–5 档难度总波次扩容为 `5 / 6 / 7 / 8 / 10` 波，每 3 波指挥官+黑市，终波主脑 Boss（难度 5 第 5 波先遣主脑 + 第 10 波深渊主脑）。
  - **商店 & 安全屋 7 处 Bug 彻底修复**（`chara/scripts/shop_room.gd` + `arena.gd`）：底栏购买按钮直点生效不走火、单一最近交互焦点防相邻排错乱、放宽走动边界、进屋回满弹匣、补齐沙袋索敌/暴击/爆炸/拖尾/冲刺残影、切枪同步导购、全齐配件防重复刷货。
  - **全量回归验收**：`smoke.gd` 385/385、`verify.gd` 207/207、`test_forge.py` 8/8、`test_mcp.py` 11/11、`forge.py --check` 4/4（共 615 项 0 失败）+ 4 张 GPU 截图零缺陷。
- **第 24 波 · v0.38 新手视角改装台大减法重构 & 全仓库 7 套件全量验收**（提交 `a2d1870`）：
  - **连续点芯片自动串联 + 一键清空重搭**（`chara/scripts/circuit.gd` + `panel.gd` + `arena.gd` + `lab.gd`）：新增 `smart_append_flight_part()` / `next_open_flight_slot()` / `clear_layer()`，单点货架芯片自动沿弹道链续接并推进待装空槽，无需手动选槽/旋转/Shift+点。
  - **界面去噪与去重**（`chara/scripts/panel.gd` + `arena.gd`）：12 格主板淡化未用空槽并改用「第1步→ / 点下方装入」人话标注；货架去除 `T1·2W` / `2W·1/3` 等缩写；战役整备页右上角死按钮 `P 电力` 替换为实时进度条，右栏收束为 3 键（`升级芯片` / `拆下芯片` / `清空重搭`）+ 宽敞自动折行说明卡；左侧 `ECHO推荐` 融入 4 策略卡 `★推荐` 贴标、精简 1 句人话波次预告、空蓝图栏自动折叠。
  - **全量 7 套件全绿验收**：`smoke.gd` 376/376、`verify.gd` 207/207、`test_forge.py` 8/8、`test_mcp.py` 11/11、`forge.py --check` 4/4、`benchmark_suite.py`（合束 `0.0%` 误差 / 攻防 `7/7`）、`demo_mcp_pipeline.py`（7 阶段全通）+ 3 张 GPU 实机截图零重叠。
- **第 23 波 · v0.37 进场误开火修复、元气骑士风局间安全屋（严格靠近交互）与紫晶单次限定**（提交 `6f92d0b`）：
  - **修复进场误开火 Bug**（`chara/scripts/arena.gd` + `lab.gd`）：新增 `require_fire_release` / `blocked_click` 松键门闩，在切换入战局/靶场/安全屋/试射舱或关闭设置时等待左键松开后再允许开火。
  - **每关独立可走动安全屋 + 严格靠近交互**（`chara/scripts/shop_room.gd` + `arena.gd` + `panel.gd`）：统一常规局间安全屋（`phase == "hub"`）与黑市安全屋（`phase == "shop"`），地面 3 选 1 战利品底座、左侧武器改装台、黑市商品、刷新座与右侧跃迁门均要求人物走近交互半径内方可按 `F`/`E` 或鼠标左键交互；远处点击触发金色虚线指引与脉冲光环，绝不远程触发或误射击。
  - **紫晶等强力模块单次使用限制**（`chara/scripts/roster.gd` + `arena.gd` + `panel.gd`）：`Roster.is_single_use_blueprint()` 识别紫晶/融合/高耗能超模试制件，安全屋试射舱免费体验，带入实战打完 1 波后自动触发 `consume_single_use_blueprints()` 熔毁消耗，战斗中左下角常驻紫色过载提示牌。
  - **全链路同步验证**（`CircuitForge/playtest_runner.gd` + `chara/tests/smoke.gd`）：AI 试玩器适配新安全屋循环，全 5 回归门禁 `372 + 207 + 8 + 11 + 4 = 602` 项零失败，4 张 GPU 实机截图目视全通过。
- **第 22 波 · v0.36 改装重心重构、整备即时试射舱、整枪一键装卸、4 目标智能预测与靶场 ×3 库存**（提交 `3174bb4`）：
  - **整备页超大「即时试射调试舱」**（`chara/scripts/arena.gd`）：以 `TEST_BAY = Rect2(46, 62, 716, 256)` 替代静态整备信息卡，部署 3 台不死全息标靶与下靶掩体柱；改完芯片/整枪后直接在左侧按住左键当场开火验证反弹/索敌/分裂/链雷手感并实时显示滚动 2.5s `实时 DPS`，不污染战役统计。
  - **4 目标多策略 AI 智能预测**（`chara/scripts/circuit.gd` + `arena.gd` + `lab.gd` + `panel.gd`）：新增 `PREDICT_GOALS`（`burst` 极限爆发 / `seek` 绕柱追猎 / `aoe` 群怪清场 / `sustain` 轻快续航），多目标差异化权重与专属蓝本；整备页 4 枚策略卡直选切换，按 `G` 轮换，支持 `Ctrl+Z` 事务撤销。
  - **整枪改装（Q）一键智能装卸与构型强化**（`chara/scripts/circuit.gd` + `panel.gd` + `arena.gd` + `lab.gd`）：右侧 6×2 货架同屏显示全 12 件枪械配件（带四色 `口/匣/顶/管` 标），`smart_toggle_gun_part()` 一键自动归入正确部位、二次点击卸载、`速射`/`慢射` 自动无缝互换；左卡升级动态流派徽章、流动脉冲轨迹草图与前后数值对比（`8 → 14 发`、`0.43→0.34s`、`25%暴`）。
  - **自由训练靶场满配 ×3 库存**（`chara/scripts/lab.gd`）：`grant_lab_stock()` 在实机靶场中为每个弹道模块提供 3 枚（同款满上限）、每个枪械配件提供 2 枚（双枪可共用），全量测试回归通过（`smoke.gd 360/360`）。
- **第 21 波 · v0.35 新人体验重塑与核心亮点直显**（提交 `2ed4ecd`）：整备实时弹道示波器、货架 `✦触发共振` 闪青预检 + 共振和弦、新兵引导关头顶浮动提示 + 无空场补怪 + 「分裂→索敌」两步高光试装、封面三步核心循环徽章。
- **第 20 波 · v0.34 爆炸抖动柔化、角色专属激光、24 模块渐进解锁、`chara` 作弊码与轻柔配乐**：
  - **爆炸抖动独立开关 + 防叠加柔化**（`chara/scripts/arena.gd`）：新增 `add_blast_shake()`（0.18s 冷却门控 + `0.24` 柔和封顶），多弹同爆绝不剧烈狂抖；设置菜单拆分出独立「爆炸抖动：开/关」开关并持久化至 `Profile`。
  - **激光移出模块池 → 角色专属**（`circuit.gd` + `roster.gd` + `arena.gd` + `lab.gd` + `bench.gd`）：彻底移除 `GUN_PARTS` 中的「激光」模块，引入 `Circuit.innate_laser`；战役中仅「星织·棱镜（`laser_exclusive: true`）」拥有专属光学激光，零式与绯刃切副枪亦保持实弹专精。
  - **24 枚三阶模块库扩容 + 渐进解锁 + 智能预测延迟开放 + `chara` 作弊码**（`circuit.gd` + `panel.gd` + `profile.gd` + `game.gd` + `shop_room.gd`）：
    - 弹道模块由 9 → **12 枚（6×2 货架）**：新增 **`反弹`（T2，碰墙/掩体弹射 +15% 伤）**、**`穿甲`（T2，穿透+1 且无视 50% 盾减伤）**、**`链雷`（T3，165px 自动电弧链跃）**；整枪新增 **`暴击`（T3，25% 触发 1.75× 暴击）**替换原激光槽位；新增 2 组共振「跳弹追猎」「雷暴链裂」（共 7 组）。
    - 新玩家开局解锁 9 枚 T1 基础模块，随波次推进/黑市采购逐步解锁 T2/T3；**解锁满 14 枚模块后自动开放 AI 智能预测与一键参谋**（ECHO 卡片同步透明展示 `依据：理论DPS × 波次权重 × 共振`）。
    - 主界面右上角新增 **`🔑 作弊码`** 入口并支持直接键盘键入 **`chara`**，一键解锁全部 24 枚模块、8 枚蓝图、智能预测、全部成就与新手引导。
  - **4 首轻柔舒缓可选配乐 & 新兵引导关优化**（`sfx.gd` + `game.gd` + `tutorial_stage.gd`）：重写 BGM 为 74–84 BPM 柔润八音盒/Lo-Fi 电钢/竖琴（**星海微光 / 霓虹细雨 / 棱镜圆舞 / 港湾小憩**），主界面顶部与设置菜单随时选曲，战斗与 Boss 战皆保持轻缓不激昂；引导关新增青色动态指引箭头、胸口核心光环标注与 50% 血量温柔护航。
- **第 19 波 · v0.33 全维度平衡性判定与闭环调优 + AI 开发工具链（12 MCP Tools）& 游戏内 AI 深度升级**：
  - **双人格全维度自动化平衡性审计与闭环调优**（`CircuitForge/balance_auditor.py` + `playtest_runner.gd` + `mcp_runner.gd` + `BALANCE_REPORT.md`）：
    - 升级无头自动试玩机器人支持 **`human`（0.22s 反应延迟、±0.11 rad 瞄准抖动、基础流派）vs `pro`（极限微操 + ECHO 最优配装）**双人格 30 场全 5 波实机战役，联合审计单件模块 ROI、8 枚试制蓝图性价比、第 3 波黑市经济与难度/角色曲线。
    - 初检精准定位 4 处真实失衡（`IMBALANCED`）：难度 III→IV 断崖（`human` 胜率 `100%→0%`）、黑市经济过剩（`251.4 G`，无脑买 `4.0/5` 件）、`human` 三角色 DPS 极差 `64.6%`、`双星超新星` 7W 过强（`16.1 dmg/W`）及 `命散` ±49° 散射过宽。
    - 闭环调优后（`roster.gd` + `arena.gd`）复测 **30 场全绿 `verdict: "HEALTHY"`（0 异常）**：`human` 难度 I–IV `100%`（残甲 `91%→64%→61%→66%`）→ 难度 V 真正深渊考验（`pro 100%`）；三角色 `human` 胜率同为 `80.0%`、DPS 极差由 `64.6%` 骤降至 **`18.6%`**（`pro 69.8 / 70.3 / 82.5`）；第 3 波黑市到店均持由 `251.4 G` 校准至 **`162.4 G`**（均购 `3.41/5` 件）；9 枚弹道芯片 `9/9 OK`，8 枚蓝图均衡分布于 `8.2–14.1 dmg/W`。
  - **AI 开发应用升级（12 MCP Tools + 7 阶段现场演示）**（`CircuitForge/ai_evolver.py` + `mcp_server.py` + `mcp_runner.gd` + `demo_mcp_pipeline.py` + `test_mcp.py`）：
    - 新增 **MCP Tool #11 `evolve_module`**：闭环多代进化式 DSL 芯片合成器，通过 Godot 4.8 无头单次批量物理仿真（`batch_simulate`）在真实 60 Hz 沙盒内按「伤害 × 瓦特效率 × 性能预算」帕累托目标自动变异筛选最优芯片（2 代仅耗时 `~1.0s`）。
    - 新增 **MCP Tool #12 `audit_game_balance`**：将全维度自动平衡审计官暴露给外部 AI 智能体一键调用；`demo_mcp_pipeline.py` 扩展至 **7 阶段**全通过（`3.63s`），`test_mcp.py` 扩展至 **11 项全绿**。
  - **AI 游戏内应用升级**（`chara/scripts/advisor.gd` + `shop_room.gd` + `nl_forge.gd` + `forge_modal.gd` + `arena.gd`）：
    - **黑市商店 ECHO AI 导购**（`Advisor.recommend_shop()`）：综合玩家血量、持枪形态、库存共振缺口与信用点，在最具性价比的地面商品上方亮起 **`🤖 ECHO 推荐`** 青色铭牌，并在走近/悬停底部说明卡给出个性化购买点评。
    - **试制工坊构筑感知 AI 灵感生成**（`NlForge.synthesize_for_board()`）：离线工坊新增第 5 枚金色按钮 **`🤖 ECHO 灵感生成`**，实时读取当前激光/实弹回路与可用瓦数余量，一键定制通过 `pattern.gd` 校验的高协同芯片配方。
    - **小队协同敌方 AI + 非刷屏 ECHO 实战播报**（`arena.gd`）：棱镜护卫（Warden）主动卡位掩护附近狙击/指挥官/Boss，侦察蜂保持 85px 侧翼双钳包夹；战斗中遇护卫连续正面格挡或残血未交主动技时，由 ECHO 触发一次性精准战术提示。
- **第 18 波 · v0.32 玩法手感全面进阶、移除擦弹与简历门面 `README.md`**：
  - 按用户要求干净移除擦弹逻辑与外圈擦弹环，保留高对比绯红敌弹（深黑外描边）与胸口 `7.5px` 白色核心源精准判定；同步精简新兵引导 1/4 为走位 + `Space` 冲刺。
  - **双枪速切战术联动**（`chara/scripts/arena.gd`）：副枪收枪后台自动慢速换弹，战斗中切换 `[1]/[2]` 触发 `1.8s` **✦ 速切增幅（+25% 伤害/充能）**。
  - **45° 光学折射镜地形**（`chara/scripts/beam.gd` + `arena.gd`）：第 2–5 波生成发光银青色 45° 光学镜面，玩家实弹与普通激光击中皆可折反射并获得 **`+15%` 聚焦增伤**。
  - **黑市商店全息试枪沙袋**（`chara/scripts/shop_room.gd` + `arena.gd`）：商店左上角新增可实时射击验货的全息沙袋（滚动 2.5s 实时 DPS + 累计伤害），买完芯片在左侧改装台装好即可当场试枪！
  - **视听细节与肉鸽深度**：低血量/核心受击红边警报（Vignette）、波次/商店 0.26s 赛博扫描线转场、`×5+ COMBO` 脚底金环；9 项成就绑定局外加成（隐藏 2 枚传说蓝图、开局 `+15G`、永久 `+1W`）并在生涯弹窗展示；难度 V Boss 二阶段激活 25% 过载护盾。
  - **简历与 GitHub 门面**（`README.md` + `docs/screenshots/*.png`）：实拍 4 张高清水准 GPU 截图并编写可直接推送 GitHub / 粘贴至 TapTap 简历的项目首页。
- **第 17 波 · v0.31 弹幕可读性、核心判定、音效升级、强制新手引导关与实体黑市商店**（提交 `fd95f19` + `8bb7854`）：
  - **敌我弹幕视觉区隔 + 胸口判定核心 + 极限擦弹机制**（`chara/scripts/arena.gd`）：敌弹统一为高对比深色外描边 + 绯红/炽红威胁色 + 醒目**红色擦弹区圆环**；玩家机师胸口常驻清晰发光菱形「**核心源**」（真实受击半径 `7.5px`），仅命中核心扣血；在 `30px` 擦弹环内极限闪避触发 **⚡ 擦弹**，即时返还 `2–3` 发弹药（装填中则缩短装填 `0.38s`）、缩减主动技 `0.55s` / 冲刺 `0.25s` 冷却并奖励 `2–4G` 信用点。
  - **强制性 4 阶段实战新兵引导关**（`chara/scripts/tutorial_stage.gd` + `game.gd` + `profile.gd`）：首次点击「开始行动」强制进入约 1 分钟的实战引导关（走位与擦弹 → 射击/换弹/主动技 → 现场走进发光改装台改枪 → 晶簇引爆毕业演练），通关后持久化解锁正式战役；标题页右上角新增「🎓 新手引导关」支持随时重玩。
  - **元气骑士 / 杀戮尖塔风音频全面重构**（`chara/scripts/sfx.gd`）：为枪声/受击注入 `6–10ms` 瞬态击发与低频弹体，新增金属护盾格挡 clang、擦弹电流 zip、金币双音叮当、购入上扬和弦、失败木质闷响等共 **19 组 SFX**，并新增轻快惬意的 `shop` 商店循环合成 BGM（共 3 套 BGM）。
  - **打怪浮动金币 + 元气骑士风实体黑市商店区域**（`chara/scripts/shop_room.gd` + `chara/assets/chars/merchant.png` + `arena.gd`）：全敌机击破掉落区间浮动的弹跳吸附金币（侦察机 `5–11G`、重盾 `11–20G`、指挥官 `38–62G`、主脑 `80–120G` + 精英加赏）；每 3 回合后（第 3、6、9…波后）进入**可自由走动的实体黑市安全屋**——内含 2D 二次元黑市商人「露娜」、地上铺陈 5 件实体商品与刷新底座（走近浮窗按 `F`/点击购买）、左侧独立「🔧 武器改装区域」（无缝直开双层电路与试制工坊并返回商店）及右侧下一回合跃迁门。
- **第 16 波 · v0.30 面试 1 键现场演示脚本、讲解稿与闭环平衡调优验收**（提交 `83d34c1`）：
  - `CircuitForge/demo_mcp_pipeline.py`：新增 1 键实时端到端 MCP 演示脚本（`~2.6s` 跑通握手与双适配器 → 自然语言编 DSL → 现场攻防拦截 → Godot 4.8 A/B 实机对比 → 约束优化 → AI 自动试玩机器人全 6 阶段）。
  - `INTERVIEW_DEMO.md`：编写面向 TapTap AI 游戏引擎开发实习的 3 分钟实机演示脚本、AI 驱动闭环平衡数据对比与高频追问速答表。
  - 闭环平衡验证：依据 `v0.28` AI 试玩遥测发现零式·霓虹 DPS 偏低（55.1 vs 70.1），强化零式「相位过载」为 +25% 伤害 + 6 枚寻的相位针并上调难度 IV–V 压力；复测 15 局后零式均伤跃升至 **`65.3 DPS`（+18.5%）**，三角色极差由 `27–37%` 收窄至 **`13.5%`**。
- **第 15 波 · 零依赖程序化循环合成 BGM、连破加速 HUD 与 AI 驱动数值调优**：
  - `chara/scripts/sfx.gd`：新增 `combat`（120 BPM）与 `boss`（136 BPM）两套无缝循环纯 GDScript PCM 合成科幻 BGM 与连破和弦音效；设置菜单新增与音效并排的独立「合成 BGM：开/静音」按钮。
  - `chara/scripts/arena.gd`：新增连破计数（`combo_count` / `best_combo`）与右上角脉冲 HUD，达成 `×4+ COMBO` 激活 **+12% 射速/激光蓄能飙升**；经 GPU 截图验收并拓宽胶囊宽度消除文字贴边。
- **第 14 波 · v0.28 GPU 视觉巡检与全链路门禁验收**（提交 `30680c2`）：
  - 抓取并目视检查第 3 回合重装棱镜指挥官扫射激光遇掩体截断、可破坏晶簇/电容柱、战役整备页离线工坊入口与本地自制芯片库实机 GPU 截图；顺手发现并修复「过载充能圈」贴近战区底边越界裁切的问题（`free_spawn_pos` 动态按半径留白），复验全部 100% 零重叠。
- **第 13 波 · 全自动 AI 平衡试玩机器人 & MCP 工具 #10（`run_balance_playtest`）**：
  - `CircuitForge/playtest_runner.gd` + `ai_playtester.py` + `BALANCE_REPORT.md`：构建无头 Godot 4.8 全自动 AI 试玩 Bot（走位风筝、敌弹/扫射激光躲避、主动冲刺与专属技、战区晶簇引爆、回合间调用真实 ECHO AI 参谋配装），一键跑完 **3 角色 × 5 难度 = 15 场全 5 波实机战役**并生成量化平衡分析报告（`BALANCE_REPORT.md`），打通「**自然语言 → DSL 编译 → 沙盒校验 → 物理试射 → AI 自动试玩 → 平衡遥测反馈**」完整闭环。
  - `CircuitForge/mcp_server.py` + `test_mcp.py`：暴露第 10 个 MCP 工具 **`run_balance_playtest`**（受沙盒局数与超时熔断保护），`test_mcp.py` 扩展至 9 项全绿。
  - `chara/scripts/arena.gd`：新增极简无头输入注入钩子（`bot_control` / `bot_move` / `bot_fire`，4 行纯引擎状态，零耦合 `CircuitForge`）。
- **第 12 波 · 战区可破坏战术设施 + 第 3 回合中 Boss「重装棱镜指挥官」**（提交 `af45374`）：
  - `chara/assets/enemies/commander.png` + `roster.gd` + `arena.gd`：新增第 6 款 2D 科幻机甲精灵（288×288 透明 RGBA）「**重装棱镜指挥官**」作为第 3 回合（及无尽每 5n+3 波）精英中 Boss，拥有专属顶栏血条、双肩长枪齐射与**受掩体阻挡的预警扫射激光**（`raycast_arena` 射线-AABB 截断，玩家可躲柱子或相位冲刺规避）。
  - `chara/scripts/arena.gd`：第 2 回合起部署可破坏战术设施——**过载晶簇（⚡引爆）**（击破触发 168px 范围高伤冲击波）与**相位电容柱（✦充能）**（击破立即刷新冲刺、缩减 60% 主动技冷却并回复 14 护甲），全面兼容实弹、激光与角色技能。
- **第 11 波 · 跨局持久化自制芯片库 & 战役整备页离线试制工坊**（提交 `5b2e2ec`）：
  - `chara/scripts/nl_forge.gd` + `forge_modal.gd` + `arena.gd`：新增本地自制芯片库（`user://custom_blueprints.json`，上限 12 枚，读取时二次执行 `pattern.gd` 白名单校验防御磁盘篡改），支持一键保存/载入/删除；战役整备页新增 **`✨ 离线试制工坊 N`** 入口，打通靶场与战役跨局复用自制弹道芯片。
- **第 10 波 · v0.24 全页面 GPU 视觉验收与最终抛光**（提交 `f133de9`）：
  - 抓取并逐张检查 5 款新 2D 机甲敌机/Boss 同屏激战、战绩与成就弹窗、无尽过载 3 按钮结算页与离线自然语言工坊实机截图；修复自然语言工坊 JSON 预览行数溢出问题（改为单步紧凑排版 + `clip_contents` 边界裁切）并复验零重叠。
- **第 9 波 · 游戏内离线自然语言试制工坊 & MCP A/B 对比工具**（提交 `7959a51`）：
  - `chara/scripts/nl_forge.gd` + `forge_modal.gd` + `lab.gd`：实现 100% 纯 GDScript 零外部依赖的中文自然语言→安全白名单 DSL 解析器与弹窗 UI（训练靶场按 `N` 或点 `✨ 试制工坊 N` 即开，内置 4 套模板、实时白名单校验与一键试装/回滚，解锁「试制工匠」成就）。
  - `CircuitForge/mcp_server.py` + `test_mcp.py`：新增第 9 个 MCP 工具 **`diff_modules`**，跨 `overload-circuit`（Godot 4.8）与 `tower-defense-demo` 执行 A/B 模拟对比并输出伤害差值、百分比与胜者判定。
- **第 8 波 · 无尽过载模式（Wave 6+）与局外持久战绩/成就系统**（提交 `6c4faea`）：
  - `chara/scripts/profile.gd` + `arena.gd` + `game.gd`：通关第 5 回合后解锁金按钮「进入无尽过载 (6+) →」，无限递增波次且每 5 波再战强化主脑 Boss；新增本地持久化战绩档案（`user://overload_profile.json`）与 8 项战术成就，标题页右上角新增「🏆 战绩与成就」弹窗，结算页提示本局新解锁成就。
- **第 7 波 · 5 款 2D 赛博机甲敌机与 Boss 精灵 + 战斗伤害/破盾飘字**（提交 `2b4c97a`）：
  - `chara/assets/enemies/{scout,bastion,sniper,warden,boss}.png`：生成并精细抠图去白边 5 款与二次元主角画风高度一致的赛博机甲敌机与主脑核心 Boss 透明 RGBA 精灵，支持左右朝向自适应翻转、悬停呼吸、受击高亮与 Boss 二阶段过载脉冲环。
  - `chara/scripts/arena.gd`：新增实战伤害飘字（普通/暴击/光盾减伤/`破盾!`/吸血回复，受 `MAX_POPUPS = 22` 预算保护）。
- **第 6 波 · 全页面 GPU 视觉 QA 巡检与细节打磨**：
  - 逐张抓取并目视检查标题页、选人页、多波实战、主动技、设置弹窗、整备页、战后复盘与训练靶场 1280×720 实机 GPU 截图；修复无敌帧期间小人整帧闪烁消失的问题（改为高光半透明相移闪烁 + 青色相环），抬高带护盾精英敌机头顶标签间距消除贴边。
- **第 5 波 · 量化压测套件、C++20 原型与架构文档**（提交 `7a81975`）：
  - `CircuitForge/benchmark_suite.py` + `bench_runner.gd` + `BENCHMARK_REPORT.md`：一键复现 120 帧极限激光/弹幕压测、过载合束能量守恒误差校验（`0.0%`）、MCP 端到端延迟与 7 类安全攻防测试（`100%` 拦截）。
  - `CircuitForge/native_proto/`：提供与 `beam.gd` 算法严格对齐的 C++20 零分配光学求交核心（`beam_kernel.hpp` + `bench_main.cpp`），预留 GDExtension 下沉路径。
  - `ARCHITECTURE.md`：面向面试官的完整系统架构文档（含 Mermaid 架构图、6 层沙盒防御图、量化指标与 TapTap JD 逐条对照）。
- **第 4 波 · 通用 MCP EngineAdapter 跨项目验证 & 战后 AI 复盘**（提交 `b7bf636`）：
  - `CircuitForge/adapter.py` + `mcp_server.py` + `test_mcp.py`：抽象统一 `EngineAdapter` 接口，接入 `overload-circuit`（Godot 4.8）与第二异构项目 `tower-defense-demo`（60-Tick 塔防沙盒），新增 `list_adapters`（共 8 Tools + 3 Resources），验证同一套 MCP 工具链可跨项目复用。
  - `chara/scripts/advisor.gd` + `arena.gd`：通关/失败结算页升级为 **ECHO AI 战后复盘与沙盒遥测报告**（评级 S+–B、激光/实弹/主动技伤害占比、平均帧耗时与合束统计、2 条个性化改进建议）。
- **第 3 波 · 3 位角色专属主动技能（`E` / 右键）**（提交 `3ecfc51`）：
  - 零式·霓虹「**相位过载**」（瞬满弹匣 + 4s 射速/移速爆发）、星织·棱镜「**全息折光塔**」（6.5s 自动追踪光束 + 穿过友弹 +35% 增伤）、绯刃·过载「**绯红闪刃**」（无敌穿透斩击 + 落点 6 向爆裂火花）；左下角新增专属技能冷却/激活 HUD 卡片，选人页同步展示技能详情。
- **第 2 波 · 新敌人、精英词条、战区事件与战术遗物**（提交 `9219a9d`）：
  - 新增第 4 种敌人「**棱镜护卫 / Warden**」（正面 120° 旋转定向光盾减伤 60%，鼓励绕后/偏折/分裂索敌）、3 种黄金精英词条（`急速` / `强盾` / `裂弹`，击破必掉补给）、波次动态战区事件（`过载充能圈 +25% 伤/速` / `纳米补给信标`），奖励池新增「纳米汲取核心」与「超导电容阵列」。
- **2D 二次元女性 Q 版机师精灵与直立视角重制（应用户需求优先完成）**：
  - `chara/assets/chars/{vanguard,prism,striker}.png`：生成并精细抠图去白边（256×256 透明 RGBA PNG）的 3 位独立二游风格女性 Q 版机师精灵（零式·霓虹青双马尾步枪 / 星织·棱镜紫长发晶杖 / 绯刃·过载绯红高马尾双枪感速射枪）。
  - `chara/scripts/roster.gd` & `game.gd` & `arena.gd` & `lab.gd` & `CircuitForge/viewer.gd`：全面淘汰圆环/战机占位，升级为**直立 2D Q 版小人视角**——按瞄准左右自动水平翻转（永不倒立旋转）、待机呼吸与奔跑微弹跳/倾身、开火后坐力、脚底椭圆投影与柔和背光晕、冲刺使用真实 2D 小人透明幻影残影；选人页、整备页、实战、训练靶场与 Circuit Forge 沙盒全线同步，采用免 `.import` 直读缓存，双点 `Play.cmd` 即刻生效。
- **5小时连续迭代 · 第 1 波（战斗手感与零依赖程序化科幻音效）**：
  - `chara/scripts/sfx.gd`：新增纯 GDScript PCM 波形程序化合成音效引擎（12 组科幻音效：轻/重射击、激光蓄能嗡鸣、棱镜分裂、红蓝融合、命中、击破、爆炸、相位冲刺、换弹、受击、UI，8 路复音池 + 防爆音最小间隔 + headless 静默安全），零外部音频资源依赖。
  - `chara/scripts/arena.gd` & `lab.gd`：新增 **`Space / Shift` 相位冲刺闪避**（0.15s 高速突进 + 0.24s 无敌帧 + 相位残影与冷却环，绯刃冷却 1.2s / 其他 1.55s，顶栏 HP 卡集成 `冲刺 ✓ / 1.xs` 指示）；新增**可控轻微震屏**（仅作用于战场世界层，HUD 稳如磐石）与**击破/受击微顿帧**（hitstop）；设置菜单扩容为 10 行清晰布局，新增「程序化音效」与「震屏与击破顿帧」开关并经 GPU 实机截图验收无重叠。
- **里程碑 1 · 标准引擎 ↔ AI 通信层（CircuitForge MCP Server）**（提交 `3e6eca0`）：
  - `CircuitForge/mcp_server.py` + `mcp_runner.gd` + `MCP_README.md`：实现零第三方依赖的 **标准 MCP（JSON-RPC 2.0 over stdio）服务端**（兼容新行分隔与 `Content-Length` 两种帧协议，可直接接入 Antigravity / Desktop GPT / Claude Desktop / Cursor），通过无头 Godot 4.8 实机桥接暴露 **7 个 Tools**（`get_engine_schema`、`parse_module_prompt`、`validate_module_spec`、`simulate_module`、`optimize_loadout`、`save_sandbox_preset`、`list_sandbox_presets`）与 **3 个 Resources**（`overload://schema`、`overload://presets/builtin`、`overload://handoff`）。
  - `CircuitForge/sandbox.py` + `test_mcp.py`：实现动态资源隔离与安全管控——静态动作白名单预检 + Godot `pattern.gd` 双层校验、隔离目录路径穿越防护（锁定 `CircuitForge/sandbox_presets/`）、子进程剥离外部 API 密钥与 `12s` 硬超时熔断、结构化审计日志 `CircuitForge/sandbox_logs/mcp_audit.jsonl`；6 项端到端协议与攻防安全测试全部通过。
- **里程碑 2 · AI 原生执行沙盒、事务快照回滚与性能预算监控**（提交 `25fc7f5`）：
  - `chara/scripts/circuit.gd`：新增 `snapshot()`、`restore()`、`verify_invariants()` 与 `apply_transaction()` 事务接口，对任意批量/AI 改装强制校验链路无环、供电上限、互斥规则、同款 ≤ 3 上限与试制白名单，任一不变量失败即原子回滚；靶场与关卡整备均支持 `Ctrl+Z` 一键撤销。
  - `chara/scripts/sandbox_budget.gd` + `beam.gd` + `lab.gd` + `arena.gd`：实现 **3 档性能预算（节能 14光/56弹、标准 24光/84弹、高配 32光/108弹）**、实时模拟帧耗时（`ema_ms`）统计与 **超载动态熔断保护**（连续 >10.5 ms 自动收紧 LOD 与粒子预算保 60 FPS，负载回落自动恢复）；游戏设置菜单新增性能预算档位与 `F3` 沙盒遥测 HUD 开关。
- **里程碑 3 · 游戏内波次感知 AI 战术参谋与扩展试制蓝图**（提交 `be1b22b` + UI 视觉修整）：
  - `chara/scripts/advisor.gd` + `arena.gd`：实现纯离线确定性 **ECHO AI 战术参谋**，结合下一回合敌群/Boss 特性（第 5 回合主脑攻坚 / 第 3–4 回合狙击重盾 / 第 2 回合敌群清场）、玩家血量状态、现有库存与解锁试制蓝图，给出波次特化出装方案、预估战力提升百分比与可读战术解释；整备页新增「一键应用参谋」与「撤销改装」按钮（经事务快照保护），并经实机 1280×720 截图目视验收确认零 UI 重叠。
  - `chara/scripts/roster.gd` + `CircuitForge/dialogs.gd`：新增 2 枚高联动试制蓝图——**「极光折跃」**（5W，1.6× 提速斜切绕柱 + 索敌 + 爆炸）与**「双星超新星」**（7W，星形红蓝触尾融合 + 4 颗环绕星芒），关卡试制蓝图库扩展至 6 枚并同步进入工作台资源库。

- **超额分裂限流、过载合束与渲染/计算性能预算**：
  - `chara/scripts/beam.gd`：新增分裂深度上限（`MAX_SPLIT_DEPTH = 2`）、同屏激光分支预算（`MAX_PATHS = 24`）与单帧步进预算（`MAX_SEGMENTS = 640`）；超额分裂不再继续生成卡顿细光束，而是**原地触发「⚡ 过载合束」**，将截断分支的能量按比例浓缩叠加回现存光束（总伤害能量守恒且光束视觉自动增粗）；重构热路径——单分支缓存索敌与掩体视线（消除逐段重复 LOS 检测）、零分配内联射线-掩体/靶机求交、`resolve_fusion()` 引入 AABB 预剔除与 `600` 次配对预算。极限压测（`扇射+并排+3×分裂+索敌+红蓝融合+4掩体+8靶`）均值降至 `5.9 ms/帧`。
  - `chara/scripts/lab.gd` & `arena.gd` & `fusion.gd`：下调同屏弹丸预算 `CAP = 84`，同样接入 `MAX_SPLIT_DEPTH = 2` 与「过载合束」伤害浓缩（超额分裂不亏 DPS）；为火花（`64`）、涟漪（`20`）、爆炸波（`14`）、飘字（`18`）与敌方弹幕（`140`）加硬上限；`Fusion.resolve()` 加入 `320` 次配对上限。极限压测实体弹均值 `0.335 ms/帧`。
  - `chara/scripts/instruments.gd` & `lab.gd` & `arena.gd` & `CircuitForge/viewer.gd`：实现**自适应渲染 LOD**——高密激光（`>10` 束）合并光晕通道并关闭抗锯齿与逐段光点、`>18` 束跳过多余光晕并限制命中火花数；高密弹幕（`>28` 枚）由逐段 `draw_line` 切换为单次 `draw_polyline`，大幅削减 2D draw call。
  - `chara/scripts/circuit.gd` & `panel.gd` & `roster.gd` & `arena.gd` & `lab.gd`：`compile_plan()` 自动预估理论分支数并输出 `condensed` 标记，改装面板顶部与 ECHO 诊断栏同步提示 `⚡ 过载合束`；新增**同种弹道模块每把枪最多添加 3 个**硬限制（`Circuit.MAX_SAME_MODULE = 3`，覆盖手动装配、AI 智能预测、随机装配与一键流派，库存栏显示 `W · n/3` / `上限 3/3` 状态，掉落与 3 选 1 奖励优先避开已囤满 3 枚的模块）。
- **《过载回路》升级为完整 5 回合可玩 Roguelite 关卡**：
  - `chara/scripts/roster.gd`：新增 3 位差异化角色（零式·霓虹 / 星织·棱镜 / 绯刃·过载，预留 `sprite_path`/`portrait_path` 方便后续替换二次元小人立绘）、5 档难度（每档含清晰的正向增益 + 负面压力词条）、3 套非网格科幻战区美术主题与 3 选 1 奖励池。
  - `chara/scripts/game.gd` + `chara/scenes/main.tscn`：新增游戏初始界面（角色选择、1–5 难度选择与词条预览、「开始 5 回合挑战」与「自由训练靶场」双入口），设为 `project.godot` 主场景。
  - `chara/scripts/arena.gd` + `beam.gd`：实现 5 回合完整战斗循环——科幻装甲甲板与能量导管地景、实体战术掩体障碍物（阻挡角色/敌弹/普通弹/激光，光幕弹与光幕激光可反弹）、3 种基础敌人（侦察蜂 / 重盾堡垒 / 带预警线的狙击棱镜）+ 第 5 回合二阶段多弹幕 Boss「主脑核心」；战斗中极简全屏视野且禁止改装，击破概率掉落芯片/配件/修复包；回合结束自动弹出 3 选 1 补给，领奖后进入整备改装页（复用 `CircuitPanel`）。
- **Circuit Forge 交互式裸枪实测与模板直选**：
  - `CircuitForge/viewer.gd` & `main.gd`：删除录制回放视频形式，改为**未改装基础裸枪实时手操沙盒**（鼠标直接瞄准开火，一键切换机型、**是否使用激光**、固定/巡逻靶、试制/纯裸枪对照）；顶栏新增「选择模板实验…」下拉菜单与 4 个直选快捷标签，直接载入模板草稿即可实测。
- **激光生成与全模块深度联动重构**：
  - `chara/scripts/beam.gd`：新增多分支智能分靶索敌（`claimed_targets` + 掩体视线优先，解决 `分裂→索敌` 多束挤向同一目标与撞墙死锁）；红蓝融合后的紫光束完整继承电路板下游剩余形变芯片（`收束 + wait → 分裂 → 索敌` 可实现紫光融合后再三分叉分靶追踪反弹）；`收束` 同步收紧红蓝双发/双激光初始间距提前融合；为所有模块节点打视觉标记（`turn` / `speed_up` / `speed_down` / `heavy` / `seek` / `wait` / `split` / `fused`），并加入反射缓冲避免贴墙连跳。
  - `chara/scripts/instruments.gd` & `lab.gd` & `arena.gd`：新增枪口激光聚能发射环、松手 `0.16s` 光学余辉收束、模块节点光学符号渲染、壁面/掩体反射火花；激光触发「命散」改为射出 `1.5×` 速高速青白光碎针（`shard`）。
  - `chara/scripts/circuit.gd`：扩展 `predict_best(extra_blueprints)`，智能预测现可自动评估并推荐实验性试制模块（如棱镜/星环/折光追击/紫晶裂变）；平衡全部单件数值至约 +20% 区间（分裂 `6/15` 总伤 +20%、升级 `7/15`、扇射/并排 `ray_scale=0.40` 总伤 +20%、爆炸 `22%` 溅射、重弹 `+3`、速射间隔 `×0.80`、慢射 `×1.30` / `+50%` 单发、命散副弹 `40%`），同时大幅强化 4 组回路共振并新增第 5 组「✦ 多重共鸣（双共振叠加额外伤 +20%）」，实现「单件克制、组合超标」。
  - `chara/scripts/panel.gd` & `lab.gd` & `arena.gd`：改装面板顶部新增可点击「弹道电路 / 整枪改装 Q」双标签切换、芯片执行步数角标（`1/2/3`）、功能色条分类库存、`Shift+点击` 自动续接空槽、内层右键快拆 / 中键快拆；靶场新增 `100–500 px` 射程标尺与命中飘字伤害反馈。
  - `chara/scripts/circuit.gd`：新增 4 组强调顺序与内外层协同的**回路共振**（`聚焦裂变`、`超导光棱`、`动能过载`、`连环弹幕`）；新增相邻空槽**自动续接箭头**（大幅减少手动旋转繁复度）；新增 3 套基于真实库存的一键流派构筑 `apply_style("burst" / "prism" / "barrage")`。
  - `chara/scripts/panel.gd`：新增回路共振徽章条与共振解释提示。
  - `chara/scripts/arena.gd`：实战接入全部共振加成（伤害、激光蓄能、换弹速度、爆炸范围），整备页新增 3 个一键流派按钮，并加入轻量非阻塞 **3 步情境新手引导**（战斗操作 → 弹道顺序与共振 → 整枪内层，支持点击关闭、自动收起与设置页重置）。
  - `chara/scripts/game.gd` & `arena.gd`：修复 Esc 误退问题，标题页弹出退出确认，游戏内与靶场按 Esc 暂停并调出设置菜单。
  - `chara/scripts/game.gd`：新增独立封面级**初始标题界面**（深空星域 + 旋转全息三棱镜折射主视觉，完全区别于游戏内界面），再进入「出击整备（角色/难度）」或「自由训练靶场」。
  - `chara/scripts/arena.gd`：敌人改为**分批跃迁传送门入场**（先投前锋、后续按时间或清场节奏分波增援，带传送门预警光柱）；支持 **`R / F` 换弹**；大幅丰富敌方与 Boss 弹幕（重盾堡垒新增裂变子母弹，第 5 回合 Boss 扩展为 6 套花式弹幕：双螺旋星云、裂变子母星弹、三叉预警过载光束、能量莲花瓣环、交错网格弹墙、二阶段追踪弧弹）。
  - `chara/scripts/circuit.gd` / `panel.gd` / `lab.gd`：将「随机装配（`G`）」升级为 **「AI 智能预测（`G`）」**（`predict_best()`），在当前库存、互斥与供电预算内联合优化整枪配件 + 弹道芯片 + Ⅱ 级升级，一键装入理论最大伤害方案，同时靶场/战斗均支持 `R` 换弹。

## 3. 最新基线复测结果（2026-12-31 · v0.95，全部通过）

| 测试项 | 命令位置 | 结果 |
| --- | --- | --- |
| 游戏本体全量回归（5 领域套件，`--only` 可分跑） | `chara/tests/smoke.gd` | `Checks: 6105   Failures: 0`（含矢量图元、双阶段造型、方案 A 激光造型、护眼场域淡入淡出、工坊两行防截断与一键删积木、超电确认、未保存退出守卫、全控件 `≥13px` 审计，零脚本报错） |
| 窗口实机设置与工坊 GPU 回归 | `chara/tests/smoke.gd -- --v510-window` | `Window checks: 305   Failures: 0`（RTX 4060 实机纹理回读、双列滑条拖拽、停靠布局与黑市模态校验全绿） |
| 无头模块、内置预设与 21 动作/12+2 步校验 | `CircuitForge/verify.gd` | `Module checks 370 / failures 0` |
| MCP 协议 + 15 Tools + Live RPC + OS 沙盒 + 矢量图元与离线解析测试 | `CircuitForge/test_mcp.py` | `Ran 18 tests ... OK`（纯标准库零依赖） |
| 8 阶段实时 MCP + Live RPC 端到端演示检查 | `python demo_mcp_pipeline.py --check` | `8 / 8` 阶段全通过 |
| 双人格 30 场全维度平衡审计（新 96/160/240 上限） | `python balance_auditor.py --write-report` | **`HEALTHY`（0 异常 · 16/16 模块 `OK` · 三机师拟人 DPS 极差 `16.4%` · 黑市 `190.4 G`）** |
| 极端压力 & OS 级沙盒基准（`benchmark_suite.py`） | 240 发满弹幕战场 + 24 束障碍索敌激光 + Live RPC + 10 项攻防 | 240 弹战场 P95 `9.293–13.436 ms` · 合束误差 `0.000%` · Live RPC 提速 `683×` · 攻防 `10/10 (100%)` |

## 4. 下一阶段可选进阶方向（简历冲刺 / 面试加分）

1. **C++ GDExtension 原生加速模块**（贴合 JD 的 C++/开源引擎二次开发偏好）：将 `beam.gd` 射线求交或 `pattern.gd` 沙盒校验器的热路径用 C++ GDExtension 改写，并与 GDScript 版本做同场景性能对比数据放进简历。
2. **通用项目适配层（Adapter）**：让 `CircuitForge/mcp_server.py` 通过声明式 Adapter 接口接入第二个极简 Godot 演示场景，证明工具链可跨项目复用。
3. **二次元角色立绘/帧动画替换**：`roster.gd` 已预留 `sprite_path` / `portrait_path`，备好素材后即可一键替换机师视觉。
4. **GitHub 公开仓库整理 + 面试讲解稿**：配置个人 GitHub 账号推送代码，补充架构图（引擎 ↔ MCP ↔ 沙盒 ↔ AI 工具链）和 3 分钟项目展示脚本。

## 5. 关键注意事项 / 踩坑备忘

- 仓库使用本地 Git 配置，推到 GitHub 前需将 `git config user.name` / `user.email` 改为本人 GitHub 账号信息。
- `CircuitForge/` 现已 100% 去除第三方 Python 依赖（无需 `pip install` 或 `vendor/`），仅需 Python 3.12 标准库即可直接运行全部 MCP / 平衡审计 / 压测脚本。
- Windows 下注意路径使用正斜杠设置 `FORGE_DIR`（见 `AGENTS.md` 中的 PowerShell 复测命令）。
