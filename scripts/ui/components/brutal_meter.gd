class_name BrutalMeter
extends HBoxContainer

# Jauge segmentée néo-brutaliste : − / segments cliquables / + / valeur.
# Navigation clavier : [←→] quand un enfant de la jauge a le focus.

signal value_changed(value: int)

@export var max_value := 10
@export var value := 8
@export var percent_format := true

@onready var _minus: Button = %Minus
@onready var _bars: HBoxContainer = %Bars
@onready var _plus: Button = %Plus
@onready var _output: Label = %Output

var _segments: Array[Panel] = []


func _ready() -> void:
	_minus.focus_mode = Control.FOCUS_NONE
	_plus.focus_mode = Control.FOCUS_NONE
	_minus.pressed.connect(_step.bind(-1))
	_plus.pressed.connect(_step.bind(1))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_rebuild()
	_update()


func row_activate() -> void:
	set_value(value + 1)


func row_adjust(direction: int) -> void:
	set_value(value + direction)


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


func set_value(new_value: int, emit_signal := true) -> void:
	value = clampi(new_value, 0, max_value)
	_update()
	if emit_signal:
		value_changed.emit(value)


func _step(direction: int) -> void:
	set_value(value + direction)


func _rebuild() -> void:
	for segment in _segments:
		segment.queue_free()
	_segments.clear()
	for index in max_value:
		var segment := Panel.new()
		segment.custom_minimum_size = Vector2(0, 20)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.mouse_filter = Control.MOUSE_FILTER_STOP
		segment.gui_input.connect(_on_segment_input.bind(index + 1))
		_bars.add_child(segment)
		_segments.append(segment)


func _update() -> void:
	for index in _segments.size():
		var variation: StringName = &"MeterSegmentActive" if index < value else &"MeterSegment"
		_segments[index].theme_type_variation = variation
	if max_value <= 0:
		return
	if percent_format:
		_output.text = "%d%%" % roundi(100.0 * value / max_value)
	else:
		_output.text = "%d/%d" % [value, max_value]


func _on_segment_input(event: InputEvent, segment_value: int) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			set_value(segment_value)
			accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not (focused == self or is_ancestor_of(focused)):
		return
	if event.is_action_pressed(&"ui_left"):
		set_value(value - 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_right"):
		set_value(value + 1)
		get_viewport().set_input_as_handled()
