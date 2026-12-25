@tool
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


func validate(max_frames: int) -> Array[String]:
	var errors: Array[String] = []
	if frame_start < 0:
		errors.append("frame_start négative")
	if frame_end < frame_start:
		errors.append("frame_end avant frame_start")
	if max_frames > 0 and (frame_start >= max_frames or frame_end >= max_frames):
		errors.append("frames %d-%d hors durée (%d frames)" % [frame_start, frame_end, max_frames])
	if not rect.has_area() or not rect.position.is_finite() or not rect.size.is_finite():
		errors.append("rect doit avoir une surface finie")
	if damage <= 0:
		errors.append("damage doit être > 0")
	if guard_damage < 0:
		errors.append("guard_damage doit être >= 0")
	if not is_finite(hitstun) or hitstun < 0.0:
		errors.append("hitstun doit être >= 0")
	if not is_finite(hitstop) or hitstop < 0.0:
		errors.append("hitstop doit être >= 0")
	if not knockback.is_finite():
		errors.append("knockback doit être fini")
	if hit_group < 0:
		errors.append("hit_group doit être >= 0")
	return errors
