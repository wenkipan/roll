class_name ObstaclePile
extends Node2D


func apply_balance(balance: GameBalance) -> void:
	for child in get_children():
		if child is ObstacleBody:
			(child as ObstacleBody).apply_balance(balance)


func bodies() -> Array:
	var result: Array = []
	for child in get_children():
		if child is ObstacleBody and not child.destroyed:
			result.push_back(child)
	return result


func activate_groups_near_x(world_x: float, distance: float) -> void:
	var nearby_bands: Dictionary = {}
	for body in bodies():
		if body.freeze and absf(body.global_position.x - world_x) <= distance:
			nearby_bands[body.band_index] = true
	for body in bodies():
		if nearby_bands.has(body.band_index):
			body.activate()
