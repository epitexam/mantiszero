extends State

# Impulsion horizontale, freinage puis récupération. Le regard est conservé.
var _direction := 1
var _elapsed := 0.0
var _ghost_timer := 0.0


func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	var tuning := player.movement
	_direction = player.input_buffer.dodge_direction
	if _direction == 0:
		_direction = -player.facing.direction
	_elapsed = 0.0
	_ghost_timer = 0.0
	player.dodge_cooldown_timer = tuning.dodge_cooldown
	player.invulnerability.start(tuning.dodge_iframes)
	player.dodge_origin = player.global_position
	player.invulnerability.start_perfect_window(tuning.perfect_window)
	player.combo.preserve_for_dodge(tuning.dodge_duration)
	player.velocity.x = _direction * tuning.dodge_speed


func physics_update(delta: float) -> void:
	var player := actor as Player
	var tuning := player.movement
	var dt := TimeDirector.real_delta(delta)
	_ghost_timer -= dt
	if _ghost_timer <= 0.0 and _elapsed < tuning.dodge_iframes:
		_ghost_timer = 0.035
		player.fx.spawn_afterimage(Color(0.8, 0.6, 1.0, 0.5))

	var brake := smoothstep(tuning.dodge_burst, maxf(tuning.dodge_burst + 0.001, tuning.dodge_duration), _elapsed)
	player.velocity.x = _direction * tuning.dodge_speed * (1.0 - brake)
	player.body_movement.apply_gravity(delta)
	player.body_movement.move()
	_elapsed += dt

	if _elapsed + 0.000001 >= tuning.dodge_cancel or player.riposte_left > 0.0:
		if player.flow.try_action(player, false):
			return
		if player.is_on_floor() and player.input_buffer.consume("jump"):
			state_machine.transition_to("jump")
			return
		if player.is_on_floor() and player.can_dash() and player.input_buffer.consume("dash"):
			state_machine.transition_to("dash")
			return
	if _elapsed + 0.000001 >= tuning.dodge_duration:
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
