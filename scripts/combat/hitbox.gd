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
var _sweep := Sweep.new()
var _started := false


func _ready() -> void:
	DebugDraw.watch(self)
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
	var candidates: Array[Node]
	for frame in _data.hitbox_frames:
		if not frame or not frame.overlaps_scan(first, index):
			continue
		if not _started:
			_started = true
			became_active.emit()
		# Même ordre de résolution pour tous les segments de ce tick.
		if _active.is_empty():
			candidates = get_tree().get_nodes_in_group(GameGroups.COMBAT_HURTBOXES)
		_active.append(frame)
		_scan(frame, candidates)
		if not _playing:
			return
	_last_index = index
	_previous = global_transform
	queue_redraw()


func has_contact(defender: Combatant, group: int) -> bool:
	var id := defender.get_instance_id()
	return _hits.has(id) and _hits[id].has(group)


func _eligible(hurtbox: Hurtbox) -> bool:
	if not hurtbox or not hurtbox.can_process() or not hurtbox.monitorable or not (hurtbox.collision_layer & collision_mask_bits):
		return false
	var collider := hurtbox.collider
	return collider != null and not collider.disabled and collider.shape != null and hurtbox.get_world_2d() == get_world_2d()


# Le guide fournit son propre balayage. Aucune écriture dans la hitbox jouée.
func would_touch_at(probe: Sweep, hurtbox: Hurtbox, target_position: Vector2, travel: Vector2,
		dodge_origin := Vector2.INF) -> bool:
	if not _eligible(hurtbox):
		return false
	var defender := hurtbox.get_defender()
	if not defender or (_target_id and _playing and defender.get_instance_id() != _target_id):
		return false
	var target := hurtbox.collider.global_transform
	target.origin += target_position - defender.global_position
	if probe.touches(hurtbox.collider.shape, target, travel):
		return Combat.clear_path(self, probe.origin, target_position - probe.travel)
	if dodge_origin.is_finite() and probe.near(hurtbox.collider.shape, target, dodge_origin - target_position):
		return Combat.clear_path(self, probe.origin, dodge_origin)
	return false


func _scan(frame: HitboxFrame, candidates: Array[Node]) -> void:
	_sweep.prepare(frame, global_transform, _previous, _last_index, sweep_limit)
	for node in candidates:
		if not is_instance_valid(node):
			continue
		var hurtbox := node as Hurtbox
		if not _eligible(hurtbox):
			continue
		var collider := hurtbox.collider
		if _sweep.touches(collider.shape, collider.global_transform, hurtbox.displacement):
			_try_hit(hurtbox, frame, _sweep.origin, _sweep.travel)
		else:
			var player := hurtbox.get_defender() as Player
			if player and player.can_perfect_dodge() and player.state_machine.current_state.name == &"Dodge":
				var offset := player.dodge_origin - player.global_position
				if _sweep.near(collider.shape, collider.global_transform, offset):
					_try_hit(hurtbox, frame, _sweep.origin, -offset, true)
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
	var groups: Array[String] = []
	for frame in _active:
		groups.append("G%d" % frame.hit_group)
	return "%s F%d  %s" % [_data.display_name, maxi(_last_index, 0),
			" ".join(groups) if not groups.is_empty() else "INACTIVE"]


func is_active() -> bool:
	return not _active.is_empty()


# Calcul géométrique commun au combat et aux projections. Un balayage relatif
# n'est valide que sur deux ticks actifs consécutifs sans miroir ni téléportation.
class Sweep:
	var origin: Vector2
	var travel: Vector2
	var _shape := RectangleShape2D.new()
	var _pose: Transform2D
	var _center: Vector2
	var _source: Vector2
	var _delta: Vector2
	var _motion: Vector2
	var _limit_sq: float
	var _continuous: bool

	func prepare(frame: HitboxFrame, current: Transform2D, previous: Transform2D,
			last: int, limit: float) -> void:
		if _shape.size != frame.rect.size:
			_shape.size = frame.rect.size
		_pose = current
		_center = current * frame.rect.get_center()
		if _pose.determinant() < 0:
			_pose.x = -_pose.x
		_source = current.origin
		_delta = _source - previous.origin
		_limit_sq = limit * limit
		_continuous = last >= frame.frame_start and _delta.length_squared() <= _limit_sq and current.x.is_equal_approx(previous.x)

	func touches(shape: Shape2D, target: Transform2D, displacement: Vector2) -> bool:
		var sweep := _continuous and displacement.length_squared() <= _limit_sq
		_motion = _delta if sweep else Vector2.ZERO
		travel = displacement if sweep else Vector2.ZERO
		origin = _source - _motion
		_pose.origin = _center - _motion
		target.origin -= travel
		return _shape.collide_with_motion(_pose, _motion - travel, shape, target, Vector2.ZERO)

	func near(shape: Shape2D, target: Transform2D, offset: Vector2) -> bool:
		target.origin += offset
		return offset.length_squared() <= _limit_sq and _shape.collide_with_motion(
				_pose, _motion, shape, target, Vector2.ZERO)
