extends RefCounted

const Attack := preload("res://scripts/player/states/attack.gd")
const Dash := preload("res://scripts/player/states/dash.gd")
const Hurt := preload("res://scripts/player/states/hurt.gd")
const Slide := preload("res://scripts/player/states/slide.gd")
const Dodgeable := preload("res://scripts/player/dodgeable_state.gd")
const Dodge := preload("res://scripts/player/states/dodge.gd")
const Idle := preload("res://scripts/player/states/idle.gd")
const Jump := preload("res://scripts/player/states/jump.gd")
const Fall := preload("res://scripts/player/states/fall.gd")
const WallSlide := preload("res://scripts/player/states/wall_slide.gd")
const Guard := preload("res://scripts/player/states/guard.gd")
const Crouch := preload("res://scripts/player/states/crouch.gd")
const WallContact := preload("res://scripts/player/wall_contact_state.gd")

enum Mode {
	NONE,
	MOVE,
	GUARD,
	CROUCH,
	DASH,
	SLIDE,
	HURT,
	DODGE,
	ATTACK,
	JUMP,
	FALL,
	WALL_SLIDE,
}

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
var _mode: Mode
var _elapsed := 0.0
var _remaining := 0.0
var _motion_index := 0
var _direction := 0
var _braking := false
var _start_dodge: bool
var _timing := Dodgeable.Timing.BEFORE_MOVE
var _attack: Attack
var _wall_lock_timer := 0.0
var _stopped := false


func _init(actor: Player, start_dodge := false) -> void:
	player = actor
	_axis = actor.input_buffer.horizontal
	_down = actor.input_buffer.down
	_wall_lock_timer = actor.wall_lock_timer
	_body = Body.new(player)
	_positions.append(_body.position)
	_start_dodge = start_dodge
	var state := player.state_machine.current_state
	_mode = _mode_for(state)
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


func _mode_for(state: State) -> Mode:
	if state == null:
		return Mode.NONE
	if state is Attack:
		return Mode.ATTACK
	if state is Dodge:
		return Mode.DODGE
	if state is Slide:
		return Mode.SLIDE
	if state is Hurt:
		return Mode.HURT
	if state is Dash:
		return Mode.DASH
	if state is Jump:
		return Mode.JUMP
	if state is Fall:
		return Mode.FALL
	if state is WallSlide:
		return Mode.WALL_SLIDE
	if state is Guard:
		return Mode.GUARD
	if state is Crouch:
		return Mode.CROUCH
	if state is Idle:
		return Mode.MOVE
	return Mode.NONE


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
			_direction = Dodge.start_direction(_axis, player.facing.direction)
			_mode = Mode.DODGE
			_elapsed = 0.0
			dodge_origin = _body.position
			_body.speed.y = PlayerLocomotion.dodge_entry_speed_y(_body.speed.y, _body.grounded)
		elif _axis == 0.0 and _body.grounded and _body.speed.x == 0.0 and _body.speed.y >= 0.0 \
				and _mode in [Mode.MOVE, Mode.GUARD, Mode.CROUCH]:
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
		Mode.DASH, Mode.SLIDE, Mode.HURT:
			_remaining -= _step
			if _mode == Mode.HURT:
				_body.speed.x = PlayerLocomotion.hurt_friction(_body.speed.x, _step, tuning)
			elif _mode == Mode.SLIDE:
				_body.speed.x = PlayerLocomotion.slide_speed(player.facing.direction, tuning)
			else:
				_body.speed = PlayerLocomotion.dash_velocity(player.facing.direction, tuning)
			if _mode == Mode.DASH:
				_body.speed.y = 0.0
			else:
				_gravity()
			if _remaining <= 0.0:
				_mode = Mode.MOVE
		Mode.DODGE:
			var time := _elapsed - _step
			if PlayerLocomotion.dodge_braking(tuning, time, _axis, _direction):
				_braking = true
			_body.speed.x = _direction * Dodge.speed_at(tuning, time, _step, _braking)
			_gravity()
		Mode.CROUCH:
			_body.speed.x = PlayerLocomotion.crouch_speed(_body.speed.x, _axis, _step, tuning)
			_gravity()
		_:
			if _mode == Mode.ATTACK:
				while _attack.motion_due(_motion_index, _elapsed):
					_body.speed = _attack.motion_velocity(_body.speed, _motion_index)
					_motion_index += 1
				if _attack.duration_reached(_elapsed):
					_mode = Mode.MOVE
			if not WallContact.locked_at(_wall_lock_timer, _positions.size() * _step):
				var axis := 0.0 if _mode == Mode.GUARD else _axis
				_body.speed.x = player.body_movement.horizontal_speed(_body.speed.x, axis, _body.grounded, _step)
			_gravity()
			if _mode == Mode.JUMP and _body.speed.y >= 0.0:
				_mode = Mode.FALL
				return
			if _mode == Mode.FALL and _body.grounded:
				_mode = Mode.MOVE
				return
			if _mode == Mode.WALL_SLIDE:
				_body.speed.y = PlayerLocomotion.wall_slide_clamp(_body.speed.y, tuning)
	_body.advance(_step)
	if _mode == Mode.DODGE:
		if PlayerLocomotion.dodge_recovered(tuning, _elapsed, _body.grounded) and _axis != 0.0:
			_mode = Mode.MOVE
			_body.speed.x = _axis * tuning.max_speed
		elif PlayerLocomotion.dodge_finished(tuning, _elapsed):
			_mode = Mode.MOVE
