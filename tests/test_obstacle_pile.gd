extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var blocks: BlockMap = game.course.blocks
	_check(blocks.tile_set.get_physics_layers_count() == BlockMap.MATERIALS.size(), "every block material should own a physical material")
	var frictions: Dictionary = {}
	var bounces: Dictionary = {}
	for layer in blocks.tile_set.get_physics_layers_count():
		var material := blocks.tile_set.get_physics_layer_physics_material(layer)
		_check(material != null, "every block material should have a PhysicsMaterial")
		frictions[material.friction] = true
		bounces[material.bounce] = true
	_check(frictions.size() >= 3, "block materials should have distinct physical friction")
	_check(bounces.size() >= 3, "block materials should have distinct physical bounce")

	var cells := blocks.breakable_cells()
	_check(cells.size() > 2, "course should contain multiple breakable cells")
	var first := cells[0]
	var second := cells[1]
	var untouched := cells[2]
	var first_material := blocks.material_at(first)
	var threshold := float(first_material.destruction_threshold)
	_check(float(blocks.payload_for(first).target_volume) == BlockMap.BLOCK_VOLUME, "smaller cells should expose their reduced volume")
	_check(not blocks.should_break(first, threshold), "impulse equal to threshold should not destroy a block")
	_check(blocks.should_break(first, threshold + 0.01), "impulse above threshold should destroy a block")

	var collision_cells: Array[Vector2i] = []
	var destroyed_cells: Array[Vector2i] = []
	game.event_queue.event_dispatching.connect(func(event: Dictionary) -> void:
		if event.type == &"collision":
			collision_cells.push_back(event.data.target_cell)
		elif event.type == &"obstacle_destroyed":
			destroyed_cells.push_back(event.data.target_cell)
	)
	game.egg.released = true
	var first_payload := blocks.payload_for(first)
	first_payload["incoming_impulse"] = 1000.0
	first_payload["normal_impulse"] = 1000.0
	first_payload["tangent_impulse"] = 0.0
	first_payload["normal"] = Vector2.LEFT
	first_payload["tangent"] = Vector2.DOWN
	var second_payload := blocks.payload_for(second)
	second_payload["incoming_impulse"] = 1000.0
	second_payload["normal_impulse"] = 1000.0
	second_payload["tangent_impulse"] = 0.0
	second_payload["normal"] = Vector2.LEFT
	second_payload["tangent"] = Vector2.DOWN
	game.egg.linear_velocity = Vector2(123.0, 45.0)
	var velocity_before: Vector2 = game.egg.linear_velocity
	game.world_interaction_controller._on_egg_contact_sampled(first_payload)
	game.world_interaction_controller._on_egg_contact_sampled(second_payload)

	_check(collision_cells.size() == 2, "two simultaneous block contacts should remain two collision events")
	_check(destroyed_cells.size() == 2, "two sufficient contact impulses should independently destroy two blocks")
	_check(not blocks.has_cell(first) and not blocks.has_cell(second), "both contacted blocks should be absent")
	_check(blocks.has_cell(untouched), "an uncontacted block must remain")
	_check(game.egg.linear_velocity == velocity_before, "block destruction must not directly change egg velocity")

	game.queue_free()
	if failures.is_empty():
		print("BLOCK_INTERACTION_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
