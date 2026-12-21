extends SceneTree

var failures := 0
var box_draws := 0


func _initialize() -> void:
	run.call_deferred()


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func run() -> void:
	change_scene_to_file("res://scenes/levels/sandbox.tscn")
	await scene_changed
	var player: Node = current_scene.get_node("Player")
	var grunt: Node = current_scene.get_node("Grunt")
	var debug := root.get_node("Debug")
	player.position = Vector2(300, 656)
	grunt.position = Vector2(332, 656)
	grunt.attack_period = 999
	grunt.health.current = 4
	player.flow.tension = 100
	await ticks(18)
	check("Exécution proposée à portée", player.flow.finish_ready)
	grunt.position.x += 300
	await ticks(12)
	check("Exécution retirée hors de portée", not player.flow.finish_ready)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var overlay: PackedScene = load(debug.OVERLAY_PATH)
	overlay.instantiate().free()
	check("Calque libéré hors arbre", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == orphans)
	player.hurtbox.draw.connect(func(): box_draws += 1)
	debug.toggle()
	await process_frame
	await process_frame
	var opened := box_draws
	debug.toggle_pause()
	debug.toggle_layer(&"boxes")
	await process_frame
	await process_frame
	check("F1 redessine en pause", opened > 0 and box_draws > opened)
	debug.toggle_layer(&"boxes")
	debug.release_pause()
	var panels: Control = debug._overlay.get_node("EntityPanels")
	debug.toggle_layer(&"labels")
	debug.toggle_layer(&"velocities")
	await ticks(2)
	check("F4 indépendant du guide", panels.is_physics_processing() and panels.guides.is_empty())
	debug.toggle_layer(&"velocities")
	check("Calques inactifs au repos", not panels.is_physics_processing())
	debug.toggle_layer(&"labels")
	debug._overlay.focus_filter()
	await process_frame
	var start: Vector2 = player.position
	for action in ["attack", "jump", "move_right", "dodge"]:
		Input.action_press(action)
	await ticks(4)
	check("Filtre sans action de jeu", player.position.is_equal_approx(start)
			and player.state_machine.current_state.name == "Idle" and not player.input_buffer.is_buffered("attack"))
	debug.toggle()
	await ticks(4)
	check("Aucun résidu de frappe ni de déplacement", player.position.is_equal_approx(start))
	for action in ["attack", "jump", "move_right", "dodge"]:
		Input.action_release(action)
	await ticks(2)
	Input.action_press("move_right")
	await ticks(4)
	Input.action_release("move_right")
	check("Commandes rétablies", player.position.x > start.x)
	await check_movement(player, grunt)
	await check_settings()
	await check_results()
	print("RÉGRESSIONS ", failures)
	quit(1 if failures else 0)


func check_settings() -> void:
	var settings := root.get_node("SettingsManager")
	var path := "user://bad_controls_%d.cfg" % OS.get_process_id()
	var cfg := ConfigFile.new()
	cfg.set_value("input", "dodge", "bad data")
	cfg.set_value("input", "attack", [InputEventKey.new()])
	cfg.set_value("input", "unknown", [])
	cfg.set_value("video", "fps_limit", [])
	cfg.save(path)
	settings.load_settings(path)
	settings.apply_input_overrides()
	check("Paramètres invalides sans perte des commandes", settings.fps_limit == 60
			and InputMap.action_get_events("dodge").size() == 2 and InputMap.action_get_events("attack").size() > 0
			and not InputMap.has_action("unknown"))
	var key := InputEventKey.new()
	key.physical_keycode = KEY_P
	InputMap.action_add_event("ui_cancel", key)
	settings.reset_bindings(InputBindingRegistry.GAMEPLAY_ACTIONS)
	check("Réinitialisation limitée au gameplay", InputMap.action_has_event("ui_cancel", key))
	check("Échec d’écriture signalé", settings.save_input_overrides(InputBindingRegistry.MENU_ACTIONS,
			"user://missing_directory/config.cfg") != OK)
	check("Sauvegarde limitée au menu", settings.save_input_overrides(InputBindingRegistry.MENU_ACTIONS, path) == OK)
	var stored := ConfigFile.new()
	stored.load(path)
	check("Autres entrées préservées", stored.get_value("input", "dodge") == "bad data")
	DirAccess.remove_absolute(path)
	settings.load_settings()
	settings.apply_input_overrides()


func check_results() -> void:
	var router := root.get_node("UIRouter")
	var debug := root.get_node("Debug")
	paused = true
	router.open_pause()
	router.close_pause()
	check("Pause externe préservée", paused)
	paused = false
	for controller in [false, true]:
		if controller:
			change_scene_to_file("res://scenes/levels/sandbox.tscn")
			await scene_changed
		root.get_node("EventBus").mission_completed.emit(root.get_node("GameState").run_stats)
		await ticks(3)
		check("Bilan en pause", paused and router._has_screen(&"N10"))
		var event: InputEvent
		if controller:
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_B
			pad.pressed = true
			event = pad
		else:
			var key := InputEventKey.new()
			key.physical_keycode = KEY_ESCAPE
			key.pressed = true
			event = key
		Input.parse_input_event(event)
		await ticks(10)
		check("Sortie du bilan au titre", current_scene is MenuScreen and not paused
				and not debug._postmortem and router._stack.is_empty())


func check_movement(player: Node, grunt: Node) -> void:
	var projection: Script = load("res://scripts/ui/debug/dodge_projection.gd")
	check("Joueur du HUD", current_scene.get_node("HUD/CombatDisplay").player == player)
	grunt._set_phase(grunt.Phase.ACTIVE)
	await ticks(7)
	check("Swipe jusqu’à F6", grunt.hitbox.playing and grunt.hitbox.last_frame == 6)
	await ticks(1)
	check("Aucun scan supplémentaire à F7", not grunt.hitbox.playing)
	for mode: StringName in [&"idle", &"run", &"jump", &"fall", &"guard", &"dash", &"attack", &"wall_jump", &"slide"]:
		player.reset_room_combat()
		player.velocity = Vector2.ZERO
		player.global_position = Vector2(300, 656)
		player.wall_lock_timer = 0.0
		player.dodge_cooldown_timer = 0.0
		await ticks(3)
		player.state_machine.transition_to(mode)
		if mode == &"jump":
			await ticks(4)
		var expected: bool = player.can_dodge_next_tick()
		var predicted: Vector2 = projection.new(player, true).at(1)
		player.input_buffer._timers[&"dodge"] = player.input_buffer.DODGE_BUFFER_TIME
		await ticks(1)
		var actual: bool = player.state_machine.current_state.name == &"Dodge"
		check("Esquive prévue et réelle " + mode, expected == actual
				and (not actual or predicted.distance_to(player.global_position) < 0.5))
	player.reset_room_combat()
