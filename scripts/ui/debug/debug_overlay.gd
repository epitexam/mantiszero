class_name DebugOverlay
extends DebugOverlayContract

const Signals := preload("res://scripts/components/signal_link.gd")

# Vue N08 : barre de contrôle, mode complet en 3 colonnes, mode compact.
# Rafraîchissement throttlé à ~10 Hz, uniquement quand le panneau est visible.

const PerformanceGraph := preload("res://scripts/ui/debug/performance_graph.gd")
const FrameStrip := preload("res://scripts/ui/debug/frame_strip.gd")
const HistoryProvider := preload("res://scripts/ui/debug/providers/history_provider.gd")
const UiProvider := preload("res://scripts/ui/debug/providers/ui_provider.gd")
const SECTION_PATH := "res://scenes/ui/debug/debug_section.tscn"

@onready var _top_bar: Control = $TopBar
@onready var _field_keys: Label = $FieldKeys
@onready var _restore_button: Button = $TopBar/TopMargin/TopRow/Restore
@onready var _close_button: Button = $TopBar/TopMargin/TopRow/Close
@onready var _full_view: Control = %FullView
@onready var _compact_view: Control = %CompactView
@onready var _left: VBoxContainer = %LeftColumn
@onready var _center: VBoxContainer = %CenterColumn
@onready var _right: VBoxContainer = %RightColumn
@onready var _mode_button: Button = %ModeButton
@onready var _scene_label: Label = %SceneLabel
@onready var _layers_label: Label = %LayersLabel
@onready var _perf_strip: Label = %PerfStrip
@onready var _compact_title: Label = %CompactTitle
@onready var _compact_body: Label = %CompactBody
@onready var _filter: LineEdit = %Filter

var _section_scene: PackedScene
var _providers: Array[DebugProvider] = []
var _sections: Array[DebugSection] = []
var _static_sections: Array[DebugSection] = []
var _provider_sections: Dictionary[StringName, DebugSection] = {}
var _camera_provider: CameraProvider
var _focus_controller: MenuFocusController
var _extra_buttons: Array[Button] = []
var _compact_index := 0
var _refresh_at := 0
var _strip: Control
var _graph: PerformanceGraph
var _homes: Dictionary[DebugSection, VBoxContainer] = {}
var _floating: Dictionary[DebugSection, ScrollContainer] = {}
var _drag: Control
var _grab := Vector2.ZERO
@onready var _floating_layer := Control.new()


func _ready() -> void:
	_section_scene = load(SECTION_PATH) as PackedScene
	Signals.attach(_restore_button.pressed, reopen_all)
	Signals.attach(_close_button.pressed, Debug.toggle)
	_compact_title.mouse_filter = Control.MOUSE_FILTER_STOP
	_compact_title.mouse_default_cursor_shape = Control.CURSOR_MOVE
	Signals.attach(_compact_title.gui_input, _compact_input)
	Signals.attach(_mode_button.pressed, _on_mode_pressed)
	Signals.attach(_filter.text_changed, _on_filter_changed)
	Signals.attach(_filter.gui_input, _on_filter_gui_input)
	Signals.attach(get_tree().root.size_changed, _refresh_compact_bounds)
	_refresh_compact_bounds()
	_floating_layer.name = "Floating"
	_floating_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floating_layer)
	_floating_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Signals.attach(resized, _fit_windows)
	Signals.attach(visibility_changed, _cancel_drag)
	_build_sections()
	Signals.attach(Debug.trace_changed, _refresh)
	set_compact(false)


func _refresh_compact_bounds() -> void:
	_compact_view.size.x = minf(704.0, get_viewport_rect().size.x - 32.0)
	_compact_view.position = _bounded(_compact_view.position, _compact_view.size)


func _bounded(point: Vector2, dimensions: Vector2) -> Vector2:
	return point.clamp(Vector2(0, 62), (size - dimensions).max(Vector2(0, 62)))


func _compact_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_drag = _compact_view
		_grab = _compact_title.global_position - _compact_view.global_position + click.position


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if Time.get_ticks_msec() < _refresh_at:
		return
	_refresh_at = Time.get_ticks_msec() + 100
	_refresh()


func set_compact(compact: bool, field := false) -> void:
	_cancel_drag()
	_field_keys.visible = field
	_top_bar.visible = not field
	_floating_layer.visible = not compact and not field
	_full_view.visible = not compact and not field
	_compact_view.visible = compact
	_mode_button.text = "[F11] FULL MODE" if compact else "[F11] COMPACT"
	_refresh()


func cycle_section() -> void:
	if not _compact_view.visible or _providers.is_empty():
		return
	_compact_index = (_compact_index + 1) % _providers.size()
	_update_compact()


func reopen_all() -> void:
	_cancel_drag()
	_filter.clear()
	_compact_view.position = Vector2(16, 64)
	for section in _homes:
		var column: VBoxContainer = _homes[section]
		if _floating.has(section):
			section.reparent(column, false)
			_floating[section].queue_free()
		var _matches := section.apply_filter("")
		section.show()
		section.set_collapsed(false)
		column.move_child(section, -1)
	_floating.clear()
	_focus_controller.refresh_neighbors()
	for scroll: ScrollContainer in [$FullView/Columns/LeftScroll, $FullView/Columns/CenterScroll, $FullView/Columns/RightScroll]:
		scroll.scroll_vertical = 0
	_refresh()


func _start_drag(section: DebugSection, grab: Vector2) -> void:
	_drag = section
	_grab = grab


func _cancel_drag() -> void:
	_drag = null


func _close_section(section: DebugSection) -> void:
	_cancel_drag()
	section.hide()
	if _floating.has(section):
		_floating[section].hide()
	_focus_controller.refresh_neighbors()


func _input(event: InputEvent) -> void:
	if _drag == null:
		return
	var click := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if click and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		_cancel_drag()
	elif motion:
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_cancel_drag()
			return
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * motion.position - _grab
		if _drag == _compact_view:
			_drag.position = _bounded(point, _drag.size)
		else:
			_float_section(_drag as DebugSection, point)
		get_viewport().set_input_as_handled()


func _float_section(section: DebugSection, point: Vector2) -> void:
	if not _floating.has(section):
		var window := ScrollContainer.new()
		window.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		window.size.x = section.size.x + 10
		_floating_layer.add_child(window)
		_floating[section] = window
		section.reparent(window, false)
		_focus_controller.refresh_neighbors()
	var panel: ScrollContainer = _floating[section]
	panel.move_to_front()
	panel.position = point
	_fit_windows()


func _fit_windows() -> void:
	for section in _floating:
		var panel: ScrollContainer = _floating[section]
		panel.size = Vector2(minf(panel.size.x, size.x), minf(section.get_combined_minimum_size().y, maxf(48, size.y - 72)))
		panel.position = _bounded(panel.position, panel.size)


func refresh_layers() -> void:
	_update_layers_label()


func focus_filter() -> void:
	_filter.grab_focus()


func _on_filter_changed(_text: String) -> void:
	for section in _sections:
		var _matches := section.apply_filter(_filter.text)
	for section in _static_sections:
		var _matches := section.apply_filter(_filter.text)


func _on_filter_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_filter.text = ""
		_filter.release_focus()
		_filter.accept_event()


func apply_camera_profile(index: int) -> void:
	if _camera_provider != null:
		_camera_provider.apply(index)


func _build_sections() -> void:
	_add_provider(PerformanceProvider.new(), "01", _left)
	var perf := _provider_sections[&"performance"]
	_graph = PerformanceGraph.new()
	perf.add_extra(_graph)
	_add_provider(PlayerProvider.new(), "02", _left)
	_add_provider(CombatProvider.new(), "03", _center)
	_add_provider(HistoryProvider.new(), "09", _center)
	var trace := _provider_sections[&"history"]
	_strip = FrameStrip.new()
	trace.add_extra(_strip)
	(trace.get_node("%Body") as VBoxContainer).move_child(trace.get_node("%Extra"), 1)
	_add_provider(SceneProvider.new(), "04", _right)
	_add_provider(UiProvider.new(), "10", _right)
	_build_legend()
	_build_keys()
	_build_camera()
	_build_actions()
	_setup_focus()


func _add_provider(provider: DebugProvider, index: String,
		column: VBoxContainer) -> void:
	var section := _new_section(provider.get_title(), index, column)
	_providers.append(provider)
	_sections.append(section)
	_provider_sections[provider.get_id()] = section


func _new_section(title: String, index: String, column: VBoxContainer) -> DebugSection:
	var section := _section_scene.instantiate() as DebugSection
	column.add_child(section)
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.setup(title, index)
	_homes[section] = column
	Signals.attach(section.drag_requested, _start_drag)
	Signals.attach(section.close_requested, _close_section)
	return section


func _build_legend() -> void:
	var section := _new_section("LEGEND", "05", _right)
	_static_sections.append(section)
	_add_legend_chip(section, UiTokens.DEBUG_HURTBOX, "HURTBOX")
	_add_legend_chip(section, UiTokens.DEBUG_PUSHBOX, "PUSHBOX")
	_add_legend_chip(section, UiTokens.DEBUG_HITBOX, "ACTIVE HIT")
	_add_legend_chip(section, UiTokens.DEBUG_PERCEPTION, "PERCEPTION")
	_add_legend_chip(section, UiTokens.OUTLINE, "MUTED")
	_add_legend_chip(section, UiTokens.DEBUG_WARN, "WARNING")
	_add_legend_chip(section, UiTokens.ERROR, "CRITICAL")


func _add_legend_chip(section: DebugSection, color: Color, label_text: String) -> void:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override(&"separation", 8)
	var swatch := ColorRect.new()
	swatch.color = color
	swatch.custom_minimum_size = Vector2(8, 8)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(swatch)
	var label := Label.new()
	label.text = label_text
	label.theme_type_variation = &"DebugValue"
	chip.add_child(label)
	section.add_extra(chip)


func _build_keys() -> void:
	var section := _new_section("DEBUG KEYS", "06", _right)
	_static_sections.append(section)
	var rows: Array[DebugRow] = [
		DebugRow.make("CTRL + F12", "EXPORT JSON"),
		DebugRow.make("F3", "TOGGLE PANEL"),
		DebugRow.make("F11 / F10", "MODE / CYCLE"),
		DebugRow.make("SHIFT + F3", "COMBAT VIEW"),
		DebugRow.make("F2 / F12", "ENTITY BARS / DODGE"),
		DebugRow.make("F1 / F4", "BOXES / VELOCITIES"),
		DebugRow.make("F6 / F8", "PAUSE / REOPEN"),
		DebugRow.make("INS", "STEP ONE TICK"),
		DebugRow.make("PGUP / PGDN", "OLDER / NEWER"),
		DebugRow.make("END", "LATEST"),
		DebugRow.make("F7", "FILTER"),
		DebugRow.make("F5 / F9", "SAVE / LOAD"),
		DebugRow.make("1-7", "CAMERA PROFILE"),
	]
	section.update_rows(rows)


func _build_camera() -> void:
	_camera_provider = CameraProvider.new()
	_add_provider(_camera_provider, "07", _right)
	var section := _provider_sections[_camera_provider.get_id()]
	for index in _camera_provider.get_profiles().size():
		var profile := _camera_provider.get_profiles()[index]
		var button := Button.new()
		button.text = "%d - %s" % [index + 1, profile.display_name]
		button.theme_type_variation = &"MenuButtonSecondary"
		Signals.attach(button.pressed, _on_camera_profile.bind(index))
		section.add_extra(button)
		_extra_buttons.append(button)


func _build_actions() -> void:
	var section := _new_section("ACTIONS", "08", _right)
	_static_sections.append(section)
	var rows: Array[DebugRow] = [DebugRow.make("DEV ONLY", "USE WITH CARE")]
	section.update_rows(rows)
	_add_action_button(section, "EXPORT JSON", Debug.request_report)
	_add_action_button(section, "SAVE STATE", func() -> void: Debug.quick_save())
	_add_action_button(section, "LOAD STATE", Debug.quick_load)
	_add_action_button(section, "MISSION CLEAR",
		func() -> void: EventBus.mission_completed.emit(GameState.run_stats))


func _add_action_button(section: DebugSection, label: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.theme_type_variation = &"MenuButtonSecondary"
	Signals.attach(button.pressed, callback)
	section.add_extra(button)
	_extra_buttons.append(button)


# Chaîne de focus manette du panneau : mode, profils caméra, actions.
# Les boutons de fermeture de section restent à la souris pour éviter les
# arrêts sur des contrôles masqués quand une section est fermée.
func _setup_focus() -> void:
	if _focus_controller != null:
		_focus_controller.queue_free()
	_focus_controller = MenuFocusController.new()
	_focus_controller.name = "DebugFocusController"
	add_child(_focus_controller)
	var rows: Array = [MenuRow.for_button(_mode_button)]
	for button in _extra_buttons:
		rows.append(MenuRow.for_button(button))
	_focus_controller.register_rows(rows)


func _refresh() -> void:
	_update_layers_label()
	if _field_keys.visible:
		return
	_update_scene_label()
	if _compact_view.visible:
		_update_compact()
		_update_perf_strip()
		return
	_strip.queue_redraw()
	_fit_windows()
	for provider in _providers:
		var section: DebugSection = _provider_sections.get(provider.get_id())
		if section != null and section.visible:
			var rows := provider.collect()
			if provider.get_id() == &"performance":
				var metrics: Dictionary = Debug.performance_history.snapshot()
				_graph.samples = metrics.intervals_ms
				_graph.queue_redraw()
				rows.append(DebugRow.make("10s P95 / PEAK", "%.1f / %.1f ms" % [metrics.p95_ms, metrics.peak_ms]))
			section.update_rows(rows)


func _update_compact() -> void:
	if not _compact_view.visible or _providers.is_empty():
		return
	_compact_index = clampi(_compact_index, 0, _providers.size() - 1)
	var provider := _providers[_compact_index]
	var parts: Array[String] = []
	for row in provider.collect():
		parts.append("%s: %s" % [row.label, row.value])
	_compact_title.text = provider.get_title()
	_compact_body.text = "  |  ".join(parts)


func _update_perf_strip() -> void:
	_perf_strip.text = "FPS %.1f · %.1fMS · DRAW %d" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
	]


func _update_scene_label() -> void:
	_scene_label.text = "SECTOR %s // ROOM %d,%d" % [
		GameState.level_id.to_upper().replace("_", " "),
		GameState.room_cell.x,
		GameState.room_cell.y,
	]


func _update_layers_label() -> void:
	var parts: Array[String] = []
	const KEYS := {&"boxes": "F1 BOX", &"labels": "F2 BAR", &"ai": "F12 DODGE", &"velocities": "F4 V"}
	for layer_name: StringName in KEYS:
		var state := "ON" if Debug.is_layer_enabled(layer_name) else "OFF"
		parts.append("%s:%s" % [KEYS[layer_name], state])
	_layers_label.text = " ".join(parts)
	_field_keys.text = "%s   /   %s   /   F6 PAUSE   /   F11 PANELS" % [parts[1], parts[2]]


func _on_mode_pressed() -> void:
	Debug.toggle_mode()


func _on_camera_profile(index: int) -> void:
	apply_camera_profile(index)
