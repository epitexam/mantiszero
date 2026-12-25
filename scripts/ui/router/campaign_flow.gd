extends RefCounted

# Flux de campagne : continuer, nouvelle partie, déploiement et secteurs.
# Le flux ne touche ni à la pile de menus ni aux modales : il émet des
# demandes que l'UIRouter traduit en navigation, confirmation ou toast.

signal travel_requested(request: Dictionary)
signal screen_requested(id: StringName)
signal confirm_requested(title: String, message: String, on_confirm: Callable)
signal toast_requested(message: String)
signal quit_requested()
signal reload_requested()

const CampaignRoutes := preload("res://scripts/levels/campaign_routes.gd")
const World := preload("res://scripts/levels/world_manager.gd")

var routes := CampaignRoutes.new()


func continue_game(path: String = GameState.campaign_path) -> void:
	var snapshot := routes.continue_from(path)
	if snapshot.get(TravelRequest.FROM_BACKUP, false):
		toast_requested.emit(tr("BACKUP RESTORED"))
	if snapshot.is_empty():
		toast_requested.emit(tr("LOAD FAILED") if GameState.has_save(path) else tr("NO SAVE DATA"))
		return
	travel_requested.emit(snapshot)


func new_game() -> void:
	if GameState.has_save():
		confirm_requested.emit(tr("OVERWRITE SAVE"),
				tr("The existing campaign profile will be replaced."),
				_start_new_game)
	else:
		_start_new_game()


func _start_new_game() -> void:
	screen_requested.emit(&"N05")


func deploy(level_id: String, cell: Vector2i, mode: StringName = &"new") -> void:
	travel_requested.emit(routes.destination(level_id, cell, mode))


func deploy_next_sector() -> void:
	travel_requested.emit(routes.sector(false))


func replay_sector() -> void:
	travel_requested.emit(routes.sector(true))


func request_quit() -> void:
	confirm_requested.emit(tr("QUIT TO DESKTOP"), tr("Unsaved progress will be lost."),
			_quit_now)


func _quit_now() -> void:
	quit_requested.emit()


func restart_game(world: Node) -> void:
	var campaign := world as World
	if campaign and not GameState.checkpoint.is_empty():
		var entry := GameState.checkpoint
		var level_id: String = entry.level_id
		var cell: Vector2i = entry.cell
		if campaign.can_restore(level_id, cell):
			travel_requested.emit(entry.duplicate(true))
		else:
			toast_requested.emit(tr("LOAD FAILED"))
	elif world:
		reload_requested.emit()
	else:
		toast_requested.emit(tr("LOAD FAILED"))


func request_deploy(payload: Variant) -> void:
	if not payload is Dictionary:
		return
	var data: Dictionary = payload
	var level_id := str(data.get(TravelRequest.LEVEL_ID, "level_01"))
	var catalog := routes.catalog
	var level := catalog.get_level(level_id) if catalog != null else null
	var label := level.display_name if level != null else level_id.to_upper()
	confirm_requested.emit(tr("DEPLOY TO SECTOR"),
			tr("%s // CONFIRM DEPLOYMENT") % label,
			_deploy_from_payload.bind(payload))


func _deploy_from_payload(payload: Variant) -> void:
	if not payload is Dictionary:
		return
	var data: Dictionary = payload
	var level_id: String = str(data.get(TravelRequest.LEVEL_ID, "level_01"))
	var cell := Vector2i.ZERO
	var stored: Variant = data.get(TravelRequest.CELL, Vector2i.ZERO)
	if stored is Vector2i:
		cell = stored
	elif stored is Array:
		var pair: Array = stored
		if pair.size() != 2 or not (pair[0] is int or pair[0] is float) or not (pair[1] is int or pair[1] is float):
			toast_requested.emit(tr("LOAD FAILED"))
			return
		var x: float = pair[0]
		var y: float = pair[1]
		cell = Vector2i(int(x), int(y))
	else:
		toast_requested.emit(tr("LOAD FAILED"))
		return
	deploy(level_id, cell)
