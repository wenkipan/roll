class_name EffectQueue
extends Node

signal effect_enqueued(effect: Dictionary)
signal effect_applying(effect: Dictionary)
signal effect_applied(effect: Dictionary)
signal queue_drained(applied_count: int)

const MAX_EFFECTS_PER_DRAIN := 512

var _pending: Array[Dictionary] = []
var _processing := false


func enqueue(effect: Dictionary) -> void:
	var queued := effect.duplicate(true)
	_pending.push_back(queued)
	effect_enqueued.emit(queued.duplicate(true))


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
	var applied := 0
	while not _pending.is_empty() and applied < MAX_EFFECTS_PER_DRAIN:
		var wave := _pending
		_pending = []
		for effect in wave:
			if applied >= MAX_EFFECTS_PER_DRAIN:
				_pending.push_back(effect)
				continue
			effect_applying.emit(effect.duplicate(true))
			executor.call(effect)
			effect_applied.emit(effect)
			applied += 1
	if not _pending.is_empty():
		push_error("Effect transaction exceeded %d entries; remaining effects were discarded." % MAX_EFFECTS_PER_DRAIN)
		_pending.clear()
	_processing = false
	queue_drained.emit(applied)
	return applied
