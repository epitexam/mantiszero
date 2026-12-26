extends Control

## Le scénario fournit les répliques et garde la maîtrise de la pause.
signal finished

const Signals := preload("res://scripts/components/signal_link.gd")

@onready var _line: Label = %Line
@onready var _portrait: TextureRect = %Portrait
@onready var _speaker: Label = %Speaker
@onready var _continue: Button = %Continue

var _lines: PackedStringArray
var _index := 0
var _previous_focus: Control


func _ready() -> void:
	var _ui_host := UiLayout.mount_surface(self)
	Signals.attach(_continue.pressed, _advance)
	Signals.attach(InputPromptManager.input_device_changed, _refresh_prompt.unbind(2))


func open(speaker: String, lines: PackedStringArray, portrait: Texture2D = null) -> void:
	if lines.is_empty():
		return
	if not visible:
		_previous_focus = get_viewport().gui_get_focus_owner()
	_lines = lines
	_index = 0
	_speaker.text = speaker
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	_line.text = _lines[0]
	_refresh_prompt()
	show()
	_continue.grab_focus()


func _refresh_prompt() -> void:
	_continue.text = InputPromptManager.menu_hint("CONTINUE  [SPACE]")


func _advance() -> void:
	_index += 1
	if _index < _lines.size():
		_line.text = _lines[_index]
		return
	hide()
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	finished.emit()
