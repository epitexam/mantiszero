class_name OptionCycler
extends HBoxContainer

# Sélecteur ◀ valeur ▶ pour listes fermées (résolution, langue...).

signal option_changed(index: int)

@export var options: PackedStringArray = PackedStringArray(
	["1280 × 720", "1280 × 1024", "1920 × 1080"])
@export var selected := 0

@onready var _prev: Button = %Prev
@onready var _next: Button = %Next
@onready var _value: Label = %Value


func _ready() -> void:
	_prev.focus_mode = Control.FOCUS_NONE
	_next.focus_mode = Control.FOCUS_NONE
	_prev.pressed.connect(_step.bind(-1))
	_next.pressed.connect(_step.bind(1))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_refresh()


func row_activate() -> void:
	_step(1)


func row_adjust(direction: int) -> void:
	_step(direction)


func _gui_input(event: InputEvent) -> void:
	if not has_focus() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_left"):
		row_adjust(-1)
		accept_event()
	elif event.is_action_pressed(&"ui_right"):
		row_adjust(1)
		accept_event()
	elif event.is_action_pressed(&"ui_accept"):
		row_activate()
		accept_event()


func _draw() -> void:
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size), UiTokens.PRIMARY, false, 2.0)


func select(index: int, emit_signal := true) -> void:
	if options.is_empty():
		return
	selected = wrapi(index, 0, options.size())
	_refresh()
	if emit_signal:
		option_changed.emit(selected)


func _step(direction: int) -> void:
	select(selected + direction)


func get_focus_control() -> Control:
	return _prev


func _refresh() -> void:
	_value.text = options[selected] if not options.is_empty() else "—"
