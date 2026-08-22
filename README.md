# 滚蛋

Godot 4 物理构筑原型。第一版包含斜坡放置、无限平地滚动、停稳结算、遗物三选一，以及 `relic.csv` 第 1-22 行的 hook/效果队列实现。

## 启动

```bash
godot --path .
```

在放置阶段移动鼠标选择斜坡位置，点击释放。

## 验证

```bash
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_relic_pipeline.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_game_flow.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_physics_roll.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_superelasticity.gd
```
