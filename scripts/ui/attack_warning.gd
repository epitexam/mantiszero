extends Node2D

const GruntScript := preload("res://scripts/enemies/grunt.gd")

# Les deux traits se rejoignent au centre à la fin de la préparation.
const DARK := Color("#121115")
const AMBER := Color("#FFD165")
const DANGER := Color("#FF6655")

@onready var grunt: GruntScript = get_parent() as GruntScript


func _ready() -> void:
	if Debug.is_available():
		Debug.overlay_toggled.connect(queue_redraw.unbind(1))
		Debug.layer_changed.connect(queue_redraw.unbind(2))


func _draw() -> void:
	if Debug.recording and Debug.is_layer_enabled(&"labels"):
		return
	var left := maxf(0, grunt.windup_time - grunt._timer)
	var progress := 1.0 - left / maxf(grunt.windup_time, 0.001)
	var urgent: bool = left <= grunt.hint_time
	var tint := DANGER if urgent else AMBER
	for side in [-1, 1]:
		var edge := Vector2(30 * side, 0)
		var inner := Vector2(9 * side, 0)
		draw_line(edge, inner, DARK, 6)
		draw_line(edge, edge.lerp(inner, progress), tint, 3)
	var diamond := PackedVector2Array([Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT])
	draw_colored_polygon(Transform2D.IDENTITY.scaled(Vector2.ONE * 12) * diamond, DARK)
	draw_colored_polygon(Transform2D.IDENTITY.scaled(Vector2.ONE * 10) * diamond, tint)
	draw_rect(Rect2(-1, -6, 2, 7), DARK)
	draw_rect(Rect2(-1, 3, 2, 2), DARK)
