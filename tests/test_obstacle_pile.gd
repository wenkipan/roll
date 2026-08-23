extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await physics_frame

	var bodies: Array = game.obstacle_pile.bodies()
	_check(bodies.size() == 9, "pile should contain nine physical objects")
	var shapes := {}
	var colors := {}
	for body in bodies:
		shapes[body.shape_kind] = true
		colors[body.color_kind] = true
	_check(shapes.size() == 3, "pile should include squares, triangles, and hexagons")
	_check(colors.size() == 4, "pile should include red, yellow, blue, and green")

	for frame in 240:
		await physics_frame
	bodies = game.obstacle_pile.bodies()
	var anchor: Vector2 = game.course.surface_position(ObstaclePile.PILE_SURFACE_X)
	var tangent: Vector2 = game.course.surface_tangent()
	var normal: Vector2 = game.course.surface_normal()
	var settled_along := {}
	var base_count := 0
	var sleeping_count := 0
	for body in bodies:
		var relative: Vector2 = body.position - anchor
		var along := relative.dot(tangent)
		var height := relative.dot(normal)
		settled_along[body.name] = along
		_check(along > -10.0 and along < 300.0, "objects should remain grouped on the slope")
		if height < 40.0:
			base_count += 1
		if body.sleeping:
			sleeping_count += 1
		_check(body.physics_material_override.friction >= 1.0, "slope objects should use high friction")
	_check(base_count >= 5, "the pile should have a stable base layer on the slope")
	_check(sleeping_count == bodies.size(), "the untouched pile should settle completely")

	for frame in 300:
		await physics_frame
	for body in bodies:
		var current_along: float = (body.position - anchor).dot(tangent)
		_check(
			absf(current_along - float(settled_along[body.name])) < 3.0,
			"settled objects should not slide down the slope"
		)

	var old_first: RigidBody2D = bodies[0]
	old_first.position = Vector2(3000.0, 100.0)
	game.obstacle_pile.reset_pile(game.course)
	await process_frame
	var reset_bodies: Array = game.obstacle_pile.bodies()
	_check(reset_bodies.size() == 9, "reset should recreate the full pile")
	_check(reset_bodies[0] != old_first, "reset should replace scattered objects")
	_check(reset_bodies[0].position.x < 1500.0, "reset objects should return to the slope pile")

	game.queue_free()
	if failures.is_empty():
		print("OBSTACLE_PILE_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
