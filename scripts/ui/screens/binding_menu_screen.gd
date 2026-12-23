class_name BindingMenuScreen
extends MenuScreen

@onready var _header: MenuHeader = %Header
@onready var _binding_list: BindingList = %BindingList
@onready var _footer: MenuFooter = %Footer
@onready var _action_bar: MenuActionBar = %ActionBar


func _ready() -> void:
	screen_id = _screen_id()
	screen_title = _screen_title()
	Signals.attach(_header.back_pressed, _on_back)
	_binding_list.setup(_binding_actions(), _binding_groups())
	Signals.attach(_binding_list.status_changed, _on_status)
	Signals.attach(_binding_list.dirty_changed, _on_dirty_changed)
	Signals.attach(_action_bar.secondary_pressed, _on_reset)
	Signals.attach(_action_bar.primary_pressed, _on_apply)
	var rows: Array = []
	for control in _binding_list.get_row_controls():
		rows.append(MenuRow.for_button(control as BaseButton))
	rows.append(MenuRow.for_button(_action_bar.secondary_button()))
	rows.append(MenuRow.for_button(_action_bar.primary_button()))
	register_rows(rows, _header.back_button())
	setup_scroll_follow(%Scroll as ScrollContainer)


func _screen_id() -> StringName:
	return &"N06"


func _screen_title() -> String:
	return "CONTROLS"


func _binding_actions() -> Array:
	return InputBindingRegistry.GAMEPLAY_ACTIONS


func _binding_groups() -> Dictionary:
	return BindingList.GAMEPLAY_GROUPS


func _on_status(text: String) -> void:
	_footer.set_hints(text, "[ESC] BACK")


func _on_dirty_changed(dirty: bool) -> void:
	_action_bar.primary_text = tr("APPLY *") if dirty else tr("APPLY")


func has_unsaved_changes() -> bool:
	return _binding_list.is_dirty()


func _on_back() -> void:
	request_action(MenuActions.BACK)


func _on_reset() -> void:
	_binding_list.reset_bindings()


func _on_apply() -> void:
	if not _binding_list.apply():
		UIAudio.play_error_buzz()
