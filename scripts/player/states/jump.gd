extends "res://scripts/player/dodgeable_state.gd"

# Phase ascendante du saut. La montée est coupée si le bouton est relâché.


func enter(_msg: Dictionary = {}) -> void:
	(actor as Player).jump()


func allows_double_jump() -> bool:
	return true


func physics_update(delta: float) -> void:
	var player := actor as Player
	if try_dodge(player):
		return
	if player.flow.try_action(player, false):
		return
	player.apply_horizontal(delta)
	player.body_movement.apply_gravity(delta, player.input_buffer.down)

	if player.input_buffer.jump_released and player.velocity.y < 0.0:
		player.velocity.y *= player.movement.jump_cut_factor

	if allows_double_jump() and player.can_air_jump():
		state_machine.transition_to("double_jump")
		return
	if player.can_air_dash():
		state_machine.transition_to("air_dash")
		return

	if player.velocity.y >= 0.0:
		state_machine.transition_to("fall")
		return

	player.body_movement.move()
