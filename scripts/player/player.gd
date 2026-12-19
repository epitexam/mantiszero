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

# Wall slide / wall jump
var wall_dir := 1
var wall_jump_side := 0
var wall_coyote_timer := 0.0
var wall_lock_timer := 0.0
var wall_min_jump_timer := 0.0

# Métriques de tuning (dernier saut)
var jump_peak := 0.0
var jump_distance := 0.0

var _invulnerable_timer := 0.0
var _air_start := Vector2.ZERO
var _was_on_floor := true


func _ready() -> void:
	visual.pivot_offset = visual.size * 0.5


func _physics_process(delta: float) -> void:
	if is_on_floor():
		coyote_timer = movement.coyote_time
		wall_jump_side = 0
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)

	_invulnerable_timer = maxf(_invulnerable_timer - delta, 0.0)
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	dodge_cooldown_timer = maxf(dodge_cooldown_timer - delta, 0.0)
	wall_coyote_timer = maxf(wall_coyote_timer - delta, 0.0)
	wall_lock_timer = maxf(wall_lock_timer - delta, 0.0)
	wall_min_jump_timer = maxf(wall_min_jump_timer - delta, 0.0)

	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_attack = null

	_track_air_metrics()
	visual.modulate = Color(0.7, 0.9, 1.0, 0.8) if is_invulnerable() else Color.WHITE


func _track_air_metrics() -> void:
	var on_floor := is_on_floor()
	if _was_on_floor and not on_floor:
		_air_start = global_position
		jump_peak = 0.0
		jump_distance = 0.0
	elif not on_floor:
		jump_peak = maxf(jump_peak, _air_start.y - global_position.y)
		jump_distance = absf(global_position.x - _air_start.x)
	_was_on_floor = on_floor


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


# Côté du mur (get_wall_normal pointe à l'opposé du mur).
func wall_side() -> int:
	return -signi(get_wall_normal().x)


func can_wall_slide() -> bool:
	if is_on_floor() or not is_on_wall_only() or velocity.y <= 0.0:
		return false
	var side := wall_side()
	if side == 0 or side == wall_jump_side:
		return false
	var input_dir := Input.get_axis("move_left", "move_right")
	return not is_zero_approx(input_dir) and signi(input_dir) == side


func can_wall_jump() -> bool:
	return input_buffer.is_buffered("jump") and wall_coyote_timer > 0.0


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
	if wall_lock_timer > 0.0:
		return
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
