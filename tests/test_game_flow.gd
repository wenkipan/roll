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

	game._release_egg()
	game.egg.gravity_scale = 0.0
	game.egg.position = Vector2(150.0, 40.0)
	var elevated_camera_target: Vector2 = game._camera_target()
	_check(elevated_camera_target == Vector2(520.0, 170.0), "camera should keep the high release in the placement framing")
	game.egg.position = Vector2(1000.0, 560.0)
	var ground_camera_target: Vector2 = game._camera_target()
	_check(ground_camera_target == Vector2(1155.0, 690.0), "camera should follow both axes down the endless slope")
	game.egg.linear_velocity = Vector2(100.0, 0.0)
	game._apply_effect({"effect": "multiply_velocity", "factor": 1.20})
	_check(is_equal_approx(game.egg.linear_velocity.x, 120.0), "speed trigger should multiply the current linear velocity")
	game.egg.angular_velocity = 2.0
	game._apply_effect({"effect": "multiply_angular_velocity", "factor": 1.10})
	_check(is_equal_approx(game.egg.angular_velocity, 2.2), "angular speed trigger should multiply the current angular velocity")
	game.egg.grounded = true
	game._apply_effect({"effect": "jump", "amount": 420.0})
	_check(is_equal_approx(game.egg.linear_velocity.y, -420.0), "grounded jump should launch the egg upward")
	game.egg.linear_velocity = Vector2.ZERO
	game.egg.angular_velocity = 0.0
	var timer_steps := [0]
	game.hook_bus.hook_emitted.connect(func(event: Dictionary) -> void:
		if event.kind == &"three_second_step":
			timer_steps[0] += int(event.payload.steps)
	)
	game._track_motion(3.0)
	_check(timer_steps[0] == 1, "rolling for three seconds should publish one timer step")
	_check(game.phase == 1, "release should enter rolling")
	for frame in 135:
		await physics_frame
	_check(game.phase == 2, "two seconds below the speed threshold should settle the roll")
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

	game.course.ensure_surface_to(12000.0)
	_check(game.course._generated_to > 12000.0, "the slope should extend beyond the current roll")
	var collisions: Array[Node] = game.course._course_body.get_children()
	for collision in collisions:
		var segment := collision.shape as SegmentShape2D
		_check(
			absf(rad_to_deg((segment.b - segment.a).angle()) - 22.0) < 0.2,
			"every generated course chunk should continue at the same slope angle"
		)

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
