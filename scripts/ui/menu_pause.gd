extends RefCounted

# Une modale et un menu peuvent se succéder. Seule la pause prise par
# le routeur est relâchée, y compris si une pause externe était déjà active.
var _tree: SceneTree
var _previous := false


func acquire(tree: SceneTree) -> void:
	if _tree:
		return
	Debug.release_pause()
	_tree = tree
	_previous = tree.paused
	tree.paused = true


func release() -> void:
	if _tree:
		_tree.paused = _previous
		_tree = null
