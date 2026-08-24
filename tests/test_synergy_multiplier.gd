extends SceneTree

const MAX_FRAMES := 3000
const DECLARED_BUILDS := [
	["relic_014", "relic_065"],
	["relic_016", "relic_069"],
	["relic_043", "relic_070"],
	["relic_012", "relic_065", "relic_074"],
	["relic_072", "relic_073", "relic_022"],
]

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for build in DECLARED_BUILDS:
		var result := await _measure(build)
		_check(float(result.distance) > 2.0, "build %s should complete a measurable roll" % str(build))
		_check(int(result.acquired) == build.size(), "build %s should acquire every declared relic" % str(build))
		_check(int(result.total_triggers) > 0, "build %s should execute at least one ECA clause" % str(build))
		print("SYNERGY_BUILD relics=%s distance=%.2f triggers=%d" % [str(build), result.distance, result.total_triggers])
	if failures.is_empty():
		print("SYNERGY_MULTIPLIER_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _measure(relic_ids: Array) -> Dictionary:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	for relic_id in relic_ids:
		game.relic_system.add_relic(game.relic_system.catalog.by_id(String(relic_id)))
	game._spawn_placement_egg()
	await process_frame
	await physics_frame
	game.egg.position = game.course.placement_position(300.0)
	game._release_egg()
	var frames := 0
	while game.phase == GameState.Phase.ROLLING and frames < MAX_FRAMES:
		await physics_frame
		frames += 1
	var total_triggers := 0
	for count in game.relic_system.trigger_counts().values():
		total_triggers += int(count)
	var result := {
		"distance": game._furthest_distance_m,
		"acquired": game.relic_system.acquired.size(),
		"total_triggers": total_triggers,
	}
	game.queue_free()
	await physics_frame
	return result


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
