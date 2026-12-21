extends "res://scripts/player/states/jump.gd"

# Second saut aérien (déblocable). Effet placeholder : plateforme fantôme.

func enter(_msg: Dictionary = {}) -> void:
	var player := actor as Player
	player.air_jumps_left -= 1
	player.velocity.y = player.movement.jump_velocity * player.movement.double_jump_factor
	var _consumed := player.input_buffer.consume("jump")
	player.fx.spawn_ghost_platform()


func allows_double_jump() -> bool:
	return false
