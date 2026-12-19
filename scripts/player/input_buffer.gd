class_name InputBuffer
extends Node

# File d'inputs horodatée : un input pressé juste avant la fin d'un état
# (recovery, atterrissage...) reste disponible pendant BUFFER_TIME secondes.
# C'est ce qui évite les contrôles « collants » du hack'n'slash.

const BUFFER_TIME := 0.2
const ACTIONS: Array[StringName] = [&"jump", &"attack", &"dash", &"dodge"]

var _timers: Dictionary = {}


func _physics_process(delta: float) -> void:
	for action in ACTIONS:
		if Input.is_action_just_pressed(action):
			_timers[action] = BUFFER_TIME
	for action in _timers.keys():
		_timers[action] -= delta
		if _timers[action] <= 0.0:
			_timers.erase(action)


func consume(action: StringName) -> bool:
	if _timers.get(action, 0.0) > 0.0:
		_timers.erase(action)
		return true
	return false


func is_buffered(action: StringName) -> bool:
	return _timers.get(action, 0.0) > 0.0


func debug_text() -> String:
	if _timers.is_empty():
		return "-"
	var parts := PackedStringArray()
	for action in _timers:
		parts.append("%s(%.2f)" % [action, _timers[action]])
	return " ".join(parts)
