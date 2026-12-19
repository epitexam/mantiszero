extends State

# Slide : bas + dash au sol. Collision réduite ; tant qu'il n'y a pas la place
# de se relever, on rampe (crawl) au lieu de rester bloqué accroupi.

var _timer := 0.0
var _crawling := false


func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	_timer = player.movement.slide_duration
	_crawling = false
	player.set_crouched(true)
	player.velocity.x = player.facing * player.movement.slide_speed


func exit() -> void:
	(actor as Player).set_crouched(false)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_timer -= delta
	player.apply_gravity(delta)

	if _timer > 0.0 and not _crawling:
		player.velocity.x = player.facing * player.movement.slide_speed
	else:
		_crawling = true
		var direction := Input.get_axis("move_left", "move_right")
		player.velocity.x = move_toward(
			player.velocity.x, direction * player.movement.crawl_speed, player.movement.friction * delta)
		if not is_zero_approx(direction):
			player.facing = signi(direction)

	player.move_and_slide()

	if player.is_on_floor() and player.can_stand() and player.input_buffer.consume("jump"):
		state_machine.transition_to("jump")
		return
	if player.can_stand() and player.input_buffer.consume("attack"):
		state_machine.transition_to("attack")
		return
	if _crawling and player.can_stand():
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
