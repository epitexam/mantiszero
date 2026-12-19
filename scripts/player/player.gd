class_name Player
extends CharacterBody2D

@export var movement: MovementData

@onready var state_machine: StateMachine = $StateMachine

var facing := 1
var jump_buffer_timer := 0.0
var coyote_timer := 0.0


func _physics_process(delta: float) -> void:
	# Mis à jour avant les états : le parent s'exécute avant ses enfants.
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = movement.jump_buffer
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)

	if is_on_floor():
		coyote_timer = movement.coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)


func can_jump() -> bool:
	return jump_buffer_timer > 0.0 and coyote_timer > 0.0


func consume_jump() -> void:
	jump_buffer_timer = 0.0
	coyote_timer = 0.0


func jump() -> void:
	velocity.y = movement.jump_velocity
	consume_jump()


func apply_horizontal(delta: float) -> void:
	var direction := Input.get_axis("move_left", "move_right")
	var target := direction * movement.max_speed
	var rate := movement.acceleration if not is_zero_approx(direction) else movement.friction
	if not is_on_floor():
		rate *= movement.air_control
	velocity.x = move_toward(velocity.x, target, rate * delta)
	if not is_zero_approx(direction):
		facing = signi(direction)


func apply_gravity(delta: float) -> void:
	var gravity := movement.gravity_fall if velocity.y > 0.0 else movement.gravity_rise
	var terminal := movement.max_fall_speed
	if Input.is_action_pressed("move_down") and velocity.y > 0.0:
		terminal *= movement.fast_fall_multiplier
	velocity.y = minf(velocity.y + gravity * delta, terminal)
