extends TestCase

const World := preload("res://scripts/levels/world_manager.gd")

# Parcours du routeur réel. Les fichiers de la partie de test sont isolés.
var path := "user://campaign_test_%d.json" % OS.get_process_id()


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var game := GameState
	var ui := UIRouter
	game.campaign_path = path
	if tree.change_scene_to_file(ui.TITLE_SCENE) != OK:
		tree.quit(1)
		return
	await tree.scene_changed
	var title := tree.current_scene
	game.set_flag("original")
	var catalog: LevelCatalog = load("res://data/levels/catalog.tres")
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
		check("Écriture du scénario invalide", file != null and file.store_string(broken))
		if file:
			file.close()
		ui.continue_game(path)
		await ticks(6)
		check("Continuer refuse la partie invalide", tree.current_scene == title and game.has_flag("original")
				and game.pending_travel.is_empty() and not ui.is_blocking())
	check("Retrait de la salle invalide", rooms.erase(bad_cell))
	game.level_id = "level_02"
	check("Écriture de test", game.save_to(path))
	game.reset()
	ui.continue_game(path)
	await ticks(55)
	var world := tree.current_scene as World
	check("Continuer valide", world != null and world.current_room != null
			and game.level_id == "level_02" and game.has_flag("original"))
	if world and world.current_room:
		var room: Node = world.current_room
		var loaded: bool = await world.travel_to("level_01", Vector2i(999, 999))
		check("Erreur sans perte de la salle active", not loaded and world.current_room == room
				and world.player.can_process() and game.level_id == "level_02")
		game.set_flag("after_entry")
		game.record_stat(&"kills", 3)
		ui.restart_game()
		await ticks(55)
		world = tree.current_scene as World
		check("Reprise au secteur 2", game.level_id == "level_02" and not game.has_flag("after_entry")
				and game.get_stat(&"kills") == 0)
		world.player.health.current = 64
		world.player.facing.set_direction(-1)
		await world.travel_to("level_01", Vector2i(1, 0), RoomExit.Direction.LEFT)
		var saved := game.read_save()
		var saved_hp: int = saved.hp
		var saved_cell: Vector2i = saved.cell
		check("Entrée gauche et sauvegarde", world.player.facing.direction == 1
				and saved_hp == 64 and saved_cell == Vector2i(1, 0))
		var active: float = game.active_seconds
		ui.open_pause()
		await ticks(8)
		check("Temps de jeu gelé", game.active_seconds == active)
		ui.close_pause()
		world.player.health.current = 5
		(world.current_room.get_node("Grunt/Health") as Health).damage(999)
		ui.restart_game()
		await ticks(55)
		world = tree.current_scene as World
		check("PV et ennemi restaurés", world.player.health.current == 64 and world.current_room.has_node("Grunt"))
		await world.travel_to("level_01", Vector2i(1, 2))
		world.player.position = Vector2(1000, 620)
		await ticks(6)
		check("Portail de fin de secteur", tree.paused and ui.has_screen(&"N10"))
		ui.deploy_next_sector()
		await ticks(55)
		check("Déploiement suivant", not tree.paused and game.level_id == "level_02")
		var damaged := FileAccess.open(path, FileAccess.WRITE)
		check("Écriture du fichier tronqué", damaged != null and damaged.store_string("{"))
		if damaged:
			damaged.close()
		ui.continue_game()
		await ticks(55)
		check("Reprise du secours", game.level_id == "level_01" and game.room_cell == Vector2i(1, 2))
	check("Nettoyage de la campagne", DirAccess.remove_absolute(path) == OK)
	check("Nettoyage du secours", DirAccess.remove_absolute(path + ".bak") == OK)
	await check_failed_initial_travel()
	print("CAMPAGNE ", failures)
	tree.quit(1 if failures else 0)


func check_failed_initial_travel() -> void:
	var game := GameState
	var ui := UIRouter
	game.pending_travel = {}
	# Un premier chargement de salle défaillant demande le retour au titre :
	# le monde doit libérer son verrou, le joueur et le fondu malgré l'échec.
	var broken := (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as World
	broken.start_level = "secteur_introuvable"
	tree.root.add_child(broken)
	for i in 120:
		await ticks(1)
		if not broken._transitioning and not ui.is_blocking():
			break
	check("Échec initial : transition libérée", not broken._transitioning)
	check("Échec initial : joueur réactivé", broken.player.can_process())
	check("Échec initial : fondu refermé",
			not broken.fade_rect.visible and is_zero_approx(broken.fade_rect.modulate.a))
	check("Échec initial : retour à l'écran titre",
			tree.current_scene != null and tree.current_scene.name == "TitleScreen")
	broken.queue_free()
	await ticks(2)
