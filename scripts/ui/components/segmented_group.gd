class_name SegmentedGroup
extends HBoxContainer

# Groupe de choix exclusif (ex. FENÊTRÉ / SANS BORD / PLEIN ÉCRAN).
# Les boutons sont générés depuis `options` pour rester data-driven.

signal option_selected(index: int)

const Signals := preload("res://scripts/components/signal_link.gd")

@export var options: PackedStringArray = PackedStringArray(
	["WINDOWED", "BORDERLESS", "FULLSCREEN"])
@export var selected := 0

var _buttons: Array[Button] = []


func _ready() -> void:
	add_theme_constant_override(&"separation", 0)
	Signals.attach(focus_entered, queue_redraw)
	Signals.attach(focus_entered, UIAudio.play_focus_tick)
	Signals.attach(focus_exited, queue_redraw)
	_rebuild()


func row_activate() -> void:
	UIAudio.play_slider_detent()
	option_selected.emit(selected)


func row_adjust(direction: int) -> void:
	UIAudio.play_slider_detent()
	select(selected + direction)


func _gui_input(event: InputEvent) -> void:
	MenuRowInput.handle(self, event, row_adjust, row_activate)


func _draw() -> void:
	MenuRowInput.draw_focus(self, UiTokens.PRIMARY)


func select(index: int, emit_signal := true) -> void:
	if index < 0 or index >= _buttons.size():
		return
	selected = index
	_refresh()
	if emit_signal:
		option_selected.emit(selected)


func _rebuild() -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	for index in options.size():
		var button := Button.new()
		button.text = options[index]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, UiTokens.MIN_TARGET_HEIGHT)
		Signals.attach(button.pressed, _on_option_pressed.bind(index))
		add_child(button)
		_buttons.append(button)
	_refresh()


func _on_option_pressed(index: int) -> void:
	UIAudio.play_slider_detent()
	select(index)


func _refresh() -> void:
	for index in _buttons.size():
		_buttons[index].theme_type_variation = (
			&"SegmentCellActive" if index == selected else &"SegmentCell")
	accessibility_description = options[selected] if not options.is_empty() else ""
