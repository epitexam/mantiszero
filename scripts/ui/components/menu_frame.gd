@tool
class_name MenuFrame
extends Control

const Signals := preload("res://scripts/components/signal_link.gd")

# Cadre commun des écrans de menu : fond illustré, voile dégradé directionnel
# (MenuScrim) et panneau central. Les écrans ajoutent leur contenu sous `Content`.
# Seul responsable des marges de page et des bornes du panneau.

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
@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _panel: PanelContainer = %Panel


func _ready() -> void:
	_backdrop.texture = backdrop
	Signals.attach(resized, _refresh_layout)
	if not Engine.is_editor_hint():
		Signals.attach(SettingsManager.settings_changed, _on_settings_changed.unbind(1))
		Signals.attach(get_tree().root.size_changed, _refresh_layout)
	_refresh_layout()


func _on_settings_changed() -> void:
	_refresh_layout()


func _refresh_layout() -> void:
	if not is_node_ready() or not is_inside_tree():
		return
	var margin := roundi(
		float(UiTokens.PAGE_MARGIN) if Engine.is_editor_hint()
		else UiLayout.page_margin(get_tree()))
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		if _safe_margin.get_theme_constant(side) != margin:
			_safe_margin.add_theme_constant_override(side, margin)
	_fit_panel()


func _fit_panel() -> void:
	if not is_node_ready():
		return
	var margin: float = float(UiTokens.PAGE_MARGIN)
	if is_inside_tree() and not Engine.is_editor_hint():
		margin = UiLayout.page_margin(get_tree())
	var available: Vector2 = (size - Vector2.ONE * margin * 2.0).max(Vector2.ZERO)
	var target: Vector2 = panel_min_size
	if _has_scroll():
		if target.y > 0.0:
			target.y += maxf(0.0, size.y - 720.0) * 0.5
		else:
			target.y = available.y
		target.y = minf(available.y, maxf(target.y, 0.0))
	_panel.custom_minimum_size = Vector2(
		minf(target.x, available.x),
		minf(target.y, available.y)).max(Vector2.ZERO)


func _has_scroll() -> bool:
	for child in content().get_children():
		if child is ScrollContainer:
			return true
	return false


func content() -> VBoxContainer:
	return %Content
