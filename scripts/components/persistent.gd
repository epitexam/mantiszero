class_name Persistent
extends RefCounted

# Helpers de persistance d'entités (flags dans GameState).
# Clé stable : "<level_id>/(x,y)/<id>/<suffix>".
# Réutilisable par les ennemis, portes, objets... sans dépendre d'un nœud enfant
# (l'id reste un export de la racine de l'entité, donc surchargeable par instance).


static func key(id: String, suffix: String, room: Room) -> String:
	if room:
		return "%s/(%d,%d)/%s/%s" % [GameState.level_id, room.cell.x, room.cell.y, id, suffix]
	return "%s/hors-salle/%s/%s" % [GameState.level_id, id, suffix]


static func has(id: String, suffix: String, room: Room) -> bool:
	return id != "" and GameState.has_flag(key(id, suffix, room))


static func set_value(id: String, suffix: String, room: Room, value: Variant = true) -> void:
	if id == "":
		return
	GameState.set_flag(key(id, suffix, room), value)
