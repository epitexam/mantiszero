extends RefCounted

# Le format 1 reste lisible pour les parties ne contenant que les drapeaux.
const VERSION := 2
const MAX_INT := 2147483647


static func write(path: String, snapshot: Dictionary) -> bool:
	var data := snapshot.duplicate(true)
	var cell: Vector2i = data.cell
	if not data.erase("cell"):
		return false
	data.room_cell = [cell.x, cell.y]
	data.version = VERSION
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	var ok := file.store_string(JSON.stringify(data))
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	if not ok or read(temp).is_empty():
		_discard(temp)
		return false
	# Ne remplacer la dernière copie saine qu'avec un fichier lisible.
	if not read(path).is_empty():
		var backup := path + ".bak"
		if DirAccess.copy_absolute(path, backup + ".tmp") != OK or DirAccess.rename_absolute(backup + ".tmp", backup) != OK:
			_discard(temp)
			return false
	if DirAccess.rename_absolute(temp, path) != OK:
		_discard(temp)
		return false
	return true


static func _discard(path: String) -> void:
	if DirAccess.remove_absolute(path) != OK:
		push_warning("Fichier temporaire non supprimé %s" % path)


static func read(path: String, validate := Callable()) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	if not file or json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if not data.get("version") is float or data.version not in [1.0, float(VERSION)]:
		return {}
	var level: Variant = data.get("level_id")
	var raw_cell: Variant = data.get("room_cell")
	if not level is String or not data.get("flags") is Dictionary:
		return {}
	if not raw_cell is Array:
		return {}
	var cell: Array = raw_cell
	if cell.size() != 2:
		return {}
	for coordinate: Variant in cell:
		if not _integer(coordinate, -2147483648, MAX_INT):
			return {}
	var destination := Vector2i(_as_int(cell[0]), _as_int(cell[1]))
	if validate.is_valid() and not validate.call(level, destination):
		return {}
	var flags: Dictionary[String, Variant] = {}
	for key: String in data.flags:
		var value: Variant = data.flags[key]
		flags[key] = _as_int(value) if _integer(value, -2147483648, MAX_INT) else value
	var stats: Dictionary[StringName, int] = {}
	var hp: Variant = data.get("hp", MAX_INT)
	var elapsed: Variant = data.get("elapsed_ms", 0)
	var side: Variant = data.get("side", -1)
	if not _integer(hp, 1, MAX_INT) or not _integer(side, -1, 3) or not _integer(elapsed, 0, MAX_INT):
		return {}
	var raw_stats: Variant = data.get("stats", {})
	if not raw_stats is Dictionary:
		return {}
	for key: String in raw_stats:
		if not _integer(raw_stats[key], 0, MAX_INT):
			return {}
		stats[StringName(key)] = _as_int(raw_stats[key])
	return {"level_id": level, "cell": destination, "flags": flags, "stats": stats,
			"hp": _as_int(hp), "elapsed_ms": _as_int(elapsed), "side": _as_int(side)}


# Les nombres décodés du JSON sont des flottants, les valeurs par défaut
# sont des entiers. La conversion intervient après vérification du type.
static func _as_int(value: Variant) -> int:
	var number: float = value
	return int(number)


static func _integer(value: Variant, low: int, high: int) -> bool:
	if not (value is float or value is int):
		return false
	var number: float = value
	return number >= low and number <= high and number == floorf(number)
