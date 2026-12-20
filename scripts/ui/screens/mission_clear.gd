extends MenuScreen

# N10 - Bilan de secteur : rang tactique, télémétrie de run et navigation.
# Contenu sous MenuFrame : résolution via _frame.content().

const CATALOG_PATH := "res://data/levels/catalog.tres"

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _rank: Label = _frame.content().get_node("RankMargin/RankStrip/Rank") as Label
@onready var _time: Label = _frame.content().get_node("TelemetryMargin/Telemetry/TimeCell/TimeValue") as Label
@onready var _damage: Label = _frame.content().get_node("TelemetryMargin/Telemetry/DamageCell/DamageValue") as Label
@onready var _kills: Label = _frame.content().get_node("TelemetryMargin/Telemetry/KillsCell/KillsValue") as Label
@onready var _dodges: Label = _frame.content().get_node("TelemetryMargin/Telemetry/DodgesCell/DodgesValue") as Label
@onready var _next: Label = _frame.content().get_node("NextMargin/NextStrip/NextValue") as Label
@onready var _next_sector: MenuRowButton = _frame.content().get_node("Items/NextSector") as MenuRowButton
@onready var _replay: MenuRowButton = _frame.content().get_node("Items/Replay") as MenuRowButton
@onready var _main_menu: MenuRowButton = _frame.content().get_node("Items/MainMenu") as MenuRowButton


func _ready() -> void:
	screen_id = &"N10"
	screen_title = "SECTOR REPORT"
	_rank.text = _compute_rank()
	_time.text = GameState.format_run_time()
	_damage.text = str(GameState.get_stat(&"damage_taken"))
	_kills.text = str(GameState.get_stat(&"kills"))
	_dodges.text = str(GameState.get_stat(&"perfect_dodges"))
	_next.text = tr("%s // UNLOCKED") % tr(_next_sector_name())
	_next_sector.pressed.connect(_on_next_sector)
	_replay.pressed.connect(_on_replay)
	_main_menu.pressed.connect(_on_main_menu)
	register_rows([
		MenuRow.for_button(_next_sector),
		MenuRow.for_button(_replay),
		MenuRow.for_button(_main_menu),
	])


func _compute_rank() -> String:
	var damage := GameState.get_stat(&"damage_taken")
	if damage == 0:
		return "S"
	if damage < 30:
		return "A"
	if damage < 60:
		return "B"
	return "C"


func _next_sector_name() -> String:
	var catalog := load(CATALOG_PATH) as LevelCatalog
	if catalog == null:
		return "SECTOR 01"
	var ids := catalog.get_ordered_ids()
	if ids.is_empty():
		return "SECTOR 01"
	var index := ids.find(GameState.level_id)
	var level := catalog.get_level(ids[(index + 1) % ids.size()])
	return level.display_name if level != null else "SECTOR 01"


func _on_next_sector() -> void:
	request_action(MenuActions.GAME_NEXT_SECTOR)


func _on_replay() -> void:
	request_action(MenuActions.GAME_REPLAY)


func _on_main_menu() -> void:
	request_action(MenuActions.TITLE)
