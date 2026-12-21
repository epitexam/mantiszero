extends State

# Marche accroupie : collision réduite. On reste accroupi tant qu'on ne peut
# pas se relever (plafond bas), même si la touche bas est relâchée.

func enter(_msg: Dictionary = {}) -> void:
	(actor as Player).set_crouched(true)


func exit() -> void:
	(actor as Player).set_crouched(false)


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.body_movement.apply_gravity(delta)

	var direction := Input.get_axis(&"move_left", &"move_right")
	player.velocity.x = move_toward(
		player.velocity.x, direction * player.movement.crawl_speed, player.movement.friction * TimeDirector.real_delta(delta))
	if not is_zero_approx(direction):
		player.facing.face_input(direction)

	player.body_movement.move()

	if player.can_stand() and player.can_dodge() and player.input_buffer.consume("dodge"):
		state_machine.transition_to("dodge")
		return
	if player.can_jump() and player.can_stand():
		state_machine.transition_to("jump")
		return
	if player.can_stand() and player.input_buffer.consume("attack"):
		state_machine.transition_to("attack")
		return
	if player.can_dash() and player.input_buffer.consume("dash"):
		state_machine.transition_to("slide")
		return
	if not player.is_on_floor():
		state_machine.transition_to("fall")
		return
	if not Input.is_action_pressed(&"move_down") and player.can_stand():
		state_machine.transition_to("run" if not is_zero_approx(direction) else "idle")
