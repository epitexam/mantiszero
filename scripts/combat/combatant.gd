class_name Combatant
extends CharacterBody2D

# Interface de base des entités pouvant recevoir des hits.
# Le résolveur Combat n'appelle que ces méthodes ; les sous-classes les
# surchargent (le joueur gère les i-frames, les ennemis les réactions).


@onready var visual: ColorRect = $VisualPivot/Visual
@onready var health: Health = $Health


func is_invulnerable() -> bool:
	return false


func can_perfect_dodge() -> bool:
	return false


func notify_dodged_hit(_result: HitResult) -> void:
	pass


func defend(_result: HitResult) -> String:
	return ""


func take_hit(_result: HitResult) -> void:
	pass
