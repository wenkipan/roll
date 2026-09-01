@tool
class_name BlockMap
extends TileMapLayer

const TILE_SIZE := 32
const SOURCE_ID := 0
const EMPTY_CELL := Vector2i(-1, -1)
const WORLD_MIN_X := -32
const WORLD_MAX_X := 264
const WORLD_BOTTOM_Y := 148
const WORLD_SEED := 41041
const MATERIAL_VARIANTS := 4
const BLOCK_VOLUME := 25.0
const MATERIALS := [
	{
		"id": &"grass",
		"atlas": Vector2i(0, 0),
		"threshold": 80.0,
		"friction": 0.78,
		"bounce": 0.03,
		"color_kind": &"green",
		"breakable": true,
	},
	{
		"id": &"dirt",
		"atlas": Vector2i(1, 0),
		"threshold": 120.0,
		"friction": 0.68,
		"bounce": 0.03,
		"color_kind": &"red",
		"breakable": true,
	},
	{
		"id": &"clay",
		"atlas": Vector2i(2, 0),
		"threshold": 170.0,
		"friction": 0.95,
		"bounce": 0.02,
		"color_kind": &"yellow",
		"breakable": true,
	},
	{
		"id": &"stone",
		"atlas": Vector2i(3, 0),
		"threshold": 240.0,
		"friction": 0.86,
		"bounce": 0.14,
		"color_kind": &"blue",
		"breakable": true,
	},
	{
		"id": &"hard_stone",
		"atlas": Vector2i(4, 0),
		"threshold": 340.0,
		"friction": 0.90,
		"bounce": 0.22,
		"color_kind": &"blue",
		"breakable": true,
	},
	{
		"id": &"elastic_crystal",
		"atlas": Vector2i(5, 0),
		"threshold": 420.0,
		"friction": 0.15,
		"bounce": 0.92,
		"color_kind": &"green",
		"breakable": true,
	},
	{
		"id": &"bedrock",
		"atlas": Vector2i(6, 0),
		"threshold": INF,
		"friction": 0.80,
		"bounce": 0.08,
		"color_kind": &"yellow",
		"breakable": false,
	},
]

var _destroyed_cells: Dictionary = {}
var _initial_breakable_count := 0
var _initial_used_count := 0
var _current_breakable_count := 0


func _ready() -> void:
	if tile_set == null:
		tile_set = _make_tile_set()
	physics_quadrant_size = 1
	if get_used_cells().is_empty():
		_build_world()
	_initial_breakable_count = breakable_cells().size()
	_current_breakable_count = _initial_breakable_count
	_initial_used_count = get_used_cells().size()
	update_internals()


func cell_from_contact(collider_rid: RID, world_position: Vector2, normal: Vector2) -> Vector2i:
	if collider_rid.is_valid() and has_body_rid(collider_rid):
		var rid_cell := get_coords_for_body_rid(collider_rid)
		if has_cell(rid_cell):
			return rid_cell
	var inside_point := to_local(world_position - normal.normalized() * 2.0)
	var position_cell := local_to_map(inside_point)
	return position_cell if has_cell(position_cell) else EMPTY_CELL


func has_cell(cell: Vector2i) -> bool:
	return get_cell_source_id(cell) >= 0 and not _destroyed_cells.has(cell)


func material_at(cell: Vector2i) -> Dictionary:
	if not has_cell(cell):
		return {}
	var data := get_cell_tile_data(cell)
	if data == null:
		return {}
	return {
		"material_id": StringName(data.get_custom_data(&"material_id")),
		"destruction_threshold": float(data.get_custom_data(&"destruction_threshold")),
		"color_kind": StringName(data.get_custom_data(&"color_kind")),
		"breakable": bool(data.get_custom_data(&"breakable")),
	}


func should_break(cell: Vector2i, incoming_impulse: float) -> bool:
	var material := material_at(cell)
	return not material.is_empty() \
		and bool(material.breakable) \
		and incoming_impulse > float(material.destruction_threshold)


func destroy_cell(cell: Vector2i) -> bool:
	if not has_cell(cell):
		return false
	var material := material_at(cell)
	if material.is_empty() or not bool(material.breakable):
		return false
	_destroyed_cells[cell] = true
	erase_cell(cell)
	update_internals()
	_current_breakable_count -= 1
	return true


func payload_for(cell: Vector2i) -> Dictionary:
	var material := material_at(cell)
	if material.is_empty():
		return {}
	return {
		"target_body": self,
		"target_id": cell_key(cell),
		"target_cell": cell,
		"target_kind": &"obstacle",
		"position": to_global(map_to_local(cell)),
		"material_id": material.material_id,
		"destruction_threshold": material.destruction_threshold,
		"color_kind": material.color_kind,
		"target_volume": BLOCK_VOLUME,
	}


func breakable_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in get_used_cells():
		var material := material_at(cell)
		if not material.is_empty() and bool(material.breakable):
			result.push_back(cell)
	return result


func cells_in_radius(world_position: Vector2, radius: float) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in breakable_cells():
		if to_global(map_to_local(cell)).distance_to(world_position) <= radius:
			result.push_back(cell)
	return result


func cells_in_front(world_position: Vector2, direction: Vector2, count: int) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	var normalized_direction := direction.normalized()
	for cell in breakable_cells():
		var offset := to_global(map_to_local(cell)) - world_position
		if offset.dot(normalized_direction) > 0.0:
			candidates.push_back(cell)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return to_global(map_to_local(a)).distance_squared_to(world_position) \
			< to_global(map_to_local(b)).distance_squared_to(world_position)
	)
	return candidates.slice(0, mini(count, candidates.size()))


func nearest_floor_position(world_position: Vector2, egg_half_height: float) -> Vector2:
	var column := local_to_map(to_local(world_position)).x
	var start_row := local_to_map(to_local(world_position)).y
	for row in range(start_row, WORLD_BOTTOM_Y + 1):
		var cell := Vector2i(column, row)
		if not has_cell(cell):
			continue
		var center := to_global(map_to_local(cell))
		return Vector2(world_position.x, center.y - float(TILE_SIZE) * 0.5 - egg_half_height)
	return world_position


func top_solid_cell(column: int) -> Vector2i:
	for row in range(-32, WORLD_BOTTOM_Y + 1):
		var cell := Vector2i(column, row)
		if has_cell(cell):
			return cell
	return EMPTY_CELL


func cell_key(cell: Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]


func destroyed_count() -> int:
	return _destroyed_cells.size()


func initial_breakable_count() -> int:
	return _initial_breakable_count


func run_data_snapshot() -> Dictionary:
	return {
		"used_cell_count": _initial_used_count - _destroyed_cells.size(),
		"breakable_cell_count": _current_breakable_count,
		"destroyed_cells": _destroyed_cells.keys(),
	}


func _make_tile_set() -> TileSet:
	var result := TileSet.new()
	result.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	result.add_custom_data_layer()
	result.set_custom_data_layer_name(0, &"material_id")
	result.set_custom_data_layer_type(0, TYPE_STRING_NAME)
	result.add_custom_data_layer()
	result.set_custom_data_layer_name(1, &"destruction_threshold")
	result.set_custom_data_layer_type(1, TYPE_FLOAT)
	result.add_custom_data_layer()
	result.set_custom_data_layer_name(2, &"color_kind")
	result.set_custom_data_layer_type(2, TYPE_STRING_NAME)
	result.add_custom_data_layer()
	result.set_custom_data_layer_name(3, &"breakable")
	result.set_custom_data_layer_type(3, TYPE_BOOL)

	for material in MATERIALS:
		result.add_physics_layer()
		var layer := result.get_physics_layers_count() - 1
		result.set_physics_layer_collision_layer(layer, 1)
		result.set_physics_layer_collision_mask(layer, 2)
		var physics_material := PhysicsMaterial.new()
		physics_material.friction = float(material.friction)
		physics_material.bounce = float(material.bounce)
		result.set_physics_layer_physics_material(layer, physics_material)

	var source := TileSetAtlasSource.new()
	source.texture = preload("res://assets/block_tiles.svg")
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	result.add_source(source, SOURCE_ID)
	for material_index in MATERIALS.size():
		var material: Dictionary = MATERIALS[material_index]
		for variant in MATERIAL_VARIANTS:
			var atlas := Vector2i(material.atlas.x * MATERIAL_VARIANTS + variant, 0)
			source.create_tile(atlas)
			var data := source.get_tile_data(atlas, 0)
			data.set_custom_data(&"material_id", material.id)
			data.set_custom_data(&"destruction_threshold", material.threshold)
			data.set_custom_data(&"color_kind", material.color_kind)
			data.set_custom_data(&"breakable", material.breakable)
			data.set_collision_polygons_count(material_index, 1)
			data.set_collision_polygon_points(material_index, 0, PackedVector2Array([
				Vector2(-16.0, -16.0),
				Vector2(16.0, -16.0),
				Vector2(16.0, 16.0),
				Vector2(-16.0, 16.0),
			]))
	return result


func _build_world() -> void:
	_fill_strata()
	_paint_veins()


func _fill_strata() -> void:
	for column in range(WORLD_MIN_X, WORLD_MAX_X + 1):
		var surface := _surface_row(column)
		var grass_bottom := surface + 2
		var dirt_bottom := grass_bottom + 12 + roundi(sin(float(column) * 0.095) * 2.0)
		var clay_bottom := dirt_bottom + 7 + roundi(sin(float(column) * 0.063))
		var hard_stone_start := surface + 78 + roundi(sin(float(column) * 0.041) * 5.0)
		for row in range(surface, WORLD_BOTTOM_Y + 1):
			var cell := Vector2i(column, row)
			if column in [WORLD_MIN_X, WORLD_MAX_X] or row == WORLD_BOTTOM_Y:
				_set_material(cell, &"bedrock")
			elif row <= grass_bottom:
				_set_material(cell, &"grass")
			elif row <= dirt_bottom:
				_set_material(cell, &"dirt")
			elif row <= clay_bottom:
				_set_material(cell, &"clay")
			elif row < hard_stone_start:
				_set_material(cell, &"stone")
			else:
				_set_material(cell, &"hard_stone")


func _paint_veins() -> void:
	var veins := [
		[Vector2i(40, 48), Vector2i(1, 1), 26, &"elastic_crystal"],
		[Vector2i(94, 86), Vector2i(1, 0), 34, &"elastic_crystal"],
		[Vector2i(152, 58), Vector2i(1, 1), 30, &"elastic_crystal"],
		[Vector2i(208, 108), Vector2i(1, 0), 36, &"elastic_crystal"],
		[Vector2i(64, 102), Vector2i(1, 0), 24, &"clay"],
		[Vector2i(174, 124), Vector2i(1, 0), 32, &"clay"],
	]
	for vein in veins:
		var start: Vector2i = vein[0]
		var direction: Vector2i = vein[1]
		var length: int = vein[2]
		var material_id: StringName = vein[3]
		for step in length:
			var bend := roundi(sin(float(step) * 0.36) * 4.0)
			var center := start + direction * step + Vector2i(0, bend)
			_paint_disc(center, 2 if step % 8 else 4, material_id)


func _paint_disc(center: Vector2i, radius: int, material_id: StringName) -> void:
	for row in range(center.y - radius, center.y + radius + 1):
		for column in range(center.x - radius, center.x + radius + 1):
			var cell := Vector2i(column, row)
			if Vector2(cell - center).length_squared() > float(radius * radius) or not has_cell(cell):
				continue
			if StringName(material_at(cell).get("material_id", &"")) != &"bedrock":
				_set_material(cell, material_id)


func _surface_row(column: int) -> int:
	if column >= -4 and column <= 24:
		return 18
	return 18 + floori(float(maxi(0, column - 16)) * 0.035) \
		+ roundi(sin(float(column) * 0.075) * 3.2 + sin(float(column) * 0.0235) * 2.4)


func _cell_variation(cell: Vector2i) -> float:
	return float(abs(_cell_hash(cell)) % 2001) / 1000.0 - 1.0


func _cell_hash(cell: Vector2i) -> int:
	return (cell.x * 92837111) ^ (cell.y * 689287499) ^ WORLD_SEED


func _set_material(cell: Vector2i, material_id: StringName) -> void:
	for material in MATERIALS:
		if StringName(material.id) == material_id:
			var variant: int = absi(_cell_hash(cell)) % MATERIAL_VARIANTS
			var atlas := Vector2i(material.atlas.x * MATERIAL_VARIANTS + variant, 0)
			set_cell(cell, SOURCE_ID, atlas)
			return
