extends MenuScreen

# N11 - Crédits. Liste en deux colonnes, sortie immédiate [ÉCHAP] / RETOUR.

@onready var _header: MenuHeader = %Header
@onready var _action_bar: MenuActionBar = %ActionBar


func _ready() -> void:
	screen_id = &"N11"
	screen_title = "CREDITS"
	Signals.attach(_header.back_pressed, _on_back)
	Signals.attach(_action_bar.secondary_pressed, _on_back)
	Signals.attach(_action_bar.primary_pressed, _on_back)
	register_rows([
		MenuRow.for_button(_action_bar.secondary_button()),
		MenuRow.for_button(_action_bar.primary_button()),
	], _header.back_button())


func _on_back() -> void:
	request_action(MenuActions.BACK)
