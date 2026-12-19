class_name Health
extends Node

# Santé d'une entité : composant réutilisable joueur / ennemis / boss.

signal damaged(amount: int, current: int)
signal died

@export var max_health := 100

var current: int


func _ready() -> void:
	current = max_health


func damage(amount: int) -> void:
	if current <= 0 or amount <= 0:
		return
	current = maxi(current - amount, 0)
	damaged.emit(amount, current)
	if current == 0:
		died.emit()


func is_dead() -> bool:
	return current <= 0
