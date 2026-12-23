extends RefCounted

const Attack := preload("res://scripts/player/states/attack.gd")
const Dash := preload("res://scripts/player/states/dash.gd")
const Hurt := preload("res://scripts/player/states/hurt.gd")
const Slide := preload("res://scripts/player/states/slide.gd")
const Dodgeable := preload("res://scripts/player/dodgeable_state.gd")
const Dodge := preload("res://scripts/player/states/dodge.gd")

# Simulation locale dans le décor actuel. test_move ne déplace ni le corps,
# ni sa hurtbox. Les positions du joueur sont partagées entre tous les ennemis.
class Body:
	var position: Vector2
	var speed: Vector2
	var grounded: bool
	var _actor: CharacterBody2D
	var _collision: KinematicCollision2D

	func _init(actor: CharacterBody2D) -> void:
		_actor = actor
		position = actor.global_position
		speed = actor.velocity
		grounded = actor.is_on_floor()

	func advance(dt: float) -> void:
		# Sur un sol immobile, la gravité est annulée à chaque tick.
		if grounded and speed.x == 0.0 and speed.y >= 0.0:
			speed.y = 0.0
			return
		if not _collision:
			_collision = KinematicCollision2D.new()
		grounded = false
		var motion := speed * dt
		var pose := _actor.global_transform
		for slide in _actor.max_slides:
			pose.origin = position
			if not _actor.test_move(pose, motion, _collision, _actor.safe_margin):
				position += motion
				break
			position += _collision.get_travel()
			var normal := _collision.get_normal()
			if normal.dot(_actor.up_direction) >= cos(_actor.floor_max_angle):
				grounded = true
			speed = speed.slide(normal)
			motion = _collision.get_remainder().slide(normal)
			if motion.is_zero_approx():
				break


var probe := Hitbox.Sweep.new()
var player: Player
var dodge_origin := Vector2.INF
var _body: Body
var _positions: Array[Vector2] = []
var _axis: float
var _down: bool
var _step := 1.0 / Engine.physics_ticks_per_second
var _mode: StringName
var _elapsed := 0.0
var _remaining := 0.0
var _motion_index := 0
var _direction := 0
var _braking := false
var _start_dodge: bool
var _timing := Dodgeable.Timing.BEFORE_MOVE
var _attack: Attack
var _stopped := false


func _init(actor: Player, start_dodge := false) -> void:
	player = actor
	_axis = actor.input_buffer.horizontal
	_down = actor.input_buffer.down
	_body = Body.new(player)
	_positions.append(_body.position)
	_start_dodge = start_dodge
	var state := player.state_machine.current_state
	_mode = state.name if state else &""
	if state is Dodgeable:
		_timing = (state as Dodgeable).dodge_timing()
	if state is Dash:
		_remaining = (state as Dash).remaining
	elif state is Slide:
		_remaining = (state as Slide).remaining
	elif state is Hurt:
		_remaining = (state as Hurt).remaining
	elif state is Attack:
		_attack = state as Attack
		_elapsed = _attack.elapsed
		_motion_index = _attack.motion_index
	elif state is Dodge:
		var dodge := state as Dodge
		_elapsed = dodge.elapsed
		_direction = dodge.direction
		_braking = dodge.braking
		dodge_origin = player.dodge_origin


func at(tick: int) -> Vector2:
	while _positions.size() <= tick:
		# La trajectoire reste constante après l'arrêt. Garder les anciennes
		# positions accessibles pour les autres ennemis et leur balayage.
		if _stopped:
			return _body.position
		if _start_dodge:
			# Ces états traitent le cancel après leur mouvement du tick.
			if _timing == Dodgeable.Timing.AFTER_MOVE:
				_advance()
			elif _timing == Dodgeable.Timing.AFTER_GRAVITY:
				_gravity()
			_start_dodge = false
			_direction = int(signf(_axis)) if _axis != 0.0 else -player.facing.direction
			_mode = &"Dodge"
			_elapsed = 0.0
			dodge_origin = _body.position
			if not _body.grounded:
				_body.speed.y = minf(_body.speed.y, 0)
		elif _axis == 0.0 and _body.grounded and _body.speed.x == 0.0 and _body.speed.y >= 0.0 \
				and _mode in [&"Idle", &"Run", &"Move", &"Guard", &"Crouch"]:
			_stopped = true
			return _body.position
		else:
			_advance()
		_positions.append(_body.position)
	return _positions[tick]


func _gravity() -> void:
	_body.speed.y = player.body_movement.vertical_speed(_body.speed.y, _down, _step)


func _advance() -> void:
	var tuning := player.movement
	_elapsed += _step
	match _mode:
		&"Dash", &"AirDash", &"Slide", &"Hurt":
			_remaining -= _step
			if _mode == &"Hurt":
				_body.speed.x = PlayerLocomotion.hurt_friction(_body.speed.x, _step, tuning)
			elif _mode == &"Slide":
				_body.speed.x = PlayerLocomotion.slide_speed(player.facing.direction, tuning)
			else:
				_body.speed = PlayerLocomotion.dash_velocity(player.facing.direction, tuning)
			if _mode in [&"Dash", &"AirDash"]:
				_body.speed.y = 0.0
			else:
				_gravity()
			if _remaining <= 0.0:
				_mode = &"Move"
		&"Dodge":
			var time := _elapsed - _step
			if PlayerLocomotion.dodge_braking(tuning, time, _axis, _direction):
				_braking = true
			_body.speed.x = _direction * Dodge.speed_at(tuning, time, _step, _braking)
			_gravity()
		&"Crouch":
			_body.speed.x = PlayerLocomotion.crouch_speed(_body.speed.x, _axis, _step, tuning)
			_gravity()
		_:
			if _mode == &"Attack":
				while _attack.motion_due(_motion_index, _elapsed):
					_body.speed = _attack.motion_velocity(_body.speed, _motion_index)
					_motion_index += 1
				if _elapsed + 0.000001 >= _attack.attack_data.duration:
					_mode = &"Move"
			if player.wall_lock_timer <= _positions.size() * _step:
				var axis := 0.0 if _mode == &"Guard" else _axis
				_body.speed.x = player.body_movement.horizontal_speed(_body.speed.x, axis, _body.grounded, _step)
			_gravity()
			if _mode in [&"Jump", &"DoubleJump", &"WallJump"] and _body.speed.y >= 0.0:
				_mode = &"Fall"
				return
			if _mode == &"Fall" and _body.grounded:
				_mode = &"Move"
				return
			if _mode == &"WallSlide":
				_body.speed.y = PlayerLocomotion.wall_slide_clamp(_body.speed.y, tuning)
	_body.advance(_step)
	if _mode == &"Dodge":
		if PlayerLocomotion.dodge_recovered(tuning, _elapsed, _body.grounded) and _axis != 0.0:
			_mode = &"Move"
			_body.speed.x = _axis * tuning.max_speed
		elif PlayerLocomotion.dodge_finished(tuning, _elapsed):
			_mode = &"Move"
