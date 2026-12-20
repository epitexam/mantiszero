class_name LevelData
extends Resource

# Un niveau (région) : sa grille de salles.
# Le WorldManager en charge un à la fois ; le nom du niveau est la clé du
# registre dans la scène du monde.

@export var start_cell := Vector2i.ZERO

## Métadonnées d'affichage (menus de sélection de secteur).
@export var display_name := "SECTOR 01"
@export var sector_code := "SEC-01"
@export_multiline var description := ""
@export var threat := "LOW"
@export var order := 0

## Dictionary[Vector2i, String] : la carte logique du niveau (chemins de scènes).
@export var rooms: Dictionary[Vector2i, String] = {}
