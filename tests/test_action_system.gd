extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_queue_order()
	_test_loadout()
	_test_recurring_cooldowns()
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
	_check(initial.slots.size() == 5, "the action bar should expose exactly five slots")
	_check(initial.slots.all(func(entry: Dictionary) -> bool: return entry.is_empty()), "a new game should start with five empty action slots")
	_check(initial.backpack.is_empty(), "a new game should start with an empty action backpack")

	var first_copy := actions.add_to_backpack(actions.catalog.by_id("action_001"))
	var second_copy := actions.add_to_backpack(actions.catalog.by_id("action_001"))
	_check(String(first_copy.instance_id) != String(second_copy.instance_id), "duplicate actions should receive independent instance ids")
	_check(actions.move_instance(String(first_copy.instance_id), 0), "an action should move from the backpack into a slot")
	_check(actions.move_instance(String(second_copy.instance_id), 4), "actions should allow empty slots between them")
	var placed := actions.loadout_snapshot()
	_check(String(placed.slots[0].instance_id) == String(first_copy.instance_id), "the first action should keep its selected slot")
	_check(String(placed.slots[4].instance_id) == String(second_copy.instance_id), "the second action should keep its selected slot")
	_check(actions.move_instance(String(first_copy.instance_id), 4), "dropping an equipped action onto another should swap them")
	var swapped := actions.loadout_snapshot()
	_check(String(swapped.slots[0].instance_id) == String(second_copy.instance_id), "slot swaps should preserve the displaced action")
	_check(String(swapped.slots[4].instance_id) == String(first_copy.instance_id), "slot swaps should move the dragged action")
	_check(actions.move_instance(String(first_copy.instance_id), ActionSystem.BACKPACK_SLOT), "an equipped action should move back into the backpack")
	_check(not actions.set_equipped(["action_001", "action_002", "action_003", "action_004", "action_005", "action_006"]), "the action bar should reject more than five equipped actions")
	actions.free()
	queue.free()


func _test_recurring_cooldowns() -> void:
	var queue := EventQueue.new()
	var actions := ActionSystem.new()
	root.add_child(queue)
	root.add_child(actions)
	actions.configure(queue)
	_check(actions.set_equipped(["action_001", "action_002", "action_007"]), "three actions should fit in the five-slot bar")
	actions.begin_run()
	actions.start_cooldowns()
	queue.push(&"run_started", {"stats": {"volume": 100.0}, "action_counts": actions.action_counts()})
	var triggered: Array[String] = []
	queue.event_dispatching.connect(func(event: Dictionary) -> void:
		if event.type == &"action_triggered":
			triggered.push_back(String(actions.snapshot_for(event.data.action).id))
	)
	queue.push(&"time_elapsed", {"delta": 1.9})
	queue.drain()
	_check(triggered.is_empty(), "actions should wait for their own cooldowns")
	queue.push(&"time_elapsed", {"delta": 0.1})
	queue.drain()
	_check(triggered == ["action_001", "action_002"], "simultaneous cooldowns should trigger from left to right")
	queue.push(&"time_elapsed", {"delta": 1.0})
	queue.drain()
	_check(triggered == ["action_001", "action_002", "action_007"], "each equipped action should cool down independently")
	queue.push(&"time_elapsed", {"delta": 3.0})
	queue.drain()
	_check(triggered == ["action_001", "action_002", "action_007", "action_001", "action_002", "action_001", "action_002", "action_007"], "actions should automatically repeat for every completed cooldown")
	_check(actions.is_running(), "automatic cooldowns should continue until the roll ends")

	var first := actions.actions()[0]
	var before_manual := triggered.size()
	var elapsed_before := first.cooldown_elapsed
	queue.push(&"action_trigger", {"target": first})
	queue.drain()
	_check(triggered.size() == before_manual + 1, "an immediate trigger should still fire the selected action")
	_check(is_equal_approx(first.cooldown_elapsed, elapsed_before), "an immediate trigger should not reset the natural cooldown")

	actions.stop_cooldowns()
	var before_stop := triggered.size()
	queue.push(&"time_elapsed", {"delta": 10.0})
	queue.drain()
	_check(triggered.size() == before_stop, "cooldowns should stop when the roll ends")
	var before_reset := triggered.count("action_001")
	actions.begin_run()
	actions.start_cooldowns()
	queue.push(&"time_elapsed", {"delta": 2.0})
	queue.drain()
	_check(triggered.count("action_001") == before_reset + 1, "a new shot should reset every action cooldown")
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
	actions.start_cooldowns()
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
	_check(fired.size() == 1, "shortening an active cooldown should fire it immediately when ready")
	_check(is_equal_approx(action.cooldown_elapsed, 0.5), "shortening a cooldown should preserve overflow for the next cycle")
	_check(is_equal_approx(float(fired[0].data.amount), 30.0), "the action should push its copied effect")

	fired.clear()
	actions.stop_cooldowns()
	_check(actions.set_equipped(["action_006"]), "the listener test action should fit the empty bar")
	actions.begin_run()
	actions.start_cooldowns()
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
