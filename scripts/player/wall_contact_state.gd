class_name WallContactState
extends RefCounted

# Contact mural : côté, timers de coyote/lock/hauteur minimale et règle de
# glissade. Partagé tel quel entre le joueur et la prévision debug.

var direction := 1
var jump_side := 0
var coyote_timer := 0.0
var lock_timer := 0.0
var min_jump_timer := 0.0


static func side_from_normal(normal_x: float) -> int:
	return -int(signf(normal_x))


func tick(dt: float) -> void:
	coyote_timer = maxf(coyote_timer - dt, 0.0)
	lock_timer = maxf(lock_timer - dt, 0.0)
	min_jump_timer = maxf(min_jump_timer - dt, 0.0)


func on_floor() -> void:
	jump_side = 0


func can_slide(grounded: bool, on_wall_only: bool, speed_y: float,
		side: int, input_dir: float) -> bool:
	if grounded or not on_wall_only or speed_y <= 0.0:
		return false
	if side == 0 or side == jump_side:
		return false
	return not is_zero_approx(input_dir) and int(signf(input_dir)) == side


func enter_wall_slide(side: int, tuning: MovementData) -> void:
	direction = side
	coyote_timer = tuning.wall_coyote_time


func start_wall_jump(tuning: MovementData) -> void:
	jump_side = direction
	lock_timer = tuning.wall_jump_lock_time
	min_jump_timer = tuning.wall_min_jump_time
	coyote_timer = 0.0


static func locked_at(lock_remaining: float, elapsed: float) -> bool:
	return lock_remaining > elapsed


func is_locked(elapsed := 0.0) -> bool:
	return locked_at(lock_timer, elapsed)
