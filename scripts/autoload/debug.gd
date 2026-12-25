extends CanvasLayer

# Autoload "Debug" : façade du panneau N08 (télémétrie, calques de dessin,
# actions de debug, profils caméra). Les sous-systèmes vivent dans
# scripts/debug/ : temps, enregistreur, hôte overlay, raccourcis, actions
# rapides et export de rapport. Isolé de l'UI de jeu et actif uniquement en
# build de debug : OS.is_debug_build() est faux dans un export release.
# Ne jamais libérer cet autoload au runtime (doc Godot 4.8 : crash moteur).

signal overlay_toggled(is_visible: bool)
signal mode_changed(compact: bool)
signal layer_changed(layer: StringName, enabled: bool)
signal trace_changed

const Trace := preload("res://scripts/autoload/trace_contracts.gd")
const World := preload("res://scripts/levels/world_manager.gd")
const Signals := preload("res://scripts/components/signal_link.gd")
const TimeControls := preload("res://scripts/debug/debug_time_controls.gd")
const Recorder := preload("res://scripts/debug/debug_recorder.gd")
const OverlayHost := preload("res://scripts/debug/debug_overlay_host.gd")
const ReportExporter := preload("res://scripts/debug/debug_report_exporter.gd")
const QuickActions := preload("res://scripts/debug/debug_quick_actions.gd")
const Shortcuts := preload("res://scripts/debug/debug_shortcuts.gd")

const PERFORMANCE_PATH := "res://scripts/ui/debug/performance_history.gd"
const HISTORY_PATH := "res://scripts/ui/debug/frame_history.gd"
const OVERLAY_PATH := "res://scenes/ui/debug/debug_overlay.tscn"
const QUICK_PATH := QuickActions.QUICK_PATH

enum Mode { FULL, COMPACT, FIELD }

var _time_controls := TimeControls.new()
var _recorder := Recorder.new()
var _overlay_host := OverlayHost.new()
var _postmortem := false
var _available := false
var _ui_blocking := false

var recording: bool:
	get:
		return _recorder.recording
	set(value):
		_recorder.recording = value

var history: Trace.Frames:
	get:
		return _recorder.history

var performance_history: Trace.PerformanceLog:
	get:
		return _recorder.performance_history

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
	_recorder.setup(load(HISTORY_PATH) as GDScript, load(PERFORMANCE_PATH) as GDScript)
	Signals.attach(get_tree().scene_changed, _reset_trace)
	Signals.attach(get_tree().physics_frame, _begin_tick)
	_overlay_host.setup_status(self, Callable(self, "_refresh_status"))
	Signals.attach(EventBus.hit_resolved, _on_hit_resolved)
	Signals.attach(EventBus.perfect_dodge_performed, _on_perfect_dodge)
	Signals.attach(EventBus.result_opened, finish_run)
	Signals.attach(EventBus.result_closed, leave_result)
	Signals.attach(EventBus.debug_layer_requested, _on_debug_layer_requested)
	Signals.attach(PauseCoordinator.reason_acquired, _on_pause_reason_acquired)
	Signals.attach(EventBus.ui_blocking_changed, _on_ui_blocking_changed)


func is_available() -> bool:
	return _available


func overlay() -> DebugOverlayContract:
	return _overlay_host.overlay()


func mode() -> Mode:
	return _overlay_host.mode() as Mode


func status_label() -> Label:
	return _overlay_host.status()


func is_open() -> bool:
	var panel := _overlay_host.overlay()
	return panel != null and is_instance_valid(panel) and panel.visible


func toggle() -> void:
	if not _available:
		return
	var panel := _overlay_host.ensure_overlay(self, OVERLAY_PATH)
	if panel == null:
		return
	panel.visible = not panel.visible
	recording = panel.visible and not _postmortem
	set_physics_process(recording)
	if not _postmortem:
		_recorder.clear()
	trace_changed.emit()
	if not panel.visible:
		if _overlay_host.mode() == Mode.FIELD:
			set_mode(Mode.FULL)
		release_pause()
		_overlay_host.clear_status()
	overlay_toggled.emit(panel.visible)


func set_mode(mode_value: Mode) -> void:
	if not _available:
		return
	_overlay_host.set_mode(int(mode_value), self, OVERLAY_PATH)
	mode_changed.emit(mode_value == Mode.COMPACT)


func toggle_mode() -> void:
	set_mode(Mode.COMPACT if _overlay_host.mode() == Mode.FULL else Mode.FULL)


func cycle_section() -> void:
	if not _available:
		return
	_overlay_host.cycle_section()


func toggle_layer(layer_name: StringName) -> void:
	if not _available:
		return
	var enabled := _overlay_host.toggle_layer(layer_name)
	layer_changed.emit(layer_name, enabled)


func is_layer_enabled(layer_name: StringName) -> bool:
	return _available and _overlay_host.is_layer_enabled(layer_name)


func get_counters() -> Dictionary[StringName, int]:
	return _recorder.counters()


func _unhandled_input(event: InputEvent) -> void:
	if not _available or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.ctrl_pressed and key.physical_keycode == KEY_F12:
		request_report()
		get_viewport().set_input_as_handled()
		return
	if not visible or _ui_blocking:
		return
	if not key.pressed or key.echo:
		return
	if get_viewport().is_input_handled():
		return
	if event.is_action_pressed(&"debug_toggle"):
		if key.shift_pressed and not _postmortem and _overlay_host.mode() != Mode.FIELD:
			set_mode(Mode.FIELD)
			if not is_open():
				toggle()
		else:
			toggle()
		get_viewport().set_input_as_handled()
		return
	if not is_open():
		return
	var action := Shortcuts.action_for(key.physical_keycode)
	match action:
		&"toggle_mode":
			toggle_mode()
		&"cycle_section":
			cycle_section()
		&"toggle_boxes":
			toggle_layer(&"boxes")
		&"toggle_labels":
			toggle_layer(&"labels")
		&"toggle_velocities":
			toggle_layer(&"velocities")
		&"toggle_ai":
			toggle_layer(&"ai")
		&"toggle_pause":
			toggle_pause()
		&"step_once":
			step_once()
		&"browse_newer":
			browse(1)
		&"browse_older":
			browse(-1)
		&"browse_oldest":
			browse(-_recorder.history.count)
		&"focus_filter":
			_overlay_host.focus_filter()
		&"reopen_all":
			_overlay_host.reopen_all()
		&"quick_save":
			quick_save()
		&"quick_load":
			get_viewport().set_input_as_handled()
			await quick_load()
			return
		_:
			var slot := Shortcuts.camera_profile_for(key.physical_keycode)
			if slot >= 0:
				_overlay_host.apply_camera_profile(slot)
			else:
				return
	get_viewport().set_input_as_handled()


func _refresh_status(message := "") -> void:
	_overlay_host.refresh_status(message, _time_controls.owns_pause())


func toggle_pause() -> void:
	if not is_open() or _ui_blocking:
		return
	if _time_controls.owns_pause():
		release_pause()
	elif not get_tree().paused:
		if _time_controls.acquire_debug():
			_refresh_status()
			trace_changed.emit()


func _reset_trace() -> void:
	release_pause()
	if (_postmortem or get_tree().current_scene is MenuScreen) and is_open():
		toggle()
	_postmortem = false
	recording = is_open()
	set_physics_process(recording)
	_recorder.clear()
	trace_changed.emit()


func browse(amount: int) -> void:
	if not is_open() or not _recorder.history.count \
			or _time_controls.is_stepping() or _ui_blocking:
		return
	if not _time_controls.owns_pause() and not _postmortem:
		toggle_pause()
	if _time_controls.owns_pause() or _postmortem:
		_recorder.history.offset = clampi(
			_recorder.history.offset + amount, 0, _recorder.history.count - 1)
		trace_changed.emit()


func pressed_during_pause(action: StringName) -> bool:
	return _time_controls.is_stepping() and _recorder.history.newly_held(action)


func step_once() -> void:
	_time_controls.step_once(recording, _ui_blocking)


# physics_frame précède les callbacks physiques et le traitement des timers.
# On libère un seul tick, même si plusieurs ticks partagent le même rendu.
func _begin_tick() -> void:
	if _time_controls.begin_tick(_ui_blocking):
		trace_changed.emit()


func _physics_process(_delta: float) -> void:
	if recording and not get_tree().paused:
		_recorder.history.capture(
			get_tree().get_first_node_in_group(GameGroups.PLAYER) as Player)


func release_pause() -> void:
	if not _time_controls.release_pause():
		return
	if _recorder.history != null:
		_recorder.history.offset = 0
	_refresh_status()
	trace_changed.emit()


func quick_save() -> void:
	if not _available:
		return
	var world := get_tree().current_scene as World
	var message := QuickActions.save_message(world, true)
	if not message.is_empty():
		_refresh_status(message)


func quick_load() -> void:
	if not _available:
		return
	var world := get_tree().current_scene as World
	if world == null or _ui_blocking \
			or (get_tree().paused and not _time_controls.owns_pause()):
		_refresh_status("F9 // NO ACTIVE ROOM")
		return
	var saved := QuickActions.read_snapshot(world)
	if saved.is_empty():
		_refresh_status("F9 // MISSING OR INVALID DEBUG SAVE")
		return
	_reset_trace()
	var loaded := await QuickActions.travel_to_snapshot(world, saved)
	_refresh_status("F9 // DEBUG LOADED" if loaded else "F9 // MISSING OR INVALID DEBUG SAVE")


func _on_hit_resolved(_result: HitResult) -> void:
	_recorder.record_hit()


func _on_perfect_dodge(_result: HitResult) -> void:
	_recorder.record_perfect_dodge()


func owns_pause() -> bool:
	return _time_controls.owns_pause()


func _on_debug_layer_requested(wanted: bool) -> void:
	visible = _available and wanted


func _on_pause_reason_acquired(reason: StringName) -> void:
	if reason != PauseCoordinator.DEBUG and _time_controls.owns_pause():
		release_pause()


func _on_ui_blocking_changed(blocked: bool) -> void:
	_ui_blocking = blocked


func _process(_delta: float) -> void:
	if recording:
		_recorder.performance_history.sample(Time.get_ticks_usec())


func finish_run() -> void:
	if not _available:
		return
	if recording:
		_recorder.history.capture(
			get_tree().get_first_node_in_group(GameGroups.PLAYER) as Player)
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
	var path := ReportExporter.export(
		_recorder.history, _recorder.performance_history,
		get_counters(), _postmortem, UIRouter.inspect_ui())
	if path.is_empty():
		_refresh_status("EXPORT FAILED")
		return ""
	_refresh_status("SAVED  " + path)
	return path
