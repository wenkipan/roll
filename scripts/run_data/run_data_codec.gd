class_name RunDataCodec
extends RefCounted

const MAX_DEPTH := 12

var _node_resolver: Callable


func _init(node_resolver: Callable = Callable()) -> void:
	_node_resolver = node_resolver


func encode(value: Variant, depth := 0) -> Variant:
	if depth > MAX_DEPTH:
		return {"$truncated": true}
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return value
		TYPE_FLOAT:
			return value if is_finite(float(value)) else str(value)
		TYPE_STRING_NAME, TYPE_NODE_PATH:
			return str(value)
		TYPE_VECTOR2:
			return _typed(&"Vector2", [value.x, value.y])
		TYPE_VECTOR2I:
			return _typed(&"Vector2i", [value.x, value.y])
		TYPE_VECTOR3:
			return _typed(&"Vector3", [value.x, value.y, value.z])
		TYPE_VECTOR3I:
			return _typed(&"Vector3i", [value.x, value.y, value.z])
		TYPE_VECTOR4:
			return _typed(&"Vector4", [value.x, value.y, value.z, value.w])
		TYPE_VECTOR4I:
			return _typed(&"Vector4i", [value.x, value.y, value.z, value.w])
		TYPE_RECT2:
			return _typed(&"Rect2", [value.position.x, value.position.y, value.size.x, value.size.y])
		TYPE_RECT2I:
			return _typed(&"Rect2i", [value.position.x, value.position.y, value.size.x, value.size.y])
		TYPE_TRANSFORM2D:
			return _typed(&"Transform2D", [value.x.x, value.x.y, value.y.x, value.y.y, value.origin.x, value.origin.y])
		TYPE_COLOR:
			return _typed(&"Color", [value.r, value.g, value.b, value.a])
		TYPE_ARRAY:
			var encoded_array: Array = []
			for item in value:
				encoded_array.push_back(encode(item, depth + 1))
			return encoded_array
		TYPE_DICTIONARY:
			var encoded_dictionary := {}
			for key in value:
				encoded_dictionary[str(key)] = encode(value[key], depth + 1)
			return encoded_dictionary
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, \
				TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY, \
				TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY, \
				TYPE_PACKED_VECTOR4_ARRAY:
			var packed: Array = []
			for item in value:
				packed.push_back(encode(item, depth + 1))
			return packed
		TYPE_OBJECT:
			return _encode_object(value)
		TYPE_RID, TYPE_CALLABLE, TYPE_SIGNAL:
			return str(value)
		_:
			return str(value)


func _encode_object(value: Object) -> Variant:
	if value == null or not is_instance_valid(value):
		return null
	if value is Node:
		var node := value as Node
		if _node_resolver.is_valid():
			var entity_id: Variant = _node_resolver.call(node)
			if not str(entity_id).is_empty():
				return {"$entity": str(entity_id)}
		return {"$node": str(node.get_path()), "class": node.get_class()}
	if value is Resource:
		var resource := value as Resource
		return {
			"$resource": resource.resource_path,
			"class": resource.get_class(),
		}
	return {
		"$object": value.get_class(),
		"instance_id": value.get_instance_id(),
	}


func _typed(type_name: StringName, values: Array) -> Dictionary:
	return {"$type": str(type_name), "v": values}
