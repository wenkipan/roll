class_name GameState
extends Node

signal round_state_changed(round_number: int, phase: Phase)
signal metrics_changed(snapshot: Dictionary)
signal rewards_changed(choices: Array, is_open: bool)
signal relic_triggered(relic_id: String)

enum Phase { PLACEMENT, ROLLING, REWARD, VICTORY }

var phase := Phase.PLACEMENT
var round_number := 1
var best_distance_m := 0.0
var reward_open := false
var reward_choices: Array[Dictionary] = []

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


func open_rewards(choices: Array[Dictionary]) -> void:
	reward_choices.clear()
	for choice in choices:
		reward_choices.push_back(choice.duplicate(true))
	reward_open = true
	rewards_changed.emit(reward_choices, true)


func close_rewards() -> void:
	reward_open = false
	reward_choices.clear()
	rewards_changed.emit(reward_choices, false)


func notify_relic_triggered(relic_id: String) -> void:
	relic_triggered.emit(relic_id)
