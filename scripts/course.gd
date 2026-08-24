class_name EndlessCourse
extends Node2D

const SURFACE_ORIGIN := Vector2(110.0, 80.0)
const SLOPE_ANGLE := deg_to_rad(22.0)
const FLAT_START_X := 820.0
const RAMP_START_X := 900.0
const RAMP_PEAK_X := 1000.0
const RAMP_END_X := 1001.0
const RAMP_HEIGHT := 8.0
const POST_RAMP_DROP := 35.0
const POST_RAMP_ANGLE := deg_to_rad(3.0)
const PLACEMENT_X_BOUNDS := Vector2(180.0, 650.0)
const MAX_PLACEMENT_HOVER := 200.0
const COURSE_START_X := -700.0
const COURSE_CHUNK_LENGTH := 1800.0
const COURSE_THICKNESS := 180.0
const MAX_SURFACE_X := 32000.0

var _course_body: StaticBody2D
var _generated_to := RAMP_END_X


func _ready() -> void:
	_course_body = StaticBody2D.new()
	_course_body.name = "StaticCourse"
	_course_body.collision_layer = 4
	_course_body.collision_mask = 3
	add_child(_course_body)
	_add_segment(surface_position(COURSE_START_X), surface_position(FLAT_START_X))
	_add_segment(surface_position(FLAT_START_X), surface_position(RAMP_START_X))
	_add_segment(surface_position(RAMP_START_X), surface_position(RAMP_PEAK_X))
	ensure_surface_to(12500.0)
	queue_redraw()


func ensure_surface_to(world_x: float) -> void:
	var target := minf(world_x + COURSE_CHUNK_LENGTH, MAX_SURFACE_X)
	var extended := false
	while _generated_to < target:
		var chunk_end := minf(_generated_to + COURSE_CHUNK_LENGTH, MAX_SURFACE_X)
		_add_segment(surface_position(_generated_to), surface_position(chunk_end))
		_generated_to = chunk_end
		extended = true
	if extended:
		queue_redraw()


func surface_position(world_x: float) -> Vector2:
	var slope_end_y := SURFACE_ORIGIN.y + (FLAT_START_X - SURFACE_ORIGIN.x) * tan(SLOPE_ANGLE)
	var post_ramp_y := slope_end_y + POST_RAMP_DROP
	if world_x >= RAMP_END_X:
		return Vector2(world_x, post_ramp_y + (world_x - RAMP_END_X) * tan(POST_RAMP_ANGLE))
	if world_x > RAMP_PEAK_X:
		return Vector2(world_x, post_ramp_y)
	if world_x >= RAMP_START_X:
		var up_t := inverse_lerp(RAMP_START_X, RAMP_PEAK_X, world_x)
		return Vector2(world_x, lerpf(slope_end_y, slope_end_y - RAMP_HEIGHT, up_t))
	if world_x >= FLAT_START_X:
		return Vector2(world_x, slope_end_y)
	return Vector2(
		world_x,
		SURFACE_ORIGIN.y + (world_x - SURFACE_ORIGIN.x) * tan(SLOPE_ANGLE)
	)


func surface_tangent(world_x: float = FLAT_START_X) -> Vector2:
	if world_x >= RAMP_END_X:
		return Vector2.from_angle(POST_RAMP_ANGLE)
	if world_x >= RAMP_PEAK_X:
		return Vector2.RIGHT
	if world_x >= RAMP_START_X:
		return (surface_position(RAMP_PEAK_X) - surface_position(RAMP_START_X)).normalized()
	if world_x >= FLAT_START_X:
		return Vector2.RIGHT
	return Vector2.from_angle(SLOPE_ANGLE)


func surface_normal(world_x: float = FLAT_START_X) -> Vector2:
	var tangent := surface_tangent(world_x)
	return Vector2(tangent.y, -tangent.x)


func placement_position(world_x: float) -> Vector2:
	var clamped_x := clampf(world_x, PLACEMENT_X_BOUNDS.x, PLACEMENT_X_BOUNDS.y)
	return surface_position(clamped_x) + surface_normal(clamped_x) * 35.0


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
	var surface_x := lerpf(PLACEMENT_X_BOUNDS.x, PLACEMENT_X_BOUNDS.y, placement_t)
	var normal := surface_normal(surface_x)
	var surface := surface_position(surface_x) + normal * 35.0
	var hover := clampf((pointer - surface).dot(normal), 0.0, MAX_PLACEMENT_HOVER)
	return surface + normal * hover


func _add_segment(from: Vector2, to: Vector2) -> void:
	var collision := CollisionShape2D.new()
	var floor_shape := ConvexPolygonShape2D.new()
	floor_shape.points = PackedVector2Array([
		from,
		to,
		to + Vector2(0.0, COURSE_THICKNESS),
		from + Vector2(0.0, COURSE_THICKNESS),
	])
	collision.shape = floor_shape
	_course_body.add_child(collision)


func _draw() -> void:
	var course_start := surface_position(COURSE_START_X)
	var slope_end := surface_position(FLAT_START_X)
	var ramp_start := surface_position(RAMP_START_X)
	var ramp_peak := surface_position(RAMP_PEAK_X)
	var ramp_end := surface_position(RAMP_END_X)
	var course_end := surface_position(_generated_to)
	var fill_bottom := course_end.y + COURSE_THICKNESS
	var course_fill := PackedVector2Array([
		course_start,
		slope_end,
		ramp_start,
		ramp_peak,
		ramp_end,
		course_end,
		Vector2(course_end.x, fill_bottom),
		Vector2(course_start.x, fill_bottom),
	])
	draw_colored_polygon(course_fill, Color("315b45"))
	draw_line(course_start, slope_end, Color("a9e05f"), 12.0, true)
	draw_line(slope_end, ramp_start, Color("a9e05f"), 12.0, true)
	draw_line(ramp_start, ramp_peak, Color("a9e05f"), 12.0, true)
	draw_line(ramp_end, course_end, Color("a9e05f"), 12.0, true)
	draw_line(course_start, slope_end, Color("f8d66d"), 3.0, true)
	draw_line(slope_end, ramp_start, Color("f8d66d"), 3.0, true)
	draw_line(ramp_start, ramp_peak, Color("f8d66d"), 3.0, true)
	draw_line(ramp_end, course_end, Color("f8d66d"), 3.0, true)

	var mark_x := SURFACE_ORIGIN.x + 100.0
	while mark_x < _generated_to:
		var tangent := surface_tangent(mark_x)
		var normal := surface_normal(mark_x)
		var mark_start := surface_position(mark_x) - normal * 5.0
		var mark_end := mark_start + tangent * 30.0
		draw_line(mark_start, mark_end, Color(0.78, 0.93, 0.54, 0.45), 3.0)
		mark_x += 200.0
