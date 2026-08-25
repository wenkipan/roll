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
