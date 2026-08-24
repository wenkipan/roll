class_name RelicCatalog
extends RefCounted

const EXPECTED_RELIC_COUNT := 74
const CSV_PATH := "res://relic.csv"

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
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	if file == null:
		_fail("Unable to open %s" % CSV_PATH)
		return
	var source_lines: Array[String] = []
	while not file.eof_reached():
		var text := file.get_line().strip_edges()
		if text.is_empty():
			continue
		source_lines.push_back(text)
	var semantic_definitions := RelicDefinitions.all()
	if source_lines.size() != EXPECTED_RELIC_COUNT:
		_fail("relic.csv needs exactly %d non-empty lines, found %d" % [EXPECTED_RELIC_COUNT, source_lines.size()])
		return
	if semantic_definitions.size() != EXPECTED_RELIC_COUNT:
		_fail("RelicDefinitions needs exactly %d entries, found %d" % [EXPECTED_RELIC_COUNT, semantic_definitions.size()])
		return
	var ids: Dictionary = {}
	var built: Array[Dictionary] = []
	for index in EXPECTED_RELIC_COUNT:
		var semantic: Dictionary = semantic_definitions[index]
		var expected := String(semantic.expected_text)
		if source_lines[index] != expected:
			_fail("relic.csv line %d changed: expected '%s', found '%s'" % [index + 1, expected, source_lines[index]])
			return
		var id := String(semantic.id)
		if id.is_empty() or ids.has(id):
			_fail("Invalid or duplicate relic id '%s' at line %d" % [id, index + 1])
			return
		ids[id] = true
		var clauses: Array = semantic.clauses
		if clauses.is_empty():
			_fail("Relic %s has no clauses" % id)
			return
		for clause in clauses:
			if not TRIGGERS.has(StringName(clause.get("trigger", &""))):
				_fail("Relic %s has unknown trigger '%s'" % [id, clause.get("trigger", "")])
				return
			if not ACTIONS.has(StringName(clause.get("action", &""))):
				_fail("Relic %s has unknown action '%s'" % [id, clause.get("action", "")])
				return
		built.push_back({
			"id": id,
			"source_line": index + 1,
			"title": String(semantic.title),
			"icon": _icon_for(clauses),
			"description": source_lines[index],
			"eca_label": source_lines[index],
			"rarity": "",
			"unlock_round": 1,
			"clauses": clauses.duplicate(true),
		})
	definitions = built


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
