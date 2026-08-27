# 生产级数据：Action 与 Relic

## action.csv(42 张技能卡)

```csv
cooldown,effect,append
1,起跳300
2,起跳400
2,起跳600
2,起跳800,仅滞空时使用
4,起跳900,仅接触地面时使用
1,加速200
2,加速400
2,加速600,仅接触地面时使用
1,摩擦+0.05
1,弹性+0.08
2,弹性+0.12,每x剩余生命增加0.06
2,摩擦+0.08,每x质量增加0.03
2,阈值+150
2,阈值+200,每x剩余生命增加150
3,阈值+300
4,阈值+500,每x质量增加250
3,毁坏最近的1个障碍物,每x弹性增加1个目标
3,毁坏最近的1个障碍物,每x质量增加1个目标
3,毁坏最近的1个障碍物,每x摩擦增加1个目标
3,毁坏最近的1个障碍物,每x速度增加1个目标
3,毁坏阈值最高的1个障碍物,每x速度增加1个目标
4,毁坏正接触的所有障碍物,每x质量增加1个目标
5,落地震波：毁坏接触点周围的1个障碍物,每x质量增加1个目标
2,起跳300,每毁坏一个障碍物增加300
2,加速300,每毁坏一个障碍物增加200
2,起跳400,每x剩余生命增加200
3,加速400,每x当前速度增加200
3,起跳800,每x质量增加200
4,起跳500,触发质量改变时使用
4,起跳500,触发弹性改变时使用
4,加速700,触发摩擦改变时使用
4,加速700,触发质量改变时使用
3,自旋720（角速度爆发）,每x速度增加180
2,自旋360（角速度爆发）
3,生成一层硬壳（硬壳为蛋抵消下一次碰撞）
4,硬壳破碎时向四周障碍物施加径向冲量800
2,将当前水平速度的50%转为垂直冲量
3,消耗1生命，起跳1500
3,消耗蛋壳阈值300，加速800
5,反重力（持续1秒不受重力且摩擦减半）
3,为相邻的动作提供双倍效果
1,为相邻值增加50%
2,回响：延迟1秒重复上一个动作一次
```

## relic.txt(120 条遗物)

```ini
; ── 基础数值 开局与释放(common) ──────────────────────────

[relic_001]
description = "质量+150"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "mass", "amount": 150.0 }

[relic_002]
description = "摩擦-0.35"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "friction", "amount": -0.35 }

[relic_003]
description = "弹性+0.6"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "elasticity", "amount": 0.6 }

[relic_004]
description = "蛋壳阈值+200"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": 200.0 }

[relic_005]
description = "生命上限+1"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "max_health", "amount": 1.0 }

[relic_006]
description = "质量+150、蛋壳阈值+150"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "mass", "amount": 150.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": 150.0 }

[relic_007]
description = "摩擦-0.3、弹性+0.5"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "friction", "amount": -0.3 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "elasticity", "amount": 0.5 }

[relic_008]
description = "蛋壳阈值+300、弹性-0.15"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": 300.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "elasticity", "amount": -0.15 }

[relic_009]
description = "质量-40、弹性+0.4、摩擦-0.1"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "mass", "amount": -40.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "elasticity", "amount": 0.4 }
clause_3 = { "trigger": "run_start", "action": "modify_stat", "target": "friction", "amount": -0.1 }

[relic_010]
description = "质量+80、蛋壳阈值+100"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "mass", "amount": 80.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": 100.0 }

[relic_011]
description = "生命上限+2、质量-50"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "max_health", "amount": 2.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "mass", "amount": -50.0 }

[relic_012]
description = "摩擦-0.5、弹性-0.1"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "friction", "amount": -0.5 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "elasticity", "amount": -0.1 }

[relic_013]
description = "释放时径向冲量+800、蛋壳阈值-30"
rarity = "common"
clause_1 = { "trigger": "release", "action": "apply_impulse", "direction": "radial", "amount": 800.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": -30.0 }

[relic_014]
description = "质量+200、弹性-0.25"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "mass", "amount": 200.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "elasticity", "amount": -0.25 }

[relic_015]
description = "质量+60、摩擦+0.08"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "mass", "amount": 60.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "friction", "amount": 0.08 }

[relic_016]
description = "弹性+0.3、蛋壳阈值+80"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "elasticity", "amount": 0.3 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": 80.0 }

[relic_017]
description = "摩擦-0.2、蛋壳阈值+120"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "friction", "amount": -0.2 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": 120.0 }

[relic_018]
description = "生命上限+1、蛋壳阈值+100"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "max_health", "amount": 1.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": 100.0 }

[relic_019]
description = "质量+90、蛋壳阈值+90"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "mass", "amount": 90.0 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": 90.0 }

[relic_020]
description = "弹性+0.8、摩擦+0.1"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_stat", "target": "elasticity", "amount": 0.8 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "friction", "amount": 0.1 }

; ── 碰撞系 ───────────────────────────────────────────────

[relic_021]
description = "碰撞时获得径向冲量+150"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "action": "apply_impulse", "direction": "radial", "amount": 150.0 }

[relic_022]
description = "碰撞时获得垂直冲量+300"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "action": "apply_impulse", "direction": "up", "amount": 300.0 }

[relic_023]
description = "碰撞时弹性+0.1"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "action": "modify_stat", "target": "elasticity", "amount": 0.1 }

[relic_024]
description = "碰撞时质量+12"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "action": "modify_stat", "target": "mass", "amount": 12.0 }

[relic_025]
description = "碰撞平台时蛋壳阈值+150"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "target_kind": "platform", "action": "modify_stat", "target": "shell_threshold", "amount": 150.0 }

[relic_026]
description = "碰撞平台时获得径向冲量+250"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "target_kind": "platform", "action": "apply_impulse", "direction": "radial", "amount": 250.0 }

[relic_027]
description = "碰撞时蛋壳阈值+100"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "action": "modify_stat", "target": "shell_threshold", "amount": 100.0 }

[relic_028]
description = "碰撞时摩擦-0.04"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "action": "modify_stat", "target": "friction", "amount": -0.04 }

[relic_029]
description = "前3次碰撞时每次获得质量+40、蛋壳阈值+150"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "max_triggers": 3, "action": "modify_stat", "target": "mass", "amount": 40.0 }
clause_2 = { "trigger": "egg_collision", "max_triggers": 3, "action": "modify_stat", "target": "shell_threshold", "amount": 150.0 }

[relic_030]
description = "前5次碰撞时每次蛋壳阈值+200"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "max_triggers": 5, "action": "modify_stat", "target": "shell_threshold", "amount": 200.0 }

[relic_031]
description = "碰撞时质量+10、弹性+0.05"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "action": "modify_stat", "target": "mass", "amount": 10.0 }
clause_2 = { "trigger": "egg_collision", "action": "modify_stat", "target": "elasticity", "amount": 0.05 }

[relic_032]
description = "碰撞时获得径向冲量+300、摩擦-0.03"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "action": "apply_impulse", "direction": "radial", "amount": 300.0 }
clause_2 = { "trigger": "egg_collision", "action": "modify_stat", "target": "friction", "amount": -0.03 }

[relic_033]
description = "碰撞时蛋壳阈值+80、获得径向冲量+80"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "action": "modify_stat", "target": "shell_threshold", "amount": 80.0 }
clause_2 = { "trigger": "egg_collision", "action": "apply_impulse", "direction": "radial", "amount": 80.0 }

[relic_034]
description = "前3次碰撞时每次获得径向冲量+500"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "max_triggers": 3, "action": "apply_impulse", "direction": "radial", "amount": 500.0 }

[relic_035]
description = "前3次碰撞时每次获得垂直冲量+700"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "max_triggers": 3, "action": "apply_impulse", "direction": "up", "amount": 700.0 }

[relic_036]
description = "前3次碰撞时每次弹性+0.2"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "max_triggers": 3, "action": "modify_stat", "target": "elasticity", "amount": 0.2 }

[relic_037]
description = "前4次碰撞时每次获得质量+30、垂直冲量+200"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "max_triggers": 4, "action": "modify_stat", "target": "mass", "amount": 30.0 }
clause_2 = { "trigger": "egg_collision", "max_triggers": 4, "action": "apply_impulse", "direction": "up", "amount": 200.0 }

[relic_038]
description = "前8次碰撞时每次蛋壳阈值+120"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "max_triggers": 8, "action": "modify_stat", "target": "shell_threshold", "amount": 120.0 }

; ── 毁坏系 ───────────────────────────────────────────────

[relic_039]
description = "毁坏障碍物时获得径向冲量+220"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "action": "apply_impulse", "direction": "radial", "amount": 220.0 }

[relic_040]
description = "毁坏障碍物时速度+120"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "action": "add_speed", "amount": 120.0 }

[relic_041]
description = "毁坏障碍物时质量+8"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "action": "modify_stat", "target": "mass", "amount": 8.0 }

[relic_042]
description = "毁坏障碍物时弹性+0.05"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "action": "modify_stat", "target": "elasticity", "amount": 0.05 }

[relic_043]
description = "毁坏障碍物时蛋壳阈值+120"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "action": "modify_stat", "target": "shell_threshold", "amount": 120.0 }

[relic_044]
description = "毁坏障碍物时获得垂直冲量+160"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "action": "apply_impulse", "direction": "up", "amount": 160.0 }

[relic_045]
description = "毁坏前3个障碍物时每个蛋壳阈值+300"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "max_triggers": 3, "action": "modify_stat", "target": "shell_threshold", "amount": 300.0 }

[relic_046]
description = "毁坏前3个障碍物时每个获得径向冲量+220"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "max_triggers": 3, "action": "apply_impulse", "direction": "radial", "amount": 220.0 }

[relic_047]
description = "毁坏前3个障碍物时每个质量+40"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "max_triggers": 3, "action": "modify_stat", "target": "mass", "amount": 40.0 }

[relic_048]
description = "毁坏前5个障碍物时每个速度+80"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "obstacle_destroyed", "max_triggers": 5, "action": "add_speed", "amount": 80.0 }

[relic_049]
description = "毁坏前2个障碍物时每个获得径向冲量+600"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "obstacle_destroyed", "max_triggers": 2, "action": "apply_impulse", "direction": "radial", "amount": 600.0 }

[relic_050]
description = "毁坏前4个障碍物时每个获得垂直冲量+300"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "obstacle_destroyed", "max_triggers": 4, "action": "apply_impulse", "direction": "up", "amount": 300.0 }

[relic_051]
description = "毁坏障碍物时弹性+0.03、质量+6"
rarity = "common"
clause_1 = { "trigger": "obstacle_destroyed", "action": "modify_stat", "target": "elasticity", "amount": 0.03 }
clause_2 = { "trigger": "obstacle_destroyed", "action": "modify_stat", "target": "mass", "amount": 6.0 }

[relic_052]
description = "毁坏前3个障碍物时每个获得加速充能1层、蛋壳阈值+100"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "obstacle_destroyed", "max_triggers": 3, "action": "add_charge", "tag": "accelerate", "count": 1.0 }
clause_2 = { "trigger": "obstacle_destroyed", "max_triggers": 3, "action": "modify_stat", "target": "shell_threshold", "amount": 100.0 }

; ── 节奏系：距离 ─────────────────────────────────────────

[relic_053]
description = "每滚动5米获得径向冲量+350"
rarity = "common"
clause_1 = { "trigger": "distance", "interval": 5.0, "action": "apply_impulse", "direction": "radial", "amount": 350.0 }

[relic_054]
description = "每滚动5米起跳（垂直冲量+400）"
rarity = "common"
clause_1 = { "trigger": "distance", "interval": 5.0, "action": "apply_impulse", "direction": "up", "amount": 400.0 }

[relic_055]
description = "每滚动5米质量+50"
rarity = "common"
clause_1 = { "trigger": "distance", "interval": 5.0, "action": "modify_stat", "target": "mass", "amount": 50.0 }

[relic_056]
description = "每滚动5米蛋壳阈值+100"
rarity = "common"
clause_1 = { "trigger": "distance", "interval": 5.0, "action": "modify_stat", "target": "shell_threshold", "amount": 100.0 }

[relic_057]
description = "每滚动5米弹性+0.2"
rarity = "common"
clause_1 = { "trigger": "distance", "interval": 5.0, "action": "modify_stat", "target": "elasticity", "amount": 0.2 }

[relic_058]
description = "滚动前15米：每5米获得垂直冲量+800"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "distance", "interval": 5.0, "max_metric": 15.0, "action": "apply_impulse", "direction": "up", "amount": 800.0 }

[relic_059]
description = "每滚动10米质量+120"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "distance", "interval": 10.0, "action": "modify_stat", "target": "mass", "amount": 120.0 }

[relic_060]
description = "每滚动5米弹性-0.05、质量+30"
rarity = "common"
clause_1 = { "trigger": "distance", "interval": 5.0, "action": "modify_stat", "target": "elasticity", "amount": -0.05 }
clause_2 = { "trigger": "distance", "interval": 5.0, "action": "modify_stat", "target": "mass", "amount": 30.0 }

; ── 节奏系：旋转 ─────────────────────────────────────────

[relic_061]
description = "每旋转满1圈获得径向冲量+300"
rarity = "common"
clause_1 = { "trigger": "rotation", "interval": 1.0, "action": "apply_impulse", "direction": "radial", "amount": 300.0 }

[relic_062]
description = "每旋转满1圈获得垂直冲量+300"
rarity = "common"
clause_1 = { "trigger": "rotation", "interval": 1.0, "action": "apply_impulse", "direction": "up", "amount": 300.0 }

[relic_063]
description = "每旋转满1圈质量+25"
rarity = "common"
clause_1 = { "trigger": "rotation", "interval": 1.0, "action": "modify_stat", "target": "mass", "amount": 25.0 }

[relic_064]
description = "每旋转满1圈蛋壳阈值+80"
rarity = "common"
clause_1 = { "trigger": "rotation", "interval": 1.0, "action": "modify_stat", "target": "shell_threshold", "amount": 80.0 }

[relic_065]
description = "每旋转满1圈弹性+0.05"
rarity = "common"
clause_1 = { "trigger": "rotation", "interval": 1.0, "action": "modify_stat", "target": "elasticity", "amount": 0.05 }

[relic_066]
description = "前3圈内每旋转1圈质量+80"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "rotation", "interval": 1.0, "max_metric": 3.0, "action": "modify_stat", "target": "mass", "amount": 80.0 }

[relic_067]
description = "前3圈内每旋转1圈获得径向冲量+500"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "rotation", "interval": 1.0, "max_metric": 3.0, "action": "apply_impulse", "direction": "radial", "amount": 500.0 }

[relic_068]
description = "每旋转满1圈弹性+0.1、获得径向冲量+120"
rarity = "common"
clause_1 = { "trigger": "rotation", "interval": 1.0, "action": "modify_stat", "target": "elasticity", "amount": 0.1 }
clause_2 = { "trigger": "rotation", "interval": 1.0, "action": "apply_impulse", "direction": "radial", "amount": 120.0 }

; ── 节奏系：滞空 ─────────────────────────────────────────

[relic_069]
description = "每滞空0.5秒蛋壳阈值+100"
rarity = "common"
clause_1 = { "trigger": "airtime", "interval": 0.5, "action": "modify_stat", "target": "shell_threshold", "amount": 100.0 }

[relic_070]
description = "每滞空0.5秒弹性+0.06"
rarity = "common"
clause_1 = { "trigger": "airtime", "interval": 0.5, "action": "modify_stat", "target": "elasticity", "amount": 0.06 }

[relic_071]
description = "每滞空0.5秒质量+80"
rarity = "common"
clause_1 = { "trigger": "airtime", "interval": 0.5, "action": "modify_stat", "target": "mass", "amount": 80.0 }

[relic_072]
description = "每滞空0.5秒获得垂直冲量+200"
rarity = "common"
clause_1 = { "trigger": "airtime", "interval": 0.5, "action": "apply_impulse", "direction": "up", "amount": 200.0 }

[relic_073]
description = "每滞空0.5秒获得径向冲量+150"
rarity = "common"
clause_1 = { "trigger": "airtime", "interval": 0.5, "action": "apply_impulse", "direction": "radial", "amount": 150.0 }

[relic_074]
description = "滞空前1秒内：每0.5秒蛋壳阈值+400"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "airtime", "interval": 0.5, "max_metric": 1.0, "action": "modify_stat", "target": "shell_threshold", "amount": 400.0 }

[relic_075]
description = "每滞空0.5秒速度+60"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "airtime", "interval": 0.5, "action": "add_speed", "amount": 60.0 }

[relic_076]
description = "每滞空0.5秒质量+40、弹性+0.04"
rarity = "common"
clause_1 = { "trigger": "airtime", "interval": 0.5, "action": "modify_stat", "target": "mass", "amount": 40.0 }
clause_2 = { "trigger": "airtime", "interval": 0.5, "action": "modify_stat", "target": "elasticity", "amount": 0.04 }

; ── 节奏系：定时 ─────────────────────────────────────────

[relic_077]
description = "在第2秒时起跳（垂直冲量600）"
rarity = "common"
clause_1 = { "trigger": "elapsed", "at": 2.0, "action": "apply_impulse", "direction": "up", "amount": 600.0 }

[relic_078]
description = "在第3秒时加速（径向冲量500）"
rarity = "common"
clause_1 = { "trigger": "elapsed", "at": 3.0, "action": "apply_impulse", "direction": "radial", "amount": 500.0 }

[relic_079]
description = "在第4秒时蛋壳阈值+400"
rarity = "common"
clause_1 = { "trigger": "elapsed", "at": 4.0, "action": "modify_stat", "target": "shell_threshold", "amount": 400.0 }

[relic_080]
description = "第1秒与第3秒各起跳一次（垂直冲量900）"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "elapsed", "at": 1.0, "action": "apply_impulse", "direction": "up", "amount": 900.0 }
clause_2 = { "trigger": "elapsed", "at": 3.0, "action": "apply_impulse", "direction": "up", "amount": 900.0 }

; ── 属性换算(enable_modifier) ────────────────────────────

[relic_081]
description = "每40质量，蛋壳阈值提升60"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "enable_modifier", "modifier": "shell_from_mass", "interval": 40.0, "amount": 60.0 }

[relic_082]
description = "每2速度，蛋壳阈值提升50"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "enable_modifier", "modifier": "shell_from_speed", "interval": 2.0, "amount": 50.0 }

[relic_083]
description = "每40质量，受到的垂直冲量+40"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "enable_modifier", "modifier": "up_impulse_from_mass", "interval": 40.0, "amount": 40.0 }

[relic_084]
description = "每50质量，起跳冲量+120"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "enable_modifier", "modifier": "skill_up_from_mass", "interval": 50.0, "amount": 120.0 }

[relic_085]
description = "每0.5速度，加速冲量+150"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "enable_modifier", "modifier": "skill_accel_from_speed", "interval": 0.5, "amount": 150.0 }

[relic_086]
description = "每60蛋壳阈值，毁坏类技能目标数+1"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "enable_modifier", "modifier": "smash_targets_from_shell", "interval": 60.0, "amount": 1.0 }

[relic_087]
description = "每1速度，起跳冲量+250"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "enable_modifier", "modifier": "skill_up_from_speed", "interval": 1.0, "amount": 250.0 }

[relic_088]
description = "每100质量，毁坏类技能目标数+1"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "enable_modifier", "modifier": "smash_targets_from_mass", "interval": 100.0, "amount": 1.0 }

; ── 世界作用(obstacle_impulse / destroy_below_shell) ─────

[relic_089]
description = "碰撞时，障碍物额外受到180冲量"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "target_kind": "obstacle", "action": "obstacle_impulse", "component": "normal", "amount": 180.0 }

[relic_090]
description = "撞击时，障碍物受到的切向冲量24倍"
rarity = "common"
clause_1 = { "trigger": "egg_collision", "target_kind": "obstacle", "action": "obstacle_impulse", "component": "tangent", "factor": 24.0 }

[relic_091]
description = "碰撞时，毁坏低于蛋壳阈值的障碍物"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "target_kind": "obstacle", "action": "destroy_below_shell" }

[relic_092]
description = "碰撞时，障碍物额外受到350冲量"
rarity = "epic"
unlock_round = 3
clause_1 = { "trigger": "egg_collision", "target_kind": "obstacle", "action": "obstacle_impulse", "component": "normal", "amount": 350.0 }

[relic_093]
description = "撞击时，障碍物切向冲量8倍且额外受到120冲量"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "target_kind": "obstacle", "action": "obstacle_impulse", "component": "tangent", "factor": 8.0 }
clause_2 = { "trigger": "egg_collision", "target_kind": "obstacle", "action": "obstacle_impulse", "component": "normal", "amount": 120.0 }

[relic_094]
description = "碰撞时毁坏低于蛋壳阈值的障碍物、蛋壳阈值-50"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "target_kind": "obstacle", "action": "destroy_below_shell" }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "shell_threshold", "amount": -50.0 }

; ── 技能协同：发动反馈(skill_fired) ──────────────────────

[relic_095]
description = "每次技能发动时质量+12"
rarity = "common"
clause_1 = { "trigger": "skill_fired", "action": "modify_stat", "target": "mass", "amount": 12.0 }

[relic_096]
description = "起跳发动时弹性+0.25"
rarity = "common"
clause_1 = { "trigger": "skill_fired", "type": "jump", "action": "modify_stat", "target": "elasticity", "amount": 0.25 }

[relic_097]
description = "加速发动时获得径向冲量+180"
rarity = "common"
clause_1 = { "trigger": "skill_fired", "type": "accelerate", "action": "apply_impulse", "direction": "radial", "amount": 180.0 }

[relic_098]
description = "毁坏类技能发动时蛋壳阈值+200"
rarity = "common"
clause_1 = { "trigger": "skill_fired", "type": "smash", "action": "modify_stat", "target": "shell_threshold", "amount": 200.0 }

[relic_099]
description = "前4次技能发动时每次蛋壳阈值+250"
rarity = "common"
clause_1 = { "trigger": "skill_fired", "max_triggers": 4, "action": "modify_stat", "target": "shell_threshold", "amount": 250.0 }

[relic_100]
description = "每次技能发动时摩擦-0.02"
rarity = "common"
clause_1 = { "trigger": "skill_fired", "action": "modify_stat", "target": "friction", "amount": -0.02 }

; ── 技能协同：本体改造(modify_skill) ────────────────────

[relic_101]
description = "起跳效果+30%"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "jump", "amount_factor": 1.30 }

[relic_102]
description = "加速效果+45%"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "accelerate", "amount_factor": 1.45 }

[relic_103]
description = "所有技能冷却-0.5秒"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "*", "cooldown_add": -0.5 }

[relic_104]
description = "毁坏类技能默认目标数+1"
rarity = "common"
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "smash", "targets_add": 1 }

[relic_105]
description = "起跳效果+30%、加速效果+30%"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "jump", "amount_factor": 1.30 }
clause_2 = { "trigger": "run_start", "action": "modify_skill", "target_type": "accelerate", "amount_factor": 1.30 }

; ── 技能协同：充能链环(add_charge) ──────────────────────

[relic_106]
description = "毁坏障碍物时，起跳获得1层充能（下次起跳效果+50%）"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "obstacle_destroyed", "action": "add_charge", "tag": "jump", "count": 1.0 }

[relic_107]
description = "每旋转满1圈，全部技能获得1层充能"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "rotation", "interval": 1.0, "action": "add_charge", "tag": "*", "count": 1.0 }

[relic_108]
description = "每滞空0.5秒，加速获得1层充能"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "airtime", "interval": 0.5, "action": "add_charge", "tag": "accelerate", "count": 1.0 }

[relic_109]
description = "每次碰撞，毁坏类技能获得1层充能"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "egg_collision", "action": "add_charge", "tag": "smash", "count": 1.0 }

; ── 技能协同：节奏共鸣(require_recent) ──────────────────

[relic_110]
description = "与上一个技能间隔≤1秒时，获得径向冲量+300"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "skill_fired", "require_recent": { "within_s": 1.0 }, "action": "apply_impulse", "direction": "radial", "amount": 300.0 }

[relic_111]
description = "连续发动同类技能时，获得垂直冲量+400"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "skill_fired", "require_recent": { "within_s": 99.0, "same_type": true }, "action": "apply_impulse", "direction": "up", "amount": 400.0 }

[relic_112]
description = "连续发动不同技能时，蛋壳阈值+150"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "skill_fired", "require_recent": { "within_s": 99.0, "same_type": false }, "action": "modify_stat", "target": "shell_threshold", "amount": 150.0 }

[relic_113]
description = "两个技能间隔≤2秒时，毁坏类技能获得1层充能"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "skill_fired", "require_recent": { "within_s": 2.0 }, "action": "add_charge", "tag": "smash", "count": 1.0 }

[relic_114]
description = "所有技能冷却-0.75秒、生命上限-1"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "*", "cooldown_add": -0.75 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "max_health", "amount": -1.0 }

; ── 高阶权衡与顶石 ──────────────────────────────────────

[relic_115]
description = "起跳效果+60%、弹性-0.3"
rarity = "rare"
unlock_round = 2
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "jump", "amount_factor": 1.6 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "elasticity", "amount": -0.3 }

[relic_116]
description = "所有技能效果+20%、生命上限-1"
rarity = "epic"
unlock_round = 3
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "*", "amount_factor": 1.20 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "max_health", "amount": -1.0 }

[relic_117]
description = "前2次技能发动时每次获得径向冲量+800"
rarity = "epic"
unlock_round = 3
clause_1 = { "trigger": "skill_fired", "max_triggers": 2, "action": "apply_impulse", "direction": "radial", "amount": 800.0 }

[relic_118]
description = "每次技能发动时质量+25、蛋壳阈值+150、冷却+0.5秒"
rarity = "epic"
unlock_round = 3
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "*", "cooldown_add": 0.5 }
clause_2 = { "trigger": "skill_fired", "action": "modify_stat", "target": "mass", "amount": 25.0 }
clause_3 = { "trigger": "skill_fired", "action": "modify_stat", "target": "shell_threshold", "amount": 150.0 }

[relic_119]
description = "每次技能发动时获得径向冲量+120、起跳效果-20%"
rarity = "epic"
unlock_round = 3
clause_1 = { "trigger": "skill_fired", "action": "apply_impulse", "direction": "radial", "amount": 120.0 }
clause_2 = { "trigger": "run_start", "action": "modify_skill", "target_type": "jump", "amount_factor": 0.8 }

[relic_120]
description = "所有技能效果+35%、质量-80"
rarity = "epic"
unlock_round = 3
clause_1 = { "trigger": "run_start", "action": "modify_skill", "target_type": "*", "amount_factor": 1.35 }
clause_2 = { "trigger": "run_start", "action": "modify_stat", "target": "mass", "amount": -80.0 }
```
