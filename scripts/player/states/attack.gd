extends State

# Attaque de base. La chaîne de combo vit dans AttackData.next_attack et
# survit aux cancel dash/dodge (dodge offset).
# La hitbox n'est active que pendant la fenêtre active de l'AttackData.

var _data: AttackData
var _elapsed := 0.0
var _hitbox_active := false


func enter(msg: Dictionary = {}) -> void:
	(actor as Player).facing.locked = true
	_start_attack(msg.get("data") as AttackData)


func exit() -> void:
	var player := actor as Player
	player.facing.locked = false
	_stop_hitbox(player)


func _start_attack(data: AttackData) -> void:
	var player := actor as Player
	_stop_hitbox(player)
	_data = data if data != null else player.first_attack
	_elapsed = 0.0
	player.register_attack(_data)
	player.punch_visual()
	player.velocity.x *= 0.4


func _stop_hitbox(player: Player) -> void:
	if _hitbox_active:
		player.attack_hitbox.disable()
		_hitbox_active = false


func _update_hitbox(player: Player) -> void:
	if not _hitbox_active and _elapsed >= _data.active_start:
		player.attack_hitbox.enable(_data)
		_hitbox_active = true
	elif _hitbox_active and _elapsed >= _data.active_end:
		_stop_hitbox(player)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_elapsed += delta
	player.apply_gravity(delta)
	player.apply_horizontal(delta)
	player.move_and_slide()
	_update_hitbox(player)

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
