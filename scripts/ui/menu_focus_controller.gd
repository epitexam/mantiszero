class_name MenuFocusController
extends Node

# Gère une liste ordonnée de MenuRow : une rangée = un arrêt de focus.
# Installe les voisins de focus (bouclage) pour que la navigation clavier /
# manette soit déterministe, et resynchronise l'index sur le focus réel.
# Les flèches ←→ sont traitées par la rangée focalisée dans son _gui_input()
# (avant la navigation du Viewport), pas ici.

signal row_changed(index: int)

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
		row.control.focus_entered.connect(_on_focus_entered.bind(row))
		_connected[row.control] = true
	_install_neighbors()
	if _rows.is_empty():
		_index = 0
	else:
		_index = clampi(_index, 0, _rows.size() - 1)


func focus_row(index := -1) -> void:
	if _rows.is_empty():
		return
	_index = wrapi(index if index >= 0 else _index, 0, _rows.size())
	_rows[_index].control.grab_focus()


func current_row() -> MenuRow:
	if _rows.is_empty():
		return null
	return _rows[clampi(_index, 0, _rows.size() - 1)]


func row_count() -> int:
	return _rows.size()


func _install_neighbors() -> void:
	var count := _rows.size()
	if count == 0:
		return
	for index in count:
		var control := _rows[index].control
		if control == null:
			continue
		var previous := _rows[(index - 1 + count) % count].control
		var next := _rows[(index + 1) % count].control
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
