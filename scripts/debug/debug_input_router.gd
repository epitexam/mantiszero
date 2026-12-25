extends RefCounted

# Traduction des événements clavier du panneau debug : raccourcis physiques,
# debug_toggle, export Ctrl+F12 et profils caméra. Les actions sont émises
# sous forme d'intentions pour rester testables sans le contrôleur.

signal report_requested
signal toggle_requested(field_mode: bool)
signal action_requested(action: StringName)
signal camera_profile_requested(slot: int)

const Shortcuts := preload("res://scripts/debug/debug_shortcuts.gd")

var available := true
var blocked := false
var open := false

var _host: CanvasLayer


func setup(host: CanvasLayer) -> void:
	_host = host


func set_available(value: bool) -> void:
	available = value


func set_blocked(value: bool) -> void:
	blocked = value


func set_open(value: bool) -> void:
	open = value


func handle(event: InputEvent) -> void:
	if not available or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.ctrl_pressed \
			and key.physical_keycode == KEY_F12:
		report_requested.emit()
		_mark_handled()
		return
	if not _host.visible or blocked:
		return
	if not key.pressed or key.echo:
		return
	var viewport := _host.get_viewport()
	if viewport.is_input_handled():
		return
	if event.is_action_pressed(&"debug_toggle"):
		toggle_requested.emit(key.shift_pressed)
		_mark_handled()
		return
	if not open:
		return
	var action := Shortcuts.action_for(key.physical_keycode)
	if not action.is_empty():
		action_requested.emit(action)
		_mark_handled()
		return
	var slot := Shortcuts.camera_profile_for(key.physical_keycode)
	if slot >= 0:
		camera_profile_requested.emit(slot)
		_mark_handled()


func _mark_handled() -> void:
	_host.get_viewport().set_input_as_handled()
