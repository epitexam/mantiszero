extends State


func enter(msg: Dictionary = {}) -> void:
	var player := actor as Player
	player.flow.start_guard(msg.get("allow_parry", true))
	player.velocity.x = 0


func exit() -> void:
	var player := actor as Player
	player.flow.guarding = false
	player.flow.parry_left = 0


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.body_movement.accelerate(delta, 0)
	player.body_movement.apply_gravity(delta)
	player.body_movement.move()
	if player.can_dodge() and player.input_buffer.consume("dodge"):
		state_machine.transition_to("dodge")
		return
	if player.flow.counter_left > 0 and player.flow.try_action(player, false):
		return
	if not player.is_on_floor() or not Input.is_action_pressed("guard"):
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
