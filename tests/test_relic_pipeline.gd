extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var catalog := RelicCatalog.new()
	_check(catalog.definitions.size() == 26, "char1 should provide all 26 relics")
	for index in catalog.definitions.size():
		var definition: Dictionary = catalog.definitions[index]
		_check(String(definition.id) == "relic_%03d" % (index + 1), "relic ids should remain stable")
		_check(definition.has("effect"), "%s should own its event response" % definition.id)

	var queue := EventQueue.new()
	var actions := ActionSystem.new()
	var relics := RelicSystem.new()
	root.add_child(queue)
	root.add_child(actions)
	root.add_child(relics)
	actions.configure(queue)
	relics.configure(queue, actions)
	for definition in catalog.definitions:
		relics.clear_all()
		actions.set_equipped(["action_001", "action_002", "action_014", "action_031"])
		actions.begin_run()
		relics.add_relic(definition)
		relics.begin_run()
		queue.push(&"run_started", {"stats": {"volume": 100.0, "mass": 100.0}, "action_counts": actions.action_counts()})
		queue.push(&"released", {})
		queue.push(&"collision", {"target_kind": &"obstacle", "target_volume": 50.0, "speed_lost": 10.0})
		queue.push(&"obstacle_destroyed", {"color_kind": &"red"})
		queue.push(&"obstacle_passed", {})
		queue.push(&"stat_changed", {"stat": &"volume", "before": 100.0, "after": 130.0, "delta": 30.0})
		queue.push(&"stat_changed", {"stat": &"mass", "before": 100.0, "after": 70.0, "delta": -30.0})
		queue.push(&"action_triggered", {"fire_events": [{"type": &"impulse", "data": {"direction": &"radial", "amount": 100.0}}]})
		queue.push(&"airtime_step", {"current": 0.5})
		queue.drain()
		_check(int(relics.trigger_counts().get(String(definition.id), 0)) > 0, "%s should react to its declared event" % definition.id)

	relics.clear_all()
	actions.set_equipped(["action_002"])
	actions.begin_run()
	relics.add_relic(catalog.by_id("relic_003"))
	relics.begin_run()
	queue.push(&"run_started", {"stats": {"volume": 100.0, "mass": 100.0}, "action_counts": actions.action_counts()})
	queue.push(&"stat_changed", {"stat": &"volume", "before": 100.0, "after": 130.0, "delta": 30.0})
	queue.drain()
	var mass_event: Dictionary = actions.actions()[0].effect.fire[0]
	_check(is_equal_approx(float(mass_event.data.amount), 45.0), "a relic should modify action values by pushing action_modify")
	_check(int(relics.trigger_counts().get("relic_003", 0)) == 1, "relic reactions should be observable as events")

	relics.clear_all()
	relics.add_relic(catalog.by_id("relic_001"))
	relics.begin_run()
	var stat_events: Array[Dictionary] = []
	queue.event_dispatching.connect(func(event: Dictionary) -> void:
		if event.type == &"stat_change" and String(event.data.get("source_relic_id", "")) == "relic_001":
			stat_events.push_back(event.duplicate(true))
	)
	queue.push(&"run_started", {"stats": {"volume": 100.0}, "action_counts": actions.action_counts()})
	queue.drain()
	_check(stat_events.size() == 1 and is_equal_approx(float(stat_events[0].data.amount), 50.0), "relic stat changes should use the same event queue")

	relics.clear_all()
	actions.set_equipped(["action_001"])
	actions.begin_run()
	relics.add_relic(catalog.by_id("relic_009"))
	relics.begin_run()
	queue.push(&"run_started", {"stats": {"volume": 100.0}, "action_counts": actions.action_counts()})
	queue.drain()
	_check(is_equal_approx(actions.actions()[0].cd, 1.94), "volume actions should reduce cooldown by three percent")

	relics.clear_all()
	actions.set_equipped(["action_001", "action_002"])
	actions.begin_run()
	actions.start_cooldowns()
	relics.add_relic(catalog.by_id("relic_014"))
	relics.begin_run()
	queue.push(&"run_started", {"stats": {"volume": 100.0, "mass": 100.0}, "action_counts": actions.action_counts()})
	queue.push(&"time_elapsed", {"delta": 0.5})
	queue.push(&"collision", {"target_kind": &"obstacle", "speed_lost": 10.0})
	queue.drain()
	var charged_elapsed: Array[float] = []
	for action in actions.actions():
		charged_elapsed.push_back(action.cooldown_elapsed)
	charged_elapsed.sort()
	_check(charged_elapsed == [0.5, 1.0], "the collision relic should charge exactly one random equipped action")
	_check("随机为一个动作充能" in String(catalog.by_id("relic_014").description), "the random charge relic should describe its actual target")
	actions.stop_cooldowns()

	relics.clear_all()
	actions.set_equipped(["action_026"])
	actions.begin_run()
	relics.add_relic(catalog.by_id("relic_013"))
	relics.begin_run()
	var bonus_impulses: Array[Dictionary] = []
	queue.event_dispatching.connect(func(event: Dictionary) -> void:
		if event.type == &"impulse" and String(event.data.get("source_relic_id", "")) == "relic_013":
			bonus_impulses.push_back(event.duplicate(true))
	)
	queue.push(&"run_started", {"stats": {"volume": 100.0}, "action_counts": actions.action_counts()})
	queue.push(&"collision", {"target_kind": &"platform"})
	queue.push(&"action_trigger", {"target": actions.actions()[0]})
	queue.drain()
	_check(bonus_impulses.is_empty(), "the next-action relic should ignore non-obstacle collisions")
	queue.push(&"collision", {"target_kind": &"obstacle"})
	queue.push(&"action_trigger", {"target": actions.actions()[0]})
	queue.drain()
	_check(bonus_impulses.size() == 1 and is_equal_approx(float(bonus_impulses[0].data.amount), 400.0), "the next action should receive its queued impulse bonus: %s" % str(bonus_impulses))

	var rng := RandomNumberGenerator.new()
	rng.seed = 9012
	_check(relics.choices(rng, 3, 2).size() == 3, "reward selection should still return three relics")

	relics.free()
	actions.free()
	queue.free()
	if failures.is_empty():
		print("RELIC_EVENT_PIPELINE_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
