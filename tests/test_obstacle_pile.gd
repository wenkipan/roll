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
	var lowest_x := INF
	var grounded_count := 0
	for body in bodies:
		lowest_x = minf(lowest_x, body.position.x - body.shape_radius)
		if body.position.y > 500.0:
			grounded_count += 1
	_check(
		lowest_x > 1080.0,
		"naturally dropped pile should stay beyond the base egg's first stopping point (left edge %.1f)" % lowest_x
	)
	_check(grounded_count >= 3, "objects should fall and form a pile on the ground")

	var old_first: RigidBody2D = bodies[0]
	old_first.position = Vector2(3000.0, 100.0)
	game.obstacle_pile.reset_pile()
	await process_frame
	var reset_bodies: Array = game.obstacle_pile.bodies()
	_check(reset_bodies.size() == 9, "reset should recreate the full pile")
	_check(reset_bodies[0] != old_first, "reset should replace scattered objects")
	_check(reset_bodies[0].position.x < 1800.0, "reset objects should return to the drop area")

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
