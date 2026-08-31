extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_queue_order()
	_test_loadout()
	_test_sequential_playback()
	_test_action_changes()
	if failures.is_empty():
		print("EVENT_ACTION_SYSTEM_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _test_queue_order() -> void:
	var queue := EventQueue.new()
	root.add_child(queue)
	var order: Array[String] = []
	queue.event_dispatching.connect(func(event: Dictionary) -> void:
		order.push_back(String(event.type) + "1")
		if event.type == &"root":
			queue.push(&"child")
	)
	queue.event_dispatching.connect(func(event: Dictionary) -> void:
		order.push_back(String(event.type) + "2")
	)
	queue.push(&"root")
	queue.drain()
	_check(order == ["root1", "root2", "child1", "child2"], "new events wait until the current event reaches every listener")
	queue.free()


func _test_loadout() -> void:
	var queue := EventQueue.new()
	var actions := ActionSystem.new()
	root.add_child(queue)
	root.add_child(actions)
	actions.configure(queue)
	_check(actions.catalog.definitions.size() == 33, "char1 should provide all 33 actions")
	var initial := actions.loadout_snapshot()
	_check(initial.lanes[0].is_empty() and initial.lanes[1].is_empty(), "a new game should start with an empty action grid")
	_check(initial.backpack.is_empty(), "a new game should start with an empty action backpack")

	var first_copy := actions.add_to_backpack(actions.catalog.by_id("action_001"))
	var second_copy := actions.add_to_backpack(actions.catalog.by_id("action_001"))
	_check(String(first_copy.instance_id) != String(second_copy.instance_id), "duplicate actions should receive independent instance ids")
	_check(actions.move_instance(String(first_copy.instance_id), 0, 0), "an action should occupy its selected grid slots")
	_check(not actions.move_instance(String(second_copy.instance_id), 0, 1), "overlapping grid slots should be rejected")
	_check(actions.loadout_snapshot().backpack.size() == 1, "a rejected move should leave the action in the backpack")
	_check(actions.move_instance(String(second_copy.instance_id), 0, 4), "actions may leave empty slots between them")
	_check(int(actions.loadout_snapshot().lanes[0][1].start_slot) == 4, "the grid should preserve an explicit start slot")
	_check(actions.move_instance(String(first_copy.instance_id), ActionSystem.BACKPACK_LANE, 0), "a scheduled action should move back into the backpack")
	actions.free()
	queue.free()


func _test_sequential_playback() -> void:
	var queue := EventQueue.new()
	var actions := ActionSystem.new()
	root.add_child(queue)
	root.add_child(actions)
	actions.configure(queue)
	_check(actions.set_equipped(["action_001", "action_002", "action_007", "action_015"]), "the test schedule should fit in two lanes")
	actions.begin_run()
	actions.start_playback()
	queue.push(&"run_started", {"stats": {"volume": 100.0}, "action_counts": actions.action_counts()})
	var triggered: Array[String] = []
	queue.event_dispatching.connect(func(event: Dictionary) -> void:
		if event.type == &"action_triggered":
			triggered.push_back(String(actions.snapshot_for(event.data.action).id))
	)
	queue.push(&"time_elapsed", {"delta": 1.9})
	queue.drain()
	_check(triggered.is_empty(), "the first actions should wait for their cooldown")
	queue.push(&"time_elapsed", {"delta": 0.1})
	queue.drain()
	_check(triggered == ["action_001", "action_002"], "both lanes should fire their first action after two seconds")
	queue.push(&"time_elapsed", {"delta": 2.0})
	queue.drain()
	_check(triggered == ["action_001", "action_002", "action_015"], "the second lane should finish independently at four seconds")
	queue.push(&"time_elapsed", {"delta": 1.0})
	queue.drain()
	_check(triggered == ["action_001", "action_002", "action_015", "action_007"], "the second action on a lane should wait for the first before cooling")
	queue.push(&"time_elapsed", {"delta": 20.0})
	queue.drain()
	_check(triggered.size() == 4, "completed lanes must not loop during the same run")

	actions.begin_run()
	actions.start_playback()
	queue.push(&"time_elapsed", {"delta": 2.0})
	queue.drain()
	_check(triggered.count("action_001") == 2, "a new run should reset the sequence")

	actions.stop_playback()
	actions.set_equipped([])
	var delayed := actions.add_to_backpack(actions.catalog.by_id("action_001"))
	actions.move_instance(String(delayed.instance_id), 0, 3)
	actions.begin_run()
	actions.start_playback()
	var before_delayed := triggered.size()
	queue.push(&"time_elapsed", {"delta": 4.9})
	queue.drain()
	_check(triggered.size() == before_delayed, "empty grid slots should delay an action without starting its cooldown")
	queue.push(&"time_elapsed", {"delta": 0.11})
	queue.drain()
	_check(triggered.size() == before_delayed + 1, "an action should fire at the end of its occupied slots")
	queue.push(&"time_elapsed", {"delta": 1.0})
	queue.drain()
	_check(not actions.is_running() and is_equal_approx(actions.playback_time(), 6.0), "the two-row grid should stop after six seconds")
	actions.free()
	queue.free()


func _test_action_changes() -> void:
	var queue := EventQueue.new()
	var actions := ActionSystem.new()
	root.add_child(queue)
	root.add_child(actions)
	actions.configure(queue)
	actions.set_equipped(["action_001"])
	actions.begin_run()
	actions.start_playback()
	queue.push(&"run_started", {"stats": {"volume": 100.0}, "action_counts": actions.action_counts()})
	queue.drain()
	var fired: Array[Dictionary] = []
	queue.event_dispatching.connect(func(event: Dictionary) -> void:
		if event.type == &"stat_change":
			fired.push_back(event.duplicate(true))
	)
	queue.push(&"time_elapsed", {"delta": 1.5})
	queue.drain()
	_check(fired.is_empty(), "an action should wait for its cooldown")
	var action := actions.actions()[0]
	queue.push(&"action_modify", {"target": action, "field": &"cd", "operation": &"set", "value": 1.0})
	queue.drain()
	_check(fired.size() == 1, "shortening the active cooldown should fire it immediately when ready")
	_check(is_equal_approx(float(fired[0].data.amount), 30.0), "the action should push its copied effect")

	fired.clear()
	actions.stop_playback()
	_check(actions.set_equipped(["action_006"]), "the listener test action should fit the empty schedule")
	actions.begin_run()
	actions.start_playback()
	var growing_action := actions.actions()[0]
	queue.push(&"run_started", {"stats": {"volume": 100.0}, "action_counts": actions.action_counts()})
	queue.push(&"obstacle_destroyed", {})
	queue.drain()
	queue.push(&"time_elapsed", {"delta": 4.0})
	queue.drain()
	for event in fired:
		if event.data.get("source_action") == growing_action:
			_check(is_equal_approx(float(event.data.amount), 45.0), "an action should modify itself through a queued event")
	actions.free()
	queue.free()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
