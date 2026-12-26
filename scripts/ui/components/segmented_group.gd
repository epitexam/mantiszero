class_name SegmentedGroup
extends HFlowContainer

# Groupe de choix exclusif (ex. FENÊTRÉ / SANS BORD / PLEIN ÉCRAN).
# Les boutons sont générés depuis `options` pour rester data-driven.

signal option_selected(index: int)

const Signals := preload("res://scripts/components/signal_link.gd")

@export var options: PackedStringArray = PackedStringArray(
	["WINDOWED", "BORDERLESS", "FULLSCREEN"])
@export var selected := 0

var _buttons: Array[Button] = []


func _ready() -> void:
	add_theme_constant_override(&"h_separation", 0)
	add_theme_constant_override(&"v_separation", 4)
	Signals.attach(focus_entered, queue_redraw)
	Signals.attach(focus_exited, queue_redraw)
	Signals.attach(resized, queue_redraw)
	_rebuild()


func row_activate() -> void:
	option_selected.emit(selected)


func row_adjust(direction: int) -> void:
	select(selected + direction)


func _gui_input(event: InputEvent) -> void:
	MenuRowInput.handle(self, event, row_adjust, row_activate)


func _draw() -> void:
	MenuRowInput.draw_focus(self, UiTokens.PRIMARY)


func select(index: int, notify := true) -> void:
	if index < 0 or index >= _buttons.size():
		return
	selected = index
	_refresh()
	if notify:
		option_selected.emit(selected)


func _rebuild() -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	for index in options.size():
		var button := Button.new()
		button.text = options[index]
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = false
		button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		button.custom_minimum_size = Vector2(0, UiTokens.MIN_TARGET_HEIGHT)
		Signals.attach(button.pressed, select.bind(index))
		add_child(button)
		_buttons.append(button)
	_refresh()
	queue_redraw()


func _refresh() -> void:
	for index in _buttons.size():
		_buttons[index].theme_type_variation = (
			&"SegmentCellActive" if index == selected else &"SegmentCell")
	accessibility_description = options[selected] if not options.is_empty() else ""
