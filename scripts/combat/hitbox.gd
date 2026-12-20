class_name Hitbox
extends Node2D

# Gestionnaire de hitbox frame par frame.
# Lit AttackData.hitbox_frames, active un pool d'Area2D (une par segment
# simultané) et applique l'AABB de chaque segment actif.
# Chaque segment a son groupe : une cible ne peut être touchée qu'une fois
# par groupe et par swing.

## Emplacement du pool : une Area2D avec son AABB.
class Slot:
	var area: Area2D
	var shape_node: CollisionShape2D
	var shape: RectangleShape2D
	var frame: HitboxFrame

@export var attacker: Combatant
@export var collision_layer_bits := 0
@export var collision_mask_bits := 0
@export var slot_count := 2
## true = la timeline tourne en temps réel, insensible au bullet time
## (les hitboxes appartenant au joueur, qui n'est jamais ralenti).
@export var real_time := false

var _data: AttackData
var _elapsed_frames := 0.0
var _end_frame := 0
var _playing := false
var _hits: Dictionary[int, Dictionary] = {}
var _slots: Array[Slot] = []
var _active: Array[HitboxFrame] = []
var _overflow_warned := false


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
	_elapsed_frames = 0.0
	_hits.clear()
	_active.clear()
	_overflow_warned = false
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
	if TimeDirector.hitstop_active:
		return
	if not _playing or _data == null:
		return
	_elapsed_frames += (TimeDirector.real_delta(delta) if real_time else delta) * 60.0
	var index := int(_elapsed_frames)
	_collect_active(index)
	_update_slots()
	_scan()
	if index > _end_frame:
		stop()


# Remplit le buffer réutilisé _active (zéro allocation par frame).
func _collect_active(index: int) -> void:
	_active.clear()
	for entry in _data.hitbox_frames:
		var frame := entry as HitboxFrame
		if frame and index >= frame.frame_start and index <= frame.frame_end:
			_active.append(frame)


# Un slot par segment actif, par index (O(n), ordre stable des frames).
func _update_slots() -> void:
	if _active.size() > _slots.size() and not _overflow_warned:
		_overflow_warned = true
		push_warning("Hitbox : %d segments simultanés pour %d slots" % [_active.size(), _slots.size()])
	for i in _slots.size():
		var frame: HitboxFrame = _active[i] if i < _active.size() else null
		if _slots[i].frame != frame:
			_set_slot_frame(_slots[i], frame)


func _set_slot_frame(slot: Slot, frame: HitboxFrame) -> void:
	slot.frame = frame
	if frame == null:
		slot.area.set_deferred("monitoring", false)
		queue_redraw()
		return
	slot.shape.set_deferred("size", frame.rect.size)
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
	var defender := hurtbox.get_defender()
	if defender == null or defender == attacker:
		return

	var target_id := hurtbox.get_instance_id()
	var groups: Dictionary = _hits.get(target_id, {})
	if groups.has(frame.hit_group):
		if Debug.recording:
			Debug.history.contact(attacker, defender, frame, "DUPLICATE")
		return
	groups[frame.hit_group] = true
	_hits[target_id] = groups

	var result := HitResult.new(defender)
	result.attacker = attacker
	result.hit_frame = frame
	var dx: float = hurtbox.global_position.x - global_position.x
	result.direction = int(signf(dx)) if not is_zero_approx(dx) else 1

	Combat.resolve(result)


func _draw() -> void:
	for slot in _slots:
		if slot.frame != null:
			DebugDraw.rect(self, slot.frame.rect, Color(1, 0.2, 0.2, 0.9))


func debug_window() -> String:
	if not _playing:
		return "-"
	var groups := PackedStringArray()
	for slot in _slots:
		if slot.frame != null:
			groups.append("G%d" % slot.frame.hit_group)
	return "%s F%d  %s" % [_data.display_name, int(_elapsed_frames),
			" ".join(groups) if not groups.is_empty() else "INACTIVE"]
