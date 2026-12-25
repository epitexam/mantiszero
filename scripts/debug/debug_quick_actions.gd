extends RefCounted

# Sauvegarde et chargement rapides (F5/F9) dans un fichier distinct de la
# campagne, validés par le monde courant.

const World := preload("res://scripts/levels/world_manager.gd")
const QUICK_PATH := "user://debug_quick.json"


static func save_message(world: World, available: bool) -> String:
	if not available:
		return ""
	if world == null or not world.can_restore(GameState.level_id, GameState.room_cell):
		return "F5 // NO ACTIVE ROOM"
	if GameState.save_to(QUICK_PATH, world.player.health.current):
		return "F5 // DEBUG SAVED"
	return "F5 // SAVE FAILED"


static func read_snapshot(world: World) -> Dictionary:
	return GameState.read_save(QUICK_PATH, world.can_restore)


static func travel_to_snapshot(world: World, saved: Dictionary) -> bool:
	var level_id: String = saved.level_id
	var cell: Vector2i = saved.cell
	var loaded: bool = await world.travel_to(level_id, cell, RoomExit.Direction.NONE, saved)
	return loaded
