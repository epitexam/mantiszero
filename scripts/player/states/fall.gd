extends State

# Chute libre : après un saut, un bord de plateforme, ou un spawn en l'air.
# Le coyote time permet encore de sauter juste après avoir quitté le sol ;
# le wall coyote permet de sauter juste après avoir quitté un mur.


func physics_update(delta: float) -> void:
	var player := actor as Player
	if player.can_dodge() and player.input_buffer.consume("dodge"):
		state_machine.transition_to("dodge")
		return
	if player.flow.try_action(player, false):
		return
	player.apply_horizontal(delta)
	player.body_movement.apply_gravity(delta)

	if player.can_jump():
		state_machine.transition_to("jump")
		return
	if player.can_wall_jump():
		state_machine.transition_to("wall_jump")
		return
	if player.can_air_jump():
		state_machine.transition_to("double_jump")
		return
	if player.can_air_dash():
		state_machine.transition_to("air_dash")
		return
	if player.can_wall_slide():
		state_machine.transition_to("wall_slide")
		return
	if player.is_on_floor():
		state_machine.transition_to("idle")
		return

	player.body_movement.move()
