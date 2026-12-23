# AGENTS.md · 过载回路 & Circuit Forge 协同开发规范

本文件由本仓库的所有 AI 助手（桌面版 GPT、Antigravity 等）共同遵守，确保多工具切换与接棒时架构一致、测试不回归。

## 1. 项目定位与目录边界

本项目面向 **AI 游戏引擎开发** 方向，包含两个严格解耦的目录：

- `chara/`：**《过载回路 / Overload Circuit》游戏本体**（Godot 4.8，GDScript，Windows 键鼠）。
  - **硬约束**：`chara/` 必须能通过 `Play.cmd` 或 Godot F5 独立运行，**绝对禁止**在 `chara/` 中硬编码依赖 `CircuitForge/`、Python 服务或任何外部模型 SDK。
  - 所有界面与视觉效果采用纯代码程序化绘制（统一复用 `chara/scripts/instruments.gd`）。
- `CircuitForge/`：**外挂式弹道开发工作台**（Python 3.12 + Godot 外部 `SceneTree` 启动脚本）。
  - 通过 `chara/Forge.cmd` 启动 `forge.py`（本机 WebSocket 桥接 + 会话 token 鉴权），并挂载 `chara/scenes/lab.tscn`。
  - 发布游戏时仅导出 `chara/`，不分发 `CircuitForge/`。

## 2. 核心文件索引

| 路径 | 职责 |
| --- | --- |
| `chara/scripts/pattern.gd` | 试制芯片 DSL 白名单规则与参数校验（12 种动作、最多 6 步、分支乘积 ≤ 12） |
| `chara/scripts/circuit.gd` | 双层电路状态、功耗/库存/互斥规则、`compile_plan()` 编译与试装回滚 |
| `chara/scripts/lab.gd` | 靶场主循环、实体弹推进、激光持续供能、命中/爆炸/命散/星环与掉落 |
| `chara/scripts/beam.gd` | 激光光路逐段求交、遮挡截断、穿透、分叉与持续索敌 |
| `chara/scripts/fusion.gd` | 红蓝光幕反弹、三触发模式 × 四作用域判定与紫弹融合 |
| `chara/scripts/instruments.gd` | 靶场、改装预览与工作台共用的示波器网格、靶机与光束渲染 |
| `chara/scripts/panel.gd` | 弹道板与整枪改装 UI、命中检测、无靶出膛预览 |
| `chara/tests/smoke.gd` | 游戏本体无头回归测试 |
| `CircuitForge/forge.py` | 本机 WebSocket 服务、本地规则解析、多轮澄清逻辑、可选 Anthropic API 请求 |
| `CircuitForge/main.gd` | 工作台主入口、表单/JSON 双向同步、防抖校验、试装与单枪撤销 |
| `CircuitForge/bench.gd` | 场景树外 60 Hz 独立沙盒试射与 10 组组合矩阵报告 |
| `CircuitForge/viewer.gd` | 逐帧弹道回放、原装/试制对比、基准切换与点击瞄准 |
| `CircuitForge/dialogs.gd` | 多轮澄清弹窗与分类资源库（内置只读 + 本地持久化自建预设） |
| `CircuitForge/verify.gd` | 工作台模块与回放无头测试 |
| `CircuitForge/test_forge.py` | Python 桥接服务单元测试 |

## 3. 安全与工程红线

1. **禁止任意代码执行**：无论本地规则还是 AI 生成，只能产出受 `pattern.gd` 校验的数据结构/注册动作，不得动态 `eval` 或执行未受控脚本。
2. **凭据不入库**：任何 `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN` / 私人 Token 仅从环境变量读取，严禁写入代码或提交到 Git。
3. **不破坏既有约束**：新增能力必须同时补充校验、执行逻辑、自动化测试与文档记录。
4. **大文件不入库**：`Godot_v4.8-stable_win64.exe`、`.zip`、`chara/.godot/`、`CircuitForge/vendor/` 等由根 `.gitignore` 排除。

## 4. 每次改动后的标准验证命令（Windows PowerShell）

在 `F:\godot\CircuitForge` 目录下执行以下全部检查（均不发起外部付费模型请求）：

```powershell
$env:FORGE_DIR = (Get-Location).Path.Replace('\','/')
$godot = '..\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path ../chara --script res://tests/smoke.gd
& $godot --headless --path ../chara --script "$env:FORGE_DIR/verify.gd"
python test_forge.py -v
python forge.py --check
```

## 5. 多 Agent 交接约定（GPT ↔ Antigravity）

- 每次开工前：**先读 `AGENTS.md` 和 `HANDOFF.md`**，并执行 `git status` / `git diff` 了解现场。
- 每次准备交棒前（如 GPT 5h 额度低于 10%）：
  1. 尽量把当前阶段性成果做一次清晰的本地 `git commit`（如果代码未完成，保留工作区并在 `HANDOFF.md` 标明未提交改动）。
  2. 更新根目录的 `HANDOFF.md`，如实记录：当前目标、已改文件、未完成项、关键决策/踩坑、最新测试结果。
  3. 明确写出下一步第一步该做什么，便于接棒方 30 秒内续上。
