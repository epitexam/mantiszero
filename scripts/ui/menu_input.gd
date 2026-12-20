class_name MenuInput
extends RefCounted

# Garantit que les actions de navigation disposent d'un binding manette.
# Les actions built-in de Godot 4.8 n'en ont pas par défaut (ui_accept n'a que
# Entrée/Espace, ui_cancel qu'Échap) : on les injecte à chaque boot, l'InputMap
# runtime n'étant jamais sauvegardé par le moteur (doc Godot 4.8).

const JOY_ACCEPT := JOY_BUTTON_A
const JOY_CANCEL := JOY_BUTTON_B


static func ensure_defaults() -> void:
	_ensure_button(&"ui_accept", JOY_ACCEPT)
	_ensure_button(&"ui_cancel", JOY_CANCEL)
	_ensure_button(&"ui_focus_next", JOY_BUTTON_RIGHT_SHOULDER)
	_ensure_button(&"ui_focus_prev", JOY_BUTTON_LEFT_SHOULDER)


static func _ensure_button(action: StringName, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventJoypadButton.new()
	event.button_index = button
	for existing in InputMap.action_get_events(action):
		if existing.is_match(event):
			return
	InputMap.action_add_event(action, event)
