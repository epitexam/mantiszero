class_name HitboxFrame
extends Resource

# Segment de hitbox d'une attaque, défini frame par frame (60 fps).
# rect est une AABB locale exprimée en coordonnées « facing à droite » :
# position = coin haut-gauche, size = dimensions.

@export var frame_start := 0
@export var frame_end := 4
@export var rect := Rect2(8, -40, 36, 28)
@export var damage := 10
@export var hitstun := 0.25
@export var knockback := Vector2(180, -80)
@export var hitstop := 0.06

## Les segments d'un même groupe ne peuvent toucher une cible qu'une fois.
@export var hit_group := 0
