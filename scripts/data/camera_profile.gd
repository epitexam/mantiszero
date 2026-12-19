class_name CameraProfile
extends Resource

# Profil de caméra appliqué par PlayerCamera.apply_profile() :
# zoom (garder x = y pour ne pas déformer la vue), look-ahead, et options
# cinématiques (cadrage d'un groupe, hors limites de salle).

@export var display_name := "Profil"
## Zoom (garder x = y pour ne pas déformer).
@export var zoom := Vector2(1.35, 1.35)
## Décalage de la caméra dans la direction du regard (px monde).
@export var look_ahead := 56.0

@export_group("Cinématique")
## Groupe cadré automatiquement (vide = centré sur le joueur).
@export var focus_group: StringName = &""
## Ajuste zoom et centre pour faire tenir tout le groupe à l'écran.
@export var fit_to_group := false
@export var fit_padding := Vector2(100, 80)
@export var max_zoom := 4.0
## Autorise la caméra à sortir des limites de la salle.
@export var ignore_limits := false
