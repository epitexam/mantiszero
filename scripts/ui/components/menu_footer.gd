class_name MenuFooter
extends VBoxContainer

@export var left_hint := "[↑↓] NAVIGATE · [ENTER] VALIDATE"
@export var right_hint := "[ESC] BACK"

@onready var _left: Label = %Left
@onready var _right: Label = %Right


func _ready() -> void:
	set_hints(left_hint, right_hint)


func set_hints(left: String, right: String) -> void:
	_left.text = left
	_right.text = right
