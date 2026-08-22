class_name GameHUD
extends CanvasLayer

signal reward_selected(definition: Dictionary)

const RELIC_CARD_SCENE := preload("res://scenes/ui/relic_card.tscn")
const REWARD_CARD_SCENE := preload("res://scenes/ui/reward_card.tscn")

@onready var _round_label: Label = %RoundLabel
@onready var _phase_label: Label = %PhaseLabel
@onready var _distance_label: Label = %DistanceLabel
@onready var _best_label: Label = %BestLabel
@onready var _speed_label: Label = %SpeedLabel
@onready var _angular_label: Label = %AngularLabel
@onready var _volume_label: Label = %VolumeLabel
@onready var _friction_label: Label = %FrictionLabel
@onready var _elasticity_label: Label = %ElasticityLabel
@onready var _mass_label: Label = %MassLabel
@onready var _settle_bar: ProgressBar = %SettleBar
@onready var _relic_list: VBoxContainer = %RelicList
@onready var _empty_label: Label = %EmptyLabel
@onready var _reward_layer: Control = %RewardOverlay
@onready var _reward_choices: HBoxContainer = %RewardChoices

var _relic_cards: Dictionary = {}


func set_round_state(new_round_number: int, phase_label: String) -> void:
	_round_label.text = "第 %d 轮" % new_round_number
	_phase_label.text = phase_label


func update_metrics(snapshot: Dictionary) -> void:
	var stats: Dictionary = snapshot.get("stats", {})
	_set_label_text(_distance_label, "距离\n%s m" % _compact_number(float(snapshot.get("distance_m", 0.0))))
	_set_label_text(_best_label, "最远\n%s m" % _compact_number(float(snapshot.get("best_m", 0.0))))
	_set_label_text(_speed_label, "速度\n%s m/s" % _compact_number(float(snapshot.get("speed_mps", 0.0))))
	_set_label_text(_angular_label, "角速度\n%s 圈/s" % _compact_number(float(snapshot.get("angular_turns", 0.0))))
	_set_label_text(_volume_label, "体积\n%d" % int(round(stats.get("volume", 100.0))))
	_set_label_text(_friction_label, "摩擦\n%d%%" % int(round(stats.get("friction", 34.0))))
	_set_label_text(_elasticity_label, "弹性\n%d%%" % int(round(stats.get("elasticity", 24.0))))
	_set_label_text(_mass_label, "质量\n%.2f" % float(stats.get("mass", 1.0)))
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


func show_rewards(choices: Array[Dictionary]) -> void:
	_reward_layer.visible = true
	for child in _reward_choices.get_children():
		_reward_choices.remove_child(child)
		child.queue_free()
	for definition in choices:
		var card := REWARD_CARD_SCENE.instantiate() as RewardCardView
		_reward_choices.add_child(card)
		card.set_reward(definition)
		card.selected.connect(_on_reward_card_selected)


func hide_rewards() -> void:
	_reward_layer.visible = false


func _on_round_state_changed(new_round_number: int, phase: GameState.Phase) -> void:
	set_round_state(new_round_number, _phase_text(phase))


func _on_metrics_changed(snapshot: Dictionary) -> void:
	update_metrics(snapshot)


func _on_inventory_changed(instances: Array, changed_relic_id: String) -> void:
	set_inventory(instances, changed_relic_id)


func _on_rewards_changed(choices: Array, is_open: bool) -> void:
	if not is_open:
		hide_rewards()
		return
	var typed_choices: Array[Dictionary] = []
	for choice in choices:
		typed_choices.push_back(choice)
	show_rewards(typed_choices)


func _on_relic_triggered(relic_id: String) -> void:
	flash_relic(relic_id)


func _on_reward_card_selected(definition: Dictionary) -> void:
	reward_selected.emit(definition)


func _phase_text(phase: GameState.Phase) -> String:
	match phase:
		GameState.Phase.PLACEMENT: return "放置"
		GameState.Phase.ROLLING: return "滚动"
		GameState.Phase.REWARD: return "结算"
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
