class_name Enemy
extends CharacterBody2D

# Base des ennemis : gravité, réception des hits, flash et knockback.
# Les sous-classes ajoutent leur IA et leur hitbox.
# Convention : VisualPivot/Visual pour le visuel, Health et Hurtbox en enfants.

@onready var visual: ColorRect = $VisualPivot/Visual
@onready var health: Health = $Health

var _base_color := Color.WHITE
var _gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))


func _ready() -> void:
	_base_color = visual.color
	health.died.connect(_on_died)


func _on_died() -> void:
	EventBus.enemy_died.emit(self)
	queue_free()


func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	move_and_slide()


func apply_gravity(delta: float) -> void:
	velocity.y += _gravity * delta


func take_hit(result: HitResult) -> void:
	var frame := result.hit_frame
	health.damage(frame.damage if frame else 1)
	if frame:
		velocity = Vector2(result.direction * frame.knockback.x, frame.knockback.y)
	flash()


func flash() -> void:
	visual.color = Color.WHITE
	var tween := create_tween()
	tween.tween_property(visual, "color", _base_color, 0.12)
