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
	_check(game.action_system.actions().is_empty(), "the first run should begin without actions")

	game._release_egg()
	game.event_queue.push(&"impulse", {"direction": &"radial", "amount": 300.0})
	game.event_queue.drain()
	await physics_frame
	_check(game.egg.linear_velocity.x > 0.0, "a queued impulse should affect the egg through the event queue")
	game.egg.gravity_scale = 0.0
	game.egg.position = Vector2(150.0, 40.0)
	var elevated_camera_target: Vector2 = game._camera_target()
	_check(elevated_camera_target == Vector2(520.0, 170.0), "camera should keep the high release in the placement framing")
	game.egg.position = Vector2(1000.0, 560.0)
	var ground_camera_target: Vector2 = game._camera_target()
	_check(ground_camera_target == Vector2(1155.0, 690.0), "camera should follow both axes down the endless slope")
	game.egg.linear_velocity = Vector2(100.0, 0.0)
	game.event_queue.push(&"forward_speed_change", {"amount": 120.0})
	game.event_queue.drain()
	_check(is_equal_approx(game.egg.linear_velocity.x, 220.0), "speed action should add one fixed value")
	game.egg.angular_velocity = 2.0
	game.event_queue.push(&"angular_speed_change", {"amount": 3.0})
	game.event_queue.drain()
	_check(is_equal_approx(game.egg.angular_velocity, 5.0), "angular action should add one fixed value")
	game.event_queue.push(&"upward_speed_change", {"amount": 420.0})
	game.event_queue.drain()
	_check(is_equal_approx(game.egg.linear_velocity.y, -420.0), "grounded jump should launch the egg upward")
	game.egg.linear_velocity = Vector2.ZERO
	game.egg.angular_velocity = 0.0
	var latest_distance := [0.0]
	game.event_queue.event_dispatching.connect(func(event: Dictionary) -> void:
		if event.type == &"distance_changed":
			latest_distance[0] = float(event.data.current)
	)
	game.egg.position.x = game._release_x + 410.0
	game._track_motion(0.016)
	game.event_queue.drain()
	_check(is_equal_approx(latest_distance[0], 4.1), "motion should publish cumulative horizontal progress")
	_check(game.phase == 1, "release should enter rolling")
	for frame in 165:
		await physics_frame
	_check(game.phase == GameState.Phase.SHOP, "two and a half seconds below the speed threshold should settle the roll")
	_check(game.game_state.shop_open and game.hud._shop_layer.visible, "settlement should open the shop")
	_check(game.hud._shop_relic_choices.get_child_count() == 2, "the shop should show exactly two relics")
	_check(game.hud._shop_action_choices.get_child_count() == 3, "the shop should show exactly three actions")
	var shop_items: Array[Dictionary] = game.game_state.shop_snapshot()
	for item in shop_items:
		game._on_shop_item_selected(String(item.shop_id))
	_check(game.relic_system.acquired.size() == 2, "both free relics may be taken in one shop")
	_check(game.action_system.loadout_snapshot().backpack.size() == 3, "all three free actions should enter the backpack")
	game._on_shop_item_selected(String(shop_items[0].shop_id))
	_check(game.relic_system.acquired.size() == 2, "a shop item can only be claimed once")
	game._on_shop_continue_requested()
	await process_frame
	_check(game.round_number == 2, "leaving the shop should start the next round")
	_check(not game.game_state.shop_open, "the shop should close for placement")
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
