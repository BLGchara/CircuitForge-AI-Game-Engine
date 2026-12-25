# TapTap AI 游戏引擎开发实习 · 3 分钟实机演示与面试讲解稿

> 项目：《过载回路 / Overload Circuit》(`chara/`) × **CircuitForge AI 引擎控制面** (`CircuitForge/`)  
> 当前版本：`v3.0` · 100% 本地可离线运行、零外部付费 API 依赖即可复现全部演示与量化数据。

---

## 一、30 秒电梯演讲（项目一句话定位）

我基于 **Godot 4.8** 独立迭代了一套**引擎本体与 AI 控制面严格解耦**的 AI 原生游戏开发原型：
- 游戏本体 `chara/` 是零外部依赖的完整 5 回合 + 无尽过载动作弹幕肉鸽（2D 二次元 Q 版角色、6 款机甲敌机/中 Boss/主脑 Boss、双层电路编程弹道、离线自然语言试制芯片工坊与波次 AI 战术参谋）。
- 外挂控制面 `CircuitForge/` 实现了标准 **MCP（JSON-RPC 2.0 over stdio）10 工具服务端**、**6 层安全沙盒**、**双项目可插拔 `EngineAdapter`** 与 **全自动无头 AI 平衡试玩机器人**，完整跑通「**自然语言 → 声明式 DSL → 沙盒校验 → 60 Hz 物理试射 → AI 自动试玩 → 平衡调优闭环**」。

---

## 二、3 分钟现场演示脚本（直接按步骤点开/运行）

### 第 1 分钟：一键跑通 6 阶段实时 MCP 引擎通信链路（最震撼开场）

在 PowerShell 执行：
```powershell
python F:\godot\CircuitForge\demo_mcp_pipeline.py
```
**约 2.6 秒自动现场展示 6 步真实交互**：
1. **MCP 握手与跨项目适配器发现**：返回 10 个 Tools + 2 个异构项目适配器（真实 Godot 4.8 `overload-circuit` + 第二验证项目 `tower-defense-demo`），证明工具链不绑定单一游戏。
2. **自然语言 → 安全白名单 DSL**：把中文「星雨」实时编译成声明式 JSON 并经 `pattern.gd` 校验。
3. **实时安全攻防拦截**：现场向引擎注入 `{"op":"exec"}` 代码执行指令与 `../../chara/hacked` 目录穿越路径，展示沙盒毫秒级双拦截并记录审计日志 `mcp_audit.jsonl`。
4. **真实 Godot 4.8 无头 60 Hz A/B 对比（`diff_modules`）**：对比两份芯片实机伤害与帧耗时，直接给出胜负与增幅结论。
5. **受约束组合优化（`optimize_loadout`）**：在供电上限与同款 ≤ 3 约束内求解最优配装与多重回路共振。
6. **无头 AI 自动试玩机器人（`run_balance_playtest`）**：AI Bot 操控真实战斗引擎自动走位躲弹、放技能、过关并回传 DPS 与平衡建议。

### 第 2 分钟：双击启动正式游戏，展示可玩性与离线 AI 闭环

双击 [F:\godot\chara\Play.cmd](file:///F:/godot/chara/Play.cmd)：
1. **标题页与选人页**：展示 3 位 2D 二次元女性 Q 版机师（直立视角、呼吸/奔跑/冲刺残影）、5 档正负词条难度与「🏆 战绩与成就」系统。
2. **实战手感与机制深度**：展示激光与实弹双枪切换、掩体阻挡的指挥官扫射激光、可破坏晶簇（⚡引爆）与电容柱（✦充能）、相位冲刺无敌帧、`E` 专属主动技、连破加速 HUD、零依赖程序化科幻音效与循环合成 BGM（`Esc` 设置页可随时开关与切换 `F3` 性能预算遥测）。
3. **整备页离线 AI 体验**：展示 **ECHO AI 战术参谋**（按下一波敌群/Boss 弱点一键事务出装 + `Ctrl+Z` 回滚）与 **`✨ 离线试制工坊 (N)`**（中文直造试制芯片 + 跨局持久化自制芯片库）。

### 第 3 分钟：讲透「闭环 AI 驱动平衡调优」与「C++20 性能优化」

打开 [CircuitForge/BALANCE_REPORT.md](file:///F:/godot/CircuitForge/BALANCE_REPORT.md) 与 [CircuitForge/BENCHMARK_REPORT.md](file:///F:/godot/CircuitForge/BENCHMARK_REPORT.md)：
- **真实数据闭环故事**：
  1. 运行 `python CircuitForge/ai_playtester.py` 跑完 **3 角色 × 5 难度 = 15 场全 5 波实机战役**。
  2. 初版遥测暴露出 **零式·霓虹均伤仅 54.0–55.1 DPS**，落后星织/绯刃约 **27–37%**（根因：另两位角色的主动技附带直伤，零式仅装弹提速）。
  3. 据此给零式「相位过载」补充 +25% 过载伤害与 6 枚寻的相位针，同时上调难度 IV–V 敌方强度，**再次复测 15 局**：零式 DPS 跃升至 **`65.3 DPS`（+18.5%）**，三角色均伤极差收窄至 **`13.5%`**。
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
