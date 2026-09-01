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
	_check(BlockMap.TILE_SIZE == 32, "grid cells should be 32 pixels")
	_check(absf(float(BlockMap.TILE_SIZE * 2) - game.balance.egg_half_height * 2.0) <= 2.0, "a cell should be about half the initial egg height")
	_check(blocks.get_used_cells().size() > 28000, "world should retain its physical size with finer cells")
	var surface_cell := blocks.top_solid_cell(8)
	_check(surface_cell != BlockMap.EMPTY_CELL, "start column should have a terrain surface")
	for offset in 3:
		_check(blocks.material_at(surface_cell + Vector2i(0, offset)).get("material_id") == &"grass", "surface grass should be exactly three cells deep")
	_check(blocks.material_at(surface_cell + Vector2i(0, 3)).get("material_id") == &"dirt", "dirt should begin below the three grass cells")
	_check(blocks.material_at(Vector2i(8, 38)).get("material_id") == &"clay", "clay should bridge dirt and stone")
	_check(blocks.material_at(Vector2i(8, 70)).get("material_id") == &"stone", "middle depth should use stone")
	_check(blocks.material_at(Vector2i(8, 110)).get("material_id") == &"hard_stone", "deep terrain should use hard stone")
	for column in range(BlockMap.WORLD_MIN_X, BlockMap.WORLD_MAX_X + 1):
		var column_surface := blocks.top_solid_cell(column)
		_check(column_surface != BlockMap.EMPTY_CELL, "every world column should have a surface")
		if column_surface == BlockMap.EMPTY_CELL:
			continue
		for row in range(column_surface.y, BlockMap.WORLD_BOTTOM_Y + 1):
			_check(blocks.has_cell(Vector2i(column, row)), "initial terrain should contain no internal empty cells")
	_check(not blocks.should_break(surface_cell, 0.0), "zero impulse should not destroy a block")
	var material_counts := {
		&"grass": 0,
		&"dirt": 0,
		&"clay": 0,
		&"stone": 0,
		&"hard_stone": 0,
		&"elastic_crystal": 0,
		&"bedrock": 0,
	}
	for cell in blocks.get_used_cells():
		var material_id: StringName = blocks.material_at(cell).get("material_id", &"")
		if material_counts.has(material_id):
			material_counts[material_id] += 1
	for material_id in material_counts:
		_check(int(material_counts[material_id]) > 0, "world should contain %s material" % material_id)
	var thresholds: Array[float] = []
	for expected_id in [&"grass", &"dirt", &"clay", &"stone", &"hard_stone"]:
		for material in BlockMap.MATERIALS:
			if StringName(material.id) == expected_id:
				thresholds.push_back(float(material.threshold))
				break
	for index in range(1, thresholds.size()):
		_check(thresholds[index] > thresholds[index - 1], "main strata should become harder with depth")

	var destroyed_before := blocks.destroyed_count()
	var naturally_destroyed_materials: Array[StringName] = []
	game.event_queue.event_dispatching.connect(func(event: Dictionary) -> void:
		if event.type == &"obstacle_destroyed" and event.data.reason == &"impulse":
			naturally_destroyed_materials.push_back(StringName(event.data.material_id))
	)
	game._release_egg()
	var frames := 0
	while game.phase == GameState.Phase.ROLLING and frames < 900:
		await physics_frame
		frames += 1
	var destroyed_after := blocks.destroyed_count()
	var hits_after := int(game.world_interaction_controller.metrics.egg_hits)
	_check(hits_after > 0, "released egg should produce block collision events")
	_check(destroyed_after > destroyed_before, "base egg should destroy at least one contacted block")
	_check(&"grass" in naturally_destroyed_materials, "base egg should begin by breaking the grass surface")
	_check(&"stone" not in naturally_destroyed_materials, "base egg should not skip the stone difficulty gate")

	var retained_cell := BlockMap.EMPTY_CELL
	for cell in blocks.breakable_cells():
		retained_cell = cell
		break
	_check(retained_cell != BlockMap.EMPTY_CELL, "course should retain breakable cells after one run")
	var retained_count := blocks.get_used_cells().size()
	game._spawn_placement_egg()
	await physics_frame
	_check(blocks.get_used_cells().size() == retained_count, "spawning the next egg must preserve the changed map")

	game.queue_free()
	if failures.is_empty():
		print("BLOCK_MAP_TEST_OK hits=%d destroyed=%d frames=%d" % [
			hits_after,
			destroyed_after,
			frames,
		])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
