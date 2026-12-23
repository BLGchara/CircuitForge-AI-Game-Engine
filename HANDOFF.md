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
- **当前版本**：`v1.0`（《过载回路》5 回合完整可玩关卡 + Circuit Forge 交互式裸枪实测工作台）
- **目标方向**：对标 **TapTap AI 游戏引擎开发实习生**（引擎↔AI 通信模块、动态资源隔离与安全沙盒、AI 辅助开发工具链、开源引擎二次开发/C++ 原型）

## 2. 本次已完成工作

- **超额分裂限流、过载合束与渲染/计算性能预算**：
  - `chara/scripts/beam.gd`：新增分裂深度上限（`MAX_SPLIT_DEPTH = 2`）、同屏激光分支预算（`MAX_PATHS = 24`）与单帧步进预算（`MAX_SEGMENTS = 640`）；超额分裂不再继续生成卡顿细光束，而是**原地触发「⚡ 过载合束」**，将截断分支的能量按比例浓缩叠加回现存光束（总伤害能量守恒且光束视觉自动增粗）；重构热路径——单分支缓存索敌与掩体视线（消除逐段重复 LOS 检测）、零分配内联射线-掩体/靶机求交、`resolve_fusion()` 引入 AABB 预剔除与 `600` 次配对预算。极限压测（`扇射+并排+3×分裂+索敌+红蓝融合+4掩体+8靶`）均值降至 `5.9 ms/帧`。
  - `chara/scripts/lab.gd` & `arena.gd` & `fusion.gd`：下调同屏弹丸预算 `CAP = 84`，同样接入 `MAX_SPLIT_DEPTH = 2` 与「过载合束」伤害浓缩（超额分裂不亏 DPS）；为火花（`64`）、涟漪（`20`）、爆炸波（`14`）、飘字（`18`）与敌方弹幕（`140`）加硬上限；`Fusion.resolve()` 加入 `320` 次配对上限。极限压测实体弹均值 `0.335 ms/帧`。
  - `chara/scripts/instruments.gd` & `lab.gd` & `arena.gd` & `CircuitForge/viewer.gd`：实现**自适应渲染 LOD**——高密激光（`>10` 束）合并光晕通道并关闭抗锯齿与逐段光点、`>18` 束跳过多余光晕并限制命中火花数；高密弹幕（`>28` 枚）由逐段 `draw_line` 切换为单次 `draw_polyline`，大幅削减 2D draw call。
  - `chara/scripts/circuit.gd` & `panel.gd` & `roster.gd` & `arena.gd` & `lab.gd`：`compile_plan()` 自动预估理论分支数并输出 `condensed` 标记，改装面板顶部与 ECHO 诊断栏同步提示 `⚡ 过载合束`；新增**同种弹道模块每把枪最多添加 3 个**硬限制（`Circuit.MAX_SAME_MODULE = 3`，覆盖手动装配、AI 智能预测、随机装配与一键流派，库存栏显示 `W · n/3` / `上限 3/3` 状态，掉落与 3 选 1 奖励优先避开已囤满 3 枚的模块）。
- **《过载回路》升级为完整 5 回合可玩 Roguelite 关卡**：
  - `chara/scripts/roster.gd`：新增 3 位差异化角色（零式·霓虹 / 星织·棱镜 / 绯刃·过载，预留 `sprite_path`/`portrait_path` 方便后续替换二次元小人立绘）、5 档难度（每档含清晰的正向增益 + 负面压力词条）、3 套非网格科幻战区美术主题与 3 选 1 奖励池。
  - `chara/scripts/game.gd` + `chara/scenes/main.tscn`：新增游戏初始界面（角色选择、1–5 难度选择与词条预览、「开始 5 回合挑战」与「自由训练靶场」双入口），设为 `project.godot` 主场景。
  - `chara/scripts/arena.gd` + `beam.gd`：实现 5 回合完整战斗循环——科幻装甲甲板与能量导管地景、实体战术掩体障碍物（阻挡角色/敌弹/普通弹/激光，光幕弹与光幕激光可反弹）、3 种基础敌人（侦察蜂 / 重盾堡垒 / 带预警线的狙击棱镜）+ 第 5 回合二阶段多弹幕 Boss「主脑核心」；战斗中极简全屏视野且禁止改装，击破概率掉落芯片/配件/修复包；回合结束自动弹出 3 选 1 补给，领奖后进入整备改装页（复用 `CircuitPanel`）。
- **Circuit Forge 交互式裸枪实测与模板直选**：
  - `CircuitForge/viewer.gd` & `main.gd`：删除录制回放视频形式，改为**未改装基础裸枪实时手操沙盒**（鼠标直接瞄准开火，一键切换机型、**是否使用激光**、固定/巡逻靶、试制/纯裸枪对照）；顶栏新增「选择模板实验…」下拉菜单与 4 个直选快捷标签，直接载入模板草稿即可实测。
- **激光生成与全模块深度联动重构**：
  - `chara/scripts/beam.gd`：新增多分支智能分靶索敌（`claimed_targets` + 掩体视线优先，解决 `分裂→索敌` 多束挤向同一目标与撞墙死锁）；红蓝融合后的紫光束完整继承电路板下游剩余形变芯片（`收束 + wait → 分裂 → 索敌` 可实现紫光融合后再三分叉分靶追踪反弹）；`收束` 同步收紧红蓝双发/双激光初始间距提前融合；为所有模块节点打视觉标记（`turn` / `speed_up` / `speed_down` / `heavy` / `seek` / `wait` / `split` / `fused`），并加入反射缓冲避免贴墙连跳。
  - `chara/scripts/instruments.gd` & `lab.gd` & `arena.gd`：新增枪口激光聚能发射环、松手 `0.16s` 光学余辉收束、模块节点光学符号渲染、壁面/掩体反射火花；激光触发「命散」改为射出 `1.5×` 速高速青白光碎针（`shard`）。
  - `chara/scripts/circuit.gd`：扩展 `predict_best(extra_blueprints)`，智能预测现可自动评估并推荐实验性试制模块（如棱镜/星环/折光追击/紫晶裂变）；平衡全部单件数值至约 +20% 区间（分裂 `6/15` 总伤 +20%、升级 `7/15`、扇射/并排 `ray_scale=0.40` 总伤 +20%、爆炸 `22%` 溅射、重弹 `+3`、速射间隔 `×0.80`、慢射 `×1.30` / `+50%` 单发、命散副弹 `40%`），同时大幅强化 4 组回路共振并新增第 5 组「✦ 多重共鸣（双共振叠加额外伤 +20%）」，实现「单件克制、组合超标」。
  - `chara/scripts/panel.gd` & `lab.gd` & `arena.gd`：改装面板顶部新增可点击「弹道电路 / 整枪改装 Q」双标签切换、芯片执行步数角标（`1/2/3`）、功能色条分类库存、`Shift+点击` 自动续接空槽、内层右键快拆 / 中键快拆；靶场新增 `100–500 px` 射程标尺与命中飘字伤害反馈。
  - `chara/scripts/circuit.gd`：新增 4 组强调顺序与内外层协同的**回路共振**（`聚焦裂变`、`超导光棱`、`动能过载`、`连环弹幕`）；新增相邻空槽**自动续接箭头**（大幅减少手动旋转繁复度）；新增 3 套基于真实库存的一键流派构筑 `apply_style("burst" / "prism" / "barrage")`。
  - `chara/scripts/panel.gd`：新增回路共振徽章条与共振解释提示。
  - `chara/scripts/arena.gd`：实战接入全部共振加成（伤害、激光蓄能、换弹速度、爆炸范围），整备页新增 3 个一键流派按钮，并加入轻量非阻塞 **3 步情境新手引导**（战斗操作 → 弹道顺序与共振 → 整枪内层，支持点击关闭、自动收起与设置页重置）。
  - `chara/scripts/game.gd` & `arena.gd`：修复 Esc 误退问题，标题页弹出退出确认，游戏内与靶场按 Esc 暂停并调出设置菜单。
  - `chara/scripts/game.gd`：新增独立封面级**初始标题界面**（深空星域 + 旋转全息三棱镜折射主视觉，完全区别于游戏内界面），再进入「出击整备（角色/难度）」或「自由训练靶场」。
  - `chara/scripts/arena.gd`：敌人改为**分批跃迁传送门入场**（先投前锋、后续按时间或清场节奏分波增援，带传送门预警光柱）；支持 **`R / F` 换弹**；大幅丰富敌方与 Boss 弹幕（重盾堡垒新增裂变子母弹，第 5 回合 Boss 扩展为 6 套花式弹幕：双螺旋星云、裂变子母星弹、三叉预警过载光束、能量莲花瓣环、交错网格弹墙、二阶段追踪弧弹）。
  - `chara/scripts/circuit.gd` / `panel.gd` / `lab.gd`：将「随机装配（`G`）」升级为 **「AI 智能预测（`G`）」**（`predict_best()`），在当前库存、互斥与供电预算内联合优化整枪配件 + 弹道芯片 + Ⅱ 级升级，一键装入理论最大伤害方案，同时靶场/战斗均支持 `R` 换弹。

## 3. 最新基线复测结果（2026-12-23，全部通过）

| 测试项 | 命令位置 | 结果 |
| --- | --- | --- |
| 游戏本体 + 5 回合关卡回归 | `chara/tests/smoke.gd` | `Checks: 247   Failures: 0` |
| 工作台模块与预设校验 | `CircuitForge/verify.gd` | `Module checks 197 / failures 0` |
| Python 桥接单测 | `CircuitForge/test_forge.py` | `Ran 8 tests ... OK` |
| 端到端集成检查 | `python forge.py --check` | `Multiline / Mouse / Library + Live Bare Sandbox / Questions + Live Trial` 全部 `PASS` |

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
