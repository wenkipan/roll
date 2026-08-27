extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	_check(game.phase == 0, "new game should begin in placement")
	_check(game.egg != null and game.egg.freeze, "placement egg should be a frozen preview")

	game.action_timeline.set_actions([{"id": "test_accelerate", "lane": 0, "start_s": 0.0}])
	game._release_egg()
	await physics_frame
	_check(game.egg.linear_velocity.x > 0.0, "a zero-second timeline action should accelerate the egg on release")
	game.action_timeline.set_actions([])
	game.egg.gravity_scale = 0.0
	game.egg.position = Vector2(150.0, 40.0)
	var elevated_camera_target: Vector2 = game._camera_target()
	_check(elevated_camera_target == Vector2(520.0, 170.0), "camera should keep the high release in the placement framing")
	game.egg.position = Vector2(1000.0, 560.0)
	var ground_camera_target: Vector2 = game._camera_target()
	_check(ground_camera_target == Vector2(1155.0, 690.0), "camera should follow both axes down the endless slope")
	game.egg.linear_velocity = Vector2(100.0, 0.0)
	game._apply_effect({"action": "egg_forward_speed", "amount": 120.0})
	_check(is_equal_approx(game.egg.linear_velocity.x, 220.0), "speed action should add one fixed value")
	game.egg.angular_velocity = 2.0
	game._apply_effect({"action": "egg_angular_speed", "amount": 3.0})
	_check(is_equal_approx(game.egg.angular_velocity, 5.0), "angular action should add one fixed value")
	game._apply_effect({"action": "egg_upward_speed", "amount": 420.0})
	_check(is_equal_approx(game.egg.linear_velocity.y, -420.0), "grounded jump should launch the egg upward")
	game.egg.linear_velocity = Vector2.ZERO
	game.egg.angular_velocity = 0.0
	var latest_distance := [0.0]
	game.hook_bus.hook_emitted.connect(func(event: Dictionary) -> void:
		if event.kind == &"distance":
			latest_distance[0] = float(event.payload.current)
	)
	game.egg.position.x = game._release_x + 410.0
	game._track_motion(0.016)
	_check(is_equal_approx(latest_distance[0], 4.1), "motion should publish cumulative horizontal progress")
	_check(game.phase == 1, "release should enter rolling")
	for frame in 165:
		await physics_frame
	_check(game.phase == 2, "two and a half seconds below the speed threshold should settle the roll")
	_check(game.game_state.reward_open and game.hud._reward_layer.visible, "settlement should open a relic choice")
	_check(game.hud._reward_choices.get_child_count() == 3, "reward should show exactly three cards")
	game.hud.show_rewards(game.relic_system.choices(RandomNumberGenerator.new(), 3))
	_check(game.hud._reward_choices.get_child_count() == 3, "refreshing rewards should replace old cards instead of overlapping them")

	var choice: Dictionary = game.relic_system.catalog.definitions[0]
	game._on_reward_selected(choice)
	await process_frame
	_check(game.round_number == 2, "choosing a relic should start the next round")
	_check(game.relic_system.acquired.size() == 1, "chosen relic should persist in the run")
	_check(game.phase == 0 and game.egg.freeze, "next round should return to slope placement")

	_check(game.course.surface_end_x() > game.course.finish_x(), "the authored surface should extend beyond the finish")
	_check(absf(rad_to_deg(game.course.surface_tangent(400.0).angle()) - 22.0) < 0.2, "placement should retain the 22 degree launch slope")
	_check(absf(rad_to_deg(game.course.surface_tangent(5000.0).angle())) < 0.2, "the authored obstacle course should retain its flat surface")
	_check(is_equal_approx(game.course.finish_x(), 12000.0), "the finish should come from the course scene")

	game.queue_free()
	if failures.is_empty():
		print("GAME_FLOW_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
