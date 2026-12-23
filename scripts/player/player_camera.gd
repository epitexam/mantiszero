class_name PlayerCamera
extends Camera2D

const Signals := preload("res://scripts/components/signal_link.gd")

# Caméra du joueur : suivi avec look-ahead, profils de zoom (CameraProfile)
# et zoom plancher pour ne jamais montrer hors des limites de la salle.
# Les profils cinématiques peuvent ignorer les limites et cadrer un groupe.
# La caméra suit le joueur car elle est enfant de player.tscn ; les limites
# par salle sont appliquées par le WorldManager.

@export var look_ahead := 56.0
@export var smoothing := 4.0

var _default_zoom: Vector2
var _default_look_ahead: float
var _requested_zoom: Vector2
var _zoom_tween: Tween
var _cinematic := false

@onready var player: Player = get_parent() as Player


func _ready() -> void:
	_default_zoom = zoom
	_default_look_ahead = look_ahead
	_requested_zoom = zoom
	Signals.attach(get_window().size_changed, _on_window_size_changed)
	Signals.attach(EventBus.hit_resolved, _on_hit)


# Un léger resserrement du cadre évite de découvrir le vide en bord de salle.
func _on_hit(hit: HitResult) -> void:
	if _cinematic or SettingsManager.reduced_motion or SettingsManager.camera_impact == 0:
		return
	if hit.damage_dealt <= 0 or (hit.defender != player and hit.attacker != player):
		return
	if _zoom_tween and _zoom_tween.is_valid():
		return
	var base := _effective_zoom()
	var amount := SettingsManager.camera_impact * (0.005 if hit.defender == player else 0.003)
	_zoom_tween = create_tween().set_ignore_time_scale(true) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var _zoom_impact := _zoom_tween.tween_property(self, "zoom", base * (1.0 + amount), 0.035)
	var _zoom_restore := _zoom_tween.tween_property(self, "zoom", base, 0.11)


func _physics_process(delta: float) -> void:
	if TimeDirector.hitstop_active:
		return
	if player == null or _cinematic:
		return
	var target := player.facing.direction * look_ahead
	# Borne le look-ahead pour ne pas montrer hors des limites de la salle :
	# d'après la doc Camera2D, l'offset peut dépasser les limites.
	var visible_size := get_viewport_rect().size / zoom
	var half := visible_size * 0.5
	var min_center := Vector2(limit_left, limit_top) + half
	var max_center := Vector2(limit_right, limit_bottom) - half
	if min_center.x > max_center.x:
		target = 0.0
	else:
		var center_x := clampf(player.global_position.x, min_center.x, max_center.x)
		target = clampf(target, min_center.x - center_x, max_center.x - center_x)
	var weight := 1.0 - exp(-smoothing * delta)
	offset.x = lerpf(offset.x, target, weight)
	offset.y = lerpf(offset.y, 0.0, weight)


func apply_profile(profile: CameraProfile, duration := 0.3) -> void:
	if profile == null:
		return
	look_ahead = profile.look_ahead
	_requested_zoom = profile.zoom
	_cinematic = profile.ignore_limits or profile.fit_to_group
	limit_enabled = not _cinematic
	if profile.fit_to_group:
		_fit_group(profile)
	else:
		offset = Vector2.ZERO
	_tween_zoom(_effective_zoom(), duration)


func restore_default(duration := 0.3) -> void:
	_cinematic = false
	limit_enabled = true
	look_ahead = _default_look_ahead
	_requested_zoom = _default_zoom
	_tween_zoom(_effective_zoom(), duration)


# Cadre le groupe : centre = milieu du groupe, zoom = meilleur ajustement.
func _fit_group(profile: CameraProfile) -> void:
	var members := get_tree().get_nodes_in_group(profile.focus_group)
	if members.is_empty():
		return
	var bounds := Rect2()
	var first := true
	for node in members:
		var item := node as CanvasItem
		if item == null:
			continue
		var point := item.get_global_transform().origin
		bounds = Rect2(point, Vector2.ZERO) if first else bounds.expand(point)
		first = false
	if first:
		return
	bounds = bounds.grow_individual(
		profile.fit_padding.x, profile.fit_padding.y,
		profile.fit_padding.x, profile.fit_padding.y)
	var viewport_size := get_viewport_rect().size
	var fit := Vector2(
		viewport_size.x / maxf(bounds.size.x, 1.0),
		viewport_size.y / maxf(bounds.size.y, 1.0))
	var factor := clampf(minf(fit.x, fit.y), 0.1, profile.max_zoom)
	_requested_zoom = Vector2(factor, factor)
	if player:
		offset = bounds.get_center() - player.global_position


# Zoom minimal pour que la zone visible ne dépasse jamais la salle :
# visible = viewport / zoom <= salle  =>  zoom >= viewport / salle.
func _effective_zoom() -> Vector2:
	var viewport_size := get_viewport_rect().size
	var room_size := Vector2(limit_right - limit_left, limit_bottom - limit_top)
	if room_size.x <= 0.0 or room_size.y <= 0.0:
		return _requested_zoom
	var floor_factor := maxf(viewport_size.x / room_size.x, viewport_size.y / room_size.y)
	var factor := maxf(_requested_zoom.x, floor_factor)
	return Vector2(factor, factor)


func _on_window_size_changed() -> void:
	if not is_inside_tree():
		return
	_reapply_zoom_floor.call_deferred()


func _reapply_zoom_floor() -> void:
	if not is_inside_tree():
		return
	var target := _effective_zoom()
	if not zoom.is_equal_approx(target):
		_tween_zoom(target, 0.2)


func _tween_zoom(target: Vector2, duration: float) -> void:
	if _zoom_tween and _zoom_tween.is_valid():
		_zoom_tween.kill()
	if duration <= 0.0:
		zoom = target
		return
	_zoom_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var _zoom_restore := _zoom_tween.tween_property(self, "zoom", target, duration)
