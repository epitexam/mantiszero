extends MenuScreen

# N11 - Crédits. Liste en deux colonnes, sortie immédiate [ÉCHAP] / RETOUR.
# Contenu sous MenuFrame : résolution via _frame.content().

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _close: Button = _frame.content().get_node("FooterMargin/Footer/Close") as Button


func _ready() -> void:
	screen_id = &"N11"
	screen_title = "CREDITS"
	_header.back_pressed.connect(_on_back)
	_close.pressed.connect(_on_back)
	register_rows([MenuRow.for_button(_close)])


func _on_back() -> void:
	request_action(MenuActions.BACK)
