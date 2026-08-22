class_name RelicCatalog
extends RefCounted

const FIRST_IMPLEMENTED_ROW := 2
const IMPLEMENTED_ROWS := 25

const BLUEPRINTS: Array[Dictionary] = [
	{"id": "volume_25", "title": "膨胀胚", "icon": "体", "hook": "run_started", "effect": "add_stat_percent", "target": "volume", "value": 0.25},
	{"id": "friction_25", "title": "粗糙外壳", "icon": "摩", "hook": "run_started", "effect": "add_stat_percent", "target": "friction", "value": 0.25},
	{"id": "elasticity_50", "title": "弹力膜", "icon": "弹", "hook": "run_started", "effect": "add_stat_percent", "target": "elasticity", "value": 0.50},
	{"id": "mass_50", "title": "重核", "icon": "质", "hook": "run_started", "effect": "add_stat_percent", "target": "mass", "value": 0.50},
	{"id": "airtime_volume", "title": "浮空膨胀", "icon": "空", "hook": "airtime_step", "effect": "add_stat_percent", "target": "volume", "value": 0.10},
	{"id": "airtime_friction", "title": "浮空磨砂", "icon": "空", "hook": "airtime_step", "effect": "add_stat_percent", "target": "friction", "value": 0.20},
	{"id": "airtime_elasticity", "title": "浮空回弹", "icon": "空", "hook": "airtime_step", "effect": "add_stat_percent", "target": "elasticity", "value": 0.20},
	{"id": "distance_volume", "title": "越滚越大", "icon": "距", "hook": "distance_step", "effect": "add_stat_percent", "target": "volume", "value": 0.10},
	{"id": "distance_elasticity", "title": "远行回弹", "icon": "距", "hook": "distance_step", "effect": "add_stat_percent", "target": "elasticity", "value": 0.20},
	{"id": "distance_speed", "title": "滚动加速", "icon": "距", "hook": "distance_step", "effect": "multiply_velocity", "value": 1.20},
	{"id": "rotation_volume", "title": "圈轮膨胀", "icon": "圈", "hook": "rotation_step", "effect": "add_stat_percent", "target": "volume", "value": 0.10},
	{"id": "rotation_friction", "title": "圈轮磨砂", "icon": "圈", "hook": "rotation_step", "effect": "add_stat_percent", "target": "friction", "value": 0.20},
	{"id": "rotation_elasticity", "title": "圈轮回弹", "icon": "圈", "hook": "rotation_step", "effect": "add_stat_percent", "target": "elasticity", "value": 0.20},
	{"id": "rotation_speed", "title": "圈轮加速", "icon": "圈", "hook": "rotation_step", "effect": "multiply_velocity", "value": 1.10},
	{"id": "volume_to_friction", "title": "体积摩擦", "icon": "体", "provider": true, "source": "volume", "step": 100.0, "target": "friction", "value": 0.15},
	{"id": "volume_to_elasticity", "title": "体积弹性", "icon": "体", "provider": true, "source": "volume", "step": 100.0, "target": "elasticity", "value": 0.15},
	{"id": "volume_to_mass", "title": "体积质量", "icon": "体", "provider": true, "source": "volume", "step": 100.0, "target": "mass", "value": 0.10},
	{"id": "ground_jump_3s", "title": "定时起跳", "icon": "跳", "hook": "three_second_step", "effect": "jump", "value": 420.0, "requires_grounded": true},
	{"id": "speed_3s", "title": "定时加速", "icon": "速", "hook": "three_second_step", "effect": "multiply_velocity", "value": 1.10},
	{"id": "angular_speed_3s", "title": "定时自旋", "icon": "旋", "hook": "three_second_step", "effect": "multiply_angular_velocity", "value": 1.10},
	{"id": "elasticity_to_mass", "title": "弹性质心", "icon": "弹", "provider": true, "source": "elasticity", "step": 10.0, "target": "mass", "value": 0.05},
	{"id": "angular_to_friction", "title": "高速磨砂", "icon": "旋", "provider": true, "source": "physical_angular_speed", "step": TAU, "target": "friction", "value": 0.15},
	{"id": "angular_to_mass", "title": "高速重核", "icon": "旋", "provider": true, "source": "physical_angular_speed", "step": TAU, "target": "mass", "value": 0.10},
	{"id": "angular_to_elasticity", "title": "高速回弹", "icon": "旋", "provider": true, "source": "physical_angular_speed", "step": TAU, "target": "elasticity", "value": 0.15},
	{"id": "airborne_angular_speed", "title": "空中自旋", "icon": "空", "stateful_airborne": true, "target": "angular_speed", "value": 0.15},
]

var definitions: Array[Dictionary] = []


func _init() -> void:
	_load_definitions()


func by_id(id: String) -> Dictionary:
	for definition in definitions:
		if definition.id == id:
			return definition
	return {}


func _load_definitions() -> void:
	if BLUEPRINTS.size() != IMPLEMENTED_ROWS:
		push_error("Relic blueprint count must match implemented CSV rows.")
		return
	var source_rows := _read_source_rows()
	if source_rows.size() < IMPLEMENTED_ROWS:
		push_error("relic.csv needs populated rows %d-%d." % [FIRST_IMPLEMENTED_ROW, FIRST_IMPLEMENTED_ROW + IMPLEMENTED_ROWS - 1])
		return
	for index in IMPLEMENTED_ROWS:
		var definition: Dictionary = BLUEPRINTS[index].duplicate(true)
		var source: Dictionary = source_rows[index]
		var description := String(source.effect).replace("+-", "+")
		if String(definition.get("source", "")) == "physical_angular_speed":
			description = description.replace("x角速度", "1圈/秒角速度")
		definition["row"] = int(source.row)
		definition["description"] = description
		definition["rarity"] = String(source.rarity)
		definitions.push_back(definition)


func _read_source_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var file := FileAccess.open("res://relic.csv", FileAccess.READ)
	if file == null:
		push_error("Unable to open relic.csv")
		return rows
	var row_number := 0
	while file.get_position() < file.get_length():
		var columns := file.get_csv_line()
		row_number += 1
		if row_number < FIRST_IMPLEMENTED_ROW:
			continue
		if row_number >= FIRST_IMPLEMENTED_ROW + IMPLEMENTED_ROWS:
			break
		var effect := String(columns[0]).strip_edges() if not columns.is_empty() else ""
		if effect.is_empty():
			push_error("relic.csv row %d needs an effect." % row_number)
			continue
		rows.push_back({
			"row": row_number,
			"effect": effect,
			"rarity": String(columns[1]).strip_edges() if columns.size() > 1 else "",
		})
	return rows
