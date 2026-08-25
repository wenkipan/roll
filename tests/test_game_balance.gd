extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var balance := load("res://config/game_balance.tres") as GameBalance
	_check(balance != null, "the shared game balance resource should load")
	if balance != null:
		var stats := balance.base_stats()
		var limits := balance.stat_limits()
		for stat in limits:
			var range: Vector2 = limits[stat]
			_check(range.x <= range.y, "%s limits should be ordered" % stat)
			_check(float(stats[stat]) >= range.x and float(stats[stat]) <= range.y, "%s base value should be inside its limits" % stat)
		_check(balance.gameplay_impulse_scale > 0.0, "collision impulse scale should be positive")
		_check(balance.stop_hold_seconds > 0.0, "settle hold time should be positive")
		_check(balance.pixels_per_meter > 0.0, "distance conversion should be positive")

	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await physics_frame
	_check(game.balance == balance, "the main scene should reference the shared balance resource")
	_check(is_equal_approx(game.egg.angular_damp, balance.egg_angular_damp), "the egg should use configured angular damping")
	var obstacle := game.obstacle_pile.bodies()[0] as ObstacleBody
	_check(obstacle.balance == balance, "authored obstacles should receive the shared balance resource")
	_check(is_equal_approx(obstacle.physics_material_override.friction, balance.obstacle_friction), "obstacles should use configured friction")

	game.queue_free()
	await physics_frame
	if failures.is_empty():
		print("GAME_BALANCE_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
