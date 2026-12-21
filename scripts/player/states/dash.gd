extends State

# Dash : mobilité pure, sans i-frames. Annulable par attaque, dodge ou saut.
# Le combo en cours n'est pas réinitialisé (reprise possible).

var _direction := 1
var _timer := 0.0
var _ghost_timer := 0.0


func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	var input_dir := Input.get_axis(&"move_left", &"move_right")
	_direction = int(signf(input_dir)) if not is_zero_approx(input_dir) else player.facing.direction
	player.facing.set_direction(_direction)
	_timer = player.movement.dash_duration
	_ghost_timer = 0.0
	player.dash_cooldown_timer = player.movement.dash_cooldown
	player.velocity = Vector2(_direction * player.movement.dash_speed, 0.0)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_timer -= TimeDirector.real_delta(delta)
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_ghost_timer = 0.03
		player.fx.spawn_afterimage(Color(0.5, 0.8, 1.0, 0.5))

	player.velocity.x = _direction * player.movement.dash_speed
	player.velocity.y = 0.0
	player.body_movement.move()

	if player.can_dodge() and player.input_buffer.consume("dodge"):
		state_machine.transition_to("dodge")
		return
	if player.input_buffer.consume("attack"):
		state_machine.transition_to("attack", {"data": player.combo.resume(player.first_attack)})
		return
	if _timer <= 0.0:
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
