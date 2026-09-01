class_name GameState
extends Node

signal round_state_changed(round_number: int, phase: Phase)
signal shot_state_changed(shot_number: int, shots_per_round: int)
signal aim_changed(angle_degrees: float, power_ratio: float)
signal metrics_changed(snapshot: Dictionary)
signal shop_changed(items: Array[Dictionary], is_open: bool)
signal relic_triggered(relic_id: String)

enum Phase { PLACEMENT, ROLLING, SHOP }

var phase := Phase.PLACEMENT
var round_number := 1
var shot_number := 1
var shots_per_round := 4
var launch_angle_degrees := 0.0
var launch_power_ratio := 1.0
var best_distance_m := 0.0
var shop_open := false
var shop_items: Array[Dictionary] = []

var distance_m := 0.0
var speed_mps := 0.0
var angular_turns := 0.0
var stats: Dictionary = {}
var settle_ratio := 0.0


func set_phase(new_phase: Phase) -> void:
	phase = new_phase
	round_state_changed.emit(round_number, phase)


func advance_round() -> void:
	round_number += 1


func begin_round(new_shots_per_round: int) -> void:
	shots_per_round = maxi(1, new_shots_per_round)
	shot_number = 1
	shot_state_changed.emit(shot_number, shots_per_round)


func advance_shot() -> void:
	shot_number = mini(shots_per_round, shot_number + 1)
	shot_state_changed.emit(shot_number, shots_per_round)


func update_aim(angle_degrees: float, power_ratio: float) -> void:
	if is_equal_approx(launch_angle_degrees, angle_degrees) \
			and is_equal_approx(launch_power_ratio, power_ratio):
		return
	launch_angle_degrees = angle_degrees
	launch_power_ratio = power_ratio
	aim_changed.emit(launch_angle_degrees, launch_power_ratio)


func update_metrics(snapshot: Dictionary) -> void:
	var new_distance_m := float(snapshot.get("distance_m", 0.0))
	var new_best_distance_m := maxf(best_distance_m, new_distance_m)
	var new_speed_mps := float(snapshot.get("speed_mps", 0.0))
	var new_angular_turns := float(snapshot.get("angular_turns", 0.0))
	var new_stats: Dictionary = snapshot.get("stats", {})
	var new_settle_ratio := clampf(float(snapshot.get("settle_ratio", 0.0)), 0.0, 1.0)
	var changed := not is_equal_approx(distance_m, new_distance_m) \
		or not is_equal_approx(best_distance_m, new_best_distance_m) \
		or not is_equal_approx(speed_mps, new_speed_mps) \
		or not is_equal_approx(angular_turns, new_angular_turns) \
		or stats != new_stats \
		or not is_equal_approx(settle_ratio, new_settle_ratio)
	if not changed:
		return

	distance_m = new_distance_m
	best_distance_m = new_best_distance_m
	speed_mps = new_speed_mps
	angular_turns = new_angular_turns
	stats = new_stats.duplicate(true)
	settle_ratio = new_settle_ratio
	metrics_changed.emit(metrics_snapshot())


func metrics_snapshot() -> Dictionary:
	return {
		"distance_m": distance_m,
		"best_m": best_distance_m,
		"speed_mps": speed_mps,
		"angular_turns": angular_turns,
		"stats": stats.duplicate(true),
		"settle_ratio": settle_ratio,
	}


func open_shop(relic_choices: Array[Dictionary], action_choices: Array[Dictionary]) -> void:
	shop_items.clear()
	for definition in relic_choices:
		shop_items.push_back(_shop_item(&"relic", definition))
	for definition in action_choices:
		shop_items.push_back(_shop_item(&"action", definition))
	shop_open = true
	shop_changed.emit(shop_snapshot(), true)


func purchase_shop_item(shop_id: String) -> Dictionary:
	if not shop_open:
		return {}
	for item in shop_items:
		if String(item.shop_id) != shop_id or bool(item.purchased):
			continue
		item.purchased = true
		shop_changed.emit(shop_snapshot(), true)
		return item.duplicate(true)
	return {}


func close_shop() -> void:
	shop_open = false
	shop_items.clear()
	shop_changed.emit(shop_snapshot(), false)


func shop_snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in shop_items:
		result.push_back(item.duplicate(true))
	return result


func notify_relic_triggered(relic_id: String) -> void:
	relic_triggered.emit(relic_id)


func _shop_item(kind: StringName, definition: Dictionary) -> Dictionary:
	return {
		"shop_id": "%s:%s" % [String(kind), String(definition.get("id", ""))],
		"kind": kind,
		"definition": definition.duplicate(true),
		"purchased": false,
	}
