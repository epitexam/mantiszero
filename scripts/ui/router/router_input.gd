extends RefCounted

# Saisie globale du routeur : Échap/B manette, sortie des résultats et
# ouverture de la pause. La décision est centralisée et testable hors scène.

const NavigationFlow := preload("res://scripts/ui/router/navigation_flow.gd")
const PauseFlow := preload("res://scripts/ui/router/pause_flow.gd")
const TransitionGate := preload("res://scripts/ui/router/transition_gate.gd")

var _host: Node
var _tree: SceneTree
var _menu: MenuStack
var _modals: UIModals
var _navigation: NavigationFlow
var _pause: PauseFlow
var _transition: TransitionGate


func setup(host: Node, tree: SceneTree, menu: MenuStack, modals: UIModals,
		navigation: NavigationFlow, pause: PauseFlow,
		transition: TransitionGate) -> void:
	_host = host
	_tree = tree
	_menu = menu
	_modals = modals
	_navigation = navigation
	_pause = pause
	_transition = transition


func unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if _modals.is_blocking():
		return
	if is_cancel_event(event) and _navigation.showing_result():
		_host.get_viewport().set_input_as_handled()
		_transition.return_to_title()
	elif is_cancel_event(event) and not _menu.is_empty():
		_navigation.pop_screen()
		_host.get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _menu.is_empty() \
			and not _tree.current_scene is MenuScreen:
		_pause.open()
		_host.get_viewport().set_input_as_handled()


# Échap et B manette sont des sorties universelles, même si l'InputMap a été
# remappé : on ne dépend jamais entièrement de ui_cancel pour quitter un menu.
func is_cancel_event(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_cancel"):
		return true
	if event is InputEventKey:
		return (event as InputEventKey).physical_keycode == KEY_ESCAPE
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index == MenuInput.JOY_CANCEL
	return false
