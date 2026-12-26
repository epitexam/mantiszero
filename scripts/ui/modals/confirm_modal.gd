class_name ConfirmModal
extends Control

# Modale de confirmation bloquante.
# Focus trap strict entre CANCEL et CONFIRM ; CANCEL est pré-focalisé.
# Le fond est bloqué par le Control plein écran (mouse_filter STOP).

signal confirmed
signal cancelled

const Signals := preload("res://scripts/components/signal_link.gd")

@onready var _panel: PanelContainer = $Center/Panel
@onready var _header: Control = $Center/Panel/VBox/Header
@onready var _body_scroll: ScrollContainer = $Center/Panel/VBox/BodyScroll
@onready var _body: MarginContainer = $Center/Panel/VBox/BodyScroll/Body
@onready var _body_box: VBoxContainer = $Center/Panel/VBox/BodyScroll/Body/BodyBox
@onready var _eyebrow: Label = %Eyebrow
@onready var _title: Label = %Title
@onready var _message: Label = %Message
@onready var _rule: Control = $Center/Panel/VBox/Rule
@onready var _footer_margin: MarginContainer = $Center/Panel/VBox/FooterMargin
@onready var _action_bar: MenuActionBar = $Center/Panel/VBox/ActionBar
@onready var _cancel: Button = _action_bar.secondary_button()
@onready var _confirm: Button = _action_bar.primary_button()
@onready var _close: Button = %Close

var _previous_focus: Control
var _layout_queued := false


func _ready() -> void:
	var host := UiLayout.mount_surface(self)
	visible = false
	_close.accessibility_name = tr("CLOSE")
	Signals.attach(_cancel.pressed, _on_cancel)
	Signals.attach(_confirm.pressed, _on_confirm)
	Signals.attach(_close.pressed, _on_cancel)
	Signals.attach(host.layout_changed, _on_ui_layout_changed)
	Signals.attach(_title.minimum_size_changed, _queue_layout)
	Signals.attach(_message.minimum_size_changed, _queue_layout)
	Signals.attach(_body_box.minimum_size_changed, _queue_layout)
	_trap_focus()
	_queue_layout()


func open(title: String, message: String, eyebrow := "CONFIRMATION") -> void:
	_previous_focus = get_viewport().gui_get_focus_owner()
	_title.text = title
	_message.text = message
	_eyebrow.visible = eyebrow != "CONFIRMATION"
	_eyebrow.text = eyebrow
	visible = true
	if is_node_ready():
		_fit_panel()
	_queue_layout()
	_cancel.grab_focus()


func cancel_button() -> Button:
	return _cancel


func confirm_button() -> Button:
	return _confirm


func close() -> void:
	visible = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree():
		_previous_focus.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		_on_cancel()
		get_viewport().set_input_as_handled()


func _on_cancel() -> void:
	cancelled.emit()
	close()


func _on_confirm() -> void:
	confirmed.emit()
	close()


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
	_panel.custom_minimum_size.x = minf(576.0, available.x)
	UiLayout.set_margins(_body, int(UiLayout.padding(tree)))
	var footer_x := 16 if level == UiLayout.LEVEL_REGULAR else 12
	var footer_y := 8 if level == UiLayout.LEVEL_REGULAR else (
		6 if level == UiLayout.LEVEL_COMPACT else 4)
	UiLayout.set_margins_xy(_footer_margin, footer_x, footer_y)
	var body_separation := 8 if level == UiLayout.LEVEL_REGULAR else (
		6 if level == UiLayout.LEVEL_COMPACT else 4)
	if _body_box.get_theme_constant(&"separation") != body_separation:
		_body_box.add_theme_constant_override(&"separation", body_separation)
	var chrome := (
		_header.get_combined_minimum_size().y
		+ _rule.get_combined_minimum_size().y
		+ _action_bar.get_combined_minimum_size().y
		+ _footer_margin.get_combined_minimum_size().y)
	var style := _panel.get_theme_stylebox(&"panel")
	if style != null:
		chrome += style.get_minimum_size().y
	var max_body := maxf(0.0, available.y - chrome)
	var body_height := minf(_body.get_combined_minimum_size().y, max_body)
	if not is_equal_approx(_body_scroll.custom_minimum_size.y, body_height):
		_body_scroll.custom_minimum_size.y = body_height


func _trap_focus() -> void:
	for source: Button in [_cancel, _confirm]:
		var target: Button = _confirm if source == _cancel else _cancel
		var path := target.get_path()
		source.focus_neighbor_left = path
		source.focus_neighbor_right = path
		source.focus_neighbor_top = path
		source.focus_neighbor_bottom = path
		source.focus_next = path
		source.focus_previous = path
