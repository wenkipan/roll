class_name GameHUD
extends CanvasLayer

signal shop_item_selected(shop_id: String)
signal shop_continue_requested
signal action_move_requested(instance_id: String, target_slot: int)
const RELIC_CARD_SCENE := preload("res://scenes/ui/relic_card.tscn")
const SHOP_CARD_SCENE := preload("res://scenes/ui/shop_card.tscn")

@onready var _round_label: Label = %RoundLabel
@onready var _phase_label: Label = %PhaseLabel
@onready var _distance_label: Label = %DistanceLabel
@onready var _best_label: Label = %BestLabel
@onready var _speed_label: Label = %SpeedLabel
@onready var _angular_label: Label = %AngularLabel
@onready var _health_label: Label = %HealthLabel
@onready var _shell_label: Label = %ShellLabel
@onready var _settle_bar: ProgressBar = %SettleBar
@onready var _launch_panel: Control = %LaunchPanel
@onready var _shot_label: Label = %ShotLabel
@onready var _angle_label: Label = %AngleLabel
@onready var _power_label: Label = %PowerLabel
@onready var _action_panel: Control = %ActionPanel
@onready var _action_count_label: Label = %ActionCountLabel
@onready var _action_board: ActionBoardView = %ActionBoardView
@onready var _relic_list: VBoxContainer = %RelicList
@onready var _empty_label: Label = %EmptyLabel
@onready var _shop_layer: Control = %ShopOverlay
@onready var _shop_relic_choices: HBoxContainer = %ShopRelicChoices
@onready var _shop_action_choices: HBoxContainer = %ShopActionChoices
@onready var _shop_continue_button: Button = %ShopContinueButton

var _relic_cards: Dictionary = {}
var _last_loadout: Dictionary = {}


func _ready() -> void:
	_action_board.action_move_requested.connect(_on_action_board_move_requested)
	_shop_continue_button.pressed.connect(_on_shop_continue_pressed)


func set_round_state(new_round_number: int, phase_label: String) -> void:
	_round_label.text = "第 %d 轮" % new_round_number
	_phase_label.text = phase_label


func update_metrics(snapshot: Dictionary) -> void:
	var stats: Dictionary = snapshot.get("stats", {})
	_set_label_text(_distance_label, "距离\n%s m" % _compact_number(float(snapshot.get("distance_m", 0.0))))
	_set_label_text(_best_label, "最远\n%s m" % _compact_number(float(snapshot.get("best_m", 0.0))))
	_set_label_text(_speed_label, "速度\n%s m/s" % _compact_number(float(snapshot.get("speed_mps", 0.0))))
	_set_label_text(_angular_label, "角速度\n%s 圈/s" % _compact_number(float(snapshot.get("angular_turns", 0.0))))
	_set_label_text(_health_label, "生命\n%d / %d" % [int(stats.get("health", 3.0)), int(stats.get("max_health", 3.0))])
	_set_label_text(_shell_label, "蛋壳阈值\n%d" % int(round(stats.get("shell_threshold_effective", stats.get("shell_threshold", 150.0)))))
	var settle_ratio := clampf(float(snapshot.get("settle_ratio", 0.0)), 0.0, 1.0)
	var settle_value := settle_ratio * 100.0
	if not is_equal_approx(_settle_bar.value, settle_value):
		_settle_bar.value = settle_value
	var settle_visible := settle_ratio > 0.0 and settle_ratio < 1.0
	if _settle_bar.visible != settle_visible:
		_settle_bar.visible = settle_visible


func set_inventory(instances: Array, changed_relic_id: String = "") -> void:
	var summaries: Dictionary = {}
	var order: Array[String] = []
	for instance in instances:
		var definition: Dictionary = instance.definition
		var relic_id := String(definition.id)
		if not summaries.has(relic_id):
			summaries[relic_id] = {"definition": definition, "count": 0}
			order.push_back(relic_id)
		summaries[relic_id].count = int(summaries[relic_id].count) + 1

	for relic_id in _relic_cards.keys():
		if summaries.has(relic_id):
			continue
		var removed_card := _relic_cards[relic_id] as RelicCardView
		_relic_cards.erase(relic_id)
		removed_card.queue_free()

	for index in order.size():
		var relic_id := order[index]
		var summary: Dictionary = summaries[relic_id]
		var card := _relic_cards.get(relic_id) as RelicCardView
		if card == null:
			card = RELIC_CARD_SCENE.instantiate() as RelicCardView
			_relic_list.add_child(card)
			_relic_cards[relic_id] = card
		_relic_list.move_child(card, index)
		card.set_relic(summary.definition, int(summary.count))
		if relic_id == changed_relic_id:
			card.flash()

	_empty_label.visible = instances.is_empty()


func flash_relic(relic_id: String) -> void:
	var card := _relic_cards.get(relic_id) as RelicCardView
	if card != null:
		card.flash()


func show_shop(items: Array[Dictionary]) -> void:
	_shop_layer.visible = true
	_clear_cards(_shop_relic_choices)
	_clear_cards(_shop_action_choices)
	for item in items:
		var card := SHOP_CARD_SCENE.instantiate() as ShopCardView
		var target := _shop_action_choices if StringName(item.get("kind", &"")) == &"action" else _shop_relic_choices
		target.add_child(card)
		card.set_item(item)
		card.selected.connect(_on_shop_card_selected)


func hide_shop() -> void:
	_shop_layer.visible = false


func _on_round_state_changed(new_round_number: int, phase: GameState.Phase) -> void:
	set_round_state(new_round_number, _phase_text(phase))
	_launch_panel.visible = phase != GameState.Phase.SHOP
	_action_panel.visible = true
	_action_board.set_editable(phase in [GameState.Phase.PLACEMENT, GameState.Phase.SHOP])


func _on_metrics_changed(snapshot: Dictionary) -> void:
	update_metrics(snapshot)


func _on_shot_state_changed(shot_number: int, shots_per_round: int) -> void:
	_shot_label.text = "第 %d / %d 发" % [shot_number, shots_per_round]


func _on_aim_changed(angle_degrees: float, power_ratio: float) -> void:
	_angle_label.text = "角度  %+.0f°" % angle_degrees
	_power_label.text = "力度  %d%%" % int(round(power_ratio * 100.0))


func _on_inventory_changed(instances: Array, changed_relic_id: String) -> void:
	set_inventory(instances, changed_relic_id)


func _on_shop_changed(items: Array[Dictionary], is_open: bool) -> void:
	if not is_open:
		hide_shop()
		return
	show_shop(items)


func _on_relic_triggered(relic_id: String) -> void:
	flash_relic(relic_id)


func _on_action_system_actions_changed(actions: Array[Dictionary]) -> void:
	_action_board.set_actions(actions)
	_update_action_count()


func _on_action_system_loadout_changed(loadout: Dictionary) -> void:
	_last_loadout = loadout.duplicate(true)
	_action_board.set_loadout(loadout)
	_update_action_count()


func _on_action_system_action_triggered(action: Dictionary) -> void:
	_action_board.mark_triggered(action)


func _on_shop_card_selected(shop_id: String) -> void:
	shop_item_selected.emit(shop_id)


func _on_shop_continue_pressed() -> void:
	shop_continue_requested.emit()


func _on_action_board_move_requested(instance_id: String, target_slot: int) -> void:
	action_move_requested.emit(instance_id, target_slot)


func _phase_text(phase: GameState.Phase) -> String:
	match phase:
		GameState.Phase.PLACEMENT: return "瞄准"
		GameState.Phase.ROLLING: return "滚动"
		GameState.Phase.SHOP: return "商店"
		_: return ""


func _compact_number(value: float) -> String:
	var magnitude := absf(value)
	if magnitude >= 1000000.0:
		return "%.1fM" % (value / 1000000.0)
	if magnitude >= 1000.0:
		return "%.1fk" % (value / 1000.0)
	return "%.1f" % value


func _set_label_text(label: Label, value: String) -> void:
	if label.text != value:
		label.text = value


func _clear_cards(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _update_action_count() -> void:
	if _last_loadout.is_empty():
		_action_count_label.text = "%d 个动作" % _actions_on_board()
		return
	var equipped := 0
	for entry in _last_loadout.get("slots", []):
		if entry is Dictionary and not entry.is_empty():
			equipped += 1
	var backpack: Array = _last_loadout.get("backpack", [])
	_action_count_label.text = "已装备 %d · 背包 %d" % [equipped, backpack.size()]


func _actions_on_board() -> int:
	return _action_board._actions.size()
