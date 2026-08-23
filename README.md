# 滚蛋

Godot 4 物理构筑原型。第一版包含斜坡放置、无限缓坡滚动、停稳结算、遗物三选一，以及 `relic.csv` 第 2-26 行的 hook/效果队列实现。

## 启动

```bash
godot --path .
```

在放置阶段移动鼠标选择斜坡位置，点击释放。

## UI 架构

- `GameState` 保存轮次、阶段、指标和奖励等界面模型。
- `game.gd` 负责游戏流程并更新模型，不直接修改 HUD 节点。
- `hud.tscn`、`relic_card.tscn`、`reward_card.tscn` 负责节点树和布局，脚本只更新内容与动画。
- Model、View、Controller 之间的信号连接集中在 `main.tscn`。

## 验证

```bash
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_relic_pipeline.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_game_flow.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_ui_mvc.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_physics_roll.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_superelasticity.gd
```
