extends MenuScreen

# N06 - Contrôles gameplay. Capture et validation déléguées à BindingList.

@onready var _header: MenuHeader = %Header
@onready var _binding_list: BindingList = %BindingList
@onready var _footer: MenuFooter = %Footer
@onready var _action_bar: MenuActionBar = %ActionBar


func _ready() -> void:
	screen_id = &"N06"
	screen_title = "CONTROLS"
	Signals.attach(_header.back_pressed, _on_back)
	_binding_list.setup(InputBindingRegistry.GAMEPLAY_ACTIONS, BindingList.GAMEPLAY_GROUPS)
	Signals.attach(_binding_list.status_changed, _on_status)
	Signals.attach(_action_bar.secondary_pressed, _on_reset)
	Signals.attach(_action_bar.primary_pressed, _on_apply)
	var rows: Array = []
	for control in _binding_list.get_row_controls():
		rows.append(MenuRow.for_button(control as BaseButton))
	rows.append(MenuRow.for_button(_action_bar.secondary_button()))
	rows.append(MenuRow.for_button(_action_bar.primary_button()))
	register_rows(rows)
	setup_scroll_follow(%Scroll as ScrollContainer)


func _on_status(text: String) -> void:
	_footer.set_hints(text, "[ESC] BACK")


func _on_back() -> void:
	request_action(MenuActions.BACK)


func _on_reset() -> void:
	_binding_list.reset_bindings()


func _on_apply() -> void:
	if not _binding_list.apply():
		UIAudio.play_error_buzz()
