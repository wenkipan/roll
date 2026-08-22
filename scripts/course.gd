class_name EndlessCourse
extends Node2D

const RAMP_START := Vector2(110.0, 80.0)
const RAMP_END := Vector2(730.0, 600.0)
const MAX_PLACEMENT_HOVER := 200.0
const FLOOR_Y := 600.0
const FLOOR_CHUNK_LENGTH := 1800.0
const FLOOR_THICKNESS := 180.0

var _floor_body: StaticBody2D
var _generated_to := RAMP_END.x


func _ready() -> void:
	_floor_body = StaticBody2D.new()
	_floor_body.name = "StaticCourse"
	add_child(_floor_body)
	_add_segment(RAMP_START, RAMP_END)
	ensure_floor_to(2600.0)
	queue_redraw()


func ensure_floor_to(world_x: float) -> void:
	var target := world_x + FLOOR_CHUNK_LENGTH
	var extended := false
	while _generated_to < target:
		var chunk_end := _generated_to + FLOOR_CHUNK_LENGTH
		_add_segment(Vector2(_generated_to, FLOOR_Y), Vector2(chunk_end, FLOOR_Y))
		_generated_to = chunk_end
		extended = true
	if extended:
		queue_redraw()


func placement_position(world_x: float) -> Vector2:
	var t := clampf((world_x - RAMP_START.x) / (RAMP_END.x - RAMP_START.x), 0.08, 0.76)
	var surface := RAMP_START.lerp(RAMP_END, t)
	var tangent := (RAMP_END - RAMP_START).normalized()
	var upward_normal := Vector2(tangent.y, -tangent.x)
	return surface + upward_normal * 35.0


func placement_rotation() -> float:
	return (RAMP_END - RAMP_START).angle()


func placement_x_bounds() -> Vector2:
	return Vector2(
		lerpf(RAMP_START.x, RAMP_END.x, 0.08),
		lerpf(RAMP_START.x, RAMP_END.x, 0.76)
	)


func placement_from_pointer(pointer: Vector2) -> Vector2:
	var ramp_vector := RAMP_END - RAMP_START
	var tangent := ramp_vector.normalized()
	var upward_normal := Vector2(tangent.y, -tangent.x)
	var ramp_t := clampf((pointer - RAMP_START).dot(ramp_vector) / ramp_vector.length_squared(), 0.08, 0.76)
	var surface := RAMP_START.lerp(RAMP_END, ramp_t) + upward_normal * 35.0
	var hover := clampf((pointer - surface).dot(upward_normal), 0.0, MAX_PLACEMENT_HOVER)
	return surface + upward_normal * hover


func _add_segment(from: Vector2, to: Vector2) -> void:
	var collision := CollisionShape2D.new()
	var segment := SegmentShape2D.new()
	segment.a = from
	segment.b = to
	collision.shape = segment
	_floor_body.add_child(collision)


func _draw() -> void:
	var ramp_fill := PackedVector2Array([
		RAMP_START,
		RAMP_END,
		Vector2(RAMP_END.x, FLOOR_Y + FLOOR_THICKNESS),
		Vector2(RAMP_START.x, FLOOR_Y + FLOOR_THICKNESS),
	])
	draw_colored_polygon(ramp_fill, Color("315b45"))
	draw_rect(
		Rect2(RAMP_END.x, FLOOR_Y, _generated_to - RAMP_END.x, FLOOR_THICKNESS),
		Color("315b45")
	)
	draw_line(RAMP_START, RAMP_END, Color("a9e05f"), 12.0, true)
	draw_line(Vector2(RAMP_END.x, FLOOR_Y), Vector2(_generated_to, FLOOR_Y), Color("a9e05f"), 12.0, true)
	draw_line(RAMP_START, RAMP_END, Color("f8d66d"), 3.0, true)

	var mark_x := RAMP_END.x + 100.0
	while mark_x < _generated_to:
		draw_line(Vector2(mark_x, FLOOR_Y + 5.0), Vector2(mark_x + 30.0, FLOOR_Y + 5.0), Color(0.78, 0.93, 0.54, 0.45), 3.0)
		mark_x += 200.0
