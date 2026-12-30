# AGENTS.md · 过载回路 & Circuit Forge 协同开发规范

本文件由本仓库的所有 AI 助手（桌面版 GPT、Antigravity 等）共同遵守，确保多工具切换与接棒时架构一致、测试不回归。

## 1. 项目定位与目录边界

本项目面向 **AI 游戏引擎开发** 方向，包含两个严格解耦的目录：

- `chara/`：**《过载回路 / Overload Circuit》游戏本体**（Godot 4.8，GDScript，Windows 键鼠）。
  - **硬约束**：`chara/` 必须能通过 `Play.cmd` 或 Godot F5 独立运行，**绝对禁止**在 `chara/` 中硬编码依赖 `CircuitForge/`、Python 服务或任何外部模型 SDK。
  - 所有界面与视觉效果采用纯代码程序化绘制（统一复用 `chara/scripts/instruments.gd`）。
- `CircuitForge/`：**无头 AI 游戏引擎控制面与自动化工程工具链**（纯 Python 3.12 标准库零第三方依赖 + Godot 4.8 无头沙盒脚本）。
  - 提供标准 MCP（15 Tools + 3 Resources）、常驻低延迟 Live Engine RPC、6 层 + OS 级 Job Object 安全沙盒、30 场双人格平衡审计官、闭环进化合成器、可复现压测套件与 C++20 原型（游戏内玩家试制工坊已完整内置在 `chara/` 本体中，不再保留外挂 GUI 弹窗 `Forge.cmd`）。
  - 发布游戏时仅导出 `chara/`，不分发 `CircuitForge/`。

## 2. 核心文件索引

| 路径 | 职责 |
| --- | --- |
| `chara/scripts/pattern.gd` | 试制芯片 DSL 白名单规则与参数校验（20 种动作、1–6 玩法 + 最多 1 外观、分支乘积 ≤ 12） |
| `chara/scripts/circuit.gd` | 双层电路状态、功耗/库存/互斥规则、`compile_plan()`、事务回滚、共用分裂/满上限腾位与 `SpatialGrid` |
| `chara/scripts/lab.gd` | 靶场主循环、实体弹推进、两趟合批高密弹幕渲染、激光持续供能与分靶 DPS |
| `chara/scripts/beam.gd` | 激光光路逐段求交、遮挡截断、穿透、分叉与持续索敌 |
| `chara/scripts/fusion.gd` | 红蓝光幕反弹、配对哈希与空间分桶加速的三触发模式 × 四作用域紫弹融合 |
| `chara/scripts/instruments.gd` | 终末地风格绘引擎、预烘焙弹丸/星形 GPU 贴图、查表星芒、自定义外观弹与光束渲染 |
| `chara/scripts/panel.gd` | 弹道板与整枪改装 UI、命中检测、无靶出膛预览、同款上限与过载合束指示 |
| `chara/scripts/sandbox_budget.gd` | 性能预算三档（节能 96 / 标准 160 / 高配 240 弹）、实时帧耗时监控与动态熔断降级 HUD |
| `chara/scripts/advisor.gd` | 游戏内波次感知 AI 战术参谋、黑市商店 ECHO 智能导购（`recommend_shop`）与战后复盘 |
| `chara/scripts/sfx.gd` | 零依赖元气骑士/杀戮尖塔风 PCM 音效（19 组）+ 4 首轻柔舒缓可选循环配乐（星海微光/霓虹细雨/棱镜圆舞/港湾小憩） |
| `chara/scripts/shop_room.gd` | 元气骑士风实体黑市商店安全屋（2D 商人露娜、地上 5 商品 + `🤖 ECHO 推荐`、试枪沙袋、改装台与传送门） |
| `chara/scripts/tutorial_stage.gd` | 强制性 4 阶段温柔护航新兵引导关（胸口核心光环、动态指引箭头、基础组装体验与晶簇毕业演练） |
| `chara/scripts/profile.gd` | 局外持久战绩档案、24 模块三阶渐进解锁表、14 模块智能预测门控、`chara` 全解锁作弊码与 9 项成就 |
| `chara/scripts/nl_forge.gd` + `forge_modal.gd` | 游戏内纯 GDScript 离线自然语言试制工坊 + `🤖 ECHO 灵感生成` 构筑定制 + 跨局自制芯片库 |
| `chara/scripts/roster.gd` | 3 位 2D 女性 Q 版机师（星织·棱镜专属激光）与 6 款 2D 机甲敌机/中 Boss/主脑精灵加载、5 难度、3 主题与 8 蓝图 |
| `chara/scripts/arena.gd` | 战役主循环、状态宿主、空间网格高弹幕碰撞/满上限主发优先与核心战斗模拟（4,967 行） |
| `chara/scripts/arena_render.gd` | 战区 DPI 自适应 `SubViewport` 静态地图缓存、铺屏巨像/敌机、两趟合批高密弹幕、HUD 与全量弹窗绘制（无状态委托） |
| `chara/scripts/boss_director.gd` | 七大首领机动 AI、招式调度、三大铺屏泰坦失衡击破条与首领危害区（无状态委托） |
| `chara/scripts/arena_skills.gd` | 三机师 6 套 A/B 主动技属性汇总、充能通知与技能释放/运行期推进（无状态委托） |
| `chara/scripts/arena_input.gd` | 战役全量键鼠输入分发、Esc 分层菜单、4 步教学锁定、改装台/复盘/统计面板点击交互（无状态委托） |
| `chara/scripts/arena_wave.gd` | 波次编排、10 种特色地形与障碍生成、9 种奇遇事件调度及炸药桶/液氮桶等战场道具引爆（无状态委托） |
| `chara/tests/smoke.gd` + `chara/tests/suites/*.gd` | 精简回归入口（616 行，支持 `--only core\|mid\|ui\|combat\|modern` 与 `--v510-window`）+ 5 大领域测试套件（~5,900 项 + 275 窗口项） |
| `CircuitForge/mcp_server.py` | 标准 MCP（JSON-RPC 2.0 over stdio）引擎通信服务（15 Tools + 3 Resources，纯标准库零依赖） |
| `CircuitForge/live_rpc.py` + `live_engine_host.gd` | 常驻低延迟 Live Engine RPC（127.0.0.1 TCP NDJSON + 256-bit Bearer Token 热更与原子回滚） |
| `CircuitForge/prompt_parser.py` + `presets.gd` | 供 MCP 使用的无头离线自然语言解析、多轮澄清与内置预设清单（零外部依赖） |
| `CircuitForge/adapter.py` | 可插拔 `EngineAdapter` 抽象层（`overload-circuit` + 第二验证项目 `tower-defense-demo`） |
| `CircuitForge/mcp_runner.gd` | 无头 Godot 4.8 沙盒执行器（校验/试射/优化/`audit_modules`/`batch_simulate`） |
| `CircuitForge/ai_evolver.py` | 闭环多代进化式 DSL 芯片合成器（MCP Tool #11 `evolve_module`） |
| `CircuitForge/balance_auditor.py` + `playtest_runner.gd` + `ai_playtester.py` | 双人格（`human` vs `pro`）30 场全维度自动平衡审计官（MCP Tool #12）与 `BALANCE_REPORT.md` 生成器 |
| `CircuitForge/demo_mcp_pipeline.py` + `INTERVIEW_DEMO.md` | 1 键 8 阶段实时 MCP + Live RPC 现场演示脚本与 3 分钟面试讲解稿 |
| `CircuitForge/sandbox.py` | OS 级 Windows Job Object + 动态资源隔离、路径穿越防护、动作白名单预检与结构化审计日志 |
| `CircuitForge/benchmark_suite.py` | 可复现 120 帧压测、能量守恒校验、MCP/Live RPC 延迟与安全攻防评测套件 |
| `ARCHITECTURE.md` | 面向面试官的系统架构图、6 层安全沙盒说明与实测量化报告 |
| `CircuitForge/bench.gd` | 场景树外 60 Hz 独立沙盒试射与 10 组组合矩阵报告 |
| `CircuitForge/verify.gd` | 无头模块、内置预设与 20 动作/7 步沙盒校验测试 |
| `CircuitForge/test_mcp.py` | MCP 协议握手、实机工具链路、Live RPC、离线解析与沙盒安全攻防集成测试 |

## 3. 安全与工程红线

1. **禁止任意代码执行**：无论本地规则还是 AI 生成，只能产出受 `pattern.gd` 校验的数据结构/注册动作，不得动态 `eval` 或执行未受控脚本。
2. **凭据不入库**：任何 `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN` / 私人 Token 仅从环境变量读取，严禁写入代码或提交到 Git。
3. **不破坏既有约束**：新增能力必须同时补充校验、执行逻辑、自动化测试与文档记录。
4. **大文件不入库**：`Godot_v4.8-stable_win64.exe`、`.zip`、`chara/.godot/` 等由根 `.gitignore` 排除。

## 4. 每次改动后的标准验证命令（Windows PowerShell）

在 `F:\godot\CircuitForge` 目录下执行以下全部检查（零第三方依赖、不发起外部付费模型请求）：

```powershell
$env:FORGE_DIR = (Get-Location).Path.Replace('\','/')
$godot = '..\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path ../chara --script res://tests/smoke.gd
& $godot --headless --path ../chara --script "$env:FORGE_DIR/verify.gd"
python test_mcp.py -v
```

可选窗口实机与快速定向回归：

```powershell
& $godot --path ../chara --script res://tests/smoke.gd -- --v510-window
& $godot --headless --path ../chara --script res://tests/smoke.gd -- --only modern
```

## 5. 多 Agent 交接约定（GPT ↔ Antigravity）

- 每次开工前：**先读 `AGENTS.md` 和 `HANDOFF.md`**，并执行 `git status` / `git diff` 了解现场。
- 每次准备交棒前（如 GPT 5h 额度低于 10%）：
  1. 尽量把当前阶段性成果做一次清晰的本地 `git commit`（如果代码未完成，保留工作区并在 `HANDOFF.md` 标明未提交改动）。
  2. 更新根目录的 `HANDOFF.md`，如实记录：当前目标、已改文件、未完成项、关键决策/踩坑、最新测试结果。
  3. 明确写出下一步第一步该做什么，便于接棒方 30 秒内续上。
