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
- **标准 MCP（JSON-RPC 2.0 over stdio）12 工具服务端**（[CircuitForge/mcp_server.py](CircuitForge/mcp_server.py)）：零第三方依赖，直接接入 Antigravity / Desktop GPT / Claude Desktop / Cursor。
- **可插拔跨项目 `EngineAdapter` 抽象层**（[CircuitForge/adapter.py](CircuitForge/adapter.py)）：同一套 MCP 协议与沙盒同时驱动真实 Godot 4.8 引擎 (`overload-circuit`) 与异构验证项目 (`tower-defense-demo`)。
- **闭环多代进化式 DSL 芯片合成器**（[CircuitForge/ai_evolver.py](CircuitForge/ai_evolver.py) + MCP Tool #11 `evolve_module`）：在真实无头 Godot 4.8 单次批量物理仿真（`batch_simulate`）中按「伤害 × 瓦特效率 × 性能预算」帕累托适应度自动变异、淘汰并产出安全高伤芯片。
- **双人格全维度 AI 平衡审计官**（[CircuitForge/balance_auditor.py](CircuitForge/balance_auditor.py) + MCP Tool #12 `audit_game_balance`）：以 `human`（拟人反应延迟与抖动）vs `pro`（极限微操 + ECHO 最优配装）跑完 **30 场全 5 波实机战役**并联动审计 9 枚弹道芯片、8 枚试制蓝图与第 3 波黑市经济，输出 [CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md) —— 闭环调优后达到 **`verdict: HEALTHY`（0 异常）**，拟人三角色 DPS 极差由 `64.6%` 收窄至 **`18.6%`**，黑市均持由 `251.4 G` 校准至 **`162.4 G`**。
- **6 层纵深安全沙盒**（[CircuitForge/sandbox.py](CircuitForge/sandbox.py) + [chara/scripts/pattern.gd](chara/scripts/pattern.gd)）：声明式 12 动作白名单（杜绝任意代码执行）、目录穿越隔离、环境变量密钥剥离、12s 进程熔断、事务快照原子回滚（`Circuit.apply_transaction()`）与 3 档运行时帧预算熔断（`SandboxBudget`）。
- **零分配光学求交与 C++20 GDExtension 原型**（[chara/scripts/beam.gd](chara/scripts/beam.gd) + [CircuitForge/native_proto/beam_kernel.hpp](CircuitForge/native_proto/beam_kernel.hpp)）：过载合束能量守恒误差 **`0.0%`**，极限 3× 分裂激光 + 融合 + 4 掩体 + 8 靶 120 帧均值仅 **`~2.7 ms/帧`**。

### 2. 完整可玩肉鸽游戏本体（`chara/` · 零外部依赖双击即玩）
- **美术与舒缓视听**：3 位 2D 二次元女性 Q 版机师（其中「星织·棱镜」独享**角色专属光学激光**）+ 6 款赛博机甲敌机/中 Boss/主脑 + 2D 黑市商人「露娜」；零外部音频文件实现 21 组元气骑士/杀戮尖塔风瞬态与**专属高能光棱激光灼烧命中音效** + **4 首主界面可选轻柔舒缓配乐**（星海微光 / 霓虹细雨 / 棱镜圆舞 / 港湾小憩，战斗同样保持轻缓），支持独立关闭爆炸抖动与防叠加柔化。
- **改装重心体验 & 24 枚三阶模块与多目标 AI**：回合整备页内嵌 **`716×256` 即时试射调试舱**（改完芯片按住左键当场开火看实时 DPS）；单点芯片自动串联上板 + **整枪改装（Q）**全 12 件配件同屏一键装卸；内置 **「✦ 回路羁绊配方图鉴」（按 `H` 随时查阅全部 7 组配方与「⚡差1枚」实时指引）**；12 枚弹道芯片 + 12 枚整枪配件（自由靶场默认提供全模块满配 **×3** 弹道 / **×2** 枪械库存），满 14 模块开放 **4 目标防冗余去重 AI 智能预测（极限爆发 / 绕柱追猎 / 群怪清场 / 轻快续航）**（主界面支持输入 **`chara`** 作弊码一键全解锁）；星织专属激光支持**智能绕柱避障、近距防绕圈与穿透链锁**；**改装武器同步强化 3 位角色主动技数值（`×1.00–×2.60`）并继承暴击/穿甲/链雷/爆炸/反弹词条**；集成黑市 **`🤖 ECHO 推荐`**、工坊 **`🤖 ECHO 灵感生成`**、小队协同敌方 AI 与战后复盘。
- **元气骑士风硬核肉鸽循环**：温柔护航 4 阶段新兵引导关、按 **`I`** 或点左上角角色卡随时查看**机师与武装实时属性面板（含武器赋能技能倍率与继承词条）**、难度 1–5 波次动态扩容（**`5 / 6 / 7 / 8 / 10` 波**）、枪械配件开局仅持角色默认件其余靠掉落/战利品/黑市搜集、**全装备/模块凑满收集上限（叠加件 3 枚 / 索敌·命散与枪械件 1 枚 / 常驻重复蓝图）再次获取自动折现金币**、胸口 `7.5px` 核心源精准判定 + 高对比绯红敌弹、45° 光学折射镜柱、双枪速切与后台换弹、可破坏过载晶簇/电容柱、打怪浮动金币；每波清场进入**可自由走动的独立整备安全屋**（每 3 波升级为带 2D 商人露娜与 5 件商品的黑市安全屋，全设施严格靠近交互）；超强「紫晶/融合」试制芯片采用**实战 1 回合单次过载熔毁限定**；无尽过载模式与 9 项成就局外加成。

---

## 📊 实测量化指标（一键可复现）

| 维度 | 复现命令 | 实测结果 |
| --- | --- | --- |
| 极限激光 / 弹幕 120 帧模拟 | `python CircuitForge/benchmark_suite.py` | 激光均值 **`2.7 ms/帧`** · 实弹 **`1.0 ms/帧`** · 合束误差 **`0.0%`** |
| 沙盒安全攻防拦截 | `python CircuitForge/benchmark_suite.py` | 7 类注入 / 路径穿越 / 分支炸图 **`7 / 7 (100%)` 拦截** |
| 7 阶段实时 MCP 全链路演示 | `python CircuitForge/demo_mcp_pipeline.py` | 握手 / 编 DSL / 攻防 / A/B 对比 / 优化 / 进化合成 / AI 试玩 **`~3.6s` 全通过** |
| 双人格 30 场全维度 AI 平衡审计 | `python CircuitForge/balance_auditor.py --write-report` | **`HEALTHY`（0 异常）**：拟人三角色 DPS 极差 **`18.6%`**，黑市均持 **`162.4 G`** |
| 自动化回归门禁 | `smoke` + `verify` + `test_forge` + `test_mcp` + `--check` | **`510 + 206 + 8 + 11 + 4` 全部 `0` 失败** |

---

## 🚀 快速体验与演示

```powershell
# 1. 双击直接游玩《过载回路》（零 Python / 零 API 依赖）
.\chara\Play.cmd

# 2. 启动外挂式 Circuit Forge 弹道开发工作台
.\chara\Forge.cmd

# 3. 1 键现场演示 7 阶段标准 MCP 引擎通信 + 安全攻防 + 闭环进化合成 + AI 自动试玩（约 3.6 秒）
python .\CircuitForge\demo_mcp_pipeline.py

# 4. 运行双人格 30 场全维度自动化平衡性审计并更新 BALANCE_REPORT.md
python .\CircuitForge\balance_auditor.py --write-report
```

更多技术文档：
- 完整演进开发日志（v0.8 → v4.6）：[DEVLOG.md](DEVLOG.md)
- 系统架构图与 6 层安全沙盒详述：[ARCHITECTURE.md](ARCHITECTURE.md)
- 3 分钟面试实机讲解与追问速答：[INTERVIEW_DEMO.md](INTERVIEW_DEMO.md)
- MCP 接入配置指南：[CircuitForge/MCP_README.md](CircuitForge/MCP_README.md)
- 多助手协同规范与分工实录：[AGENTS.md](AGENTS.md) ｜ [MULTI_AGENT_WORKFLOW.md](MULTI_AGENT_WORKFLOW.md) ｜ [HANDOFF.md](HANDOFF.md)
- 自动压测与 AI 平衡报告：[CircuitForge/BENCHMARK_REPORT.md](CircuitForge/BENCHMARK_REPORT.md) ｜ [CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md)

---

## 📄 简历项目描述参考（可直接粘贴至 TapTap AI 游戏引擎开发实习简历）

> **《过载回路 / Overload Circuit》× CircuitForge · AI 原生游戏引擎与弹道构筑原型（Godot 4.8 / Python / C++20）**
> - **引擎↔AI 标准通信与跨项目解耦**：基于零第三方依赖 Python 实现标准 MCP（JSON-RPC 2.0 over stdio）12 工具服务端及可插拔 `EngineAdapter` 抽象层，通过无头 Godot 4.8 子进程驱动实机校验、60 Hz A/B 物理试射、受约束配装优化、多代进化芯片合成（`evolve_module`）与双人格平衡审计（`audit_game_balance`），并接入第二异构塔防适配器验证跨项目复用性。
> - **AI 沙盒安全隔离与性能熔断**：设计声明式 12 动作白名单 DSL（杜绝任意代码执行）、目录穿越隔离、密钥剥离、事务快照原子回滚与「过载合束」能量守恒限流算法（7 类安全攻防 100% 拦截；极限 3× 分裂激光 120 帧均值 2.7 ms/帧、合束能量误差 0.0%），并提供与热路径对齐的 C++20 GDExtension 核心原型。
> - **AI 辅助开发工具链与闭环平衡验证**：实现构筑感知自然语言试制工坊、黑市 AI 导购、敌方小队协同 AI 及双人格（`human` vs `pro`）30 场全自动平衡审计官，依据实测遥测闭环修复难度断崖与经济过剩（拟人角色极差 `64.6% → 18.6%`，黑市均持 `251.4G → 162.4G`，审计评级 `IMBALANCED → HEALTHY`）。
