class_name DebugDraw
extends RefCounted

# Helpers de dessin de debug partagés (hitbox, hurtbox...).
# À appeler depuis le _draw() d'un CanvasItem.


static func rect(item: CanvasItem, local_rect: Rect2, color: Color) -> void:
	if not OS.is_debug_build():
		return
	item.draw_rect(local_rect, color, false, 1.0)


static func shape_rect(item: CanvasItem, shape_node: CollisionShape2D, color: Color) -> void:
	if shape_node == null or not (shape_node.shape is RectangleShape2D):
		return
	var size: Vector2 = (shape_node.shape as RectangleShape2D).size
	rect(item, Rect2(shape_node.position - size * 0.5, size), color)
