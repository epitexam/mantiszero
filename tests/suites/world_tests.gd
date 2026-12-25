extends "res://tests/suites/debug_tests.gd"


func _test_level() -> void:
	var level: World = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate()
	tree.root.add_child(level)
	await _wait_until(func() -> bool:
		return not level._transitioning and is_instance_valid(level.current_room))
	var level_player: Player = level.get_node("Player")
	_check("Level démarre en (0,0)", level.current_cell == Vector2i(0, 0))

	await _travel(level, level_player, Vector2(640, 730))
	_check("Descente verticale -> (0,1)", level.current_cell == Vector2i(0, 1))

	await _travel(level, level_player, Vector2(640, 40))
	_check("Remontée verticale -> (0,0)", level.current_cell == Vector2i(0, 0))

	await _travel(level, level_player, Vector2(2548, 656))
	_check("Transition horizontale -> (1,0)", level.current_cell == Vector2i(1, 0))

	# Persistance des ennemis
	var game_state := GameState
	game_state.reset()
	var room_grunt: Grunt = level.current_room.get_node_or_null("Grunt")
	_check("grunt présent dans (1,0)", room_grunt != null)
	var saved_key := "level_01/(1,0)/grunt_1/dead"
	if room_grunt:
		room_grunt.health.damage(999)
	await _wait_until(func() -> bool: return game_state.has_flag(saved_key))
	level_player.state_machine.transition_to("dodge")
	Combat.resolve(HitResult.new(level_player))
	_check("Perfect juste avant le transfert", Engine.time_scale < 1 and level_player.riposte_left > 0)
	_check("Transfert de salle", await level.travel_to("level_01", Vector2i(0, 0)))
	_check("Transfert sans ralenti ni récompense résiduelle", Engine.time_scale == 1.0
			and level_player.riposte_left == 0 and not level_player.is_invulnerable())
	_check("Transfert de salle", await level.travel_to("level_01", Vector2i(1, 0)))
	_check("grunt tué ne réapparaît pas", level.current_room.get_node_or_null("Grunt") == null)

	# Sauvegarde / chargement
	_check("Écriture de la sauvegarde", game_state.save_to("user://test_save.json"))
	var had_flag: bool = game_state.has_flag(saved_key)
	game_state.flags.clear()
	var loaded: bool = game_state.load_from("user://test_save.json")
	_check("save/load conserve les flags", loaded and had_flag and game_state.has_flag(saved_key))
	var debug_node := Debug
	_check("F5 : fichier distinct", debug_node.QUICK_PATH != game_state.SAVE_PATH)
	var bad_save := FileAccess.open("user://test_save.json", FileAccess.WRITE)
	_check("Écriture de la sauvegarde invalide", bad_save != null and bad_save.store_string(JSON.stringify({"version": game_state.SAVE_VERSION,
		"level_id": "level_01", "room_cell": [999, 999], "flags": {}})))
	if bad_save:
		bad_save.close()
	_check("F9 : salle invalide sans mutation",
		not game_state.load_from("user://test_save.json", level.can_restore) and game_state.has_flag(saved_key))
	_check("Fichier de test", DirAccess.remove_absolute("user://test_save.json") == OK)

	# Changement de niveau
	_check("Transfert de salle", await level.travel_to("level_02", Vector2i(0, 0)))
	_check("Changement de niveau -> level_02", game_state.level_id == "level_02")
	_check("Transfert de salle", await level.travel_to("level_01", Vector2i(0, 0)))
	_check("Retour -> level_01", game_state.level_id == "level_01")

	# Cache de salles borné
	_check("salles mises en cache", not level._room_cache.is_empty())
	_check("cache de salles borné", level._room_cache.size() <= 5)

	# F5/F9 : sauvegarde et reprise rapide de debug.
	var previous_scene := tree.current_scene
	tree.current_scene = level
	level_player.health.current = 64
	debug_node.quick_save()
	_check("F5 écrit la sauvegarde rapide", FileAccess.file_exists(debug_node.QUICK_PATH))
	level_player.health.current = 10
	await debug_node.quick_load()
	_check("F9 restaure la sauvegarde rapide", level_player.health.current == 64)
	if FileAccess.file_exists(debug_node.QUICK_PATH):
		var _quick_removed := DirAccess.remove_absolute(debug_node.QUICK_PATH)
	tree.current_scene = previous_scene
