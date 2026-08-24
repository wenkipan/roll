extends SceneTree

const MAX_FRAMES := 1500
const MIN_CASE_UPLIFT_PERCENT := 10.0
const MIN_MEDIAN_UPLIFT_PERCENT := 20.0
const RELEASE_CASES := [
	{"x": 220.0, "hover": 0.0},
	{"x": 300.0, "hover": 0.0},
	{"x": 500.0, "hover": 0.0},
	{"x": 220.0, "hover": 75.0},
	{"x": 300.0, "hover": 75.0},
	{"x": 500.0, "hover": 75.0},
	{"x": 400.0, "hover": 150.0},
]

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var release_cases: Array = RELEASE_CASES
	if OS.get_environment("QUICK_EXPERIENCE") == "1":
		release_cases = [RELEASE_CASES[1]]
	var baseline_results: Array[Dictionary] = []
	for release_case in release_cases:
		baseline_results.push_back(await _measure("", release_case))
	print("EXPERIENCE_BASELINE distances=%s" % _distance_list(baseline_results))

	var catalog := RelicCatalog.new()
	var group_filter := OS.get_environment("RELIC_GROUP")
	var relic_filter := OS.get_environment("RELIC_ID")
	for definition in catalog.definitions:
		if not relic_filter.is_empty() and String(definition.id) != relic_filter:
			continue
		if group_filter == "world" and not definition.get("world", false):
			continue
		if group_filter == "classic" and definition.get("world", false):
			continue
		var results: Array[Dictionary] = []
		var uplifts: Array[float] = []
		for case_index in release_cases.size():
			var result := await _measure(String(definition.id), release_cases[case_index])
			results.push_back(result)
			var baseline_distance := float(baseline_results[case_index].distance)
			var uplift := (float(result.distance) / maxf(0.01, baseline_distance) - 1.0) * 100.0
			uplifts.push_back(uplift)
			_check(
				float(result.distance) > 0.5,
				"%s should complete release case %d with a measurable roll" % [definition.id, case_index]
			)
		uplifts.sort()
		var median_uplift := uplifts[uplifts.size() / 2]
		print("EXPERIENCE_RELIC id=%s distances=%s triggers=%s min=%.1f%% median=%.1f%% max=%.1f%%" % [
			definition.id,
			_distance_list(results),
			_trigger_list(results),
			uplifts[0],
			median_uplift,
			uplifts[-1],
		])

	if failures.is_empty():
		print("RELIC_EXPERIENCE_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _measure(relic_id: String, release_case: Dictionary) -> Dictionary:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	if not relic_id.is_empty():
		var definition: Dictionary = game.relic_system.catalog.by_id(relic_id)
		if definition.is_empty():
			failures.push_back("missing relic %s" % relic_id)
		else:
			game.relic_system.add_relic(definition)
	var release_x := float(release_case.x)
	var hover := float(release_case.hover)
	game.egg.position = game.course.placement_position(release_x) + game.course.surface_normal(release_x) * hover
	game._release_egg()
	var frames := 0
	while game.phase == GameState.Phase.ROLLING and frames < MAX_FRAMES:
		await physics_frame
		frames += 1
	var result := {
		"distance": game._furthest_distance_m,
		"frames": frames,
		"triggers": int(game.relic_system.trigger_counts().get(relic_id, 0)),
	}
	game.queue_free()
	await physics_frame
	return result


func _distance_list(results: Array[Dictionary]) -> String:
	var values: Array[String] = []
	for result in results:
		values.push_back("%.2f" % float(result.distance))
	return "[" + ",".join(values) + "]"


func _trigger_list(results: Array[Dictionary]) -> String:
	var values: Array[String] = []
	for result in results:
		values.push_back(str(int(result.triggers)))
	return "[" + ",".join(values) + "]"


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
