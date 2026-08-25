class_name RelicCatalog
extends RefCounted

const CONFIG_PATH := "res://relic.txt"
const METADATA_KEYS := {
	"description": true,
	"title": true,
	"icon": true,
	"rarity": true,
	"unlock_round": true,
}

const TRIGGERS := {
	&"run_start": true,
	&"release": true,
	&"elapsed": true,
	&"egg_collision": true,
	&"obstacle_destroyed": true,
	&"distance": true,
	&"rotation": true,
	&"airtime": true,
	&"active_impulse": true,
	&"stat_increased": true,
}
const ACTIONS := {
	&"modify_stat": true,
	&"multiply_speed": true,
	&"add_speed": true,
	&"apply_impulse": true,
	&"destroy_below_shell": true,
	&"obstacle_impulse": true,
	&"enable_modifier": true,
}

var definitions: Array[Dictionary] = []
var load_error := ""


func _init() -> void:
	_load_definitions()


func by_id(id: String) -> Dictionary:
	for definition in definitions:
		if String(definition.id) == id:
			return definition.duplicate(true)
	return {}


func _load_definitions() -> void:
	var config := ConfigFile.new()
	var error := config.load(CONFIG_PATH)
	if error != OK:
		_fail("Unable to load %s: %s" % [CONFIG_PATH, error_string(error)])
		return
	var sections: Array[String] = []
	for section in config.get_sections():
		sections.push_back(String(section))
	sections.sort()
	if sections.is_empty():
		_fail("%s contains no relic sections" % CONFIG_PATH)
		return
	var ids: Dictionary = {}
	var built: Array[Dictionary] = []
	for id in sections:
		if not _valid_id(id) or ids.has(id):
			_fail("Invalid or duplicate relic section '%s'" % id)
			return
		ids[id] = true
		var description_value: Variant = config.get_value(id, "description", "")
		if not _is_text(description_value) or String(description_value).strip_edges().is_empty():
			_fail("Relic %s needs a non-empty description" % id)
			return
		var clauses := _load_clauses(config, id)
		if not load_error.is_empty():
			return
		var title := String(config.get_value(id, "title", "")).strip_edges()
		if title.is_empty():
			title = _default_title(id)
		var icon := String(config.get_value(id, "icon", "")).strip_edges()
		if icon.is_empty():
			icon = _icon_for(clauses)
		var unlock_round_value: Variant = config.get_value(id, "unlock_round", 1)
		if typeof(unlock_round_value) != TYPE_INT or int(unlock_round_value) < 1:
			_fail("Relic %s unlock_round must be a positive integer" % id)
			return
		var rarity_value: Variant = config.get_value(id, "rarity", "")
		if not _is_text(rarity_value):
			_fail("Relic %s rarity must be text" % id)
			return
		var description := String(description_value).strip_edges()
		built.push_back({
			"id": id,
			"source_line": built.size() + 1,
			"title": title,
			"icon": icon,
			"description": description,
			"eca_label": description,
			"rarity": String(rarity_value),
			"unlock_round": int(unlock_round_value),
			"clauses": clauses.duplicate(true),
		})
	definitions = built


func _load_clauses(config: ConfigFile, id: String) -> Array[Dictionary]:
	var clause_keys: Dictionary = {}
	for key_value in config.get_section_keys(id):
		var key := String(key_value)
		if METADATA_KEYS.has(key):
			continue
		if not key.begins_with("clause_"):
			_fail("Relic %s has unknown key '%s'" % [id, key])
			return []
		var suffix := key.trim_prefix("clause_")
		if not suffix.is_valid_int() or int(suffix) < 1 or clause_keys.has(int(suffix)):
			_fail("Relic %s has invalid clause key '%s'" % [id, key])
			return []
		clause_keys[int(suffix)] = key
	if clause_keys.is_empty():
		_fail("Relic %s needs at least one clause" % id)
		return []
	var numbers: Array[int] = []
	for number in clause_keys:
		numbers.push_back(int(number))
	numbers.sort()
	var clauses: Array[Dictionary] = []
	for index in numbers.size():
		var expected := index + 1
		if numbers[index] != expected:
			_fail("Relic %s clause numbers must be consecutive from clause_1" % id)
			return []
		var value: Variant = config.get_value(id, String(clause_keys[expected]))
		if typeof(value) != TYPE_DICTIONARY:
			_fail("Relic %s clause_%d must be a Dictionary" % [id, expected])
			return []
		var clause: Dictionary = value.duplicate(true)
		if not _validate_clause(id, expected, clause):
			return []
		_normalize_clause(clause)
		clauses.push_back(clause)
	return clauses


func _validate_clause(id: String, number: int, clause: Dictionary) -> bool:
	var label := "%s clause_%d" % [id, number]
	var trigger := StringName(clause.get("trigger", &""))
	var action := StringName(clause.get("action", &""))
	if not TRIGGERS.has(trigger):
		_fail("%s has unknown trigger '%s'" % [label, trigger])
		return false
	if not ACTIONS.has(action):
		_fail("%s has unknown action '%s'" % [label, action])
		return false
	if trigger == &"elapsed" and not _positive_number(clause.get("at")):
		_fail("%s elapsed trigger needs a positive at value" % label)
		return false
	if trigger in [&"distance", &"rotation", &"airtime", &"stat_increased"] and not _positive_number(clause.get("interval")):
		_fail("%s interval trigger needs a positive interval" % label)
		return false
	if trigger == &"stat_increased" and not _non_empty_text(clause.get("stat")):
		_fail("%s stat_increased trigger needs a stat" % label)
		return false
	if clause.has("max_triggers") and (typeof(clause.max_triggers) != TYPE_INT or int(clause.max_triggers) < 1):
		_fail("%s max_triggers must be a positive integer" % label)
		return false
	if clause.has("max_metric") and not _positive_number(clause.max_metric):
		_fail("%s max_metric must be positive" % label)
		return false
	match action:
		&"modify_stat":
			return _require_action_fields(label, clause, ["target"], ["amount"])
		&"multiply_speed":
			return _require_action_fields(label, clause, [], ["factor"])
		&"add_speed":
			return _require_action_fields(label, clause, [], ["amount"])
		&"apply_impulse":
			return _require_action_fields(label, clause, ["direction"], ["amount"])
		&"obstacle_impulse":
			if not _non_empty_text(clause.get("component")):
				_fail("%s obstacle_impulse needs a component" % label)
				return false
			if not _is_number(clause.get("amount")) and not _is_number(clause.get("factor")):
				_fail("%s obstacle_impulse needs an amount or factor" % label)
				return false
			return true
		&"enable_modifier":
			return _require_action_fields(label, clause, ["modifier"], ["interval", "amount"])
		_:
			return true


func _require_action_fields(label: String, clause: Dictionary, text_fields: Array, number_fields: Array) -> bool:
	for field in text_fields:
		if not _non_empty_text(clause.get(field)):
			_fail("%s action needs '%s' text" % [label, field])
			return false
	for field in number_fields:
		if not _is_number(clause.get(field)):
			_fail("%s action needs numeric '%s'" % [label, field])
			return false
	return true


func _normalize_clause(clause: Dictionary) -> void:
	for key in ["trigger", "action", "target", "direction", "target_kind", "stat", "modifier", "component"]:
		if clause.has(key):
			clause[key] = StringName(clause[key])


func _valid_id(id: String) -> bool:
	if not id.begins_with("relic_"):
		return false
	var suffix := id.trim_prefix("relic_")
	return suffix.length() == 3 and suffix.is_valid_int() and int(suffix) > 0


func _default_title(id: String) -> String:
	return "遗物 %02d" % int(id.trim_prefix("relic_"))


func _is_text(value: Variant) -> bool:
	return typeof(value) in [TYPE_STRING, TYPE_STRING_NAME]


func _non_empty_text(value: Variant) -> bool:
	return _is_text(value) and not String(value).strip_edges().is_empty()


func _is_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT]


func _positive_number(value: Variant) -> bool:
	return _is_number(value) and float(value) > 0.0


func _icon_for(clauses: Array) -> String:
	var first: Dictionary = clauses[0]
	var target := StringName(first.get("target", &""))
	match target:
		&"mass": return "质"
		&"friction": return "摩"
		&"elasticity": return "弹"
		&"shell_threshold", &"max_health": return "壳"
	match StringName(first.get("trigger", &"")):
		&"distance": return "距"
		&"rotation": return "圈"
		&"airtime": return "空"
		&"egg_collision": return "撞"
		&"obstacle_destroyed": return "破"
		_: return "速"


func _fail(message: String) -> void:
	load_error = message
	definitions.clear()
	push_error(message)
