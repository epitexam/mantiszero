extends "res://scripts/player/dodgeable_state.gd"

# Marche accroupie : collision réduite. On reste accroupi tant qu'on ne peut
# pas se relever (plafond bas), même si la touche bas est relâchée.

func enter(_msg: Dictionary = {}) -> void:
	(actor as Player).set_crouched(true)


func exit() -> void:
	(actor as Player).set_crouched(false)


func allows_dodge_after(_step: float) -> bool:
	return (actor as Player).can_stand()


func dodge_timing() -> Timing:
	return Timing.AFTER_MOVE


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.body_movement.apply_gravity(delta, player.input_buffer.down)

	var direction := player.input_buffer.horizontal
	player.velocity.x = move_toward(
		player.velocity.x, direction * player.movement.crawl_speed, player.movement.friction * TimeDirector.real_delta(delta))
	if not is_zero_approx(direction):
		player.facing.face_input(direction)

	player.body_movement.move()

	var standing := allows_dodge_after(0.0)
	if standing and try_dodge(player):
		return
	if player.can_jump() and standing:
		state_machine.transition_to("jump")
		return
	if standing and player.flow.try_action(player):
		return
	if player.can_dash() and player.input_buffer.consume("dash"):
		state_machine.transition_to("slide")
		return
	if not player.is_on_floor():
		state_machine.transition_to("fall")
		return
	if not player.input_buffer.down and standing:
		state_machine.transition_to("run" if not is_zero_approx(direction) else "idle")
