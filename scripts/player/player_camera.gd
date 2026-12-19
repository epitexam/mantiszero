class_name PlayerCamera
extends Camera2D

# Caméra du joueur : suivi avec look-ahead + profils de zoom (CameraProfile).
# La caméra suit le joueur car elle est enfant de player.tscn ; les limites
# par salle sont appliquées par le LevelManager.

@export var look_ahead := 56.0
@export var smoothing := 4.0

var _default_zoom: Vector2
var _default_look_ahead: float
var _zoom_tween: Tween

@onready var player: Player = get_parent() as Player


func _ready() -> void:
	_default_zoom = zoom
	_default_look_ahead = look_ahead


func _process(delta: float) -> void:
	if player == null:
		return
	var target := player.facing * look_ahead
	# Borne le look-ahead pour ne pas montrer hors des limites de la salle :
	# d'après la doc Camera2D, l'offset peut dépasser les limites.
	var visible := get_viewport_rect().size / zoom
	var half := visible * 0.5
	var min_center := Vector2(limit_left, limit_top) + half
	var max_center := Vector2(limit_right, limit_bottom) - half
	if min_center.x > max_center.x:
		target = 0.0
	else:
		var center_x := clampf(player.global_position.x, min_center.x, max_center.x)
		target = clampf(target, min_center.x - center_x, max_center.x - center_x)
	offset.x = lerpf(offset.x, target, 1.0 - exp(-smoothing * delta))


func apply_profile(profile: CameraProfile, duration := 0.3) -> void:
	if profile == null:
		return
	look_ahead = profile.look_ahead
	_tween_zoom(profile.zoom, duration)


func restore_default(duration := 0.3) -> void:
	look_ahead = _default_look_ahead
	_tween_zoom(_default_zoom, duration)


func _tween_zoom(target: Vector2, duration: float) -> void:
	if _zoom_tween and _zoom_tween.is_valid():
		_zoom_tween.kill()
	if duration <= 0.0:
		zoom = target
		return
	_zoom_tween = create_tween()
	_zoom_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_zoom_tween.set_trans(Tween.TRANS_QUAD)
	_zoom_tween.set_ease(Tween.EASE_OUT)
	_zoom_tween.tween_property(self, "zoom", target, duration)
