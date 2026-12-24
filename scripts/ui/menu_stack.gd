class_name MenuStack
extends Node

signal screen_pushed(id: StringName)
signal screen_popped(id: StringName)
signal screen_added(screen: MenuScreen)
signal screen_removed(screen: MenuScreen)

const Signals := preload("res://scripts/components/signal_link.gd")

const SCREEN_PATHS := {
	&"N00": "res://scenes/ui/screens/title_screen.tscn",
	&"N01": "res://scenes/ui/screens/main_menu.tscn",
	&"N02": "res://scenes/ui/screens/pause_menu.tscn",
	&"N03": "res://scenes/ui/screens/settings_menu.tscn",
	&"N04": "res://scenes/ui/screens/video_settings.tscn",
	&"N05": "res://scenes/ui/screens/level_select.tscn",
	&"N06": "res://scenes/ui/screens/keybindings_menu.tscn",
	&"N07": "res://scenes/ui/screens/menu_controls.tscn",
	&"N09": "res://scenes/ui/screens/game_over.tscn",
	&"N10": "res://scenes/ui/screens/mission_clear.tscn",
	&"N11": "res://scenes/ui/screens/credits.tscn",
}

var _layer: CanvasLayer
var _can_restore_hud: Callable
var _stack: Array[MenuScreen] = []
var _focus_memory: Array[WeakRef] = []
var _boot_screen: MenuScreen
var _covered_scene: CanvasItem
var _covered_hud: CanvasLayer
var _screens: Dictionary[StringName, PackedScene] = {}


func setup(layer: CanvasLayer, can_restore_hud := Callable()) -> void:
	_layer = layer
	_can_restore_hud = can_restore_hud


func push_screen(id: StringName,
		context: Dictionary[StringName, Variant] = {}) -> MenuScreen:
	var path: String = SCREEN_PATHS.get(id, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("UIRouter : écran introuvable %s" % id)
		return null
	if not _screens.has(id):
		var packed := load(path) as PackedScene
		if not packed:
			return null
		_screens[id] = packed
	var scene := _screens[id]
	var screen := scene.instantiate() as MenuScreen
	if screen == null:
		return null
	_focus_memory.push_back(weakref(get_viewport().gui_get_focus_owner()))
	if not _stack.is_empty():
		var previous := _stack[-1]
		previous.visible = false
		previous.process_mode = Node.PROCESS_MODE_DISABLED
	_layer.add_child(screen)
	_stack.push_back(screen)
	screen_added.emit(screen)
	screen.on_context(context)
	_animate_enter(screen)
	_focus_screen.call_deferred(screen)
	screen_pushed.emit(id)
	return screen


func pop_screen() -> MenuScreen:
	if _stack.is_empty():
		return null
	var screen: MenuScreen = _stack.pop_back()
	var id := screen.screen_id
	if _stack.is_empty():
		_restore_scene()
	_detach(screen)
	var memory: WeakRef = _focus_memory.pop_back() if not _focus_memory.is_empty() else null
	if not _stack.is_empty():
		var previous := _stack[-1]
		previous.visible = true
		previous.process_mode = Node.PROCESS_MODE_INHERIT
		_focus_screen.call_deferred(previous, memory)
	elif get_tree().current_scene is MenuScreen:
		_focus_screen.call_deferred(get_tree().current_scene, memory)
	screen_removed.emit(screen)
	screen_popped.emit(id)
	return screen


func clear() -> void:
	for screen: MenuScreen in _stack.duplicate():
		_detach(screen)
	_stack.clear()
	_focus_memory.clear()
	_restore_scene()


func has_screen(id: StringName) -> bool:
	for screen: MenuScreen in _stack:
		if screen.screen_id == id:
			return true
	return false


func screens() -> Array[MenuScreen]:
	return _stack


func top_screen() -> MenuScreen:
	return _stack.back() if not _stack.is_empty() else null


func is_empty() -> bool:
	return _stack.is_empty()


func sync_boot_screen() -> MenuScreen:
	if _boot_screen != null and not is_instance_valid(_boot_screen):
		_boot_screen = null
	var current := get_tree().current_scene
	if current == null or not is_instance_valid(current) or current == _boot_screen:
		return null
	if not (current is MenuScreen):
		return null
	_boot_screen = current as MenuScreen
	return _boot_screen


func set_blocked(blocked: bool) -> void:
	if _layer == null:
		return
	_layer.process_mode = (
		Node.PROCESS_MODE_DISABLED if blocked else Node.PROCESS_MODE_ALWAYS)


func _focus_screen(screen: MenuScreen, memory: WeakRef = null) -> void:
	if not is_instance_valid(screen) or not screen.is_visible_in_tree():
		return
	if not _stack.is_empty() and _stack.back() != screen:
		return
	var target: Object = memory.get_ref() if memory else null
	var remembered := target as Control
	if remembered and remembered.is_visible_in_tree() and screen.is_ancestor_of(remembered):
		remembered.grab_focus()
	else:
		screen.focus_first()


func _detach(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var parent := node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.queue_free()


func _cover_scene(screen: MenuScreen) -> void:
	if _stack.is_empty() or _stack.front() != screen or is_instance_valid(_covered_scene):
		return
	var scene := get_tree().current_scene
	if screen.screen_id == &"N01" and scene is MenuScreen and (scene as MenuScreen).visible:
		_covered_scene = scene
	elif screen.screen_id == &"N02" and scene is Node2D:
		if (scene as Node2D).visible:
			_covered_scene = scene
		var hud := scene.get_node_or_null("HUD") as CanvasLayer
		if hud != null and hud.visible:
			_covered_hud = hud
			hud.hide()
	if is_instance_valid(_covered_scene):
		_covered_scene.hide()


func _restore_scene() -> void:
	if is_instance_valid(_covered_scene):
		_covered_scene.show()
	if is_instance_valid(_covered_hud) and (
			not _can_restore_hud.is_valid() or _can_restore_hud.call()):
		_covered_hud.show()
	_covered_scene = null
	_covered_hud = null


func _animate_enter(screen: MenuScreen) -> void:
	# La pause doit être opaque dès la première image, même en plein combat.
	if screen.screen_id == &"N02" or SettingsManager.reduced_motion:
		_cover_scene(screen)
		return
	screen.modulate.a = 0.0
	var tween := screen.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT) \
		.set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var _fade := tween.tween_property(screen, "modulate:a", 1.0, UiTokens.MOTION_ENTER)
	Signals.attach(tween.finished, _cover_scene.bind(screen))
