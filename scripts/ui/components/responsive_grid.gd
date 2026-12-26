class_name ResponsiveGrid
extends GridContainer

const Signals := preload("res://scripts/components/signal_link.gd")

# Passe de `wide_columns` à `compact_columns` selon la taille du viewport.
# Ne réécrit `columns` que si la valeur change (pas d'allocation par frame).

@export var wide_columns := 2
@export var compact_columns := 1


func _ready() -> void:
	Signals.attach(get_tree().root.size_changed, _refresh)
	Signals.attach(SettingsManager.settings_changed, _on_settings_changed.unbind(1))
	_refresh()


func _on_settings_changed() -> void:
	_refresh()


func _refresh() -> void:
	var target := (
		compact_columns if UiLayout.is_compact(get_tree())
		else wide_columns)
	if columns != target:
		columns = target
