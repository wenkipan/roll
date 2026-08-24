class_name ObstaclePile
extends Node2D

const ObstacleBodyScript := preload("res://scripts/obstacle_body.gd")

const COLORS := {
	&"red": Color("ef5b5b"),
	&"yellow": Color("f2c94c"),
	&"blue": Color("4f86e8"),
	&"green": Color("55b96a"),
}
const BAND_CENTERS := [
	1125.0, 1925.0, 2725.0, 3525.0, 4325.0, 5125.0, 5925.0,
	6725.0, 7525.0, 8325.0, 9125.0, 9925.0, 10725.0, 11525.0,
]
const LAYOUT := [
	Vector2(-76.0, 25.0), Vector2(-10.0, 25.0), Vector2(56.0, 25.0),
	Vector2(-43.0, 85.0), Vector2(23.0, 85.0),
]
const SHAPES := [&"square", &"hexagon", &"triangle"]
const COLOR_KEYS := [&"red", &"blue", &"yellow", &"green"]
const RADII := [25.0, 32.0, 42.0]
const MASS_POINTS := [25.0, 50.0, 100.0]
const DESTRUCTION_THRESHOLDS := [60.0, 120.0, 220.0]

var _next_spawn_id := 1


func reset_pile(course: EndlessCourse) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_next_spawn_id = 1
	for band_index in BAND_CENTERS.size():
		var center_x: float = BAND_CENTERS[band_index]
		var count := 5
		var tangent := course.surface_tangent(center_x)
		var normal := course.surface_normal(center_x)
		var anchor := course.surface_position(center_x)
		for local_index in count:
			var size_index := (local_index * 2 + band_index) % 3
			var color_kind: StringName = COLOR_KEYS[(local_index + band_index) % COLOR_KEYS.size()]
			var body := spawn_obstacle({
				"shape": SHAPES[(local_index + band_index) % SHAPES.size()],
				"color": color_kind,
				"radius": RADII[size_index],
				"mass_points": MASS_POINTS[size_index],
				"destruction_threshold": DESTRUCTION_THRESHOLDS[size_index] + float(band_index) * 30.0,
				"band_index": band_index,
			})
			body.position = anchor + tangent * LAYOUT[local_index].x + normal * LAYOUT[local_index].y
			body.freeze = true
			body.sleeping = true


func spawn_obstacle(spec: Dictionary) -> ObstacleBody:
	var body := ObstacleBodyScript.new() as ObstacleBody
	body.name = "Obstacle%03d" % _next_spawn_id
	_next_spawn_id += 1
	var color_kind: StringName = spec.get("color", &"red")
	body.configure(
		spec.get("shape", &"square"),
		color_kind,
		COLORS.get(color_kind, Color("ef5b5b")),
		float(spec.get("radius", 32.0)),
		float(spec.get("mass_points", 120.0)),
		float(spec.get("destruction_threshold", spec.get("integrity", 150.0))),
		int(spec.get("band_index", 0))
	)
	add_child(body)
	return body


func bodies() -> Array:
	var result: Array = []
	for child in get_children():
		if child is ObstacleBody and not child.destroyed:
			result.push_back(child)
	return result
