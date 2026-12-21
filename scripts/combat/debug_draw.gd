class_name DebugDraw
extends RefCounted

const Signals := preload("res://scripts/components/signal_link.gd")

# Helpers de dessin de debug partagés (hitbox, hurtbox...).
# À appeler depuis le _draw() d'un CanvasItem.
# Double garde : rien n'est dessiné en release, même si l'autoload Debug existe.


static func watch(item: CanvasItem) -> void:
	if Debug.is_available():
		Signals.attach(Debug.overlay_toggled, item.queue_redraw.unbind(1))
		Signals.attach(Debug.layer_changed, item.queue_redraw.unbind(2))


static func rect(item: CanvasItem, local_rect: Rect2, color: Color,
		layer: StringName = &"boxes") -> void:
	if not OS.is_debug_build() or not Debug.recording or not Debug.is_layer_enabled(layer):
		return
	item.draw_rect(local_rect, color, false, 1.0)


static func shape_rect(item: CanvasItem, shape_node: CollisionShape2D, color: Color,
		layer: StringName = &"boxes") -> void:
	if shape_node == null or not (shape_node.shape is RectangleShape2D):
		return
	var size: Vector2 = (shape_node.shape as RectangleShape2D).size
	rect(item, Rect2(shape_node.position - size * 0.5, size), color, layer)
