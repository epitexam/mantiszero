extends "res://scripts/player/states/dash.gd"


func begin_dash(player: Player) -> float:
	player.air_dashes_left -= 1
	return player.movement.air_dash_duration


func afterimage_color() -> Color:
	return Color(0.5, 0.9, 1.0, 0.5)


func exit_state(_player: Player) -> StringName:
	return &"fall"
