class_name Player
extends CharacterBody2D

# Joueur : mouvement plateforme + socle de combat.
# Les i-frames ne désactivent jamais la hurtbox : c'est l'invulnérabilité qui
# filtre les hits, pour pouvoir détecter un perfect dodge (Witch Time viendra).

signal attack_dodged(hit: Node)

const COMBO_WINDOW := 0.5

@export var movement: MovementData
@export var first_attack: AttackData

@onready var state_machine: StateMachine = $StateMachine
@onready var input_buffer: InputBuffer = $InputBuffer
@onready var visual: ColorRect = $Visual

var facing := 1
var coyote_timer := 0.0
var dash_cooldown_timer := 0.0
var dodge_cooldown_timer := 0.0
var combo_attack: AttackData
var combo_timer := 0.0

var _invulnerable_timer := 0.0


func _ready() -> void:
	visual.pivot_offset = visual.size * 0.5


func _physics_process(delta: float) -> void:
	if is_on_floor():
		coyote_timer = movement.coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)

	_invulnerable_timer = maxf(_invulnerable_timer - delta, 0.0)
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	dodge_cooldown_timer = maxf(dodge_cooldown_timer - delta, 0.0)

	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_attack = null

	visual.modulate = Color(0.7, 0.9, 1.0, 0.8) if is_invulnerable() else Color.WHITE


func can_jump() -> bool:
	return input_buffer.is_buffered("jump") and coyote_timer > 0.0


func jump() -> void:
	velocity.y = movement.jump_velocity
	coyote_timer = 0.0
	input_buffer.consume("jump")


func can_dash() -> bool:
	return dash_cooldown_timer <= 0.0


func can_dodge() -> bool:
	return dodge_cooldown_timer <= 0.0


func is_invulnerable() -> bool:
	return _invulnerable_timer > 0.0


func get_invulnerability_remaining() -> float:
	return _invulnerable_timer


func start_invulnerability(duration: float) -> void:
	_invulnerable_timer = maxf(_invulnerable_timer, duration)


# Appelé par la hurtbox quand une hitbox ennemie touche le joueur.
# Pendant les i-frames, c'est un perfect dodge.
func notify_incoming_hit(hit: Node) -> void:
	if is_invulnerable():
		attack_dodged.emit(hit)
		return
	# TODO: dégâts, hitstun, transition vers l'état Hurt.


# Reprise du combo après un dash/dodge (dodge offset).
func resume_attack() -> AttackData:
	if combo_attack and combo_attack.next_attack:
		return combo_attack.next_attack
	return first_attack


func register_attack(data: AttackData) -> void:
	combo_attack = data
	combo_timer = COMBO_WINDOW


func spawn_afterimage(tint: Color) -> void:
	var ghost := visual.duplicate() as ColorRect
	ghost.modulate = tint
	get_parent().add_child(ghost)
	ghost.global_position = visual.global_position
	ghost.scale = visual.scale
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.2)
	tween.tween_callback(ghost.queue_free)


func punch_visual() -> void:
	var tween := create_tween()
	tween.tween_property(visual, "scale", Vector2(1.2, 0.85), 0.05)
	tween.tween_property(visual, "scale", Vector2.ONE, 0.1)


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
