# 双模型多 Agent 协作分工说明（Gemini 主代理 × GPT 主力编码）

> **生效范围**：`F:\godot`（《过载回路 / Overload Circuit》游戏本体 + `CircuitForge` AI 引擎控制面）  
> **配置依据**：全局 Skill `C:\Users\32211\.gemini\config\skills\gpt-coder\SKILL.md` & 封装脚本 `invoke_codex.ps1`  
> **本地模型配置**：Gemini（Antigravity 主代理） × Codex CLI `0.180.0`（ChatGPT Plus，直接继承 `~/.codex/config.toml` 的 **`gpt-6.3-astra` + `ultra`**，不降档）

---

## 一、两个模型的角色定位与分工边界

| 维度 | Gemini（主代理 / Tech Lead / 审美总监 / QA） | GPT（子代理 / 主力程序员 / 独立排错官） |
| --- | --- | --- |
| **核心优势** | 强上下文统筹、交互审美与视觉把控、图片/实机截图多模态审查、全流程门禁验收 | 深度逻辑推演、复杂多文件代码实现、严格边界条件审计、零先入偏见的独立代码审查 |
| **负责事项** | ① 理解需求、读仓库、设计方案与拆分工单<br>② **全部审美与视觉相关工作**：UI 排版配色、2D 立绘/精灵、激光/燃烧/粒子/拖放幽灵特效、动画手感<br>③ 审核 `EXIT_CODE`、`GIT_CHANGES_DELTA` 与逐行 `git diff`<br>④ 实跑全量 5 套测试门禁、GPU 实机截屏目视验收、更新文档与 Git 提交<br>⑤ 单文件 ~30 行以内小改与审查小瑕疵顺手修 | ① **主力写代码（`-Mode code`）**：新功能核心逻辑、多文件实现、状态机/物理/算法/存档逻辑、复杂重构、专项回归测试<br>② **独立只读排错（`-Mode readonly`）**：不带主代理猜测，独立阅读源码定位真实 Bug<br>③ **交叉代码审查（`-Mode review`）**：对大改动或 Gemini 写的逻辑做第二视角安全与边界检查 |
| **禁止/保护** | 不把小改动或纯文档拆碎单烧 GPT 额度；不绕过 diff 审查直接信任子代理输出 | 不越出工单**写文件白名单**；不擅自改 UI 配色/布局/文档；默认开启 `--no-subagents` 防递归烧额度；不私自提交 Git |

---

## 二、常见任务怎么分配？（速查表）

1. **纯逻辑 / 多文件新功能 / 复杂 Bug 修复（约 30 行以上）**  
   `Gemini 出方案与白名单工单` → **`GPT (-Mode code)` 主力编写** → `Gemini 审 diff + 跑 5 套测试 + 提交`。
2. **纯视觉 / 美术 / UI 布局 / 特效打磨 / 截图验收**  
   **`Gemini` 直接完成**，并通过 Godot GPU 实机截屏自查，不耗费 GPT Plus 额度。
3. **混合型任务（既有复杂逻辑又有 UI/特效）**  
   `Gemini 拆界限` → **`GPT (-Mode code)` 写核心逻辑、数据结构与单元测试** → `Gemini 审 diff` → **`Gemini` 亲自完成 UI 视觉与特效表现** → `Gemini 全量回归 + GPU 实拍验收`。
4. **找不到根因的疑难 Bug / 主动巡检**  
   `Gemini 仅给现象与文件范围（不附猜测）` → **`GPT (-Mode readonly)` 独立诊断** → `Gemini 复核确认` → `打包派给 GPT 修复`。
5. **限流 / 鉴权异常兜底**  
   若 Codex 遇到真实 Plus 限流或登录失效，Gemini 立即告知并**无缝接管编码**，确保开发不中断。

---

## 三、标准 5 步闭环调用规范

- **统一入口**：`powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\skills\gpt-coder\scripts\invoke_codex.ps1"`
- **关键约定**：
  - 所有工单写入 UTF-8 临时文件并通过 **`-PromptFile`** 传入，彻底杜绝 PowerShell 5.1 中文引号/编码乱码；
  - **不传 `-Model`、不传 `-Effort`**，默认跑满本地 `gpt-6.3-astra` + `ultra`；
  - **不传 `-AllowSubagents`**，默认启用 `--no-subagents` 保护 Plus 额度；
  - 大逻辑返工使用 **`-Mode resume -SessionId <ID>`** 复用上下文（最多 1–2 轮），避免冷启动浪费；并行多任务必须使用 `git worktree` 物理隔离。

---

## 四、本次实战协作实录（`v4.5.1` 自动查 Bug → 修复 → 验收）

下面完整记录了刚刚跑通的一次端到端双模型协同闭环：

| 阶段 | 执行方 | 模式 / 工具 | 耗时 | 具体产出与检查结果 |
| --- | --- | --- | --- | --- |
| **1. 划定巡检范围 & 写只读工单** | **Gemini** | `write_file` | `<5s` | 核对干净 Git 工作区，整理近期 6 个核心脚本范围（严格不夹带任何主代理猜测），写入 UTF-8 工单 |
| **2. 独立只读查 Bug** | **GPT** (`gpt-6.3-astra / ultra`) | `invoke_codex.ps1 -Mode readonly`<br>Session: `01a2b095-...-87f5` | `3m 59s` | `EXIT_CODE: 0`，`GIT_CHANGES_DELTA: (none)`（严格只读）；精准定位 **3 个真实高/中危 Bug**：<br>① **High**：新人过完引导后再点切新人会覆盖原档备份导致老档永久丢失（`profile.gd` + `game.gd`）<br>② **High**：自由靶场切枪未清 `undo_snapshot`，`Ctrl+Z` 跨枪篡改星弧型号与天生激光（`lab.gd`）<br>③ **Medium**：拖动芯片期间数字键切枪，松手误拆另一把枪的芯片（`panel.gd` + `lab.gd` + `arena.gd`） |
| **3. 复核确认 & 打包修复工单** | **Gemini** | `read_file` + `write_file` | `~15s` | 逐一查证源码确认 3 项均真实成立，合并为 **1 份完整修复工单**（保护 Plus 额度），明确 **6 文件写白名单**与 Godot 4.8 类型红线、禁止改 UI 配色 |
| **4. 主力编写修复与专项测试** | **GPT** (`gpt-6.3-astra / ultra`) | `invoke_codex.ps1 -Mode code`<br>Session: `01a2b09a-...-0d54` | `6m 41s` | `EXIT_CODE: 0`；严格仅改动白名单 6 文件（`profile.gd` / `game.gd` / `lab.gd` / `arena.gd` / `panel.gd` / `smoke.gd`），补齐 **23 项** `v4.5.1` 专项回归断言并通过语法自检 |
| **5. 逐行审 Diff + 全量 5 套件验收 + 建档提交** | **Gemini** | `git diff` + 5 套件回归 | `47s` | 逐行审核全部 6 个文件 diff（确认 `board_ref` 统一收束在 `has_pointer()`、UI 外观零改动、测试零污染真实存档）；实跑全量 5 套件 **`467 + 206 + 8 + 11 + 4 = 696` 项 0 失败、0 泄漏**；同步文档并提交 |

> **工程备注（实测发现）**：`invoke_codex.ps1` 第 213 行用正则 `429` 检测 HTTP 429 限流，本次 `readonly` 阶段因为 GPT 读取 `circuit.gd` 时日志里打印了行号 `429`，触发了一次误报式 `QUOTA_OR_AUTH_WARNING`（实际 `EXIT_CODE: 0` 且输出完整）。验收时应结合 `EXIT_CODE` 与报告正文综合判断，避免误判限流。
