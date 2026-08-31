class_name WorldInteractionController
extends Node

signal egg_collision(sample: Dictionary)
signal obstacle_destroyed(sample: Dictionary)

var event_queue: EventQueue
var obstacle_pile: ObstaclePile
var egg: RollBody
var balance: GameBalance
var metrics: Dictionary = {}

var _registered: Dictionary = {}
var _active_egg_contacts: Dictionary = {}
var _active_obstacle_contacts: Dictionary = {}
var _passed: Dictionary = {}


func configure(new_event_queue: EventQueue, new_obstacle_pile: ObstaclePile, new_balance: GameBalance) -> void:
	event_queue = new_event_queue
	obstacle_pile = new_obstacle_pile
	balance = new_balance
	if not obstacle_pile.child_entered_tree.is_connected(_on_pile_child_entered):
		obstacle_pile.child_entered_tree.connect(_on_pile_child_entered)
	if not event_queue.event_dispatching.is_connected(_on_event):
		event_queue.event_dispatching.connect(_on_event)


func begin_run(new_egg: RollBody) -> void:
	egg = new_egg
	_registered.clear()
	_active_egg_contacts.clear()
	_active_obstacle_contacts.clear()
	_passed.clear()
	metrics = {"egg_hits": 0, "obstacle_hits": 0, "destroyed": 0, "passed": 0, "max_egg_impulse": 0.0, "max_egg_impact_speed": 0.0}
	if not egg.contact_sampled.is_connected(_on_egg_contact_sampled):
		egg.contact_sampled.connect(_on_egg_contact_sampled)
	for body in obstacle_pile.bodies():
		_register_obstacle(body)


func metrics_snapshot() -> Dictionary:
	return metrics.duplicate(true)


func resolve_obstacle_after_effects(target: ObstacleBody, sample: Dictionary, extra_normal_impulse: float = 0.0) -> void:
	event_queue.push(&"resolve_obstacle", {
		"target_body": target,
		"sample": sample.duplicate(true),
		"extra_normal_impulse": extra_normal_impulse,
	})
	event_queue.drain()


func _physics_process(_delta: float) -> void:
	var frame := Engine.get_physics_frames()
	_release_old_contacts(_active_egg_contacts, frame)
	_release_old_contacts(_active_obstacle_contacts, frame)
	if not is_instance_valid(egg) or not egg.released:
		return
	obstacle_pile.activate_groups_near_x(egg.global_position.x, balance.obstacle_activation_distance)
	var egg_left := egg.global_position.x - balance.egg_half_width * float(egg.get("_visual_scale"))
	for body_value in obstacle_pile.bodies():
		var body := body_value as ObstacleBody
		var id := body.get_instance_id()
		if _passed.has(id) or egg_left <= body.global_position.x + body.shape_radius:
			continue
		_passed[id] = true
		metrics.passed = int(metrics.passed) + 1
		event_queue.push(&"obstacle_passed", _obstacle_payload(body))
	if event_queue.pending_count() > 0:
		event_queue.drain()


func _on_event(event: Dictionary) -> void:
	var data: Dictionary = event.get("data", {})
	match StringName(event.get("type", &"")):
		&"resolve_obstacle":
			var target := data.get("target_body") as ObstacleBody
			if target == null or target.destroyed:
				return
			var sample: Dictionary = data.get("sample", {})
			var total := float(sample.get("incoming_impulse", 0.0)) + float(data.get("extra_normal_impulse", 0.0))
			if target.should_break(total):
				_destroy_obstacle(target, total, &"impulse")
		&"destroy_obstacles":
			_destroy_selected(data)
		&"obstacle_area_impulse":
			_apply_area_impulse(data)
		&"obstacle_impulse":
			_apply_obstacle_impulse(data)


func _destroy_selected(data: Dictionary) -> void:
	var mode := StringName(data.get("mode", &"front"))
	var candidates: Array[ObstacleBody] = []
	for body_value in obstacle_pile.bodies():
		var body := body_value as ObstacleBody
		if mode == &"contacting" and not _active_egg_contacts.has(body.get_instance_id()):
			continue
		if mode == &"front" and is_instance_valid(egg) and body.global_position.x <= egg.global_position.x:
			continue
		if bool(data.get("smaller_than_egg", false)) and _obstacle_volume(body) >= float(data.get("egg_volume", egg.volume_points if is_instance_valid(egg) else 0.0)):
			continue
		candidates.push_back(body)
	candidates.sort_custom(func(a: ObstacleBody, b: ObstacleBody) -> bool:
		return a.global_position.x < b.global_position.x
	)
	var count := candidates.size() if mode == &"contacting" else mini(int(data.get("count", 1)), candidates.size())
	for index in count:
		_destroy_obstacle(candidates[index], 0.0, &"action")


func _apply_area_impulse(data: Dictionary) -> void:
	if not is_instance_valid(egg):
		return
	var radius := maxf(0.0, float(data.get("radius", 0.0)))
	var amount := maxf(0.0, float(data.get("amount", 0.0)))
	for body_value in obstacle_pile.bodies():
		var body := body_value as ObstacleBody
		var offset := body.global_position - egg.global_position
		if offset.length() > radius:
			continue
		body.apply_central_impulse(offset.normalized() * amount)
		if body.should_break(amount):
			_destroy_obstacle(body, amount, &"area_impulse")


func _apply_obstacle_impulse(data: Dictionary) -> void:
	var target := data.get("target_body") as ObstacleBody
	if target == null or target.destroyed:
		return
	var amount := maxf(0.0, float(data.get("amount", 0.0)))
	var direction: Vector2 = data.get("direction", Vector2.RIGHT)
	target.apply_central_impulse(direction.normalized() * amount)
	if target.should_break(amount):
		_destroy_obstacle(target, amount, &"event_impulse")


func _on_pile_child_entered(node: Node) -> void:
	if node is ObstacleBody:
		_register_obstacle.call_deferred(node)


func _register_obstacle(body: ObstacleBody) -> void:
	if not is_instance_valid(body) or _registered.has(body.get_instance_id()):
		return
	_registered[body.get_instance_id()] = true
	if not body.contact_sampled.is_connected(_on_obstacle_contact_sampled):
		body.contact_sampled.connect(_on_obstacle_contact_sampled)


func _on_egg_contact_sampled(sample: Dictionary) -> void:
	if not is_instance_valid(egg) or not egg.released:
		return
	var impulse := float(sample.get("incoming_impulse", 0.0))
	if impulse < balance.minimum_gameplay_impulse:
		return
	var key := int(sample.target_id)
	var frame := Engine.get_physics_frames()
	if _active_egg_contacts.has(key):
		_active_egg_contacts[key] = frame
		return
	_active_egg_contacts[key] = frame
	metrics.egg_hits = int(metrics.egg_hits) + 1
	metrics.max_egg_impulse = maxf(float(metrics.max_egg_impulse), impulse)
	metrics.max_egg_impact_speed = maxf(float(metrics.max_egg_impact_speed), impulse / maxf(0.001, egg.mass))
	var payload := sample.duplicate(true)
	var target := sample.get("target_body") as ObstacleBody
	if target != null:
		payload.merge(_obstacle_payload(target), true)
	payload["speed_lost"] = impulse / maxf(0.001, egg.mass)
	egg_collision.emit(payload)
	event_queue.push(&"collision", payload)
	event_queue.drain()
	if target != null:
		event_queue.push(&"resolve_obstacle", {"target_body": target, "sample": payload})
		event_queue.drain()


func _on_obstacle_contact_sampled(sample: Dictionary) -> void:
	var source := sample.get("source_body") as ObstacleBody
	var target := sample.get("target_body") as ObstacleBody
	if source == null or target == null or source.destroyed or target.destroyed:
		return
	var low := mini(source.get_instance_id(), target.get_instance_id())
	var high := maxi(source.get_instance_id(), target.get_instance_id())
	var key := "%d:%d" % [low, high]
	var frame := Engine.get_physics_frames()
	if _active_obstacle_contacts.has(key):
		_active_obstacle_contacts[key] = frame
		return
	_active_obstacle_contacts[key] = frame
	metrics.obstacle_hits = int(metrics.obstacle_hits) + 1
	if target.should_break(float(sample.incoming_impulse)):
		_destroy_obstacle(target, float(sample.incoming_impulse), &"chain")


func _destroy_obstacle(body: ObstacleBody, impulse: float, reason: StringName) -> void:
	if not is_instance_valid(body) or body.destroyed:
		return
	var payload := _obstacle_payload(body)
	payload["incoming_impulse"] = impulse
	payload["reason"] = reason
	body.disable_body()
	metrics.destroyed = int(metrics.destroyed) + 1
	event_queue.push(&"obstacle_destroyed", payload)
	obstacle_destroyed.emit(payload)
	body.queue_free()


func _obstacle_payload(body: ObstacleBody) -> Dictionary:
	return {
		"target_body": body,
		"position": body.global_position,
		"destruction_threshold": body.destruction_threshold,
		"color_kind": StringName(body.color_kind),
		"target_volume": _obstacle_volume(body),
	}


func _obstacle_volume(body: ObstacleBody) -> float:
	return pow(body.shape_radius / 32.0, 2.0) * 100.0


func _release_old_contacts(contacts: Dictionary, frame: int) -> void:
	for key in contacts.keys():
		if frame - int(contacts[key]) >= balance.contact_release_frames:
			contacts.erase(key)
