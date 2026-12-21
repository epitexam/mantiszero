class_name SectionHeader
extends HBoxContainer

# En-tête de section de panneau : titre + index tabulaire.

@export var title := "SECTION":
	set(value):
		title = value
		if is_node_ready():
			_title.text = value

@export var index := "01":
	set(value):
		index = value
		if is_node_ready():
			_index.text = value

@onready var _title: Label = %Title
@onready var _index: Label = %Index


func _ready() -> void:
	_title.add_theme_color_override("font_color", UiTokens.PRIMARY)
	_title.text = title
	_index.text = index
