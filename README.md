# 过载回路 · Overload Circuit × CircuitForge

> **AI-Native Game Engine Prototype & Action Bullet-Hell Roguelike (Godot 4.8 + Python 3.12 + Standard MCP)**  
> 严格解耦的「可独立发布游戏本体 (`chara/`)」与「AI 引擎控制面 (`CircuitForge/`)」——实现 **自然语言 → 声明式安全 DSL → 6 层沙盒校验 → 60 Hz 实机物理试射 → 全自动 AI 平衡试玩 → 数据闭环调优** 全链路。

---

## 📸 实机画面（Godot 4.8 GPU 实拍）

| 深空全息标题界面 & 成就体系 | 实战：45° 折射镜激光 × 重装指挥官 × 胸口核心判定 |
| :---: | :---: |
| ![Title Screen](docs/screenshots/01_title_screen.png) | ![Combat Mirror & Commander](docs/screenshots/02_combat_mirror_commander.png) |

| 元气骑士风实体黑市安全屋（2D 商人 + 地面 3 选 1 + `🤖 ECHO 推荐` 导购 + 靠近交互） | 回合整备：即时试射调试舱 + 4 目标智能预测 + 双层弹道编程 |
| :---: | :---: |
| ![Shop Room & DPS Dummy](docs/screenshots/03_shop_room_dummy.png) | ![Intermission AI Advisor](docs/screenshots/04_intermission_ai_advisor.png) |

---

## ✨ 核心工程与玩法亮点

### 1. AI 游戏引擎控制面（`CircuitForge/`）
- **标准 MCP（JSON-RPC 2.0 over stdio）15 工具服务端**（[CircuitForge/mcp_server.py](CircuitForge/mcp_server.py)）：零第三方依赖，直接接入 Antigravity / Desktop GPT / Claude Desktop / Cursor。
- **常驻低延迟 Live Engine RPC 实时热更与原子热回滚**（[CircuitForge/live_engine_host.gd](CircuitForge/live_engine_host.gd) + [CircuitForge/live_rpc.py](CircuitForge/live_rpc.py) + MCP Tools #13–#15）：本地 `127.0.0.1` TCP NDJSON 长连接 + 256-bit Bearer Token 鉴权，消除冷启开销——实测 `validate` 由 **`1180 ms → 2.59 ms`（455.7× 提速）**、`simulate` 由 **`1542 ms → 4.24 ms`（363.8× 提速）**；支持毫秒级 `live_hot_patch`（`2.1 ms`）、违规自动事务回滚与 32 步 `live_hot_rollback`（`1.96 ms`）。
- **OS 级 Windows Job Object + 6 层纵深安全沙盒**（[CircuitForge/sandbox.py](CircuitForge/sandbox.py) + [chara/scripts/pattern.gd](chara/scripts/pattern.gd)）：纯 `ctypes` 以 `CREATE_SUSPENDED → AssignProcessToJobObject → ResumeThread` 零竞态挂载内核级内存上限（512 MB）、进程数上限（4）、关闭即杀整树与并发槽位池（`SandboxSlotGuard`），叠加声明式 **15 动作白名单（含 `nova` 环爆 / `bounce` 弹射 / `pierce` 穿透）**、路径穿越拦截、密钥剥离与运行时帧预算熔断，实现 **10 / 10（100%）攻防拦截**。
- **可插拔跨项目 `EngineAdapter` 抽象层**（[CircuitForge/adapter.py](CircuitForge/adapter.py)）：同一套 MCP 协议与沙盒同时驱动真实 Godot 4.8 引擎 (`overload-circuit`) 与异构验证项目 (`tower-defense-demo`)。
- **闭环多代进化合成器 & 双人格平衡审计官**（[CircuitForge/ai_evolver.py](CircuitForge/ai_evolver.py) + [CircuitForge/balance_auditor.py](CircuitForge/balance_auditor.py)）：在无头 Godot 4.8 批量物理仿真中自动变异产出帕累托最优芯片，并以 `human` vs `pro` 双人格 30 场实机战役闭环校准平衡（[CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md) —— `verdict: HEALTHY`，拟人三角色极差 `64.6% → 18.6%`）。
- **零分配光学求交、高密光束合批与 C++20 GDExtension 原型**（[chara/scripts/beam.gd](chara/scripts/beam.gd) + [chara/scripts/instruments.gd](chara/scripts/instruments.gd) + [CircuitForge/native_proto/beam_kernel.hpp](CircuitForge/native_proto/beam_kernel.hpp)）：过载合束能量守恒计入 `分裂×3` 专精后误差 **`0.000%`**；空白直跳 + 共线合点 + 高密光束 `draw_multiline` 合批使最重 24 束障碍索敌压测降至 **`5.44 ms/帧`**，无限制 63 束预测激光实机满帧 **`71.7 FPS`**。

### 2. 完整可玩肉鸽游戏本体（`chara/` · 零外部依赖双击即玩）
- **美术、舒缓视听与全局设置中心**：3 位 2D 二次元女性 Q 版机师（其中「星织·棱镜」独享**角色专属光学激光**）+ 9 款赛博机甲敌机/中 Boss/**4 位独立立绘与机制的终极 Boss（主脑核心 / 棱镜织网者 / 深渊熔炉 / 霜穹仲裁者）** + 2D 黑市商人「露娜」；零外部音频文件实现 21 组瞬态与**专属高能光棱激光灼烧命中音效** + **4 首轻柔舒缓配乐**；主界面提供**单屏 2×2「⚙ 游戏设置中心」**，有序整合画面/性能预算/遥测、配乐选曲与 5 档独立音量、瞄准线/震屏/爆炸抖动/提示条、外接 AI API/新人切档/作弊码/一键重置，全部 **12 项偏好跨标题/战役/靶场即时生效并持久化**。
- **双审核 AI 试制工坊 + 鼠标拖放 + 激光 360° 等宽光带 + 破盾「偏折」**：改装区全面接入 **24 枚模块矢量图标** 与**四层解耦实时芯片说明卡**；整枪层引入 **5 件总量 / 每部位 2 件 / 3 组互斥**构筑取舍；主界面/整备页提供**纯只读试制仓库**，自由靶场提供完整 **双审核试制工坊**——本地 15 术语口语编译与 **36 帧无头物理沙盒 4 关审核（实测 DPS 动态定瓦定价 + 85% 结构防压价 + 一键 AI 自动调平）**，含未识别词可保存 **`⏳ 未审核纯文本草稿`（禁买禁试）** 或通过零 SDK 纯 GDScript **`ApiAuditor`（5 厂商预设 + 连接测试）** 走 **「外接 LLM 编译 + 本地沙盒终审」双锁审核**，配套独立自命名框与 15 项可插入术语手册；「星环」支持**穿透途经触发 + 重叠链式合并紫金超新星 + 全场景五角星同步**，星织激光采用 GPU 三角光带 360° 等宽渲染。
- **元气骑士风硬核肉鸽循环、中压血量构筑与严格 6 阶段引导**：统一可玩 **6 阶段新兵引导关**、统一单武器**「星弧」**深度构筑、5 档难度 **7 / 8 / 9 / 10 / 12 波**长线挑战（4 位差异化 Boss 共 29 招弹幕）与**全游戏统一紫/金/史诗波次门槛**；中压血量经济取消无条件白嫖回血，配套 **80% 满甲稳态、紫色「泰坦血怒反应炉」（当前护甲转伤）与黑市「血契超频」（扣血换强力 Buff）**；**真·四段式主动技系统**与**全场景鼠标直点双页 `I` 属性面板**（含主动技实时解析与本局已选 Buff 累计明细）；**2D 赛博全息武器改装台立绘** + 黑市/空投双区区分与 9 项局外成就。

---

## 📊 实测量化指标（一键可复现）

| 维度 | 复现命令 | 实测结果 |
| --- | --- | --- |
| 冷启动 vs 常驻 Live Engine RPC 延迟 | `python CircuitForge/benchmark_suite.py` | `validate` **`1180→2.59 ms (455.7×)`** · `simulate` **`1542→4.24 ms (363.8×)`** · `hot_patch` **`2.11 ms`** |
| OS 级 Windows Job 沙盒 & 攻防拦截 | `python CircuitForge/benchmark_suite.py` | 10 类注入 / 穿越 / 未鉴权 / 并发 / OS 内存与进程配额 **`10 / 10 (100%)` 拦截**（峰值 `101.6 MB / 512 MB`） |
| 8 阶段实时 MCP + 热更新现场演示 | `python CircuitForge/demo_mcp_pipeline.py` | 握手 / 编 DSL / 攻防 / A/B / 优化 / 进化 / AI 试玩 / **Live 热更与回滚**全通过 |
| 双人格 30 场全维度 AI 平衡审计 | `python CircuitForge/balance_auditor.py --write-report` | **`HEALTHY`（0 异常）**：拟人三角色 DPS 极差 **`18.6%`**，黑市均持 **`162.4 G`** |
| 自动化回归门禁 | `smoke` + `verify` + `test_forge` + `test_mcp` + `--check` | **`4470 + 206 + 8 + 13 + 4 = 4701` 全部 `0` 失败** |

---

## 🚀 快速体验与演示

```powershell
# 1. 双击直接游玩《过载回路》（零 Python / 零 API 依赖）
.\chara\Play.cmd

# 2. 启动外挂式 Circuit Forge 弹道开发工作台
.\chara\Forge.cmd

# 3. 1 键现场演示 8 阶段标准 MCP 引擎通信 + 安全攻防 + 进化合成 + AI 试玩 + Live RPC 实时热更与回滚
python .\CircuitForge\demo_mcp_pipeline.py

# 4. 运行双人格 30 场全维度自动化平衡性审计并更新 BALANCE_REPORT.md
python .\CircuitForge\balance_auditor.py --write-report
```

更多技术文档：
- 完整演进开发日志（v0.8 → v5.10）：[DEVLOG.md](DEVLOG.md)
- 系统架构图与 6 层 + OS 级安全沙盒详述：[ARCHITECTURE.md](ARCHITECTURE.md)
- 3 分钟面试实机讲解与追问速答：[INTERVIEW_DEMO.md](INTERVIEW_DEMO.md)
- MCP 接入配置指南（15 Tools）：[CircuitForge/MCP_README.md](CircuitForge/MCP_README.md)
- 多助手协同规范与分工实录：[AGENTS.md](AGENTS.md) ｜ [MULTI_AGENT_WORKFLOW.md](MULTI_AGENT_WORKFLOW.md) ｜ [HANDOFF.md](HANDOFF.md)
- 自动压测与 AI 平衡报告：[CircuitForge/BENCHMARK_REPORT.md](CircuitForge/BENCHMARK_REPORT.md) ｜ [CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md)

---

## 📄 简历项目描述参考（可直接粘贴至 TapTap AI 游戏引擎开发实习简历）

> **《过载回路 / Overload Circuit》× CircuitForge · AI 原生游戏引擎与弹道构筑原型（Godot 4.8 / Python / C++20）**
> - **引擎↔AI 低延迟通信与实时热更新**：基于零第三方依赖 Python 实现标准 MCP（JSON-RPC 2.0 over stdio）15 工具服务端与可插拔跨项目 `EngineAdapter`；设计 `127.0.0.1` Bearer Token 鉴权常驻 Live Engine TCP RPC 守护进程，支持运行态实时 `hot_patch`、违规自动事务回滚与 32 步 `hot_rollback`，将 `validate / simulate` 端到端延迟由 **`1.18s / 1.54s` 压降至 `2.59ms / 4.24ms`（最高提速 455×）**。
> - **OS 级与引擎级纵深安全沙盒**：使用纯 `ctypes` 以 `CREATE_SUSPENDED → AssignProcessToJobObject → ResumeThread` 零竞态接入 Windows Job Object 内核级内存硬上限（512 MB）、进程数限制（4）、关闭即杀整树与并发槽位池，叠加声明式 15 动作白名单 DSL、路径穿越隔离与过载合束能量守恒算法（10 类安全攻防 100% 拦截，合束能量误差 0.000%），并提供与热路径对齐的 C++20 GDExtension 核心原型。
> - **AI 辅助开发工具链与闭环验证**：实现进化式 DSL 芯片合成器（`evolve_module`）、游戏内双审核试制工坊（36 帧无头物理实射定瓦定价 + 一键自动调平 + OpenAI 兼容外接审核双锁终审）、双人格（`human` vs `pro`）30 场全自动平衡审计官（`audit_game_balance`，拟人角色极差 `64.6% → 18.6%`，审计评级 `HEALTHY`）与 4701 项全自动回归门禁。
