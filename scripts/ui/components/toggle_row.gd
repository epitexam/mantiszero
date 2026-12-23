class_name ToggleRow
extends HBoxContainer

signal toggled(on: bool)

const Signals := preload("res://scripts/components/signal_link.gd")

@export var label_text := "Option":
	set(value):
		label_text = value
		accessibility_name = value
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
	Signals.attach(_off.pressed, _on_button_pressed.bind(false))
	Signals.attach(_on.pressed, _on_button_pressed.bind(true))
	Signals.attach(focus_entered, queue_redraw)
	Signals.attach(focus_entered, UIAudio.play_focus_tick)
	Signals.attach(focus_exited, queue_redraw)
	_refresh()


func _on_button_pressed(on: bool) -> void:
	UIAudio.play_slider_detent()
	set_on(on)


func row_activate() -> void:
	UIAudio.play_slider_detent()
	set_on(not is_on)


func row_adjust(direction: int) -> void:
	UIAudio.play_slider_detent()
	set_on(direction > 0)


func _gui_input(event: InputEvent) -> void:
	MenuRowInput.handle(self, event, row_adjust, row_activate)


func _draw() -> void:
	MenuRowInput.draw_focus(self, UiTokens.PRIMARY)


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
	accessibility_description = tr("ON") if is_on else tr("OFF")
