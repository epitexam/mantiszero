class_name RiposteWindow
extends RefCounted

# Fenêtre de riposte ouverte par un perfect dodge, avec la cible esquivée.

var left := 0.0
var target: Enemy


func tick(dt: float) -> void:
	left = maxf(left - dt, 0.0)
	if left <= 0.0:
		target = null


func open(enemy: Enemy, duration: float) -> void:
	left = duration
	target = enemy


func clear() -> void:
	left = 0.0
	target = null
