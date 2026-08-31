extends SceneTree

const MAIN_SCENE := preload("res://scenes/main.tscn")
const RunDataRecorderScript := preload("res://scripts/run_data/run_data_recorder.gd")

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var output_directory := "/tmp/roll_run_data_test_%d" % Time.get_ticks_usec()
	var config := RunDataConfig.normalize({
		"scene": "res://scenes/main.tscn",
		"game_config": "res://config/game_balance.tres",
		"seed": 42,
		"relics": ["relic_001"],
		"placement": {"mode": "course", "x": 300.0, "hover": 0.0},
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
	_check(recorder.start_capture(game, config, output_directory, false) == OK, "capture opens")
	var definition: Dictionary = game.relic_system.catalog.by_id("relic_001")
	_check(not definition.is_empty(), "configured relic exists")
	game.relic_system.add_relic(definition)
	game._spawn_placement_egg()
	game.set_process(false)
	await process_frame
	var x := float(config.placement.x)
	game.egg.position = game.course.placement_position(x)
	recorder.begin_timeline()
	var first_obstacle: ObstacleBody = game.obstacle_pile.bodies()[0]
	var first_obstacle_initial_position := first_obstacle.global_position
	game.egg.contact_sampled.emit({
		"target_body": first_obstacle,
		"target_id": first_obstacle.get_instance_id(),
		"target_kind": &"obstacle",
		"position": first_obstacle.global_position,
		"normal": Vector2.LEFT,
		"incoming_impulse": 12.5,
	})
	game._release_egg()
	for _frame in 8:
		await physics_frame
		await process_frame
	first_obstacle.global_position = first_obstacle_initial_position + Vector2(150.0, 0.0)
	recorder.finish_capture("test_complete")

	var manifest := _read_json(output_directory.path_join("manifest.json"))
	var entities := _read_json_lines(output_directory.path_join("entities.jsonl"))
	var frames := _read_json_lines(output_directory.path_join("frames.jsonl"))
	var events := _read_json_lines(output_directory.path_join("events.jsonl"))
	var index := _read_json(output_directory.path_join("index.json"))
	_check(String(manifest.get("status", "")) == "complete", "manifest is complete")
	_check(int(manifest.get("format_version", 0)) == 1, "format version is recorded")
	_check(int(manifest.get("frame_count", -1)) == frames.size(), "manifest frame count matches file")
	_check(int(manifest.get("outcome", {}).get("obstacles", {}).get("initial_count", 0)) == 64, "outcome summarizes every authored obstacle")
	_check(String(manifest.get("outcome", {}).get("obstacles", {}).get("first", {}).get("name", "")) == "Obstacle001", "outcome identifies the first obstacle")
	_check(is_equal_approx(float(manifest.get("outcome", {}).get("obstacles", {}).get("first", {}).get("max_egg_impulse", 0.0)), 12.5), "outcome includes raw egg impact data")
	_check(manifest.get("outcome", {}).get("obstacles", {}).get("first", {}).has("egg_passed"), "outcome records whether the egg passed the first obstacle")
	_check(bool(manifest.get("outcome", {}).get("run", {}).get("success", false)), "a 150px first-obstacle push meets the hard success result")
	_check("first_obstacle_pushed_150px" in manifest.get("outcome", {}).get("run", {}).get("success_reasons", []), "outcome explains the 150px push success")
	_check(index.get("frames", []).size() == frames.size(), "every frame has an index entry")
	_check(frames.size() >= 9, "initial state and every physics frame are captured")
	_check(_ticks_are_contiguous(frames), "captured physics ticks are contiguous")
	_check(_has_entity_kind(entities, "egg"), "egg metadata is recorded")
	_check(_has_entity_kind(entities, "obstacle"), "obstacle metadata is recorded")
	_check(_has_entity_kind(entities, "platform"), "platform metadata is recorded")
	_check(_frame_has_all_kinds(frames[0], entities), "frame contains egg, obstacles and platform")
	_check(is_equal_approx(float(frames[0].game.stats.volume), 150.0), "resolved relic state is captured")
	_check(_has_event(events, "event_pushed", "released"), "release event is recorded")
	_check(_has_event(events, "contact_sampled"), "raw physics contact is recorded")
	_check(_contact_target_is_entity(events), "contact object reference resolves to stable entity id")
	_check(_has_event(events, "event_pushed", "stat_change"), "relic event enqueue is recorded")
	_check(_has_event(events, "event_dispatching", "stat_change"), "event dispatch is recorded")
	_check(_has_event(events, "event_dispatched", "stat_change"), "event completion is recorded")
	_check(is_equal_approx(_event_stat(events, "event_pushed", "stat_change", "volume"), 100.0), "event pre-state is recorded")
	_check(is_equal_approx(_event_stat(events, "event_dispatched", "stat_change", "volume"), 150.0), "event post-state is recorded")

	game.queue_free()
	if _failures == 0:
		print("RUN_DATA_RECORDER_OK path=%s frames=%d entities=%d events=%d" % [
			output_directory, frames.size(), entities.size(), events.size()])
		quit(0)
	else:
		push_error("Run data recorder test failed: %d" % _failures)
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


func _ticks_are_contiguous(frames: Array) -> bool:
	for index in frames.size():
		if int(frames[index].tick) != index:
			return false
	return true


func _has_entity_kind(entities: Array, expected_kind: String) -> bool:
	for entity in entities:
		if String(entity.get("kind", "")) == expected_kind:
			return true
	return false


func _frame_has_all_kinds(frame: Dictionary, metadata: Array) -> bool:
	var kind_by_id := {}
	for entity in metadata:
		kind_by_id[String(entity.id)] = String(entity.kind)
	var found := {}
	for entry in frame.get("entities", []):
		found[kind_by_id.get(String(entry.id), "")] = true
	return found.has("egg") and found.has("obstacle") and found.has("platform")


func _has_event(events: Array, expected_kind: String, hook_kind := "") -> bool:
	for event in events:
		if String(event.get("kind", "")) != expected_kind:
			continue
		var payload: Dictionary = event.get("payload", {})
		var queued: Dictionary = payload.get("event", payload)
		if hook_kind.is_empty() or String(queued.get("type", "")) == hook_kind:
			return true
	return false


func _contact_target_is_entity(events: Array) -> bool:
	for event in events:
		if String(event.get("kind", "")) != "contact_sampled":
			continue
		var target: Variant = event.get("payload", {}).get("sample", {}).get("target_body")
		return target is Dictionary and String(target.get("$entity", "")).begins_with("entity_")
	return false


func _event_stat(events: Array, expected_kind: String, event_type: String, stat: String) -> float:
	for event in events:
		if String(event.get("kind", "")) != expected_kind:
			continue
		var payload: Dictionary = event.get("payload", {})
		if String(payload.get("event", {}).get("type", "")) == event_type:
			return float(payload.get("game_state", {}).get("stats", {}).get(stat, -1.0))
	return -1.0


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("FAIL: " + message)
