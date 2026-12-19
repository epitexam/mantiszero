class_name Room
extends Node2D

# Salle autonome : géométrie, entrées/sorties (à venir) et cadrage caméra.
# Les salles sont dessinées à l'origine ; la grille Vector2i du niveau est
# purement logique. Les dimensions peuvent varier d'une salle à l'autre.

@export var camera_bounds := Rect2(0, 0, 1280, 720)
@export var camera_profile: CameraProfile
