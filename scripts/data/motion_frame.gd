@tool
class_name MotionFrame
extends Resource

# Impulsion de mouvement appliquée à l'attaquant à une frame donnée (60 fps).
# velocity est exprimée en coordonnées « facing à droite » : x est mirroré.

## Frame d'application (60 fps).
@export var frame := 0
## Impulsion (x mirroré selon le facing).
@export var velocity := Vector2.ZERO

## true = remplace la vélocité ; false = s'y ajoute.
@export var replace := false


func validate(max_frames: int) -> Array[String]:
	var errors: Array[String] = []
	if frame < 0:
		errors.append("frame négative")
	if max_frames > 0 and frame >= max_frames:
		errors.append("frame %d hors durée (%d frames)" % [frame, max_frames])
	if not velocity.is_finite():
		errors.append("velocity doit être finie")
	return errors
