class_name Hitbox
extends Area2D

# Scanne les Hurtbox (monitoring = true, monitorable = false).
# Registre par swing : une cible n'est touchée qu'une fois, ou toutes les
# hit_interval secondes pour les attaques multi-hits.

signal hit_landed(result: HitResult)

@export var attack_data: AttackData
@export var attacker: Node

var attack_instance_id := 0

var _elapsed := 0.0
var _active := false
var _last_hits: Dictionary = {}


func _ready() -> void:
	monitoring = false
	monitorable = false


func enable(data: AttackData = null) -> void:
	if data:
		attack_data = data
	attack_instance_id += 1
	_elapsed = 0.0
	_last_hits.clear()
	_active = true
	set_deferred("monitoring", true)
	queue_redraw()


func disable() -> void:
	_active = false
	set_deferred("monitoring", false)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not _active or not monitoring:
		return
	_elapsed += delta
	# On itère les chevauchements plutôt que d'utiliser area_entered : ça couvre
	# aussi une cible déjà présente quand la hitbox s'active, et le multi-hit.
	for area in get_overlapping_areas():
		if area is Hurtbox:
			_try_hit(area as Hurtbox)


func _try_hit(hurtbox: Hurtbox) -> void:
	var id := hurtbox.get_instance_id()
	var interval: float = attack_data.hit_interval if attack_data else 0.0
	var last: float = _last_hits.get(id, -1.0)
	if interval <= 0.0:
		if _last_hits.has(id):
			return
	elif last >= 0.0 and _elapsed - last < interval:
		return
	_last_hits[id] = _elapsed

	var defender := hurtbox.get_defender()
	if defender == null or defender == attacker:
		return

	var result := HitResult.new(attacker, defender, attack_data)
	result.hit_position = hurtbox.global_position
	result.attack_instance_id = attack_instance_id
	var dx: float = hurtbox.global_position.x - global_position.x
	result.direction = signi(dx) if not is_zero_approx(dx) else 1

	hit_landed.emit(result)
	Combat.resolve(result)


func _draw() -> void:
	if not OS.is_debug_build():
		return
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or not (shape_node.shape is RectangleShape2D):
		return
	var size: Vector2 = (shape_node.shape as RectangleShape2D).size
	var rect := Rect2(shape_node.position - size * 0.5, size)
	var color := Color(1, 0.2, 0.2, 0.9) if _active else Color(1, 0.2, 0.2, 0.15)
	draw_rect(rect, color, false, 1.0)
