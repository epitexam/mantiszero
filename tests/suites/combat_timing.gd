extends Node

const Sandbox := preload("res://scripts/levels/sandbox.gd")
const Director := preload("res://scripts/autoload/time_director.gd")

@onready var tree := get_tree()

# Le rendu peut changer de fréquence, la simulation du projet reste à 60 Hz.
# godot --headless --fixed-fps 144 --script tests/combat_timing.gd
# godot --headless --script tests/combat_timing.gd -- 144  (temps réel)
var _failed := false


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)


func _wait(ticks: int) -> void:
	for i in ticks:
		await tree.physics_frame


func _freeze_ticks(director: Director, first: float, second := 0.0) -> int:
	director.freeze_on_contact(first)
	director.freeze_on_contact(second)
	_check(not director.hitstop_active, "Gel déclenché avant la fin des contacts du tick")
	await tree.physics_frame
	var ticks := 1
	while director.hitstop_active and ticks < 40:
		await tree.physics_frame
		ticks += 1
	return ticks


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		# Le mode headless attend sinon environ 6,9 ms entre deux images.
		OS.low_processor_usage_mode_sleep_usec = 100
		Engine.max_fps = int(args[0])
	var director := TimeDirector
	var arena := (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate() as Sandbox
	tree.root.add_child(arena)
	var p: Player = arena.get_node("Player")
	var grunt: Grunt = arena.get_node("Grunt")
	p.position = Vector2(224, 656)
	grunt.position = Vector2(260, 656)
	grunt.attack_period = 999
	grunt.facing.set_direction(-1)
	await _wait(20)
	var witness: Grunt = (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate()
	witness.position = Vector2(432, 656)
	witness.attack_period = 999
	arena.add_child(witness)
	await _wait(5)

	grunt._set_phase(grunt.Phase.WINDUP)
	grunt._timer = grunt.windup_time - 0.058
	Input.action_press("dodge")
	await tree.physics_frame
	Input.action_release("dodge")
	for i in 9:
		if Engine.time_scale < 1:
			break
		await tree.physics_frame
	_check(Engine.time_scale == 0.25 and p.riposte_left > 0, "Perfect dodge non déclenché")
	var start := Time.get_ticks_msec()
	var render := Engine.get_process_frames()
	var ticks := 0
	var x: float = witness.position.x
	while Engine.time_scale < 1 and ticks < 150:
		var player_x: float = p.position.x
		await tree.physics_frame
		ticks += 1
		_check(absf((x - witness.position.x) * 60 - 22.5) < 0.1, "Vitesse ralentie incorrecte au tick %d" % ticks)
		x = witness.position.x
		if ticks == 1:
			_check(absf((p.position.x - player_x) * 60 - p.velocity.x) < 0.1, "Déplacement du joueur à l'entrée du ralenti")
	var elapsed := Time.get_ticks_msec() - start
	var frames := Engine.get_process_frames() - render
	_check(ticks == 90 and Engine.time_scale == 1.0, "Durée du ralenti différente de 90 ticks")
	await tree.physics_frame
	_check(absf((x - witness.position.x) * 60 - 90) < 0.1, "Reprise tardive de l'ennemi")
	await _wait(3)
	x = witness.position.x
	await _wait(4)
	var speed: float = (x - witness.position.x) * 15
	_check(absf(speed - 90) < 0.1 and witness.visual.modulate == Color.WHITE, "Ennemi encore ralenti")
	await _wait(36)
	_check(grunt.debug_phase() == "IDLE" and grunt.velocity.x < 0, "Poursuite non rétablie")
	var freeze_start := Time.get_ticks_usec()
	var frozen := await _freeze_ticks(director, 0.065)
	var freeze_ms := (Time.get_ticks_usec() - freeze_start) / 1000.0
	var a := await _freeze_ticks(director, 0.1, 0.02)
	var b := await _freeze_ticks(director, 0.02, 0.1)
	_check(frozen == 4 and a == 7 and b == a, "Hitstop variable ou sensible à l'ordre des impacts")
	director.perfect_dodge()
	var under_slow := await _freeze_ticks(director, 0.065)
	_check(under_slow == frozen and Engine.time_scale == 0.25, "Le ralenti modifie le hitstop")
	director.reset_effects()
	print("slow_ticks=%d frames=%d speed=%.1f freeze_ticks=%d overlap=%d/%d" %
			[ticks, frames, speed, frozen, a, b])
	if not args.is_empty():
		print("elapsed_ms=%d freeze_ms=%.1f fps=%.1f" % [elapsed, freeze_ms, frames * 1000.0 / maxi(1, elapsed)])
		var tolerance := 1000.0 / Engine.max_fps + 3.0
		_check(absf(elapsed - 1500.0) <= tolerance, "Durée réelle du ralenti hors tolérance")
		_check(absf(freeze_ms - 4000.0 / 60) <= tolerance, "Durée réelle du hitstop hors tolérance")
	tree.quit(1 if _failed else 0)
