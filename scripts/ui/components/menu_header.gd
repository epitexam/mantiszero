@tool
class_name MenuHeader
extends VBoxContainer

signal back_pressed

const Signals := preload("res://scripts/components/signal_link.gd")

@export var title := "MENU":
	set(value):
		title = value
		if is_node_ready():
			_title.text = value

@export var screen_id := "N01":
	set(value):
		screen_id = value
		if is_node_ready():
			_badge.text = value

@export var show_back := true:
	set(value):
		show_back = value
		if is_node_ready():
			_back.visible = value

@onready var _row_margin: MarginContainer = $RowMargin
@onready var _row: HBoxContainer = $RowMargin/Row
@onready var _back: Button = %Back
@onready var _title: Label = %Title
@onready var _badge: Label = %Badge

var _base_title_size := UiTokens.FONT_HEADLINE_LG


func _ready() -> void:
	_back.text = tr("BACK")
	_title.text = title
	if screen_id in ["N01", "N02", "N09", "N10"]:
		_title.theme_type_variation = &"DisplayLG"
		_base_title_size = 36 if screen_id == "N01" else 29
	_title.add_theme_font_size_override("font_size", _base_title_size)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_badge.text = screen_id
	_back.visible = show_back
	Signals.attach(_back.pressed, _on_back_pressed)
	if not Engine.is_editor_hint():
		Signals.attach(get_tree().root.size_changed, _apply_layout)
		Signals.attach(SettingsManager.settings_changed, _on_settings_changed.unbind(1))
	_apply_layout()


func _on_settings_changed() -> void:
	_apply_layout()


func _apply_layout() -> void:
	if not is_node_ready():
		return
	var level := UiLayout.LEVEL_REGULAR
	if is_inside_tree() and not Engine.is_editor_hint():
		level = UiLayout.level(get_tree())
	var horizontal := 16 if level == UiLayout.LEVEL_REGULAR else 12
	var vertical := 14 if level == UiLayout.LEVEL_REGULAR else (10 if level == UiLayout.LEVEL_COMPACT else 8)
	_row_margin.add_theme_constant_override(&"margin_left", horizontal)
	_row_margin.add_theme_constant_override(&"margin_right", horizontal)
	_row_margin.add_theme_constant_override(&"margin_top", vertical)
	_row_margin.add_theme_constant_override(&"margin_bottom", vertical)
	_row.add_theme_constant_override(&"separation",
		int(UiLayout.spacing_for_size(UiLayout.logical_size(get_tree())))
		if is_inside_tree() and not Engine.is_editor_hint() else 16)
	var tight := level == UiLayout.LEVEL_TIGHT
	_back.text = "" if tight else tr("BACK")
	_back.accessibility_name = tr("BACK")
	_back.custom_minimum_size.x = 44 if tight else 0
	var font_size := _base_title_size
	if level == UiLayout.LEVEL_COMPACT:
		font_size = maxi(20, _base_title_size - 4)
	elif level == UiLayout.LEVEL_TIGHT:
		font_size = maxi(18, _base_title_size - 8)
	_title.add_theme_font_size_override("font_size", font_size)


func _on_back_pressed() -> void:
	back_pressed.emit()


func back_button() -> Button:
	return _back
