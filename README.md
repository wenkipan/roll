# 滚蛋

Godot 4 物理肉鸽。玩家从短坡释放蛋，在固定关卡中连续撞穿十四组障碍，并用每轮完全随机的遗物三选一把最终位置越推越远。

当前共实现 61 件遗物：25 件运动/属性遗物和 36 件世界交互遗物。新遗物覆盖冲量连锁、附着物、标记关系、碎片造物四组机制；所有物体都有耐久、颜色、标记、蓄势和碎片状态。普通、稀有、传奇仅控制进入随机池的轮次，不改变三选一的均匀随机规则。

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
- 遗物数值继续由 `relic.csv` 管理。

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
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_obstacle_pile.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_game_balance.gd
HOME=/tmp/roll-godot-home godot --headless --path . --script res://tests/test_random_rewards.gd
HOME=/tmp/roll-godot-home godot --headless --fixed-fps 240 --path . --script res://tests/test_random_progression.gd
HOME=/tmp/roll-godot-home godot --headless --fixed-fps 240 --path . --script res://tests/test_choice_tension.gd
HOME=/tmp/roll-godot-home RELIC_GROUP=classic godot --headless --fixed-fps 240 --path . --script res://tests/test_relic_experience.gd
HOME=/tmp/roll-godot-home RELIC_GROUP=world godot --headless --fixed-fps 240 --path . --script res://tests/test_relic_experience.gd
```

体验验证不是只检查效果有没有触发：七种释放位置逐件实跑，要求每件遗物在每种情况下至少提高 10% 最终位置、中位提升至少 20%；固定随机种子连续选择时，每次拿遗物后的最终位置必须继续前进；随机三选一还会在不同已有构筑中比较胜者变化与次优选项的竞争力。
