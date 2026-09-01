extends SceneTree

const MAX_FRAMES_PER_SHOT := 3000

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame

	var completed_shots := 0
	for shot_number in range(1, 5):
		_check(game.phase == GameState.Phase.PLACEMENT, "shot %d should begin in aiming" % shot_number)
		_check(game.game_state.shot_number == shot_number, "shot counter should reach %d" % shot_number)
		game._release_egg()
		var frames := 0
		while game.phase == GameState.Phase.ROLLING and frames < MAX_FRAMES_PER_SHOT:
			await physics_frame
			frames += 1
		_check(frames < MAX_FRAMES_PER_SHOT, "shot %d should resolve within its timeout" % shot_number)
		if frames >= MAX_FRAMES_PER_SHOT:
			break
		completed_shots += 1
		if shot_number < 4:
			_check(game.phase == GameState.Phase.PLACEMENT, "shot %d should lead to the next aim" % shot_number)
		else:
			_check(game.phase == GameState.Phase.SHOP, "the fourth physical shot should open the shop")

	_check(completed_shots == 4, "all four physical shots should complete")
	_check(game._furthest_distance_m > 4.0, "the four-shot round should make forward progress")
	_check(game.eggs.size() >= 1 and game.eggs.size() <= 4, "only surviving eggs should remain at the shop")
	var final_distance: float = game._furthest_distance_m
	var survivors: int = game.eggs.size()

	game.queue_free()
	await physics_frame
	if failures.is_empty():
		print("MULTI_SHOT_PHYSICS_TEST_OK distance=%.2f survivors=%d" % [final_distance, survivors])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
