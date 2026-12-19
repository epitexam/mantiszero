extends State

# Dodge : esquive défensive avec i-frames au début, recovery vulnérable.
# Le combo en cours n'est pas réinitialisé (dodge offset) : attaquer pendant
# ou juste après le dodge reprend la chaîne.

var _direction := 1
var _timer := 0.0
var _ghost_timer := 0.0


func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	var input_dir := Input.get_axis(&"move_left", &"move_right")
	# Sans direction, on esquive en arrière ; sinon dans la direction pressée.
	_direction = int(signf(input_dir)) if not is_zero_approx(input_dir) else -player.facing.direction
	_timer = player.movement.dodge_duration
	_ghost_timer = 0.0
	player.dodge_cooldown_timer = player.movement.dodge_cooldown
	player.invulnerability.start(player.movement.dodge_iframes)
	player.invulnerability.start_perfect_window(
		player.movement.dodge_iframes + player.movement.perfect_dodge_grace)
	player.velocity = Vector2(_direction * player.movement.dodge_speed, 0.0)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_timer -= TimeDirector.real_delta(delta)
	_ghost_timer -= delta
	if _ghost_timer <= 0.0 and player.invulnerability.is_invulnerable():
		_ghost_timer = 0.03
		player.fx.spawn_afterimage(Color(0.8, 0.6, 1.0, 0.5))

	player.velocity.x = move_toward(player.velocity.x, 0.0, player.movement.friction * 0.6 * TimeDirector.real_delta(delta))
	player.velocity.y = 0.0
	player.body_movement.move()

	if player.input_buffer.consume("attack"):
		state_machine.transition_to("attack", {"data": player.combo.resume(player.first_attack)})
		return
	if player.can_dash() and player.input_buffer.consume("dash"):
		state_machine.transition_to("dash")
		return
	if player.is_on_floor() and player.input_buffer.consume("jump"):
		state_machine.transition_to("jump")
		return
	if _timer <= 0.0:
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
