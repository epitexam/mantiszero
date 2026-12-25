extends Node

# Autoload "UIRouter" : façade de navigation des menus N00-N11, pause du jeu,
# modales, toasts et écrans de chargement.
# Signal Up / Call Down : les écrans émettent action_requested, le router
# décide de la navigation et appelle leurs méthodes publiques. Les flux
# concrets vivent dans scripts/ui/router/.

signal screen_pushed(screen_id: StringName)
signal screen_popped(screen_id: StringName)

const Signals := preload("res://scripts/components/signal_link.gd")
const RouterAssembly := preload("res://scripts/ui/router/router_assembly.gd")
const TransitionGate := preload("res://scripts/ui/router/transition_gate.gd")

const MENU_LAYER := 20
const MODAL_LAYER := 30
const TITLE_SCENE := TransitionGate.TITLE_SCENE
const GAMEPLAY_SCENE := TransitionGate.GAMEPLAY_SCENE

var _app := RouterAssembly.new()

var last_action: String:
	get:
		return _app.navigation.last_action


func _ready() -> void:
	# Godot lit le thème global avant l’import des TTF. Le compléter ici pour tous les CanvasLayer.
	ThemeDB.get_project_theme().merge_with(load("res://theme/mantiszero_theme.tres") as Theme)
	process_mode = Node.PROCESS_MODE_ALWAYS
	MenuInput.ensure_defaults()
	_app.setup(self, get_tree())
	Signals.attach(_app.screen_pushed, screen_pushed.emit)
	Signals.attach(_app.screen_popped, screen_popped.emit)


func _unhandled_input(event: InputEvent) -> void:
	_app.input.unhandled_input(event)


# --- Pile de navigation ---

func push_screen(id: StringName,
		context: Dictionary[StringName, Variant] = {}) -> MenuScreen:
	return _app.navigation.push_screen(id, context)


func pop_screen() -> void:
	_app.navigation.pop_screen()


func clear_stack(keep_paused := false) -> void:
	_app.clear_stack(keep_paused)


func has_screen(id: StringName) -> bool:
	return _app.navigation.has_screen(id)


func screens() -> Array[MenuScreen]:
	return _app.navigation.screens()


func menu_stack() -> MenuStack:
	return _app.navigation.menu_stack()


# --- Pause ---

func open_pause() -> void:
	_app.pause.open()


func close_pause() -> void:
	_app.pause.close()


func toggle_pause() -> void:
	_app.pause.toggle()


# --- Flux de jeu ---

func continue_game(path := GameState.campaign_path) -> void:
	_app.campaign.continue_game(path)


func new_game() -> void:
	_app.campaign.new_game()


func deploy(level_id: String, cell: Vector2i, mode: StringName = &"new") -> void:
	_app.campaign.deploy(level_id, cell, mode)


func return_to_title() -> void:
	_app.transition.return_to_title()


func restart_game() -> void:
	_app.campaign.restart_game(get_tree().current_scene)


func deploy_next_sector() -> void:
	_app.campaign.deploy_next_sector()


func replay_sector() -> void:
	_app.campaign.replay_sector()


func request_quit() -> void:
	_app.campaign.request_quit()


# --- Modales, chargement & inspection ---

func confirm(title: String, message: String, on_confirm: Callable,
		on_cancel := Callable()) -> void:
	_app.view.modals.confirm(title, message, on_confirm, on_cancel)


func toast(message: String) -> void:
	_app.view.modals.toast(message)


func show_loading(path: String, title := "LOADING") -> void:
	_app.transition.show_loading(path, title)

func is_blocking() -> bool:
	return _app.view.modals.is_blocking()


func confirm_modal() -> ConfirmModal:
	return _app.view.modals.confirm_modal()


func inspect_ui() -> Dictionary:
	return _app.inspector.build(last_action)


# --- Compatibilité interne (tests et anciens appelants) ---

func _on_screen_action(action: StringName, payload: Variant) -> void:
	_app.navigation.dispatch_action(action, payload)


func _sync_boot_screen() -> void:
	_app.navigation.sync_boot_screen()
