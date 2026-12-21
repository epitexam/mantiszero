class_name AttackData
extends Resource

# Données d'une attaque : durée, fenêtre de chaînage, cancel et maillon suivant.
# La chaîne de combo se construit avec next_attack (voir data/attacks/).
# Les propriétés de chaque coup (dégâts, knockback...) vivent dans les
# HitboxFrame de la timeline.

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

@export_group("Mouvement")
## Impulsions de mouvement de l'attaquant, en frames à 60 fps.
@export var motion_frames: Array[MotionFrame] = []


## Bornes inclusives à 60 Hz. -1 en fin signifie jusqu'à la récupération complète.
@export_group("Cancels")
@export var dash_frames := Vector2i(0, -1)
@export var dodge_frames := Vector2i(0, -1)


func in_window(bounds: Vector2i, frame: int) -> bool:
	return frame >= bounds.x and (bounds.y < 0 or frame <= bounds.y)
