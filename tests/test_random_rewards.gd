extends SceneTree

const SAMPLE_SCREENS := 12000

var failures: Array[String] = []


func _init() -> void:
	_run()


func _run() -> void:
	var relics := RelicSystem.new()
	for round_number in [1, 3, 6]:
		var eligible: Array[String] = []
		for definition in relics.catalog.definitions:
			if int(definition.get("unlock_round", 1)) <= round_number:
				eligible.push_back(String(definition.id))
		var counts: Dictionary = {}
		var rng := RandomNumberGenerator.new()
		rng.seed = 91021 + round_number
		for sample in SAMPLE_SCREENS:
			var choices := relics.choices(rng, 3, round_number)
			var seen: Dictionary = {}
			_check(choices.size() == 3, "round %d should always draw three relics" % round_number)
			for choice in choices:
				var relic_id := String(choice.id)
				_check(not seen.has(relic_id), "one reward screen must not repeat a relic")
				seen[relic_id] = true
				counts[relic_id] = int(counts.get(relic_id, 0)) + 1
		var expected := float(SAMPLE_SCREENS * 3) / float(eligible.size())
		for relic_id in eligible:
			var ratio := float(counts.get(relic_id, 0)) / expected
			_check(ratio >= 0.86 and ratio <= 1.14, "%s should be uniformly random at round %d (ratio %.3f)" % [relic_id, round_number, ratio])
		print("RANDOM_REWARD_ROUND_%d_OK pool=%d expected_frequency=%.1f" % [round_number, eligible.size(), expected])

	relics.free()
	if failures.is_empty():
		print("RANDOM_REWARD_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
