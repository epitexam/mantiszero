class_name Enemy
extends Combatant

const Signals := preload("res://scripts/components/signal_link.gd")

# Base des ennemis : gravité, réception des hits, flash et knockback.
# Les sous-classes ajoutent leur IA et leur hitbox.
# Convention : VisualPivot/Visual pour le visuel, Health et Hurtbox en enfants.
#
# Persistance : si persistence_id est renseigné, la mort de l'ennemi est
# enregistrée dans GameState et il ne réapparaît plus dans sa salle.


## Identifiant stable dans la salle (vide = non persistant).
@export var persistence_id := ""

var _base_color := Color.WHITE
var _flash_tween: Tween
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)


func _ready() -> void:
	_base_color = visual.color
	Signals.attach(health.died, _on_died)
	# Déjà tué lors d'une visite précédente : on disparaît proprement.
	# Convention : les sous-classes vérifient is_queued_for_deletion()
	# après super() dans leur _ready.
	if Persistent.has(persistence_id, "dead", find_room()):
		_despawn()


func _despawn() -> void:
	visible = false
	set_physics_process(false)
	queue_free()


func _on_died() -> void:
	GameState.record_stat(&"kills")
	Persistent.set_value(persistence_id, "dead", find_room())
	_despawn()


func find_room() -> Room:
	var node := get_parent()
	while node != null:
		if node is Room:
			return node
		node = node.get_parent()
	return null


func _physics_process(_delta: float) -> void:
	if TimeDirector.hitstop_active:
		return
	var delta := TimeDirector.world_delta()
	velocity = coasting_velocity(velocity, delta)
	BodyMovement.move_for_tick(self, delta)


func coasting_velocity(speed: Vector2, delta: float, chasing := false) -> Vector2:
	if not chasing:
		speed.x = move_toward(speed.x, 0.0, 1200.0 * delta)
	speed.y += _gravity * delta
	return speed


func take_hit(result: HitResult) -> void:
	var frame := result.hit_frame
	var before := health.current
	health.damage(frame.damage if frame else 1)
	result.damage_dealt = before - health.current
	if frame:
		velocity = Vector2(result.direction * frame.knockback.x, frame.knockback.y)
	flash()


func debug_phase() -> String:
	return "IDLE"


func flash() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	visual.color = Color.WHITE
	_flash_tween = create_tween()
	var _color_animation := _flash_tween.tween_property(visual, "color", _base_color, 0.12)
