class_name CameraProfile
extends Resource

# Profil de caméra appliqué par PlayerCamera.apply_profile() :
# zoom (garder x = y pour ne pas déformer la vue) et distance de look-ahead.

@export var display_name := "Profil"
@export var zoom := Vector2(1.35, 1.35)
@export var look_ahead := 56.0
