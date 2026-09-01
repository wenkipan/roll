class_name ActionBoardView
extends Control

signal action_move_requested(instance_id: String, target_slot: int)

const SLOT_COUNT := 5
const BACKPACK_SLOT := -1
const LEFT_MARGIN := 14.0
const RIGHT_MARGIN := 14.0
const SLOT_TOP := 8.0
const SLOT_HEIGHT := 86.0
const SLOT_GAP := 8.0
const BACKPACK_TOP := 112.0
const BACKPACK_HEIGHT := 64.0
const BACKPACK_CARD_WIDTH := 168.0
const BACKPACK_GAP := 7.0
const TRIGGER_FLASH_MS := 220

var _loadout := {"slot_count": SLOT_COUNT, "slots": [{}, {}, {}, {}, {}], "backpack": []}
var _actions: Array[Dictionary] = []
var _runtime_by_instance: Dictionary = {}
var _triggered_until: Dictionary = {}
var _editable := true

var _dragging_id := ""
var _drag_entry: Dictionary = {}
var _drag_offset := Vector2.ZERO
var _drag_position := Vector2.ZERO
var _backpack_scroll := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	set_process(false)
	resized.connect(queue_redraw)
	queue_redraw()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for instance_id in _triggered_until.keys():
		if now >= int(_triggered_until[instance_id]):
			_triggered_until.erase(instance_id)
	queue_redraw()
	if _triggered_until.is_empty():
		set_process(false)


func set_loadout(loadout: Dictionary) -> void:
	_loadout = loadout.duplicate(true)
	_backpack_scroll = clampf(_backpack_scroll, 0.0, _backpack_scroll_max())
	queue_redraw()


func set_actions(actions: Array[Dictionary]) -> void:
	_actions.clear()
	_runtime_by_instance.clear()
	for action in actions:
		var snapshot := action.duplicate(true)
		_actions.push_back(snapshot)
		_runtime_by_instance[String(snapshot.get("instance_id", ""))] = snapshot
	queue_redraw()


func mark_triggered(action: Dictionary) -> void:
	var instance_id := String(action.get("instance_id", ""))
	if instance_id.is_empty():
		return
	_triggered_until[instance_id] = Time.get_ticks_msec() + TRIGGER_FLASH_MS
	set_process(true)
	queue_redraw()


func set_editable(editable: bool) -> void:
	_editable = editable
	if not _editable:
		_cancel_drag()
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	for slot in SLOT_COUNT:
		var rect := _slot_rect(slot)
		draw_rect(rect, Color("f2f2ef"), true)
		draw_rect(rect, Color("c9c9c4"), false, 1.0, true)
		draw_string(font, rect.position + Vector2(6.0, 16.0), str(slot + 1), HORIZONTAL_ALIGNMENT_LEFT, 20.0, font_size - 3, Color("85878c"))
		var entry := _slot_entry(slot)
		if not entry.is_empty() and String(entry.instance_id) != _dragging_id:
			_draw_action(entry, rect, false)

	var backpack_rect := _backpack_rect()
	draw_string(font, Vector2(LEFT_MARGIN, BACKPACK_TOP - 7.0), "背包", HORIZONTAL_ALIGNMENT_LEFT, 48.0, font_size - 2, Color("74767d"))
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
		draw_string(font, backpack_rect.position + Vector2(4.0, 38.0), "‹", HORIZONTAL_ALIGNMENT_LEFT, 18.0, font_size + 3, Color("5d6068"))
	if _backpack_scroll < _backpack_scroll_max() - 0.5:
		draw_string(font, Vector2(backpack_rect.end.x - 22.0, backpack_rect.position.y + 38.0), "›", HORIZONTAL_ALIGNMENT_RIGHT, 18.0, font_size + 3, Color("5d6068"))

	if not _dragging_id.is_empty():
		var floating_rect := Rect2(_drag_position - _drag_offset, _drag_size(_drag_entry))
		_draw_action(_drag_entry, floating_rect, true)


func _draw_action(entry: Dictionary, rect: Rect2, dragging: bool) -> void:
	var instance_id := String(entry.get("instance_id", ""))
	var runtime: Dictionary = _runtime_by_instance.get(instance_id, {})
	var active := StringName(runtime.get("state", &"pending")) == &"active"
	var inner := rect.grow(-3.0)
	var base_color := Color("dce9e7")
	var text_color := Color("30363a")
	if dragging:
		base_color = Color(0.3, 0.61, 0.4, 0.92)
		text_color = Color.WHITE
	draw_rect(inner, base_color, true)
	if active and not dragging:
		var ratio := clampf(float(runtime.get("cooldown_ratio", 0.0)), 0.0, 1.0)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * ratio, inner.size.y)), Color("2f8f9d"), true)
		if ratio > 0.45:
			text_color = Color.WHITE
	var border := Color("2d6f78")
	if dragging:
		border = Color("367c4d")
	elif _triggered_until.has(instance_id):
		border = Color("ed6a4b")
	draw_rect(inner, border, false, 2.0, true)

	var font := get_theme_default_font()
	var font_size := maxi(11, get_theme_default_font_size() - 2)
	var title := String(entry.get("title", "动作"))
	var label_width := maxf(1.0, inner.size.x - 16.0)
	var fitted := _fit_label(font, title, label_width, font_size)
	draw_string(font, inner.position + Vector2(8.0, 35.0), String(fitted.text), HORIZONTAL_ALIGNMENT_CENTER, label_width, int(fitted.font_size), text_color)
	var cooldown := float(runtime.get("cd", entry.get("cd", 0.0)))
	var cooldown_text := "%ss" % _compact_seconds(cooldown)
	draw_string(font, inner.position + Vector2(8.0, inner.size.y - 12.0), cooldown_text, HORIZONTAL_ALIGNMENT_CENTER, maxf(1.0, inner.size.x - 16.0), font_size - 1, text_color)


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
		action_move_requested.emit(_dragging_id, BACKPACK_SLOT)
		return
	if not _slots_rect().grow(8.0).has_point(position):
		return
	action_move_requested.emit(_dragging_id, _nearest_slot(position))


func _entry_and_rect_at(position: Vector2) -> Dictionary:
	for slot in SLOT_COUNT:
		var entry := _slot_entry(slot)
		var rect := _slot_rect(slot)
		if not entry.is_empty() and rect.has_point(position):
			return {"entry": entry, "rect": rect}
	for index in _backpack_entries().size():
		var rect := _backpack_action_rect(index)
		if rect.has_point(position):
			return {"entry": _backpack_entries()[index], "rect": rect}
	return {}


func _slot_entry(slot: int) -> Dictionary:
	var slots: Array = _loadout.get("slots", [])
	if slot < 0 or slot >= slots.size() or not slots[slot] is Dictionary:
		return {}
	return slots[slot]


func _backpack_entries() -> Array:
	return _loadout.get("backpack", [])


func _cancel_drag() -> void:
	_dragging_id = ""
	_drag_entry.clear()
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


func _slots_rect() -> Rect2:
	return Rect2(LEFT_MARGIN, SLOT_TOP, maxf(1.0, size.x - LEFT_MARGIN - RIGHT_MARGIN), SLOT_HEIGHT)


func _slot_rect(slot: int) -> Rect2:
	var track := _slots_rect()
	var cell_width := (track.size.x - SLOT_GAP * (SLOT_COUNT - 1)) / float(SLOT_COUNT)
	return Rect2(track.position + Vector2(slot * (cell_width + SLOT_GAP), 0.0), Vector2(cell_width, SLOT_HEIGHT))


func _nearest_slot(position: Vector2) -> int:
	var best_slot := 0
	var best_distance := INF
	for slot in SLOT_COUNT:
		var distance := position.distance_squared_to(_slot_rect(slot).get_center())
		if distance < best_distance:
			best_distance = distance
			best_slot = slot
	return best_slot


func _drag_size(_entry: Dictionary) -> Vector2:
	return _slot_rect(0).size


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


func _compact_seconds(seconds: float) -> String:
	return "%d" % int(seconds) if is_equal_approx(seconds, round(seconds)) else "%.1f" % seconds


func _fit_label(font: Font, text: String, width: float, preferred_size: int) -> Dictionary:
	var result := text
	var font_size := preferred_size
	while font_size > 10 and font.get_string_size(result, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > width:
		font_size -= 1
	if font.get_string_size(result, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= width:
		return {"text": result, "font_size": font_size}
	while result.length() > 1:
		result = result.left(result.length() - 1)
		var shortened := result + "…"
		if font.get_string_size(shortened, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= width:
			return {"text": shortened, "font_size": font_size}
	return {"text": result, "font_size": font_size}
