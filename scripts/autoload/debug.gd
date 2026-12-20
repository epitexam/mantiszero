extends CanvasLayer

# Autoload "Debug" : panneau N08 (télémétrie, calques de dessin, actions de
# debug, profils caméra). Isolé de l'UI de jeu et actif uniquement en build de
# debug : OS.is_debug_build() est faux dans un export release.
# Ne jamais libérer cet autoload au runtime (doc Godot 4.8 : crash moteur).

signal overlay_toggled(is_visible: bool)
signal mode_changed(compact: bool)
signal layer_changed(layer: StringName, enabled: bool)

const OVERLAY_PATH := "res://scenes/ui/debug/debug_overlay.tscn"

enum Mode { FULL, COMPACT }

var _available := false
var _overlay: Control
var _mode := Mode.FULL
var _layers: Dictionary[StringName, bool] = {
	&"boxes": true,
	&"labels": true,
	&"velocities": false,
	&"ai": true,
}
var _hit_count := 0
var _perfect_dodge_count := 0


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_available = OS.is_debug_build()
	if not _available:
		visible = false
		set_process(false)
		set_process_unhandled_input(false)
		return
	EventBus.hit_resolved.connect(_on_hit_resolved)
	EventBus.perfect_dodge_performed.connect(_on_perfect_dodge)


func is_available() -> bool:
	return _available


func is_open() -> bool:
	return _overlay != null and is_instance_valid(_overlay) and _overlay.visible


func toggle() -> void:
	if not _available:
		return
	var overlay := _ensure_overlay()
	if overlay == null:
		return
	overlay.visible = not overlay.visible
	overlay_toggled.emit(overlay.visible)


func set_mode(mode: Mode) -> void:
	if not _available:
		return
	_mode = mode
	var overlay := _ensure_overlay()
	if overlay != null and overlay.has_method("set_compact"):
		overlay.call("set_compact", _mode == Mode.COMPACT)
	mode_changed.emit(_mode == Mode.COMPACT)


func toggle_mode() -> void:
	set_mode(Mode.FULL if _mode == Mode.COMPACT else Mode.COMPACT)


func cycle_section() -> void:
	if not _available or _overlay == null or not is_instance_valid(_overlay):
		return
	if _overlay.has_method("cycle_section"):
		_overlay.call("cycle_section")


func toggle_layer(layer: StringName) -> void:
	if not _available:
		return
	_layers[layer] = not _layers.get(layer, false)
	layer_changed.emit(layer, _layers[layer])
	if _overlay != null and is_instance_valid(_overlay) and _overlay.has_method("refresh_layers"):
		_overlay.call("refresh_layers")


func is_layer_enabled(layer: StringName) -> bool:
	return _available and _layers.get(layer, false)


func get_counters() -> Dictionary[StringName, int]:
	return {&"hits": _hit_count, &"perfect_dodges": _perfect_dodge_count}


func _ensure_overlay() -> Control:
	if _overlay != null and is_instance_valid(_overlay):
		return _overlay
	var scene := load(OVERLAY_PATH) as PackedScene
	if scene == null:
		return null
	_overlay = scene.instantiate() as Control
	add_child(_overlay)
	_overlay.visible = false
	return _overlay


func _unhandled_input(event: InputEvent) -> void:
	if not _available or not (event is InputEventKey):
		return
	if UIRouter.is_blocking():
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if get_viewport().is_input_handled():
		return
	if event.is_action_pressed(&"debug_toggle"):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not is_open():
		return
	match key.physical_keycode:
		KEY_F11:
			toggle_mode()
		KEY_F10:
			cycle_section()
		KEY_F1:
			toggle_layer(&"boxes")
		KEY_F2:
			toggle_layer(&"labels")
		KEY_F4:
			toggle_layer(&"velocities")
		KEY_F12:
			toggle_layer(&"ai")
		KEY_F6:
			get_tree().paused = not get_tree().paused
		KEY_F7:
			if _overlay != null and _overlay.has_method("focus_filter"):
				_overlay.call("focus_filter")
		KEY_F8:
			if _overlay != null and _overlay.has_method("reopen_all"):
				_overlay.call("reopen_all")
		KEY_F5:
			quick_save()
		KEY_F9:
			quick_load()
		_:
			var digit := key.physical_keycode - KEY_1
			if digit >= 0 and digit <= 6 and _overlay != null and _overlay.has_method("apply_camera_profile"):
				_overlay.call("apply_camera_profile", digit)
			else:
				return
	get_viewport().set_input_as_handled()


func quick_save() -> void:
	GameState.save_to()


func quick_load() -> void:
	if not GameState.load_from():
		return
	var world := get_tree().current_scene
	if world != null and world.has_method("travel_to"):
		world.call("travel_to", GameState.level_id, GameState.room_cell)


func _on_hit_resolved(_result: HitResult) -> void:
	_hit_count += 1


func _on_perfect_dodge(_result: HitResult) -> void:
	_perfect_dodge_count += 1
