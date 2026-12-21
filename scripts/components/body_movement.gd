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


func move() -> void:
	move_for_tick(body, 1.0 / Engine.physics_ticks_per_second)


# move_and_slide utilise le delta moteur du tick. Ne compenser que la
# différence avec le pas choisi pour le joueur ou pour le monde.
static func move_for_tick(actor: CharacterBody2D, step: float) -> void:
	var engine_step := actor.get_physics_process_delta_time()
	if engine_step <= 0.0 or is_equal_approx(engine_step, step):
		actor.move_and_slide()
		return
	var ratio := step / engine_step
	var original := actor.velocity
	actor.velocity *= ratio
	if actor.move_and_slide():
		actor.velocity /= ratio
	else:
		actor.velocity = original
