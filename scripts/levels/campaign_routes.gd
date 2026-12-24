extends RefCounted

# Une demande validée sera consommée par le monde une fois la salle prête.
const PATH := "res://data/levels/catalog.tres"

var catalog := load(PATH) as LevelCatalog


func continue_from(path: String) -> Dictionary:
	if not catalog:
		return {}
	var entry := GameState.read_save(path, catalog.can_restore)
	if entry.is_empty():
		entry = GameState.read_save(path + ".bak", catalog.can_restore)
		if not entry.is_empty():
			entry[TravelRequest.FROM_BACKUP] = true
	return entry


func destination(level_id: String, cell: Vector2i, mode: StringName) -> Dictionary:
	if not catalog or not catalog.can_restore(level_id, cell):
		return {}
	return {TravelRequest.LEVEL_ID: level_id, TravelRequest.CELL: cell, TravelRequest.MODE: mode}


func sector(replay: bool) -> Dictionary:
	if not catalog:
		return {}
	var ids := catalog.get_ordered_ids()
	var index := ids.find(GameState.level_id)
	if index < 0:
		return {}
	var id := ids[index if replay else (index + 1) % ids.size()]
	var level := catalog.get_level(id)
	if not level:
		return {}
	return destination(id, level.start_cell,
			TravelRequest.MODE_REPLAY if replay else TravelRequest.MODE_NEXT)
