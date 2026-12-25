extends State

# Glissade le long d'un mur en poussant vers lui, puis saut mural.
# La vitesse de chute est plafonnée et un wall coyote permet de sauter
# juste après avoir lâché le mur.

func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	var side := player.wall_side()
	player.begin_wall_slide(side)
	player.facing.set_direction(side)
	player.velocity.y = PlayerLocomotion.wall_slide_clamp(player.velocity.y, player.movement)


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.apply_horizontal(delta)
	player.body_movement.apply_gravity(delta, player.input_buffer.down)

	if player.can_wall_jump():
		state_machine.transition_to("wall_jump")
		return

	if player.is_on_floor() or not player.can_wall_slide():
		state_machine.transition_to("fall")
		return

	player.begin_wall_slide(player.wall_side())
	player.velocity.y = PlayerLocomotion.wall_slide_clamp(player.velocity.y, player.movement)
	player.body_movement.move()
