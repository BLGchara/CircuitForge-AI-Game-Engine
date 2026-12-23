# HANDOFF.md · 多助手交接单（GPT ↔ Antigravity）

> **交接原则**：每次切换 AI 助手（例如桌面版 GPT 的 5 小时额度低于 10%）前更新本文件；接棒方先读 `AGENTS.md` 和本文件，再结合 `git status` / `git diff` 继续开发。

---

## 快捷交接口令（直接复制使用）

- **当桌面版 GPT 额度快低于 10% 时，发给 GPT**：
  > 你的额度快不够了，我们准备交接给 Antigravity。请严格按根目录 `HANDOFF.md` 的格式，整理并输出（或直接更新）本次的「当前目标、已改动文件、未完成清单、关键设计与踩坑、当前测试状态、下一步第一步该做什么」。不要遗漏刚改完但还没测的细节。

- **切到 Antigravity 接棒时，发给 Antigravity**：
  > 请读取 `F:\godot\AGENTS.md` 和 `F:\godot\HANDOFF.md`，再看下 `git status` 和 `git diff`，从当前进度接棒继续开发。

- **从 Antigravity 交回给桌面版 GPT 时，发给 GPT**：
  > 我刚才让 Antigravity 接棒推进了一段，请先阅读 `F:\godot\AGENTS.md` 和 `F:\godot\HANDOFF.md`，查看最新进度后继续下一步。

---

## 1. 当前版本与基线状态

- **更新日期**：2026-12-23
- **当前更新者**：Antigravity
- **当前版本**：`v0.9`（《过载回路》+ Circuit Forge 弹道回放与枪型对照）
- **目标方向**：对标 **TapTap AI 游戏引擎开发实习生**（引擎↔AI 通信模块、动态资源隔离与安全沙盒、AI 辅助开发工具链、开源引擎二次开发/C++ 原型）

## 2. 本次已完成工作

- **重构激光与全系统的实时联动**（commit 见 `git log`）：
  - `chara/scripts/circuit.gd` & `pattern.gd`：解除试制件（星形 / 耗弹 / 终结环绕 / 光幕 / 红蓝融合）的“仅实体弹”限制；为激光每段 `stages` 记录当段弹速 `speed` 与 `SPLIT_SPEED_MULT = 1.3`。
  - `chara/scripts/beam.gd`：改为按 `beam_time` 沿各段实际光头速度实时推进——到达偏折/加速/减速/重弹/索敌节点立即生效；到达分裂棱镜时，中心续行束按原速推进，向两侧分叉的新射线以 **1.3× 速度**高速射出；激光索敌改为**高速平滑扫射**（`1.45×` 推进加速 + `7.2 rad/s` 连续角速度扫射，起手与切靶均呈现清晰激光移动轨迹，不再一帧瞬移）；支持光幕激光穿透与边界反弹，以及红蓝双激光交汇融合为紫光束。
  - `CircuitForge/dialogs.gd` & `main.gd`：新增 6 组双弹种联动内置预设（紫晶裂变、星环棱镜、折光追击、折射光幕、聚星爆裂、棱镜），顶栏快捷标签升级为「星环 / 折光 / 星棱 / 紫晶」，并完善 `turn`/`speed` 载入提示生成。
  - `chara/scripts/instruments.gd`：支持红/蓝/紫光幕激光配色、星形光束星芒节点、紫色融合棱晶与推进中光头光环。
  - `chara/scripts/lab.gd` & `panel.gd`：接入激光耗弹倍率（`ammo.cost`）、激光末端/命中点周期生成星环（`orbit`）、激光融合计数与状态显示、电路板按激光实时推进进度逐格高亮。
  - `CircuitForge/bench.gd` / `viewer.gd` / `main.gd` / `forge.py`：同步 60 Hz 激光回放时间轴（按触发秒数逐项点亮）、组合试射 10/10 全组合支持与模型 Schema 更新。
- **美术与 UI 升级**：统一深空青金战术仪器视觉、双翼机甲、动态准星、键帽指引、工作台卡片/回放 HUD 胶囊与弹窗阴影。

## 3. 最新基线复测结果（2026-12-23，全部通过）

| 测试项 | 命令位置 | 结果 |
| --- | --- | --- |
| 游戏本体回归 | `chara/tests/smoke.gd` | `Checks: 195   Failures: 0` |
| 工作台模块与回放 | `CircuitForge/verify.gd` | `Module checks 197 / failures 0` |
| Python 桥接单测 | `CircuitForge/test_forge.py` | `Ran 8 tests ... OK` |
| 端到端集成检查 | `python forge.py --check` | `Multiline / Mouse / Library + Replay / Questions + Live Trial` 全部 `PASS` |

## 4. 未完成事项 / 下一阶段候选方向（待与用户确认优先级）

1. **标准引擎 ↔ AI 通信层（MCP Server / JSON-RPC）**：把 `CircuitForge` 的工具能力标准化为 MCP Tool/Resource，支持双向事件流、状态查询与多轮工具调用。
2. **动态资源隔离与安全沙盒**：在应用层白名单之外，补充资源访问边界（只读/可写目录与 VFS 隔离）、事务式快照回滚、执行预算熔断（帧耗时/实体数/内存）。
3. **通用项目适配层（Adapter）**：解耦 `CircuitForge` 与 `lab.tscn` 的硬绑定，并在第二个最小演示场景验证复用性。
4. **C++ GDExtension 原型**（可选高含金量加分项）：用 C++ 编写原生校验/沙盒或通信加速模块，贴合 JD 中的 C++ 与开源引擎二次开发偏好。
5. **简历与 GitHub 仓库整理**：等 v1.0 里程碑完成后推送至 GitHub，并整理面试讲解脚本与量化评测指标。

## 5. 关键注意事项 / 踩坑备忘

- 仓库使用本地 Git 配置，推到 GitHub 前需将 `git config user.name` / `user.email` 改为本人 GitHub 账号信息。
- `CircuitForge/vendor/` 已被 `.gitignore` 忽略；迁移新环境时在 `CircuitForge/` 运行 `python -m pip install -r requirements.txt --target vendor`。
- Windows 下注意路径使用正斜杠设置 `FORGE_DIR`（见 `AGENTS.md` 中的 PowerShell 复测命令）。
