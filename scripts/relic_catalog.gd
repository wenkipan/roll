class_name RelicCatalog
extends RefCounted

const IMPLEMENTED_ROWS := 22

const BLUEPRINTS: Array[Dictionary] = [
	{"id": "volume_15", "title": "膨胀胚", "icon": "体", "hook": "run_started", "effect": "add_stat_percent", "target": "volume", "value": 0.15},
	{"id": "friction_15", "title": "粗糙外壳", "icon": "摩", "hook": "run_started", "effect": "add_stat_percent", "target": "friction", "value": 0.15},
	{"id": "elasticity_15", "title": "弹力膜", "icon": "弹", "hook": "run_started", "effect": "add_stat_percent", "target": "elasticity", "value": 0.15},
	{"id": "mass_15", "title": "重核", "icon": "质", "hook": "run_started", "effect": "add_stat_percent", "target": "mass", "value": 0.15},
	{"id": "distance_volume", "title": "越滚越大", "icon": "距", "hook": "distance_step", "effect": "add_stat_percent", "target": "volume", "value": 0.05},
	{"id": "distance_elasticity", "title": "远行回弹", "icon": "距", "hook": "distance_step", "effect": "add_stat_percent", "target": "elasticity", "value": 0.05},
	{"id": "distance_speed", "title": "滚动加速", "icon": "距", "hook": "distance_step", "effect": "multiply_velocity", "value": 1.05},
	{"id": "rotation_volume", "title": "圈轮膨胀", "icon": "圈", "hook": "rotation_step", "effect": "add_stat_percent", "target": "volume", "value": 0.05},
	{"id": "rotation_friction", "title": "圈轮磨砂", "icon": "圈", "hook": "rotation_step", "effect": "add_stat_percent", "target": "friction", "value": 0.10},
	{"id": "rotation_elasticity", "title": "圈轮回弹", "icon": "圈", "hook": "rotation_step", "effect": "add_stat_percent", "target": "elasticity", "value": 0.05},
	{"id": "rotation_speed", "title": "圈轮加速", "icon": "圈", "hook": "rotation_step", "effect": "multiply_velocity", "value": 1.05},
	{"id": "airtime_volume", "title": "浮空膨胀", "icon": "空", "hook": "airtime_step", "effect": "add_stat_percent", "target": "volume", "value": 0.05},
	{"id": "airtime_friction", "title": "浮空磨砂", "icon": "空", "hook": "airtime_step", "effect": "add_stat_percent", "target": "friction", "value": 0.05},
	{"id": "airtime_elasticity", "title": "浮空回弹", "icon": "空", "hook": "airtime_step", "effect": "add_stat_percent", "target": "elasticity", "value": 0.05},
	{"id": "volume_to_friction", "title": "体积摩擦", "icon": "体", "provider": true, "source": "volume", "step": 100.0, "target": "friction", "value": 0.05},
	{"id": "volume_to_elasticity", "title": "体积弹性", "icon": "体", "provider": true, "source": "volume", "step": 100.0, "target": "elasticity", "value": 0.05},
	{"id": "volume_to_mass", "title": "体积质量", "icon": "体", "provider": true, "source": "volume", "step": 100.0, "target": "mass", "value": 0.05},
	{"id": "elasticity_to_mass", "title": "弹性质心", "icon": "弹", "provider": true, "source": "elasticity", "step": 10.0, "target": "mass", "value": 0.05},
	{"id": "angular_to_friction", "title": "高速磨砂", "icon": "旋", "provider": true, "source": "physical_angular_speed", "step": TAU, "target": "friction", "value": 0.05},
	{"id": "angular_to_mass", "title": "高速重核", "icon": "旋", "provider": true, "source": "physical_angular_speed", "step": TAU, "target": "mass", "value": 0.05},
	{"id": "angular_to_elasticity", "title": "高速回弹", "icon": "旋", "provider": true, "source": "physical_angular_speed", "step": TAU, "target": "elasticity", "value": 0.05},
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
	var source_rows := _read_source_rows()
	if source_rows.size() < IMPLEMENTED_ROWS:
		push_error("relic.csv needs at least %d non-empty rows." % IMPLEMENTED_ROWS)
		return
	for index in IMPLEMENTED_ROWS:
		var definition: Dictionary = BLUEPRINTS[index].duplicate(true)
		var description := source_rows[index].replace("+-", "+")
		if index >= 18 and index <= 20:
			description = description.replace("x角速度", "1圈/秒角速度")
		definition["row"] = index + 1
		definition["description"] = description
		definitions.push_back(definition)


func _read_source_rows() -> Array[String]:
	var rows: Array[String] = []
	var file := FileAccess.open("res://relic.csv", FileAccess.READ)
	if file == null:
		push_error("Unable to open relic.csv")
		return rows
	while file.get_position() < file.get_length():
		var columns := file.get_csv_line()
		if columns.is_empty():
			continue
		var value := String(columns[0]).strip_edges()
		if not value.is_empty():
			rows.push_back(value)
	return rows
