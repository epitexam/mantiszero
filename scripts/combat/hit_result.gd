class_name HitResult
extends RefCounted

# Résultat d'un hit, transmis au résolveur Combat puis aux réactions.

var attacker: Node
var defender: Node
var attack_data: AttackData
var hit_frame: HitboxFrame
var hit_position := Vector2.ZERO
var direction := 1
var attack_instance_id := 0


func _init(p_attacker: Node = null, p_defender: Node = null, p_data: AttackData = null) -> void:
	attacker = p_attacker
	defender = p_defender
	attack_data = p_data
