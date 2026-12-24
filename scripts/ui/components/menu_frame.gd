@tool
class_name MenuFrame
extends Control

const Signals := preload("res://scripts/components/signal_link.gd")

# Cadre commun des écrans de menu : fond illustré, voile dégradé directionnel
# (MenuScrim) et panneau central. Les écrans ajoutent leur contenu sous `Content`.

@export var backdrop: Texture2D:
	set(value):
		backdrop = value
		if is_node_ready():
			_backdrop.texture = value

@export var panel_min_size := Vector2(560, 0):
	set(value):
		panel_min_size = value
		if is_node_ready():
			_fit_panel()

@onready var _backdrop: TextureRect = %Backdrop
@onready var _panel: PanelContainer = %Panel


func _ready() -> void:
	_backdrop.texture = backdrop
	Signals.attach(resized, _fit_panel)
	_fit_panel()


func _fit_panel() -> void:
	var available := size - Vector2.ONE * 48
	var target := panel_min_size
	if content().has_node("Scroll"):
		target.y = minf(available.y, target.y + maxf(0, size.y - 720) * 0.5)
	_panel.custom_minimum_size = target.min(available).max(Vector2.ZERO)


func content() -> VBoxContainer:
	return %Content
