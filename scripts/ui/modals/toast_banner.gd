class_name ToastBanner
extends Control

const Signals := preload("res://scripts/components/signal_link.gd")

# Bandeau de notification non bloquant, ancré en haut à droite.
# Un seul toast à la fois : un nouveau message remplace l'ancien et relance
# le timer de 2400 ms.

const DURATION := 2.4

@onready var _label: Label = %Label

var _timer: Timer


func _ready() -> void:
	var _ui_host := UiLayout.mount_surface(self)
	visible = false
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = DURATION
	_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	Signals.attach(_timer.timeout, _on_timeout)
	add_child(_timer)


func show_message(message: String) -> void:
	_label.text = message
	visible = true
	_timer.start()


func _on_timeout() -> void:
	visible = false
