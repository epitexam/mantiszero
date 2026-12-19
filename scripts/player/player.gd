class_name Player
extends CharacterBody2D

# Joueur : mouvement plateforme + socle de combat.
# Les i-frames ne désactivent jamais la hurtbox : c'est l'invulnérabilité qui
# filtre les hits, pour pouvoir détecter un perfect dodge (Witch Time viendra).

signal attack_dodged(hit: Node)

const COMBO_WINDOW := 0.5

@export var movement: MovementData
@export var first_attack: AttackData
@export var abilities: MovementAbilities
@export var auto_face_range := 120.0

@onready var state_machine: StateMachine = $StateMachine
@onready var input_buffer: InputBuffer = $InputBuffer
@onready var visual: ColorRect = $VisualPivot/Visual

@onready var facing: Facing = $Facing
@onready var visual_pivot: Node2D = $VisualPivot
@onready var hitbox_pivot: Node2D = $HitboxPivot
@onready var attack_hitbox: Hitbox = $HitboxPivot/AttackHitbox
@onready var health: Health = $Health

var coyote_timer := 0.0
var dash_cooldown_timer := 0.0
var dodge_cooldown_timer := 0.0
var combo_attack: AttackData
var combo_timer := 0.0
var air_jumps_left := 0
var air_dashes_left := 0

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
var _perfect_dodge_timer := 0.0
var _crouched := false
var _air_start := Vector2.ZERO
var _was_on_floor := true


func _ready() -> void:
	visual.pivot_offset = visual.size * 0.5
	facing.changed.connect(_on_facing_changed)
	_on_facing_changed(facing.direction)
	attack_hitbox.attacker = self
	health.died.connect(_on_died)
	if abilities:
		air_jumps_left = abilities.max_air_jumps
		air_dashes_left = abilities.max_air_dashes


func _on_facing_changed(direction: int) -> void:
	# Le corps physique n'est jamais mirroré : seuls les pivots le sont.
	visual_pivot.scale.x = direction
	hitbox_pivot.scale.x = direction


func _physics_process(delta: float) -> void:
	var dt := real_delta(delta)
	if is_on_floor():
		coyote_timer = movement.coyote_time
		wall_jump_side = 0
	else:
		coyote_timer = maxf(coyote_timer - dt, 0.0)

	# Recharge des capacités aériennes au sol et au contact d'un mur.
	if abilities and (is_on_floor() or is_on_wall_only()):
		air_jumps_left = abilities.max_air_jumps
		air_dashes_left = abilities.max_air_dashes

	_invulnerable_timer = maxf(_invulnerable_timer - dt, 0.0)
	_perfect_dodge_timer = maxf(_perfect_dodge_timer - dt, 0.0)
	dash_cooldown_timer = maxf(dash_cooldown_timer - dt, 0.0)
	dodge_cooldown_timer = maxf(dodge_cooldown_timer - dt, 0.0)
	wall_coyote_timer = maxf(wall_coyote_timer - dt, 0.0)
	wall_lock_timer = maxf(wall_lock_timer - dt, 0.0)
	wall_min_jump_timer = maxf(wall_min_jump_timer - dt, 0.0)

	if combo_timer > 0.0:
		combo_timer -= dt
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


func can_air_jump() -> bool:
	return (abilities != null and abilities.double_jump
		and air_jumps_left > 0 and input_buffer.is_buffered("jump"))


func can_air_dash() -> bool:
	return (abilities != null and abilities.air_dash
		and air_dashes_left > 0 and dash_cooldown_timer <= 0.0
		and input_buffer.is_buffered("dash"))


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


# Fenêtre pendant laquelle un hit évité compte comme perfect dodge.
# Distincte des simples i-frames (post-hit par exemple).
func start_perfect_dodge_window(duration: float) -> void:
	_perfect_dodge_timer = maxf(_perfect_dodge_timer, duration)


func can_perfect_dodge() -> bool:
	return _perfect_dodge_timer > 0.0


# Appelé par Combat quand un hit touche le joueur pendant ses i-frames.
func notify_dodged_hit(result: HitResult) -> void:
	attack_dodged.emit(result)
	EventBus.perfect_dodge.emit(result)
	TimeDirector.bullet_time()


# Appelé par Combat quand un hit touche le joueur sans invulnérabilité.
func take_hit(result: HitResult) -> void:
	if result.hit_frame:
		health.damage(result.hit_frame.damage)
	state_machine.transition_to("hurt", {"result": result})


func _on_died() -> void:
	var tree := get_tree()
	if tree.current_scene:
		tree.reload_current_scene()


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


func spawn_ghost_platform() -> void:
	var platform := ColorRect.new()
	platform.color = Color(0.6, 0.9, 1.0, 0.5)
	platform.size = Vector2(48, 6)
	get_parent().add_child(platform)
	platform.global_position = global_position + Vector2(-24, 4)
	var tween := platform.create_tween()
	tween.tween_property(platform, "modulate:a", 0.0, 0.25)
	tween.tween_callback(platform.queue_free)


func punch_visual() -> void:
	var tween := create_tween()
	tween.tween_property(visual, "scale", Vector2(1.2, 0.85), 0.05)
	tween.tween_property(visual, "scale", Vector2.ONE, 0.1)


func set_crouched(crouched: bool) -> void:
	if _crouched == crouched:
		return
	_crouched = crouched
	$CollisionShape2D.set_deferred("disabled", crouched)
	$SlideShape.set_deferred("disabled", not crouched)
	visual.offset_top = -32.0 if crouched else -64.0


# Vérifie qu'il y a la place de se relever (requête de forme sur le layer monde).
func can_stand() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(26, 58)
	query.shape = shape
	query.transform = Transform2D(0.0, global_position + Vector2(0.0, -31.0))
	query.collision_mask = 1
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func apply_horizontal(delta: float) -> void:
	if wall_lock_timer > 0.0:
		return
	var dt := real_delta(delta)
	var direction := Input.get_axis("move_left", "move_right")
	var target := direction * movement.max_speed
	var rate := movement.acceleration if not is_zero_approx(direction) else movement.friction
	if not is_on_floor():
		rate *= movement.air_control
	velocity.x = move_toward(velocity.x, target, rate * dt)
	facing.face_input(direction)


func apply_gravity(delta: float) -> void:
	var dt := real_delta(delta)
	var gravity := movement.gravity_fall if velocity.y > 0.0 else movement.gravity_rise
	var terminal := movement.max_fall_speed
	if Input.is_action_pressed("move_down") and velocity.y > 0.0:
		terminal *= movement.fast_fall_multiplier
	velocity.y = minf(velocity.y + gravity * dt, terminal)


# Delta en temps réel : compense le bullet time pour les timers du joueur.
# Pendant un hitstop (time_scale 0), delta vaut 0 et les timers restent figés.
func real_delta(delta: float) -> float:
	var time_scale := Engine.time_scale
	if time_scale > 0.0 and time_scale < 1.0:
		return delta / time_scale
	return delta


# move_and_slide compensé : pendant le bullet time, le joueur garde sa
# vitesse réelle alors que le monde tourne au ralenti.
func move_body() -> void:
	var time_scale := Engine.time_scale
	if time_scale <= 0.0 or time_scale >= 1.0:
		move_and_slide()
		return
	velocity /= time_scale
	move_and_slide()
	velocity *= time_scale
