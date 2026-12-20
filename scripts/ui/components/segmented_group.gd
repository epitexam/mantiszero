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
	_rebuild()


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
		button.focus_mode = Control.FOCUS_ALL
		button.custom_minimum_size = Vector2(0, UiTokens.MIN_TARGET_HEIGHT)
		button.pressed.connect(select.bind(index))
		add_child(button)
		_buttons.append(button)
	_refresh()


func _refresh() -> void:
	for index in _buttons.size():
		_buttons[index].theme_type_variation = (
			&"SegmentCellActive" if index == selected else &"SegmentCell")
