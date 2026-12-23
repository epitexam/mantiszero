class_name OptionCycler
extends HBoxContainer

# Sélecteur ◀ valeur ▶ pour listes fermées (résolution, langue...).

signal option_changed(index: int)

const Signals := preload("res://scripts/components/signal_link.gd")

@export var options: PackedStringArray = PackedStringArray(
	["1280 × 720", "1280 × 1024", "1920 × 1080"])
@export var selected := 0

@onready var _prev: Button = %Prev
@onready var _next: Button = %Next
@onready var _value: Label = %Value


func _ready() -> void:
	_prev.focus_mode = Control.FOCUS_NONE
	_next.focus_mode = Control.FOCUS_NONE
	Signals.attach(_prev.pressed, _step.bind(-1))
	Signals.attach(_next.pressed, _step.bind(1))
	Signals.attach(focus_entered, queue_redraw)
	Signals.attach(focus_entered, UIAudio.play_focus_tick)
	Signals.attach(focus_exited, queue_redraw)
	_refresh()


func row_activate() -> void:
	_step(1)


func row_adjust(direction: int) -> void:
	_step(direction)


func _gui_input(event: InputEvent) -> void:
	MenuRowInput.handle(self, event, row_adjust, row_activate)


func _draw() -> void:
	MenuRowInput.draw_focus(self, UiTokens.PRIMARY)


func select(index: int, emit_signal := true) -> void:
	if options.is_empty():
		return
	selected = wrapi(index, 0, options.size())
	_refresh()
	if emit_signal:
		option_changed.emit(selected)


func _step(direction: int) -> void:
	UIAudio.play_slider_detent()
	select(selected + direction)


func _refresh() -> void:
	_value.text = options[selected] if not options.is_empty() else "—"
	accessibility_description = _value.text
