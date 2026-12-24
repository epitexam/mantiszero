class_name HitResult
extends RefCounted

# Résultat d'un hit, transmis au résolveur Combat puis aux réactions.

var attacker: Combatant
var damage_dealt := 0
var defender: Combatant
var hit_frame: HitboxFrame
var near_miss := false
var direction := 1


func _init(p_defender: Combatant = null) -> void:
	defender = p_defender
