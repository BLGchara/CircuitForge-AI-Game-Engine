# 过载回路 · Overload Circuit × CircuitForge

> **AI-Native Game Engine Prototype & Action Bullet-Hell Roguelike (Godot 4.8 + Python 3.12 + Standard MCP)**  
> 严格解耦的「可独立发布游戏本体 (`chara/`)」与「AI 引擎控制面 (`CircuitForge/`)」——实现 **自然语言 → 声明式安全 DSL → 6 层沙盒校验 → 60 Hz 实机物理试射 → 全自动 AI 平衡试玩 → 数据闭环调优** 全链路。

---

## 📸 实机画面（Godot 4.8 GPU 实拍）

| 深空全息标题界面 & 成就体系 | 实战：45° 折射镜激光 × 重装指挥官 × 胸口核心判定 |
| :---: | :---: |
| ![Title Screen](docs/screenshots/01_title_screen.png) | ![Combat Mirror & Commander](docs/screenshots/02_combat_mirror_commander.png) |

| 元气骑士风居中对称黑市安全屋（左下固定技能栏+悬浮卡 · 单一焦点设施 · 沙袋全特效验枪） | 自由靶场 v0.81（1/2/3/5 控靶 · 无限血 · 静止/移动 · 分靶 DPS · 默认/自制双舱仓库） |
| :---: | :---: |
| ![Shop Room & Forge Station](docs/screenshots/03_shop_room_dummy.png) | ![Training Lab v0.81](docs/screenshots/12_lab_v80.png) |

| 两页双层羁绊图鉴（第 2 页：双基础羁绊升华高阶组合羁绊） | 红蓝双光束对称分裂与光学融合（时间因果截断零误杀） |
| :---: | :---: |
| ![Advanced Resonances Page 2](docs/screenshots/13_codex_tier2_advanced.png) | ![Symmetric Dual Beam Split](docs/screenshots/14_dual_beam_symmetric.png) |

| 自由靶场一体化停靠试制工坊 `v0.98`（四阶段编辑 · 阶段组合模组存库 · 局部 AI 定制） | 安全自绘轨迹微 DSL 目录（6 种航点原型 · 模块库轨迹收藏 · 外接 AI 定制） |
| :---: | :---: |
| ![Modular Forge v0.98](docs/screenshots/15_forge_v098_modular.png) | ![Custom Trajectory Micro-DSL v0.98](docs/screenshots/16_forge_v098_motion_dsl.png) |

---

## ✨ 核心工程与玩法亮点

### 1. AI 游戏引擎控制面（`CircuitForge/`）
- **标准 MCP（JSON-RPC 2.0 over stdio）15 工具服务端**（[CircuitForge/mcp_server.py](CircuitForge/mcp_server.py)）：零第三方依赖，直接接入 Antigravity / Desktop GPT / Claude Desktop / Cursor。
- **常驻低延迟 Live Engine RPC 实时热更与原子热回滚**（[CircuitForge/live_engine_host.gd](CircuitForge/live_engine_host.gd) + [CircuitForge/live_rpc.py](CircuitForge/live_rpc.py) + MCP Tools #13–#15）：本地 `127.0.0.1` TCP NDJSON 长连接 + 256-bit Bearer Token 鉴权，消除冷启开销——实测 `validate` 由 **`1180 ms → 2.59 ms`（455.7× 提速）**、`simulate` 由 **`1542 ms → 4.24 ms`（363.8× 提速）**；支持毫秒级 `live_hot_patch`（`2.1 ms`）、违规自动事务回滚与 32 步 `live_hot_rollback`（`1.96 ms`）。
- **OS 级 Windows Job Object + 6 层纵深安全沙盒**（[CircuitForge/sandbox.py](CircuitForge/sandbox.py) + [chara/scripts/pattern.gd](chara/scripts/pattern.gd) + [chara/scripts/nl_forge.gd](chara/scripts/nl_forge.gd)）：纯 `ctypes` 以 `CREATE_SUSPENDED → AssignProcessToJobObject → ResumeThread` 零竞态挂载内核级内存上限（512 MB）、进程数上限（4）、关闭即杀整树与并发槽位池（`SandboxSlotGuard`），叠加声明式 **21 动作白名单（`12` 玩法 + `2` 阶段造型、`64W` 连续定瓦、同层最多 3 效果、双安全微 DSL：`visual.primitives` 矢量外形 + `motion.waypoints` 相对航点自绘轨迹，零 `eval`）**、路径穿越拦截、密钥剥离与运行时帧预算熔断，实现 **10 / 10（100%）攻防拦截**。
- **可插拔跨项目 `EngineAdapter` 抽象层**（[CircuitForge/adapter.py](CircuitForge/adapter.py)）：同一套 MCP 协议与沙盒同时驱动真实 Godot 4.8 引擎 (`overload-circuit`) 与异构验证项目 (`tower-defense-demo`)。
- **闭环多代进化合成器 & 双人格平衡审计官**（[CircuitForge/ai_evolver.py](CircuitForge/ai_evolver.py) + [CircuitForge/balance_auditor.py](CircuitForge/balance_auditor.py)）：在无头 Godot 4.8 批量物理仿真中自动变异产出帕累托最优芯片，并以 `human` vs `pro` 双人格 30 场实机战役闭环校准平衡（[CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md) —— `verdict: HEALTHY`，0 异常，**16/16 弹道模块全 `OK`**，8 枚官方试制蓝图均落入合理瓦效区间）。
- **零分配光学求交、高密光束合批与 C++20 GDExtension 原型**（[chara/scripts/beam.gd](chara/scripts/beam.gd) + [chara/scripts/instruments.gd](chara/scripts/instruments.gd) + [CircuitForge/native_proto/beam_kernel.hpp](CircuitForge/native_proto/beam_kernel.hpp)）：过载合束能量守恒计入 `分裂×3` 专精后误差 **`0.000%`**；空白直跳 + 共线合点 + 高密光束 `draw_multiline` 合批使最重 24 束障碍索敌压测降至 **`1.85–2.22 ms/帧`**（实机 60 FPS 余量 >14.4 ms），无限制 63 束预测激光实机满帧 **`71.7 FPS`**。

### 2. 完整可玩肉鸽游戏本体（`chara/` · 零外部依赖双击即玩）
- **终末地瑞士工业线条 × 暖黄护眼深炭（`#E8D422`）全量 UI、三大风格化建筑战区与铺屏级巨型泰坦首领战**：12 个 UI 模块全面落地无框瑞士列表、缓动缓存地形等高线、暖黄变形交互按钮（零刺眼白悬停，危险红仅悬停显现）、极简 4 键二次点击防误触暂停菜单、全场去噪极简 HUD 与内置 **8 大类三栏机制手册（含 2D 立绘「机师图鉴」与「敌机/7 首领图鉴」）**；战斗场地呈现「**苍青冰川测站 / 赭红锈铁熔炉 / 靛墨星穹圣殿**」三大独立建筑地坪、10 种地形、9 种奇遇、2.5D 无缝拼接建筑掩体及受击火花；搭配 3 位同画风 2D Q 版机师新皮肤（1 号零式·迷迭香 / 2 号星织·爱丽丝独享**角色专属激光** / 3 号绯刃·洛茜，备战页左下角自由切换 **6 套纯机制 A/B 主动技**，离子力场盾与破甲反击全面升级为全场景平滑物理击退）+ 9 款赛博机甲敌机/提速指挥官/**7 位差异化动态 AI 终极首领（含 3 位铺屏级机械泰坦 × 专属战区地形 × 失衡击破条系统）** + 无尽平滑曲线与首领「无尽超限」成长 + 2D 黑市商人「露娜」（含金色稀品「纯电能 +6W」）；零外部依赖内置 **29 组音效 + 9 首情境自适应配乐（主界面 3 曲「星尘余弦 / 微光琴匣 / 极夜频率」与战斗/首领/安全屋局内配乐支持独立静音）**，开放 `.ogg/.wav/.mp3` 与 ComfyUI PNG 零重编译热重载及 **`F8`「声画联动试听台」**（手册见 [chara/AUDIO_AND_ASSET_GUIDE.md](chara/AUDIO_AND_ASSET_GUIDE.md)）。
- **21 原语双微 DSL 阶段模块化试制工坊 `v0.98` + 30 格模块库 + 局部 AI 定制 + 一体化停靠靶场**：支持 **`12` 玩法 + `2` 阶段造型（主弹 → 分裂/环爆/浮游炮子弹切换 + 激光主/子束语义联动）+ `64W` 连续定瓦**；内置双安全微 DSL——**12 种矢量外形原型**（`visual.primitives` + 64×64 SDF 自动描边）与 **6 种自绘航点轨迹原型**（`motion.waypoints` 余弦闭合循环）；自由靶场采用半高靶区 + 底部阶段工作台 + 右侧停靠工坊一体化布局（全界面零彩色 Emoji、流程条 `× → 确认×` 防误删、外形/配色/叠饰/尾迹/轨迹/模板全目录式直选）；四阶段面板（`出膛 / 飞行 / 命中 / 终点`）常驻 **`我的收藏`** 栏并支持 **`存本阶段`** 多步组合打包进 **30 格跨局模块库**，同时在各阶段与外形/轨迹目录均提供不覆盖其他阶段的 **`AI 定制`**（本地秒级解析 + 外接 OpenAI 兼容 API 双审）；黑市 2D 实体试制制作台以「引用模块 + 万能核心（上限 6 枚）+ 信用点」永久合成复用；仓库彻底拆分为 **「默认试制库（4 枚只读不可删）」** 与 **「玩家自制库（独立 20 格）」**。
- **28 枚模块 / 8+4 两页双层羁绊 + 双向折射镜 + 9 种高爽感奇遇与星图科技树**：全库涵盖 **16 弹道（含寒霜/灼烧/汲取/引力 + 2/3 反弹通用增伤 + 星环全倍率继承）+ 12 整枪** 与 **两页 12 组双层羁绊**（第 1 页 8 组基础/元素羁绊含 `寒霜+灼烧`「冰火热震」；第 2 页 4 组高门槛双羁绊升华「极寒焚天 / 绝零雷狱 / 奇点星爆 / 永动超频」）；45° 光学折射镜敌我双方弹道通用，红蓝双光束对称分叉与时间因果截断零误杀；采用**「红血 HP + 薄甲自动回充」双轨生存**与脚下弹匣/左下固定双格技能 HUD（含鼠标悬浮简明说明卡）；实战引入敌我双伤 TNT/液氮桶/电磁诱饵柱、**9 种高爽感奇遇关卡**（含 2.5× 蜂群潮汐清屏回弹、精英狂潮双倍掉率、极速过载、巨像盾阵、超导过载场等）、多批次无缝增援、清场跃迁黑洞与 **局外 3 线 12 节点星图研发科技树（`F7`）**。

---

## 📊 实测量化指标（一键可复现）

| 维度 | 复现命令 | 实测结果 |
| --- | --- | --- |
| 冷启动 vs 常驻 Live Engine RPC 延迟 | `python CircuitForge/benchmark_suite.py` | `validate` **`346.7→0.902 ms (384.4×)`** · `simulate` **`606.2→2.855 ms (212.3×)`** · `hot_patch` **`1.46 ms`** |
| OS 级 Windows Job 沙盒 & 攻防拦截 | `python CircuitForge/benchmark_suite.py` | 10 类注入 / 穿越 / 未鉴权 / 并发 / OS 内存与进程配额 **`10 / 10 (100%)` 拦截**（峰值 `116.3 MB / 512 MB`） |
| 8 阶段实时 MCP + 热更新现场演示 | `python CircuitForge/demo_mcp_pipeline.py` | 握手 / 编 DSL / 攻防 / A/B / 优化 / 进化 / AI 试玩 / **Live 热更与回滚**全通过 |
| 双人格 30 场全维度 AI 平衡审计 | `python CircuitForge/balance_auditor.py --write-report` | **`HEALTHY`（0 异常）**：**16/16 弹道模块全 `OK`**，8 蓝图瓦效健康，双人格曲线均衡 |
| 自动化回归门禁 | `smoke`（5 套件+窗口）+ `verify` + `test_mcp` | **`6248 + 309 + 370 + 19 = 6946` 全部 `0` 失败**（纯标准库零第三方依赖） |

---

## 🚀 快速体验与演示

```powershell
# 1. 双击直接游玩《过载回路 v0.98》（零 Python / 零 API 依赖，内置双微 DSL 阶段化 AI 试制工坊）
.\chara\Play.cmd

# 2. 1 键现场演示 8 阶段标准 MCP 引擎通信 + 安全攻防 + 进化合成 + AI 试玩 + Live RPC 实时热更与回滚
python .\CircuitForge\demo_mcp_pipeline.py

# 3. 运行双人格 30 场全维度自动化平衡性审计并更新 BALANCE_REPORT.md
python .\CircuitForge\balance_auditor.py --write-report
```

更多技术文档：
- 完整演进开发日志（v0.08 → v0.98）：[DEVLOG.md](DEVLOG.md)
- 自定义音效剪辑与 ComfyUI 角色素材替换手册：[chara/AUDIO_AND_ASSET_GUIDE.md](chara/AUDIO_AND_ASSET_GUIDE.md)
- 系统架构图与 6 层 + OS 级安全沙盒详述：[ARCHITECTURE.md](ARCHITECTURE.md)
- 3 分钟面试实机讲解与追问速答：[INTERVIEW_DEMO.md](INTERVIEW_DEMO.md)
- MCP 接入配置指南（15 Tools）：[CircuitForge/MCP_README.md](CircuitForge/MCP_README.md)
- 多助手协同规范与分工实录：[AGENTS.md](AGENTS.md) ｜ [MULTI_AGENT_WORKFLOW.md](MULTI_AGENT_WORKFLOW.md) ｜ [HANDOFF.md](HANDOFF.md)
- 自动压测与 AI 平衡报告：[CircuitForge/BENCHMARK_REPORT.md](CircuitForge/BENCHMARK_REPORT.md) ｜ [CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md)
