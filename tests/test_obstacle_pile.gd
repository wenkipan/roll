extends SceneTree

const EXPECTED_BODY_COUNT := 64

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
	var band_materials: Dictionary = {}
	for body in bodies:
		shapes[body.shape_kind] = true
		colors[body.color_kind] = true
		var material := body.physics_material_override as PhysicsMaterial
		_check(material != null, "every obstacle should have a band physics material")
		if band_materials.has(body.band_index):
			_check(band_materials[body.band_index] == material, "obstacles in one band should share one physics material")
		else:
			band_materials[body.band_index] = material
	_check(shapes.size() == 3, "obstacles should include squares triangles and hexagons")
	_check(colors.size() == 4, "obstacles should include four readable colors")
	_check(band_materials.size() == 14, "each obstacle band should have its own physics material")
	var material_ids: Dictionary = {}
	for material in band_materials.values():
		material_ids[material.get_instance_id()] = true
	_check(material_ids.size() == 14, "physics materials should not be shared across obstacle bands")
	_check(is_equal_approx(float(bodies[0].destruction_threshold), 30.0), "first obstacle tier should begin at threshold 30")
	var last_band_threshold := INF
	var highest_band := -1
	for body in bodies:
		highest_band = maxi(highest_band, body.band_index)
	for body in bodies:
		if body.band_index == highest_band:
			last_band_threshold = minf(last_band_threshold, body.destruction_threshold)
	_check(is_equal_approx(last_band_threshold, 225.0), "each distance band should add 15 threshold")
	var threshold_probe := bodies[0] as ObstacleBody
	_check(not threshold_probe.should_break(threshold_probe.destruction_threshold), "an impulse equal to threshold should not destroy an obstacle")
	_check(threshold_probe.should_break(threshold_probe.destruction_threshold + 0.01), "an impulse above threshold should destroy an obstacle")

	for frame in 240:
		await physics_frame
	bodies = game.obstacle_pile.bodies()
	var sleeping_count := 0
	var frozen_count := 0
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
		if body.freeze:
			frozen_count += 1
		_check(body.physics_material_override.friction >= 0.0, "obstacle friction should remain valid")
	_check(band_counts.size() == 14, "the course scene should contain fourteen obstacle bands")
	for band_index in 14:
		var expected_base_count := 1 if band_index == 0 else 2
		_check(int(base_counts.get(band_index, 0)) >= expected_base_count, "every obstacle band should retain its authored base")
	_check(sleeping_count == bodies.size(), "the untouched course should settle completely")
	_check(frozen_count == bodies.size(), "obstacles should remain frozen before the egg is released")

	var target_band := 5
	var target_bodies := bodies.filter(func(body: ObstacleBody) -> bool: return body.band_index == target_band)
	var target_x := INF
	for body in target_bodies:
		target_x = minf(target_x, body.global_position.x)
	game._release_egg()
	game.egg.gravity_scale = 0.0
	game.egg.global_position.x = target_x - game.balance.obstacle_activation_distance + 1.0
	game.egg.linear_velocity = Vector2.ZERO
	await physics_frame
	await physics_frame
	_check(target_bodies.all(func(body: ObstacleBody) -> bool: return not body.freeze), "entering activation range should wake the entire obstacle band")
	var far_bodies := bodies.filter(func(body: ObstacleBody) -> bool: return body.band_index == highest_band)
	_check(far_bodies.all(func(body: ObstacleBody) -> bool: return body.freeze), "distant obstacle bands should remain frozen")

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
