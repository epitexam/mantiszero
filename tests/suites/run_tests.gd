extends Node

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

@onready var tree := get_tree()

# Suite de tests headless.
# Lancement : godot --headless --script tests/run_tests.gd
# Code de sortie 0 si tout passe, 1 sinon.

var _failures := 0
var _player: Player
var _camera: PlayerCamera
var _dummy: Enemy


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await tree.process_frame
	tree.root.size = Vector2i(1280, 720)
	await tree.process_frame
	print("=== TESTS MANTISZERO ===")
	var sandbox := await _setup_sandbox()
	await _test_pause_render(sandbox)
	await _test_duel()
	await _test_hitstop()
	await _test_facing()
	await _test_dodge_combat()
	var debug := Debug
	debug.toggle()
	await _test_hitbox()
	await _test_trace(debug)
	await _test_time_and_perfect_dodge()
	await _test_chained_perfects()
	debug.toggle()
	sandbox.queue_free()
	await _wait(2)
	await _test_combat_routes()
	await _test_dodge_exits()
	await _test_dodge_extensions()
	await _test_dodge_regressions()
	await _test_entity_panels()
	await _test_precise_boxes()
	await _test_level()
	await _test_ui_services()
	await _test_debug()
	await _test_endgame_screens()
	await _test_menu_screens()
	await _test_dialogue()
	await _test_boot_screen_routing()
	await _test_menu_input()
	await _test_binding_swap()
	await _test_localization()
	await _test_button_states()
	await _test_scroll_follow()
	await _test_level_select()
	await _test_action_bar_norm()
	await _test_focus_rows()
	await _test_controller_navigation()
	await _test_focus_skips_invalid()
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
	tree.quit(0 if _failures == 0 else 1)


func _wait(frames: int) -> void:
	for i in frames:
		await tree.physics_frame


## Attend qu'un prédicat devienne vrai (garde de max_frames). Rend le succès.
func _wait_until(predicate: Callable, max_frames := 600) -> bool:
	for i in max_frames:
		var matched: bool = predicate.call()
		if matched:
			return true
		await tree.physics_frame
	return false


## Téléporte le joueur vers une sortie et attend la fin réelle de la transition
## (les fondus et le chargement de salle durent un nombre de frames variable).
func _travel(level: World, player: Node2D, target: Vector2) -> void:
	await _wait_until(func() -> bool: return not level._transitioning)
	player.global_position = target
	await _wait_until(func() -> bool: return level._transitioning)
	await _wait_until(func() -> bool: return not level._transitioning)


func _tap(action: String, hold := 2, wait := 0) -> void:
	Input.action_press(action)
	await _wait(hold)
	Input.action_release(action)
	await _wait(wait)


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
	_check("HUD : adversaire unique", display.rival == grunt)
	var second := (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate() as Grunt
	sandbox.add_child(second)
	display._scan()
	_check("HUD : panneau masqué en groupe", display.rival == null)
	second.queue_free()
	grunt.queue_free()
	display._scan()
	_check("HUD : panneau retiré en exploration", display.rival == null)
	var prompts := InputPromptManager
	prompts._set_device(&"gamepad", "Test", &"playstation")
	_check("HUD : aide manette", "[CROSS]" in display._bindings)
	prompts._set_device(&"keyboard", "", &"keyboard")
	_check("HUD : retour clavier", "[CROSS]" not in display._bindings)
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
	tree.current_scene = sandbox
	Debug.toggle()
	await _wait(3)
	var overlay := Debug._overlay as DebugOverlay
	var panels := overlay.get_node("EntityPanels") as Panels
	var frame_count := Debug.history.count
	display._help_time = 0.0
	display._sector_time = 0.0
	router.open_pause()
	_check("Pause : HUD et debug retirés dès l’ouverture", not hud.visible
			and not overlay.is_visible_in_tree() and not Debug._status.is_visible_in_tree())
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
	_check("Pause : aide expirée non relancée", display._help_time <= 0.0 and display._center_hint().is_empty())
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
	var before: int = display._hits
	_check("même groupe = un seul hit (5)", await _attack_damage(_dummy) == 5)
	_check("HUD : groupe compté une seule fois", display._hits == before + 1 and before > 0)
	display._tick_feedback(2.0)
	_check("HUD : expiration du combo", display._hits == 0 and display._numbers.is_empty())
	var settings := SettingsManager
	var previous: bool = settings.show_damage
	settings.set_show_damage(true)
	var hit := HitResult.new(_dummy)
	hit.attacker = _player
	hit.hit_frame = f1
	Combat.resolve(hit)
	var amount: int = display._numbers[-1].amount if not display._numbers.is_empty() else 0
	_check("HUD : dégâts réels", amount == 5)
	settings.set_show_damage(false)
	Combat.resolve(hit)
	_check("HUD : chiffres désactivés, combo actif", display._numbers.is_empty() and display._hits == 2)
	settings.set_show_damage(previous)
	var counter := HitResult.new(_player)
	counter.damage_dealt = 1
	display._on_hit(counter)
	_check("HUD : impact reçu interrompt le combo", display._hits == 0 and display._impact_left > 0)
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


func _test_combat_routes() -> void:
	var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	var p: Player = scene.get_node("Player")
	var enemy: Grunt = scene.get_node("Grunt")
	enemy.set_physics_process(false)
	enemy.health.max_health = 500
	enemy.health.current = 500
	enemy.position = p.position + Vector2(36, 0)
	await _wait(5)
	await _tap("attack", 1, 1)
	await _tap("heavy", 1)
	await _wait_until(func() -> bool: return p.combo.attack == p.first_attack.heavy_followup, 15)
	_check("Route légère-lourde et confirmation", p.combo.attack == p.first_attack.heavy_followup and p.flow.tension == 12)
	await _wait(34)
	_check("Style : deux coups distincts", p.flow.rank() != "D" and p.flow.tension == 24)
	enemy.position = p.position + Vector2(38, 0)
	await _tap("heavy", 1, 2)
	_check("Lourde neutre", p.combo.attack == p.flow.HEAVY)
	await _wait(40)

	enemy.position = p.position + Vector2(34, 0)
	p.facing.set_direction(1)
	await _tap("guard", 2)
	var strike := HitResult.new(p)
	strike.hit_frame = HitboxFrame.new()
	strike.direction = -1
	strike.attacker = enemy
	var hp: int = p.health.current
	Combat.resolve(strike)
	_check("Parade parfaite : contre armé", p.flow.counter_left > 0 and p.health.current == hp)
	await _tap("attack", 1, 12)
	_check("Contre confirmé", p.combo.attack == p.flow.COUNTER and p.flow.counter_left == 0 and p.flow.confirm_left > 0)
	await _wait(30)
	Input.action_press("guard")
	await _wait(10)
	Combat.resolve(strike)
	_check("Garde tenue : absorption frontale", p.health.current == hp and p.flow.guard == 76)
	strike.hit_frame.guard_damage = 100
	Combat.resolve(strike)
	Input.action_release("guard")
	_check("Garde brisée : dégâts et sortie", p.health.current < hp and not p.flow.guarding)
	await _wait(45)

	enemy.position = p.position + Vector2(40, 0)
	enemy.facing.set_direction(-1)
	enemy.call("_set_phase", enemy.Phase.GUARD)
	var blow := HitResult.new(enemy)
	blow.hit_frame = HitboxFrame.new()
	blow.hit_frame.hitstop = 0
	blow.direction = 1
	var before: int = enemy.health.current
	Combat.resolve(blow)
	_check("Grunt : garde frontale", enemy.health.current == before)
	blow.hit_frame.guard_damage = 110
	Combat.resolve(blow)
	_check("Grunt : brise-garde", enemy.health.current < before and enemy.debug_phase() == "STAGGER")

	enemy.health.current = 40
	p.flow.tension = 59
	_check("Exécution : tension insuffisante", p.flow.target_for_finish(p) == null)
	p.flow.tension = 60
	Input.action_press("move_down")
	await _tap("heavy", 2)
	Input.action_release("move_down")
	await _wait(14)
	_check("Exécution : cible éliminée, coût unique", not is_instance_valid(enemy) and p.flow.tension == 0)
	await _wait(35)
	var dummy: Enemy = (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate()
	scene.add_child(dummy)
	dummy.position = p.position + Vector2(36, 0)
	Input.action_press("move_up")
	await _tap("heavy", 2)
	Input.action_release("move_up")
	await _wait_until(func() -> bool: return p.flow.confirm_left > 0, 15)
	_check("Launcher : cible projetée", p.combo.attack == p.flow.LAUNCH and dummy.velocity.y < 0)
	await _tap("jump", 7, 2)
	_check("Launcher : saut annulant la récupération", not p.is_on_floor() and p.velocity.y < 0)
	await _tap("attack", 1, 7)
	_check("Aérien : première volée", p.combo.attack == p.flow.AIR and p.flow.air_left == 2)
	await _tap("attack", 1, 9)
	_check("Aérien : deuxième volée", p.combo.attack == p.flow.AIR.next_attack)
	await _tap("heavy", 1, 10)
	_check("Aérien : pilon et projection", p.combo.attack == p.flow.SLAM and dummy.velocity.y > 0)
	await _wait(35)
	_check("Aérien : recharge au sol", p.is_on_floor() and p.flow.air_left == 3)
	# Même coup répété : moins de style, pas de double récompense par groupe.
	var flow := CombatFlow.new()
	var hit := HitResult.new(dummy)
	hit.damage_dealt = 3
	p.combo.register(p.first_attack)
	flow.begin_move(p.first_attack)
	flow.confirm(p, hit)
	flow.confirm(p, hit)
	_check("Style : score unique par attaque", flow.style == 24 and flow.tension == 12)
	flow.begin_move(p.first_attack)
	flow.confirm(p, hit)
	_check("Style : répétition dévalorisée", flow.style == 30 and flow.tension == 16)
	flow.tick(p, 2.0)
	_check("Style : perte après inactivité", flow.style < 30)

	# Hors de portée, la touche lourde reste en attente avant la fenêtre normale.
	dummy.position = Vector2(700, 656)
	await _tap("attack", 1, 1)
	await _tap("heavy", 1, 4)
	_check("Cancel : pas de confirmation dans le vide", p.flow.confirm_left == 0 and p.combo.attack == p.first_attack)
	await _wait(5)
	_check("Cancel : branche normale après le délai", p.combo.attack == p.first_attack.heavy_followup)
	await _wait(30)

	dummy.position = p.position + Vector2(45, 0)
	dummy.health.current = 12
	p.flow.tension = 90
	Input.action_press("jump")
	await _wait(5)
	Input.action_release("jump")
	Input.action_press("move_down")
	await _tap("heavy", 2)
	Input.action_release("move_down")
	_check("Exécution : variante aérienne", p.combo.attack == p.flow.AIR_FINISH)
	await _wait(15)
	_check("Exécution aérienne : coût et élimination", p.flow.tension == 30 and not is_instance_valid(dummy))
	scene.queue_free()
	await _wait(2)


func _test_dodge_exits() -> void:
	for mode: String in ["run", "brake", "guard", "held", "early", "late", "attack"]:
		var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
		tree.root.add_child(scene)
		var p: Player = scene.get_node("Player")
		p.position.x = 250
		await _wait(4)
		if mode in ["run", "brake"]:
			Input.action_press("move_right")
		if mode == "held":
			Input.action_press("guard")
			await _wait(30)
		await _tap("dodge", 1, 3)
		if mode == "brake":
			Input.action_release("move_right")
			Input.action_press("move_left")
		if mode in ["guard", "attack"]:
			Input.action_press(mode)
		await _wait(4)
		if mode == "attack":
			_check("Esquive : frappe à 100 ms", p.state_machine.current_state.name == "Attack")
		await _wait(3)
		var state: StringName = p.state_machine.current_state.name
		match mode:
			"run":
				_check("Esquive : course sans arrêt", state == "Run" and p.velocity.x >= 275)
			"brake":
				_check("Esquive : freinage et retour", state == "Run" and p.velocity.x < 0 and p.position.x < 310)
			"guard", "held":
				_check("Esquive : garde " + mode, state == "Guard" and not p.is_invulnerable()
						and (p.flow.parry_left > 0) == (mode == "guard"))
			"early", "late":
				if mode == "late":
					await _wait(6)
				await _tap("dodge", 1, 5 if mode == "late" else 11)
				_check("Esquive : tampon " + mode, (p.state_machine.current_state.name == "Dodge") == (mode == "late"))
		for action: StringName in ["move_left", "move_right", "guard", "attack"]:
			Input.action_release(action)
		scene.queue_free()
		await _wait(2)


func _test_dodge_extensions() -> void:
	var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	var p: Player = scene.get_node("Player")
	scene.get_node("Grunt").queue_free()
	var dummy: Enemy = (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate()
	scene.add_child(dummy)
	p.position = Vector2(220, 656)
	dummy.position = Vector2(255, 656)
	await _wait(5)
	var hp: int = dummy.health.current
	Input.action_press("move_right")
	await _tap("dodge", 1, 7)
	_check("Traversée : réorientation après le croisement", p.position.x > dummy.position.x and p.facing.direction == -1)
	await _tap("attack", 1, 6)
	Input.action_release("move_right")
	_check("Traversée : frappe derrière malgré la direction maintenue", dummy.health.current < hp)
	await _wait(55)
	p.position.x = 280
	dummy.position.x = 700
	p.facing.set_direction(1)
	await _tap("jump", 6)
	await _tap("dodge", 1, 1)
	_check("Air dodge : une charge et protection", p.air_dodges_left == 0 and p.is_invulnerable())
	p.dodge_cooldown_timer = 0
	_check("Air dodge : recharge interdite en vol", not p.can_dodge())
	p.flow.air_left = 0
	Combat.resolve(HitResult.new(p))
	_check("Perfect aérien : une frappe de plus, aucune esquive", p.flow.air_left == 1 and not p.can_dodge())
	await _tap("attack", 1, 1)
	_check("Perfect aérien : sortie immédiate", p.combo.attack == p.flow.AIR and p.flow.air_left == 0)
	TimeDirector.reset_effects()
	await _wait(90)
	_check("Air dodge : recharge à l’atterrissage", p.is_on_floor() and p.air_dodges_left == 1)
	p.position.x = 400
	p.facing.set_direction(1)
	for i in 2:
		await _tap("dodge", 1, 21)
		_check("Fatigue : esquive %d sans pénalité" % (i + 1), p.can_dodge())
	await _tap("dodge", 1, 1)
	_check("Fatigue : troisième recharge allongée", p.dodge_chain == 3 and p.dodge_cooldown_timer > 0.4)
	Combat.resolve(HitResult.new(p))
	_check("Perfect : annulation de la fatigue", p.dodge_chain == 0 and p.dodge_cooldown_timer <= 0.32)
	TimeDirector.reset_effects()
	await _wait(45)
	p.position.x = 300
	p.state_machine.transition_to("attack", {"data": p.first_attack.next_attack})
	await _wait(10)
	await _tap("dodge", 1, 1)
	Combat.resolve(HitResult.new(p))
	await _tap("attack", 1, 1)
	_check("Perfect : riposte intercalée", p.combo.attack == p.riposte_attack)
	await _tap("attack", 1, 9)
	_check("Perfect : reprise au troisième léger", p.combo.attack == p.first_attack.next_attack.next_attack)
	TimeDirector.reset_effects()
	scene.queue_free()
	await _wait(2)


func _test_dodge_regressions() -> void:
	for scenario: String in ["hurt", "second", "dash", "range"]:
		var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
		tree.root.add_child(scene)
		var p: Player = scene.get_node("Player")
		var e: Grunt = scene.get_node("Grunt")
		p.position = Vector2(200, 656)
		e.position = Vector2(410, 656)
		e.attack_period = 999
		e.chase_speed = 0
		e.facing.set_direction(-1)
		await _wait(6)
		var hit := HitResult.new(p)
		hit.hit_frame = HitboxFrame.new()
		hit.hit_frame.hitstop = 0
		hit.direction = -1
		hit.attacker = e
		match scenario:
			"hurt":
				await _tap("attack", 2, 6)
				_check("J1 actif avant interruption", p.combo.reached_active)
				Combat.resolve(hit)
				await _wait(18)
				await _tap("dodge")
				await _tap("attack", 2, 7)
				_check("Dégâts puis esquive, la chaîne repart à J1", p.combo.attack == p.first_attack)
			"second":
				await _tap("dodge")
				Combat.resolve(hit)
				await _wait(20)
				var extra: Grunt = (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate()
				extra.position = Vector2(375, 656)
				scene.add_child(extra)
				_check("Renfort teinté dès son apparition", extra.visual.modulate == e.visual.modulate and e.visual.modulate != Color.WHITE)
				await _tap("dodge")
				await _tap("dash")
				_check("La riposte précédente ne débloque pas le dash anticipé", p.riposte_left > 0 and p.state_machine.current_state.name == "Dodge")
				await _wait(5)
				_check("Dash en mémoire à l'ouverture du cancel", p.state_machine.current_state.name == "Dash")
				TimeDirector.reset_effects()
				_check("Fin du ralenti pour les deux ennemis", e.visual.modulate == Color.WHITE and extra.visual.modulate == Color.WHITE)
			"dash":
				p.state_machine.transition_to("attack", {"data": p.first_attack.next_attack})
				await _wait(10)
				await _tap("dodge")
				Combat.resolve(hit)
				await _tap("attack", 2, 5)
				_check("Riposte avant dash", p.combo.attack == p.riposte_attack)
				await _tap("dash")
				await _tap("attack", 2, 2)
				_check("J2, perfect, riposte, dash puis J3", p.combo.attack == p.first_attack.next_attack.next_attack)
			"range":
				e.position.x = p.position.x + 48
				await _wait(3)
				await _tap("dodge", 1, 4)
				e._set_phase(e.Phase.ACTIVE)
				await _wait(19)
				_check("Riposte tardive sur l'attaquant esquivé", p.riposte_target == e and p.riposte_left > 0)
				var hp: int = e.health.current
				await _tap("attack", 1, 18)
				_check("La riposte rejoint la cible après le recul", hp - e.health.current == 18)
		TimeDirector.reset_effects()
		scene.queue_free()
		await _wait(2)


func _test_group_guide(debug: DebugService, panels: Panels) -> void:
	for factor: float in [1.0, 0.25]:
		for delay: int in [0, 2]:
			var arena: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
			tree.root.add_child(arena)
			var p: Player = arena.get_node("Player")
			p.position = Vector2(400, 656)
			var enemies: Array[Grunt] = [arena.get_node("Grunt")]
			for i in 3:
				var extra: Grunt = (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate()
				arena.add_child(extra)
				enemies.append(extra)
			# Le premier dans l'arbre est hors de portée. Les deux derniers
			# frappent de part et d'autre du joueur au même tick.
			var offsets: Array[int] = [100, 30, -36, 36]
			for i in enemies.size():
				var foe := enemies[i]
				foe.position = p.position + Vector2(offsets[i], 0)
				foe.chase_speed = 0
				foe.attack_period = 999
			await _wait(8)
			if factor < 1:
				TimeDirector.bullet_time(4.0, factor)
			for foe in enemies:
				foe._set_phase(foe.Phase.WINDUP)
				foe._timer = foe.windup_time - 0.11
			enemies[1]._timer -= delay * factor / 60.0
			var id := enemies[2].get_instance_id()
			var found := await _wait_until(func() -> bool:
				return panels.guides.has(id) and panels.guides[id].impact_ticks == 3, 60)
			var title := "Groupe x%.2f, décalage %d F" % [factor, delay]
			_check(title + " suivi des quatre ennemis", found and panels.guides.size() == enemies.size())
			if found and panels.guides.size() == enemies.size():
				var prompts := 0
				var simultaneous := 0
				var later := 0
				for guide: Panels.Guide in panels.guides.values():
					if guide.cue == Panels.Guide.Cue.NOW:
						prompts += 1
						_check(title + " premier contact et nombre de frappes", guide.impact_ticks == 3
								and guide.simultaneous == (3 if delay == 0 else 2))
					elif guide.cue == Panels.Guide.Cue.SAME_TICK:
						simultaneous += 1
					elif guide.cue == Panels.Guide.Cue.LATER:
						later += 1
				_check(title + " une seule consigne", prompts == 1 and simultaneous == (2 if delay == 0 else 1)
						and later == (0 if delay == 0 else 1))
				_check(title + " cible lointaine écartée", panels.guides[enemies[0].get_instance_id()].cue == Panels.Guide.Cue.OUT_OF_RANGE)
				var before: int = debug.get_counters().perfect_dodges
				debug.toggle_pause()
				await _wait(2)
				Input.action_press("dodge")
				debug.step_once()
				await _wait(3)
				Input.action_release("dodge")
				debug.toggle_pause()
				await _wait(2)
				_check(title + " deux hitbox actives, un seul perfect", enemies[2].hitbox.is_active()
						and enemies[3].hitbox.is_active() and debug.get_counters().perfect_dodges == before + 1
						and p.riposte_target in enemies.slice(1 if delay == 0 else 2)
						and p.health.current == p.health.max_health)
				if delay > 0:
					var followup: Panels.Guide = panels.guides[enemies[1].get_instance_id()]
					_check(title + " sortie de portée après le perfect", followup.cue == Panels.Guide.Cue.OUT_OF_RANGE
							and followup.impact_ticks == (4 if factor == 1.0 else 2))
					await _wait(maxi(0, followup.impact_ticks - 1))
					var early: bool = enemies[1].hitbox.is_active()
					await _wait(1)
					_check(title + " début de la frappe décalée au tick prévu", not early and enemies[1].hitbox.is_active()
							and not enemies[1].hitbox.has_contact(p, 0) and p.dodge_cooldown_timer > 0
							and debug.get_counters().perfect_dodges == before + 1)
			TimeDirector.reset_effects()
			arena.queue_free()
			await _wait(2)


class MotionCase:
	var title: String
	var gap: float
	var player_speed: float
	var enemy_speed: float
	var cue: Panels.Guide.Cue
	var ticks: int

	func _init(label: String, distance: float, hero: float, foe: float, expected: Panels.Guide.Cue, delay: int) -> void:
		title = label
		gap = distance
		player_speed = hero
		enemy_speed = foe
		cue = expected
		ticks = delay


func _test_moving_guide(debug: DebugService, panels: Panels) -> void:
	# Écart, vitesse joueur, vitesse Grunt, consigne, premier contact à partir du relevé.
	for sample: MotionCase in [
		MotionCase.new("Freinage du joueur", 67, 280, 0, Panels.Guide.Cue.APPROACH, 4),
		MotionCase.new("Fuite du joueur", 50, -280, 0, Panels.Guide.Cue.OUT_OF_RANGE, -1),
		MotionCase.new("Recul du Grunt", 49, 0, 280, Panels.Guide.Cue.OUT_OF_RANGE, -1),
		MotionCase.new("Grunt en mouvement", 72, 0, -280, Panels.Guide.Cue.NOW, 4),
		MotionCase.new("Entrée tardive dans la hitbox", 71, 0, -190, Panels.Guide.Cue.WAIT, 7),
		MotionCase.new("Fuite bloquée par le mur", 49, -280, 0, Panels.Guide.Cue.NOW, 4),
		MotionCase.new("Saut", 50, 0, 0, Panels.Guide.Cue.OUT_OF_RANGE, -1),
		MotionCase.new("Course et changement de côté", 9, 280, 0, Panels.Guide.Cue.NOW, 4),
		MotionCase.new("Perfect sur la seconde vague", 36, 0, 0, Panels.Guide.Cue.WAIT, 8),
		MotionCase.new("Perfect en mouvement", 72, 0, -280, Panels.Guide.Cue.NOW, 4),
	]:
		var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
		tree.root.add_child(scene)
		var p: Player = scene.get_node("Player")
		var e: Grunt = scene.get_node("Grunt")
		p.position = Vector2(20 if sample.title == "Fuite bloquée par le mur" else 300, 656)
		e.position = p.position + Vector2(sample.gap, 0)
		e.attack_period = 999
		e.chase_speed = 0
		await _wait(8)
		var title: String = sample.title
		p.velocity.x = sample.player_speed
		e.velocity.x = sample.enemy_speed
		if title == "Perfect sur la seconde vague":
			e.attack_data = e.attack_data.duplicate(true)
			var first: HitboxFrame = e.attack_data.hitbox_frames[0]
			var second := first.duplicate() as HitboxFrame
			first.frame_end = 0
			first.rect = Rect2(8, -40, 4, 28)
			second.frame_start = 4
			second.hit_group = 1
			e.attack_data.hitbox_frames.append(second)
		if title == "Saut":
			p.state_machine.transition_to("jump")
		if title == "Course et changement de côté":
			Input.action_press("move_right")
		e._set_phase(e.Phase.WINDUP)
		e._timer = e.windup_time - 0.058
		await _wait(1)
		var guide: Panels.Guide = panels.guides[e.get_instance_id()]
		var delay: int = sample.ticks
		_check(title + " prévision", guide.cue == sample.cue and (guide.impacts.is_empty()
				if delay < 0 else guide.impact_ticks == delay and guide.impacts.size() == 1))
		if title.begins_with("Perfect"):
			if title == "Perfect sur la seconde vague":
				await _wait(4)
				delay -= 4
				guide = panels.guides[e.get_instance_id()]
				_check(title + " après une première frappe manquée", not e.hitbox.has_contact(p, 0)
						and guide.cue == Panels.Guide.Cue.NOW and guide.impact_ticks == delay and guide.impacts[0].group == 1)
			debug.toggle_pause()
			await _wait(2)
			Input.action_press("dodge")
			debug.step_once()
			await _wait(3)
			Input.action_release("dodge")
			debug.toggle_pause()
			await _wait(delay - 1)
			_check(title + " au tick annoncé", p.riposte_target == e and p.health.current == p.health.max_health)
		elif delay < 0:
			await _wait(12)
			_check(title + " aucun contact", not e.hitbox.has_contact(p, 0) and p.health.current == p.health.max_health)
		else:
			await _wait(delay - 1)
			var early: bool = e.hitbox.has_contact(p, 0)
			await _wait(1)
			_check(title + " contact au tick annoncé", not early and e.hitbox.has_contact(p, 0))
		Input.action_release("move_right")
		TimeDirector.reset_effects()
		scene.queue_free()
		await _wait(2)


func _test_multi_guide(panels: Panels) -> void:
	for slow: bool in [false, true]:
		var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
		tree.root.add_child(scene)
		var p: Player = scene.get_node("Player")
		var e: Grunt = scene.get_node("Grunt")
		p.position = Vector2(300, 656)
		e.position = Vector2(336, 656)
		e.attack_period = 999
		await _wait(8)
		# Ordre volontairement mélangé. Groupe 7 répété, groupe 8 simultané,
		# groupe 9 à F3, groupe 10 après la fin réelle de la phase active.
		e.attack_data = e.attack_data.duplicate(true)
		var original: HitboxFrame = e.attack_data.hitbox_frames[0]
		e.attack_data.hitbox_frames.clear()
		for spec: Array in [[9, 3], [7, 0], [8, 0], [7, 1], [10, 9]]:
			var segment := original.duplicate() as HitboxFrame
			segment.hit_group = spec[0]
			segment.frame_start = spec[1]
			segment.frame_end = spec[1]
			e.attack_data.hitbox_frames.append(segment)
		if slow:
			TimeDirector.bullet_time(4.0, 0.25)
		e._set_phase(e.Phase.WINDUP)
		e._timer = e.windup_time - 0.01
		# Consommer les groupes sans recul, gel ou changement de trajectoire.
		p.invulnerability.start(2.0)
		var id := e.get_instance_id()
		var title := "Multi-impact " + ("ralenti" if slow else "normal")
		var gap := 12 if slow else 3
		await _wait(1)
		var guide: Panels.Guide = panels.guides[id]
		_check(title + " deux impacts simultanés et un différé", guide.cue == panels.Guide.Cue.NOW
				and guide.simultaneous == 2 and guide.impacts.size() == 3 and guide.impacts[2].group == 9
				and guide.impacts[2].tick == guide.impact_ticks + gap and not e.hitbox.has_contact(p, 7))
		await _wait(guide.impact_ticks)
		guide = panels.guides[id]
		_check(title + " groupes consommés retirés", e.hitbox.has_contact(p, 7) and e.hitbox.has_contact(p, 8)
				and guide.impacts.size() == 1 and guide.impacts[0].group == 9 and guide.impact_ticks == gap)
		await _wait(gap - 1)
		var early: bool = e.hitbox.has_contact(p, 9)
		await _wait(1)
		_check(title + " dernier contact et fin du guide", not early and e.hitbox.has_contact(p, 9)
				and panels.guides[id].cue == panels.Guide.Cue.NONE)
		TimeDirector.reset_effects()
		scene.queue_free()
		await _wait(2)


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
	_check("Maj + F3 ouvre la vue combat", debug.recording and debug._mode == debug.Mode.FIELD)
	if not debug.recording:
		return
	var panels := debug._overlay.get_node("EntityPanels") as Panels
	_check("Vue combat sans les panneaux de télémétrie", panels.is_physics_processing()
			and not (debug._overlay.get_node("FullView") as Control).visible and not (debug._overlay.get_node("TopBar") as Control).visible)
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
		for ticks: int in [6, 5, 1]:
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
				return panels.guides.has(id) and panels.guides[id].impact_ticks == ticks, 135)
			var title := "Guide x%.2f T-%d" % [factor, ticks]
			_check(title + " prédit la fenêtre", reached and panels.guides[id].perfect_ticks == 5
					and panels.guides[id].cue == (panels.Guide.Cue.WAIT if ticks == 6 else panels.Guide.Cue.NOW))
			# Maintenir la commande en pause pour l'appliquer au tick indiqué.
			debug.toggle_pause()
			await _wait(2)
			Input.action_press("dodge")
			debug.step_once()
			await _wait(3)
			Input.action_release("dodge")
			debug.toggle_pause()
			await _wait(ticks - 1)
			_check(title + " correspond au premier contact", e.hitbox.is_active()
					and (p.riposte_left > 0) == (ticks <= 5) and p.health.current == p.health.max_health)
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


func _test_ui_services() -> void:
	# SettingsManager : aller-retour sur un fichier temporaire.
	var settings := SettingsManager
	var previous_master: float = settings.master_volume
	settings.master_volume = 0.5
	var save_error: Error = settings.save_settings("user://test_settings.cfg")
	settings.master_volume = 1.0
	settings.load_settings("user://test_settings.cfg")
	_check("SettingsManager round-trip",
		save_error == OK and is_equal_approx(settings.master_volume, 0.5))
	_check("Fichier de test", DirAccess.remove_absolute("user://test_settings.cfg") == OK)
	settings.master_volume = previous_master
	settings.load_settings()

	# Migration de l'ancien schéma [display].
	var legacy := ConfigFile.new()
	legacy.set_value("display", "fullscreen", true)
	legacy.set_value("display", "vsync", false)
	_check("Fichier de test", legacy.save("user://test_legacy.cfg") == OK)
	settings.load_settings("user://test_legacy.cfg")
	_check("migration [display] fullscreen -> window_mode",
		settings.window_mode == settings.WINDOW_MODE_FULLSCREEN)
	_check("migration [display] vsync", settings.vsync == false)
	_check("Fichier de test", DirAccess.remove_absolute("user://test_legacy.cfg") == OK)
	settings.load_settings()

	# UIRouter : ouverture / fermeture de la pause.
	var router := UIRouter
	router.open_pause()
	await _wait(2)
	_check("UIRouter ouvre N02 et met le jeu en pause",
		tree.paused and router._stack.size() == 1)
	router.close_pause()
	await _wait(2)
	_check("UIRouter reprend le jeu", not tree.paused and router._stack.is_empty())

	# Modale : bloque la couche menu tant qu'elle est ouverte.
	router.confirm("TEST", "TEST", Callable())
	await _wait(2)
	_check("modale bloque la couche menu",
		router.is_blocking()
		and router._menu_layer.process_mode == Node.PROCESS_MODE_DISABLED)
	router._confirm.cancel_button().pressed.emit()
	await _wait(2)
	_check("fermeture modale débloque la couche menu",
		not router.is_blocking()
		and router._menu_layer.process_mode == Node.PROCESS_MODE_ALWAYS)

	# N05 : DEPLOY demande confirmation avant de lancer le niveau.
	router._on_screen_action(MenuActions.GAME_DEPLOY,
		{"level_id": "level_01", "cell": Vector2i.ZERO})
	await _wait(2)
	_check("déploiement : confirmation demandée", router._confirm.visible)
	router._confirm.cancel_button().pressed.emit()
	await _wait(2)
	_check("déploiement annulé : aucun chargement", not router.is_blocking())

	# Theme : variations canoniques présentes.
	var theme := load("res://theme/mantiszero_theme.tres") as Theme
	_check("Theme chargé", theme != null)
	if theme != null:
		var types := theme.get_type_list()
		_check("variation MenuButtonPrimary", &"MenuButtonPrimary" in types)
		_check("variation BadgeNumeric", &"BadgeNumeric" in types)
		_check("variation DebugPanel", &"DebugPanel" in types)
		_check("variation DebugValueWarn", &"DebugValueWarn" in types)

	# Contraste WCAG 2.2 AA des paires principales.
	_check("contraste on-surface/surface >= 4.5",
		_contrast(UiTokens.ON_SURFACE, UiTokens.SURFACE) >= 4.5)
	_check("contraste on-primary/primary >= 4.5",
		_contrast(UiTokens.ON_PRIMARY, UiTokens.PRIMARY) >= 4.5)
	_check("contraste outline/surface >= 3.0",
		_contrast(UiTokens.OUTLINE, UiTokens.SURFACE) >= 3.0)


func _test_debug() -> void:
	var debug_node := Debug
	_check("Debug disponible en build debug", debug_node.is_available() == OS.is_debug_build())
	debug_node.toggle()
	await _wait(2)
	_check("Debug ouvre le panneau N08", debug_node.is_open())
	debug_node.toggle_pause()
	_check("F6 suspend la simulation", tree.paused)
	debug_node.toggle()
	_check("F3 libère la pause debug", not tree.paused)
	debug_node.toggle()
	debug_node.toggle_pause()
	var router := UIRouter
	router.open_pause()
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_F3
		key.pressed = down
		Input.parse_input_event(key)
		await tree.process_frame
	_check("La pause du menu survit à F3", tree.paused and not debug_node.owns_pause()
			and not debug_node._overlay.is_visible_in_tree() and debug_node.recording)
	router.close_pause()
	_check("F6 puis Échap rend la main au jeu", not tree.paused and debug_node._overlay.is_visible_in_tree())
	debug_node.toggle()
	await _wait(2)
	_check("Debug ferme le panneau N08", not debug_node.is_open())
	var boxes_before: bool = debug_node.is_layer_enabled(&"boxes")
	debug_node.toggle_layer(&"boxes")
	_check("Debug bascule un calque", debug_node.is_layer_enabled(&"boxes") != boxes_before)
	debug_node.toggle_layer(&"boxes")
	_check("N08 : navigation en rangées",
		(debug_node._overlay as DebugOverlay)._focus_controller != null
		and (debug_node._overlay as DebugOverlay)._focus_controller.row_count() > 0)
	var overlay: DebugOverlay = debug_node._overlay
	overlay.set_compact(true)
	var title: String = overlay._compact_title.text
	overlay.cycle_section()
	_check("N08 : changement de section compacte", overlay._compact_title.text != title)
	debug_node.performance_history.clear()
	debug_node.performance_history.sample(1)
	debug_node.performance_history.sample(10001)
	overlay._graph.samples = PackedFloat32Array()
	overlay._refresh()
	_check("N08 : graphique ignoré en compact", overlay._graph.samples.is_empty())
	overlay.set_compact(false)
	_check("N08 : graphique restauré", overlay._graph.samples == PackedFloat32Array([10.0]))
	debug_node.performance_history.clear()
	_check("N08 : une zone de scroll par colonne",
		overlay.get_node_or_null("FullView/Columns/LeftScroll") is ScrollContainer
		and overlay.get_node_or_null("FullView/Columns/CenterScroll") is ScrollContainer
		and overlay.get_node_or_null("FullView/Columns/RightScroll") is ScrollContainer)
	_check("N08 : barre de filtre présente",
		overlay.get_node_or_null("TopBar/TopMargin/TopRow/Filter") is LineEdit)
	var section: DebugSection = overlay._sections[0]
	_check("N08 : en-tête fin", (section.get_node("VBox/Header") as Control).get_combined_minimum_size().y <= 24)
	section.set_collapsed(true)
	_check("N08 : section pliable",
		section.is_collapsed() and not (section.get_node("%Body") as Control).visible)
	section.set_collapsed(false)
	_check("N08 : section dépliable",
		not section.is_collapsed() and (section.get_node("%Body") as Control).visible)
	var section_scene := load("res://scenes/ui/debug/debug_section.tscn") as PackedScene
	var probe := section_scene.instantiate() as DebugSection
	tree.root.add_child(probe)
	await _wait(1)
	probe.setup("PROBE", "99")
	probe.update_rows([DebugRow.make("T", "V", DebugRow.Tone.WARN)])
	_check("N08 : ton WARN appliqué",
		(probe.get_node("%Rows").get_child(0).get_child(1) as Label).theme_type_variation
		== &"DebugValueWarn")
	probe.update_rows([
		DebugRow.make("ALPHA", "1"),
		DebugRow.make("BETA", "2"),
	])
	_check("N08 : filtre garde la correspondance", probe.apply_filter("alp") == 1)
	_check("N08 : filtre masque les autres rangées",
		(probe.get_node("%Rows").get_child(0) as Control).visible
		and not (probe.get_node("%Rows").get_child(1) as Control).visible)
	_check("Aucune correspondance", probe.apply_filter("zzz") == 0)
	_check("N08 : filtre sans résultat replie la section", probe.is_collapsed())
	_check("Toutes les lignes visibles", probe.apply_filter("") == 2)
	_check("N08 : filtre vidé restaure",
		not probe.is_collapsed()
		and (probe.get_node("%Rows").get_child(1) as Control).visible)
	probe.queue_free()
	await _wait(1)
	var inspector: DebugSection = overlay._provider_sections[&"ui"]
	var header := inspector.get_node("%Title") as Label
	_check("N08 : titre compact en Space Mono", header.get_theme_font_size("font_size") == 13
			and header.get_theme_font("font").resource_path == "res://assets/fonts/SpaceMono-Bold.ttf")
	var column := inspector.get_parent()
	overlay._float_section(inspector, Vector2(30, 40))
	overlay._close_section(inspector)
	_check("N08 : fermeture inspecteur flottant", not (inspector.get_parent() as Control).visible and inspector.get_parent() != column)
	overlay.reopen_all()
	_check("N08 : restauration inspecteur", inspector.visible and inspector.get_parent() == column)
	var perf := PerfLog.new()
	perf.sample(1)
	for i in range(1, 21):
		perf.sample(i * 10000 + 1)
	perf.sample(250001)
	var metrics := perf.snapshot()
	var p95: float = metrics.p95_ms
	var peak: float = metrics.peak_ms
	_check("N08 : P95 et pic", p95 == 10 and peak == 50)
	perf.sample(10250001)
	_check("N08 : fenêtre de dix secondes", perf.count == 1)
	var was_available: bool = debug_node._available
	debug_node._available = false
	_check("Debug inerte quand indisponible", not debug_node.is_layer_enabled(&"boxes"))
	_check("Export désactivé hors debug", debug_node.export_report() == "")
	debug_node._available = was_available


func _test_endgame_screens() -> void:
	var router := UIRouter
	var event_bus := EventBus
	var game_state := GameState
	var sandbox: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
	tree.root.add_child(sandbox)
	var debug_node := Debug
	debug_node.toggle()
	await _wait(4)
	var damage: int = game_state.get_stat(&"damage_taken")
	var hit := HitResult.new(sandbox.player)
	hit.hit_frame = HitboxFrame.new()
	hit.hit_frame.damage = 100
	hit.hit_frame.hitstop = 0.07
	Combat.resolve(hit)
	event_bus.player_died.emit()
	await _wait(2)
	_check("mort -> N09 unique", tree.paused and router._has_screen(&"N09") and router._stack.size() == 1)
	_check("mort : HUD et debug masqués", not (sandbox.get_node("HUD") as CanvasLayer).visible and not debug_node.is_open())
	_check("mort : hitstop terminé et dégâts inclus", not TimeDirector.hitstop_active and Engine.time_scale == 1.0 and (router._stack[-1] as Defeat)._damage.text == str(damage + 100))
	debug_node.toggle()
	var path: String = debug_node.export_report()
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var frames: Array = report.physics_frames
	var postmortem: bool = report.postmortem
	_check("rapport : pause et coup fatal", tree.paused and str(report.ui.pause) == "N09" and postmortem
		and not frames.is_empty() and "HIT 100" in str(frames[-1].events))
	_check("Fichier de test", DirAccess.remove_absolute(path) == OK)
	sandbox.queue_free()
	router.clear_stack()
	await _wait(2)
	_check("fin de partie nettoyée", not tree.paused)
	event_bus.mission_completed.emit(game_state.run_stats)
	await _wait(2)
	_check("mission -> N10 affiché", tree.paused and router._has_screen(&"N10"))
	router.clear_stack()
	await _wait(2)


func _test_menu_screens() -> void:
	var paths := [
		"res://scenes/ui/screens/title_screen.tscn",
		"res://scenes/ui/screens/main_menu.tscn",
		"res://scenes/ui/screens/pause_menu.tscn",
		"res://scenes/ui/screens/settings_menu.tscn",
		"res://scenes/ui/screens/video_settings.tscn",
		"res://scenes/ui/screens/level_select.tscn",
		"res://scenes/ui/screens/keybindings_menu.tscn",
		"res://scenes/ui/screens/menu_controls.tscn",
		"res://scenes/ui/screens/game_over.tscn",
		"res://scenes/ui/screens/mission_clear.tscn",
		"res://scenes/ui/screens/credits.tscn",
	]
	for path: String in paths:
		var scene := load(path) as PackedScene
		var screen := scene.instantiate() as MenuScreen
		tree.root.add_child(screen)
		await _wait(2)
		var backdrop := screen.get_node("Frame/Backdrop") as TextureRect
		_check("Fond illustré %s" % path.get_file(), backdrop.texture != null
			and backdrop.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		screen.focus_first()
		await _wait(1)
		var focused := screen.get_viewport().gui_get_focus_owner()
		_check("focus initial %s" % path.get_file(),
			focused != null and screen.is_ancestor_of(focused))
		screen.queue_free()
		await _wait(2)


func _test_boot_screen_routing() -> void:
	var router := UIRouter
	var scene := load("res://scenes/ui/screens/title_screen.tscn") as PackedScene
	var title := scene.instantiate() as MenuScreen
	tree.root.add_child(title)
	tree.current_scene = title
	router._sync_boot_screen()
	await _wait(2)
	var frame := title.get_node("Frame") as MenuFrame
	var start := frame.content().get_node("Start") as Button
	start.pressed.emit()
	await _wait(2)
	_check("PRESS START route vers N01", router._has_screen(&"N01"))
	await _wait_until(func() -> bool: return not title.visible, 60)
	_check("N01 : titre masqué après le fondu", not title.visible)
	var n01 := router._stack[-1]
	var n01_frame := n01.get_node("Frame") as MenuFrame
	var new_game := n01_frame.content().get_node("Items/NewGame") as Control
	new_game.grab_focus()
	await _wait(1)
	_check("Ouverture des paramètres", router.push_screen(&"N03") != null)
	await _wait(2)
	_check("écran précédent masqué et inactif",
		not n01.visible and n01.process_mode == Node.PROCESS_MODE_DISABLED)
	router.pop_screen()
	await _wait(2)
	_check("focus restauré au retour", tree.root.gui_get_focus_owner() == new_game)
	_check("écran précédent réactivé",
		n01.visible and n01.process_mode == Node.PROCESS_MODE_INHERIT)
	router.pop_screen()
	await _wait(2)
	_check("N00 : titre et focus restaurés", title.visible and tree.root.gui_get_focus_owner() == start)
	title.queue_free()
	tree.current_scene = null
	await _wait(2)


func _test_menu_input() -> void:
	MenuInput.ensure_defaults()
	var accept_has_joy := false
	for event in InputMap.action_get_events(&"ui_accept"):
		if event is InputEventJoypadButton:
			accept_has_joy = true
	_check("ui_accept a un binding manette", accept_has_joy)
	var cancel_has_joy := false
	for event in InputMap.action_get_events(&"ui_cancel"):
		if event is InputEventJoypadButton:
			cancel_has_joy = true
	_check("ui_cancel a un binding manette", cancel_has_joy)
	var joy_a := InputEventJoypadButton.new()
	joy_a.button_index = JOY_BUTTON_A
	_check("conflit gameplay/UI ignoré",
		InputBindingRegistry.find_conflict(joy_a, &"jump") == &"")


func _test_button_states() -> void:
	var scene := load("res://scenes/ui/components/menu_button.tscn") as PackedScene
	var button := scene.instantiate() as MenuRowButton
	tree.root.add_child(button)
	await _wait(1)
	var label := button.get_node("%Label") as Label
	button.primary = true
	_check("bouton primaire -> libellé inversé",
		label.theme_type_variation == &"LabelLGInverted")
	button.primary = false
	_check("bouton secondaire -> libellé clair",
		label.theme_type_variation == &"LabelLG")
	button.queue_free()
	await _wait(2)


func _content(screen: MenuScreen) -> Node:
	return (screen.get_node("Frame") as MenuFrame).content()


func _test_scroll_follow() -> void:
	var scene := load("res://scenes/ui/screens/settings_menu.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(2)
	var scroll := _content(screen).get_node("Scroll") as ScrollContainer
	_check("ScrollContainer suit le focus", scroll.follow_focus)
	var target := _content(screen).get_node("Scroll/BodyMargin/Body/NavRows/MenuControlsButton") as Button
	target.grab_focus()
	await _wait(2)
	_check("le panneau défile vers le bas", scroll.scroll_vertical > 0)
	screen.queue_free()
	await _wait(2)


func _test_level_select() -> void:
	var scene := load("res://scenes/ui/screens/level_select.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(2)
	var content := _content(screen)
	var list := content.get_node("BodyScroll/BodyMargin/BodyGrid/ListScroll/SectorList") as VBoxContainer
	_check("N05 : deux secteurs réels", list.get_child_count() == 2)
	if list.get_child_count() < 2:
		screen.queue_free()
		await _wait(2)
		return
	var first := list.get_child(0) as SectorCard
	var second := list.get_child(1) as SectorCard
	var action_bar := content.get_node("ActionBar") as MenuActionBar
	var deploy := action_bar.primary_button()
	var name_label := content.get_node("BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/DossierName") as Label
	_check("N05 : aucune carte active au départ",
		not first.is_active() and not second.is_active())
	_check("N05 : DEPLOY désactivé sans sélection", deploy.disabled)
	second.grab_focus()
	await _wait(2)
	_check("N05 : le focus ne sélectionne pas",
		not second.is_active() and name_label.text == "SELECT A SECTOR")
	second.pressed.emit()
	await _wait(2)
	_check("N05 : ENTER sélectionne le secteur",
		second.is_active() and not first.is_active())
	_check("N05 : détail synchronisé sur la sélection",
		name_label.text == "LOWER TURBINE")
	_check("N05 : DEPLOY activé après sélection", not deploy.disabled)
	_check("N05 : DEPLOY intégré au parcours manette",
		action_bar.secondary_button().focus_neighbor_bottom
		== action_bar.secondary_button().get_path_to(deploy))
	_check("N05 : flèche visible seulement sur l'active",
		not (first.get_node("%Arrow") as TextureRect).visible
		and (second.get_node("%Arrow") as TextureRect).visible)
	_check("N05 : ligne START supprimée",
		content.get_node_or_null(
			"BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/StartRow") == null)
	screen.queue_free()
	await _wait(2)


func _test_action_bar_norm() -> void:
	var paths := [
		"res://scenes/ui/screens/settings_menu.tscn",
		"res://scenes/ui/screens/video_settings.tscn",
		"res://scenes/ui/screens/level_select.tscn",
		"res://scenes/ui/screens/keybindings_menu.tscn",
		"res://scenes/ui/screens/menu_controls.tscn",
		"res://scenes/ui/screens/credits.tscn",
	]
	for path: String in paths:
		var scene := load(path) as PackedScene
		var screen := scene.instantiate() as MenuScreen
		tree.root.add_child(screen)
		await _wait(1)
		var file: String = path.get_file()
		var bar := _content(screen).get_node_or_null("ActionBar") as MenuActionBar
		_check("%s : barre d'actions normalisée" % file, bar != null)
		if bar != null:
			var row := bar.get_node("Row") as HBoxContainer
			_check("%s : marges 16/8" % file,
				bar.get_theme_constant(&"margin_left") == 16
				and bar.get_theme_constant(&"margin_bottom") == 8)
			_check("%s : séparation 16" % file,
				row.get_theme_constant(&"separation") == 16)
			_check("%s : cibles >= 44 px" % file,
				bar.secondary_button().custom_minimum_size.y >= 44
				and bar.primary_button().custom_minimum_size.y >= 44)
		screen.queue_free()
		await _wait(1)

	# Modale de confirmation : même norme que les écrans.
	var modal_scene := load("res://scenes/ui/modals/confirm_modal.tscn") as PackedScene
	var modal := modal_scene.instantiate() as ConfirmModal
	tree.root.add_child(modal)
	await _wait(1)
	var modal_bar := modal.get_node("Center/Panel/VBox/ActionBar") as MenuActionBar
	_check("confirm_modal.tscn : barre d'actions normalisée", modal_bar != null)
	if modal_bar != null:
		var modal_row := modal_bar.get_node("Row") as HBoxContainer
		_check("confirm_modal.tscn : marges 16/8",
			modal_bar.get_theme_constant(&"margin_left") == 16
			and modal_bar.get_theme_constant(&"margin_bottom") == 8)
		_check("confirm_modal.tscn : séparation 16",
			modal_row.get_theme_constant(&"separation") == 16)
		_check("confirm_modal.tscn : cibles >= 44 px",
			modal_bar.secondary_button().custom_minimum_size.y >= 44
			and modal_bar.primary_button().custom_minimum_size.y >= 44)
	modal.queue_free()
	await _wait(1)


func _test_focus_rows() -> void:
	var scene := load("res://scenes/ui/screens/settings_menu.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(2)
	var controller: MenuFocusController = screen._focus_controller
	_check("N03 : 14 rangées focusables", controller.row_count() == 14)
	var meter := _content(screen).get_node("Scroll/BodyMargin/Body/AudioRows/MasterRow/MasterMeter") as BrutalMeter
	_check("N03 : boutons internes non focusables",
		(meter.get_node("%Minus") as Button).focus_mode == Control.FOCUS_NONE)
	var initial: float = SettingsManager.master_volume
	meter.set_value(5, false)
	var before: int = meter.value
	meter.row_adjust(1)
	_check("N03 : ←→ ajuste la valeur", meter.value == before + 1)
	meter.set_value(10, false)
	meter.row_adjust(1)
	_check("N03 : volume plafonné", meter.value == 10)
	SettingsManager.set_audio_volume(&"Master", initial)
	controller.focus_row(1)
	await _wait(1)
	_check("N03 : rangée 2 focusée",
		tree.root.gui_get_focus_owner() == _content(screen).get_node("Scroll/BodyMargin/Body/AudioRows/MusicRow/MusicMeter"))
	var language := _content(screen).get_node("Scroll/BodyMargin/Body/GameRows/LanguageRow/Language") as OptionCycler
	controller.focus_row(7)
	await _wait(1)
	_check("N03 : la manette atteint le sélecteur de langue",
		tree.root.gui_get_focus_owner() == language)
	screen.queue_free()
	await _wait(2)


func _test_binding_swap() -> void:
	InputMap.load_from_project_settings()
	MenuInput.ensure_defaults()
	var attack_events := InputMap.action_get_events(&"attack")
	var jump_events := InputMap.action_get_events(&"jump")
	_check("bindings jump/attack présents",
		not attack_events.is_empty() and not jump_events.is_empty())
	if attack_events.is_empty() or jump_events.is_empty():
		return
	var old_attack: InputEvent = attack_events[0]
	var jump_event: InputEvent = jump_events[0]
	var result := InputBindingRegistry.rebind_with_swap(&"attack", 0, jump_event)
	var success: bool = result[&"ok"]
	var swapped: StringName = result[&"swapped"]
	_check("conflit de binding échangé", success and swapped == &"jump")
	var jump_has_old_attack := false
	for event in InputMap.action_get_events(&"jump"):
		if event.is_match(old_attack):
			jump_has_old_attack = true
	_check("ancienne touche transférée à jump", jump_has_old_attack)
	InputMap.load_from_project_settings()
	MenuInput.ensure_defaults()


func _test_localization() -> void:
	var previous := TranslationServer.get_locale()
	TranslationServer.set_locale("fr")
	_check("traduction FR disponible", tr("CONTINUE") == "CONTINUER")
	TranslationServer.set_locale("en")
	_check("traduction EN disponible", tr("CONTINUE") == "CONTINUE")
	TranslationServer.set_locale(previous)


func _test_controller_navigation() -> void:
	var scene := load("res://scenes/ui/screens/settings_menu.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(2)
	screen.focus_first()
	await _wait(1)
	var first := tree.root.gui_get_focus_owner()
	var down := InputEventAction.new()
	down.action = &"ui_down"
	down.pressed = true
	Input.parse_input_event(down)
	await _wait(2)
	var second := tree.root.gui_get_focus_owner()
	_check("manette ui_down change de rangée", second != null and second != first)
	var meter := _content(screen).get_node("Scroll/BodyMargin/Body/AudioRows/MasterRow/MasterMeter") as BrutalMeter
	var initial: float = SettingsManager.master_volume
	meter.set_value(5, false)
	meter.grab_focus()
	await _wait(1)
	var value_before := meter.value
	var right := InputEventAction.new()
	right.action = &"ui_right"
	right.pressed = true
	Input.parse_input_event(right)
	await _wait(2)
	_check("manette ui_right ajuste la rangée",
		meter.value == value_before + 1 and tree.root.gui_get_focus_owner() == meter)
	SettingsManager.set_audio_volume(&"Master", initial)
	screen.queue_free()
	await _wait(2)


func _test_focus_skips_invalid() -> void:
	var controller := MenuFocusController.new()
	tree.root.add_child(controller)
	var first := Button.new()
	var blocked := Button.new()
	blocked.disabled = true
	var last := Button.new()
	tree.root.add_child(first)
	tree.root.add_child(blocked)
	tree.root.add_child(last)
	await _wait(1)
	controller.register_rows([
		MenuRow.for_button(first),
		MenuRow.for_button(blocked),
		MenuRow.for_button(last),
	])
	_check("rangée désactivée ignorée dans la chaîne",
		first.focus_neighbor_bottom == first.get_path_to(last))
	controller.focus_row(1)
	await _wait(1)
	_check("focus_row saute la rangée désactivée",
		tree.root.gui_get_focus_owner() == last)
	controller.queue_free()
	first.queue_free()
	blocked.queue_free()
	last.queue_free()
	await _wait(2)


func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _luminance(color: Color) -> float:
	return (0.2126 * _channel(color.r)
		+ 0.7152 * _channel(color.g)
		+ 0.0722 * _channel(color.b))


func _channel(value: float) -> float:
	if value <= 0.03928:
		return value / 12.92
	return pow((value + 0.055) / 1.055, 2.4)

func _test_dialogue() -> void:
	var box := (load("res://scenes/ui/modals/dialogue_box.tscn") as PackedScene).instantiate() as Dialogue
	tree.root.add_child(box)
	var prompts := InputPromptManager
	var button := box.get_node("%Continue") as Button
	var completed: Array[int] = [0]
	Signals.attach(box.finished, func() -> void: completed[0] += 1)
	box.open("MANTISZERO", PackedStringArray(["A", "B"]))
	_check("Dialogue : première ligne", box.visible and (box.get_node("%Line") as Label).text == "A" and button.has_focus())
	prompts._set_device(&"gamepad", "Test", &"playstation")
	_check("Dialogue : aide PlayStation", "[CROSS]" in button.text)
	prompts._set_device(&"keyboard", "", &"keyboard")
	button.pressed.emit()
	_check("Dialogue : deuxième ligne", (box.get_node("%Line") as Label).text == "B" and box.visible)
	button.pressed.emit()
	_check("Dialogue : une seule fin", completed[0] == 1 and not box.visible)
	box.queue_free()
	await _wait(1)
