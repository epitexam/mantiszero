extends MenuScreen

# N09 - Mission échouée. Verrou anti-clic de 300 ms à l'ouverture.
# Contenu sous MenuFrame : résolution via _frame.content().

const LOCK_MS := 300

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _reason: Label = _frame.content().get_node("ReasonMargin/Reason") as Label
@onready var _time: Label = _frame.content().get_node("TelemetryMargin/Telemetry/TimeCell/TimeValue") as Label
@onready var _kills: Label = _frame.content().get_node("TelemetryMargin/Telemetry/KillsCell/KillsValue") as Label
@onready var _damage: Label = _frame.content().get_node("TelemetryMargin/Telemetry/DamageCell/DamageValue") as Label
@onready var _retry: MenuRowButton = _frame.content().get_node("Items/Retry") as MenuRowButton
@onready var _main_menu: MenuRowButton = _frame.content().get_node("Items/MainMenu") as MenuRowButton

var _unlock_at := 0


func _ready() -> void:
	screen_id = &"N09"
	screen_title = "MISSION FAILED"
	_reason.text = tr("INTEGRITY ZERO // SECTOR %s") % (
		GameState.level_id.trim_prefix("level_").to_upper())
	_time.text = GameState.format_run_time()
	_kills.text = str(GameState.get_stat(&"kills"))
	_damage.text = str(GameState.get_stat(&"damage_taken"))
	_retry.pressed.connect(_on_retry)
	_main_menu.pressed.connect(_on_main_menu)
	_unlock_at = Time.get_ticks_msec() + LOCK_MS
	register_rows([MenuRow.for_button(_retry), MenuRow.for_button(_main_menu)])
	focus_first.call_deferred()


func _on_retry() -> void:
	if Time.get_ticks_msec() < _unlock_at:
		return
	request_action(MenuActions.GAME_RESTART)


func _on_main_menu() -> void:
	request_action(MenuActions.TITLE)
