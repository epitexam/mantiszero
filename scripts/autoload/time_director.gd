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
	await get_tree().create_timer(duration, true, false, true).timeout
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
	await get_tree().create_timer(duration, true, false, true).timeout
	if token == _bullet_token:
		bullet_factor = 1.0
		_apply()
		changed.emit(false)


func is_bullet_time() -> bool:
	return bullet_factor < 1.0


func _apply() -> void:
	Engine.time_scale = _hitstop_factor * bullet_factor
