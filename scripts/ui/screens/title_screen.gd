extends MenuScreen

# N00 - Page de garde. Point d'entrée du jeu ; le bouton principal pousse N01.

@onready var _start: Button = %Start


func _ready() -> void:
	screen_id = &"N00"
	screen_title = "MANTISZERO"
	Signals.attach(InputPromptManager.input_device_changed, _refresh_prompt.unbind(2))
	_refresh_prompt()
	Signals.attach(_start.pressed, _on_start)
	register_rows([MenuRow.for_button(_start)])
	_start.grab_focus.call_deferred()


func focus_first() -> void:
	_start.grab_focus()

func _on_start() -> void:
	request_action(MenuActions.MAIN_MENU)


func _refresh_prompt() -> void:
	_start.text = InputPromptManager.menu_hint("PRESS START  [ENTER]")
