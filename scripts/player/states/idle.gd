extends State

# Au repos : aucune direction pressée et au sol.


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.apply_horizontal(delta)
	player.body_movement.apply_gravity(delta)

	if player.can_jump():
		state_machine.transition_to("jump")
		return
	if not player.is_on_floor():
		state_machine.transition_to("fall")
		return
	if player.input_buffer.consume("attack"):
		state_machine.transition_to("attack")
		return
	if Input.is_action_pressed(&"move_down") and player.input_buffer.consume("dash"):
		state_machine.transition_to("slide")
		return
	if Input.is_action_pressed(&"move_down"):
		state_machine.transition_to("crouch")
		return
	if player.can_dodge() and player.input_buffer.consume("dodge"):
		state_machine.transition_to("dodge")
		return
	if player.can_dash() and player.input_buffer.consume("dash"):
		state_machine.transition_to("dash")
		return
	if not is_zero_approx(Input.get_axis(&"move_left", &"move_right")):
		state_machine.transition_to("run")

	player.body_movement.move()
