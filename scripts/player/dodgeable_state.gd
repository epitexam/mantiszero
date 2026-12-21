extends State

# Le guide et la simulation consultent la même règle sans consommer d'input.
enum Timing { BEFORE_MOVE, AFTER_GRAVITY, AFTER_MOVE }


func dodge_timing() -> Timing:
	return Timing.BEFORE_MOVE


func allows_dodge_after(_step: float) -> bool:
	return true


func try_dodge(player: Player) -> bool:
	if not player.can_dodge() or not player.input_buffer.consume("dodge"):
		return false
	state_machine.transition_to(&"dodge")
	return true
