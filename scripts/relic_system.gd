class_name RelicSystem
extends Node

signal inventory_changed(instances: Array, changed_relic_id: String)

var catalog := RelicCatalog.new()
var acquired: Array[Dictionary]:
	get: return inventory_snapshot()

var _hook_bus: HookBus
var _effect_queue: EffectQueue
var _next_instance_id := 1
var _provider_bands: Dictionary = {}
var _acquired: Array[Dictionary] = []


func configure(hook_bus: HookBus, effect_queue: EffectQueue) -> void:
	_hook_bus = hook_bus
	_effect_queue = effect_queue
	if not _hook_bus.hook_emitted.is_connected(_on_hook_emitted):
		_hook_bus.hook_emitted.connect(_on_hook_emitted)


func add_relic(definition: Dictionary) -> Dictionary:
	var instance := {
		"instance_id": _next_instance_id,
		"definition": definition.duplicate(true),
		"order": _acquired.size(),
	}
	_next_instance_id += 1
	_acquired.push_back(instance)
	inventory_changed.emit(inventory_snapshot(), String(definition.id))
	return instance.duplicate(true)


func choices(rng: RandomNumberGenerator, count: int) -> Array[Dictionary]:
	var pool := catalog.definitions.duplicate(true)
	var result: Array[Dictionary] = []
	while not pool.is_empty() and result.size() < count:
		var index := rng.randi_range(0, pool.size() - 1)
		result.push_back(pool.pop_at(index))
	return result


func begin_run() -> void:
	_provider_bands.clear()


func clear_all() -> void:
	_acquired.clear()
	_provider_bands.clear()
	_next_instance_id = 1
	inventory_changed.emit(inventory_snapshot(), "")


func inventory_snapshot() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for instance in _acquired:
		snapshot.push_back(instance.duplicate(true))
	return snapshot


func _on_hook_emitted(event: Dictionary) -> void:
	if _effect_queue == null:
		return
	for instance in _acquired:
		var definition: Dictionary = instance.definition
		if definition.get("stateful_airborne", false):
			_process_airborne_state(instance, event)
		elif definition.get("provider", false):
			_process_provider(instance, event)
		elif StringName(definition.hook) == event.kind:
			if definition.get("requires_grounded", false) and not bool(event.snapshot.get("grounded", false)):
				continue
			_queue_trigger_effect(instance, event)


func _queue_trigger_effect(instance: Dictionary, event: Dictionary) -> void:
	var definition: Dictionary = instance.definition
	var steps := maxi(1, int(event.payload.get("steps", 1)))
	var effect := _base_effect(instance)
	effect["effect"] = definition.effect
	if definition.effect == "multiply_velocity" or definition.effect == "multiply_angular_velocity":
		effect["factor"] = pow(float(definition.value), steps)
	elif definition.effect == "jump":
		effect["amount"] = float(definition.value) * steps
	else:
		effect["target"] = definition.target
		effect["amount"] = float(definition.value) * steps
	_effect_queue.enqueue(effect)


func _process_provider(instance: Dictionary, event: Dictionary) -> void:
	var definition: Dictionary = instance.definition
	var source: String = definition.source
	var relevant := false
	if source == "physical_angular_speed":
		relevant = event.kind == &"motion_sample" or event.kind == &"run_started"
	else:
		relevant = event.kind == &"stats_changed" or event.kind == &"run_started"
	if not relevant:
		return

	var source_value := absf(float(event.snapshot.get(source, 0.0)))
	var desired_bands := maxi(0, int(floor(source_value / float(definition.step))))
	var key := int(instance.instance_id)
	var previous_bands := int(_provider_bands.get(key, 0))
	if desired_bands == previous_bands:
		return
	_provider_bands[key] = desired_bands
	var effect := _base_effect(instance)
	effect["effect"] = "add_stat_percent"
	effect["target"] = definition.target
	effect["amount"] = float(desired_bands - previous_bands) * float(definition.value)
	_effect_queue.enqueue(effect)


func _process_airborne_state(instance: Dictionary, event: Dictionary) -> void:
	if event.kind != &"airborne_started" and event.kind != &"airborne_ended":
		return
	var definition: Dictionary = instance.definition
	var effect := _base_effect(instance)
	effect["effect"] = "add_stat_percent"
	effect["target"] = definition.target
	effect["amount"] = float(definition.value) if event.kind == &"airborne_started" else -float(definition.value)
	effect["silent"] = event.kind == &"airborne_ended"
	_effect_queue.enqueue(effect)


func _base_effect(instance: Dictionary) -> Dictionary:
	var definition: Dictionary = instance.definition
	return {
		"source_instance_id": int(instance.instance_id),
		"source_relic_id": String(definition.id),
		"source_title": String(definition.title),
		"source_icon": String(definition.icon),
		"source_description": String(definition.description),
	}
