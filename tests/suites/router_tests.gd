extends TestCase

# Suite dédiée au routeur : flux, porte de transition, saisie et inspection.

const Signals := preload("res://scripts/components/signal_link.gd")
const ActionRouter := preload("res://scripts/ui/router/action_router.gd")
const NavigationFlow := preload("res://scripts/ui/router/navigation_flow.gd")
const PauseFlow := preload("res://scripts/ui/router/pause_flow.gd")
const ResultFlow := preload("res://scripts/ui/router/result_flow.gd")
const RouterInput := preload("res://scripts/ui/router/router_input.gd")
const TransitionGate := preload("res://scripts/ui/router/transition_gate.gd")
const World := preload("res://scripts/levels/world_manager.gd")


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	_test_action_router()
	await _test_title_load_failure()
	await _test_navigation_flow()
	await _test_pause_flow()
	await _test_router_input()
	await _test_inspector()
	await _test_world_then_title_failure()
	print("ROUTER ", failures)
	tree.quit(1 if failures else 0)


func _test_action_router() -> void:
	var router := ActionRouter.new()
	var calls: Array[String] = []
	var payloads: Array[Variant] = []
	router.bind(&"simple", func() -> void: calls.append("simple"))
	router.bind_payload(&"payload", func(value: Variant) -> void:
		calls.append("payload")
		payloads.append(value))
	check("ActionRouter : action simple", router.dispatch(&"simple", null))
	check("ActionRouter : handler simple appelé", calls == ["simple"])
	var data := {"level_id": "level_01"}
	check("ActionRouter : action avec payload", router.dispatch(&"payload", data))
	check("ActionRouter : payload transmis", calls == ["simple", "payload"]
			and payloads.size() == 1 and str(payloads[0]) == str(data))
	var previous := Engine.print_error_messages
	Engine.print_error_messages = false
	var handled := router.dispatch(&"inconnue", null)
	Engine.print_error_messages = previous
	check("ActionRouter : action inconnue refusée", not handled)


func _test_title_load_failure() -> void:
	var layer := CanvasLayer.new()
	tree.root.add_child(layer)
	var modals := UIModals.new(layer)
	var gate := TransitionGate.new(modals, tree,
			TransitionGate.TITLE_SCENE, TransitionGate.GAMEPLAY_SCENE,
			func(_path: String) -> PackedScene: return null)
	var toasts: Array[String] = []
	Signals.attach(gate.toast_requested, func(message: String) -> void: toasts.append(message))
	GameState.pending_travel = {"level_id": "level_01", "room_cell": Vector2i.ZERO}
	gate.return_to_title()
	check("Titre : chargement ouvert", modals.has_loading() and modals.is_blocking())
	var settled := await wait_until(func() -> bool: return not modals.has_loading(), 120)
	check("Titre : échec libère la modale", settled and not modals.is_blocking())
	check("Titre : échec vide le voyage en attente", GameState.pending_travel.is_empty())
	check("Titre : échec signalé par toast",
			toasts.size() == 1 and toasts[0].contains("title_screen.tscn"))
	layer.queue_free()
	await ticks(2)


func _test_navigation_flow() -> void:
	var layer := CanvasLayer.new()
	tree.root.add_child(layer)
	var menu := MenuStack.new()
	tree.root.add_child(menu)
	menu.setup(layer)
	var actions := ActionRouter.new()
	var navigation := NavigationFlow.new()
	navigation.setup(menu, actions)
	var title_requests: Array[bool] = []
	Signals.attach(navigation.title_requested, func() -> void: title_requests.append(true))
	var screen := navigation.push_screen(&"N03")
	await ticks(2)
	check("NavigationFlow : écran poussé",
			screen != null and navigation.has_screen(&"N03") and navigation.screens().size() == 1)
	navigation.pop_screen()
	await ticks(2)
	check("NavigationFlow : écran dépilé",
			not navigation.has_screen(&"N03") and navigation.screens().is_empty())
	var result := navigation.push_screen(&"N09")
	await ticks(2)
	check("NavigationFlow : résultat détecté", result != null and navigation.showing_result())
	navigation.pop_screen()
	check("NavigationFlow : sortie du résultat vers le titre",
			title_requests.size() == 1 and navigation.has_screen(&"N09"))
	navigation.clear()
	await ticks(2)
	var boot := MenuScreen.new()
	boot.screen_id = &"N00"
	tree.root.add_child(boot)
	tree.current_scene = boot
	actions.bind(&"test.boot", func() -> void: pass)
	navigation.sync_boot_screen()
	boot.request_action(&"test.boot", null)
	await ticks(1)
	check("NavigationFlow : écran de démarrage connecté",
			navigation.last_action == "test.boot")
	tree.current_scene = null
	boot.queue_free()
	menu.queue_free()
	layer.queue_free()
	await ticks(2)


func _test_pause_flow() -> void:
	var layer := CanvasLayer.new()
	tree.root.add_child(layer)
	var menu := MenuStack.new()
	tree.root.add_child(menu)
	menu.setup(layer)
	var modals := UIModals.new(layer)
	var results := ResultFlow.new()
	var pause := PauseFlow.new()
	pause.setup(menu, results, modals, tree)
	check("PauseFlow : état initial", not tree.paused)
	pause.open()
	check("PauseFlow : ouverture N02", tree.paused and pause.has_screen(&"N02"))
	pause.open()
	check("PauseFlow : pas de doublon N02", menu.screens().size() == 1)
	pause.close()
	check("PauseFlow : fermeture libère", not tree.paused and menu.screens().is_empty())
	PauseCoordinator.acquire(PauseCoordinator.DEBUG)
	pause.open()
	check("PauseFlow : pause imbriquée ouverte", tree.paused and pause.has_screen(&"N02"))
	PauseCoordinator.release(PauseCoordinator.DEBUG)
	check("PauseFlow : la pause menu maintient la pause", tree.paused)
	pause.close()
	check("PauseFlow : libération complète", not tree.paused)
	modals.confirm("TEST", "TEST", Callable())
	await ticks(2)
	check("PauseFlow : modale bloquante", modals.is_blocking())
	pause.open()
	check("PauseFlow : ouverture refusée sous modale",
			not pause.has_screen(&"N02") and not tree.paused)
	modals.confirm_modal().cancel_button().pressed.emit()
	await ticks(2)
	modals.toast("TEST")
	var result := menu.push_screen(&"N09")
	await ticks(2)
	check("PauseFlow : écran de résultat présent", result != null)
	pause.open()
	check("PauseFlow : ouverture refusée sur résultat",
			result != null and not pause.has_screen(&"N02"))
	menu.clear()
	await ticks(2)
	menu.queue_free()
	layer.queue_free()
	await ticks(2)


func _test_router_input() -> void:
	var input := RouterInput.new()
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	check("RouterInput : Échap physique reconnu", input.is_cancel_event(escape))
	var pad := InputEventJoypadButton.new()
	pad.button_index = MenuInput.JOY_CANCEL
	pad.pressed = true
	check("RouterInput : B manette reconnu", input.is_cancel_event(pad))
	var other := InputEventKey.new()
	other.physical_keycode = KEY_F
	other.pressed = true
	check("RouterInput : autre touche ignorée", not input.is_cancel_event(other))

	var ui := UIRouter
	var previous_cancel: Array[InputEvent] = InputMap.action_get_events(&"ui_cancel")
	InputMap.action_erase_events(&"ui_cancel")
	var _pushed := ui.push_screen(&"N03")
	await ticks(2)
	await _send_key(KEY_ESCAPE)
	check("RouterInput : Échap dépile malgré le remappage",
			not ui.has_screen(&"N03") and ui.screens().is_empty())
	for event: InputEvent in previous_cancel:
		InputMap.action_add_event(&"ui_cancel", event)

	var game := Node.new()
	game.name = "GameTest"
	tree.root.add_child(game)
	tree.current_scene = game
	await _send_key(KEY_ESCAPE)
	check("RouterInput : Échap ouvre la pause en jeu",
			ui.has_screen(&"N02") and tree.paused)
	ui.close_pause()
	await ticks(2)
	tree.current_scene = null
	game.queue_free()
	await ticks(2)

	var _result := ui.push_screen(&"N09")
	await ticks(2)
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_B
	press.pressed = true
	Input.parse_input_event(press)
	await tree.process_frame
	await tree.process_frame
	var release := InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_B
	release.pressed = false
	Input.parse_input_event(release)
	var settled := await wait_until(
			func() -> bool: return _title_settled(), 240)
	check("RouterInput : B manette quitte le résultat vers le titre", settled)


func _test_inspector() -> void:
	var ui := UIRouter
	ui._on_screen_action(MenuActions.PAUSE_RESUME, null)
	var report := ui.inspect_ui()
	var keys_ok := true
	for key: String in ["scene", "stack", "modal", "pause", "focus", "hover",
			"device", "last_action", "locale"]:
		keys_ok = keys_ok and report.has(key)
	check("RouterInspector : structure complète", keys_ok)
	check("RouterInspector : dernière action", str(report["last_action"]) == "pause.resume"
			and ui.last_action == "pause.resume")
	var _pushed := ui.push_screen(&"N03")
	await ticks(2)
	var with_screen := ui.inspect_ui()
	check("RouterInspector : pile reflète N03",
			str(with_screen["stack"]).contains("N03")
			and str(with_screen["modal"]) == "NONE")
	ui.pop_screen()
	await ticks(2)


func _test_world_then_title_failure() -> void:
	var transition := UIRouter._app.transition
	transition.scene_loader = func(_path: String) -> PackedScene: return null
	GameState.pending_travel = {}
	var broken := (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as World
	broken.start_level = "secteur_introuvable"
	tree.root.add_child(broken)
	for i in 180:
		await ticks(1)
		if not broken._transitioning and not UIRouter.is_blocking():
			break
	check("Échec salle + titre : transition libérée", not broken._transitioning)
	check("Échec salle + titre : joueur réactivé", broken.player.can_process())
	check("Échec salle + titre : fondu refermé",
			not broken.fade_rect.visible and is_zero_approx(broken.fade_rect.modulate.a))
	check("Échec salle + titre : aucune modale bloquante", not UIRouter.is_blocking())
	broken.queue_free()
	transition.scene_loader = Callable()
	UIRouter.clear_stack()
	await ticks(2)


func _title_settled() -> bool:
	return not UIRouter.is_blocking() and UIRouter.screens().is_empty() \
			and tree.current_scene is MenuScreen


func _send_key(keycode: int) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = keycode as Key
	down.pressed = true
	Input.parse_input_event(down)
	await tree.process_frame
	var up := InputEventKey.new()
	up.physical_keycode = keycode as Key
	up.pressed = false
	Input.parse_input_event(up)
	await tree.process_frame
