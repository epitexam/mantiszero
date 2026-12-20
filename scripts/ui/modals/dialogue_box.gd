extends Control

## Le scénario fournit les répliques et garde la maîtrise de la pause.
signal finished

var _lines: PackedStringArray
var _index := 0
var _previous_focus: Control


func _ready() -> void:
	%Continue.pressed.connect(_advance)
	InputPromptManager.input_device_changed.connect(_refresh_prompt.unbind(2))


func open(speaker: String, lines: PackedStringArray, portrait: Texture2D = null) -> void:
	if lines.is_empty():
		return
	if not visible:
		_previous_focus = get_viewport().gui_get_focus_owner()
	_lines = lines
	_index = 0
	%Speaker.text = speaker
	%Portrait.texture = portrait
	%Portrait.visible = portrait != null
	%Line.text = _lines[0]
	_refresh_prompt()
	show()
	%Continue.grab_focus()


func _refresh_prompt() -> void:
	%Continue.text = InputPromptManager.menu_hint("CONTINUE  [SPACE]")


func _advance() -> void:
	_index += 1
	if _index < _lines.size():
		%Line.text = _lines[_index]
		return
	hide()
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	finished.emit()
