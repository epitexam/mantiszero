extends State

# Slide : bas + dash au sol. Collision réduite ; à la fin, on se relève si
# la place le permet, sinon on passe en Crouch.

var remaining: float:
	get:
		return _timer

var _timer := 0.0


func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	_timer = player.movement.slide_duration
	player.set_crouched(true)
	player.velocity.x = PlayerLocomotion.slide_speed(player.facing.direction, player.movement)


func exit() -> void:
	(actor as Player).set_crouched(false)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_timer -= TimeDirector.real_delta(delta)
	player.body_movement.apply_gravity(delta, player.input_buffer.down)
	player.velocity.x = PlayerLocomotion.slide_speed(player.facing.direction, player.movement)
	player.body_movement.move()
	var standing := player.can_stand()

	if player.is_on_floor() and standing and player.input_buffer.consume("jump"):
		state_machine.transition_to("jump")
		return
	if standing and player.input_buffer.consume("attack"):
		state_machine.transition_to("attack")
		return

	if _timer <= 0.0:
		if standing:
			state_machine.transition_to("idle" if player.is_on_floor() else "fall")
		else:
			state_machine.transition_to("crouch")
