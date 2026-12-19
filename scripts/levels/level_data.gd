class_name LevelData
extends Resource

# Un niveau (région) : sa grille de salles et ses métadonnées.
# Le WorldManager en charge un à la fois.

@export var display_name := "Niveau"
@export var level_id := "level_01"
@export var start_cell := Vector2i.ZERO

## Dictionary[Vector2i, PackedScene] : la carte logique du niveau.
@export var rooms: Dictionary[Vector2i, PackedScene] = {}
