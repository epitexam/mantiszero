class_name MenuRow
extends RefCounted

# Description d'une rangée focusable pour MenuFocusController.
# `control` est l'unique arrêt de focus de la rangée (les contrôles internes
# passent en FOCUS_NONE). `activate` et `adjust` sont optionnels.

var control: Control
var activate: Callable
var adjust: Callable


func _init(p_control: Control, p_activate := Callable(), p_adjust := Callable()) -> void:
	control = p_control
	activate = p_activate
	adjust = p_adjust


## Rangée simple : un bouton qui gère lui-même ui_accept.
static func for_button(button: BaseButton) -> MenuRow:
	return MenuRow.new(button)


## Rangée composite : le script du composant expose row_activate / row_adjust.
static func for_composite(p_control: Control) -> MenuRow:
	return MenuRow.new(
		p_control,
		func() -> void: p_control.call("row_activate"),
		func(direction: int) -> void: p_control.call("row_adjust", direction))
