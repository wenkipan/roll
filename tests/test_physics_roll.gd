extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	game.balance = (game.balance as GameBalance).duplicate(true)
	game.balance.eggs_per_round = 1
	root.add_child(game)
	await physics_frame
	await physics_frame

	_check(game.course.placement_rotation() == 0.0, "grid course should release the egg horizontally")
	_check(game.egg.position.distance_to(game.course.initial_placement_position()) < 0.1, "egg should use the fixed map start")
	var cell_count_before: int = game.course.blocks.get_used_cells().size()
	var released_egg: RollBody = game.egg
	var predicted_samples: Array[Dictionary] = []
	released_egg.contact_sampled.connect(func(sample: Dictionary) -> void:
		if bool(sample.get("estimated", false)):
			predicted_samples.push_back(sample)
	)
	game._release_egg()
	var peak_speed := 0.0
	var peak_progress := 0.0
	var frames := 0
	while game.phase == GameState.Phase.ROLLING and frames < 1200:
		await physics_frame
		if is_instance_valid(released_egg):
			peak_speed = maxf(peak_speed, released_egg.linear_velocity.length())
			peak_progress = maxf(peak_progress, game.course.progress_from(game._release_position, released_egg.position))
		frames += 1

	var hits := int(game.world_interaction_controller.metrics.egg_hits)
	var destroyed: int = game.course.blocks.destroyed_count()
	_check(peak_speed > 500.0, "release impulse should produce meaningful physical speed")
	_check(peak_progress > 300.0, "base egg should advance into the grid course")
	_check(hits > 0, "base egg should collide with at least one map block")
	_check(destroyed > 0, "base egg should destroy at least one block using impact impulse")
	_check(not predicted_samples.is_empty(), "fast block impacts should be detected before the solver")
	if not predicted_samples.is_empty():
		var predicted := predicted_samples[0]
		var expected_impulse: float = float(predicted.physics_mass) * float(predicted.relative_speed) \
			* game.balance.predicted_impulse_multiplier
		_check(is_equal_approx(float(predicted.incoming_impulse), expected_impulse), "predicted impulse should use mass times relative speed")
	_check(game.course.blocks.get_used_cells().size() == cell_count_before - destroyed, "each destruction should remove one cell")
	_check(game.phase == GameState.Phase.SHOP, "base egg should eventually settle into the reward phase")

	game.queue_free()
	if failures.is_empty():
		print("PHYSICS_ROLL_TEST_OK progress=%.1f peak=%.1f hits=%d destroyed=%d frames=%d" % [
			peak_progress,
			peak_speed,
			hits,
			destroyed,
			frames,
		])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
