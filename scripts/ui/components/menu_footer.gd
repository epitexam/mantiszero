class_name MenuFooter
extends VBoxContainer

const Signals := preload("res://scripts/components/signal_link.gd")

@export var left_hint := "[↑↓] NAVIGATE · [ENTER] VALIDATE"
@export var right_hint := "[ESC] BACK"

@onready var _row_margin: MarginContainer = $RowMargin
@onready var _row: BoxContainer = $RowMargin/Row
@onready var _left: Label = %Left
@onready var _right: Label = %Right


func _ready() -> void:
	Signals.attach(InputPromptManager.input_device_changed, _refresh.unbind(2))
	Signals.attach(SettingsManager.settings_changed, _refresh.unbind(1))
	Signals.attach(get_tree().root.size_changed, _apply_layout)
	_refresh()
	_apply_layout()


func set_hints(left: String, right: String) -> void:
	left_hint = left
	right_hint = right
	_refresh()


func _refresh() -> void:
	_left.text = InputPromptManager.menu_hint(left_hint)
	_right.text = InputPromptManager.menu_hint(right_hint)
	_apply_layout()


func _apply_layout() -> void:
	if not is_node_ready() or not is_inside_tree():
		return
	var level := UiLayout.level(get_tree())
	var horizontal := 16 if level == UiLayout.LEVEL_REGULAR else 12
	var vertical := 14 if level == UiLayout.LEVEL_REGULAR else (8 if level == UiLayout.LEVEL_COMPACT else 6)
	_row_margin.add_theme_constant_override(&"margin_left", horizontal)
	_row_margin.add_theme_constant_override(&"margin_right", horizontal)
	_row_margin.add_theme_constant_override(&"margin_top", vertical)
	_row_margin.add_theme_constant_override(&"margin_bottom", vertical)
	_row.add_theme_constant_override(&"separation", int(UiLayout.spacing(get_tree())))
	var stacked := level == UiLayout.LEVEL_TIGHT
	if _row.vertical != stacked:
		_row.vertical = stacked
	_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if stacked else HORIZONTAL_ALIGNMENT_RIGHT
