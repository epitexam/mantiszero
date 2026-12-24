class_name MovementData
extends Resource

# Tous les paramètres de mouvement du joueur, éditables dans l'inspecteur.
# Les valeurs par défaut sont un point de départ à tuner manette en main.

@export_group("Course")
## Vitesse maximale au sol (px/s).
@export var max_speed := 280.0
## Accélération vers la vitesse cible (px/s²).
@export var acceleration := 1800.0
## Décélération quand aucun input n'est pressé (px/s²).
@export var friction := 2200.0
## Part de l'accélération/friction conservée en l'air.
@export_range(0.0, 1.0) var air_control := 0.65

@export_group("Saut & gravité")
## Vitesse verticale initiale du saut (px/s, négatif = vers le haut).
@export var jump_velocity := -700.0
## Gravité en montée (px/s²).
@export var gravity_rise := 1600.0
## Gravité en descente - plus lourd = chute plus sèche (px/s²).
@export var gravity_fall := 2000.0
## Vitesse de chute maximale (px/s).
@export var max_fall_speed := 900.0
## Multiplicateur de vitesse verticale quand on relâche le saut en montée.
@export_range(0.0, 1.0) var jump_cut_factor := 0.5
## Délai après avoir quitté le sol pendant lequel un saut reste possible (s).
@export var coyote_time := 0.1

@export_group("Dash (mobilité)")
## Vitesse du dash (px/s).
@export var dash_speed := 420.0
## Durée du dash (s) - distance = dash_speed × dash_duration.
@export var dash_duration := 0.1
## Délai entre deux dashes (s).
@export var dash_cooldown := 0.35

@export_group("Dodge (défensif)")
## Vitesse initiale de l'esquive (px/s).
@export var dodge_speed := 500.0
## Durée totale de l'esquive (s).
@export var dodge_duration := 0.25
## Fin de l’impulsion à pleine vitesse (s).
@export var dodge_burst := 0.0667
## Première sortie vers une attaque, un saut ou un dash (s).
@export var dodge_cancel := 0.10
## Reprise de la course ou de la garde après la protection (s).
@export var dodge_recovery_cancel := 0.15
## Fenêtre d'invulnérabilité en début d'esquive (s).
@export var dodge_iframes := 0.15
## Début des i-frames donnant droit à une riposte (s).
@export var perfect_window := 0.083
@export var riposte_window := 0.45
## Distance maximale de poursuite de l'attaquant esquivé (px).
@export var riposte_range := 144.0
## Impulsion supplémentaire maximale de la riposte lointaine (px/s).
@export var riposte_boost := 220.0
## Délai entre deux esquives (s).
@export var dodge_cooldown := 0.32
## Intervalle entre deux départs qui entretient la fatigue.
@export var dodge_chain_window := 0.65
## Recharge supplémentaire à partir de la troisième esquive.
@export var dodge_fatigue_delay := 0.16
@export_range(0, 3) var max_air_dodges := 1

@export_group("Wall slide / wall jump")
## Vitesse de chute maximale en glissade sur un mur (px/s).
@export var wall_slide_speed := 140.0
## Poussée horizontale du saut mural (px/s).
@export var wall_jump_push := 330.0
## Vitesse verticale du saut mural (px/s).
@export var wall_jump_velocity := -650.0
## Durée pendant laquelle l'input horizontal est ignoré après un saut mural (s).
@export var wall_jump_lock_time := 0.14
## Fenêtre après avoir quitté un mur pendant laquelle le saut mural reste possible (s).
@export var wall_coyote_time := 0.1
## Hauteur minimale garantie du saut mural avant de pouvoir le couper (s).
@export var wall_min_jump_time := 0.22

@export_group("Slide")
## Vitesse du slide (px/s).
@export var slide_speed := 420.0
## Durée du slide (s).
@export var slide_duration := 0.35
## Vitesse de déplacement accroupi (px/s).
@export var crawl_speed := 120.0

@export_group("Air")
## Durée du dash aérien (s).
@export var air_dash_duration := 0.1
## Puissance du double saut par rapport au saut normal.
@export_range(0.0, 1.0) var double_jump_factor := 0.9

@export_group("Chute rapide")
## Multiplicateur de vitesse de chute quand on maintient bas (×).
@export var fast_fall_multiplier := 1.5
