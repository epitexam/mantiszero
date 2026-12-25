extends RefCounted

# Politique de visibilité du routeur : bloque la couche menu sous les modales
# et pilote le calque debug N08 sans que Debug interroge directement UIRouter.

const Signals := preload("res://scripts/components/signal_link.gd")

var _menu: MenuStack
var _modals: UIModals
var _menu_layer: CanvasLayer


func setup(menu: MenuStack, modals: UIModals, menu_layer: CanvasLayer) -> void:
	_menu = menu
	_modals = modals
	_menu_layer = menu_layer
	Signals.attach(_modals.blocking_changed, _on_blocking_changed)
	Signals.attach(_menu.screen_added, _on_screen_changed)
	Signals.attach(_menu.screen_removed, _on_screen_changed)


func _on_blocking_changed(blocked: bool) -> void:
	_menu_layer.process_mode = (
		Node.PROCESS_MODE_DISABLED if blocked else Node.PROCESS_MODE_ALWAYS)
	EventBus.ui_blocking_changed.emit(blocked)
	_emit_debug_layer(blocked)


func _on_screen_changed(screen: MenuScreen) -> void:
	if screen.screen_id == &"N02":
		sync_debug_layer()


# Le calque N08 passe devant les menus et les modales. Le masquer sans fermer
# ses panneaux conserve la disposition et la trace de combat.
func sync_debug_layer() -> void:
	_emit_debug_layer(_modals.is_blocking())


func _emit_debug_layer(modal_open: bool) -> void:
	EventBus.debug_layer_requested.emit(
		not modal_open and not _menu.has_screen(&"N02"))
