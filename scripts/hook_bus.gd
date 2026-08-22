class_name HookBus
extends Node

signal hook_emitted(event: Dictionary)

var sequence := 0


func publish(kind: StringName, payload: Dictionary = {}, snapshot: Dictionary = {}) -> void:
	sequence += 1
	var event := {
		"sequence": sequence,
		"kind": kind,
		"payload": payload.duplicate(true),
		"snapshot": snapshot.duplicate(true),
	}
	hook_emitted.emit(event)
