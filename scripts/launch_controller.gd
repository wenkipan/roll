class_name LaunchController
extends Node2D

signal aim_changed(angle_degrees: float, power_ratio: float)
signal launch_requested(impulse: Vector2)

const SlingshotViewScript := preload("res://scripts/slingshot_view.gd")
const MINIMUM_RELEASE_DRAG := 18.0
const GRAB_RADIUS := 64.0
const TRAIL_SAMPLE_DISTANCE := 10.0
const MAX_TRAIL_POINTS := 480

var balance: GameBalance
var egg: RollBody
var angle_degrees := 0.0
var power_ratio := 1.0

var _slingshot: Node2D
var _rest_position := Vector2.ZERO
var _dragging := false
var _aiming := false
var _tracking_flight := false
var _pull_distance := 0.0
var _previous_trajectory := PackedVector2Array()
var _current_trajectory := PackedVector2Array()


func configure(new_balance: GameBalance) -> void:
	balance = new_balance
	z_as_relative = false
	z_index = 3
	_slingshot = SlingshotViewScript.new()
	_slingshot.name = "Slingshot"
	add_child(_slingshot)
	visible = false
	set_physics_process(false)


func begin_round(rest_position: Vector2, surface_position: Vector2) -> void:
	_rest_position = rest_position
	global_position = rest_position
	_previous_trajectory.clear()
	_current_trajectory.clear()
	_tracking_flight = false
	_aiming = false
	_dragging = false
	_pull_distance = 0.0
	egg = null
	_slingshot.configure(surface_position.y - rest_position.y)
	_slingshot.set_pouch(Vector2.ZERO, false)
	visible = true
	set_physics_process(false)
	queue_redraw()


func end_round() -> void:
	_dragging = false
	_aiming = false
	_tracking_flight = false
	egg = null
	_previous_trajectory.clear()
	_current_trajectory.clear()
	visible = false
	set_physics_process(false)
	queue_redraw()


func reset_aim() -> void:
	set_aim(0.0, 1.0)


func set_aim(new_angle_degrees: float, new_power_ratio: float) -> void:
	if balance == null:
		return
	angle_degrees = clampf(
		new_angle_degrees,
		balance.minimum_launch_angle_degrees,
		balance.maximum_launch_angle_degrees
	)
	power_ratio = clampf(
		new_power_ratio,
		balance.minimum_launch_power_ratio,
		balance.maximum_launch_power_ratio
	)
	aim_changed.emit(angle_degrees, power_ratio)
	queue_redraw()


func begin_aim(new_egg: RollBody) -> void:
	egg = new_egg
	_dragging = false
	_aiming = true
	_tracking_flight = false
	_pull_distance = 0.0
	visible = true
	set_physics_process(false)
	if is_instance_valid(egg):
		egg.global_position = _rest_position
	_slingshot.set_pouch(Vector2.ZERO, true)
	aim_changed.emit(angle_degrees, power_ratio)
	queue_redraw()


func end_aim() -> void:
	_dragging = false
	_aiming = false
	_pull_distance = 0.0
	if not _tracking_flight:
		egg = null
	_slingshot.set_pouch(Vector2.ZERO, false)
	queue_redraw()


func begin_flight(flying_egg: RollBody) -> void:
	egg = flying_egg
	_dragging = false
	_aiming = false
	_tracking_flight = is_instance_valid(egg)
	_pull_distance = 0.0
	_current_trajectory.clear()
	_slingshot.set_pouch(Vector2.ZERO, false)
	_capture_flight_point(true)
	set_physics_process(_tracking_flight)
	queue_redraw()


func finish_flight(flying_egg: RollBody = null) -> void:
	if flying_egg != null and flying_egg != egg:
		return
	if not _tracking_flight:
		return
	_capture_flight_point(true)
	_tracking_flight = false
	set_physics_process(false)
	if not _current_trajectory.is_empty():
		_previous_trajectory = _current_trajectory.duplicate()
	_current_trajectory.clear()
	egg = null
	queue_redraw()


func handle_input(event: InputEvent, world_pointer: Vector2) -> bool:
	if not _aiming or not is_instance_valid(egg):
		return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if world_pointer.distance_to(egg.global_position) > GRAB_RADIUS:
				return false
			_dragging = true
			_update_aim(world_pointer)
			return true
		if _dragging:
			_dragging = false
			_update_aim(world_pointer)
			if _pull_distance < MINIMUM_RELEASE_DRAG:
				_cancel_pull()
				return true
			launch_requested.emit(launch_impulse())
			return true
	if event is InputEventMouseMotion and _dragging:
		_update_aim(world_pointer)
		return true
	return false


func launch_impulse() -> Vector2:
	if balance == null:
		return Vector2.ZERO
	return _direction() * balance.base_release_impulse * power_ratio


func previous_trajectory_points() -> PackedVector2Array:
	return _previous_trajectory.duplicate()


func current_trajectory_points() -> PackedVector2Array:
	return _current_trajectory.duplicate()


func capture_flight_point() -> void:
	_capture_flight_point(true)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(egg):
		finish_flight()
		return
	_capture_flight_point(false)


func _update_aim(world_pointer: Vector2) -> void:
	if balance == null or not is_instance_valid(egg):
		return
	var raw_pull := world_pointer - _rest_position
	if raw_pull.length_squared() < 1.0:
		_pull_distance = 0.0
		egg.global_position = _rest_position
		_slingshot.set_pouch(Vector2.ZERO, true)
		queue_redraw()
		return
	var desired_direction := -raw_pull.normalized()
	var next_angle := -rad_to_deg(desired_direction.angle())
	var clamped_angle := clampf(
		next_angle,
		balance.minimum_launch_angle_degrees,
		balance.maximum_launch_angle_degrees
	)
	_pull_distance = minf(raw_pull.length(), balance.full_power_drag_distance)
	var clamped_power := clampf(
		_pull_distance / balance.full_power_drag_distance,
		balance.minimum_launch_power_ratio,
		balance.maximum_launch_power_ratio
	)
	set_aim(clamped_angle, clamped_power)
	var clamped_pull := -_direction() * _pull_distance
	egg.global_position = _rest_position + clamped_pull
	_slingshot.set_pouch(clamped_pull, true)
	queue_redraw()


func _cancel_pull() -> void:
	_pull_distance = 0.0
	if is_instance_valid(egg):
		egg.global_position = _rest_position
	_slingshot.set_pouch(Vector2.ZERO, true)
	queue_redraw()


func _capture_flight_point(force: bool) -> void:
	if not _tracking_flight or not is_instance_valid(egg):
		return
	var point := to_local(egg.global_position)
	if _current_trajectory.is_empty():
		_current_trajectory.push_back(point)
	else:
		var sample_distance := _current_trajectory[-1].distance_to(point)
		if sample_distance < TRAIL_SAMPLE_DISTANCE and (not force or sample_distance < 0.5):
			return
		if _current_trajectory.size() < MAX_TRAIL_POINTS:
			_current_trajectory.push_back(point)
		else:
			_current_trajectory[-1] = point
	queue_redraw()


func _direction() -> Vector2:
	return Vector2(cos(deg_to_rad(angle_degrees)), -sin(deg_to_rad(angle_degrees)))


func _draw() -> void:
	if balance == null or not visible:
		return
	_draw_trajectory(_previous_trajectory, Color(1.0, 0.98, 0.88, 0.48), 3.2)
	_draw_trajectory(_current_trajectory, Color(1.0, 0.98, 0.82, 0.62), 3.5)
	if not _aiming or not is_instance_valid(egg):
		return
	var start := to_local(egg.global_position)
	var velocity := launch_impulse() / maxf(0.001, egg.mass)
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity")) * egg.gravity_scale
	var steps := 18
	for index in range(1, steps + 1):
		var time := balance.trajectory_preview_seconds * float(index) / float(steps)
		var point := start + velocity * time + Vector2.DOWN * 0.5 * gravity * time * time
		var fade := lerpf(0.92, 0.42, float(index - 1) / float(steps - 1))
		draw_circle(point, 4.0, Color(1.0, 0.86, 0.38, fade))


func _draw_trajectory(points: PackedVector2Array, color: Color, radius: float) -> void:
	for point in points:
		draw_circle(point, radius, color)
