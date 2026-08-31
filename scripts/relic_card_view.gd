class_name RelicCardView
extends PanelContainer

@onready var _icon_panel: PanelContainer = %IconPanel
@onready var _icon_label: Label = %IconLabel
@onready var _title_label: Label = %TitleLabel
@onready var _description_label: Label = %DescriptionLabel


func set_relic(definition: Dictionary, count: int) -> void:
	var icon := String(definition.icon)
	_icon_panel.theme_type_variation = _icon_theme(icon)
	_icon_label.text = icon
	_title_label.text = "%s  ×%d" % [definition.title, count] if count > 1 else String(definition.title)
	var description := String(definition.get("description", ""))
	_description_label.text = description
	tooltip_text = description


func flash() -> void:
	pivot_offset = size * 0.5
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate", Color("ffd85e"), 0.08)
	tween.parallel().tween_property(self, "scale", Vector2(1.035, 1.035), 0.08)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "modulate", Color.WHITE, 0.34)
	tween.parallel().tween_property(self, "scale", Vector2.ONE, 0.34)


func _icon_theme(icon: String) -> StringName:
	match icon:
		"体": return &"VolumeIconPanel"
		"摩": return &"FrictionIconPanel"
		"弹": return &"ElasticityIconPanel"
		"质": return &"MassIconPanel"
		"速": return &"SpeedIconPanel"
		"旋", "圈": return &"RotationIconPanel"
		"距": return &"DistanceIconPanel"
		"空": return &"AirIconPanel"
		_: return &"DefaultIconPanel"
