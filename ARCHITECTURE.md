# 《过载回路 / Overload Circuit》& CircuitForge 系统架构文档

> **项目定位**：面向 **AI 原生游戏引擎 / AI 辅助游戏开发工具链** 的端到端工程实践项目。  
> **核心特征**：游戏本体（`chara/`，Godot 4.8 + GDScript）与 AI 开发控制面（`CircuitForge/`，Python 3.12 + MCP + 安全沙盒）**100% 物理与逻辑解耦**——玩家可脱离一切 AI/Python 环境双击即玩，AI 智能体则通过标准 MCP 协议安全驱动真实游戏引擎进行校验、60 Hz 物理试射与闭环调优。

---

## 1. 系统总体架构（引擎与 AI 严格解耦）

```mermaid
flowchart LR
    subgraph AI["外部 AI 客户端 / 多智能体"]
        A1["Antigravity / Desktop GPT / Claude / Cursor"]
    end

    subgraph CF["CircuitForge 控制面（开发工具链 · 不随游戏发布）"]
        MCP["mcp_server.py<br/>Standard MCP (JSON-RPC 2.0 / stdio)"]
        WS["forge.py<br/>Local WebSocket Bridge + Session Token"]
        ADP["adapter.py<br/>Pluggable EngineAdapter Registry"]
        SBX["sandbox.py<br/>路径隔离 · 白名单预检 · 密钥剥离 · 审计日志"]
        TD["TowerDefenseDemoAdapter<br/>第二异构项目验证适配器"]
        RUN["mcp_runner.gd + playtest_runner.gd<br/>无头 60 Hz 试射沙盒 + 全自动 AI 平衡试玩 Bot"]
    end

    subgraph GAME["chara/ 游戏本体（可独立导出发布 · 零外部依赖）"]
        PAT["pattern.gd<br/>DSL 权威白名单校验"]
        CIR["circuit.gd<br/>双层电路编译 · 同款≤3 · 事务快照回滚"]
        SIM["beam.gd + lab.gd + fusion.gd<br/>零分配光路求交 · 过载合束 · 自适应 LOD"]
        BUD["sandbox_budget.gd<br/>3 档性能预算 · 帧耗时监控 · 动态熔断"]
        ADV["advisor.gd<br/>离线波次 AI 战术参谋 + 战后复盘报告"]
        PLAY["game.gd + arena.gd + roster.gd + sfx.gd<br/>5 回合 Roguelite · 2D Q版机师 · 主动技 · 程序化音效"]
    end

    A1 <-->|"stdio JSON-RPC 2.0"| MCP
    MCP --> SBX
    SBX --> ADP
    ADP -->|"Adapter #1: overload-circuit"| RUN
    ADP -->|"Adapter #2: tower-defense-demo"| TD
    WS <-->|"127.0.0.1 + Secret Token"| RUN
    RUN -->|"Godot 4.8 --headless"| PAT
    RUN --> CIR
    RUN --> SIM
    PLAY --> CIR
    PLAY --> SIM
    PLAY --> BUD
    PLAY --> ADV
```

---

## 2. 六层纵深防御沙盒（对标「动态资源隔离与安全管控」）

为防止 AI 生成内容导致任意代码执行、目录穿越、资源爆破或游戏崩溃，系统在通信、编译与运行时构建了 6 层隔离：

```mermaid
flowchart TD
    L1["Layer 1 · 通信鉴权与密钥剥离<br/>WebSocket 随机 32B 会话密钥 / 子进程剥离 ANTHROPIC_*/OPENAI_*/GEMINI_* 环境变量"]
    L2["Layer 2 · 声明式 DSL 禁止脚本执行<br/>仅允许 12 种注册动作、≤6 步、分支乘积 ≤12；Python 静态预检 + Godot pattern.gd 双重校验"]
    L3["Layer 3 · 路径边界与文件隔离<br/>预设写入锁定 CircuitForge/sandbox_presets/，阻断 ../、绝对路径、空字节与非法字符"]
    L4["Layer 4 · 进程超时与输出熔断<br/>无头 Godot 子进程硬超时 12s 强杀 + stdout 512KB 上限 + 结构化审计日志 mcp_audit.jsonl"]
    L5["Layer 5 · 事务式快照与不变量自动回滚<br/>Circuit.apply_transaction() 校验链路无环/功耗/互斥/同款≤3/白名单，违例自动原子还原"]
    L6["Layer 6 · 运行时执行预算与动态熔断<br/>过载合束（限分支不亏伤害）+ 3 档性能预算 + 连续 >10.5ms 自动收紧 LOD 与粒子保 60 FPS"]

    L1 --> L2 --> L3 --> L4 --> L5 --> L6
```

---

## 3. 核心算法与引擎工程亮点

### 3.1 零分配光学推进与「过载合束」（能量守恒限流）
- **痛点**：多重分裂（`扇射 + 并排 + 3×分裂`）结合持续索敌与红蓝融合时，分支呈指数暴涨，导致逐段射线-掩体求交与 2D 抗锯齿 draw call 飙升掉帧。
- **方案**（[beam.gd](file:///F:/godot/chara/scripts/beam.gd)、[instruments.gd](file:///F:/godot/chara/scripts/instruments.gd)、[lab.gd](file:///F:/godot/chara/scripts/lab.gd)、[arena.gd](file:///F:/godot/chara/scripts/arena.gd)）：
  1. **过载合束（Over-Split Condensation）**：施加连续分裂深度 `MAX_SPLIT_DEPTH = 2` 与同屏预算（标准档 `24` 光束 / `84` 弹丸）。超额分支原地不再创建多余实体，而是按 $\text{scale} \times \frac{N_{\text{want}}}{N_{\text{spawned}}}$ 将能量精确浓缩回现有光束/弹丸（总伤害误差 **`0.0%`**，同时视觉上光束更粗、弹丸更大）。
  2. **热路径零堆分配**：单分支每帧缓存索敌目标与视线（LOS）判定；内联无分支 Slab 射线-矩形求交与紧致 AABB 预剔除；红蓝融合先分桶 + AABB 剔除 + 配对预算上限。
  3. **自适应渲染 LOD**：高密激光（`>10` 束）合并光晕通道去抗锯齿；高密弹丸（`>28` 枚）将逐段 `draw_line` 切为单次 `draw_polyline`。
  4. **C++20 原型下沉路径**：[CircuitForge/native_proto/beam_kernel.hpp](file:///F:/godot/CircuitForge/native_proto/beam_kernel.hpp) 提供与 `beam.gd` 算法严格对齐的 C++20 零分配核心，可直接通过 `godot-cpp` 编译为 GDExtension 原生加速模块。

### 3.2 可插拔 EngineAdapter 与多项目复用
- [CircuitForge/adapter.py](file:///F:/godot/CircuitForge/adapter.py) 将 MCP 控制面抽象为统一 `EngineAdapter` 接口（`get_schema` / `validate_spec` / `simulate` / `optimize`）：
  - `overload-circuit`：连接真实 Godot 4.8 无头引擎（`mcp_runner.gd`）。
  - `tower-defense-demo`：独立异构的极简塔防验证适配器，验证同一套 MCP 工具协议无需修改即可跨项目工作。

### 3.3 游戏内离线 AI 应用闭环
- **战前智能出装**：`Circuit.predict_best()` 与波次感知 **ECHO AI 战术参谋**（[advisor.gd](file:///F:/godot/chara/scripts/advisor.gd)）结合敌群/Boss 弱点、血量、库存与试制蓝图，给出带战力提升预估的合法方案，经事务快照一键应用与撤销。
- **战后 AI 复盘**：`Advisor.debrief()` 汇总激光/实弹/主动技输出构成、帧耗时与合束遥测，生成个性化战术建议与评级。

---

## 4. 实测量化数据（均来自可复现基准 `python CircuitForge/benchmark_suite.py`）

详见自动生成的 [CircuitForge/BENCHMARK_REPORT.md](file:///F:/godot/CircuitForge/BENCHMARK_REPORT.md)（测试环境：Godot 4.8-stable, Windows）：

| 评测维度 | 指标场景 | 实测结果 | 达标情况 |
| --- | --- | --- | --- |
| 极限激光模拟耗时 | `扇射+并排+3×分裂+索敌+红蓝融合+4掩体+8靶`（120 帧） | **均值 `2.746 ms/帧`**（P95 `3.248 ms`） | ✅ 远低于 60 FPS（16.67 ms） |
| 极限弹幕模拟耗时 | `扇射+并排+速射+3×分裂+索敌+命散+爆炸+融合`（120 帧） | **均值 `1.056 ms/帧`**（P95 `1.440 ms`） | ✅ 84/84 弹丸零卡顿 |
| 过载合束能量守恒 | `扇射 (3路) + 3×分裂` 理论 `5.184×` | **实测 `5.184×`（误差 `0.0%`）** | ✅ 限流不亏伤害 |
| MCP 实机试射延迟 | `simulate_module`（含冷启动 Godot 无头 + 10 组矩阵） | **`453.6 ms`**（第二适配器 `0.47 ms`） | ✅ 秒级闭环反馈 |
| 沙盒安全攻防拦截 | 7 类越权注入 / 路径穿越 / 分支炸图 / 超长负载 | **`7 / 7（100.0%）`** | 🛡️ 全部拦截并审计 |
| 自动化测试覆盖 | `smoke` + `verify` + `test_forge` + `test_mcp` + `--check` | **`335 + 207 + 8 + 11 + 4` 全部 0 失败** | ✅ 全绿门禁 |
| 双人格全维度 AI 平衡审计与闭环调优 | `balance_auditor.py`（`human` vs `pro` 30 场全 5 波 + 9 模块 + 8 蓝图 + 黑市经济） | **`verdict: HEALTHY`（0 异常）：`human` 极差 `64.6% → 18.6%`，黑市 `251.4G → 162.4G`** | ✅ 闭环平衡验证 |
| 闭环进化式 AI 芯片合成（Tool #11） | `evolve_module`（Godot 无头 `batch_simulate` 多代进化） | **2 代实机筛选出 `+191.9%` 高伤安全芯片，耗时 `~1.0s`** | ✅ 闭环内容生成 |
| 1 键实时 MCP 现场演示 | `python CircuitForge/demo_mcp_pipeline.py` | **7 阶段端到端（含攻防拦截、进化合成与 AI 试玩）`~3.6s` 全通过** | ✅ 面试即点即演 |

---

## 5. 与 TapTap AI 游戏引擎开发实习 JD 逐条对照

| JD 核心职责 | 本项目对应工程落地 |
| --- | --- |
| 1. 引擎与 AI 智能体通信模块开发与优化 | `CircuitForge/mcp_server.py`（标准 MCP JSON-RPC 2.0，12 Tools 含 `diff_modules`、`evolve_module`、`run_balance_playtest` 与 `audit_game_balance` + 3 Resources）+ `forge.py`（本地 WebSocket 鉴权桥）+ `adapter.py`（双项目通用适配） |
| 2. AI 原生游戏引擎沙盒搭建与资源隔离安全管控 | `sandbox.py` + `pattern.gd` 声明式白名单 + 磁盘读取二次白名单校验 + `Circuit.apply_transaction()` 原子回滚 + `sandbox_budget.gd` 性能预算与动态熔断 |
| 3. AI 辅助游戏开发工具链（内容生成与逻辑修改） | Circuit Forge 交互式工作台 + 闭环多代进化式 DSL 合成器（`ai_evolver.py`）+ 游戏内离线工坊（含 `🤖 ECHO 灵感生成`）+ 黑市 ECHO 导购与波次参谋 + 双人格 30 场 AI 平衡审计官（`BALANCE_REPORT.md`） |
| 4. 技术方案设计与原型验证 | 完整 5 回合可玩 Godot 4.8 游戏 + 可复现压测套件 `benchmark_suite.py` + C++20 GDExtension 热路径核心原型 `native_proto/beam_kernel.hpp` |
