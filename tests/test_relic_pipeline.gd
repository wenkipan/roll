extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var catalog := RelicCatalog.new()
	_check(catalog.definitions.size() == 22, "catalog should expose exactly relic.csv rows 1-22")
	_check(catalog.definitions[0].row == 1, "first definition should preserve source row")
	_check(catalog.definitions[21].row == 22, "last definition should preserve source row")
	_check(catalog.definitions[6].effect == "multiply_velocity", "row 7 should multiply current speed")
	_check(is_equal_approx(float(catalog.definitions[6].value), 1.05), "row 7 speed factor should be 105%")
	_check(catalog.definitions[21].stateful_airborne, "row 22 should be active only while airborne")
	var expected_rows := [
		["run_started", "volume"],
		["run_started", "friction"],
		["run_started", "elasticity"],
		["run_started", "mass"],
		["distance_step", "volume"],
		["distance_step", "elasticity"],
		["distance_step", ""],
		["rotation_step", "volume"],
		["rotation_step", "friction"],
		["rotation_step", "elasticity"],
		["rotation_step", ""],
		["airtime_step", "volume"],
		["airtime_step", "friction"],
		["airtime_step", "elasticity"],
		["volume", "friction"],
		["volume", "elasticity"],
		["volume", "mass"],
		["elasticity", "mass"],
		["physical_angular_speed", "friction"],
		["physical_angular_speed", "mass"],
		["physical_angular_speed", "elasticity"],
		["airborne", "angular_speed"],
	]
	for index in expected_rows.size():
		var definition: Dictionary = catalog.definitions[index]
		var actual_source := "airborne" if definition.get("stateful_airborne", false) else String(definition.get("source", definition.get("hook", "")))
		_check(actual_source == expected_rows[index][0], "row %d should use the expected hook/source" % (index + 1))
		_check(String(definition.get("target", "")) == expected_rows[index][1], "row %d should affect the expected target" % (index + 1))

	var root_node := Node.new()
	root.add_child(root_node)
	var bus := HookBus.new()
	var queue := EffectQueue.new()
	var relics := RelicSystem.new()
	root_node.add_child(bus)
	root_node.add_child(queue)
	root_node.add_child(relics)
	relics.configure(bus, queue)

	relics.add_relic(catalog.definitions[4])
	relics.add_relic(catalog.definitions[6])
	bus.publish(&"distance_step", {"steps": 3}, {"volume": 100.0})
	var applied: Array[Dictionary] = []
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 2, "two distance relics should enqueue two effects")
	_check(is_equal_approx(float(applied[0].amount), 0.15), "three meters should aggregate three 5% volume triggers")
	_check(is_equal_approx(float(applied[1].factor), pow(1.05, 3)), "three meters should multiply current speed by 105% three times")

	relics.clear_all()
	applied.clear()
	var provider := relics.add_relic(catalog.definitions[14])
	relics.begin_run()
	bus.publish(&"run_started", {}, {"volume": 100.0})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1, "100 volume should activate one provider band")
	_check(applied[0].source_instance_id == provider.instance_id, "provider effect should preserve its relic source")
	_check(is_equal_approx(float(applied[0].amount), 0.05), "first volume band should provide 5% friction")
	applied.clear()
	bus.publish(&"stats_changed", {}, {"volume": 250.0})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1 and is_equal_approx(float(applied[0].amount), 0.05), "moving from one to two bands should enqueue only the delta")

	relics.clear_all()
	applied.clear()
	relics.add_relic(catalog.definitions[18])
	relics.begin_run()
	bus.publish(&"motion_sample", {}, {"physical_angular_speed": TAU * 2.2})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1 and is_equal_approx(float(applied[0].amount), 0.10), "two turns per second should provide two friction bands")
	applied.clear()
	bus.publish(&"motion_sample", {}, {"physical_angular_speed": TAU * 0.4})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1 and is_equal_approx(float(applied[0].amount), -0.10), "live angular provider should remove bands when angular speed falls")

	relics.clear_all()
	applied.clear()
	relics.add_relic(catalog.definitions[21])
	bus.publish(&"airborne_started", {}, {})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1 and is_equal_approx(float(applied[0].amount), 0.15), "airborne relic should add 15% angular speed on takeoff")
	applied.clear()
	bus.publish(&"airborne_ended", {}, {})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1 and is_equal_approx(float(applied[0].amount), -0.15), "airborne relic should remove its angular speed on landing")

	root_node.queue_free()
	if failures.is_empty():
		print("RELIC_PIPELINE_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
