class_name EffectQueue
extends Node

signal effect_applied(effect: Dictionary)
signal queue_drained(applied_count: int)

const MAX_EFFECTS_PER_DRAIN := 512

var _pending: Array[Dictionary] = []
var _processing := false


func enqueue(effect: Dictionary) -> void:
	_pending.push_back(effect.duplicate(true))


func enqueue_many(effects: Array[Dictionary]) -> void:
	for effect in effects:
		enqueue(effect)


func has_pending() -> bool:
	return not _pending.is_empty()


func pending_count() -> int:
	return _pending.size()


func clear() -> void:
	_pending.clear()


func drain(executor: Callable) -> int:
	if _processing or _pending.is_empty():
		return 0
	_processing = true
	var wave := _pending
	_pending = []
	var applied := 0
	for effect in wave:
		if applied >= MAX_EFFECTS_PER_DRAIN:
			push_warning("Effect wave exceeded %d entries; remaining effects were deferred." % MAX_EFFECTS_PER_DRAIN)
			_pending.append_array(wave.slice(applied))
			break
		executor.call(effect)
		effect_applied.emit(effect)
		applied += 1
	_processing = false
	queue_drained.emit(applied)
	return applied
