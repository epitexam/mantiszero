extends MenuScreen

# N05 - Sélection de secteur. Les cartes sont générées depuis LevelCatalog
# (deux niveaux réels pour l'instant) et le déploiement passe par pending_travel.
# Parcours : le focus navigue seulement ; ENTER/CLIC sélectionne un secteur,
# puis DEPLOY demande confirmation au router.
# Contenu sous MenuFrame : résolution via _frame.content().

const CATALOG_PATH := "res://data/levels/catalog.tres"
const CARD_PATH := "res://scenes/ui/components/sector_card.tscn"

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _list: VBoxContainer = _frame.content().get_node("BodyScroll/BodyMargin/BodyGrid/ListScroll/SectorList") as VBoxContainer
@onready var _code: Label = _frame.content().get_node("BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/DetailsHeader/DossierCode") as Label
@onready var _status: Label = _frame.content().get_node("BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/DetailsHeader/DossierStatus") as Label
@onready var _name: Label = _frame.content().get_node("BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/DossierName") as Label
@onready var _brief: Label = _frame.content().get_node("BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/DossierBrief") as Label
@onready var _rooms: Label = _frame.content().get_node("BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/RoomsRow/DossierRooms") as Label
@onready var _threat: Label = _frame.content().get_node("BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/ThreatRow/DossierThreat") as Label
@onready var _deploy: Button = _frame.content().get_node("ActionsMargin/Actions/Deploy") as Button
@onready var _main_menu: Button = _frame.content().get_node("ActionsMargin/Actions/MainMenu") as Button

var _selected_id := ""
var _selected_cell := Vector2i.ZERO
var _active_card: SectorCard


func _ready() -> void:
	screen_id = &"N05"
	screen_title = "SECTOR SELECT"
	_header.back_pressed.connect(_on_back)
	_deploy.pressed.connect(_on_deploy)
	_main_menu.pressed.connect(_on_main_menu)
	_clear_details()
	_build_list()


func focus_first() -> void:
	if _active_card != null:
		_active_card.grab_focus()
	elif _list.get_child_count() > 0:
		(_list.get_child(0) as Control).grab_focus()


func _build_list() -> void:
	var catalog := load(CATALOG_PATH) as LevelCatalog
	if catalog == null:
		return
	var card_scene := load(CARD_PATH) as PackedScene
	var ids := catalog.get_ordered_ids()
	for index in ids.size():
		var level_id := ids[index]
		var data := catalog.get_level(level_id)
		if data == null:
			continue
		var card := card_scene.instantiate() as SectorCard
		# Une rangée = une carte : les cartes se partagent la hauteur de la liste.
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_list.add_child(card)
		card.index_text = "%02d" % (index + 1)
		card.title_text = data.display_name
		card.meta_text = tr("%s // %d ROOMS") % [data.sector_code, data.rooms.size()]
		card.pressed.connect(_select.bind(level_id, data, card))
	var rows: Array = []
	for child in _list.get_children():
		if child is BaseButton:
			rows.append(MenuRow.for_button(child))
	rows.append(MenuRow.for_button(_deploy))
	rows.append(MenuRow.for_button(_main_menu))
	register_rows(rows)


func _clear_details() -> void:
	_code.text = "---"
	_status.text = "---"
	_name.text = tr("SELECT A SECTOR")
	_brief.text = tr("Choose a sector to deploy.")
	_rooms.text = "--"
	_threat.text = "--"
	_deploy.disabled = true


func _select(level_id: String, data: LevelData, card: SectorCard) -> void:
	if data == null:
		return
	_selected_id = level_id
	_selected_cell = data.start_cell
	if _active_card != null and _active_card != card:
		_active_card.set_active(false)
	_active_card = card
	if _active_card != null:
		_active_card.set_active(true)
	_code.text = data.sector_code
	_status.text = tr("LOCKED") if card.locked else tr("READY")
	_name.text = data.display_name
	_brief.text = data.description
	_rooms.text = str(data.rooms.size())
	_threat.text = data.threat
	_deploy.disabled = card.locked
	refresh_rows()


func _on_deploy() -> void:
	if _selected_id.is_empty():
		return
	request_action(MenuActions.GAME_DEPLOY,
		{"level_id": _selected_id, "cell": _selected_cell})


func _on_back() -> void:
	request_action(MenuActions.BACK)


func _on_main_menu() -> void:
	request_action(MenuActions.TITLE)
