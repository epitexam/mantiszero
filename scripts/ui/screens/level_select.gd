extends MenuScreen

# N05 - Sélection de secteur. Les cartes sont générées depuis LevelCatalog
# (deux niveaux réels pour l'instant) et le déploiement passe par pending_travel.

const CATALOG_PATH := "res://data/levels/catalog.tres"
const CARD_PATH := "res://scenes/ui/components/sector_card.tscn"

@onready var _header: MenuHeader = %Header
@onready var _list: VBoxContainer = %SectorList
@onready var _code: Label = %DossierCode
@onready var _status: Label = %DossierStatus
@onready var _name: Label = %DossierName
@onready var _brief: Label = %DossierBrief
@onready var _rooms: Label = %DossierRooms
@onready var _threat: Label = %DossierThreat
@onready var _deploy: Button = %Deploy
@onready var _main_menu: Button = %MainMenu

var _selected_id := ""
var _selected_cell := Vector2i.ZERO


func _ready() -> void:
	screen_id = &"N05"
	screen_title = "SECTOR SELECT"
	_header.back_pressed.connect(_on_back)
	_deploy.pressed.connect(_on_deploy)
	_main_menu.pressed.connect(_on_main_menu)
	_build_list()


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
		_list.add_child(card)
		card.index_text = "%02d" % (index + 1)
		card.title_text = data.display_name
		card.meta_text = "%s // %s" % [data.sector_code, data.threat]
		card.pressed.connect(_on_sector_pressed.bind(level_id, data))
	if not ids.is_empty():
		_select(ids[0], catalog.get_level(ids[0]))
	var chain: Array[Control] = []
	for child in _list.get_children():
		if child is Control:
			chain.append(child)
	chain.append_array([_deploy, _main_menu])
	setup_focus_chain(chain)


func _on_sector_pressed(level_id: String, data: LevelData) -> void:
	_select(level_id, data)


func _select(level_id: String, data: LevelData) -> void:
	if data == null:
		return
	_selected_id = level_id
	_selected_cell = data.start_cell
	_code.text = data.sector_code
	_status.text = "ACTIVE"
	_name.text = data.display_name
	_brief.text = data.description
	_rooms.text = str(data.rooms.size())
	_threat.text = data.threat


func _on_deploy() -> void:
	if _selected_id.is_empty():
		return
	request_action(MenuActions.GAME_DEPLOY,
		{"level_id": _selected_id, "cell": _selected_cell})


func _on_back() -> void:
	request_action(MenuActions.BACK)


func _on_main_menu() -> void:
	request_action(MenuActions.TITLE)
