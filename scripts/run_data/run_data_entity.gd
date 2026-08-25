class_name RunDataEntity
extends RefCounted


static func kind(node: Node) -> String:
	if node is RollBody:
		return "egg"
	if node is ObstacleBody:
		return "obstacle"
	if node is StaticBody2D or node is AnimatableBody2D or node is CharacterBody2D:
		return "platform"
	if node is RigidBody2D:
		return "rigid_body"
	if node is Area2D:
		return "area"
	return "collision_object"


static func metadata(node: CollisionObject2D, codec: RunDataCodec) -> Dictionary:
	var script_path := ""
	var script: Variant = node.get_script()
	if script is Resource:
		script_path = (script as Resource).resource_path
	return {
		"name": node.name,
		"node_path": str(node.get_path()),
		"class": node.get_class(),
		"script": script_path,
		"kind": kind(node),
		"geometry": _geometry(node, codec),
		"stored_properties": _properties_with_usage(node, PROPERTY_USAGE_STORAGE, codec),
		"initial_script_state": _properties_with_usage(node, PROPERTY_USAGE_SCRIPT_VARIABLE, codec),
	}


static func frame_state(node: CollisionObject2D, codec: RunDataCodec) -> Dictionary:
	var state := {
		"global_transform": codec.encode(node.global_transform),
		"position": codec.encode(node.position),
		"rotation": node.rotation,
		"scale": codec.encode(node.scale),
		"visible": node.visible,
		"collision_layer": node.collision_layer,
		"collision_mask": node.collision_mask,
		"collision_priority": node.collision_priority,
		"process_mode": node.process_mode,
		"script_state": _runtime_script_state(node, codec),
	}
	if node is RigidBody2D:
		var body := node as RigidBody2D
		state["physics"] = {
			"linear_velocity": codec.encode(body.linear_velocity),
			"angular_velocity": body.angular_velocity,
			"mass": body.mass,
			"inertia": body.inertia,
			"center_of_mass": codec.encode(body.center_of_mass),
			"center_of_mass_mode": body.center_of_mass_mode,
			"gravity_scale": body.gravity_scale,
			"linear_damp": body.linear_damp,
			"linear_damp_mode": body.linear_damp_mode,
			"angular_damp": body.angular_damp,
			"angular_damp_mode": body.angular_damp_mode,
			"constant_force": codec.encode(body.constant_force),
			"constant_torque": body.constant_torque,
			"sleeping": body.sleeping,
			"can_sleep": body.can_sleep,
			"freeze": body.freeze,
			"freeze_mode": body.freeze_mode,
			"lock_rotation": body.lock_rotation,
			"continuous_cd": body.continuous_cd,
			"contact_monitor": body.contact_monitor,
			"max_contacts_reported": body.max_contacts_reported,
		}
	elif node is StaticBody2D:
		var static_body := node as StaticBody2D
		state["physics"] = {
			"constant_linear_velocity": codec.encode(static_body.constant_linear_velocity),
			"constant_angular_velocity": static_body.constant_angular_velocity,
		}
	elif node is CharacterBody2D:
		var character := node as CharacterBody2D
		state["physics"] = {
			"velocity": codec.encode(character.velocity),
			"motion_mode": character.motion_mode,
			"up_direction": codec.encode(character.up_direction),
			"on_floor": character.is_on_floor(),
			"on_wall": character.is_on_wall(),
			"on_ceiling": character.is_on_ceiling(),
		}
	return state


static func _runtime_script_state(node: CollisionObject2D, codec: RunDataCodec) -> Dictionary:
	if node is RollBody:
		var egg := node as RollBody
		return {
			"grounded": egg.grounded,
			"released": egg.released,
			"volume_points": egg.volume_points,
			"friction": egg.friction,
			"elasticity": egg.elasticity,
			"mass_points": egg.mass_points,
			"visual_scale": egg.get("_visual_scale"),
			"last_stable_position": codec.encode(egg.get("_last_stable_position")),
			"last_contact_frame": egg.get("_last_contact_frame"),
		}
	if node is ObstacleBody:
		var obstacle := node as ObstacleBody
		return {
			"shape_kind": obstacle.shape_kind,
			"color_kind": obstacle.color_kind,
			"shape_radius": obstacle.shape_radius,
			"mass_points": obstacle.mass_points,
			"destruction_threshold": obstacle.destruction_threshold,
			"band_index": obstacle.band_index,
			"fill_color": codec.encode(obstacle.fill_color),
			"destroyed": obstacle.destroyed,
			"last_contact_frame": obstacle.get("_last_contact_frame"),
		}
	if node.has_method("run_data_snapshot"):
		var custom: Variant = node.call("run_data_snapshot")
		return codec.encode(custom) if custom is Dictionary else {"value": codec.encode(custom)}
	return _properties_with_usage(node, PROPERTY_USAGE_SCRIPT_VARIABLE, codec)


static func _geometry(node: CollisionObject2D, codec: RunDataCodec) -> Array:
	var result: Array = []
	_collect_geometry(node, node, codec, result)
	return result


static func _collect_geometry(root: Node, current: Node, codec: RunDataCodec, result: Array) -> void:
	if current is CollisionShape2D:
		var collision_shape := current as CollisionShape2D
		result.push_back({
			"node_path": str(root.get_path_to(collision_shape)),
			"type": "shape",
			"transform": codec.encode(collision_shape.transform),
			"disabled": collision_shape.disabled,
			"one_way_collision": collision_shape.one_way_collision,
			"one_way_collision_margin": collision_shape.one_way_collision_margin,
			"shape": _resource_properties(collision_shape.shape, codec),
		})
	elif current is CollisionPolygon2D:
		var collision_polygon := current as CollisionPolygon2D
		result.push_back({
			"node_path": str(root.get_path_to(collision_polygon)),
			"type": "polygon",
			"transform": codec.encode(collision_polygon.transform),
			"disabled": collision_polygon.disabled,
			"one_way_collision": collision_polygon.one_way_collision,
			"one_way_collision_margin": collision_polygon.one_way_collision_margin,
			"build_mode": collision_polygon.build_mode,
			"polygon": codec.encode(collision_polygon.polygon),
		})
	for child in current.get_children():
		_collect_geometry(root, child, codec, result)


static func _resource_properties(resource: Resource, codec: RunDataCodec) -> Variant:
	if resource == null:
		return null
	return {
		"class": resource.get_class(),
		"resource_path": resource.resource_path,
		"properties": _properties_with_usage(resource, PROPERTY_USAGE_STORAGE, codec),
	}


static func _properties_with_usage(object: Object, required_usage: int, codec: RunDataCodec) -> Dictionary:
	var result := {}
	for property in object.get_property_list():
		var usage := int(property.get("usage", 0))
		if (usage & required_usage) == 0:
			continue
		var property_name := String(property.get("name", ""))
		if property_name.is_empty() or property_name == "script" or property_name.begins_with("metadata/"):
			continue
		result[property_name] = codec.encode(object.get(property_name))
	return result
