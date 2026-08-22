extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var catalog := RelicCatalog.new()
	_check(catalog.definitions.size() == 25, "catalog should expose exactly relic.csv rows 2-26")
	_check(catalog.definitions[0].row == 2, "first definition should preserve source row 2")
	_check(catalog.definitions[24].row == 26, "last definition should preserve source row 26")
	_check(catalog.definitions[0].description == "体积+25%", "row 2 should not use the CSV header as its description")
	_check(catalog.definitions[0].rarity == "common", "catalog should preserve CSV rarity")
	_check(catalog.definitions[9].effect == "multiply_velocity", "row 11 should multiply current speed")
	_check(is_equal_approx(float(catalog.definitions[9].value), 1.20), "row 11 speed factor should be 120%")
	_check(catalog.definitions[17].requires_grounded, "row 19 should require ground contact")
	_check(catalog.definitions[24].stateful_airborne, "row 26 should be active only while airborne")
	var expected_rows := [
		["run_started", "volume"],
		["run_started", "friction"],
		["run_started", "elasticity"],
		["run_started", "mass"],
		["airtime_step", "volume"],
		["airtime_step", "friction"],
		["airtime_step", "elasticity"],
		["distance_step", "volume"],
		["distance_step", "elasticity"],
		["distance_step", ""],
		["rotation_step", "volume"],
		["rotation_step", "friction"],
		["rotation_step", "elasticity"],
		["rotation_step", ""],
		["volume", "friction"],
		["volume", "elasticity"],
		["volume", "mass"],
		["three_second_step", ""],
		["three_second_step", ""],
		["three_second_step", ""],
		["elasticity", "mass"],
		["physical_angular_speed", "friction"],
		["physical_angular_speed", "mass"],
		["physical_angular_speed", "elasticity"],
		["airborne", "angular_speed"],
	]
	var expected_values := [
		0.25, 0.25, 0.50, 0.50,
		0.10, 0.20, 0.20,
		0.10, 0.20, 1.20,
		0.10, 0.20, 0.20, 1.10,
		0.15, 0.15, 0.10,
		420.0, 1.10, 1.10,
		0.05, 0.15, 0.10, 0.15, 0.15,
	]
	for index in expected_rows.size():
		var definition: Dictionary = catalog.definitions[index]
		var actual_source := "airborne" if definition.get("stateful_airborne", false) else String(definition.get("source", definition.get("hook", "")))
		_check(actual_source == expected_rows[index][0], "row %d should use the expected hook/source" % (index + 2))
		_check(String(definition.get("target", "")) == expected_rows[index][1], "row %d should affect the expected target" % (index + 2))
		_check(is_equal_approx(float(definition.value), expected_values[index]), "row %d should use the CSV's configured amount" % (index + 2))

	var root_node := Node.new()
	root.add_child(root_node)
	var bus := HookBus.new()
	var queue := EffectQueue.new()
	var relics := RelicSystem.new()
	root_node.add_child(bus)
	root_node.add_child(queue)
	root_node.add_child(relics)
	relics.configure(bus, queue)

	relics.add_relic(catalog.definitions[7])
	relics.add_relic(catalog.definitions[9])
	bus.publish(&"distance_step", {"steps": 3}, {"volume": 100.0})
	var applied: Array[Dictionary] = []
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 2, "two distance relics should enqueue two effects")
	_check(is_equal_approx(float(applied[0].amount), 0.30), "three meters should aggregate three 10% volume triggers")
	_check(is_equal_approx(float(applied[1].factor), pow(1.20, 3)), "three meters should multiply current speed by 120% three times")

	relics.clear_all()
	applied.clear()
	var provider := relics.add_relic(catalog.definitions[14])
	relics.begin_run()
	bus.publish(&"run_started", {}, {"volume": 100.0})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1, "100 volume should activate one provider band")
	_check(applied[0].source_instance_id == provider.instance_id, "provider effect should preserve its relic source")
	_check(is_equal_approx(float(applied[0].amount), 0.15), "first volume band should provide 15% friction")
	applied.clear()
	bus.publish(&"stats_changed", {}, {"volume": 250.0})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1 and is_equal_approx(float(applied[0].amount), 0.15), "moving from one to two bands should enqueue only the delta")

	relics.clear_all()
	applied.clear()
	relics.add_relic(catalog.definitions[21])
	relics.begin_run()
	bus.publish(&"motion_sample", {}, {"physical_angular_speed": TAU * 2.2})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1 and is_equal_approx(float(applied[0].amount), 0.30), "two turns per second should provide two friction bands")
	applied.clear()
	bus.publish(&"motion_sample", {}, {"physical_angular_speed": TAU * 0.4})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1 and is_equal_approx(float(applied[0].amount), -0.30), "live angular provider should remove bands when angular speed falls")

	relics.clear_all()
	applied.clear()
	relics.add_relic(catalog.definitions[17])
	relics.add_relic(catalog.definitions[18])
	relics.add_relic(catalog.definitions[19])
	bus.publish(&"three_second_step", {"steps": 2}, {"grounded": false})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 2, "airborne timer tick should skip only the grounded jump")
	_check(applied[0].effect == "multiply_velocity" and is_equal_approx(float(applied[0].factor), 1.21), "two timer steps should multiply speed twice")
	_check(applied[1].effect == "multiply_angular_velocity" and is_equal_approx(float(applied[1].factor), 1.21), "two timer steps should multiply angular speed twice")
	applied.clear()
	bus.publish(&"three_second_step", {"steps": 2}, {"grounded": true})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 3, "grounded timer tick should trigger all three timer relics")
	_check(applied[0].effect == "jump" and is_equal_approx(float(applied[0].amount), 840.0), "two grounded timer steps should aggregate jump strength")

	relics.clear_all()
	applied.clear()
	relics.add_relic(catalog.definitions[24])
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
