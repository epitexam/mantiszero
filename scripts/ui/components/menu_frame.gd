class_name MenuFrame
extends Control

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
			_panel.custom_minimum_size = value

@onready var _backdrop: TextureRect = %Backdrop
@onready var _panel: PanelContainer = %Panel


func _ready() -> void:
	_backdrop.texture = backdrop
	_panel.custom_minimum_size = panel_min_size


func content() -> VBoxContainer:
	return %Content
