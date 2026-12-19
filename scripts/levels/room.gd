class_name Room
extends Node2D

# Salle autonome : géométrie, entrées/sorties et cadrage caméra.
# Les salles sont dessinées à l'origine ; la grille Vector2i du niveau est
# purement logique. Les entrées sont des Marker2D nommés Entry_Left,
# Entry_Right, Entry_Top, Entry_Bottom (récupérés par chemin, pas par export
# de nœud - les exports de nœuds en NodePath ne se résolvent pas de façon
# fiable à l'instanciation).

signal exit_requested(exit: RoomExit)

@export var camera_bounds := Rect2(0, 0, 1280, 720)
@export var camera_profile: CameraProfile

## Cellule de la grille occupée par cette salle (renseignée par le WorldManager
## AVANT add_child, pour que les enfants la lisent dans leur _ready).
var cell := Vector2i.ZERO


func _ready() -> void:
	for exit in get_exits():
		exit.exit_requested.connect(_on_exit_requested)


func get_exits() -> Array[RoomExit]:
	var exits: Array[RoomExit] = []
	var container := get_node_or_null("Exits")
	if container == null:
		return exits
	for child in container.get_children():
		if child is RoomExit:
			exits.append(child)
	return exits


func _on_exit_requested(exit: RoomExit) -> void:
	exit_requested.emit(exit)


# Clé stable d'une entité persistante de cette salle.
func persistence_key(id: String, suffix: String) -> String:
	return "%s/(%d,%d)/%s/%s" % [GameState.level_id, cell.x, cell.y, id, suffix]


# Côté de la salle où le joueur apparaît (RoomExit.Direction).
func get_entry(side: int) -> Marker2D:
	if side < 0 or side > 3:
		return null
	var entry_name: String = ["Entry_Left", "Entry_Right", "Entry_Top", "Entry_Bottom"][side]
	return get_node_or_null("Entries/%s" % entry_name) as Marker2D


func get_start_marker() -> Marker2D:
	var start := get_node_or_null("Start") as Marker2D
	return start if start else get_entry(RoomExit.Direction.LEFT)
