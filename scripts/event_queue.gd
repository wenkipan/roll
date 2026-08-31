class_name EventQueue
extends Node

signal event_pushed(event: Dictionary)
signal event_dispatching(event: Dictionary)
signal event_dispatched(event: Dictionary)
signal queue_drained(processed_count: int)

const MAX_EVENTS_PER_DRAIN := 2048

var _pending: Array[Dictionary] = []
var _processing := false


func push(type: StringName, data: Dictionary = {}) -> void:
	var event := {"type": type, "data": data.duplicate(true)}
	_pending.push_back(event)
	event_pushed.emit(event.duplicate(true))


func push_event(event: Dictionary) -> void:
	push(StringName(event.get("type", &"")), event.get("data", {}))


func clear() -> void:
	_pending.clear()


func pending_count() -> int:
	return _pending.size()


func processing() -> bool:
	return _processing


func drain() -> int:
	if _processing or _pending.is_empty():
		return 0
	_processing = true
	var processed := 0
	while not _pending.is_empty() and processed < MAX_EVENTS_PER_DRAIN:
		var event: Dictionary = _pending.pop_front()
		event_dispatching.emit(event)
		event_dispatched.emit(event)
		processed += 1
	if not _pending.is_empty():
		push_error("Event chain exceeded %d entries; remaining events were discarded." % MAX_EVENTS_PER_DRAIN)
		_pending.clear()
	_processing = false
	queue_drained.emit(processed)
	return processed
