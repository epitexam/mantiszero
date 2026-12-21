class_name ComboTracker
extends Node

# Chaîne de combo en cours. Survit aux dash/dodge (dodge offset) jusqu'à
# COMBO_WINDOW secondes après la dernière attaque.

const COMBO_WINDOW := 0.5

var attack: AttackData

var offset_ready := false
var _timer := 0.0


func _physics_process(delta: float) -> void:
	if _timer <= 0.0:
		return
	_timer -= TimeDirector.real_delta(delta)
	if _timer <= 0.0:
		attack = null
		offset_ready = false


func register(data: AttackData) -> void:
	offset_ready = false
	attack = data
	_timer = COMBO_WINDOW


func preserve_for_dodge(duration: float) -> void:
	if offset_ready:
		return
	offset_ready = attack != null and attack.next_attack != null
	if offset_ready:
		_timer = duration + 0.15


# Attaque suivante de la chaîne (reprise après dash/dodge).
func resume(first_attack: AttackData) -> AttackData:
	if attack and attack.next_attack:
		return attack.next_attack
	return first_attack
