class_name MenuScreen
extends Control

# Base commune des écrans de menu N00-N11.
# Contrat : l'écran émet action_requested, l'UIRouter décide de la navigation.
# Aucun écran ne connaît le router ni ses écrans frères (Signal Up, Call Down).

signal action_requested(action: StringName, payload: Variant)

const Signals := preload("res://scripts/components/signal_link.gd")

@export var screen_id: StringName = &"N01"
@export var screen_title := "MENU"

var _focus_controller: MenuFocusController
var _layout_host: UiScaleHost


func _enter_tree() -> void:
	_layout_host = UiLayout.mount_surface(self)
	Signals.attach(_layout_host.layout_changed, _on_ui_layout_changed)


func _on_ui_layout_changed(_size: Vector2, _level: StringName,
		_scale: float) -> void:
	_ensure_focus_visible.call_deferred()


func _ensure_focus_visible() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not is_ancestor_of(focused):
		return
	var scroll := _scroll_ancestor(focused)
	if scroll != null:
		scroll.ensure_control_visible(focused)


func _scroll_ancestor(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node != null and node != self:
		if node is ScrollContainer:
			return node as ScrollContainer
		node = node.get_parent()
	return null


## Donne le focus au premier contrôle interactif de l'écran.
func focus_first() -> void:
	if _focus_controller != null and _focus_controller.row_count() > 0:
		_focus_controller.focus_row(0)
		return
	var first := find_next_valid_focus()
	if first != null:
		first.grab_focus.call_deferred()


## Enregistre les rangées interactives dans l'ordre visuel.
## À appeler depuis _ready() après la construction des contrôles dynamiques.
## `back` est ajouté en fin de parcours pour que les flèches l'atteignent.
func register_rows(rows: Array, back: Button = null) -> void:
	if _focus_controller == null:
		_focus_controller = MenuFocusController.new()
		_focus_controller.name = "MenuFocusController"
		add_child(_focus_controller)
	var ordered := rows.duplicate()
	if back != null:
		ordered.append(MenuRow.for_button(back))
	_focus_controller.register_rows(ordered)


## Reçoit le contexte de navigation transmis par le router.
func on_context(_context: Dictionary[StringName, Variant]) -> void:
	pass


## Émet une action vers le router.
func request_action(action: StringName, payload: Variant = null) -> void:
	action_requested.emit(action, payload)


## Recalcule la chaîne de voisins (après activation/désactivation d'une rangée).
func refresh_rows() -> void:
	if _focus_controller != null:
		_focus_controller.refresh_neighbors()


## Une sous-classe signale ici des changements non enregistrés avant fermeture.
func has_unsaved_changes() -> bool:
	return false


## Fait suivre le focus par un ScrollContainer et force la visibilité du
## contrôle focalisé (garde-fou en plus de follow_focus).
func setup_scroll_follow(scroll: ScrollContainer) -> void:
	scroll.follow_focus = true
	for node in scroll.find_children("*", "Control", true, false):
		var control := node as Control
		if control == null or control.focus_mode == Control.FOCUS_NONE:
			continue
		Signals.attach(control.focus_entered, scroll.ensure_control_visible.bind(control))
