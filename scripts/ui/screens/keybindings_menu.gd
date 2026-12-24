extends BindingMenuScreen

# N06 - Contrôles gameplay. Capture et validation déléguées à BindingList.


func _screen_id() -> StringName:
	return &"N06"


func _screen_title() -> String:
	return "CONTROLS"


func _binding_actions() -> Array:
	return InputBindingRegistry.GAMEPLAY_ACTIONS


func _binding_groups() -> Dictionary:
	return BindingList.GAMEPLAY_GROUPS
