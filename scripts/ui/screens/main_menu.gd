extends MenuScreen

# N01 - Menu principal. Hub racine vers le jeu et les sous-écrans.
# Le contenu vit sous MenuFrame : les nœuds sont résolus via _frame.content().

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _continue: MenuRowButton = _frame.content().get_node("Items/Continue") as MenuRowButton
@onready var _new_game: MenuRowButton = _frame.content().get_node("Items/NewGame") as MenuRowButton
@onready var _settings: MenuRowButton = _frame.content().get_node("Items/Settings") as MenuRowButton
@onready var _credits: MenuRowButton = _frame.content().get_node("Items/Credits") as MenuRowButton
@onready var _quit: MenuRowButton = _frame.content().get_node("Items/Quit") as MenuRowButton


func _ready() -> void:
	screen_id = &"N01"
	screen_title = "MAIN MENU"
	_continue.disabled = not GameState.has_save()
	_header.back_pressed.connect(_on_back)
	_continue.pressed.connect(_on_continue)
	_new_game.pressed.connect(_on_new_game)
	_settings.pressed.connect(_on_settings)
	_credits.pressed.connect(_on_credits)
	_quit.pressed.connect(_on_quit)
	var rows: Array = []
	if not _continue.disabled:
		rows.append(MenuRow.for_button(_continue))
	for button in [_new_game, _settings, _credits, _quit]:
		rows.append(MenuRow.for_button(button))
	register_rows(rows)


func focus_first() -> void:
	if not _continue.disabled:
		_continue.grab_focus()
	else:
		_new_game.grab_focus()


func _on_back() -> void:
	request_action(MenuActions.BACK)


func _on_continue() -> void:
	request_action(MenuActions.CONTINUE)


func _on_new_game() -> void:
	request_action(MenuActions.NEW_GAME)


func _on_settings() -> void:
	request_action(MenuActions.SETTINGS)


func _on_credits() -> void:
	request_action(MenuActions.CREDITS)


func _on_quit() -> void:
	request_action(MenuActions.GAME_QUIT)
