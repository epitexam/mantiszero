extends CharacterBody2D

# Sac de frappe : encaisse les hits, flashe et recule. Aucune IA.

@export var base_color := Color(0.9, 0.55, 0.2)

@onready var visual: ColorRect = $Visual
@onready var health: Health = $Health


func _ready() -> void:
	visual.color = base_color
	health.died.connect(queue_free)


func _physics_process(delta: float) -> void:
	velocity.y += 980.0 * delta
	velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	move_and_slide()


func take_hit(result: HitResult) -> void:
	var data := result.attack_data
	health.damage(data.damage if data else 1)
	if data:
		velocity = Vector2(result.direction * data.knockback.x, data.knockback.y)
	visual.color = Color.WHITE
	var tween := create_tween()
	tween.tween_property(visual, "color", base_color, 0.12)
