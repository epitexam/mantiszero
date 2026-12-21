extends Node

const World := preload("res://scripts/levels/world_manager.gd")

@onready var tree := get_tree()

# Deux processus distincts partagent uniquement les fichiers du profil de test.
func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var writing := OS.get_cmdline_user_args().has("write")
	var game := GameState
	var ui := UIRouter
	var catalog: LevelCatalog = load("res://data/levels/catalog.tres")
	var count := 0
	if tree.change_scene_to_file(ui.TITLE_SCENE) != OK:
		tree.quit(1)
		return
	await tree.scene_changed
	for id in catalog.get_ordered_ids():
		for cell in catalog.get_level(id).rooms:
			count += 1
			var path := "user://test_room_%02d.json" % count
			game.campaign_path = path
			if writing:
				if tree.current_scene is MenuScreen:
					ui.deploy(id, cell)
				else:
					(tree.current_scene as World).player.health.current = 100 - count
					if not await (tree.current_scene as World).travel_to(id, cell):
						tree.quit(1)
						return
			else:
				ui.continue_game()
			if tree.current_scene is MenuScreen or not writing:
				await tree.scene_changed
			for i in 100:
				await tree.physics_frame
			var world := tree.current_scene as World
			var hp := 100 if count == 1 else 100 - count
			if not FileAccess.file_exists(path) or not world or not world.current_room or world._transitioning \
					or game.level_id != id or world.current_cell != cell or not world.player.is_on_floor() \
					or world.player.health.current != hp:
				push_error("Échec du point de reprise %s %s" % [id, cell])
				tree.quit(1)
				return
			print("PASS ", id, " ", cell, " HP=", hp)
			if not writing:
				for file: String in [path, path + ".bak"]:
					if FileAccess.file_exists(file) and DirAccess.remove_absolute(file) != OK:
						push_error("Échec du nettoyage de " + file)
						tree.quit(1)
						return
	print("SALLES OK ", count)
	tree.quit(1 if count == 0 else 0)
