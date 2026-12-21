extends SceneTree

# Deux processus distincts partagent uniquement les fichiers du profil de test.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var writing := OS.get_cmdline_user_args().has("write")
	var game := root.get_node("GameState")
	var ui := root.get_node("UIRouter")
	var catalog: LevelCatalog = load("res://data/levels/catalog.tres")
	var count := 0
	change_scene_to_file(ui.TITLE_SCENE)
	await scene_changed
	for id in catalog.get_ordered_ids():
		for cell in catalog.get_level(id).rooms:
			count += 1
			var path := "user://test_room_%02d.json" % count
			game.campaign_path = path
			if writing:
				if current_scene is MenuScreen:
					ui.deploy(id, cell)
				else:
					current_scene.player.health.current = 100 - count
					if not await current_scene.travel_to(id, cell):
						quit(1)
						return
			else:
				ui.continue_game()
			if current_scene is MenuScreen or not writing:
				await scene_changed
			for i in 100:
				await physics_frame
			var world := current_scene
			var hp := 100 if count == 1 else 100 - count
			if not FileAccess.file_exists(path) or not world.get("current_room") or world._transitioning \
					or game.level_id != id or world.current_cell != cell or not world.player.is_on_floor() \
					or world.player.health.current != hp:
				push_error("Échec du point de reprise %s %s" % [id, cell])
				quit(1)
				return
			print("PASS ", id, " ", cell, " HP=", hp)
			if not writing:
				DirAccess.remove_absolute(path)
				DirAccess.remove_absolute(path + ".bak")
	print("SALLES OK ", count)
	quit(1 if count == 0 else 0)
