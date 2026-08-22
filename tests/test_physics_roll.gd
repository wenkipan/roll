extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await physics_frame
	game._release_egg()
	var peak_speed := 0.0
	var frames := 0
	while game.phase == 1 and frames < 1200:
		await physics_frame
		peak_speed = maxf(peak_speed, game.egg.linear_velocity.length())
		frames += 1
	_check(peak_speed > 100.0, "gravity should accelerate the released egg down the slope")
	_check(game._furthest_distance_m > 1.0, "the base egg should roll at least one meter")
	_check(game.phase == 2, "the base egg should stop naturally and reach its reward within 20 seconds")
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
