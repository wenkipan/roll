extends Node2D

const PIXELS_PER_METER := 100.0
const STOP_SPEED_THRESHOLD := 16.0
const STOP_HOLD_SECONDS := 2.0
const METRICS_PUBLISH_INTERVAL := 0.05
const CAMERA_PLACEMENT_POSITION := Vector2(520.0, 155.0)
const CAMERA_FOLLOW_X_OFFSET := 155.0
const CAMERA_FOLLOW_Y_OFFSET := 130.0
const THREE_SECOND_INTERVAL := 3.0

const BASE_STATS := {
	"volume": 100.0,
	"friction": 34.0,
	"elasticity": 24.0,
	"mass": 1.0,
	"speed": 1.0,
	"angular_speed": 1.0,
}

@onready var world: Node2D = $World
@onready var course: EndlessCourse = $World/Course
@onready var obstacle_pile: ObstaclePile = $World/ObstaclePile
@onready var effects_root: Node2D = $World/Effects
@onready var camera: Camera2D = $World/Camera
@onready var hook_bus: HookBus = $HookBus
@onready var effect_queue: EffectQueue = $EffectQueue
@onready var relic_system: RelicSystem = $RelicSystem
@onready var game_state: GameState = $GameState
@onready var hud: GameHUD = $HUD

var egg: RollBody

var phase: int:
	get: return game_state.phase
var round_number: int:
	get: return game_state.round_number
var best_distance_m: float:
	get: return game_state.best_distance_m

var _rng := RandomNumberGenerator.new()
var _bonuses: Dictionary = {}
var _stats: Dictionary = BASE_STATS.duplicate(true)
var _release_x := 0.0
var _furthest_distance_m := 0.0
var _travel_accumulator_m := 0.0
var _rotation_accumulator_turns := 0.0
var _airtime_accumulator_s := 0.0
var _three_second_accumulator_s := 0.0
var _settle_seconds := 0.0
var _previous_position := Vector2.ZERO
var _stats_hook_pending := false
var _was_airborne := false
var _metrics_publish_accumulator := 0.0


func _ready() -> void:
	_rng.randomize()
	relic_system.configure(hook_bus, effect_queue)
	effect_queue.effect_applied.connect(_on_effect_applied)
	_spawn_placement_egg()


func _process(_delta: float) -> void:
	if not is_instance_valid(egg):
		return
	if phase == GameState.Phase.PLACEMENT:
		egg.position = course.placement_from_pointer(get_global_mouse_position())
		egg.rotation = course.placement_rotation()
	camera.position = _camera_target()


func _camera_target() -> Vector2:
	if not is_instance_valid(egg):
		return camera.position
	if phase == GameState.Phase.PLACEMENT:
		return CAMERA_PLACEMENT_POSITION
	if phase == GameState.Phase.ROLLING:
		return Vector2(
			maxf(CAMERA_PLACEMENT_POSITION.x, egg.position.x + CAMERA_FOLLOW_X_OFFSET),
			maxf(CAMERA_PLACEMENT_POSITION.y, egg.position.y + CAMERA_FOLLOW_Y_OFFSET)
		)
	return camera.position


func _physics_process(delta: float) -> void:
	if phase != GameState.Phase.ROLLING or not is_instance_valid(egg):
		return

	if _stats_hook_pending:
		_stats_hook_pending = false
		hook_bus.publish(&"stats_changed", {}, _snapshot())

	var lookahead := maxf(1200.0, absf(egg.linear_velocity.x) * 2.5)
	course.ensure_surface_to(egg.position.x + lookahead)
	_track_motion(delta)
	hook_bus.publish(&"motion_sample", {}, _snapshot())
	effect_queue.drain(_apply_effect)
	_update_settle(delta)
	_publish_metrics_if_due(delta)


func _unhandled_input(event: InputEvent) -> void:
	if phase != GameState.Phase.PLACEMENT:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_release_egg()
		get_viewport().set_input_as_handled()


func _spawn_placement_egg() -> void:
	if is_instance_valid(egg):
		egg.queue_free()
	obstacle_pile.reset_pile(course)
	effect_queue.clear()
	relic_system.begin_run()
	_reset_run_stats()
	egg = RollBody.new()
	egg.name = "Egg"
	world.add_child(egg)
	egg.position = course.placement_position(300.0)
	egg.rotation = course.placement_rotation()
	egg.set_preview(true)
	game_state.set_phase(GameState.Phase.PLACEMENT)
	_settle_seconds = 0.0
	_furthest_distance_m = 0.0
	_travel_accumulator_m = 0.0
	_rotation_accumulator_turns = 0.0
	_airtime_accumulator_s = 0.0
	_three_second_accumulator_s = 0.0
	_stats_hook_pending = false
	_was_airborne = false
	_metrics_publish_accumulator = 0.0
	game_state.close_rewards()
	_publish_metrics()


func _release_egg() -> void:
	game_state.set_phase(GameState.Phase.ROLLING)
	_release_x = egg.position.x
	_previous_position = egg.position
	egg.release_body()
	hook_bus.publish(&"run_started", {"round": round_number}, _snapshot())
	_was_airborne = true
	hook_bus.publish(&"airborne_started", {}, _snapshot())
	effect_queue.drain(_apply_effect)


func _track_motion(delta: float) -> void:
	var is_airborne := not egg.grounded
	if is_airborne != _was_airborne:
		_was_airborne = is_airborne
		hook_bus.publish(&"airborne_started" if is_airborne else &"airborne_ended", {}, _snapshot())

	var movement_m := absf(egg.position.x - _previous_position.x) / PIXELS_PER_METER
	_travel_accumulator_m += movement_m
	var distance_steps := int(floor(_travel_accumulator_m))
	if distance_steps > 0:
		_travel_accumulator_m -= distance_steps
		hook_bus.publish(&"distance_step", {"steps": distance_steps}, _snapshot())

	_rotation_accumulator_turns += absf(egg.angular_velocity) * delta / TAU
	var rotation_steps := int(floor(_rotation_accumulator_turns))
	if rotation_steps > 0:
		_rotation_accumulator_turns -= rotation_steps
		hook_bus.publish(&"rotation_step", {"steps": rotation_steps}, _snapshot())

	if is_airborne:
		_airtime_accumulator_s += delta
		var airtime_steps := int(floor(_airtime_accumulator_s))
		if airtime_steps > 0:
			_airtime_accumulator_s -= airtime_steps
			hook_bus.publish(&"airtime_step", {"steps": airtime_steps}, _snapshot())

	_three_second_accumulator_s += delta
	var three_second_steps := int(floor(_three_second_accumulator_s / THREE_SECOND_INTERVAL))
	if three_second_steps > 0:
		_three_second_accumulator_s -= three_second_steps * THREE_SECOND_INTERVAL
		hook_bus.publish(&"three_second_step", {"steps": three_second_steps}, _snapshot())

	_previous_position = egg.position
	_furthest_distance_m = maxf(_furthest_distance_m, (egg.position.x - _release_x) / PIXELS_PER_METER)


func _update_settle(delta: float) -> void:
	if egg.linear_velocity.length() < STOP_SPEED_THRESHOLD:
		_settle_seconds += delta
	else:
		_settle_seconds = 0.0
	if _settle_seconds >= STOP_HOLD_SECONDS:
		_finish_roll()


func _finish_roll() -> void:
	game_state.set_phase(GameState.Phase.REWARD)
	egg.freeze = true
	egg.sleeping = true
	_publish_metrics()
	var choices := relic_system.choices(_rng, 3)
	game_state.open_rewards(choices)


func _on_reward_selected(definition: Dictionary) -> void:
	if phase != GameState.Phase.REWARD:
		return
	relic_system.add_relic(definition)
	game_state.advance_round()
	_spawn_placement_egg()


func _apply_effect(effect: Dictionary) -> void:
	match String(effect.effect):
		"add_stat_percent":
			_apply_stat_bonus(String(effect.target), float(effect.amount))
		"multiply_velocity":
			if is_instance_valid(egg):
				egg.multiply_current_velocity(float(effect.factor))
		"multiply_angular_velocity":
			if is_instance_valid(egg):
				egg.multiply_current_angular_velocity(float(effect.factor))
		"jump":
			if is_instance_valid(egg):
				egg.jump(float(effect.amount))


func _apply_stat_bonus(target: String, amount: float) -> void:
	var old_speed_ratio := 1.0 + float(_bonuses.get("speed", 0.0))
	var old_angular_ratio := 1.0 + float(_bonuses.get("angular_speed", 0.0))
	_bonuses[target] = float(_bonuses.get(target, 0.0)) + amount
	_recalculate_stats()
	if is_instance_valid(egg):
		if target == "speed":
			var new_speed_ratio := 1.0 + float(_bonuses.speed)
			egg.multiply_current_velocity(new_speed_ratio / maxf(0.01, old_speed_ratio))
		elif target == "angular_speed":
			var new_angular_ratio := 1.0 + float(_bonuses.angular_speed)
			egg.multiply_current_angular_velocity(new_angular_ratio / maxf(0.01, old_angular_ratio))
		else:
			egg.apply_physical_stats(_stats.volume, _stats.friction, _stats.elasticity, _stats.mass)
	_stats_hook_pending = true


func _reset_run_stats() -> void:
	_bonuses = {
		"volume": 0.0,
		"friction": 0.0,
		"elasticity": 0.0,
		"mass": 0.0,
		"speed": 0.0,
		"angular_speed": 0.0,
	}
	_recalculate_stats()


func _recalculate_stats() -> void:
	_stats = {}
	for key in BASE_STATS:
		_stats[key] = float(BASE_STATS[key]) * (1.0 + float(_bonuses.get(key, 0.0)))
	if is_instance_valid(egg):
		egg.apply_physical_stats(_stats.volume, _stats.friction, _stats.elasticity, _stats.mass)


func _snapshot() -> Dictionary:
	var snapshot := _stats.duplicate(true)
	snapshot["physical_angular_speed"] = absf(egg.angular_velocity) if is_instance_valid(egg) else 0.0
	snapshot["physical_speed"] = egg.linear_velocity.length() if is_instance_valid(egg) else 0.0
	snapshot["distance"] = _furthest_distance_m
	snapshot["grounded"] = egg.grounded if is_instance_valid(egg) else false
	return snapshot


func _on_effect_applied(effect: Dictionary) -> void:
	if bool(effect.get("silent", false)):
		return
	game_state.notify_relic_triggered(String(effect.source_relic_id))
	if is_instance_valid(egg):
		_spawn_effect_text(String(effect.source_title), egg.position - Vector2(0.0, 48.0))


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
	var speed := egg.linear_velocity.length() / PIXELS_PER_METER if is_instance_valid(egg) else 0.0
	var angular_turns := absf(egg.angular_velocity) / TAU if is_instance_valid(egg) else 0.0
	game_state.update_metrics({
		"distance_m": _furthest_distance_m,
		"speed_mps": speed,
		"angular_turns": angular_turns,
		"stats": _stats,
		"settle_ratio": _settle_seconds / STOP_HOLD_SECONDS,
	})


func _publish_metrics_if_due(delta: float) -> void:
	_metrics_publish_accumulator += delta
	if _metrics_publish_accumulator >= METRICS_PUBLISH_INTERVAL:
		_publish_metrics()
