class_name HookBus
extends Node

signal hook_emitted(event: Dictionary)

const MAX_EVENT_DEPTH := 16

var sequence := 0


func publish(
	kind: StringName,
	payload: Dictionary = {},
	snapshot: Dictionary = {},
	context: Dictionary = {}
) -> void:
	var depth := int(context.get("depth", 0))
	if depth > MAX_EVENT_DEPTH:
		push_error("Hook depth exceeded %d for %s" % [MAX_EVENT_DEPTH, kind])
		return
	sequence += 1
	var event := {
		"sequence": sequence,
		"kind": kind,
		"payload": payload.duplicate(true),
		"snapshot": snapshot.duplicate(true),
		"root_event_id": int(context.get("root_event_id", sequence)),
		"depth": depth,
		"ancestry": context.get("ancestry", []).duplicate(),
	}
	hook_emitted.emit(event)
