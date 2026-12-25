@tool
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
	if Engine.is_editor_hint():
		return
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


## Contrôles statiques des marqueurs utilisés par le chargement des salles.
func validate_markers() -> Array[String]:
	var errors: Array[String] = []
	var entries := get_node_or_null(ENTRIES)
	if entries == null:
		errors.append("nœud Entries manquant")
	else:
		for child in entries.get_children():
			if not child is Marker2D:
				errors.append("entrée non Marker2D : %s" % child.name)
				continue
			if not String(child.name) in ENTRY_NAMES:
				errors.append("marqueur d'entrée inconnu : %s" % child.name)
	var start := get_node_or_null(START)
	if start != null and not start is Marker2D:
		errors.append("Start doit être un Marker2D")
	if get_start_marker() == null:
		errors.append("Start ou Entries/Entry_Left manquant")
	var seen_directions: Dictionary[int, bool] = {}
	for exit in get_exits():
		if exit.direction == RoomExit.Direction.NONE:
			errors.append("sortie %s sans direction" % exit.name)
			continue
		var direction := int(exit.direction)
		if seen_directions.has(direction):
			errors.append("plusieurs sorties côté %d" % direction)
		seen_directions[direction] = true
	return errors
