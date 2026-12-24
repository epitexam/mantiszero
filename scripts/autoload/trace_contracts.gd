extends RefCounted

# Les implémentations ne sont chargées que si le paquet contient les outils.
@abstract
class Frames:
	const CAPACITY := 120
	var count := 0
	var offset := 0

	@abstract func clear() -> void
	@abstract func at(age: int) -> Dictionary
	@abstract func newly_held(action: StringName) -> bool
	@abstract func consumed(action: StringName) -> void
	@abstract func contact(source: Combatant, target: Combatant, frame: HitboxFrame, outcome: String) -> void
	@abstract func capture(player: Player) -> void


@abstract
class PerformanceLog:
	var count := 0

	@abstract func clear() -> void
	@abstract func sample(now: int) -> void
	@abstract func snapshot() -> Dictionary
