class_name ComboTracker
extends Node

# Chaîne de combo en cours. Survit aux dash/dodge (dodge offset) jusqu'à
# COMBO_WINDOW secondes après la dernière attaque.

signal attack_registered(data: AttackData)

const COMBO_WINDOW := 0.5

var attack: AttackData

var _timer := 0.0


func _physics_process(delta: float) -> void:
	if _timer <= 0.0:
		return
	_timer -= TimeDirector.real_delta(delta)
	if _timer <= 0.0:
		attack = null


func register(data: AttackData) -> void:
	attack = data
	_timer = COMBO_WINDOW
	attack_registered.emit(data)


# Attaque suivante de la chaîne (reprise après dash/dodge).
func resume(first_attack: AttackData) -> AttackData:
	if attack and attack.next_attack:
		return attack.next_attack
	return first_attack


func reset() -> void:
	attack = null
	_timer = 0.0
