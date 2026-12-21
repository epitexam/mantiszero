extends State

# Saut mural : impulsion opposée au mur, lock d'input le temps que l'arc
# s'installe, et hauteur minimale garantie avant de pouvoir couper le saut.

func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	player.velocity = Vector2(
		-player.wall_dir * player.movement.wall_jump_push,
		player.movement.wall_jump_velocity
	)
	player.facing.set_direction(-player.wall_dir)
	player.wall_jump_side = player.wall_dir
	player.wall_lock_timer = player.movement.wall_jump_lock_time
	player.wall_min_jump_timer = player.movement.wall_min_jump_time
	player.wall_coyote_timer = 0.0
	player.input_buffer.consume("jump")


func physics_update(delta: float) -> void:
	var player := actor as Player
	if player.wall_lock_timer <= 0 and player.can_dodge() and player.input_buffer.consume("dodge"):
		state_machine.transition_to("dodge")
		return
	if player.wall_lock_timer <= 0 and player.flow.try_action(player, false):
		return
	player.apply_horizontal(delta)
	player.body_movement.apply_gravity(delta)

	if Input.is_action_just_released(&"jump") and player.wall_min_jump_timer <= 0.0 and player.velocity.y < 0.0:
		player.velocity.y *= player.movement.jump_cut_factor

	if player.velocity.y >= 0.0:
		state_machine.transition_to("fall")
		return

	player.body_movement.move()
