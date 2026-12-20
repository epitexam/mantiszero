extends SceneTree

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


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2:
		_width = int(args[0])
		_height = int(args[1])
	if args.size() >= 3:
		_dir = args[2]
	DirAccess.make_dir_recursive_absolute(_dir)
	_capture_all.call_deferred()


func _capture_all() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 3:
		root.get_node("SettingsManager").set_language(args[3])
	await process_frame
	root.size = Vector2i(_width, _height)
	await process_frame
	await process_frame
	for entry in SCREENS:
		var name: String = entry[0]
		var path: String = entry[1]
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("scène introuvable: " + path)
			continue
		var screen := scene.instantiate() as Control
		root.add_child(screen)
		if screen is MenuScreen:
			screen.focus_first()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.get_size() != Vector2i(_width, _height):
			push_error("Capture inattendue : %s" % image.get_size())
			quit(1)
			return
		var file := "%s/%s_%dx%d.png" % [_dir, name, _width, _height]
		image.save_png(file)
		print("capture: ", file)
		screen.queue_free()
		await process_frame
	var modal_scene := load("res://scenes/ui/modals/confirm_modal.tscn") as PackedScene
	if modal_scene != null:
		var modal := modal_scene.instantiate() as ConfirmModal
		root.add_child(modal)
		for i in 4:
			await process_frame
		modal.open("QUIT TO DESKTOP", "Unsaved progress will be lost.")
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var modal_file := "%s/modal_confirm_%dx%d.png" % [_dir, _width, _height]
		root.get_texture().get_image().save_png(modal_file)
		print("capture: ", modal_file)
		modal.queue_free()
		await process_frame
	for kind in ["loading_screen", "dialogue_box", "toast_banner"]:
		var panel := (load("res://scenes/ui/modals/%s.tscn" % kind) as PackedScene).instantiate()
		root.add_child(panel)
		match kind:
			"loading_screen":
				panel.get_node("%Title").text = "NORTH VIADUCT"
				panel._set_progress(0.6)
			"dialogue_box":
				panel.open("MANTISZERO", PackedStringArray(["Dodge just before impact to slow down time."]))
			"toast_banner":
				panel.show_message("SETTINGS SAVED")
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_dir, kind])
		panel.queue_free()
		await process_frame
	var debug_scene := load("res://scenes/ui/debug/debug_overlay.tscn") as PackedScene
	if debug_scene != null:
		# Cast en Control : référencer le type DebugOverlay forcerait sa
		# compilation avant l'enregistrement des autoloads (identifiant Debug).
		var debug_overlay := debug_scene.instantiate() as Control
		root.add_child(debug_overlay)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var debug_file := "%s/debug_overlay_%dx%d.png" % [_dir, _width, _height]
		root.get_texture().get_image().save_png(debug_file)
		print("capture: ", debug_file)
		debug_overlay.queue_free()
		await process_frame
	quit()
