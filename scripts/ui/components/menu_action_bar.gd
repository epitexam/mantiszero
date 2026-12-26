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

@onready var _row: HBoxContainer = $Row
@onready var _secondary: Button = %Secondary
@onready var _primary: Button = %Primary


func _ready() -> void:
	_secondary.text = secondary_text
	_primary.text = primary_text
	_primary.disabled = primary_disabled
	_secondary.clip_text = true
	_primary.clip_text = true
	Signals.attach(_secondary.focus_entered, _secondary_focus.bind(true))
	Signals.attach(_secondary.focus_exited, _secondary_focus.bind(false))
	Signals.attach(_secondary.pressed, func() -> void: secondary_pressed.emit())
	Signals.attach(_primary.pressed, func() -> void: primary_pressed.emit())
	Signals.attach(get_tree().root.size_changed, _apply_layout)
	Signals.attach(SettingsManager.settings_changed, _apply_layout.unbind(1))
	_apply_layout()


func _apply_layout() -> void:
	if not is_node_ready() or not is_inside_tree():
		return
	var level := UiLayout.level(get_tree())
	var horizontal := 16 if level == UiLayout.LEVEL_REGULAR else 12
	var vertical := 8 if level == UiLayout.LEVEL_REGULAR else (6 if level == UiLayout.LEVEL_COMPACT else 4)
	add_theme_constant_override(&"margin_left", horizontal)
	add_theme_constant_override(&"margin_right", horizontal)
	add_theme_constant_override(&"margin_top", vertical)
	add_theme_constant_override(&"margin_bottom", vertical)
	_row.add_theme_constant_override(&"separation", int(UiLayout.spacing(get_tree())))
	var font_size := 16 if level == UiLayout.LEVEL_REGULAR else 14
	_secondary.add_theme_font_size_override(&"font_size", font_size)
	_primary.add_theme_font_size_override(&"font_size", font_size)


func secondary_button() -> Button:
	return _secondary


func primary_button() -> Button:
	return _primary


func _secondary_focus(active: bool) -> void:
	_primary.theme_type_variation = &"MenuButtonSecondary" if active else &"MenuButtonPrimary"
