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

- 完成全套美术与 UI 视觉升级（纯代码程序化绘制，所有交互热区与游戏规则不变）：
  - `chara/scripts/instruments.gd`：统一升级深空青金战术仪器色板，新增圆角卡片（微顶光）、胶囊徽章、键帽绘制组件；强化网格聚光层次、靶机旋转刻度与护甲条、光束核光与棱镜细节。
  - `chara/scripts/lab.gd`：重构顶部电力/弹匣/命中击破仪表卡片、武器标签页、底部键帽指引；新增靶场巡逻轨虚线、动态瞄准引导线与战术准星、命中涟漪、流线双翼装甲机甲、菱形能量弹头与旋转菱形掉落胶囊。
  - `chara/scripts/panel.gd`：升级 4×3 电路槽位卡片、PCB 焊盘与脉冲流光连线、试制/升级/离线状态区分、枪械改装网格预览窗与 KPI 卡片、核心功率条、ECHO 诊断卡片。
  - `CircuitForge/main.gd` / `viewer.gd` / `dialogs.gd`：升级顶栏状态胶囊、轻量示例标签、光学棱镜角度示意图、回放画布四角半透明 HUD 胶囊、4 张核心指标卡（伤害涨跌着色）、带斑马纹与内联数据条的组合试射表、高亮时间轴事件流、带阴影与标题栏的资源库/澄清弹窗。
  - 同步更新 `CircuitForge/*09.png` 实机演示截图。
- 全部 4 层自动化回归测试通过，并提交本地 Git 存档。

## 3. 最新基线复测结果（2026-12-23，全部通过）

| 测试项 | 命令位置 | 结果 |
| --- | --- | --- |
| 游戏本体回归 | `chara/tests/smoke.gd` | `Checks: 191   Failures: 0` |
| 工作台模块与回放 | `CircuitForge/verify.gd` | `Module checks 115 / failures 0` |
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
