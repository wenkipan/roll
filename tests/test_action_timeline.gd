extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var timeline := ActionTimeline.new()
	root.add_child(timeline)
	var actions := [
		{"id": "a", "lane": 0, "start_s": 1.0, "type": "accelerate"},
		{"id": "b", "lane": 1, "start_s": 2.0, "type": "accelerate"},
		{"id": "c", "lane": 0, "start_s": 3.0, "type": "accelerate"},
	]
	_check(timeline.set_actions(actions), "valid actions should be accepted")
	_check(timeline.move_action("a", 0, 1.4), "moving to a free slot should succeed")
	_check(is_equal_approx(float(timeline.actions_snapshot()[0].start_s), 1.0), "moves should snap to whole seconds")
	_check(not timeline.move_action("a", 0, 2.8), "moves should reject an occupied slot on the same lane")
	_check(timeline.move_action("a", 1, 3.2), "the other lane should accept the same time slot")

	var triggered: Array[String] = []
	timeline.action_triggered.connect(func(action: Dictionary) -> void: triggered.push_back(String(action.id)))
	timeline.begin_playback()
	timeline.advance(0.0, 2.1)
	_check(triggered == ["b"], "a long frame should trigger every due action once")
	timeline.advance(2.1, 3.1)
	_check(triggered == ["b", "c", "a"], "same-time actions should trigger in lane order")
	timeline.advance(3.1, 5.0)
	_check(triggered.size() == 3, "actions should not trigger twice")

	_check(timeline.set_actions([{"id": "zero", "lane": 0, "start_s": 0.0}]), "zero-second actions should be valid")
	timeline.begin_playback()
	_check(triggered.back() == "zero", "zero-second actions should trigger when playback begins")
	timeline.reset_playback()
	timeline.begin_playback()
	_check(triggered.count("zero") == 2, "reset should make actions available on the next roll")

	timeline.queue_free()
	if failures.is_empty():
		print("ACTION_TIMELINE_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
