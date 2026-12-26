# Circuit Forge 开发日志与复测证据

[阅读 0.8 版开发记录](Circuit-Forge-Devlog-v0.8.docx)　[查看开发工具手册](../../CircuitForge/README.md)

本日志用于记录每次迭代的选择及其依据。当前归档日为 2026 年 12 月 22 日。早期决策根据项目讨论和已有设计稿回溯，复测部分保留了本机运行输出。后续改动可直接在文末追加。

## 开发流程图源码

可在支持 Mermaid 的 Markdown 编辑器里修改节点与连线。选择方案后仍能补充文字，取消时原装配保持不变。保存和装配互相独立。

```mermaid
flowchart TD
    A[开发者描述需求] --> B{需求明确吗}
    B -->|否| C[给出 2 至 3 个可选方案]
    C --> D[选择方案或补充说明]
    D --> B
    C -->|取消| X[保留原草稿与装配]
    B -->|是| E[组合已注册动作生成草稿]
    E --> F{校验与试射通过吗}
    F -->|否| G[保留原装配并显示原因]
    G --> H[调整参数或补充需求]
    H --> E
    F -->|是| I[开发者对照结果并确认]
    I --> J[装入靶场并保留撤销点]
    I --> K[按分类另存到资源库]
    K --> L[载入副本继续修改]
    L --> E
```

## 版本 0.8 之前的决策依据

- [0.2 版设计稿](Overload-Circuit-GDD-v0.2.docx) 和 [0.3 版设计稿](Overload-Circuit-GDD-v0.3.docx) 记录了单向电路、库存约束、形变时序和功耗的演进。
- [0.4 版设计稿](Overload-Circuit-GDD-v0.4.docx) 将整枪改装拆成四个部位，在弹道板上只占一格。
- [0.5 版设计稿](Overload-Circuit-GDD-v0.5.docx) 记录持续激光、分裂衰减和两种起始武器。核心决定是把蓄能时间与碰撞截断距离分开计算。
- 0.6 版新增独立的开发入口，使用 Python 与 Godot 双向通信。模型和本地规则都要经过 Godot 的定义校验与试装。
- 0.7 版修复输入栏回车误提交。星形弹需求暴露了动作缺口，分拆为 star、ammo、orbit，分别控制外观、耗弹与消亡行为。[星环实机图](../../CircuitForge/docs/legacy_screenshots/star.png)

## 2026-12-22　版本 0.8

**原始需求**　希望红蓝弹融合为可继续反弹的紫弹，并让编辑器先确认有歧义的需求。

**选择依据**　使用已注册动作组合模块。将碰撞判定与生效范围分开，允许开发者选择方案并补充参数。按固定类别保存预设，读取副本，避免删除时破坏现有装配。

**两轮回复**　先选“拖尾交叉”，补充“射程改为 4 倍”。再写“指定弹对”。最终条件为 contact=cross、scope=pair、range_scale=4。第一轮修改保留至试射。

**可查证据**　[回复窗口](../../CircuitForge/docs/legacy_screenshots/clarify.png)、[资源库](../../CircuitForge/docs/legacy_screenshots/library.png)、[内置融合预设](../../CircuitForge/docs/legacy_screenshots/fusion.png)、[融合判定代码](../scripts/fusion.gd)、[界面联调入口](../../CircuitForge/main.gd)。

**复测方法**　从 F:\godot\CircuitForge 打开 PowerShell。以下命令使用本地规则和模拟模型响应，不会向外部模型发出付费请求。

```powershell
$env:FORGE_DIR = (Get-Location).Path.Replace('\','/')
$godot = '..\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path ../chara --script res://tests/smoke.gd
& $godot --headless --path ../chara --script "$env:FORGE_DIR/verify.gd"
python test_forge.py -v
python forge.py --check
```

### 原始测试输出

```text
2026-12-22 13:51:23 +08:00
4.8.stable.official.6b1d9928d
Python 3.12.5
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

Checks: 191   Failures: 0
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

Radii 52 / 68: 15.0 / 60.0
Module checks 76 / failures 0
test_ai_choices (__main__.BridgeTest.test_ai_choices) ... ok
test_clarification (__main__.BridgeTest.test_clarification) ... ok
test_model (__main__.BridgeTest.test_model) ... ok
test_model_disabled (__main__.BridgeTest.test_model_disabled) ... ok
test_offline (__main__.BridgeTest.test_offline) ... ok
test_other_presets (__main__.BridgeTest.test_other_presets) ... ok
test_reject (__main__.BridgeTest.test_reject) ... ok
test_star_request (__main__.BridgeTest.test_star_request) ... ok

----------------------------------------------------------------------
Ran 8 tests in 0.062s

OK
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

Multiline input true
Forge integration + library PASS
Questions + live trial PASS
```

### 四次对照试射

三台固定靶各 75 点生命，按中、上、下排序。日志里的 hp 是剩余生命值，damage 是三靶实际扣血之和。星环实验只改变半径。融合实验只改变射程倍率。下列补充脚本使用当前工程路径，将代码保存为临时 .gd 文件后可从 chara 工程用 Godot 的 --headless --script 参数运行。

```gdscript
extends SceneTree
func _initialize():
	var bench = load("F:/godot/CircuitForge/bench.gd")
	for r in [52,68]:
		var board = load("res://scripts/circuit.gd").new()
		board.install(1,{"name":"星环","watts":4,"steps":[{"op":"star"},{"op":"ammo","cost":2},{"op":"orbit","count":5,"radius":r,"rpm":90,"seconds":1.2,"ratio":0.3}]})
		var run = bench.run(board,true)
		print("radius ",r," hp ",run.hp," damage ",run.damage," log ",run.log)
	for scale in [3,4]:
		var board = load("res://scripts/circuit.gd").new()
		board.install(1,{"name":"红蓝融合","watts":6,"steps":[{"op":"trail","tone":"dual"},{"op":"fusion","contact":"cross","scope":"pair","gain":1.5,"range_scale":scale}]})
		var run = bench.run(board,true)
		print("scale ",scale," hp ",run.hp," damage ",run.damage," log ",run.log)
	quit()
```

```text
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

radius 52 hp [60.0, 75.0, 75.0] damage 15.0 log ["出膛   星形   ·   消耗 2 发", "0.20 s  加速   ·   300 px/s   15.0 伤害", "0.40 s  索敌   ·   300 px/s   15.0 伤害", "0.73 s  终结环绕  × 5"]
radius 68 hp [60.0, 52.5, 52.5] damage 60.0 log ["出膛   星形   ·   消耗 2 发", "0.20 s  加速   ·   300 px/s   15.0 伤害", "0.40 s  索敌   ·   300 px/s   15.0 伤害", "0.73 s  终结环绕  × 5"]
scale 3 hp [0, 75.0, 75.0] damage 75.0 log ["0.20 s  加速   ·   300 px/s   15.0 伤害", "0.40 s  索敌   ·   300 px/s   15.0 伤害", "0.83 s   融合   45.0 伤害", "紫弹最大射程  1740 px"]
scale 4 hp [0, 75.0, 75.0] damage 75.0 log ["0.20 s  加速   ·   300 px/s   15.0 伤害", "0.40 s  索敌   ·   300 px/s   15.0 伤害", "0.83 s   融合   45.0 伤害", "紫弹最大射程  2320 px"]
```

**结论与局限**　星环在两侧靶各多造成 22.5 点伤害。紫弹射程增加了 580 px，但两次都只打空中靶，扣血总量未变。两组实验都使用固定位置，尚不能说明巡逻目标下的平衡性。真实在线模型、跨项目复用和操作系统级隔离未在本次验证范围内。

## 追加模板

复制本节并填写。建议在更改代码前留下旧行为的截图或测试输出，在验证后追加结论。

### YYYY-MM-DD　版本号与改动主题

- **问题与旧行为**　
- **复现步骤和固定条件**　
- **备选方案及选择理由**　
- **本人设计、实现与辅助工具分工**　
- **改动文件或提交记录**　
- **对照数据及原始日志位置**　
- **已验证与未验证部分**　
- **下一步试验与验收标准**
