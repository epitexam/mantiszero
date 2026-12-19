class_name AttackData
extends Resource

# Données d'une attaque : durée, fenêtre de chaînage, cancel et maillon suivant.
# La chaîne de combo se construit avec next_attack (voir data/attacks/).
# Les propriétés de chaque coup (dégâts, knockback...) vivent dans les
# HitboxFrame de la timeline.

@export var display_name := "Attaque"
@export var duration := 0.3

## Temps écoulé (s) avant que le prochain coup du combo soit accepté.
@export var cancel_window := 0.15

@export var dash_cancelable := true
@export var dodge_cancelable := true
@export var next_attack: AttackData

@export_group("Hitbox")
## Segments de hitbox (HitboxFrame), indexés en frames à 60 fps.
@export var hitbox_frames: Array = []

@export_group("Mouvement")
## Impulsions de mouvement de l'attaquant (MotionFrame), en frames à 60 fps.
@export var motion_frames: Array = []
