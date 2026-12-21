extends MenuScreen

# N11 - Crédits. Liste en deux colonnes, sortie immédiate [ÉCHAP] / RETOUR.
# Contenu sous MenuFrame : résolution via _frame.content().

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _action_bar: MenuActionBar = _frame.content().get_node("ActionBar") as MenuActionBar


func _ready() -> void:
	screen_id = &"N11"
	screen_title = "CREDITS"
	_header.back_pressed.connect(_on_back)
	_action_bar.secondary_pressed.connect(_on_back)
	_action_bar.primary_pressed.connect(_on_back)
	register_rows([
		MenuRow.for_button(_action_bar.secondary_button()),
		MenuRow.for_button(_action_bar.primary_button()),
	])


func _on_back() -> void:
	request_action(MenuActions.BACK)
