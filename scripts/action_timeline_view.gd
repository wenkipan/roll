class_name ActionTimelineView
extends Control

signal action_move_requested(action_id: String, lane: int, start_s: float)

const LENGTH_SECONDS := 6.0
const ACTION_SECONDS := 1.0
const LANE_COUNT := 2
const LEFT_MARGIN := 48.0
const RIGHT_MARGIN := 18.0
const AXIS_Y := 25.0
const LANE_TOP := 38.0
const LANE_HEIGHT := 46.0
const LANE_GAP := 10.0

var _actions: Array[Dictionary] = []
var _triggered: Dictionary = {}
var _playback_time := 0.0
var _running := false
var _editable := true
var _dragging_id := ""
var _drag_offset_s := 0.0
var _candidate_lane := 0
var _candidate_start_s := 0.0
var _candidate_valid := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)
	queue_redraw()


func set_schedule(actions: Array[Dictionary]) -> void:
	_actions.clear()
	for action in actions:
		_actions.push_back(action.duplicate(true))
	queue_redraw()


func set_playback(time_s: float, running: bool) -> void:
	if time_s <= 0.0 and not running:
		_triggered.clear()
	_playback_time = clampf(time_s, 0.0, LENGTH_SECONDS)
	_running = running
	queue_redraw()


func mark_triggered(action: Dictionary) -> void:
	_triggered[String(action.get("id", ""))] = true
	queue_redraw()


func set_editable(editable: bool) -> void:
	_editable = editable
	if not _editable:
		_cancel_drag()


func _draw() -> void:
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var track := _track_rect()

	draw_line(Vector2(track.position.x, AXIS_Y), Vector2(track.end.x, AXIS_Y), Color("8d9098"), 2.0, true)
	for second in int(LENGTH_SECONDS) + 1:
		var tick_x := _x_for_time(float(second))
		draw_line(Vector2(tick_x, AXIS_Y - 4.0), Vector2(tick_x, _lane_rect(1).end.y), Color("d6d7d9"), 1.0, true)
		draw_string(
			font,
			Vector2(tick_x - 24.0, 15.0),
			"%ds" % second,
			HORIZONTAL_ALIGNMENT_CENTER,
			48.0,
			font_size - 1,
			Color("5d6068")
		)

	for lane in LANE_COUNT:
		var lane_rect := _lane_rect(lane)
		draw_rect(lane_rect, Color("f2f2ef"), true)
		draw_rect(lane_rect, Color("c9c9c4"), false, 1.0, true)
		draw_string(
			font,
			Vector2(6.0, lane_rect.position.y + 29.0),
			String.chr(65 + lane),
			HORIZONTAL_ALIGNMENT_CENTER,
			28.0,
			font_size,
			Color("74767d")
		)

	for action in _actions:
		if String(action.id) == _dragging_id:
			continue
		_draw_action(action, _action_rect(action), false, true)

	if not _dragging_id.is_empty():
		var dragged := _action_by_id(_dragging_id)
		if not dragged.is_empty():
			var preview := dragged.duplicate(true)
			preview.lane = _candidate_lane
			preview.start_s = _candidate_start_s
			_draw_action(preview, _action_rect(preview), true, _candidate_valid)

	if _running or _playback_time > 0.0:
		var playhead_x := _x_for_time(_playback_time)
		draw_line(
			Vector2(playhead_x, AXIS_Y - 7.0),
			Vector2(playhead_x, _lane_rect(1).end.y + 3.0),
			Color("ed6a4b"),
			3.0,
			true
		)
		draw_circle(Vector2(playhead_x, AXIS_Y - 7.0), 4.5, Color("ed6a4b"))


func _draw_action(action: Dictionary, rect: Rect2, dragging: bool, valid: bool) -> void:
	var action_id := String(action.id)
	var color := Color("2f8f9d")
	if _triggered.has(action_id):
		color = Color("6c7478")
	if dragging:
		color = Color("4d9c67") if valid else Color("d95858")
	draw_rect(rect, color, true)
	draw_rect(rect, color.darkened(0.18), false, 2.0, true)
	draw_line(rect.position + Vector2(5.0, 7.0), rect.position + Vector2(5.0, rect.size.y - 7.0), Color(1.0, 1.0, 1.0, 0.75), 3.0, true)
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	draw_string(
		font,
		Vector2(rect.position.x, rect.position.y + 29.0),
		"%s  1s" % String(action.get("title", "加速")),
		HORIZONTAL_ALIGNMENT_CENTER,
		rect.size.x,
		font_size,
		Color.WHITE
	)


func _gui_input(event: InputEvent) -> void:
	if not _editable:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var action := _action_at(event.position)
			if action.is_empty():
				return
			_dragging_id = String(action.id)
			_drag_offset_s = clampf(
				(event.position.x - _x_for_time(float(action.start_s))) / _pixels_per_second(),
				0.0,
				ACTION_SECONDS
			)
			_update_candidate(event.position)
			accept_event()
		else:
			if _dragging_id.is_empty():
				return
			if _candidate_valid:
				action_move_requested.emit(_dragging_id, _candidate_lane, _candidate_start_s)
			_cancel_drag()
			accept_event()
	elif event is InputEventMouseMotion:
		if _dragging_id.is_empty():
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			if not _action_at(event.position).is_empty():
				mouse_default_cursor_shape = Control.CURSOR_MOVE
			return
		_update_candidate(event.position)
		accept_event()


func _update_candidate(position: Vector2) -> void:
	var lane_step := LANE_HEIGHT + LANE_GAP
	_candidate_lane = clampi(int(round((position.y - LANE_TOP - LANE_HEIGHT * 0.5) / lane_step)), 0, LANE_COUNT - 1)
	var raw_start := (position.x - _track_rect().position.x) / _pixels_per_second() - _drag_offset_s
	_candidate_start_s = clampf(roundf(raw_start), 0.0, LENGTH_SECONDS - ACTION_SECONDS)
	_candidate_valid = _can_place(_dragging_id, _candidate_lane, _candidate_start_s)
	queue_redraw()


func _can_place(action_id: String, lane: int, start_s: float) -> bool:
	for action in _actions:
		if String(action.id) == action_id or int(action.lane) != lane:
			continue
		if is_equal_approx(float(action.start_s), start_s):
			return false
	return true


func _cancel_drag() -> void:
	_dragging_id = ""
	_candidate_valid = false
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


func _action_at(position: Vector2) -> Dictionary:
	for index in range(_actions.size() - 1, -1, -1):
		var action: Dictionary = _actions[index]
		if _action_rect(action).has_point(position):
			return action
	return {}


func _action_by_id(action_id: String) -> Dictionary:
	for action in _actions:
		if String(action.id) == action_id:
			return action
	return {}


func _track_rect() -> Rect2:
	return Rect2(LEFT_MARGIN, LANE_TOP, maxf(1.0, size.x - LEFT_MARGIN - RIGHT_MARGIN), LANE_HEIGHT * LANE_COUNT + LANE_GAP)


func _lane_rect(lane: int) -> Rect2:
	var track := _track_rect()
	return Rect2(track.position + Vector2(0.0, lane * (LANE_HEIGHT + LANE_GAP)), Vector2(track.size.x, LANE_HEIGHT))


func _action_rect(action: Dictionary) -> Rect2:
	var lane_rect := _lane_rect(int(action.lane))
	var left := _x_for_time(float(action.start_s))
	return Rect2(
		Vector2(left + 3.0, lane_rect.position.y + 3.0),
		Vector2(_pixels_per_second() * ACTION_SECONDS - 6.0, lane_rect.size.y - 6.0)
	)


func _x_for_time(time_s: float) -> float:
	return _track_rect().position.x + clampf(time_s, 0.0, LENGTH_SECONDS) * _pixels_per_second()


func _pixels_per_second() -> float:
	return _track_rect().size.x / LENGTH_SECONDS
