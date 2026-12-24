extends MenuScreen

# N09 - Mission échouée. Verrou anti-clic de 300 ms à l'ouverture.

const LOCK_MS := 300

@onready var _header: MenuHeader = %Header
@onready var _reason: Label = %Reason
@onready var _time: Label = %TimeValue
@onready var _kills: Label = %KillsValue
@onready var _damage: Label = %DamageValue
@onready var _retry: MenuRowButton = %Retry
@onready var _main_menu: MenuRowButton = %MainMenu

var _unlock_at := 0


func _ready() -> void:
	screen_id = &"N09"
	screen_title = "MISSION FAILED"
	_reason.text = tr("INTEGRITY ZERO // SECTOR %s") % (
		GameState.level_id.trim_prefix("level_").to_upper())
	_time.text = GameState.format_run_time()
	_kills.text = str(GameState.get_stat(&"kills"))
	_damage.text = str(GameState.get_stat(&"damage_taken"))
	Signals.attach(_retry.pressed, _on_retry)
	Signals.attach(_main_menu.pressed, _on_main_menu)
	_unlock_at = Time.get_ticks_msec() + LOCK_MS
	register_rows([MenuRow.for_button(_retry), MenuRow.for_button(_main_menu)], _header.back_button())
	focus_first.call_deferred()


func _on_retry() -> void:
	if Time.get_ticks_msec() < _unlock_at:
		return
	request_action(MenuActions.GAME_RESTART)


func _on_main_menu() -> void:
	request_action(MenuActions.TITLE)
