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
		"shape": &"square", "color": &"red", "position": Vector2(1260.0, 472.0),
		"radius": 32.0, "rotation": -0.12, "mass": 0.52,
	},
	{
		"shape": &"hexagon", "color": &"blue", "position": Vector2(1340.0, 445.0),
		"radius": 35.0, "rotation": 0.08, "mass": 0.58,
	},
	{
		"shape": &"triangle", "color": &"yellow", "position": Vector2(1300.0, 368.0),
		"radius": 36.0, "rotation": -0.18, "mass": 0.46,
	},
	{
		"shape": &"square", "color": &"green", "position": Vector2(1390.0, 328.0),
		"radius": 29.0, "rotation": 0.22, "mass": 0.48,
	},
	{
		"shape": &"hexagon", "color": &"red", "position": Vector2(1225.0, 292.0),
		"radius": 32.0, "rotation": -0.06, "mass": 0.54,
	},
	{
		"shape": &"triangle", "color": &"blue", "position": Vector2(1325.0, 248.0),
		"radius": 33.0, "rotation": 0.16, "mass": 0.44,
	},
	{
		"shape": &"hexagon", "color": &"green", "position": Vector2(1400.0, 192.0),
		"radius": 31.0, "rotation": -0.14, "mass": 0.52,
	},
	{
		"shape": &"square", "color": &"yellow", "position": Vector2(1255.0, 142.0),
		"radius": 30.0, "rotation": 0.1, "mass": 0.5,
	},
	{
		"shape": &"triangle", "color": &"red", "position": Vector2(1345.0, 76.0),
		"radius": 35.0, "rotation": -0.2, "mass": 0.46,
	},
]


func reset_pile() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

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
		body.position = spec.position
		body.rotation = float(spec.rotation)
		add_child(body)


func bodies() -> Array:
	var result: Array = []
	for child in get_children():
		if child.get_script() == ObstacleBodyScript:
			result.push_back(child)
	return result
