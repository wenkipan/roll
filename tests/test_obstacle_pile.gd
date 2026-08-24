extends SceneTree

const EXPECTED_BODY_COUNT := 145

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await physics_frame

	var bodies: Array = game.obstacle_pile.bodies()
	_check(bodies.size() == EXPECTED_BODY_COUNT, "course should contain twenty-nine progressively stronger obstacle bands")
	var shapes := {}
	var colors := {}
	for body in bodies:
		shapes[body.shape_kind] = true
		colors[body.color_kind] = true
	_check(shapes.size() == 3, "obstacles should include squares triangles and hexagons")
	_check(colors.size() == 4, "obstacles should include four readable colors")
	_check(is_equal_approx(float(bodies[0].destruction_threshold), 90.0), "first obstacle tier should begin at threshold 90")
	var last_band_threshold := INF
	for body in bodies:
		if body.band_index == ObstaclePile.BAND_CENTERS.size() - 1:
			last_band_threshold = minf(last_band_threshold, body.destruction_threshold)
	_check(is_equal_approx(last_band_threshold, 2890.0), "each distance band should add 100 threshold")
	var threshold_probe := bodies[0] as ObstacleBody
	_check(not threshold_probe.should_break(threshold_probe.destruction_threshold), "an impulse equal to threshold should not destroy an obstacle")
	_check(threshold_probe.should_break(threshold_probe.destruction_threshold + 0.01), "an impulse above threshold should destroy an obstacle")

	for frame in 240:
		await physics_frame
	bodies = game.obstacle_pile.bodies()
	var sleeping_count := 0
	var band_counts: Dictionary = {}
	var base_counts: Dictionary = {}
	for body in bodies:
		var center_x: float = ObstaclePile.BAND_CENTERS[body.band_index]
		var surface_y: float = game.course.surface_position(center_x).y
		_check(absf(body.position.x - center_x) < 230.0, "untouched objects should stay inside their obstacle band")
		_check(body.position.y <= surface_y + 5.0, "untouched objects should remain above the course")
		band_counts[body.band_index] = int(band_counts.get(body.band_index, 0)) + 1
		if surface_y - body.position.y < 45.0:
			base_counts[body.band_index] = int(base_counts.get(body.band_index, 0)) + 1
		if body.sleeping:
			sleeping_count += 1
		_check(body.physics_material_override.friction >= 1.0, "obstacles should use stable pile friction")
	_check(band_counts.size() == ObstaclePile.BAND_CENTERS.size(), "every distance band should contain obstacles")
	for band_index in ObstaclePile.BAND_CENTERS.size():
		_check(int(base_counts.get(band_index, 0)) >= 2, "every obstacle band should retain a stable base")
	_check(sleeping_count == bodies.size(), "the untouched course should settle completely")

	var old_first: RigidBody2D = bodies[0]
	old_first.position = Vector2(3000.0, 100.0)
	game.obstacle_pile.reset_pile(game.course)
	await process_frame
	var reset_bodies: Array = game.obstacle_pile.bodies()
	_check(reset_bodies.size() == EXPECTED_BODY_COUNT, "reset should recreate every obstacle band")
	_check(reset_bodies[0] != old_first, "reset should replace scattered objects")
	_check(reset_bodies[0].position.x < 1200.0, "reset should restore the first obstacle band")

	game.queue_free()
	if failures.is_empty():
		print("OBSTACLE_PILE_TEST_OK bands=%d bodies=%d" % [ObstaclePile.BAND_CENTERS.size(), EXPECTED_BODY_COUNT])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
