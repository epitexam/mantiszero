extends TestCase

const Signals := preload("res://scripts/components/signal_link.gd")

const AttackState := preload("res://scripts/player/states/attack.gd")
const Defeat := preload("res://scripts/ui/screens/game_over.gd")
const DebugService := preload("res://scripts/autoload/debug.gd")
const World := preload("res://scripts/levels/world_manager.gd")
const Sandbox := preload("res://scripts/levels/sandbox.gd")
const Display := preload("res://scripts/ui/combat_display.gd")
const Panels := preload("res://scripts/ui/debug/entity_panels.gd")
const Trace := preload("res://scripts/autoload/trace_contracts.gd")
const PerfLog := preload("res://scripts/ui/debug/performance_history.gd")
const Dialogue := preload("res://scripts/ui/modals/dialogue_box.gd")


var _player: Player
var _camera: PlayerCamera
var _dummy: Enemy


func _check(test_name: String, condition: bool) -> void:
	print(("PASS - " if condition else "FAIL - ") + test_name)
	if not condition:
		failures += 1


func _wait(frames: int) -> void:
	await ticks(frames)


## Attend qu'un prédicat devienne vrai (garde de max_frames). Rend le succès.
func _wait_until(predicate: Callable, max_frames := 600) -> bool:
	return await wait_until(predicate, max_frames)


## Téléporte le joueur vers une sortie et attend la fin réelle de la transition
## (les fondus et le chargement de salle durent un nombre de frames variable).
func _travel(level: World, player: Node2D, target: Vector2) -> void:
	await _wait_until(func() -> bool: return not level._transitioning)
	player.global_position = target
	await _wait_until(func() -> bool: return level._transitioning)
	await _wait_until(func() -> bool: return not level._transitioning)


func _tap(action: String, hold := 2, wait := 0) -> void:
	await tap(action, hold, wait)


func _setup_sandbox() -> Sandbox:
	var sandbox: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
	tree.root.add_child(sandbox)
	_player = sandbox.get_node("Player")
	_camera = _player.get_node("Camera2D")
	var settings := SettingsManager
	var previous: bool = settings.show_fps
	var hud := sandbox.get_node("HUD")
	var fps := hud.get_node("FpsLabel") as Label
	var perfect := hud.get_node("PerfectLabel") as Label
	_check("HUD : Space Mono et Unbounded", fps.get_theme_font("font").resource_path == "res://assets/fonts/SpaceMono-Bold.ttf"
			and perfect.get_theme_font("font").resource_path == "res://assets/fonts/unbounded_extra_bold.tres")
	settings.set_show_fps(false)
	_check("HUD : compteur inactif", not hud.is_processing())
	settings.set_show_fps(true)
	_check("HUD : compteur réactivé", hud.is_processing())
	settings.set_show_fps(previous)
	var grunt: Grunt = sandbox.get_node("Grunt")
	var display: Display = sandbox.get_node("HUD/CombatDisplay")
	display._scan()
	_check("HUD : adversaire unique", display.model().rival == grunt)
	var second := (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate() as Grunt
	sandbox.add_child(second)
	display._scan()
	_check("HUD : panneau masqué en groupe", display.model().rival == null)
	second.queue_free()
	grunt.queue_free()
	display._scan()
	_check("HUD : panneau retiré en exploration", display.model().rival == null)
	var prompts := InputPromptManager
	prompts._set_device(&"gamepad", "Test", &"playstation")
	_check("HUD : aide manette", "[CROSS]" in display.model().bindings)
	prompts._set_device(&"keyboard", "", &"keyboard")
	_check("HUD : retour clavier", "[CROSS]" not in display.model().bindings)
	_dummy = (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate()
	sandbox.add_child(_dummy)
	_dummy.global_position = Vector2(360, 656)
	await _wait(10)
	return sandbox


func _test_duel() -> void:
	var grunt: Grunt = (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate()
	_player.get_parent().add_child(grunt)
	grunt.position = _player.position + Vector2(34, 0)
	var hp: int = _player.health.current
	var enemy_hp: int = grunt.health.current
	await _wait_until(func() -> bool:
		return grunt.is_winding_up() and grunt._timer >= grunt.windup_time - 0.034, 130)
	await _tap("dodge", 2)
	await _wait_until(func() -> bool: return _player.riposte_left > 0, 10)
	_check("Duel : fauchage esquivé au dernier instant", _player.riposte_left > 0 and _player.health.current == hp)
	await _tap("attack", 2, 14)
	_check("Duel : riposte contre le Grunt", grunt.health.current == enemy_hp - 18 and grunt.debug_phase() == "STAGGER")
	grunt.queue_free()
	TimeDirector.reset_effects()
	await _wait(40)


func _test_pause_render(sandbox: Sandbox) -> void:
	var router := UIRouter
	var hud := sandbox.get_node("HUD") as CanvasLayer
	var display := hud.get_node("CombatDisplay") as Display
	_check("HUD exposé par le contrat de couverture", hud.is_in_group(SceneCover.HUD_GROUP))
	tree.current_scene = sandbox
	Debug.toggle()
	await _wait(3)
	var overlay := Debug.overlay() as DebugOverlay
	var panels := overlay.get_node("EntityPanels") as Panels
	var frame_count := Debug.history.count
	display.model().help_time = 0.0
	display.model().sector_time = 0.0
	router.open_pause()
	_check("Pause : HUD et debug retirés dès l’ouverture", not hud.visible
			and not overlay.is_visible_in_tree() and not Debug.status_label().is_visible_in_tree())
	await _wait_until(func() -> bool: return not sandbox.visible, 60)
	_check("Pause : monde et HUD masqués", not sandbox.visible and not hud.visible)
	_check("Ouverture des paramètres", router.push_screen(&"N03") != null)
	await tree.process_frame
	_check("Pause : outils inactifs dans les paramètres", not overlay.is_visible_in_tree()
			and not panels.is_physics_processing())
	router.pop_screen()
	_check("Pause : retour des options sans redessiner le monde", not sandbox.visible)
	router.close_pause()
	_check("Pause : monde et HUD restaurés", sandbox.visible and hud.visible and not tree.paused)
	_check("Pause : mêmes panneaux et même trace", overlay.is_visible_in_tree()
			and panels.is_physics_processing() and frame_count > 0 and Debug.history.count == frame_count)
	_check("Pause : aide expirée non relancée", display.model().help_time <= 0.0 and display._center_hint().is_empty())
	Debug.toggle()
	hud.hide()
	router.open_pause()
	router.close_pause()
	await _wait(15)
	_check("Pause : fermeture rapide et HUD déjà caché", sandbox.visible and not hud.visible)
	hud.show()
	tree.current_scene = null


func _test_hitstop() -> void:
	await _wait_until(func() -> bool: return _player.state_machine.current_state.name == &"Idle")
	var start: Vector2 = _player.global_position
	TimeDirector.bullet_time(0.5, 0.25)
	TimeDirector.freeze(0.1)
	tree.paused = true
	await _wait(35)
	_check("Pause pendant un impact, le gel et le ralenti sont conservés",
			TimeDirector.hitstop_active and Engine.time_scale == 0.25)
	tree.paused = false
	Input.action_press("attack")
	await _wait(3)
	Input.action_release("attack")
	_check("Hitstop : mouvement et état figés", TimeDirector.hitstop_active and Engine.time_scale == 0.25
		and _player.global_position == start and _player.state_machine.current_state.name == &"Idle")
	_check("Hitstop : attaque conservée", _player.input_buffer.is_buffered("attack")
		and not _player.input_buffer.consume("attack"))
	await _wait_until(func() -> bool: return not TimeDirector.hitstop_active, 12)
	await _wait(2)
	_check("Hitstop : attaque consommée à la reprise", _player.state_machine.current_state.name == &"Attack"
		and not _player.input_buffer.is_buffered("attack") and Engine.time_scale == 0.25)
	TimeDirector.reset_effects()
	await _wait(60)
	_check("Hitstop : aucun second déclenchement", _player.state_machine.current_state.name == &"Idle")


func _attack_damage(dummy: Enemy) -> int:
	var hp_before: int = dummy.health.current
	_player.global_position = Vector2(310, 656)
	_player.facing.set_direction(1)
	_player.velocity = Vector2.ZERO
	dummy.global_position = Vector2(350, 656)
	dummy.velocity = Vector2.ZERO
	await _tap("attack", 2, 35)
	return hp_before - dummy.health.current


func _test_facing() -> void:
	_check("StateMachine démarre sur Idle", _player.state_machine.current_state.name == "Idle")
	_check("Limites caméra depuis la Room", _camera.limit_left == 0 and _camera.limit_right == 1280)

	var facing: Facing = _player.get_node("Facing")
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


func _test_dodge_combat() -> void:
	var machine: StateMachine = _player.state_machine
	_player.global_position = Vector2(220, 656)
	_dummy.global_position = Vector2(600, 656)
	_player.facing.set_direction(1)
	await _wait(3)
	var start_x: float = _player.position.x
	Input.action_press("dodge")
	await _wait(2)
	Input.action_release("dodge")
	_check("Esquive : protection et fenêtre parfaite au départ", _player.can_perfect_dodge() and _player.is_invulnerable())
	await _wait(5)
	_check("Esquive : fin du perfect avant les i-frames", not _player.can_perfect_dodge() and _player.is_invulnerable())
	await _wait(5)
	_check("Esquive : récupération vulnérable", machine.current_state.name == "Dodge" and not _player.is_invulnerable())
	await _wait(12)
	var travel: float = start_x - _player.position.x
	_check("Esquive : recul contrôlé", travel > 70 and travel < 95 and _player.facing.direction == 1)

	await _tap("attack", 1, 1)
	await _tap("dodge", 1, 1)
	_check("Offset : pas de reprise avant activation", not _player.combo.offset_ready)
	await _wait(35)
	_player.position.x = 220
	await _tap("attack", 1, 6)
	_check("Frise : activité et cancels légers", _player.attack_hitbox.is_active() and
			(machine.current_state as AttackState).debug_cancels().contains("DODGE"))
	Input.action_press("move_right")
	Input.action_press("dodge")
	await _wait(2)
	Input.action_release("dodge")
	Input.action_release("move_right")
	_check("Esquive : annulation du premier coup", machine.current_state.name == "Dodge" and _player.velocity.x > 0)
	await _tap("attack", 1, 1)
	_check("Esquive : impulsion protégée, attaque en attente", machine.current_state.name == "Dodge" and _player.input_buffer.is_buffered("attack"))
	await _wait(6)
	_check("Esquive : reprise au deuxième coup", _player.combo.attack == _player.first_attack.next_attack)
	await _wait(45)

	_player.global_position = Vector2(240, 656)
	_player.facing.set_direction(1)
	_dummy.global_position = Vector2(280, 656)
	await _wait(2)
	await _tap("dodge", 1, 1)
	var before: int = _dummy.health.current
	var count: int = GameState.get_stat(&"perfect_dodges")
	Combat.resolve(HitResult.new(_player))
	Combat.resolve(HitResult.new(_player))
	_check("Perfect : un seul bonus pour deux contacts", GameState.get_stat(&"perfect_dodges") == count + 1 and _player.riposte_left > 0)
	await _tap("attack", 1, 1)
	_check("Riposte : sortie immédiate et unique", _player.combo.attack == _player.riposte_attack and _player.riposte_left == 0)
	await _wait(15)
	_check("Riposte : contact réel et dégâts", before - _dummy.health.current == 18)
	TimeDirector.reset_effects()
	await _wait(40)

	_player.position = Vector2(220, 656)
	_dummy.position.x = 600
	await _tap("heavy", 1, 2)
	_check("Lourd : esquive immédiate, dash fermé", (machine.current_state as AttackState).debug_cancels() == "DODGE")
	await _wait(5)
	_check("Lourd : ouverture du dash", (machine.current_state as AttackState).debug_cancels().contains("DASH"))
	await _wait(35)
	_player.position.x = 240
	_player.facing.set_direction(1)
	await _wait(2)
	var strike := Hitbox.new()
	tree.root.add_child(strike)
	strike.collision_mask_bits = 8
	strike.position = Vector2(240, 656)
	var data := AttackData.new()
	var frame := HitboxFrame.new()
	frame.rect = Rect2(4, -40, 6, 20)
	data.hitbox_frames.append(frame)
	before = _player.health.current
	await _tap("dodge", 1, 3)
	strike.play(data)
	await _wait(1)
	_check("Near miss : récompense à la position de départ", _player.position.x < 222 and
			_player.riposte_left > 0 and _player.health.current == before)
	strike.queue_free()
	TimeDirector.reset_effects()
	await _wait(45)

	var grunt: Grunt = (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate()
	_player.get_parent().add_child(grunt)
	grunt.position = Vector2(650, 656)
	grunt._set_phase(grunt.Phase.ACTIVE)
	var hit := HitResult.new(grunt)
	hit.hit_frame = HitboxFrame.new()
	hit.hit_frame.hitstun = 0.15
	hit.hit_frame.hitstop = 0.0
	Combat.resolve(hit)
	_check("Grunt : attaque interrompue au contact", grunt.debug_phase() == "STAGGER" and not grunt.hitbox._playing)
	await _wait(12)
	_check("Grunt : reprise après étourdissement", grunt.debug_phase() == "IDLE")
	grunt.queue_free()
	await _wait(2)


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
	var display: Display = _player.get_node("../HUD/CombatDisplay")
	var before: int = display.model().hits
	_check("même groupe = un seul hit (5)", await _attack_damage(_dummy) == 5)
	_check("HUD : groupe compté une seule fois", display.model().hits == before + 1 and before > 0)
	display._tick_feedback(2.0)
	_check("HUD : expiration du combo", display.model().hits == 0 and display.model().numbers.is_empty())
	var settings := SettingsManager
	var previous: bool = settings.show_damage
	settings.set_show_damage(true)
	var hit := HitResult.new(_dummy)
	hit.attacker = _player
	hit.hit_frame = f1
	Combat.resolve(hit)
	var amount: int = display.model().numbers[-1].amount if not display.model().numbers.is_empty() else 0
	_check("HUD : dégâts réels", amount == 5)
	settings.set_show_damage(false)
	Combat.resolve(hit)
	_check("HUD : chiffres désactivés, combo actif", display.model().numbers.is_empty() and display.model().hits == 2)
	settings.set_show_damage(previous)
	var counter := HitResult.new(_player)
	counter.damage_dealt = 1
	display._on_hit(counter)
	_check("HUD : impact reçu interrompt le combo", display.model().hits == 0 and display.model().impact_left > 0)
	await _wait_until(func() -> bool: return not TimeDirector.hitstop_active and is_equal_approx(Engine.time_scale, 1.0), 30)


func _test_trace(debug: DebugService) -> void:
	var trace: Trace.Frames = debug.history
	var events := ""
	var edges := ""
	var consumed := ""
	for age in trace.count:
		var frame: Dictionary = trace.at(age)
		var messages: PackedStringArray = frame.events
		events += " ".join(messages)
		edges += frame.edges
		consumed += frame.used
	_check("Trace : pression et relâchement", "+attack" in edges and "-attack" in edges)
	_check("Trace : une transition par appui", edges.count("+attack") == 2 and edges.count("-attack") == 2)
	_check("Trace : consommation du buffer", "attack" in consumed)
	_check("Trace : impact et doublon distingués", "HIT 5" in events and "DUPLICATE" in events)
	await _wait(125)
	_check("Trace : 120 ticks conservés", trace.count == 120 and trace.at(120).is_empty())
	var last: int = trace.at(0).tick
	debug.browse(1)
	await _wait(3)
	var frozen_tick: int = trace.at(0).tick
	_check("Trace : consultation figée", tree.paused and trace.offset == 1 and frozen_tick == last)
	debug.browse(500)
	_check("Trace : borne du curseur", trace.offset == 119)
	Input.action_press("jump")
	await _wait(3)
	TimeDirector.bullet_time(0.1, 0.25)
	TimeDirector.freeze(0.035)
	await _wait(10)
	_check("Trace : arrêt sur impact suspendu", TimeDirector.hitstop_active and Engine.time_scale == 0.25)
	debug.step_once()
	await _wait(4)
	var previous_tick: int = trace.at(1).tick
	_check("Trace : un seul tick depuis le présent", tree.paused and trace.offset == 0 and previous_tick == last)
	_check("Trace : saut maintenu en pause", "+jump" in str(trace.at(0).edges)
			and ("jump" in str(trace.at(0).buffer) or "jump" in str(trace.at(0).used)))
	Input.action_release("jump")
	for i in 3:
		debug.step_once()
		await _wait(3)
	_check("Trace : reprise au ralenti après impact", tree.paused and not TimeDirector.hitstop_active and Engine.time_scale == 0.25)
	debug.toggle_pause()
	await _wait(12)
	_check("Trace : reprise normale", not tree.paused and Engine.time_scale == 1.0)


func _test_time_and_perfect_dodge() -> void:
	_check("timescale 1 avant", is_equal_approx(Engine.time_scale, 1.0))
	TimeDirector.bullet_time(0.3, 0.25)
	await _wait(2)
	_check("bullet time actif (0,25)", is_equal_approx(Engine.time_scale, 0.25))
	await _wait(40)
	_check("retour à 1 après bullet time", is_equal_approx(Engine.time_scale, 1.0))

	var dodged: Array[int] = [0]
	Signals.attach(_player.attack_dodged, func(_r: HitResult) -> void: dodged[0] += 1)
	_player.invulnerability.start(0.5)
	_player.invulnerability.start_perfect_window(0.5)
	Combat.resolve(HitResult.new(_player))
	_check("perfect dodge notifié dans la fenêtre", dodged[0] == 1)
	await _wait(40)
	_player.invulnerability.start(1.0)
	var before: int = dodged[0]
	Combat.resolve(HitResult.new(_player))
	_check("i-frames seules : pas de perfect", dodged[0] == before)
	await _wait(2)
	var trace: Trace.Frames = Debug.history
	var contacts := ""
	for age in 44:
		var messages: PackedStringArray = trace.at(age).events
		contacts += " ".join(messages)
	_check("Inspecteur : perfect et invulnérabilité", "PERFECT" in contacts and "I-FRAMES" in contacts)

	# Une fenêtre parfaite seule ne doit pas prolonger la protection.
	await _wait(70)
	_player.invulnerability.start_perfect_window(0.5)
	var late := HitResult.new(_player)
	late.hit_frame = HitboxFrame.new()
	late.hit_frame.hitstop = 0.0
	var hp_before: int = _player.health.current
	Combat.resolve(late)
	_check("Esquive tardive : aucun perfect hors protection", dodged[0] == before)
	_check("Esquive tardive : dégâts reçus", _player.health.current == hp_before - late.hit_frame.damage)

	await _wait(120)
	_check("timescale revenu à 1", is_equal_approx(Engine.time_scale, 1.0))


func _test_chained_perfects() -> void:
	var count: int = GameState.get_stat(&"perfect_dodges")
	for tick in 120:
		if tick in [0, 36, 72, 96]:
			_player.invulnerability.start(0.15)
			_player.invulnerability.start_perfect_window(0.083)
			Combat.resolve(HitResult.new(_player))
		if tick == 86:
			TimeDirector.freeze(0.1)
		await _wait(1)
		if tick == 75:
			_check("Perfects : ralenti initial actif", Engine.time_scale == 0.25)
		if tick == 93 or tick == 105:
			_check("Perfects : retour à vitesse normale au tick %d" % tick,
					Engine.time_scale == 1.0 and TimeDirector.bullet_factor == 1.0)
	_check("Perfects : quatre récompenses conservées",
			GameState.get_stat(&"perfect_dodges") == count + 4)
	TimeDirector.perfect_dodge()
	_check("Perfects : nouveau ralenti possible", Engine.time_scale == 0.25)
	TimeDirector.reset_effects()
	_check("Perfects : fin immédiate au reset", Engine.time_scale == 1.0)
