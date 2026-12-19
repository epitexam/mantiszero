extends Node

# Gèle brièvement le temps du jeu (hitstop) puis le restaure.
# Le timer ignore l'échelle de temps, sinon il ne s'écoulerait jamais à vitesse 0.

var _active := false


func freeze(duration: float) -> void:
	if _active:
		return
	_active = true
	Engine.time_scale = 0.0
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_active = false
