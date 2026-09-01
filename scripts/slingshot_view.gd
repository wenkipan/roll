class_name SlingshotView
extends Node2D

const LEFT_FORK_TIP := Vector2(-28.0, 4.0)
const RIGHT_FORK_TIP := Vector2(28.0, 4.0)
const RELAXED_POUCH := Vector2(0.0, 16.0)

var _surface_offset := 162.0
var _pouch_position := Vector2.ZERO
var _occupied := false

var _back_band: Line2D
var _front_band: Line2D
var _pouch: Polygon2D


func _ready() -> void:
	z_as_relative = false
	z_index = -1
	_back_band = _make_band(-2)
	_front_band = _make_band(4)
	_pouch = Polygon2D.new()
	_pouch.name = "Pouch"
	_pouch.z_as_relative = false
	_pouch.z_index = 3
	_pouch.color = Color("5b2d29")
	_pouch.polygon = PackedVector2Array([
		Vector2(-13.0, -5.0),
		Vector2(13.0, -5.0),
		Vector2(10.0, 6.0),
		Vector2(-10.0, 6.0),
	])
	add_child(_pouch)
	_update_bands()


func configure(surface_offset: float) -> void:
	_surface_offset = maxf(96.0, surface_offset)
	queue_redraw()


func set_pouch(local_position: Vector2, occupied: bool) -> void:
	_pouch_position = local_position if occupied else RELAXED_POUCH
	_occupied = occupied
	_update_bands()


func _make_band(draw_order: int) -> Line2D:
	var band := Line2D.new()
	band.width = 7.0
	band.default_color = Color("6c3030")
	band.begin_cap_mode = Line2D.LINE_CAP_ROUND
	band.end_cap_mode = Line2D.LINE_CAP_ROUND
	band.joint_mode = Line2D.LINE_JOINT_ROUND
	band.z_as_relative = false
	band.z_index = draw_order
	add_child(band)
	return band


func _update_bands() -> void:
	if _back_band == null or _front_band == null or _pouch == null:
		return
	_back_band.points = PackedVector2Array([LEFT_FORK_TIP, _pouch_position])
	_front_band.points = PackedVector2Array([_pouch_position, RIGHT_FORK_TIP])
	_pouch.position = _pouch_position
	_pouch.rotation = 0.0 if not _occupied or _pouch_position.is_zero_approx() \
		else _pouch_position.angle() + PI * 0.5


func _draw() -> void:
	var fork_joint := Vector2(0.0, 58.0)
	var trunk_bottom := Vector2(0.0, _surface_offset - 5.0)
	var outline := Color("4a2925")
	var wood := Color("a85f3f")
	var highlight := Color("d89558")
	var ground_shadow := Color(0.15, 0.11, 0.10, 0.28)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2(0.0, _surface_offset * 2.36), 34.0, ground_shadow)
	draw_set_transform(Vector2.ZERO)

	draw_line(trunk_bottom, fork_joint, outline, 25.0, true)
	draw_line(fork_joint, LEFT_FORK_TIP, outline, 23.0, true)
	draw_line(fork_joint, RIGHT_FORK_TIP, outline, 23.0, true)
	draw_line(trunk_bottom, fork_joint, wood, 17.0, true)
	draw_line(fork_joint, LEFT_FORK_TIP, wood, 15.0, true)
	draw_line(fork_joint, RIGHT_FORK_TIP, wood, 15.0, true)
	draw_line(Vector2(-3.5, _surface_offset - 10.0), Vector2(-3.5, 64.0), highlight, 3.0, true)
	draw_line(Vector2(-2.0, 53.0), LEFT_FORK_TIP + Vector2(4.0, 5.0), highlight, 2.5, true)
	draw_circle(LEFT_FORK_TIP, 9.5, outline)
	draw_circle(RIGHT_FORK_TIP, 9.5, outline)
	draw_circle(LEFT_FORK_TIP, 6.5, wood)
	draw_circle(RIGHT_FORK_TIP, 6.5, wood)
