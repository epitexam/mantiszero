class_name ComboTracker
extends Node

# Chaîne de combo en cours. Survit aux dash/dodge (dodge offset) jusqu'à
# COMBO_WINDOW secondes après la dernière attaque.

const COMBO_WINDOW := 0.5

var attack: AttackData
var followup: AttackData

var reached_active := false
var offset_ready := false
var _timer := 0.0


func _physics_process(delta: float) -> void:
	if _timer <= 0.0:
		return
	_timer -= TimeDirector.real_delta(delta)
	if _timer <= 0.000001:
		clear()


func clear() -> void:
	_timer = 0.0
	attack = null
	followup = null
	reached_active = false
	offset_ready = false


func register(data: AttackData, continuation: AttackData = null) -> void:
	# La suite gagnée avant une riposte survit aussi aux annulations par dash.
	followup = continuation if continuation else data.next_attack
	offset_ready = false
	reached_active = false
	attack = data
	_timer = COMBO_WINDOW


func preserve_for_dodge(duration: float) -> void:
	if offset_ready:
		return
	offset_ready = reached_active and followup != null
	if offset_ready:
		_timer = duration + 0.15


func extend_offset(duration: float) -> void:
	if offset_ready:
		_timer = maxf(_timer, duration)


# Attaque suivante de la chaîne (reprise après dash/dodge).
func resume(first_attack: AttackData) -> AttackData:
	if reached_active and followup:
		return followup
	return first_attack
