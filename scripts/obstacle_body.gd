class_name ObstacleBody
extends RigidBody2D

const SHAPE_SQUARE := &"square"
const SHAPE_TRIANGLE := &"triangle"
const SHAPE_HEXAGON := &"hexagon"

var shape_kind: StringName = SHAPE_SQUARE
var color_kind: StringName = &"red"
var fill_color := Color("ef5b5b")
var shape_radius := 32.0

var _points := PackedVector2Array()


func configure(
	new_shape: StringName,
	new_color_kind: StringName,
	new_color: Color,
	new_radius: float,
	new_mass: float
) -> void:
	shape_kind = new_shape
	color_kind = new_color_kind
	fill_color = new_color
	shape_radius = new_radius
	mass = new_mass
	_points = _make_points()


func _ready() -> void:
	add_to_group(&"obstacle")
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	linear_damp = 0.08
	angular_damp = 0.18
	can_sleep = true

	var material := PhysicsMaterial.new()
	material.friction = 0.72
	material.bounce = 0.06
	physics_material_override = material

	if _points.is_empty():
		_points = _make_points()
	var collision := CollisionShape2D.new()
	var polygon := ConvexPolygonShape2D.new()
	polygon.points = _points
	collision.shape = polygon
	add_child(collision)
	queue_redraw()


func _draw() -> void:
	draw_colored_polygon(_points, fill_color)


func _make_points() -> PackedVector2Array:
	match shape_kind:
		SHAPE_TRIANGLE:
			return _regular_polygon(3, -PI / 2.0)
		SHAPE_HEXAGON:
			return _regular_polygon(6, 0.0)
		_:
			return PackedVector2Array([
				Vector2(-shape_radius, -shape_radius),
				Vector2(shape_radius, -shape_radius),
				Vector2(shape_radius, shape_radius),
				Vector2(-shape_radius, shape_radius),
			])


func _regular_polygon(side_count: int, start_angle: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in side_count:
		var angle := start_angle + TAU * float(index) / float(side_count)
		points.push_back(Vector2.from_angle(angle) * shape_radius)
	return points
