class_name RoomExit
extends Area2D

# Sortie d'une salle : détecte le corps du joueur et émet l'événement.
# Une sortie sans voisin est ignorée par le WorldManager.
# Si target_level est renseigné, c'est un passage vers un autre niveau.

enum Direction { NONE = -1, LEFT, RIGHT, TOP, BOTTOM }

signal exit_requested(exit: RoomExit)

@export var direction: Direction = Direction.RIGHT

@export_group("Changement de niveau")
## Déclenche le bilan avant le passage au secteur suivant en campagne.
@export var finishes_sector := false
## Vide = transition de salle normale dans le niveau courant.
@export var target_level := ""
@export var target_cell := Vector2i.ZERO


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		exit_requested.emit(self)
