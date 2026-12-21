extends State

# Second saut aérien (déblocable). Effet placeholder : plateforme fantôme.

func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	player.air_jumps_left -= 1
	player.velocity.y = player.movement.jump_velocity * player.movement.double_jump_factor
	player.input_buffer.consume("jump")
	player.fx.spawn_ghost_platform()


func physics_update(delta: float) -> void:
	var player := actor as Player
	if player.can_dodge() and player.input_buffer.consume("dodge"):
		state_machine.transition_to("dodge")
		return
	if player.flow.try_action(player, false):
		return
	player.apply_horizontal(delta)
	player.body_movement.apply_gravity(delta)

	if Input.is_action_just_released(&"jump") and player.velocity.y < 0.0:
		player.velocity.y *= player.movement.jump_cut_factor

	if player.can_air_dash():
		state_machine.transition_to("air_dash")
		return

	if player.velocity.y >= 0.0:
		state_machine.transition_to("fall")
		return

	player.body_movement.move()
