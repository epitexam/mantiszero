extends State

# Réaction au hit : hitstun, knockback, i-frames de récupération.

var _timer := 0.0


func enter(msg: Dictionary = {}) -> void:
	var player := actor as Player
	var result := msg.get("result") as HitResult
	var data := result.attack_data if result else null
	_timer = data.hitstun if data else 0.25
	var direction: int = result.direction if result else 1
	var knockback := data.knockback if data else Vector2(200, -100)
	player.velocity = Vector2(direction * knockback.x, knockback.y)
	player.start_invulnerability(0.6)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_timer -= delta
	player.apply_gravity(delta)
	player.velocity.x = move_toward(player.velocity.x, 0.0, player.movement.friction * delta)
	player.move_and_slide()

	if _timer <= 0.0:
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
