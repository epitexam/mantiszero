class_name Hitbox
extends Node2D

# Gestionnaire de hitbox frame par frame.
# Lit AttackData.hitbox_frames, active un pool d'Area2D (une par segment
# simultané) et applique l'AABB de chaque segment actif.
# Chaque segment a son groupe : une cible ne peut être touchée qu'une fois
# par groupe et par swing.

signal hit_landed(result: HitResult)

## Emplacement du pool : une Area2D avec son AABB et le segment en cours.
class Slot:
	var area: Area2D
	var shape_node: CollisionShape2D
	var shape: RectangleShape2D
	var frame: HitboxFrame

@export var attacker: Node
@export var collision_layer_bits := 0
@export var collision_mask_bits := 0
@export var slot_count := 2
## true = la timeline tourne en temps réel, insensible au bullet time
## (les hitboxes appartenant au joueur, qui n'est jamais ralenti).
@export var real_time := false

var attack_instance_id := 0

var _data: AttackData
var _elapsed_frames := 0.0
var _end_frame := 0
var _playing := false
var _hits: Dictionary[String, bool] = {}
var _slots: Array[Slot] = []


func _ready() -> void:
	for i in slot_count:
		_slots.append(_create_slot())


func _create_slot() -> Slot:
	var slot := Slot.new()
	slot.area = Area2D.new()
	slot.area.collision_layer = collision_layer_bits
	slot.area.collision_mask = collision_mask_bits
	slot.area.monitoring = false
	slot.area.monitorable = false
	slot.shape_node = CollisionShape2D.new()
	slot.shape = RectangleShape2D.new()
	slot.shape_node.shape = slot.shape
	slot.area.add_child(slot.shape_node)
	add_child(slot.area)
	return slot


func play(data: AttackData) -> void:
	if data == null:
		return
	_data = data
	attack_instance_id += 1
	_elapsed_frames = 0.0
	_hits.clear()
	_end_frame = 0
	for entry in data.hitbox_frames:
		var frame := entry as HitboxFrame
		if frame:
			_end_frame = maxi(_end_frame, frame.frame_end)
	_playing = true
	queue_redraw()


func stop() -> void:
	_playing = false
	_data = null
	for slot in _slots:
		_set_slot_frame(slot, null)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not _playing or _data == null:
		return
	_elapsed_frames += (TimeDirector.real_delta(delta) if real_time else delta) * 60.0
	var index := int(_elapsed_frames)
	_update_slots(_active_frames(index))
	_scan()
	if index > _end_frame:
		stop()


func _active_frames(index: int) -> Array[HitboxFrame]:
	var active: Array[HitboxFrame] = []
	for entry in _data.hitbox_frames:
		var frame := entry as HitboxFrame
		if frame and index >= frame.frame_start and index <= frame.frame_end:
			active.append(frame)
	return active


func _update_slots(active: Array[HitboxFrame]) -> void:
	for slot in _slots:
		if slot.frame != null and not active.has(slot.frame):
			_set_slot_frame(slot, null)
	for frame in active:
		if _slot_for(frame) != null:
			continue
		var free := _free_slot()
		if free != null:
			_set_slot_frame(free, frame)


func _slot_for(frame: HitboxFrame) -> Slot:
	for slot in _slots:
		if slot.frame == frame:
			return slot
	return null


func _free_slot() -> Slot:
	for slot in _slots:
		if slot.frame == null:
			return slot
	return null


func _set_slot_frame(slot: Slot, frame: HitboxFrame) -> void:
	slot.frame = frame
	if frame == null:
		slot.area.set_deferred("monitoring", false)
		queue_redraw()
		return
	slot.shape.size = frame.rect.size
	slot.shape_node.position = frame.rect.position + frame.rect.size * 0.5
	slot.area.set_deferred("monitoring", true)
	queue_redraw()


func _scan() -> void:
	for slot in _slots:
		if slot.frame == null or not slot.area.monitoring:
			continue
		for overlapping in slot.area.get_overlapping_areas():
			if overlapping is Hurtbox:
				_try_hit(overlapping as Hurtbox, slot.frame)


func _try_hit(hurtbox: Hurtbox, frame: HitboxFrame) -> void:
	var defender := hurtbox.get_defender() as Combatant
	if defender == null or defender == attacker:
		return
	var key := "%d:%d" % [hurtbox.get_instance_id(), frame.hit_group]
	if _hits.has(key):
		return
	_hits[key] = true

	var result := HitResult.new(attacker, defender)
	result.hit_frame = frame
	var dx: float = hurtbox.global_position.x - global_position.x
	result.direction = int(signf(dx)) if not is_zero_approx(dx) else 1

	hit_landed.emit(result)
	Combat.resolve(result)


func _draw() -> void:
	for slot in _slots:
		if slot.frame != null:
			DebugDraw.rect(self, slot.frame.rect, Color(1, 0.2, 0.2, 0.9))
