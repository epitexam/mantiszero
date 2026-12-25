class_name SceneCover
extends RefCounted

# Contrat de couverture de scène : le HUD à masquer sous les menus s'expose
# via le groupe "scene_cover_hud" (configuré dans scenes/ui/hud.tscn).

const HUD_GROUP := &"scene_cover_hud"


static func hud_for(scene: Node) -> CanvasLayer:
	if scene == null or not scene.is_inside_tree():
		return null
	for node: Node in scene.get_tree().get_nodes_in_group(HUD_GROUP):
		if scene.is_ancestor_of(node) and node is CanvasLayer:
			return node as CanvasLayer
	return null
