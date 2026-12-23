extends BindingMenuScreen

# N07 - Contrôles de navigation des menus (ui_*).


func _screen_id() -> StringName:
	return &"N07"


func _screen_title() -> String:
	return "MENU CONTROLS"


func _binding_actions() -> Array:
	return InputBindingRegistry.MENU_ACTIONS


func _binding_groups() -> Dictionary:
	return BindingList.MENU_GROUPS
