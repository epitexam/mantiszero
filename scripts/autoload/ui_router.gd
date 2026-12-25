extends Node

# Autoload "UIRouter" : façade de navigation des menus N00-N11, pause du jeu,
# modales, toasts et écrans de chargement.
# Signal Up / Call Down : les écrans émettent action_requested, le router
# décide de la navigation et appelle leurs méthodes publiques. Les flux
# concrets vivent dans scripts/ui/router/.

signal screen_pushed(screen_id: StringName)
signal screen_popped(screen_id: StringName)

const Signals := preload("res://scripts/components/signal_link.gd")
const MenuPause := preload("res://scripts/ui/menu_pause.gd")
const CampaignFlow := preload("res://scripts/ui/router/campaign_flow.gd")
const ResultFlow := preload("res://scripts/ui/router/result_flow.gd")
const TransitionGate := preload("res://scripts/ui/router/transition_gate.gd")
const ActionRouter := preload("res://scripts/ui/router/action_router.gd")

const MENU_LAYER := 20
const MODAL_LAYER := 30
const TITLE_SCENE := TransitionGate.TITLE_SCENE
const GAMEPLAY_SCENE := TransitionGate.GAMEPLAY_SCENE

var _campaign := CampaignFlow.new()
var _results := ResultFlow.new()
var _actions := ActionRouter.new()
var _pause := MenuPause.new()
var last_action := ""

var _menu_layer: CanvasLayer
var _modal_layer: CanvasLayer
var _menu: MenuStack
var _modals: UIModals
var _transition: TransitionGate


func _ready() -> void:
	# Godot lit le thème global avant l’import des TTF. Le compléter ici pour tous les CanvasLayer.
	ThemeDB.get_project_theme().merge_with(load("res://theme/mantiszero_theme.tres") as Theme)
	process_mode = Node.PROCESS_MODE_ALWAYS
	MenuInput.ensure_defaults()
	_menu_layer = CanvasLayer.new()
	_menu_layer.name = "MenuLayer"
	_menu_layer.layer = MENU_LAYER
	add_child(_menu_layer)
	_menu = MenuStack.new()
	_menu.name = "MenuStack"
	add_child(_menu)
	_menu.setup(_menu_layer, func() -> bool: return not _results.is_ending())
	Signals.attach(_menu.screen_added, _on_screen_added)
	Signals.attach(_menu.screen_removed, _on_screen_removed)
	Signals.attach(_menu.screen_pushed, screen_pushed.emit)
	Signals.attach(_menu.screen_popped, screen_popped.emit)
	_modal_layer = CanvasLayer.new()
	_modal_layer.name = "ModalLayer"
	_modal_layer.layer = MODAL_LAYER
	add_child(_modal_layer)
	_modals = UIModals.new(_modal_layer)
	Signals.attach(_modals.blocking_changed, _set_menu_blocked)
	Signals.attach(EventBus.controller_disconnected, _on_controller_disconnected)
	Signals.attach(EventBus.player_died, _on_player_died)
	Signals.attach(EventBus.mission_completed, _on_mission_completed)
	Signals.attach(EventBus.travel_failed, _on_travel_failed)
	_transition = TransitionGate.new(_modals, get_tree())
	Signals.attach(_transition.scene_committed, clear_stack)
	Signals.attach(_transition.toast_requested, toast)
	Signals.attach(_campaign.travel_requested, _transition.request_travel)
	Signals.attach(_campaign.screen_requested, _open_screen)
	Signals.attach(_campaign.confirm_requested, confirm)
	Signals.attach(_campaign.toast_requested, toast)
	Signals.attach(_campaign.quit_requested, _quit)
	Signals.attach(_campaign.reload_requested, _reload_scene)
	Signals.attach(_results.show_requested, _show_result)
	_bind_actions()
	# La scène de démarrage (N00) n'est pas poussée par le router : on connecte
	# son action_requested pour que ses boutons puissent naviguer.
	Signals.attach(get_tree().scene_changed, _sync_boot_screen)
	_sync_boot_screen.call_deferred()


func _bind_actions() -> void:
	_actions.bind(MenuActions.BACK, pop_screen)
	_actions.bind(MenuActions.MAIN_MENU, _open_screen.bind(&"N01"))
	_actions.bind(MenuActions.SETTINGS, _open_screen.bind(&"N03"))
	_actions.bind(MenuActions.VIDEO, _open_screen.bind(&"N04"))
	_actions.bind(MenuActions.KEYBINDS, _open_screen.bind(&"N06"))
	_actions.bind(MenuActions.MENU_CONTROLS, _open_screen.bind(&"N07"))
	_actions.bind(MenuActions.CREDITS, _open_screen.bind(&"N11"))
	_actions.bind(MenuActions.LEVEL_SELECT, _open_screen.bind(&"N05"))
	_actions.bind(MenuActions.PAUSE_RESUME, close_pause)
	_actions.bind(MenuActions.GAME_RESTART, restart_game)
	_actions.bind(MenuActions.GAME_NEXT_SECTOR, deploy_next_sector)
	_actions.bind(MenuActions.GAME_REPLAY, replay_sector)
	_actions.bind_payload(MenuActions.GAME_DEPLOY, _request_deploy)
	_actions.bind(MenuActions.GAME_QUIT, request_quit)
	_actions.bind(MenuActions.CONTINUE, continue_game)
	_actions.bind(MenuActions.NEW_GAME, new_game)
	_actions.bind(MenuActions.TITLE, return_to_title)
	_actions.bind(MenuActions.SETTINGS_APPLY, _apply_settings)
	_actions.bind(MenuActions.SETTINGS_RESET, _reset_settings)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if _modals.is_blocking():
		return
	if _is_cancel_event(event) and _showing_result():
		get_viewport().set_input_as_handled()
		return_to_title()
	elif _is_cancel_event(event) and not _menu.is_empty():
		pop_screen()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _menu.is_empty() and not get_tree().current_scene is MenuScreen:
		open_pause()
		get_viewport().set_input_as_handled()


# Échap et B manette sont des sorties universelles, même si l'InputMap a été
# remappé : on ne dépend jamais entièrement de ui_cancel pour quitter un menu.
func _is_cancel_event(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_cancel"):
		return true
	if event is InputEventKey:
		return (event as InputEventKey).physical_keycode == KEY_ESCAPE
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index == MenuInput.JOY_CANCEL
	return false


# --- Pile de navigation ---

# Connecte l'écran racine (scène principale N00) quand il apparaît, et le
# reconnecte après un changement de scène. Les écrans empilés sont connectés
# par push_screen().
func _sync_boot_screen() -> void:
	if not is_inside_tree():
		return
	var boot := _menu.sync_boot_screen()
	if boot == null:
		return
	if not boot.action_requested.is_connected(_on_screen_action):
		Signals.attach(boot.action_requested, _on_screen_action)


func push_screen(id: StringName,
		context: Dictionary[StringName, Variant] = {}) -> MenuScreen:
	return _menu.push_screen(id, context)


func _on_screen_added(screen: MenuScreen) -> void:
	if screen.screen_id == &"N02":
		_sync_debug_layer(is_blocking())
	Signals.attach(screen.action_requested, _on_screen_action)


func _on_screen_removed(screen: MenuScreen) -> void:
	if screen.screen_id == &"N02":
		_sync_debug_layer(is_blocking())
		_pause.release()


func _open_screen(id: StringName) -> void:
	if not push_screen(id):
		toast(tr("LOAD FAILED"))


func _showing_result() -> bool:
	return _menu.has_screen(&"N09") or _menu.has_screen(&"N10")


func pop_screen() -> void:
	if _showing_result():
		return_to_title()
		return
	var top := _menu.top_screen()
	if top != null and top.has_unsaved_changes():
		confirm(tr("DISCARD CHANGES?"), tr("Modified bindings will be restored."), _discard_and_pop)
		return
	var _popped := _menu.pop_screen()


func _discard_and_pop() -> void:
	var _popped := _menu.pop_screen()


func clear_stack(keep_paused := false) -> void:
	if _showing_result():
		EventBus.result_closed.emit()
	_menu.clear()
	_sync_debug_layer(is_blocking())
	if not keep_paused:
		_pause.release()


func has_screen(id: StringName) -> bool:
	return _menu.has_screen(id)


func screens() -> Array[MenuScreen]:
	return _menu.screens()


func menu_stack() -> MenuStack:
	return _menu


# --- Pause ---

func open_pause() -> void:
	if has_screen(&"N02") or _results.is_ending() or _showing_result() or is_blocking():
		return
	_pause.acquire(get_tree())
	if push_screen(&"N02") == null:
		_pause.release()


func close_pause() -> void:
	while has_screen(&"N02") and not _showing_result():
		pop_screen()


func toggle_pause() -> void:
	if has_screen(&"N02"):
		close_pause()
	else:
		open_pause()


# --- Flux de jeu ---

func continue_game(path := GameState.campaign_path) -> void:
	_campaign.continue_game(path)


func new_game() -> void:
	_campaign.new_game()


func deploy(level_id: String, cell: Vector2i, mode: StringName = &"new") -> void:
	_campaign.deploy(level_id, cell, mode)


func return_to_title() -> void:
	_transition.return_to_title()


func restart_game() -> void:
	_campaign.restart_game(get_tree().current_scene)


func deploy_next_sector() -> void:
	_campaign.deploy_next_sector()


func replay_sector() -> void:
	_campaign.replay_sector()


func request_quit() -> void:
	_campaign.request_quit()


func _request_deploy(payload: Variant) -> void:
	_campaign.request_deploy(payload)


func _quit() -> void:
	get_tree().quit()


func _reload_scene() -> void:
	if _transition.reload_scene():
		clear_stack()


func _apply_settings() -> void:
	toast(tr("SETTINGS SAVED") if SettingsManager.save_settings() == OK else tr("SAVE FAILED"))


func _reset_settings() -> void:
	SettingsManager.reset_to_defaults()
	toast(tr("SETTINGS RESET"))


# --- Modales & toasts ---

func confirm(title: String, message: String, on_confirm: Callable,
		on_cancel := Callable()) -> void:
	_modals.confirm(title, message, on_confirm, on_cancel)


func toast(message: String) -> void:
	_modals.toast(message)


# --- Chargement de scène ---

func show_loading(path: String, title := "LOADING") -> void:
	_transition.show_loading(path, title)


## Vrai tant qu'une modale ou un chargement bloque les menus sous-jacents.
func is_blocking() -> bool:
	return _modals.is_blocking()


func confirm_modal() -> ConfirmModal:
	return _modals.confirm_modal()


func _set_menu_blocked(blocked: bool) -> void:
	if _menu == null:
		return
	_sync_debug_layer(blocked)
	_menu.set_blocked(blocked)


# Le calque N08 passe devant les menus et les modales. Le masquer sans
# fermer ses panneaux conserve la disposition et la trace de combat.
func _sync_debug_layer(modal_open: bool) -> void:
	EventBus.debug_layer_requested.emit(not modal_open and not has_screen(&"N02"))


# --- Dispatch des actions d'écran ---

func _on_screen_action(action: StringName, payload: Variant) -> void:
	last_action = String(action)
	var _handled := _actions.dispatch(action, payload)


# --- Fins de partie ---

func _on_player_died() -> void:
	_finish_run(&"N09")


func _on_mission_completed(_stats: Dictionary[StringName, int]) -> void:
	_finish_run(&"N10")


func _on_travel_failed(message: String, fatal: bool) -> void:
	toast(message)
	if fatal:
		return_to_title()


func _finish_run(id: StringName) -> void:
	if not _results.finish(id, _showing_result(), _modals.has_loading()):
		return
	_pause.acquire(get_tree())


func _show_result(id: StringName) -> void:
	_results.prepare_result()
	_modals.dismiss()
	clear_stack(true)
	_results.complete_result()
	_open_screen(id)


func inspect_ui() -> Dictionary:
	var stack: Array[String] = []
	for screen: MenuScreen in _menu.screens():
		stack.append(screen.screen_id)
	var focus := get_viewport().gui_get_focus_owner()
	var hovered := get_viewport().gui_get_hovered_control()
	var scene := get_tree().current_scene
	var modal := _modals.modal_state()
	var owner_name := "NONE"
	if get_tree().paused:
		owner_name = "DEBUG" if PauseCoordinator.is_held(PauseCoordinator.DEBUG) else (stack[-1] if stack else modal)
		if owner_name == "NONE":
			owner_name = "EXTERNAL"
	return {
		"scene": String(scene.name) if scene else "-",
		"stack": PackedStringArray(stack), "modal": modal, "pause": owner_name,
		"focus": str(focus.get_path()) if focus else "",
		"hover": str(hovered.get_path()) if hovered else "",
		"device": String(InputPromptManager.current_device),
		"last_action": last_action, "locale": TranslationServer.get_locale(),
	}


func _on_controller_disconnected() -> void:
	if _menu.is_empty() and not is_blocking() and not _results.is_ending():
		_pause.acquire(get_tree())
		confirm(tr("CONTROLLER DISCONNECTED"),
				tr("Reconnect the controller or continue with keyboard."),
				_pause.release, _pause.release)
	else:
		toast(tr("CONTROLLER DISCONNECTED"))
