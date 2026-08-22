class_name RewardCardView
extends Button

signal selected(definition: Dictionary)

var _definition: Dictionary = {}


func _ready() -> void:
	pressed.connect(_on_pressed)


func set_reward(definition: Dictionary) -> void:
	_definition = definition.duplicate(true)
	text = "%s\n\n%s" % [definition.title, definition.description]
	tooltip_text = String(definition.description)


func _on_pressed() -> void:
	selected.emit(_definition)
