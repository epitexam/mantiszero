class_name PlayerLocomotion
extends RefCounted


static func dodge_braking(tuning: MovementData, elapsed: float, axis: float, direction: int) -> bool:
	return elapsed >= tuning.dodge_burst and axis * direction < -0.25


static func dodge_recovery(tuning: MovementData) -> float:
	return maxf(tuning.dodge_iframes, tuning.dodge_recovery_cancel)


static func dodge_recovered(tuning: MovementData, elapsed: float, grounded: bool) -> bool:
	return grounded and elapsed + 0.000001 >= dodge_recovery(tuning)


static func dodge_finished(tuning: MovementData, elapsed: float) -> bool:
	return elapsed + 0.000001 >= tuning.dodge_duration


static func wall_slide_clamp(speed_y: float, tuning: MovementData) -> float:
	return minf(speed_y, tuning.wall_slide_speed)
