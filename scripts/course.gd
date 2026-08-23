class_name EndlessCourse
extends Node2D

const SURFACE_ORIGIN := Vector2(110.0, 80.0)
const SLOPE_ANGLE := deg_to_rad(22.0)
const PLACEMENT_X_BOUNDS := Vector2(180.0, 650.0)
const MAX_PLACEMENT_HOVER := 200.0
const COURSE_START_X := -700.0
const COURSE_CHUNK_LENGTH := 1800.0
const COURSE_THICKNESS := 180.0

var _course_body: StaticBody2D
var _generated_to := COURSE_START_X


func _ready() -> void:
	_course_body = StaticBody2D.new()
	_course_body.name = "StaticCourse"
	add_child(_course_body)
	ensure_surface_to(2600.0)
	queue_redraw()


func ensure_surface_to(world_x: float) -> void:
	var target := world_x + COURSE_CHUNK_LENGTH
	var extended := false
	while _generated_to < target:
		var chunk_end := _generated_to + COURSE_CHUNK_LENGTH
		_add_segment(surface_position(_generated_to), surface_position(chunk_end))
		_generated_to = chunk_end
		extended = true
	if extended:
		queue_redraw()


func surface_position(world_x: float) -> Vector2:
	return Vector2(
		world_x,
		SURFACE_ORIGIN.y + (world_x - SURFACE_ORIGIN.x) * tan(SLOPE_ANGLE)
	)


func surface_tangent() -> Vector2:
	return Vector2.from_angle(SLOPE_ANGLE)


func surface_normal() -> Vector2:
	var tangent := surface_tangent()
	return Vector2(tangent.y, -tangent.x)


func placement_position(world_x: float) -> Vector2:
	var clamped_x := clampf(world_x, PLACEMENT_X_BOUNDS.x, PLACEMENT_X_BOUNDS.y)
	return surface_position(clamped_x) + surface_normal() * 35.0


func placement_rotation() -> float:
	return SLOPE_ANGLE


func placement_x_bounds() -> Vector2:
	return PLACEMENT_X_BOUNDS


func placement_from_pointer(pointer: Vector2) -> Vector2:
	var placement_start := surface_position(PLACEMENT_X_BOUNDS.x)
	var placement_end := surface_position(PLACEMENT_X_BOUNDS.y)
	var placement_vector := placement_end - placement_start
	var placement_t := clampf(
		(pointer - placement_start).dot(placement_vector) / placement_vector.length_squared(),
		0.0,
		1.0
	)
	var surface := placement_start.lerp(placement_end, placement_t) + surface_normal() * 35.0
	var hover := clampf((pointer - surface).dot(surface_normal()), 0.0, MAX_PLACEMENT_HOVER)
	return surface + surface_normal() * hover


func _add_segment(from: Vector2, to: Vector2) -> void:
	var collision := CollisionShape2D.new()
	var segment := SegmentShape2D.new()
	segment.a = from
	segment.b = to
	collision.shape = segment
	_course_body.add_child(collision)


func _draw() -> void:
	var course_start := surface_position(COURSE_START_X)
	var course_end := surface_position(_generated_to)
	var fill_bottom := course_end.y + COURSE_THICKNESS
	var course_fill := PackedVector2Array([
		course_start,
		course_end,
		Vector2(course_end.x, fill_bottom),
		Vector2(course_start.x, fill_bottom),
	])
	draw_colored_polygon(course_fill, Color("315b45"))
	draw_line(course_start, course_end, Color("a9e05f"), 12.0, true)
	draw_line(course_start, course_end, Color("f8d66d"), 3.0, true)

	var normal := surface_normal()
	var mark_x := SURFACE_ORIGIN.x + 100.0
	while mark_x < _generated_to:
		var mark_start := surface_position(mark_x) - normal * 5.0
		var mark_end := surface_position(mark_x + 30.0) - normal * 5.0
		draw_line(mark_start, mark_end, Color(0.78, 0.93, 0.54, 0.45), 3.0)
		mark_x += 200.0
