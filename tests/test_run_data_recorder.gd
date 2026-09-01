extends SceneTree

const MAIN_SCENE := preload("res://scenes/main.tscn")
const RunDataRecorderScript := preload("res://scripts/run_data/run_data_recorder.gd")

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var output_directory := "/tmp/roll_run_data_test_%d" % Time.get_ticks_usec()
	var config := RunDataConfig.normalize({
		"scene": "res://scenes/main.tscn",
		"game_config": "res://config/game_balance.tres",
		"seed": 42,
		"relics": ["relic_001"],
		"placement": {"mode": "course", "hover": 0.0},
		"stop": {"at": 1.0, "when_run_ends": false},
		"capture": {"every_physics_ticks": 1, "ranges": [{"from": 0.0, "to": 1.0}]},
	})
	var game := MAIN_SCENE.instantiate()
	game.random_seed = int(config.seed)
	root.add_child(game)
	await process_frame
	await physics_frame

	game.relic_system.clear_all()
	var recorder: RunDataRecorder = RunDataRecorderScript.new()
	game.add_child(recorder)
	_check(recorder.start_capture(game, config, output_directory, false) == OK, "capture should open")
	game.relic_system.add_relic(game.relic_system.catalog.by_id("relic_001"))
	game._spawn_placement_egg()
	await process_frame
	await physics_frame
	recorder.begin_timeline()
	game._release_egg()
	await physics_frame

	var cell: Vector2i = game.course.blocks.breakable_cells()[0]
	var sample: Dictionary = game.course.blocks.payload_for(cell)
	sample["normal"] = Vector2.LEFT
	sample["tangent"] = Vector2.DOWN
	sample["normal_impulse"] = 1000.0
	sample["tangent_impulse"] = 0.0
	sample["incoming_impulse"] = 1000.0
	game.egg.contact_sampled.emit(sample)
	for _frame in 8:
		await physics_frame
		await process_frame
	recorder.finish_capture("test_complete")

	var manifest := _read_json(output_directory.path_join("manifest.json"))
	var entities := _read_json_lines(output_directory.path_join("entities.jsonl"))
	var frames := _read_json_lines(output_directory.path_join("frames.jsonl"))
	var events := _read_json_lines(output_directory.path_join("events.jsonl"))
	var index := _read_json(output_directory.path_join("index.json"))
	_check(String(manifest.get("status", "")) == "complete", "manifest should be complete")
	_check(int(manifest.get("frame_count", -1)) == frames.size(), "manifest frame count should match")
	_check(int(manifest.get("outcome", {}).get("obstacles", {}).get("initial_count", 0)) == game.course.blocks.initial_breakable_count(), "outcome should summarize the initial breakable map")
	_check(int(manifest.get("outcome", {}).get("obstacles", {}).get("destroyed_count", 0)) >= 1, "outcome should summarize destroyed cells")
	_check(index.get("frames", []).size() == frames.size(), "every frame should have an index entry")
	_check(frames.size() >= 9, "initial state and physics frames should be captured")
	_check(_has_entity_kind(entities, "egg"), "egg metadata should be recorded")
	_check(_has_entity_kind(entities, "block_map"), "block map metadata should be recorded")
	_check(_frame_has_kinds(frames[0], entities, ["egg", "block_map"]), "frames should contain the egg and block map")
	_check(_has_event(events, "event_pushed", "released"), "release event should be recorded")
	_check(_has_event(events, "contact_sampled"), "raw physics contact should be recorded")
	_check(_contact_target_is_entity(events), "contact target should resolve to the block map entity")
	_check(_has_event(events, "obstacle_destroyed"), "cell destruction should be recorded")
	_check(_has_event(events, "event_dispatched", "stat_change"), "relic state changes should be recorded")

	game.queue_free()
	if failures.is_empty():
		print("RUN_DATA_RECORDER_OK path=%s frames=%d entities=%d events=%d" % [
			output_directory, frames.size(), entities.size(), events.size()])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(parsed is Dictionary, "valid JSON object: " + path)
	return parsed if parsed is Dictionary else {}


func _read_json_lines(path: String) -> Array:
	var result: Array = []
	var file := FileAccess.open(path, FileAccess.READ)
	_check(file != null, "can read: " + path)
	if file == null:
		return result
	while not file.eof_reached():
		var line := file.get_line()
		if line.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(line)
		_check(parsed is Dictionary, "valid JSONL row: " + path)
		if parsed is Dictionary:
			result.push_back(parsed)
	file.close()
	return result


func _has_entity_kind(entities: Array, expected_kind: String) -> bool:
	return entities.any(func(entity: Dictionary) -> bool: return String(entity.get("kind", "")) == expected_kind)


func _frame_has_kinds(frame: Dictionary, metadata: Array, expected: Array[String]) -> bool:
	var kind_by_id := {}
	for entity in metadata:
		kind_by_id[String(entity.id)] = String(entity.kind)
	var found := {}
	for entry in frame.get("entities", []):
		found[kind_by_id.get(String(entry.id), "")] = true
	return expected.all(func(kind: String) -> bool: return found.has(kind))


func _has_event(events: Array, expected_kind: String, event_type := "") -> bool:
	for event in events:
		if String(event.get("kind", "")) != expected_kind:
			continue
		var payload: Dictionary = event.get("payload", {})
		var queued: Dictionary = payload.get("event", payload)
		if event_type.is_empty() or String(queued.get("type", "")) == event_type:
			return true
	return false


func _contact_target_is_entity(events: Array) -> bool:
	for event in events:
		if String(event.get("kind", "")) != "contact_sampled":
			continue
		var target: Variant = event.get("payload", {}).get("sample", {}).get("target_body")
		return target is Dictionary and String(target.get("$entity", "")).begins_with("entity_")
	return false


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
