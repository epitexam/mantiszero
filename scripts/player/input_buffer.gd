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

var horizontal := 0.0
var down := false
var guarding := false
var jump_released := false
var blocked := false
var heavy_axis := 0
var dodge_direction := 0
var _suppressed: Dictionary[StringName, bool] = {}
var _timers: Dictionary[StringName, float] = {}


# Input reflète le clavier global même si un LineEdit a accepté l'événement.
# Une touche maintenue à la sortie du champ reste neutralisée jusqu'au relâchement.
func _physics_process(delta: float) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	blocked = focus is LineEdit or focus is TextEdit or UIRouter.is_blocking()
	if blocked:
		clear()
		_suppressed.clear()
		for action: StringName in InputBindingRegistry.GAMEPLAY_ACTIONS:
			if Input.is_action_pressed(action):
				_suppressed[action] = true
		return

	jump_released = not _suppressed.has(&"jump") and Input.is_action_just_released(&"jump")
	if not _suppressed.is_empty():
		for action: StringName in _suppressed.keys():
			if not Input.is_action_pressed(action):
				var _removed := _suppressed.erase(action)
	horizontal = strength(&"move_right") - strength(&"move_left")
	down = strength(&"move_down") > 0
	guarding = strength(&"guard") > 0
	for action: StringName in ACTIONS:
		if _suppressed.has(action):
			continue
		if Input.is_action_just_pressed(action) or (Debug.recording and Debug.pressed_during_pause(action)):
			_timers[action] = DODGE_BUFFER_TIME if action == &"dodge" else BUFFER_TIME
			if action == &"heavy":
				heavy_axis = int(signf(strength(&"move_down") - strength(&"move_up")))
			if action == &"dodge":
				dodge_direction = int(signf(horizontal))
	if TimeDirector.hitstop_active or _timers.is_empty():
		return
	var dt := TimeDirector.real_delta(delta)
	for action: StringName in _timers.keys():
		_timers[action] -= dt
		if _timers[action] <= 0.0:
			var _removed := _timers.erase(action)


func strength(action: StringName) -> float:
	return 0.0 if blocked or _suppressed.has(action) else Input.get_action_strength(action)


func clear() -> void:
	horizontal = 0.0
	down = false
	guarding = false
	jump_released = false
	_timers.clear()
	dodge_direction = 0
	heavy_axis = 0


func consume(action: StringName) -> bool:
	if not TimeDirector.hitstop_active and is_buffered(action) and _timers.erase(action):
		if Debug.recording:
			Debug.history.consumed(action)
		return true
	return false


func is_buffered(action: StringName) -> bool:
	return _timers.get(action, 0.0) > 0.0


func debug_text() -> String:
	if _timers.is_empty():
		return "-"
	var parts: Array[String] = []
	for action: StringName in _timers:
		parts.append("%s(%.2f)" % [action, _timers[action]])
	return " ".join(parts)
