@tool
class_name GameCourse
extends Node2D

@export_group("Placement")
@export var placement_column := 8
@export_range(0.0, 300.0, 1.0, "or_greater") var egg_surface_offset := 162.0

@export_group("Progress")
@export var progress_axis := Vector2(1.0, 1.0)

@onready var blocks: BlockMap = $Blocks
@onready var camera_start: Marker2D = $CameraStart


func initial_placement_position() -> Vector2:
	return placement_surface_position() + Vector2.UP * egg_surface_offset


func placement_surface_position() -> Vector2:
	var placement_cell := blocks.top_solid_cell(placement_column)
	assert(placement_cell != BlockMap.EMPTY_CELL, "placement column must contain terrain")
	var floor_center := blocks.to_global(blocks.map_to_local(placement_cell))
	return floor_center - Vector2(0.0, float(BlockMap.TILE_SIZE) * 0.5)


func placement_rotation() -> float:
	return 0.0


func camera_start_position() -> Vector2:
	return camera_start.position


func progress_direction() -> Vector2:
	return progress_axis.normalized() if not progress_axis.is_zero_approx() else Vector2.RIGHT


func progress_from(origin: Vector2, world_position: Vector2) -> float:
	return maxf(0.0, (world_position - origin).dot(progress_direction()))


func landing_position(world_position: Vector2, egg_half_height: float) -> Vector2:
	return blocks.nearest_floor_position(world_position, egg_half_height)
