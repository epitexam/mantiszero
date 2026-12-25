class_name PlayerLocomotion
extends RefCounted


static func dodge_braking(tuning: MovementData, elapsed: float, axis: float, direction: int) -> bool:
	return elapsed >= tuning.dodge_burst and axis * direction < -0.25


static func dodge_entry_speed_y(speed_y: float, grounded: bool) -> float:
	return speed_y if grounded else minf(speed_y, 0.0)


static func dodge_recovery(tuning: MovementData) -> float:
	return maxf(tuning.dodge_iframes, tuning.dodge_recovery_cancel)


static func dodge_recovered(tuning: MovementData, elapsed: float, grounded: bool) -> bool:
	return grounded and elapsed + 0.000001 >= dodge_recovery(tuning)


static func dodge_finished(tuning: MovementData, elapsed: float) -> bool:
	return elapsed + 0.000001 >= tuning.dodge_duration


static func wall_slide_clamp(speed_y: float, tuning: MovementData) -> float:
	return minf(speed_y, tuning.wall_slide_speed)


static func dash_velocity(direction: int, tuning: MovementData) -> Vector2:
	return Vector2(direction * tuning.dash_speed, 0.0)


static func slide_speed(direction: int, tuning: MovementData) -> float:
	return direction * tuning.slide_speed


static func hurt_friction(speed_x: float, dt: float, tuning: MovementData) -> float:
	return move_toward(speed_x, 0.0, tuning.friction * dt)


static func crouch_speed(speed_x: float, axis: float, dt: float, tuning: MovementData) -> float:
	return move_toward(speed_x, axis * tuning.crawl_speed, tuning.friction * dt)
