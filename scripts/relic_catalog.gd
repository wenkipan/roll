class_name RelicCatalog
extends RefCounted

var definitions: Array[Dictionary] = []
var load_error := ""


func _init() -> void:
	definitions = [
		_relic("体积+50", [_listen(&"run_started", [_stat(&"volume", 50.0)])]),
		_relic("释放时，每有30体积获得150径向冲量", [_listen(&"released", [
			_impulse(&"radial", {"stat": "volume", "per": 30.0, "add_per": 150.0}),
		])]),
		_relic("体积变化时，所有质量动作的数值+15", [_listen(&"stat_changed", [
			_modify_actions(_filter_stat(&"mass"), &"amount", &"add", 15.0),
		], {"data.stat": &"volume"})]),
		_relic("体积变化时，所有蛋壳阈值动作的数值+50", [_listen(&"stat_changed", [
			_modify_actions(_filter_stat(&"shell_threshold"), &"amount", &"add", 50.0),
		], {"data.stat": &"volume"})]),
		_relic("体积变化时，所有动作的冲量+100", [_listen(&"stat_changed", [
			_modify_actions({"event_type": &"impulse"}, &"amount", &"add", 100.0),
		], {"data.stat": &"volume"})]),
		_relic("每经过一个障碍物，所有质量动作+10", [_listen(&"obstacle_passed", [
			_modify_actions(_filter_stat(&"mass"), &"amount", &"add", 10.0),
		])]),
		_relic("每经过一个障碍物，所有径向冲量动作+100", [_listen(&"obstacle_passed", [
			_modify_actions(_filter_impulse(&"radial"), &"amount", &"add", 100.0),
		])]),
		_relic("摧毁红色障碍物时，体积+20、质量+20", [_listen(&"obstacle_destroyed", [
			_stat(&"volume", 20.0), _stat(&"mass", 20.0),
		], {"data.color_kind": &"red"})]),
		_relic("每有一个体积动作，所有动作冷却-3%", [_listen(&"run_started", [
			_modify_actions({}, &"cd", &"multiply", {"action_count": "volume", "base": 1.0, "add_per": -0.03}),
		])]),
		_relic("与体积小于自身的障碍物碰撞时，触发所有起跳动作", [_listen(&"collision", [
			_event(&"action_trigger", {"scope": &"all", "filter": _filter_impulse(&"up")}),
		], {"data.target_kind": &"obstacle", "data.target_volume": {"less_than_stat": "volume"}})]),
		_relic("摩擦力可以为负，负数摩擦加成冲量", [_listen(&"run_started", [
			_event(&"run_flag_change", {"flag": &"negative_friction_impulse", "enabled": true}),
		])]),
		_relic("每碰撞过一个障碍物，所有加速动作的径向冲量+100", [_listen(&"collision", [
			_modify_actions(_filter_impulse(&"radial"), &"amount", &"add", 100.0),
		], {"data.target_kind": &"obstacle"})]),
		{
			"description": "每与障碍物碰撞，下一个动作的冲量效果+25%",
			"effect": {"listen": [], "next_action_impulse_bonus": 0.25},
		},
		_relic("碰撞损失速度时，当前动作充能0.5秒", [_listen(&"collision", [
			_event(&"action_charge", {"target": "$current_action", "seconds": 0.5}),
		], {"data.speed_lost": {"greater_than": 0.0}})]),
		_relic("体积变化时，所有径向冲量动作+100", [_listen(&"stat_changed", [
			_modify_actions(_filter_impulse(&"radial"), &"amount", &"add", 100.0),
		], {"data.stat": &"volume"})]),
		_relic("每越过一个障碍物，所有动作的冲量+100", [_listen(&"obstacle_passed", [
			_modify_actions({"event_type": &"impulse"}, &"amount", &"add", 100.0),
		])]),
		_relic("每越过一个障碍物，所有体积动作的体积+10", [_listen(&"obstacle_passed", [
			_modify_actions(_filter_stat(&"volume"), &"amount", &"add", 10.0),
		])]),
		_relic("质量变化时，所有径向冲量动作+100", [_listen(&"stat_changed", [
			_modify_actions(_filter_impulse(&"radial"), &"amount", &"add", 100.0),
		], {"data.stat": &"mass"})]),
		_relic("质量变化时，所有垂直冲量动作+100", [_listen(&"stat_changed", [
			_modify_actions(_filter_impulse(&"up"), &"amount", &"add", 100.0),
		], {"data.stat": &"mass"})]),
		_relic("质量变化时，所有蛋壳阈值动作+50", [_listen(&"stat_changed", [
			_modify_actions(_filter_stat(&"shell_threshold"), &"amount", &"add", 50.0),
		], {"data.stat": &"mass"})]),
		_relic("质量减少时，所有动作的冲量+100", [_listen(&"stat_changed", [
			_modify_actions({"event_type": &"impulse"}, &"amount", &"add", 100.0),
		], {"data.stat": &"mass", "data.delta": {"less_than": 0.0}})]),
		_relic("体积每增加20，所有质量动作+25", [_listen(&"stat_changed", [
			_modify_actions(_filter_stat(&"mass"), &"amount", &"add", 25.0),
		], {"data.stat": &"volume"}, 20.0, "data.delta", true)]),
		_relic("质量减少时，所有摧毁动作的目标数量+1", [_listen(&"stat_changed", [
			_modify_actions({"event_type": &"destroy_obstacles"}, &"count", &"add", 1.0),
		], {"data.stat": &"mass", "data.delta": {"less_than": 0.0}})]),
		_relic("质量变化时，所有起跳动作的冷却时间-1秒", [_listen(&"stat_changed", [
			_modify_actions(_filter_impulse(&"up"), &"cd", &"add", -1.0),
		], {"data.stat": &"mass"})]),
		_relic("每接触一个物体，所有动作的冲量+100", [_listen(&"collision", [
			_modify_actions({"event_type": &"impulse"}, &"amount", &"add", 100.0),
		])]),
		_relic("每滞空0.5秒，所有动作的垂直冲量+80", [_listen(&"airtime_step", [
			_modify_actions(_filter_impulse(&"up"), &"amount", &"add", 80.0),
		])]),
	]
	for index in definitions.size():
		var definition: Dictionary = definitions[index]
		definition["id"] = "relic_%03d" % (index + 1)
		definition["title"] = "遗物 %02d" % (index + 1)
		definition["icon"] = _icon_for(String(definition.description))
		definition["rarity"] = "rare" if index in [8, 9, 10, 12, 13, 21, 22, 23] else "common"
		definition["unlock_round"] = 2 if String(definition.rarity) == "rare" else 1


func by_id(id: String) -> Dictionary:
	for definition in definitions:
		if String(definition.id) == id:
			return definition.duplicate(true)
	return {}


func _relic(description: String, listen: Array) -> Dictionary:
	return {"description": description, "effect": {"listen": listen}}


func _event(type: StringName, data: Dictionary) -> Dictionary:
	return {"type": type, "data": data}


func _stat(stat: StringName, amount: Variant) -> Dictionary:
	return _event(&"stat_change", {"stat": stat, "amount": amount})


func _impulse(direction: StringName, amount: Variant) -> Dictionary:
	return _event(&"impulse", {"direction": direction, "amount": amount})


func _modify_actions(filter: Dictionary, field: StringName, operation: StringName, value: Variant) -> Dictionary:
	return _event(&"action_modify", {
		"scope": &"all", "filter": filter, "field": field, "operation": operation, "value": value,
	})


func _filter_stat(stat: StringName) -> Dictionary:
	return {"event_type": &"stat_change", "stat": stat}


func _filter_impulse(direction: StringName) -> Dictionary:
	return {"event_type": &"impulse", "direction": direction}


func _listen(
	event: StringName,
	push: Array,
	match_data: Dictionary = {},
	every: float = 0.0,
	value_path := "data.delta",
	positive_only := false,
	negative_only := false
) -> Dictionary:
	var result := {"event": event, "push": push}
	if not match_data.is_empty():
		result["match"] = match_data
	if every > 0.0:
		result["every"] = every
		result["value_path"] = value_path
		result["positive_only"] = positive_only
		result["negative_only"] = negative_only
	return result


func _icon_for(description: String) -> String:
	if "体积" in description: return "体"
	if "质量" in description: return "质"
	if "垂直" in description or "起跳" in description: return "跳"
	if "冲量" in description: return "冲"
	return "动"
