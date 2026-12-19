class_name BodyMovement
extends Node

# Déplacement 2D d'un CharacterBody2D avec compensation du bullet time :
# le joueur garde sa vitesse réelle quand le monde tourne au ralenti.
# Le propriétaire fournit la MovementData et gère input/facing.

@export var movement: MovementData

@onready var body := get_parent() as CharacterBody2D


func real_delta(delta: float) -> float:
	return TimeDirector.real_delta(delta)


func accelerate(delta: float, direction: float) -> void:
	var dt := real_delta(delta)
	var target := direction * movement.max_speed
	var rate := movement.acceleration if not is_zero_approx(direction) else movement.friction
	if not body.is_on_floor():
		rate *= movement.air_control
	body.velocity.x = move_toward(body.velocity.x, target, rate * dt)


func apply_gravity(delta: float) -> void:
	var dt := real_delta(delta)
	var gravity := movement.gravity_fall if body.velocity.y > 0.0 else movement.gravity_rise
	var terminal := movement.max_fall_speed
	if Input.is_action_pressed(&"move_down") and body.velocity.y > 0.0:
		terminal *= movement.fast_fall_multiplier
	body.velocity.y = minf(body.velocity.y + gravity * dt, terminal)


# move_and_slide compensé : pendant le bullet time, le corps garde sa
# vitesse réelle alors que le monde tourne au ralenti.
func move() -> void:
	var time_scale := Engine.time_scale
	if time_scale <= 0.0 or time_scale >= 1.0:
		body.move_and_slide()
		return
	var original := body.velocity
	body.velocity /= time_scale
	var collided := body.move_and_slide()
	if collided:
		# move_and_slide a modifié velocity (slide) : on la ramène en unités réelles.
		body.velocity *= time_scale
	else:
		body.velocity = original
