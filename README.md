# 过载回路 · Overload Circuit × CircuitForge (`v1.0`)

[![Godot 4.8](https://img.shields.io/badge/Godot-4.8%20Stable-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Python 3.12](https://img.shields.io/badge/Python-3.12%20Stdlib%20Only-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![MCP](https://img.shields.io/badge/MCP-15%20Tools%20%2B%203%20Resources-10B981)](CircuitForge/MCP_README.md)
[![Balance Audit](https://img.shields.io/badge/Balance%20Audit-HEALTHY%20(30%20Matches)-22C55E)](CircuitForge/BALANCE_REPORT.md)
[![Tests](https://img.shields.io/badge/Automated%20Checks-7109%20Passing-E8D422)](CircuitForge/README.md)

> **AI-Native Game Engine Control Plane & Action Bullet-Hell Roguelite (Godot 4.8 + Python 3.12 + Standard MCP)**
>
> 严格解耦的「可独立发布游戏本体 (`chara/`)」与「无头 AI 引擎控制面 (`CircuitForge/`)」——打通 **自然语言 → 声明式安全微 DSL → 6 层 + OS 级沙盒校验 → 60 Hz 实机物理试射 → 闭环进化合成 → 双人格自动平衡审计 → 毫秒级 Live RPC 热更与回滚** 全链路。

---

## 实机画面（Godot 4.8 GPU 实拍）

| 极简深炭工业标题界面 (`v1.0`) | 实战：45° 折射镜激光 × 重装指挥官 × 胸口核心判定 |
| :---: | :---: |
| ![Title Screen v1.0](docs/screenshots/01_title_screen.png) | ![Combat Mirror & Commander](docs/screenshots/02_combat_mirror_commander.png) |

| 自由靶场一体化停靠试制工坊（四阶段编辑 · 阶段组合存库 · 局部 AI 定制） | 安全自绘轨迹微 DSL 目录（6 种航点原型 · 模块库轨迹收藏 · 外接 AI 定制） |
| :---: | :---: |
| ![Modular Forge](docs/screenshots/15_forge_v098_modular.png) | ![Custom Trajectory Micro-DSL](docs/screenshots/16_forge_v098_motion_dsl.png) |

| 黑市安全屋（实体试制制作台 · 露娜商铺 · 沙袋全特效验枪） | 两页双层羁绊图鉴（基础羁绊 + 高阶双羁绊升华） |
| :---: | :---: |
| ![Shop Room & Forge Station](docs/screenshots/03_shop_room_dummy.png) | ![Advanced Resonances Page 2](docs/screenshots/13_codex_tier2_advanced.png) |

---

## 仓库目录结构（严格解耦设计）

```text
.
├── chara/                         # 游戏本体（Godot 4.8 / GDScript，零外部依赖，双击 Play.cmd 独立运行）
│   ├── Play.cmd                   # Windows 一键启动脚本
│   ├── project.godot              # Godot 4.8 工程配置
│   ├── assets/                    # 2D 机师/敌机/首领/战场道具原画与 12 轨 OGG 音画资源
│   ├── scenes/                    # 主流程场景（main.tscn）与自由训练靶场（lab.tscn）
│   ├── scripts/                   # 游戏核心引擎、电路编译、光路求交、渲染合批与试制工坊
│   └── tests/                     # 自动化回归门禁（smoke.gd + 5 领域 suites）
├── CircuitForge/                  # 无头 AI 引擎控制面（纯 Python 3.12 标准库，不随游戏发布）
│   ├── mcp_server.py              # 标准 MCP Server（JSON-RPC 2.0 over stdio · 15 Tools + 3 Resources）
│   ├── live_rpc.py / live_engine_host.gd   # 常驻低延迟 TCP NDJSON 热更新与 32 步原子回滚
│   ├── sandbox.py                 # 6 层 + Windows Job Object OS 级安全隔离与审计日志
│   ├── adapter.py                 # 可插拔跨项目 EngineAdapter（overload-circuit + tower-defense-demo）
│   ├── ai_evolver.py              # 闭环多代进化式 DSL 芯片合成器（MCP Tool #11）
│   ├── balance_auditor.py / playtest_runner.gd  # 双人格 30 场自动化平衡审计官（MCP Tool #12）
│   ├── benchmark_suite.py / bench_runner.gd     # 120 帧极限压测、能量守恒与 10 项安全攻防套件
│   ├── demo_mcp_pipeline.py       # 1 键 8 阶段实时 MCP + Live RPC 端到端演示
│   └── native_proto/              # 与 beam.gd 对齐的 C++20 零分配光学求交核心（GDExtension 下沉原型）
├── docs/screenshots/              # 实机 GPU 截图
├── ARCHITECTURE.md                # 系统架构、6 层纵深防御沙盒与实测量化报告
└── DEVLOG.md                      # 完整版本演进记录（v0.08 → v1.0）
```

---

## 核心工程与玩法亮点

### 1. AI 游戏引擎控制面（`CircuitForge/`）
- **标准 MCP 15 工具服务端**（[CircuitForge/mcp_server.py](CircuitForge/mcp_server.py)）：纯 Python 3.12 标准库零第三方依赖，实现 JSON-RPC 2.0 over stdio，可直接接入任意标准 MCP 客户端。
- **常驻低延迟 Live Engine RPC**（[CircuitForge/live_rpc.py](CircuitForge/live_rpc.py) + [CircuitForge/live_engine_host.gd](CircuitForge/live_engine_host.gd)）：本地 `127.0.0.1` TCP NDJSON 长连接 + 256-bit Bearer Token 鉴权，消除冷启开销——实测 `validate` 由 **`346.7 → 0.902 ms`（384× 提速）**、`simulate` 由 **`606.2 → 2.855 ms`（212× 提速）**，支持毫秒级 `live_hot_patch`、违规自动事务回滚与 32 步 `live_hot_rollback`。
- **OS 级 Windows Job Object + 6 层纵深安全沙盒**（[CircuitForge/sandbox.py](CircuitForge/sandbox.py) + [chara/scripts/pattern.gd](chara/scripts/pattern.gd)）：通过 `ctypes` 以 `CREATE_SUSPENDED → AssignProcessToJobObject → ResumeThread` 零竞态挂载内核级内存上限（512 MB）、进程数上限（4）、关闭即杀整树与并发槽位池（`SandboxSlotGuard`）；叠加 **21 动作声明式白名单（`12` 玩法 + `2` 阶段造型、`64W` 连续定瓦、同层最多 3 效果、双安全微 DSL：`visual.primitives` 矢量外形 + `motion.waypoints` 相对航点自绘轨迹，零 `eval`）**、路径穿越拦截与密钥剥离，实现 **10 / 10（100%）攻防拦截**。
- **跨项目 `EngineAdapter` 与闭环自动化调优**（[CircuitForge/adapter.py](CircuitForge/adapter.py) + [CircuitForge/ai_evolver.py](CircuitForge/ai_evolver.py) + [CircuitForge/balance_auditor.py](CircuitForge/balance_auditor.py)）：同一套 MCP 协议驱动真实 Godot 4.8 引擎 (`overload-circuit`) 与异构验证项目 (`tower-defense-demo`)；支持无头批量仿真多代进化合成与 `human` vs `pro` 双人格 30 场全维度平衡审计（[CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md) —— `verdict: HEALTHY`，0 异常，三机师拟人胜率齐平 `60%` / 高玩 `100%`，16/16 模块全 `OK`）。
- **引擎级高弹幕性能优化与 C++20 原型**（[chara/scripts/beam.gd](chara/scripts/beam.gd) + [chara/scripts/circuit.gd](chara/scripts/circuit.gd) + [chara/scripts/arena_render.gd](chara/scripts/arena_render.gd) + [CircuitForge/native_proto/beam_kernel.hpp](CircuitForge/native_proto/beam_kernel.hpp)）：过载合束能量守恒误差 **`0.000%`**；80px 均匀空间网格 `SpatialGrid`、融合配对哈希 + 空间分桶、DPI 自适应 `SubViewport` 静态底图缓存与两趟 GPU 贴图合批，支撑三档 **`96 / 160 / 240` 发**同屏弹幕稳跑 60 FPS。

### 2. 完整可玩动作弹幕肉鸽本体（`chara/` · 零外部依赖双击即玩）
- **四阶段模块化双微 DSL AI 试制工坊**：自由靶场按 `N` 无缝展开半高靶区 + 底部四阶段工作台（`出膛 / 飞行 / 命中 / 终点`）+ 右侧停靠工坊一体化界面；支持 **`12` 玩法 + `2` 阶段造型（主弹 → 分裂/环爆/浮游炮切换 + 激光主/子束语义联动）+ `64W` 连续定瓦**；内置 **12 种安全矢量外形原型**（64×64 SDF 自动描边）与 **6 种自绘航点轨迹原型**（余弦闭合循环），支持全目录直选、流程条 `× → 确认×` 防误删、**30 格跨局单步/阶段组合模块库（`存本阶段`）** 及不覆盖其他阶段的 **全链路局部 `AI 定制`**（本地秒级解析 + 外接 OpenAI 兼容 API 双审）。
- **终末地工业深炭暖黄 UI × 三大建筑战区 × 铺屏级巨型泰坦首领战**：覆盖全部 12 个 UI 脚本、三大独立风格化战区地坪（苍青冰川测站 / 赭红锈铁熔炉 / 靛墨星穹圣殿）、10 种地形、9 种高爽感奇遇与 2.5D 无缝拼接掩体；3 位同画风 2D Q 版机师自由切换 **6 套纯机制 A/B 主动技**（1 号零式·迷迭香 / 2 号星织·爱丽丝独享专属光学激光 / 3 号绯刃·洛茜高机动爆发 +24% 伤害，全场景同步平滑物理击退）；7 位差异化动态 AI 首领含 **3 位铺屏级机械泰坦 × 失衡击破条系统** 与耐玩型无尽超限成长。
- **28 枚模块 × 12 组两页双层羁绊 × 情境自适应配乐**：16 弹道 + 12 整枪、8 基础 + 4 高阶升华双层羁绊、45° 双向折射镜、黑市实体试制制作台（引用模块 + 万能核心上限 6 枚）与金色稀品「纯电能 +6W」；内置 29 组音效 + 9 首 `-16 LUFS` 情境自适应配乐（主界面 3 曲与战斗/首领/安全屋局内配乐支持完全独立静音），并内置 8 大类带 2D 立绘三栏机制图鉴。

---

## 实测量化指标（一键可复现）

| 维度 | 复现命令 | 实测结果 |
| --- | --- | --- |
| 冷启动 vs 常驻 Live Engine RPC 延迟 | `python CircuitForge/benchmark_suite.py` | `validate` **`346.7 → 0.902 ms (384.4×)`** · `simulate` **`606.2 → 2.855 ms (212.3×)`** · `hot_patch` **`1.46 ms`** |
| 极限 240 发弹幕 & 24 束障碍激光 | `python CircuitForge/benchmark_suite.py` | 240 弹战场 P95 **`9.29–13.44 ms`** · 24 束激光 **`2.75 ms/帧`** · 合束能量守恒误差 **`0.000%`** |
| OS 级 Windows Job 沙盒 & 攻防拦截 | `python CircuitForge/benchmark_suite.py` | 10 类注入 / 穿越 / 未鉴权 / 并发 / OS 内存与进程配额 **`10 / 10 (100%)` 拦截**（峰值 `116.3 MB / 512 MB`） |
| 双人格 30 场全维度 AI 平衡审计 | `python CircuitForge/balance_auditor.py --write-report` | **`HEALTHY`（0 异常）**：三机师拟人 `60%` / 高玩 `100%` 齐平，**16/16 模块全 `OK`**，黑市均持 **`190.0 G`** |
| 全量自动化回归门禁 | `smoke`（5 套件 + 窗口）+ `verify` + `test_mcp` | **`6332 + 388 + 370 + 19 = 7109` 全部 `0` 失败**（纯标准库零第三方依赖） |

---

## 快速体验与验证

```powershell
# 1. 启动《过载回路 v1.0》游戏本体（零 Python / 零 API 依赖）
.\chara\Play.cmd

# 2. 1 键运行 8 阶段标准 MCP 引擎通信 + 安全攻防 + 进化合成 + AI 试玩 + Live RPC 热更/回滚演示
python .\CircuitForge\demo_mcp_pipeline.py

# 3. 运行双人格 30 场全维度自动化平衡审计并刷新 BALANCE_REPORT.md
python .\CircuitForge\balance_auditor.py --write-report
```

> **提示**：进入「游戏设置 → 04 档位与系统 → 兑换码」已默认预填 `chara`（直接回车即可一键解锁全部 28 模块、8 蓝图、智能预测与成就）；如需体验隐藏的「声画联动试听台」，可在兑换码中输入 `音效`（仅本次运行生效）。

---

## 项目文档索引

| 文档 | 说明 |
| --- | --- |
| [ARCHITECTURE.md](ARCHITECTURE.md) | 系统总体架构图（Mermaid）、6 层 + OS 级安全沙盒与核心算法/量化指标 |
| [DEVLOG.md](DEVLOG.md) | 完整版本演进日志（`v0.08 → v1.0`） |
| [chara/README.md](chara/README.md) | 游戏本体操作说明、激光与电路规则细则 |
| [chara/AUDIO_AND_ASSET_GUIDE.md](chara/AUDIO_AND_ASSET_GUIDE.md) | 自定义音效与 2D 角色/道具素材零重编译热重载指南 |
| [CircuitForge/README.md](CircuitForge/README.md) | 无头 AI 引擎控制面模块说明与全量复测命令 |
| [CircuitForge/MCP_README.md](CircuitForge/MCP_README.md) | 标准 MCP Server（15 Tools + 3 Resources）接入与配置指南 |
| [CircuitForge/BENCHMARK_REPORT.md](CircuitForge/BENCHMARK_REPORT.md) | 可复现 120 帧性能压测、Live RPC 延迟与安全攻防基准报告 |
| [CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md) | 双人格 30 场自动化平衡性审计报告 |
| [AGENTS.md](AGENTS.md) ｜ [HANDOFF.md](HANDOFF.md) | 仓库协同开发规范、工程红线与当前版本状态基线 |
