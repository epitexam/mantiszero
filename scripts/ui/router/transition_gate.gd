extends RefCounted

# Porte de transition : verrou de chargement, écran de chargement, mise en
# cache de la scène de jeu et changement de scène. Un échec libère toujours
# pending_travel et signale l'erreur vers l'extérieur.

signal scene_committed()
signal toast_requested(message: String)

const Signals := preload("res://scripts/components/signal_link.gd")
const GAMEPLAY_SCENE := "res://scenes/levels/level.tscn"
const TITLE_SCENE := "res://scenes/ui/screens/title_screen.tscn"

var _modals: UIModals
var _tree: SceneTree
var _game_scene: PackedScene


func _init(modals: UIModals, tree: SceneTree) -> void:
	_modals = modals
	_tree = tree
	Signals.attach(_modals.load_completed, _on_load_completed)
	Signals.attach(_modals.load_failed, _on_load_failed)


func request_travel(request: Dictionary) -> bool:
	if request.is_empty():
		toast_requested.emit(tr("LOAD FAILED"))
		return false
	if _modals.has_loading():
		return false
	GameState.pending_travel = request
	show_loading(GAMEPLAY_SCENE, "SECTOR")
	if not _modals.has_loading():
		GameState.pending_travel = {}
		return false
	return true


func return_to_title() -> void:
	show_loading(TITLE_SCENE, "MANTISZERO")


func show_loading(path: String, title := "LOADING") -> void:
	_modals.show_loading(path, title, _game_scene if path == GAMEPLAY_SCENE else null)


func reload_scene() -> bool:
	if _tree.reload_current_scene() != OK:
		toast_requested.emit(tr("LOAD FAILED"))
		return false
	return true


func _on_load_completed(scene: PackedScene) -> void:
	if scene == null or _tree.change_scene_to_packed(scene) != OK:
		GameState.pending_travel = {}
		toast_requested.emit(tr("LOAD FAILED"))
		return
	if scene.resource_path == GAMEPLAY_SCENE:
		_game_scene = scene
	scene_committed.emit()


func _on_load_failed(message: String) -> void:
	GameState.pending_travel = {}
	toast_requested.emit(message)
