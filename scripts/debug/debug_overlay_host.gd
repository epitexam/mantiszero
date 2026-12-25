extends RefCounted

# Hôte du panneau N08 : overlay, mode d'affichage, calques et ligne de statut.
# L'overlay reste chargé dynamiquement pour rester absent des packs release.

const Signals := preload("res://scripts/components/signal_link.gd")

var _overlay: DebugOverlayContract
var _mode := 0
var _layers: Dictionary[StringName, bool] = {
	&"boxes": true,
	&"labels": true,
	&"velocities": false,
	&"ai": true,
}
var _status: Label
var _status_timer: Timer
var _refresh_callback: Callable


func setup_status(parent: Node, refresh_callback: Callable) -> void:
	_refresh_callback = refresh_callback
	_status = Label.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.theme_type_variation = &"MonoTelemetry"
	_status.add_theme_constant_override("outline_size", 6)
	_status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_status.offset_left = 16
	_status.offset_top = -24
	_status.z_index = 100
	parent.add_child(_status)
	_status_timer = Timer.new()
	_status_timer.one_shot = true
	_status_timer.ignore_time_scale = true
	Signals.attach(_status_timer.timeout, _on_status_timeout)
	parent.add_child(_status_timer)


func _on_status_timeout() -> void:
	if _refresh_callback.is_valid():
		_refresh_callback.call()


func status() -> Label:
	return _status


func overlay() -> DebugOverlayContract:
	return _overlay


func mode() -> int:
	return _mode


func refresh_status(message: String, paused: bool) -> void:
	if _status == null:
		return
	_status.text = ("F6 // PAUSED   " if paused else "") + message
	if not message.is_empty() and _status_timer != null:
		_status_timer.start(2.4)


func clear_status() -> void:
	if _status != null:
		_status.text = ""


func ensure_overlay(parent: Node, path: String) -> DebugOverlayContract:
	if _overlay != null and is_instance_valid(_overlay):
		return _overlay
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate()
	if not (instance is DebugOverlayContract):
		instance.free()
		return null
	var contract: DebugOverlayContract = instance
	_overlay = contract
	parent.add_child(_overlay)
	_overlay.visible = false
	return _overlay


func set_mode(mode_value: int, parent: Node, path: String) -> void:
	_mode = mode_value
	var current := ensure_overlay(parent, path)
	if current != null:
		current.set_compact(_mode == 1, _mode == 2)


func is_compact() -> bool:
	return _mode == 1


func toggle_layer(layer: StringName) -> bool:
	var current: bool = _layers.get(layer, false)
	var enabled := not current
	_layers[layer] = enabled
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.refresh_layers()
	return enabled


func is_layer_enabled(layer: StringName) -> bool:
	var current: bool = _layers.get(layer, false)
	return current


func cycle_section() -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	_overlay.cycle_section()


func focus_filter() -> void:
	if _overlay != null:
		_overlay.focus_filter()


func reopen_all() -> void:
	if _overlay != null:
		_overlay.reopen_all()


func apply_camera_profile(slot: int) -> void:
	if _overlay != null:
		_overlay.apply_camera_profile(slot)
