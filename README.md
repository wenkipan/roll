# 滚蛋

Godot 4 物理肉鸽。玩家从固定起点调整角度与力度发射蛋，在实心分层的格子世界中撞碎或反弹，并通过每轮商店里的遗物与动作永久改变地图。

当前共实现 74 件遗物，覆盖基础属性、碰撞、距离、旋转、滞空、主动冲量与障碍物交互。

## 启动

```bash
godot --path .
```

每轮有 4 次发射。瞄准阶段按住蛋向发射方向的反方向拉动弹弓，拉动方向决定角度、距离决定力度，松开后发射。黄色点线给出大致释放曲线；释放后的实际运动轨迹会保留到下一次发射结束，并在新一轮开始时清除。未破裂的蛋会在本轮内留在场上并能被后续蛋再次推动；生命耗尽的蛋立即消失。场上蛋全部停稳后进入下一次瞄准，第 4 次发射结束后进入商店。下一轮会清除旧蛋，但保留已经改变的地图。地图没有终点。

## 关卡与调参

- 唯一关卡保存在 `scenes/course.tscn`，格子地形由 `Course/Blocks` 的 `TileMapLayer` 表示。
- 弹弓释放点比旧起点上移 4 格（128 像素），木架落在起点列的地表上。
- `scripts/block_map.gd` 使用约为初始蛋高度一半的 32 像素格子，定义草地、泥土、黏土、石块、硬石、弹性晶体和基岩；初始地图连续填满，不预生成洞穴。
- 一个蛋可以同时接触多个格子；每格使用自己实际收到的接触冲量独立判断是否摧毁。
- 被摧毁的格子在后续轮次永久保持为空，只有重新开始游戏才恢复地图。
- 全局玩法旋钮集中在 `config/game_balance.tres`，包括每轮蛋数、瞄准角度与力度范围、蛋的基础属性、释放冲量、速度限制、碰撞和摄像机跟随。
- 遗物文本、触发条件和效果数值统一保存在 `relic.txt`，每个 `[relic_NNN]` 段是一件遗物。

## UI 架构

- `GameState` 保存轮次、阶段、指标和商店等界面模型。
- `game.gd` 负责游戏流程并更新模型，不直接修改 HUD 节点。
- `hud.tscn`、`relic_card.tscn`、`shop_card.tscn` 负责节点树和布局，脚本只更新内容与动画。
- Model、View、Controller 之间的信号连接集中在 `main.tscn`。

## 运行数据

`config/run_data/default_run.json` 定义一次可复现运行，包括游戏配置、随机种子、遗物、放置位置、定时动作、停止条件和逐帧记录时间段。运行：

```bash
HOME=/tmp/roll-godot-home godot --headless --path . \
  --script res://scripts/run_data/configured_run.gd -- \
  --config res://config/run_data/default_run.json \
  --out /tmp/roll-run-data
```

每个记录目录包含 `manifest.json`、`entities.jsonl`、`frames.jsonl`、`events.jsonl` 和 `index.json`。默认每个物理帧保存全部蛋与格子地图的状态；碰撞、方块摧毁、游戏 Hook、遗物效果入队、执行前及执行后作为有序事件单独保存。释放输入可配置 `angle_degrees` 与 `power_ratio`。`manifest.json` 的 `outcome` 汇总最终距离、发射进度、遗物触发次数、原始撞击冲量和摧毁数量。

调遗物时直接修改配置中的 `relics`，保持其余种子、放置和停止条件不变。滞空遗物使用 `config/run_data/airborne_run.json`，不用最终距离测试代替实际效果数据。

`manifest.json` 的 `outcome.run.success` 使用统一的硬判定：撞碎方块或沿主推进方向移动至少 9 米。`success_reasons` 会记录实际满足的条件。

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
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_multi_shot_physics.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_ui_mvc.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_physics_roll.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_superelasticity.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_obstacle_pile.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_block_map.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_game_balance.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_run_data_recorder.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_random_rewards.gd
```
