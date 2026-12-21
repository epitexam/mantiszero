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
	if player.riposte_left > 0.0 and player.riposte_attack:
		player.riposte_left = 0.0
		data = player.riposte_attack
		if not player.facing.face_nearest(&"enemy", player.auto_face_range):
			_auto_face(player)
	else:
		if player.combo.offset_ready:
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


func _start_attack(data: AttackData) -> void:
	var player := actor as Player
	_data = data if data != null else player.first_attack
	_elapsed = 0.0
	_motion_index = 0
	player.combo.register(_data)
	player.fx.punch_visual()
	player.velocity.x *= 0.4
	player.attack_hitbox.play(_data)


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

	if _data.dodge_cancelable and player.can_dodge() and player.input_buffer.consume("dodge"):
		state_machine.transition_to("dodge")
		return
	if _data.dash_cancelable and player.can_dash() and player.input_buffer.consume("dash"):
		state_machine.transition_to("dash")
		return
	if _elapsed >= _data.cancel_window and _data.next_attack and player.input_buffer.consume("attack"):
		_start_attack(_data.next_attack)
		return
	if _elapsed >= _data.duration:
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
