class_name DebugSection
extends PanelContainer

# Panneau élémentaire de N08 : en-tête pliable, lignes réutilisées, zone extra.

signal drag_requested(section: DebugSection, grab: Vector2)
signal close_requested(section: DebugSection)
signal collapsed_changed(collapsed: bool)

const Signals := preload("res://scripts/components/signal_link.gd")

const TONE_VARIATIONS: Dictionary[int, StringName] = {
	DebugRow.Tone.NORMAL: &"DebugValue",
	DebugRow.Tone.MUTED: &"DebugValueMuted",
	DebugRow.Tone.WARN: &"DebugValueWarn",
	DebugRow.Tone.ERROR: &"DebugValueError",
}

@onready var _title: Label = %Title
@onready var _index: Label = %Index
@onready var _toggle: Button = %Toggle
@onready var _body: VBoxContainer = %Body
@onready var _rows: VBoxContainer = %Rows
@onready var _extra: VBoxContainer = %Extra

var _collapsed := false
var _filter := ""
var _row_labels: Array[String] = []
var _filter_collapsed := false
var _collapsed_before_filter := false


func setup(title: String, index: String) -> void:
	_title.text = title
	_title.mouse_filter = Control.MOUSE_FILTER_STOP
	_title.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_title.tooltip_text = "Drag to detach / F8 resets layout"
	Signals.attach(_title.gui_input, _title_input)
	Signals.attach((%Close as Button).pressed, func() -> void: close_requested.emit(self))
	_index.text = index
	Signals.attach(_toggle.pressed, toggle_collapsed)


func set_collapsed(collapsed: bool) -> void:
	_collapsed = collapsed
	_body.visible = not collapsed
	_toggle.text = "▸" if collapsed else "▾"
	collapsed_changed.emit(collapsed)


func is_collapsed() -> bool:
	return _collapsed


func toggle_collapsed() -> void:
	set_collapsed(not _collapsed)


## Masque les lignes hors filtre et replie la section si plus rien ne
## correspond. Rend le nombre de lignes restantes.
func apply_filter(query: String) -> int:
	_filter = query.strip_edges().to_lower()
	var matches := _apply_visibility()
	if _filter.is_empty():
		if _filter_collapsed:
			_filter_collapsed = false
			set_collapsed(_collapsed_before_filter)
	elif matches == 0:
		if not _filter_collapsed:
			_filter_collapsed = true
			_collapsed_before_filter = _collapsed
		set_collapsed(true)
	elif _filter_collapsed:
		_filter_collapsed = false
		set_collapsed(_collapsed_before_filter)
	return matches


func update_rows(rows: Array[DebugRow]) -> void:
	while _rows.get_child_count() < rows.size():
		_add_row_nodes()
	_row_labels.clear()
	for index in _rows.get_child_count():
		var row := _rows.get_child(index) as HBoxContainer
		var has_row := index < rows.size()
		if not has_row:
			row.visible = false
			continue
		_row_labels.append(rows[index].label)
		(row.get_child(0) as Label).text = rows[index].label
		var value := row.get_child(1) as Label
		value.text = rows[index].value
		var variation: StringName = TONE_VARIATIONS.get(rows[index].tone, &"DebugValue")
		value.theme_type_variation = variation
	var _visible_count := _apply_visibility()


func _apply_visibility() -> int:
	var matches := 0
	for index in _row_labels.size():
		var row := _rows.get_child(index) as HBoxContainer
		var matched := _filter.is_empty() or _row_labels[index].to_lower().contains(_filter)
		row.visible = matched
		if matched:
			matches += 1
	return matches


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
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.size_flags_stretch_ratio = 1.8
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	_rows.add_child(row)

func _title_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		drag_requested.emit(self, _title.global_position - global_position + click.position)
		_title.accept_event()
