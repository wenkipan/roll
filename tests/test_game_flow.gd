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
	_check(game.phase == GameState.Phase.PLACEMENT, "new game should begin in placement")
	_check(game.egg != null and game.egg.freeze, "placement egg should be a frozen preview")
	_check(game.course.blocks.get_used_cells().size() > 300, "new game should load the grid course")
	_check(game.game_state.shot_number == 1 and game.game_state.shots_per_round == 4, "each round should begin with four shots")
	_check(game.hud._shot_label.text == "第 1 / 4 发", "HUD should show the current shot allowance")
	_check(is_equal_approx(
		game.course.placement_surface_position().y - game.egg.position.y,
		162.0
	), "the slingshot rest should sit 128 pixels above the old placement point")
	_check(game.launch_controller.get_node_or_null("Slingshot") != null, "aiming should show a slingshot at the release point")

	var release_position: Vector2 = game.egg.position
	game.launch_controller._update_aim(release_position + Vector2(-130.0, 130.0))
	_check(absf(game.game_state.launch_angle_degrees - 45.0) < 0.1, "pulling back should aim in the opposite direction")
	_check(game.game_state.launch_power_ratio > 0.70 and game.game_state.launch_power_ratio < 0.72, "pointer distance should set launch power")
	_check(game.egg.position.x < release_position.x and game.egg.position.y > release_position.y, "the pouch and preview egg should follow the backward pull")
	_check("45" in game.hud._angle_label.text and "71" in game.hud._power_label.text, "HUD should mirror angle and power")
	var first_egg: RollBody = game.egg
	game._release_egg()
	await physics_frame
	_check(game.phase == GameState.Phase.ROLLING, "release should enter rolling")
	_check(game.egg.linear_velocity.x > 0.0 and game.egg.linear_velocity.y < 0.0, "release should apply the aimed physical impulse")
	game.event_queue.push(&"impulse", {"direction": &"radial", "amount": 300.0})
	game.event_queue.drain()
	_check(game.egg.linear_velocity.x > 300.0, "queued radial impulses should still affect the egg")

	var latest_distance := [0.0]
	game.event_queue.event_dispatching.connect(func(event: Dictionary) -> void:
		if event.type == &"distance_changed":
			latest_distance[0] = float(event.data.current)
	)
	game.egg.position = release_position + game.course.progress_direction() * 410.0
	game.launch_controller.capture_flight_point()
	game._track_motion(0.016)
	game.event_queue.drain()
	_check(absf(float(latest_distance[0]) - 4.1) < 0.01, "distance should follow the right-down progress axis")

	var persistent_cell: Vector2i = game.course.blocks.top_solid_cell(20)
	if not game.course.blocks.has_cell(persistent_cell):
		persistent_cell = game.course.blocks.breakable_cells()[0]
	game._finish_roll()
	_check(game.launch_controller.previous_trajectory_points().size() >= 2, "the actual path should remain after release")
	_check(game.phase == GameState.Phase.PLACEMENT, "the first shot should return to aiming")
	_check(game.game_state.shot_number == 2, "ending the first shot should advance the shot counter")
	_check(game.eggs.size() == 2 and game.eggs.has(first_egg), "finished eggs should remain during the round")
	_check(first_egg.released and not first_egg.freeze, "a surviving egg should remain a movable rigid body")
	_check(game.egg != first_egg and game.egg.freeze, "the next shot should use a new preview egg")
	_check(not game.game_state.shop_open, "the shop should stay closed before the fourth shot")
	var old_egg_hit: Dictionary = game.course.blocks.payload_for(persistent_cell)
	old_egg_hit.merge({
		"incoming_impulse": 1000.0,
		"normal_impulse": 1000.0,
		"tangent_impulse": 0.0,
		"normal": Vector2.LEFT,
		"tangent": Vector2.DOWN,
	}, true)
	first_egg.contact_sampled.emit(old_egg_hit)
	_check(not game.course.blocks.has_cell(persistent_cell), "a retained egg should still destroy blocks with its own collision source")
	var remaining_cells: int = game.course.blocks.get_used_cells().size()

	for expected_shot in [2, 3, 4]:
		for retained in game.eggs:
			if retained != game.egg:
				retained.linear_velocity = Vector2.ZERO
				retained.sleeping = true
		game._release_egg()
		await physics_frame
		game.egg.position = release_position + game.course.progress_direction() * (500.0 + expected_shot * 80.0)
		game.egg.linear_velocity = Vector2.ZERO
		game._finish_roll()
		if expected_shot < 4:
			_check(game.phase == GameState.Phase.PLACEMENT, "shots two and three should return to aiming")
			_check(game.game_state.shot_number == expected_shot + 1, "shot counter should advance sequentially")

	_check(game.phase == GameState.Phase.SHOP, "ending the fourth shot should open the shop")
	_check(game.eggs.size() == 4, "all four surviving eggs should remain until the round ends")
	_check(game.game_state.shop_open and game.hud._shop_layer.visible, "shop state should reach the HUD")

	var shop_items: Array[Dictionary] = game.game_state.shop_snapshot()
	_check(shop_items.size() == 5, "shop should contain two relics and three actions")
	for item in shop_items:
		game._on_shop_item_selected(String(item.shop_id))
	game._on_shop_continue_requested()
	await process_frame
	await physics_frame
	_check(game.round_number == 2, "leaving the shop should start the next round")
	_check(game.phase == GameState.Phase.PLACEMENT and game.egg.freeze, "next round should spawn a new preview egg")
	_check(game.eggs.size() == 1 and game.game_state.shot_number == 1, "the next round should clear old eggs and reset shots")
	_check(game.launch_controller.previous_trajectory_points().is_empty(), "a new round should clear the previous release path")
	_check(game.course.blocks.get_used_cells().size() == remaining_cells, "next round must preserve destroyed map cells")
	_check(not game.course.blocks.has_cell(persistent_cell), "the destroyed cell must remain absent")
	_check(game.course.progress_direction().x > 0.0 and game.course.progress_direction().y > 0.0, "course progress should point right and down")
	_check(game.course.get_node_or_null("Finish") == null, "the persistent world should not contain a finish marker")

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
