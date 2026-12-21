extends Node2D

const Signals := preload("res://scripts/components/signal_link.gd")

# Les deux traits se rejoignent au centre à la fin de la préparation.
const DARK := Color("#121115")
const AMBER := Color("#FFD165")
const DANGER := Color("#FF6655")

var _progress := 0.0
var _urgent := false


func _ready() -> void:
	if Debug.is_available():
		Signals.attach(Debug.overlay_toggled, queue_redraw.unbind(1))
		Signals.attach(Debug.layer_changed, queue_redraw.unbind(2))


func set_windup(elapsed: float, duration: float, hint_time: float) -> void:
	var left := maxf(0.0, duration - elapsed)
	_progress = 1.0 - left / maxf(duration, 0.001)
	_urgent = left <= hint_time
	queue_redraw()


func _draw() -> void:
	if Debug.recording and Debug.is_layer_enabled(&"labels"):
		return
	var tint := DANGER if _urgent else AMBER
	for side: int in [-1, 1]:
		var edge := Vector2(30 * side, 0)
		var inner := Vector2(9 * side, 0)
		draw_line(edge, inner, DARK, 6)
		draw_line(edge, edge.lerp(inner, _progress), tint, 3)
	var diamond := PackedVector2Array([Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT])
	draw_colored_polygon(Transform2D.IDENTITY.scaled(Vector2.ONE * 12) * diamond, DARK)
	draw_colored_polygon(Transform2D.IDENTITY.scaled(Vector2.ONE * 10) * diamond, tint)
	draw_rect(Rect2(-1, -6, 2, 7), DARK)
	draw_rect(Rect2(-1, 3, 2, 2), DARK)
