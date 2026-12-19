class_name Facing
extends Node

# Direction du regard d'une entité, séparée de la présentation.
# Le mirroring visuel/hitbox est fait par le propriétaire via le signal changed.
# set_direction() ignore le verrou (règles système : dash, wall jump) ;
# face_input() et face_toward() le respectent (attaque en cours...).

signal changed(direction: int)

const LEFT := -1
const RIGHT := 1

@export var locked := false

var direction := RIGHT


func set_direction(value: int) -> void:
	value = signi(value)
	if value == 0 or value == direction:
		return
	direction = value
	changed.emit(direction)


func face_input(axis: float) -> void:
	if locked or is_zero_approx(axis):
		return
	set_direction(signi(axis))


func face_toward(target_x: float) -> void:
	var parent := get_parent() as Node2D
	if locked or parent == null:
		return
	set_direction(signi(target_x - parent.global_position.x))


func face_away_from(target_x: float) -> void:
	var parent := get_parent() as Node2D
	if locked or parent == null:
		return
	set_direction(-signi(target_x - parent.global_position.x))


func get_vector() -> Vector2:
	return Vector2(direction, 0)
