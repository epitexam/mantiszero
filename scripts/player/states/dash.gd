extends "res://scripts/player/dodgeable_state.gd"

# Dash : mobilité pure, sans i-frames. Annulable par attaque, dodge ou saut.
# Le combo en cours n'est pas réinitialisé (reprise possible).

var _direction := 1
var remaining: float:
	get:
		return _timer

var _timer := 0.0
var _ghost_timer := 0.0


func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	var input_dir := player.input_buffer.horizontal
	_direction = int(signf(input_dir)) if not is_zero_approx(input_dir) else player.facing.direction
	player.facing.set_direction(_direction)
	_timer = begin_dash(player)
	_ghost_timer = 0.0
	player.dash_cooldown_timer = player.movement.dash_cooldown
	player.velocity = Vector2(_direction * player.movement.dash_speed, 0.0)


func begin_dash(player: Player) -> float:
	return player.movement.dash_duration


func afterimage_color() -> Color:
	return Color(0.5, 0.8, 1.0, 0.5)


func exit_state(player: Player) -> StringName:
	return &"idle" if player.is_on_floor() else &"fall"


func dodge_timing() -> Timing:
	return Timing.AFTER_MOVE


func physics_update(delta: float) -> void:
	var player := actor as Player
	_timer -= TimeDirector.real_delta(delta)
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_ghost_timer = 0.03
		player.fx.spawn_afterimage(afterimage_color())

	player.velocity.x = _direction * player.movement.dash_speed
	player.velocity.y = 0.0
	player.body_movement.move()

	if try_dodge(player):
		return
	if player.flow.try_action(player, false, true):
		return
	if _timer <= 0.0:
		state_machine.transition_to(exit_state(player))
