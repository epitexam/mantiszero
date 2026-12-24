class_name MenuFooter
extends VBoxContainer

const Signals := preload("res://scripts/components/signal_link.gd")

@export var left_hint := "[↑↓] NAVIGATE · [ENTER] VALIDATE"
@export var right_hint := "[ESC] BACK"

@onready var _left: Label = %Left
@onready var _right: Label = %Right


func _ready() -> void:
	Signals.attach(InputPromptManager.input_device_changed, _refresh.unbind(2))
	Signals.attach(SettingsManager.settings_changed, _refresh.unbind(1))
	_refresh()


func set_hints(left: String, right: String) -> void:
	left_hint = left
	right_hint = right
	_refresh()


func _refresh() -> void:
	_left.text = InputPromptManager.menu_hint(left_hint)
	_right.text = InputPromptManager.menu_hint(right_hint)
