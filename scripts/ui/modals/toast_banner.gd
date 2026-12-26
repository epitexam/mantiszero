class_name ToastBanner
extends Control

const Signals := preload("res://scripts/components/signal_link.gd")

# Bandeau de notification non bloquant, ancré en haut à droite.
# Un seul toast à la fois : un nouveau message remplace l'ancien et relance
# le timer de 2400 ms.

const DURATION := 2.4

@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _panel: PanelContainer = $SafeMargin/Row/Panel
@onready var _scroll: ScrollContainer = $SafeMargin/Row/Panel/Scroll
@onready var _margin: MarginContainer = $SafeMargin/Row/Panel/Scroll/Margin
@onready var _label: Label = %Label

var _timer: Timer
var _layout_queued := false


func _ready() -> void:
	var host := UiLayout.mount_surface(self)
	visible = false
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = DURATION
	_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	Signals.attach(_timer.timeout, _on_timeout)
	Signals.attach(host.layout_changed, _on_ui_layout_changed)
	Signals.attach(_label.minimum_size_changed, _queue_layout)
	add_child(_timer)
	_queue_layout()


func show_message(message: String) -> void:
	_label.text = message
	visible = true
	if is_node_ready():
		_fit_panel()
	_queue_layout()
	_timer.start()


func _on_timeout() -> void:
	visible = false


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
	var available := UiLayout.content_size(tree)
	UiLayout.set_margins(_safe_margin, int(UiLayout.page_margin(tree)))
	var style := _panel.get_theme_stylebox(&"panel")
	var style_height := style.get_minimum_size().y if style != null else 0.0
	_panel.custom_minimum_size.x = minf(396.0, available.x)
	var max_height := maxf(0.0, available.y - style_height)
	var height := minf(_margin.get_combined_minimum_size().y, max_height)
	if not is_equal_approx(_scroll.custom_minimum_size.y, height):
		_scroll.custom_minimum_size.y = height
