extends MenuScreen

# N02 - Menu pause. Ouvre au-dessus du gameplay figé (get_tree().paused).
# Émet des actions vers l'UIRouter, ne connaît ni le router ni le monde.

@onready var _header: MenuHeader = %Header
@onready var _footer: MenuFooter = %Footer
@onready var _sector: Label = %Sector
@onready var _room: Label = %Room
@onready var _resume: MenuRowButton = %Resume
@onready var _restart: MenuRowButton = %Restart
@onready var _settings: MenuRowButton = %Settings
@onready var _main_menu: MenuRowButton = %MainMenu


func _ready() -> void:
	screen_id = &"N02"
	screen_title = "PAUSE"
	_header.back_pressed.connect(_on_resume)
	_resume.pressed.connect(_on_resume)
	_restart.pressed.connect(_on_restart)
	_settings.pressed.connect(_on_settings)
	_main_menu.pressed.connect(_on_main_menu)
	_sector.text = tr("SECTOR %s") % GameState.level_id.to_upper().replace("_", " ")
	_room.text = tr("ROOM %d,%d") % [GameState.room_cell.x, GameState.room_cell.y]
	register_rows([
		MenuRow.for_button(_resume),
		MenuRow.for_button(_restart),
		MenuRow.for_button(_settings),
		MenuRow.for_button(_main_menu),
	])


func focus_first() -> void:
	_resume.grab_focus()


func _on_resume() -> void:
	request_action(MenuActions.PAUSE_RESUME)


func _on_restart() -> void:
	request_action(MenuActions.GAME_RESTART)


func _on_settings() -> void:
	request_action(MenuActions.SETTINGS)


func _on_main_menu() -> void:
	request_action(MenuActions.TITLE)
