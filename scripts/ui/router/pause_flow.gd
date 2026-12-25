extends RefCounted

# Flux de pause : possède le client MenuPause et orchestre l'écran N02 sans
# écrire directement SceneTree.paused.

const MenuPause := preload("res://scripts/ui/menu_pause.gd")
const Signals := preload("res://scripts/components/signal_link.gd")
const ResultFlow := preload("res://scripts/ui/router/result_flow.gd")

var _pause := MenuPause.new()
var _menu: MenuStack
var _results: ResultFlow
var _modals: UIModals
var _tree: SceneTree


func setup(menu: MenuStack, results: ResultFlow, modals: UIModals,
		tree: SceneTree) -> void:
	_menu = menu
	_results = results
	_modals = modals
	_tree = tree
	Signals.attach(_menu.screen_removed, _on_screen_removed)


func open() -> void:
	if has_screen(&"N02") or _results.is_ending() or showing_result() or _modals.is_blocking():
		return
	_pause.acquire(_tree)
	if _menu.push_screen(&"N02") == null:
		_pause.release()


func close() -> void:
	while has_screen(&"N02") and not showing_result():
		var _popped := _menu.pop_screen()


func toggle() -> void:
	if has_screen(&"N02"):
		close()
	else:
		open()


func acquire() -> void:
	_pause.acquire(_tree)


func release() -> void:
	_pause.release()


func is_held() -> bool:
	return _pause.is_held()


func has_screen(id: StringName) -> bool:
	return _menu.has_screen(id)


func showing_result() -> bool:
	return _menu.has_screen(&"N09") or _menu.has_screen(&"N10")


func _on_screen_removed(screen: MenuScreen) -> void:
	if screen.screen_id == &"N02":
		_pause.release()
