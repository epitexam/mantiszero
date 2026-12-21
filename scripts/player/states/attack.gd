extends State

# Attaque de base. La chaîne de combo vit dans AttackData.next_attack et
# survit aux cancel dash/dodge (dodge offset).
# La timeline de hitbox (HitboxFrame) est jouée par AttackHitbox, et la
# timeline de mouvement (MotionFrame) est appliquée ici.

var _data: AttackData
var _elapsed := 0.0
var _motion_index := 0


func enter(msg: Dictionary = {}) -> void:
	var player := actor as Player
	var data := msg.get("data") as AttackData
	if player.flow.is_finisher(data) and is_instance_valid(player.flow.finisher_target):
		player.facing.face_toward(player.flow.finisher_target.global_position.x)
	elif data == CombatFlow.COUNTER:
		player.facing.face_nearest(&"enemy", player.auto_face_range)
	elif not data and player.riposte_left > 0.0 and player.riposte_attack:
		player.riposte_left = 0.0
		data = player.riposte_attack
		if not player.facing.face_nearest(&"enemy", player.auto_face_range):
			_auto_face(player)
	else:
		if not data and player.combo.offset_ready:
			data = player.combo.resume(player.first_attack)
		_auto_face(player)
	player.facing.locked = true
	_start_attack(data)


# Priorité : input pressé > ennemi le plus proche > facing courant.
func _auto_face(player: Player) -> void:
	var axis := Input.get_axis(&"move_left", &"move_right")
	if not is_zero_approx(axis):
		player.facing.set_direction(int(signf(axis)))
		return
	player.facing.face_nearest(&"enemy", player.auto_face_range)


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
	player.combo.register(_data)
	player.fx.punch_visual()
	player.velocity.x *= 0.4
	var locked_target := player.flow.finisher_target if player.flow.is_finisher(_data) else null
	player.attack_hitbox.play(_data, locked_target)


func _apply_motion_frames(player: Player) -> void:
	var frames := _data.motion_frames
	while _motion_index < frames.size():
		var motion := frames[_motion_index] as MotionFrame
		if motion == null or _elapsed * 60.0 < motion.frame:
			return
		var impulse := motion.velocity
		impulse.x *= player.facing.direction
		if motion.replace:
			player.velocity = impulse
		else:
			player.velocity += impulse
		_motion_index += 1


func physics_update(delta: float) -> void:
	var player := actor as Player
	_elapsed += TimeDirector.real_delta(delta)
	_apply_motion_frames(player)
	player.body_movement.apply_gravity(delta)
	player.apply_horizontal(delta)
	player.body_movement.move()

	var confirmed := player.flow.confirm_left > 0
	if confirmed and _data.launch_cancel and player.is_on_floor() and player.input_buffer.consume("jump"):
		state_machine.transition_to("jump")
		return
	if confirmed and player.is_on_floor() and player.flow.guard > 0 and player.input_buffer.consume("guard"):
		state_machine.transition_to("guard")
		return
	if player.is_on_floor() and _data.dodge_cancelable and player.can_dodge() and player.input_buffer.consume("dodge"):
		state_machine.transition_to("dodge")
		return
	if player.is_on_floor() and _data.dash_cancelable and player.can_dash() and player.input_buffer.consume("dash"):
		state_machine.transition_to("dash")
		return
	if confirmed or _elapsed >= _data.cancel_window:
		var air := _data == CombatFlow.AIR or _data == CombatFlow.AIR.next_attack
		if not air or (not player.is_on_floor() and player.flow.air_left > 0):
			if _data.heavy_followup and player.input_buffer.consume("heavy"):
				var next := player.flow.heavy_move(player, _data.heavy_followup)
				if player.flow.is_finisher(next):
					var dx := player.flow.finisher_target.global_position.x - player.global_position.x
					player.facing.set_direction(int(signf(dx)))
				_start_attack(next)
				return
			if _data.next_attack and player.input_buffer.consume("attack"):
				_start_attack(_data.next_attack)
				return
	if _elapsed >= _data.duration:
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
