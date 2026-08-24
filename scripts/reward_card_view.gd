class_name RewardCardView
extends Button

signal selected(definition: Dictionary)

var _definition: Dictionary = {}


func _ready() -> void:
	pressed.connect(_on_pressed)


func set_reward(definition: Dictionary) -> void:
	_definition = definition.duplicate(true)
	var eca_label := String(definition.get("eca_label", ""))
	var rarity_names := {"common": "普通", "rare": "稀有", "legendary": "传奇"}
	var rarity := String(rarity_names.get(String(definition.get("rarity", "")), ""))
	var trigger_count := int(definition.get("last_trigger_count", 0))
	var rarity_line := "%s\n" % rarity if not rarity.is_empty() else ""
	text = "%s\n%s\n%s\n上轮发生 %d 次" % [
		definition.title,
		rarity_line,
		eca_label,
		trigger_count,
	]
	tooltip_text = eca_label


func _on_pressed() -> void:
	selected.emit(_definition)
