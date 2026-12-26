class_name SettingsApplier
extends RefCounted

# Application des réglages aux sous-systèmes : audio, vidéo, langue et
# overrides d'entrées dans l'InputMap global.


static func apply_locale(language: String) -> void:
	TranslationServer.set_locale(language)


static func apply_audio(master: float, music: float, sfx: float) -> void:
	_set_bus_volume(&"Master", master)
	_set_bus_volume(&"Music", music)
	_set_bus_volume(&"SFX", sfx)


static func _set_bus_volume(bus_name: StringName, value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, value <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))


static func apply_video(host: Node, window_mode: int, resolution: Vector2i,
		vsync: bool, fps_limit: int, _ui_scale: float) -> void:
	match window_mode:
		SettingsSchema.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		SettingsSchema.WINDOW_MODE_BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	if DisplayServer.get_name() != "headless":
		host.get_window().size = resolution
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = fps_limit
	# L'échelle UI est appliquée aux surfaces CanvasLayer/UI, jamais au
	# viewport global : le monde et la caméra restent strictement inchangés.
	host.get_tree().root.content_scale_factor = 1.0


static func apply_input_overrides(config: ConfigFile,
		defaults: Dictionary[StringName, Array]) -> void:
	InputBindingRegistry.reset_from_project_settings()
	MenuInput.ensure_defaults()
	for action: StringName in InputBindingRegistry.REMAPPABLE_ACTIONS:
		defaults[action] = InputMap.action_get_events(action)
		if not config.has_section_key("input", action):
			continue
		var stored: Variant = config.get_value("input", action)
		if not stored is Array:
			continue
		var events: Array[InputEvent] = []
		for event: Variant in stored:
			if not is_valid_event(event):
				events.clear()
				break
			events.append(event)
		if not events.is_empty():
			InputBindingRegistry.apply_events(action, events)
	MenuInput.ensure_defaults()


static func is_valid_event(event: Variant) -> bool:
	if event is InputEventKey:
		return event.keycode != 0 or event.physical_keycode != 0
	if event is InputEventJoypadButton:
		return event.button_index >= 0 and event.button_index < JOY_BUTTON_MAX
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		return motion.axis >= 0 and motion.axis < JOY_AXIS_MAX and absf(motion.axis_value) > 0.0
	return event is InputEventMouseButton and event.button_index > 0


static func reset_bindings(actions: Array[StringName],
		defaults: Dictionary[StringName, Array]) -> void:
	for action in actions:
		if defaults.has(action):
			InputBindingRegistry.apply_events(action, defaults[action])
