class_name MovementData
extends Resource

# Tous les paramètres de mouvement du joueur, éditables dans l'inspecteur.
# Les valeurs par défaut sont un point de départ à tuner manette en main.

@export_group("Course")
@export var max_speed := 280.0
@export var acceleration := 1800.0
@export var friction := 2200.0
@export_range(0.0, 1.0) var air_control := 0.65

@export_group("Saut & gravité")
@export var jump_velocity := -700.0
@export var gravity_rise := 1600.0
@export var gravity_fall := 2000.0
@export var max_fall_speed := 900.0
@export_range(0.0, 1.0) var jump_cut_factor := 0.5
@export var coyote_time := 0.1

@export_group("Dash (mobilité)")
@export var dash_speed := 600.0
@export var dash_duration := 0.12
@export var dash_cooldown := 0.35

@export_group("Dodge (défensif)")
@export var dodge_speed := 420.0
@export var dodge_duration := 0.3
@export var dodge_iframes := 0.15
@export var dodge_cooldown := 0.4

@export_group("Wall slide / wall jump")
@export var wall_slide_speed := 140.0
@export var wall_jump_push := 330.0
@export var wall_jump_velocity := -650.0
@export var wall_jump_lock_time := 0.14
@export var wall_coyote_time := 0.1
@export var wall_min_jump_time := 0.22

@export_group("Slide")
@export var slide_speed := 420.0
@export var slide_duration := 0.35
@export var crawl_speed := 120.0

@export_group("Air")
@export var air_dash_duration := 0.1
@export_range(0.0, 1.0) var double_jump_factor := 0.9

@export_group("Chute rapide")
@export var fast_fall_multiplier := 1.5
