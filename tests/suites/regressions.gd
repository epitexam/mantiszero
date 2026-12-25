extends TestCase

const Signals := preload("res://scripts/components/signal_link.gd")

const Panels := preload("res://scripts/ui/debug/entity_panels.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const DodgePath := preload("res://scripts/ui/debug/dodge_projection.gd")

var box_draws := 0


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	if tree.change_scene_to_file("res://scenes/levels/sandbox.tscn") != OK:
		tree.quit(1)
		return
	await tree.scene_changed
	var player: Player = tree.current_scene.get_node("Player")
	var grunt: Grunt = tree.current_scene.get_node("Grunt")
	var debug := Debug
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
	Signals.attach(player.hurtbox.draw, func() -> void: box_draws += 1)
	debug.toggle()
	await tree.process_frame
	await tree.process_frame
	var opened := box_draws
	debug.toggle_pause()
	debug.toggle_layer(&"boxes")
	await tree.process_frame
	await tree.process_frame
	check("F1 redessine en pause", opened > 0 and box_draws > opened)
	debug.toggle_layer(&"boxes")
	debug.release_pause()
	var panels: Panels = debug.overlay().get_node("EntityPanels") as Panels
	debug.toggle_layer(&"labels")
	debug.toggle_layer(&"velocities")
	await ticks(2)
	check("F4 indépendant du guide", panels.is_physics_processing() and panels.guides.is_empty())
	debug.toggle_layer(&"velocities")
	check("Calques inactifs au repos", not panels.is_physics_processing())
	debug.toggle_layer(&"labels")
	(debug.overlay() as DebugOverlay).focus_filter()
	await tree.process_frame
	var start: Vector2 = player.position
	for action: StringName in ["attack", "jump", "move_right", "dodge"]:
		Input.action_press(action)
	await ticks(4)
	check("Filtre sans action de jeu", player.position.is_equal_approx(start)
			and player.state_machine.current_state.name == "Idle" and not player.input_buffer.is_buffered("attack"))
	debug.toggle()
	await ticks(4)
	check("Aucun résidu de frappe ni de déplacement", player.position.is_equal_approx(start))
	for action: StringName in ["attack", "jump", "move_right", "dodge"]:
		Input.action_release(action)
	await ticks(2)
	Input.action_press("move_right")
	await ticks(4)
	Input.action_release("move_right")
	check("Commandes rétablies", player.position.x > start.x)
	await check_movement(player, grunt)
	check_settings()
	await check_results()
	print("RÉGRESSIONS ", failures)
	tree.quit(1 if failures else 0)


func check_settings() -> void:
	var settings := SettingsManager
	var path := "user://bad_controls_%d.cfg" % OS.get_process_id()
	var cfg := ConfigFile.new()
	cfg.set_value("input", "dodge", "bad data")
	cfg.set_value("input", "attack", [InputEventKey.new()])
	cfg.set_value("input", "unknown", [])
	cfg.set_value("video", "fps_limit", [])
	check("Création des réglages", cfg.save(path) == OK)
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
	check("Relecture des réglages", stored.load(path) == OK)
	check("Autres entrées préservées", str(stored.get_value("input", "dodge")) == "bad data")
	# Aller-retour d'un remappage.
	var remapped := InputEventKey.new()
	remapped.physical_keycode = KEY_Q
	InputBindingRegistry.set_binding(&"jump", 0, remapped)
	check("Sauvegarde du remappage",
			settings.save_input_overrides(InputBindingRegistry.GAMEPLAY_ACTIONS, path) == OK)
	InputMap.load_from_project_settings()
	MenuInput.ensure_defaults()
	settings.load_settings(path)
	settings.apply_input_overrides()
	check("Remappage restauré", InputMap.action_has_event(&"jump", remapped))
	check("Nettoyage des réglages", DirAccess.remove_absolute(path) == OK)

	# Écriture atomique, secours .bak, fichier corrompu et reset persistant.
	var store_path := "user://settings_store_%d.cfg" % OS.get_process_id()
	var backup_path := store_path + ".bak"
	settings.reset_to_defaults()
	check("Première sauvegarde des réglages", settings.save_settings(store_path) == OK)
	settings.master_volume = 0.3
	check("Seconde sauvegarde des réglages", settings.save_settings(store_path) == OK)
	var backup := ConfigFile.new()
	var backup_loaded := backup.load(backup_path) == OK
	var backup_master: float = backup.get_value("audio", "master", 0.0)
	check("Sauvegarde de secours lisible",
			backup_loaded and is_equal_approx(backup_master, 1.0))
	var corrupt := FileAccess.open(store_path, FileAccess.WRITE)
	check("Écriture d'un fichier corrompu", corrupt != null and corrupt.store_string("[audio\nmaster = {"))
	if corrupt:
		corrupt.close()
	settings.master_volume = 0.9
	settings.load_settings(store_path)
	check("Réglages corrompus remplacés par les défauts",
			is_equal_approx(settings.master_volume, 1.0) and settings.fps_limit == 60)
	settings.master_volume = 0.2
	settings.reset_to_defaults()
	check("Reset applique les défauts", is_equal_approx(settings.master_volume, 1.0))
	check("Reset sauvegardé", settings.save_settings(store_path) == OK)
	settings.master_volume = 0.2
	settings.load_settings(store_path)
	check("Reset persistant", is_equal_approx(settings.master_volume, 1.0))
	check("Répertoire absent signalé",
			settings.save_settings("user://missing_directory/settings.cfg") != OK)
	for file: String in [store_path, backup_path, store_path + ".tmp", store_path + ".bak.tmp"]:
		if FileAccess.file_exists(file):
			var _removed := DirAccess.remove_absolute(file)
	settings.load_settings()
	settings.apply_input_overrides()


func check_results() -> void:
	var router := UIRouter
	var debug := Debug
	tree.paused = true
	router.open_pause()
	router.close_pause()
	check("Pause externe préservée", tree.paused)
	tree.paused = false
	for controller: bool in [false, true]:
		if controller:
			if tree.change_scene_to_file("res://scenes/levels/sandbox.tscn") != OK:
				tree.quit(1)
				return
			await tree.scene_changed
		EventBus.mission_completed.emit(GameState.run_stats)
		await ticks(3)
		check("Bilan en pause", tree.paused and router.has_screen(&"N10"))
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
		check("Sortie du bilan au titre", tree.current_scene is MenuScreen and not tree.paused
				and not debug._postmortem and router.screens().is_empty())


func check_movement(player: Player, grunt: Grunt) -> void:
	check("Joueur du HUD", (tree.current_scene.get_node("HUD") as Hud).player == player)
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
		var predicted: Vector2 = DodgePath.new(player, true).at(1)
		player.input_buffer._timers[&"dodge"] = player.input_buffer.DODGE_BUFFER_TIME
		await ticks(1)
		var actual: bool = player.state_machine.current_state.name == &"Dodge"
		check("Esquive prévue et réelle " + mode, expected == actual
				and (not actual or predicted.distance_to(player.global_position) < 0.5))
	player.reset_room_combat()
