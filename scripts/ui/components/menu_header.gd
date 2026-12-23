@tool
class_name MenuHeader
extends VBoxContainer

signal back_pressed

const Signals := preload("res://scripts/components/signal_link.gd")

@export var title := "MENU":
	set(value):
		title = value
		if is_node_ready():
			_title.text = value

@export var screen_id := "N01":
	set(value):
		screen_id = value
		if is_node_ready():
			_badge.text = value

@export var show_back := true:
	set(value):
		show_back = value
		if is_node_ready():
			_back.visible = value

@onready var _back: Button = %Back
@onready var _title: Label = %Title
@onready var _badge: Label = %Badge


func _ready() -> void:
	_back.text = tr("BACK")
	_title.text = title
	if screen_id in ["N01", "N02", "N09", "N10"]:
		_title.theme_type_variation = &"DisplayLG"
		_title.add_theme_font_size_override("font_size", 36 if screen_id == "N01" else 29)
	_badge.text = screen_id
	_back.visible = show_back
	Signals.attach(_back.pressed, _on_back_pressed)
	if not Engine.is_editor_hint():
		Signals.attach(_back.focus_entered, UIAudio.play_focus_tick)


func _on_back_pressed() -> void:
	if not Engine.is_editor_hint():
		UIAudio.play_back_thud()
	back_pressed.emit()


func back_button() -> Button:
	return _back
