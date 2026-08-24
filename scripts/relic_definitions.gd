class_name RelicDefinitions
extends RefCounted


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	_add(result, "质量+20", [_clause(&"run_start", &"modify_stat", {"target": &"mass", "amount": 20.0})])
	_add(result, "摩擦-0.2", [_clause(&"run_start", &"modify_stat", {"target": &"friction", "amount": -0.2})])
	_add(result, "弹性+0.25", [_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": 0.25})])
	_add(result, "弹性-0.2", [_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": -0.2})])
	_add(result, "蛋壳阈值+120", [_clause(&"run_start", &"modify_stat", {"target": &"shell_threshold", "amount": 120.0})])
	_add(result, "生命上限+1", [_clause(&"run_start", &"modify_stat", {"target": &"max_health", "amount": 1.0})])
	_add(result, "弹性+0.2、摩擦-0.1", [
		_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": 0.2}),
		_clause(&"run_start", &"modify_stat", {"target": &"friction", "amount": -0.1}),
	])
	_add(result, "摩擦+0.1、弹性-0.2", [
		_clause(&"run_start", &"modify_stat", {"target": &"friction", "amount": 0.1}),
		_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": -0.2}),
	])
	_add(result, "质量+20、弹性-0.1", [
		_clause(&"run_start", &"modify_stat", {"target": &"mass", "amount": 20.0}),
		_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": -0.1}),
	])
	_add(result, "质量+20、摩擦-0.1", [
		_clause(&"run_start", &"modify_stat", {"target": &"mass", "amount": 20.0}),
		_clause(&"run_start", &"modify_stat", {"target": &"friction", "amount": -0.1}),
	])
	_add(result, "速度+20%、蛋壳阈值-30", [
		_clause(&"release", &"multiply_speed", {"factor": 1.2}),
		_clause(&"run_start", &"modify_stat", {"target": &"shell_threshold", "amount": -30.0}),
	])
	_add(result, "在第2秒时起跳（垂直冲量150）", [_clause(&"elapsed", &"apply_impulse", {"direction": &"up", "amount": 150.0, "at": 2.0})])
	_add(result, "在第3秒时加速（径向冲量180）", [_clause(&"elapsed", &"apply_impulse", {"direction": &"radial", "amount": 180.0, "at": 3.0})])
	_add_event_series(result, &"egg_collision", [
		["碰撞时获得径向冲量+80", &"apply_impulse", {"direction": &"radial", "amount": 80.0}],
		["碰撞时摩擦-0.04", &"modify_stat", {"target": &"friction", "amount": -0.04}],
		["碰撞时蛋壳阈值+100", &"modify_stat", {"target": &"shell_threshold", "amount": 100.0}],
		["碰撞时获得径向冲量+120", &"apply_impulse", {"direction": &"radial", "amount": 120.0}],
		["碰撞时获得垂直冲量+80", &"apply_impulse", {"direction": &"up", "amount": 80.0}],
		["碰撞时弹性+0.05", &"modify_stat", {"target": &"elasticity", "amount": 0.05}],
		["碰撞时质量+4", &"modify_stat", {"target": &"mass", "amount": 4.0}],
	])
	_add(result, "碰撞平台时蛋壳阈值+150", [_clause(&"egg_collision", &"modify_stat", {"target": &"shell_threshold", "amount": 150.0, "target_kind": &"platform"})])
	_add_event_series(result, &"obstacle_destroyed", [
		["毁坏障碍物时加速（径向冲量+120）", &"apply_impulse", {"direction": &"radial", "amount": 120.0}],
		["毁坏障碍物时速度+120", &"add_speed", {"amount": 120.0}],
		["毁坏障碍物时弹性+0.06", &"modify_stat", {"target": &"elasticity", "amount": 0.06}],
		["毁坏障碍物时弹性-0.08", &"modify_stat", {"target": &"elasticity", "amount": -0.08}],
		["毁坏障碍物时质量+8", &"modify_stat", {"target": &"mass", "amount": 8.0}],
		["毁坏障碍物时蛋壳阈值+150", &"modify_stat", {"target": &"shell_threshold", "amount": 150.0}],
	])
	_add_interval_series(result, &"distance", 5.0, [
		["每滚动5米加速（径向冲量+100）", &"apply_impulse", {"direction": &"radial", "amount": 100.0}],
	])
	_add_interval_series(result, &"distance", 10.0, [
		["每滚动10米起跳（垂直冲量+80）", &"apply_impulse", {"direction": &"up", "amount": 80.0}],
	])
	_add_interval_series(result, &"distance", 5.0, [
		["每滚动5米弹性+0.04", &"modify_stat", {"target": &"elasticity", "amount": 0.04}],
		["每滚动5米弹性-0.05", &"modify_stat", {"target": &"elasticity", "amount": -0.05}],
		["每滚动5米质量+6", &"modify_stat", {"target": &"mass", "amount": 6.0}],
		["每滚动5米蛋壳阈值+100", &"modify_stat", {"target": &"shell_threshold", "amount": 100.0}],
	])
	_add_interval_series(result, &"rotation", 1.0, [
		["每旋转1圈获得径向冲量+90", &"apply_impulse", {"direction": &"radial", "amount": 90.0}],
		["每旋转1圈获得垂直冲量+70", &"apply_impulse", {"direction": &"up", "amount": 70.0}],
		["每旋转1圈弹性+0.04", &"modify_stat", {"target": &"elasticity", "amount": 0.04}],
		["每旋转1圈弹性-0.05", &"modify_stat", {"target": &"elasticity", "amount": -0.05}],
		["每旋转1圈质量+6", &"modify_stat", {"target": &"mass", "amount": 6.0}],
		["每旋转1圈蛋壳阈值+80", &"modify_stat", {"target": &"shell_threshold", "amount": 80.0}],
	])
	_add_limited_series(result, &"egg_collision", 3, [
		["前3次碰撞时每次获得径向冲量+200", &"apply_impulse", {"direction": &"radial", "amount": 200.0}],
		["前3次碰撞时每次获得垂直冲量+150", &"apply_impulse", {"direction": &"up", "amount": 150.0}],
		["前3次碰撞时每次获得质量+15", &"modify_stat", {"target": &"mass", "amount": 15.0}],
		["前3次碰撞时每次蛋壳阈值+250", &"modify_stat", {"target": &"shell_threshold", "amount": 250.0}],
		["前3次碰撞时每次弹性+0.12", &"modify_stat", {"target": &"elasticity", "amount": 0.12}],
	])
	_add_limited_series(result, &"obstacle_destroyed", 3, [
		["毁坏前3个障碍物时每个获得径向冲量+220", &"apply_impulse", {"direction": &"radial", "amount": 220.0}],
		["毁坏前3个障碍物时每个获得垂直冲量+160", &"apply_impulse", {"direction": &"up", "amount": 160.0}],
		["毁坏前3个障碍物时每个获得质量+20", &"modify_stat", {"target": &"mass", "amount": 20.0}],
		["毁坏前3个障碍物时每个蛋壳阈值+300", &"modify_stat", {"target": &"shell_threshold", "amount": 300.0}],
		["毁坏前3个障碍物时每个弹性+0.15", &"modify_stat", {"target": &"elasticity", "amount": 0.15}],
	])
	_add_window_series(result, &"distance", 5.0, 15.0, [
		["滚动前15米：每5米获得径向冲量+200", &"apply_impulse", {"direction": &"radial", "amount": 200.0}],
		["滚动前15米：每5米获得垂直冲量+150", &"apply_impulse", {"direction": &"up", "amount": 150.0}],
		["滚动前15米：每5米获得质量+20", &"modify_stat", {"target": &"mass", "amount": 20.0}],
		["滚动前15米：每5米蛋壳阈值+300", &"modify_stat", {"target": &"shell_threshold", "amount": 300.0}],
		["滚动前15米：每5米弹性+0.15", &"modify_stat", {"target": &"elasticity", "amount": 0.15}],
	])
	_add_window_series(result, &"rotation", 1.0, 3.0, [
		["前3圈内每旋转1圈获得径向冲量+200", &"apply_impulse", {"direction": &"radial", "amount": 200.0}],
		["前3圈内每旋转1圈获得垂直冲量+150", &"apply_impulse", {"direction": &"up", "amount": 150.0}],
		["前3圈内每旋转1圈获得质量+20", &"modify_stat", {"target": &"mass", "amount": 20.0}],
		["前3圈内每旋转1圈蛋壳阈值+300", &"modify_stat", {"target": &"shell_threshold", "amount": 300.0}],
		["前3圈内每旋转1圈弹性+0.15", &"modify_stat", {"target": &"elasticity", "amount": 0.15}],
	])
	_add_interval_series(result, &"airtime", 1.0, [
		["每滞空1秒获得水平径向冲量+120", &"apply_impulse", {"direction": &"radial", "amount": 120.0}],
	])
	_add_interval_series(result, &"airtime", 0.5, [
		["每滞空0.5秒弹性+0.06", &"modify_stat", {"target": &"elasticity", "amount": 0.06}],
		["每滞空0.5秒弹性-0.06", &"modify_stat", {"target": &"elasticity", "amount": -0.06}],
		["每滞空0.5秒质量+8", &"modify_stat", {"target": &"mass", "amount": 8.0}],
		["每滞空0.5秒蛋壳阈值+100", &"modify_stat", {"target": &"shell_threshold", "amount": 100.0}],
	])
	_add_event_series(result, &"active_impulse", [
		["每次主动施加冲量（起跳/加速等）时质量+15", &"modify_stat", {"target": &"mass", "amount": 15.0}],
		["每次主动施加冲量时蛋壳阈值+120", &"modify_stat", {"target": &"shell_threshold", "amount": 120.0}],
	])
	_add_interval_series(result, &"stat_increased", 30.0, [
		["质量每累计增加30自动起跳（垂直冲量120）", &"apply_impulse", {"direction": &"up", "amount": 120.0, "stat": &"mass"}],
		["质量每累计增加30获得径向冲量120", &"apply_impulse", {"direction": &"radial", "amount": 120.0, "stat": &"mass"}],
	])
	_add(result, "碰撞时，毁坏低于蛋壳阈值的障碍物", [_clause(&"egg_collision", &"destroy_below_shell", {"target_kind": &"obstacle"})])
	_add(result, "每40质量，蛋壳阈值提升60", [_clause(&"run_start", &"enable_modifier", {"modifier": &"shell_from_mass", "interval": 40.0, "amount": 60.0})])
	_add(result, "每2速度，蛋壳阈值提升50", [_clause(&"run_start", &"enable_modifier", {"modifier": &"shell_from_speed", "interval": 2.0, "amount": 50.0})])
	_add(result, "碰撞时，障碍物额外受到180冲量", [_clause(&"egg_collision", &"obstacle_impulse", {"component": &"normal", "amount": 180.0, "target_kind": &"obstacle"})])
	_add(result, "撞击时，障碍物受到的切向冲量3倍", [_clause(&"egg_collision", &"obstacle_impulse", {"component": &"tangent", "factor": 3.0, "target_kind": &"obstacle"})])
	_add(result, "每有40质量，受到的垂直冲量+40", [_clause(&"run_start", &"enable_modifier", {"modifier": &"up_impulse_from_mass", "interval": 40.0, "amount": 40.0})])
	return result


static func _add(result: Array[Dictionary], text: String, clauses: Array) -> void:
	var line := result.size() + 1
	var typed_clauses: Array[Dictionary] = []
	for clause in clauses:
		typed_clauses.push_back(clause)
	result.push_back({
		"id": "relic_%03d" % line,
		"source_line": line,
		"title": "遗物 %02d" % line,
		"expected_text": text,
		"clauses": typed_clauses,
	})


static func _clause(trigger: StringName, action: StringName, fields: Dictionary = {}) -> Dictionary:
	var clause := {"trigger": trigger, "action": action}
	clause.merge(fields, true)
	return clause


static func _add_event_series(result: Array[Dictionary], trigger: StringName, rows: Array) -> void:
	for row in rows:
		_add(result, row[0], [_clause(trigger, row[1], row[2])])


static func _add_interval_series(result: Array[Dictionary], trigger: StringName, interval: float, rows: Array) -> void:
	for row in rows:
		var fields: Dictionary = row[2].duplicate(true)
		fields["interval"] = interval
		_add(result, row[0], [_clause(trigger, row[1], fields)])


static func _add_limited_series(result: Array[Dictionary], trigger: StringName, limit: int, rows: Array) -> void:
	for row in rows:
		var fields: Dictionary = row[2].duplicate(true)
		fields["max_triggers"] = limit
		_add(result, row[0], [_clause(trigger, row[1], fields)])


static func _add_window_series(result: Array[Dictionary], trigger: StringName, interval: float, maximum: float, rows: Array) -> void:
	for row in rows:
		var fields: Dictionary = row[2].duplicate(true)
		fields["interval"] = interval
		fields["max_metric"] = maximum
		_add(result, row[0], [_clause(trigger, row[1], fields)])
