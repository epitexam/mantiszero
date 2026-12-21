class_name InputBuffer
extends Node

# File d'inputs horodatée : un input pressé juste avant la fin d'un état
# (recovery, atterrissage...) reste disponible pendant BUFFER_TIME secondes.
# C'est ce qui évite les contrôles « collants » du hack'n'slash.
# Tourne en temps réel pendant le bullet time (politique du projet).

const BUFFER_TIME := 0.2
# Une seconde esquive trop ancienne ne doit pas partir à la fin du cooldown.
const DODGE_BUFFER_TIME := 0.10
const ACTIONS: Array[StringName] = [&"jump", &"attack", &"heavy", &"guard", &"dash", &"dodge"]

var heavy_axis := 0
var dodge_direction := 0
var _timers: Dictionary[StringName, float] = {}


func _physics_process(delta: float) -> void:
	for action in ACTIONS:
		if Input.is_action_just_pressed(action) or (Debug.recording and Debug.pressed_during_pause(action)):
			_timers[action] = DODGE_BUFFER_TIME if action == &"dodge" else BUFFER_TIME
			if action == &"heavy":
				heavy_axis = int(signf(Input.get_axis(&"move_up", &"move_down")))
			if action == &"dodge":
				dodge_direction = int(signf(Input.get_axis(&"move_left", &"move_right")))
	if TimeDirector.hitstop_active or _timers.is_empty():
		return
	var dt := TimeDirector.real_delta(delta)
	for action in _timers.keys():
		_timers[action] -= dt
		if _timers[action] <= 0.0:
			_timers.erase(action)


func clear() -> void:
	_timers.clear()
	dodge_direction = 0
	heavy_axis = 0


func consume(action: StringName) -> bool:
	if not TimeDirector.hitstop_active and _timers.get(action, 0.0) > 0.0:
		_timers.erase(action)
		if Debug.recording:
			Debug.history.consumed(action)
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
