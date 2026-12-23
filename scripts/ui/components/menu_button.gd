@tool
class_name MenuRowButton
extends Button

const Signals := preload("res://scripts/components/signal_link.gd")

# Bouton de menu à trois cellules : index, libellé, raccourci.
# Nommé MenuRowButton car MenuButton est une classe native Godot (bouton popup).
# La variation de Theme gère les états (normal / hover / focus / pressed /
# disabled) ; les libellés enfants basculent en variantes inversées quand le
# fond devient clair, sinon on obtient du blanc sur blanc.

@export var index_text := "01":
	set(value):
		index_text = value
		if is_node_ready():
			_index.text = value

@export var label_text := "CONTINUE":
	set(value):
		label_text = value
		accessibility_name = value
		if is_node_ready():
			_label.text = value

@export var primary := false:
	set(value):
		primary = value
		if is_node_ready():
			_apply_variation()
			_refresh_tone()

const Prompts := preload("res://scripts/autoload/input_prompt_manager.gd")
@onready var _prompts := get_node_or_null("/root/InputPromptManager") as Prompts
@onready var _rule: Control = $Row/ShortcutRule
@onready var _margin: Control = $Row/ShortcutMargin
@onready var _index: Label = %Index
@onready var _label: Label = %Label
@onready var _shortcut: Label = %Shortcut

var _hovered := false


func _ready() -> void:
	_index.text = index_text
	_label.text = label_text
	if Engine.is_editor_hint():
		_apply_variation()
		_refresh_tone()
		return
	Signals.attach(_prompts.input_device_changed, _refresh_tone.unbind(2))
	_apply_variation()
	Signals.attach(focus_entered, _refresh_tone)
	Signals.attach(focus_entered, UIAudio.play_focus_tick)
	Signals.attach(pressed, UIAudio.play_confirm_clack)
	Signals.attach(focus_exited, _refresh_tone)
	Signals.attach(mouse_entered, _on_mouse_entered)
	Signals.attach(mouse_exited, _on_mouse_exited)
	Signals.attach(button_down, _refresh_tone)
	Signals.attach(button_up, _refresh_tone)
	_refresh_tone()


func _apply_variation() -> void:
	theme_type_variation = &"MenuButtonPrimary" if primary else &"MenuButtonSecondary"


func _on_mouse_entered() -> void:
	_hovered = true
	_refresh_tone()


func _on_mouse_exited() -> void:
	_hovered = false
	_refresh_tone()


func _refresh_tone() -> void:
	if not is_node_ready():
		return
	_shortcut.text = _prompts.menu_hint("[ENTER]") if has_focus() and _prompts else ""
	_rule.visible = has_focus()
	_margin.visible = has_focus()
	_label.modulate.a = 0.62 if disabled else 1.0
	var active := not disabled and (primary or has_focus() or _hovered or button_pressed)
	_index.theme_type_variation = &"MonoTelemetryInverted" if active else &"MonoTelemetry"
	_label.theme_type_variation = &"LabelLGInverted" if active else &"LabelLG"
	_shortcut.theme_type_variation = &"MonoTelemetryInverted" if active else &"MonoTelemetry"
