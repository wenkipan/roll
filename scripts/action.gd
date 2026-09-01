class_name Action
extends Node

var cd := 1.0
var effect: Dictionary = {}

var slot := 0
var cooldown_elapsed := 0.0

var _event_queue: EventQueue
var _stats: Dictionary = {}
var _action_counts: Dictionary = {}
var _reaction_progress: Dictionary = {}
var _source_egg: RollBody


func configure(
	new_cd: float,
	new_effect: Dictionary,
	new_slot: int,
	event_queue: EventQueue
) -> void:
	cd = maxf(0.1, new_cd)
	effect = new_effect.duplicate(true)
	slot = new_slot
	cooldown_elapsed = 0.0
	_event_queue = event_queue
	_event_queue.event_dispatching.connect(_on_event)


func snapshot() -> Dictionary:
	return {
		"slot": slot,
		"cd": cd,
		"cooldown_elapsed": cooldown_elapsed,
		"cooldown_ratio": clampf(cooldown_elapsed / cd, 0.0, 1.0),
		"effect": effect.duplicate(true),
	}


func remaining_cooldown() -> float:
	return maxf(0.0, cd - cooldown_elapsed)


func advance_cooldown(seconds: float) -> int:
	cooldown_elapsed += maxf(0.0, seconds)
	var trigger_count := 0
	while cooldown_elapsed + 0.000001 >= cd:
		cooldown_elapsed = maxf(0.0, cooldown_elapsed - cd)
		if cooldown_elapsed < 0.000001:
			cooldown_elapsed = 0.0
		_trigger()
		trigger_count += 1
	return trigger_count


func trigger_now() -> void:
	_trigger()


func has_output(filter: Dictionary) -> bool:
	for template_value in effect.get("fire", []):
		if template_value is Dictionary and _template_matches(template_value, filter):
			return true
	return false


func _exit_tree() -> void:
	if _event_queue != null and _event_queue.event_dispatching.is_connected(_on_event):
		_event_queue.event_dispatching.disconnect(_on_event)


func _on_event(event: Dictionary) -> void:
	var type := StringName(event.get("type", &""))
	var data: Dictionary = event.get("data", {})
	match type:
		&"run_started":
			_stats = data.get("stats", {}).duplicate(true)
			_action_counts = data.get("action_counts", {}).duplicate(true)
			_source_egg = data.get("source_egg") as RollBody
		&"stat_changed":
			if not data.has("source_egg") or data.get("source_egg") == _source_egg:
				_stats[StringName(data.get("stat", &""))] = data.get("after", 0.0)
		&"action_modify":
			if _is_selected(data):
				_apply_change(data)
		&"action_trigger":
			if _is_selected(data):
				_trigger()
	_process_listeners(event)


func _trigger() -> void:
	var fire_events: Array[Dictionary] = []
	var source_event := {"data": {"source_egg": _source_egg}}
	for template_value in effect.get("fire", []):
		if template_value is Dictionary:
			fire_events.push_back(_materialize_event(template_value, source_event))
	_event_queue.push(&"action_triggered", {
		"action": self,
		"slot": slot,
		"fire_events": fire_events.duplicate(true),
		"source_egg": _source_egg,
	})
	for event in fire_events:
		_event_queue.push_event(event)


func _process_listeners(event: Dictionary) -> void:
	var listeners: Array = effect.get("listen", [])
	for index in listeners.size():
		var listener: Dictionary = listeners[index]
		if StringName(listener.get("event", &"")) != StringName(event.get("type", &"")):
			continue
		if not _event_matches(event, listener.get("match", {})):
			continue
		var repeat_count := _reaction_repeat_count(index, listener, event)
		for _step in repeat_count:
			for template_value in listener.get("push", []):
				if template_value is Dictionary:
					_event_queue.push_event(_materialize_event(template_value, event))


func _reaction_repeat_count(index: int, listener: Dictionary, event: Dictionary) -> int:
	if not listener.has("every"):
		return 1
	var every := maxf(0.000001, float(listener.every))
	var value := absf(float(_read_path(event, String(listener.get("value_path", "data.delta")), 0.0)))
	if bool(listener.get("positive_only", false)) and float(_read_path(event, String(listener.get("value_path", "data.delta")), 0.0)) <= 0.0:
		return 0
	if bool(listener.get("negative_only", false)) and float(_read_path(event, String(listener.get("value_path", "data.delta")), 0.0)) >= 0.0:
		return 0
	var previous := float(_reaction_progress.get(index, 0.0))
	var current := previous + value
	_reaction_progress[index] = fmod(current, every)
	return int(floor(current / every))


func _apply_change(data: Dictionary) -> void:
	var field := StringName(data.get("field", &"amount"))
	var operation := StringName(data.get("operation", &"add"))
	var value := float(data.get("value", 0.0))
	var changed := false
	if field == &"cd":
		var before := cd
		cd = maxf(0.1, _changed_number(cd, operation, value))
		changed = not is_equal_approx(before, cd)
	else:
		var filter: Dictionary = data.get("filter", {})
		var fire: Array = effect.get("fire", [])
		for template_value in fire:
			if not template_value is Dictionary or not _template_matches(template_value, filter):
				continue
			var template: Dictionary = template_value
			var template_data: Dictionary = template.get("data", {})
			if not template_data.has(field):
				continue
			var current: Variant = template_data[field]
			if current is Dictionary and current.has("base"):
				current.base = _changed_number(float(current.base), operation, value)
				changed = true
			elif current is int or current is float:
				template_data[field] = _changed_number(float(current), operation, value)
				changed = true
			if changed and not bool(data.get("all_matches", true)):
				break
	if changed:
		_event_queue.push(&"action_changed", {
			"action": self,
			"field": field,
			"cd": cd,
		})


func _is_selected(data: Dictionary) -> bool:
	var target: Variant = data.get("target")
	if target is Action:
		return target == self
	var scope := StringName(data.get("scope", &"all"))
	if scope == &"adjacent":
		var origin := data.get("origin") as Action
		if origin == null or abs(origin.slot - slot) != 1:
			return false
	elif scope == &"after":
		var origin := data.get("origin") as Action
		if origin == null or slot != origin.slot + 1:
			return false
	elif scope not in [&"all", &"matching"]:
		return false
	return has_output(data.get("filter", {})) if data.has("filter") else true


func _template_matches(template: Dictionary, filter: Dictionary) -> bool:
	if filter.is_empty():
		return true
	if filter.has("event_type") and StringName(template.get("type", &"")) != StringName(filter.event_type):
		return false
	var data: Dictionary = template.get("data", {})
	for key in ["stat", "direction", "mode"]:
		if filter.has(key) and StringName(data.get(key, &"")) != StringName(filter[key]):
			return false
	return true


func _event_matches(event: Dictionary, match_data: Dictionary) -> bool:
	for path in match_data:
		var expected: Variant = match_data[path]
		var actual: Variant = _read_path(event, String(path))
		if expected is Dictionary:
			if expected.has("less_than_stat") and not float(actual) < float(_stats.get(StringName(expected.less_than_stat), 0.0)):
				return false
			if expected.has("greater_than") and not float(actual) > float(expected.greater_than):
				return false
		elif actual != expected:
			return false
	return true


func _materialize_event(template: Dictionary, source_event: Dictionary) -> Dictionary:
	var data: Dictionary = {}
	for key in template.get("data", {}):
		data[key] = _resolve_value(template.data[key], source_event)
	data["source_action"] = self
	data["source_slot"] = slot
	var source_egg: Variant = source_event.get("data", {}).get("source_egg", _source_egg)
	if source_egg is RollBody and is_instance_valid(source_egg):
		data["source_egg"] = source_egg
	return {"type": StringName(template.get("type", &"")), "data": data}


func _resolve_value(value: Variant, source_event: Dictionary) -> Variant:
	if value is String:
		if value == "$self":
			return self
		return value
	if not value is Dictionary:
		return value
	if value.has("stat") and (value.has("per") or value.has("base") or value.has("add_per") or value.has("factor")):
		var stat_value := float(_stats.get(StringName(value.stat), 0.0))
		return _scaled_value(stat_value, value)
	if value.has("action_count") and (value.has("per") or value.has("base") or value.has("add_per") or value.has("factor")):
		var count := float(_action_counts.get(StringName(value.action_count), 0))
		return _scaled_value(count, value)
	if value.has("event_path"):
		var event_value := float(_read_path(source_event, String(value.event_path), 0.0))
		return _scaled_value(event_value, value)
	if value.has("fire_amount"):
		var index := int(value.fire_amount)
		var fire: Array = effect.get("fire", [])
		if index >= 0 and index < fire.size():
			var linked: Variant = fire[index].get("data", {}).get("amount", 0.0)
			if linked is Dictionary:
				linked = _resolve_value(linked, source_event)
			return float(linked) * float(value.get("factor", 1.0)) + float(value.get("add", 0.0))
	return value.duplicate(true)


func _scaled_value(input: float, formula: Dictionary) -> float:
	var units := input
	if formula.has("per"):
		units = floor(input / maxf(0.000001, float(formula.per)))
	return float(formula.get("base", 0.0)) \
		+ units * float(formula.get("add_per", formula.get("factor", 1.0)))


func _changed_number(current: float, operation: StringName, value: float) -> float:
	match operation:
		&"multiply": return current * value
		&"set": return value
		_: return current + value


func _read_path(source: Variant, path: String, fallback: Variant = null) -> Variant:
	var current: Variant = source
	for part in path.split("."):
		if current is Dictionary and current.has(part):
			current = current[part]
		else:
			return fallback
	return current
