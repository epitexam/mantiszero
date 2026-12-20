class_name DebugOverlay
extends Control

# Vue N08 : barre de contrôle, mode complet en 3 colonnes, mode compact.
# Rafraîchissement throttlé à ~10 Hz, uniquement quand le panneau est visible.

const SECTION_PATH := "res://scenes/ui/debug/debug_section.tscn"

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


func _ready() -> void:
	_section_scene = load(SECTION_PATH) as PackedScene
	_mode_button.pressed.connect(_on_mode_pressed)
	_filter.text_changed.connect(_on_filter_changed)
	_filter.gui_input.connect(_on_filter_gui_input)
	get_tree().root.size_changed.connect(_refresh_compact_bounds)
	_refresh_compact_bounds()
	_build_sections()
	Debug.trace_changed.connect(_refresh)
	set_compact(false)


func _refresh_compact_bounds() -> void:
	_compact_view.offset_right = minf(720.0, get_viewport_rect().size.x - 16.0)


func _process(_delta: float) -> void:
	if not visible:
		return
	if Time.get_ticks_msec() < _refresh_at:
		return
	_refresh_at = Time.get_ticks_msec() + 100
	_refresh()


func set_compact(compact: bool) -> void:
	_full_view.visible = not compact
	_compact_view.visible = compact
	_mode_button.text = "[F11] FULL MODE" if compact else "[F11] COMPACT"
	_refresh()


func cycle_section() -> void:
	if not _compact_view.visible or _providers.is_empty():
		return
	_compact_index = (_compact_index + 1) % _providers.size()
	_update_compact()


func reopen_all() -> void:
	for section in _sections:
		section.visible = true
		section.set_collapsed(false)
	for section in _static_sections:
		section.visible = true
		section.set_collapsed(false)


func refresh_layers() -> void:
	_update_layers_label()


func focus_filter() -> void:
	_filter.grab_focus()


func _on_filter_changed(_text: String) -> void:
	for section in _sections:
		section.apply_filter(_filter.text)
	for section in _static_sections:
		section.apply_filter(_filter.text)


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
	_add_provider(PlayerProvider.new(), "02", _left)
	_add_provider(CombatProvider.new(), "03", _center)
	var trace := _add_provider(load("res://scripts/ui/debug/providers/history_provider.gd").new(), "09", _center)
	_strip = load("res://scripts/ui/debug/frame_strip.gd").new()
	trace.add_extra(_strip)
	(trace.get_node("%Body") as VBoxContainer).move_child(trace.get_node("%Extra"), 1)
	_add_provider(SceneProvider.new(), "04", _right)
	_build_legend()
	_build_keys()
	_build_camera()
	_build_actions()
	_setup_focus()


func _add_provider(provider: DebugProvider, index: String,
		column: VBoxContainer) -> DebugSection:
	var section := _new_section(provider.get_title(), index, column)
	_providers.append(provider)
	_sections.append(section)
	_provider_sections[provider.get_id()] = section
	return section


func _new_section(title: String, index: String, column: VBoxContainer) -> DebugSection:
	var section := _section_scene.instantiate() as DebugSection
	column.add_child(section)
	section.setup(title, index)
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
		DebugRow.make("F3", "TOGGLE PANEL"),
		DebugRow.make("F11 / F10", "MODE / CYCLE"),
		DebugRow.make("F1 F2 F4 F12", "LAYERS"),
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
	var section := _add_provider(_camera_provider, "07", _right)
	for index in _camera_provider.get_profiles().size():
		var profile := _camera_provider.get_profiles()[index]
		var button := Button.new()
		button.text = "%d - %s" % [index + 1, profile.display_name]
		button.theme_type_variation = &"MenuButtonSecondary"
		button.pressed.connect(_on_camera_profile.bind(index))
		section.add_extra(button)
		_extra_buttons.append(button)


func _build_actions() -> void:
	var section := _new_section("ACTIONS", "08", _right)
	_static_sections.append(section)
	var rows: Array[DebugRow] = [DebugRow.make("DEV ONLY", "USE WITH CARE")]
	section.update_rows(rows)
	_add_action_button(section, "SAVE STATE", func() -> void: Debug.quick_save())
	_add_action_button(section, "LOAD STATE", func() -> void: Debug.quick_load())
	_add_action_button(section, "MISSION CLEAR",
		func() -> void: EventBus.mission_completed.emit(GameState.run_stats))


func _add_action_button(section: DebugSection, label: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.theme_type_variation = &"MenuButtonSecondary"
	button.pressed.connect(callback)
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
	_strip.queue_redraw()
	for provider in _providers:
		var section := _provider_sections.get(provider.get_id()) as DebugSection
		if section != null and section.visible:
			section.update_rows(provider.collect())
	_update_compact()
	_update_perf_strip()
	_update_scene_label()
	_update_layers_label()


func _update_compact() -> void:
	if not _compact_view.visible or _providers.is_empty():
		return
	_compact_index = clampi(_compact_index, 0, _providers.size() - 1)
	var provider := _providers[_compact_index]
	var parts := PackedStringArray()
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
	var parts := PackedStringArray()
	for layer_name in [&"boxes", &"labels", &"velocities", &"ai"]:
		var state := "ON" if Debug.is_layer_enabled(layer_name) else "OFF"
		parts.append("%s:%s" % [String(layer_name).to_upper(), state])
	_layers_label.text = "  ".join(parts)


func _on_mode_pressed() -> void:
	Debug.toggle_mode()


func _on_camera_profile(index: int) -> void:
	apply_camera_profile(index)
