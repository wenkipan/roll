extends Node2D

const WorldInteractionControllerScript := preload("res://scripts/world_interaction_controller.gd")
const COURSE_SCENE: PackedScene = preload("res://scenes/course.tscn")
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
var world_interaction_controller: WorldInteractionController
var obstacle_pile: ObstaclePile

var phase: int:
	get: return game_state.phase
var round_number: int:
	get: return game_state.round_number
var best_distance_m: float:
	get: return game_state.best_distance_m

var _rng := RandomNumberGenerator.new()
var _stats: Dictionary = {}
var _flags: Dictionary = {}
var _release_x := 0.0
var _furthest_distance_m := 0.0
var _rotation_turns := 0.0
var _current_airtime_s := 0.0
var _settle_seconds := 0.0
var _was_airborne := false
var _metrics_publish_accumulator := 0.0
var _roll_seconds := 0.0
var _previous_roll_seconds := 0.0
var _dying := false


func _ready() -> void:
	if random_seed >= 0:
		_rng.seed = random_seed
	else:
		_rng.randomize()
	_stats = balance.base_stats()
	camera.position_smoothing_enabled = balance.camera_smoothing_enabled
	camera.position_smoothing_speed = balance.camera_smoothing_speed
	event_queue.event_dispatching.connect(_on_event)
	action_system.configure(event_queue)
	relic_system.configure(event_queue, action_system)
	world_interaction_controller = WorldInteractionControllerScript.new() as WorldInteractionController
	world_interaction_controller.name = "WorldInteractionController"
	world.add_child(world_interaction_controller)
	_spawn_placement_egg()


func _process(_delta: float) -> void:
	if not is_instance_valid(egg):
		return
	if phase == GameState.Phase.PLACEMENT:
		egg.position = course.placement_from_pointer(get_global_mouse_position())
		egg.rotation = course.placement_rotation()
	camera.position = _camera_target()


func _physics_process(delta: float) -> void:
	if phase != GameState.Phase.ROLLING or not is_instance_valid(egg):
		return
	event_queue.drain()
	if not egg.position.is_finite() or not egg.linear_velocity.is_finite():
		_finish_roll()
		return
	_previous_roll_seconds = _roll_seconds
	_roll_seconds += delta
	event_queue.push(&"time_elapsed", {
		"delta": delta,
		"previous": _previous_roll_seconds,
		"current": _roll_seconds,
		"position": egg.global_position,
	})
	_track_motion(delta)
	event_queue.drain()
	if phase != GameState.Phase.ROLLING:
		return
	_update_settle(delta)
	if phase == GameState.Phase.ROLLING and course.has_reached_finish(egg.position):
		_finish_roll(&"finish")
	elif phase == GameState.Phase.ROLLING and _roll_seconds >= balance.max_roll_seconds:
		_finish_roll(&"timeout")
	_publish_metrics_if_due(delta)


func _unhandled_input(event: InputEvent) -> void:
	if phase != GameState.Phase.PLACEMENT:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_release_egg()
		get_viewport().set_input_as_handled()


func _camera_target() -> Vector2:
	if not is_instance_valid(egg):
		return camera.position
	if phase == GameState.Phase.PLACEMENT:
		return course.camera_start_position()
	if phase == GameState.Phase.ROLLING:
		var start := course.camera_start_position()
		return Vector2(
			maxf(start.x, egg.position.x + balance.camera_follow_offset.x),
			maxf(start.y, egg.position.y + balance.camera_follow_offset.y)
		)
	return camera.position


func _reload_course() -> void:
	if is_instance_valid(course):
		world.remove_child(course)
		course.free()
	course = COURSE_SCENE.instantiate() as GameCourse
	course.name = "Course"
	world.add_child(course)
	world.move_child(course, 0)
	obstacle_pile = course.obstacle_pile
	obstacle_pile.apply_balance(balance)
	world_interaction_controller.configure(event_queue, obstacle_pile, balance)
	camera.position = course.camera_start_position()


func _spawn_placement_egg() -> void:
	if is_instance_valid(egg):
		egg.free()
	_reload_course()
	event_queue.clear()
	_stats = balance.base_stats()
	_flags.clear()
	_dying = false
	egg = RollBody.new()
	egg.name = "Egg"
	egg.balance = balance
	world.add_child(egg)
	egg.apply_physical_stats(_stats.volume, _stats.friction, _stats.elasticity, _stats.mass)
	egg.position = course.initial_placement_position()
	egg.rotation = course.placement_rotation()
	egg.set_preview(true)
	world_interaction_controller.begin_run(egg)
	_begin_run_build()
	_stats.health = _stats.max_health
	_apply_body_stats()
	game_state.set_phase(GameState.Phase.PLACEMENT)
	_settle_seconds = 0.0
	_furthest_distance_m = 0.0
	_rotation_turns = 0.0
	_current_airtime_s = 0.0
	_was_airborne = false
	_metrics_publish_accumulator = 0.0
	_roll_seconds = 0.0
	_previous_roll_seconds = 0.0
	game_state.close_shop()
	_publish_metrics()


func _release_egg() -> void:
	game_state.set_phase(GameState.Phase.ROLLING)
	_release_x = egg.position.x
	egg.release_body()
	action_system.start_playback()
	_was_airborne = not egg.grounded
	event_queue.push(&"released", {
		"position": egg.global_position,
		"stats": _stats.duplicate(true),
	})
	event_queue.drain()


func _track_motion(delta: float) -> void:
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
			})
	elif _was_airborne:
		event_queue.push(&"landed", {
			"airtime": _current_airtime_s,
			"position": egg.global_position,
		})
		_current_airtime_s = 0.0
	_was_airborne = is_airborne

	var progress_m := maxf(0.0, (egg.position.x - _release_x) / balance.pixels_per_meter)
	var previous_distance := _furthest_distance_m
	_furthest_distance_m = maxf(_furthest_distance_m, progress_m)
	if _furthest_distance_m > previous_distance:
		event_queue.push(&"distance_changed", {
			"previous": previous_distance,
			"current": _furthest_distance_m,
			"position": egg.global_position,
		})

	var previous_rotation := _rotation_turns
	_rotation_turns += absf(egg.angular_velocity) * delta / TAU
	if _rotation_turns > previous_rotation:
		event_queue.push(&"rotation_changed", {
			"previous": previous_rotation,
			"current": _rotation_turns,
			"position": egg.global_position,
		})


func _update_settle(delta: float) -> void:
	if egg.linear_velocity.length() < balance.stop_speed_threshold:
		_settle_seconds += delta
	else:
		_settle_seconds = 0.0
	if _settle_seconds >= balance.stop_hold_seconds:
		_finish_roll()


func _finish_roll(reason: StringName = &"settled") -> void:
	if phase != GameState.Phase.ROLLING:
		return
	var reached_finish := reason == &"finish" or course.has_reached_finish(egg.position)
	if reached_finish:
		egg.position.x = course.finish_x()
		_furthest_distance_m = (course.finish_x() - _release_x) / balance.pixels_per_meter
	egg.stop_motion()
	action_system.stop_playback()
	event_queue.push(&"run_ended", {"reason": reason, "distance": _furthest_distance_m})
	event_queue.drain()
	_publish_metrics()
	if reached_finish:
		game_state.set_phase(GameState.Phase.VICTORY)
		game_state.close_shop()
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
	_spawn_placement_egg()


func _on_action_move_requested(instance_id: String, lane: int, start_slot: int) -> void:
	if phase not in [GameState.Phase.PLACEMENT, GameState.Phase.SHOP]:
		return
	if not action_system.move_instance(instance_id, lane, start_slot):
		return
	if phase == GameState.Phase.PLACEMENT:
		_refresh_placement_build()


func _begin_run_build() -> void:
	action_system.begin_run()
	relic_system.begin_run()
	event_queue.push(&"run_started", {
		"stats": _stats.duplicate(true),
		"action_counts": action_system.action_counts(),
	})
	event_queue.drain()


func _refresh_placement_build() -> void:
	event_queue.clear()
	_stats = balance.base_stats()
	_flags.clear()
	_dying = false
	_begin_run_build()
	_stats.health = _stats.max_health
	_apply_body_stats()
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
		&"run_flag_change":
			_flags[StringName(data.get("flag", &""))] = bool(data.get("enabled", true))
		&"land":
			_land_egg()
		&"forward_speed_change":
			egg.add_forward_speed(float(data.get("amount", 0.0)))
		&"upward_speed_change":
			egg.add_upward_speed(float(data.get("amount", 0.0)))
		&"angular_speed_change":
			egg.add_forward_angular_speed(float(data.get("amount", 0.0)))
		&"relic_triggered":
			var relic_id := String(data.get("relic_id", ""))
			if not relic_id.is_empty():
				game_state.notify_relic_triggered(relic_id)
		&"action_triggered":
			var action := data.get("action") as Action
			if action != null and is_instance_valid(egg):
				_spawn_effect_text(String(action_system.snapshot_for(action).title), egg.global_position - Vector2(0.0, 44.0))


func _apply_stat_change(data: Dictionary) -> void:
	var stat := StringName(data.get("stat", &""))
	if not _stats.has(stat):
		return
	var before := float(_stats[stat])
	var amount := float(data.get("amount", 0.0))
	var after := before + amount
	if stat == &"health":
		after = clampf(after, 0.0, float(_stats.max_health))
	else:
		var limits: Vector2 = balance.stat_limits().get(stat, Vector2(-INF, INF))
		if stat == &"friction" and bool(_flags.get(&"negative_friction_impulse", false)):
			limits.x = -2.0
		after = clampf(after, limits.x, limits.y)
	_stats[stat] = after
	var delta := after - before
	if is_zero_approx(delta):
		return
	if stat == &"max_health":
		_stats.health = clampf(float(_stats.health) + maxf(0.0, delta), 0.0, after)
	_apply_body_stats()
	var changed := data.duplicate(true)
	changed["stat"] = stat
	changed["before"] = before
	changed["after"] = after
	changed["delta"] = delta
	changed["position"] = egg.global_position if is_instance_valid(egg) else Vector2.ZERO
	event_queue.push(&"stat_changed", changed)
	if stat == &"health" and after <= 0.0 and phase == GameState.Phase.ROLLING and not _dying:
		_dying = true
		_finish_roll(&"egg_broken")


func _apply_impulse(data: Dictionary) -> void:
	if not is_instance_valid(egg):
		return
	var direction := StringName(data.get("direction", &"radial"))
	var amount := maxf(0.0, float(data.get("amount", 0.0)))
	if bool(_flags.get(&"negative_friction_impulse", false)) and float(_stats.friction) < 0.0:
		amount += absf(float(_stats.friction)) * 600.0
	egg.apply_gameplay_impulse(direction, amount)
	var applied := data.duplicate(true)
	applied["amount"] = amount
	applied["position"] = egg.global_position
	event_queue.push(&"impulse_applied", applied)


func _apply_collision_damage(data: Dictionary) -> void:
	if phase != GameState.Phase.ROLLING or _dying:
		return
	if float(data.get("incoming_impulse", 0.0)) > _effective_shell_threshold():
		event_queue.push(&"stat_change", {"stat": &"health", "amount": -1.0, "reason": &"collision"})
		_spawn_effect_text("生命 -1", data.get("position", egg.global_position) - Vector2(0.0, 62.0))


func _land_egg() -> void:
	if not is_instance_valid(egg):
		return
	var surface := course.surface_position(egg.global_position.x)
	egg.global_position = surface + course.surface_normal(egg.global_position.x) * balance.egg_half_height
	egg.linear_velocity.y = 0.0
	egg.sleeping = false


func _apply_body_stats() -> void:
	if is_instance_valid(egg):
		egg.apply_physical_stats(_stats.volume, _stats.friction, _stats.elasticity, _stats.mass)


func _effective_shell_threshold() -> float:
	return float(_stats.shell_threshold)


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
