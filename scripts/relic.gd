class_name Relic
extends Node

var relic_id := ""
var effect: Dictionary = {}

var _event_queue: EventQueue
var _action_system: ActionSystem
var _stats: Dictionary = {}
var _reaction_progress: Dictionary = {}
var _next_impulse_bonus := 0.0
var _source_egg: RollBody


func configure(definition: Dictionary, event_queue: EventQueue, action_system: ActionSystem) -> void:
	relic_id = String(definition.get("id", ""))
	effect = definition.get("effect", {}).duplicate(true)
	_event_queue = event_queue
	_action_system = action_system
	_next_impulse_bonus = float(effect.get("next_action_impulse_bonus", 0.0))
	if not _event_queue.event_dispatching.is_connected(_on_event):
		_event_queue.event_dispatching.connect(_on_event)


func _exit_tree() -> void:
	if _event_queue != null and _event_queue.event_dispatching.is_connected(_on_event):
		_event_queue.event_dispatching.disconnect(_on_event)


func _on_event(event: Dictionary) -> void:
	var type := StringName(event.get("type", &""))
	var data: Dictionary = event.get("data", {})
	if type == &"run_started":
		_stats = data.get("stats", {}).duplicate(true)
		_source_egg = data.get("source_egg") as RollBody
	elif type == &"stat_changed":
		if not data.has("source_egg") or data.get("source_egg") == _source_egg:
			_stats[StringName(data.get("stat", &""))] = data.get("after", 0.0)
	_process_next_action_bonus(event)
	_process_listeners(event)


func _process_next_action_bonus(event: Dictionary) -> void:
	if _next_impulse_bonus <= 0.0:
		return
	var type := StringName(event.get("type", &""))
	if type == &"collision":
		if StringName(event.get("data", {}).get("target_kind", &"")) != &"obstacle":
			return
		effect["pending_next_action_bonus"] = float(effect.get("pending_next_action_bonus", 0.0)) + _next_impulse_bonus
		_mark_triggered()
		return
	if type != &"action_triggered":
		return
	var pending := float(effect.get("pending_next_action_bonus", 0.0))
	if pending <= 0.0:
		return
	effect["pending_next_action_bonus"] = 0.0
	for emitted_value in event.get("data", {}).get("fire_events", []):
		if not emitted_value is Dictionary or StringName(emitted_value.get("type", &"")) != &"impulse":
			continue
		var emitted: Dictionary = emitted_value
		var emitted_data: Dictionary = emitted.get("data", {})
		_event_queue.push(&"impulse", {
			"direction": StringName(emitted_data.get("direction", &"radial")),
			"amount": float(emitted_data.get("amount", 0.0)) * pending,
			"source_relic_id": relic_id,
			"source_egg": event.get("data", {}).get("source_egg", _source_egg),
		})


func _process_listeners(event: Dictionary) -> void:
	var listeners: Array = effect.get("listen", [])
	for index in listeners.size():
		var listener: Dictionary = listeners[index]
		if StringName(listener.get("event", &"")) != StringName(event.get("type", &"")):
			continue
		if not _event_matches(event, listener.get("match", {})):
			continue
		var repeat_count := _reaction_repeat_count(index, listener, event)
		if repeat_count <= 0:
			continue
		_mark_triggered()
		for _step in repeat_count:
			for template_value in listener.get("push", []):
				if template_value is Dictionary:
					_event_queue.push_event(_materialize_event(template_value, event))


func _reaction_repeat_count(index: int, listener: Dictionary, event: Dictionary) -> int:
	if not listener.has("every"):
		return 1
	var every := maxf(0.000001, float(listener.every))
	var raw := float(_read_path(event, String(listener.get("value_path", "data.delta")), 0.0))
	if bool(listener.get("positive_only", false)) and raw <= 0.0:
		return 0
	if bool(listener.get("negative_only", false)) and raw >= 0.0:
		return 0
	var previous := float(_reaction_progress.get(index, 0.0))
	var current := previous + absf(raw)
	_reaction_progress[index] = fmod(current, every)
	return int(floor(current / every))


func _event_matches(event: Dictionary, match_data: Dictionary) -> bool:
	for path in match_data:
		var expected: Variant = match_data[path]
		var actual: Variant = _read_path(event, String(path))
		if expected is Dictionary:
			if expected.has("less_than_stat") and not float(actual) < float(_stats.get(StringName(expected.less_than_stat), 0.0)):
				return false
			if expected.has("greater_than") and not float(actual) > float(expected.greater_than):
				return false
			if expected.has("less_than") and not float(actual) < float(expected.less_than):
				return false
		elif actual != expected:
			return false
	return true


func _materialize_event(template: Dictionary, source_event: Dictionary) -> Dictionary:
	var data: Dictionary = {}
	for key in template.get("data", {}):
		data[key] = _resolve_value(template.data[key], source_event)
	data["source_relic_id"] = relic_id
	var source_egg: Variant = source_event.get("data", {}).get("source_egg", _source_egg)
	if source_egg is RollBody and is_instance_valid(source_egg):
		data["source_egg"] = source_egg
	return {"type": StringName(template.get("type", &"")), "data": data}


func _resolve_value(value: Variant, source_event: Dictionary) -> Variant:
	if value is String:
		if value == "$random_action":
			return _action_system.random_action()
		return value
	if not value is Dictionary:
		return value
	if value.has("stat") and (value.has("per") or value.has("base") or value.has("add_per") or value.has("factor")):
		return _scaled_value(float(_stats.get(StringName(value.stat), 0.0)), value)
	if value.has("action_count") and (value.has("per") or value.has("base") or value.has("add_per") or value.has("factor")):
		return _scaled_value(float(_action_system.action_counts().get(StringName(value.action_count), 0)), value)
	if value.has("event_path"):
		return _scaled_value(float(_read_path(source_event, String(value.event_path), 0.0)), value)
	return value.duplicate(true)


func _scaled_value(input: float, formula: Dictionary) -> float:
	var units := input
	if formula.has("per"):
		units = floor(input / maxf(0.000001, float(formula.per)))
	return float(formula.get("base", 0.0)) \
		+ units * float(formula.get("add_per", formula.get("factor", 1.0)))


func _mark_triggered() -> void:
	_event_queue.push(&"relic_triggered", {"relic_id": relic_id})


func _read_path(source: Variant, path: String, fallback: Variant = null) -> Variant:
	var current: Variant = source
	for part in path.split("."):
		if current is Dictionary and current.has(part):
			current = current[part]
		else:
			return fallback
	return current
