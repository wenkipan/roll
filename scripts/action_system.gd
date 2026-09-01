class_name ActionSystem
extends Node

signal actions_changed(actions: Array[Dictionary])
signal action_triggered(action: Dictionary)
signal loadout_changed(loadout: Dictionary)

const SLOT_COUNT := 5
const BACKPACK_SLOT := -1

var catalog := ActionCatalog.new()

var _event_queue: EventQueue
var _rng: RandomNumberGenerator
var _instances: Dictionary = {}
var _equipped: Array[String] = []
var _backpack: Array[String] = []
var _next_instance_id := 1

var _actions: Array[Action] = []
var _definition_by_action: Dictionary = {}
var _instance_by_action: Dictionary = {}
var _running := false


func configure(event_queue: EventQueue, rng: RandomNumberGenerator = null) -> void:
	_event_queue = event_queue
	_rng = rng
	if _rng == null:
		_rng = RandomNumberGenerator.new()
	if not _event_queue.event_dispatching.is_connected(_on_event):
		_event_queue.event_dispatching.connect(_on_event)
	_reset_equipped()
	loadout_changed.emit(loadout_snapshot())


func set_equipped(ids: Array) -> bool:
	if _running or ids.size() > SLOT_COUNT:
		return false
	var definitions: Array[Dictionary] = []
	for id in ids:
		var definition := catalog.by_id(String(id))
		if definition.is_empty():
			return false
		definitions.push_back(definition)

	_instances.clear()
	_reset_equipped()
	_backpack.clear()
	_next_instance_id = 1
	for slot in definitions.size():
		_equipped[slot] = _create_instance(String(definitions[slot].id))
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


func move_instance(instance_id: String, target_slot: int) -> bool:
	if _running or not _instances.has(instance_id):
		return false
	if target_slot < BACKPACK_SLOT or target_slot >= SLOT_COUNT:
		return false

	var source_slot := _equipped.find(instance_id)
	var source_backpack := _backpack.find(instance_id)
	if source_slot < 0 and source_backpack < 0:
		return false
	if target_slot == BACKPACK_SLOT:
		if source_backpack >= 0:
			return true
		_equipped[source_slot] = ""
		_backpack.push_back(instance_id)
		loadout_changed.emit(loadout_snapshot())
		return true
	if source_slot == target_slot:
		return true

	var displaced := _equipped[target_slot]
	_equipped[target_slot] = instance_id
	if source_slot >= 0:
		_equipped[source_slot] = displaced
	elif displaced.is_empty():
		_backpack.remove_at(source_backpack)
	else:
		_backpack[source_backpack] = displaced
	loadout_changed.emit(loadout_snapshot())
	return true


func loadout_snapshot() -> Dictionary:
	var slots: Array[Dictionary] = []
	for slot in SLOT_COUNT:
		var instance_id := _equipped[slot]
		if instance_id.is_empty():
			slots.push_back({})
			continue
		var entry := _entry_for(instance_id)
		entry["slot"] = slot
		slots.push_back(entry)
	var backpack: Array[Dictionary] = []
	for instance_id in _backpack:
		backpack.push_back(_entry_for(instance_id))
	return {"slot_count": SLOT_COUNT, "slots": slots, "backpack": backpack}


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
	_running = false
	for slot in SLOT_COUNT:
		var instance_id := _equipped[slot]
		if instance_id.is_empty():
			continue
		var definition := catalog.by_id(String(_instances[instance_id]))
		var action := Action.new()
		action.name = "Action%s" % instance_id.trim_prefix("action_instance_")
		add_child(action)
		action.configure(float(definition.cd), definition.effect, slot, _event_queue)
		_actions.push_back(action)
		_definition_by_action[action] = definition
		_instance_by_action[action] = instance_id
	actions_changed.emit(actions_snapshot())


func start_cooldowns() -> void:
	_running = true
	actions_changed.emit(actions_snapshot())


func stop_cooldowns() -> void:
	if not _running:
		return
	_running = false
	actions_changed.emit(actions_snapshot())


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
	result["instance_id"] = String(_instance_by_action.get(action, ""))
	result["id"] = String(definition.get("id", ""))
	result["title"] = String(definition.get("title", "动作"))
	result["description"] = String(definition.get("description", result.title))
	result["state"] = &"active" if _running else &"pending"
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


func random_action() -> Action:
	if _actions.is_empty():
		return null
	return _actions[_rng.randi_range(0, _actions.size() - 1)]


func is_running() -> bool:
	return _running


func _on_event(event: Dictionary) -> void:
	var data: Dictionary = event.get("data", {})
	match StringName(event.get("type", &"")):
		&"time_elapsed":
			if _running:
				_advance_all(float(data.get("delta", 0.0)))
		&"action_charge":
			if _running:
				_charge_action(data.get("target") as Action, float(data.get("seconds", 0.0)))
		&"action_changed":
			var changed_action := data.get("action") as Action
			if _running and _definition_by_action.has(changed_action):
				changed_action.advance_cooldown(0.0)
			actions_changed.emit(actions_snapshot())
		&"action_triggered":
			var action := data.get("action") as Action
			if action != null and _definition_by_action.has(action):
				action_triggered.emit(snapshot_for(action))


func _advance_all(seconds: float) -> void:
	var remaining := maxf(0.0, seconds)
	if remaining <= 0.0 or _actions.is_empty():
		return
	while remaining > 0.000001:
		var step := remaining
		for action in _actions:
			step = minf(step, action.remaining_cooldown())
		for action in _actions:
			action.advance_cooldown(step)
		remaining = maxf(0.0, remaining - step)
	actions_changed.emit(actions_snapshot())


func _charge_action(action: Action, seconds: float) -> void:
	if action == null or seconds <= 0.0 or not _definition_by_action.has(action):
		return
	action.advance_cooldown(seconds)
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
	}


func _reset_equipped() -> void:
	_equipped.clear()
	_equipped.resize(SLOT_COUNT)
	_equipped.fill("")


func _clear_actions() -> void:
	for action in _actions:
		if is_instance_valid(action):
			remove_child(action)
			action.free()
	_actions.clear()
	_definition_by_action.clear()
	_instance_by_action.clear()
