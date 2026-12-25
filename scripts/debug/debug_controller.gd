class_name DebugController
extends CanvasLayer

# Contrôleur du panneau N08 : façade d'activation, câblage des sous-systèmes
# et cycle de vie. L'autoload Debug en hérite ; l'isolation release repose
# sur OS.is_debug_build() et les sondes ResourceLoader.exists.

signal overlay_toggled(is_visible: bool)
signal mode_changed(compact: bool)
signal layer_changed(layer: StringName, enabled: bool)
signal trace_changed

const Trace := preload("res://scripts/autoload/trace_contracts.gd")
const World := preload("res://scripts/levels/world_manager.gd")
const Signals := preload("res://scripts/components/signal_link.gd")
const TimeControls := preload("res://scripts/debug/debug_time_controls.gd")
const Session := preload("res://scripts/debug/debug_session.gd")
const InputRouter := preload("res://scripts/debug/debug_input_router.gd")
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
var _session := Session.new()
var _input_router := InputRouter.new()
var _overlay_host := OverlayHost.new()
var _available := false
var _ui_blocking := false
var _ui_snapshot_provider := Callable()

var recording: bool:
	get:
		return _session.recording
	set(value):
		_session.recording = value

var history: Trace.Frames:
	get:
		return _session.history

var performance_history: Trace.PerformanceLog:
	get:
		return _session.performance_history

var _postmortem: bool:
	get:
		return _session.is_postmortem()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_physics_process(false)
	process_physics_priority = 10000
	_input_router.setup(self)
	Signals.attach(_input_router.report_requested, request_report)
	Signals.attach(_input_router.toggle_requested, _on_toggle_requested)
	Signals.attach(_input_router.action_requested, _on_shortcut_action)
	Signals.attach(_input_router.camera_profile_requested,
			_overlay_host.apply_camera_profile)
	_available = OS.is_debug_build() and ResourceLoader.exists(OVERLAY_PATH) \
			and ResourceLoader.exists(HISTORY_PATH) and ResourceLoader.exists(PERFORMANCE_PATH)
	_input_router.set_available(_available)
	if not _available:
		visible = false
		set_process(false)
		set_process_unhandled_input(false)
		return
	_session.setup(load(HISTORY_PATH) as GDScript, load(PERFORMANCE_PATH) as GDScript)
	Signals.attach(get_tree().scene_changed, _reset_trace)
	Signals.attach(get_tree().physics_frame, _begin_tick)
	_overlay_host.setup_status(self, Callable(self, "_refresh_status"))
	Signals.attach(EventBus.hit_resolved, _on_hit_resolved)
	Signals.attach(EventBus.perfect_dodge_performed, _on_perfect_dodge)
	Signals.attach(EventBus.result_opened, finish_run)
	Signals.attach(EventBus.result_closed, leave_result)
	Signals.attach(EventBus.debug_layer_requested, _on_debug_layer_requested)
	Signals.attach(EventBus.ui_blocking_changed, _on_ui_blocking_changed)
	Signals.attach(PauseCoordinator.reason_acquired, _on_pause_reason_acquired)


func set_ui_snapshot_provider(provider: Callable) -> void:
	_ui_snapshot_provider = provider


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
	recording = panel.visible and not _session.is_postmortem()
	set_physics_process(recording)
	_input_router.set_open(panel.visible)
	if not _session.is_postmortem():
		_session.clear()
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
	return _session.counters()


func _unhandled_input(event: InputEvent) -> void:
	_input_router.handle(event)


func _on_toggle_requested(field_mode: bool) -> void:
	if field_mode and not _session.is_postmortem() \
			and _overlay_host.mode() != Mode.FIELD:
		set_mode(Mode.FIELD)
		if not is_open():
			toggle()
	else:
		toggle()


func _on_shortcut_action(action: StringName) -> void:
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
			browse(-_session.history.count)
		&"focus_filter":
			_overlay_host.focus_filter()
		&"reopen_all":
			_overlay_host.reopen_all()
		&"quick_save":
			quick_save()
		&"quick_load":
			await quick_load()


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
	if _session.should_close_for_scene(get_tree().current_scene, is_open()):
		toggle()
	_session.reset_scene(is_open())
	set_physics_process(recording)
	trace_changed.emit()


func browse(amount: int) -> void:
	if not is_open() or not _session.history.count \
			or _time_controls.is_stepping() or _ui_blocking:
		return
	if not _time_controls.owns_pause() and not _session.is_postmortem():
		toggle_pause()
	if _time_controls.owns_pause() or _session.is_postmortem():
		_session.history.offset = clampi(
			_session.history.offset + amount, 0, _session.history.count - 1)
		trace_changed.emit()


func pressed_during_pause(action: StringName) -> bool:
	return _time_controls.is_stepping() and _session.history.newly_held(action)


func step_once() -> void:
	_time_controls.step_once(recording, _ui_blocking)


# physics_frame précède les callbacks physiques et le traitement des timers.
# On libère un seul tick, même si plusieurs ticks partagent le même rendu.
func _begin_tick() -> void:
	if _time_controls.begin_tick(_ui_blocking):
		trace_changed.emit()


func _physics_process(_delta: float) -> void:
	if recording and not get_tree().paused:
		_session.capture_player(get_tree())


func release_pause() -> void:
	if not _time_controls.release_pause():
		return
	if _session.history != null:
		_session.history.offset = 0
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
	_session.record_hit()


func _on_perfect_dodge(_result: HitResult) -> void:
	_session.record_perfect_dodge()


func owns_pause() -> bool:
	return _time_controls.owns_pause()


func _on_debug_layer_requested(wanted: bool) -> void:
	visible = _available and wanted


func _on_pause_reason_acquired(reason: StringName) -> void:
	if reason != PauseCoordinator.DEBUG and _time_controls.owns_pause():
		release_pause()


func _on_ui_blocking_changed(blocked: bool) -> void:
	_ui_blocking = blocked
	_input_router.set_blocked(blocked)


func _process(_delta: float) -> void:
	_session.record_performance()


func finish_run() -> void:
	if not _available:
		return
	if _session.finish_run(get_tree(), is_open()):
		toggle()


func leave_result() -> void:
	if _session.should_leave_result():
		_reset_trace()


func request_report() -> void:
	if export_report().is_empty():
		_refresh_status("EXPORT FAILED")


func export_report() -> String:
	if not _available:
		return ""
	var snapshot := {}
	if _ui_snapshot_provider.is_valid():
		var value: Variant = _ui_snapshot_provider.call()
		if value is Dictionary:
			snapshot = value
	var path := ReportExporter.export(
		_session.history, _session.performance_history,
		get_counters(), _session.is_postmortem(), snapshot)
	if path.is_empty():
		_refresh_status("EXPORT FAILED")
		return ""
	_refresh_status("SAVED  " + path)
	return path
