class_name ResponsiveGrid
extends GridContainer

const Signals := preload("res://scripts/components/signal_link.gd")

# Passe de `wide_columns` à `compact_columns` selon la taille du viewport.
# Ne réécrit `columns` que si la valeur change (pas d'allocation par frame).

@export var wide_columns := 2
@export var compact_columns := 1


func _ready() -> void:
	Signals.attach(get_tree().root.size_changed, _refresh)
	_refresh()


func _refresh() -> void:
	var target := (
		compact_columns if UiTokens.is_compact(get_tree().root.size)
		else wide_columns)
	if columns != target:
		columns = target
