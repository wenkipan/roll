extends SceneTree

const SEEDS := [701, 1709, 2903, 4099, 6029, 8081]
const PICK_COUNT := 6
const MAX_FRAMES := 3000

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var only_seed := int(OS.get_environment("PROGRESSION_SEED"))
	for seed_value in SEEDS:
		if only_seed != 0 and seed_value != only_seed:
			continue
		var distances := await _run_sequence(seed_value)
		_check(distances.size() >= 2, "seed %d should complete multiple reward rounds" % seed_value)
		for distance in distances:
			_check(float(distance) > 4.0, "seed %d should keep every build physically playable (%.2f m)" % [seed_value, distance])
		print("RANDOM_PROGRESSION seed=%d distances=%s" % [seed_value, _format_distances(distances)])

	if failures.is_empty():
		print("RANDOM_PROGRESSION_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _run_sequence(seed_value: int) -> Array[float]:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	game.balance = (game.balance as GameBalance).duplicate(true)
	game.balance.eggs_per_round = 1
	root.add_child(game)
	await process_frame
	await physics_frame
	game._rng.seed = seed_value
	var chooser := RandomNumberGenerator.new()
	chooser.seed = seed_value * 13 + 5
	var distances: Array[float] = []
	for run_index in PICK_COUNT + 1:
		game.egg.position = game.course.initial_placement_position()
		game._release_egg()
		var frames := 0
		while game.phase == GameState.Phase.ROLLING and frames < MAX_FRAMES:
			await physics_frame
			frames += 1
		distances.push_back(game._furthest_distance_m)
		print("RANDOM_RUN seed=%d run=%d distance=%.2f seconds=%.2f phase=%d x=%.1f y=%.1f generated=%.1f shell=%.0f triggers=%s world=%s" % [
			seed_value,
			run_index,
			game._furthest_distance_m,
			game._roll_seconds,
			game.phase,
			game.egg.position.x,
			game.egg.position.y,
			float(game.course.blocks.get_used_cells().size()),
			game._effective_shell_threshold(),
			str(game.relic_system.trigger_counts()),
			str(game.world_interaction_controller.metrics_snapshot()),
		])
		if run_index == PICK_COUNT:
			break
		var choices: Array[Dictionary] = []
		for item in game.game_state.shop_snapshot():
			if StringName(item.kind) == &"relic":
				choices.push_back(item)
		_check(choices.size() == 2, "every completed run should produce two random relic offers")
		if choices.is_empty():
			break
		var selected: Dictionary = choices[chooser.randi_range(0, choices.size() - 1)]
		print("RANDOM_PICK seed=%d run=%d options=%s selected=%s" % [seed_value, run_index, _choice_ids(choices), selected.shop_id])
		game._on_shop_item_selected(String(selected.shop_id))
		game._on_shop_continue_requested()
		await process_frame
		await physics_frame
	game.queue_free()
	await physics_frame
	return distances


func _format_distances(values: Array[float]) -> String:
	var parts: Array[String] = []
	for value in values:
		parts.push_back("%.2f" % value)
	return "[" + ",".join(parts) + "]"


func _choice_ids(choices: Array[Dictionary]) -> String:
	var ids: Array[String] = []
	for item in choices:
		ids.push_back(String(item.shop_id))
	return "[" + ",".join(ids) + "]"


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
