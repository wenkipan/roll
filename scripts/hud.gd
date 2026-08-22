class_name GameHUD
extends CanvasLayer

signal reward_selected(definition: Dictionary)

const INK := Color("34313f")
const MUTED := Color("6f7180")
const PAPER := Color(0.98, 0.98, 0.96, 0.94)
const ACCENT := Color("ef6a4c")
const GOLD := Color("f1c84b")
const GREEN := Color("57a773")

var reward_open := false

var _round_label: Label
var _phase_label: Label
var _distance_label: Label
var _best_label: Label
var _speed_label: Label
var _angular_label: Label
var _volume_label: Label
var _friction_label: Label
var _elasticity_label: Label
var _mass_label: Label
var _settle_bar: ProgressBar
var _relic_list: VBoxContainer
var _empty_label: Label
var _reward_layer: Control
var _reward_choices: HBoxContainer
var _relic_cards: Dictionary = {}
var _relic_counts: Dictionary = {}
var _relic_text_nodes: Dictionary = {}


func _ready() -> void:
	layer = 10
	_build_sidebar()
	_build_top_bar()
	_build_reward_layer()


func set_round_state(round_number: int, phase: String) -> void:
	_round_label.text = "第 %d 轮" % round_number
	_phase_label.text = phase


func update_metrics(distance_m: float, best_m: float, speed_mps: float, angular_turns: float, stats: Dictionary, settle_ratio: float) -> void:
	_distance_label.text = "距离\n%s m" % _compact_number(distance_m)
	_best_label.text = "最远\n%s m" % _compact_number(best_m)
	_speed_label.text = "速度\n%s m/s" % _compact_number(speed_mps)
	_angular_label.text = "角速度\n%s 圈/s" % _compact_number(angular_turns)
	_volume_label.text = "体积\n%d" % int(round(stats.get("volume", 100.0)))
	_friction_label.text = "摩擦\n%d%%" % int(round(stats.get("friction", 34.0)))
	_elasticity_label.text = "弹性\n%d%%" % int(round(stats.get("elasticity", 24.0)))
	_mass_label.text = "质量\n%.2f" % float(stats.get("mass", 1.0))
	_settle_bar.value = clampf(settle_ratio, 0.0, 1.0) * 100.0
	_settle_bar.visible = settle_ratio > 0.0 and settle_ratio < 1.0


func add_relic(instance: Dictionary) -> void:
	_empty_label.visible = false
	var definition: Dictionary = instance.definition
	var relic_id: String = definition.id
	_relic_counts[relic_id] = int(_relic_counts.get(relic_id, 0)) + 1
	if _relic_cards.has(relic_id):
		_update_relic_card(relic_id, definition)
		flash_relic(relic_id)
		return

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0.0, 64.0)
	card.add_theme_stylebox_override("panel", _style(Color("f4f1e8"), Color("ddd7c7"), 1, 6))
	card.tooltip_text = String(definition.description)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	card.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)
	var icon := Label.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(36.0, 36.0)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 18)
	icon.add_theme_color_override("font_color", Color.WHITE)
	icon.add_theme_stylebox_override("normal", _style(_icon_color(String(definition.icon)), Color.TRANSPARENT, 0, 6))
	icon.text = String(definition.icon)
	row.add_child(icon)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 1)
	row.add_child(copy)
	var title := Label.new()
	title.name = "Title"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", INK)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(title)
	var description := Label.new()
	description.name = "Description"
	description.add_theme_font_size_override("font_size", 12)
	description.add_theme_color_override("font_color", MUTED)
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(description)
	_relic_list.add_child(card)
	_relic_cards[relic_id] = card
	_relic_text_nodes[relic_id] = {"title": title, "description": description}
	_update_relic_card(relic_id, definition)
	flash_relic(relic_id)


func flash_relic(relic_id: String) -> void:
	var card := _relic_cards.get(relic_id) as Control
	if card == null:
		return
	card.pivot_offset = card.size * 0.5
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "modulate", Color("ffd85e"), 0.08)
	tween.parallel().tween_property(card, "scale", Vector2(1.035, 1.035), 0.08)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(card, "modulate", Color.WHITE, 0.34)
	tween.parallel().tween_property(card, "scale", Vector2.ONE, 0.34)


func show_rewards(choices: Array[Dictionary]) -> void:
	reward_open = true
	_reward_layer.visible = true
	for child in _reward_choices.get_children():
		_reward_choices.remove_child(child)
		child.queue_free()
	for definition in choices:
		var button := Button.new()
		button.custom_minimum_size = Vector2(260.0, 176.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.text = "%s\n\n%s" % [definition.title, definition.description]
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 18)
		button.add_theme_color_override("font_color", INK)
		button.add_theme_color_override("font_hover_color", INK)
		button.add_theme_stylebox_override("normal", _style(Color("fffdf6"), Color("d9d3c2"), 2, 8))
		button.add_theme_stylebox_override("hover", _style(Color("fff3c4"), GOLD, 3, 8))
		button.add_theme_stylebox_override("pressed", _style(Color("ffe79a"), ACCENT, 3, 8))
		button.pressed.connect(_select_reward.bind(definition))
		_reward_choices.add_child(button)


func hide_rewards() -> void:
	reward_open = false
	_reward_layer.visible = false


func _select_reward(definition: Dictionary) -> void:
	reward_selected.emit(definition)


func _build_sidebar() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_right = 244.0
	panel.add_theme_stylebox_override("panel", _style(PAPER, Color("d9d7cf"), 1, 0))
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)
	var brand := Label.new()
	brand.text = "滚蛋"
	brand.add_theme_font_size_override("font_size", 32)
	brand.add_theme_color_override("font_color", INK)
	column.add_child(brand)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	_round_label = Label.new()
	_round_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_round_label.add_theme_font_size_override("font_size", 15)
	_round_label.add_theme_color_override("font_color", MUTED)
	row.add_child(_round_label)
	_phase_label = Label.new()
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_phase_label.add_theme_font_size_override("font_size", 15)
	_phase_label.add_theme_color_override("font_color", ACCENT)
	row.add_child(_phase_label)
	var separator := HSeparator.new()
	separator.add_theme_constant_override("separation", 10)
	column.add_child(separator)
	var heading := Label.new()
	heading.text = "遗物"
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", INK)
	column.add_child(heading)
	_empty_label = Label.new()
	_empty_label.text = "—"
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.add_theme_font_size_override("font_size", 24)
	_empty_label.add_theme_color_override("font_color", Color("bbb8ae"))
	column.add_child(_empty_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_relic_list = VBoxContainer.new()
	_relic_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_relic_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_relic_list)


func _build_top_bar() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(262.0, 18.0)
	panel.size = Vector2(996.0, 76.0)
	panel.add_theme_stylebox_override("panel", _style(Color(1.0, 1.0, 1.0, 0.9), Color("d8d8d2"), 1, 6))
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 15)
	margin.add_theme_constant_override("margin_right", 15)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 7)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	margin.add_child(row)
	_distance_label = _metric_label(INK)
	_best_label = _metric_label(ACCENT)
	_speed_label = _metric_label(Color("397a8f"))
	_angular_label = _metric_label(Color("d65d68"))
	_volume_label = _metric_label(Color("8a5cad"))
	_friction_label = _metric_label(Color("65715a"))
	_elasticity_label = _metric_label(Color("db7f34"))
	_mass_label = _metric_label(Color("4f5575"))
	for label in [_distance_label, _best_label, _speed_label, _angular_label, _volume_label, _friction_label, _elasticity_label, _mass_label]:
		row.add_child(label)
	_settle_bar = ProgressBar.new()
	_settle_bar.custom_minimum_size = Vector2(70.0, 8.0)
	_settle_bar.show_percentage = false
	_settle_bar.add_theme_stylebox_override("background", _style(Color("e4e4df"), Color.TRANSPARENT, 0, 4))
	_settle_bar.add_theme_stylebox_override("fill", _style(ACCENT, Color.TRANSPARENT, 0, 4))
	_settle_bar.visible = false
	row.add_child(_settle_bar)


func _build_reward_layer() -> void:
	_reward_layer = Control.new()
	_reward_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reward_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_reward_layer.visible = false
	add_child(_reward_layer)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.10, 0.12, 0.14, 0.66)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_reward_layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_left = 244.0
	_reward_layer.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(860.0, 0.0)
	column.add_theme_constant_override("separation", 24)
	center.add_child(column)
	var title := Label.new()
	title.text = "选择新遗物"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color.WHITE)
	column.add_child(title)
	_reward_choices = HBoxContainer.new()
	_reward_choices.add_theme_constant_override("separation", 18)
	column.add_child(_reward_choices)


func _metric_label(color: Color) -> Label:
	var label := Label.new()
	label.custom_minimum_size = Vector2(92.0, 0.0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", color)
	return label


func _update_relic_card(relic_id: String, definition: Dictionary) -> void:
	var text_nodes: Dictionary = _relic_text_nodes[relic_id]
	var title := text_nodes.title as Label
	var description := text_nodes.description as Label
	var count := int(_relic_counts[relic_id])
	title.text = "%s  ×%d" % [definition.title, count] if count > 1 else String(definition.title)
	description.text = String(definition.description)


func _icon_color(icon: String) -> Color:
	match icon:
		"体": return Color("8d68b8")
		"摩": return Color("65715a")
		"弹": return Color("e58b3e")
		"质": return Color("4f5575")
		"速": return Color("3d8da3")
		"旋", "圈": return Color("d65d68")
		"距": return Color("57a773")
		"空": return Color("6c8dc7")
		_: return INK


func _compact_number(value: float) -> String:
	var magnitude := absf(value)
	if magnitude >= 1000000.0:
		return "%.1fM" % (value / 1000000.0)
	if magnitude >= 1000.0:
		return "%.1fk" % (value / 1000.0)
	return "%.1f" % value


func _style(background: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style
