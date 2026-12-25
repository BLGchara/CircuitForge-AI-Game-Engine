# 开发日志 · DEVLOG（v0.8 → v3.4 完整演进记录）

> **项目**：《过载回路 / Overload Circuit》（`chara/`）× **CircuitForge AI 引擎控制面**（`CircuitForge/`）  
> **技术栈**：Godot 4.8（GDScript）· Python 3.12 · Standard MCP（JSON-RPC 2.0 over stdio）· C++20 原型  
> **历史归档**：早期雏形笔记见 [Circuit-Forge-Devlog-v0.8-Notes.md](chara/docs/Circuit-Forge-Devlog-v0.8-Notes.md) 与 [Circuit-Forge-Devlog-v0.9.md](chara/docs/Circuit-Forge-Devlog-v0.9.md)。

---

## 一、演进总览（量化成长轨迹）

| 版本 | 核心里程碑 | 测试门禁规模 | AI 引擎能力 | 游戏玩法深度 |
| --- | --- | --- | --- | --- |
| `v0.8–v0.9` | 靶场雏形 + 工作台回放 | `191 + 115 + 8` | 本机 WebSocket + 规则/多轮澄清 | 2 枪型 + 9 弹道 + 固定靶场 |
| `v1.0–v1.2` | 5 回合 Roguelite + MCP 7 工具 + 6 层沙盒 | `230+` | 标准 MCP Server + 事务回滚 + 波次参谋 | 3 角色 + 5 难度 + 掩体 + 回路共振 + 过载合束 |
| `v2.0–v2.4` | 2D 二次元机师 & 机甲群 + 主动技 + 跨项目 Adapter + 离线工坊 | `298 + 207 + 8 + 9` | 双项目 `EngineAdapter` + A/B 对比 + C++20 原型 | 8 精灵 + 无尽模式 + 成就 + 离线自然语言造芯 |
| `v2.6–v3.0` | 中 Boss 指挥官 + 战术设施 + AI 自动试玩 + 1 键现场演示 | `318 + 207 + 8 + 9` | MCP 10 工具 + 15 场无头自动试玩闭环调优 | 晶簇/电容柱 + 连破加速 + 程序化 BGM |
| `v3.1–v3.2` | 黑市安全屋 + 试枪沙袋 + 折射镜 + 强制引导关 + 旗舰 README | `331 + 207 + 8 + 9` | 完整 6 阶段现场演示 + 实拍展示页 | 绯红敌弹 + 7.5px 核心源 + 双枪速切 + 实体黑市 |
| `v3.3` | 双人格 30 场平衡审计 + 闭环进化合成器 + 黑市/工坊/小队 AI | `335 + 207 + 8 + 11` | **MCP 12 工具**（`evolve_module` + `audit_game_balance`） | 黑市 `ECHO 推荐` + 工坊 `ECHO 灵感生成` + 护卫护航 AI |
| **`v3.4`** | **爆炸防抖 + 角色专属激光 + 24 枚三阶模块渐进解锁 + `chara` 作弊码 + 4 首轻柔配乐** | **`347 + 207 + 8 + 11 + 4`** | **7 阶段实时 MCP 演示 + 透明推荐依据** | **24 模块三阶扩容 + 7 组共振 + 温柔护航引导关** |

---

## 二、分阶段迭代记录（按时间倒序）

### v3.4 · 体验抛光、专属激光、24 模块渐进解锁、`chara` 作弊码与轻柔配乐（2026-12-25 · `0ca7aba`）
- **背景与玩家反馈**：多弹同时爆炸时屏幕抖动偏强；激光作为通用模块削弱了角色差异化；开局开放全部模块与智能预测削弱了渐进组装的探索乐趣；背景音乐希望主界面可选轻柔曲目且战斗也保持轻缓。
- **核心改动**：
  1. **爆炸抖动限流与独立开关**（`chara/scripts/arena.gd`）：实现 `add_blast_shake()`（0.18s 冷却门控 + `0.24` 柔和封顶），在设置菜单拆分独立「爆炸抖动：开/关」并持久化。
  2. **激光移出模块池 → 角色专属**（`circuit.gd` / `roster.gd` / `arena.gd` / `lab.gd` / `CircuitForge/bench.gd`）：移除 `GUN_PARTS` 中的「激光」，改为 `Circuit.innate_laser` 专属机制——仅「星织·棱镜」天生搭载光学激光，枪管槽位替换为全新 T3 模块 **`暴击`**（25% 触发 1.75× 会心暴击）。
  3. **24 枚三阶模块库 + 渐进解锁 + 智能预测门控 + `chara` 作弊码**（`circuit.gd` / `panel.gd` / `profile.gd` / `game.gd` / `shop_room.gd`）：
     - 弹道模块由 9 → **12 枚（6×2 货架）**，新增 **`反弹`（T2）**、**`穿甲`（T2）**、**`链雷`（T3）**，新增「跳弹追猎」「雷暴链裂」两组共振（共 7 组）。
     - 开局开放 9 枚 T1 基础模块，随波次推进/黑市采购逐步解锁 T2/T3；累计解锁满 **14 枚**自动解锁 AI 智能预测与一键参谋；ECHO 卡片同步展示透明 **`依据：理论DPS × 波次权重 × 共振`**。
     - 主界面新增 **`🔑 作弊码`** 入口并支持直接键入 **`chara`**，一键全解锁全部 24 模块、8 蓝图、智能预测、成就与教程。
  4. **4 首轻柔配乐 & 新兵引导升级**（`sfx.gd` / `game.gd` / `tutorial_stage.gd`）：重写 BGM 为 `74–84 BPM` 柔润八音盒/Lo-Fi 电钢/竖琴（星海微光 / 霓虹细雨 / 棱镜圆舞 / 港湾小憩），主界面与设置均可随时切换；新兵引导关升级为 50% 血量温柔护航 + 胸口核心标注 + 动态方向指引箭头。
- **验证**：`smoke.gd` `347/347` 零报错，6 大回归套件 + 4 张 GPU 实机截图目视全通过。

---

### v3.3 · 全维度双人格平衡性判定与闭环调优 + 12 MCP 工具 + 游戏内 AI 深化（2026-12-25 · `40a0224`）
- **核心改动**：
  1. **双人格全维度平衡审计与闭环调优**（`CircuitForge/balance_auditor.py` / `playtest_runner.gd` / `BALANCE_REPORT.md`）：
     - 升级自动试玩 Bot 支持 `human`（反应延迟 + 瞄准抖动）vs `pro`（极限微操 + ECHO 最优配装）30 场全 5 波战役，联合审计单模块 ROI、8 枚蓝图、第 3 波黑市经济与难度/角色曲线。
     - 依据初检 4 项异常（`IMBALANCED`）定向修复：平滑难度 III→IV 断崖（`human` 难度 IV 胜率 `0% → 100%`）、校准黑市经济（`251.4 G → 162.4 G`，均购 `3.41/5` 件）、缩小拟人三角色 DPS 极差（`64.6% → 18.6%`）、上调「双星超新星」功耗至 8W 并收紧「命散」破片角至 ±30°。复测 **`verdict: HEALTHY`（0 异常）**。
  2. **AI 开发应用升级（MCP Tool #11 & #12）**（`CircuitForge/ai_evolver.py` / `mcp_server.py` / `mcp_runner.gd` / `demo_mcp_pipeline.py`）：
     - 新增 `evolve_module`（基于无头 `batch_simulate` 的闭环多代进化式 DSL 芯片合成器，2 代实机筛选仅 ~1s）与 `audit_game_balance`（全维度平衡审计官）；现场演示脚本升级至 **7 阶段**（3.63s 全通）。
  3. **游戏内 AI 升级**（`advisor.gd` / `shop_room.gd` / `nl_forge.gd` / `forge_modal.gd` / `arena.gd`）：黑市商店 `🤖 ECHO 推荐` AI 导购铭牌与点评卡、离线试制工坊 `🤖 ECHO 灵感生成` 构筑定制按钮、护卫卡位护航与侦察蜂双钳包夹小队 AI、非刷屏 ECHO 实战播报。
- **踩坑与修复**：修复 `advisor.gd` Godot 4.8 Variant 严格类型推断与 `nl_forge.gd` 格式串未转义 `%%`；GPU 截图验收修复进店转场暗淡采样。

---

### v3.1–v3.2 · 高对比弹幕、胸口核心、实体黑市安全屋、折射镜与旗舰文档（2026-12-25 · `fd95f19`, `8bb7854`, `ff2a493`）
- **核心改动**：
  - 敌弹统一为高对比深黑描边绯红威胁色，机师胸口常驻清晰 `7.5px` 白色菱形核心源精准判定；经用户测试反馈后，在 `v3.2` 干净移除擦弹机制以保持弹幕躲避节奏纯粹。
  - 新增元气骑士风**可自由走动实体黑市商店安全屋**（`shop_room.gd` + 2D 商人小姐姐 `merchant.png`），每 3 回合（Wave 3/6/9…）自动进入，含地上 5 商品、刷新座、左侧直开改装台、左上角**全息试枪沙袋（2.5s 滚动实时 DPS）**及右侧跃迁门。
  - 新增**双枪速切增幅（+25% / 1.8s）与副枪后台自动换弹**、**45° 光学折射镜柱（实弹/激光反射 +15% 增伤）**、低血量/受击红边警报、扫描线过场、9 项成就局外加成（隐藏 2 枚传说蓝图、开局 `+15G`、永久 `+1W`）与难度 V Boss 二阶段 25% 护盾。
  - 音效引擎重构为 19 组元气骑士/杀戮尖塔风分层瞬态打击/金属护盾/金币音效；编写旗舰根目录 `README.md` 与 4 张 GPU 实拍展示图。

---

### v2.5–v3.0 · 持久化自制芯片库、中 Boss、战术设施、AI 试玩闭环与面试脚本（2026-12-25 · `5b2e2ec`, `af45374`, `30680c2`, `83d34c1`）
- **核心改动**：
  - 离线自然语言工坊支持本地持久化芯片库（`user://custom_blueprints.json`，读取时二次白名单校验防篡改）并接入战役整备页。
  - 新增第 3 回合精英中 Boss「**重装棱镜指挥官**」（288×288 机甲精灵 + 掩体阻挡扫射激光）与战区可破坏设施（**过载晶簇** 168px 范围爆破 / **相位电容柱** 刷新冲刺并减 60% 技能 CD）。
  - 构建无头自动 AI 平衡试玩机器人（`playtest_runner.gd` + `ai_playtester.py`）与 MCP Tool #10 `run_balance_playtest`，依据 15 局实测闭环强化零式·霓虹主动技（均伤 `55.1 → 65.3 DPS`）。
  - 新增连破加速 HUD（`×4+ COMBO` 射速 +12%）、1 键现场演示脚本 `demo_mcp_pipeline.py` 与 3 分钟面试讲解稿 `INTERVIEW_DEMO.md`。

---

### v2.0–v2.4 · 2D 二次元小人与机甲群、主动技、跨项目 Adapter、压测与 C++20 原型（2026-12-25 · `1da92c8` → `f133de9`）
- **核心改动**：
  - 淘汰圆环/战机占位，生成并精细抠图去白边 **3 位 2D 女性 Q 版机师**（直立视角、左右翻转、呼吸/奔跑弹跳、冲刺幻影）与 **5 款赛博机甲敌机/主脑 Boss 透明 PNG**；实装相位冲刺无敌帧、击破微顿帧、3 位角色专属主动技（`E`/右键）、棱镜护卫定向减伤盾、黄金精英词条与无尽过载模式（Wave 6+）。
  - 抽象通用 `EngineAdapter` 接口并接入第二异构验证项目 `tower-defense-demo`（验证 MCP 跨项目复用性）；新增游戏内离线纯 GDScript 自然语言造芯弹窗（`nl_forge.gd` + `forge_modal.gd`）与 MCP Tool #9 `diff_modules`。
  - 建立可复现 120 帧极限压测与 7 类安全攻防套件（`benchmark_suite.py`）：极限 3× 分裂激光均值 **`~2.7 ms/帧`**，合束能量守恒误差 **`0.0%`**，攻防拦截 **`7/7 (100%)`**；提供与 `beam.gd` 算法严格对齐的 C++20 零分配光学核心原型 `CircuitForge/native_proto/beam_kernel.hpp`。

---

### v1.0–v1.2 · 5 回合 Roguelite、过载合束限流、标准 MCP 通信与 6 层安全沙盒（2026-12-23–25 · `e375c26` → `88556a7`）
- **核心改动**：
  - 将靶场原型升级为独立封面标题页 + 选人/5 难度整备 + 5 回合科幻战区 + 3 选 1 奖励的完整 Roguelite 循环；重构激光与分裂（1.3× 速射）、分靶索敌、红蓝融合紫光束继承下游芯片全链路。
  - 首创「**⚡ 过载合束**」能量守恒限流算法（分裂深度 ≤ 2、分支预算 24/84、超额分支能量精确浓缩回主束），搭配同款模块每枪限 3 枚、零分配射线求交与自适应 2D 渲染 LOD，彻底根治多分裂掉帧。
  - 零第三方依赖构建标准 **MCP Server（JSON-RPC 2.0 over stdio）** + 6 层安全沙盒（`sandbox.py` / `Circuit.apply_transaction()` 原子回滚 / `SandboxBudget` 动态熔断）+ 离线波次感知 **ECHO AI 战术参谋**（`advisor.gd`），并确立 `chara/` 与 `CircuitForge/` 100% 物理与逻辑解耦红线。

---

## 三、关联文档导航

| 文档 | 用途 |
| --- | --- |
| [README.md](README.md) | 项目首页、GPU 实机截图展示、量化指标与简历描述模板 |
| [ARCHITECTURE.md](ARCHITECTURE.md) | 系统总体架构图（Mermaid）、6 层安全沙盒图与 TapTap JD 对照 |
| [INTERVIEW_DEMO.md](INTERVIEW_DEMO.md) | 3 分钟实机演示脚本与面试高频追问速答表 |
| [HANDOFF.md](HANDOFF.md) | GPT ↔ Antigravity 多助手无缝交接单与详细测试状态 |
| [AGENTS.md](AGENTS.md) | 协同开发规范、核心文件索引、工程红线与 PowerShell 验证命令 |
| [CircuitForge/MCP_README.md](CircuitForge/MCP_README.md) | 12 个 MCP Tools + 3 Resources 接入配置与说明 |
| [CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md) | 双人格 30 场实机自动平衡审计报告（Before/After 实证） |
| [CircuitForge/BENCHMARK_REPORT.md](CircuitForge/BENCHMARK_REPORT.md) | 120 帧极限光路/弹幕性能压测与 7 类安全攻防报告 |
