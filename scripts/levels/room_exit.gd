class_name RoomExit
extends Area2D

# Sortie d'une salle : détecte le corps du joueur et émet la direction.
# Une sortie sans voisin dans la carte est simplement ignorée par le LevelManager.

enum Direction { LEFT, RIGHT, TOP, BOTTOM }

signal exit_requested(direction: Direction)

@export var direction: Direction = Direction.RIGHT


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		exit_requested.emit(direction)
