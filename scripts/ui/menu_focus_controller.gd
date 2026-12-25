class_name MenuFocusController
extends Node

# Gère une liste ordonnée de MenuRow : une rangée = un arrêt de focus.
# Installe les voisins de focus (bouclage) pour que la navigation clavier /
# manette soit déterministe, et resynchronise l'index sur le focus réel.
# Les flèches ←→ sont traitées par la rangée focalisée dans son _gui_input()
# (avant la navigation du Viewport), pas ici.

signal row_changed(index: int)

const Signals := preload("res://scripts/components/signal_link.gd")

var _rows: Array[MenuRow] = []
var _index := 0
var _connected: Dictionary[Control, bool] = {}


func register_rows(rows: Array) -> void:
	_rows.clear()
	_rows.assign(rows)
	for row in _rows:
		if row.control == null:
			continue
		row.control.focus_mode = Control.FOCUS_ALL
		if _connected.has(row.control):
			continue
		Signals.attach(row.control.focus_entered, _on_focus_entered.bind(row))
		_connected[row.control] = true
	_install_neighbors()
	if _rows.is_empty():
		_index = 0
	else:
		_index = clampi(_index, 0, _rows.size() - 1)


func focus_row(index := -1) -> void:
	if _rows.is_empty():
		return
	var target := _nearest_valid(index if index >= 0 else _index, 1)
	if target < 0:
		return
	_index = target
	_rows[_index].control.grab_focus()


func current_row() -> MenuRow:
	if _rows.is_empty():
		return null
	return _rows[clampi(_index, 0, _rows.size() - 1)]


func row_count() -> int:
	return _rows.size()


## Recalcule les voisins de focus (après activation/désactivation d'une rangée).
func refresh_neighbors() -> void:
	_install_neighbors()


func _is_valid(row: MenuRow) -> bool:
	if row == null or row.control == null:
		return false
	if not row.control.is_visible_in_tree():
		return false
	if row.control.focus_mode == Control.FOCUS_NONE:
		return false
	if row.control is BaseButton and (row.control as BaseButton).disabled:
		return false
	return true


func _nearest_valid(start: int, direction: int) -> int:
	var count := _rows.size()
	if count == 0:
		return -1
	if SettingsManager.focus_loops:
		for offset in count:
			var candidate := wrapi(start + offset * direction, 0, count)
			if _is_valid(_rows[candidate]):
				return candidate
		return -1
	var index := clampi(start, 0, count - 1)
	while index >= 0 and index < count:
		if _is_valid(_rows[index]):
			return index
		index += direction
	return -1


func _install_neighbors() -> void:
	var valid: Array[int] = []
	for index in _rows.size():
		if _is_valid(_rows[index]):
			valid.append(index)
	if valid.is_empty():
		return
	for position in valid.size():
		var control := _rows[valid[position]].control
		var previous := _rows[valid[(position - 1 + valid.size()) % valid.size()]].control
		var next := _rows[valid[(position + 1) % valid.size()]].control
		if not SettingsManager.focus_loops:
			if position == 0:
				previous = control
			if position == valid.size() - 1:
				next = control
		control.focus_previous = control.get_path_to(previous)
		control.focus_next = control.get_path_to(next)
		control.focus_neighbor_top = control.get_path_to(previous)
		control.focus_neighbor_bottom = control.get_path_to(next)
		control.focus_neighbor_left = control.get_path_to(previous)
		control.focus_neighbor_right = control.get_path_to(next)


func _on_focus_entered(row: MenuRow) -> void:
	var found := _rows.find(row)
	if found < 0:
		return
	_index = found
	row_changed.emit(_index)
