extends Node

# Autoload "TimeWarp" : ralentit uniquement les ennemis (Witch Time),
# sans toucher au joueur. Les ennemis lisent enemy_time_scale et
# multiplient leur delta logique par ce facteur.

signal changed(active: bool)

var enemy_time_scale := 1.0

var _timer := 0.0


func _process(delta: float) -> void:
	if _timer <= 0.0:
		return
	_timer -= delta
	if _timer <= 0.0:
		enemy_time_scale = 1.0
		changed.emit(false)


func warp(duration := 1.5, factor := 0.3) -> void:
	enemy_time_scale = factor
	_timer = maxf(_timer, duration)
	changed.emit(true)
