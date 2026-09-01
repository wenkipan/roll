extends Node2D

const WorldInteractionControllerScript := preload("res://scripts/world_interaction_controller.gd")
const LaunchControllerScript := preload("res://scripts/launch_controller.gd")
const DEFAULT_BALANCE: GameBalance = preload("res://config/game_balance.tres")

@export var balance: GameBalance = DEFAULT_BALANCE
@export var random_seed := -1

@onready var world: Node2D = $World
@onready var course: GameCourse = $World/Course
@onready var effects_root: Node2D = $World/Effects
@onready var camera: Camera2D = $World/Camera
@onready var event_queue: EventQueue = $EventQueue
@onready var action_system: ActionSystem = $ActionSystem
@onready var relic_system: RelicSystem = $RelicSystem
@onready var game_state: GameState = $GameState
@onready var hud: GameHUD = $HUD

var egg: RollBody
var eggs: Array[RollBody] = []
var world_interaction_controller: WorldInteractionController
var launch_controller: Node2D
var phase: int:
	get: return game_state.phase
var round_number: int:
	get: return game_state.round_number
var best_distance_m: float:
	get: return game_state.best_distance_m

var _rng := RandomNumberGenerator.new()
var _stats: Dictionary = {}
var _egg_stats: Dictionary = {}
var _egg_distances: Dictionary = {}
var _dying_eggs: Dictionary = {}
var _release_position := Vector2.ZERO
var _round_release_position := Vector2.ZERO
var _furthest_distance_m := 0.0
var _rotation_turns := 0.0
var _current_airtime_s := 0.0
var _settle_seconds := 0.0
var _was_airborne := false
var _metrics_publish_accumulator := 0.0
var _roll_seconds := 0.0
var _previous_roll_seconds := 0.0
var _last_roll_seconds := 0.0
var _pending_finish_reason := &""


func _ready() -> void:
	if random_seed >= 0:
		_rng.seed = random_seed
	else:
		_rng.randomize()
	_stats = balance.base_stats()
	camera.position_smoothing_enabled = balance.camera_smoothing_enabled
	camera.position_smoothing_speed = balance.camera_smoothing_speed
	event_queue.event_dispatching.connect(_on_event)
	action_system.configure(event_queue, _rng)
	relic_system.configure(event_queue, action_system)
	world_interaction_controller = WorldInteractionControllerScript.new() as WorldInteractionController
	world_interaction_controller.name = "WorldInteractionController"
	world.add_child(world_interaction_controller)
	world_interaction_controller.configure(event_queue, course.blocks, balance)
	launch_controller = LaunchControllerScript.new()
	launch_controller.name = "LaunchController"
	world.add_child(launch_controller)
	launch_controller.configure(balance)
	launch_controller.aim_changed.connect(_on_aim_changed)
	launch_controller.launch_requested.connect(_release_egg)
	_start_round()


func _process(_delta: float) -> void:
	camera.position = _camera_target()


func _physics_process(delta: float) -> void:
	if phase != GameState.Phase.ROLLING:
		return
	_prune_eggs()
	event_queue.drain()
	if is_instance_valid(egg) and (not egg.position.is_finite() or not egg.linear_velocity.is_finite()):
		_finish_roll()
		return
	_previous_roll_seconds = _roll_seconds
	_roll_seconds += delta
	if is_instance_valid(egg):
		event_queue.push(&"time_elapsed", {
			"delta": delta,
			"previous": _previous_roll_seconds,
			"current": _roll_seconds,
			"position": egg.global_position,
			"source_egg": egg,
		})
	_track_motion(delta)
	event_queue.drain()
	if phase != GameState.Phase.ROLLING:
		return
	_update_settle(delta)
	if phase == GameState.Phase.ROLLING and _roll_seconds >= balance.max_roll_seconds \
			and _pending_finish_reason.is_empty():
		if is_instance_valid(egg):
			egg.stop_motion()
		_request_finish(&"timeout")
	_publish_metrics_if_due(delta)


func _unhandled_input(event: InputEvent) -> void:
	if phase != GameState.Phase.PLACEMENT:
		return
	if launch_controller.handle_input(event, get_global_mouse_position()):
		get_viewport().set_input_as_handled()


func _camera_target() -> Vector2:
	if phase == GameState.Phase.PLACEMENT:
		return course.camera_start_position()
	if phase == GameState.Phase.ROLLING:
		var focus := _camera_focus_egg()
		if not is_instance_valid(focus):
			return camera.position
		var start := course.camera_start_position()
		return Vector2(
			maxf(start.x, focus.position.x + balance.camera_follow_offset.x),
			maxf(start.y, focus.position.y + balance.camera_follow_offset.y)
		)
	return camera.position


func _spawn_placement_egg() -> void:
	_start_round()


func _start_round() -> void:
	_clear_round_eggs()
	event_queue.clear()
	action_system.stop_cooldowns()
	world_interaction_controller.begin_round()
	relic_system.begin_round()
	game_state.begin_round(balance.eggs_per_round)
	game_state.close_shop()
	launch_controller.reset_aim()
	_round_release_position = course.initial_placement_position()
	launch_controller.begin_round(_round_release_position, course.placement_surface_position())
	_furthest_distance_m = 0.0
	_last_roll_seconds = 0.0
	_spawn_next_egg()


func _spawn_next_egg() -> void:
	event_queue.clear()
	_stats = balance.base_stats()
	egg = RollBody.new()
	egg.name = "Egg%d" % game_state.shot_number
	egg.balance = balance
	world.add_child(egg)
	eggs.push_back(egg)
	_egg_stats[egg.get_instance_id()] = _stats
	_egg_distances[egg.get_instance_id()] = 0.0
	egg.apply_physical_stats(_stats.volume, _stats.friction, _stats.elasticity, _stats.mass)
	egg.position = _round_release_position
	egg.rotation = course.placement_rotation()
	egg.set_preview(true)
	world_interaction_controller.register_egg(egg)
	_begin_run_build()
	_stats.health = _stats.max_health
	_apply_body_stats(egg, _stats)
	game_state.set_phase(GameState.Phase.PLACEMENT)
	_settle_seconds = 0.0
	_rotation_turns = 0.0
	_current_airtime_s = 0.0
	_was_airborne = false
	_metrics_publish_accumulator = 0.0
	_roll_seconds = 0.0
	_previous_roll_seconds = 0.0
	_pending_finish_reason = &""
	launch_controller.begin_aim(egg)
	_publish_metrics()


func _release_egg(launch_impulse: Vector2 = Vector2.ZERO) -> void:
	if phase != GameState.Phase.PLACEMENT or not is_instance_valid(egg):
		return
	if _has_moving_eggs():
		return
	if launch_impulse.is_zero_approx():
		launch_impulse = launch_controller.launch_impulse()
	game_state.set_phase(GameState.Phase.ROLLING)
	launch_controller.begin_flight(egg)
	_release_position = egg.position
	egg.release_body()
	egg.apply_central_impulse(launch_impulse)
	action_system.start_cooldowns()
	_was_airborne = not egg.grounded
	event_queue.push(&"released", {
		"position": egg.global_position,
		"stats": _stats.duplicate(true),
		"source_egg": egg,
		"shot_number": game_state.shot_number,
		"angle_degrees": game_state.launch_angle_degrees,
		"power_ratio": game_state.launch_power_ratio,
		"launch_impulse": launch_impulse,
	})
	event_queue.drain()


func _track_motion(delta: float) -> void:
	if is_instance_valid(egg):
		var is_airborne := not egg.grounded
		if is_airborne:
			var previous_airtime := _current_airtime_s
			_current_airtime_s += delta
			var previous_step := int(floor(previous_airtime / 0.5))
			var current_step := int(floor(_current_airtime_s / 0.5))
			for step in range(previous_step + 1, current_step + 1):
				event_queue.push(&"airtime_step", {
					"step": step,
					"current": float(step) * 0.5,
					"position": egg.global_position,
					"source_egg": egg,
				})
		elif _was_airborne:
			event_queue.push(&"landed", {
				"airtime": _current_airtime_s,
				"position": egg.global_position,
				"source_egg": egg,
			})
			_current_airtime_s = 0.0
		_was_airborne = is_airborne

	for candidate in eggs:
		if not is_instance_valid(candidate):
			continue
		var instance_id := candidate.get_instance_id()
		var candidate_progress := course.progress_from(_round_release_position, candidate.position) \
			/ balance.pixels_per_meter
		var previous_distance := float(_egg_distances.get(instance_id, 0.0))
		var current_distance := maxf(previous_distance, candidate_progress)
		_egg_distances[instance_id] = current_distance
		_furthest_distance_m = maxf(_furthest_distance_m, current_distance)
		if current_distance > previous_distance:
			event_queue.push(&"distance_changed", {
				"previous": previous_distance,
				"current": current_distance,
				"round_best": _furthest_distance_m,
				"position": candidate.global_position,
				"source_egg": candidate,
			})

	if is_instance_valid(egg):
		var previous_rotation := _rotation_turns
		_rotation_turns += absf(egg.angular_velocity) * delta / TAU
		if _rotation_turns > previous_rotation:
			event_queue.push(&"rotation_changed", {
				"previous": previous_rotation,
				"current": _rotation_turns,
				"position": egg.global_position,
				"source_egg": egg,
			})


func _update_settle(delta: float) -> void:
	var all_settled := true
	for candidate in eggs:
		if not is_instance_valid(candidate) or not candidate.released or candidate.freeze or candidate.sleeping:
			continue
		if candidate.linear_velocity.length() >= balance.stop_speed_threshold:
			all_settled = false
			break
	if all_settled:
		_settle_seconds += delta
	else:
		_settle_seconds = 0.0
	if _settle_seconds >= balance.stop_hold_seconds:
		_finish_roll(_pending_finish_reason if not _pending_finish_reason.is_empty() else &"settled")


func _finish_roll(reason: StringName = &"settled") -> void:
	if phase != GameState.Phase.ROLLING:
		return
	var finished_egg := egg
	_last_roll_seconds = _roll_seconds
	_pending_finish_reason = &""
	launch_controller.finish_flight(finished_egg)
	if is_instance_valid(finished_egg):
		if reason == &"timeout":
			finished_egg.stop_motion()
		else:
			finished_egg.sleeping = true
	action_system.stop_cooldowns()
	event_queue.push(&"run_ended", {
		"reason": reason,
		"distance": _furthest_distance_m,
		"shot_number": game_state.shot_number,
		"source_egg": finished_egg,
	})
	event_queue.drain()
	_publish_metrics()
	if game_state.shot_number < game_state.shots_per_round:
		game_state.advance_shot()
		_spawn_next_egg()
		return
	game_state.set_phase(GameState.Phase.SHOP)
	game_state.open_shop(
		relic_system.choices(_rng, 2, round_number),
		action_system.shop_choices(_rng, 3)
	)


func _on_shop_item_selected(shop_id: String) -> void:
	if phase != GameState.Phase.SHOP:
		return
	var item := game_state.purchase_shop_item(shop_id)
	if item.is_empty():
		return
	var definition: Dictionary = item.definition
	if StringName(item.kind) == &"relic":
		relic_system.add_relic(definition)
	else:
		action_system.add_to_backpack(definition)


func _on_shop_continue_requested() -> void:
	if phase != GameState.Phase.SHOP:
		return
	game_state.advance_round()
	_start_round()


func _on_action_move_requested(instance_id: String, target_slot: int) -> void:
	if phase not in [GameState.Phase.PLACEMENT, GameState.Phase.SHOP]:
		return
	if not action_system.move_instance(instance_id, target_slot):
		return
	if phase == GameState.Phase.PLACEMENT:
		_refresh_placement_build()


func _begin_run_build() -> void:
	action_system.begin_run()
	relic_system.begin_run()
	event_queue.push(&"run_started", {
		"stats": _stats.duplicate(true),
		"action_counts": action_system.action_counts(),
		"source_egg": egg,
		"shot_number": game_state.shot_number,
	})
	event_queue.drain()


func _refresh_placement_build() -> void:
	event_queue.clear()
	_stats = balance.base_stats()
	_egg_stats[egg.get_instance_id()] = _stats
	_begin_run_build()
	_stats.health = _stats.max_health
	_apply_body_stats(egg, _stats)
	_publish_metrics()


func _on_event(event: Dictionary) -> void:
	var data: Dictionary = event.get("data", {})
	match StringName(event.get("type", &"")):
		&"stat_change":
			_apply_stat_change(data)
		&"impulse":
			_apply_impulse(data)
		&"collision":
			_apply_collision_damage(data)
		&"land":
			_land_egg(data)
		&"forward_speed_change":
			_apply_speed_change(data, &"forward")
		&"upward_speed_change":
			_apply_speed_change(data, &"up")
		&"angular_speed_change":
			_apply_speed_change(data, &"angular")
		&"relic_triggered":
			var relic_id := String(data.get("relic_id", ""))
			if not relic_id.is_empty():
				game_state.notify_relic_triggered(relic_id)
		&"action_triggered":
			var action := data.get("action") as Action
			var source_egg := _event_egg(data)
			if action != null and is_instance_valid(source_egg):
				_spawn_effect_text(String(action_system.snapshot_for(action).title), source_egg.global_position - Vector2(0.0, 44.0))


func _apply_stat_change(data: Dictionary) -> void:
	var target_egg := _event_egg(data)
	if not is_instance_valid(target_egg):
		return
	var target_stats := _stats_for(target_egg)
	var stat := StringName(data.get("stat", &""))
	if not target_stats.has(stat):
		return
	var before := float(target_stats[stat])
	var amount := float(data.get("amount", 0.0))
	var after := before + amount
	if stat == &"health":
		after = clampf(after, 0.0, float(target_stats.max_health))
	else:
		var limits: Vector2 = balance.stat_limits().get(stat, Vector2(-INF, INF))
		after = clampf(after, limits.x, limits.y)
	target_stats[stat] = after
	var delta := after - before
	if is_zero_approx(delta):
		return
	if stat == &"max_health":
		target_stats.health = clampf(float(target_stats.health) + maxf(0.0, delta), 0.0, after)
	_apply_body_stats(target_egg, target_stats)
	var changed := data.duplicate(true)
	changed["source_egg"] = target_egg
	changed["stat"] = stat
	changed["before"] = before
	changed["after"] = after
	changed["delta"] = delta
	changed["position"] = target_egg.global_position
	event_queue.push(&"stat_changed", changed)
	if stat == &"health" and after <= 0.0 and not _dying_eggs.has(target_egg.get_instance_id()):
		_dying_eggs[target_egg.get_instance_id()] = true
		_remove_broken_egg(target_egg)


func _apply_impulse(data: Dictionary) -> void:
	var target_egg := _event_egg(data)
	if not is_instance_valid(target_egg):
		return
	var direction := StringName(data.get("direction", &"radial"))
	var amount := maxf(0.0, float(data.get("amount", 0.0)))
	target_egg.apply_gameplay_impulse(direction, amount)
	var applied := data.duplicate(true)
	applied["amount"] = amount
	applied["position"] = target_egg.global_position
	applied["source_egg"] = target_egg
	event_queue.push(&"impulse_applied", applied)


func _apply_collision_damage(data: Dictionary) -> void:
	if phase == GameState.Phase.SHOP:
		return
	if not bool(data.get("damages_egg", true)):
		return
	var target_egg := _event_egg(data)
	if not is_instance_valid(target_egg) or _dying_eggs.has(target_egg.get_instance_id()):
		return
	if float(data.get("incoming_impulse", 0.0)) > _effective_shell_threshold(target_egg):
		event_queue.push(&"stat_change", {
			"stat": &"health",
			"amount": -1.0,
			"reason": &"collision",
			"source_egg": target_egg,
		})
		_spawn_effect_text("生命 -1", data.get("position", target_egg.global_position) - Vector2(0.0, 62.0))


func _land_egg(data: Dictionary) -> void:
	var target_egg := _event_egg(data)
	if not is_instance_valid(target_egg):
		return
	target_egg.global_position = course.landing_position(target_egg.global_position, balance.egg_half_height)
	target_egg.linear_velocity.y = 0.0
	target_egg.sleeping = false


func _apply_body_stats(target_egg: RollBody = null, target_stats: Dictionary = {}) -> void:
	if target_egg == null:
		target_egg = egg
	if target_stats.is_empty():
		target_stats = _stats_for(target_egg)
	if is_instance_valid(target_egg):
		target_egg.apply_physical_stats(
			target_stats.volume,
			target_stats.friction,
			target_stats.elasticity,
			target_stats.mass
		)


func _effective_shell_threshold(target_egg: RollBody = null) -> float:
	if target_egg == null:
		target_egg = egg
	return float(_stats_for(target_egg).get("shell_threshold", balance.base_shell_threshold))


func _apply_speed_change(data: Dictionary, kind: StringName) -> void:
	var target_egg := _event_egg(data)
	if not is_instance_valid(target_egg):
		return
	var amount := float(data.get("amount", 0.0))
	match kind:
		&"up": target_egg.add_upward_speed(amount)
		&"angular": target_egg.add_forward_angular_speed(amount)
		_: target_egg.add_forward_speed(amount)


func _event_egg(data: Dictionary) -> RollBody:
	var candidate: Variant = data.get("source_egg")
	if candidate is RollBody and is_instance_valid(candidate) and not candidate.is_queued_for_deletion():
		return candidate as RollBody
	return egg if is_instance_valid(egg) and not egg.is_queued_for_deletion() else null


func _stats_for(target_egg: RollBody) -> Dictionary:
	if is_instance_valid(target_egg):
		var instance_id := target_egg.get_instance_id()
		if _egg_stats.has(instance_id):
			return _egg_stats[instance_id]
	return _stats


func _remove_broken_egg(target_egg: RollBody) -> void:
	if not is_instance_valid(target_egg):
		return
	var was_current := target_egg == egg
	if was_current:
		launch_controller.finish_flight(target_egg)
	var instance_id := target_egg.get_instance_id()
	world_interaction_controller.unregister_egg(target_egg)
	eggs.erase(target_egg)
	_egg_stats.erase(instance_id)
	_egg_distances.erase(instance_id)
	target_egg.released = false
	target_egg.queue_free()
	if not was_current:
		return
	launch_controller.end_aim()
	egg = null
	if phase == GameState.Phase.ROLLING:
		_request_finish(&"egg_broken")


func _clear_round_eggs() -> void:
	if is_instance_valid(launch_controller):
		launch_controller.end_round()
	for candidate in eggs:
		if not is_instance_valid(candidate):
			continue
		if is_instance_valid(world_interaction_controller):
			world_interaction_controller.unregister_egg(candidate)
		candidate.free()
	eggs.clear()
	_egg_stats.clear()
	_egg_distances.clear()
	_dying_eggs.clear()
	egg = null


func _prune_eggs() -> void:
	var survivors: Array[RollBody] = []
	for candidate in eggs:
		if is_instance_valid(candidate) and not candidate.is_queued_for_deletion():
			survivors.push_back(candidate)
	eggs = survivors


func _camera_focus_egg() -> RollBody:
	if is_instance_valid(egg) and egg.linear_velocity.length() >= balance.stop_speed_threshold:
		return egg
	var focus := egg if is_instance_valid(egg) else null
	var focus_progress := -INF
	for candidate in eggs:
		if not is_instance_valid(candidate) or candidate.linear_velocity.length() < balance.stop_speed_threshold:
			continue
		var progress := course.progress_from(_round_release_position, candidate.global_position)
		if progress > focus_progress:
			focus_progress = progress
			focus = candidate
	return focus


func _request_finish(reason: StringName) -> void:
	_pending_finish_reason = reason
	action_system.stop_cooldowns()
	if _has_moving_eggs():
		return
	if event_queue.processing():
		call_deferred("_finish_roll", reason)
	else:
		_finish_roll(reason)


func _has_moving_eggs() -> bool:
	for candidate in eggs:
		if not is_instance_valid(candidate) or not candidate.released or candidate.freeze or candidate.sleeping:
			continue
		if candidate.linear_velocity.length() >= balance.stop_speed_threshold:
			return true
	return false


func _on_aim_changed(angle_degrees: float, power_ratio: float) -> void:
	game_state.update_aim(angle_degrees, power_ratio)


func _snapshot() -> Dictionary:
	var snapshot := _stats.duplicate(true)
	snapshot["shell_threshold_effective"] = _effective_shell_threshold()
	snapshot["grounded"] = egg.grounded if is_instance_valid(egg) else false
	snapshot["distance"] = _furthest_distance_m
	return snapshot


func _spawn_effect_text(message: String, at: Vector2) -> void:
	var label := Label.new()
	label.text = message
	label.position = at
	label.z_index = 20
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color("3b2f24"))
	label.add_theme_color_override("font_shadow_color", Color(1.0, 1.0, 1.0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	effects_root.add_child(label)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", at.y - 54.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.72).set_delay(0.18)
	tween.chain().tween_callback(label.queue_free)


func _publish_metrics() -> void:
	_metrics_publish_accumulator = 0.0
	var metrics_stats := _stats.duplicate(true)
	metrics_stats["shell_threshold_effective"] = _effective_shell_threshold()
	game_state.update_metrics({
		"distance_m": _furthest_distance_m,
		"speed_mps": egg.linear_velocity.length() / balance.pixels_per_meter if is_instance_valid(egg) else 0.0,
		"angular_turns": absf(egg.angular_velocity) / TAU if is_instance_valid(egg) else 0.0,
		"stats": metrics_stats,
		"settle_ratio": _settle_seconds / balance.stop_hold_seconds,
	})


func _publish_metrics_if_due(delta: float) -> void:
	_metrics_publish_accumulator += delta
	if _metrics_publish_accumulator >= balance.metrics_publish_interval:
		_publish_metrics()
