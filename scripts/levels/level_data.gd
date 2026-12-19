class_name LevelData
extends Resource

# Un niveau (région) : sa grille de salles.
# Le WorldManager en charge un à la fois ; le nom du niveau est la clé du
# registre dans la scène du monde.

@export var start_cell := Vector2i.ZERO

## Dictionary[Vector2i, String] : la carte logique du niveau (chemins de scènes).
@export var rooms: Dictionary[Vector2i, String] = {}
