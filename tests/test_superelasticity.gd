extends SceneTree

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var normal_bounce := await _measure_bounce_speed(100.0, 300.0)
	var super_bounce := await _measure_bounce_speed(150.0, 300.0)
	var gentle_bounce := await _measure_bounce_speed(150.0, 4.0)
	_check(normal_bounce > 250.0, "100%% elasticity should preserve most of the impact speed (%.2f)" % normal_bounce)
	_check(super_bounce > normal_bounce * 1.4, "150%% elasticity should produce a visibly stronger rebound (%.2f vs %.2f)" % [super_bounce, normal_bounce])
	_check(super_bounce < normal_bounce * 1.6, "150%% elasticity should not apply the extra rebound more than once (%.2f vs %.2f)" % [super_bounce, normal_bounce])
	_check(gentle_bounce < 8.0, "gentle contact should not receive superelastic energy (%.2f)" % gentle_bounce)
	if failures.is_empty():
		print("SUPERELASTICITY_TEST_OK normal=%.2f super=%.2f gentle=%.2f" % [normal_bounce, super_bounce, gentle_bounce])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _measure_bounce_speed(elasticity: float, impact_speed: float) -> float:
	var test_root := Node2D.new()
	root.add_child(test_root)

	var ground := StaticBody2D.new()
	var ground_collision := CollisionShape2D.new()
	var ground_shape := RectangleShape2D.new()
	ground_shape.size = Vector2(600.0, 20.0)
	ground_collision.shape = ground_shape
	ground.add_child(ground_collision)
	ground.position = Vector2(0.0, 300.0)
	test_root.add_child(ground)

	var body := RollBody.new()
	test_root.add_child(body)
	body.gravity_scale = 0.0
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.position = Vector2(0.0, 256.0)
	body.apply_physical_stats(100.0, 0.0, elasticity, 1.0)
	body.linear_velocity = Vector2(0.0, impact_speed)

	var rebound_speed := 0.0
	for frame in 30:
		await physics_frame
		if body.linear_velocity.y < 0.0:
			rebound_speed = maxf(rebound_speed, -body.linear_velocity.y)
	test_root.queue_free()
	await physics_frame
	return rebound_speed


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.push_back(message)
