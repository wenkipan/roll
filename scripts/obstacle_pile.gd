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
	1125.0, 2125.0, 3125.0, 4125.0, 5125.0, 6125.0, 7125.0,
	8125.0, 9125.0, 10125.0, 11125.0, 12125.0, 13125.0, 14125.0,
	15125.0, 16125.0, 17125.0, 18125.0, 19125.0, 20125.0,
	21125.0, 22125.0, 23125.0, 24125.0, 25125.0, 26125.0,
	27125.0, 28125.0, 29125.0,
]
const LAYOUT := [
	Vector2(-42.0, 31.0), Vector2(25.0, 31.0), Vector2(91.0, 31.0),
	Vector2(-9.0, 91.0), Vector2(58.0, 91.0), Vector2(25.0, 151.0),
	Vector2(124.0, 88.0), Vector2(91.0, 148.0), Vector2(58.0, 208.0),
]
const SHAPES := [&"square", &"hexagon", &"triangle"]
const COLOR_KEYS := [&"red", &"blue", &"yellow", &"green"]
const RADII := [25.0, 32.0, 42.0]
const MASS_POINTS := [60.0, 120.0, 220.0]
const DESTRUCTION_THRESHOLDS := [90.0, 150.0, 260.0]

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
				"destruction_threshold": DESTRUCTION_THRESHOLDS[size_index] + float(band_index) * 100.0,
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
