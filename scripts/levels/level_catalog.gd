class_name LevelCatalog
extends Resource

# Catalogue des niveaux partagé par le WorldManager et la sélection de secteur.
# Les identifiants sont les clés du dictionnaire (les mêmes que dans GameState).

@export var levels: Dictionary[String, LevelData] = {}


## Identifiants triés par ordre d'affichage (champ `order` de LevelData).
func get_ordered_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in levels:
		ids.append(String(key))
	ids.sort_custom(_compare_order)
	return ids


func get_level(level_id: String) -> LevelData:
	return levels[level_id] if levels.has(level_id) else null


func _compare_order(a: String, b: String) -> bool:
	var level_a := get_level(a)
	var level_b := get_level(b)
	var order_a := level_a.order if level_a != null else 0
	var order_b := level_b.order if level_b != null else 0
	return order_a < order_b


func can_restore(level_id: String, cell: Vector2i) -> bool:
	var level := get_level(level_id)
	if not level or not level.rooms.has(cell):
		return false
	var path := level.rooms[cell]
	if not ResourceLoader.exists(path, "PackedScene"):
		return false
	var room := instantiate_room(load(path) as PackedScene)
	if not room:
		return false
	room.free()
	return true


static func instantiate_room(scene: PackedScene) -> Room:
	if not scene or not scene.can_instantiate():
		return null
	var instance := scene.instantiate()
	if instance is Room:
		return instance
	if instance:
		instance.free()
	return null
