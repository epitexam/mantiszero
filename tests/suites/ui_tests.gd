extends "res://tests/suites/world_tests.gd"

const CombatDisplay := preload("res://scripts/ui/combat_display.gd")


func _test_pause_coordinator() -> void:
	var coordinator := PauseCoordinator
	_check("Pause : état initial au repos", not tree.paused)
	coordinator.acquire(coordinator.MENU)
	coordinator.acquire(coordinator.DEBUG)
	_check("Pause : raisons superposées", tree.paused)
	coordinator.release(coordinator.MENU)
	_check("Pause : debug maintient la pause", tree.paused)
	coordinator.release(coordinator.DEBUG)
	_check("Pause : libération complète", not tree.paused)
	tree.paused = true
	coordinator.acquire(coordinator.MENU)
	coordinator.release(coordinator.MENU)
	_check("Pause : pause externe préservée", tree.paused)
	tree.paused = false
	var debug_node := Debug
	debug_node.toggle()
	await _wait(2)
	debug_node.toggle_pause()
	UIRouter.open_pause()
	_check("Pause : le menu remplace la pause debug",
			tree.paused and not debug_node.owns_pause())
	UIRouter.close_pause()
	_check("Pause : fermeture du menu libère", not tree.paused)
	if debug_node.is_open():
		debug_node.toggle()
	await _wait(2)
	var writers: Array[String] = []
	var pattern := RegEx.new()
	var _compiled := pattern.compile("\\.paused\\s*=[^=]")
	_collect_pause_writers("res://scripts", pattern, writers)
	_check("Pause : un seul écrivain de SceneTree.paused", writers.is_empty())


func _collect_pause_writers(directory: String, pattern: RegEx, writers: Array[String]) -> void:
	for file in DirAccess.get_files_at(directory):
		if file.get_extension() != "gd" or file == "pause_coordinator.gd":
			continue
		var text := FileAccess.get_file_as_string(directory.path_join(file))
		for line: String in text.split("\n"):
			if not line.strip_edges().begins_with("#") and pattern.search(line) != null:
				writers.append(directory.path_join(file) + ": " + line.strip_edges())
	for folder in DirAccess.get_directories_at(directory):
		if folder.begins_with(".") or folder == "build":
			continue
		_collect_pause_writers(directory.path_join(folder), pattern, writers)


func _test_ui_services() -> void:
	# SettingsManager : aller-retour sur un fichier temporaire.
	var settings := SettingsManager
	var previous_master: float = settings.master_volume
	settings.master_volume = 0.5
	var save_error: Error = settings.save_settings("user://test_settings.cfg")
	settings.master_volume = 1.0
	settings.load_settings("user://test_settings.cfg")
	_check("SettingsManager round-trip",
		save_error == OK and is_equal_approx(settings.master_volume, 0.5))
	_check("Fichier de test", DirAccess.remove_absolute("user://test_settings.cfg") == OK)
	settings.master_volume = previous_master
	settings.load_settings()

	# Migration de l'ancien schéma [display].
	var legacy := ConfigFile.new()
	legacy.set_value("display", "fullscreen", true)
	legacy.set_value("display", "vsync", false)
	_check("Fichier de test", legacy.save("user://test_legacy.cfg") == OK)
	settings.load_settings("user://test_legacy.cfg")
	_check("migration [display] fullscreen -> window_mode",
		settings.window_mode == settings.WINDOW_MODE_FULLSCREEN)
	_check("migration [display] vsync", settings.vsync == false)
	_check("Fichier de test", DirAccess.remove_absolute("user://test_legacy.cfg") == OK)
	settings.load_settings()

	# UIRouter : ouverture / fermeture de la pause.
	var router := UIRouter
	router.open_pause()
	await _wait(2)
	_check("UIRouter ouvre N02 et met le jeu en pause",
		tree.paused and router.screens().size() == 1)
	router.close_pause()
	await _wait(2)
	_check("UIRouter reprend le jeu", not tree.paused and router.screens().is_empty())

	# Modale : bloque la couche menu tant qu'elle est ouverte.
	router.confirm("TEST", "TEST", Callable())
	await _wait(2)
	_check("modale bloque la couche menu",
		router.is_blocking()
		and router.get_node("MenuLayer").process_mode == Node.PROCESS_MODE_DISABLED)
	router.confirm_modal().cancel_button().pressed.emit()
	await _wait(2)
	_check("fermeture modale débloque la couche menu",
		not router.is_blocking()
		and router.get_node("MenuLayer").process_mode == Node.PROCESS_MODE_ALWAYS)

	# N05 : DEPLOY demande confirmation avant de lancer le niveau.
	router._on_screen_action(MenuActions.GAME_DEPLOY,
		{"level_id": "level_01", "cell": Vector2i.ZERO})
	await _wait(2)
	_check("déploiement : confirmation demandée", router.confirm_modal().visible)
	router.confirm_modal().cancel_button().pressed.emit()
	await _wait(2)
	_check("déploiement annulé : aucun chargement", not router.is_blocking())

	# Theme : variations canoniques présentes.
	var theme := load("res://theme/mantiszero_theme.tres") as Theme
	_check("Theme chargé", theme != null)
	if theme != null:
		var types := theme.get_type_list()
		_check("variation MenuButtonPrimary", &"MenuButtonPrimary" in types)
		_check("variation BadgeNumeric", &"BadgeNumeric" in types)
		_check("variation DebugPanel", &"DebugPanel" in types)
		_check("variation DebugValueWarn", &"DebugValueWarn" in types)

	# Contraste WCAG 2.2 AA des paires principales.
	_check("contraste on-surface/surface >= 4.5",
		_contrast(UiTokens.ON_SURFACE, UiTokens.SURFACE) >= 4.5)
	_check("contraste on-primary/primary >= 4.5",
		_contrast(UiTokens.ON_PRIMARY, UiTokens.PRIMARY) >= 4.5)
	_check("contraste outline/surface >= 3.0",
		_contrast(UiTokens.OUTLINE, UiTokens.SURFACE) >= 3.0)


func _test_debug() -> void:
	var debug_node := Debug
	_check("Debug disponible en build debug", debug_node.is_available() == OS.is_debug_build())
	debug_node.toggle()
	await _wait(2)
	_check("Debug ouvre le panneau N08", debug_node.is_open())
	# Raccourcis physiques : F11 bascule compact/full, F1 bascule un calque.
	var shortcut := InputEventKey.new()
	shortcut.physical_keycode = KEY_F11
	shortcut.pressed = true
	Input.parse_input_event(shortcut)
	await tree.process_frame
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_F11
	shortcut.pressed = false
	Input.parse_input_event(shortcut)
	await tree.process_frame
	_check("F11 compacte le panneau", debug_node.mode() == debug_node.Mode.COMPACT)
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_F11
	shortcut.pressed = true
	Input.parse_input_event(shortcut)
	await tree.process_frame
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_F11
	shortcut.pressed = false
	Input.parse_input_event(shortcut)
	await tree.process_frame
	_check("F11 restaure le panneau complet", debug_node.mode() == debug_node.Mode.FULL)
	var boxes_before_shortcut: bool = debug_node.is_layer_enabled(&"boxes")
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_F1
	shortcut.pressed = true
	Input.parse_input_event(shortcut)
	await tree.process_frame
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_F1
	shortcut.pressed = false
	Input.parse_input_event(shortcut)
	await tree.process_frame
	_check("F1 bascule le calque boxes",
			debug_node.is_layer_enabled(&"boxes") != boxes_before_shortcut)
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_F1
	shortcut.pressed = true
	Input.parse_input_event(shortcut)
	await tree.process_frame
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_F1
	shortcut.pressed = false
	Input.parse_input_event(shortcut)
	await tree.process_frame
	debug_node.toggle_pause()
	_check("F6 suspend la simulation", tree.paused)
	debug_node.toggle()
	_check("F3 libère la pause debug", not tree.paused)
	debug_node.toggle()
	debug_node.toggle_pause()
	var router := UIRouter
	router.open_pause()
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_F3
		key.pressed = down
		Input.parse_input_event(key)
		await tree.process_frame
	_check("La pause du menu survit à F3", tree.paused and not debug_node.owns_pause()
			and not debug_node.overlay().is_visible_in_tree() and debug_node.recording)
	router.close_pause()
	_check("F6 puis Échap rend la main au jeu", not tree.paused and debug_node.overlay().is_visible_in_tree())
	debug_node.toggle()
	await _wait(2)
	_check("Debug ferme le panneau N08", not debug_node.is_open())
	var boxes_before: bool = debug_node.is_layer_enabled(&"boxes")
	debug_node.toggle_layer(&"boxes")
	_check("Debug bascule un calque", debug_node.is_layer_enabled(&"boxes") != boxes_before)
	debug_node.toggle_layer(&"boxes")
	_check("N08 : navigation en rangées",
		(debug_node.overlay() as DebugOverlay)._focus_controller != null
		and (debug_node.overlay() as DebugOverlay)._focus_controller.row_count() > 0)
	var overlay := debug_node.overlay() as DebugOverlay
	overlay.set_compact(true)
	var title: String = overlay._compact_title.text
	overlay.cycle_section()
	_check("N08 : changement de section compacte", overlay._compact_title.text != title)
	debug_node.performance_history.clear()
	debug_node.performance_history.sample(1)
	debug_node.performance_history.sample(10001)
	overlay._graph.samples = PackedFloat32Array()
	overlay._refresh()
	_check("N08 : graphique ignoré en compact", overlay._graph.samples.is_empty())
	overlay.set_compact(false)
	_check("N08 : graphique restauré", overlay._graph.samples == PackedFloat32Array([10.0]))
	debug_node.performance_history.clear()
	_check("N08 : une zone de scroll par colonne",
		overlay.get_node_or_null("FullView/Columns/LeftScroll") is ScrollContainer
		and overlay.get_node_or_null("FullView/Columns/CenterScroll") is ScrollContainer
		and overlay.get_node_or_null("FullView/Columns/RightScroll") is ScrollContainer)
	_check("N08 : barre de filtre présente",
		overlay.get_node_or_null("TopBar/TopMargin/TopRow/Filter") is LineEdit)
	var section: DebugSection = overlay._sections[0]
	_check("N08 : en-tête fin", (section.get_node("VBox/Header") as Control).get_combined_minimum_size().y <= 24)
	section.set_collapsed(true)
	_check("N08 : section pliable",
		section.is_collapsed() and not (section.get_node("%Body") as Control).visible)
	section.set_collapsed(false)
	_check("N08 : section dépliable",
		not section.is_collapsed() and (section.get_node("%Body") as Control).visible)
	var section_scene := load("res://scenes/ui/debug/debug_section.tscn") as PackedScene
	var probe := section_scene.instantiate() as DebugSection
	tree.root.add_child(probe)
	await _wait(1)
	probe.setup("PROBE", "99")
	probe.update_rows([DebugRow.make("T", "V", DebugRow.Tone.WARN)])
	_check("N08 : ton WARN appliqué",
		(probe.get_node("%Rows").get_child(0).get_child(1) as Label).theme_type_variation
		== &"DebugValueWarn")
	probe.update_rows([
		DebugRow.make("ALPHA", "1"),
		DebugRow.make("BETA", "2"),
	])
	_check("N08 : filtre garde la correspondance", probe.apply_filter("alp") == 1)
	_check("N08 : filtre masque les autres rangées",
		(probe.get_node("%Rows").get_child(0) as Control).visible
		and not (probe.get_node("%Rows").get_child(1) as Control).visible)
	_check("Aucune correspondance", probe.apply_filter("zzz") == 0)
	_check("N08 : filtre sans résultat replie la section", probe.is_collapsed())
	_check("Toutes les lignes visibles", probe.apply_filter("") == 2)
	_check("N08 : filtre vidé restaure",
		not probe.is_collapsed()
		and (probe.get_node("%Rows").get_child(1) as Control).visible)
	probe.queue_free()
	await _wait(1)
	var inspector: DebugSection = overlay._provider_sections[&"ui"]
	var header := inspector.get_node("%Title") as Label
	_check("N08 : titre compact en Space Mono", header.get_theme_font_size("font_size") == 13
			and header.get_theme_font("font").resource_path == "res://assets/fonts/SpaceMono-Bold.ttf")
	var column := inspector.get_parent()
	overlay._float_section(inspector, Vector2(30, 40))
	overlay._close_section(inspector)
	_check("N08 : fermeture inspecteur flottant", not (inspector.get_parent() as Control).visible and inspector.get_parent() != column)
	overlay.reopen_all()
	_check("N08 : restauration inspecteur", inspector.visible and inspector.get_parent() == column)
	var perf := PerfLog.new()
	perf.sample(1)
	for i in range(1, 21):
		perf.sample(i * 10000 + 1)
	perf.sample(250001)
	var metrics := perf.snapshot()
	var p95: float = metrics.p95_ms
	var peak: float = metrics.peak_ms
	_check("N08 : P95 et pic", p95 == 10 and peak == 50)
	perf.sample(10250001)
	_check("N08 : fenêtre de dix secondes", perf.count == 1)
	var was_available: bool = debug_node._available
	debug_node._available = false
	_check("Debug inerte quand indisponible", not debug_node.is_layer_enabled(&"boxes"))
	_check("Export désactivé hors debug", debug_node.export_report() == "")
	debug_node._available = was_available


func _test_endgame_screens() -> void:
	var router := UIRouter
	var event_bus := EventBus
	var game_state := GameState
	var sandbox: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
	tree.root.add_child(sandbox)
	var debug_node := Debug
	debug_node.toggle()
	await _wait(4)
	var damage: int = game_state.get_stat(&"damage_taken")
	var hit := HitResult.new(sandbox.player)
	hit.hit_frame = HitboxFrame.new()
	hit.hit_frame.damage = 100
	hit.hit_frame.hitstop = 0.07
	Combat.resolve(hit)
	event_bus.player_died.emit()
	await _wait(2)
	_check("mort -> N09 unique", tree.paused and router.has_screen(&"N09") and router.screens().size() == 1)
	_check("mort : HUD et debug masqués", not (sandbox.get_node("HUD") as CanvasLayer).visible and not debug_node.is_open())
	_check("mort : hitstop terminé et dégâts inclus", not TimeDirector.hitstop_active and Engine.time_scale == 1.0 and (router.screens()[-1] as Defeat)._damage.text == str(damage + 100))
	debug_node.toggle()
	var path: String = debug_node.export_report()
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var frames: Array = report.physics_frames
	var postmortem: bool = report.postmortem
	_check("rapport : pause et coup fatal", tree.paused and str(report.ui.pause) == "N09" and postmortem
		and not frames.is_empty() and "HIT 100" in str(frames[-1].events))
	_check("Fichier de test", DirAccess.remove_absolute(path) == OK)
	sandbox.queue_free()
	router.clear_stack()
	await _wait(2)
	_check("fin de partie nettoyée", not tree.paused)
	event_bus.mission_completed.emit(game_state.run_stats)
	await _wait(2)
	_check("mission -> N10 affiché", tree.paused and router.has_screen(&"N10"))
	router.clear_stack()
	await _wait(2)


func _test_menu_screens() -> void:
	var paths := [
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
	for path: String in paths:
		var scene := load(path) as PackedScene
		var screen := scene.instantiate() as MenuScreen
		tree.root.add_child(screen)
		await _wait(2)
		var backdrop := screen.get_node("Frame/Backdrop") as TextureRect
		_check("Fond illustré %s" % path.get_file(), backdrop.texture != null
			and backdrop.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		if path.get_file() == "main_menu.tscn":
			var scroll := _content(screen).get_node("ItemsScroll") as Control
			var items := _content(screen).get_node("ItemsScroll/Items") as Control
			_check("N01 : les rangées remplissent le panneau", is_equal_approx(items.size.x, scroll.size.x))
		screen.focus_first()
		await _wait(1)
		var focused := screen.get_viewport().gui_get_focus_owner()
		_check("focus initial %s" % path.get_file(),
			focused != null and screen.is_ancestor_of(focused))
		var unnamed: Array[String] = []
		if screen._focus_controller != null:
			for row: MenuRow in screen._focus_controller._rows:
				var control := row.control
				var text := str(control.get("text")) if "text" in control else ""
				if text.strip_edges().is_empty() and control.accessibility_name.strip_edges().is_empty():
					unnamed.append(String(control.name))
		_check("noms accessibles %s" % path.get_file(), unnamed.is_empty())
		screen.queue_free()
		await _wait(2)


func _test_boot_screen_routing() -> void:
	var router := UIRouter
	var scene := load("res://scenes/ui/screens/title_screen.tscn") as PackedScene
	var title := scene.instantiate() as MenuScreen
	tree.root.add_child(title)
	tree.current_scene = title
	router._sync_boot_screen()
	await _wait(2)
	var frame := title.get_node("Frame") as MenuFrame
	var start := frame.content().get_node("Scroll/Body/Start") as Button
	start.pressed.emit()
	await _wait(2)
	_check("PRESS START route vers N01", router.has_screen(&"N01"))
	await _wait_until(func() -> bool: return not title.visible, 60)
	_check("N01 : titre masqué après le fondu", not title.visible)
	var n01 := router.screens()[-1]
	var n01_frame := n01.get_node("Frame") as MenuFrame
	var new_game := n01_frame.content().get_node("ItemsScroll/Items/NewGame") as Control
	new_game.grab_focus()
	await _wait(1)
	_check("Ouverture des paramètres", router.push_screen(&"N03") != null)
	await _wait(2)
	_check("écran précédent masqué et inactif",
		not n01.visible and n01.process_mode == Node.PROCESS_MODE_DISABLED)
	router.pop_screen()
	await _wait(2)
	_check("focus restauré au retour", tree.root.gui_get_focus_owner() == new_game)
	_check("écran précédent réactivé",
		n01.visible and n01.process_mode == Node.PROCESS_MODE_INHERIT)
	router.pop_screen()
	await _wait(2)
	_check("N00 : titre et focus restaurés", title.visible and tree.root.gui_get_focus_owner() == start)
	title.queue_free()
	tree.current_scene = null
	await _wait(2)


func _test_menu_input() -> void:
	MenuInput.ensure_defaults()
	var accept_has_joy := false
	for event in InputMap.action_get_events(&"ui_accept"):
		if event is InputEventJoypadButton:
			accept_has_joy = true
	_check("ui_accept a un binding manette", accept_has_joy)
	var cancel_has_joy := false
	for event in InputMap.action_get_events(&"ui_cancel"):
		if event is InputEventJoypadButton:
			cancel_has_joy = true
	_check("ui_cancel a un binding manette", cancel_has_joy)
	var joy_a := InputEventJoypadButton.new()
	joy_a.button_index = JOY_BUTTON_A
	_check("conflit gameplay/UI ignoré",
		InputBindingRegistry.find_conflict(joy_a, &"jump") == &"")
	InputPromptManager._set_device(&"gamepad", "Test Pad", &"xbox")
	var pad_hint := InputPromptManager.menu_hint("[↑↓]")
	_check("hint manette sans flèches clavier",
		not pad_hint.contains("↑") and pad_hint.contains(InputPromptManager.action_key(&"ui_up")))
	InputPromptManager._set_device(&"keyboard", "", &"keyboard")
	_check("hint clavier conserve les flèches",
		InputPromptManager.menu_hint("[↑↓]").contains("↑"))


func _test_button_states() -> void:
	var scene := load("res://scenes/ui/components/menu_button.tscn") as PackedScene
	var button := scene.instantiate() as MenuRowButton
	tree.root.add_child(button)
	await _wait(1)
	var label := button.get_node("%Label") as Label
	button.primary = true
	_check("bouton primaire -> libellé inversé",
		label.theme_type_variation == &"LabelLGInverted")
	button.primary = false
	_check("bouton secondaire -> libellé clair",
		label.theme_type_variation == &"LabelLG")
	button.queue_free()
	await _wait(2)


func _content(screen: MenuScreen) -> Node:
	return (screen.get_node("Frame") as MenuFrame).content()


func _test_scroll_follow() -> void:
	var scene := load("res://scenes/ui/screens/settings_menu.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(2)
	var scroll := _content(screen).get_node("Scroll") as ScrollContainer
	_check("ScrollContainer suit le focus", scroll.follow_focus)
	var target := _content(screen).get_node("Scroll/BodyMargin/Body/NavRows/MenuControlsButton") as Button
	target.grab_focus()
	await _wait(2)
	_check("le panneau défile vers le bas", scroll.scroll_vertical > 0)
	screen.queue_free()
	await _wait(2)


func _test_settings_journey() -> void:
	var snapshot := _settings_snapshot()
	var settings_scene := load("res://scenes/ui/screens/settings_menu.tscn") as PackedScene
	var settings_screen := settings_scene.instantiate() as MenuScreen
	tree.root.add_child(settings_screen)
	await _wait(2)
	var body := _content(settings_screen).get_node("Scroll/BodyMargin/Body")
	var headers: Array[String] = []
	for child in body.get_children():
		if child is SectionHeader:
			headers.append((child as SectionHeader).title)
	var expected_headers: Array[String] = [
		"AUDIO", "INTERFACE", "ACCESSIBILITY", "NAVIGATION"]
	_check("N03 : sections Audio/Interface/Accessibilité/Navigation",
		headers == expected_headers)
	_check("N03 : plein écran et V-Sync délégués à N04",
		settings_screen.find_child("Fullscreen", true, false) == null
		and settings_screen.find_child("VSync", true, false) == null)
	var ui_scale := settings_screen.find_child("UiScale", true, false) as SegmentedGroup
	var scale_ok := ui_scale != null
	if ui_scale != null:
		var labels := ui_scale.options
		scale_ok = labels.size() == 5 and labels[0] == "100%" and labels[-1] == "200%" \
			and not labels.has("85%")
	_check("N03 : échelle UI 100–200 % sans 85 %", scale_ok)
	var action_bar := _content(settings_screen).get_node("ActionBar") as MenuActionBar
	_check("N03 : actions RESET/BACK sans APPLY",
		action_bar.secondary_text == "RESET" and action_bar.primary_text == "BACK")
	var video_button := settings_screen.find_child("VideoButton", true, false) as MenuRowButton
	_check("N03 : accès N04 libellé Affichage",
		video_button != null and video_button.label_text == "DISPLAY")
	settings_screen.queue_free()

	var video_scene := load("res://scenes/ui/screens/video_settings.tscn") as PackedScene
	var video_screen := video_scene.instantiate() as MenuScreen
	tree.root.add_child(video_screen)
	await _wait(2)
	_check("N04 : écran Affichage sans échelle UI ni doublon",
		video_screen.screen_title == "DISPLAY"
		and video_screen.find_child("UiScale", true, false) == null
		and video_screen.find_child("Fullscreen", true, false) == null
		and video_screen.find_child("VSync", true, false) != null)
	video_screen.queue_free()
	await _wait(2)

	SettingsManager.set_ui_scale(0.85)
	_check("Échelle UI : 85 % retiré et borné à 100 %",
		is_equal_approx(SettingsManager.ui_scale, 1.0))
	var legacy_scale := ConfigFile.new()
	legacy_scale.set_value("video", "ui_scale", 0.85)
	var scale_path := "user://test_ui_scale_legacy.cfg"
	_check("Fichier de test", legacy_scale.save(scale_path) == OK)
	var store := SettingsStore.new()
	store.load_file(scale_path)
	var migrated_value := _variant_float(store.config.get_value("video", "ui_scale", 0.0))
	_check("Migration : 85 % -> 100 %",
		store.migrated and is_equal_approx(migrated_value, 1.0))
	_check("Fichier de test", DirAccess.remove_absolute(scale_path) == OK)

	var initial_music := SettingsManager.music_volume
	SettingsManager.set_audio_volume(&"Music", 0.42)
	var stored := ConfigFile.new()
	var loaded := stored.load(SettingsManager.SETTINGS_PATH) == OK
	var saved_music := _variant_float(stored.get_value("audio", "music", -1.0)) if loaded else -1.0
	_check("Réglages : sauvegarde immédiate",
		loaded and is_equal_approx(saved_music, 0.42))
	SettingsManager.set_audio_volume(&"Music", initial_music)

	SettingsManager.set_audio_volume(&"Music", 0.25)
	UIRouter._on_screen_action(MenuActions.SETTINGS_RESET, null)
	await _wait(2)
	var modal := UIRouter.confirm_modal()
	_check("Reset : confirmation demandée", modal != null and modal.visible)
	if modal != null:
		modal.cancel_button().pressed.emit()
		await _wait(2)
		_check("Reset : annulation conserve les réglages",
			is_equal_approx(SettingsManager.music_volume, 0.25))
		UIRouter._on_screen_action(MenuActions.SETTINGS_RESET, null)
		await _wait(2)
		modal = UIRouter.confirm_modal()
		if modal != null:
			modal.confirm_button().pressed.emit()
		await _wait(2)
		_check("Reset : confirmation rétablit les défauts",
			is_equal_approx(SettingsManager.music_volume, 0.8))
		stored = ConfigFile.new()
		loaded = stored.load(SettingsManager.SETTINGS_PATH) == OK
		var reset_music := _variant_float(stored.get_value("audio", "music", -1.0)) if loaded else -1.0
		_check("Reset : défauts enregistrés immédiatement",
			loaded and is_equal_approx(reset_music, 0.8))

	var level_scene := load("res://scenes/ui/screens/level_select.tscn") as PackedScene
	var level_screen := level_scene.instantiate() as MenuScreen
	tree.root.add_child(level_screen)
	await _wait(2)
	var footer := level_screen.find_child("Footer", true, false) as MenuFooter
	_check("N05 : hint sélection sans promesse de déploiement",
		footer != null and footer.left_hint == "[↑↓] NAVIGATE · [ENTER] SELECT"
		and not footer.left_hint.contains("DEPLOY"))
	if footer != null:
		var left := footer.get_node("%Left") as Label
		_check("N05 : hint traduit",
			left.text == tr("[↑↓] NAVIGATE · [ENTER] SELECT"))
	level_screen.queue_free()
	await _wait(2)
	_restore_settings(snapshot)
	await _wait(2)


func _variant_float(value: Variant) -> float:
	if value is float:
		var number: float = value
		return number
	if value is int:
		var whole: int = value
		return float(whole)
	return 0.0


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


func _test_level_select() -> void:
	var scene := load("res://scenes/ui/screens/level_select.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(2)
	var content := _content(screen)
	var list := content.get_node("BodyScroll/BodyMargin/BodyGrid/ListScroll/SectorList") as VBoxContainer
	_check("N05 : deux secteurs réels", list.get_child_count() == 2)
	if list.get_child_count() < 2:
		screen.queue_free()
		await _wait(2)
		return
	var first := list.get_child(0) as SectorCard
	var second := list.get_child(1) as SectorCard
	var action_bar := content.get_node("ActionBar") as MenuActionBar
	var deploy := action_bar.primary_button()
	var name_label := content.get_node("BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/DossierName") as Label
	_check("N05 : aucune carte active au départ",
		not first.is_active() and not second.is_active())
	_check("N05 : DEPLOY désactivé sans sélection", deploy.disabled)
	second.grab_focus()
	await _wait(2)
	_check("N05 : le focus ne sélectionne pas",
		not second.is_active() and name_label.text == tr("SELECT A SECTOR"))
	second.pressed.emit()
	await _wait(2)
	_check("N05 : ENTER sélectionne le secteur",
		second.is_active() and not first.is_active())
	_check("N05 : détail synchronisé sur la sélection",
		name_label.text == "LOWER TURBINE")
	_check("N05 : DEPLOY activé après sélection", not deploy.disabled)
	_check("N05 : DEPLOY intégré au parcours manette",
		action_bar.secondary_button().focus_neighbor_bottom
		== action_bar.secondary_button().get_path_to(deploy))
	_check("N05 : flèche visible seulement sur l'active",
		not (first.get_node("%Arrow") as TextureRect).visible
		and (second.get_node("%Arrow") as TextureRect).visible)
	_check("N05 : ligne START supprimée",
		content.get_node_or_null(
			"BodyScroll/BodyMargin/BodyGrid/Details/DetailsBox/StartRow") == null)
	screen.queue_free()
	await _wait(2)


func _test_action_bar_norm() -> void:
	var paths := [
		"res://scenes/ui/screens/settings_menu.tscn",
		"res://scenes/ui/screens/video_settings.tscn",
		"res://scenes/ui/screens/level_select.tscn",
		"res://scenes/ui/screens/keybindings_menu.tscn",
		"res://scenes/ui/screens/menu_controls.tscn",
		"res://scenes/ui/screens/credits.tscn",
	]
	for path: String in paths:
		var scene := load(path) as PackedScene
		var screen := scene.instantiate() as MenuScreen
		tree.root.add_child(screen)
		await _wait(1)
		var file: String = path.get_file()
		var bar := _content(screen).get_node_or_null("ActionBar") as MenuActionBar
		_check("%s : barre d'actions normalisée" % file, bar != null)
		if bar != null:
			var row := bar.get_node("Row") as HBoxContainer
			_check("%s : marges 16/8" % file,
				bar.get_theme_constant(&"margin_left") == 16
				and bar.get_theme_constant(&"margin_bottom") == 8)
			_check("%s : séparation 16" % file,
				row.get_theme_constant(&"separation") == 16)
			_check("%s : cibles >= 44 px" % file,
				bar.secondary_button().custom_minimum_size.y >= 44
				and bar.primary_button().custom_minimum_size.y >= 44)
		screen.queue_free()
		await _wait(1)

	# Modale de confirmation : même norme que les écrans.
	var modal_scene := load("res://scenes/ui/modals/confirm_modal.tscn") as PackedScene
	var modal := modal_scene.instantiate() as ConfirmModal
	tree.root.add_child(modal)
	await _wait(1)
	var modal_bar := modal.get_node("Center/Panel/VBox/ActionBar") as MenuActionBar
	_check("confirm_modal.tscn : barre d'actions normalisée", modal_bar != null)
	if modal_bar != null:
		var modal_row := modal_bar.get_node("Row") as HBoxContainer
		_check("confirm_modal.tscn : marges 16/8",
			modal_bar.get_theme_constant(&"margin_left") == 16
			and modal_bar.get_theme_constant(&"margin_bottom") == 8)
		_check("confirm_modal.tscn : séparation 16",
			modal_row.get_theme_constant(&"separation") == 16)
		_check("confirm_modal.tscn : cibles >= 44 px",
			modal_bar.secondary_button().custom_minimum_size.y >= 44
			and modal_bar.primary_button().custom_minimum_size.y >= 44)
	modal.queue_free()
	await _wait(1)


func _test_focus_rows() -> void:
	var scene := load("res://scenes/ui/screens/settings_menu.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(2)
	var controller: MenuFocusController = screen._focus_controller
	_check("N03 : 17 rangées focusables", controller.row_count() == 17)
	_check("N03 : aucun volume UI orphelin",
		not _content(screen).has_node("Scroll/BodyMargin/Body/AudioRows/UiRow"))
	_check("bus UI supprimé", AudioServer.get_bus_index(&"UI") == -1)
	var back := (screen.get_node("%Header") as MenuHeader).back_button()
	controller.focus_row(controller.row_count() - 1)
	await _wait(1)
	_check("N03 : le retour est dans le parcours", tree.root.gui_get_focus_owner() == back)
	var meter := _content(screen).get_node("Scroll/BodyMargin/Body/AudioRows/MasterRow/MasterMeter") as BrutalMeter
	_check("N03 : boutons internes non focusables",
		(meter.get_node("%Minus") as Button).focus_mode == Control.FOCUS_NONE)
	var initial: float = SettingsManager.master_volume
	meter.set_value(5, false)
	var before: int = meter.value
	meter.row_adjust(1)
	_check("N03 : ←→ ajuste la valeur", meter.value == before + 1)
	meter.set_value(10, false)
	meter.row_adjust(1)
	_check("N03 : volume plafonné", meter.value == 10)
	SettingsManager.set_audio_volume(&"Master", initial)
	controller.focus_row(1)
	await _wait(1)
	_check("N03 : rangée 2 focusée",
		tree.root.gui_get_focus_owner() == _content(screen).get_node("Scroll/BodyMargin/Body/AudioRows/MusicRow/MusicMeter"))
	var language := _content(screen).get_node("Scroll/BodyMargin/Body/InterfaceRows/LanguageRow/Language") as OptionCycler
	controller.focus_row(3)
	await _wait(1)
	_check("N03 : la manette atteint le sélecteur de langue",
		tree.root.gui_get_focus_owner() == language)
	_check("N03 : description accessible de la langue", not language.accessibility_description.is_empty())
	_check("N03 : description accessible du volume", not meter.accessibility_description.is_empty())
	screen.queue_free()
	await _wait(2)


func _test_binding_swap() -> void:
	InputMap.load_from_project_settings()
	MenuInput.ensure_defaults()
	var attack_events := InputMap.action_get_events(&"attack")
	var jump_events := InputMap.action_get_events(&"jump")
	_check("bindings jump/attack présents",
		not attack_events.is_empty() and not jump_events.is_empty())
	if attack_events.is_empty() or jump_events.is_empty():
		return
	var old_attack: InputEvent = attack_events[0]
	var jump_event: InputEvent = jump_events[0]
	var result := InputBindingRegistry.rebind_with_swap(&"attack", 0, jump_event)
	var success: bool = result[&"ok"]
	var swapped: StringName = result[&"swapped"]
	_check("conflit de binding échangé", success and swapped == &"jump")
	var jump_has_old_attack := false
	for event in InputMap.action_get_events(&"jump"):
		if event.is_match(old_attack):
			jump_has_old_attack = true
	_check("ancienne touche transférée à jump", jump_has_old_attack)
	InputMap.load_from_project_settings()
	MenuInput.ensure_defaults()


func _test_binding_capture_switch() -> void:
	var list := (load("res://scenes/ui/components/binding_list.tscn") as PackedScene).instantiate() as BindingList
	tree.root.add_child(list)
	await _wait(2)
	list.setup(InputBindingRegistry.GAMEPLAY_ACTIONS, BindingList.GAMEPLAY_GROUPS)
	await _wait(1)
	var first := list._binding_buttons[0]
	var second := list._binding_buttons[1]
	first.pressed.emit()
	second.pressed.emit()
	_check("capture unique : le dernier bouton écoute",
		list._capturing and list._capture_button == second)
	_check("capture unique : ancien libellé restauré", not first.text.begins_with("LISTENING"))
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.physical_keycode = KEY_ESCAPE
	cancel.pressed = true
	list._input(cancel)
	_check("capture annulée par Échap", not list._capturing)
	list._binding_buttons[0].pressed.emit()
	list._binding_buttons[0].focus_exited.emit()
	_check("capture annulée par perte de focus", not list._capturing)
	list._binding_buttons[0].pressed.emit()
	list._on_controller_disconnected()
	_check("capture annulée par déconnexion", not list._capturing)
	list.queue_free()
	await _wait(2)


func _test_physical_key_binding() -> void:
	var with_physical := InputEventKey.new()
	with_physical.keycode = KEY_A
	with_physical.physical_keycode = KEY_Q
	var layout_label := 0
	var expected := OS.get_keycode_string(KEY_Q)
	if DisplayServer.get_name() != "headless":
		layout_label = DisplayServer.keyboard_get_label_from_physical(KEY_Q)
		expected = OS.get_keycode_string(layout_label if layout_label != 0 else KEY_Q)
	_check("libellé de touche physique selon la disposition",
		InputBindingRegistry.event_label(with_physical) == expected)
	var logical := InputEventKey.new()
	logical.keycode = KEY_A
	_check("libellé de touche logique", InputBindingRegistry.event_label(logical) == "A")
	var list := (load("res://scenes/ui/components/binding_list.tscn") as PackedScene).instantiate() as BindingList
	tree.root.add_child(list)
	await _wait(2)
	list.setup(InputBindingRegistry.GAMEPLAY_ACTIONS, BindingList.GAMEPLAY_GROUPS)
	await _wait(1)
	var button := list._binding_buttons[0]
	var action: StringName = button.get_meta(&"action")
	button.pressed.emit()
	var captured := InputEventKey.new()
	captured.keycode = KEY_A
	captured.physical_keycode = KEY_BACKSLASH
	captured.pressed = true
	list._input(captured)
	var stored := InputMap.action_get_events(action)[0] as InputEventKey
	_check("capture normalisée en touche physique",
		stored != null and stored.physical_keycode == KEY_BACKSLASH
		and stored.keycode == 0 and stored.key_label == 0)
	InputMap.load_from_project_settings()
	MenuInput.ensure_defaults()
	list.queue_free()
	await _wait(2)


func _test_binding_dirty() -> void:
	var router := UIRouter
	var screen := router.push_screen(&"N06")
	await _wait(2)
	_check("N06 poussé", screen != null)
	if screen == null:
		return
	var list := screen.get_node("%BindingList") as BindingList
	list.reset_bindings()
	await _wait(1)
	_check("état modifié signalé", list.is_dirty() and screen.has_unsaved_changes())
	router.pop_screen()
	await _wait(2)
	var modal := router.confirm_modal()
	_check("sortie modifiée confirmée", modal != null and modal.visible)
	if modal == null:
		router.clear_stack()
		return
	modal.cancel_button().pressed.emit()
	await _wait(2)
	_check("annulation conserve N06", router.has_screen(&"N06"))
	router.pop_screen()
	await _wait(2)
	router.confirm_modal().confirm_button().pressed.emit()
	await _wait(2)
	_check("confirmation ferme N06", not router.has_screen(&"N06"))


func _test_localization() -> void:
	var previous := TranslationServer.get_locale()
	TranslationServer.set_locale("fr")
	_check("traduction FR disponible", tr("CONTINUE") == "CONTINUER")
	TranslationServer.set_locale("en")
	_check("traduction EN disponible", tr("CONTINUE") == "CONTINUE")
	TranslationServer.set_locale(previous)


func _test_ui_scale_isolation() -> void:
	var previous_size: Vector2i = tree.root.size
	var previous_scale: float = SettingsManager.ui_scale
	tree.root.size = Vector2i(1280, 720)
	SettingsManager.set_ui_scale(1.0)
	await _wait(2)
	var world := Node2D.new()
	world.position = Vector2(320, 180)
	tree.root.add_child(world)
	await _wait(1)
	var world_before := world.get_global_transform_with_canvas()
	var scene := load("res://scenes/ui/screens/main_menu.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(2)
	screen.focus_first()
	await _wait(1)
	var focused := tree.root.gui_get_focus_owner()
	_check("UI scale : le monde n'est pas mis à l'échelle",
		is_equal_approx(tree.root.content_scale_factor, 1.0))
	_check("UI scale : 100 % occupe la zone logique",
		screen.scale.is_equal_approx(Vector2.ONE)
		and screen.size.is_equal_approx(Vector2(1280, 720))
		and UiLayout.level(tree) == UiLayout.LEVEL_REGULAR)
	SettingsManager.set_ui_scale(2.0)
	await _wait(3)
	_check("UI scale : 200 % isole le viewport du monde",
		is_equal_approx(tree.root.content_scale_factor, 1.0)
		and world.get_global_transform_with_canvas().is_equal_approx(world_before))
	_check("UI scale : surface à 640×360 logiques",
		screen.scale.is_equal_approx(Vector2(2, 2))
		and screen.size.is_equal_approx(Vector2(640, 360))
		and UiLayout.level(tree) == UiLayout.LEVEL_TIGHT)
	var panel := screen.get_node("Frame/SafeMargin/Center/Panel") as Control
	_check("UI scale : le panneau tient dans la zone logique",
		panel.size.x <= screen.size.x + 0.5 and panel.size.y <= screen.size.y + 0.5)
	_check("UI scale : le focus survit au changement d'échelle",
		focused != null and tree.root.gui_get_focus_owner() == focused)
	screen.queue_free()
	world.queue_free()
	SettingsManager.set_ui_scale(previous_scale)
	tree.root.size = previous_size
	await _wait(2)


func _test_resolutions() -> void:
	var previous_size: Vector2i = tree.root.size
	var previous_scale: float = SettingsManager.ui_scale
	var paths := [
		"res://scenes/ui/screens/main_menu.tscn",
		"res://scenes/ui/screens/pause_menu.tscn",
		"res://scenes/ui/screens/settings_menu.tscn",
		"res://scenes/ui/screens/video_settings.tscn",
		"res://scenes/ui/screens/level_select.tscn",
		"res://scenes/ui/screens/keybindings_menu.tscn",
	]
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 1024),
			Vector2i(1920, 1080), Vector2i(800, 600)]:
		tree.root.size = resolution
		for factor: float in [1.0, 2.0]:
			SettingsManager.set_ui_scale(factor)
			await _wait(2)
			var visible := UiLayout.logical_size(tree)
			for path: String in paths:
				var screen := (load(path) as PackedScene).instantiate() as MenuScreen
				tree.root.add_child(screen)
				await _wait(2)
				var panel := screen.get_node("Frame/SafeMargin/Center/Panel") as Control
				_check("%s tient en %s x%.2f" % [path.get_file(), str(resolution), factor],
					panel.size.x <= visible.x + 0.5 and panel.size.y <= visible.y + 0.5
					and is_equal_approx(tree.root.content_scale_factor, 1.0))
				screen.queue_free()
				await _wait(1)
	SettingsManager.set_ui_scale(previous_scale)
	tree.root.size = previous_size
	await _wait(2)


func _test_menu_envelopes() -> void:
	var previous_size: Vector2i = tree.root.size
	var previous_scale: float = SettingsManager.ui_scale
	var configs: Array = [
		[Vector2i(1280, 720), 1.0],
		[Vector2i(1280, 720), 1.5],
		[Vector2i(1280, 720), 2.0],
		[Vector2i(800, 600), 1.0],
	]
	var paths := [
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
	for config: Array in configs:
		var resolution: Vector2i = config[0]
		var factor: float = config[1]
		tree.root.size = resolution
		SettingsManager.set_ui_scale(factor)
		await _wait(2)
		var logical := UiLayout.logical_size(tree)
		var margin := UiLayout.page_margin(tree)
		var label := "%s x%.2f" % [str(resolution), factor]
		for path: String in paths:
			var screen := (load(path) as PackedScene).instantiate() as MenuScreen
			tree.root.add_child(screen)
			await _wait(2)
			var panel := screen.get_node("Frame/SafeMargin/Center/Panel") as Control
			var panel_rect := panel.get_global_rect()
			var file: String = path.get_file()
			_check("Enveloppe %s %s : panneau dans la marge" % [file, label],
				panel.size.x <= logical.x - margin * 2.0 + 1.0
				and panel.size.y <= logical.y - margin * 2.0 + 1.0
				and panel.get_combined_minimum_size().x <= panel.size.x + 1.0
				and panel.get_combined_minimum_size().y <= panel.size.y + 1.0)
			var header := screen.find_child("Header", true, false) as MenuHeader
			if header != null:
				var back := header.back_button()
				_check("Enveloppe %s %s : en-tête borné" % [file, label],
					_rect_contains(panel.get_global_rect(), back.get_global_rect()))
			var action_bar := screen.find_child("ActionBar", true, false) as MenuActionBar
			if action_bar != null:
				_check("Enveloppe %s %s : barre d'actions bornée" % [file, label],
					_rect_contains(panel.get_global_rect(),
						action_bar.secondary_button().get_global_rect())
					and _rect_contains(panel.get_global_rect(),
						action_bar.primary_button().get_global_rect()))
			var footer := screen.find_child("Footer", true, false) as MenuFooter
			if footer != null:
				_check("Enveloppe %s %s : pied de page borné" % [file, label],
					_rect_contains(panel.get_global_rect(), footer.get_global_rect()))
			_check("Enveloppe %s %s : aucun débordement" % [file, label],
				not _screen_overflows(screen, panel))
			if file == "title_screen.tscn":
				var scroll := _content(screen).get_node_or_null("Scroll") as ScrollContainer
				_check("N00 %s : contenu défilable" % label,
					scroll != null and _content(screen).has_node("Scroll/Body/Start"))
				var title := _content(screen).get_node(
					"Scroll/Body/TitleBlock/Title") as Label
				var expected_size := UiTokens.FONT_DISPLAY_XL
				if UiLayout.level(tree) == UiLayout.LEVEL_COMPACT:
					expected_size = 48
				elif UiLayout.level(tree) == UiLayout.LEVEL_TIGHT:
					expected_size = 36
				_check("N00 %s : titre adapté" % label,
					title.get_theme_font_size(&"font_size") == expected_size)
			elif file == "level_select.tscn":
				var grid := _content(screen).get_node(
					"BodyScroll/BodyMargin/BodyGrid") as GridContainer
				var details := _content(screen).get_node(
					"BodyScroll/BodyMargin/BodyGrid/Details") as Control
				var body_scroll := _content(screen).get_node("BodyScroll") as Control
				var compact := UiLayout.level(tree) != UiLayout.LEVEL_REGULAR
				var details_rect := details.get_global_rect()
				_check("N05 %s : grille et détail adaptatifs" % label,
					grid.columns == (1 if compact else 2)
					and _rect_contains(panel_rect, body_scroll.get_global_rect())
					and details_rect.position.x >= panel_rect.position.x - 1.0
					and details_rect.end.x <= panel_rect.end.x + 1.0)
			elif file == "credits.tscn":
				var body := _content(screen).get_node("Scroll/BodyMargin/Body") as Control
				var credits_scroll := _content(screen).get_node("Scroll") as Control
				var overflowed := false
				for row in body.get_children():
					for cell in row.get_children():
						var cell_rect := (cell as Control).get_global_rect()
						if cell_rect.position.x < panel_rect.position.x - 1.0 \
								or cell_rect.end.x > panel_rect.end.x + 1.0:
							overflowed = true
				_check("N11 %s : lignes de crédits bornées" % label,
					not overflowed
					and _rect_contains(panel_rect, credits_scroll.get_global_rect()))
			screen.queue_free()
			await _wait(1)
	# Focus conservé et ramené visible après changement de taille.
	tree.root.size = Vector2i(1280, 720)
	SettingsManager.set_ui_scale(1.0)
	var settings_scene := load("res://scenes/ui/screens/settings_menu.tscn") as PackedScene
	var settings := settings_scene.instantiate() as MenuScreen
	tree.root.add_child(settings)
	await _wait(2)
	var target := _content(settings).get_node(
		"Scroll/BodyMargin/Body/NavRows/MenuControlsButton") as Control
	target.grab_focus()
	await _wait(2)
	tree.root.size = Vector2i(800, 600)
	SettingsManager.set_ui_scale(2.0)
	await _wait(4)
	var scroll := _content(settings).get_node("Scroll") as ScrollContainer
	_check("Enveloppe : focus conservé et visible après redimensionnement",
		tree.root.gui_get_focus_owner() == target
		and scroll.get_global_rect().intersects(target.get_global_rect()))
	settings.queue_free()
	SettingsManager.set_ui_scale(previous_scale)
	tree.root.size = previous_size
	await _wait(2)


func _test_dense_forms() -> void:
	var previous_size: Vector2i = tree.root.size
	var previous_scale: float = SettingsManager.ui_scale
	var configs: Array = [
		[Vector2i(1280, 720), 1.0],
		[Vector2i(1280, 720), 1.5],
		[Vector2i(1280, 720), 2.0],
	]
	var paths := [
		"res://scenes/ui/screens/settings_menu.tscn",
		"res://scenes/ui/screens/video_settings.tscn",
		"res://scenes/ui/screens/keybindings_menu.tscn",
		"res://scenes/ui/screens/menu_controls.tscn",
	]
	var settings_rows := ["MasterRow", "LanguageRow", "UiScaleRow", "CameraRow"]
	var video_rows := ["ResolutionRow", "DisplayModeRow", "FpsRow", "VSync"]
	for config: Array in configs:
		var resolution: Vector2i = config[0]
		var factor: float = config[1]
		tree.root.size = resolution
		SettingsManager.set_ui_scale(factor)
		await _wait(2)
		var compact := UiLayout.level(tree) != UiLayout.LEVEL_REGULAR
		var label := "%s x%.2f (%s)" % [str(resolution), factor, str(UiLayout.level(tree))]
		for path: String in paths:
			var screen := (load(path) as PackedScene).instantiate() as MenuScreen
			tree.root.add_child(screen)
			await _wait(3)
			var panel := screen.get_node("Frame/SafeMargin/Center/Panel") as Control
			var file := path.get_file()
			_check("Formulaires %s %s : aucun débordement" % [file, label],
				not _screen_overflows(screen, panel))
			_check("Formulaires %s %s : cibles >= 44 px" % [file, label],
				not _has_small_targets(screen, panel))
			var row_names: Array = []
			if file == "settings_menu.tscn":
				row_names = settings_rows
			elif file == "video_settings.tscn":
				row_names = video_rows
			for row_name: String in row_names:
				var row := screen.find_child(row_name, true, false) as BoxContainer
				_check("Formulaires %s %s : %s %s" % [
					file, label, row_name, "empilée" if compact else "en ligne"],
					row != null and row.vertical == compact)
				if row != null and row.get_child_count() >= 2:
					var first := row.get_child(0) as Control
					var last := row.get_child(row.get_child_count() - 1) as Control
					var ordered := (
						first.get_global_rect().end.y <= last.get_global_rect().position.y + 1.0
						if compact else
						first.get_global_rect().end.x <= last.get_global_rect().position.x + 1.0)
					_check("Formulaires %s %s : %s %s" % [
						file, label, row_name,
						"label au-dessus" if compact else "label à gauche"], ordered)
			if file in ["keybindings_menu.tscn", "menu_controls.tscn"]:
				var list := screen.get_node("%BindingList") as BindingList
				var adapted := not list._row_boxes.is_empty()
				for row in list._row_boxes:
					if row.vertical != compact:
						adapted = false
				_check("Formulaires %s %s : BindingList adaptative" % [file, label],
					adapted and list._column_header.visible == not compact)
			screen.queue_free()
			await _wait(1)
	tree.root.size = Vector2i(1280, 720)
	SettingsManager.set_ui_scale(1.0)
	await _wait(2)
	var segmented := (load("res://scenes/ui/components/segmented_group.tscn")
		as PackedScene).instantiate() as SegmentedGroup
	segmented.options = PackedStringArray([
		"WINDOWED", "BORDERLESS", "FULLSCREEN", "EXCLUSIVE"])
	tree.root.add_child(segmented)
	await _wait(2)
	segmented.size = Vector2(200, 44)
	await _wait(2)
	var lines: Array[float] = []
	var clipped := false
	for child in segmented.get_children():
		var button := child as Button
		if button == null:
			continue
		if button.clip_text or button.size.x + 0.5 < button.get_combined_minimum_size().x:
			clipped = true
		if not lines.has(button.position.y):
			lines.append(button.position.y)
	_check("SegmentedGroup : multi-ligne sans clip",
		lines.size() >= 2 and not clipped and segmented.size.y > 44.0)
	segmented.queue_free()
	SettingsManager.set_ui_scale(previous_scale)
	tree.root.size = previous_size
	await _wait(2)


func _test_combat_hud_layout() -> void:
	var sizes: Array[Vector2] = [
		Vector2(1280, 720),
		Vector2(1280, 1024),
		Vector2(1920, 1080),
		Vector2(853.3333, 480),
		Vector2(800, 600),
		Vector2(640, 360),
		Vector2(400, 300),
	]
	for surface_size: Vector2 in sizes:
		var bounds := CombatHudLayout.new(surface_size)
		var label := "%.0fx%.0f" % [surface_size.x, surface_size.y]
		var surface := Rect2(Vector2.ZERO, surface_size).grow(0.5)
		_check("HUD %s : cartes dans la surface et disjointes" % label,
			_rect_contains(surface, bounds.left_card)
			and _rect_contains(surface, bounds.right_card)
			and bounds.left_card.end.x <= bounds.right_card.position.x + 0.01)
		var metrics := bounds.card_metrics(bounds.left_card)
		var right_metrics := bounds.card_metrics(bounds.right_card)
		_check("HUD %s : informations critiques conservées" % label,
			metrics.segments.size.x > 0.0 and metrics.segments.size.y > 0.0
			and _rect_contains(bounds.left_card, metrics.segments)
			and _rect_contains(bounds.right_card, right_metrics.segments)
			and bounds.critical.size.x > 0.0 and bounds.critical.size.y > 0.0
			and _rect_contains(surface, bounds.critical))
		var previous_end := -1.0
		var segments_ok := true
		for index in 10:
			var segment := CombatHudLayout.segment_rect(
				metrics.segments, metrics.segment_gap, index)
			if (segment.size.x <= 0.0
					or segment.position.x <= previous_end
					or not _rect_contains(metrics.segments.grow(0.01), segment)):
				segments_ok = false
			previous_end = segment.end.x
		_check("HUD %s : dix segments dans la barre" % label, segments_ok)
		var slots: Array[Rect2] = []
		if bounds.show_center_hint:
			slots.append(bounds.center_hint)
		if bounds.show_dodge:
			slots.append(bounds.dodge)
		slots.append(bounds.critical)
		if bounds.show_combo:
			slots.append(bounds.combo)
		if bounds.show_style:
			slots.append(bounds.style)
		if bounds.show_finish:
			slots.append(bounds.finish)
		if bounds.show_help:
			slots.append(bounds.help)
		slots.append(bounds.fps)
		var overlap := false
		for i in slots.size():
			if not _rect_contains(surface, slots[i]):
				overlap = true
			if slots[i].intersects(bounds.left_card) \
					or slots[i].intersects(bounds.right_card):
				overlap = true
			for j in range(i + 1, slots.size()):
				if slots[i].intersects(slots[j]):
					overlap = true
		_check("HUD %s : indices sans chevauchement" % label, not overlap)
		_check("HUD %s : retour visuel borné" % label,
			_rect_contains(surface, bounds.perfect)
			and not bounds.perfect.intersects(bounds.left_card)
			and not bounds.perfect.intersects(bounds.right_card))
		_check("HUD %s : zone des chiffres de dégâts" % label,
			bounds.damage_min.x < bounds.damage_max.x
			and bounds.damage_min.y < bounds.damage_max.y
			and _rect_contains(surface, Rect2(bounds.damage_min, Vector2.ZERO))
			and _rect_contains(surface, Rect2(bounds.damage_max, Vector2.ZERO)))

	var regular := CombatHudLayout.new(Vector2(1280, 720))
	_check("HUD régulier : toutes les zones visibles",
		regular.show_center_hint and regular.show_sector and regular.show_dodge
		and regular.show_combo and regular.show_style and regular.show_finish
		and regular.show_help)
	var compact := CombatHudLayout.new(Vector2(853.3333, 480))
	_check("HUD compact : secteur et aide masqués, centre conservé",
		not compact.show_sector and compact.show_center_hint
		and compact.show_dodge and not compact.show_help)
	var narrow_compact := CombatHudLayout.new(Vector2(800, 600))
	_check("HUD compact étroit : esquive masquée",
		not narrow_compact.show_sector and not narrow_compact.show_dodge
		and narrow_compact.show_center_hint)
	var tight := CombatHudLayout.new(Vector2(640, 360))
	_check("HUD serré : centre et aide secondaires masqués",
		not tight.show_sector and not tight.show_center_hint
		and not tight.show_dodge and not tight.show_help)
	var tiny := CombatHudLayout.new(Vector2(400, 300))
	_check("HUD très étroit : cartes réduites et finition masquée",
		tiny.narrow_cards and not tiny.show_finish
		and tiny.show_style and not tiny.show_help)

	var display := CombatDisplay.new()
	display.size = Vector2(1280, 720)
	display.model().sector = "level_01"
	display.model().sector_time = 4.0
	display.model().help_time = 2.0
	display.model().pause_hint = "[E] PAUSE"
	_check("HUD : secteur affiché avec la place disponible",
		"SEC. 01" in display._center_hint())
	display.size = Vector2(640, 360)
	_check("HUD : secteur retiré quand la largeur manque",
		display._center_hint() == "[E] PAUSE")
	_check("HUD : géométrie du display synchronisée",
		display.layout().level == UiLayout.LEVEL_TIGHT
		and display.layout().left_card.end.x <= display.layout().right_card.position.x)
	display.free()


func _test_modals_responsive() -> void:
	var previous_size: Vector2i = tree.root.size
	var previous_scale: float = SettingsManager.ui_scale
	var configs: Array = [
		[Vector2i(1280, 720), 1.0],
		[Vector2i(1280, 720), 1.5],
		[Vector2i(1280, 720), 2.0],
		[Vector2i(800, 600), 2.0],
	]
	var portrait_widths: Dictionary[StringName, float] = {
		UiLayout.LEVEL_REGULAR: 168.0,
		UiLayout.LEVEL_COMPACT: 128.0,
		UiLayout.LEVEL_TIGHT: 96.0,
	}
	var long_title := "QUIT TO DESKTOP AND LOSE ALL UNSAVED PROGRESS WITH A VERY LONG TITLE"
	var long_message := "Unsaved progress will be lost. ".repeat(40)
	var long_line := "Dodge just before impact to slow down time. ".repeat(40)
	var long_tip := "Dodge just before impact to slow down time. ".repeat(30)
	var long_toast := ("SETTINGS SAVED WITH A VERY LONG MESSAGE THAT SHOULD WRAP "
		+ "ACROSS SEVERAL LINES ").repeat(15)
	var portrait := load("res://assets/images/ui/bg_video_hd.png") as Texture2D
	for config: Array in configs:
		var resolution: Vector2i = config[0]
		var factor: float = config[1]
		tree.root.size = resolution
		SettingsManager.set_ui_scale(factor)
		await _wait(2)
		var level := UiLayout.level(tree)
		var available := UiLayout.content_size(tree)
		var label := "%s x%.2f (%s)" % [str(resolution), factor, str(level)]

		var confirm_prev := Button.new()
		confirm_prev.text = "PREV"
		tree.root.add_child(confirm_prev)
		await _wait(1)
		confirm_prev.grab_focus()
		var modal := (load("res://scenes/ui/modals/confirm_modal.tscn")
			as PackedScene).instantiate() as ConfirmModal
		tree.root.add_child(modal)
		await _wait(2)
		modal.open(long_title, long_message)
		await _wait(3)
		var modal_panel := modal.get_node("Center/Panel") as Control
		var modal_scroll := modal.get_node("Center/Panel/VBox/BodyScroll") as ScrollContainer
		_check("Modale confirmation %s : bornée" % label,
			_modal_fits(modal, modal_panel, available))
		_check("Modale confirmation %s : corps défilable" % label,
			modal_scroll.get_v_scroll_bar().max_value > modal_scroll.size.y + 1.0)
		_check("Modale confirmation %s : actions accessibles et focus initial" % label,
			_modal_contains(modal_panel, modal.cancel_button())
			and _modal_contains(modal_panel, modal.confirm_button())
			and tree.root.gui_get_focus_owner() == modal.cancel_button())
		modal.close()
		await _wait(1)
		_check("Modale confirmation %s : focus restauré" % label,
			tree.root.gui_get_focus_owner() == confirm_prev)
		modal.queue_free()
		confirm_prev.queue_free()
		await _wait(1)

		var dialogue_prev := Button.new()
		dialogue_prev.text = "BEFORE"
		tree.root.add_child(dialogue_prev)
		await _wait(1)
		dialogue_prev.grab_focus()
		var dialogue := (load("res://scenes/ui/modals/dialogue_box.tscn")
			as PackedScene).instantiate() as Dialogue
		tree.root.add_child(dialogue)
		await _wait(1)
		dialogue.open("MANTISZERO SYSTEM ANNOUNCEMENT",
			PackedStringArray([long_line]), portrait)
		await _wait(3)
		var dialogue_panel := dialogue.get_node("SafeMargin/Layout/Center/Panel") as Control
		var dialogue_portrait := dialogue.get_node("%Portrait") as Control
		var dialogue_scroll := dialogue.get_node(
			"SafeMargin/Layout/Center/Panel/Row/Margin/Column/LineScroll") as ScrollContainer
		var dialogue_continue := dialogue.get_node("%Continue") as Button
		var expected_portrait: float = portrait_widths[level]
		_check("Modale dialogue %s : bornée et portrait adaptatif" % label,
			_modal_fits(dialogue, dialogue_panel, available)
			and dialogue_portrait.visible
			and is_equal_approx(dialogue_portrait.custom_minimum_size.x,
				expected_portrait))
		_check("Modale dialogue %s : réplique défilable et action accessible" % label,
			dialogue_scroll.get_v_scroll_bar().max_value > dialogue_scroll.size.y + 1.0
			and _modal_contains(dialogue_panel, dialogue_continue)
			and tree.root.gui_get_focus_owner() == dialogue_continue)
		dialogue._advance()
		await _wait(1)
		_check("Modale dialogue %s : focus restauré et fermeture" % label,
			tree.root.gui_get_focus_owner() == dialogue_prev and not dialogue.visible)
		dialogue.queue_free()
		dialogue_prev.queue_free()
		await _wait(1)

		var loading := (load("res://scenes/ui/modals/loading_screen.tscn")
			as PackedScene).instantiate() as LoadingScreen
		tree.root.add_child(loading)
		await _wait(1)
		var code_label := loading.get_node("%Code") as Label
		code_label.text = ("N05 // SECTOR // VERY LONG CODE LINE THAT SHOULD WRAP "
			+ "ACROSS MULTIPLE LINES IN TIGHT VIEW")
		var title_label := loading.get_node("%Title") as Label
		title_label.text = "NORTH VIADUCT LONG TITLE THAT WRAPS ACROSS LINES"
		var tip_label := loading.get_node("%Tip") as Label
		tip_label.text = long_tip
		loading._set_progress(0.6)
		await _wait(3)
		var loading_scroll := loading.get_node("SafeMargin/Center/Scroll") as ScrollContainer
		var expected_title := 40
		if level == UiLayout.LEVEL_COMPACT:
			expected_title = 32
		elif level == UiLayout.LEVEL_TIGHT:
			expected_title = 28
		_check("Modale chargement %s : bornée et défilable" % label,
			_modal_fits(loading, loading_scroll, available)
			and loading_scroll.get_v_scroll_bar().max_value > loading_scroll.size.y + 1.0
			and title_label.get_theme_font_size(&"font_size") == expected_title)
		loading.queue_free()
		await _wait(1)

		var toast_prev := Button.new()
		toast_prev.text = "FOCUS"
		tree.root.add_child(toast_prev)
		await _wait(1)
		toast_prev.grab_focus()
		var toast := (load("res://scenes/ui/modals/toast_banner.tscn")
			as PackedScene).instantiate() as ToastBanner
		tree.root.add_child(toast)
		await _wait(1)
		toast.show_message(long_toast)
		await _wait(3)
		var toast_panel := toast.get_node("SafeMargin/Row/Panel") as Control
		var toast_scroll := toast.get_node("SafeMargin/Row/Panel/Scroll") as ScrollContainer
		_check("Modale toast %s : borné, défilable, sans voler le focus" % label,
			_modal_fits(toast, toast_panel, available)
			and toast_scroll.get_v_scroll_bar().max_value > toast_scroll.size.y + 1.0
			and tree.root.gui_get_focus_owner() == toast_prev)
		toast.queue_free()
		toast_prev.queue_free()
		await _wait(1)

	tree.root.size = Vector2i(1280, 720)
	SettingsManager.set_ui_scale(1.0)
	await _wait(2)
	var focus_prev := Button.new()
	focus_prev.text = "RETURN"
	tree.root.add_child(focus_prev)
	await _wait(1)
	focus_prev.grab_focus()
	var resize_modal := (load("res://scenes/ui/modals/confirm_modal.tscn")
		as PackedScene).instantiate() as ConfirmModal
	tree.root.add_child(resize_modal)
	await _wait(2)
	resize_modal.open(long_title, long_message)
	await _wait(3)
	var confirm_focus := tree.root.gui_get_focus_owner()
	tree.root.size = Vector2i(800, 600)
	SettingsManager.set_ui_scale(2.0)
	await _wait(4)
	var resized_panel := resize_modal.get_node("Center/Panel") as Control
	_check("Modale confirmation : focus conservé au redimensionnement",
		tree.root.gui_get_focus_owner() == confirm_focus
		and confirm_focus == resize_modal.cancel_button()
		and _modal_fits(resize_modal, resized_panel, UiLayout.content_size(tree))
		and _modal_contains(resized_panel, resize_modal.cancel_button()))
	resize_modal.close()
	await _wait(1)
	_check("Modale confirmation : focus rendu au retour",
		tree.root.gui_get_focus_owner() == focus_prev)
	resize_modal.queue_free()
	await _wait(1)

	tree.root.size = Vector2i(1280, 720)
	SettingsManager.set_ui_scale(1.0)
	await _wait(2)
	focus_prev.grab_focus()
	var resize_dialogue := (load("res://scenes/ui/modals/dialogue_box.tscn")
		as PackedScene).instantiate() as Dialogue
	tree.root.add_child(resize_dialogue)
	await _wait(1)
	resize_dialogue.open("MANTISZERO", PackedStringArray([long_line]), portrait)
	await _wait(3)
	var dialogue_focus := tree.root.gui_get_focus_owner()
	tree.root.size = Vector2i(800, 600)
	SettingsManager.set_ui_scale(2.0)
	await _wait(4)
	var resized_dialogue := resize_dialogue.get_node("SafeMargin/Layout/Center/Panel") as Control
	var resized_portrait := resize_dialogue.get_node("%Portrait") as Control
	var resized_continue := resize_dialogue.get_node("%Continue") as Button
	_check("Modale dialogue : focus conservé et portrait réduit au redimensionnement",
		tree.root.gui_get_focus_owner() == dialogue_focus
		and dialogue_focus == resized_continue
		and _modal_fits(resize_dialogue, resized_dialogue,
			UiLayout.content_size(tree))
		and is_equal_approx(resized_portrait.custom_minimum_size.x, 128.0)
		and _modal_contains(resized_dialogue, resized_continue))
	resize_dialogue._advance()
	await _wait(1)
	_check("Modale dialogue : focus rendu au retour",
		tree.root.gui_get_focus_owner() == focus_prev and not resize_dialogue.visible)
	resize_dialogue.queue_free()
	await _wait(1)

	tree.root.size = Vector2i(1280, 720)
	SettingsManager.set_ui_scale(1.0)
	await _wait(2)
	focus_prev.grab_focus()
	var resize_toast := (load("res://scenes/ui/modals/toast_banner.tscn")
		as PackedScene).instantiate() as ToastBanner
	tree.root.add_child(resize_toast)
	await _wait(1)
	resize_toast.show_message(long_toast)
	await _wait(3)
	tree.root.size = Vector2i(800, 600)
	SettingsManager.set_ui_scale(2.0)
	await _wait(4)
	var resized_toast := resize_toast.get_node("SafeMargin/Row/Panel") as Control
	_check("Modale toast : borné au redimensionnement sans voler le focus",
		_modal_fits(resize_toast, resized_toast, UiLayout.content_size(tree))
		and tree.root.gui_get_focus_owner() == focus_prev)
	resize_toast.queue_free()
	focus_prev.queue_free()
	SettingsManager.set_ui_scale(previous_scale)
	tree.root.size = previous_size
	await _wait(2)


func _modal_fits(surface: Control, panel: Control, available: Vector2) -> bool:
	return (
		surface.get_global_rect().grow(2.0).encloses(panel.get_global_rect())
		and panel.size.x <= available.x + 1.0
		and panel.size.y <= available.y + 1.0)


func _modal_contains(panel: Control, control: Control) -> bool:
	return panel.get_global_rect().grow(2.0).encloses(control.get_global_rect())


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
		if interactive and control.get_combined_minimum_size().y < UiTokens.MIN_TARGET_HEIGHT - 0.5:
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


func _test_translation_keys() -> void:
	var regex := RegEx.new()
	var _compiled := regex.compile("tr\\(\"([^\"]+)\"\\)")
	var keys: Dictionary[String, bool] = {}
	_collect_tr_keys("res://scripts", regex, keys)
	var known: Dictionary[String, bool] = {}
	var file := FileAccess.open("res://localization/ui.csv", FileAccess.READ)
	_check("CSV de traduction lisible", file != null)
	if file == null:
		return
	var header := file.get_csv_line()
	_check("CSV de traduction : colonnes keys/en/fr",
		header.size() == 3 and header[0] == "keys" and header[1] == "en" and header[2] == "fr")
	var malformed := 0
	var incomplete := 0
	var duplicates := 0
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		if row.size() != 3:
			malformed += 1
			continue
		if row[0].is_empty() or row[1].is_empty() or row[2].is_empty():
			incomplete += 1
		if known.has(row[0]):
			duplicates += 1
		known[row[0]] = true
	_check("CSV de traduction : lignes complètes (%d clés)" % known.size(),
		malformed == 0 and incomplete == 0 and duplicates == 0)
	var missing: Array[String] = []
	for key: String in keys:
		if not known.has(key):
			missing.append(key)
	_check("clés tr() littérales présentes au CSV (%d)" % keys.size(), missing.is_empty())
	var missing_labels: Array[String] = []
	for action: StringName in InputBindingRegistry.REMAPPABLE_ACTIONS:
		var label := InputBindingRegistry.action_label(action)
		if not known.has(label):
			missing_labels.append(label)
	_check("libellés d'actions générés présents au CSV", missing_labels.is_empty())
	var missing_levels: Array[String] = []
	var catalog := load("res://data/levels/catalog.tres") as LevelCatalog
	if catalog != null:
		for level_id: String in catalog.levels:
			var level: LevelData = catalog.levels[level_id]
			if level == null:
				continue
			for text: String in [level.display_name, level.description]:
				if not text.is_empty() and not known.has(text):
					missing_levels.append(text)
	_check("noms et descriptions de niveaux présents au CSV", missing_levels.is_empty())


func _collect_tr_keys(directory: String, regex: RegEx, keys: Dictionary[String, bool]) -> void:
	for file in DirAccess.get_files_at(directory):
		if file.get_extension() != "gd":
			continue
		var text := FileAccess.get_file_as_string(directory.path_join(file))
		for entry in regex.search_all(text):
			keys[entry.get_string(1)] = true
	for folder in DirAccess.get_directories_at(directory):
		_collect_tr_keys(directory.path_join(folder), regex, keys)


func _test_focus_looping() -> void:
	var previous: bool = SettingsManager.focus_loops
	var controller := MenuFocusController.new()
	tree.root.add_child(controller)
	var first := Button.new()
	var second := Button.new()
	tree.root.add_child(first)
	tree.root.add_child(second)
	controller.register_rows([MenuRow.for_button(first), MenuRow.for_button(second)])
	SettingsManager.focus_loops = false
	controller.refresh_neighbors()
	_check("focus sans bouclage aux extrémités",
		first.focus_neighbor_top == first.get_path_to(first)
		and second.focus_neighbor_bottom == second.get_path_to(second))
	SettingsManager.focus_loops = true
	controller.refresh_neighbors()
	_check("focus bouclé rétabli", first.focus_neighbor_top == first.get_path_to(second))
	SettingsManager.focus_loops = previous
	controller.queue_free()
	first.queue_free()
	second.queue_free()
	await _wait(1)


func _test_controller_navigation() -> void:
	var scene := load("res://scenes/ui/screens/settings_menu.tscn") as PackedScene
	var screen := scene.instantiate() as MenuScreen
	tree.root.add_child(screen)
	await _wait(2)
	screen.focus_first()
	await _wait(1)
	var first := tree.root.gui_get_focus_owner()
	var down := InputEventAction.new()
	down.action = &"ui_down"
	down.pressed = true
	Input.parse_input_event(down)
	await _wait(2)
	var second := tree.root.gui_get_focus_owner()
	_check("manette ui_down change de rangée", second != null and second != first)
	var meter := _content(screen).get_node("Scroll/BodyMargin/Body/AudioRows/MasterRow/MasterMeter") as BrutalMeter
	var initial: float = SettingsManager.master_volume
	meter.set_value(5, false)
	meter.grab_focus()
	await _wait(1)
	var value_before := meter.value
	var right := InputEventAction.new()
	right.action = &"ui_right"
	right.pressed = true
	Input.parse_input_event(right)
	await _wait(2)
	_check("manette ui_right ajuste la rangée",
		meter.value == value_before + 1 and tree.root.gui_get_focus_owner() == meter)
	SettingsManager.set_audio_volume(&"Master", initial)
	screen.queue_free()
	await _wait(2)


func _test_focus_skips_invalid() -> void:
	var controller := MenuFocusController.new()
	tree.root.add_child(controller)
	var first := Button.new()
	var blocked := Button.new()
	blocked.disabled = true
	var last := Button.new()
	tree.root.add_child(first)
	tree.root.add_child(blocked)
	tree.root.add_child(last)
	await _wait(1)
	controller.register_rows([
		MenuRow.for_button(first),
		MenuRow.for_button(blocked),
		MenuRow.for_button(last),
	])
	_check("rangée désactivée ignorée dans la chaîne",
		first.focus_neighbor_bottom == first.get_path_to(last))
	controller.focus_row(1)
	await _wait(1)
	_check("focus_row saute la rangée désactivée",
		tree.root.gui_get_focus_owner() == last)
	controller.queue_free()
	first.queue_free()
	blocked.queue_free()
	last.queue_free()
	await _wait(2)


func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _luminance(color: Color) -> float:
	return (0.2126 * _channel(color.r)
		+ 0.7152 * _channel(color.g)
		+ 0.0722 * _channel(color.b))


func _channel(value: float) -> float:
	if value <= 0.03928:
		return value / 12.92
	return pow((value + 0.055) / 1.055, 2.4)

func _test_dialogue() -> void:
	var box := (load("res://scenes/ui/modals/dialogue_box.tscn") as PackedScene).instantiate() as Dialogue
	tree.root.add_child(box)
	var prompts := InputPromptManager
	var button := box.get_node("%Continue") as Button
	var completed: Array[int] = [0]
	Signals.attach(box.finished, func() -> void: completed[0] += 1)
	box.open("MANTISZERO", PackedStringArray(["A", "B"]))
	_check("Dialogue : première ligne", box.visible and (box.get_node("%Line") as Label).text == "A" and button.has_focus())
	prompts._set_device(&"gamepad", "Test", &"playstation")
	_check("Dialogue : aide PlayStation", "[CROSS]" in button.text)
	prompts._set_device(&"keyboard", "", &"keyboard")
	button.pressed.emit()
	_check("Dialogue : deuxième ligne", (box.get_node("%Line") as Label).text == "B" and box.visible)
	button.pressed.emit()
	_check("Dialogue : une seule fin", completed[0] == 1 and not box.visible)
	box.queue_free()
	await _wait(1)
