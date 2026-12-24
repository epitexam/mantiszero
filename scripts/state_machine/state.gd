class_name State
extends Node

# Classe de base de tous les états d'une StateMachine.
# Chaque état concret redéfinit enter / exit / update / physics_update.

var actor: Node2D
var state_machine: StateMachine


func enter(_msg: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


func physics_update(_delta: float) -> void:
	pass
