class_name Enemy
extends Combatant

# Base des ennemis : gravité, réception des hits, flash et knockback.
# Les sous-classes ajoutent leur IA et leur hitbox.
# Convention : VisualPivot/Visual pour le visuel, Health et Hurtbox en enfants.
#
# Persistance : si persistence_id est renseigné, la mort de l'ennemi est
# enregistrée dans GameState et il ne réapparaît plus dans sa salle.
# Les familles de flags sont extensibles (portes, objets...).

@onready var visual: ColorRect = $VisualPivot/Visual
@onready var health: Health = $Health

## Identifiant stable dans la salle (vide = non persistant).
@export var persistence_id := ""

var _base_color := Color.WHITE
var _gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))


func _ready() -> void:
	_base_color = visual.color
	health.died.connect(_on_died)
	if persistence_id != "" and GameState.has_flag(persistence_key("dead")):
		queue_free()


func _on_died() -> void:
	if persistence_id != "":
		GameState.set_flag(persistence_key("dead"), true)
	EventBus.enemy_died.emit(self)
	queue_free()


func persistence_key(suffix: String) -> String:
	var room := _find_room()
	var cell: Vector2i = room.cell if room else GameState.room_cell
	return "%s/(%d,%d)/%s/%s" % [GameState.level_id, cell.x, cell.y, persistence_id, suffix]


func _find_room() -> Room:
	var node := get_parent()
	while node != null:
		if node is Room:
			return node
		node = node.get_parent()
	return null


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
