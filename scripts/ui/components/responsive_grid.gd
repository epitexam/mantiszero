class_name ResponsiveGrid
extends GridContainer

# Passe de `wide_columns` à `compact_columns` selon la taille du viewport.
# Ne réécrit `columns` que si la valeur change (pas d'allocation par frame).

@export var wide_columns := 2
@export var compact_columns := 1


func _ready() -> void:
	get_tree().root.size_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var target := (
		compact_columns if UiTokens.is_compact(get_tree().root.size)
		else wide_columns)
	if columns != target:
		columns = target
