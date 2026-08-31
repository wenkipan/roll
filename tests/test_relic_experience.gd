extends SceneTree

const MAX_FRAMES := 1500
const BENEFIT_EPSILON_PERCENT := 0.5
const BENEFIT_CASE_PERCENT := 20.0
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
	var non_beneficial := 0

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
		for release_case in release_cases:
			var baseline := await _measure("", release_case)
			var result := await _measure(String(definition.id), release_case)
			results.push_back(result)
			var baseline_distance := float(baseline.distance)
			var uplift := (float(result.distance) / maxf(0.01, baseline_distance) - 1.0) * 100.0
			uplifts.push_back(uplift)
			_check(
				float(result.distance) > 0.5,
				"%s should complete release case %s with a measurable roll" % [definition.id, str(release_case)]
			)
		uplifts.sort()
		var median_uplift := uplifts[uplifts.size() / 2]
		var is_beneficial := uplifts[-1] >= BENEFIT_CASE_PERCENT or median_uplift >= -BENEFIT_EPSILON_PERCENT
		if not is_beneficial:
			non_beneficial += 1
		print("EXPERIENCE_RELIC id=%s distances=%s triggers=%s min=%.1f%% median=%.1f%% max=%.1f%% beneficial=%s" % [
			definition.id,
			_distance_list(results),
			_trigger_list(results),
			uplifts[0],
			median_uplift,
			uplifts[-1],
			str(is_beneficial),
		])

	if relic_filter.is_empty() and group_filter.is_empty() and OS.get_environment("QUICK_EXPERIENCE") != "1":
		_check(non_beneficial <= 8, "most char1 relics should be neutral in a typical case or improve one release by 20%%, but %d did not" % non_beneficial)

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
	game.action_system.set_equipped(["action_001", "action_002", "action_007", "action_015"])
	if not relic_id.is_empty():
		var definition: Dictionary = game.relic_system.catalog.by_id(relic_id)
		if definition.is_empty():
			failures.push_back("missing relic %s" % relic_id)
		else:
			game.relic_system.add_relic(definition)
	game._spawn_placement_egg()
	await process_frame
	await physics_frame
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
