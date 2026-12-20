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


## Chaîne de focus explicite pour la navigation clavier/manette.
## Boucle sur la liste : haut/left = précédent, bas/right = suivant.
func setup_focus_chain(items: Array) -> void:
	var controls: Array[Control] = []
	controls.assign(items)
	var count := controls.size()
	if count == 0:
		return
	for index in count:
		var item := controls[index]
		var previous := controls[(index - 1 + count) % count]
		var next := controls[(index + 1) % count]
		item.focus_previous = item.get_path_to(previous)
		item.focus_next = item.get_path_to(next)
		item.focus_neighbor_top = item.get_path_to(previous)
		item.focus_neighbor_bottom = item.get_path_to(next)
		item.focus_neighbor_left = item.get_path_to(previous)
		item.focus_neighbor_right = item.get_path_to(next)
