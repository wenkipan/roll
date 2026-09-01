class_name ShopCardView
extends Button

signal selected(shop_id: String)

var _shop_id := ""


func _ready() -> void:
	pressed.connect(_on_pressed)


func set_item(item: Dictionary) -> void:
	_shop_id = String(item.get("shop_id", ""))
	var definition: Dictionary = item.get("definition", {})
	var purchased := bool(item.get("purchased", false))
	var kind := StringName(item.get("kind", &"relic"))
	var kind_line := "遗物"
	if kind == &"action":
		kind_line = "动作 · 冷却 %s秒" % _compact_seconds(float(definition.get("cd", 0.0)))
	var status := "已领取" if purchased else "免费领取"
	text = "%s\n%s\n%s\n%s" % [
		kind_line,
		String(definition.get("title", "")),
		String(definition.get("description", "")),
		status,
	]
	disabled = purchased
	tooltip_text = String(definition.get("description", ""))


func _on_pressed() -> void:
	if not _shop_id.is_empty():
		selected.emit(_shop_id)


func _compact_seconds(seconds: float) -> String:
	return "%d" % int(seconds) if is_equal_approx(seconds, round(seconds)) else "%.1f" % seconds
