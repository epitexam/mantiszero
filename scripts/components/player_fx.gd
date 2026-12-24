class_name PlayerFx
extends Node

# Effets visuels du joueur : afterimages (poolés), plateforme fantôme, punch.
# Extrait de Player pour ne garder que la logique de jeu.

@export var visual_path: NodePath = ^"VisualPivot/Visual"

@onready var visual: ColorRect = get_parent().get_node(visual_path) as ColorRect

var effects_root: Node
var _ghost_pool: Array[ColorRect] = []


func spawn_afterimage(tint: Color) -> void:
	var ghost: ColorRect
	if _ghost_pool.is_empty():
		ghost = visual.duplicate() as ColorRect
		effects_root.add_child(ghost)
	else:
		ghost = _ghost_pool.pop_back()
	ghost.visible = true
	ghost.modulate = tint
	ghost.global_position = visual.global_position
	ghost.scale = visual.scale
	var tween := ghost.create_tween().set_ignore_time_scale(true)
	var _fade := tween.tween_property(ghost, "modulate:a", 0.0, 0.2)
	var _cleanup := tween.tween_callback(_recycle_ghost.bind(ghost))


func _recycle_ghost(ghost: ColorRect) -> void:
	if not is_instance_valid(ghost):
		return
	ghost.visible = false
	_ghost_pool.append(ghost)


func spawn_ghost_platform() -> void:
	var platform := ColorRect.new()
	platform.color = Color(0.6, 0.9, 1.0, 0.5)
	platform.size = Vector2(48, 6)
	effects_root.add_child(platform)
	platform.global_position = (get_parent() as Node2D).global_position + Vector2(-24, 4)
	var tween := platform.create_tween().set_ignore_time_scale(true)
	var _fade := tween.tween_property(platform, "modulate:a", 0.0, 0.25)
	var _cleanup := tween.tween_callback(platform.queue_free)


func punch_visual() -> void:
	var tween := create_tween().set_ignore_time_scale(true)
	var _scale_animation := tween.tween_property(visual, "scale", Vector2(1.2, 0.85), 0.05)
	var _restore_scale := tween.tween_property(visual, "scale", Vector2.ONE, 0.1)
