class_name SceneCoverController
extends RefCounted

# Masque la scène sous-jacente et son HUD tant qu'un menu de pause ou le
# menu principal les recouvre, puis restaure leur visibilité.

var _can_restore_hud: Callable
var _covered_scene: CanvasItem
var _covered_hud: CanvasLayer


func setup(can_restore_hud := Callable()) -> void:
	_can_restore_hud = can_restore_hud


func cover(screen: MenuScreen, tree: SceneTree) -> void:
	if is_instance_valid(_covered_scene):
		return
	var scene := tree.current_scene
	if screen.screen_id == &"N01" and scene is MenuScreen and (scene as MenuScreen).visible:
		_covered_scene = scene
	elif screen.screen_id == &"N02" and scene is Node2D:
		if (scene as Node2D).visible:
			_covered_scene = scene
		var hud := SceneCover.hud_for(scene)
		if hud != null and hud.visible:
			_covered_hud = hud
			hud.hide()
	if is_instance_valid(_covered_scene):
		_covered_scene.hide()


func restore() -> void:
	if is_instance_valid(_covered_scene):
		_covered_scene.show()
	if is_instance_valid(_covered_hud) and (
			not _can_restore_hud.is_valid() or _can_restore_hud.call()):
		_covered_hud.show()
	_covered_scene = null
	_covered_hud = null
