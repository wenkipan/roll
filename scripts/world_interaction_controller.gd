class_name WorldInteractionController
extends Node

signal egg_collision(sample: Dictionary)
signal obstacle_destroyed(sample: Dictionary)

var hook_bus: HookBus
var obstacle_pile: ObstaclePile
var drain_effects: Callable
var egg: RollBody
var balance: GameBalance
var metrics: Dictionary = {}

var _registered: Dictionary = {}
var _active_egg_contacts: Dictionary = {}
var _active_obstacle_contacts: Dictionary = {}


func configure(
	new_hook_bus: HookBus,
	new_obstacle_pile: ObstaclePile,
	new_drain_effects: Callable,
	new_balance: GameBalance
) -> void:
	hook_bus = new_hook_bus
	obstacle_pile = new_obstacle_pile
	drain_effects = new_drain_effects
	balance = new_balance
	if not obstacle_pile.child_entered_tree.is_connected(_on_pile_child_entered):
		obstacle_pile.child_entered_tree.connect(_on_pile_child_entered)


func begin_run(new_egg: RollBody) -> void:
	egg = new_egg
	_registered.clear()
	_active_egg_contacts.clear()
	_active_obstacle_contacts.clear()
	metrics = {"egg_hits": 0, "obstacle_hits": 0, "destroyed": 0, "max_egg_impulse": 0.0, "max_egg_impact_speed": 0.0}
	if not egg.contact_sampled.is_connected(_on_egg_contact_sampled):
		egg.contact_sampled.connect(_on_egg_contact_sampled)
	for body in obstacle_pile.bodies():
		_register_obstacle(body)


func metrics_snapshot() -> Dictionary:
	return metrics.duplicate(true)


func _physics_process(_delta: float) -> void:
	var frame := Engine.get_physics_frames()
	_release_old_contacts(_active_egg_contacts, frame)
	_release_old_contacts(_active_obstacle_contacts, frame)
	if is_instance_valid(egg) and egg.released:
		obstacle_pile.activate_groups_near_x(egg.global_position.x, balance.obstacle_activation_distance)


func apply_world_effect(effect: Dictionary) -> bool:
	var action := StringName(effect.get("action", &""))
	if action not in [&"destroy_below_shell", &"obstacle_impulse"]:
		return false
	var target := effect.get("target_body") as ObstacleBody
	if target == null or target.destroyed:
		return true
	if action == &"destroy_below_shell":
		var shell_threshold := float(effect.get("shell_threshold", 0.0))
		if target.destruction_threshold < shell_threshold:
			_destroy_obstacle(target, float(effect.get("incoming_impulse", 0.0)), &"shell_threshold")
		return true
	var collision: Dictionary = effect.get("collision", {})
	var normal: Vector2 = collision.get("normal", Vector2.RIGHT)
	var component := StringName(effect.get("component", &"normal"))
	var impulse := Vector2.ZERO
	if component == &"normal":
		var amount := float(effect.get("amount", 0.0))
		impulse = -normal * amount
		var incoming := float(collision.get("incoming_impulse", 0.0))
		if target.should_break(incoming + amount):
			_destroy_obstacle(target, incoming + amount, &"relic_impulse")
			return true
	else:
		var tangent: Vector2 = collision.get("tangent", Vector2.DOWN)
		var base_tangent := float(collision.get("tangent_impulse", 0.0))
		impulse = tangent * base_tangent * maxf(0.0, float(effect.get("factor", 1.0)) - 1.0)
	target.apply_central_impulse(impulse)
	return true


func resolve_obstacle_after_effects(target: ObstacleBody, sample: Dictionary, extra_normal_impulse: float = 0.0) -> void:
	if target == null or target.destroyed:
		return
	var total_impulse := float(sample.incoming_impulse) + extra_normal_impulse
	if target.should_break(total_impulse):
		_destroy_obstacle(target, total_impulse, &"impulse")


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
	egg_collision.emit(sample)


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
	var at := body.global_position
	var threshold := body.destruction_threshold
	body.disable_body()
	metrics.destroyed = int(metrics.destroyed) + 1
	var payload := {
		"target_body": body,
		"position": at,
		"incoming_impulse": impulse,
		"destruction_threshold": threshold,
		"reason": reason,
	}
	hook_bus.publish(&"obstacle_destroyed", payload, _egg_snapshot())
	drain_effects.call()
	obstacle_destroyed.emit(payload)
	body.queue_free()


func _egg_snapshot() -> Dictionary:
	if not is_instance_valid(egg):
		return {}
	return {"grounded": egg.grounded, "egg_velocity_x": egg.linear_velocity.x}


func _release_old_contacts(contacts: Dictionary, frame: int) -> void:
	for key in contacts.keys():
		if frame - int(contacts[key]) >= balance.contact_release_frames:
			contacts.erase(key)
