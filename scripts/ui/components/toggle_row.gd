class_name ToggleRow
extends HBoxContainer

signal toggled(on: bool)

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
	_label.text = label_text
	_apply_description()
	_off.pressed.connect(set_on.bind(false))
	_on.pressed.connect(set_on.bind(true))
	_refresh()


func set_on(value: bool, emit_signal := true) -> void:
	is_on = value
	_refresh()
	if emit_signal:
		toggled.emit(is_on)


func _apply_description() -> void:
	_description.text = description
	_description.visible = not description.is_empty()


func get_focus_control() -> Control:
	return _on


func _refresh() -> void:
	_off.theme_type_variation = &"ToggleCellActive" if not is_on else &"ToggleCell"
	_on.theme_type_variation = &"ToggleCellActive" if is_on else &"ToggleCell"
