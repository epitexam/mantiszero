class_name Facing
extends Node

# Direction du regard d'une entité, séparée de la présentation.
# Le mirroring visuel/hitbox est fait par le propriétaire via le signal
# direction_changed. set_direction() ignore le verrou (règles système :
# dash, wall jump) ; face_input() et face_toward() le respectent.

signal direction_changed(direction: int)

enum Direction { LEFT = -1, RIGHT = 1 }

@export var locked := false

var direction: Direction = Direction.RIGHT


func set_direction(value: int) -> void:
	value = signi(value)
	if value == 0 or value == direction:
		return
	direction = value
	direction_changed.emit(direction)


func face_input(axis: float) -> void:
	if locked or is_zero_approx(axis):
		return
	set_direction(int(signf(axis)))


func face_toward(target_x: float) -> void:
	var parent := get_parent() as Node2D
	if locked or parent == null:
		return
	set_direction(int(signf(target_x - parent.global_position.x)))


func face_away_from(target_x: float) -> void:
	var parent := get_parent() as Node2D
	if locked or parent == null:
		return
	set_direction(-int(signf(target_x - parent.global_position.x)))


# Se tourne vers le membre du groupe le plus proche dans la portée.
# Retourne la cible trouvée, ou null.
func face_nearest(group_name: StringName, max_distance: float) -> Node2D:
	var parent := get_parent() as Node2D
	if locked or parent == null:
		return null
	var nearest: Node2D = null
	var nearest_distance := max_distance
	for node in get_tree().get_nodes_in_group(group_name):
		var target := node as Node2D
		if target == null:
			continue
		var distance := absf(target.global_position.x - parent.global_position.x)
		if distance <= nearest_distance:
			nearest_distance = distance
			nearest = target
	if nearest:
		set_direction(int(signf(nearest.global_position.x - parent.global_position.x)))
	return nearest


func get_vector() -> Vector2:
	return Vector2(direction, 0)
