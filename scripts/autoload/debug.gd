extends CanvasLayer

# Autoload "Debug" : panneau N08 (télémétrie, calques de dessin, actions de
# debug, profils caméra). Isolé de l'UI de jeu et actif uniquement en build de
# debug : OS.is_debug_build() est faux dans un export release.
# Ne jamais libérer cet autoload au runtime (doc Godot 4.8 : crash moteur).

signal overlay_toggled(is_visible: bool)
signal mode_changed(compact: bool)
signal layer_changed(layer: StringName, enabled: bool)

const Trace := preload("res://scripts/autoload/trace_contracts.gd")
const World := preload("res://scripts/levels/world_manager.gd")
const PERFORMANCE_PATH := "res://scripts/ui/debug/performance_history.gd"
const HISTORY_PATH := "res://scripts/ui/debug/frame_history.gd"
const OVERLAY_PATH := "res://scenes/ui/debug/debug_overlay.tscn"

enum Mode { FULL, COMPACT, FIELD }

const QUICK_PATH := "user://debug_quick.json"

signal trace_changed

const Signals := preload("res://scripts/components/signal_link.gd")

var performance_history: Trace.PerformanceLog
var _postmortem := false
var history: Trace.Frames
var recording := false
var _step_pending := false
var _stepping := false
var _owns_pause := false
var _status: Label
var _status_timer: Timer
var _available := false
var _overlay: DebugOverlayContract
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
	set_physics_process(false)
	process_physics_priority = 10000
	_available = OS.is_debug_build() and ResourceLoader.exists(OVERLAY_PATH) \
			and ResourceLoader.exists(HISTORY_PATH) and ResourceLoader.exists(PERFORMANCE_PATH)
	if not _available:
		visible = false
		set_process(false)
		set_process_unhandled_input(false)
		return
	performance_history = (load(PERFORMANCE_PATH) as GDScript).new()
	history = (load(HISTORY_PATH) as GDScript).new()
	Signals.attach(get_tree().scene_changed, _reset_trace)
	Signals.attach(get_tree().physics_frame, _begin_tick)
	_status = Label.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.theme_type_variation = &"MonoTelemetry"
	_status.add_theme_constant_override("outline_size", 6)
	_status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_status.offset_left = 16
	_status.offset_top = -24
	_status.z_index = 100
	add_child(_status)
	_status_timer = Timer.new()
	_status_timer.one_shot = true
	_status_timer.ignore_time_scale = true
	Signals.attach(_status_timer.timeout, _refresh_status)
	add_child(_status_timer)
	Signals.attach(EventBus.hit_resolved, _on_hit_resolved)
	Signals.attach(EventBus.perfect_dodge_performed, _on_perfect_dodge)
	Signals.attach(EventBus.result_opened, finish_run)
	Signals.attach(EventBus.result_closed, leave_result)
	Signals.attach(EventBus.debug_layer_requested, _on_debug_layer_requested)
	Signals.attach(PauseCoordinator.reason_acquired, _on_pause_reason_acquired)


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
	recording = overlay.visible and not _postmortem
	set_physics_process(recording)
	if not _postmortem:
		history.clear()
		performance_history.clear()
	trace_changed.emit()
	if not overlay.visible:
		if _mode == Mode.FIELD:
			set_mode(Mode.FULL)
		release_pause()
		_status.text = ""
	overlay_toggled.emit(overlay.visible)


func set_mode(mode: Mode) -> void:
	if not _available:
		return
	_mode = mode
	var overlay := _ensure_overlay()
	if overlay != null:
		overlay.set_compact(_mode == Mode.COMPACT, _mode == Mode.FIELD)
	mode_changed.emit(_mode == Mode.COMPACT)


func toggle_mode() -> void:
	set_mode(Mode.COMPACT if _mode == Mode.FULL else Mode.FULL)


func cycle_section() -> void:
	if not _available or _overlay == null or not is_instance_valid(_overlay):
		return
	_overlay.cycle_section()


func toggle_layer(layer: StringName) -> void:
	if not _available:
		return
	_layers[layer] = not _layers.get(layer, false)
	layer_changed.emit(layer, _layers[layer])
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.refresh_layers()


func is_layer_enabled(layer: StringName) -> bool:
	return _available and _layers.get(layer, false)


func get_counters() -> Dictionary[StringName, int]:
	return {&"hits": _hit_count, &"perfect_dodges": _perfect_dodge_count}


func _ensure_overlay() -> DebugOverlayContract:
	if _overlay != null and is_instance_valid(_overlay):
		return _overlay
	var scene := load(OVERLAY_PATH) as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate()
	if not (instance is DebugOverlayContract):
		instance.free()
		return null
	var contract: DebugOverlayContract = instance
	_overlay = contract
	add_child(_overlay)
	_overlay.visible = false
	return _overlay


func _unhandled_input(event: InputEvent) -> void:
	if not _available or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.ctrl_pressed and key.physical_keycode == KEY_F12:
		request_report()
		get_viewport().set_input_as_handled()
		return
	if not visible or UIRouter.is_blocking():
		return
	if not key.pressed or key.echo:
		return
	if get_viewport().is_input_handled():
		return
	if event.is_action_pressed(&"debug_toggle"):
		if key.shift_pressed and not _postmortem and _mode != Mode.FIELD:
			set_mode(Mode.FIELD)
			if not is_open():
				toggle()
		else:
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
			toggle_pause()
		KEY_INSERT:
			step_once()
		KEY_PAGEUP:
			browse(1)
		KEY_PAGEDOWN:
			browse(-1)
		KEY_END:
			browse(-history.count)
		KEY_F7:
			if _overlay != null:
				_overlay.focus_filter()
		KEY_F8:
			if _overlay != null:
				_overlay.reopen_all()
		KEY_F5:
			quick_save()
		KEY_F9:
			get_viewport().set_input_as_handled()
			await quick_load()
			return
		_:
			var digit := key.physical_keycode - KEY_1
			if digit >= 0 and digit <= 6 and _overlay != null:
				_overlay.apply_camera_profile(digit)
			else:
				return
	get_viewport().set_input_as_handled()


func _refresh_status(message := "") -> void:
	_status.text = ("F6 // PAUSED   " if _owns_pause else "") + message
	if message:
		_status_timer.start(2.4)


func toggle_pause() -> void:
	if not is_open() or UIRouter.is_blocking():
		return
	if _owns_pause:
		release_pause()
	elif not get_tree().paused:
		_owns_pause = true
		PauseCoordinator.acquire(PauseCoordinator.DEBUG)
		_refresh_status()
		trace_changed.emit()


func _reset_trace() -> void:
	release_pause()
	if (_postmortem or get_tree().current_scene is MenuScreen) and is_open():
		toggle()
	_postmortem = false
	recording = is_open()
	set_physics_process(recording)
	performance_history.clear()
	history.clear()
	trace_changed.emit()


func browse(amount: int) -> void:
	if not is_open() or not history.count or _stepping or UIRouter.is_blocking():
		return
	if not _owns_pause and not _postmortem:
		toggle_pause()
	if _owns_pause or _postmortem:
		history.offset = clampi(history.offset + amount, 0, history.count - 1)
		trace_changed.emit()


func pressed_during_pause(action: StringName) -> bool:
	return _stepping and history.newly_held(action)


func step_once() -> void:
	if recording and _owns_pause and not _stepping and not UIRouter.is_blocking():
		_step_pending = true


# physics_frame précède les callbacks physiques et le traitement des timers.
# On libère un seul tick, même si plusieurs ticks partagent le même rendu.
func _begin_tick() -> void:
	if not _owns_pause:
		return
	if _stepping:
		_stepping = false
		PauseCoordinator.resume(PauseCoordinator.DEBUG)
		trace_changed.emit()
	elif _step_pending:
		_step_pending = false
		if not UIRouter.is_blocking():
			_stepping = true
			PauseCoordinator.suspend(PauseCoordinator.DEBUG)


func _physics_process(_delta: float) -> void:
	if recording and not get_tree().paused:
		history.capture(get_tree().get_first_node_in_group(GameGroups.PLAYER) as Player)


func release_pause() -> void:
	if _owns_pause:
		_step_pending = false
		_stepping = false
		history.offset = 0
		_owns_pause = false
		PauseCoordinator.release(PauseCoordinator.DEBUG)
		_refresh_status()
		trace_changed.emit()


func quick_save() -> void:
	if not _available:
		return
	var world := get_tree().current_scene as World
	if world == null or not world.can_restore(GameState.level_id, GameState.room_cell):
		_refresh_status("F5 // NO ACTIVE ROOM")
		return
	_refresh_status("F5 // DEBUG SAVED" if GameState.save_to(QUICK_PATH, world.player.health.current) else "F5 // SAVE FAILED")


func quick_load() -> void:
	if not _available:
		return
	var world := get_tree().current_scene as World
	if world == null or UIRouter.is_blocking() or (get_tree().paused and not _owns_pause):
		_refresh_status("F9 // NO ACTIVE ROOM")
		return
	var saved := GameState.read_save(QUICK_PATH, world.can_restore)
	if saved.is_empty():
		_refresh_status("F9 // MISSING OR INVALID DEBUG SAVE")
		return
	_reset_trace()
	var level_id: String = saved.level_id
	var cell: Vector2i = saved.cell
	var loaded := await world.travel_to(level_id, cell, RoomExit.Direction.NONE, saved)
	_refresh_status("F9 // DEBUG LOADED" if loaded else "F9 // MISSING OR INVALID DEBUG SAVE")


func _on_hit_resolved(_result: HitResult) -> void:
	_hit_count += 1


func _on_perfect_dodge(_result: HitResult) -> void:
	_perfect_dodge_count += 1


func owns_pause() -> bool:
	return _owns_pause


func _on_debug_layer_requested(wanted: bool) -> void:
	visible = _available and wanted


func _on_pause_reason_acquired(reason: StringName) -> void:
	if reason != PauseCoordinator.DEBUG and _owns_pause:
		release_pause()


func _process(_delta: float) -> void:
	if recording:
		performance_history.sample(Time.get_ticks_usec())


func finish_run() -> void:
	if not _available:
		return
	if recording:
		history.capture(get_tree().get_first_node_in_group(GameGroups.PLAYER) as Player)
	_postmortem = true
	if is_open():
		toggle()


func leave_result() -> void:
	if _postmortem:
		_reset_trace()


func request_report() -> void:
	if export_report().is_empty():
		_refresh_status("EXPORT FAILED")


func export_report() -> String:
	if not _available:
		return ""
	var frames: Array = []
	for age in range(history.count - 1, -1, -1):
		frames.append(history.at(age))
	var report := {
		"version": 1, "utc": Time.get_datetime_string_from_system(true),
		"godot": Engine.get_version_info().string, "level": GameState.level_id,
		"room": [GameState.room_cell.x, GameState.room_cell.y],
		"ui": UIRouter.inspect_ui(), "combat": get_counters(),
		"performance": performance_history.snapshot(), "physics_frames": frames,
		"selected_age": history.offset, "postmortem": _postmortem,
		"fps": Engine.get_frames_per_second(),
		"physics_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
	}
	var path := "user://diagnostic_%d_%d.json" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify(report, "  ")):
		_refresh_status("EXPORT FAILED")
		return ""
	file.close()
	_refresh_status("SAVED  " + path)
	return path
