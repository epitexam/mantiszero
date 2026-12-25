extends RefCounted

# Crée les couches et services visuels sous l'autoload UIRouter en conservant
# les chemins de nœuds existants (UIRouter/MenuLayer, UIRouter/ModalLayer).

const MENU_LAYER := 20
const MODAL_LAYER := 30

var menu_layer: CanvasLayer
var modal_layer: CanvasLayer
var menu: MenuStack
var modals: UIModals


func setup(host: Node, can_restore_hud: Callable) -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.name = "MenuLayer"
	menu_layer.layer = MENU_LAYER
	host.add_child(menu_layer)
	menu = MenuStack.new()
	menu.name = "MenuStack"
	host.add_child(menu)
	menu.setup(menu_layer, can_restore_hud)
	modal_layer = CanvasLayer.new()
	modal_layer.name = "ModalLayer"
	modal_layer.layer = MODAL_LAYER
	host.add_child(modal_layer)
	modals = UIModals.new(modal_layer)
