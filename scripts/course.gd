@tool
class_name GameCourse
extends Node2D

@export_group("Terrain")
@export_range(1.0, 2000.0, 1.0, "or_greater") var course_thickness := 180.0

@export_group("Placement")
@export_range(0.0, 1000.0, 1.0, "or_greater") var max_placement_hover := 200.0
@export_range(0.0, 200.0, 1.0, "or_greater") var egg_surface_offset := 35.0
@export var initial_placement_x := 300.0

@export_group("Surface Marks")
@export var mark_color := Color(0.78, 0.93, 0.54, 0.45)
@export_range(0.0, 1000.0, 1.0, "or_greater") var mark_start_x := 210.0
@export_range(1.0, 1000.0, 1.0, "or_greater") var mark_spacing := 200.0
@export_range(0.0, 200.0, 1.0, "or_greater") var mark_length := 30.0
@export_range(0.0, 20.0, 0.5, "or_greater") var mark_width := 3.0
@export_range(-100.0, 100.0, 1.0) var mark_surface_offset := 5.0

@onready var surface: Line2D = $Surface
@onready var surface_accent: Line2D = $SurfaceAccent
@onready var terrain: Polygon2D = $Terrain
@onready var terrain_collision: CollisionPolygon2D = $StaticCourse/CollisionPolygon2D
@onready var placement_start: Marker2D = $Placement/Start
@onready var placement_end: Marker2D = $Placement/End
@onready var finish: Marker2D = $Finish
@onready var camera_start: Marker2D = $CameraStart
@onready var obstacle_pile: ObstaclePile = $Obstacles


func _ready() -> void:
	_sync_authored_surface()
	set_process(Engine.is_editor_hint())
	queue_redraw()


func _process(_delta: float) -> void:
	if _sync_authored_surface():
		queue_redraw()


func surface_position(world_x: float) -> Vector2:
	var points := surface.points
	if points.size() < 2:
		return Vector2(world_x, 0.0)
	var segment := _surface_segment(world_x)
	var from: Vector2 = points[segment]
	var to: Vector2 = points[segment + 1]
	if is_equal_approx(from.x, to.x):
		return from
	return from.lerp(to, inverse_lerp(from.x, to.x, world_x))


func surface_tangent(world_x: float) -> Vector2:
	var points := surface.points
	if points.size() < 2:
		return Vector2.RIGHT
	var segment := _surface_segment(world_x)
	return (points[segment + 1] - points[segment]).normalized()


func surface_normal(world_x: float) -> Vector2:
	var tangent := surface_tangent(world_x)
	return Vector2(tangent.y, -tangent.x)


func placement_position(world_x: float) -> Vector2:
	var min_x := minf(placement_start.position.x, placement_end.position.x)
	var max_x := maxf(placement_start.position.x, placement_end.position.x)
	var clamped_x := clampf(world_x, min_x, max_x)
	return surface_position(clamped_x) + surface_normal(clamped_x) * egg_surface_offset


func initial_placement_position() -> Vector2:
	return placement_position(initial_placement_x)


func placement_rotation() -> float:
	return (placement_end.position - placement_start.position).angle()


func placement_from_pointer(pointer: Vector2) -> Vector2:
	var placement_vector := placement_end.position - placement_start.position
	var placement_t := clampf(
		(pointer - placement_start.position).dot(placement_vector) / placement_vector.length_squared(),
		0.0,
		1.0
	)
	var surface_x := lerpf(placement_start.position.x, placement_end.position.x, placement_t)
	var normal := surface_normal(surface_x)
	var resting_position := surface_position(surface_x) + normal * egg_surface_offset
	var hover := clampf((pointer - resting_position).dot(normal), 0.0, max_placement_hover)
	return resting_position + normal * hover


func placement_x_bounds() -> Vector2:
	return Vector2(
		minf(placement_start.position.x, placement_end.position.x),
		maxf(placement_start.position.x, placement_end.position.x)
	)


func camera_start_position() -> Vector2:
	return camera_start.position


func finish_x() -> float:
	return finish.position.x


func has_reached_finish(world_position: Vector2) -> bool:
	return world_position.x >= finish.position.x


func surface_end_x() -> float:
	if surface.points.is_empty():
		return 0.0
	return surface.points[surface.points.size() - 1].x


func _surface_segment(world_x: float) -> int:
	var points := surface.points
	if world_x <= points[0].x:
		return 0
	for index in range(points.size() - 1):
		if world_x <= points[index + 1].x:
			return index
	return points.size() - 2


func _sync_authored_surface() -> bool:
	if surface == null or surface.points.size() < 2:
		return false
	var changed := false
	var fill := PackedVector2Array(surface.points)
	var first := surface.points[0]
	var last := surface.points[surface.points.size() - 1]
	var bottom_y := last.y + course_thickness
	fill.push_back(Vector2(last.x, bottom_y))
	fill.push_back(Vector2(first.x, bottom_y))
	if terrain.polygon != fill:
		terrain.polygon = fill
		changed = true
	if terrain_collision.polygon != fill:
		terrain_collision.polygon = fill
		changed = true
	if surface_accent.points != surface.points:
		surface_accent.points = surface.points
		changed = true
	return changed


func _draw() -> void:
	if surface == null or surface.points.size() < 2:
		return
	var mark_x := mark_start_x
	while mark_x < surface_end_x():
		var tangent := surface_tangent(mark_x)
		var normal := surface_normal(mark_x)
		var start := surface_position(mark_x) - normal * mark_surface_offset
		draw_line(start, start + tangent * mark_length, mark_color, mark_width)
		mark_x += mark_spacing
