class_name ActionBoardView
extends Control

signal action_move_requested(instance_id: String, lane: int, start_slot: int)

const LANE_COUNT := 2
const SLOT_COUNT := 6
const BACKPACK_LANE := -1
const LEFT_MARGIN := 42.0
const RIGHT_MARGIN := 14.0
const AXIS_Y := 19.0
const LANE_TOP := 31.0
const LANE_HEIGHT := 44.0
const LANE_GAP := 7.0
const BACKPACK_TOP := 145.0
const BACKPACK_HEIGHT := 48.0
const BACKPACK_CARD_WIDTH := 168.0
const BACKPACK_GAP := 7.0

var _loadout := {"slot_count": SLOT_COUNT, "lanes": [[], []], "backpack": []}
var _actions: Array[Dictionary] = []
var _runtime_by_instance: Dictionary = {}
var _triggered: Dictionary = {}
var _editable := true
var _playback_time := 0.0
var _playback_running := false

var _dragging_id := ""
var _drag_entry: Dictionary = {}
var _drag_offset := Vector2.ZERO
var _drag_position := Vector2.ZERO
var _backpack_scroll := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(queue_redraw)
	queue_redraw()


func set_loadout(loadout: Dictionary) -> void:
	_loadout = loadout.duplicate(true)
	_backpack_scroll = clampf(_backpack_scroll, 0.0, _backpack_scroll_max())
	queue_redraw()


func set_actions(actions: Array[Dictionary]) -> void:
	_actions.clear()
	_runtime_by_instance.clear()
	var reset_triggered := not actions.is_empty()
	for action in actions:
		var snapshot := action.duplicate(true)
		_actions.push_back(snapshot)
		_runtime_by_instance[String(snapshot.get("instance_id", ""))] = snapshot
		reset_triggered = reset_triggered and is_zero_approx(float(snapshot.get("cooldown_elapsed", 0.0)))
	if reset_triggered:
		_triggered.clear()
	queue_redraw()


func set_playback(time_s: float, running: bool) -> void:
	_playback_time = clampf(time_s, 0.0, float(SLOT_COUNT))
	_playback_running = running
	queue_redraw()


func mark_triggered(action: Dictionary) -> void:
	_triggered[String(action.get("instance_id", ""))] = true
	queue_redraw()


func set_editable(editable: bool) -> void:
	_editable = editable
	if not _editable:
		_cancel_drag()
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var track := _track_rect()
	draw_line(Vector2(track.position.x, AXIS_Y), Vector2(track.end.x, AXIS_Y), Color("8d9098"), 2.0, true)
	for second in SLOT_COUNT + 1:
		var tick_x := _x_for_time(float(second))
		draw_line(Vector2(tick_x, AXIS_Y - 4.0), Vector2(tick_x, _lane_rect(1).end.y), Color("c7c9c8"), 1.0, true)
		draw_string(font, Vector2(tick_x - 18.0, 13.0), "%ds" % second, HORIZONTAL_ALIGNMENT_CENTER, 36.0, font_size - 2, Color("5d6068"))

	for lane in LANE_COUNT:
		var lane_rect := _lane_rect(lane)
		draw_string(font, Vector2(7.0, lane_rect.position.y + 28.0), str(lane + 1), HORIZONTAL_ALIGNMENT_CENTER, 26.0, font_size, Color("74767d"))
		for slot in SLOT_COUNT:
			var cell := _slot_rect(lane, slot).grow(-2.0)
			draw_rect(cell, Color("f2f2ef"), true)
			draw_rect(cell, Color("c9c9c4"), false, 1.0, true)
		for entry in _lane_entries(lane):
			if String(entry.instance_id) == _dragging_id:
				continue
			_draw_action(entry, _scheduled_action_rect(entry), false)

	var backpack_rect := _backpack_rect()
	draw_string(font, Vector2(7.0, backpack_rect.position.y + 29.0), "包", HORIZONTAL_ALIGNMENT_CENTER, 26.0, font_size - 1, Color("74767d"))
	draw_rect(backpack_rect, Color("f7f4ea"), true)
	draw_rect(backpack_rect, Color("d5cfbd"), false, 1.0, true)
	for index in _backpack_entries().size():
		var entry: Dictionary = _backpack_entries()[index]
		if String(entry.instance_id) == _dragging_id:
			continue
		var rect := _backpack_action_rect(index)
		if rect.end.x <= backpack_rect.position.x or rect.position.x >= backpack_rect.end.x:
			continue
		_draw_action(entry, rect, false)
	if _backpack_scroll > 0.0:
		draw_string(font, Vector2(backpack_rect.position.x + 4.0, backpack_rect.position.y + 29.0), "‹", HORIZONTAL_ALIGNMENT_LEFT, 18.0, font_size + 3, Color("5d6068"))
	if _backpack_scroll < _backpack_scroll_max() - 0.5:
		draw_string(font, Vector2(backpack_rect.end.x - 22.0, backpack_rect.position.y + 29.0), "›", HORIZONTAL_ALIGNMENT_RIGHT, 18.0, font_size + 3, Color("5d6068"))

	if _playback_running or _playback_time > 0.0:
		var playhead_x := _x_for_time(_playback_time)
		draw_line(Vector2(playhead_x, AXIS_Y - 6.0), Vector2(playhead_x, _lane_rect(1).end.y + 3.0), Color("ed6a4b"), 3.0, true)
		draw_circle(Vector2(playhead_x, AXIS_Y - 6.0), 4.5, Color("ed6a4b"))

	if not _dragging_id.is_empty():
		var floating_rect := Rect2(_drag_position - _drag_offset, _drag_size(_drag_entry))
		_draw_action(_drag_entry, floating_rect, true)


func _draw_action(entry: Dictionary, rect: Rect2, dragging: bool) -> void:
	var instance_id := String(entry.get("instance_id", ""))
	var runtime: Dictionary = _runtime_by_instance.get(instance_id, {})
	var state := StringName(runtime.get("state", &"pending"))
	var base_color := Color("dce9e7")
	var text_color := Color("30363a")
	if state == &"complete":
		base_color = Color("70797d")
		text_color = Color.WHITE
	if dragging:
		base_color = Color(0.3, 0.61, 0.4, 0.9)
		text_color = Color.WHITE

	var inner := rect.grow(-2.0)
	draw_rect(inner, base_color, true)
	if state == &"active" and not dragging:
		var ratio := clampf(float(runtime.get("cooldown_ratio", 0.0)), 0.0, 1.0)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * ratio, inner.size.y)), Color("2f8f9d"), true)
		if ratio > 0.42:
			text_color = Color.WHITE
	var border := Color("2d6f78")
	if dragging:
		border = Color("367c4d")
	elif _triggered.has(instance_id):
		border = Color("ed6a4b")
	draw_rect(inner, border, false, 2.0, true)
	draw_line(inner.position + Vector2(5.0, 7.0), inner.position + Vector2(5.0, inner.size.y - 7.0), Color(1.0, 1.0, 1.0, 0.72), 3.0, true)

	var font := get_theme_default_font()
	var font_size := maxi(11, get_theme_default_font_size() - 2)
	var label := "%s  %d格" % [String(entry.get("title", "动作")), int(entry.get("slot_count", 1))]
	draw_string(font, inner.position + Vector2(10.0, inner.size.y * 0.5 + 5.0), label, HORIZONTAL_ALIGNMENT_CENTER, maxf(1.0, inner.size.x - 20.0), font_size, text_color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if _backpack_rect().has_point(event.position) and _dragging_id.is_empty():
			var direction := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			_backpack_scroll = clampf(_backpack_scroll + direction * 96.0, 0.0, _backpack_scroll_max())
			queue_redraw()
			accept_event()
		return
	if not _editable:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var hit := _entry_and_rect_at(event.position)
			if hit.is_empty():
				return
			_drag_entry = (hit.entry as Dictionary).duplicate(true)
			_dragging_id = String(_drag_entry.instance_id)
			_drag_position = event.position
			var source_rect: Rect2 = hit.rect
			var target_size := _drag_size(_drag_entry)
			var normalized_offset := Vector2(
				clampf((event.position.x - source_rect.position.x) / maxf(1.0, source_rect.size.x), 0.0, 1.0),
				clampf((event.position.y - source_rect.position.y) / maxf(1.0, source_rect.size.y), 0.0, 1.0)
			)
			_drag_offset = normalized_offset * target_size
			queue_redraw()
			accept_event()
		else:
			if _dragging_id.is_empty():
				return
			_drag_position = event.position
			_drop_dragged_action(event.position)
			_cancel_drag()
			accept_event()
	elif event is InputEventMouseMotion:
		if _dragging_id.is_empty():
			var hovered := _entry_and_rect_at(event.position)
			mouse_default_cursor_shape = Control.CURSOR_MOVE if not hovered.is_empty() else Control.CURSOR_ARROW
			tooltip_text = String(hovered.entry.get("description", "")) if not hovered.is_empty() else ""
			return
		_drag_position = event.position
		queue_redraw()
		accept_event()


func _drop_dragged_action(position: Vector2) -> void:
	if _backpack_rect().grow(4.0).has_point(position):
		action_move_requested.emit(_dragging_id, BACKPACK_LANE, 0)
		return
	if not _grid_drop_area().grow(8.0).has_point(position):
		return
	var floating_rect := Rect2(_drag_position - _drag_offset, _drag_size(_drag_entry))
	var target := _nearest_legal_placement(floating_rect.get_center())
	if not target.is_empty():
		action_move_requested.emit(_dragging_id, int(target.lane), int(target.start_slot))


func _nearest_legal_placement(drop_center: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := INF
	var slots := int(_drag_entry.get("slot_count", 1))
	for lane in LANE_COUNT:
		for start_slot in SLOT_COUNT - slots + 1:
			if not _placement_is_legal(lane, start_slot, slots):
				continue
			var candidate := _action_rect(lane, start_slot, slots)
			var distance := drop_center.distance_squared_to(candidate.get_center())
			if distance < best_distance:
				best_distance = distance
				best = {"lane": lane, "start_slot": start_slot}
	return best


func _placement_is_legal(lane: int, start_slot: int, slots: int) -> bool:
	var end_slot := start_slot + slots
	if start_slot < 0 or end_slot > SLOT_COUNT:
		return false
	for entry in _lane_entries(lane):
		if String(entry.instance_id) == _dragging_id:
			continue
		var other_start := int(entry.start_slot)
		var other_end := other_start + int(entry.slot_count)
		if start_slot < other_end and end_slot > other_start:
			return false
	return true


func _entry_and_rect_at(position: Vector2) -> Dictionary:
	for lane in LANE_COUNT:
		for entry in _lane_entries(lane):
			var rect := _scheduled_action_rect(entry)
			if rect.has_point(position):
				return {"entry": entry, "rect": rect}
	for index in _backpack_entries().size():
		var rect := _backpack_action_rect(index)
		if rect.has_point(position):
			return {"entry": _backpack_entries()[index], "rect": rect}
	return {}


func _lane_entries(lane: int) -> Array:
	var lanes: Array = _loadout.get("lanes", [[], []])
	return lanes[lane] if lane >= 0 and lane < lanes.size() else []


func _backpack_entries() -> Array:
	return _loadout.get("backpack", [])


func _cancel_drag() -> void:
	_dragging_id = ""
	_drag_entry.clear()
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


func _track_rect() -> Rect2:
	return Rect2(LEFT_MARGIN, LANE_TOP, maxf(1.0, size.x - LEFT_MARGIN - RIGHT_MARGIN), LANE_HEIGHT * LANE_COUNT + LANE_GAP)


func _grid_drop_area() -> Rect2:
	return Rect2(_lane_rect(0).position, Vector2(_lane_rect(0).size.x, _lane_rect(1).end.y - _lane_rect(0).position.y))


func _lane_rect(lane: int) -> Rect2:
	var track := _track_rect()
	return Rect2(track.position + Vector2(0.0, lane * (LANE_HEIGHT + LANE_GAP)), Vector2(track.size.x, LANE_HEIGHT))


func _slot_rect(lane: int, slot: int) -> Rect2:
	return _action_rect(lane, slot, 1)


func _scheduled_action_rect(entry: Dictionary) -> Rect2:
	return _action_rect(int(entry.lane), int(entry.start_slot), int(entry.slot_count))


func _action_rect(lane: int, start_slot: int, slots: int) -> Rect2:
	var lane_rect := _lane_rect(lane)
	var cell_width := lane_rect.size.x / float(SLOT_COUNT)
	return Rect2(
		lane_rect.position + Vector2(cell_width * start_slot, 0.0),
		Vector2(cell_width * slots, lane_rect.size.y)
	)


func _drag_size(entry: Dictionary) -> Vector2:
	return Vector2(_track_rect().size.x / float(SLOT_COUNT) * int(entry.get("slot_count", 1)), LANE_HEIGHT)


func _backpack_rect() -> Rect2:
	return Rect2(LEFT_MARGIN, BACKPACK_TOP, maxf(1.0, size.x - LEFT_MARGIN - RIGHT_MARGIN), BACKPACK_HEIGHT)


func _backpack_action_rect(index: int) -> Rect2:
	return Rect2(
		Vector2(LEFT_MARGIN + index * (BACKPACK_CARD_WIDTH + BACKPACK_GAP) - _backpack_scroll, BACKPACK_TOP),
		Vector2(BACKPACK_CARD_WIDTH, BACKPACK_HEIGHT)
	)


func _backpack_scroll_max() -> float:
	var content_width := _backpack_entries().size() * (BACKPACK_CARD_WIDTH + BACKPACK_GAP) - BACKPACK_GAP
	return maxf(0.0, content_width - _backpack_rect().size.x)


func _x_for_time(time_s: float) -> float:
	return _track_rect().position.x + clampf(time_s, 0.0, float(SLOT_COUNT)) / float(SLOT_COUNT) * _track_rect().size.x
