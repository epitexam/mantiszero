extends State

# Réaction au hit : hitstun, knockback, i-frames de récupération.

var remaining: float:
	get:
		return _timer

var _timer := 0.0


func enter(msg: Dictionary = {}) -> void:
	var player := actor as Player
	var result: HitResult = msg.get("result")
	var frame := result.hit_frame if result else null
	_timer = frame.hitstun if frame else 0.25
	var direction: int = result.direction if result else 1
	var knockback := frame.knockback if frame else Vector2(200, -100)
	player.velocity = Vector2(direction * knockback.x, knockback.y)
	player.invulnerability.start(0.6)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_timer -= TimeDirector.real_delta(delta)
	player.body_movement.apply_gravity(delta, player.input_buffer.down)
	player.velocity.x = PlayerLocomotion.hurt_friction(player.velocity.x, TimeDirector.real_delta(delta), player.movement)
	player.body_movement.move()

	if _timer <= 0.0:
		state_machine.transition_to("idle" if player.is_on_floor() else "fall")
