class_name ToggleRow
extends HBoxContainer

signal toggled(on: bool)

const Signals := preload("res://scripts/components/signal_link.gd")

@export var label_text := "Option":
	set(value):
		label_text = value
		if is_node_ready():
			_label.text = value

@export_multiline var description := "":
	set(value):
		description = value
		if is_node_ready():
			_apply_description()

@export var is_on := true:
	set(value):
		is_on = value
		if is_node_ready():
			_refresh()

@onready var _label: Label = %Label
@onready var _description: Label = %Description
@onready var _off: Button = %Off
@onready var _on: Button = %On


func _ready() -> void:
	_off.focus_mode = Control.FOCUS_NONE
	_on.focus_mode = Control.FOCUS_NONE
	_label.text = label_text
	_apply_description()
	Signals.attach(_off.pressed, set_on.bind(false))
	Signals.attach(_on.pressed, set_on.bind(true))
	Signals.attach(focus_entered, queue_redraw)
	Signals.attach(focus_exited, queue_redraw)
	_refresh()


func row_activate() -> void:
	set_on(not is_on)


func row_adjust(direction: int) -> void:
	set_on(direction > 0)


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


func set_on(value: bool, emit_signal := true) -> void:
	is_on = value
	_refresh()
	if emit_signal:
		toggled.emit(is_on)


func _apply_description() -> void:
	_description.text = description
	_description.visible = not description.is_empty()


func _refresh() -> void:
	_off.theme_type_variation = &"ToggleCellActive" if not is_on else &"ToggleCell"
	_on.theme_type_variation = &"ToggleCellActive" if is_on else &"ToggleCell"
