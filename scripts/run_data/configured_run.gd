extends SceneTree

const RunDataConfigScript := preload("res://scripts/run_data/run_data_config.gd")
const RunDataRecorderScript := preload("res://scripts/run_data/run_data_recorder.gd")

var _recorder: RunDataRecorder
var _game: Node
var _released := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var arguments := _arguments()
	var config_path := String(arguments.get("config", OS.get_environment("RUN_DATA_CONFIG")))
	if config_path.is_empty():
		config_path = "res://config/run_data/default_run.json"
	var config := RunDataConfigScript.load_file(config_path)
	if config.is_empty():
		_fail("Cannot load run configuration: " + config_path)
		return
	var output_path := String(arguments.get("out", OS.get_environment("RUN_DATA_OUT")))
	if output_path.is_empty():
		output_path = "user://run_data/run_%d" % int(Time.get_unix_time_from_system())

	var scene := load(String(config.scene)) as PackedScene
	if scene == null:
		_fail("Cannot load game scene: " + String(config.scene))
		return
	_game = scene.instantiate()
	if not _apply_game_configuration(_game, config):
		return
	root.add_child(_game)
	await process_frame
	await physics_frame

	_game.relic_system.clear_all()
	_recorder = RunDataRecorderScript.new()
	_recorder.name = "RunDataRecorder"
	_game.add_child(_recorder)
	var capture_error := _recorder.start_capture(_game, config, output_path, false)
	if capture_error != OK:
		_fail("Cannot start run data capture: %d" % capture_error)
		return
	if not _configure_relics(config.relics):
		_recorder.finish_capture("invalid_relic_configuration")
		_fail("Cannot configure requested relics")
		return

	_game._spawn_placement_egg()
	_apply_base_stats(config.get("base_stats", {}))
	_game.set_process(false)
	await process_frame
	_apply_placement(config.placement)
	_recorder.begin_timeline()

	var inputs: Array = config.inputs
	var next_input := 0
	next_input = _execute_due_inputs(inputs, next_input, 0.0)
	var stop: Dictionary = config.stop
	var reason := "time_limit"
	while _recorder.physics_time < float(stop.at):
		await physics_frame
		await process_frame
		next_input = _execute_due_inputs(inputs, next_input, _recorder.physics_time)
		if bool(stop.when_run_ends) and _released and _game.phase != GameState.Phase.ROLLING:
			reason = "run_ended"
			break
	_recorder.record_external_event("configured_run_stopped", {"reason": reason})
	_recorder.finish_capture(reason)
	var outcome := _recorder.outcome_snapshot()
	var printed_outcome := outcome.duplicate(true)
	printed_outcome.obstacles.erase("entries")
	print("RUN_DATA_OUTCOME " + JSON.stringify(printed_outcome))
	print("RUN_DATA_OK path=%s frames=%d events=%d" % [
		_recorder.output_directory,
		_recorder.frame_count,
		_recorder.event_count,
	])
	_game.queue_free()
	quit(0)


func _apply_game_configuration(game: Node, config: Dictionary) -> bool:
	var source_balance := load(String(config.game_config)) as GameBalance
	if source_balance == null:
		_fail("Cannot load game configuration: " + String(config.game_config))
		return false
	var resolved_balance := source_balance.duplicate(true) as GameBalance
	var known_properties := {}
	for property in resolved_balance.get_property_list():
		known_properties[String(property.name)] = true
	for key in config.balance_overrides:
		if not known_properties.has(String(key)):
			_fail("Unknown game configuration property: " + String(key))
			return false
		resolved_balance.set(StringName(key), config.balance_overrides[key])
	game.set("balance", resolved_balance)
	game.set("random_seed", int(config.seed))
	return true


func _configure_relics(specifications: Array) -> bool:
	for specification in specifications:
		var relic_id := String(specification if specification is String else specification.get("id", ""))
		var definition: Dictionary = _game.relic_system.catalog.by_id(relic_id)
		if definition.is_empty():
			push_error("Unknown relic in run configuration: " + relic_id)
			return false
		if specification is Dictionary:
			var effect_patch: Dictionary = specification.get("effect", {})
			if not effect_patch.is_empty():
				definition.effect.merge(effect_patch, true)
		_game.relic_system.add_relic(definition)
	return true


func _apply_base_stats(overrides: Dictionary) -> void:
	if overrides.is_empty():
		return
	for key in overrides:
		if not _game._stats.has(key):
			push_warning("Unknown base stat override: " + String(key))
			continue
		_game._stats[key] = float(overrides[key])
	_game._stats.health = float(_game._stats.max_health)
	_game._apply_body_stats()


func _apply_placement(placement: Dictionary) -> void:
	if String(placement.mode) == "global":
		_game.egg.global_position = Vector2(float(placement.x), float(placement.y))
	else:
		_game.egg.position = _game.course.initial_placement_position() \
			+ Vector2.UP * float(placement.hover)
	_game.egg.rotation = _game.course.placement_rotation()


func _execute_due_inputs(inputs: Array, start_index: int, at_time: float) -> int:
	var index := start_index
	while index < inputs.size() and float(inputs[index].at) <= at_time + 0.000001:
		var input: Dictionary = inputs[index]
		_recorder.record_external_event("configured_input", input)
		match StringName(input.get("type", "")):
			&"release":
				if _game.phase == GameState.Phase.PLACEMENT:
					_game.launch_controller.set_aim(
						float(input.get("angle_degrees", _game.game_state.launch_angle_degrees)),
						float(input.get("power_ratio", _game.game_state.launch_power_ratio))
					)
					_game._release_egg()
					_released = true
			_:
				push_warning("Unsupported configured input: " + String(input.get("type", "")))
		index += 1
	return index


func _arguments() -> Dictionary:
	var result := {}
	var arguments := OS.get_cmdline_user_args()
	var index := 0
	while index < arguments.size():
		var argument := String(arguments[index])
		if argument in ["--config", "--out"] and index + 1 < arguments.size():
			result[argument.trim_prefix("--")] = arguments[index + 1]
			index += 2
		else:
			index += 1
	return result


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
