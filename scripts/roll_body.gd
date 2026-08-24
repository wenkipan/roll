class_name RollBody
extends RigidBody2D

signal contact_sampled(sample: Dictionary)

const BASE_HALF_WIDTH := 25.0
const BASE_HALF_HEIGHT := 33.0
const SUPERELASTIC_MIN_NORMAL_SPEED := 8.0
const MAX_LINEAR_SPEED := 2400.0
const MAX_ANGULAR_SPEED := 72.0
const GAMEPLAY_IMPULSE_SCALE := 0.75

var grounded := false
var released := false
var volume_points := 100.0
var friction := 1.09
var elasticity := 0.24
var mass_points := 100.0

var _collision: CollisionShape2D
var _material := PhysicsMaterial.new()
var _visual_scale := 1.0
var _last_stable_position := Vector2.ZERO
var _last_contact_frame := -1


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	contact_monitor = true
	max_contacts_reported = 12
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	linear_damp = 0.08
	angular_damp = 0.28
	can_sleep = true
	physics_material_override = _material
	_collision = CollisionShape2D.new()
	_collision.name = "EggCollision"
	var polygon := ConvexPolygonShape2D.new()
	polygon.points = _egg_points(1.0)
	_collision.shape = polygon
	add_child(_collision)
	apply_physical_stats(volume_points, friction, elasticity, mass_points)
	queue_redraw()


func set_preview(enabled: bool) -> void:
	freeze = enabled
	if _collision != null:
		_collision.disabled = enabled
	modulate.a = 0.72 if enabled else 1.0
	released = not enabled


func release_body() -> void:
	modulate.a = 1.0
	if _collision != null:
		_collision.set_deferred("disabled", false)
	freeze = false
	sleeping = false
	released = true
	_last_stable_position = position


func recover(at: Vector2, velocity := Vector2(520.0, -40.0)) -> void:
	freeze = false
	var transform := Transform2D(0.0, at)
	PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, transform)
	PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, velocity)
	PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	position = at
	linear_velocity = velocity
	angular_velocity = 0.0
	sleeping = false
	_last_stable_position = at


func apply_physical_stats(volume: float, new_friction: float, new_elasticity: float, new_mass_points: float) -> void:
	volume_points = volume
	friction = new_friction
	elasticity = new_elasticity
	mass_points = new_mass_points
	mass = maxf(0.1, mass_points / 100.0)
	_material.friction = clampf(friction, 0.0, 1.75)
	_material.bounce = clampf(elasticity, 0.0, 1.0)
	linear_damp = 0.01 + clampf(friction, 0.0, 1.75) * 0.08
	_visual_scale = clampf(sqrt(maxf(10.0, volume_points) / 100.0), 0.42, 3.8)
	if _collision != null:
		var polygon := _collision.shape as ConvexPolygonShape2D
		polygon.points = _egg_points(_visual_scale)
	queue_redraw()


func add_forward_speed(amount: float) -> void:
	linear_velocity.x = clampf(maxf(linear_velocity.x, 0.0) + amount, -MAX_LINEAR_SPEED, MAX_LINEAR_SPEED)
	sleeping = false


func multiply_forward_speed(factor: float) -> void:
	linear_velocity.x = clampf(linear_velocity.x * factor, -MAX_LINEAR_SPEED, MAX_LINEAR_SPEED)
	sleeping = false


func apply_gameplay_impulse(direction: StringName, amount: float) -> void:
	if amount <= 0.0:
		return
	var vector := Vector2.RIGHT * amount
	if direction == &"up":
		vector = Vector2.UP * amount
	apply_central_impulse(vector)
	sleeping = false


func add_upward_speed(amount: float) -> void:
	if amount <= 0.0:
		return
	linear_velocity.y = maxf(-MAX_LINEAR_SPEED, minf(linear_velocity.y, 0.0) - amount)
	sleeping = false


func add_forward_angular_speed(amount: float) -> void:
	if amount <= 0.0:
		return
	angular_velocity = minf(MAX_ANGULAR_SPEED, maxf(0.0, angular_velocity) + amount)
	sleeping = false


func stop_motion() -> void:
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	set_deferred("freeze", true)
	set_deferred("sleeping", true)
	released = false


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var current_position := state.transform.origin
	if not current_position.is_finite() or absf(current_position.x) > 20000.0 or absf(current_position.y) > 5000.0:
		var corrected := state.transform
		corrected.origin = _last_stable_position
		state.transform = corrected
		state.linear_velocity = Vector2.ZERO
		state.angular_velocity = 0.0
		state.sleeping = true
		return
	grounded = false
	var extra_bounce_ratio := maxf(0.0, elasticity - 1.0)
	var bounce_normal := Vector2.ZERO
	var bounce_speed := SUPERELASTIC_MIN_NORMAL_SPEED
	var samples: Dictionary = {}
	for index in state.get_contact_count():
		var normal := state.get_contact_local_normal(index)
		if normal.y < -0.35:
			grounded = true
		var collider := state.get_contact_collider_object(index)
		if collider is CollisionObject2D:
			var collider_velocity := state.get_contact_collider_velocity_at_position(index)
			var relative_velocity := state.linear_velocity - collider_velocity
			var closing_speed := maxf(0.0, relative_velocity.dot(normal))
			if closing_speed > 0.0:
				var effective_mass := mass
				if collider is RigidBody2D:
					var other_mass := (collider as RigidBody2D).mass
					effective_mass = mass * other_mass / maxf(0.001, mass + other_mass)
				var normal_impulse := effective_mass * closing_speed * GAMEPLAY_IMPULSE_SCALE
				var tangent := Vector2(-normal.y, normal.x)
				var tangent_impulse := absf(relative_velocity.dot(tangent)) * effective_mass
				var collider_id := collider.get_instance_id()
				var sample := {
					"target_body": collider,
					"target_id": collider_id,
					"target_kind": &"obstacle" if collider is ObstacleBody else &"platform",
					"position": state.get_contact_collider_position(index),
					"normal": normal,
					"tangent": tangent,
					"normal_impulse": normal_impulse,
					"tangent_impulse": tangent_impulse,
					"incoming_impulse": normal_impulse,
				}
				if not samples.has(collider_id) or float(samples[collider_id].incoming_impulse) < float(sample.incoming_impulse):
					samples[collider_id] = sample
		if extra_bounce_ratio <= 0.0:
			continue
		var bounce_relative := state.linear_velocity - state.get_contact_collider_velocity_at_position(index)
		var separating_speed := bounce_relative.dot(normal)
		if separating_speed > bounce_speed:
			bounce_normal = normal
			bounce_speed = separating_speed
	if released and Engine.get_physics_frames() != _last_contact_frame:
		_last_contact_frame = Engine.get_physics_frames()
		for sample in samples.values():
			contact_sampled.emit(sample)
	if bounce_normal != Vector2.ZERO:
		state.linear_velocity += bounce_normal * bounce_speed * extra_bounce_ratio
	if grounded:
		_last_stable_position = current_position + Vector2(0.0, -8.0)
		var rolling_speed := maxf(0.0, state.angular_velocity) * BASE_HALF_HEIGHT * _visual_scale
		if rolling_speed > state.linear_velocity.x:
			state.linear_velocity.x = rolling_speed
	state.linear_velocity = state.linear_velocity.limit_length(MAX_LINEAR_SPEED)
	state.angular_velocity = clampf(state.angular_velocity, -MAX_ANGULAR_SPEED, MAX_ANGULAR_SPEED)


func _draw() -> void:
	var points := _egg_points(_visual_scale)
	draw_colored_polygon(points, Color("fff2c7"))
	draw_polyline(PackedVector2Array(Array(points) + [points[0]]), Color("3b3946"), 3.0, true)
	draw_circle(Vector2(-7.0, 3.0) * _visual_scale, 5.0 * _visual_scale, Color("f26b4d"))
	draw_circle(Vector2(8.0, 12.0) * _visual_scale, 3.5 * _visual_scale, Color("e9b949"))
	draw_line(Vector2(-12.0, -10.0) * _visual_scale, Vector2(5.0, -17.0) * _visual_scale, Color(1.0, 1.0, 1.0, 0.7), 3.0 * _visual_scale, true)


func _egg_points(scale_factor: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in 28:
		var angle := TAU * float(index) / 28.0
		var y_normalized := sin(angle)
		var width_shape := 1.0 - 0.16 * maxf(0.0, -y_normalized)
		points.push_back(Vector2(cos(angle) * BASE_HALF_WIDTH * width_shape * scale_factor, y_normalized * BASE_HALF_HEIGHT * scale_factor))
	return points
