extends MenuScreen

# N00 - Page de garde. Point d'entrée du jeu ; le bouton principal pousse N01.

@onready var _frame: MenuFrame = $Frame
@onready var _start: Button = _frame.content().get_node("Start") as Button


func _ready() -> void:
	screen_id = &"N00"
	screen_title = "MANTISZERO"
	_start.pressed.connect(_on_start)
	register_rows([MenuRow.for_button(_start)])
	_start.grab_focus.call_deferred()


func focus_first() -> void:
	_start.grab_focus()

func _on_start() -> void:
	request_action(MenuActions.MAIN_MENU)
