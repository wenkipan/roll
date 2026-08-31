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
	_check(int(game._stats.health) == 3 and int(game._stats.max_health) == 3, "egg should start each run at 3/3 health")
	var shell_threshold: float = game.balance.base_shell_threshold
	_check(is_equal_approx(game._effective_shell_threshold(), shell_threshold), "egg should start with the configured shell threshold")
	game._release_egg()
	var platform := StaticBody2D.new()
	var low_hit := {
		"target_body": platform,
		"target_id": platform.get_instance_id(),
		"target_kind": &"platform",
		"position": Vector2.ZERO,
		"normal": Vector2.UP,
		"tangent": Vector2.RIGHT,
		"normal_impulse": shell_threshold,
		"tangent_impulse": 0.0,
		"incoming_impulse": shell_threshold,
	}
	game.event_queue.push(&"collision", low_hit)
	game.event_queue.drain()
	_check(int(game._stats.health) == 3, "impulse equal to shell threshold should not cost life")
	var high_hit := low_hit.duplicate(true)
	high_hit.incoming_impulse = shell_threshold + 0.01
	game.event_queue.push(&"collision", high_hit)
	game.event_queue.drain()
	_check(int(game._stats.health) == 2, "impulse above shell threshold should cost exactly one life")
	game.event_queue.push(&"collision", high_hit)
	game.event_queue.drain()
	_check(int(game._stats.health) == 1, "a separate collision transaction should cost one more life")
	game.event_queue.push(&"collision", high_hit)
	game.event_queue.drain()
	_check(int(game._stats.health) == 0, "third damaging collision should exhaust base life")
	_check(game.phase == GameState.Phase.SHOP and game.game_state.shop_open, "egg death should immediately enter the shop")
	_check(not game.egg.released, "broken egg should stop accepting motion events")

	platform.queue_free()
	game.queue_free()
	await process_frame
	await physics_frame
	if failures.is_empty():
		print("THRESHOLD_LIFE_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
