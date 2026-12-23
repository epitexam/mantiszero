class_name MenuActionBar
extends MarginContainer

# Barre d'actions de fin de menu (norme N05) : bouton secondaire à gauche,
# bouton primaire à droite, marges 16/8 et séparation 16.
# Les écrans se connectent aux signaux plutôt qu'aux boutons internes.

signal secondary_pressed
signal primary_pressed

const Signals := preload("res://scripts/components/signal_link.gd")

@export var secondary_text := "RESET":
	set(value):
		secondary_text = value
		if is_node_ready():
			_secondary.text = value

@export var primary_text := "APPLY":
	set(value):
		primary_text = value
		if is_node_ready():
			_primary.text = value

@export var primary_disabled := false:
	set(value):
		primary_disabled = value
		if is_node_ready():
			_primary.disabled = value

@onready var _secondary: Button = %Secondary
@onready var _primary: Button = %Primary


func _ready() -> void:
	_secondary.text = secondary_text
	_primary.text = primary_text
	_primary.disabled = primary_disabled
	for button: Button in [_secondary, _primary]:
		Signals.attach(button.focus_entered, UIAudio.play_focus_tick)
		Signals.attach(button.pressed, UIAudio.play_confirm_clack)
	Signals.attach(_secondary.focus_entered, _secondary_focus.bind(true))
	Signals.attach(_secondary.focus_exited, _secondary_focus.bind(false))
	Signals.attach(_secondary.pressed, func() -> void: secondary_pressed.emit())
	Signals.attach(_primary.pressed, func() -> void: primary_pressed.emit())


func secondary_button() -> Button:
	return _secondary


func primary_button() -> Button:
	return _primary


func _secondary_focus(active: bool) -> void:
	_primary.theme_type_variation = &"MenuButtonSecondary" if active else &"MenuButtonPrimary"
