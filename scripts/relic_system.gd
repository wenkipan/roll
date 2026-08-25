class_name RelicSystem
extends Node

const INTERVAL_TRIGGERS := {
	&"distance": true,
	&"rotation": true,
	&"airtime": true,
	&"stat_increased": true,
}

signal inventory_changed(instances: Array, changed_relic_id: String)

var catalog := RelicCatalog.new()
var acquired: Array[Dictionary]:
	get: return inventory_snapshot()

var _hook_bus: HookBus
var _effect_queue: EffectQueue
var _next_instance_id := 1
var _acquired: Array[Dictionary] = []
var _opportunity_counts: Dictionary = {}
var _trigger_counts: Dictionary = {}
var _clause_counts: Dictionary = {}
var _metric_steps: Dictionary = {}


func configure(hook_bus: HookBus, effect_queue: EffectQueue) -> void:
	_hook_bus = hook_bus
	_effect_queue = effect_queue
	if not _hook_bus.hook_emitted.is_connected(_on_hook_emitted):
		_hook_bus.hook_emitted.connect(_on_hook_emitted)


func add_relic(definition: Dictionary) -> Dictionary:
	var relic_id := String(definition.get("id", ""))
	if relic_id.is_empty() or has_relic(relic_id):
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


func choices(rng: RandomNumberGenerator, count: int, current_round: int = 1) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for definition in catalog.definitions:
		if int(definition.unlock_round) > current_round or has_relic(String(definition.id)):
			continue
		var candidate: Dictionary = definition.duplicate(true)
		candidate["last_trigger_count"] = int(_opportunity_counts.get(String(definition.id), 0))
		pool.push_back(candidate)
	var result: Array[Dictionary] = []
	while not pool.is_empty() and result.size() < count:
		result.push_back(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return result


func stack_count(relic_id: String) -> int:
	return 1 if has_relic(relic_id) else 0


func has_relic(relic_id: String) -> bool:
	for instance in _acquired:
		if String(instance.definition.id) == relic_id:
			return true
	return false


func begin_run() -> void:
	_opportunity_counts.clear()
	_trigger_counts.clear()
	_clause_counts.clear()
	_metric_steps.clear()


func apply_run_start() -> void:
	var event := {
		"sequence": 0,
		"kind": &"run_start",
		"payload": {},
		"snapshot": {},
		"root_event_id": 0,
		"depth": 0,
		"ancestry": [],
	}
	_process_acquired(event)


func clear_all() -> void:
	_acquired.clear()
	begin_run()
	_next_instance_id = 1
	inventory_changed.emit(inventory_snapshot(), "")


func inventory_snapshot() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for instance in _acquired:
		snapshot.push_back(instance.duplicate(true))
	return snapshot


func trigger_counts() -> Dictionary:
	return _trigger_counts.duplicate(true)


func opportunity_counts() -> Dictionary:
	return _opportunity_counts.duplicate(true)


func _on_hook_emitted(event: Dictionary) -> void:
	if _effect_queue == null:
		return
	_count_opportunities(event)
	_process_acquired(event)


func _count_opportunities(event: Dictionary) -> void:
	for definition in catalog.definitions:
		var count := 0
		var clauses: Array = definition.clauses
		for clause_index in clauses.size():
			var clause: Dictionary = clauses[clause_index]
			var key := "catalog:%s:%d" % [definition.id, clause_index]
			count += _match_count(clause, event, key, true)
		if count > 0:
			var relic_id := String(definition.id)
			_opportunity_counts[relic_id] = int(_opportunity_counts.get(relic_id, 0)) + count


func _process_acquired(event: Dictionary) -> void:
	var ancestry: Array = event.get("ancestry", [])
	for instance in _acquired:
		var instance_id := int(instance.instance_id)
		if ancestry.has(instance_id):
			continue
		var definition: Dictionary = instance.definition
		var clauses: Array = definition.clauses
		for clause_index in clauses.size():
			var clause: Dictionary = clauses[clause_index]
			var key := "%d:%d" % [instance_id, clause_index]
			var count := _match_count(clause, event, key, true)
			for _step in count:
				_trigger_counts[definition.id] = int(_trigger_counts.get(definition.id, 0)) + 1
				_effect_queue.enqueue(_make_effect(instance, clause, event))


func _match_count(clause: Dictionary, event: Dictionary, key: String, mutate: bool) -> int:
	if StringName(clause.trigger) != StringName(event.kind):
		return 0
	var payload: Dictionary = event.get("payload", {})
	var required_kind := StringName(clause.get("target_kind", &"any"))
	if required_kind != &"any" and required_kind != StringName(payload.get("target_kind", &"")):
		return 0
	if clause.has("stat") and StringName(clause.stat) != StringName(payload.get("stat", &"")):
		return 0
	var count := 1
	if clause.has("at"):
		var previous := float(payload.get("previous", 0.0))
		var current := float(payload.get("current", 0.0))
		var at := float(clause.at)
		count = 1 if previous < at and current >= at else 0
	elif clause.has("interval") and INTERVAL_TRIGGERS.has(StringName(event.kind)):
		var interval := float(clause.interval)
		var metric := float(payload.get("current", payload.get("amount", 0.0)))
		var step := int(floor(metric / interval))
		var previous_step := int(_metric_steps.get(key, 0))
		count = maxi(0, step - previous_step)
		if clause.has("max_metric"):
			var max_step := int(floor(float(clause.max_metric) / interval))
			count = maxi(0, mini(step, max_step) - mini(previous_step, max_step))
		if mutate and step > previous_step:
			_metric_steps[key] = step
	if count <= 0:
		return 0
	if clause.has("max_triggers"):
		var used := int(_clause_counts.get(key, 0))
		count = mini(count, maxi(0, int(clause.max_triggers) - used))
	if mutate and count > 0:
		_clause_counts[key] = int(_clause_counts.get(key, 0)) + count
	return count


func _make_effect(instance: Dictionary, clause: Dictionary, event: Dictionary) -> Dictionary:
	var definition: Dictionary = instance.definition
	var ancestry: Array = event.get("ancestry", []).duplicate()
	ancestry.push_back(int(instance.instance_id))
	var effect := clause.duplicate(true)
	effect.erase("trigger")
	effect["source_instance_id"] = int(instance.instance_id)
	effect["source_relic_id"] = String(definition.id)
	effect["source_title"] = String(definition.title)
	effect["at"] = event.get("payload", {}).get("position")
	effect["target_body"] = event.get("payload", {}).get("target_body")
	effect["collision"] = event.get("payload", {}).duplicate(true)
	effect["root_event_id"] = int(event.get("root_event_id", event.get("sequence", 0)))
	effect["depth"] = int(event.get("depth", 0)) + 1
	effect["ancestry"] = ancestry
	return effect
