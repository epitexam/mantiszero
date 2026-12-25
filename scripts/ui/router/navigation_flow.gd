extends RefCounted

# Flux de navigation : pile de menus, écran de démarrage N00, actions d'écran
# et confirmation des modifications non enregistrées.

signal screen_added(screen: MenuScreen)
signal screen_removed(screen: MenuScreen)
signal confirm_requested(title: String, message: String, on_confirm: Callable)
signal toast_requested(message: String)
signal title_requested()

const ActionRouter := preload("res://scripts/ui/router/action_router.gd")
const Signals := preload("res://scripts/components/signal_link.gd")

var last_action := ""

var _menu: MenuStack
var _actions: ActionRouter


func setup(menu: MenuStack, actions: ActionRouter) -> void:
	_menu = menu
	_actions = actions
	Signals.attach(_menu.screen_added, _on_screen_added)
	Signals.attach(_menu.screen_removed, _on_screen_removed)


func _on_screen_added(screen: MenuScreen) -> void:
	Signals.attach(screen.action_requested, dispatch_action)
	screen_added.emit(screen)


func _on_screen_removed(screen: MenuScreen) -> void:
	screen_removed.emit(screen)


# Connecte l'écran racine (scène principale N00) quand il apparaît, et le
# reconnecte après un changement de scène. Les écrans empilés sont connectés
# par push_screen().
func sync_boot_screen() -> void:
	if not _menu.is_inside_tree():
		return
	var boot := _menu.sync_boot_screen()
	if boot == null:
		return
	if not boot.action_requested.is_connected(dispatch_action):
		Signals.attach(boot.action_requested, dispatch_action)


func push_screen(id: StringName,
		context: Dictionary[StringName, Variant] = {}) -> MenuScreen:
	return _menu.push_screen(id, context)


func open_screen(id: StringName) -> void:
	if not push_screen(id):
		toast_requested.emit(tr("LOAD FAILED"))


func showing_result() -> bool:
	return _menu.has_screen(&"N09") or _menu.has_screen(&"N10")


func pop_screen() -> void:
	if showing_result():
		title_requested.emit()
		return
	var top := _menu.top_screen()
	if top != null and top.has_unsaved_changes():
		confirm_requested.emit(tr("DISCARD CHANGES?"),
				tr("Modified bindings will be restored."), _discard_and_pop)
		return
	var _popped := _menu.pop_screen()


func _discard_and_pop() -> void:
	var _popped := _menu.pop_screen()


func clear() -> void:
	_menu.clear()


func has_screen(id: StringName) -> bool:
	return _menu.has_screen(id)


func screens() -> Array[MenuScreen]:
	return _menu.screens()


func menu_stack() -> MenuStack:
	return _menu


func dispatch_action(action: StringName, payload: Variant) -> void:
	last_action = String(action)
	var _handled: bool = _actions.dispatch(action, payload)
