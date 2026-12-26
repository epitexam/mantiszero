extends TestCase

const Dialogue := preload("res://scripts/ui/modals/dialogue_box.gd")

# Sonde UI transverse : matrice résolutions × échelles × langues sur les
# écrans N00-N11, les modales et le HUD. Elle vérifie les bornes d'écran,
# les cibles tactiles, le focus, le défilement et la couverture EN/FR.

const SCREEN_PATHS: Array[String] = [
	"res://scenes/ui/screens/title_screen.tscn",
	"res://scenes/ui/screens/main_menu.tscn",
	"res://scenes/ui/screens/pause_menu.tscn",
	"res://scenes/ui/screens/settings_menu.tscn",
	"res://scenes/ui/screens/video_settings.tscn",
	"res://scenes/ui/screens/level_select.tscn",
	"res://scenes/ui/screens/keybindings_menu.tscn",
	"res://scenes/ui/screens/menu_controls.tscn",
	"res://scenes/ui/screens/game_over.tscn",
	"res://scenes/ui/screens/mission_clear.tscn",
	"res://scenes/ui/screens/credits.tscn",
]

const STATIC_TEXT_DIRS: Array[String] = [
	"res://scenes/ui/screens",
	"res://scenes/ui/modals",
	"res://scenes/ui/components",
]

const LOCALES: Array[String] = ["en", "fr"]

# [résolution physique, échelle UI] : couvre regular, compact, tight,
# 16:9, 4:3 et l'étirement engine canvas_items + expand.
const MATRIX: Array = [
	[Vector2i(1280, 720), 1.0],
	[Vector2i(1920, 1080), 1.0],
	[Vector2i(1280, 1024), 1.0],
	[Vector2i(800, 600), 1.0],
	[Vector2i(1280, 720), 1.25],
	[Vector2i(1280, 720), 1.5],
	[Vector2i(800, 600), 1.5],
	[Vector2i(1280, 720), 2.0],
	[Vector2i(1280, 1024), 2.0],
]

const MODAL_MATRIX: Array = [
	[Vector2i(1280, 720), 1.0],
	[Vector2i(1280, 1024), 1.0],
	[Vector2i(1280, 720), 1.5],
	[Vector2i(1280, 720), 2.0],
	[Vector2i(1280, 1024), 2.0],
]

const PORTRAIT_WIDTHS := {
	UiLayout.LEVEL_REGULAR: 168.0,
	UiLayout.LEVEL_COMPACT: 128.0,
	UiLayout.LEVEL_TIGHT: 96.0,
}

const EXPECTED_TRANSLATIONS: Dictionary = {
	"SETTINGS": ["SETTINGS", "PARAMÈTRES"],
	"BACK": ["BACK", "RETOUR"],
	"RESET": ["RESET", "RÉINITIALISER"],
	"RESET SETTINGS?": ["RESET SETTINGS?", "RÉINITIALISER LES PARAMÈTRES ?"],
	"All settings will be restored to their defaults.":
		["All settings will be restored to their defaults.",
		"Tous les paramètres seront rétablis par défaut."],
	"AUDIO": ["AUDIO", "AUDIO"],
	"INTERFACE": ["INTERFACE", "INTERFACE"],
	"ACCESSIBILITY": ["ACCESSIBILITY", "ACCESSIBILITÉ"],
	"NAVIGATION": ["NAVIGATION", "NAVIGATION"],
	"DISPLAY": ["DISPLAY", "AFFICHAGE"],
	"SELECT A SECTOR": ["SELECT A SECTOR", "SÉLECTIONNER UN SECTEUR"],
	"Choose a sector to deploy.":
		["Choose a sector to deploy.", "Choisissez un secteur à déployer."],
	"[↑↓] NAVIGATE · [ENTER] SELECT":
		["[↑↓] NAVIGATE · [ENTER] SELECT", "[↑↓] NAVIGUER · [ENTRÉE] SÉLECTIONNER"],
	"[↑↓] NAVIGATE · [←→] ADJUST":
		["[↑↓] NAVIGATE · [←→] ADJUST", "[↑↓] NAVIGUER · [←→] AJUSTER"],
	"Dodge just before impact to slow down time.":
		["Dodge just before impact to slow down time.",
		"Esquivez juste avant l’impact pour ralentir le temps."],
	"Reduced motion": ["REDUCED MOTION", "MOUVEMENT RÉDUIT"],
}

const ALLOWED_STATIC_TEXTS: Array[String] = [
	"MANTISZERO",
	"MANTISZERO STUDIO",
	"Godot Engine 4.8 // GDScript",
	"Unbounded, Space Grotesk, Space Mono",
	"V0.1.0",
	"ROOM 0,0",
	"INTEGRITY ZERO // SECTOR 01",
	"SECTOR 02 // UNLOCKED",
	"ACTIVE // 00:00:00",
	"+",
	"-",
	"--",
	"---",
	"×",
	"S",
]


func _ready() -> void:
	_run.call_deferred()


func _wait(frames: int) -> void:
	await ticks(frames)


func _run() -> void:
	await tree.process_frame
	var before := _settings_snapshot()
	var previous_size: Vector2i = tree.root.size
	await _probe_locales()
	await _probe_screens()
	await _probe_modals()
	await _probe_hud()
	await _probe_debug_overlay()
	_probe_scene_translation_coverage()
	await _probe_live_locale()
	_restore_settings(before)
	tree.root.size = previous_size
	await _wait(2)
	print("SONDE UI ", failures)
	tree.quit(1 if failures else 0)


func _probe_locales() -> void:
	for index in LOCALES.size():
		var locale := LOCALES[index]
		SettingsManager.set_language(locale)
		await _wait(2)
		check("Sonde UI %s : locale appliquée" % locale,
			TranslationServer.get_locale() == locale
			and SettingsManager.language == locale)
		var mismatches: Array[String] = []
		for key: String in EXPECTED_TRANSLATIONS:
			var expected_row: Array = EXPECTED_TRANSLATIONS[key]
			var expected: String = expected_row[index]
			if tr(key) != expected:
				mismatches.append("%s → %s (attendu %s)" % [key, tr(key), expected])
		_report("Sonde UI %s : traductions clés EN/FR" % locale, mismatches)


func _probe_screens() -> void:
	for locale: String in LOCALES:
		SettingsManager.set_language(locale)
		await _wait(2)
		for config: Array in MATRIX:
			var resolution: Vector2i = config[0]
			var factor: float = config[1]
			tree.root.size = resolution
			SettingsManager.set_ui_scale(factor)
			await _wait(3)
			var logical := UiLayout.logical_size(tree)
			var level := UiLayout.level(tree)
			var label := "%s %dx%d x%.2f → %s (%s)" % [
				locale, resolution.x, resolution.y, factor,
				"%dx%d" % [roundi(logical.x), roundi(logical.y)], str(level)]
			var issues: Array[String] = []
			if not is_equal_approx(tree.root.content_scale_factor, 1.0):
				issues.append("content_scale_factor ≠ 1")
			var world := Node2D.new()
			world.position = Vector2(320, 180)
			tree.root.add_child(world)
			await _wait(1)
			var world_before := world.get_global_transform_with_canvas()
			for path: String in SCREEN_PATHS:
				var screen_issues: Array[String] = await _probe_screen(
					path, logical, level, factor)
				issues.append_array(screen_issues)
			if not world.get_global_transform_with_canvas().is_equal_approx(world_before):
				issues.append("le monde suit l'échelle UI")
			world.queue_free()
			await _wait(1)
			_report("Sonde UI %s : N00-N11 bornés, focus, cibles" % label, issues)


func _probe_screen(path: String, logical: Vector2, level: StringName,
		factor: float) -> Array[String]:
	var issues: Array[String] = []
	var file := path.get_file()
	var scene := load(path) as PackedScene
	if scene == null:
		issues.append("%s : scène introuvable" % file)
		return issues
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(3)
	if not screen.size.is_equal_approx(logical):
		issues.append("%s taille %s ≠ %s" % [file, str(screen.size), str(logical)])
	if not screen.scale.is_equal_approx(Vector2(factor, factor)):
		issues.append("%s échelle %s ≠ x%.2f" % [file, str(screen.scale), factor])
	var panel := screen.get_node("Frame/SafeMargin/Center/Panel") as Control
	var margin := UiLayout.page_margin(tree)
	var panel_min := panel.get_combined_minimum_size()
	if panel.size.x > logical.x - margin * 2.0 + 1.0 \
			or panel.size.y > logical.y - margin * 2.0 + 1.0:
		issues.append("%s panneau %s hors marge %.0f" % [
			file, str(panel.size), margin])
	if panel_min.x > panel.size.x + 1.0 or panel_min.y > panel.size.y + 1.0:
		issues.append("%s minimum %s > panneau %s" % [
			file, str(panel_min), str(panel.size)])
	if not screen.get_global_rect().grow(2.0).encloses(panel.get_global_rect()):
		issues.append("%s panneau hors surface" % file)
	if _screen_overflows(screen, panel):
		issues.append("%s débordement visuel" % file)
	if _has_small_targets(screen, panel):
		issues.append("%s cible < 44 px" % file)
	var header := screen.find_child("Header", true, false) as MenuHeader
	if header != null and not _rect_contains(
			panel.get_global_rect(), header.back_button().get_global_rect()):
		issues.append("%s bouton retour hors panneau" % file)
	var action_bar := screen.find_child("ActionBar", true, false) as MenuActionBar
	if action_bar != null:
		if not _rect_contains(panel.get_global_rect(),
				action_bar.secondary_button().get_global_rect()) \
				or not _rect_contains(panel.get_global_rect(),
				action_bar.primary_button().get_global_rect()):
			issues.append("%s barre d'actions hors panneau" % file)
	var footer := screen.find_child("Footer", true, false) as MenuFooter
	if footer != null:
		if not _rect_contains(panel.get_global_rect(), footer.get_global_rect()):
			issues.append("%s pied de page hors panneau" % file)
		var left := footer.get_node("%Left") as Label
		if left.text != InputPromptManager.menu_hint(footer.left_hint):
			issues.append("%s hint non localisé (%s)" % [file, left.text])
		if file == "level_select.tscn" \
				and footer.left_hint.contains("DEPLOY"):
			issues.append("N05 hint promet encore DEPLOY")
	if file == "title_screen.tscn":
		var scroll := (screen.get_node("Frame") as MenuFrame).content().get_node_or_null("Scroll") as ScrollContainer
		if scroll == null or not (screen.get_node("Frame") as MenuFrame).content().has_node("Scroll/Body/Start"):
			issues.append("N00 contenu non défilable")
		var title := (screen.get_node("Frame") as MenuFrame).content().get_node(
			"Scroll/Body/TitleBlock/Title") as Label
		var expected_size := UiTokens.FONT_DISPLAY_XL
		if level == UiLayout.LEVEL_COMPACT:
			expected_size = 48
		elif level == UiLayout.LEVEL_TIGHT:
			expected_size = 36
		if title.get_theme_font_size(&"font_size") != expected_size:
			issues.append("N00 titre taille %d ≠ %d" % [
				title.get_theme_font_size(&"font_size"), expected_size])
	elif file == "level_select.tscn":
		var content := (screen.get_node("Frame") as MenuFrame).content()
		var grid := content.get_node("BodyScroll/BodyMargin/BodyGrid") as GridContainer
		var details := content.get_node("BodyScroll/BodyMargin/BodyGrid/Details") as Control
		var panel_rect := panel.get_global_rect()
		var details_rect := details.get_global_rect()
		if grid.columns != (1 if level != UiLayout.LEVEL_REGULAR else 2):
			issues.append("N05 grille %d colonnes" % grid.columns)
		if details_rect.position.x < panel_rect.position.x - 1.0 \
				or details_rect.end.x > panel_rect.end.x + 1.0:
			issues.append("N05 détail hors panneau")
	elif file == "credits.tscn":
		var content := (screen.get_node("Frame") as MenuFrame).content()
		var body := content.get_node("Scroll/BodyMargin/Body") as Control
		var panel_rect := panel.get_global_rect()
		for row in body.get_children():
			for cell in row.get_children():
				var cell_rect := (cell as Control).get_global_rect()
				if cell_rect.position.x < panel_rect.position.x - 1.0 \
						or cell_rect.end.x > panel_rect.end.x + 1.0:
					issues.append("N11 ligne de crédits hors panneau")
					break
	screen.focus_first()
	await _wait(1)
	var focused := tree.root.gui_get_focus_owner()
	if focused == null or not screen.is_ancestor_of(focused):
		issues.append("%s focus initial absent" % file)
	elif not _rect_contains(panel.get_global_rect(), focused.get_global_rect()):
		issues.append("%s focus initial hors panneau" % file)
	elif not _focus_visible(screen, focused):
		issues.append("%s focus initial hors zone visible" % file)
	if screen._focus_controller != null and screen._focus_controller.row_count() > 1:
		screen._focus_controller.focus_row(screen._focus_controller.row_count() - 1)
		await _wait(1)
		var last := tree.root.gui_get_focus_owner()
		if last == null or not screen.is_ancestor_of(last):
			issues.append("%s dernière rangée non focusable" % file)
		elif not _focus_visible(screen, last):
			issues.append("%s dernière rangée hors zone visible" % file)
	screen.queue_free()
	await _wait(1)
	return issues


func _probe_modals() -> void:
	var portrait := load("res://assets/images/ui/bg_video_hd.png") as Texture2D
	for locale: String in LOCALES:
		SettingsManager.set_language(locale)
		await _wait(2)
		for config: Array in MODAL_MATRIX:
			var resolution: Vector2i = config[0]
			var factor: float = config[1]
			tree.root.size = resolution
			SettingsManager.set_ui_scale(factor)
			await _wait(3)
			var logical := UiLayout.logical_size(tree)
			var available := UiLayout.content_size(tree)
			var level := UiLayout.level(tree)
			var label := "%s %dx%d x%.2f → %s (%s)" % [
				locale, resolution.x, resolution.y, factor,
				"%dx%d" % [roundi(logical.x), roundi(logical.y)], str(level)]
			var issues: Array[String] = []
			issues.append_array(await _probe_confirm_modal(available, factor))
			issues.append_array(await _probe_dialogue(
				available, level, factor, portrait))
			issues.append_array(await _probe_loading(available, level, factor))
			issues.append_array(await _probe_toast(available, factor))
			_report("Sonde UI %s : modales bornées, défilantes, focus" % label, issues)


func _probe_confirm_modal(available: Vector2, factor: float) -> Array[String]:
	var issues: Array[String] = []
	var previous := Button.new()
	previous.text = "PREV"
	tree.root.add_child(previous)
	await _wait(1)
	previous.grab_focus()
	var modal := (load("res://scenes/ui/modals/confirm_modal.tscn")
		as PackedScene).instantiate() as ConfirmModal
	tree.root.add_child(modal)
	await _wait(2)
	var long_title := "%s // %s" % [tr("QUIT TO DESKTOP"), tr("RESET SETTINGS?")]
	var long_message := (tr("All settings will be restored to their defaults.")
		+ " " + tr("Unsaved progress will be lost.")).repeat(80)
	modal.open(long_title, long_message)
	await _wait(3)
	var panel := modal.get_node("Center/Panel") as Control
	var scroll := modal.get_node("Center/Panel/VBox/BodyScroll") as ScrollContainer
	if not _modal_fits(modal, panel, available):
		issues.append("confirmation hors zone")
	if not modal.size.is_equal_approx(UiLayout.logical_size(tree)) \
			or not modal.scale.is_equal_approx(Vector2(factor, factor)):
		issues.append("confirmation surface non mise à l'échelle")
	if scroll.get_v_scroll_bar().max_value <= scroll.size.y + 1.0:
		issues.append("confirmation non défilable")
	if not _modal_contains(panel, modal.cancel_button()) \
			or not _modal_contains(panel, modal.confirm_button()):
		issues.append("confirmation actions hors panneau")
	if _control_height(modal.cancel_button()) < UiTokens.MIN_TARGET_HEIGHT - 0.5 \
			or _control_height(modal.confirm_button()) < UiTokens.MIN_TARGET_HEIGHT - 0.5:
		issues.append("confirmation cible < 44 px")
	if tree.root.gui_get_focus_owner() != modal.cancel_button():
		issues.append("confirmation focus initial")
	if (modal.get_node("%Title") as Label).text != long_title:
		issues.append("confirmation titre localisé")
	modal.close()
	await _wait(1)
	if tree.root.gui_get_focus_owner() != previous:
		issues.append("confirmation focus non restauré")
	modal.queue_free()
	previous.queue_free()
	await _wait(1)
	return issues


func _probe_dialogue(available: Vector2, level: StringName, factor: float,
		portrait: Texture2D) -> Array[String]:
	var issues: Array[String] = []
	var previous := Button.new()
	previous.text = "BEFORE"
	tree.root.add_child(previous)
	await _wait(1)
	previous.grab_focus()
	var dialogue := (load("res://scenes/ui/modals/dialogue_box.tscn")
		as PackedScene).instantiate() as Dialogue
	tree.root.add_child(dialogue)
	await _wait(1)
	var long_line := tr("Dodge just before impact to slow down time.").repeat(80)
	dialogue.open("MANTISZERO", PackedStringArray([long_line]), portrait)
	await _wait(3)
	var panel := dialogue.get_node("SafeMargin/Layout/Center/Panel") as Control
	var dialogue_portrait := dialogue.get_node("%Portrait") as Control
	var scroll := dialogue.get_node(
		"SafeMargin/Layout/Center/Panel/Row/Margin/Column/LineScroll") as ScrollContainer
	var continue_button := dialogue.get_node("%Continue") as Button
	var expected_width: float = PORTRAIT_WIDTHS[level]
	if not _modal_fits(dialogue, panel, available):
		issues.append("dialogue hors zone")
	if not dialogue.size.is_equal_approx(UiLayout.logical_size(tree)) \
			or not dialogue.scale.is_equal_approx(Vector2(factor, factor)):
		issues.append("dialogue surface non mise à l'échelle")
	if not dialogue_portrait.visible \
			or not is_equal_approx(dialogue_portrait.custom_minimum_size.x,
				expected_width):
		issues.append("dialogue portrait inadapté")
	if scroll.get_v_scroll_bar().max_value <= scroll.size.y + 1.0:
		issues.append("dialogue réplique non défilable")
	if not _modal_contains(panel, continue_button) \
			or _control_height(continue_button) < UiTokens.MIN_TARGET_HEIGHT - 0.5:
		issues.append("dialogue action inaccessible")
	if tree.root.gui_get_focus_owner() != continue_button:
		issues.append("dialogue focus initial")
	if (dialogue.get_node("%Line") as Label).text != long_line:
		issues.append("dialogue réplique locale")
	dialogue._advance()
	await _wait(1)
	if dialogue.visible or tree.root.gui_get_focus_owner() != previous:
		issues.append("dialogue fermeture ou focus non restauré")
	dialogue.queue_free()
	previous.queue_free()
	await _wait(1)
	return issues


func _probe_loading(available: Vector2, level: StringName,
		factor: float) -> Array[String]:
	var issues: Array[String] = []
	var loading := (load("res://scenes/ui/modals/loading_screen.tscn")
		as PackedScene).instantiate() as LoadingScreen
	tree.root.add_child(loading)
	await _wait(1)
	var tip := loading.get_node("%Tip") as Label
	if tip.text != tr("Dodge just before impact to slow down time."):
		issues.append("chargement astuce non localisée")
	var code := loading.get_node("%Code") as Label
	code.text = tr("N05 // SECTOR") + " // " + tr("LOWER TURBINE")
	var title_label := loading.get_node("%Title") as Label
	title_label.text = tr("NORTH VIADUCT")
	tip.text = tr("Dodge just before impact to slow down time.").repeat(80)
	loading._set_progress(0.6)
	await _wait(3)
	var scroll := loading.get_node("SafeMargin/Center/Scroll") as ScrollContainer
	if not _modal_fits(loading, scroll, available):
		issues.append("chargement hors zone")
	if not loading.size.is_equal_approx(UiLayout.logical_size(tree)) \
			or not loading.scale.is_equal_approx(Vector2(factor, factor)):
		issues.append("chargement surface non mise à l'échelle")
	if scroll.get_v_scroll_bar().max_value <= scroll.size.y + 1.0:
		issues.append("chargement non défilable")
	var expected_title := 40
	if level == UiLayout.LEVEL_COMPACT:
		expected_title = 32
	elif level == UiLayout.LEVEL_TIGHT:
		expected_title = 28
	if title_label.get_theme_font_size(&"font_size") != expected_title:
		issues.append("chargement titre taille")
	if code.text != tr("N05 // SECTOR") + " // " + tr("LOWER TURBINE"):
		issues.append("chargement code localisé")
	loading.queue_free()
	await _wait(1)
	return issues


func _probe_toast(available: Vector2, factor: float) -> Array[String]:
	var issues: Array[String] = []
	var previous := Button.new()
	previous.text = "FOCUS"
	tree.root.add_child(previous)
	await _wait(1)
	previous.grab_focus()
	var toast := (load("res://scenes/ui/modals/toast_banner.tscn")
		as PackedScene).instantiate() as ToastBanner
	tree.root.add_child(toast)
	await _wait(1)
	var message := (tr("SETTINGS SAVED") + " ").repeat(200)
	toast.show_message(message)
	await _wait(3)
	var panel := toast.get_node("SafeMargin/Row/Panel") as Control
	var scroll := toast.get_node("SafeMargin/Row/Panel/Scroll") as ScrollContainer
	if not _modal_fits(toast, panel, available):
		issues.append("toast hors zone")
	if not toast.size.is_equal_approx(UiLayout.logical_size(tree)) \
			or not toast.scale.is_equal_approx(Vector2(factor, factor)):
		issues.append("toast surface non mise à l'échelle")
	if scroll.get_v_scroll_bar().max_value <= scroll.size.y + 1.0:
		issues.append("toast non défilable")
	if tree.root.gui_get_focus_owner() != previous:
		issues.append("toast vole le focus")
	if (toast.get_node("%Label") as Label).text != message:
		issues.append("toast message perdu")
	toast.queue_free()
	previous.queue_free()
	await _wait(1)
	return issues


func _probe_hud() -> void:
	for locale: String in LOCALES:
		SettingsManager.set_language(locale)
		await _wait(2)
		for config: Array in MATRIX:
			var resolution: Vector2i = config[0]
			var factor: float = config[1]
			tree.root.size = resolution
			SettingsManager.set_ui_scale(factor)
			await _wait(3)
			var logical := UiLayout.logical_size(tree)
			var level := UiLayout.level(tree)
			var label := "%s %dx%d x%.2f → %s (%s)" % [
				locale, resolution.x, resolution.y, factor,
				"%dx%d" % [roundi(logical.x), roundi(logical.y)], str(level)]
			var issues: Array[String] = []
			var bounds := CombatHudLayout.new(logical)
			issues.append_array(_hud_geometry_issues(bounds, logical))
			var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate() as CanvasLayer
			tree.root.add_child(hud)
			await _wait(3)
			var display := hud.get_node("CombatDisplay") as Control
			var perfect := hud.get_node("PerfectLabel") as Label
			var fps := hud.get_node("FpsLabel") as Label
			if not hud.scale.is_equal_approx(Vector2(factor, factor)):
				issues.append("HUD échelle %s" % str(hud.scale))
			if not display.size.is_equal_approx(logical) \
					or not display.position.is_equal_approx(Vector2.ZERO):
				issues.append("HUD display %s ≠ %s" % [str(display.size), str(logical)])
			var perfect_rect := Rect2(perfect.position, perfect.size)
			if not perfect_rect.get_center().is_equal_approx(
					bounds.perfect.get_center()):
				issues.append("HUD parfait décentré %s" % str(perfect_rect))
			if not fps.position.is_equal_approx(bounds.fps.position) \
					or not fps.size.is_equal_approx(bounds.fps.size):
				issues.append("HUD FPS mal positionné")
			var expected_font := UiTokens.FONT_DISPLAY_LG
			if level == UiLayout.LEVEL_COMPACT:
				expected_font = 32
			elif level == UiLayout.LEVEL_TIGHT:
				expected_font = 24
			if perfect.get_theme_font_size(&"font_size") != expected_font:
				issues.append("HUD titre taille")
			if not _rect_contains(Rect2(Vector2.ZERO, logical).grow(0.5),
					perfect.get_global_rect()):
				issues.append("HUD parfait hors surface")
			hud.queue_free()
			await _wait(1)
			_report("Sonde UI %s : HUD borné et synchronisé" % label, issues)
	for surface_size: Vector2 in [Vector2(400, 300), Vector2(480, 360),
			Vector2(600, 420), Vector2(960, 680)]:
		var bounds := CombatHudLayout.new(surface_size)
		_report("Sonde UI HUD %dx%d : géométrie" % [
			roundi(surface_size.x), roundi(surface_size.y)],
			_hud_geometry_issues(bounds, surface_size))


func _probe_debug_overlay() -> void:
	if not Debug.is_available():
		return
	for locale: String in LOCALES:
		SettingsManager.set_language(locale)
		await _wait(2)
		for config: Array in MATRIX:
			var resolution: Vector2i = config[0]
			var factor: float = config[1]
			tree.root.size = resolution
			SettingsManager.set_ui_scale(factor)
			await _wait(3)
			var label := "%s %dx%d x%.2f" % [
				locale, resolution.x, resolution.y, factor]
			var issues: Array[String] = []
			var was_open: bool = Debug.is_open()
			if not was_open:
				Debug.toggle()
			await _wait(2)
			var overlay := Debug.overlay()
			if overlay == null or not is_instance_valid(overlay):
				issues.append("N08 absent")
			else:
				var physical := tree.root.get_visible_rect().size
				if not overlay.scale.is_equal_approx(Vector2.ONE) \
						or not overlay.size.is_equal_approx(physical):
					issues.append("N08 suit l'échelle UI (%s, %s)" % [
						str(overlay.size), str(overlay.scale)])
				var surface := Rect2(Vector2.ZERO, physical)
				for part_name: String in ["TopBar", "FullView"]:
					var part := overlay.get_node_or_null(part_name) as Control
					if part == null \
							or not _rect_contains(surface, part.get_global_rect()):
						issues.append("N08 %s hors viewport" % part_name)
			if not was_open:
				Debug.toggle()
				await _wait(1)
			_report("Sonde UI %s : N08 hors échelle UI et borné" % label, issues)


func _hud_geometry_issues(bounds: CombatHudLayout, logical: Vector2) -> Array[String]:
	var issues: Array[String] = []
	var surface := Rect2(Vector2.ZERO, logical).grow(0.5)
	if not _rect_contains(surface, bounds.left_card) \
			or not _rect_contains(surface, bounds.right_card) \
			or bounds.left_card.end.x > bounds.right_card.position.x + 0.01:
		issues.append("cartes HUD hors surface ou chevauchantes")
	var metrics := bounds.card_metrics(bounds.left_card)
	if metrics.segments.size.x <= 0.0 or metrics.segments.size.y <= 0.0 \
			or not _rect_contains(bounds.left_card, metrics.segments):
		issues.append("segments de vie absents")
	var slots: Array[Rect2] = [bounds.critical, bounds.fps]
	if bounds.show_center_hint:
		slots.append(bounds.center_hint)
	if bounds.show_dodge:
		slots.append(bounds.dodge)
	if bounds.show_combo:
		slots.append(bounds.combo)
		slots.append(bounds.combo_bar)
	if bounds.show_style:
		slots.append(bounds.style)
		slots.append(bounds.tension_bar)
	if bounds.show_finish:
		slots.append(bounds.finish)
	if bounds.show_help:
		slots.append(bounds.help)
	for i in slots.size():
		if not _rect_contains(surface, slots[i]):
			issues.append("élément HUD %d hors surface" % i)
		if slots[i].intersects(bounds.left_card) \
				or slots[i].intersects(bounds.right_card):
			issues.append("élément HUD %d chevauche une carte" % i)
		for j in range(i + 1, slots.size()):
			if slots[i].intersects(slots[j]):
				issues.append("éléments HUD %d/%d chevauchants" % [i, j])
	if not _rect_contains(surface, bounds.perfect) \
			or bounds.perfect.intersects(bounds.left_card) \
			or bounds.perfect.intersects(bounds.right_card):
		issues.append("retour parfait HUD hors surface ou sur une carte")
	if bounds.damage_min.x >= bounds.damage_max.x \
			or bounds.damage_min.y >= bounds.damage_max.y \
			or not _rect_contains(surface, Rect2(bounds.damage_min, Vector2.ZERO)) \
			or not _rect_contains(surface, Rect2(bounds.damage_max, Vector2.ZERO)):
		issues.append("zone de dégâts HUD invalide")
	return issues


func _probe_scene_translation_coverage() -> void:
	var keys: Dictionary[String, bool] = {}
	var incompletes := 0
	var malformed := 0
	var duplicates := 0
	var file := FileAccess.open("res://localization/ui.csv", FileAccess.READ)
	if file == null:
		check("Sonde UI CSV EN/FR lisible", false)
		return
	var header := file.get_csv_line()
	if header.size() != 3 or header[0] != "keys" \
			or header[1] != "en" or header[2] != "fr":
		malformed += 1
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		if row.size() != 3:
			malformed += 1
			continue
		if row[0].is_empty() or row[1].is_empty() or row[2].is_empty():
			incompletes += 1
		if keys.has(row[0]):
			duplicates += 1
		keys[row[0]] = true
	check("Sonde UI CSV EN/FR complet (%d clés)" % keys.size(),
		malformed == 0 and incompletes == 0 and duplicates == 0)
	var pattern := RegEx.new()
	var _compiled := pattern.compile(
		"^(?:text|label_text|description|left_hint|right_hint|title|secondary_text|primary_text) = \"([^\"]*)\"$")
	var missing: Array[String] = []
	for directory: String in STATIC_TEXT_DIRS:
		_collect_missing_scene_texts(directory, pattern, keys, missing)
	_report("Sonde UI scènes : textes EN/FR présents au CSV", missing)


func _collect_missing_scene_texts(directory: String, pattern: RegEx,
		keys: Dictionary[String, bool], missing: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(directory):
		if file.get_extension() != "tscn":
			continue
		var path := directory.path_join(file)
		var text := FileAccess.get_file_as_string(path)
		var line_number := 0
		for raw_line: String in text.split("\n"):
			line_number += 1
			var match := pattern.search(raw_line.strip_edges())
			if match == null:
				continue
			var value := match.get_string(1)
			if value.is_empty() or keys.has(value) \
					or _allowed_scene_text(value):
				continue
			missing.append("%s:%d « %s »" % [file, line_number, value])
	for folder: String in DirAccess.get_directories_at(directory):
		_collect_missing_scene_texts(directory.path_join(folder),
			pattern, keys, missing)


func _allowed_scene_text(value: String) -> bool:
	if value in ALLOWED_STATIC_TEXTS:
		return true
	if value.begins_with("N") and value.substr(1).is_valid_int():
		return true
	if value.is_valid_int():
		return true
	if value.ends_with("%") and value.trim_suffix("%").is_valid_int():
		return true
	if value.ends_with(" FPS") and value.trim_suffix(" FPS").is_valid_int():
		return true
	if value.count(":") == 2 and value.replace(":", "").is_valid_int():
		return true
	if " × " in value:
		var dimensions := value.split(" × ")
		return dimensions.size() == 2 \
			and dimensions[0].is_valid_int() and dimensions[1].is_valid_int()
	return false


func _probe_live_locale() -> void:
	tree.root.size = Vector2i(1280, 720)
	SettingsManager.set_ui_scale(1.0)
	SettingsManager.set_language("en")
	await _wait(3)
	var scene := load("res://scenes/ui/screens/settings_menu.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(3)
	var footer := screen.find_child("Footer", true, false) as MenuFooter
	var header := screen.find_child("Header", true, false) as MenuHeader
	var language := screen.find_child("Language", true, false) as OptionCycler
	var issues: Array[String] = []
	if footer == null or header == null or language == null:
		issues.append("N03 éléments de langue introuvables")
	else:
		language.select(1, true)
		await _wait(3)
		if SettingsManager.language != "fr" \
				or TranslationServer.get_locale() != "fr":
			issues.append("N03 sélection FR non appliquée")
		var left := footer.get_node("%Left") as Label
		if left.text != InputPromptManager.menu_hint(footer.left_hint) \
				or not left.text.contains("NAVIGUER"):
			issues.append("N03 hint non rafraîchi en FR (%s)" % left.text)
		if header.back_button().text != tr("BACK"):
			issues.append("N03 retour non rafraîchi en FR")
		language.select(0, true)
		await _wait(3)
		if SettingsManager.language != "en" \
				or TranslationServer.get_locale() != "en":
			issues.append("N03 retour EN non appliqué")
		if left.text != InputPromptManager.menu_hint(footer.left_hint):
			issues.append("N03 hint non rafraîchi en EN")
	screen.queue_free()
	await _wait(2)
	_report("Sonde UI EN/FR : changement de langue à chaud sur N03", issues)


func _modal_fits(surface: Control, panel: Control, available: Vector2) -> bool:
	return (
		surface.get_global_rect().grow(2.0).encloses(panel.get_global_rect())
		and panel.size.x <= available.x + 1.0
		and panel.size.y <= available.y + 1.0)


func _modal_contains(panel: Control, control: Control) -> bool:
	return panel.get_global_rect().grow(2.0).encloses(control.get_global_rect())


func _control_height(control: Control) -> float:
	return control.get_combined_minimum_size().y


func _has_small_targets(screen: MenuScreen, panel: Control) -> bool:
	for node in panel.find_children("*", "Control", true, false):
		var control := node as Control
		if control == null or not control.is_visible_in_tree():
			continue
		var interactive := (
			control is BaseButton
			or control is ToggleRow
			or control is SegmentedGroup
			or control is OptionCycler
			or control is BrutalMeter)
		if interactive and control.get_combined_minimum_size().y \
				< UiTokens.MIN_TARGET_HEIGHT - 0.5:
			return true
	return false


func _rect_contains(outer: Rect2, inner: Rect2) -> bool:
	return outer.grow(1.0).encloses(inner)


func _screen_overflows(screen: MenuScreen, panel: Control) -> bool:
	var bounds := panel.get_global_rect().grow(1.5)
	for node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if control == null or not control.is_visible_in_tree():
			continue
		if not panel.is_ancestor_of(control):
			continue
		var rect := control.get_global_rect()
		if rect.position.x < bounds.position.x or rect.end.x > bounds.end.x:
			return true
		if not _inside_scroll(control, panel) \
				and (rect.position.y < bounds.position.y or rect.end.y > bounds.end.y):
			return true
	return false


func _inside_scroll(control: Control, stop: Node) -> bool:
	var node := control.get_parent()
	while node != null and node != stop:
		if node is ScrollContainer:
			return true
		node = node.get_parent()
	return false


func _focus_visible(screen: MenuScreen, control: Control) -> bool:
	var node := control.get_parent()
	while node != null and node != screen:
		if node is ScrollContainer:
			var scroll := node as ScrollContainer
			if not scroll.get_global_rect().grow(2.0).intersects(
					control.get_global_rect()):
				return false
		node = node.get_parent()
	return true


func _settings_snapshot() -> Dictionary[StringName, Variant]:
	var snapshot: Dictionary[StringName, Variant] = {}
	for entry: Dictionary in SettingsSchema.DEFINITIONS:
		var field := StringName(str(entry["field"]))
		snapshot[field] = SettingsManager.get(field)
	return snapshot


func _restore_settings(snapshot: Dictionary[StringName, Variant]) -> void:
	SettingsManager._apply_values(snapshot)
	SettingsManager._apply_all()
	var _saved := SettingsManager.save_settings()
	SettingsManager.settings_changed.emit(&"all")


func _report(label: String, issues: Array[String]) -> void:
	if issues.is_empty():
		check(label, true)
		return
	var shown := issues.slice(0, 4)
	check("%s — %s%s" % [
		label, "; ".join(shown), " (+%d)" % (issues.size() - shown.size())
		if issues.size() > shown.size() else ""], false)
