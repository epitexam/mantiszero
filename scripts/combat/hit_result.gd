class_name HitResult
extends RefCounted

# Résultat d'un hit, transmis au résolveur Combat puis aux réactions.

var defender: Combatant
var hit_frame: HitboxFrame
var direction := 1


func _init(p_defender: Combatant = null) -> void:
	defender = p_defender
