class_name MenuRowButton
extends Button

# Bouton de menu à trois cellules : index, libellé, raccourci.
# Nommé MenuRowButton car MenuButton est une classe native Godot (bouton popup).
# La variation de Theme gère les états (normal / hover / focus / pressed / disabled).

@export var index_text := "01":
	set(value):
		index_text = value
		if is_node_ready():
			_index.text = value

@export var label_text := "CONTINUE":
	set(value):
		label_text = value
		if is_node_ready():
			_label.text = value

@export var shortcut_text := "[ENTER]":
	set(value):
		shortcut_text = value
		if is_node_ready():
			_shortcut.text = value

@export var primary := false:
	set(value):
		primary = value
		if is_node_ready():
			_apply_variation()

@onready var _index: Label = %Index
@onready var _label: Label = %Label
@onready var _shortcut: Label = %Shortcut


func _ready() -> void:
	_index.text = index_text
	_label.text = label_text
	_shortcut.text = shortcut_text
	_apply_variation()


func _apply_variation() -> void:
	theme_type_variation = &"MenuButtonPrimary" if primary else &"MenuButtonSecondary"
