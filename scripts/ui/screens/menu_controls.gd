extends MenuScreen

# N07 - Contrôles de navigation des menus (ui_*).
# Même contrat que N06 avec le jeu d'actions de l'interface.

@onready var _header: MenuHeader = %Header
@onready var _footer: MenuFooter = %Footer
@onready var _binding_list: BindingList = %BindingList
@onready var _reset: Button = %Reset
@onready var _apply: Button = %Apply


func _ready() -> void:
	screen_id = &"N07"
	screen_title = "MENU CONTROLS"
	_header.back_pressed.connect(_on_back)
	_binding_list.setup(InputBindingRegistry.MENU_ACTIONS, BindingList.MENU_GROUPS)
	_binding_list.status_changed.connect(_on_status)
	_reset.pressed.connect(_on_reset)
	_apply.pressed.connect(_on_apply)
	var rows: Array = []
	for control in _binding_list.get_row_controls():
		rows.append(MenuRow.for_button(control as BaseButton))
	rows.append(MenuRow.for_button(_reset))
	rows.append(MenuRow.for_button(_apply))
	register_rows(rows)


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
