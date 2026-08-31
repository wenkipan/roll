class_name ActionSystem
extends Node

signal actions_changed(actions: Array[Dictionary])
signal action_triggered(action: Dictionary)
signal loadout_changed(loadout: Dictionary)
signal playback_changed(time_s: float, running: bool)

const LANE_COUNT := 2
const SLOT_COUNT := 6
const BACKPACK_LANE := -1

var catalog := ActionCatalog.new()

var _event_queue: EventQueue
var _instances: Dictionary = {}
var _placements: Dictionary = {}
var _backpack: Array[String] = []
var _next_instance_id := 1

var _actions: Array[Action] = []
var _runtime_lanes: Array = [[], []]
var _lane_positions: Array[int] = [0, 0]
var _definition_by_action: Dictionary = {}
var _instance_by_action: Dictionary = {}
var _start_slot_by_action: Dictionary = {}
var _running := false
var _playback_time := 0.0


func configure(event_queue: EventQueue) -> void:
	_event_queue = event_queue
	if not _event_queue.event_dispatching.is_connected(_on_event):
		_event_queue.event_dispatching.connect(_on_event)
	loadout_changed.emit(loadout_snapshot())


func set_equipped(ids: Array) -> bool:
	if _running:
		return false
	var lane_ends := [0, 0]
	var planned: Array[Dictionary] = []
	for index in ids.size():
		var definition := catalog.by_id(String(ids[index]))
		if definition.is_empty():
			return false
		var lane := index % LANE_COUNT
		var slots := _slot_count_for(definition)
		if lane_ends[lane] + slots > SLOT_COUNT:
			return false
		planned.push_back({
			"definition_id": String(definition.id),
			"lane": lane,
			"start_slot": lane_ends[lane],
		})
		lane_ends[lane] += slots

	_instances.clear()
	_placements.clear()
	_backpack.clear()
	_next_instance_id = 1
	for placement in planned:
		var instance_id := _create_instance(String(placement.definition_id))
		_placements[instance_id] = {
			"lane": int(placement.lane),
			"start_slot": int(placement.start_slot),
		}
	loadout_changed.emit(loadout_snapshot())
	return true


func add_to_backpack(definition: Dictionary) -> Dictionary:
	var definition_id := String(definition.get("id", ""))
	if catalog.by_id(definition_id).is_empty():
		return {}
	var instance_id := _create_instance(definition_id)
	_backpack.push_back(instance_id)
	loadout_changed.emit(loadout_snapshot())
	return _entry_for(instance_id)


func move_instance(instance_id: String, target_lane: int, target_slot: int) -> bool:
	if _running or not _instances.has(instance_id):
		return false
	if target_lane < BACKPACK_LANE or target_lane >= LANE_COUNT:
		return false

	var source := _remove_instance(instance_id)
	if source.is_empty():
		return false
	if target_lane == BACKPACK_LANE:
		_backpack.push_back(instance_id)
	elif _can_place(instance_id, target_lane, target_slot):
		_placements[instance_id] = {"lane": target_lane, "start_slot": target_slot}
	else:
		_restore_instance(instance_id, source)
		return false
	loadout_changed.emit(loadout_snapshot())
	return true


func loadout_snapshot() -> Dictionary:
	var lanes: Array = [[], []]
	for instance_id_value in _placements:
		var instance_id := String(instance_id_value)
		var placement: Dictionary = _placements[instance_id]
		var entry := _entry_for(instance_id)
		entry["lane"] = int(placement.lane)
		entry["start_slot"] = int(placement.start_slot)
		lanes[int(placement.lane)].push_back(entry)
	for lane in LANE_COUNT:
		lanes[lane].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.start_slot) < int(b.start_slot)
		)
	var backpack: Array[Dictionary] = []
	for instance_id in _backpack:
		backpack.push_back(_entry_for(instance_id))
	return {"slot_count": SLOT_COUNT, "lanes": lanes, "backpack": backpack}


func shop_choices(rng: RandomNumberGenerator, count: int) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for definition in catalog.definitions:
		pool.push_back(definition.duplicate(true))
	var result: Array[Dictionary] = []
	while not pool.is_empty() and result.size() < count:
		result.push_back(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return result


func begin_run() -> void:
	_clear_actions()
	_lane_positions = [0, 0]
	_runtime_lanes = [[], []]
	_running = false
	_playback_time = 0.0
	var slot := 0
	var loadout := loadout_snapshot()
	for lane in LANE_COUNT:
		for lane_index in loadout.lanes[lane].size():
			var entry: Dictionary = loadout.lanes[lane][lane_index]
			var instance_id := String(entry.instance_id)
			var definition := catalog.by_id(String(entry.id))
			var action := Action.new()
			action.name = "Action%s" % instance_id.trim_prefix("action_instance_")
			add_child(action)
			action.configure(float(definition.cd), definition.effect, slot, lane, lane_index, _event_queue)
			_actions.push_back(action)
			_runtime_lanes[lane].push_back(action)
			_definition_by_action[action] = definition
			_instance_by_action[action] = instance_id
			_start_slot_by_action[action] = int(entry.start_slot)
			slot += 1
	actions_changed.emit(actions_snapshot())
	playback_changed.emit(_playback_time, false)


func start_playback() -> void:
	_running = true
	_playback_time = 0.0
	actions_changed.emit(actions_snapshot())
	playback_changed.emit(_playback_time, true)


func stop_playback() -> void:
	if not _running:
		return
	_running = false
	actions_changed.emit(actions_snapshot())
	playback_changed.emit(_playback_time, false)


func actions() -> Array[Action]:
	return _actions.duplicate()


func actions_snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for action in _actions:
		result.push_back(snapshot_for(action))
	return result


func snapshot_for(action: Action) -> Dictionary:
	var result := action.snapshot()
	var definition: Dictionary = _definition_by_action.get(action, {})
	var instance_id := String(_instance_by_action.get(action, ""))
	var start_slot := int(_start_slot_by_action.get(action, 0))
	result["instance_id"] = instance_id
	result["id"] = String(definition.get("id", ""))
	result["title"] = String(definition.get("title", "动作"))
	result["description"] = String(definition.get("description", result.title))
	result["start_slot"] = start_slot
	result["slot_count"] = _slot_count_for(definition)
	result["start_s"] = float(start_slot)
	if action.lane_index < _lane_positions[action.lane]:
		result["state"] = &"complete"
	elif _running and action.lane_index == _lane_positions[action.lane] and _playback_time >= float(start_slot):
		result["state"] = &"active"
	else:
		result["state"] = &"pending"
	return result


func action_counts() -> Dictionary:
	var result := {
		&"volume": 0, &"mass": 0, &"shell_threshold": 0,
		&"impulse": 0, &"radial": 0, &"up": 0, &"destroy": 0,
	}
	for action in _actions:
		if action.has_output({"event_type": &"stat_change", "stat": &"volume"}): result.volume += 1
		if action.has_output({"event_type": &"stat_change", "stat": &"mass"}): result.mass += 1
		if action.has_output({"event_type": &"stat_change", "stat": &"shell_threshold"}): result.shell_threshold += 1
		if action.has_output({"event_type": &"impulse"}): result.impulse += 1
		if action.has_output({"event_type": &"impulse", "direction": &"radial"}): result.radial += 1
		if action.has_output({"event_type": &"impulse", "direction": &"up"}): result.up += 1
		if action.has_output({"event_type": &"destroy_obstacles"}): result.destroy += 1
	return result


func current_action() -> Action:
	var current: Action
	var earliest := INF
	for lane in LANE_COUNT:
		var index := _lane_positions[lane]
		var lane_actions: Array = _runtime_lanes[lane]
		if index >= lane_actions.size():
			continue
		var candidate := lane_actions[index] as Action
		var candidate_time := maxf(_playback_time, float(_start_slot_by_action.get(candidate, 0))) + candidate.remaining_cooldown()
		if candidate_time < earliest:
			earliest = candidate_time
			current = candidate
	return current


func is_running() -> bool:
	return _running


func playback_time() -> float:
	return _playback_time


func _on_event(event: Dictionary) -> void:
	var data: Dictionary = event.get("data", {})
	match StringName(event.get("type", &"")):
		&"time_elapsed":
			if _running:
				_advance_playback(float(data.get("delta", 0.0)))
		&"action_charge":
			if _running:
				_charge_action(data.get("target") as Action, float(data.get("seconds", 0.0)))
		&"action_changed":
			if _running:
				_complete_due_actions()
			actions_changed.emit(actions_snapshot())
		&"action_triggered":
			var action := data.get("action") as Action
			if action != null and _definition_by_action.has(action):
				action_triggered.emit(snapshot_for(action))


func _advance_playback(seconds: float) -> void:
	var previous := _playback_time
	var current := minf(float(SLOT_COUNT), previous + maxf(0.0, seconds))
	for lane in LANE_COUNT:
		_advance_lane_between(lane, previous, current)
	_playback_time = current
	if _playback_time >= float(SLOT_COUNT) - 0.000001:
		_running = false
	actions_changed.emit(actions_snapshot())
	playback_changed.emit(_playback_time, _running)


func _advance_lane_between(lane: int, previous: float, current: float) -> void:
	var cursor := previous
	var lane_actions: Array = _runtime_lanes[lane]
	while _lane_positions[lane] < lane_actions.size():
		var action := lane_actions[_lane_positions[lane]] as Action
		var begin := maxf(cursor, float(_start_slot_by_action.get(action, 0)))
		if begin >= current - 0.000001:
			break
		var available := current - begin
		var overflow := action.advance_scheduled(available)
		var consumed := available - overflow
		if not action.scheduled_complete:
			break
		_lane_positions[lane] += 1
		cursor = begin + consumed


func _complete_due_actions() -> void:
	for lane in LANE_COUNT:
		var lane_actions: Array = _runtime_lanes[lane]
		while _lane_positions[lane] < lane_actions.size():
			var action := lane_actions[_lane_positions[lane]] as Action
			if _playback_time < float(_start_slot_by_action.get(action, 0)):
				break
			action.advance_scheduled(0.0)
			if not action.scheduled_complete:
				break
			_lane_positions[lane] += 1


func _charge_action(action: Action, seconds: float) -> void:
	if action == null or seconds <= 0.0:
		return
	var lane := action.lane
	if lane < 0 or lane >= LANE_COUNT or _lane_positions[lane] != action.lane_index:
		return
	action.advance_scheduled(seconds)
	if action.scheduled_complete:
		_lane_positions[lane] += 1
	actions_changed.emit(actions_snapshot())


func _create_instance(definition_id: String) -> String:
	var instance_id := "action_instance_%03d" % _next_instance_id
	_next_instance_id += 1
	_instances[instance_id] = definition_id
	return instance_id


func _entry_for(instance_id: String) -> Dictionary:
	var definition := catalog.by_id(String(_instances.get(instance_id, "")))
	if definition.is_empty():
		return {}
	return {
		"instance_id": instance_id,
		"id": String(definition.id),
		"title": String(definition.title),
		"description": String(definition.description),
		"cd": float(definition.cd),
		"slot_count": _slot_count_for(definition),
	}


func _slot_count_for(definition: Dictionary) -> int:
	return clampi(ceili(float(definition.get("cd", 1.0))), 1, SLOT_COUNT)


func _can_place(instance_id: String, lane: int, start_slot: int) -> bool:
	var slots := int(_entry_for(instance_id).get("slot_count", 1))
	if start_slot < 0 or start_slot + slots > SLOT_COUNT:
		return false
	var end_slot := start_slot + slots
	for other_id_value in _placements:
		var other_id := String(other_id_value)
		var placement: Dictionary = _placements[other_id]
		if int(placement.lane) != lane:
			continue
		var other_start := int(placement.start_slot)
		var other_end := other_start + int(_entry_for(other_id).slot_count)
		if start_slot < other_end and end_slot > other_start:
			return false
	return true


func _remove_instance(instance_id: String) -> Dictionary:
	var backpack_index := _backpack.find(instance_id)
	if backpack_index >= 0:
		_backpack.remove_at(backpack_index)
		return {"lane": BACKPACK_LANE, "index": backpack_index}
	if _placements.has(instance_id):
		var placement: Dictionary = _placements[instance_id]
		_placements.erase(instance_id)
		return {
			"lane": int(placement.lane),
			"start_slot": int(placement.start_slot),
		}
	return {}


func _restore_instance(instance_id: String, source: Dictionary) -> void:
	if int(source.lane) == BACKPACK_LANE:
		_backpack.insert(clampi(int(source.index), 0, _backpack.size()), instance_id)
	else:
		_placements[instance_id] = {
			"lane": int(source.lane),
			"start_slot": int(source.start_slot),
		}


func _clear_actions() -> void:
	for action in _actions:
		if is_instance_valid(action):
			remove_child(action)
			action.free()
	_actions.clear()
	_runtime_lanes = [[], []]
	_definition_by_action.clear()
	_instance_by_action.clear()
	_start_slot_by_action.clear()
