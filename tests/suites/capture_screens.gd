extends Node

const Dialogue := preload("res://scripts/ui/modals/dialogue_box.gd")

@onready var tree := get_tree()

# Capture chaque écran de menu en PNG pour la QA visuelle.
# Usage : godot --script tests/capture_screens.gd -- largeur hauteur dossier [langue]

const SCREENS: Array = [
	["n00_title", "res://scenes/ui/screens/title_screen.tscn"],
	["n01_main", "res://scenes/ui/screens/main_menu.tscn"],
	["n02_pause", "res://scenes/ui/screens/pause_menu.tscn"],
	["n03_settings", "res://scenes/ui/screens/settings_menu.tscn"],
	["n04_video", "res://scenes/ui/screens/video_settings.tscn"],
	["n05_levels", "res://scenes/ui/screens/level_select.tscn"],
	["n06_controls", "res://scenes/ui/screens/keybindings_menu.tscn"],
	["n07_menu_controls", "res://scenes/ui/screens/menu_controls.tscn"],
	["n09_game_over", "res://scenes/ui/screens/game_over.tscn"],
	["n10_mission_clear", "res://scenes/ui/screens/mission_clear.tscn"],
	["n11_credits", "res://scenes/ui/screens/credits.tscn"],
]

var _width := 1280
var _height := 720
var _dir := "/tmp/opencode/ui_captures"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2:
		_width = int(args[0])
		_height = int(args[1])
	if args.size() >= 3:
		_dir = args[2]
	if DirAccess.make_dir_recursive_absolute(_dir) != OK:
		push_error("Impossible d’écrire dans " + _dir)
		tree.quit(1)
		return
	_capture_all.call_deferred()


func _capture_all() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 3:
		SettingsManager.set_language(args[3])
	await tree.process_frame
	tree.root.size = Vector2i(_width, _height)
	await tree.process_frame
	await tree.process_frame
	for entry: Array in SCREENS:
		var screen_name: String = entry[0]
		var path: String = entry[1]
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("scène introuvable: " + path)
			continue
		var screen := scene.instantiate() as MenuScreen
		tree.root.add_child(screen)
		if screen:
			screen.focus_first()
		for i in 4:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		var image := tree.root.get_texture().get_image()
		if image.get_size() != Vector2i(_width, _height):
			push_error("Capture inattendue : %s" % image.get_size())
			tree.quit(1)
			return
		var file := "%s/%s_%dx%d.png" % [_dir, screen_name, _width, _height]
		if image.save_png(file) != OK:
			push_error("Impossible d’écrire dans " + _dir)
			tree.quit(1)
			return
		print("capture: ", file)
		screen.queue_free()
		await tree.process_frame
	var modal_scene := load("res://scenes/ui/modals/confirm_modal.tscn") as PackedScene
	if modal_scene != null:
		var modal := modal_scene.instantiate() as ConfirmModal
		tree.root.add_child(modal)
		for i in 4:
			await tree.process_frame
		modal.open("QUIT TO DESKTOP", "Unsaved progress will be lost.")
		for i in 4:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		var modal_file := "%s/modal_confirm_%dx%d.png" % [_dir, _width, _height]
		if tree.root.get_texture().get_image().save_png(modal_file) != OK:
			push_error("Impossible d’écrire dans " + _dir)
			tree.quit(1)
			return
		print("capture: ", modal_file)
		modal.queue_free()
		await tree.process_frame
	for kind: String in ["loading_screen", "dialogue_box", "toast_banner"]:
		var panel := (load("res://scenes/ui/modals/%s.tscn" % kind) as PackedScene).instantiate()
		tree.root.add_child(panel)
		match kind:
			"loading_screen":
				(panel.get_node("%Title") as Label).text = "NORTH VIADUCT"
				(panel as LoadingScreen)._set_progress(0.6)
			"dialogue_box":
				(panel as Dialogue).open("MANTISZERO", PackedStringArray(["Dodge just before impact to slow down time."]))
			"toast_banner":
				(panel as ToastBanner).show_message("SETTINGS SAVED")
		await tree.process_frame
		await RenderingServer.frame_post_draw
		if tree.root.get_texture().get_image().save_png("%s/%s.png" % [_dir, kind]) != OK:
			push_error("Impossible d’écrire dans " + _dir)
			tree.quit(1)
			return
		panel.queue_free()
		await tree.process_frame
	var debug_scene := load("res://scenes/ui/debug/debug_overlay.tscn") as PackedScene
	if debug_scene != null:
		var debug_overlay := debug_scene.instantiate() as DebugOverlay
		tree.root.add_child(debug_overlay)
		for i in 6:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		var debug_file := "%s/debug_overlay_%dx%d.png" % [_dir, _width, _height]
		if tree.root.get_texture().get_image().save_png(debug_file) != OK:
			push_error("Impossible d’écrire dans " + _dir)
			tree.quit(1)
			return
		print("capture: ", debug_file)
		debug_overlay.queue_free()
		await tree.process_frame
	tree.quit()
