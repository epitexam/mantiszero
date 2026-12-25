@tool
class_name MenuScrim
extends ColorRect

# Voile de fond des menus : dégradé calculé par shader + dither, donc sans
# banding. Les couleurs viennent de UiTokens ; chaque écran règle les alphas
# et l'orientation selon sa maquette.

const SCRIM_SHADER := "res://assets/shaders/menu_scrim.gdshader"

@export var vertical := false
@export var start_alpha := 0.9
@export var middle_alpha := 0.55
@export var end_alpha := 0.25
@export var midpoint := 0.55


func _ready() -> void:
	var shader := load(SCRIM_SHADER) as Shader
	if shader == null:
		return
	var shader_material := ShaderMaterial.new()
	shader_material.shader = shader
	var start := UiTokens.SURFACE
	start.a = start_alpha
	var middle := UiTokens.SURFACE
	middle.a = middle_alpha
	var end := UiTokens.SURFACE
	end.a = end_alpha
	shader_material.set_shader_parameter(&"start_color", start)
	shader_material.set_shader_parameter(&"middle_color", middle)
	shader_material.set_shader_parameter(&"end_color", end)
	shader_material.set_shader_parameter(&"midpoint", midpoint)
	shader_material.set_shader_parameter(&"vertical", vertical)
	self.material = shader_material
