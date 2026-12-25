# TapTap AI 游戏引擎开发实习 · 3 分钟实机演示与面试讲解稿

> 项目：《过载回路 / Overload Circuit》(`chara/`) × **CircuitForge AI 引擎控制面** (`CircuitForge/`)  
> 当前版本：`v3.4` · 100% 本地可离线运行、零外部付费 API 依赖即可复现全部演示与量化数据。

---

## 一、30 秒电梯演讲（项目一句话定位）

我基于 **Godot 4.8** 独立迭代了一套**引擎本体与 AI 控制面严格解耦**的 AI 原生游戏开发原型：
- 游戏本体 `chara/` 是零外部依赖的完整 5 回合 + 无尽过载动作弹幕肉鸽（2D 二次元 Q 版角色、角色专属光学激光、24 枚三阶渐进解锁模块库与 7 组回路共振、实体黑市安全屋与试枪沙袋、离线自然语言试制芯片工坊、`chara` 全解锁作弊码及 4 首轻柔程序化配乐）。
- 外挂控制面 `CircuitForge/` 实现了标准 **MCP（JSON-RPC 2.0 over stdio）12 工具服务端**、**6 层安全沙盒**、**双项目可插拔 `EngineAdapter`**、**闭环多代进化式 DSL 芯片合成器（`evolve_module`）** 与 **双人格 30 场自动化平衡审计官（`audit_game_balance`）**，完整跑通「**自然语言 → 声明式 DSL → 沙盒校验 → 60 Hz 物理试射 → 闭环进化生成 → 双人格自动试玩 → 平衡调优闭环**」。

---

## 二、3 分钟现场演示脚本（直接按步骤点开/运行）

### 第 1 分钟：一键跑通 7 阶段实时 MCP 引擎通信链路（最震撼开场）

在 PowerShell 执行：
```powershell
python F:\godot\CircuitForge\demo_mcp_pipeline.py
```
**约 3.6 秒自动现场展示 7 步真实交互**：
1. **MCP 握手与跨项目适配器发现**：返回 **12 个 Tools** + 2 个异构项目适配器（真实 Godot 4.8 `overload-circuit` + 第二验证项目 `tower-defense-demo`），证明工具链不绑定单一游戏。
2. **自然语言 → 安全白名单 DSL**：把中文「星雨」实时编译成声明式 JSON 并经 `pattern.gd` 校验。
3. **实时安全攻防拦截**：现场向引擎注入 `{"op":"exec"}` 代码执行指令与 `../../chara/hacked` 目录穿越路径，展示沙盒毫秒级双拦截并记录审计日志 `mcp_audit.jsonl`。
4. **真实 Godot 4.8 无头 60 Hz A/B 对比（`diff_modules`）**：对比两份芯片实机伤害与帧耗时，直接给出胜负与增幅结论。
5. **受约束组合优化（`optimize_loadout`）**：在供电上限与同款 ≤ 3 约束内求解最优配装与多重回路共振（可自动发现「双星超新星 → 链雷 → 爆炸 → 命散 → 反弹 → 穿甲」4 重共振）。
6. **闭环多代进化式 DSL 芯片合成（`evolve_module`，Tool #11）**：在真实无头 Godot 4.8 批量仿真（`batch_simulate`）中按「伤害 × 瓦特效率 × 性能预算」自动进化筛选安全高伤芯片。
7. **无头 AI 自动试玩机器人（`run_balance_playtest`）**：AI Bot 操控真实战斗引擎自动走位躲弹、放技能、过关并回传 DPS 与平衡建议。

### 第 2 分钟：双击启动正式游戏，展示可玩性与离线 AI 闭环

双击 [F:\godot\chara\Play.cmd](file:///F:/godot/chara/Play.cmd)（现场演示可直接按顶部 **`🔑 作弊码`** 或键盘敲 **`chara`** 一键解锁全部 24 枚模块、蓝图与智能预测）：
1. **标题页与选人页**：展示顶部轻柔配乐切换器（4 首舒缓纯合成配乐）、3 位 2D 二次元女性 Q 版机师（突出「星织·棱镜」**角色专属激光** vs 实弹双枪机师）、5 档正负词条难度与「🏆 战绩与成就」。
2. **实战手感与机制深度**：展示高对比绯红敌弹 + 胸口 `7.5px` 核心源精准判定、45° 光学折射镜柱、双枪速切与后台换弹、护卫卡位护航小队 AI、可破坏晶簇/电容柱、防叠加柔化爆炸抖动（`Esc` 可独立关闭爆炸抖动）与 `F3` 沙盒性能遥测。
3. **黑市商店与整备页离线 AI 体验**：展示每 3 回合进入的元气骑士风**实体黑市安全屋**（2D 商人露娜 + **`🤖 ECHO 推荐` AI 导购** + 左上角全息试枪沙袋），以及整备页 **ECHO 战术参谋**（透明展示推荐依据公式）、**24 枚三阶模块渐进货架**与 **`✨ 离线试制工坊 (N)`**（含 **`🤖 ECHO 灵感生成`** 一键定制）。

### 第 3 分钟：讲透「双人格闭环平衡调优」与「C++20 性能优化」

打开 [CircuitForge/BALANCE_REPORT.md](file:///F:/godot/CircuitForge/BALANCE_REPORT.md) 与 [CircuitForge/BENCHMARK_REPORT.md](file:///F:/godot/CircuitForge/BENCHMARK_REPORT.md)：
- **真实数据闭环故事（v3.2 → v3.3 双人格 30 场审计）**：
  1. 运行 `python CircuitForge/balance_auditor.py --write-report` 跑完 **`human`（拟人反应延迟/抖动）vs `pro`（极限微操）共 30 场全 5 波战役** + 9 模块 + 8 蓝图 + 第 3 波黑市经济审计。
  2. 初检精准暴露 4 处失衡（`verdict: IMBALANCED`）：难度 III→IV 断崖（`human` 胜率 `100%→0%`）、黑市经济过剩（`251.4 G` 无脑买 `4.0/5` 件）、`human` 三角色 DPS 极差 `64.6%`、`双星超新星` 7W 过强（`16.1 dmg/W`）。
  3. 闭环调优后复测 30 场达到 **`verdict: HEALTHY`（0 异常）**：`human` 难度 I–IV `100%` 平滑过渡到深渊难度 V；三角色拟人胜率同为 `80.0%` 且 DPS 极差骤降至 **`18.6%`**；黑市到店均持校准至 **`162.4 G`**（`3.41/5` 件）。
- **性能与沙盒量化指标**：
  - 极限 3×分裂激光 + 融合 + 4 掩体 + 8 靶 120 帧均值 **`~2.7 ms/帧`**（远低于 60 FPS 的 `16.67 ms`），**过载合束能量守恒误差 `0.0%`**。
  - 7 类安全攻防用例 **`7/7 (100%)` 拦截**；[CircuitForge/native_proto/beam_kernel.hpp](file:///F:/godot/CircuitForge/native_proto/beam_kernel.hpp) 预留与 `beam.gd` 算法严格对齐的 C++20 GDExtension 零分配下沉原型。

---

## 三、面试官高频追问速答表

| 追问方向 | 核心回答要点 |
| --- | --- |
| **为什么用声明式 DSL 而不让大模型直接生成 GDScript/Python？** | 杜绝 RCE 风险、保证解析与校验可形式化验证（12 动作白名单、≤6 步、分支乘积 ≤12），同时结合 `apply_transaction()` 原子回滚，确保 AI 修改永远不会把引擎或玩家存档搞崩。 |
| **游戏本体和 AI 工具链怎么解耦的？** | `chara/` 零引用 `CircuitForge/` 与任何外部 SDK，独立导出即可玩；`CircuitForge/` 通过无头 Godot 子进程 + 标准 MCP stdio 与游戏内核交互，且用 `EngineAdapter` 抽象证明可无缝切换第二项目（`tower-defense-demo`）。 |
| **多重分裂弹幕/激光卡顿怎么解决的？** | 三板斧：① **过载合束**（限制分裂深度=2、分支预算=24/84，超额分支按比例浓缩回主束，总伤害守恒误差 0.0%）；② 热路径零分配 Slab 求交 + 单分支 LOS/目标缓存；③ 高密度自适应 2D 渲染 LOD + `SandboxBudget` 实时帧耗时熔断。 |
| **如果迁移到 Unity / UE5 或团队现有引擎怎么落地？** | MCP Server、沙盒策略层（路径/超时/密钥剥离/审计）与 `EngineAdapter` 均与 Godot 无关；接入新引擎只需实现 4 个适配方法（`get_schema` / `validate_spec` / `simulate` / `optimize`）和对应的无头执行器。 |
