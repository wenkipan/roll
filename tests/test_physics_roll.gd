extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await physics_frame
	game.action_system.set_equipped([])
	game.action_system.begin_run()
	var ramp_angle := rad_to_deg(game.course.placement_rotation())
	_check(absf(ramp_angle - 22.0) < 0.2, "the endless slope should have a 22 degree incline")
	var ramp_normal := Vector2.from_angle(game.course.placement_rotation() - PI / 2.0)
	var resting_position: Vector2 = game.course.placement_position(400.0)
	var pointer_position: Vector2 = resting_position + ramp_normal * 120.0
	_check(
		game.course.placement_from_pointer(pointer_position).distance_to(pointer_position) < 0.1,
		"airborne placement should follow the pointer"
	)
	var maximum_hover: Vector2 = game.course.placement_from_pointer(resting_position + ramp_normal * 300.0)
	_check(
		absf((maximum_hover - resting_position).dot(ramp_normal) - 200.0) < 0.1,
		"airborne placement should be limited to 200 pixels"
	)
	game._release_egg()
	var peak_speed := 0.0
	var frames := 0
	while game.phase == 1 and frames < 1200:
		await physics_frame
		peak_speed = maxf(peak_speed, game.egg.linear_velocity.length())
		frames += 1
	_check(peak_speed > 100.0, "gravity should accelerate the released egg down the slope")
	print("BASELINE distance=%.2f x=%.2f peak=%.2f impact=%.2f breaks=%d frames=%d" % [game._furthest_distance_m, game.egg.position.x, peak_speed, float(game.world_interaction_controller.metrics.max_egg_impact_speed), int(game.world_interaction_controller.metrics.destroyed), frames])
	_check(game._furthest_distance_m > 4.0, "the base egg should roll far enough to reach the obstacle pile")
	_check(game.phase == 2, "the egg without actions should stop naturally and reach its reward within 20 seconds")
	var pile_left_edge := INF
	var pile_right_edge := -INF
	for body in game.obstacle_pile.bodies():
		pile_left_edge = minf(pile_left_edge, body.position.x - body.shape_radius)
		pile_right_edge = maxf(pile_right_edge, body.position.x + body.shape_radius)
	_check(
		game.egg.position.x + game.balance.egg_half_width >= pile_left_edge - 20.0,
		"the roll without actions should reach the visible obstacle pile"
	)
	_check(
		game.egg.position.x < pile_right_edge,
		"the roll without actions should settle within the obstacle pile instead of passing it"
	)
	game.queue_free()
	if failures.is_empty():
		print("PHYSICS_ROLL_TEST_OK distance=%.2f peak_speed=%.2f frames=%d" % [game._furthest_distance_m, peak_speed, frames])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
