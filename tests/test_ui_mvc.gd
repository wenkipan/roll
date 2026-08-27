extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame

	var state := game.game_state as GameState
	var hud := game.hud as GameHUD
	_check(state != null, "main scene should own the game state model")
	_check(hud != null, "main scene should instantiate the HUD view")
	var sidebar := hud.get_node("Root/Sidebar") as Control
	var metrics_panel := hud.get_node("Root/MetricsPanel") as Control
	var timeline_panel := hud.get_node("Root/TimelinePanel") as Control
	_check(is_equal_approx(sidebar.size.x, 244.0), "sidebar width should come from the HUD scene")
	_check(not sidebar.get_global_rect().intersects(metrics_panel.get_global_rect()), "sidebar and metrics bar should not overlap")
	_check(not timeline_panel.get_global_rect().intersects(metrics_panel.get_global_rect()), "timeline and metrics bar should not overlap")
	_check(sidebar.mouse_filter == Control.MOUSE_FILTER_STOP, "sidebar should consume pointer input before gameplay")
	_check(metrics_panel.mouse_filter == Control.MOUSE_FILTER_STOP, "metrics panel should consume pointer input before gameplay")
	_check(timeline_panel.mouse_filter == Control.MOUSE_FILTER_STOP, "timeline should consume pointer input before gameplay")
	_check(game.action_timeline.actions_snapshot().size() == 4, "the first timeline should contain actions at one through four seconds")
	var timeline_view := hud._timeline_view as ActionTimelineView
	var first_action: Dictionary = game.action_timeline.actions_snapshot()[0]
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = timeline_view._action_rect(first_action).get_center()
	timeline_view._gui_input(press)
	var drag := InputEventMouseMotion.new()
	drag.position = Vector2(
		timeline_view._x_for_time(5.0) + timeline_view._pixels_per_second() * 0.5,
		timeline_view._lane_rect(0).get_center().y
	)
	timeline_view._gui_input(drag)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = drag.position
	timeline_view._gui_input(release)
	var moved_start := -1.0
	for action in game.action_timeline.actions_snapshot():
		if String(action.id) == String(first_action.id):
			moved_start = float(action.start_s)
	_check(is_equal_approx(moved_start, 5.0), "dragging should move and snap an action to a free whole-second slot")

	var ui_click := InputEventMouseButton.new()
	ui_click.position = Vector2(100.0, 200.0)
	ui_click.global_position = ui_click.position
	ui_click.button_index = MOUSE_BUTTON_LEFT
	ui_click.pressed = true
	root.push_input(ui_click, true)
	await process_frame
	_check(state.phase == GameState.Phase.PLACEMENT, "UI should consume clicks before they reach gameplay input")

	state.set_phase(GameState.Phase.ROLLING)
	_check(hud._phase_label.text == "滚动", "phase signal should update the HUD")
	var metrics_event_count := {"value": 0}
	state.metrics_changed.connect(func(_snapshot: Dictionary) -> void: metrics_event_count.value += 1)
	var metrics := {
		"distance_m": 12.5,
		"speed_mps": 3.25,
		"angular_turns": 1.5,
		"stats": {
			"volume": 125.0,
			"friction": 40.0,
			"elasticity": 60.0,
			"mass": 125.0,
			"impact_damage": 195.0,
		},
		"settle_ratio": 0.5,
	}
	state.update_metrics(metrics)
	state.update_metrics(metrics)
	_check(hud._distance_label.text == "距离\n12.5 m", "metric signal should update distance text")
	_check(hud._settle_bar.visible and is_equal_approx(hud._settle_bar.value, 50.0), "metric signal should update settle progress")
	_check(metrics_event_count.value == 1, "unchanged metrics should not be republished")

	var definition: Dictionary = game.relic_system.catalog.definitions[0]
	game.relic_system.add_relic(definition)
	game.relic_system.add_relic(definition)
	_check(hud._relic_list.get_child_count() == 1, "owned relics should not be added twice")
	var relic_card := hud._relic_list.get_child(0) as RelicCardView
	_check("×2" not in relic_card._title_label.text, "reward pool should use unique non-stacking relics")
	game.relic_system.clear_all()
	await process_frame
	_check(hud._relic_list.get_child_count() == 0 and hud._empty_label.visible, "full inventory snapshots should clear stale relic cards")

	state.set_phase(GameState.Phase.REWARD)
	state.open_rewards(game.relic_system.choices(RandomNumberGenerator.new(), 3))
	_check(state.reward_open and hud._reward_layer.visible, "reward model state should drive the reward view")
	_check(hud._reward_choices.get_child_count() == 3, "reward view should instantiate three card scenes")
	var reward_card := hud._reward_choices.get_child(0) as RewardCardView
	reward_card.pressed.emit()
	_check(state.round_number == 2, "reward input should travel through the view to the controller")
	_check(state.phase == GameState.Phase.PLACEMENT, "reward selection should begin the next placement phase")

	game.queue_free()
	if failures.is_empty():
		print("UI_MVC_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
