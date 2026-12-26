class_name ToggleRow
extends BoxContainer

signal toggled(on: bool)

const Signals := preload("res://scripts/components/signal_link.gd")

@export var label_text := "Option":
	set(value):
		label_text = value
		accessibility_name = value
		if is_node_ready():
			_label.text = value

@export_multiline var description := "":
	set(value):
		description = value
		if is_node_ready():
			_apply_description()

@export var is_on := true:
	set(value):
		is_on = value
		if is_node_ready():
			_refresh()

@onready var _label: Label = %Label
@onready var _description: Label = %Description
@onready var _off: Button = %Off
@onready var _on: Button = %On


func _ready() -> void:
	_off.focus_mode = Control.FOCUS_NONE
	_on.focus_mode = Control.FOCUS_NONE
	_label.text = label_text
	_apply_description()
	Signals.attach(_off.pressed, set_on.bind(false))
	Signals.attach(_on.pressed, set_on.bind(true))
	Signals.attach(focus_entered, queue_redraw)
	Signals.attach(focus_exited, queue_redraw)
	Signals.attach(get_tree().root.size_changed, _apply_layout)
	Signals.attach(SettingsManager.settings_changed, _apply_layout.unbind(1))
	_refresh()
	_apply_layout()


func _apply_layout() -> void:
	if not is_node_ready() or not is_inside_tree():
		return
	var compact := UiLayout.is_compact(get_tree())
	UiLayout.configure_box(self, compact, int(UiLayout.spacing(get_tree())))


func row_activate() -> void:
	set_on(not is_on)


func row_adjust(direction: int) -> void:
	set_on(direction > 0)


func _gui_input(event: InputEvent) -> void:
	MenuRowInput.handle(self, event, row_adjust, row_activate)


func _draw() -> void:
	MenuRowInput.draw_focus(self, UiTokens.PRIMARY)


func set_on(value: bool, notify := true) -> void:
	is_on = value
	_refresh()
	if notify:
		toggled.emit(is_on)


func _apply_description() -> void:
	_description.text = description
	_description.visible = not description.is_empty()


func _refresh() -> void:
	_off.theme_type_variation = &"ToggleCellActive" if not is_on else &"ToggleCell"
	_on.theme_type_variation = &"ToggleCellActive" if is_on else &"ToggleCell"
	accessibility_description = tr("ON") if is_on else tr("OFF")
