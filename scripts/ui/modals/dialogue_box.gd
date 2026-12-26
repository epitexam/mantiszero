extends Control

## Le scénario fournit les répliques et garde la maîtrise de la pause.
signal finished

const Signals := preload("res://scripts/components/signal_link.gd")

@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _panel: PanelContainer = $SafeMargin/Layout/Center/Panel
@onready var _portrait: TextureRect = %Portrait
@onready var _margin: MarginContainer = $SafeMargin/Layout/Center/Panel/Row/Margin
@onready var _column: VBoxContainer = $SafeMargin/Layout/Center/Panel/Row/Margin/Column
@onready var _speaker: Label = %Speaker
@onready var _rule: Control = $SafeMargin/Layout/Center/Panel/Row/Margin/Column/Rule
@onready var _line_scroll: ScrollContainer = $SafeMargin/Layout/Center/Panel/Row/Margin/Column/LineScroll
@onready var _line: Label = %Line
@onready var _continue: Button = %Continue

var _lines: PackedStringArray
var _index := 0
var _previous_focus: Control
var _layout_queued := false


func _ready() -> void:
	var host := UiLayout.mount_surface(self)
	Signals.attach(_continue.pressed, _advance)
	Signals.attach(InputPromptManager.input_device_changed, _refresh_prompt.unbind(2))
	Signals.attach(host.layout_changed, _on_ui_layout_changed)
	Signals.attach(_speaker.minimum_size_changed, _queue_layout)
	Signals.attach(_line.minimum_size_changed, _queue_layout)
	_queue_layout()


func open(speaker: String, lines: PackedStringArray, portrait: Texture2D = null) -> void:
	if lines.is_empty():
		return
	if not visible:
		_previous_focus = get_viewport().gui_get_focus_owner()
	_lines = lines
	_index = 0
	_speaker.text = speaker
	_portrait.texture = portrait
	_line.text = _lines[0]
	_refresh_prompt()
	show()
	if is_node_ready():
		_fit_panel()
	_queue_layout()
	_continue.grab_focus()


func _refresh_prompt() -> void:
	_continue.text = InputPromptManager.menu_hint("CONTINUE  [SPACE]")


func _advance() -> void:
	_index += 1
	if _index < _lines.size():
		_line.text = _lines[_index]
		if is_node_ready():
			_fit_panel()
		_queue_layout()
		return
	hide()
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	finished.emit()


func _on_ui_layout_changed(_size: Vector2, _level: StringName,
		_scale: float) -> void:
	_queue_layout()


func _queue_layout() -> void:
	if _layout_queued:
		return
	_layout_queued = true
	_fit_panel.call_deferred()


func _fit_panel() -> void:
	_layout_queued = false
	if not is_node_ready() or not is_inside_tree():
		return
	var tree := get_tree()
	var level := UiLayout.level(tree)
	var available := UiLayout.content_size(tree)
	UiLayout.set_margins(_safe_margin, int(UiLayout.page_margin(tree)))
	var horizontal := 24 if level == UiLayout.LEVEL_REGULAR else (
		16 if level == UiLayout.LEVEL_COMPACT else 12)
	var vertical := 16 if level == UiLayout.LEVEL_REGULAR else (
		12 if level == UiLayout.LEVEL_COMPACT else 8)
	UiLayout.set_margins_xy(_margin, horizontal, vertical)
	var separation := 12 if level == UiLayout.LEVEL_REGULAR else (
		10 if level == UiLayout.LEVEL_COMPACT else 8)
	_column.add_theme_constant_override(&"separation", separation)
	_panel.custom_minimum_size.x = minf(768.0, available.x)
	var portrait_width := 168.0
	if level == UiLayout.LEVEL_COMPACT:
		portrait_width = 128.0
	elif level == UiLayout.LEVEL_TIGHT:
		portrait_width = 96.0
	_portrait.custom_minimum_size.x = portrait_width
	_portrait.visible = _portrait.texture != null and available.x >= 480.0
	_continue.custom_minimum_size = Vector2(
		220.0 if level == UiLayout.LEVEL_REGULAR else (
			180.0 if level == UiLayout.LEVEL_COMPACT else 140.0),
		UiTokens.MIN_TARGET_HEIGHT)
	var chrome := (
		_speaker.get_combined_minimum_size().y
		+ _rule.get_combined_minimum_size().y
		+ _continue.get_combined_minimum_size().y
		+ float(separation) * 3.0
		+ float(_margin.get_theme_constant(&"margin_top"))
		+ float(_margin.get_theme_constant(&"margin_bottom")))
	var style := _panel.get_theme_stylebox(&"panel")
	if style != null:
		chrome += style.get_minimum_size().y
	var max_line := maxf(0.0, available.y - chrome)
	var line_height := minf(_line.get_combined_minimum_size().y, max_line)
	if not is_equal_approx(_line_scroll.custom_minimum_size.y, line_height):
		_line_scroll.custom_minimum_size.y = line_height
