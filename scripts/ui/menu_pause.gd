extends RefCounted

# Client du coordinateur de pause : n'écrit jamais SceneTree.paused.
var _owned := false


func acquire(_tree: SceneTree) -> void:
	if _owned:
		return
	_owned = true
	PauseCoordinator.acquire(PauseCoordinator.MENU)


func release() -> void:
	if not _owned:
		return
	_owned = false
	PauseCoordinator.release(PauseCoordinator.MENU)


func is_held() -> bool:
	return _owned
