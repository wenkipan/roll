class_name RelicSystem
extends Node

signal inventory_changed(instances: Array, changed_relic_id: String)

var catalog := RelicCatalog.new()
var acquired: Array[Dictionary]:
	get: return inventory_snapshot()

var _event_queue: EventQueue
var _action_system: ActionSystem
var _next_instance_id := 1
var _acquired: Array[Dictionary] = []
var _active_relics: Array[Relic] = []
var _trigger_counts: Dictionary = {}


func configure(event_queue: EventQueue, action_system: ActionSystem) -> void:
	_event_queue = event_queue
	_action_system = action_system
	if not _event_queue.event_dispatching.is_connected(_on_event):
		_event_queue.event_dispatching.connect(_on_event)


func add_relic(definition: Dictionary) -> Dictionary:
	var relic_id := String(definition.get("id", ""))
	if relic_id.is_empty() or catalog.by_id(relic_id).is_empty():
		return {}
	var instance := {
		"instance_id": _next_instance_id,
		"definition": definition.duplicate(true),
		"order": _acquired.size(),
	}
	_next_instance_id += 1
	_acquired.push_back(instance)
	inventory_changed.emit(inventory_snapshot(), relic_id)
	return instance.duplicate(true)


func begin_run() -> void:
	_clear_active_relics()
	for instance in _acquired:
		var relic := Relic.new()
		relic.name = "Relic%03d" % int(instance.instance_id)
		add_child(relic)
		relic.configure(instance.definition, _event_queue, _action_system)
		_active_relics.push_back(relic)


func begin_round() -> void:
	_trigger_counts.clear()


func choices(rng: RandomNumberGenerator, count: int, current_round: int = 1) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for definition in catalog.definitions:
		if int(definition.unlock_round) > current_round:
			continue
		var candidate: Dictionary = definition.duplicate(true)
		candidate["last_trigger_count"] = int(_trigger_counts.get(String(definition.id), 0))
		pool.push_back(candidate)
	var result: Array[Dictionary] = []
	while not pool.is_empty() and result.size() < count:
		result.push_back(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return result


func has_relic(relic_id: String) -> bool:
	for instance in _acquired:
		if String(instance.definition.id) == relic_id:
			return true
	return false


func stack_count(relic_id: String) -> int:
	var count := 0
	for instance in _acquired:
		if String(instance.definition.id) == relic_id:
			count += 1
	return count


func clear_all() -> void:
	_clear_active_relics()
	_acquired.clear()
	_trigger_counts.clear()
	_next_instance_id = 1
	inventory_changed.emit([], "")


func inventory_snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for instance in _acquired:
		result.push_back(instance.duplicate(true))
	return result


func trigger_counts() -> Dictionary:
	return _trigger_counts.duplicate(true)


func opportunity_counts() -> Dictionary:
	return {}


func _on_event(event: Dictionary) -> void:
	if StringName(event.get("type", &"")) != &"relic_triggered":
		return
	var relic_id := String(event.get("data", {}).get("relic_id", ""))
	if relic_id.is_empty():
		return
	_trigger_counts[relic_id] = int(_trigger_counts.get(relic_id, 0)) + 1


func _clear_active_relics() -> void:
	for relic in _active_relics:
		if is_instance_valid(relic):
			remove_child(relic)
			relic.free()
	_active_relics.clear()
