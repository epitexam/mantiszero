extends Node

# Autoload "UIRouter" : pile de navigation des menus N00-N11, pause du jeu,
# modales, toasts et écrans de chargement.
# Signal Up / Call Down : les écrans émettent action_requested, le router
# décide de la navigation et appelle leurs méthodes publiques.

signal screen_pushed(screen_id: StringName)
signal screen_popped(screen_id: StringName)

const Signals := preload("res://scripts/components/signal_link.gd")

const MENU_LAYER := 20
const MODAL_LAYER := 30

const TITLE_SCENE := "res://scenes/ui/screens/title_screen.tscn"
const GAMEPLAY_SCENE := "res://scenes/levels/level.tscn"
const World := preload("res://scripts/levels/world_manager.gd")
const CampaignRoutes := preload("res://scripts/levels/campaign_routes.gd")
const MenuPause := preload("res://scripts/ui/menu_pause.gd")
const CONFIRM_SCENE := "res://scenes/ui/modals/confirm_modal.tscn"
const TOAST_SCENE := "res://scenes/ui/modals/toast_banner.tscn"
const LOADING_SCENE := "res://scenes/ui/modals/loading_screen.tscn"

const SCREEN_PATHS := {
	&"N00": "res://scenes/ui/screens/title_screen.tscn",
	&"N01": "res://scenes/ui/screens/main_menu.tscn",
	&"N02": "res://scenes/ui/screens/pause_menu.tscn",
	&"N03": "res://scenes/ui/screens/settings_menu.tscn",
	&"N04": "res://scenes/ui/screens/video_settings.tscn",
	&"N05": "res://scenes/ui/screens/level_select.tscn",
	&"N06": "res://scenes/ui/screens/keybindings_menu.tscn",
	&"N07": "res://scenes/ui/screens/menu_controls.tscn",
	&"N09": "res://scenes/ui/screens/game_over.tscn",
	&"N10": "res://scenes/ui/screens/mission_clear.tscn",
	&"N11": "res://scenes/ui/screens/credits.tscn",
}

var _routes := CampaignRoutes.new()
var _pause := MenuPause.new()
var _ending := false
var last_action := ""

var _menu_layer: CanvasLayer
var _modal_layer: CanvasLayer
var _stack: Array[MenuScreen] = []
var _focus_memory: Array[WeakRef] = []
var _boot_screen: MenuScreen
var _covered_scene: CanvasItem
var _covered_hud: CanvasLayer
var _confirm: ConfirmModal
var _toast: ToastBanner
var _loading: LoadingScreen
# Le catalogue fixe borne ce cache. Aucune instance d'écran n'est conservée.
var _screens: Dictionary[StringName, PackedScene] = {}
var _game_scene: PackedScene
var _confirm_callback: Callable
var _cancel_callback: Callable


func _ready() -> void:
	# Godot lit le thème global avant l’import des TTF. Le compléter ici pour tous les CanvasLayer.
	ThemeDB.get_project_theme().merge_with(load("res://theme/mantiszero_theme.tres") as Theme)
	process_mode = Node.PROCESS_MODE_ALWAYS
	MenuInput.ensure_defaults()
	_menu_layer = CanvasLayer.new()
	_menu_layer.name = "MenuLayer"
	_menu_layer.layer = MENU_LAYER
	add_child(_menu_layer)
	_modal_layer = CanvasLayer.new()
	_modal_layer.name = "ModalLayer"
	_modal_layer.layer = MODAL_LAYER
	add_child(_modal_layer)
	Signals.attach(EventBus.controller_disconnected, _on_controller_disconnected)
	Signals.attach(EventBus.player_died, _on_player_died)
	Signals.attach(EventBus.mission_completed, _on_mission_completed)
	# La scène de démarrage (N00) n'est pas poussée par le router : on connecte
	# son action_requested pour que ses boutons puissent naviguer.
	Signals.attach(get_tree().scene_changed, _sync_boot_screen)
	_sync_boot_screen.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if _loading != null and is_instance_valid(_loading) and _loading.visible:
		return
	if _confirm != null and is_instance_valid(_confirm) and _confirm.visible:
		return
	if _is_cancel_event(event) and _showing_result():
		get_viewport().set_input_as_handled()
		return_to_title()
	elif _is_cancel_event(event) and not _stack.is_empty():
		pop_screen()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _stack.is_empty() and not get_tree().current_scene is MenuScreen:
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
	if _boot_screen != null and not is_instance_valid(_boot_screen):
		_boot_screen = null
	var current := get_tree().current_scene
	if current == null or not is_instance_valid(current) or current == _boot_screen:
		return
	if not (current is MenuScreen):
		return
	_boot_screen = current as MenuScreen
	if not _boot_screen.action_requested.is_connected(_on_screen_action):
		Signals.attach(_boot_screen.action_requested, _on_screen_action)


func push_screen(id: StringName,
		context: Dictionary[StringName, Variant] = {}) -> MenuScreen:
	var path: String = SCREEN_PATHS.get(id, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("UIRouter : écran introuvable %s" % id)
		return null
	if not _screens.has(id):
		var packed := load(path) as PackedScene
		if not packed:
			return null
		_screens[id] = packed
	var scene := _screens[id]
	var screen := scene.instantiate() as MenuScreen
	if screen == null:
		return null
	_focus_memory.push_back(weakref(get_viewport().gui_get_focus_owner()))
	if not _stack.is_empty():
		var previous := _stack[-1]
		previous.visible = false
		previous.process_mode = Node.PROCESS_MODE_DISABLED
	_menu_layer.add_child(screen)
	_stack.push_back(screen)
	if id == &"N02":
		_sync_debug_layer(is_blocking())
	Signals.attach(screen.action_requested, _on_screen_action)
	screen.on_context(context)
	_animate_enter(screen)
	_focus_screen.call_deferred(screen)
	screen_pushed.emit(id)
	return screen


func _open_screen(id: StringName) -> void:
	if not push_screen(id):
		toast(tr("LOAD FAILED"))


func _showing_result() -> bool:
	return _has_screen(&"N09") or _has_screen(&"N10")


func pop_screen() -> void:
	if _showing_result():
		return_to_title()
		return
	if _stack.is_empty():
		return
	var screen: MenuScreen = _stack.pop_back()
	var id := screen.screen_id
	if _stack.is_empty():
		_restore_scene()
	_detach(screen)
	var memory: WeakRef = _focus_memory.pop_back() if not _focus_memory.is_empty() else null
	if not _stack.is_empty():
		var previous := _stack[-1]
		previous.visible = true
		previous.process_mode = Node.PROCESS_MODE_INHERIT
		_focus_screen.call_deferred(previous, memory)
	elif get_tree().current_scene is MenuScreen:
		_focus_screen.call_deferred(get_tree().current_scene, memory)
	if id == &"N02":
		_sync_debug_layer(is_blocking())
		_pause.release()
	screen_popped.emit(id)


# L’écran peut déjà avoir été fermé ou remplacé au moment du rappel.
func _focus_screen(screen: MenuScreen, memory: WeakRef = null) -> void:
	if not is_instance_valid(screen) or not screen.is_visible_in_tree():
		return
	if not _stack.is_empty() and _stack.back() != screen:
		return
	var target: Object = memory.get_ref() if memory else null
	var remembered := target as Control
	if remembered and remembered.is_visible_in_tree() and screen.is_ancestor_of(remembered):
		remembered.grab_focus()
	else:
		screen.focus_first()


func clear_stack(keep_paused := false) -> void:
	if _showing_result():
		Debug.leave_result()
	for screen: MenuScreen in _stack.duplicate():
		_detach(screen)
	_stack.clear()
	_focus_memory.clear()
	_restore_scene()
	_sync_debug_layer(is_blocking())
	if not keep_paused:
		_pause.release()


func _detach(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var parent := node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.queue_free()


func _has_screen(id: StringName) -> bool:
	for screen: MenuScreen in _stack:
		if screen.screen_id == id:
			return true
	return false


# Le HUD a son propre CanvasLayer et ne suit pas la visibilité du monde.
func _cover_scene(screen: MenuScreen) -> void:
	if _stack.is_empty() or _stack.front() != screen or is_instance_valid(_covered_scene):
		return
	var scene := get_tree().current_scene
	if screen.screen_id == &"N01" and scene is MenuScreen and (scene as MenuScreen).visible:
		_covered_scene = scene
	elif screen.screen_id == &"N02" and scene is Node2D:
		if (scene as Node2D).visible:
			_covered_scene = scene
		var hud := scene.get_node_or_null("HUD") as CanvasLayer
		if hud != null and hud.visible:
			_covered_hud = hud
			hud.hide()
	if is_instance_valid(_covered_scene):
		_covered_scene.hide()


func _restore_scene() -> void:
	if is_instance_valid(_covered_scene):
		_covered_scene.show()
	if is_instance_valid(_covered_hud) and not _ending:
		_covered_hud.show()
	_covered_scene = null
	_covered_hud = null


func _animate_enter(screen: MenuScreen) -> void:
	# La pause doit être opaque dès la première image, même en plein combat.
	if screen.screen_id == &"N02" or SettingsManager.reduced_motion:
		_cover_scene(screen)
		return
	screen.modulate.a = 0.0
	var tween := screen.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT) \
		.set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var _fade := tween.tween_property(screen, "modulate:a", 1.0, UiTokens.MOTION_ENTER)
	Signals.attach(tween.finished, _cover_scene.bind(screen))


# --- Pause ---

func open_pause() -> void:
	if _has_screen(&"N02") or _ending or _showing_result() or is_blocking():
		return
	_pause.acquire(get_tree())
	if push_screen(&"N02") == null:
		_pause.release()


func close_pause() -> void:
	while _has_screen(&"N02") and not _showing_result():
		pop_screen()


func toggle_pause() -> void:
	if _has_screen(&"N02"):
		close_pause()
	else:
		open_pause()


# --- Flux de jeu ---

func continue_game(path := GameState.campaign_path) -> void:
	var snapshot := _routes.continue_from(path)
	if snapshot.get(TravelRequest.FROM_BACKUP, false):
		toast(tr("BACKUP RESTORED"))
	if snapshot.is_empty():
		toast(tr("LOAD FAILED") if GameState.has_save(path) else tr("NO SAVE DATA"))
		return
	_request_travel(snapshot)


func new_game() -> void:
	if GameState.has_save():
		confirm("OVERWRITE SAVE",
				"The existing campaign profile will be replaced.",
				_start_new_game)
	else:
		_start_new_game()


func _start_new_game() -> void:
	_open_screen(&"N05")


func deploy(level_id: String, cell: Vector2i, mode := &"new") -> void:
	_request_travel(_routes.destination(level_id, cell, mode))


func _request_travel(request: Dictionary) -> void:
	if request.is_empty():
		toast(tr("LOAD FAILED"))
		return
	if is_instance_valid(_loading):
		return
	GameState.pending_travel = request
	show_loading(GAMEPLAY_SCENE, "SECTOR")
	if not is_instance_valid(_loading):
		GameState.pending_travel = {}


func return_to_title() -> void:
	show_loading(TITLE_SCENE, "MANTISZERO")


func restart_game() -> void:
	var world := get_tree().current_scene
	var campaign := world as World
	if campaign and not GameState.checkpoint.is_empty():
		var entry := GameState.checkpoint
		var level_id: String = entry.level_id
		var cell: Vector2i = entry.cell
		if campaign.can_restore(level_id, cell):
			_request_travel(entry.duplicate(true))
		else:
			toast(tr("LOAD FAILED"))
	elif world:
		if get_tree().reload_current_scene() == OK:
			clear_stack()
		else:
			toast(tr("LOAD FAILED"))


func deploy_next_sector() -> void:
	_request_travel(_routes.sector(false))


func replay_sector() -> void:
	_request_travel(_routes.sector(true))


func request_quit() -> void:
	confirm("QUIT TO DESKTOP", "Unsaved progress will be lost.",
			func() -> void: get_tree().quit())


# --- Modales & toasts ---

func confirm(title: String, message: String, on_confirm: Callable,
		on_cancel := Callable()) -> void:
	if _confirm == null or not is_instance_valid(_confirm):
		var scene := load(CONFIRM_SCENE) as PackedScene
		if scene == null:
			return
		_confirm = scene.instantiate() as ConfirmModal
		_modal_layer.add_child(_confirm)
		Signals.attach(_confirm.confirmed, _on_confirm_accepted)
		Signals.attach(_confirm.cancelled, _on_confirm_cancelled)
	_confirm_callback = on_confirm
	_cancel_callback = on_cancel
	_set_menu_blocked(true)
	_confirm.open(title, message)


func _on_confirm_accepted() -> void:
	_set_menu_blocked(false)
	if _confirm_callback.is_valid():
		_confirm_callback.call()
	_confirm_callback = Callable()
	_cancel_callback = Callable()


func _on_confirm_cancelled() -> void:
	_set_menu_blocked(false)
	if _cancel_callback.is_valid():
		_cancel_callback.call()
	_confirm_callback = Callable()
	_cancel_callback = Callable()


func toast(message: String) -> void:
	if _toast == null or not is_instance_valid(_toast):
		var scene := load(TOAST_SCENE) as PackedScene
		if scene == null:
			return
		_toast = scene.instantiate() as ToastBanner
		_modal_layer.add_child(_toast)
	_toast.show_message(message)


# --- Chargement de scène ---

func show_loading(path: String, title := "LOADING") -> void:
	if _loading != null and is_instance_valid(_loading):
		return
	var scene := load(LOADING_SCENE) as PackedScene
	if scene == null:
		return
	_loading = scene.instantiate() as LoadingScreen
	_modal_layer.add_child(_loading)
	Signals.attach(_loading.load_completed, _on_load_completed)
	Signals.attach(_loading.load_failed, _on_load_failed)
	_set_menu_blocked(true)
	_loading.start(path, title, "N05 // SECTOR", _game_scene if path == GAMEPLAY_SCENE else null)


func _on_load_completed(scene: PackedScene) -> void:
	_free_loading()
	_set_menu_blocked(false)
	if not scene or get_tree().change_scene_to_packed(scene) != OK:
		GameState.pending_travel = {}
		toast(tr("LOAD FAILED"))
		return
	if scene.resource_path == GAMEPLAY_SCENE:
		_game_scene = scene
	clear_stack()


func _on_load_failed(message: String) -> void:
	GameState.pending_travel = {}
	_free_loading()
	_set_menu_blocked(false)
	toast(message)


func _free_loading() -> void:
	if _loading == null or not is_instance_valid(_loading):
		_loading = null
		return
	_detach(_loading)
	_loading = null


## Vrai tant qu'une modale ou un chargement bloque les menus sous-jacents.
func is_blocking() -> bool:
	var loading_open := _loading != null and is_instance_valid(_loading) and _loading.visible
	var confirm_open := _confirm != null and is_instance_valid(_confirm) and _confirm.visible
	return loading_open or confirm_open


func _set_menu_blocked(blocked: bool) -> void:
	if _menu_layer == null:
		return
	_sync_debug_layer(blocked)
	_menu_layer.process_mode = (
		Node.PROCESS_MODE_DISABLED if blocked else Node.PROCESS_MODE_ALWAYS)


# Le calque N08 passe devant les menus et les modales. Le masquer sans
# fermer ses panneaux conserve la disposition et la trace de combat.
func _sync_debug_layer(modal_open: bool) -> void:
	Debug.visible = Debug.is_available() and not modal_open and not _has_screen(&"N02")


# --- Dispatch des actions d'écran ---

func _on_screen_action(action: StringName, payload: Variant) -> void:
	last_action = String(action)
	match action:
		MenuActions.BACK:
			pop_screen()
		MenuActions.MAIN_MENU:
			_open_screen(&"N01")
		MenuActions.SETTINGS:
			_open_screen(&"N03")
		MenuActions.VIDEO:
			_open_screen(&"N04")
		MenuActions.KEYBINDS:
			_open_screen(&"N06")
		MenuActions.MENU_CONTROLS:
			_open_screen(&"N07")
		MenuActions.CREDITS:
			_open_screen(&"N11")
		MenuActions.LEVEL_SELECT:
			_open_screen(&"N05")
		MenuActions.PAUSE_RESUME:
			close_pause()
		MenuActions.GAME_RESTART:
			restart_game()
		MenuActions.GAME_NEXT_SECTOR:
			deploy_next_sector()
		MenuActions.GAME_REPLAY:
			replay_sector()
		MenuActions.GAME_DEPLOY:
			_request_deploy(payload)
		MenuActions.GAME_QUIT:
			request_quit()
		MenuActions.CONTINUE:
			continue_game()
		MenuActions.NEW_GAME:
			new_game()
		MenuActions.TITLE:
			return_to_title()
		MenuActions.SETTINGS_APPLY:
			toast(tr("SETTINGS SAVED") if SettingsManager.save_settings() == OK else tr("SAVE FAILED"))
		MenuActions.SETTINGS_RESET:
			SettingsManager.reset_to_defaults()
			toast(tr("SETTINGS RESET"))
		_:
			push_warning("UIRouter : action inconnue %s" % action)


func _request_deploy(payload: Variant) -> void:
	if not payload is Dictionary:
		return
	var data: Dictionary = payload
	var level_id := str(data.get(TravelRequest.LEVEL_ID, "level_01"))
	var catalog := _routes.catalog
	var level := catalog.get_level(level_id) if catalog != null else null
	var label := level.display_name if level != null else level_id.to_upper()
	confirm(tr("DEPLOY TO SECTOR"),
			tr("%s // CONFIRM DEPLOYMENT") % label,
			_deploy_from_payload.bind(payload))


func _deploy_from_payload(payload: Variant) -> void:
	if not payload is Dictionary:
		return
	var data: Dictionary = payload
	var level_id: String = str(data.get(TravelRequest.LEVEL_ID, "level_01"))
	var cell := Vector2i.ZERO
	var stored: Variant = data.get(TravelRequest.CELL, Vector2i.ZERO)
	if stored is Vector2i:
		cell = stored
	elif stored is Array:
		var pair: Array = stored
		if pair.size() != 2 or not (pair[0] is int or pair[0] is float) or not (pair[1] is int or pair[1] is float):
			toast(tr("LOAD FAILED"))
			return
		var x: float = pair[0]
		var y: float = pair[1]
		cell = Vector2i(int(x), int(y))
	else:
		toast(tr("LOAD FAILED"))
		return
	deploy(level_id, cell)


# --- Périphériques ---

func _on_player_died() -> void:
	_finish_run(&"N09")


func _on_mission_completed(_stats: Dictionary[StringName, int]) -> void:
	_finish_run(&"N10")


func _finish_run(id: StringName) -> void:
	if _ending or _showing_result() or is_instance_valid(_loading):
		return
	_ending = true
	_pause.acquire(get_tree())
	# Attendre la fin de Combat.resolve pour inclure le coup fatal dans le bilan.
	_show_result.call_deferred(id)


func _show_result(id: StringName) -> void:
	TimeDirector.reset_effects()
	Debug.finish_run()
	if is_instance_valid(_toast):
		_toast.hide()
	if is_instance_valid(_confirm) and _confirm.visible:
		_confirm.close()
		_cancel_callback = Callable()
		_confirm_callback = Callable()
		_set_menu_blocked(false)
	clear_stack(true)
	_ending = false
	_open_screen(id)


func inspect_ui() -> Dictionary:
	var stack: Array[String] = []
	for screen: MenuScreen in _stack:
		stack.append(screen.screen_id)
	var focus := get_viewport().gui_get_focus_owner()
	var hovered := get_viewport().gui_get_hovered_control()
	var scene := get_tree().current_scene
	var modal := "NONE"
	if is_instance_valid(_loading) and _loading.visible:
		modal = "LOADING"
	elif is_instance_valid(_confirm) and _confirm.visible:
		modal = "CONFIRM"
	var owner_name := "NONE"
	if get_tree().paused:
		owner_name = "DEBUG" if Debug.owns_pause() else (stack[-1] if stack else modal)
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
	if _stack.is_empty() and not is_blocking() and not _ending:
		_pause.acquire(get_tree())
		confirm("CONTROLLER DISCONNECTED",
				"Reconnect the controller or continue with keyboard.",
				_pause.release, _pause.release)
	else:
		toast("CONTROLLER DISCONNECTED")
