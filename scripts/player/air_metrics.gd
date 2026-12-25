class_name AirMetrics
extends RefCounted

# Hauteur et portée du dernier saut, mesurées au-dessus du point de départ.

var peak := 0.0
var distance := 0.0
var _start := Vector2.ZERO
var _was_on_floor := true


func track(on_floor: bool, position: Vector2) -> void:
	if _was_on_floor and not on_floor:
		_start = position
		peak = 0.0
		distance = 0.0
	elif not on_floor:
		peak = maxf(peak, _start.y - position.y)
		distance = absf(position.x - _start.x)
	_was_on_floor = on_floor
