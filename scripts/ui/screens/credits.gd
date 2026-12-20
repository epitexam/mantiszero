extends MenuScreen

# N11 - Crédits. Liste en deux colonnes, sortie immédiate [ÉCHAP] / RETOUR.

@onready var _header: MenuHeader = %Header
@onready var _close: Button = %Close


func _ready() -> void:
	screen_id = &"N11"
	screen_title = "CREDITS"
	_header.back_pressed.connect(_on_back)
	_close.pressed.connect(_on_back)
	setup_focus_chain([_close])


func _on_back() -> void:
	request_action(MenuActions.BACK)
