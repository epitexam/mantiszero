class_name HitboxFrame
extends Resource

# Segment de hitbox d'une attaque, défini frame par frame (60 fps).
# rect est une AABB locale exprimée en coordonnées « facing à droite » :
# position = coin haut-gauche, size = dimensions.

## Première frame active (60 fps).
@export var frame_start := 0
## Dernière frame active (incluse).
@export var frame_end := 4
## AABB locale : coin haut-gauche + taille, en coordonnées « facing à droite ».
@export var rect := Rect2(8, -40, 36, 28)
@export var damage := 10
@export var guard_damage := 24
## Durée du stun infligé à la cible (s).
@export var hitstun := 0.25
@export var knockback := Vector2(180, -80)
## Gel du temps à l'impact (s).
@export var hitstop := 0.06

## Les segments d'un même groupe ne peuvent toucher une cible qu'une fois.
@export var hit_group := 0


func overlaps_scan(first: int, last: int) -> bool:
	return frame_start <= last and frame_end >= first and frame_end >= frame_start and rect.has_area()
