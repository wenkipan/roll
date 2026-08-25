extends SceneTree

const EXPECTED_BODY_COUNT := 70

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await physics_frame

	var bodies: Array = game.obstacle_pile.bodies()
	_check(bodies.size() == EXPECTED_BODY_COUNT, "course should contain fourteen progressively stronger obstacle bands")
	var shapes := {}
	var colors := {}
	for body in bodies:
		shapes[body.shape_kind] = true
		colors[body.color_kind] = true
	_check(shapes.size() == 3, "obstacles should include squares triangles and hexagons")
	_check(colors.size() == 4, "obstacles should include four readable colors")
	_check(is_equal_approx(float(bodies[0].destruction_threshold), 60.0), "first obstacle tier should begin at threshold 60")
	var last_band_threshold := INF
	var highest_band := -1
	for body in bodies:
		highest_band = maxi(highest_band, body.band_index)
	for body in bodies:
		if body.band_index == highest_band:
			last_band_threshold = minf(last_band_threshold, body.destruction_threshold)
	_check(is_equal_approx(last_band_threshold, 450.0), "each distance band should add 30 threshold")
	var threshold_probe := bodies[0] as ObstacleBody
	_check(not threshold_probe.should_break(threshold_probe.destruction_threshold), "an impulse equal to threshold should not destroy an obstacle")
	_check(threshold_probe.should_break(threshold_probe.destruction_threshold + 0.01), "an impulse above threshold should destroy an obstacle")

	for frame in 240:
		await physics_frame
	bodies = game.obstacle_pile.bodies()
	var sleeping_count := 0
	var band_counts: Dictionary = {}
	var base_counts: Dictionary = {}
	var band_x_totals: Dictionary = {}
	for body in bodies:
		band_x_totals[body.band_index] = float(band_x_totals.get(body.band_index, 0.0)) + body.position.x
		band_counts[body.band_index] = int(band_counts.get(body.band_index, 0)) + 1
	for body in bodies:
		var center_x := float(band_x_totals[body.band_index]) / float(band_counts[body.band_index])
		var surface_y: float = game.course.surface_position(center_x).y
		_check(absf(body.position.x - center_x) < 230.0, "untouched objects should stay inside their authored obstacle band")
		_check(body.position.y <= surface_y + 5.0, "untouched objects should remain above the course")
		if surface_y - body.position.y < 45.0:
			base_counts[body.band_index] = int(base_counts.get(body.band_index, 0)) + 1
		if body.sleeping:
			sleeping_count += 1
		_check(body.physics_material_override.friction >= 1.0, "obstacles should use stable pile friction")
	_check(band_counts.size() == 14, "the course scene should contain fourteen obstacle bands")
	for band_index in 14:
		_check(int(base_counts.get(band_index, 0)) >= 2, "every obstacle band should retain a stable base")
	_check(sleeping_count == bodies.size(), "the untouched course should settle completely")

	var old_first: RigidBody2D = bodies[0]
	var original_position := old_first.position
	old_first.position = Vector2(3000.0, 100.0)
	game._reload_course()
	await process_frame
	var reset_bodies: Array = game.obstacle_pile.bodies()
	_check(reset_bodies.size() == EXPECTED_BODY_COUNT, "reset should recreate every obstacle band")
	_check(reset_bodies[0] != old_first, "reset should replace scattered objects")
	_check(reset_bodies[0].position == original_position, "reloading the course scene should restore authored positions")

	game.queue_free()
	if failures.is_empty():
		print("OBSTACLE_PILE_TEST_OK bands=%d bodies=%d" % [14, EXPECTED_BODY_COUNT])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
