class_name ConfirmModal
extends Control

# Modale de confirmation bloquante.
# Focus trap strict entre CANCEL et CONFIRM ; CANCEL est pré-focalisé.
# Le fond est bloqué par le Control plein écran (mouse_filter STOP).

signal confirmed
signal cancelled

const Signals := preload("res://scripts/components/signal_link.gd")

@onready var _eyebrow: Label = %Eyebrow
@onready var _title: Label = %Title
@onready var _message: Label = %Message
@onready var _action_bar: MenuActionBar = $Center/Panel/VBox/ActionBar
@onready var _cancel: Button = _action_bar.secondary_button()
@onready var _confirm: Button = _action_bar.primary_button()
@onready var _close: Button = %Close

var _previous_focus: Control


func _ready() -> void:
	visible = false
	_close.accessibility_name = tr("CLOSE")
	Signals.attach(_cancel.pressed, _on_cancel)
	Signals.attach(_confirm.pressed, _on_confirm)
	Signals.attach(_close.pressed, _on_cancel)
	Signals.attach(_close.focus_entered, UIAudio.play_focus_tick)
	_trap_focus()


func open(title: String, message: String, eyebrow := "CONFIRMATION") -> void:
	_previous_focus = get_viewport().gui_get_focus_owner()
	_title.text = title
	_message.text = message
	_eyebrow.visible = eyebrow != "CONFIRMATION"
	_eyebrow.text = eyebrow
	visible = true
	_cancel.grab_focus()


func cancel_button() -> Button:
	return _cancel


func confirm_button() -> Button:
	return _confirm


func close() -> void:
	visible = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree():
		_previous_focus.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		_on_cancel()
		get_viewport().set_input_as_handled()


func _on_cancel() -> void:
	UIAudio.play_back_thud()
	cancelled.emit()
	close()


func _on_confirm() -> void:
	UIAudio.play_confirm_clack()
	confirmed.emit()
	close()


func _trap_focus() -> void:
	for source: Button in [_cancel, _confirm]:
		var target: Button = _confirm if source == _cancel else _cancel
		var path := target.get_path()
		source.focus_neighbor_left = path
		source.focus_neighbor_right = path
		source.focus_neighbor_top = path
		source.focus_neighbor_bottom = path
		source.focus_next = path
		source.focus_previous = path
