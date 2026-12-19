extends State

# Chute libre : après un saut, un bord de plateforme, ou un spawn en l'air.
# Le coyote time permet encore de sauter juste après avoir quitté le sol.


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.apply_horizontal(delta)
	player.apply_gravity(delta)

	if player.can_jump():
		state_machine.transition_to("jump")
		return
	if player.is_on_floor():
		state_machine.transition_to("idle")
		return

	player.move_and_slide()
