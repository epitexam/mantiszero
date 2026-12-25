class_name Player
extends Combatant

# Joueur : mouvement plateforme + socle de combat.
# Les i-frames ne désactivent jamais la hurtbox : c'est l'invulnérabilité qui
# filtre les hits, pour pouvoir détecter un perfect dodge.
# Composants : Invulnerability (i-frames / perfect), ComboTracker (dodge offset).

signal attack_dodged(hit: HitResult)

const Signals := preload("res://scripts/components/signal_link.gd")

const Dodgeable := preload("res://scripts/player/dodgeable_state.gd")

@export var riposte_attack: AttackData = preload("res://data/attacks/riposte.tres")

@export var movement: MovementData
@export var first_attack: AttackData
@export var abilities: MovementAbilities
@export var auto_face_range := 120.0

@onready var state_machine: StateMachine = %StateMachine
@onready var input_buffer: InputBuffer = %InputBuffer
@onready var facing: Facing = %Facing
@onready var visual_pivot: Node2D = %VisualPivot
@onready var hitbox_pivot: Node2D = %HitboxPivot
@onready var attack_hitbox: Hitbox = %AttackHitbox
@onready var hurtbox: Hurtbox = %Hurtbox
@onready var invulnerability: Invulnerability = %Invulnerability
@onready var combo: ComboTracker = %ComboTracker
@onready var fx: PlayerFx = %PlayerFx
@onready var body_movement: BodyMovement = %BodyMovement
@onready var _body_shape: CollisionShape2D = %CollisionShape2D
@onready var _slide_shape: CollisionShape2D = %SlideShape

var coyote_timer := 0.0
var dash_cooldown_timer := 0.0
var flow := CombatFlow.new()
var crossed_enemy: Enemy
var crossing_left := 0.0
var dodge_origin := Vector2.ZERO
var air_jumps_left := 0
var air_dashes_left := 0

var _dodge := DodgeChainState.new()
var _riposte := RiposteWindow.new()
var _wall := WallContactState.new()
var _visual_state := PlayerVisualState.new()
var _air := AirMetrics.new()

var dodge_chain: int:
	get:
		return _dodge.chain
	set(value):
		_dodge.chain = value

var dodge_chain_left: float:
	get:
		return _dodge.chain_left
	set(value):
		_dodge.chain_left = value

var dodge_cooldown_timer: float:
	get:
		return _dodge.cooldown_timer
	set(value):
		_dodge.cooldown_timer = value

var air_dodges_left: int:
	get:
		return _dodge.air_dodges_left
	set(value):
		_dodge.air_dodges_left = value

var riposte_left: float:
	get:
		return _riposte.left
	set(value):
		_riposte.left = value

var riposte_target: Enemy:
	get:
		return _riposte.target
	set(value):
		_riposte.target = value

var wall_dir: int:
	get:
		return _wall.direction
	set(value):
		_wall.direction = value

var wall_jump_side: int:
	get:
		return _wall.jump_side
	set(value):
		_wall.jump_side = value

var wall_coyote_timer: float:
	get:
		return _wall.coyote_timer
	set(value):
		_wall.coyote_timer = value

var wall_lock_timer: float:
	get:
		return _wall.lock_timer
	set(value):
		_wall.lock_timer = value

var wall_min_jump_timer: float:
	get:
		return _wall.min_jump_timer
	set(value):
		_wall.min_jump_timer = value

var jump_peak: float:
	get:
		return _air.peak
	set(value):
		_air.peak = value

var jump_distance: float:
	get:
		return _air.distance
	set(value):
		_air.distance = value

var _crouched := false
var _stand_query := PhysicsShapeQueryParameters2D.new()


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(26, 58)
	_stand_query.shape = shape
	_stand_query.collision_mask = 1
	fx.effects_root = get_parent()
	_dodge.initialize(movement.max_air_dodges)
	visual.pivot_offset = visual.size * 0.5
	Signals.attach(facing.direction_changed, _on_facing_direction_changed)
	_on_facing_direction_changed(facing.direction)
	attack_hitbox.attacker = self
	Signals.attach(attack_hitbox.became_active, func() -> void: combo.reached_active = true)
	Signals.attach(health.died, _on_died)
	if abilities:
		air_jumps_left = abilities.max_air_jumps
		air_dashes_left = abilities.max_air_dashes


func _on_facing_direction_changed(direction: int) -> void:
	# Le corps physique n'est jamais mirroré : seuls les pivots le sont.
	visual_pivot.scale.x = direction
	hitbox_pivot.scale.x = direction


func _physics_process(delta: float) -> void:
	if TimeDirector.hitstop_active:
		return
	var dt := TimeDirector.real_delta(delta)
	if is_on_floor():
		_dodge.reset_on_floor(movement.max_air_dodges)
		coyote_timer = movement.coyote_time
		_wall.on_floor()
	else:
		coyote_timer = maxf(coyote_timer - dt, 0.0)

	# Recharge des capacités aériennes au sol et au contact d'un mur.
	if abilities and (is_on_floor() or is_on_wall_only()):
		air_jumps_left = abilities.max_air_jumps
		air_dashes_left = abilities.max_air_dashes

	dash_cooldown_timer = maxf(dash_cooldown_timer - dt, 0.0)
	flow.tick(self, dt)
	_riposte.tick(dt)
	_dodge.tick(dt)
	crossing_left = maxf(0, crossing_left - dt)
	if crossing_left <= 0:
		crossed_enemy = null
	_wall.tick(dt)

	_air.track(is_on_floor(), global_position)
	visual.modulate = _visual_state.color(
		flow.guarding, flow.parry_left, invulnerability.is_invulnerable())


func can_jump() -> bool:
	return input_buffer.is_buffered("jump") and coyote_timer > 0.0


func jump() -> void:
	velocity.y = movement.jump_velocity
	coyote_timer = 0.0
	var _consumed := input_buffer.consume("jump")


func can_air_jump() -> bool:
	return (abilities != null and abilities.double_jump
		and air_jumps_left > 0 and input_buffer.is_buffered("jump"))


func can_air_dash() -> bool:
	return (abilities != null and abilities.air_dash
		and air_dashes_left > 0 and dash_cooldown_timer <= 0.0
		and input_buffer.is_buffered("dash"))


func can_dash() -> bool:
	return dash_cooldown_timer <= 0.0


func can_dodge(step := 0.0) -> bool:
	return _dodge.can_dodge(step, is_on_floor())


# Après le mouvement, pendant la physique (Crouch vérifie le plafond).
func can_dodge_next_tick() -> bool:
	var step := 1.0 / Engine.physics_ticks_per_second
	if input_buffer.blocked or not can_process() or not is_physics_processing():
		return false
	var state := state_machine.current_state as Dodgeable
	return state != null and can_dodge(step) and state.allows_dodge_after(step)


func begin_dodge() -> void:
	crossed_enemy = null
	var grounded := is_on_floor()
	# Casser la chute sans ajouter de hauteur ni recharger le double saut.
	velocity.y = PlayerLocomotion.dodge_entry_speed_y(velocity.y, grounded)
	_dodge.begin_dodge(grounded, movement)


func face_crossed_enemy() -> bool:
	if not is_instance_valid(crossed_enemy) or crossed_enemy.is_queued_for_deletion():
		return false
	var offset := crossed_enemy.global_position - global_position
	if absf(offset.x) > auto_face_range or absf(offset.y) > 56 or crossed_enemy.health.current <= 0:
		return false
	if not Combat.clear_path(self, global_position, crossed_enemy.global_position):
		return false
	facing.face_toward(crossed_enemy.global_position.x)
	return true


# Côté du mur (get_wall_normal pointe à l'opposé du mur).
func wall_side() -> int:
	return WallContactState.side_from_normal(get_wall_normal().x)


func can_wall_slide() -> bool:
	return _wall.can_slide(is_on_floor(), is_on_wall_only(), velocity.y,
			wall_side(), input_buffer.horizontal)


func can_wall_jump() -> bool:
	return input_buffer.is_buffered("jump") and _wall.coyote_timer > 0.0


func is_wall_locked(elapsed := 0.0) -> bool:
	return _wall.is_locked(elapsed)


func begin_wall_slide(side: int) -> void:
	_wall.enter_wall_slide(side, movement)


func begin_wall_jump() -> void:
	_wall.start_wall_jump(movement)


# --- Interface Combatant ---

func is_invulnerable() -> bool:
	return invulnerability.is_invulnerable()


func can_perfect_dodge() -> bool:
	return invulnerability.can_perfect_dodge()


# Appelé par Combat quand un hit touche le joueur pendant ses i-frames.
func notify_dodged_hit(result: HitResult) -> void:
	_dodge.on_perfect_dodge(movement)
	if not is_on_floor():
		flow.air_left = mini(3, flow.air_left + 1)
	if combo.offset_ready:
		combo.extend_offset(movement.riposte_window)
	flow.reward_defense()
	invulnerability.end_perfect_window()
	_riposte.open(result.attacker as Enemy, movement.riposte_window)
	GameState.record_stat(&"perfect_dodges")
	attack_dodged.emit(result)
	EventBus.perfect_dodge_performed.emit(result)
	TimeDirector.perfect_dodge()


# Appelé par Combat quand un hit touche le joueur sans invulnérabilité.
func defend(result: HitResult) -> String:
	return flow.defend(self, result)


func _interrupt_combo() -> void:
	crossed_enemy = null
	_riposte.clear()
	combo.clear()


func reset_room_combat() -> void:
	state_machine.transition_to("idle")
	_interrupt_combo()
	invulnerability.clear()
	input_buffer.clear()
	flow.counter_left = 0.0
	flow.end_move()


func take_hit(result: HitResult) -> void:
	_interrupt_combo()
	flow.on_hurt()
	if result.hit_frame:
		var before := health.current
		health.damage(result.hit_frame.damage)
		result.damage_dealt = before - health.current
	state_machine.transition_to("hurt", {"result": result})


func _on_died() -> void:
	EventBus.player_died.emit()


# --- Visuel / utilitaires ---

func set_crouched(crouched: bool) -> void:
	if _crouched == crouched:
		return
	_crouched = crouched
	_body_shape.set_deferred("disabled", crouched)
	_slide_shape.set_deferred("disabled", not crouched)
	visual.offset_top = -32.0 if crouched else -64.0


# Vérifie qu'il y a la place de se relever (requête de forme sur le layer monde).
func can_stand() -> bool:
	_stand_query.transform = Transform2D(0.0, global_position + Vector2(0.0, -31.0))
	return get_world_2d().direct_space_state.intersect_shape(_stand_query, 1).is_empty()


# --- Physique compensate pour le bullet time ---

func apply_horizontal(delta: float) -> void:
	if is_wall_locked():
		return
	var direction := input_buffer.horizontal
	body_movement.accelerate(delta, direction)
	facing.face_input(direction)
