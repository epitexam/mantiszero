class_name HitResult
extends RefCounted

# Résultat d'un hit, transmis au résolveur Combat puis aux réactions.

var attacker: Node
var defender: Node
var hit_frame: HitboxFrame
var direction := 1


func _init(p_attacker: Node = null, p_defender: Node = null) -> void:
	attacker = p_attacker
	defender = p_defender
