class_name Hurtbox
extends Area2D

# Zone vulnérable : passive, simplement scannée par les Hitbox.
# Ne jamais la désactiver pendant les i-frames : l'invulnérabilité filtre
# le hit côté défenseur (dans Combat).

@export var defender: Node


func _ready() -> void:
	monitoring = false
	monitorable = true


func get_defender() -> Node:
	return defender if defender else owner


func _draw() -> void:
	if not OS.is_debug_build():
		return
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or not (shape_node.shape is RectangleShape2D):
		return
	var size: Vector2 = (shape_node.shape as RectangleShape2D).size
	var rect := Rect2(shape_node.position - size * 0.5, size)
	draw_rect(rect, Color(0.3, 1, 0.3, 0.5), false, 1.0)
