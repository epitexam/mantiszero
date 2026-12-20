class_name MenuFrame
extends Control

# Cadre commun des écrans de menu : fond illustré, voile dégradé directionnel
# et panneau central. Les écrans ajoutent leur contenu sous `Content`.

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
@onready var _scrim: TextureRect = %Scrim
@onready var _panel: PanelContainer = %Panel


func _ready() -> void:
	_backdrop.texture = backdrop
	_panel.custom_minimum_size = panel_min_size
	_build_scrim()


func content() -> VBoxContainer:
	return %Content


## Voile construit depuis UiTokens (aucune couleur en dur dans la scène).
func _build_scrim() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	var near := UiTokens.SURFACE
	near.a = 0.9
	var middle := UiTokens.SURFACE
	middle.a = 0.55
	var far := UiTokens.SURFACE
	far.a = 0.25
	gradient.colors = PackedColorArray([near, middle, far])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 8
	_scrim.texture = texture
