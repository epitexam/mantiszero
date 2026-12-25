extends "res://tests/suites/combat_tests.gd"

const DebugInputRouter := preload("res://scripts/debug/debug_input_router.gd")
const DebugSession := preload("res://scripts/debug/debug_session.gd")
const FrameHistory := preload("res://scripts/ui/debug/frame_history.gd")


func _test_entity_panels() -> void:
	for file: String in ["attack_warning", "debug/dodge_guide", "debug/entity_panels"]:
		var script := load("res://scripts/ui/%s.gd" % file) as Script
		_check("Chargement de " + file, script != null and script.can_instantiate())
	var debug := Debug
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F3
	key.shift_pressed = true
	key.pressed = true
	Input.parse_input_event(key)
	await tree.process_frame
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await tree.process_frame
	_check("Maj + F3 ouvre la vue combat", debug.recording and debug.mode() == debug.Mode.FIELD)
	if not debug.recording:
		return
	var overlay := debug.overlay() as DebugOverlay
	var panels := overlay.get_node("EntityPanels") as Panels
	_check("Vue combat sans les panneaux de télémétrie", panels.is_physics_processing()
			and not (overlay.get_node("FullView") as Control).visible and not (overlay.get_node("TopBar") as Control).visible)
	var pair: Array[Panels.PanelEntry] = [
		Panels.PanelEntry.new(null, Vector2(400, 450)),
		Panels.PanelEntry.new(null, Vector2(404, 450)),
	]
	panels._layout(pair)
	_check("Duel au contact, panneaux séparés", not pair[0].card.intersects(pair[1].card))
	var crowded: Array[Panels.PanelEntry] = []
	for i in 4:
		crowded.append(Panels.PanelEntry.new(null, Vector2(panels.size.x - 12 + i, 210)))
	panels._layout(crowded)
	var cards: Array[Rect2] = []
	for entry in crowded:
		if entry.card.has_area() and Rect2(Vector2.ZERO, panels.size).encloses(entry.card):
			if not cards.any(func(box: Rect2) -> bool: return box.intersects(entry.card)):
				cards.append(entry.card)
	_check("Quatre panneaux distincts au bord droit", cards.size() == 4)
	debug.toggle_layer(&"labels")
	_check("F2 désactive le calcul des panneaux", not panels.is_physics_processing())
	debug.toggle_layer(&"labels")
	await _test_group_guide(debug, panels)
	await _test_moving_guide(debug, panels)
	await _test_multi_guide(panels)
	for factor: float in [1.0, 0.25]:
		for tick_count: int in [6, 5, 1]:
			var arena: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
			tree.root.add_child(arena)
			var p: Player = arena.get_node("Player")
			var e: Grunt = arena.get_node("Grunt")
			p.position = Vector2(268, 656)
			e.position = Vector2(304, 656)
			e.attack_period = 999
			await _wait(8)
			if factor < 1:
				TimeDirector.bullet_time(4.0, factor)
			e._set_phase(e.Phase.WINDUP)
			var id := e.get_instance_id()
			var reached := await _wait_until(func() -> bool:
				return panels.guides.has(id) and panels.guides[id].impact_ticks == tick_count, 135)
			var title := "Guide x%.2f T-%d" % [factor, tick_count]
			_check(title + " prédit la fenêtre", reached and panels.guides[id].perfect_ticks == 5
					and panels.guides[id].cue == (panels.Guide.Cue.WAIT if tick_count == 6 else panels.Guide.Cue.NOW))
			# Maintenir la commande en pause pour l'appliquer au tick indiqué.
			debug.toggle_pause()
			await _wait(2)
			Input.action_press("dodge")
			debug.step_once()
			await _wait(3)
			Input.action_release("dodge")
			debug.toggle_pause()
			await _wait(tick_count - 1)
			_check(title + " correspond au premier contact", e.hitbox.is_active()
					and (p.riposte_left > 0) == (tick_count <= 5) and p.health.current == p.health.max_health)
			TimeDirector.reset_effects()
			arena.queue_free()
			await _wait(2)
	var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	var player: Player = scene.get_node("Player")
	var grunt: Grunt = scene.get_node("Grunt")
	grunt.attack_period = 999
	await _wait(8)
	grunt._set_phase(grunt.Phase.WINDUP)
	await _wait(2)
	var enemy_id := grunt.get_instance_id()
	_check("Pas d'invitation à esquiver hors portée", panels.guides[enemy_id].cue == panels.Guide.Cue.OUT_OF_RANGE)
	debug.toggle_layer(&"ai")
	await _wait(1)
	_check("F12 masque le guide et conserve les barres", panels.guides.is_empty() and panels.is_physics_processing())
	debug.toggle_layer(&"ai")
	player.position.x = grunt.position.x - 36
	player.dodge_cooldown_timer = 0.4
	grunt._timer = grunt.windup_time - 0.04
	await _wait(1)
	_check("Esquive en recharge signalée", panels.guides[enemy_id].cue == panels.Guide.Cue.BLOCKED)
	TimeDirector.freeze(0.065)
	await _wait(2)
	_check("Pas de consigne pendant le hitstop", panels.guides[enemy_id].cue == panels.Guide.Cue.FROZEN)
	grunt.health.damage(999)
	await _wait(2)
	_check("Guide retiré à la mort", panels.guides.is_empty())
	debug.toggle()
	_check("F3 ferme la vue et arrête le suivi", not panels.is_physics_processing())
	TimeDirector.reset_effects()
	scene.queue_free()
	await _wait(2)


func _test_precise_boxes() -> void:
	var enemy: Enemy = (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate()
	tree.root.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.position = Vector2(100, 100)
	var extra := enemy.get_node("Hurtbox").duplicate() as Hurtbox
	extra.defender = enemy
	enemy.add_child(extra)
	var box := Hitbox.new()
	box.collision_mask_bits = 32
	tree.root.add_child(box)
	box.position = Vector2(65, 100)
	var data := AttackData.new()
	for i in 3:
		var frame := HitboxFrame.new()
		frame.frame_end = 0
		frame.hitstop = 0
		frame.hit_group = i
		frame.damage = 2
		data.hitbox_frames.append(frame)
	await _wait(2)
	var before: int = enemy.health.current
	box.play(data)
	await _wait(2)
	_check("Hitbox : frame zéro, trois groupes et deux hurtbox", before - enemy.health.current == 6)
	box.scale.x = -1
	box.position.x = 135
	box.play(data)
	await _wait(2)
	_check("Hitbox : miroir gauche", before - enemy.health.current == 12)
	box.position.x = 170
	box.scale.x = 1
	box.play(data)
	await _wait(2)
	_check("Hitbox : pas de contact obsolète", before - enemy.health.current == 12)
	_check("Réduction à une zone", data.hitbox_frames.resize(1) == OK)
	data.hitbox_frames[0].frame_end = 3
	box.position.x = 20
	box.play(data)
	await _wait(1)
	box.position.x = 160
	await _wait(2)
	_check("Hitbox : balayage rapide", before - enemy.health.current == 14)
	_check("Recul : sens avant croisement", enemy.velocity.x > 0)
	box.position.x = -100
	box.play(data)
	await _wait(1)
	box.position.x = 200
	await _wait(2)
	_check("Hitbox : pas de balayage sur téléportation", before - enemy.health.current == 14)
	box.position.x = 65
	data.hitbox_frames[0].frame_start = 1
	data.hitbox_frames[0].frame_end = 1
	box.play(data)
	await _wait(1)
	box._elapsed_frames = 3.0
	await _wait(1)
	_check("Hitbox : segment franchi entre deux ticks", before - enemy.health.current == 16)
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4, 90)
	shape.shape = rect
	wall.add_child(shape)
	wall.position = Vector2(80, 68)
	tree.root.add_child(wall)
	await _wait(2)
	box.play(data)
	await _wait(3)
	_check("Hitbox : mur plein", before - enemy.health.current == 16)
	wall.queue_free()
	data.hitbox_frames[0].frame_start = 0
	data.hitbox_frames[0].frame_end = 3
	enemy.position.x = 30
	await _wait(2)
	box.play(data)
	await _wait(1)
	enemy.position.x = 150
	await _wait(2)
	_check("Hitbox : traversée de la cible", before - enemy.health.current == 18)
	box.play(data)
	await _wait(1)
	box.position.x += 100
	enemy.position.x += 100
	await _wait(2)
	_check("Hitbox : déplacements parallèles sans contact", before - enemy.health.current == 18)
	box.stop()
	_check("Hitbox : arrêt inactif", not box.is_physics_processing())
	box.queue_free()
	enemy.queue_free()
	await _wait(2)


func _test_debug_services() -> void:
	await _test_debug_input_router()
	_test_debug_session()


func _test_debug_input_router() -> void:
	var viewport := SubViewport.new()
	tree.root.add_child(viewport)
	var host := CanvasLayer.new()
	host.name = "DebugInputRouterHost"
	viewport.add_child(host)
	var router := DebugInputRouter.new()
	router.setup(host)
	var reports: Array[bool] = []
	var toggles: Array[bool] = []
	var actions: Array[StringName] = []
	var cameras: Array[int] = []
	Signals.attach(router.report_requested, func() -> void: reports.append(true))
	Signals.attach(router.toggle_requested, func(field: bool) -> void: toggles.append(field))
	Signals.attach(router.action_requested,
			func(action: StringName) -> void: actions.append(action))
	Signals.attach(router.camera_profile_requested,
			func(slot: int) -> void: cameras.append(slot))

	router.set_open(true)
	router.set_available(false)
	_route_event(viewport, router, _key_event(KEY_F11))
	check("DebugInputRouter : indisponible ignoré", actions.is_empty())
	router.set_available(true)
	router.set_blocked(true)
	_route_event(viewport, router, _key_event(KEY_F1))
	check("DebugInputRouter : bloqué ignoré", actions.is_empty())
	router.set_blocked(false)
	host.visible = false
	_route_event(viewport, router, _key_event(KEY_F6))
	check("DebugInputRouter : panneau masqué ignoré", actions.is_empty())
	router.set_available(true)
	_route_event(viewport, router, _key_event(KEY_F12, true, false, true))
	check("DebugInputRouter : export Ctrl+F12 prioritaire", reports.size() == 1)
	host.visible = true
	router.set_open(false)
	_route_event(viewport, router, _key_event(KEY_F11))
	check("DebugInputRouter : raccourci panneau fermé ignoré", actions.is_empty())
	_route_event(viewport, router, _key_event(KEY_F3))
	_route_event(viewport, router, _key_event(KEY_F3, true, true))
	check("DebugInputRouter : F3 et Maj+F3", toggles == [false, true])

	router.set_open(true)
	_route_event(viewport, router, _key_event(KEY_F11))
	_route_event(viewport, router, _key_event(KEY_PAGEUP))
	_route_event(viewport, router, _key_event(KEY_F6))
	check("DebugInputRouter : actions F11/PageUp/F6",
			actions == [&"toggle_mode", &"browse_newer", &"toggle_pause"])
	_route_event(viewport, router, _key_event(KEY_1))
	check("DebugInputRouter : profil caméra", cameras == [0])
	_route_event(viewport, router, _key_event(KEY_F11, true, false, false, true))
	_route_event(viewport, router, _key_event(KEY_F11, false))
	check("DebugInputRouter : écho et relâchement ignorés", actions.size() == 3)
	_route_event(viewport, router, InputEventMouseButton.new())
	check("DebugInputRouter : événement non clavier ignoré", actions.size() == 3)
	viewport.queue_free()
	await ticks(2)


func _route_event(viewport: SubViewport, router: DebugInputRouter,
		event: InputEvent) -> void:
	# Un événement neutre réarme l'état « input handled » entre appels directs.
	viewport.push_input(InputEventMouseMotion.new())
	router.handle(event)


func _key_event(keycode: Key, pressed := true, shift := false, ctrl := false,
		echo := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = pressed
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	event.echo = echo
	return event


func _test_debug_session() -> void:
	var session := DebugSession.new()
	session.setup(FrameHistory, PerfLog)
	check("DebugSession : état initial",
			session.history != null and session.performance_history != null
			and not session.recording and not session.is_postmortem())
	session.record_hit()
	session.record_hit()
	session.record_perfect_dodge()
	var counters := session.counters()
	check("DebugSession : compteurs combat",
			counters[&"hits"] == 2 and counters[&"perfect_dodges"] == 1)
	session.capture_player(tree)
	check("DebugSession : capture sans enregistrement", session.history.count == 0)
	var now := Time.get_ticks_usec()
	session.performance_history.sample(now - 2000)
	session.performance_history.sample(now - 1000)
	var before_count := session.performance_history.count
	session.record_performance()
	check("DebugSession : perf sans enregistrement",
			before_count == 1 and session.performance_history.count == 1)
	session.recording = true
	session.capture_player(tree)
	check("DebugSession : capture enregistrée", session.history.count == 1)
	session.record_performance()
	check("DebugSession : perf enregistrée", session.performance_history.count == 2)
	var normal := Node.new()
	var screen := MenuScreen.new()
	check("DebugSession : fermeture sur menu",
			session.should_close_for_scene(screen, true))
	check("DebugSession : panneau fermé conservé",
			not session.should_close_for_scene(screen, false))
	check("DebugSession : jeu conservé",
			not session.should_close_for_scene(normal, true))
	session.reset_scene(false)
	check("DebugSession : scène réinitialisée",
			session.history.count == 0 and not session.recording
			and not session.is_postmortem())
	session.reset_scene(true)
	check("DebugSession : fin de partie ouverte", session.finish_run(tree, true))
	check("DebugSession : post-mortem armé",
			session.is_postmortem() and session.should_leave_result())
	session.reset_scene(false)
	check("DebugSession : fin de partie fermée", not session.finish_run(tree, false))
	session.reset_scene(false)
	check("DebugSession : sortie du résultat",
			not session.is_postmortem() and not session.should_leave_result()
			and not session.recording)
	normal.free()
	screen.free()
