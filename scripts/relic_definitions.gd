class_name RelicDefinitions
extends RefCounted


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	_add(result, "质量+30", [_clause(&"run_start", &"modify_stat", {"target": &"mass", "amount": 30.0})])
	_add(result, "摩擦-0.3", [_clause(&"run_start", &"modify_stat", {"target": &"friction", "amount": -0.3})])
	_add(result, "弹性+0.4", [_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": 0.4})])
	_add(result, "弹性-0.4", [_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": -0.4})])
	_add(result, "蛋壳阈值+30", [_clause(&"run_start", &"modify_stat", {"target": &"shell_threshold", "amount": 30.0})])
	_add(result, "生命上限+1", [_clause(&"run_start", &"modify_stat", {"target": &"max_health", "amount": 1.0})])
	_add(result, "弹性+0.4、摩擦-0.1", [
		_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": 0.4}),
		_clause(&"run_start", &"modify_stat", {"target": &"friction", "amount": -0.1}),
	])
	_add(result, "摩擦+0.2、弹性-0.15", [
		_clause(&"run_start", &"modify_stat", {"target": &"friction", "amount": 0.2}),
		_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": -0.15}),
	])
	_add(result, "质量+30、弹性-0.2", [
		_clause(&"run_start", &"modify_stat", {"target": &"mass", "amount": 30.0}),
		_clause(&"run_start", &"modify_stat", {"target": &"elasticity", "amount": -0.2}),
	])
	_add(result, "质量+25、摩擦-0.15", [
		_clause(&"run_start", &"modify_stat", {"target": &"mass", "amount": 25.0}),
		_clause(&"run_start", &"modify_stat", {"target": &"friction", "amount": -0.15}),
	])
	_add(result, "速度+10%、蛋壳阈值-50", [
		_clause(&"release", &"multiply_speed", {"factor": 1.1}),
		_clause(&"run_start", &"modify_stat", {"target": &"shell_threshold", "amount": -50.0}),
	])
	_add(result, "在第3秒时起跳（垂直冲量120）", [_clause(&"elapsed", &"apply_impulse", {"direction": &"up", "amount": 120.0, "at": 3.0})])
	_add(result, "在第6秒时加速（径向冲量100）", [_clause(&"elapsed", &"apply_impulse", {"direction": &"radial", "amount": 100.0, "at": 6.0})])
	_add_event_series(result, &"egg_collision", [
		["碰撞时获得径向冲量+30", &"apply_impulse", {"direction": &"radial", "amount": 30.0}],
		["碰撞时摩擦-0.03", &"modify_stat", {"target": &"friction", "amount": -0.03}],
		["碰撞时蛋壳阈值+50", &"modify_stat", {"target": &"shell_threshold", "amount": 50.0}],
		["碰撞时获得径向冲量+45", &"apply_impulse", {"direction": &"radial", "amount": 45.0}],
		["碰撞时获得垂直冲量+45", &"apply_impulse", {"direction": &"up", "amount": 45.0}],
		["碰撞时弹性+0.1", &"modify_stat", {"target": &"elasticity", "amount": 0.1}],
		["碰撞时质量+8", &"modify_stat", {"target": &"mass", "amount": 8.0}],
	])
	_add(result, "碰撞平台时蛋壳阈值+80", [_clause(&"egg_collision", &"modify_stat", {"target": &"shell_threshold", "amount": 80.0, "target_kind": &"platform"})])
	_add_event_series(result, &"obstacle_destroyed", [
		["毁坏障碍物时加速（径向冲量+60）", &"apply_impulse", {"direction": &"radial", "amount": 60.0}],
		["毁坏障碍物时速度+80", &"add_speed", {"amount": 80.0}],
		["毁坏障碍物时弹性+0.08", &"modify_stat", {"target": &"elasticity", "amount": 0.08}],
		["毁坏障碍物时弹性-0.08", &"modify_stat", {"target": &"elasticity", "amount": -0.08}],
		["毁坏障碍物时质量+10", &"modify_stat", {"target": &"mass", "amount": 10.0}],
		["毁坏障碍物时蛋壳阈值+80", &"modify_stat", {"target": &"shell_threshold", "amount": 80.0}],
	])
	_add_interval_series(result, &"distance", 10.0, [
		["每滚动10米加速（径向冲量+40）", &"apply_impulse", {"direction": &"radial", "amount": 40.0}],
	])
	_add_interval_series(result, &"distance", 20.0, [
		["每滚动20米起跳（垂直冲量+35）", &"apply_impulse", {"direction": &"up", "amount": 35.0}],
	])
	_add_interval_series(result, &"distance", 10.0, [
		["每滚动10米弹性+0.06", &"modify_stat", {"target": &"elasticity", "amount": 0.06}],
		["每滚动10米弹性-0.06", &"modify_stat", {"target": &"elasticity", "amount": -0.06}],
		["每滚动10米质量+8", &"modify_stat", {"target": &"mass", "amount": 8.0}],
		["每滚动10米蛋壳阈值+60", &"modify_stat", {"target": &"shell_threshold", "amount": 60.0}],
	])
	_add_interval_series(result, &"rotation", 2.0, [
		["每旋转2圈获得径向冲量+40", &"apply_impulse", {"direction": &"radial", "amount": 40.0}],
		["每旋转2圈获得垂直冲量+35", &"apply_impulse", {"direction": &"up", "amount": 35.0}],
		["每旋转2圈弹性+0.06", &"modify_stat", {"target": &"elasticity", "amount": 0.06}],
		["每旋转2圈弹性-0.06", &"modify_stat", {"target": &"elasticity", "amount": -0.06}],
		["每旋转2圈质量+8", &"modify_stat", {"target": &"mass", "amount": 8.0}],
		["每旋转2圈蛋壳阈值+20", &"modify_stat", {"target": &"shell_threshold", "amount": 20.0}],
	])
	_add_limited_series(result, &"egg_collision", 3, [
		["前3次碰撞时每次获得径向冲量+150", &"apply_impulse", {"direction": &"radial", "amount": 150.0}],
		["前3次碰撞时每次获得垂直冲量+120", &"apply_impulse", {"direction": &"up", "amount": 120.0}],
		["前3次碰撞时每次获得质量+40", &"modify_stat", {"target": &"mass", "amount": 40.0}],
		["前3次碰撞时每次蛋壳阈值+400", &"modify_stat", {"target": &"shell_threshold", "amount": 400.0}],
		["前3次碰撞时每次弹性+0.3", &"modify_stat", {"target": &"elasticity", "amount": 0.3}],
	])
	_add_limited_series(result, &"obstacle_destroyed", 3, [
		["毁坏前3个障碍物时每个获得径向冲量+150", &"apply_impulse", {"direction": &"radial", "amount": 150.0}],
		["毁坏前3个障碍物时每个获得垂直冲量+120", &"apply_impulse", {"direction": &"up", "amount": 120.0}],
		["毁坏前3个障碍物时每个获得质量+40", &"modify_stat", {"target": &"mass", "amount": 40.0}],
		["毁坏前3个障碍物时每个蛋壳阈值+400", &"modify_stat", {"target": &"shell_threshold", "amount": 400.0}],
		["毁坏前3个障碍物时每个弹性+0.3", &"modify_stat", {"target": &"elasticity", "amount": 0.3}],
	])
	_add_window_series(result, &"distance", 10.0, 30.0, [
		["滚动前30米：每10米获得径向冲量+150", &"apply_impulse", {"direction": &"radial", "amount": 150.0}],
		["滚动前30米：每10米获得垂直冲量+120", &"apply_impulse", {"direction": &"up", "amount": 120.0}],
		["滚动前30米：每10米获得质量+40", &"modify_stat", {"target": &"mass", "amount": 40.0}],
		["滚动前30米：每10米蛋壳阈值+400", &"modify_stat", {"target": &"shell_threshold", "amount": 400.0}],
		["滚动前30米：每10米弹性+0.3", &"modify_stat", {"target": &"elasticity", "amount": 0.3}],
	])
	_add_window_series(result, &"rotation", 2.0, 6.0, [
		["前6圈内每旋转2圈获得径向冲量+150", &"apply_impulse", {"direction": &"radial", "amount": 150.0}],
		["前6圈内每旋转2圈获得垂直冲量+120", &"apply_impulse", {"direction": &"up", "amount": 120.0}],
		["前6圈内每旋转2圈获得质量+40", &"modify_stat", {"target": &"mass", "amount": 40.0}],
		["前6圈内每旋转2圈蛋壳阈值+400", &"modify_stat", {"target": &"shell_threshold", "amount": 400.0}],
		["前6圈内每旋转2圈弹性+0.3", &"modify_stat", {"target": &"elasticity", "amount": 0.3}],
	])
	_add_interval_series(result, &"airtime", 2.0, [
		["每滞空2秒获得水平径向冲量+80", &"apply_impulse", {"direction": &"radial", "amount": 80.0}],
	])
	_add_interval_series(result, &"airtime", 1.0, [
		["每滞空1秒弹性+0.1", &"modify_stat", {"target": &"elasticity", "amount": 0.1}],
		["每滞空1秒弹性-0.1", &"modify_stat", {"target": &"elasticity", "amount": -0.1}],
		["每滞空1秒质量+12", &"modify_stat", {"target": &"mass", "amount": 12.0}],
		["每滞空1秒蛋壳阈值+100", &"modify_stat", {"target": &"shell_threshold", "amount": 100.0}],
	])
	_add_event_series(result, &"active_impulse", [
		["每次主动施加冲量（起跳/加速等）时质量+20", &"modify_stat", {"target": &"mass", "amount": 20.0}],
		["每次主动施加冲量时蛋壳阈值+100", &"modify_stat", {"target": &"shell_threshold", "amount": 100.0}],
	])
	_add_interval_series(result, &"stat_increased", 50.0, [
		["质量每累计增加50自动起跳（垂直冲量80）", &"apply_impulse", {"direction": &"up", "amount": 80.0, "stat": &"mass"}],
		["质量每累计增加50获得径向冲量80", &"apply_impulse", {"direction": &"radial", "amount": 80.0, "stat": &"mass"}],
	])
	_add(result, "碰撞时，毁坏低于蛋壳阈值的障碍物", [_clause(&"egg_collision", &"destroy_below_shell", {"target_kind": &"obstacle"})])
	_add(result, "每50质量，蛋壳阈值提升50", [_clause(&"run_start", &"enable_modifier", {"modifier": &"shell_from_mass", "interval": 50.0, "amount": 50.0})])
	_add(result, "每3速度，蛋壳阈值提升30", [_clause(&"run_start", &"enable_modifier", {"modifier": &"shell_from_speed", "interval": 3.0, "amount": 30.0})])
	_add(result, "碰撞时，障碍物额外受到100冲量", [_clause(&"egg_collision", &"obstacle_impulse", {"component": &"normal", "amount": 100.0, "target_kind": &"obstacle"})])
	_add(result, "撞击时，障碍物受到的切向冲量翻倍", [_clause(&"egg_collision", &"obstacle_impulse", {"component": &"tangent", "factor": 2.0, "target_kind": &"obstacle"})])
	_add(result, "每有50质量，受到的垂直冲量+30", [_clause(&"run_start", &"enable_modifier", {"modifier": &"up_impulse_from_mass", "interval": 50.0, "amount": 30.0})])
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
