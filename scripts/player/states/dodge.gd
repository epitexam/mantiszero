extends State

const Signals := preload("res://scripts/components/signal_link.gd")

# Impulsion horizontale, freinage puis récupération. Le regard est conservé.
var elapsed: float:
	get:
		return _elapsed
var perfect: bool:
	get:
		return _perfect

var direction: int:
	get:
		return _direction
var braking: bool:
	get:
		return _braking

var _direction := 1
var _elapsed := 0.0
var _ghost_timer := 0.0
var _braking := false
var _perfect := false


func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	var tuning := player.movement
	_direction = start_direction(float(player.input_buffer.dodge_direction), player.facing.direction)
	_elapsed = 0.0
	_ghost_timer = 0.0
	_braking = false
	_perfect = false
	Signals.attach(player.attack_dodged, _on_perfect)
	player.begin_dodge()
	player.invulnerability.start(tuning.dodge_iframes)
	player.dodge_origin = player.global_position
	player.invulnerability.start_perfect_window(tuning.perfect_window)
	player.combo.preserve_for_dodge(tuning.dodge_duration)
	player.velocity.x = _direction * tuning.dodge_speed


func exit() -> void:
	(actor as Player).attack_dodged.disconnect(_on_perfect)


func _on_perfect(_hit: HitResult) -> void:
	_perfect = true


static func start_direction(axis: float, facing_direction: int) -> int:
	return int(signf(axis)) if not is_zero_approx(axis) else -facing_direction


static func speed_at(tuning: MovementData, time: float, dt: float, brake: bool) -> float:
	var end := maxf(tuning.dodge_burst + 0.001, tuning.dodge_duration)
	var speed := tuning.dodge_speed * (1.0 - smoothstep(tuning.dodge_burst, end, time))
	if brake:
		var recovery := maxf(tuning.dodge_iframes, tuning.dodge_recovery_cancel)
		speed *= 1.0 - smoothstep(tuning.dodge_burst, maxf(tuning.dodge_burst + 0.001, recovery), time + dt)
	return speed


func physics_update(delta: float) -> void:
	var player := actor as Player
	var tuning := player.movement
	var dt := TimeDirector.real_delta(delta)
	_ghost_timer -= dt
	if _ghost_timer <= 0.0 and _elapsed < tuning.dodge_iframes:
		_ghost_timer = 0.035
		player.fx.spawn_afterimage(Color(0.8, 0.6, 1.0, 0.5))

	var axis := player.input_buffer.horizontal
	# Une contre-direction freine après l'impulsion. Relâcher ne relance pas le déplacement.
	if PlayerLocomotion.dodge_braking(tuning, _elapsed, axis, _direction):
		_braking = true
	player.velocity.x = _direction * speed_at(tuning, _elapsed, dt, _braking)
	player.body_movement.apply_gravity(delta, player.input_buffer.down)
	var previous_x := player.global_position.x
	player.body_movement.move()
	_track_crossing(player, previous_x)
	_elapsed += dt

	if _elapsed + 0.000001 >= tuning.dodge_cancel or _perfect:
		if player.flow.try_action(player, false):
			return
		if player.is_on_floor() and player.input_buffer.consume("jump"):
			state_machine.transition_to("jump")
			return
		if player.is_on_floor() and player.can_dash() and player.input_buffer.consume("dash"):
			state_machine.transition_to("dash")
			return
	if PlayerLocomotion.dodge_recovered(tuning, _elapsed, player.is_on_floor()):
		if player.flow.guard > 0 and player.input_buffer.guarding:
			var fresh := player.input_buffer.consume("guard")
			state_machine.transition_to("guard", {"allow_parry": fresh})
			return
		if not is_zero_approx(axis):
			player.velocity.x = axis * tuning.max_speed
			if not player.face_crossed_enemy():
				player.facing.face_input(axis)
			state_machine.transition_to("run")
			return
	if PlayerLocomotion.dodge_finished(tuning, _elapsed):
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")


func _track_crossing(player: Player, previous_x: float) -> void:
	var x := player.global_position.x
	if is_equal_approx(x, previous_x):
		return
	var closest := INF
	for node in player.get_tree().get_nodes_in_group(GameGroups.ENEMY):
		var enemy := node as Enemy
		if not enemy or enemy.is_queued_for_deletion() or not enemy.is_visible_in_tree():
			continue
		var dx := enemy.global_position.x - x
		if dx * (enemy.global_position.x - previous_x) > 0 or absf(dx) >= closest:
			continue
		if absf(enemy.global_position.y - player.global_position.y) > 48 or enemy.health.current <= 0:
			continue
		player.crossed_enemy = enemy
		player.crossing_left = 0.25
		closest = absf(dx)
	if closest < INF:
		var _faced := player.face_crossed_enemy()
