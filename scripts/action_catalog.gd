class_name ActionCatalog
extends RefCounted

var definitions: Array[Dictionary] = []


func _init() -> void:
	definitions = [
		_action(2, "体积+30", [_stat(&"volume", 30.0)]),
		_action(2, "质量+30", [_stat(&"mass", 30.0)]),
		_action(2, "体积+30，质量+30", [_stat(&"volume", 30.0), _stat(&"mass", 30.0)]),
		_action(2, "体积+30，质量-30", [_stat(&"volume", 30.0), _stat(&"mass", -30.0)]),
		_action(3, "体积+30，获得5倍体积值的径向冲量", [
			_stat(&"volume", 30.0),
			_impulse(&"radial", {"fire_amount": 0, "factor": 5.0}),
		]),
		_action(4, "体积+30，每摧毁一个障碍物本动作的体积值+15", [_stat(&"volume", 30.0)], [
			_listen(&"obstacle_destroyed", [_modify_self(_filter_stat(&"volume"), 15.0)]),
		]),
		_action(3, "加速（径向冲量300），每发生一次碰撞+100", [_impulse(&"radial", 300.0)], [
			_listen(&"collision", [_modify_self(_filter_impulse(&"radial"), 100.0)]),
		]),
		_action(3, "加速（径向冲量300），每发生一次摧毁+120", [_impulse(&"radial", 300.0)], [
			_listen(&"obstacle_destroyed", [_modify_self(_filter_impulse(&"radial"), 120.0)]),
		]),
		_action(3, "加速（径向冲量300），每有一个体积动作+100", [
			_impulse(&"radial", {"action_count": "volume", "base": 300.0, "add_per": 100.0}),
		]),
		_action(3, "加速（径向冲量300），每接触一个障碍物+100", [_impulse(&"radial", 300.0)], [
			_listen(&"collision", [_modify_self(_filter_impulse(&"radial"), 100.0)], {"data.target_kind": &"obstacle"}),
		]),
		_action(3, "加速（径向冲量300），每有30体积增加150", [
			_impulse(&"radial", {"stat": "volume", "per": 30.0, "base": 300.0, "add_per": 150.0}),
		]),
		_action(3, "加速（径向冲量300），每摧毁一个障碍物永久增加120", [_impulse(&"radial", 300.0)], [
			_listen(&"obstacle_destroyed", [_modify_self(_filter_impulse(&"radial"), 120.0)]),
		]),
		_action(3, "加速（径向冲量300），每减少过30质量增加300", [_impulse(&"radial", 300.0)], [
			_listen(&"stat_changed", [_modify_self(_filter_impulse(&"radial"), 300.0)], {"data.stat": &"mass"}, 30.0, "data.delta", false, true),
		]),
		_action(3, "摧毁前方3个体积比自己小的障碍物", [
			_event(&"destroy_obstacles", {"mode": &"front", "count": 3, "smaller_than_egg": true}),
		]),
		_action(2, "获得蛋壳阈值300", [_stat(&"shell_threshold", 300.0)]),
		_action(3, "蛋壳阈值+300，每有30体积效果+150", [
			_stat(&"shell_threshold", {"stat": "volume", "per": 30.0, "base": 300.0, "add_per": 150.0}),
		]),
		_action(3, "蛋壳阈值+300，每有30体积效果+150", [
			_stat(&"shell_threshold", {"stat": "volume", "per": 30.0, "base": 300.0, "add_per": 150.0}),
		]),
		_action(4, "体积+30，每发生一次碰撞所有动作的体积+10", [_stat(&"volume", 30.0)], [
			_listen(&"collision", [_modify_actions(&"all", _filter_stat(&"volume"), &"add", 10.0)]),
		]),
		_action(3, "质量-50，立刻触发相邻的体积动作", [
			_stat(&"mass", -50.0),
			_trigger_actions(&"adjacent", _filter_stat(&"volume")),
		]),
		_action(3, "体积-30，立刻触发相邻的体积动作", [
			_stat(&"volume", -30.0),
			_trigger_actions(&"adjacent", _filter_stat(&"volume")),
		]),
		_action(4, "体积+30，每经过一个障碍物效果+10", [_stat(&"volume", 30.0)], [
			_listen(&"obstacle_passed", [_modify_self(_filter_stat(&"volume"), 10.0)]),
		]),
		_action(4, "摧毁正在接触的障碍物", [
			_event(&"destroy_obstacles", {"mode": &"contacting"}),
		]),
		_action(3, "所有动作的体积值+10", [
			_modify_actions(&"all", _filter_stat(&"volume"), &"add", 10.0),
		]),
		_action(2, "垂直冲量+600，每接触一个障碍物额外+300", [_impulse(&"up", 600.0)], [
			_listen(&"collision", [_modify_self(_filter_impulse(&"up"), 300.0)], {"data.target_kind": &"obstacle"}),
		]),
		_action(3, "垂直冲量+600，每越过一个障碍物立刻触发", [_impulse(&"up", 600.0)], [
			_listen(&"obstacle_passed", [_trigger_self()]),
		]),
		_action(4, "体积-30，获得1600径向冲量", [_stat(&"volume", -30.0), _impulse(&"radial", 1600.0)]),
		_action(2, "体积-30，使相邻的加速动作数值翻倍", [
			_stat(&"volume", -30.0),
			_modify_actions(&"adjacent", _filter_impulse(&"radial"), &"multiply", 2.0),
		]),
		_action(2, "质量-50，使相邻的加速动作数值翻倍", [
			_stat(&"mass", -50.0),
			_modify_actions(&"adjacent", _filter_impulse(&"radial"), &"multiply", 2.0),
		]),
		_action(3, "对半径250内的障碍物施加冲量300", [
			_event(&"obstacle_area_impulse", {"radius": 250.0, "amount": 300.0}),
		]),
		_action(3, "体积+30，每滞空0.5秒本动作的体积值+10", [_stat(&"volume", 30.0)], [
			_listen(&"airtime_step", [_modify_self(_filter_stat(&"volume"), 10.0)]),
		]),
		_action(3, "起跳（垂直冲量300），每有30体积增加150", [
			_impulse(&"up", {"stat": "volume", "per": 30.0, "base": 300.0, "add_per": 150.0}),
		]),
		_action(3, "起跳（垂直冲量300），每越过1个障碍物增加150", [_impulse(&"up", 300.0)], [
			_listen(&"obstacle_passed", [_modify_self(_filter_impulse(&"up"), 150.0)]),
		]),
		_action(1, "落地并获得蛋壳阈值300，每滞空0.5秒增加150", [
			_event(&"land", {}),
			_stat(&"shell_threshold", 300.0),
		], [
			_listen(&"airtime_step", [_modify_self(_filter_stat(&"shell_threshold"), 150.0)]),
		]),
	]
	for index in definitions.size():
		definitions[index]["id"] = "action_%03d" % (index + 1)
		definitions[index]["title"] = _title_for(String(definitions[index].description))


func by_id(id: String) -> Dictionary:
	for definition in definitions:
		if String(definition.id) == id:
			return definition.duplicate(true)
	return {}


func _action(cd: float, description: String, fire: Array, listen: Array = []) -> Dictionary:
	return {"cd": cd, "description": description, "effect": {"fire": fire, "listen": listen}}


func _event(type: StringName, data: Dictionary) -> Dictionary:
	return {"type": type, "data": data}


func _stat(stat: StringName, amount: Variant) -> Dictionary:
	return _event(&"stat_change", {"stat": stat, "amount": amount})


func _impulse(direction: StringName, amount: Variant) -> Dictionary:
	return _event(&"impulse", {"direction": direction, "amount": amount})


func _modify_self(filter: Dictionary, value: float, operation: StringName = &"add") -> Dictionary:
	return _event(&"action_modify", {
		"target": "$self", "filter": filter, "field": &"amount", "operation": operation, "value": value,
	})


func _modify_actions(scope: StringName, filter: Dictionary, operation: StringName, value: float) -> Dictionary:
	return _event(&"action_modify", {
		"scope": scope, "origin": "$self", "filter": filter,
		"field": &"amount", "operation": operation, "value": value,
	})


func _trigger_actions(scope: StringName, filter: Dictionary) -> Dictionary:
	return _event(&"action_trigger", {"scope": scope, "origin": "$self", "filter": filter})


func _trigger_self() -> Dictionary:
	return _event(&"action_trigger", {"target": "$self"})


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


func _title_for(description: String) -> String:
	var comma := description.find("，")
	return description if comma < 0 else description.left(comma)
