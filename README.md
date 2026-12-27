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
- **OS 级 Windows Job Object + 6 层纵深安全沙盒**（[CircuitForge/sandbox.py](CircuitForge/sandbox.py) + [chara/scripts/pattern.gd](chara/scripts/pattern.gd)）：纯 `ctypes` 以 `CREATE_SUSPENDED → AssignProcessToJobObject → ResumeThread` 零竞态挂载内核级内存上限（512 MB）、进程数上限（4）、关闭即杀整树与并发槽位池（`SandboxSlotGuard`），叠加声明式 12 动作白名单、路径穿越拦截、密钥剥离与运行时帧预算熔断，实现 **10 / 10（100%）攻防拦截**。
- **可插拔跨项目 `EngineAdapter` 抽象层**（[CircuitForge/adapter.py](CircuitForge/adapter.py)）：同一套 MCP 协议与沙盒同时驱动真实 Godot 4.8 引擎 (`overload-circuit`) 与异构验证项目 (`tower-defense-demo`)。
- **闭环多代进化合成器 & 双人格平衡审计官**（[CircuitForge/ai_evolver.py](CircuitForge/ai_evolver.py) + [CircuitForge/balance_auditor.py](CircuitForge/balance_auditor.py)）：在无头 Godot 4.8 批量物理仿真中自动变异产出帕累托最优芯片，并以 `human` vs `pro` 双人格 30 场实机战役闭环校准平衡（[CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md) —— `verdict: HEALTHY`，拟人三角色极差 `64.6% → 18.6%`）。
- **零分配光学求交、高密光束合批与 C++20 GDExtension 原型**（[chara/scripts/beam.gd](chara/scripts/beam.gd) + [chara/scripts/instruments.gd](chara/scripts/instruments.gd) + [CircuitForge/native_proto/beam_kernel.hpp](CircuitForge/native_proto/beam_kernel.hpp)）：过载合束能量守恒计入 `分裂×3` 专精后误差 **`0.000%`**；空白直跳 + 共线合点 + 高密光束 `draw_multiline` 合批使最重 24 束障碍索敌压测降至 **`5.44 ms/帧`**，无限制 63 束预测激光实机满帧 **`71.7 FPS`**。

### 2. 完整可玩肉鸽游戏本体（`chara/` · 零外部依赖双击即玩）
- **美术与舒缓视听**：3 位 2D 二次元女性 Q 版机师（其中「星织·棱镜」独享**角色专属光学激光**）+ 6 款赛博机甲敌机/中 Boss/主脑 + 2D 黑市商人「露娜」；零外部音频文件实现 21 组瞬态与**专属高能光棱激光灼烧命中音效** + **4 首轻柔舒缓配乐**，支持独立关闭爆炸抖动。
- **全场景鼠标拖放 + 全 24 模块矢量图标 + ×3 满叠专精 + 近距牵引索敌**：改装区全面接入 **24 枚弹道/枪械模块专属矢量图标**（槽位、6×2 货架、拖动幽灵与预览徽章图文并茂），支持**货架拖装/替换、板上互换保Ⅱ级、拖出拆下、整枪同部位拖排、蓝图直拖**与单点串联双模共存；全 12 枚弹道芯片均可叠满 3 枚触发专属满叠质变；实弹与星织激光升级为**近距感知牵引（220 / 340 / 460px）**；红蓝融合激光默认平行双光、借墙/镜反弹合成超强紫光（+35%）或装「收束」直融；「星环」升级为 2.6s 持久灼烧「星焰燃烧区」；标题/整备页提供一键无损**「✦ 切到新人 / ↩ 恢复原档」**。
- **元气骑士风硬核肉鸽循环 & 严格分步新手引导**：统一可玩新兵引导关（Stage 1 配备**初始机师「零式·霓虹」立绘与双档主动技图解卡**，首次改装配备**4 步整体路线图 + 局部暗幕聚光高亮 + 严格防误点防跳过输入锁**与 3 枚精简核心芯片，正式局不再弹重复 Tips）、全界面一致 `Esc` 退出链路、统一单武器**「星弧」**（实弹/专属激光）深度构筑、5 档难度 **7 / 8 / 9 / 10 / 12 波**长线挑战与**严格阶梯掉落/黑市池**（Wave 1 仅 T1、首家黑市零 T3/试制、Wave 4+ 渐次解锁高阶试制）、每局每难度**严格独立初始芯片开局**、**真·四段式主动技充能与上限平衡系统**（2 段基础技保余量 / 4 段金色超载大招 + 合理武器缩放封顶）、**2D 赛博全息武器改装台立绘** + 黑市安全屋**冷青六角全息空投舱 vs 暖金木箱地摊**双区视觉区分、按 `I` 查实时属性、无尽过载与 9 项局外成就。

---

## 📊 实测量化指标（一键可复现）

| 维度 | 复现命令 | 实测结果 |
| --- | --- | --- |
| 冷启动 vs 常驻 Live Engine RPC 延迟 | `python CircuitForge/benchmark_suite.py` | `validate` **`1180→2.59 ms (455.7×)`** · `simulate` **`1542→4.24 ms (363.8×)`** · `hot_patch` **`2.11 ms`** |
| OS 级 Windows Job 沙盒 & 攻防拦截 | `python CircuitForge/benchmark_suite.py` | 10 类注入 / 穿越 / 未鉴权 / 并发 / OS 内存与进程配额 **`10 / 10 (100%)` 拦截**（峰值 `101.6 MB / 512 MB`） |
| 8 阶段实时 MCP + 热更新现场演示 | `python CircuitForge/demo_mcp_pipeline.py` | 握手 / 编 DSL / 攻防 / A/B / 优化 / 进化 / AI 试玩 / **Live 热更与回滚**全通过 |
| 双人格 30 场全维度 AI 平衡审计 | `python CircuitForge/balance_auditor.py --write-report` | **`HEALTHY`（0 异常）**：拟人三角色 DPS 极差 **`18.6%`**，黑市均持 **`162.4 G`** |
| 自动化回归门禁 | `smoke` + `verify` + `test_forge` + `test_mcp` + `--check` | **`2152 + 206 + 8 + 13 + 4 = 2383` 全部 `0` 失败** |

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
- 完整演进开发日志（v0.8 → v5.5）：[DEVLOG.md](DEVLOG.md)
- 系统架构图与 6 层 + OS 级安全沙盒详述：[ARCHITECTURE.md](ARCHITECTURE.md)
- 3 分钟面试实机讲解与追问速答：[INTERVIEW_DEMO.md](INTERVIEW_DEMO.md)
- MCP 接入配置指南（15 Tools）：[CircuitForge/MCP_README.md](CircuitForge/MCP_README.md)
- 多助手协同规范与分工实录：[AGENTS.md](AGENTS.md) ｜ [MULTI_AGENT_WORKFLOW.md](MULTI_AGENT_WORKFLOW.md) ｜ [HANDOFF.md](HANDOFF.md)
- 自动压测与 AI 平衡报告：[CircuitForge/BENCHMARK_REPORT.md](CircuitForge/BENCHMARK_REPORT.md) ｜ [CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md)

---

## 📄 简历项目描述参考（可直接粘贴至 TapTap AI 游戏引擎开发实习简历）

> **《过载回路 / Overload Circuit》× CircuitForge · AI 原生游戏引擎与弹道构筑原型（Godot 4.8 / Python / C++20）**
> - **引擎↔AI 低延迟通信与实时热更新**：基于零第三方依赖 Python 实现标准 MCP（JSON-RPC 2.0 over stdio）15 工具服务端与可插拔跨项目 `EngineAdapter`；设计 `127.0.0.1` Bearer Token 鉴权常驻 Live Engine TCP RPC 守护进程，支持运行态实时 `hot_patch`、违规自动事务回滚与 32 步 `hot_rollback`，将 `validate / simulate` 端到端延迟由 **`1.18s / 1.54s` 压降至 `2.59ms / 4.24ms`（最高提速 455×）**。
> - **OS 级与引擎级纵深安全沙盒**：使用纯 `ctypes` 以 `CREATE_SUSPENDED → AssignProcessToJobObject → ResumeThread` 零竞态接入 Windows Job Object 内核级内存硬上限（512 MB）、进程数限制（4）、关闭即杀整树与并发槽位池，叠加声明式 12 动作白名单 DSL、路径穿越隔离与过载合束能量守恒算法（10 类安全攻防 100% 拦截，合束能量误差 0.000%），并提供与热路径对齐的 C++20 GDExtension 核心原型。
> - **AI 辅助开发工具链与闭环验证**：实现进化式 DSL 芯片合成器（`evolve_module`）、双人格（`human` vs `pro`）30 场全自动平衡审计官（`audit_game_balance`，拟人角色极差 `64.6% → 18.6%`，审计评级 `HEALTHY`）与 2383 项全自动回归门禁。
