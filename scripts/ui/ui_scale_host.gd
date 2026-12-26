class_name UiScaleHost
extends Node

# Hôte de surface UI : maintient la taille logique et le facteur d'échelle de
# son parent Control, puis prévient les composants adaptatifs au moindre
# changement de fenêtre ou d'échelle UI.

signal layout_changed(size: Vector2, level: StringName, ui_scale: float)

const Signals := preload("res://scripts/components/signal_link.gd")

var _surface: Control
var _signature := Vector3.ZERO
var _ready_applied := false


func _ready() -> void:
	_surface = get_parent() as Control
	if _surface == null:
		return
	Signals.attach(get_tree().root.size_changed, refresh)
	Signals.attach(SettingsManager.settings_changed, _on_settings_changed)
	refresh()
	refresh.call_deferred()


func _on_settings_changed(_section: StringName) -> void:
	refresh()


func refresh() -> void:
	if _surface == null or not is_instance_valid(_surface) or not _surface.is_inside_tree():
		return
	var tree := _surface.get_tree()
	var size := UiLayout.logical_size(tree)
	var scale := UiLayout.scale_factor()
	var signature := Vector3(size.x, size.y, scale)
	if _ready_applied and signature.is_equal_approx(_signature):
		return
	_ready_applied = true
	_signature = signature
	UiLayout.apply_surface(_surface, tree)
	layout_changed.emit(size, UiLayout.level_for_size(size), scale)
