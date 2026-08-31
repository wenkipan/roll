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
	var action_panel := hud.get_node("Root/ActionPanel") as Control
	_check(is_equal_approx(sidebar.size.x, 244.0), "sidebar width should come from the HUD scene")
	_check(not sidebar.get_global_rect().intersects(metrics_panel.get_global_rect()), "sidebar and metrics bar should not overlap")
	_check(not action_panel.get_global_rect().intersects(metrics_panel.get_global_rect()), "action panel and metrics bar should not overlap")
	_check(sidebar.mouse_filter == Control.MOUSE_FILTER_STOP, "sidebar should consume pointer input before gameplay")
	_check(metrics_panel.mouse_filter == Control.MOUSE_FILTER_STOP, "metrics panel should consume pointer input before gameplay")
	_check(action_panel.mouse_filter == Control.MOUSE_FILTER_STOP, "action panel should consume pointer input before gameplay")
	_check(game.action_system.actions_snapshot().is_empty(), "the first run should not provide any actions")
	var action_board := hud._action_board as ActionBoardView
	_check(action_board._actions.is_empty(), "the HUD should render an empty action grid")
	_check(action_board.mouse_filter == Control.MOUSE_FILTER_STOP, "the action view should own loadout drag input")
	_check(action_board._editable, "the action sequence should be editable during placement")

	var added: Dictionary = game.action_system.add_to_backpack(game.action_system.catalog.by_id("action_001"))
	var press_action := InputEventMouseButton.new()
	press_action.button_index = MOUSE_BUTTON_LEFT
	press_action.pressed = true
	press_action.position = action_board._backpack_action_rect(0).get_center()
	action_board._gui_input(press_action)
	var drag_action := InputEventMouseMotion.new()
	drag_action.position = action_board._action_rect(1, 2, 2).get_center()
	action_board._gui_input(drag_action)
	_check(game.action_system.loadout_snapshot().backpack.size() == 1, "dragging should not snap or mutate the loadout before release")
	var release_action := InputEventMouseButton.new()
	release_action.button_index = MOUSE_BUTTON_LEFT
	release_action.pressed = false
	release_action.position = drag_action.position
	action_board._gui_input(release_action)
	_check(game.action_system.loadout_snapshot().backpack.is_empty(), "dragging should remove the purchased action from the backpack")
	_check(game.action_system.loadout_snapshot().lanes[1].size() == 1, "release should snap the purchased action onto the nearest legal row")
	_check(String(added.instance_id) == String(game.action_system.loadout_snapshot().lanes[1][0].instance_id), "the snapped action should keep its instance")
	_check(int(game.action_system.loadout_snapshot().lanes[1][0].start_slot) == 2, "release should choose the nearest legal start slot")

	var blocked_target_copy: Dictionary = game.action_system.add_to_backpack(game.action_system.catalog.by_id("action_001"))
	press_action.position = action_board._backpack_action_rect(0).get_center()
	action_board._gui_input(press_action)
	drag_action.position = action_board._action_rect(1, 2, 2).get_center()
	action_board._gui_input(drag_action)
	_check(game.action_system.loadout_snapshot().backpack.size() == 1, "an occupied drop target should still leave the loadout untouched while dragging")
	release_action.position = drag_action.position
	action_board._gui_input(release_action)
	var collision_snap: Dictionary = game.action_system.loadout_snapshot()
	_check(collision_snap.backpack.is_empty(), "release should search for a legal target when the nearest slots are occupied")
	_check(collision_snap.lanes[0].size() == 1, "the occupied row should make the other row the nearest legal placement")
	_check(String(collision_snap.lanes[0][0].instance_id) == String(blocked_target_copy.instance_id), "collision fallback should move the dragged instance")
	_check(int(collision_snap.lanes[0][0].start_slot) == 2, "collision fallback should keep the nearest legal column")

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
	_check(hud._relic_list.get_child_count() == 1, "duplicate relic instances should share one inventory card")
	var relic_card := hud._relic_list.get_child(0) as RelicCardView
	_check("×2" in relic_card._title_label.text, "duplicate relics should display their stack count")
	game.relic_system.clear_all()
	await process_frame
	_check(hud._relic_list.get_child_count() == 0 and hud._empty_label.visible, "full inventory snapshots should clear stale relic cards")

	state.set_phase(GameState.Phase.SHOP)
	state.open_shop(
		game.relic_system.choices(RandomNumberGenerator.new(), 2),
		game.action_system.shop_choices(RandomNumberGenerator.new(), 3)
	)
	_check(state.shop_open and hud._shop_layer.visible, "shop model state should drive the shop view")
	_check(hud._shop_relic_choices.get_child_count() == 2, "the shop should instantiate two relic cards")
	_check(hud._shop_action_choices.get_child_count() == 3, "the shop should instantiate three action cards")
	var shop_card := hud._shop_relic_choices.get_child(0) as ShopCardView
	shop_card.pressed.emit()
	_check(state.round_number == 1 and state.phase == GameState.Phase.SHOP, "taking a free item should keep the shop open")
	hud._shop_continue_button.pressed.emit()
	_check(state.round_number == 2, "shop continue input should travel through the view to the controller")
	_check(state.phase == GameState.Phase.PLACEMENT, "leaving the shop should begin the next placement phase")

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
