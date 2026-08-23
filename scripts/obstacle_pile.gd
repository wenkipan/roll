class_name ObstaclePile
extends Node2D

const ObstacleBodyScript := preload("res://scripts/obstacle_body.gd")

const COLORS := {
	&"red": Color("ef5b5b"),
	&"yellow": Color("f2c94c"),
	&"blue": Color("4f86e8"),
	&"green": Color("55b96a"),
}

const DROP_SPECS := [
	{
		"shape": &"square", "color": &"red", "along": 0.0, "height": 33.0,
		"radius": 32.0, "rotation": 0.0, "mass": 0.52,
	},
	{
		"shape": &"hexagon", "color": &"blue", "along": 70.0, "height": 31.0,
		"radius": 35.0, "rotation": 0.0, "mass": 0.58,
	},
	{
		"shape": &"triangle", "color": &"yellow", "along": 35.0, "height": 86.0,
		"radius": 36.0, "rotation": 0.0, "mass": 0.46,
	},
	{
		"shape": &"square", "color": &"green", "along": 138.0, "height": 30.0,
		"radius": 29.0, "rotation": 0.0, "mass": 0.48,
	},
	{
		"shape": &"hexagon", "color": &"red", "along": 202.0, "height": 29.0,
		"radius": 32.0, "rotation": 0.0, "mass": 0.54,
	},
	{
		"shape": &"triangle", "color": &"blue", "along": 103.0, "height": 86.0,
		"radius": 33.0, "rotation": 0.0, "mass": 0.44,
	},
	{
		"shape": &"hexagon", "color": &"green", "along": 266.0, "height": 28.0,
		"radius": 31.0, "rotation": 0.0, "mass": 0.52,
	},
	{
		"shape": &"square", "color": &"yellow", "along": 170.0, "height": 91.0,
		"radius": 30.0, "rotation": 0.0, "mass": 0.5,
	},
	{
		"shape": &"triangle", "color": &"red", "along": 103.0, "height": 153.0,
		"radius": 35.0, "rotation": 0.0, "mass": 0.46,
	},
]

const PILE_SURFACE_X := 1080.0


func reset_pile(course: EndlessCourse) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var anchor := course.surface_position(PILE_SURFACE_X)
	var tangent := course.surface_tangent()
	var normal := course.surface_normal()
	for index in DROP_SPECS.size():
		var spec: Dictionary = DROP_SPECS[index]
		var body := ObstacleBodyScript.new()
		body.name = "Obstacle%02d" % (index + 1)
		body.configure(
			spec.shape,
			spec.color,
			COLORS[spec.color],
			float(spec.radius),
			float(spec.mass)
		)
		body.position = anchor + tangent * float(spec.along) + normal * float(spec.height)
		body.rotation = course.placement_rotation() + float(spec.rotation)
		add_child(body)


func bodies() -> Array:
	var result: Array = []
	for child in get_children():
		if child.get_script() == ObstacleBodyScript:
			result.push_back(child)
	return result
