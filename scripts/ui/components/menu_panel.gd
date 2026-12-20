class_name MenuPanel
extends PanelContainer

# Panneau central des menus : borne sa taille minimale au viewport courant
# pour rester utilisable en fenêtre compacte, sans reparentage ni allocation
# par frame. Le corps des écrans gère le défilement via ScrollContainer.

var _preferred_min_size := Vector2.ZERO


func _ready() -> void:
	_preferred_min_size = custom_minimum_size
	get_tree().root.size_changed.connect(_refresh_size)
	_refresh_size()


func _refresh_size() -> void:
	if _preferred_min_size == Vector2.ZERO:
		return
	var viewport := get_tree().root.size
	var available := Vector2(
		maxf(viewport.x - UiTokens.PAGE_MARGIN * 2.0, 0.0),
		maxf(viewport.y - UiTokens.PAGE_MARGIN * 2.0, 0.0))
	custom_minimum_size = Vector2(
		minf(_preferred_min_size.x, available.x),
		minf(_preferred_min_size.y, available.y))
