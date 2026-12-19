extends SceneTree

# Suite de tests headless.
# Lancement : godot --headless --script tests/run_tests.gd
# Code de sortie 0 si tout passe, 1 sinon.

var _failures := 0
var _player: Node
var _camera: Node
var _combat: Node
var _director: Node
var _dummy: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.size = Vector2i(1280, 720)
	await process_frame
	print("=== TESTS MANTISZERO ===")
	var sandbox := await _setup_sandbox()
	await _test_facing()
	await _test_hitbox()
	await _test_time_and_perfect_dodge()
	sandbox.queue_free()
	await _wait(2)
	await _test_level()
	_print_summary()


func _check(test_name: String, condition: bool) -> void:
	print(("PASS - " if condition else "FAIL - ") + test_name)
	if not condition:
		_failures += 1


func _print_summary() -> void:
	print("=======================")
	if _failures == 0:
		print("TOUS LES TESTS PASSENT")
	else:
		print("%d test(s) en échec" % _failures)
	quit(0 if _failures == 0 else 1)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _tap(action: String, hold := 2, wait := 0) -> void:
	Input.action_press(action)
	await _wait(hold)
	Input.action_release(action)
	await _wait(wait)


func _setup_sandbox() -> Node:
	var sandbox: Node = load("res://scenes/levels/sandbox.tscn").instantiate()
	root.add_child(sandbox)
	_player = sandbox.get_node("Player")
	_camera = _player.get_node("Camera2D")
	_combat = root.get_node("Combat")
	_director = root.get_node("TimeDirector")
	var grunt: Node = sandbox.get_node("Grunt")
	grunt.queue_free()
	_dummy = load("res://scenes/enemies/dummy.tscn").instantiate()
	sandbox.add_child(_dummy)
	_dummy.global_position = Vector2(360, 656)
	await _wait(10)
	return sandbox


func _attack_damage(dummy: Node) -> int:
	var hp_before: int = dummy.get_node("Health").current
	_player.global_position = Vector2(310, 656)
	_player.facing.set_direction(1)
	_player.velocity = Vector2.ZERO
	dummy.global_position = Vector2(350, 656)
	dummy.velocity = Vector2.ZERO
	await _tap("attack", 2, 35)
	return hp_before - dummy.get_node("Health").current


func _test_facing() -> void:
	_check("StateMachine démarre sur Idle", _player.state_machine.current_state.name == "Idle")
	_check("Limites caméra depuis la Room", _camera.limit_left == 0 and _camera.limit_right == 1280)

	var facing: Node = _player.get_node("Facing")
	Input.action_press("move_right")
	await _wait(5)
	Input.action_release("move_right")
	_check("input droite -> facing 1", facing.direction == 1)
	Input.action_press("move_left")
	await _wait(5)
	Input.action_release("move_left")
	_check("input gauche -> facing -1", facing.direction == -1)

	Input.action_press("move_right")
	Input.action_press("dash")
	await _wait(2)
	Input.action_release("dash")
	Input.action_release("move_right")
	await _wait(10)
	_check("dash fixe le facing", facing.direction == 1)
	await _wait(30)

	facing.set_direction(1)
	await _wait(3)
	Input.action_press("dodge")
	await _wait(2)
	Input.action_release("dodge")
	await _wait(3)
	_check("dodge arrière ne retourne pas le perso", facing.direction == 1)
	await _wait(30)

	facing.set_direction(1)
	await _wait(3)
	Input.action_press("attack")
	await _wait(2)
	Input.action_release("attack")
	Input.action_press("move_left")
	await _wait(5)
	_check("attaque verrouille le facing", facing.direction == 1)
	Input.action_release("move_left")
	await _wait(40)


func _test_hitbox() -> void:
	_check("attack_1 multi-segments = 12 dégâts", await _attack_damage(_dummy) == 12)

	var data := AttackData.new()
	data.duration = 0.3
	var f1 := HitboxFrame.new()
	f1.frame_start = 0
	f1.frame_end = 10
	f1.rect = Rect2(0, -40, 40, 30)
	f1.damage = 5
	f1.hit_group = 0
	var f2 := HitboxFrame.new()
	f2.frame_start = 0
	f2.frame_end = 10
	f2.rect = Rect2(0, -40, 40, 30)
	f2.damage = 7
	f2.hit_group = 0
	data.hitbox_frames = [f1, f2]
	_player.first_attack = data
	_check("même groupe = un seul hit (5)", await _attack_damage(_dummy) == 5)


func _test_time_and_perfect_dodge() -> void:
	_check("timescale 1 avant", is_equal_approx(Engine.time_scale, 1.0))
	_director.bullet_time(0.3, 0.25)
	await _wait(2)
	_check("bullet time actif (0,25)", is_equal_approx(Engine.time_scale, 0.25))
	await _wait(40)
	_check("retour à 1 après bullet time", is_equal_approx(Engine.time_scale, 1.0))

	var dodged := [0]
	_player.attack_dodged.connect(func(_r): dodged[0] += 1)
	_player.invulnerability.start(0.5)
	_player.invulnerability.start_perfect_window(0.5)
	_combat.resolve(HitResult.new(null, _player))
	_check("perfect dodge notifié dans la fenêtre", dodged[0] == 1)
	await _wait(40)
	_player.invulnerability.start(1.0)
	var before: int = dodged[0]
	_combat.resolve(HitResult.new(null, _player))
	_check("i-frames seules : pas de perfect", dodged[0] == before)

	# Near-miss : fenêtre perfect encore active après la fin des i-frames
	await _wait(70)
	_player.invulnerability.start_perfect_window(0.5)
	var before_near: int = dodged[0]
	var hp_near: int = _player.get_node("Health").current
	_combat.resolve(HitResult.new(null, _player))
	_check("near-miss : perfect après i-frames", dodged[0] == before_near + 1)
	_check("near-miss : hit ignoré (pas de dégât)", _player.get_node("Health").current == hp_near)

	await _wait(120)
	_check("timescale revenu à 1", is_equal_approx(Engine.time_scale, 1.0))


func _test_level() -> void:
	var level: Node = load("res://scenes/levels/level.tscn").instantiate()
	root.add_child(level)
	await _wait(60)
	var level_player: Node = level.get_node("Player")
	_check("Level démarre en (0,0)", level.current_cell == Vector2i(0, 0))

	level_player.global_position = Vector2(640, 730)
	await _wait(60)
	_check("Descente verticale -> (0,1)", level.current_cell == Vector2i(0, 1))

	level_player.global_position = Vector2(640, 40)
	await _wait(60)
	_check("Remontée verticale -> (0,0)", level.current_cell == Vector2i(0, 0))

	level_player.global_position = Vector2(2548, 656)
	await _wait(60)
	_check("Transition horizontale -> (1,0)", level.current_cell == Vector2i(1, 0))

	# Persistance des ennemis
	var game_state := root.get_node("GameState")
	game_state.reset()
	var room_grunt: Node = level.current_room.get_node_or_null("Grunt")
	_check("grunt présent dans (1,0)", room_grunt != null)
	if room_grunt:
		room_grunt.get_node("Health").damage(999)
	await _wait(5)
	level.travel_to("level_01", Vector2i(0, 0))
	await _wait(60)
	level.travel_to("level_01", Vector2i(1, 0))
	await _wait(60)
	_check("grunt tué ne réapparaît pas", level.current_room.get_node_or_null("Grunt") == null)

	# Sauvegarde / chargement
	var saved_key := "level_01/(1,0)/grunt_1/dead"
	game_state.save_to("user://test_save.json")
	var had_flag: bool = game_state.has_flag(saved_key)
	game_state.flags.clear()
	var loaded: bool = game_state.load_from("user://test_save.json")
	_check("save/load conserve les flags", loaded and had_flag and game_state.has_flag(saved_key))
	DirAccess.remove_absolute("user://test_save.json")

	# Changement de niveau
	level.travel_to("level_02", Vector2i(0, 0))
	await _wait(60)
	_check("Changement de niveau -> level_02", game_state.level_id == "level_02")
	level.travel_to("level_01", Vector2i(0, 0))
	await _wait(60)
	_check("Retour -> level_01", game_state.level_id == "level_01")

	# Cache de salles borné
	_check("salles mises en cache", not level._room_cache.is_empty())
	_check("cache de salles borné", level._room_cache.size() <= 5)
