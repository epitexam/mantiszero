extends SceneTree

# Parcours du routeur réel. Les fichiers de la partie de test sont isolés.
var failures := 0
var path := "user://campaign_test_%d.json" % OS.get_process_id()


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
	var game := root.get_node("GameState")
	var ui := root.get_node("UIRouter")
	game.campaign_path = path
	change_scene_to_file(ui.TITLE_SCENE)
	await scene_changed
	var title := current_scene
	game.set_flag("original")
	var catalog: Resource = load("res://data/levels/catalog.tres")
	var rooms: Dictionary = catalog.get_level("level_01").rooms
	var bad_cell := Vector2i(99, 99)
	rooms[bad_cell] = "res://scenes/enemies/grunt.tscn"
	for broken: String in [
		"{",
		'{"version":42,"level_id":"level_01","room_cell":[0,0],"flags":{}}',
		'{"version":1,"level_id":"level_01","room_cell":[999,999],"flags":{}}',
		'{"version":1,"level_id":"level_01","room_cell":[99,99],"flags":{}}',
	]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(broken)
		file.close()
		ui.continue_game(path)
		await ticks(6)
		check("Continuer refuse la partie invalide", current_scene == title and game.has_flag("original")
				and game.pending_travel.is_empty() and not ui.is_blocking())
	rooms.erase(bad_cell)
	game.level_id = "level_02"
	check("Écriture de test", game.save_to(path))
	game.reset()
	ui.continue_game(path)
	await ticks(55)
	var world := current_scene
	check("Continuer valide", world != title and world.get("current_room") != null
			and game.level_id == "level_02" and game.has_flag("original"))
	if world and world.get("current_room"):
		var room: Node = world.current_room
		var loaded: bool = await world.travel_to("level_01", Vector2i(999, 999))
		check("Erreur sans perte de la salle active", not loaded and world.current_room == room
				and world.player.can_process() and game.level_id == "level_02")
		game.set_flag("after_entry")
		game.record_stat(&"kills", 3)
		ui.restart_game()
		await ticks(55)
		world = current_scene
		check("Reprise au secteur 2", game.level_id == "level_02" and not game.has_flag("after_entry")
				and game.get_stat(&"kills") == 0)
		world.player.health.current = 64
		world.player.facing.set_direction(-1)
		await world.travel_to("level_01", Vector2i(1, 0), 0)
		check("Entrée gauche et sauvegarde", world.player.facing.direction == 1
				and game.read_save().hp == 64 and game.read_save().cell == Vector2i(1, 0))
		var active: float = game.active_seconds
		ui.open_pause()
		await ticks(8)
		check("Temps de jeu gelé", game.active_seconds == active)
		ui.close_pause()
		world.player.health.current = 5
		world.current_room.get_node("Grunt/Health").damage(999)
		ui.restart_game()
		await ticks(55)
		world = current_scene
		check("PV et ennemi restaurés", world.player.health.current == 64 and world.current_room.has_node("Grunt"))
		await world.travel_to("level_01", Vector2i(1, 2))
		world.player.position = Vector2(1000, 620)
		await ticks(6)
		check("Portail de fin de secteur", paused and ui._has_screen(&"N10"))
		ui.deploy_next_sector()
		await ticks(55)
		check("Déploiement suivant", not paused and game.level_id == "level_02")
		var damaged := FileAccess.open(path, FileAccess.WRITE)
		damaged.store_string("{")
		damaged.close()
		ui.continue_game()
		await ticks(55)
		check("Reprise du secours", game.level_id == "level_01" and game.room_cell == Vector2i(1, 2))
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".bak")
	print("CAMPAGNE ", failures)
	quit(1 if failures else 0)
