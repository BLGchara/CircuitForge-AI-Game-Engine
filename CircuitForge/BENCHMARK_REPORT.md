# Overload Circuit & CircuitForge · 量化评测与压测报告

> 生成时间：2026-12-25 11:13:59 ｜ 引擎：`Godot 4.8-stable (official)` ｜ 复现命令：`python CircuitForge/benchmark_suite.py`

## 1. 实机 120 帧极限弹幕与激光光路压测（目标：60 FPS ≤ 16.67 ms/帧）

| 场景 | 均值耗时 (ms/帧) | P95 耗时 (ms/帧) | 分支/弹丸峰值 | 过载合束次数 | 60 FPS 余量 |
| --- | ---: | ---: | ---: | ---: | --- |
| `laser_single_seek` | 0.120 | 0.142 | 1/24 光束 | 0 | ✅ 余 16.55 ms |
| `laser_fan_row_3xsplit` | 0.676 | 0.738 | 24/24 光束 | 51 | ✅ 余 15.99 ms |
| `laser_fan_row_3xsplit_seek_obs` | 2.193 | 2.617 | 24/24 光束 | 51 | ✅ 余 14.48 ms |
| `laser_extreme_with_fusion` | 2.697 | 3.193 | 24/24 光束 | 51 | ✅ 余 13.97 ms |
| `projectile_extreme_storm` | 0.845 | 1.111 | 84/84 弹丸 | 360 | ✅ 余 15.83 ms |

## 2. 过载合束能量守恒校验（限流不亏伤害）

- 测试构筑：`扇射 (3路) + 3×分裂`（理论 `3 × 1.2³ = 5.184` 倍总伤）
- 实机合束后总倍率：**`5.184`**（误差 **`0.0%`**，实际分支受限为 `24` 支，合束吸收 `51` 支超额分叉）

## 3. 标准 MCP 引擎通信端到端延迟（含实机 Godot 无头启动与多适配器验证）

| MCP 工具调用 | 端到端延迟 (ms) | 状态 |
| --- | ---: | --- |
| `list_adapters` | 0.47 | ✅ PASS |
| `get_engine_schema (overload-circuit)` | 274.86 | ✅ PASS |
| `get_engine_schema (tower-defense-demo)` | 0.30 | ✅ PASS |
| `parse_module_prompt` | 278.73 | ✅ PASS |
| `simulate_module (overload-circuit laser)` | 455.91 | ✅ PASS |
| `simulate_module (tower-defense-demo)` | 0.49 | ✅ PASS |
| `optimize_loadout (overload-circuit)` | 373.59 | ✅ PASS |

## 4. 动态资源隔离与沙盒安全攻防评测

- 测试攻击向量数：**7** ｜ 拦截成功：**7 / 7（100.0%）**

| 攻击/越界场景 | 拦截结果 |
| --- | --- |
| `unknown_op_injection` | 🛡️ 已拦截 |
| `extra_field_smuggling` | 🛡️ 已拦截 |
| `path_traversal_dotdot` | 🛡️ 已拦截 |
| `path_traversal_backslash` | 🛡️ 已拦截 |
| `branch_explosion_dsl` | 🛡️ 已拦截 |
| `unknown_adapter_probe` | 🛡️ 已拦截 |
| `oversize_prompt` | 🛡️ 已拦截 |
