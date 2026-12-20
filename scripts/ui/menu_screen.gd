class_name MenuScreen
extends Control

# Base commune des écrans de menu N00-N11.
# Contrat : l'écran émet action_requested, l'UIRouter décide de la navigation.
# Aucun écran ne connaît le router ni ses écrans frères (Signal Up, Call Down).

signal action_requested(action: StringName, payload: Variant)

@export var screen_id: StringName = &"N01"
@export var screen_title := "MENU"


## Donne le focus au premier contrôle interactif de l'écran.
func focus_first() -> void:
	var first := find_next_valid_focus()
	if first != null:
		first.grab_focus()


## Reçoit le contexte de navigation transmis par le router.
func on_context(_context: Dictionary[StringName, Variant]) -> void:
	pass


## Émet une action vers le router.
func request_action(action: StringName, payload: Variant = null) -> void:
	action_requested.emit(action, payload)
