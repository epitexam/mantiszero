extends "res://scripts/player/dodgeable_state.gd"

# Attaque de base. La chaîne de combo vit dans AttackData.next_attack et
# survit aux cancel dash/dodge (dodge offset).
# La timeline de hitbox (HitboxFrame) est jouée par AttackHitbox, et la
# timeline de mouvement (MotionFrame) est appliquée ici.

enum Cancel { JUMP = 1, GUARD = 2, DODGE = 4, DASH = 8, LIGHT = 16, HEAVY = 32 }

const DEFENSIVE := {&"jump": Cancel.JUMP, &"guard": Cancel.GUARD, &"dodge": Cancel.DODGE, &"dash": Cancel.DASH}

var attack_data: AttackData:
	get:
		return _data
var elapsed: float:
	get:
		return _elapsed

# La prévision conserve son propre curseur et laisse le mouvement réel intact.
var motion_index: int:
	get:
		return _motion_index

var _data: AttackData
var _elapsed := 0.0
var _riposte_boost := 0.0
var _motion_index := 0


func enter(msg: Dictionary = {}) -> void:
	var player := actor as Player
	_riposte_boost = 0.0
	var data: AttackData = msg.get("data")
	if player.flow.is_finisher(data) and is_instance_valid(player.flow.finisher_target):
		player.facing.face_toward(player.flow.finisher_target.global_position.x)
	elif data == CombatFlow.COUNTER:
		var _target := player.facing.face_nearest(&"enemy", player.auto_face_range)
	elif not data and player.riposte_left > 0.0 and player.riposte_attack:
		player.riposte_left = 0.0
		data = player.riposte_attack
		_aim_riposte(player)
		player.riposte_target = null
	else:
		if not data and player.combo.offset_ready:
			data = player.combo.resume(player.first_attack)
		_auto_face(player)
	# Couper la dérive de sortie quand le coup repart vers la cible dépassée.
	if is_instance_valid(player.crossed_enemy) and player.velocity.x * player.facing.direction < 0:
		player.velocity.x = 0
	player.crossed_enemy = null
	player.facing.locked = true
	_start_attack(data)


# Conserver l'impulsion de base à courte portée. Le supplément passe par
# move_and_slide, sans téléportation ni modification de la ressource partagée.
func _aim_riposte(player: Player) -> void:
	var target := player.riposte_target
	if is_instance_valid(target) and not target.is_queued_for_deletion() and target.health.current > 0:
		var offset := target.global_position - player.global_position
		if absf(offset.y) <= 56 and absf(offset.x) <= player.movement.riposte_range and Combat.clear_path(
				player, player.global_position, target.global_position):
			player.facing.face_toward(target.global_position.x)
			# Sept ticks de mouvement avant la fin du dernier segment actif.
			_riposte_boost = clampf((absf(offset.x) - 104.0) * 60.0 / 7.0, 0.0, player.movement.riposte_boost)
			return
	if not player.face_crossed_enemy() and not player.facing.face_nearest(&"enemy", player.auto_face_range):
		_auto_face(player)


# Priorité : input pressé > ennemi le plus proche > facing courant.
func _auto_face(player: Player) -> void:
	if player.face_crossed_enemy():
		return
	var axis := player.input_buffer.horizontal
	if not is_zero_approx(axis):
		player.facing.set_direction(int(signf(axis)))
		return
	var _target := player.facing.face_nearest(&"enemy", player.auto_face_range)


func exit() -> void:
	var player := actor as Player
	player.facing.locked = false
	player.attack_hitbox.stop()
	player.flow.end_move()
	player.flow.finisher_target = null


func _start_attack(data: AttackData) -> void:
	var player := actor as Player
	_data = data if data != null else player.first_attack
	_elapsed = 0.0
	_motion_index = 0
	player.flow.begin_move(_data)
	# La riposte intercale un coup sans écraser la suite de la chaîne gagnée.
	var continuation: AttackData
	if _data == player.riposte_attack and player.combo.offset_ready and player.combo.attack != CombatFlow.AIR:
		continuation = player.combo.resume(_data.next_attack)
	player.combo.register(_data, continuation)
	player.fx.punch_visual()
	player.velocity.x *= 0.4
	var locked_target := player.flow.finisher_target if player.flow.is_finisher(_data) else null
	player.attack_hitbox.play(_data, locked_target)


func motion_velocity(speed: Vector2, index: int) -> Vector2:
	var player := actor as Player
	var motion := _data.motion_frames[index] as MotionFrame
	var impulse := motion.velocity
	if _data == player.riposte_attack and index == 0:
		impulse.x += _riposte_boost
	impulse.x *= player.facing.direction
	return impulse if motion.replace else speed + impulse


func motion_due(index: int, elapsed_time: float) -> bool:
	var frames := _data.motion_frames
	return index < frames.size() and frames[index] != null and elapsed_time * 60.0 >= frames[index].frame


func dodge_timing() -> Timing:
	return Timing.AFTER_MOVE


func physics_update(delta: float) -> void:
	var player := actor as Player
	_elapsed += TimeDirector.real_delta(delta)
	while motion_due(_motion_index, _elapsed):
		player.velocity = motion_velocity(player.velocity, _motion_index)
		_motion_index += 1
	player.body_movement.apply_gravity(delta, player.input_buffer.down)
	player.apply_horizontal(delta)
	player.body_movement.move()

	var options := _cancels(player)
	for action: StringName in DEFENSIVE:
		if options & DEFENSIVE[action] and player.input_buffer.consume(action):
			state_machine.transition_to(action)
			return
	if options & Cancel.HEAVY and player.input_buffer.consume("heavy"):
		var next := player.flow.heavy_move(player, _data.heavy_followup)
		if player.flow.is_finisher(next):
			var dx := player.flow.finisher_target.global_position.x - player.global_position.x
			player.facing.set_direction(int(signf(dx)))
		_start_attack(next)
		return
	if options & Cancel.LIGHT and player.input_buffer.consume("attack"):
		_start_attack(player.combo.followup)
		return
	if duration_reached(_elapsed):
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")


func duration_reached(elapsed_time: float) -> bool:
	return elapsed_time + 0.000001 >= _data.duration


func allows_dodge_after(step: float) -> bool:
	return allows_dodge(floori((_elapsed + step) * 60.0 + 0.00001))


func allows_dodge(frame: int) -> bool:
	return _data.dodge_cancelable and _data.in_window(_data.dodge_frames, frame)


func _cancels(player: Player) -> int:
	var confirmed := player.flow.confirm_left > 0
	var frame := floori(_elapsed * 60.0 + 0.00001)
	var flags := 0
	if player.can_dodge() and allows_dodge(frame):
		flags |= Cancel.DODGE
	if player.is_on_floor():
		if confirmed and _data.launch_cancel:
			flags |= Cancel.JUMP
		if confirmed and player.flow.guard > 0:
			flags |= Cancel.GUARD
		if _data.dash_cancelable and player.can_dash() and _data.in_window(_data.dash_frames, frame):
			flags |= Cancel.DASH
	if confirmed or _elapsed + 0.000001 >= _data.cancel_window:
		var air := _data == CombatFlow.AIR or _data == CombatFlow.AIR.next_attack
		if not air or (not player.is_on_floor() and player.flow.air_left > 0):
			if _data.heavy_followup:
				flags |= Cancel.HEAVY
			if player.combo.followup:
				flags |= Cancel.LIGHT
	return flags


func debug_cancels() -> String:
	var flags := _cancels(actor as Player)
	var labels: Array[String] = []
	for option: String in Cancel:
		if flags & Cancel[option]:
			labels.append(option)
	return " ".join(labels)


func debug_move() -> String:
	return "%s F%d" % [_data.display_name, floori(_elapsed * 60.0 + 0.00001)]
