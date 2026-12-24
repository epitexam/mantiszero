extends "res://scripts/player/dodgeable_state.gd"


func enter(msg: Dictionary = {}) -> void:
	var player := actor as Player
	var allow_parry: bool = msg.get("allow_parry", true)
	player.flow.start_guard(allow_parry)
	player.velocity.x = 0


func exit() -> void:
	var player := actor as Player
	player.flow.guarding = false
	player.flow.parry_left = 0


func dodge_timing() -> Timing:
	return Timing.AFTER_MOVE


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.body_movement.accelerate(delta, 0)
	player.body_movement.apply_gravity(delta, player.input_buffer.down)
	player.body_movement.move()
	if try_dodge(player):
		return
	if player.flow.counter_left > 0 and player.flow.try_action(player, false):
		return
	if not player.is_on_floor() or not player.input_buffer.guarding:
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
