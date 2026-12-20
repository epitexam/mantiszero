extends Node

# Autoload "TimeDirector" : compose les facteurs de temps du jeu.
# Engine.time_scale = hitstop_factor * bullet_factor.
# Les durées utilisent le temps réel (ignore_time_scale), sinon elles ne
# s'écouleraient jamais pendant un hitstop.

signal changed(active: bool)

var bullet_factor := 1.0

var _hitstop_factor := 1.0
var _hitstop_token := 0
var _bullet_token := 0


# Gèle brièvement le temps sur impact (hitstop).
func freeze(duration: float) -> void:
	_hitstop_factor = 0.0
	_apply()
	_hitstop_token += 1
	var token := _hitstop_token
	await get_tree().create_timer(duration, false, true, true).timeout
	if token == _hitstop_token:
		_hitstop_factor = 1.0
		_apply()


# Ralentit le monde (Witch Time). Le joueur compense côté Player.
func bullet_time(duration := 1.5, factor := 0.25) -> void:
	bullet_factor = factor
	_apply()
	changed.emit(true)
	_bullet_token += 1
	var token := _bullet_token
	await get_tree().create_timer(duration, false, true, true).timeout
	if token == _bullet_token:
		bullet_factor = 1.0
		_apply()
		changed.emit(false)


# Delta réel : compense le ralenti pour les systèmes du joueur.
# Pendant un hitstop (time_scale 0), delta vaut 0 et tout reste figé.
func real_delta(delta: float) -> float:
	var time_scale := Engine.time_scale
	if time_scale > 0.0 and time_scale < 1.0:
		return delta / time_scale
	return delta


func _apply() -> void:
	Engine.time_scale = _hitstop_factor * bullet_factor


func reset_effects() -> void:
	_hitstop_token += 1
	_bullet_token += 1
	_hitstop_factor = 1.0
	bullet_factor = 1.0
	_apply()
	changed.emit(false)
