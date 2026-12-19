class_name AttackData
extends Resource

# Données d'une attaque : durée, fenêtre de chaînage, cancel et maillon suivant.
# La chaîne de combo se construit avec next_attack (voir data/attacks/).

@export var display_name := "Attaque"
@export var duration := 0.3

## Temps écoulé (s) avant que le prochain coup du combo soit accepté.
@export var cancel_window := 0.15

@export var dash_cancelable := true
@export var dodge_cancelable := true
@export var next_attack: AttackData

@export_group("Dégâts")
@export var damage := 10
@export var hitstun := 0.25
@export var knockback := Vector2(180, -80)
@export var hitstop := 0.06

## 0 = un seul hit par swing ; > 0 = re-hit de la même cible toutes les N secondes.
@export var hit_interval := 0.0

@export_group("Fenêtre active")
@export var active_start := 0.08
@export var active_end := 0.16
