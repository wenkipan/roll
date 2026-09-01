class_name WorldInteractionController
extends Node

signal egg_collision(sample: Dictionary)
signal obstacle_destroyed(sample: Dictionary)

var event_queue: EventQueue
var block_map: BlockMap
var egg: RollBody
var balance: GameBalance
var metrics: Dictionary = {}

var _registered_eggs: Dictionary = {}
var _active_egg_contacts: Dictionary = {}
var _touched_blocks: Dictionary = {}
var _passed_blocks: Dictionary = {}


func configure(new_event_queue: EventQueue, new_block_map: BlockMap, new_balance: GameBalance) -> void:
	event_queue = new_event_queue
	block_map = new_block_map
	balance = new_balance
	if not event_queue.event_dispatching.is_connected(_on_event):
		event_queue.event_dispatching.connect(_on_event)


func begin_round() -> void:
	egg = null
	_registered_eggs.clear()
	_active_egg_contacts.clear()
	_touched_blocks.clear()
	_passed_blocks.clear()
	metrics = {
		"egg_hits": 0,
		"obstacle_hits": 0,
		"destroyed": 0,
		"passed": 0,
		"max_egg_impulse": 0.0,
		"max_egg_impact_speed": 0.0,
	}


func register_egg(new_egg: RollBody, make_active := true) -> void:
	if not is_instance_valid(new_egg):
		return
	_registered_eggs[new_egg.get_instance_id()] = new_egg
	var callback := Callable(self, "_on_egg_contact_sampled").bind(new_egg)
	if not new_egg.contact_sampled.is_connected(callback):
		new_egg.contact_sampled.connect(callback)
	if make_active:
		egg = new_egg


func unregister_egg(old_egg: RollBody) -> void:
	if not is_instance_valid(old_egg):
		return
	_registered_eggs.erase(old_egg.get_instance_id())
	for key in _active_egg_contacts.keys():
		if _active_egg_contacts[key].get("egg") == old_egg:
			_active_egg_contacts.erase(key)
	for key in _touched_blocks.keys():
		if _touched_blocks[key].get("source_egg") == old_egg:
			_touched_blocks.erase(key)
	if egg == old_egg:
		egg = null


func metrics_snapshot() -> Dictionary:
	return metrics.duplicate(true)


func resolve_obstacle_after_effects(target: Variant, sample: Dictionary, extra_normal_impulse: float = 0.0) -> void:
	event_queue.push(&"resolve_obstacle", {
		"sample": sample.duplicate(true),
		"extra_normal_impulse": extra_normal_impulse,
		"source_egg": target if target is RollBody else sample.get("source_egg"),
	})
	event_queue.drain()


func _physics_process(_delta: float) -> void:
	_release_old_contacts(Engine.get_physics_frames())
	_emit_passed_blocks()


func _on_event(event: Dictionary) -> void:
	var data: Dictionary = event.get("data", {})
	match StringName(event.get("type", &"")):
		&"resolve_obstacle":
			var sample: Dictionary = data.get("sample", {})
			var cell: Vector2i = sample.get("target_cell", BlockMap.EMPTY_CELL)
			var total := float(sample.get("incoming_impulse", 0.0)) \
				+ float(data.get("extra_normal_impulse", 0.0))
			if block_map.should_break(cell, total):
				_destroy_block(cell, total, &"impulse", _event_egg(data, sample))
		&"destroy_obstacles":
			_destroy_selected(data)
		&"obstacle_area_impulse":
			_apply_area_impulse(data)
		&"obstacle_impulse":
			_apply_obstacle_impulse(data)


func _destroy_selected(data: Dictionary) -> void:
	var source_egg := _event_egg(data)
	if not is_instance_valid(source_egg):
		return
	var mode := StringName(data.get("mode", &"front"))
	var candidates: Array[Vector2i] = []
	if mode == &"contacting":
		for contact in _active_egg_contacts.values():
			if contact.get("egg") != source_egg:
				continue
			var cell: Vector2i = contact.cell
			if block_map.has_cell(cell) and not candidates.has(cell):
				candidates.push_back(cell)
	else:
		candidates = block_map.cells_in_front(
			source_egg.global_position,
			Vector2(1.0, 0.35),
			int(data.get("count", 1))
		)
	var limit := candidates.size() if mode == &"contacting" else mini(int(data.get("count", 1)), candidates.size())
	for index in limit:
		var cell := candidates[index]
		if bool(data.get("smaller_than_egg", false)):
			var payload := block_map.payload_for(cell)
			if float(payload.get("target_volume", 100.0)) >= source_egg.volume_points:
				continue
		_destroy_block(cell, 0.0, &"action", source_egg)


func _apply_area_impulse(data: Dictionary) -> void:
	var source_egg := _event_egg(data)
	if not is_instance_valid(source_egg):
		return
	var radius := maxf(0.0, float(data.get("radius", 0.0)))
	var amount := maxf(0.0, float(data.get("amount", 0.0)))
	for cell in block_map.cells_in_radius(source_egg.global_position, radius):
		if block_map.should_break(cell, amount):
			_destroy_block(cell, amount, &"area_impulse", source_egg)


func _apply_obstacle_impulse(data: Dictionary) -> void:
	var cell: Vector2i = data.get("target_cell", BlockMap.EMPTY_CELL)
	if cell == BlockMap.EMPTY_CELL:
		return
	var amount := maxf(0.0, float(data.get("amount", 0.0)))
	if block_map.should_break(cell, amount):
		_destroy_block(cell, amount, &"event_impulse", _event_egg(data))


func _on_egg_contact_sampled(sample: Dictionary, source_egg: RollBody = null) -> void:
	if source_egg == null:
		source_egg = egg
	if not is_instance_valid(source_egg) or not source_egg.released:
		return
	var impulse := float(sample.get("incoming_impulse", 0.0))
	if impulse < balance.minimum_gameplay_impulse:
		return
	var cell: Vector2i = sample.get("target_cell", BlockMap.EMPTY_CELL)
	var estimated := bool(sample.get("estimated", false))
	if estimated and (cell == BlockMap.EMPTY_CELL or not block_map.should_break(cell, impulse)):
		return
	var target_key: Variant = sample.get("target_id", 0)
	var key := "%d:%s" % [source_egg.get_instance_id(), str(target_key)]
	var frame := Engine.get_physics_frames()
	if _active_egg_contacts.has(key):
		_active_egg_contacts[key].frame = frame
		return
	_active_egg_contacts[key] = {"frame": frame, "cell": cell, "egg": source_egg}
	metrics.egg_hits = int(metrics.egg_hits) + 1
	metrics.max_egg_impulse = maxf(float(metrics.max_egg_impulse), impulse)
	metrics.max_egg_impact_speed = maxf(float(metrics.max_egg_impact_speed), impulse / maxf(0.001, source_egg.mass))
	var payload := sample.duplicate(true)
	payload["source_egg"] = source_egg
	payload["damages_egg"] = not estimated
	if cell != BlockMap.EMPTY_CELL:
		payload.merge(block_map.payload_for(cell), true)
		_touched_blocks[key] = payload.duplicate(true)
	payload["speed_lost"] = impulse / maxf(0.001, source_egg.mass)
	egg_collision.emit(payload)
	event_queue.push(&"collision", payload)
	event_queue.drain()
	if cell != BlockMap.EMPTY_CELL:
		event_queue.push(&"resolve_obstacle", {"sample": payload})
		event_queue.drain()


func _destroy_block(cell: Vector2i, impulse: float, reason: StringName, source_egg: RollBody = null) -> void:
	var payload := block_map.payload_for(cell)
	if payload.is_empty() or not block_map.destroy_cell(cell):
		return
	payload["incoming_impulse"] = impulse
	payload["reason"] = reason
	if is_instance_valid(source_egg):
		payload["source_egg"] = source_egg
	metrics.destroyed = int(metrics.destroyed) + 1
	event_queue.push(&"obstacle_destroyed", payload)
	obstacle_destroyed.emit(payload)


func _release_old_contacts(frame: int) -> void:
	for key in _active_egg_contacts.keys():
		var contact: Dictionary = _active_egg_contacts[key]
		if frame - int(contact.frame) >= balance.contact_release_frames:
			_active_egg_contacts.erase(key)


func _emit_passed_blocks() -> void:
	var direction := Vector2(1.0, 0.35).normalized()
	for key in _touched_blocks:
		if _passed_blocks.has(key):
			continue
		var payload: Dictionary = _touched_blocks[key]
		var source_egg := payload.get("source_egg") as RollBody
		if not is_instance_valid(source_egg) or not source_egg.released:
			continue
		var egg_radius := maxf(balance.egg_half_width, balance.egg_half_height) \
			* float(source_egg.get("_visual_scale"))
		var cell: Vector2i = payload.target_cell
		if not block_map.has_cell(cell):
			continue
		var block_position: Vector2 = payload.position
		if (source_egg.global_position - block_position).dot(direction) <= egg_radius + float(BlockMap.TILE_SIZE) * 0.5:
			continue
		_passed_blocks[key] = true
		metrics.passed = int(metrics.passed) + 1
		event_queue.push(&"obstacle_passed", payload)
	if event_queue.pending_count() > 0:
		event_queue.drain()


func _event_egg(data: Dictionary, nested: Dictionary = {}) -> RollBody:
	var candidate: Variant = data.get("source_egg", nested.get("source_egg"))
	if candidate is RollBody and is_instance_valid(candidate):
		return candidate as RollBody
	return egg if is_instance_valid(egg) else null
