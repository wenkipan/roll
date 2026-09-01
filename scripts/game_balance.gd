@tool
class_name GameBalance
extends Resource

@export_group("Run")
@export_range(1.0, 1000.0, 1.0, "or_greater") var pixels_per_meter := 100.0
@export_range(1, 32, 1, "or_greater") var eggs_per_round := 4
@export_range(0.0, 1000.0, 0.5, "or_greater") var stop_speed_threshold := 10.0
@export_range(0.0, 30.0, 0.1, "or_greater") var stop_hold_seconds := 2.5
@export_range(1.0, 300.0, 1.0, "or_greater") var max_roll_seconds := 45.0
@export_range(0.01, 1.0, 0.01, "or_greater") var metrics_publish_interval := 0.05

@export_group("Base Egg")
@export_range(1.0, 1000.0, 1.0, "or_greater") var base_volume := 100.0
@export_range(0.0, 5.0, 0.01, "or_greater") var base_friction := 0.35
@export_range(0.0, 5.0, 0.01, "or_greater") var base_elasticity := 0.20
@export_range(1.0, 1000.0, 1.0, "or_greater") var base_mass := 100.0
@export_range(1.0, 99.0, 1.0, "or_greater") var base_max_health := 3.0
@export_range(0.0, 100000.0, 1.0, "or_greater") var base_shell_threshold := 250.0
@export_range(0.0, 10000.0, 1.0, "or_greater") var base_release_impulse := 3200.0

@export_group("Launch")
@export_range(-89.0, 0.0, 1.0) var minimum_launch_angle_degrees := -45.0
@export_range(0.0, 89.0, 1.0) var maximum_launch_angle_degrees := 75.0
@export_range(0.0, 1.0, 0.01) var minimum_launch_power_ratio := 0.25
@export_range(0.01, 1.0, 0.01) var maximum_launch_power_ratio := 1.0
@export_range(32.0, 1000.0, 1.0, "or_greater") var full_power_drag_distance := 260.0
@export_range(0.1, 5.0, 0.1, "or_greater") var trajectory_preview_seconds := 1.4

@export_group("Stat Limits")
@export var volume_limits := Vector2(10.0, 2000.0)
@export var friction_limits := Vector2(0.0, 1.75)
@export var elasticity_limits := Vector2(0.0, 3.0)
@export var mass_limits := Vector2(10.0, 2000.0)
@export var max_health_limits := Vector2(1.0, 99.0)
@export var shell_threshold_limits := Vector2(0.0, 100000.0)

@export_group("Egg Physics")
@export_range(1.0, 200.0, 1.0, "or_greater") var egg_half_width := 25.0
@export_range(1.0, 200.0, 1.0, "or_greater") var egg_half_height := 33.0
@export_range(0.0, 1000.0, 1.0, "or_greater") var superelastic_min_normal_speed := 8.0
@export_range(1.0, 10000.0, 1.0, "or_greater") var max_linear_speed := 2400.0
@export_range(1.0, 500.0, 1.0, "or_greater") var max_angular_speed := 72.0
@export_range(0.0, 10.0, 0.01, "or_greater") var egg_angular_damp := 1.0
@export_range(0.0, 10.0, 0.01, "or_greater") var egg_linear_damp_base := 0.01
@export_range(0.01, 10.0, 0.01, "or_greater") var egg_min_visual_scale := 0.42
@export_range(0.01, 10.0, 0.01, "or_greater") var egg_max_visual_scale := 3.8
@export_range(0.01, 1000.0, 0.01, "or_greater") var egg_visual_volume_floor := 10.0
@export_range(1.0, 1000.0, 1.0, "or_greater") var mass_points_per_physics_mass := 100.0
@export var recovery_velocity := Vector2(520.0, -40.0)
@export_range(1000.0, 100000.0, 100.0, "or_greater") var world_x_safety_limit := 20000.0
@export_range(1000.0, 100000.0, 100.0, "or_greater") var world_y_safety_limit := 5000.0

@export_group("Obstacle Physics")
@export_range(0.0, 5000.0, 10.0, "or_greater") var obstacle_activation_distance := 1000.0
@export_range(0.0, 1000.0, 1.0, "or_greater") var minimum_gameplay_impulse := 8.0
@export_range(0.0, 10.0, 0.01, "or_greater") var predicted_impulse_multiplier := 0.09
@export_range(1, 60, 1, "or_greater") var contact_release_frames := 2

@export_group("Obstacle Palette")
@export var obstacle_red := Color("ef5b5b")
@export var obstacle_yellow := Color("f2c94c")
@export var obstacle_blue := Color("4f86e8")
@export var obstacle_green := Color("55b96a")

@export_group("Camera")
@export var camera_follow_offset := Vector2(155.0, 130.0)
@export var camera_smoothing_enabled := true
@export_range(0.0, 30.0, 0.1, "or_greater") var camera_smoothing_speed := 6.0


func base_stats() -> Dictionary:
	return {
		"volume": base_volume,
		"friction": base_friction,
		"elasticity": base_elasticity,
		"mass": base_mass,
		"max_health": base_max_health,
		"health": base_max_health,
		"shell_threshold": base_shell_threshold,
	}


func stat_limits() -> Dictionary:
	return {
		"volume": volume_limits,
		"friction": friction_limits,
		"elasticity": elasticity_limits,
		"mass": mass_limits,
		"max_health": max_health_limits,
		"shell_threshold": shell_threshold_limits,
	}


func obstacle_color(kind: StringName) -> Color:
	match kind:
		&"yellow": return obstacle_yellow
		&"blue": return obstacle_blue
		&"green": return obstacle_green
		_: return obstacle_red
