extends CharacterBody2D

# Grunt : attaque périodique télégraphiée.
# IDLE -> WINDUP (clignote rouge, regarde le joueur) -> ACTIVE (hitbox) -> RECOVERY.

enum Phase { IDLE, WINDUP, ACTIVE, RECOVERY }

@export var attack_period := 1.2
@export var windup_time := 0.45
@export var active_time := 0.12
@export var recovery_time := 0.35
@export var chase_speed := 90.0
@export var attack_range := 48.0
## Durée avant l'impact pendant laquelle l'indicateur passe en rouge (≈ i-frames du dodge).
@export var hint_time := 0.15
@export var attack_data: AttackData

@onready var visual: ColorRect = $VisualPivot/Visual
@onready var alert: Label = $Alert
@onready var visual_pivot: Node2D = $VisualPivot
@onready var hitbox_pivot: Node2D = $HitboxPivot
@onready var hitbox: Hitbox = $HitboxPivot/AttackHitbox
@onready var health: Health = $Health
@onready var facing: Facing = $Facing

var _phase: Phase = Phase.IDLE
var _timer := 0.0
var _base_color := Color.WHITE
var _player: Node2D


func _ready() -> void:
	hitbox.attacker = self
	health.died.connect(queue_free)
	facing.changed.connect(_on_facing_changed)
	_on_facing_changed(facing.direction)
	TimeWarp.changed.connect(_on_time_warp_changed)
	_base_color = visual.color


func _on_time_warp_changed(active: bool) -> void:
	visual.modulate = Color(0.6, 0.7, 1.0) if active else Color.WHITE


func _on_facing_changed(direction: int) -> void:
	visual_pivot.scale.x = direction
	hitbox_pivot.scale.x = direction


func _physics_process(delta: float) -> void:
	var time_scale := TimeWarp.enemy_time_scale
	var scaled := delta * time_scale
	hitbox.speed_scale = time_scale
	velocity.y += 980.0 * scaled
	velocity.x = move_toward(velocity.x, 0.0, 1200.0 * scaled)
	move_and_slide()

	_timer += scaled
	match _phase:
		Phase.IDLE:
			_chase()
			if _timer >= attack_period and _player_in_range():
				_set_phase(Phase.WINDUP)
		Phase.WINDUP:
			_update_facing()
			visual.color = Color(1, 0.4, 0.4) if fmod(_timer, 0.16) < 0.08 else _base_color
			_update_alert()
			if _timer >= windup_time:
				_set_phase(Phase.ACTIVE)
		Phase.ACTIVE:
			if _timer >= active_time:
				_set_phase(Phase.RECOVERY)
		Phase.RECOVERY:
			if _timer >= recovery_time:
				_set_phase(Phase.IDLE)


func _set_phase(phase: Phase) -> void:
	if _phase == Phase.ACTIVE:
		hitbox.stop()
	_phase = phase
	_timer = 0.0
	alert.visible = phase == Phase.WINDUP
	if phase == Phase.ACTIVE:
		hitbox.play(attack_data)
	elif phase == Phase.IDLE:
		visual.color = _base_color


# Indicateur de timing : jaune pendant le windup, rouge pulsé pendant la
# dernière fenêtre avant l'impact (le moment idéal pour esquiver).
func _update_alert() -> void:
	var remaining := windup_time - _timer
	if remaining > hint_time:
		alert.modulate = Color(1, 0.8, 0.2, 0.7)
		alert.scale = Vector2.ONE
	else:
		var pulse := absf(sin(_timer * 40.0))
		alert.modulate = Color(1, 0.2, 0.2, 0.6 + 0.4 * pulse)
		alert.scale = Vector2.ONE * (1.0 + 0.3 * pulse)


func _update_facing() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return
	facing.face_toward(_player.global_position.x)


func _chase() -> void:
	_update_facing()
	if _player == null:
		return
	var diff := _player.global_position.x - global_position.x
	if absf(diff) > attack_range and _has_floor_ahead(signi(diff)):
		velocity.x = signi(diff) * chase_speed * TimeWarp.enemy_time_scale


func _player_in_range() -> bool:
	return _player != null and absf(_player.global_position.x - global_position.x) <= attack_range


# Évite que le grunt se jette dans un fossé en poursuivant le joueur.
func _has_floor_ahead(direction: int) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(4, 8)
	query.shape = shape
	query.transform = Transform2D(0.0, global_position + Vector2(direction * 20, 4))
	query.collision_mask = 1
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func take_hit(result: HitResult) -> void:
	var frame := result.hit_frame
	health.damage(frame.damage if frame else 1)
	visual.color = Color.WHITE
	var tween := create_tween()
	tween.tween_property(visual, "color", _base_color, 0.12)
