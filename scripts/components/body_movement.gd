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
	body.velocity.x = horizontal_speed(body.velocity.x, direction, body.is_on_floor(), real_delta(delta))


func horizontal_speed(speed: float, direction: float, grounded: bool, dt: float) -> float:
	var rate := movement.acceleration if not is_zero_approx(direction) else movement.friction
	if not grounded:
		rate *= movement.air_control
	return move_toward(speed, direction * movement.max_speed, rate * dt)


func apply_gravity(delta: float, fast_fall: bool) -> void:
	body.velocity.y = vertical_speed(body.velocity.y, fast_fall, real_delta(delta))


func vertical_speed(speed: float, fast_fall: bool, dt: float) -> float:
	var gravity := movement.gravity_fall if speed > 0.0 else movement.gravity_rise
	var terminal := movement.max_fall_speed
	if fast_fall and speed > 0.0:
		terminal *= movement.fast_fall_multiplier
	return minf(speed + gravity * dt, terminal)


func move() -> void:
	move_for_tick(body, 1.0 / Engine.physics_ticks_per_second)


# move_and_slide utilise le delta moteur du tick. Ne compenser que la
# différence avec le pas choisi pour le joueur ou pour le monde.
static func move_for_tick(actor: CharacterBody2D, step: float) -> void:
	var engine_step := actor.get_physics_process_delta_time()
	if engine_step <= 0.0 or is_equal_approx(engine_step, step):
		var _collided := actor.move_and_slide()
		return
	var ratio := step / engine_step
	var original := actor.velocity
	actor.velocity *= ratio
	if actor.move_and_slide():
		actor.velocity /= ratio
	else:
		actor.velocity = original
