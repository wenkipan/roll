class_name RollBody
extends RigidBody2D

signal contact_sampled(sample: Dictionary)

const DEFAULT_BALANCE: GameBalance = preload("res://config/game_balance.tres")
const MAX_PREDICTED_CONTACTS_PER_STEP := 8

var balance: GameBalance = DEFAULT_BALANCE
var grounded := false
var released := false
var volume_points := 0.0
var friction := 0.0
var elasticity := 0.0
var mass_points := 0.0

var _collision: CollisionShape2D
var _material := PhysicsMaterial.new()
var _visual_scale := 1.0
var _last_stable_position := Vector2.ZERO
var _last_contact_frame := -1


func _ready() -> void:
	volume_points = balance.base_volume
	friction = balance.base_friction
	elasticity = balance.base_elasticity
	mass_points = balance.base_mass
	collision_layer = 2
	collision_mask = 1 | 4
	contact_monitor = true
	max_contacts_reported = 12
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	angular_damp = balance.egg_angular_damp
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


func recover(at: Vector2, velocity: Variant = null) -> void:
	freeze = false
	var target_velocity: Vector2 = balance.recovery_velocity if velocity == null else velocity as Vector2
	var transform := Transform2D(0.0, at)
	PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, transform)
	PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, target_velocity)
	PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	position = at
	linear_velocity = target_velocity
	angular_velocity = 0.0
	sleeping = false
	_last_stable_position = at


func apply_physical_stats(volume: float, new_friction: float, new_elasticity: float, new_mass_points: float) -> void:
	volume_points = volume
	friction = new_friction
	elasticity = new_elasticity
	mass_points = new_mass_points
	mass = maxf(0.1, mass_points / balance.mass_points_per_physics_mass)
	_material.friction = clampf(friction, balance.friction_limits.x, balance.friction_limits.y)
	_material.bounce = clampf(elasticity, 0.0, 1.0)
	linear_damp = balance.egg_linear_damp_base
	angular_damp = balance.egg_angular_damp
	_visual_scale = clampf(
		sqrt(maxf(balance.egg_visual_volume_floor, volume_points) / maxf(0.001, balance.base_volume)),
		balance.egg_min_visual_scale,
		balance.egg_max_visual_scale
	)
	if _collision != null:
		var polygon := _collision.shape as ConvexPolygonShape2D
		polygon.points = _egg_points(_visual_scale)
	queue_redraw()


func add_forward_speed(amount: float) -> void:
	linear_velocity.x = clampf(maxf(linear_velocity.x, 0.0) + amount, -balance.max_linear_speed, balance.max_linear_speed)
	sleeping = false


func multiply_forward_speed(factor: float) -> void:
	linear_velocity.x = clampf(linear_velocity.x * factor, -balance.max_linear_speed, balance.max_linear_speed)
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
	linear_velocity.y = maxf(-balance.max_linear_speed, minf(linear_velocity.y, 0.0) - amount)
	sleeping = false


func add_forward_angular_speed(amount: float) -> void:
	if amount <= 0.0:
		return
	angular_velocity = minf(balance.max_angular_speed, maxf(0.0, angular_velocity) + amount)
	sleeping = false


func stop_motion() -> void:
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	set_deferred("freeze", true)
	set_deferred("sleeping", true)
	released = false


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var current_position := state.transform.origin
	if not current_position.is_finite() \
			or absf(current_position.x) > balance.world_x_safety_limit \
			or absf(current_position.y) > balance.world_y_safety_limit:
		var corrected := state.transform
		corrected.origin = _last_stable_position
		state.transform = corrected
		state.linear_velocity = Vector2.ZERO
		state.angular_velocity = 0.0
		state.sleeping = true
		return
	if released:
		_sample_predicted_contacts(state)
	grounded = false
	var extra_bounce_ratio := maxf(0.0, elasticity - 1.0)
	var bounce_normal := Vector2.ZERO
	var bounce_speed := balance.superelastic_min_normal_speed
	var samples: Dictionary = {}
	for index in state.get_contact_count():
		var normal := state.get_contact_local_normal(index)
		if normal.y < -0.35:
			grounded = true
		var collider := state.get_contact_collider_object(index)
		var collider_rid := state.get_contact_collider(index)
		var contact_impulse := state.get_contact_impulse(index)
		var total_impulse := contact_impulse.length()
		var normal_impulse := absf(contact_impulse.dot(normal))
		if total_impulse > 0.0 and collider != null:
			var tangent := Vector2(-normal.y, normal.x)
			var tangent_impulse := absf(contact_impulse.dot(tangent))
			var contact_position := state.get_contact_collider_position(index)
			var target_id: Variant = collider.get_instance_id()
			var target_kind := &"platform"
			var target_cell := BlockMap.EMPTY_CELL
			if collider is BlockMap:
				target_cell = (collider as BlockMap).cell_from_contact(collider_rid, contact_position, normal)
				if target_cell == BlockMap.EMPTY_CELL:
					continue
				target_id = (collider as BlockMap).cell_key(target_cell)
				target_kind = &"obstacle"
			var sample := {
				"target_body": collider,
				"target_id": target_id,
				"target_cell": target_cell,
				"target_kind": target_kind,
				"collider_rid": collider_rid,
				"position": contact_position,
				"normal": normal,
				"tangent": tangent,
				"normal_impulse": normal_impulse,
				"tangent_impulse": tangent_impulse,
				"incoming_impulse": total_impulse,
			}
			if not samples.has(target_id) or float(samples[target_id].incoming_impulse) < float(sample.incoming_impulse):
				samples[target_id] = sample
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
		var rolling_speed := maxf(0.0, state.angular_velocity) * balance.egg_half_height * _visual_scale
		if rolling_speed > state.linear_velocity.x:
			state.linear_velocity.x = rolling_speed
	state.linear_velocity = state.linear_velocity.limit_length(balance.max_linear_speed)
	state.angular_velocity = clampf(state.angular_velocity, -balance.max_angular_speed, balance.max_angular_speed)


func _sample_predicted_contacts(state: PhysicsDirectBodyState2D) -> void:
	var motion := state.linear_velocity * state.step
	if motion.is_zero_approx():
		return
	var parameters := PhysicsTestMotionParameters2D.new()
	parameters.from = state.transform
	parameters.motion = motion
	for _attempt in MAX_PREDICTED_CONTACTS_PER_STEP:
		var result := PhysicsTestMotionResult2D.new()
		if not PhysicsServer2D.body_test_motion(get_rid(), parameters, result):
			return
		var collider := result.get_collider()
		if collider == null:
			return
		var normal := result.get_collision_normal()
		var tangent := Vector2(-normal.y, normal.x)
		var relative_velocity := state.linear_velocity - result.get_collider_velocity()
		var relative_speed := relative_velocity.length()
		var estimated_impulse := mass * relative_speed * balance.predicted_impulse_multiplier
		if estimated_impulse <= 0.0:
			return
		var collider_rid := result.get_collider_rid()
		var contact_position := result.get_collision_point()
		var target_id: Variant = collider.get_instance_id()
		var target_kind := &"platform"
		var target_cell := BlockMap.EMPTY_CELL
		var target_map := collider as BlockMap
		if target_map != null:
			target_cell = target_map.cell_from_contact(collider_rid, contact_position, normal)
			if target_cell == BlockMap.EMPTY_CELL:
				return
			target_id = target_map.cell_key(target_cell)
			target_kind = &"obstacle"
		contact_sampled.emit({
			"target_body": collider,
			"target_id": target_id,
			"target_cell": target_cell,
			"target_kind": target_kind,
			"collider_rid": collider_rid,
			"position": contact_position,
			"normal": normal,
			"tangent": tangent,
			"normal_impulse": mass * absf(relative_velocity.dot(normal)) * balance.predicted_impulse_multiplier,
			"tangent_impulse": mass * absf(relative_velocity.dot(tangent)) * balance.predicted_impulse_multiplier,
			"incoming_impulse": estimated_impulse,
			"relative_speed": relative_speed,
			"physics_mass": mass,
			"estimated": true,
		})
		if target_map == null or target_map.has_cell(target_cell):
			return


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
		points.push_back(Vector2(
			cos(angle) * balance.egg_half_width * width_shape * scale_factor,
			y_normalized * balance.egg_half_height * scale_factor
		))
	return points
