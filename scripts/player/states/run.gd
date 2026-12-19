extends State

# Course au sol : une direction est pressée.


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.apply_horizontal(delta)
	player.apply_gravity(delta)

	if player.can_jump():
		state_machine.transition_to("jump")
		return
	if not player.is_on_floor():
		state_machine.transition_to("fall")
		return
	if is_zero_approx(Input.get_axis("move_left", "move_right")):
		state_machine.transition_to("idle")

	player.move_and_slide()
