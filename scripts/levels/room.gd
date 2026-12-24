class_name Room
extends Node2D

# Salle autonome : géométrie, entrées/sorties et cadrage caméra.
# Les salles sont dessinées à l'origine ; la grille Vector2i du niveau est
# purement logique. Les entrées sont des Marker2D nommés Entry_Left,
# Entry_Right, Entry_Top, Entry_Bottom (récupérés par chemin, pas par export
# de nœud - les exports de nœuds en NodePath ne se résolvent pas de façon
# fiable à l'instanciation).

signal exit_requested(exit: RoomExit)

const Signals := preload("res://scripts/components/signal_link.gd")

const EXITS := "Exits"
const ENTRIES := "Entries"
const START := "Start"
const ENTRY_NAMES: Array[String] = [
	"Entry_Left", "Entry_Right", "Entry_Top", "Entry_Bottom",
]

@export var camera_bounds := Rect2(0, 0, 1280, 720)
@export var camera_profile: CameraProfile

## Cellule de la grille occupée par cette salle (renseignée par le WorldManager
## AVANT add_child, pour que les enfants la lisent dans leur _ready).
var cell := Vector2i.ZERO


func _ready() -> void:
	for exit in get_exits():
		Signals.attach(exit.exit_requested, _on_exit_requested)


func get_exits() -> Array[RoomExit]:
	var exits: Array[RoomExit] = []
	var container := get_node_or_null(EXITS)
	if container == null:
		return exits
	for child in container.get_children():
		if child is RoomExit:
			exits.append(child)
	return exits


func _on_exit_requested(exit: RoomExit) -> void:
	exit_requested.emit(exit)


# Côté de la salle où le joueur apparaît (NONE -> null).
func get_entry(side: RoomExit.Direction) -> Marker2D:
	if side == RoomExit.Direction.NONE:
		return null
	return get_node_or_null("%s/%s" % [ENTRIES, ENTRY_NAMES[side]]) as Marker2D


func get_start_marker() -> Marker2D:
	var start := get_node_or_null(START) as Marker2D
	return start if start else get_entry(RoomExit.Direction.LEFT)
