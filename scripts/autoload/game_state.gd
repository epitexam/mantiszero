extends Node

# Autoload "GameState" : mémoire persistante du monde.
# Flags (ennemis tués, portes, objets), position du joueur, progression.
# Sérialisable en JSON pour la sauvegarde.
# Les flags stockent des Variant : has_flag teste la véracité (== true).

const SAVE_PATH := "user://save.json"
const Store := preload("res://scripts/levels/checkpoint_store.gd")
const SAVE_VERSION := Store.VERSION

var campaign_path := SAVE_PATH
var checkpoint: Dictionary = {}

var level_id := "level_01"
var room_cell := Vector2i.ZERO
var flags: Dictionary[String, Variant] = {}
## Voyage demandé par un menu : consommé par WorldManager au démarrage.
var pending_travel: Dictionary = {}
## Statistiques de la run courante (temps, dégâts, éliminations...).
var run_stats: Dictionary[StringName, int] = {}
var active_seconds := 0.0


func has_save(path := campaign_path) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


func record_stat(key: StringName, amount: int = 1) -> void:
	run_stats[key] = get_stat(key) + amount


func get_stat(key: StringName) -> int:
	return run_stats[key] if run_stats.has(key) else 0


func get_run_seconds() -> int:
	return floori(active_seconds + 0.000001)


func format_run_time() -> String:
	var total := get_run_seconds()
	return "%02d:%02d:%02d" % [
		floori(total / 3600.0),
		floori((total % 3600) / 60.0),
		total % 60,
	]


func set_flag(key: String, value: Variant = true) -> void:
	if value == null:
		var _removed := flags.erase(key)
	else:
		flags[key] = value


func has_flag(key: String) -> bool:
	return flags.get(key, false) == true


func snapshot(hp: int, side := -1) -> Dictionary:
	return {"level_id": level_id, "cell": room_cell, "flags": flags.duplicate(true),
			"stats": run_stats.duplicate(), "hp": hp, "side": side,
			"elapsed_ms": roundi(active_seconds * 1000.0)}


func begin_room(hp: int, side: int, persist: bool) -> bool:
	checkpoint = snapshot(hp, side)
	return not persist or Store.write(campaign_path, checkpoint)


func save_to(path := campaign_path, hp := Store.MAX_INT) -> bool:
	return Store.write(path, snapshot(hp))


func read_save(path := campaign_path, validate_destination := Callable()) -> Dictionary:
	return Store.read(path, validate_destination)


func load_from(path := campaign_path, validate_destination := Callable()) -> bool:
	var catalog: LevelCatalog
	if not validate_destination.is_valid():
		catalog = load("res://data/levels/catalog.tres") as LevelCatalog
		if not catalog:
			return false
		validate_destination = catalog.can_restore
	var saved := read_save(path, validate_destination)
	if saved.is_empty():
		return false
	restore(saved)
	return true


func advance_active_time(delta: float) -> void:
	active_seconds += delta


func forget_level(level_id_to_forget: String) -> void:
	for key: String in flags.keys():
		if key.begins_with(level_id_to_forget + "/"):
			var _removed := flags.erase(key)


func validate_travel(request: Dictionary) -> bool:
	if not TravelRequest.is_snapshot(request):
		return true
	var saved_flags: Variant = request.get(TravelRequest.FLAGS)
	var saved_stats: Variant = request.get(TravelRequest.STATS)
	var saved_elapsed: Variant = request.get(TravelRequest.ELAPSED_MS)
	var saved_hp: Variant = request.get(TravelRequest.HP)
	return saved_flags is Dictionary and saved_stats is Dictionary \
		and (saved_hp is int or saved_hp is float) \
		and (saved_elapsed is int or saved_elapsed is float) \
		and request.get(TravelRequest.LEVEL_ID) is String and request.get(TravelRequest.CELL) is Vector2i


# Applique une transition de salle après validation complète du snapshot.
func apply_travel(level_id_to_load: String, cell: Vector2i, request: Dictionary) -> bool:
	if not validate_travel(request):
		return false
	if TravelRequest.is_snapshot(request):
		restore(request)
	elif request.get(TravelRequest.MODE) == TravelRequest.MODE_NEW:
		reset()
	elif request.get(TravelRequest.MODE) == TravelRequest.MODE_REPLAY:
		forget_level(level_id_to_load)
		reset_attempt()
	elif level_id_to_load != level_id or request.get(TravelRequest.MODE) == TravelRequest.MODE_NEXT:
		reset_attempt()
	level_id = level_id_to_load
	room_cell = cell
	return true


func restore(saved: Dictionary) -> void:
	level_id = saved.level_id
	room_cell = saved.cell
	var saved_flags: Dictionary = saved.flags
	var saved_stats: Dictionary = saved.stats
	flags.assign(saved_flags)
	run_stats.assign(saved_stats)
	active_seconds = saved.elapsed_ms / 1000.0


func reset_attempt() -> void:
	run_stats.clear()
	active_seconds = 0.0


func reset() -> void:
	level_id = "level_01"
	room_cell = Vector2i.ZERO
	flags.clear()
	checkpoint = {}
	reset_attempt()
