extends MenuScreen

# N00 - Page de garde. Point d'entrée du jeu ; le bouton principal pousse N01.

@onready var _start: Button = %Start
@onready var _title_block: MarginContainer = $Frame/SafeMargin/Center/Panel/Content/Scroll/Body/TitleBlock
@onready var _title: Label = $Frame/SafeMargin/Center/Panel/Content/Scroll/Body/TitleBlock/Title


func _ready() -> void:
	screen_id = &"N00"
	screen_title = "MANTISZERO"
	Signals.attach(InputPromptManager.input_device_changed, _refresh_prompt.unbind(2))
	_refresh_prompt()
	Signals.attach(_start.pressed, _on_start)
	register_rows([MenuRow.for_button(_start)])
	_apply_layout.call_deferred(UiLayout.level(get_tree()))
	_start.grab_focus.call_deferred()


func _apply_layout(level: StringName) -> void:
	if not is_node_ready():
		return
	var font_size := UiTokens.FONT_DISPLAY_XL
	var margin := 32
	if level == UiLayout.LEVEL_COMPACT:
		font_size = 48
		margin = 24
	elif level == UiLayout.LEVEL_TIGHT:
		font_size = 36
		margin = 16
	_title.add_theme_font_size_override("font_size", font_size)
	_title_block.add_theme_constant_override(&"margin_left", margin)
	_title_block.add_theme_constant_override(&"margin_top", margin)
	_title_block.add_theme_constant_override(&"margin_right", margin)
	_title_block.add_theme_constant_override(&"margin_bottom", margin)


func focus_first() -> void:
	_start.grab_focus()

func _on_start() -> void:
	request_action(MenuActions.MAIN_MENU)


func _refresh_prompt() -> void:
	_start.text = InputPromptManager.menu_hint("PRESS START  [ENTER]")
