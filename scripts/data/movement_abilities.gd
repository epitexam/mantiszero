class_name MovementAbilities
extends Resource

# Capacités de traversée (kit hybride : base complète, bonus à trouver).
# Les compteurs sont rechargés au sol et au contact d'un mur.

## Débloque le second saut aérien.
@export var double_jump := true
## Débloque le dash aérien.
@export var air_dash := true
## Nombre de sauts aériens par séquence (rechargé au sol/mur).
@export var max_air_jumps := 1
## Nombre de dashes aériens par séquence (rechargé au sol/mur).
@export var max_air_dashes := 1
