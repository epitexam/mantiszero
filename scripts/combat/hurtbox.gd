class_name Hurtbox
extends Area2D

# Zone vulnérable : passive, simplement scannée par les Hitbox.
# Ne jamais la désactiver pendant les i-frames : l'invulnérabilité filtre
# le hit côté défenseur (dans Combat).

@export var defender: Combatant


func _ready() -> void:
	monitoring = false
	monitorable = true


func get_defender() -> Combatant:
	return defender if defender else owner as Combatant


func _draw() -> void:
	DebugDraw.shape_rect(
		self,
		get_node_or_null("CollisionShape2D") as CollisionShape2D,
		Color(0.3, 1, 0.3, 0.5))
