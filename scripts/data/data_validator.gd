extends RefCounted

# Validation des données d'attaque et des marqueurs de salle.
# Utilisée par le plugin d'éditeur à l'import et par tests/validate_data.gd.

const ATTACKS_DIR := "res://data/attacks"
const ROOMS_DIR := "res://scenes/rooms"
const CATALOG_PATH := "res://data/levels/catalog.tres"


static func validate_all() -> Array[String]:
	var errors: Array[String] = []
	_validate_attacks(errors)
	_validate_rooms(errors)
	_validate_catalog(errors)
	return errors


static func _validate_attacks(errors: Array[String]) -> void:
	for path: String in _list_files(ATTACKS_DIR, "tres"):
		var data := load(path) as AttackData
		if data == null:
			errors.append("%s : ressource AttackData illisible" % path)
			continue
		for message: String in data.validate():
			errors.append("%s : %s" % [path, message])


static func _validate_rooms(errors: Array[String]) -> void:
	for path: String in _list_files(ROOMS_DIR, "tscn"):
		var packed := load(path) as PackedScene
		if packed == null:
			errors.append("%s : scène de salle illisible" % path)
			continue
		var instance: Node = packed.instantiate()
		if not instance is Room:
			if instance != null:
				instance.free()
			errors.append("%s : la racine n'est pas une Room" % path)
			continue
		var room := instance as Room
		for message: String in room.validate_markers():
			errors.append("%s : %s" % [path, message])
		room.free()


static func _validate_catalog(errors: Array[String]) -> void:
	var catalog := load(CATALOG_PATH) as LevelCatalog
	if catalog == null:
		errors.append("%s : catalogue de niveaux illisible" % CATALOG_PATH)
		return
	for level_id: String in catalog.levels:
		var level: LevelData = catalog.levels[level_id]
		if level == null:
			errors.append("%s : niveau %s vide" % [CATALOG_PATH, level_id])
			continue
		if not level.rooms.has(level.start_cell):
			errors.append("%s : %s sans salle de départ %s" % [
				CATALOG_PATH, level_id, str(level.start_cell)])
		for cell: Vector2i in level.rooms:
			var path: String = level.rooms[cell]
			if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):
				errors.append("%s : %s référence une salle absente (%s)" % [
					CATALOG_PATH, level_id, str(cell)])


static func _list_files(directory: String, extension: String) -> Array[String]:
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at(directory):
		if file.get_extension() == extension:
			files.append(directory.path_join(file))
	files.sort()
	return files
