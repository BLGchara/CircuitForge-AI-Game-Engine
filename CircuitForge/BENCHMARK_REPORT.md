# Overload Circuit & CircuitForge · 量化评测与压测报告

> 生成时间：2026-12-30 21:05:57 ｜ 引擎：`Godot 4.8-stable (official)` ｜ 复现命令：`python CircuitForge/benchmark_suite.py`

## 1. 实机 120 帧极限弹幕与激光光路压测（目标：60 FPS ≤ 16.67 ms/帧）

| 场景 | 均值耗时 (ms/帧) | P95 耗时 (ms/帧) | 分支/弹丸峰值 | 过载合束次数 | 60 FPS 余量 |
| --- | ---: | ---: | ---: | ---: | --- |
| `laser_single_seek` | 0.250 | 0.316 | 1/24 光束 | 0 | ✅ 余 16.42 ms |
| `laser_fan_row_3xsplit` | 1.488 | 2.747 | 24/24 光束 | 51 | ✅ 余 15.18 ms |
| `laser_fan_row_3xsplit_seek_obs` | 5.113 | 7.735 | 24/24 光束 | 51 | ✅ 余 11.56 ms |
| `laser_extreme_with_fusion` | 15.374 | 22.282 | 22/24 光束 | 117 | ✅ 余 1.30 ms |
| `projectile_extreme_storm` | 5.288 | 12.351 | 160/160 弹丸 | 902 | ✅ 余 11.38 ms |
| `arena_240_bullet_storm` | 9.121 | 13.436 | 240/240 弹丸（27 融合） | 1237 | ✅ 余 7.55 ms |

## 2. 过载合束能量守恒校验（限流不亏伤害）

- 扇射三路叠加三枚分裂，旧基准为 `3 × 1.2³ = 5.184`。实测合束后倍率为 **5.9616**，与旧基准相差 15.0%。
- 三枚分裂触发「裂变超频」，`Circuit.condense_bonus()` 额外乘以 1.15。计入专精后的预期倍率为 5.9616，实测误差为 0.000%。
- 实际分支限制为 24 支，合束吸收了 51 支超额分叉。

## 3. 标准 MCP 引擎通信端到端延迟（含实机 Godot 无头启动与多适配器验证）

| MCP 工具调用 | 端到端延迟 (ms) | 状态 |
| --- | ---: | --- |
| `list_adapters` | 0.97 | ✅ PASS |
| `get_engine_schema (overload-circuit)` | 914.95 | ✅ PASS |
| `get_engine_schema (tower-defense-demo)` | 0.78 | ✅ PASS |
| `parse_module_prompt` | 1055.75 | ✅ PASS |
| `simulate_module (overload-circuit laser)` | 1861.08 | ✅ PASS |
| `simulate_module (tower-defense-demo)` | 1.01 | ✅ PASS |
| `optimize_loadout (overload-circuit)` | 1137.05 | ✅ PASS |

## 4. 动态资源隔离与沙盒安全攻防评测

- 测试攻击向量数：**10** ｜ 拦截成功：**10 / 10（100.0%）**

| 攻击/越界场景 | 拦截结果 |
| --- | --- |
| `unknown_op_injection` | 已拦截 |
| `extra_field_smuggling` | 已拦截 |
| `path_traversal_dotdot` | 已拦截 |
| `path_traversal_backslash` | 已拦截 |
| `branch_explosion_dsl` | 已拦截 |
| `unknown_adapter_probe` | 已拦截 |
| `oversize_prompt` | 已拦截 |
| `live_rpc_unauthorized` | 已拦截 |
| `sandbox_slot_limit` | 已拦截 |
| `windows_job_quota_and_close` | 已拦截 |

## 5. 冷启动与常驻 Live RPC 延迟

每项取 5 次端到端耗时的中位数。冷启动包含 Job 挂载、启动、执行、退出与审计写入。常驻进程每个动作预热一次，计时包含 TCP 往返与 JSON 编解码。两条路径使用同一份棱镜 DSL，逐次核对结果。

| 动作 | 冷启动 (ms) | 常驻 (ms) | 加速倍数 |
| --- | ---: | ---: | ---: |
| validate | 857.449 | 1.255 | 683.23× |
| simulate | 1695.572 | 5.917 | 286.57× |

模拟使用基础实体弹和固定靶，关闭组合矩阵。热更新关闭试射以单独测量事务耗时。

| 常驻操作 | RPC 中位数 (ms) |
| --- | ---: |
| ping | 2.006 |
| get_live_state | 2.310 |
| hot_patch | 2.283 |
| hot_rollback | 2.004 |

## 6. 常驻进程的 OS 配额与实测资源

每个 Python 服务最多同时持有 4 个沙盒，常驻实例占用一个槽位。

- Windows Job Object 已启用，内存上限 512 MB，进程上限 4。
- 采样时有 1 个活动进程，内存峰值 136.156 MB。
- 累计用户态 CPU 时间 1734.375 ms，内核态 437.500 ms。
- 独立配额测试在 64 MB 和单进程上限下尝试申请 80 MB 内存和启动子进程，另行检查关闭 Job 后进程退出。
