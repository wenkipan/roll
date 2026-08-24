class_name ObstacleBody
extends RigidBody2D

signal contacted(obstacle: ObstacleBody, other: Node)
signal egg_approached(obstacle: ObstacleBody, egg: RollBody)
signal contact_sampled(sample: Dictionary)

const SHAPE_SQUARE := &"square"
const SHAPE_TRIANGLE := &"triangle"
const SHAPE_HEXAGON := &"hexagon"
const GAMEPLAY_IMPULSE_SCALE := 0.75

var shape_kind: StringName = SHAPE_SQUARE
var color_kind: StringName = &"red"
var fill_color := Color("ef5b5b")
var shape_radius := 32.0
var mass_points := 100.0
var band_index := 0
var destruction_threshold := 150.0
var destroyed := false

var _points := PackedVector2Array()
var _collision: CollisionShape2D
var _sensor: Area2D
var _last_contact_frame := -1


func configure(
	new_shape: StringName,
	new_color_kind: StringName,
	new_color: Color,
	new_radius: float,
	new_mass_points: float,
	new_threshold: float,
	new_band_index: int = 0
) -> void:
	shape_kind = new_shape
	color_kind = new_color_kind
	fill_color = new_color
	shape_radius = new_radius
	mass_points = new_mass_points
	mass = maxf(0.1, mass_points / 100.0)
	destruction_threshold = new_threshold
	band_index = new_band_index
	_points = _make_points()


func _ready() -> void:
	add_to_group(&"obstacle")
	collision_layer = 1
	collision_mask = 1 | 2 | 4
	contact_monitor = true
	max_contacts_reported = 16
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	linear_damp = 0.12
	angular_damp = 0.5
	can_sleep = true
	var material := PhysicsMaterial.new()
	material.friction = 1.0
	material.bounce = 0.06
	physics_material_override = material
	if _points.is_empty():
		_points = _make_points()
	_collision = CollisionShape2D.new()
	var polygon := ConvexPolygonShape2D.new()
	polygon.points = _points
	_collision.shape = polygon
	add_child(_collision)
	_sensor = Area2D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = 2
	_sensor.monitorable = false
	var sensor_collision := CollisionShape2D.new()
	var sensor_shape := ConvexPolygonShape2D.new()
	var sensor_points := PackedVector2Array()
	for point in _points:
		sensor_points.push_back(point * 1.9)
	sensor_shape.points = sensor_points
	sensor_collision.shape = sensor_shape
	_sensor.add_child(sensor_collision)
	add_child(_sensor)
	_sensor.body_entered.connect(_on_sensor_body_entered)
	body_entered.connect(_on_body_entered)
	queue_redraw()


func should_break(incoming_impulse: float) -> bool:
	return not destroyed and incoming_impulse > destruction_threshold


func disable_body() -> void:
	if destroyed:
		return
	destroyed = true
	set_deferred("freeze", true)
	visible = false
	if _collision != null:
		_collision.set_deferred("disabled", true)
	if _sensor != null:
		_sensor.set_deferred("monitoring", false)


func state_snapshot() -> Dictionary:
	return {
		"shape": shape_kind,
		"color": color_kind,
		"radius": shape_radius,
		"mass_points": mass_points,
		"destruction_threshold": destruction_threshold,
		"band_index": band_index,
		"position": global_position,
		"linear_velocity": linear_velocity,
	}


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if destroyed or Engine.get_physics_frames() == _last_contact_frame:
		return
	var samples: Dictionary = {}
	for index in state.get_contact_count():
		var collider := state.get_contact_collider_object(index)
		if not collider is ObstacleBody:
			continue
		var other := collider as ObstacleBody
		if other.destroyed:
			continue
		var normal := state.get_contact_local_normal(index)
		var relative_velocity := state.linear_velocity - state.get_contact_collider_velocity_at_position(index)
		var closing_speed := maxf(0.0, relative_velocity.dot(normal))
		if closing_speed <= 0.0:
			continue
		var effective_mass := mass * other.mass / maxf(0.001, mass + other.mass)
		var normal_impulse := effective_mass * closing_speed * GAMEPLAY_IMPULSE_SCALE
		var tangent := Vector2(-normal.y, normal.x)
		var tangent_impulse := absf(relative_velocity.dot(tangent)) * effective_mass
		var sample := {
			"source_body": self,
			"target_body": other,
			"position": state.get_contact_collider_position(index),
			"normal": normal,
			"normal_impulse": normal_impulse,
			"tangent_impulse": tangent_impulse,
			"incoming_impulse": normal_impulse,
		}
		var id := other.get_instance_id()
		if not samples.has(id) or float(samples[id].incoming_impulse) < float(sample.incoming_impulse):
			samples[id] = sample
	if not samples.is_empty():
		_last_contact_frame = Engine.get_physics_frames()
		for sample in samples.values():
			contact_sampled.emit(sample)


func _on_body_entered(other: Node) -> void:
	if not destroyed:
		contacted.emit(self, other)


func _on_sensor_body_entered(other: Node) -> void:
	if not destroyed and other is RollBody:
		egg_approached.emit(self, other)


func _draw() -> void:
	draw_colored_polygon(_points, fill_color)
	var border_width := 2.0 + clampf(destruction_threshold / 500.0, 0.0, 4.0)
	draw_polyline(PackedVector2Array(Array(_points) + [_points[0]]), Color("55353a"), border_width, true)


func _make_points() -> PackedVector2Array:
	match shape_kind:
		SHAPE_TRIANGLE:
			return PackedVector2Array([Vector2(0.0, -shape_radius), Vector2(shape_radius * 0.9, shape_radius * 0.8), Vector2(-shape_radius * 0.9, shape_radius * 0.8)])
		SHAPE_HEXAGON:
			var hex := PackedVector2Array()
			for index in 6:
				hex.push_back(Vector2.from_angle(TAU * float(index) / 6.0) * shape_radius)
			return hex
		_:
			return PackedVector2Array([Vector2(-shape_radius, -shape_radius), Vector2(shape_radius, -shape_radius), Vector2(shape_radius, shape_radius), Vector2(-shape_radius, shape_radius)])
