class_name Hitbox
extends Node2D

# Gestionnaire de hitbox frame par frame.
# Lit AttackData.hitbox_frames, active un pool d'Area2D (une par segment
# simultané) et applique l'AABB de chaque segment actif.
# Chaque segment a son groupe : une cible ne peut être touchée qu'une fois
# par groupe et par swing.

signal hit_landed(result: HitResult)

@export var attacker: Node
@export var collision_layer_bits := 0
@export var collision_mask_bits := 0
@export var slot_count := 2

## Multiplicateur d'horloge de la timeline (ex. Witch Time sur un ennemi).
@export var speed_scale := 1.0

var attack_instance_id := 0

var _data: AttackData
var _elapsed_frames := 0.0
var _end_frame := 0
var _playing := false
var _hits: Dictionary = {}
var _slots: Array[Dictionary] = []


func _ready() -> void:
	for i in slot_count:
		_slots.append(_create_slot())


func _create_slot() -> Dictionary:
	var area := Area2D.new()
	area.collision_layer = collision_layer_bits
	area.collision_mask = collision_mask_bits
	area.monitoring = false
	area.monitorable = false
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape_node.shape = shape
	area.add_child(shape_node)
	add_child(area)
	return {"area": area, "shape_node": shape_node, "shape": shape, "frame": null}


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
	_elapsed_frames += delta * 60.0 * speed_scale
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
		var free_index := _free_slot_index()
		if free_index >= 0:
			_set_slot_frame(_slots[free_index], frame)


func _slot_for(frame: HitboxFrame) -> Variant:
	for slot in _slots:
		if slot.frame == frame:
			return slot
	return null


func _free_slot_index() -> int:
	for i in _slots.size():
		if _slots[i].frame == null:
			return i
	return -1


func _set_slot_frame(slot: Dictionary, frame: HitboxFrame) -> void:
	slot.frame = frame
	var area: Area2D = slot.area
	if frame == null:
		area.set_deferred("monitoring", false)
		queue_redraw()
		return
	var shape: RectangleShape2D = slot.shape
	shape.size = frame.rect.size
	(slot.shape_node as CollisionShape2D).position = frame.rect.position + frame.rect.size * 0.5
	area.set_deferred("monitoring", true)
	queue_redraw()


func _scan() -> void:
	for slot in _slots:
		var frame: HitboxFrame = slot.frame
		var area: Area2D = slot.area
		if frame == null or not area.monitoring:
			continue
		for overlapping in area.get_overlapping_areas():
			if overlapping is Hurtbox:
				_try_hit(overlapping as Hurtbox, frame)


func _try_hit(hurtbox: Hurtbox, frame: HitboxFrame) -> void:
	var defender := hurtbox.get_defender()
	if defender == null or defender == attacker:
		return
	var key := "%d:%d" % [hurtbox.get_instance_id(), frame.hit_group]
	if _hits.has(key):
		return
	_hits[key] = true

	var result := HitResult.new(attacker, defender, _data)
	result.hit_frame = frame
	result.hit_position = hurtbox.global_position
	result.attack_instance_id = attack_instance_id
	var dx: float = hurtbox.global_position.x - global_position.x
	result.direction = signi(dx) if not is_zero_approx(dx) else 1

	hit_landed.emit(result)
	Combat.resolve(result)


func _draw() -> void:
	if not OS.is_debug_build():
		return
	for slot in _slots:
		var frame: HitboxFrame = slot.frame
		if frame != null:
			draw_rect(frame.rect, Color(1, 0.2, 0.2, 0.9), false, 1.0)
