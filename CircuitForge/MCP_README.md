# CircuitForge MCP Server（标准引擎 ↔ AI 通信层）

`CircuitForge/mcp_server.py` 将《过载回路 / Overload Circuit》的真实 Godot 4.8 引擎校验与 60 Hz 物理/光路沙盒封装为标准 **Model Context Protocol (MCP / JSON-RPC 2.0 over stdio)** 服务。

- **严格解耦**：全部 MCP 通信、沙盒策略与审计日志位于 `CircuitForge/`，游戏本体 `chara/` 零外部依赖。
- **动态资源隔离与安全管控**（`CircuitForge/sandbox.py`）：
  - 静态动作白名单预检 + Godot `pattern.gd` 二次权威校验（严禁注入脚本或未知动作）
  - 预设文件写入严格锁定在 `CircuitForge/sandbox_presets/`（拦截 `../`、绝对路径、空字节与非法字符）
  - 子进程自动剥离外部 API 密钥环境变量，施加 12 秒硬超时熔断与 512 KB 输出上限
  - 结构化审计日志写入 `CircuitForge/sandbox_logs/mcp_audit.jsonl`

## 暴露能力

### Tools（12 个）
1. `list_adapters` — 列出已注册的可插拔引擎适配器（`overload-circuit` + 第二验证项目 `tower-defense-demo`）
2. `get_engine_schema` — 查询选定适配器的实机规则、功耗、同款上限（3 枚）、DSL 白名单与内置预设
3. `parse_module_prompt` — 将中文/英文自然语言模块想法解析为 DSL JSON（歧义时返回结构化澄清选项）
4. `validate_module_spec` — 双层校验自定义模块 JSON 并返回预估分支数
5. `simulate_module` — 调用选定适配器执行沙盒试射，返回裸枪对比伤害、峰值实体、融合次数、共振、10 组矩阵与帧预算遥测
6. `optimize_loadout` — 调用实机 `Circuit.predict_best()` 在功耗与同款上限内求解最优配装（支持传入自定义候选蓝图）
7. `diff_modules` — 对两份候选模块执行同条件 A/B 沙盒对比评测，输出伤害差值、峰值差、耗时差与胜者结论
8. `run_balance_playtest` — 启动无头 Godot 4.8 全自动 AI 平衡试玩机器人（支持 `human` / `pro` 双人格），返回胜率、DPS、残甲、商店消费与自动平衡诊断
9. `evolve_module` — 闭环多代进化式 DSL 芯片合成器：通过单次无头批量物理仿真（`batch_simulate`）按伤害 × 瓦特效率 × 性能预算自动变异筛选最优芯片
10. `audit_game_balance` — 一键执行全维度自动化平衡性审计（9 枚弹道芯片 ROI + 8 枚蓝图性价比 + 双人格 30 场难度/角色曲线 + 第 3 波黑市经济）并给出 `HEALTHY / NEEDS_TUNING / IMBALANCED` 判定
11. `save_sandbox_preset` — 校验并持久化保存模块到隔离目录 `CircuitForge/sandbox_presets/`
12. `list_sandbox_presets` — 列出隔离目录中所有已保存预设

### Resources（3 个）
- `overload://schema`（JSON）
- `overload://presets/builtin`（JSON）
- `overload://handoff`（Markdown）

## 接入配置示例（Antigravity / Claude Desktop / Cursor / GPT MCP）

```json
{
  "mcpServers": {
    "circuit-forge": {
      "command": "python",
      "args": ["F:/godot/CircuitForge/mcp_server.py"]
    }
  }
}
```

## 快速验证

```powershell
Set-Location F:\godot\CircuitForge
python mcp_server.py --self-test
python test_mcp.py -v
```
