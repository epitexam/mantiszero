extends MenuScreen

# N05 - Sélection de secteur. Les cartes sont générées depuis LevelCatalog
# (deux niveaux réels pour l'instant) et le déploiement passe par pending_travel.
# Parcours : le focus navigue seulement ; ENTER/CLIC sélectionne un secteur,
# puis DEPLOY demande confirmation au router.

const CATALOG_PATH := "res://data/levels/catalog.tres"
const CARD_PATH := "res://scenes/ui/components/sector_card.tscn"

@onready var _header: MenuHeader = %Header
@onready var _list_scroll: ScrollContainer = $Frame/SafeMargin/Center/Panel/Content/BodyScroll/BodyMargin/BodyGrid/ListScroll
@onready var _details: PanelContainer = $Frame/SafeMargin/Center/Panel/Content/BodyScroll/BodyMargin/BodyGrid/Details
@onready var _list: VBoxContainer = %SectorList
@onready var _code: Label = %DossierCode
@onready var _status: Label = %DossierStatus
@onready var _name: Label = %DossierName
@onready var _brief: Label = %DossierBrief
@onready var _rooms: Label = %DossierRooms
@onready var _threat: Label = %DossierThreat
@onready var _action_bar: MenuActionBar = %ActionBar

var _selected_id := ""
var _selected_cell := Vector2i.ZERO
var _active_card: SectorCard


func _ready() -> void:
	screen_id = &"N05"
	screen_title = "SECTOR SELECT"
	Signals.attach(_header.back_pressed, _on_back)
	Signals.attach(_action_bar.secondary_pressed, _on_main_menu)
	Signals.attach(_action_bar.primary_pressed, _on_deploy)
	_clear_details()
	_build_list()
	_apply_layout.call_deferred(UiLayout.level(get_tree()))


func _apply_layout(level: StringName) -> void:
	if not is_node_ready():
		return
	var compact := level != UiLayout.LEVEL_REGULAR
	_details.custom_minimum_size.x = 0.0 if compact else 260.0
	_list_scroll.size_flags_vertical = (
		Control.SIZE_FILL if compact else Control.SIZE_EXPAND_FILL)
	_list_scroll.custom_minimum_size.y = (
		_list.get_combined_minimum_size().y if compact else 0.0)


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
		Signals.attach(card.pressed, _select.bind(level_id, data, card))
	var rows: Array = []
	for child in _list.get_children():
		if child is BaseButton:
			rows.append(MenuRow.for_button(child as BaseButton))
	rows.append(MenuRow.for_button(_action_bar.secondary_button()))
	rows.append(MenuRow.for_button(_action_bar.primary_button()))
	register_rows(rows, _header.back_button())


func _clear_details() -> void:
	_code.text = "---"
	_status.text = "---"
	_name.text = tr("SELECT A SECTOR")
	_brief.text = tr("Choose a sector to deploy.")
	_rooms.text = "--"
	_threat.text = "--"
	_action_bar.primary_disabled = true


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
	_action_bar.primary_disabled = card.locked
	refresh_rows()


func _on_deploy() -> void:
	if _selected_id.is_empty():
		return
	request_action(MenuActions.GAME_DEPLOY,
		{TravelRequest.LEVEL_ID: _selected_id, TravelRequest.CELL: _selected_cell})


func _on_back() -> void:
	request_action(MenuActions.BACK)


func _on_main_menu() -> void:
	request_action(MenuActions.TITLE)
