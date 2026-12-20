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
	_prev.pressed.connect(_step.bind(-1))
	_next.pressed.connect(_step.bind(1))
	_refresh()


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
