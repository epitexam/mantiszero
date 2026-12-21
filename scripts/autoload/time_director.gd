extends Node

# Le ralenti règle l’horloge moteur. Le hitstop suspend la simulation
# de combat tout en laissant tourner la capture des commandes et le debug.

signal changed(active: bool)

var bullet_factor := 1.0

var hitstop_active := false
var _hitstop_token := 0
var _bullet_token := 0
var _perfect_recovery := false


func _ready() -> void:
	get_tree().scene_changed.connect(reset_effects)


# Gèle brièvement le temps sur impact (hitstop).
func freeze(duration: float) -> void:
	if duration <= 0.0:
		return
	hitstop_active = true
	_hitstop_token += 1
	var token := _hitstop_token
	await get_tree().create_timer(duration, false, true, true).timeout
	if token == _hitstop_token:
		hitstop_active = false


# Les esquives suivantes gardent leurs récompenses sans repousser la fin du ralenti.
func perfect_dodge() -> void:
	bullet_time(1.5, 0.25, 0.35)


func bullet_time(duration := 1.5, factor := 0.25, recovery := 0.0) -> void:
	if _perfect_recovery or bullet_factor < 1.0 or duration <= 0.0 or factor >= 1.0:
		return
	_bullet_token += 1
	var token := _bullet_token
	bullet_factor = clampf(factor, 0.001, 1.0)
	_apply()
	changed.emit(true)
	# Temps réel hors pause, y compris pendant le gel d'impact.
	await get_tree().create_timer(duration, false, true, true).timeout
	if token != _bullet_token:
		return
	_perfect_recovery = recovery > 0.0
	bullet_factor = 1.0
	_apply()
	changed.emit(false)
	if recovery > 0.0:
		await get_tree().create_timer(recovery, false, true, true).timeout
		if token == _bullet_token:
			_perfect_recovery = false


# Delta réel : compense le ralenti pour les systèmes du joueur.
func real_delta(delta: float) -> float:
	if hitstop_active:
		return 0.0
	var time_scale := Engine.time_scale
	if time_scale > 0.0 and time_scale < 1.0:
		return delta / time_scale
	return delta


func _apply() -> void:
	Engine.time_scale = bullet_factor


func reset_effects() -> void:
	_perfect_recovery = false
	_hitstop_token += 1
	_bullet_token += 1
	hitstop_active = false
	bullet_factor = 1.0
	_apply()
	changed.emit(false)
