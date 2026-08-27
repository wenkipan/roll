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
@onready var hook_bus: HookBus = $HookBus
@onready var effect_queue: EffectQueue = $EffectQueue
@onready var relic_system: RelicSystem = $RelicSystem
@onready var action_timeline: ActionTimeline = $ActionTimeline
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
var _modifiers: Dictionary = {}
var _mass_gained := 0.0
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
	action_timeline.set_actions(_default_timeline_actions())
	relic_system.configure(hook_bus, effect_queue)
	effect_queue.effect_applied.connect(_on_effect_applied)
	world_interaction_controller = WorldInteractionControllerScript.new() as WorldInteractionController
	world_interaction_controller.name = "WorldInteractionController"
	world.add_child(world_interaction_controller)
	world_interaction_controller.egg_collision.connect(_on_egg_collision)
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
	if not egg.position.is_finite() or not egg.linear_velocity.is_finite():
		_finish_roll()
		return
	_previous_roll_seconds = _roll_seconds
	_roll_seconds += delta
	hook_bus.publish(&"elapsed", {"previous": _previous_roll_seconds, "current": _roll_seconds, "position": egg.global_position}, _snapshot())
	action_timeline.advance(_previous_roll_seconds, _roll_seconds)
	_track_motion(delta)
	effect_queue.drain(_apply_effect)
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
	world_interaction_controller.configure(
		hook_bus,
		obstacle_pile,
		func() -> void: effect_queue.drain(_apply_effect),
		balance
	)
	camera.position = course.camera_start_position()


func _spawn_placement_egg() -> void:
	if is_instance_valid(egg):
		egg.free()
	_reload_course()
	effect_queue.clear()
	relic_system.begin_run()
	_stats = balance.base_stats()
	_modifiers.clear()
	_mass_gained = 0.0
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
	relic_system.apply_run_start()
	effect_queue.drain(_apply_effect)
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
	action_timeline.reset_playback()
	game_state.close_rewards()
	_publish_metrics()


func _release_egg() -> void:
	game_state.set_phase(GameState.Phase.ROLLING)
	_release_x = egg.position.x
	egg.release_body()
	hook_bus.publish(&"release", {"position": egg.global_position}, _snapshot())
	action_timeline.begin_playback()
	_was_airborne = true
	effect_queue.drain(_apply_effect)


func _track_motion(delta: float) -> void:
	var is_airborne := not egg.grounded
	if is_airborne:
		var previous_airtime := _current_airtime_s
		_current_airtime_s += delta
		hook_bus.publish(&"airtime", {"previous": previous_airtime, "current": _current_airtime_s, "position": egg.global_position}, _snapshot())
	elif _was_airborne:
		_current_airtime_s = 0.0
	_was_airborne = is_airborne

	var progress_m := maxf(0.0, (egg.position.x - _release_x) / balance.pixels_per_meter)
	var previous_distance := _furthest_distance_m
	_furthest_distance_m = maxf(_furthest_distance_m, progress_m)
	if _furthest_distance_m > previous_distance:
		hook_bus.publish(&"distance", {"previous": previous_distance, "current": _furthest_distance_m, "position": egg.global_position}, _snapshot())

	var previous_rotation := _rotation_turns
	_rotation_turns += absf(egg.angular_velocity) * delta / TAU
	if _rotation_turns > previous_rotation:
		hook_bus.publish(&"rotation", {"previous": previous_rotation, "current": _rotation_turns, "position": egg.global_position}, _snapshot())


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
	action_timeline.stop_playback()
	_publish_metrics()
	if reached_finish:
		game_state.set_phase(GameState.Phase.VICTORY)
		game_state.close_rewards()
		return
	game_state.set_phase(GameState.Phase.REWARD)
	game_state.open_rewards(relic_system.choices(_rng, 3, round_number))


func _on_reward_selected(definition: Dictionary) -> void:
	if phase != GameState.Phase.REWARD:
		return
	relic_system.add_relic(definition)
	game_state.advance_round()
	_spawn_placement_egg()


func _on_timeline_action_move_requested(action_id: String, lane: int, start_s: float) -> void:
	if phase != GameState.Phase.PLACEMENT:
		return
	action_timeline.move_action(action_id, lane, start_s)


func _on_timeline_action_triggered(action: Dictionary) -> void:
	match StringName(action.get("type", &"")):
		&"accelerate":
			effect_queue.enqueue({
				"action": &"apply_impulse",
				"direction": &"radial",
				"amount": float(action.get("amount", 600.0)),
				"source_timeline_action_id": String(action.get("id", "")),
				"source_title": String(action.get("title", "加速")),
				"at": egg.global_position if is_instance_valid(egg) else Vector2.ZERO,
			})


func _on_egg_collision(sample: Dictionary) -> void:
	if phase != GameState.Phase.ROLLING or _dying:
		return
	var shell_before := _effective_shell_threshold()
	var impulse := float(sample.incoming_impulse)
	if impulse > shell_before:
		_stats.health = maxf(0.0, float(_stats.health) - 1.0)
		_spawn_effect_text("生命 -1", sample.position - Vector2(0.0, 62.0))
	var payload := sample.duplicate(true)
	payload["shell_threshold"] = shell_before
	hook_bus.publish(&"egg_collision", payload, _snapshot())
	effect_queue.drain(_apply_effect)
	var target := sample.get("target_body") as ObstacleBody
	if target != null:
		world_interaction_controller.resolve_obstacle_after_effects(target, sample)
	if float(_stats.health) <= 0.0:
		_dying = true
		_finish_roll(&"egg_broken")
	else:
		_publish_metrics()


func _apply_effect(effect: Dictionary) -> void:
	if not is_instance_valid(egg):
		return
	var action := StringName(effect.get("action", &""))
	match action:
		&"modify_stat":
			_apply_stat_points(StringName(effect.target), float(effect.amount), effect)
		&"multiply_speed":
			egg.multiply_forward_speed(float(effect.factor))
		&"add_speed", &"egg_forward_speed":
			egg.add_forward_speed(float(effect.amount))
		&"egg_upward_speed":
			egg.add_upward_speed(float(effect.amount))
		&"egg_angular_speed":
			egg.add_forward_angular_speed(float(effect.amount))
		&"apply_impulse":
			_apply_active_impulse(effect)
		&"enable_modifier":
			_modifiers[StringName(effect.modifier)] = effect.duplicate(true)
		&"destroy_below_shell":
			effect["shell_threshold"] = _effective_shell_threshold()
			effect["incoming_impulse"] = float(effect.get("collision", {}).get("incoming_impulse", 0.0))
			world_interaction_controller.apply_world_effect(effect)
		&"obstacle_impulse":
			world_interaction_controller.apply_world_effect(effect)


func _apply_stat_points(target: StringName, amount: float, context: Dictionary = {}) -> void:
	if not _stats.has(target):
		return
	var limits: Vector2 = balance.stat_limits()[target]
	var before := float(_stats[target])
	_stats[target] = clampf(before + amount, limits.x, limits.y)
	var actual := float(_stats[target]) - before
	if target == &"max_health":
		_stats.health = minf(float(_stats.max_health), float(_stats.health) + maxf(0.0, actual))
	if target == &"mass" and actual > 0.0:
		var previous_gain := _mass_gained
		_mass_gained += actual
		hook_bus.publish(&"stat_increased", {"stat": &"mass", "previous": previous_gain, "current": _mass_gained, "amount": actual, "position": egg.global_position}, _snapshot(), _context_from_effect(context))
	_apply_body_stats()


func _apply_active_impulse(effect: Dictionary) -> void:
	var direction := StringName(effect.get("direction", &"radial"))
	var amount := float(effect.get("amount", 0.0))
	if direction == &"up" and _modifiers.has(&"up_impulse_from_mass"):
		var modifier: Dictionary = _modifiers[&"up_impulse_from_mass"]
		amount += floor(float(_stats.mass) / float(modifier.interval)) * float(modifier.amount)
	egg.apply_gameplay_impulse(direction, amount)
	hook_bus.publish(&"active_impulse", {"direction": direction, "amount": amount, "position": egg.global_position}, _snapshot(), _context_from_effect(effect))


func _apply_body_stats() -> void:
	if is_instance_valid(egg):
		egg.apply_physical_stats(_stats.volume, _stats.friction, _stats.elasticity, _stats.mass)


func _effective_shell_threshold() -> float:
	var result := float(_stats.shell_threshold)
	if _modifiers.has(&"shell_from_mass"):
		var modifier: Dictionary = _modifiers[&"shell_from_mass"]
		result += floor(float(_stats.mass) / float(modifier.interval)) * float(modifier.amount)
	if _modifiers.has(&"shell_from_speed") and is_instance_valid(egg):
		var modifier: Dictionary = _modifiers[&"shell_from_speed"]
		var speed_mps := egg.linear_velocity.length() / balance.pixels_per_meter
		result += floor(speed_mps / float(modifier.interval)) * float(modifier.amount)
	return result


func _context_from_effect(effect: Dictionary) -> Dictionary:
	return {
		"root_event_id": int(effect.get("root_event_id", 0)),
		"depth": int(effect.get("depth", 0)),
		"ancestry": effect.get("ancestry", []).duplicate(),
	}


func _snapshot() -> Dictionary:
	var snapshot := _stats.duplicate(true)
	snapshot["shell_threshold_effective"] = _effective_shell_threshold()
	snapshot["grounded"] = egg.grounded if is_instance_valid(egg) else false
	snapshot["egg_velocity_x"] = egg.linear_velocity.x if is_instance_valid(egg) else 0.0
	snapshot["egg_angular_speed"] = egg.angular_velocity if is_instance_valid(egg) else 0.0
	snapshot["distance"] = _furthest_distance_m
	return snapshot


func _on_effect_applied(effect: Dictionary) -> void:
	var relic_id := String(effect.get("source_relic_id", ""))
	var timeline_action_id := String(effect.get("source_timeline_action_id", ""))
	if relic_id.is_empty() and timeline_action_id.is_empty():
		return
	if not relic_id.is_empty():
		game_state.notify_relic_triggered(relic_id)
	var at: Variant = effect.get("at")
	var position := at as Vector2 if at is Vector2 else egg.global_position
	_spawn_effect_text(String(effect.source_title), position - Vector2(0.0, 44.0))


func _default_timeline_actions() -> Array[Dictionary]:
	return [
		{"id": "accelerate_1", "lane": 0, "start_s": 1.0, "type": &"accelerate", "title": "加速", "amount": 600.0},
		{"id": "accelerate_2", "lane": 1, "start_s": 2.0, "type": &"accelerate", "title": "加速", "amount": 600.0},
		{"id": "accelerate_3", "lane": 0, "start_s": 3.0, "type": &"accelerate", "title": "加速", "amount": 600.0},
		{"id": "accelerate_4", "lane": 1, "start_s": 4.0, "type": &"accelerate", "title": "加速", "amount": 600.0},
	]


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
