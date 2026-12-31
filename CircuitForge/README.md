# CircuitForge · 无头 AI 游戏引擎控制面与自动化工程工具链

> **定位**：《过载回路 / Overload Circuit》（`chara/`）的无头开发控制面，**纯 Python 3.12 标准库零第三方依赖** + Godot 4.8 无头仿真沙盒。  
> **解耦原则**：玩家游玩与游戏内 AI 试制工坊已完整内置在 `chara/` 本体中（双击 [chara/Play.cmd](../chara/Play.cmd) 独立运行）；发布游戏时仅导出 `chara/`，不分发 `CircuitForge/`。

---

## 核心能力模块

| 模块 | 职责 |
| --- | --- |
| [mcp_server.py](mcp_server.py) + [mcp_runner.gd](mcp_runner.gd) | 标准 MCP（JSON-RPC 2.0 over stdio）15 Tools + 3 Resources，接入 Antigravity / Desktop GPT / Claude Desktop / Cursor |
| [live_rpc.py](live_rpc.py) + [live_engine_host.gd](live_engine_host.gd) | 常驻本地 `127.0.0.1` TCP NDJSON 引擎进程 + 256-bit Bearer Token 鉴权，支持毫秒级 `live_hot_patch` 与 32 步原子 `live_hot_rollback` |
| [sandbox.py](sandbox.py) | 6 层 + OS 级 Windows Job Object 安全沙盒（512 MB 内存上限、4 进程上限、关闭即杀整树、并发槽位保护、21 动作双微 DSL 白名单预检、路径穿越拦截、密钥剥离、结构化审计日志） |
| [adapter.py](adapter.py) | 可插拔跨项目 `EngineAdapter` 抽象层（`overload-circuit` 真实 Godot 引擎 + `tower-defense-demo` 异构验证项目） |
| [ai_evolver.py](ai_evolver.py) | 闭环多代进化式 DSL 芯片合成器（MCP Tool #11 `evolve_module`） |
| [balance_auditor.py](balance_auditor.py) + [ai_playtester.py](ai_playtester.py) + [playtest_runner.gd](playtest_runner.gd) | 双人格（`human` vs `pro`）30 场全维度平衡审计官（MCP Tool #12）与 [BALANCE_REPORT.md](BALANCE_REPORT.md) 自动生成器 |
| [benchmark_suite.py](benchmark_suite.py) + [bench_runner.gd](bench_runner.gd) | 120 帧极限压测（含 240 发战场满弹幕）、过载合束能量守恒校验、Live RPC 延迟与 10 项安全攻防评测（[BENCHMARK_REPORT.md](BENCHMARK_REPORT.md)） |
| [prompt_parser.py](prompt_parser.py) + [presets.gd](presets.gd) + [bench.gd](bench.gd) | 离线自然语言规则解析/多轮澄清、15+ 内置验证预设清单与 60 Hz 独立物理试射器 |
| [demo_mcp_pipeline.py](demo_mcp_pipeline.py) | 1 键 8 阶段实时 MCP + 攻防 + 进化 + 试玩 + Live RPC 热更/回滚现场演示 |
| `native_proto/` | 与 `beam.gd` 算法严格对齐的 C++20 零分配光学求交核心（`beam_kernel.hpp`，预留 GDExtension 下沉路径） |

---

## 本机复测命令（Windows PowerShell · 零外部依赖）

在仓库 `CircuitForge/` 目录下执行（不发起任何外部付费模型请求）：

```powershell
$env:FORGE_DIR = (Get-Location).Path.Replace('\','/')
$godot = '..\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe'

# 1. 游戏本体全量回归（支持 --only core|mid|ui|combat|modern 定向快测）
& $godot --headless --path ../chara --script res://tests/smoke.gd

# 2. 窗口实机设置与工坊 GPU 回归
& $godot --path ../chara --script res://tests/smoke.gd -- --v510-window

# 3. 沙盒模块、内置预设与 21 动作/12+2 步无头校验
& $godot --headless --path ../chara --script "$env:FORGE_DIR/verify.gd"

# 4. MCP 协议、15 工具、Live RPC、离线解析与安全攻防集成测试
python test_mcp.py -v

# 5. 可选：1 键 8 阶段演示 / 30 场平衡审计 / 压测套件
python demo_mcp_pipeline.py --check
python balance_auditor.py --write-report
python benchmark_suite.py
```

更多文档：[总览 README.md](../README.md) ｜ [架构文档 ARCHITECTURE.md](../ARCHITECTURE.md) ｜ [MCP 接入指南 MCP_README.md](MCP_README.md) ｜ [完整开发日志 DEVLOG.md](../DEVLOG.md)
