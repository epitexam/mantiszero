extends MenuScreen

# N11 - Crédits. Liste en deux colonnes, sortie immédiate [ÉCHAP] / RETOUR.

@onready var _header: MenuHeader = %Header
@onready var _action_bar: MenuActionBar = %ActionBar
@onready var _body: VBoxContainer = $Frame/SafeMargin/Center/Panel/Content/Scroll/BodyMargin/Body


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
	_apply_layout.call_deferred(UiLayout.level(get_tree()))


func _apply_layout(level: StringName) -> void:
	if not is_node_ready():
		return
	var role_width := 240.0
	if level == UiLayout.LEVEL_COMPACT:
		role_width = 148.0
	elif level == UiLayout.LEVEL_TIGHT:
		role_width = 104.0
	for child in _body.get_children():
		var row := child as HBoxContainer
		if row == null:
			continue
		var role := row.get_child(0) as Label
		if role == null:
			continue
		role.custom_minimum_size.x = role_width
		role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _on_back() -> void:
	request_action(MenuActions.BACK)
