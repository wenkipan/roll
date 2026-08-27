class_name ActionTimeline
extends Node

signal schedule_changed(actions: Array[Dictionary])
signal playback_changed(time_s: float, running: bool)
signal action_triggered(action: Dictionary)

const LENGTH_SECONDS := 6.0
const ACTION_SECONDS := 1.0
const LANE_COUNT := 2

var _actions: Array[Dictionary] = []
var _triggered: Dictionary = {}
var _playback_time := 0.0
var _running := false


func set_actions(actions: Array) -> bool:
	var normalized: Array[Dictionary] = []
	var ids: Dictionary = {}
	for value in actions:
		if value is not Dictionary:
			return false
		var action := _normalize_action(value)
		var action_id := String(action.id)
		if action_id.is_empty() or ids.has(action_id) or not _fits_timeline(action):
			return false
		if not _can_place_in(normalized, action_id, int(action.lane), float(action.start_s)):
			return false
		ids[action_id] = true
		normalized.push_back(action)
	_sort_actions(normalized)
	_actions = normalized
	schedule_changed.emit(actions_snapshot())
	return true


func actions_snapshot() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for action in _actions:
		snapshot.push_back(action.duplicate(true))
	return snapshot


func move_action(action_id: String, lane: int, start_s: float) -> bool:
	var index := _find_action(action_id)
	if index < 0:
		return false
	var snapped_start := _snap_and_clamp(start_s)
	if lane < 0 or lane >= LANE_COUNT:
		return false
	if not _can_place_in(_actions, action_id, lane, snapped_start):
		return false
	_actions[index].lane = lane
	_actions[index].start_s = snapped_start
	_sort_actions(_actions)
	schedule_changed.emit(actions_snapshot())
	return true


func begin_playback() -> void:
	_triggered.clear()
	_playback_time = 0.0
	_running = true
	playback_changed.emit(_playback_time, _running)
	_trigger_actions(0.0, 0.0, true)


func advance(previous_time_s: float, current_time_s: float) -> void:
	if not _running:
		return
	var current := clampf(current_time_s, 0.0, LENGTH_SECONDS)
	_trigger_actions(previous_time_s, current, false)
	_playback_time = current
	if current_time_s >= LENGTH_SECONDS:
		_running = false
	playback_changed.emit(_playback_time, _running)


func stop_playback() -> void:
	if not _running:
		return
	_running = false
	playback_changed.emit(_playback_time, false)


func reset_playback() -> void:
	_triggered.clear()
	_playback_time = 0.0
	_running = false
	playback_changed.emit(_playback_time, false)


func _normalize_action(source: Dictionary) -> Dictionary:
	return {
		"id": String(source.get("id", "")),
		"lane": int(source.get("lane", 0)),
		"start_s": _snap_and_clamp(float(source.get("start_s", 0.0))),
		"duration_s": ACTION_SECONDS,
		"type": StringName(source.get("type", &"accelerate")),
		"title": String(source.get("title", "加速")),
		"amount": float(source.get("amount", 600.0)),
	}


func _fits_timeline(action: Dictionary) -> bool:
	var lane := int(action.lane)
	var start_s := float(action.start_s)
	return lane >= 0 and lane < LANE_COUNT \
		and start_s >= 0.0 \
		and start_s + ACTION_SECONDS <= LENGTH_SECONDS


func _can_place_in(actions: Array[Dictionary], action_id: String, lane: int, start_s: float) -> bool:
	var end_s := start_s + ACTION_SECONDS
	for other in actions:
		if String(other.id) == action_id or int(other.lane) != lane:
			continue
		var other_start := float(other.start_s)
		var other_end := other_start + ACTION_SECONDS
		if start_s < other_end and end_s > other_start:
			return false
	return true


func _snap_and_clamp(value: float) -> float:
	return clampf(roundf(value), 0.0, LENGTH_SECONDS - ACTION_SECONDS)


func _find_action(action_id: String) -> int:
	for index in _actions.size():
		if String(_actions[index].id) == action_id:
			return index
	return -1


func _sort_actions(actions: Array[Dictionary]) -> void:
	actions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_start := float(a.start_s)
		var b_start := float(b.start_s)
		if not is_equal_approx(a_start, b_start):
			return a_start < b_start
		var a_lane := int(a.lane)
		var b_lane := int(b.lane)
		if a_lane != b_lane:
			return a_lane < b_lane
		return String(a.id) < String(b.id)
	)


func _trigger_actions(previous_time_s: float, current_time_s: float, include_zero: bool) -> void:
	for action in _actions:
		var action_id := String(action.id)
		if _triggered.has(action_id):
			continue
		var start_s := float(action.start_s)
		var is_due := include_zero and is_zero_approx(start_s)
		is_due = is_due or previous_time_s < start_s and current_time_s >= start_s
		if not is_due:
			continue
		_triggered[action_id] = true
		action_triggered.emit(action.duplicate(true))
