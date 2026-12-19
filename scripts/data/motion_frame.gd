class_name MotionFrame
extends Resource

# Impulsion de mouvement appliquée à l'attaquant à une frame donnée (60 fps).
# velocity est exprimée en coordonnées « facing à droite » : x est mirroré.

@export var frame := 0
@export var velocity := Vector2.ZERO

## true = remplace la vélocité ; false = s'y ajoute.
@export var replace := false
