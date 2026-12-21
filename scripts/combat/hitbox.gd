class_name Hitbox
extends Node2D

# Requête synchrone sur les hurtbox passives, dans le tick physique.
# Chaque segment possède ses propres bornes et son groupe de contacts.
signal became_active

@export_flags_2d_physics var collision_mask_bits := 0
@export var attacker: Combatant
@export var real_time := false
## Éviter de balayer la salle en cas de téléportation.
@export var sweep_limit := 160.0

var playing: bool:
	get:
		return _playing
var last_frame: int:
	get:
		return _last_index
var elapsed_frames: float:
	get:
		return _elapsed_frames

var _data: AttackData
var _elapsed_frames := 0.0
var _end_frame := 0
var _playing := false
var _target_id := 0
var _hits: Dictionary[int, Dictionary] = {}
var _active: Array[HitboxFrame] = []
var _previous := Transform2D.IDENTITY
var _last_index := -1
var _shape := RectangleShape2D.new()
var _started := false


func _ready() -> void:
	# Résoudre après les déplacements et les entrées, avant la capture de N08.
	process_physics_priority = 100

	set_physics_process(false)


func play(data: AttackData, target: Combatant = null) -> void:
	stop()
	if data == null or data.hitbox_frames.is_empty():
		return
	_target_id = target.get_instance_id() if target else 0
	_data = data
	_last_index = -1
	_elapsed_frames = 0.0
	_end_frame = 0
	_previous = global_transform
	_hits.clear()
	for frame in data.hitbox_frames:
		if frame:
			_end_frame = maxi(_end_frame, frame.frame_end)
	_started = false
	_playing = true
	set_physics_process(true)


func stop() -> void:
	_playing = false
	_data = null
	_active.clear()
	set_physics_process(false)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if TimeDirector.hitstop_active or not _playing:
		return
	var dt := TimeDirector.real_delta(delta) if real_time else TimeDirector.world_delta()
	var index := floori(_elapsed_frames + 0.00001)
	_elapsed_frames += dt * 60.0
	var first := mini(index, _last_index + 1)
	if first > _end_frame:
		stop()
		return
	_active.clear()
	for frame in _data.hitbox_frames:
		if not frame or frame.frame_start > index or frame.frame_end < first:
			continue
		if frame.frame_end < frame.frame_start or not frame.rect.has_area():
			continue
		if not _started:
			_started = true
			became_active.emit()
		_active.append(frame)
		_scan(frame)
		if not _playing:
			return
	_last_index = index
	_previous = global_transform
	queue_redraw()


func _frame_pose(frame: HitboxFrame) -> Transform2D:
	# Le centre suit le miroir du pivot. Le rectangle est symétrique.
	var pose := global_transform
	pose.origin = pose * frame.rect.get_center()
	if pose.determinant() < 0:
		pose.x = -pose.x
	return pose


func _eligible(hurtbox: Hurtbox) -> bool:
	if not hurtbox or not hurtbox.can_process() or not hurtbox.monitorable or not (hurtbox.collision_layer & collision_mask_bits):
		return false
	var collider := hurtbox.collider
	return collider != null and not collider.disabled and collider.shape != null and hurtbox.get_world_2d() == get_world_2d()


# Prévision à positions constantes, sans enregistrer de contact ni jouer le coup.
func would_touch(frame: HitboxFrame, hurtbox: Hurtbox) -> bool:
	if not frame.rect.has_area() or not _eligible(hurtbox):
		return false
	var collider := hurtbox.collider
	_shape.size = frame.rect.size
	return _shape.collide_with_motion(_frame_pose(frame), Vector2.ZERO, collider.shape, collider.global_transform, Vector2.ZERO)


func _scan(frame: HitboxFrame) -> void:
	var pose := _frame_pose(frame)
	var center := pose.origin
	var delta_position := global_position - _previous.origin
	var sweep := _last_index >= frame.frame_start and delta_position.length_squared() <= sweep_limit * sweep_limit
	sweep = sweep and global_transform.x.is_equal_approx(_previous.x)
	_shape.size = frame.rect.size
	# Un test relatif par hurtbox, y compris si elle est déjà sortie du volume.
	for node in get_tree().get_nodes_in_group(&"combat_hurtboxes"):
		var hurtbox := node as Hurtbox
		if not _eligible(hurtbox):
			continue
		var collider := hurtbox.collider
		var continuous := sweep and hurtbox.displacement.length_squared() <= sweep_limit * sweep_limit
		var motion := delta_position if continuous else Vector2.ZERO
		var travel := hurtbox.displacement if continuous else Vector2.ZERO
		pose.origin = center - motion
		var target := collider.global_transform
		target.origin -= travel
		if _shape.collide_with_motion(pose, motion - travel, collider.shape, target, Vector2.ZERO):
			_try_hit(hurtbox, frame, global_position - motion, travel)
		else:
			var player := hurtbox.get_defender() as Player
			if player and player.can_perfect_dodge() and player.state_machine.current_state.name == &"Dodge":
				var offset := player.dodge_origin - player.global_position
				target = collider.global_transform
				target.origin += offset
				if offset.length_squared() <= sweep_limit * sweep_limit and _shape.collide_with_motion(
						pose, motion, collider.shape, target, Vector2.ZERO):
					_try_hit(hurtbox, frame, global_position - motion, -offset, true)
		if not _playing:
			return


func _try_hit(hurtbox: Hurtbox, frame: HitboxFrame, origin: Vector2, travel: Vector2, near := false) -> void:
	var defender := hurtbox.get_defender()
	if not is_instance_valid(defender) or defender == attacker or defender.is_queued_for_deletion():
		return
	var target_id := defender.get_instance_id()
	if _target_id and target_id != _target_id:
		return
	var groups: Dictionary = _hits.get(target_id, {})
	if groups.has(frame.hit_group):
		if Debug.recording:
			Debug.history.contact(attacker, defender, frame, "DUPLICATE")
		return
	var previous_target := defender.global_position - travel
	if not Combat.clear_path(self, origin, previous_target):
		return
	groups[frame.hit_group] = true
	_hits[target_id] = groups
	var result := HitResult.new(defender)
	result.attacker = attacker
	result.hit_frame = frame
	result.near_miss = near
	result.direction = 1 if previous_target.x >= origin.x else -1
	Combat.resolve(result)


func _draw() -> void:
	for frame in _active:
		DebugDraw.rect(self, frame.rect, Color(1, 0.2, 0.2, 0.9))


func debug_window() -> String:
	if not _playing:
		return "-"
	var groups := PackedStringArray()
	for frame in _active:
		groups.append("G%d" % frame.hit_group)
	return "%s F%d  %s" % [_data.display_name, maxi(_last_index, 0),
			" ".join(groups) if not groups.is_empty() else "INACTIVE"]


func is_active() -> bool:
	return not _active.is_empty()
