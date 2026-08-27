# 滚蛋

Godot 4 物理肉鸽。玩家从短坡释放蛋，在固定关卡中连续撞穿十四组障碍，并用每轮完全随机的遗物三选一把最终位置越推越远。

当前共实现 74 件遗物，覆盖基础属性、碰撞、距离、旋转、滞空、主动冲量与障碍物交互。

## 启动

```bash
godot --path .
```

在放置阶段移动鼠标选择斜坡位置与悬空高度，点击释放。抵达约 118 米终点即完成本局。

## 关卡与调参

- 唯一关卡保存在 `scenes/course.tscn`。地表、放置区域、终点和每个障碍物都可以直接在 Godot 编辑器中调整。
- 地形以 `Course/Surface` 的点为准，地面填充、碰撞和描边会自动同步。
- 全局玩法旋钮集中在 `config/game_balance.tres`，包括蛋的基础属性、速度限制、碰撞、障碍通用物理参数和摄像机跟随。
- 每个障碍物自己的形状、颜色、尺寸、质量和摧毁阈值保存在 `course.tscn`。
- 遗物文本、触发条件和效果数值统一保存在 `relic.txt`，每个 `[relic_NNN]` 段是一件遗物。

## UI 架构

- `GameState` 保存轮次、阶段、指标和奖励等界面模型。
- `game.gd` 负责游戏流程并更新模型，不直接修改 HUD 节点。
- `hud.tscn`、`relic_card.tscn`、`reward_card.tscn` 负责节点树和布局，脚本只更新内容与动画。
- Model、View、Controller 之间的信号连接集中在 `main.tscn`。

## 运行数据

`config/run_data/default_run.json` 定义一次可复现运行，包括游戏配置、随机种子、遗物、放置位置、定时动作、停止条件和逐帧记录时间段。运行：

```bash
HOME=/tmp/roll-godot-home godot --headless --path . \
  --script res://scripts/run_data/configured_run.gd -- \
  --config res://config/run_data/default_run.json \
  --out /tmp/roll-run-data
```

每个记录目录包含 `manifest.json`、`entities.jsonl`、`frames.jsonl`、`events.jsonl` 和 `index.json`。默认每个物理帧保存蛋、全部障碍物和平台的完整状态；碰撞、游戏 Hook、遗物效果入队、执行前及执行后作为有序事件单独保存。`manifest.json` 的 `outcome` 汇总最终距离、遗物触发次数、障碍物位移、原始撞击冲量和摧毁数量。

调遗物时直接修改配置中的 `relics`，保持其余种子、放置和停止条件不变。滞空遗物使用 `config/run_data/airborne_run.json`，不用最终距离测试代替实际效果数据。

`manifest.json` 的 `outcome.run.success` 使用统一的硬判定：撞碎首个障碍、首个障碍位移至少 150px、滚动至少 9m，或蛋的整体越过首个障碍。`success_reasons` 会记录实际满足的条件。

## How to code
- Do not preserve backward compatibility. Remove obsolete paths instead of
  adding compatibility layers, fallbacks, or migrations.

- Choose the simplest implementation that fully meets the current
  requirements. Avoid speculative abstractions, configuration, and
  indirection.

- Grow the system in layers. Start from the smallest version that works end
  to end, and add each new capability on top of a product that already
  works. Never trade a working product for unfinished complexity.

- Keep components modular and concerns clearly separated.

- Make architectural decisions for the long term. Do not accept a stopgap
  that only works for now and is meant to be replaced later.

- Study how established products solve the problem
  before designing a solution. Adopt their proven
  patterns and conventions rather than inventing
  an approach from scratch.
  
## 验证

```bash
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_relic_pipeline.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_game_flow.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_ui_mvc.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_physics_roll.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_superelasticity.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_obstacle_pile.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_game_balance.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_run_data_recorder.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_random_rewards.gd
```
