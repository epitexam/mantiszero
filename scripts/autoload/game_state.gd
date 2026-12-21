extends Node

# Autoload "GameState" : mémoire persistante du monde.
# Flags (ennemis tués, portes, objets), position du joueur, progression.
# Sérialisable en JSON pour la sauvegarde.
# Les flags stockent des Variant : has_flag teste la véracité (== true).

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1

var level_id := "level_01"
var room_cell := Vector2i.ZERO
var flags: Dictionary[String, Variant] = {}
## Voyage demandé par un menu : consommé par WorldManager au démarrage.
var pending_travel: Dictionary = {}
## Statistiques de la run courante (temps, dégâts, éliminations...).
var run_stats: Dictionary[StringName, int] = {}
var run_started_msec := Time.get_ticks_msec()


func has_save(path := SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func record_stat(key: StringName, amount: int = 1) -> void:
	run_stats[key] = int(run_stats.get(key, 0)) + amount


func get_stat(key: StringName) -> int:
	return int(run_stats.get(key, 0))


func get_run_seconds() -> int:
	return int((Time.get_ticks_msec() - run_started_msec) / 1000)


func format_run_time() -> String:
	var total := get_run_seconds()
	return "%02d:%02d:%02d" % [
		floori(total / 3600.0),
		floori((total % 3600) / 60.0),
		total % 60,
	]


func set_flag(key: String, value: Variant = true) -> void:
	if value == null:
		flags.erase(key)
	else:
		flags[key] = value


func has_flag(key: String) -> bool:
	return flags.get(key, false) == true


func save_to(path := SAVE_PATH) -> bool:
	var data := {
		"version": SAVE_VERSION,
		"level_id": level_id,
		"room_cell": [room_cell.x, room_cell.y],
		"flags": flags,
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("GameState : impossible d'écrire %s" % path)
		return false
	return file.store_string(JSON.stringify(data, "\t"))


func load_from(path := SAVE_PATH, validate_destination := Callable()) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary) or parsed.get("version") != SAVE_VERSION:
		return false
	var level: Variant = parsed.get("level_id")
	var cell: Variant = parsed.get("room_cell")
	if not level is String or not parsed.get("flags") is Dictionary:
		return false
	if not cell is Array or cell.size() != 2:
		return false
	for coordinate in cell:
		if not (coordinate is float or coordinate is int) or coordinate != floorf(coordinate):
			return false
		if coordinate < -2147483648 or coordinate > 2147483647:
			return false
	var destination := Vector2i(int(cell[0]), int(cell[1]))
	if validate_destination.is_valid() and not validate_destination.call(level, destination):
		return false
	level_id = level
	room_cell = destination
	flags = _normalize_flags(parsed.flags)
	return true


func reset() -> void:
	level_id = "level_01"
	room_cell = Vector2i.ZERO
	flags.clear()
	run_stats.clear()
	run_started_msec = Time.get_ticks_msec()


# JSON ne distingue pas int et float : on restaure les entiers au chargement.
func _normalize_flags(raw: Dictionary) -> Dictionary[String, Variant]:
	var normalized: Dictionary[String, Variant] = {}
	for key in raw:
		var value: Variant = raw[key]
		if value is float and value == floorf(value):
			value = int(value)
		normalized[str(key)] = value
	return normalized
