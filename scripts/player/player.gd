class_name Player
extends Combatant

# Joueur : mouvement plateforme + socle de combat.
# Les i-frames ne désactivent jamais la hurtbox : c'est l'invulnérabilité qui
# filtre les hits, pour pouvoir détecter un perfect dodge.
# Composants : Invulnerability (i-frames / perfect), ComboTracker (dodge offset).

signal attack_dodged(hit: HitResult)

@export var riposte_attack: AttackData = preload("res://data/attacks/riposte.tres")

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
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: Health = $Health
@onready var invulnerability: Invulnerability = $Invulnerability
@onready var combo: ComboTracker = $ComboTracker
@onready var fx: PlayerFx = $PlayerFx
@onready var body_movement: BodyMovement = $BodyMovement

var coyote_timer := 0.0
var dash_cooldown_timer := 0.0
var flow := CombatFlow.new()
var riposte_left := 0.0
var riposte_target: Enemy
var air_dodges_left := 0
var dodge_chain := 0
var dodge_chain_left := 0.0
var crossed_enemy: Enemy
var crossing_left := 0.0
var dodge_origin := Vector2.ZERO
var dodge_cooldown_timer := 0.0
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

var _crouched := false
var _air_start := Vector2.ZERO
var _was_on_floor := true


func _ready() -> void:
	air_dodges_left = movement.max_air_dodges
	visual.pivot_offset = visual.size * 0.5
	facing.direction_changed.connect(_on_facing_direction_changed)
	_on_facing_direction_changed(facing.direction)
	attack_hitbox.attacker = self
	attack_hitbox.became_active.connect(func() -> void: combo.reached_active = true)
	health.died.connect(_on_died)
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
		air_dodges_left = movement.max_air_dodges
		coyote_timer = movement.coyote_time
		wall_jump_side = 0
	else:
		coyote_timer = maxf(coyote_timer - dt, 0.0)

	# Recharge des capacités aériennes au sol et au contact d'un mur.
	if abilities and (is_on_floor() or is_on_wall_only()):
		air_jumps_left = abilities.max_air_jumps
		air_dashes_left = abilities.max_air_dashes

	dash_cooldown_timer = maxf(dash_cooldown_timer - dt, 0.0)
	flow.tick(self, dt)
	riposte_left = maxf(riposte_left - dt, 0.0)
	if riposte_left <= 0.0:
		riposte_target = null
	dodge_chain_left = maxf(0, dodge_chain_left - dt)
	if dodge_chain_left <= 0.000001:
		dodge_chain = 0
	crossing_left = maxf(0, crossing_left - dt)
	if crossing_left <= 0:
		crossed_enemy = null
	dodge_cooldown_timer = maxf(dodge_cooldown_timer - dt, 0.0)
	wall_coyote_timer = maxf(wall_coyote_timer - dt, 0.0)
	wall_lock_timer = maxf(wall_lock_timer - dt, 0.0)
	wall_min_jump_timer = maxf(wall_min_jump_timer - dt, 0.0)

	_track_air_metrics()
	if flow.guarding:
		visual.modulate = Color(1.0, 0.85, 0.3) if flow.parry_left > 0 else Color(0.45, 0.7, 1.0)
	else:
		visual.modulate = Color(0.7, 0.9, 1.0, 0.8) if invulnerability.is_invulnerable() else Color.WHITE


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
	return dodge_cooldown_timer <= 0.0 and (is_on_floor() or air_dodges_left > 0)


# À interroger pendant la physique, après le déplacement du tick courant.
func can_dodge_next_tick() -> bool:
	var step := 1.0 / Engine.physics_ticks_per_second
	if not can_process() or not is_physics_processing() or dodge_cooldown_timer > step:
		return false
	if not is_on_floor() and air_dodges_left == 0:
		return false
	var state := state_machine.current_state
	if not state:
		return false
	match state.name:
		&"Attack":
			return state.allows_dodge_after(step)
		&"WallJump":
			return wall_lock_timer <= step
		&"Crouch":
			return can_stand()
		&"Idle", &"Run":
			return is_on_floor()
		&"Guard", &"Jump", &"DoubleJump", &"Fall", &"Dash", &"AirDash":
			return true
	return false


func begin_dodge() -> void:
	crossed_enemy = null
	if not is_on_floor():
		air_dodges_left -= 1
		# Casser la chute sans ajouter de hauteur ni recharger le double saut.
		velocity.y = minf(velocity.y, 0)
	dodge_chain = mini(3, dodge_chain + 1)
	dodge_chain_left = movement.dodge_chain_window
	dodge_cooldown_timer = movement.dodge_cooldown
	if dodge_chain >= 3:
		dodge_cooldown_timer += movement.dodge_fatigue_delay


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
	return -int(signf(get_wall_normal().x))


func can_wall_slide() -> bool:
	if is_on_floor() or not is_on_wall_only() or velocity.y <= 0.0:
		return false
	var side := wall_side()
	if side == 0 or side == wall_jump_side:
		return false
	var input_dir := Input.get_axis(&"move_left", &"move_right")
	return not is_zero_approx(input_dir) and int(signf(input_dir)) == side


func can_wall_jump() -> bool:
	return input_buffer.is_buffered("jump") and wall_coyote_timer > 0.0


# --- Interface Combatant ---

func is_invulnerable() -> bool:
	return invulnerability.is_invulnerable()


func can_perfect_dodge() -> bool:
	return invulnerability.can_perfect_dodge()


# Appelé par Combat quand un hit touche le joueur pendant ses i-frames.
func notify_dodged_hit(result: HitResult) -> void:
	if dodge_chain >= 3:
		dodge_cooldown_timer = maxf(0, dodge_cooldown_timer - movement.dodge_fatigue_delay)
	dodge_chain = 0
	dodge_chain_left = 0
	if not is_on_floor():
		flow.air_left = mini(3, flow.air_left + 1)
	if combo.offset_ready:
		combo.extend_offset(movement.riposte_window)
	flow.reward_defense()
	invulnerability.end_perfect_window()
	riposte_left = movement.riposte_window
	riposte_target = result.attacker as Enemy
	GameState.record_stat(&"perfect_dodges")
	attack_dodged.emit(result)
	EventBus.perfect_dodge_performed.emit(result)
	TimeDirector.perfect_dodge()


# Appelé par Combat quand un hit touche le joueur sans invulnérabilité.
func defend(result: HitResult) -> String:
	return flow.defend(self, result)


func _interrupt_combo() -> void:
	crossed_enemy = null
	riposte_target = null
	riposte_left = 0.0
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


# --- Physique compensate pour le bullet time ---

func apply_horizontal(delta: float) -> void:
	if wall_lock_timer > 0.0:
		return
	var direction := Input.get_axis(&"move_left", &"move_right")
	body_movement.accelerate(delta, direction)
	facing.face_input(direction)
