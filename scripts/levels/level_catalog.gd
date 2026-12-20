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
	return levels.get(level_id) as LevelData


func _compare_order(a: String, b: String) -> bool:
	var level_a := get_level(a)
	var level_b := get_level(b)
	var order_a := level_a.order if level_a != null else 0
	var order_b := level_b.order if level_b != null else 0
	return order_a < order_b
