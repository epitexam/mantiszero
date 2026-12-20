extends MenuScreen

# N02 - Menu pause. Ouvre au-dessus du gameplay figé (get_tree().paused).
# Émet des actions vers l'UIRouter, ne connaît ni le router ni le monde.
# Le contenu vit sous MenuFrame : résolution via _frame.content().

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _sector: Label = _frame.content().get_node("InfoMargin/InfoStrip/Sector") as Label
@onready var _room: Label = _frame.content().get_node("InfoMargin/InfoStrip/Room") as Label
@onready var _resume: MenuRowButton = _frame.content().get_node("Items/Resume") as MenuRowButton
@onready var _restart: MenuRowButton = _frame.content().get_node("Items/Restart") as MenuRowButton
@onready var _settings: MenuRowButton = _frame.content().get_node("Items/Settings") as MenuRowButton
@onready var _main_menu: MenuRowButton = _frame.content().get_node("Items/MainMenu") as MenuRowButton


func _ready() -> void:
	screen_id = &"N02"
	screen_title = "PAUSE"
	_header.back_pressed.connect(_on_resume)
	_resume.pressed.connect(_on_resume)
	_restart.pressed.connect(_on_restart)
	_settings.pressed.connect(_on_settings)
	_main_menu.pressed.connect(_on_main_menu)
	_sector.text = tr("SECTOR %s") % GameState.level_id.trim_prefix("level_").to_upper()
	_room.text = tr("ROOM %d,%d") % [GameState.room_cell.x, GameState.room_cell.y]
	register_rows([
		MenuRow.for_button(_resume),
		MenuRow.for_button(_restart),
		MenuRow.for_button(_settings),
		MenuRow.for_button(_main_menu),
	])


func focus_first() -> void:
	if is_inside_tree():
		_resume.grab_focus()


func _on_resume() -> void:
	request_action(MenuActions.PAUSE_RESUME)


func _on_restart() -> void:
	request_action(MenuActions.GAME_RESTART)


func _on_settings() -> void:
	request_action(MenuActions.SETTINGS)


func _on_main_menu() -> void:
	request_action(MenuActions.TITLE)
