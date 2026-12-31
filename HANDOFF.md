# HANDOFF.md · 项目状态与发布基线

> 本文件同时作为 `CircuitForge/mcp_server.py` 的 `overload://handoff` MCP Resource 数据源，汇总当前仓库版本、核心变更与全量自动化验证结果。

---

## 1. 当前版本基线

- **当前版本**：`v1.0`（正式交付版）
- **更新日期**：2026-12-31
- **仓库边界**：
  - `chara/`：可独立运行的《过载回路 / Overload Circuit》游戏本体（Godot 4.8，GDScript，零第三方依赖，双击 `chara/Play.cmd` 即可游玩）。
  - `CircuitForge/`：纯 Python 3.12 标准库无头 AI 引擎控制面（15 Tools + 3 Resources MCP Server、常驻 Live Engine RPC、6 层 + OS 级 Windows Job Object 安全沙盒、闭环进化合成器、双人格 30 场自动平衡审计官、可复现压测套件与 C++20 原型）。

---

## 2. `v1.0` 正式版核心能力汇总

1. **主界面极简收口与「兑换码」机制**（`chara/scripts/game.gd`）
   - 默认隐藏主界面与设置侧栏中的「声画试听 / 声画联动试听台」入口及 `F8` 快捷键，主界面「游戏设置」自动铺满整行保持视觉对称；
   - 设置页「档位与系统」中正式定名为 **`兑换码`**，采用原生 `LineEdit` 支持中文输入法并**默认预填 `chara`**（直接回车一键全解锁）；输入 **`音效`** 仅在本次运行期间显示主界面「声画试听」入口，不写入持久存档，下次启动仍保持隐藏。
2. **四阶段模块化双微 DSL 试制工坊与 30 格模块库**（`pattern.gd` / `circuit.gd` / `nl_forge.gd` / `api_auditor.gd` / `forge_modal.gd` / `CircuitForge/sandbox.py`）
   - 支持 **`12` 玩法 + `2` 阶段造型（主弹 → 分裂/环爆/浮游炮切换 + 激光主/子束语义联动）+ `64W` 连续定瓦**，全界面零彩色 Emoji；
   - 双安全微 DSL：12 种矢量外形原型（`visual.primitives` + 64×64 SDF 自动描边）+ 6 种自绘航点轨迹原型（`motion.waypoints` 余弦闭合循环），`pattern.gd` 与 `CircuitForge/sandbox.py` 双端 1:1 校验；
   - 外形/配色/叠饰/尾迹/轨迹/模板全目录式直选、流程条就地 `× → 确认×` 防误删、四阶段常驻 `我的收藏` 与 **`存本阶段`** 多步组合打包（30 格跨局模块库）、四阶段与外形/轨迹不覆盖其他阶段的局部 **`AI 定制`**；
   - 出膛快捷区移除旧版「星形」，换上实用的 `伤害增幅 / 红蓝光幕 / 红蓝融合`（一键补齐光幕）。
3. **高弹幕引擎优化、三机师新皮肤与 30 场平衡校准**（`roster.gd` / `arena*.gd` / `lab.gd` / `sfx.gd` / `CircuitForge/playtest_runner.gd`）
   - 80px 均匀空间网格 `SpatialGrid`、融合配对哈希 + 空间分桶、DPI 自适应静态底图缓存与两趟合批渲染，三档弹丸上限 `96 / 160 / 240` 稳跑 60 FPS；
   - 三位同画风 2D Q 版机师新皮肤、主界面配乐（星尘余弦 / 微光琴匣 / 极夜频率）与战斗配乐独立静音、激光回归原版无缝底鸣去命中鼓点、冰圈淡入消融防频闪、实战/自由靶场/改装台/黑市全场景同步平滑物理击退；
   - 「绯刃 · 过载」伤害倍率调优至 `+24%`，30 场双人格审计达成 **`HEALTHY`（0 异常 · 三机师拟人 `60%` / 高玩 `100%` 齐平 · 黑市 `190.0 G` · 16/16 模块全 `OK`）**。

---

## 3. 全量验证基线（`v1.0`，全部 0 失败）

| 测试项 | 入口 | 结果 |
| --- | --- | --- |
| 游戏本体全量回归（5 领域套件） | `chara/tests/smoke.gd` | **`6332 / 6332`（`0` 失败，零脚本报错）** |
| 窗口实机设置与工坊 GPU 回归 | `chara/tests/smoke.gd -- --v510-window` | **`388 / 388`（`0` 失败）** |
| 无头模块、内置预设与 21 动作校验 | `CircuitForge/verify.gd` | **`370 / 370`（`0` 失败）** |
| MCP 协议 + 15 Tools + Live RPC + OS 沙盒集成测试 | `CircuitForge/test_mcp.py` | **`19 / 19 OK`**（纯标准库零依赖） |
| 双人格 30 场全维度平衡审计 | `CircuitForge/balance_auditor.py` | **`HEALTHY`（0 异常 · 16/16 模块 `OK`）** |
| 120 帧性能与 10 项安全攻防基准 | `CircuitForge/benchmark_suite.py` | 240 弹 P95 `9.29–13.44 ms` · 合束误差 `0.000%` · 攻防 `10/10` |

---

## 4. 后续可选技术演进方向

1. **C++20 GDExtension 原生编译集成**：将 `CircuitForge/native_proto/beam_kernel.hpp` 编译为跨平台动态库，直接承接高密光学求交热路径。
2. **跨平台 OS 沙盒配额**：在 Windows Job Object 之外补齐 Linux `cgroups v2` / `rlimit` 支持。
3. **多引擎适配器扩展**：基于 `CircuitForge/adapter.py` 扩展接入更多开源引擎或仿真项目。
