extends MenuScreen

# N06 - Contrôles gameplay. Capture et validation déléguées à BindingList.
# Contenu sous MenuFrame : résolution via _frame.content().

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _binding_list: BindingList = _frame.content().get_node("Scroll/BodyMargin/BindingList") as BindingList
@onready var _footer: MenuFooter = _frame.content().get_node("FooterMargin/Footer") as MenuFooter
@onready var _action_bar: MenuActionBar = _frame.content().get_node("ActionBar") as MenuActionBar


func _ready() -> void:
	screen_id = &"N06"
	screen_title = "CONTROLS"
	_header.back_pressed.connect(_on_back)
	_binding_list.setup(InputBindingRegistry.GAMEPLAY_ACTIONS, BindingList.GAMEPLAY_GROUPS)
	_binding_list.status_changed.connect(_on_status)
	_action_bar.secondary_pressed.connect(_on_reset)
	_action_bar.primary_pressed.connect(_on_apply)
	var rows: Array = []
	for control in _binding_list.get_row_controls():
		rows.append(MenuRow.for_button(control as BaseButton))
	rows.append(MenuRow.for_button(_action_bar.secondary_button()))
	rows.append(MenuRow.for_button(_action_bar.primary_button()))
	register_rows(rows)
	setup_scroll_follow(_frame.content().get_node("Scroll"))


func _on_status(text: String) -> void:
	_footer.set_hints(text, "[ESC] BACK")


func _on_back() -> void:
	request_action(MenuActions.BACK)


func _on_reset() -> void:
	_binding_list.reset_bindings()


func _on_apply() -> void:
	SettingsManager.save_input_overrides()
	_binding_list.mark_clean()
	_on_status("INPUT SAVED")
