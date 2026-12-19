extends CharacterBody2D

# Grunt : attaque périodique télégraphiée.
# IDLE -> WINDUP (clignote rouge, regarde le joueur) -> ACTIVE (hitbox) -> RECOVERY.

enum Phase { IDLE, WINDUP, ACTIVE, RECOVERY }

@export var attack_period := 1.6
@export var windup_time := 0.45
@export var active_time := 0.12
@export var recovery_time := 0.35
@export var attack_data: AttackData

@onready var visual: ColorRect = $VisualPivot/Visual
@onready var visual_pivot: Node2D = $VisualPivot
@onready var hitbox_pivot: Node2D = $HitboxPivot
@onready var hitbox: Hitbox = $HitboxPivot/AttackHitbox
@onready var health: Health = $Health

var _phase: Phase = Phase.IDLE
var _timer := 0.0
var _base_color := Color.WHITE


func _ready() -> void:
	hitbox.attacker = self
	health.died.connect(queue_free)
	_base_color = visual.color


func _physics_process(delta: float) -> void:
	velocity.y += 980.0 * delta
	velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	move_and_slide()

	_timer += delta
	match _phase:
		Phase.IDLE:
			if _timer >= attack_period:
				_set_phase(Phase.WINDUP)
		Phase.WINDUP:
			_face_player()
			visual.color = Color(1, 0.4, 0.4) if fmod(_timer, 0.16) < 0.08 else _base_color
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
		hitbox.disable()
	_phase = phase
	_timer = 0.0
	if phase == Phase.ACTIVE:
		hitbox.enable(attack_data)
	elif phase == Phase.IDLE:
		visual.color = _base_color


func _face_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var direction := signi(player.global_position.x - global_position.x)
	if direction == 0:
		return
	visual_pivot.scale.x = direction
	hitbox_pivot.scale.x = direction


func take_hit(result: HitResult) -> void:
	var data := result.attack_data
	health.damage(data.damage if data else 1)
	visual.color = Color.WHITE
	var tween := create_tween()
	tween.tween_property(visual, "color", _base_color, 0.12)
