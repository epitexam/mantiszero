class_name Grunt
extends Enemy

# Grunt : attaque périodique télégraphiée.
# IDLE -> WINDUP (clignote rouge, regarde le joueur) -> ACTIVE (hitbox) -> RECOVERY.

const WarningScript := preload("res://scripts/ui/attack_warning.gd")
const GUARD_DURATION := 0.55

enum Phase { IDLE, WINDUP, ACTIVE, RECOVERY, GUARD, STAGGER }

@export var attack_period := 1.2
@export var windup_time := 0.45
## Durée active de repli si AttackData.playable_active_time vaut 0.
## grunt_swipe.tres déclare 0.12 s : à 60 Hz, la fenêtre jouée reste F0–F6.
@export var active_time := 0.12
@export var recovery_time := 0.35
@export var chase_speed := 90.0
@export var attack_range := 48.0
## Durée avant l'impact pendant laquelle l'indicateur passe en rouge (≈ i-frames du dodge).
@export var hint_time := 0.15
@export var attack_data: AttackData

@onready var alert: WarningScript = $Alert
@onready var visual_pivot: Node2D = $VisualPivot
@onready var hitbox_pivot: Node2D = $HitboxPivot
@onready var hitbox: Hitbox = $HitboxPivot/AttackHitbox
@onready var facing: Facing = $Facing

var guard_points := 100
var current_phase: Phase:
	get:
		return _phase
var phase_time: float:
	get:
		return _timer
var stagger_duration: float:
	get:
		return _stagger_duration

var _stagger_duration := 0.0
var _phase: Phase = Phase.IDLE
var _timer := 0.0
var _player: Node2D


var _floor_query := PhysicsShapeQueryParameters2D.new()


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(4, 8)
	_floor_query.shape = shape
	_floor_query.collision_mask = 1
	super()
	if is_queued_for_deletion():
		return
	hitbox.attacker = self
	Signals.attach(facing.direction_changed, _on_facing_direction_changed)
	_on_facing_direction_changed(facing.direction)
	Signals.attach(TimeDirector.changed, _on_time_director_changed)
	_on_time_director_changed(TimeDirector.bullet_factor < 1.0)


func _on_time_director_changed(active: bool) -> void:
	visual.modulate = Color(0.6, 0.7, 1.0) if active else Color.WHITE


func _on_facing_direction_changed(direction: int) -> void:
	visual_pivot.scale.x = direction
	hitbox_pivot.scale.x = direction


func defend(result: HitResult) -> String:
	if _phase != Phase.GUARD or result.direction == facing.direction:
		return ""
	guard_points -= result.hit_frame.guard_damage if result.hit_frame else 25
	if guard_points <= 0:
		return "BREAK"
	return "BLOCK"


func take_hit(result: HitResult) -> void:
	super.take_hit(result)
	if health.current <= 0 or not result.hit_frame or result.hit_frame.hitstun <= 0.0:
		return
	_stagger_duration = maxf(result.hit_frame.hitstun, 0.6 if guard_points <= 0 else 0.0)
	guard_points = 100
	_set_phase(Phase.STAGGER)


func _physics_process(_delta: float) -> void:
	if TimeDirector.hitstop_active:
		return
	var delta := TimeDirector.world_delta()
	_timer += delta
	var chasing := false
	match _phase:
		Phase.IDLE:
			chasing = _chase()
			if _timer >= attack_period and _player_in_range():
				_set_phase(Phase.WINDUP)
		Phase.WINDUP:
			_update_facing()
			visual.color = Color(1, 0.4, 0.4) if SettingsManager.flash_effects and not SettingsManager.reduced_motion and fmod(_timer, 0.16) < 0.08 else _base_color
			alert.set_windup(_timer, windup_time, hint_time)
			if _timer >= windup_time:
				_set_phase(Phase.ACTIVE)
		Phase.ACTIVE:
			if _timer >= active_duration():
				_set_phase(Phase.RECOVERY)
		Phase.STAGGER:
			if _timer >= _stagger_duration:
				_set_phase(Phase.IDLE)
		Phase.RECOVERY:
			if _timer >= recovery_time:
				_set_phase(Phase.GUARD)
		Phase.GUARD:
			if _timer >= GUARD_DURATION:
				_set_phase(Phase.IDLE)

	velocity = coasting_velocity(velocity, delta, chasing)
	BodyMovement.move_for_tick(self, delta)


func _set_phase(phase: Phase) -> void:
	if _phase == Phase.ACTIVE:
		hitbox.stop()
	_phase = phase
	_timer = 0.0
	alert.visible = phase == Phase.WINDUP
	if phase == Phase.WINDUP:
		alert.set_windup(_timer, windup_time, hint_time)
		# Le clignotement de windup possède la couleur : on coupe le tween de flash.
		if _flash_tween and _flash_tween.is_valid():
			_flash_tween.kill()
	elif phase == Phase.GUARD:
		guard_points = 100
		visual.color = Color(0.3, 0.65, 1)
	elif phase == Phase.ACTIVE:
		visual.color = _base_color
		hitbox.play(attack_data)
	elif phase == Phase.IDLE:
		visual.color = _base_color


func _update_facing() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(GameGroups.PLAYER) as Node2D
	if _player == null:
		return
	facing.face_toward(_player.global_position.x)


func _chase() -> bool:
	_update_facing()
	if _player == null:
		return false
	var diff := _player.global_position.x - global_position.x
	if absf(diff) > attack_range and _has_floor_ahead(int(signf(diff))):
		velocity.x = int(signf(diff)) * chase_speed
		return true
	return false


func _player_in_range() -> bool:
	return _player != null and absf(_player.global_position.x - global_position.x) <= attack_range


# Évite que le grunt se jette dans un fossé en poursuivant le joueur.
func _has_floor_ahead(direction: int) -> bool:
	_floor_query.transform = Transform2D(0.0, global_position + Vector2(direction * 20, 4))
	return not get_world_2d().direct_space_state.intersect_shape(_floor_query, 1).is_empty()


func active_duration() -> float:
	if attack_data != null and attack_data.playable_active_time > 0.0:
		return attack_data.playable_active_time
	return active_time


func is_attacking() -> bool:
	return _phase == Phase.WINDUP or _phase == Phase.ACTIVE


func is_winding_up() -> bool:
	return _phase == Phase.WINDUP


func debug_phase() -> String:
	return Phase.keys()[_phase]
