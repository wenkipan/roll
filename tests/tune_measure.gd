extends SceneTree

# 测量工具：按 TUNE_JOB 指定的构筑/障碍带/释放位实跑，输出落点统计。
# 任务 JSON:
# {
#   "keep_bands": 1,                 // 只保留前 k 组障碍带（默认全部）
#   "band_centers": [990.0],         // 可选，逐带平移到给定中心
#   "cases": [[220,0],...],          // 可选释放位，默认 7 位
#   "max_frames": 2400,              // 单局帧数上限
#   "dump_catalog": false,           // 只输出目录后退出
#   "runs": [{"label": "x", "relics": ["relic_001",
#              {"id": "relic_014", "clauses": [{"amount": 160.0}]}]}]
# }

const DEFAULT_CASES := [
	[220.0, 0.0], [300.0, 0.0], [500.0, 0.0],
	[220.0, 75.0], [300.0, 75.0], [500.0, 75.0], [400.0, 150.0],
]
const EARLY_STOP_MIN_SECONDS := 3.5
const EARLY_STOP_SPEED := 8.0
const EARLY_STOP_HOLD_FRAMES := 180


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var job_path := OS.get_environment("TUNE_JOB")
	var out_path := OS.get_environment("TUNE_OUT")
	var job_text := FileAccess.get_file_as_string(job_path)
	var job: Variant = JSON.parse_string(job_text)
	if job == null:
		push_error("bad job json: " + job_path)
		quit(1)
		return
	var job_dict: Dictionary = job
	if bool(job_dict.get("dump_catalog", false)):
		_dump_catalog()
		return
	var cases: Array = job_dict.get("cases", DEFAULT_CASES)
	var max_frames := int(job_dict.get("max_frames", 2400))
	var scene := load("res://scenes/main.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	var results: Array = []
	for run in job_dict.get("runs", []):
		var relic_specs: Array = run.get("relics", [])
		var distances: Array[float] = []
		var end_xs: Array[float] = []
		var healths: Array[float] = []
		var impulses: Array[float] = []
		for case_entry in cases:
			var sample := await _measure_case(game, run, float(case_entry[0]), float(case_entry[1]), job_dict, max_frames)
			distances.push_back(float(sample.distance))
			end_xs.push_back(float(sample.end_x))
			healths.push_back(float(sample.health))
			impulses.push_back(float(sample.max_impulse))
		var sorted := distances.duplicate()
		sorted.sort()
		var mean := 0.0
		for d in distances:
			mean += d
		mean /= maxf(1.0, float(distances.size()))
		var result := {
			"label": String(run.get("label", "?")),
			"distances": distances,
			"end_xs": end_xs,
			"healths": healths,
			"impulses": impulses,
			"mean": mean,
			"median": sorted[sorted.size() / 2],
			"min": sorted[0],
		}
		results.push_back(result)
		print("TUNE_RESULT " + JSON.stringify(result))
	if not out_path.is_empty():
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(results))
		f.close()
	print("TUNE_MEASURE_OK")
	game.queue_free()
	quit(0)


func _measure_case(game: Node2D, run: Dictionary, x: float, hover: float, job: Dictionary, max_frames: int) -> Dictionary:
	var relic_specs: Array = run.get("relics", [])
	game.relic_system.clear_all()
	for spec in relic_specs:
		var definition: Dictionary
		if spec is String:
			definition = game.relic_system.catalog.by_id(spec)
		else:
			definition = game.relic_system.catalog.by_id(String(spec.get("id", "")))
			var patches: Array = spec.get("clauses", [])
			for clause_index in mini(patches.size(), definition.clauses.size()):
				if patches[clause_index] is Dictionary:
					definition.clauses[clause_index].merge(patches[clause_index], true)
		if not definition.is_empty():
			game.relic_system.add_relic(definition)
	game._spawn_placement_egg()
	var base_stats: Dictionary = run.get("base_stats", job.get("base_stats", {}))
	if not base_stats.is_empty():
		for key in base_stats:
			game._stats[key] = float(base_stats[key])
		game._stats.health = float(game._stats.max_health)
		game._apply_body_stats()
	await process_frame
	await physics_frame
	_adjust_bands(game, job)
	var egg_tuning: Dictionary = run.get("egg", job.get("egg", {}))
	if not egg_tuning.is_empty():
		game.egg.linear_damp = float(egg_tuning.get("linear_damp", game.egg.linear_damp))
		game.egg.angular_damp = float(egg_tuning.get("angular_damp", game.egg.angular_damp))
	game.egg.position = game.course.placement_position(x) + game.course.surface_normal(x) * hover
	game._release_egg()
	var frames := 0
	var slow_frames := 0
	var debug_trace := bool(run.get("debug_trace", false))
	while game.phase == GameState.Phase.ROLLING and frames < max_frames:
		await physics_frame
		frames += 1
		if debug_trace and frames % 60 == 0:
			print("TRACE t=%.1f x=%.0f v=%s w=%.1f damp=%.2f/%.2f grounded=%s" % [
				game._roll_seconds, game.egg.position.x, str(game.egg.linear_velocity),
				game.egg.angular_velocity, game.egg.linear_damp, game.egg.angular_damp, str(game.egg.grounded)])
		if game._roll_seconds > EARLY_STOP_MIN_SECONDS:
			if game.egg.linear_velocity.length() < EARLY_STOP_SPEED:
				slow_frames += 1
				if slow_frames >= EARLY_STOP_HOLD_FRAMES:
					break
			else:
				slow_frames = 0
	return {
		"distance": game._furthest_distance_m,
		"end_x": game.egg.position.x if is_instance_valid(game.egg) else 0.0,
		"health": float(game._stats.health),
		"max_impulse": float(game.world_interaction_controller.metrics.get("max_egg_impulse", 0.0)),
		"seconds": game._roll_seconds,
	}


func _adjust_bands(game: Node2D, job: Dictionary) -> void:
	var centers: Array = job.get("band_centers", [])
	var keep := int(job.get("keep_bands", -1))
	if keep < 0:
		keep = centers.size() if not centers.is_empty() else 999
	var pile: ObstaclePile = game.obstacle_pile
	var by_band: Dictionary = {}
	var to_free: Array = []
	for child in pile.get_children():
		if not child is ObstacleBody:
			continue
		var band := int(child.band_index)
		if band >= keep:
			to_free.push_back(child)
		else:
			if not by_band.has(band):
				by_band[band] = []
			by_band[band].push_back(child)
	for child in to_free:
		child.queue_free()
	for band_index in mini(centers.size(), keep):
		if not by_band.has(band_index):
			continue
		var new_center := float(centers[band_index])
		var old_center := 0.0
		for body in by_band[band_index]:
			old_center += body.position.x
		old_center /= float(by_band[band_index].size())
		var delta: float = new_center - old_center
		if absf(delta) < 0.01:
			continue
		var tangent: Vector2 = game.course.surface_tangent(new_center)
		for body in by_band[band_index]:
			body.position += tangent * delta


func _dump_catalog() -> void:
	var catalog := RelicCatalog.new()
	var rows: Array = []
	for definition in catalog.definitions:
		rows.push_back({
			"id": String(definition.id),
			"line": int(definition.source_line),
			"text": String(definition.description),
			"clauses": definition.clauses.duplicate(true),
		})
	var out_path := OS.get_environment("TUNE_OUT")
	if not out_path.is_empty():
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	print("TUNE_CATALOG count=%d" % rows.size())
	quit(0)
