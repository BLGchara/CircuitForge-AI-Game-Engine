# 《过载回路 / Overload Circuit》& CircuitForge 系统架构文档

> **项目定位**：面向 **AI 原生游戏引擎与 AI 辅助游戏开发工具链** 的端到端工程实践项目。
> **核心特征**：游戏本体（`chara/`，Godot 4.8 + GDScript）与 AI 开发控制面（`CircuitForge/`，Python 3.12 + MCP + 安全沙盒）**100% 物理与逻辑解耦**——玩家可脱离一切 AI/Python 环境双击即玩，AI 智能体则通过标准 MCP 协议安全驱动真实游戏引擎进行校验、60 Hz 物理试射与闭环调优。

---

## 1. 系统总体架构（引擎与 AI 严格解耦）

```mermaid
flowchart LR
    subgraph AI["外部 AI 客户端 / 智能体"]
        A1["Standard MCP Client (stdio)"]
    end

    subgraph CF["CircuitForge 无头控制面（纯标准库工具链 · 不随游戏发布）"]
        MCP["mcp_server.py<br/>Standard MCP (JSON-RPC 2.0 / stdio · 15 Tools)"]
        RPC["live_rpc.py + live_engine_host.gd<br/>常驻低延迟 TCP NDJSON + 256-bit Bearer Token"]
        ADP["adapter.py<br/>Pluggable EngineAdapter Registry"]
        SBX["sandbox.py<br/>OS Job Object · 路径隔离 · 白名单预检 · 审计日志"]
        TD["TowerDefenseDemoAdapter<br/>第二异构项目验证适配器"]
        RUN["mcp_runner.gd + playtest_runner.gd<br/>无头 60 Hz 试射沙盒 + 双人格 AI 平衡试玩 Bot"]
    end

    subgraph GAME["chara/ 游戏本体（可独立导出发布 · 零外部依赖）"]
        PAT["pattern.gd<br/>21 动作双微 DSL 权威白名单校验"]
        CIR["circuit.gd<br/>双层电路编译 · 80px SpatialGrid · 事务快照回滚"]
        SIM["beam.gd + lab.gd + fusion.gd<br/>零分配光路求交 · 过载合束 · 两趟合批渲染"]
        BUD["sandbox_budget.gd<br/>96/160/240 三档性能预算 · 动态熔断"]
        ADV["advisor.gd + nl_forge.gd + forge_modal.gd<br/>波次战术参谋 · 四阶段双微 DSL 试制工坊"]
        PLAY["game.gd + arena*.gd + boss_director.gd + sfx.gd<br/>Roguelite 战役 · 铺屏泰坦 · 9 轨情境自适应配乐"]
    end

    A1 <-->|"stdio JSON-RPC 2.0"| MCP
    MCP --> SBX
    SBX --> ADP
    ADP -->|"Adapter #1: overload-circuit"| RUN
    ADP -->|"Adapter #2: tower-defense-demo"| TD
    MCP -->|"Live Hot-Patch / Rollback"| RPC
    RPC -->|"127.0.0.1 + Bearer Token"| PAT
    RUN -->|"Godot 4.8 --headless"| PAT
    RUN --> CIR
    RUN --> SIM
    PLAY --> CIR
    PLAY --> SIM
    PLAY --> BUD
    PLAY --> ADV
```

---

## 2. 六层纵深防御沙盒（动态资源隔离与安全管控）

为防止 AI 生成内容导致任意代码执行、目录穿越、资源爆破或游戏崩溃，系统在通信、编译与运行时构建了 6 层隔离：

```mermaid
flowchart TD
    L1["Layer 1 · 通信鉴权与密钥剥离<br/>Live RPC 256-bit Bearer Token / 子进程剥离 ANTHROPIC_*/OPENAI_*/GEMINI_* 环境变量"]
    L2["Layer 2 · 声明式双微 DSL 禁止脚本执行<br/>仅允许 21 种注册动作（12 玩法 + 2 阶段造型、64W、分支乘积 ≤12、矢量图元与相对航点双微 DSL）；Python 预检 + Godot pattern.gd 双重校验"]
    L3["Layer 3 · 路径边界与文件隔离<br/>预设写入锁定 CircuitForge/sandbox_presets/，阻断 ../、绝对路径、空字节与非法字符"]
    L4["Layer 4 · OS 级进程配额与超时熔断<br/>Windows Job Object（512 MB 内存 / 4 进程 / 关闭即杀整树）+ 12s 硬超时 + 512 KB stdout 上限 + mcp_audit.jsonl 审计日志"]
    L5["Layer 5 · 事务式快照与不变量自动回滚<br/>Circuit.apply_transaction() 校验链路无环/功耗/互斥/同款≤3/白名单，违例自动原子还原"]
    L6["Layer 6 · 运行时执行预算与动态熔断<br/>过载合束（限分支不亏伤害）+ 96/160/240 三档性能预算 + 连续 >10.5ms 自动收紧 LOD 与粒子保 60 FPS"]

    L1 --> L2 --> L3 --> L4 --> L5 --> L6
```

---

## 3. 核心算法与引擎工程亮点

### 3.1 零分配光学推进与「过载合束」（能量守恒限流）
- **痛点**：多重分裂（`扇射 + 并排 + 3×分裂`）结合持续索敌与红蓝融合时，分支呈指数暴涨，导致逐段射线-掩体求交与 2D 抗锯齿 draw call 飙升掉帧。
- **方案**（[beam.gd](chara/scripts/beam.gd)、[instruments.gd](chara/scripts/instruments.gd)、[lab.gd](chara/scripts/lab.gd)、[arena.gd](chara/scripts/arena.gd)）：
  1. **过载合束（Over-Split Condensation）**：施加连续分裂深度 `MAX_SPLIT_DEPTH = 2` 与同屏预算（三档 `96 / 160 / 240` 弹丸、标准档 `24` 光束 / `160` 弹丸；主动开火满上限采用主发优先挤出次生残弹 + 零出膛退弹防空耗）。超额分支原地不再创建多余实体，而是按 $\text{scale} \times \frac{N_{\text{want}}}{N_{\text{spawned}}}$ 将能量精确浓缩回现有光束/弹丸（含三叠专精误差 **`0.000%`**）。
  2. **热路径零堆分配与空间加速**：激光分支帧间缓存索敌与 LOS；实弹启用 80px 均匀空间网格 `Circuit.SpatialGrid`、3 帧索敌目标缓存、`distance_squared_to` 去开方、高密尾迹节流与 `Fusion.resolve()` 配对哈希 + 420px 空间分桶（消除 320 对截断）。
  3. **静态底图缓存与两趟 GPU 合批**：战区静态地坪/等高线/地形地标每波烘焙至 DPI 自适应 `SubViewport` 单次贴图；高密激光（`>10` 束）合并光晕；高密弹丸启用两趟合批（先 `draw_multiline_colors` 一次绘全量尾迹，再连续绘制预烘焙 `_bullet_tex`/`_star_tex` 彩晕 + 亮白核）。
  4. **C++20 原型下沉路径**：[CircuitForge/native_proto/beam_kernel.hpp](CircuitForge/native_proto/beam_kernel.hpp) 提供与 `beam.gd` 算法严格对齐的 C++20 零分配核心，可直接通过 `godot-cpp` 编译为 GDExtension 原生加速模块。

### 3.2 双安全微 DSL 与四阶段模块化造芯
- **矢量外形微 DSL（`visual.shape = "custom"`）**：将任意弹体造型约束为 `1–8` 枚纯几何图元（`circle / rect / capsule / poly`，支持 `mirror_y`，严格锁定 `[-12, 12]` 盒与 4 色槽），由 CPU 64×64 抗锯齿 SDF 光栅化 + 自动外轮廓描边烘焙并做 64 项 FIFO 缓存，零 `eval`、离线/外接 AI 通用。
- **自绘航点轨迹微 DSL（`motion.style = "custom"`）**：将自定义轨迹约束为 `2–8` 对 `[-1.5, 1.5]` 相对航点，采用锚定原点的余弦缓动闭合插值保证首帧零跳变、跨周期 C1 连续，由 `pattern.gd` 与 `CircuitForge/sandbox.py` 1:1 双端白名单校验。

### 3.3 可插拔 EngineAdapter 与游戏内离线 AI 闭环
- [CircuitForge/adapter.py](CircuitForge/adapter.py) 将 MCP 控制面抽象为统一 `EngineAdapter` 接口（`get_schema` / `validate_spec` / `simulate` / `optimize`），同时驱动 `overload-circuit`（Godot 4.8）与异构验证项目 `tower-defense-demo`。
- 游戏内离线 **ECHO AI 战术参谋**（[advisor.gd](chara/scripts/advisor.gd)）与现代化 `Circuit.predict_best()` 结合波次弱点、库存与 12 组双层羁绊生成合法构筑，经事务快照一键应用与撤销；战后输出含伤害构成、帧耗时与合束遥测的复盘报告。

---

## 4. 实测量化数据（一键可复现）

详见自动生成的 [CircuitForge/BENCHMARK_REPORT.md](CircuitForge/BENCHMARK_REPORT.md) 与 [CircuitForge/BALANCE_REPORT.md](CircuitForge/BALANCE_REPORT.md)（测试环境：Godot 4.8-stable, Windows）：

| 评测维度 | 指标场景 | 实测结果 | 达标情况 |
| --- | --- | --- | --- |
| 极限激光模拟耗时 | `扇射+并排+3×分裂+索敌+红蓝融合+4掩体+8靶`（120 帧） | **均值 `2.746 ms/帧`**（P95 `3.248 ms`） | ✅ 远低于 60 FPS（16.67 ms） |
| 极限弹幕模拟耗时（靶场 160 发） | `扇射+并排+速射+3×分裂+索敌+命散+爆炸+融合`（120 帧） | **均值 `5.288 ms/帧`**（P95 `12.351 ms`） | ✅ 160/160 弹丸余 `11.38 ms` |
| 极限实战弹幕耗时（战场 240 发） | `240 发混合弹 + 20 敌 + 索敌 + 红蓝融合 + 80px 空间网格`（120 帧） | **均值 `9.121 ms/帧`**（P95 `13.436 ms`，优化前 P95 `17.532 ms`） | ✅ 240/240 弹丸稳 60 FPS |
| 过载合束能量守恒 | `扇射 (3路) + 3×分裂` 含裂变超频预期 `5.9616×` | **实测 `5.9616×`（误差 `0.000%`）** | ✅ 限流不亏伤害 |
| 常驻 Live RPC 提速 | `validate` / `simulate` 冷启动 vs 常驻 TCP | **`0.902 ms (384×)` / `2.855 ms (212×)`**（最高 `683×`） | ✅ 毫秒级热更/回滚 |
| 沙盒安全攻防拦截 | 10 类越权注入 / 路径穿越 / 分支炸图 / Job Object OS 配额 | **`10 / 10（100.0%）`** | ✅ 全部拦截并审计 |
| 自动化回归门禁 | `smoke`（5 套件）+ `window` + `verify` + `test_mcp` | **`6332 + 388 + 370 + 19 = 7109` 全部 0 失败** | ✅ 全绿门禁 |
| 双人格全维度 AI 平衡审计 | `balance_auditor.py`（30 场全 5 波 + 16 模块 + 8 蓝图 + 黑市经济） | **`verdict: HEALTHY`（0 异常）：三机师拟人 `60%` / 高玩 `100%` 齐平，黑市 `190.0 G`** | ✅ 闭环平衡验证 |
| 闭环进化式 AI 芯片合成（Tool #11） | `evolve_module`（Godot 无头 `batch_simulate` 多代进化） | **2 代实机筛选出高伤安全芯片，耗时 `~1.0s`** | ✅ 闭环内容生成 |
| 1 键实时 MCP 端到端演示 | `python CircuitForge/demo_mcp_pipeline.py` | **8 阶段端到端（含攻防拦截、进化合成、AI 试玩与 Live 热更/回滚）全通过** | ✅ 零外部依赖复现 |

---

## 5. 核心工程子系统映射与扩展路径

| 工程子系统 | 当前实现模块 | 扩展方向 |
| --- | --- | --- |
| **引擎 ↔ AI 通信协议层** | `CircuitForge/mcp_server.py`（标准 MCP 15 Tools + 3 Resources）+ `live_rpc.py`（常驻 TCP NDJSON 热更/回滚）+ `adapter.py` | 接入更多异构引擎适配器（Unity / Unreal / 自定义仿真器） |
| **动态资源隔离与安全沙盒** | `sandbox.py`（Windows Job Object）+ `pattern.gd` 声明式 21 动作双微 DSL 白名单 + `Circuit.apply_transaction()` 原子回滚 + `sandbox_budget.gd` | 扩展 Linux `cgroups v2` / `rlimit` 跨平台内核配额 |
| **AI 辅助内容生成与平衡工具链** | `ai_evolver.py` 进化合成 + 游戏内四阶段双微 DSL 工坊（`nl_forge.gd` + `forge_modal.gd`）+ `balance_auditor.py` 双人格 30 场审计 | 扩展至多目标帕累托自动关卡与首领弹幕参数搜索 |
| **热路径原生加速下沉** | `CircuitForge/native_proto/beam_kernel.hpp`（C++20 零分配光学求交核心） | 编译为 `godot-cpp` GDExtension 动态库无缝替换 GDScript 热循环 |
