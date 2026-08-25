extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var catalog := RelicCatalog.new()
	_check(catalog.load_error.is_empty(), "catalog should load relic.txt")
	_check(catalog.definitions.size() == 74, "catalog should contain all 74 configured relics")
	var ids: Dictionary = {}
	for index in catalog.definitions.size():
		var definition: Dictionary = catalog.definitions[index]
		var relic_id := String(definition.id)
		_check(relic_id == "relic_%03d" % (index + 1), "%s should keep its stable configured id" % relic_id)
		_check(not ids.has(relic_id), "%s should be unique" % relic_id)
		ids[relic_id] = true
		_check(not String(definition.description).is_empty(), "%s should retain its configured description" % relic_id)
		_check(not definition.clauses.is_empty(), "%s should contain executable clauses" % relic_id)
		for clause in definition.clauses:
			_check(RelicCatalog.TRIGGERS.has(StringName(clause.trigger)), "%s should use a known trigger" % relic_id)
			_check(RelicCatalog.ACTIONS.has(StringName(clause.action)), "%s should use a known action" % relic_id)
	_check(catalog.by_id("relic_007").clauses.size() == 2, "compound relics should retain two atomic clauses")
	_check(catalog.by_id("relic_021").clauses[0].target_kind == &"platform", "platform collision should use one target condition")
	_check(catalog.by_id("relic_074").clauses[0].modifier == &"up_impulse_from_mass", "last relic should enhance active upward impulses")

	var root_node := Node.new()
	root.add_child(root_node)
	var bus := HookBus.new()
	var queue := EffectQueue.new()
	var relics := RelicSystem.new()
	root_node.add_child(bus)
	root_node.add_child(queue)
	root_node.add_child(relics)
	relics.configure(bus, queue)
	relics.add_relic(catalog.by_id("relic_014"))
	relics.add_relic(catalog.by_id("relic_021"))
	var applied: Array[Dictionary] = []
	bus.publish(&"egg_collision", {"target_kind": &"obstacle", "position": Vector2.ZERO})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1 and applied[0].source_relic_id == "relic_014", "obstacle collision should trigger only the generic collision relic")
	applied.clear()
	bus.publish(&"egg_collision", {"target_kind": &"platform", "position": Vector2.ZERO})
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 2, "one platform collision should trigger generic and platform clauses once each")

	relics.clear_all()
	relics.add_relic(catalog.by_id("relic_028"))
	bus.publish(&"distance", {"previous": 0.0, "current": 31.0})
	applied.clear()
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 6, "crossing 31m in one event should backfill six 5m triggers")

	relics.clear_all()
	relics.add_relic(catalog.by_id("relic_070"))
	relics.apply_run_start()
	applied.clear()
	queue.drain(func(effect: Dictionary) -> void: applied.push_back(effect))
	_check(applied.size() == 1, "run-start modifier intervals should not be parsed as trigger intervals")
	_check(
		applied.size() == 1 and applied[0].action == &"enable_modifier" and applied[0].interval == 40.0,
		"run-start modifier should preserve its action interval"
	)

	var rng := RandomNumberGenerator.new()
	rng.seed = 9012
	var choices := relics.choices(rng, 3, 1)
	_check(choices.size() == 3, "eligible pool should return exactly three choices")
	for choice in choices:
		_check(String(choice.id) != "relic_070", "owned relics should leave the random pool")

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
