class_name RunDataConfig
extends RefCounted

const DEFAULT_SCENE := "res://scenes/main.tscn"
const DEFAULT_BALANCE := "res://config/game_balance.tres"


static func load_file(path: String) -> Dictionary:
	var resolved := path
	if resolved.begins_with("res://") or resolved.begins_with("user://"):
		resolved = ProjectSettings.globalize_path(resolved)
	if not FileAccess.file_exists(resolved):
		push_error("Run data config does not exist: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(resolved))
	if not parsed is Dictionary:
		push_error("Run data config must be a JSON object: " + path)
		return {}
	return normalize(parsed)


static func normalize(source: Dictionary) -> Dictionary:
	var config := source.duplicate(true)
	config["scene"] = String(config.get("scene", DEFAULT_SCENE))
	config["game_config"] = String(config.get("game_config", DEFAULT_BALANCE))
	config["seed"] = int(config.get("seed", 1))
	config["relics"] = config.get("relics", [])
	config["balance_overrides"] = config.get("balance_overrides", {})

	var placement: Dictionary = config.get("placement", {})
	placement["mode"] = String(placement.get("mode", "course"))
	placement["x"] = float(placement.get("x", 300.0))
	placement["y"] = float(placement.get("y", 0.0))
	placement["hover"] = float(placement.get("hover", 0.0))
	config["placement"] = placement

	var actions: Array = config.get("actions", [])
	if actions.is_empty():
		actions = [{"at": 0.0, "type": "release"}]
	for action in actions:
		if action is Dictionary:
			action["at"] = maxf(0.0, float(action.get("at", 0.0)))
	actions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.at) < float(b.at))
	config["actions"] = actions

	var stop: Dictionary = config.get("stop", {})
	stop["at"] = maxf(0.0, float(stop.get("at", 15.0)))
	stop["when_run_ends"] = bool(stop.get("when_run_ends", true))
	config["stop"] = stop

	var capture: Dictionary = config.get("capture", {})
	capture["every_physics_ticks"] = maxi(1, int(capture.get("every_physics_ticks", 1)))
	capture["include_areas"] = bool(capture.get("include_areas", false))
	var ranges: Array = capture.get("ranges", [])
	for range_entry in ranges:
		if range_entry is Dictionary:
			range_entry["from"] = maxf(0.0, float(range_entry.get("from", 0.0)))
			range_entry["to"] = maxf(float(range_entry.from), float(range_entry.get("to", stop.at)))
	capture["ranges"] = ranges
	config["capture"] = capture
	return config
