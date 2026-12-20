class_name SegmentedGroup
extends HBoxContainer

# Groupe de choix exclusif (ex. FENÊTRÉ / SANS BORD / PLEIN ÉCRAN).
# Les boutons sont générés depuis `options` pour rester data-driven.

signal option_selected(index: int)

@export var options: PackedStringArray = PackedStringArray(
	["WINDOWED", "BORDERLESS", "FULLSCREEN"])
@export var selected := 0

var _buttons: Array[Button] = []


func _ready() -> void:
	add_theme_constant_override(&"separation", 0)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_rebuild()


func row_activate() -> void:
	option_selected.emit(selected)


func row_adjust(direction: int) -> void:
	select(selected + direction)


func _gui_input(event: InputEvent) -> void:
	if not has_focus() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_left"):
		row_adjust(-1)
		accept_event()
	elif event.is_action_pressed(&"ui_right"):
		row_adjust(1)
		accept_event()
	elif event.is_action_pressed(&"ui_accept"):
		row_activate()
		accept_event()


func _draw() -> void:
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size), UiTokens.PRIMARY, false, 2.0)


func select(index: int, emit_signal := true) -> void:
	if index < 0 or index >= _buttons.size():
		return
	selected = index
	_refresh()
	if emit_signal:
		option_selected.emit(selected)


func get_focus_control() -> Control:
	return _buttons[0] if not _buttons.is_empty() else null


func _rebuild() -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	for index in options.size():
		var button := Button.new()
		button.text = options[index]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, UiTokens.MIN_TARGET_HEIGHT)
		button.pressed.connect(select.bind(index))
		add_child(button)
		_buttons.append(button)
	_refresh()


func _refresh() -> void:
	for index in _buttons.size():
		_buttons[index].theme_type_variation = (
			&"SegmentCellActive" if index == selected else &"SegmentCell")
