@tool
class_name AttackData
extends Resource

# Données d'une attaque : durée, fenêtre de chaînage, cancel et maillon suivant.
# La chaîne de combo se construit avec next_attack (voir data/attacks/).
# Les propriétés de chaque coup (dégâts, knockback...) vivent dans les
# HitboxFrame de la timeline.

const FRAMES_PER_SECOND := 60.0

## Nom affiché dans le debug.
@export var display_name := "Attaque"
## Durée totale de l'attaque (s).
@export var duration := 0.3

## Temps écoulé (s) avant que le prochain coup du combo soit accepté.
@export var cancel_window := 0.15

## L'attaque peut être annulée par un dash.
@export var dash_cancelable := true
## L'attaque peut être annulée par une esquive.
@export var dodge_cancelable := true
## Coup suivant de la chaîne de combo.
@export var next_attack: AttackData
@export var heavy_followup: AttackData
## Un contact confirmé autorise une poursuite en saut.
@export var launch_cancel := false
@export var confirm_window := 0.14

@export_group("Hitbox")
## Segments de hitbox, indexés en frames à 60 fps.
@export var hitbox_frames: Array[HitboxFrame] = []

## Durée active réellement jouée par l'attaquant (s).
## 0 = toute la timeline de la ressource. grunt_swipe.tres déclare 0.12 s
## pour conserver explicitement sa fenêtre historique F0–F6 à 60 Hz.
@export var playable_active_time := 0.0

@export_group("Mouvement")
## Impulsions de mouvement de l'attaquant, en frames à 60 fps.
@export var motion_frames: Array[MotionFrame] = []


## Bornes inclusives à 60 Hz. -1 en fin signifie jusqu'à la récupération complète.
@export_group("Cancels")
@export var dash_frames := Vector2i(0, -1)
@export var dodge_frames := Vector2i(0, -1)


func in_window(bounds: Vector2i, frame: int) -> bool:
	return frame >= bounds.x and (bounds.y < 0 or frame <= bounds.y)


## Contrôles statiques utilisés à l'import et par les tests de données.
func validate() -> Array[String]:
	var errors: Array[String] = []
	var duration_valid := is_finite(duration) and duration > 0.0
	if not duration_valid:
		errors.append("duration doit être finie et > 0")
	var max_frames := ceili(duration * FRAMES_PER_SECOND) if duration_valid else 0
	if not is_finite(cancel_window) or cancel_window < 0.0 \
			or (duration_valid and cancel_window > duration):
		errors.append("cancel_window doit être dans [0, duration]")
	if not is_finite(confirm_window) or confirm_window < 0.0 \
			or (duration_valid and confirm_window > duration):
		errors.append("confirm_window doit être dans [0, duration]")
	if not is_finite(playable_active_time) or playable_active_time < 0.0 \
			or (duration_valid and playable_active_time > duration):
		errors.append("playable_active_time doit être 0 ou dans [0, duration]")
	_validate_window(errors, "dash_frames", dash_frames, max_frames)
	_validate_window(errors, "dodge_frames", dodge_frames, max_frames)
	for hitbox_index in hitbox_frames.size():
		var hitbox: HitboxFrame = hitbox_frames[hitbox_index]
		if hitbox == null:
			errors.append("hitbox_frames[%d] est vide" % hitbox_index)
			continue
		for hitbox_message: String in hitbox.validate(max_frames):
			errors.append("hitbox_frames[%d] : %s" % [hitbox_index, hitbox_message])
	for motion_index in motion_frames.size():
		var motion: MotionFrame = motion_frames[motion_index]
		if motion == null:
			errors.append("motion_frames[%d] est vide" % motion_index)
			continue
		for motion_message: String in motion.validate(max_frames):
			errors.append("motion_frames[%d] : %s" % [motion_index, motion_message])
	if duration_valid and playable_active_time > 0.0:
		var active_frames := ceili(playable_active_time * FRAMES_PER_SECOND)
		var has_active_hitbox := false
		for hitbox_frame in hitbox_frames:
			if hitbox_frame != null and hitbox_frame.frame_start >= 0 \
					and hitbox_frame.frame_end >= hitbox_frame.frame_start \
					and hitbox_frame.frame_start < active_frames:
				has_active_hitbox = true
		if not hitbox_frames.is_empty() and not has_active_hitbox:
			errors.append("aucune hitbox dans playable_active_time")
	return errors


func _validate_window(errors: Array[String], label: String, bounds: Vector2i,
		max_frames: int) -> void:
	if bounds.x < 0:
		errors.append("%s : début négatif" % label)
	if bounds.y != -1 and bounds.y < bounds.x:
		errors.append("%s : fin avant le début" % label)
	if max_frames > 0 and bounds.x >= max_frames:
		errors.append("%s : début hors durée" % label)
	if max_frames > 0 and bounds.y >= 0 and bounds.y >= max_frames:
		errors.append("%s : fin hors durée" % label)
