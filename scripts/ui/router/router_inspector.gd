extends RefCounted

# Construit l'instantané d'inspection UI consommé par le rapport debug sans
# exposer les structures internes du routeur.

var _host: Node
var _menu: MenuStack
var _modals: UIModals


func setup(host: Node, menu: MenuStack, modals: UIModals) -> void:
	_host = host
	_menu = menu
	_modals = modals


func build(last_action: String) -> Dictionary:
	var stack: Array[String] = []
	for screen: MenuScreen in _menu.screens():
		stack.append(screen.screen_id)
	var viewport := _host.get_viewport()
	var focus := viewport.gui_get_focus_owner()
	var hovered := viewport.gui_get_hovered_control()
	var tree := _host.get_tree()
	var scene := tree.current_scene
	var modal := _modals.modal_state()
	var owner_name := "NONE"
	if tree.paused:
		owner_name = "DEBUG" if PauseCoordinator.is_held(PauseCoordinator.DEBUG) \
				else (stack[-1] if stack else modal)
		if owner_name == "NONE":
			owner_name = "EXTERNAL"
	return {
		"scene": String(scene.name) if scene else "-",
		"stack": PackedStringArray(stack), "modal": modal, "pause": owner_name,
		"focus": str(focus.get_path()) if focus else "",
		"hover": str(hovered.get_path()) if hovered else "",
		"device": String(InputPromptManager.current_device),
		"last_action": last_action, "locale": TranslationServer.get_locale(),
	}
