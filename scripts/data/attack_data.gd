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
