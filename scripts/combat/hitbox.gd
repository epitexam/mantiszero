class_name Hitbox
extends Node2D

# Requête synchrone sur les hurtbox passives, dans le tick physique.
# Chaque segment possède ses propres bornes et son groupe de contacts.
@export_flags_2d_physics var collision_mask_bits := 0
@export var attacker: Combatant
@export var real_time := false
## Éviter de balayer la salle en cas de téléportation.
@export var sweep_limit := 160.0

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
var _query := PhysicsShapeQueryParameters2D.new()
var _results := PhysicsIntersectShapeResult2D.new()


func _ready() -> void:
	# Résoudre après les déplacements et les entrées, avant la capture de N08.
	process_physics_priority = 100
	_query.shape = _shape
	_query.collide_with_areas = true
	_query.collide_with_bodies = false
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
	var dt := TimeDirector.real_delta(delta) if real_time else delta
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
		_active.append(frame)
		_scan(frame)
		if not _playing:
			return
	_last_index = index
	_previous = global_transform
	queue_redraw()


func _scan(frame: HitboxFrame) -> void:
	var pose := global_transform
	var delta_position := pose.origin - _previous.origin
	var sweep := _last_index >= frame.frame_start and delta_position.length_squared() <= sweep_limit * sweep_limit
	# Le centre suit le miroir du pivot. Le rectangle est symétrique.
	var center := pose * frame.rect.get_center()
	if pose.determinant() < 0:
		pose.x = -pose.x
	_query.motion = delta_position if sweep else Vector2.ZERO
	pose.origin = center - _query.motion
	_shape.size = frame.rect.size
	_query.transform = pose
	_query.collision_mask = collision_mask_bits
	var space := get_world_2d().direct_space_state
	if not space.intersect_shape_into(_query, _results):
		return
	# Agrandir seulement si la capacité est atteinte, puis réutiliser le tampon.
	while _results.get_intersection_count() == _results.max_intersections and _results.max_intersections < 1024:
		_results.max_intersections *= 2
		if not space.intersect_shape_into(_query, _results):
			return
	for i in _results.get_intersection_count():
		var hurtbox := _results.get_collider(i) as Hurtbox
		if hurtbox:
			_try_hit(hurtbox, frame)
			if not _playing:
				return


func _try_hit(hurtbox: Hurtbox, frame: HitboxFrame) -> void:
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
	groups[frame.hit_group] = true
	_hits[target_id] = groups
	var result := HitResult.new(defender)
	result.attacker = attacker
	result.hit_frame = frame
	result.direction = 1 if defender.global_position.x >= global_position.x else -1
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
