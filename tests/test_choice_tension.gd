extends SceneTree

const CONTEXT_COUNT := 3
const SCREEN_COUNT := 4
const MAX_FRAMES := 3000

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 884422
	var catalog := RelicCatalog.new()
	var distinct_outcomes := 0
	for screen_index in SCREEN_COUNT:
		var screen := _sample_ids(catalog.definitions, rng, 3)
		var context_pool: Array[Dictionary] = []
		for definition in catalog.definitions:
			if String(definition.id) not in screen:
				context_pool.push_back(definition)
		for _context_index in CONTEXT_COUNT:
			var context := _sample_ids(context_pool, rng, 2)
			var outcomes: Array[Dictionary] = []
			for candidate_id in screen:
				var build: Array = context.duplicate()
				build.push_back(candidate_id)
				var distance := await _measure_build(build)
				outcomes.push_back({"id": candidate_id, "distance": distance})
				_check(distance > 2.0, "%s should complete a measurable roll in random context %s but reached %.2f" % [candidate_id, str(context), distance])
			outcomes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) > float(b.distance))
			if float(outcomes[0].distance) - float(outcomes[2].distance) > 0.05:
				distinct_outcomes += 1
			print("CHOICE screen=%d context=%s options=%s distances=%s" % [screen_index, str(context), str(screen), _distance_list(outcomes)])
	_check(distinct_outcomes > 0, "random relic choices should produce at least one measurably distinct physical outcome")
	print("CHOICE_TENSION_SUMMARY distinct=%d" % distinct_outcomes)
	if failures.is_empty():
		print("CHOICE_TENSION_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _sample_ids(pool: Array[Dictionary], rng: RandomNumberGenerator, count: int) -> Array:
	var copy := pool.duplicate()
	var result: Array = []
	while result.size() < count:
		result.push_back(String(copy.pop_at(rng.randi_range(0, copy.size() - 1)).id))
	return result


func _measure_build(relic_ids: Array) -> float:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	game.action_system.set_equipped(["action_001", "action_002", "action_007", "action_015"])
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
	var distance: float = game._furthest_distance_m
	game.queue_free()
	await physics_frame
	return distance


func _distance_list(outcomes: Array[Dictionary]) -> String:
	var values: Array[String] = []
	for outcome in outcomes:
		values.push_back("%s=%.2f" % [outcome.id, float(outcome.distance)])
	return "[" + ",".join(values) + "]"


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
