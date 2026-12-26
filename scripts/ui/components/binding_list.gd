class_name BindingList
extends VBoxContainer

# Liste de bindings remappables (N06/N07).
# Capture la prochaine touche via _input (avant la GUI), refuse les touches
# réservées, remplace un conflit existant, et signale les modifications non
# sauvegardées. La persistance reste à la charge de l'écran hôte.

signal dirty_changed(dirty: bool)
signal status_changed(text: String)

const Signals := preload("res://scripts/components/signal_link.gd")

const GAMEPLAY_GROUPS := {
	"MOVEMENT": [&"move_left", &"move_right", &"move_up", &"move_down"],
	"ACTION": [&"jump", &"attack", &"heavy", &"guard", &"dodge", &"dash"],
	"SYSTEM": [&"pause"],
}

const MENU_GROUPS := {
	"NAVIGATION": [&"ui_up", &"ui_down", &"ui_left", &"ui_right"],
	"VALIDATION": [&"ui_accept", &"ui_cancel"],
}

@onready var _column_header: HBoxContainer = $ColumnHeader
@onready var _rows: VBoxContainer = %Rows

var _actions: Array[StringName] = []
var _binding_buttons: Array[Button] = []
var _row_boxes: Array[BoxContainer] = []
var _stacked := false
var _capturing := false
var _capture_button: Button
var _capture_action: StringName
var _capture_slot := 0
var _dirty := false
var _initial: Dictionary[StringName, Array] = {}


func setup(actions: Array, groups: Dictionary) -> void:
	_actions.assign(actions)
	_remember()
	for child in _rows.get_children():
		child.queue_free()
	_binding_buttons.clear()
	_row_boxes.clear()
	for group_title: String in groups:
		_add_group_header(tr(group_title))
		for action: StringName in groups[group_title]:
			if action in _actions:
				_add_binding_row(action)
	_apply_layout()
	refresh()


func is_dirty() -> bool:
	return _dirty


func _remember() -> void:
	_initial.clear()
	for action: StringName in _actions:
		_initial[action] = InputMap.action_get_events(action)


func apply() -> bool:
	if SettingsManager.save_input_overrides(_actions) != OK:
		status_changed.emit(tr("SAVE FAILED"))
		return false
	mark_clean()
	status_changed.emit(tr("INPUT SAVED"))
	return true


func mark_clean() -> void:
	_remember()
	_dirty = false
	dirty_changed.emit(false)


func reset_bindings() -> void:
	SettingsManager.reset_bindings(_actions)
	_dirty = true
	dirty_changed.emit(true)
	refresh()
	status_changed.emit(tr("DEFAULTS RESTORED"))


func refresh() -> void:
	for button in _binding_buttons:
		var action: StringName = button.get_meta(&"action")
		var slot: int = button.get_meta(&"slot")
		var events := InputMap.action_get_events(action)
		button.text = (
			InputBindingRegistry.event_label(events[slot])
			if slot < events.size() else "—")


func get_row_controls() -> Array[Control]:
	var controls: Array[Control] = []
	for button in _binding_buttons:
		controls.append(button)
	return controls


func _add_group_header(title: String) -> void:
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"SectionTitle"
	label.custom_minimum_size = Vector2(0, 28)
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_rows.add_child(label)


func _add_binding_row(action: StringName) -> void:
	var row := BoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)

	var label := Label.new()
	label.text = InputBindingRegistry.action_label(action)
	label.theme_type_variation = &"BodyMD"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 8)
	buttons.add_child(_make_binding_button(action, 0))
	buttons.add_child(_make_binding_button(action, 1))
	row.add_child(buttons)
	_rows.add_child(row)
	_row_boxes.append(row)


func _make_binding_button(action: StringName, slot: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(96, 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.theme_type_variation = &"MenuButtonSecondary"
	button.set_meta(&"action", action)
	button.set_meta(&"slot", slot)
	Signals.attach(button.pressed, _on_binding_pressed.bind(button))
	Signals.attach(button.focus_exited, _on_binding_focus_exited.bind(button))
	_binding_buttons.append(button)
	return button


func _ready() -> void:
	Signals.attach(EventBus.controller_disconnected, _on_controller_disconnected)
	Signals.attach(get_tree().root.size_changed, _apply_layout)
	Signals.attach(SettingsManager.settings_changed, _apply_layout.unbind(1))
	_apply_layout()


func _apply_layout() -> void:
	if not is_node_ready() or not is_inside_tree():
		return
	_stacked = UiLayout.is_compact(get_tree())
	_column_header.visible = not _stacked
	var separation := 4 if _stacked else 8
	for row in _row_boxes:
		if is_instance_valid(row):
			UiLayout.configure_box(row, _stacked, separation)


func _on_binding_focus_exited(button: Button) -> void:
	if _capturing and _capture_button == button:
		_clear_capture()
		status_changed.emit(tr("CANCELLED"))


func _on_controller_disconnected() -> void:
	if _capturing:
		_clear_capture()
		status_changed.emit(tr("CANCELLED"))


func _on_binding_pressed(button: Button) -> void:
	if _capturing:
		if _capture_button == button:
			return
		_clear_capture()
	_capturing = true
	_capture_button = button
	_capture_action = button.get_meta(&"action")
	_capture_slot = button.get_meta(&"slot")
	button.text = "LISTENING…"
	status_changed.emit(tr("PRESS A KEY OR BUTTON (ESC TO CANCEL)"))
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if not _capturing:
		return
	if not is_visible_in_tree():
		_stop_capture("CANCELLED")
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
	elif event is InputEventJoypadButton:
		if not (event as InputEventJoypadButton).pressed:
			return
	else:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		_stop_capture(tr("CANCELLED"))
		return
	_apply_capture(_physical_only(event))


func _physical_only(event: InputEvent) -> InputEvent:
	if not (event is InputEventKey):
		return event
	var key := (event as InputEventKey).duplicate() as InputEventKey
	key.keycode = KEY_NONE
	key.key_label = KEY_NONE
	key.unicode = 0
	return key


func _apply_capture(event: InputEvent) -> void:
	if InputBindingRegistry.is_reserved(event):
		_stop_capture(tr("RESERVED KEY"))
		return
	var result := InputBindingRegistry.rebind_with_swap(_capture_action, _capture_slot, event)
	if result[&"ok"] != true:
		var blocked: StringName = result[&"swapped"]
		_stop_capture(tr("CONFLICT: %s") % InputBindingRegistry.action_label(blocked))
		return
	var swapped: StringName = result[&"swapped"]
	MenuInput.ensure_defaults()
	_dirty = true
	dirty_changed.emit(true)
	var status := tr("BINDING UPDATED")
	if swapped != &"":
		status = tr("SWAPPED WITH %s") % InputBindingRegistry.action_label(swapped)
	_stop_capture(status)


func _stop_capture(status: String) -> void:
	if is_instance_valid(_capture_button) and _capture_button.is_visible_in_tree():
		_capture_button.grab_focus()
	_clear_capture()
	status_changed.emit(status)


func _clear_capture() -> void:
	_capturing = false
	_capture_button = null
	set_process_input(false)
	refresh()


func _exit_tree() -> void:
	set_process_input(false)
	if _dirty:
		for action: StringName in _actions:
			InputBindingRegistry.apply_events(action, _initial[action])
		SettingsManager.settings_changed.emit(&"input")
