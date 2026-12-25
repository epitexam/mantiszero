extends "res://scripts/player/dodgeable_state.gd"

# Saut mural : impulsion opposée au mur, lock d'input le temps que l'arc
# s'installe, et hauteur minimale garantie avant de pouvoir couper le saut.

func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	player.velocity = Vector2(
		-player.wall_dir * player.movement.wall_jump_push,
		player.movement.wall_jump_velocity
	)
	player.facing.set_direction(-player.wall_dir)
	player.begin_wall_jump()
	var _consumed := player.input_buffer.consume("jump")


func allows_dodge_after(step: float) -> bool:
	return not (actor as Player).is_wall_locked(step)


func physics_update(delta: float) -> void:
	var player := actor as Player
	if allows_dodge_after(0.0) and try_dodge(player):
		return
	if not player.is_wall_locked() and player.flow.try_action(player, false):
		return
	player.apply_horizontal(delta)
	player.body_movement.apply_gravity(delta, player.input_buffer.down)

	if player.input_buffer.jump_released and player.wall_min_jump_timer <= 0.0 and player.velocity.y < 0.0:
		player.velocity.y *= player.movement.jump_cut_factor

	if player.velocity.y >= 0.0:
		state_machine.transition_to("fall")
		return

	player.body_movement.move()
