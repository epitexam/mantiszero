extends "res://scripts/player/dodgeable_state.gd"

# Au repos : aucune direction pressée et au sol.


func dodge_timing() -> Timing:
	return Timing.AFTER_GRAVITY


func allows_dodge_after(_step: float) -> bool:
	return (actor as Player).is_on_floor()


func running() -> bool:
	return false


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.apply_horizontal(delta)
	player.body_movement.apply_gravity(delta, player.input_buffer.down)

	if player.can_jump():
		state_machine.transition_to("jump")
		return
	if not allows_dodge_after(0.0):
		state_machine.transition_to("fall")
		return
	if try_dodge(player):
		return
	if player.flow.try_action(player):
		return
	if player.input_buffer.down and player.input_buffer.consume("dash"):
		state_machine.transition_to("slide")
		return
	if player.input_buffer.down:
		state_machine.transition_to("crouch")
		return
	if player.can_dash() and player.input_buffer.consume("dash"):
		state_machine.transition_to("dash")
		return
	var moving := not is_zero_approx(player.input_buffer.horizontal)
	if moving != running():
		state_machine.transition_to("run" if moving else "idle")

	player.body_movement.move()
