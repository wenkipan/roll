class_name RollBody
extends RigidBody2D

const BASE_HALF_WIDTH := 25.0
const BASE_HALF_HEIGHT := 33.0
const SUPERELASTIC_MIN_NORMAL_SPEED := 8.0

var grounded := false
var released := false
var volume_points := 100.0
var friction_points := 34.0
var elasticity_points := 24.0

var _collision: CollisionShape2D
var _material := PhysicsMaterial.new()
var _visual_scale := 1.0
var _pending_linear_ratio := 1.0
var _pending_angular_ratio := 1.0


func _ready() -> void:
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
	apply_physical_stats(volume_points, friction_points, elasticity_points, 1.0)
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


func apply_physical_stats(volume: float, friction: float, elasticity: float, new_mass: float) -> void:
	volume_points = volume
	friction_points = friction
	elasticity_points = elasticity
	mass = maxf(0.05, new_mass)
	_material.friction = clampf(friction_points / 100.0, 0.0, 2.0)
	_material.bounce = clampf(elasticity_points / 100.0, 0.0, 1.0)
	_visual_scale = clampf(sqrt(maxf(10.0, volume_points) / 100.0), 0.42, 3.8)
	if _collision != null:
		var polygon := _collision.shape as ConvexPolygonShape2D
		polygon.points = _egg_points(_visual_scale)
	queue_redraw()


func multiply_current_velocity(factor: float) -> void:
	if linear_velocity.length() > 1.0:
		linear_velocity *= factor
	else:
		_pending_linear_ratio *= factor
	sleeping = false


func multiply_current_angular_velocity(factor: float) -> void:
	if absf(angular_velocity) > 0.02:
		angular_velocity *= factor
	else:
		_pending_angular_ratio *= factor
	sleeping = false


func jump(upward_speed: float) -> bool:
	if not grounded:
		return false
	linear_velocity.y = minf(linear_velocity.y, 0.0) - upward_speed
	sleeping = false
	return true


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	grounded = false
	var extra_bounce_ratio := maxf(0.0, elasticity_points / 100.0 - 1.0)
	var bounce_normal := Vector2.ZERO
	var bounce_speed := SUPERELASTIC_MIN_NORMAL_SPEED
	for index in state.get_contact_count():
		var normal := state.get_contact_local_normal(index)
		if normal.y < -0.35:
			grounded = true
		if extra_bounce_ratio <= 0.0:
			continue
		var relative_velocity := state.linear_velocity - state.get_contact_collider_velocity_at_position(index)
		var separating_speed := relative_velocity.dot(normal)
		if separating_speed > bounce_speed:
			bounce_normal = normal
			bounce_speed = separating_speed
	if bounce_normal != Vector2.ZERO:
		state.linear_velocity += bounce_normal * bounce_speed * extra_bounce_ratio
	if _pending_linear_ratio != 1.0 and state.linear_velocity.length() > 2.0:
		state.linear_velocity *= _pending_linear_ratio
		_pending_linear_ratio = 1.0
	if _pending_angular_ratio != 1.0 and absf(state.angular_velocity) > 0.02:
		state.angular_velocity *= _pending_angular_ratio
		_pending_angular_ratio = 1.0


func _draw() -> void:
	var points := _egg_points(_visual_scale)
	draw_colored_polygon(points, Color("fff2c7"))
	draw_polyline(PackedVector2Array(Array(points) + [points[0]]), Color("3b3946"), 3.0, true)
	draw_circle(Vector2(-7.0, 3.0) * _visual_scale, 5.0 * _visual_scale, Color("f26b4d"))
	draw_circle(Vector2(8.0, 12.0) * _visual_scale, 3.5 * _visual_scale, Color("e9b949"))
	draw_line(
		Vector2(-12.0, -10.0) * _visual_scale,
		Vector2(5.0, -17.0) * _visual_scale,
		Color(1.0, 1.0, 1.0, 0.7),
		3.0 * _visual_scale,
		true
	)


func _egg_points(scale_factor: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in 28:
		var angle := TAU * float(index) / 28.0
		var y_normalized := sin(angle)
		var width_shape := 1.0 - 0.16 * maxf(0.0, -y_normalized)
		points.push_back(Vector2(
			cos(angle) * BASE_HALF_WIDTH * width_shape * scale_factor,
			y_normalized * BASE_HALF_HEIGHT * scale_factor
		))
	return points
