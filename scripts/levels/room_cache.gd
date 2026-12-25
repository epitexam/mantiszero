class_name RoomCache
extends RefCounted

# Cache LRU borné des scènes de salle et file de préchargement étalée sur
# plusieurs images pendant les fondus.

const MAX_ROOMS := 5

var _scenes: Dictionary[String, PackedScene] = {}
var _order: Array[String] = []
var _prefetch: Array[String] = []


func room_scene(path: String) -> PackedScene:
	if _scenes.has(path):
		_touch(path)
		return _scenes[path]
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	var scene := load(path) as PackedScene
	if scene:
		_put(path, scene)
	return scene


func queue_prefetch(path: String) -> void:
	if not path.is_empty() and not _scenes.has(path) and not _prefetch.has(path):
		_prefetch.append(path)


func clear_prefetch() -> void:
	_prefetch.clear()


func has_pending() -> bool:
	return not _prefetch.is_empty()


# Charge le prochain chemin ; retourne empty en cas de succès, sinon le
# chemin qui n'a pas pu être chargé.
func prefetch_step() -> String:
	if _prefetch.is_empty():
		return ""
	var path: String = _prefetch.pop_front()
	if room_scene(path) == null:
		return path
	return ""


func is_empty() -> bool:
	return _scenes.is_empty()


func size() -> int:
	return _scenes.size()


func _put(path: String, scene: PackedScene) -> void:
	if scene == null:
		return
	_scenes[path] = scene
	_touch(path)
	while _order.size() > MAX_ROOMS:
		var evicted: String = _order.pop_front()
		var _removed := _scenes.erase(evicted)


func _touch(path: String) -> void:
	_order.erase(path)
	_order.append(path)
