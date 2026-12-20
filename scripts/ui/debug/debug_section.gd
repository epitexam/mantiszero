class_name DebugSection
extends PanelContainer

# Panneau élémentaire de N08 : en-tête, lignes réutilisées, zone extra.

signal closed

@onready var _title: Label = %Title
@onready var _index: Label = %Index
@onready var _close: Button = %Close
@onready var _rows: VBoxContainer = %Rows
@onready var _extra: VBoxContainer = %Extra


func setup(title: String, index: String) -> void:
	_title.text = title
	_index.text = index
	_close.pressed.connect(_on_close)


func update_rows(rows: Array[DebugRow]) -> void:
	while _rows.get_child_count() < rows.size():
		_add_row_nodes()
	for index in _rows.get_child_count():
		var row := _rows.get_child(index) as HBoxContainer
		var has_row := index < rows.size()
		row.visible = has_row
		if not has_row:
			continue
		(row.get_child(0) as Label).text = rows[index].label
		(row.get_child(1) as Label).text = rows[index].value


func add_extra(control: Control) -> void:
	_extra.add_child(control)


func _add_row_nodes() -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.theme_type_variation = &"DebugHeader"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value := Label.new()
	value.theme_type_variation = &"DebugValue"
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	_rows.add_child(row)


func _on_close() -> void:
	visible = false
	closed.emit()
