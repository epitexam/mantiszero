class_name MenuFrame
extends Control

# Cadre commun des écrans de menu : fond illustré, voile dégradé directionnel
# et panneau central. Les écrans ajoutent leur contenu sous `Content`.

const SCRIM_SHADER := "res://assets/shaders/menu_scrim.gdshader"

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

@export var scrim_vertical := true:
	set(value):
		scrim_vertical = value
		if is_node_ready():
			_build_scrim()

@onready var _backdrop: TextureRect = %Backdrop
@onready var _scrim: ColorRect = %Scrim
@onready var _panel: PanelContainer = %Panel


func _ready() -> void:
	_backdrop.texture = backdrop
	_panel.custom_minimum_size = panel_min_size
	_build_scrim()


func content() -> VBoxContainer:
	return %Content


## Voile rendu par shader (précision par fragment + dither) : les couleurs
## viennent de UiTokens, rien n'est codé en dur dans la scène.
func _build_scrim() -> void:
	var shader := load(SCRIM_SHADER) as Shader
	if shader == null:
		return
	var material := ShaderMaterial.new()
	material.shader = shader
	var start := UiTokens.SURFACE
	start.a = 0.65
	var middle := UiTokens.SURFACE
	middle.a = 0.45
	var end := UiTokens.SURFACE
	end.a = 0.92
	material.set_shader_parameter(&"start_color", start)
	material.set_shader_parameter(&"middle_color", middle)
	material.set_shader_parameter(&"end_color", end)
	material.set_shader_parameter(&"midpoint", 0.55)
	material.set_shader_parameter(&"vertical", scrim_vertical)
	_scrim.material = material
