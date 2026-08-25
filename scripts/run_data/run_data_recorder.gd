class_name RunDataRecorder
extends Node

signal frame_captured(tick: int, physics_time: float)
signal capture_finished(output_directory: String)

const FORMAT_VERSION := 1
const MANIFEST_FILE := "manifest.json"
const ENTITIES_FILE := "entities.jsonl"
const FRAMES_FILE := "frames.jsonl"
const EVENTS_FILE := "events.jsonl"
const INDEX_FILE := "index.json"
const PUSH_DISTANCE_EPSILON := 1.0
const SIGNIFICANT_PUSH_DISTANCE := 150.0
const SUCCESS_ROLL_DISTANCE_M := 9.0

var output_directory: String:
	get: return _output_directory
var current_tick: int:
	get: return _current_tick()
var physics_time: float:
	get: return float(_current_tick()) / _physics_ticks_per_second()
var frame_count: int:
	get: return _frame_count
var event_count: int:
	get: return _event_sequence

var _game: Node
var _config: Dictionary = {}
var _output_directory := ""
var _codec: RunDataCodec
var _entities_file: FileAccess
var _frames_file: FileAccess
var _events_file: FileAccess
var _entity_by_instance: Dictionary = {}
var _node_by_entity: Dictionary = {}
var _frame_index: Array = []
var _obstacle_outcomes: Dictionary = {}
var _next_entity_number := 1
var _event_sequence := 0
var _frame_count := 0
var _engine_start_tick := 0
var _timeline_started := false
var _capture_open := false
var _last_captured_tick := -1


func _ready() -> void:
	process_physics_priority = 100000
	set_physics_process(false)


func start_capture(game: Node, config: Dictionary, requested_output_directory: String, begin_immediately := true) -> Error:
	if _capture_open:
		return ERR_ALREADY_IN_USE
	_game = game
	_config = RunDataConfig.normalize(config)
	_output_directory = _absolute_output_path(requested_output_directory)
	var directory_error := DirAccess.make_dir_recursive_absolute(_output_directory)
	if directory_error != OK:
		push_error("Cannot create run data directory: %s (%d)" % [_output_directory, directory_error])
		return directory_error
	_entities_file = FileAccess.open(_output_directory.path_join(ENTITIES_FILE), FileAccess.WRITE)
	_frames_file = FileAccess.open(_output_directory.path_join(FRAMES_FILE), FileAccess.WRITE)
	_events_file = FileAccess.open(_output_directory.path_join(EVENTS_FILE), FileAccess.WRITE)
	if _entities_file == null or _frames_file == null or _events_file == null:
		push_error("Cannot open run data files in " + _output_directory)
		_close_streams()
		return FileAccess.get_open_error()
	_codec = RunDataCodec.new(Callable(self, "_entity_reference"))
	_capture_open = true
	_connect_game_events()
	_record_event("capture_opened", {"config": _config})
	_write_manifest("preparing", "")
	if begin_immediately:
		begin_timeline()
	return OK


func begin_timeline() -> void:
	if not _capture_open or _timeline_started:
		return
	_engine_start_tick = Engine.get_physics_frames()
	_timeline_started = true
	_refresh_entities()
	_record_event("timeline_started", {})
	_capture_frame("initial")
	set_physics_process(true)


func record_external_event(kind: String, payload: Dictionary = {}) -> void:
	_record_event(kind, payload)


func outcome_snapshot() -> Dictionary:
	var obstacles: Array = []
	var destroyed_count := 0
	var moved_count := 0
	var significant_push_count := 0
	var affected_count := 0
	var maximum_displacement := 0.0
	var maximum_egg_impulse := 0.0
	var first_obstacle: Dictionary = {}
	for entity_id in _obstacle_outcomes:
		var tracked: Dictionary = _obstacle_outcomes[entity_id]
		var initial_position: Vector2 = tracked.initial_position
		var latest_position: Vector2 = tracked.latest_position
		var displacement := initial_position.distance_to(latest_position)
		var destroyed := bool(tracked.destroyed)
		var max_impulse := float(tracked.max_egg_impulse)
		var row := {
			"entity_id": entity_id,
			"name": tracked.name,
			"band_index": tracked.band_index,
			"initial_position": initial_position,
			"latest_position": latest_position,
			"displacement": displacement,
			"max_egg_impulse": max_impulse,
			"destroyed": destroyed,
			"shape_radius": float(tracked.shape_radius),
		}
		obstacles.push_back(row)
		if destroyed:
			destroyed_count += 1
		if displacement >= PUSH_DISTANCE_EPSILON:
			moved_count += 1
		if displacement >= SIGNIFICANT_PUSH_DISTANCE:
			significant_push_count += 1
		if destroyed or displacement >= SIGNIFICANT_PUSH_DISTANCE:
			affected_count += 1
		maximum_displacement = maxf(maximum_displacement, displacement)
		maximum_egg_impulse = maxf(maximum_egg_impulse, max_impulse)
		if first_obstacle.is_empty() \
				or int(row.band_index) < int(first_obstacle.band_index) \
				or (int(row.band_index) == int(first_obstacle.band_index) \
				and initial_position.x < (first_obstacle.initial_position as Vector2).x):
			first_obstacle = row
	obstacles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.band_index) != int(b.band_index):
			return int(a.band_index) < int(b.band_index)
		return (a.initial_position as Vector2).x < (b.initial_position as Vector2).x
	)
	var run := {
		"success": false,
		"success_reasons": [],
	}
	if is_instance_valid(_game):
		run = {
			"phase": int(_game.get("phase")),
			"roll_seconds": float(_game.get("_roll_seconds")),
			"distance_m": float(_game.get("_furthest_distance_m")),
			"relic_trigger_counts": _game.relic_system.trigger_counts(),
			"success": false,
			"success_reasons": [],
		}
	var egg_passed := _egg_passed_obstacle(first_obstacle)
	if not first_obstacle.is_empty():
		first_obstacle["egg_passed"] = egg_passed
	var success_reasons: Array[String] = []
	if not first_obstacle.is_empty() and bool(first_obstacle.destroyed):
		success_reasons.push_back("first_obstacle_destroyed")
	if not first_obstacle.is_empty() and float(first_obstacle.displacement) >= SIGNIFICANT_PUSH_DISTANCE:
		success_reasons.push_back("first_obstacle_pushed_150px")
	if float(run.get("distance_m", 0.0)) >= SUCCESS_ROLL_DISTANCE_M:
		success_reasons.push_back("rolled_9m")
	if egg_passed:
		success_reasons.push_back("egg_passed_first_obstacle")
	run["success"] = not success_reasons.is_empty()
	run["success_reasons"] = success_reasons
	return {
		"run": run,
		"obstacles": {
			"initial_count": obstacles.size(),
			"destroyed_count": destroyed_count,
			"moved_count": moved_count,
			"significant_push_count": significant_push_count,
			"affected_count": affected_count,
			"maximum_displacement": maximum_displacement,
			"maximum_egg_impulse": maximum_egg_impulse,
			"first": first_obstacle,
			"entries": obstacles,
		},
	}


func finish_capture(reason := "completed") -> void:
	if not _capture_open:
		return
	if _timeline_started:
		_refresh_entities()
		if _last_captured_tick != _current_tick() and _is_in_capture_range(physics_time):
			_capture_frame("final")
	_record_event("capture_finished", {"reason": reason})
	_write_index()
	_write_manifest("complete", reason)
	_close_streams()
	_capture_open = false
	set_physics_process(false)
	capture_finished.emit(_output_directory)


func _exit_tree() -> void:
	if _capture_open:
		finish_capture("recorder_removed")


func _physics_process(_delta: float) -> void:
	if not _capture_open or not _timeline_started:
		return
	_refresh_entities()
	var tick := _current_tick()
	var every := int(_config.capture.every_physics_ticks)
	if tick % every == 0 and _is_in_capture_range(physics_time):
		_capture_frame("physics")


func _capture_frame(label: String) -> void:
	var tick := _current_tick()
	if tick == _last_captured_tick:
		return
	var entity_states: Array = []
	var entity_ids: Array = _node_by_entity.keys()
	entity_ids.sort()
	for entity_id in entity_ids:
		var node: Variant = _node_by_entity[entity_id]
		if not node is CollisionObject2D or not is_instance_valid(node):
			continue
		entity_states.push_back({
			"id": entity_id,
			"state": RunDataEntity.frame_state(node, _codec),
		})
	var frame := {
		"frame": _frame_count,
		"tick": tick,
		"engine_tick": Engine.get_physics_frames(),
		"physics_time": physics_time,
		"label": label,
		"game": _game_snapshot(),
		"entities": entity_states,
	}
	var offset := _frames_file.get_position()
	_frames_file.store_line(JSON.stringify(_codec.encode(frame)))
	_frames_file.flush()
	_frame_index.push_back({"tick": tick, "physics_time": physics_time, "offset": offset})
	_frame_count += 1
	_last_captured_tick = tick
	frame_captured.emit(tick, physics_time)


func _refresh_entities() -> void:
	if not is_instance_valid(_game):
		return
	var found: Dictionary = {}
	var nodes: Array[CollisionObject2D] = []
	_collect_collision_objects(_game, nodes)
	for node in nodes:
		var instance_id := node.get_instance_id()
		found[instance_id] = true
		_register_entity(node)
		var entity_id: String = _entity_by_instance[node.get_instance_id()]
		_update_obstacle_outcome(entity_id, node)
	for instance_id in _entity_by_instance.keys():
		if found.has(instance_id):
			continue
		var entity_id: String = _entity_by_instance[instance_id]
		_record_event("entity_despawned", {"entity_id": entity_id})
		_entity_by_instance.erase(instance_id)
		_node_by_entity.erase(entity_id)


func _collect_collision_objects(node: Node, result: Array[CollisionObject2D]) -> void:
	if node is CollisionObject2D:
		if not node is Area2D or bool(_config.capture.include_areas):
			result.push_back(node)
	for child in node.get_children():
		_collect_collision_objects(child, result)


func _register_entity(node: CollisionObject2D) -> String:
	var instance_id := node.get_instance_id()
	if _entity_by_instance.has(instance_id):
		return String(_entity_by_instance[instance_id])
	var entity_id := "entity_%04d" % _next_entity_number
	_next_entity_number += 1
	_entity_by_instance[instance_id] = entity_id
	_node_by_entity[entity_id] = node
	var metadata := RunDataEntity.metadata(node, _codec)
	metadata["id"] = entity_id
	metadata["spawn_tick"] = _current_tick()
	metadata["spawn_physics_time"] = physics_time
	_entities_file.store_line(JSON.stringify(_codec.encode(metadata)))
	_entities_file.flush()
	_record_event("entity_spawned", {
		"entity_id": entity_id,
		"kind": metadata.kind,
		"node_path": metadata.node_path,
	})
	if node is ObstacleBody:
		var obstacle := node as ObstacleBody
		_obstacle_outcomes[entity_id] = {
			"name": obstacle.name,
			"band_index": obstacle.band_index,
			"initial_position": obstacle.global_position,
			"latest_position": obstacle.global_position,
			"max_egg_impulse": 0.0,
			"destroyed": obstacle.destroyed,
			"shape_radius": obstacle.shape_radius,
		}
	_connect_contact_signal(node, entity_id)
	return entity_id


func _entity_reference(node: Node) -> String:
	if not node is CollisionObject2D or not is_instance_valid(node):
		return ""
	if node is Area2D and not bool(_config.capture.include_areas):
		return ""
	if not is_instance_valid(_game) or (node != _game and not _game.is_ancestor_of(node)):
		return ""
	return _register_entity(node)


func _connect_contact_signal(node: CollisionObject2D, entity_id: String) -> void:
	if not node.has_signal("contact_sampled"):
		return
	var callback := Callable(self, "_on_contact_sampled").bind(entity_id)
	if not node.is_connected("contact_sampled", callback):
		node.connect("contact_sampled", callback)


func _connect_game_events() -> void:
	_connect_signal(_game.get("hook_bus"), "hook_emitted", Callable(self, "_on_hook_emitted"))
	var effect_queue: Variant = _game.get("effect_queue")
	_connect_signal(effect_queue, "effect_enqueued", Callable(self, "_on_effect_enqueued"))
	_connect_signal(effect_queue, "effect_applying", Callable(self, "_on_effect_applying"))
	_connect_signal(effect_queue, "effect_applied", Callable(self, "_on_effect_applied"))
	var game_state: Variant = _game.get("game_state")
	_connect_signal(game_state, "round_state_changed", Callable(self, "_on_round_state_changed"))
	_connect_signal(game_state, "rewards_changed", Callable(self, "_on_rewards_changed"))
	var relic_system: Variant = _game.get("relic_system")
	_connect_signal(relic_system, "inventory_changed", Callable(self, "_on_inventory_changed"))
	var world_controller: Variant = _game.get("world_interaction_controller")
	_connect_signal(world_controller, "egg_collision", Callable(self, "_on_egg_collision"))
	_connect_signal(world_controller, "obstacle_destroyed", Callable(self, "_on_obstacle_destroyed"))


func _connect_signal(source: Variant, signal_name: StringName, callback: Callable) -> void:
	if not source is Object or not is_instance_valid(source) or not source.has_signal(signal_name):
		return
	if not source.is_connected(signal_name, callback):
		source.connect(signal_name, callback)


func _record_event(kind: String, payload: Dictionary) -> void:
	if not _capture_open or _events_file == null:
		return
	var encoded_payload: Variant = _codec.encode(payload)
	_event_sequence += 1
	var event := {
		"sequence": _event_sequence,
		"tick": _current_tick(),
		"engine_tick": Engine.get_physics_frames(),
		"physics_time": physics_time,
		"kind": kind,
		"payload": encoded_payload,
	}
	_events_file.store_line(JSON.stringify(event))
	_events_file.flush()


func _on_contact_sampled(sample: Dictionary, source_entity_id: String) -> void:
	var source: Variant = _node_by_entity.get(source_entity_id)
	var target := sample.get("target_body") as ObstacleBody
	if source is RollBody and target != null:
		var target_entity_id := _entity_reference(target)
		_update_obstacle_outcome(target_entity_id, target)
		var tracked: Dictionary = _obstacle_outcomes[target_entity_id]
		tracked.max_egg_impulse = maxf(
			float(tracked.max_egg_impulse),
			float(sample.get("incoming_impulse", 0.0))
		)
	_record_event("contact_sampled", {"source_entity_id": source_entity_id, "sample": sample})


func _on_hook_emitted(event: Dictionary) -> void:
	_record_event("hook_emitted", event)


func _on_effect_enqueued(effect: Dictionary) -> void:
	_record_event("effect_enqueued", _effect_event_payload(effect))


func _on_effect_applying(effect: Dictionary) -> void:
	_record_event("effect_applying", _effect_event_payload(effect))


func _on_effect_applied(effect: Dictionary) -> void:
	_record_event("effect_applied", _effect_event_payload(effect))


func _effect_event_payload(effect: Dictionary) -> Dictionary:
	var payload := effect.duplicate(true)
	payload["game_state"] = _game_snapshot()
	var target: Variant = effect.get("target_body")
	if target is CollisionObject2D and is_instance_valid(target):
		payload["target_state"] = RunDataEntity.frame_state(target, _codec)
	return payload


func _on_round_state_changed(round_number: int, phase: int) -> void:
	_record_event("phase_changed", {"round_number": round_number, "phase": phase})


func _on_rewards_changed(choices: Array, is_open: bool) -> void:
	_record_event("rewards_changed", {"choices": choices, "is_open": is_open})


func _on_inventory_changed(instances: Array, changed_relic_id: String) -> void:
	_record_event("inventory_changed", {"instances": instances, "changed_relic_id": changed_relic_id})


func _on_egg_collision(sample: Dictionary) -> void:
	_record_event("egg_collision", sample)


func _on_obstacle_destroyed(sample: Dictionary) -> void:
	var target := sample.get("target_body") as ObstacleBody
	if target != null:
		var entity_id := _entity_reference(target)
		_update_obstacle_outcome(entity_id, target)
		var tracked: Dictionary = _obstacle_outcomes[entity_id]
		tracked.destroyed = true
	_record_event("obstacle_destroyed", sample)


func _update_obstacle_outcome(entity_id: String, node: Variant) -> void:
	if entity_id.is_empty() or not node is ObstacleBody or not _obstacle_outcomes.has(entity_id):
		return
	var obstacle := node as ObstacleBody
	var tracked: Dictionary = _obstacle_outcomes[entity_id]
	tracked.latest_position = obstacle.global_position
	tracked.destroyed = bool(tracked.destroyed) or obstacle.destroyed


func _egg_passed_obstacle(obstacle: Dictionary) -> bool:
	if obstacle.is_empty() or not is_instance_valid(_game):
		return false
	var egg := _game.get("egg") as RollBody
	var balance := _game.get("balance") as GameBalance
	if egg == null or balance == null:
		return false
	var egg_left_edge := egg.global_position.x \
		- balance.egg_half_width * float(egg.get("_visual_scale"))
	var obstacle_right_edge := (obstacle.latest_position as Vector2).x \
		+ float(obstacle.shape_radius)
	return egg_left_edge > obstacle_right_edge


func _game_snapshot() -> Dictionary:
	if not is_instance_valid(_game):
		return {}
	var snapshot := {
		"phase": int(_game.get("phase")),
		"round_number": int(_game.get("round_number")),
		"roll_seconds": float(_game.get("_roll_seconds")),
		"release_x": float(_game.get("_release_x")),
		"furthest_distance_m": float(_game.get("_furthest_distance_m")),
		"rotation_turns": float(_game.get("_rotation_turns")),
		"airtime_seconds": float(_game.get("_current_airtime_s")),
		"settle_seconds": float(_game.get("_settle_seconds")),
		"stats": _game.get("_stats"),
		"modifiers": _game.get("_modifiers"),
	}
	var egg: Variant = _game.get("egg")
	if egg is Node and is_instance_valid(egg):
		snapshot["egg_entity_id"] = _entity_reference(egg)
	var game_state: Variant = _game.get("game_state")
	if game_state != null and game_state.has_method("metrics_snapshot"):
		snapshot["metrics"] = game_state.metrics_snapshot()
	var relic_system: Variant = _game.get("relic_system")
	if relic_system != null:
		if relic_system.has_method("inventory_snapshot"):
			var inventory: Array = []
			for instance in relic_system.inventory_snapshot():
				inventory.push_back({
					"instance_id": int(instance.instance_id),
					"relic_id": String(instance.definition.id),
					"order": int(instance.order),
				})
			snapshot["relics"] = inventory
		if relic_system.has_method("trigger_counts"):
			snapshot["relic_trigger_counts"] = relic_system.trigger_counts()
	var effect_queue: Variant = _game.get("effect_queue")
	if effect_queue != null and effect_queue.has_method("pending_count"):
		snapshot["pending_effects"] = effect_queue.pending_count()
	var world_controller: Variant = _game.get("world_interaction_controller")
	if world_controller != null and world_controller.has_method("metrics_snapshot"):
		snapshot["collision_metrics"] = world_controller.metrics_snapshot()
	return _codec.encode(snapshot)


func _write_manifest(status: String, reason: String) -> void:
	var manifest := {
		"format": "roll_run_data",
		"format_version": FORMAT_VERSION,
		"status": status,
		"reason": reason,
		"created_at_utc": Time.get_datetime_string_from_system(true, true),
		"engine": Engine.get_version_info(),
		"physics_ticks_per_second": _physics_ticks_per_second(),
		"project_gravity": ProjectSettings.get_setting("physics/2d/default_gravity"),
		"config": _config,
		"scene_sha256": _resource_hash(String(_config.scene)),
		"game_config_sha256": _resource_hash(String(_config.game_config)),
		"resolved_game_config": _resource_snapshot(_game.get("balance") if is_instance_valid(_game) else null),
		"resolved_relics": _resolved_relics(),
		"outcome": outcome_snapshot(),
		"frame_count": _frame_count,
		"event_count": _event_sequence,
		"entity_count": _next_entity_number - 1,
		"last_tick": _current_tick(),
		"last_physics_time": physics_time,
		"files": {
			"entities": ENTITIES_FILE,
			"frames": FRAMES_FILE,
			"events": EVENTS_FILE,
			"index": INDEX_FILE,
		},
	}
	var file := FileAccess.open(_output_directory.path_join(MANIFEST_FILE), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_codec.encode(manifest), "  "))
		file.close()


func _write_index() -> void:
	var file := FileAccess.open(_output_directory.path_join(INDEX_FILE), FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"frames": _frame_index}, "  "))
	file.close()


func _resource_snapshot(resource: Variant) -> Dictionary:
	if not resource is Resource:
		return {}
	var properties := {}
	for property in resource.get_property_list():
		if (int(property.get("usage", 0)) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var property_name := String(property.get("name", ""))
		if property_name.is_empty() or property_name == "script" or property_name.begins_with("resource_"):
			continue
		properties[property_name] = _codec.encode(resource.get(property_name))
	return {
		"class": resource.get_class(),
		"resource_path": resource.resource_path,
		"properties": properties,
	}


func _resolved_relics() -> Array:
	if not is_instance_valid(_game):
		return []
	var relic_system: Variant = _game.get("relic_system")
	if relic_system == null or not relic_system.has_method("inventory_snapshot"):
		return []
	return _codec.encode(relic_system.inventory_snapshot())


func _resource_hash(path: String) -> String:
	var absolute := path
	if path.begins_with("res://") or path.begins_with("user://"):
		absolute = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(absolute):
		return ""
	return FileAccess.get_sha256(absolute)


func _is_in_capture_range(at_time: float) -> bool:
	var ranges: Array = _config.capture.ranges
	if ranges.is_empty():
		return true
	for range_entry in ranges:
		if at_time >= float(range_entry.from) and at_time <= float(range_entry.to):
			return true
	return false


func _current_tick() -> int:
	if not _timeline_started:
		return 0
	return maxi(0, Engine.get_physics_frames() - _engine_start_tick)


func _physics_ticks_per_second() -> float:
	return maxf(1.0, float(Engine.physics_ticks_per_second))


func _absolute_output_path(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	if path.is_absolute_path():
		return path
	return ProjectSettings.globalize_path("res://" + path.trim_prefix("./"))


func _close_streams() -> void:
	for stream in [_entities_file, _frames_file, _events_file]:
		if stream != null:
			stream.close()
	_entities_file = null
	_frames_file = null
	_events_file = null
