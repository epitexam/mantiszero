class_name InputBindingRegistry
extends RefCounted

# Aide à la détection de conflits et à la manipulation des bindings.
# La persistance est assurée par SettingsManager : l'InputMap runtime
# n'est jamais sauvegardé par le moteur (doc Godot 4.8, Using InputEvent).
# Seul ce module écrit dans l'InputMap global ; les autres scripts passent
# par ses méthodes.

const GAMEPLAY_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down",
	&"jump", &"attack", &"heavy", &"guard", &"dodge", &"dash", &"pause",
]

const MENU_ACTIONS: Array[StringName] = [
	&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel",
]

const REMAPPABLE_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down",
	&"jump", &"attack", &"heavy", &"guard", &"dodge", &"dash", &"pause",
	&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel",
]

# Touches structurelles refusées au remapping : elles appartiennent à la
# navigation UI ou au panneau de debug (voir docs/ui_menus_debug_plan.md).
const RESERVED_KEYS := [
	KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_TAB,
	KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
	KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8,
	KEY_F9, KEY_F10, KEY_F11, KEY_F12,
]


static func reset_from_project_settings() -> void:
	InputMap.load_from_project_settings()


static func ensure_action(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


static func add_event(action: StringName, event: InputEvent) -> void:
	InputMap.action_add_event(action, event)


static func is_reserved(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		return key_event.physical_keycode in RESERVED_KEYS or key_event.keycode in RESERVED_KEYS
	return false


static func find_conflict(event: InputEvent, ignored_action: StringName) -> StringName:
	# Gameplay et navigation UI vivent dans des contextes différents : A peut
	# être à la fois "jump" en jeu et "ui_accept" dans les menus.
	var scope := MENU_ACTIONS if String(ignored_action).begins_with("ui_") else GAMEPLAY_ACTIONS
	for action in scope:
		if action == ignored_action:
			continue
		for existing in InputMap.action_get_events(action):
			if existing.is_match(event):
				return action
	return &""


static func action_label(action: StringName) -> String:
	return String(action).replace("_", " ").to_upper()


static func event_label(event: InputEvent) -> String:
	if event == null:
		return "—"
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.physical_keycode == 0:
			return OS.get_keycode_string(key_event.keycode)
		if DisplayServer.get_name() == "headless":
			return OS.get_keycode_string(key_event.physical_keycode)
		var label := DisplayServer.keyboard_get_label_from_physical(key_event.physical_keycode)
		return OS.get_keycode_string(label if label != 0 else key_event.physical_keycode)
	if event is InputEventJoypadButton:
		return "PAD %d" % (event as InputEventJoypadButton).button_index
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		return "AXIS %d %+.1f" % [motion.axis, motion.axis_value]
	if event is InputEventMouseButton:
		return "MOUSE %d" % (event as InputEventMouseButton).button_index
	return event.as_text()


static func set_binding(action: StringName, slot: int, event: InputEvent) -> void:
	var events := InputMap.action_get_events(action)
	if slot < 0 or slot > events.size():
		return
	if slot == events.size():
		events.append(event)
	else:
		events[slot] = event
	apply_events(action, events)


static func clear_binding(action: StringName, slot: int) -> void:
	var events := InputMap.action_get_events(action)
	if slot < 0 or slot >= events.size():
		return
	events.remove_at(slot)
	apply_events(action, events)


# Échange atomique : la nouvelle touche est donnée à l'action capturée et
# l'ancienne touche du slot part à l'action en conflit (jamais de perte).
static func rebind_with_swap(action: StringName, slot: int,
		event: InputEvent) -> Dictionary[StringName, Variant]:
	var result: Dictionary[StringName, Variant] = {&"ok": true, &"swapped": &""}
	var old_events := InputMap.action_get_events(action)
	var old_event: InputEvent = old_events[slot] if slot < old_events.size() else null
	var conflict := find_conflict(event, action)
	if conflict != &"":
		var conflict_events := InputMap.action_get_events(conflict)
		if old_event == null and conflict_events.size() <= 1:
			result[&"ok"] = false
			result[&"swapped"] = conflict
			return result
		for index in range(conflict_events.size() - 1, -1, -1):
			if conflict_events[index].is_match(event):
				clear_binding(conflict, index)
		if old_event != null:
			InputMap.action_add_event(conflict, old_event)
		result[&"swapped"] = conflict
	set_binding(action, slot, event)
	return result


static func apply_events(action: StringName, events: Array[InputEvent]) -> void:
	InputMap.action_erase_events(action)
	for event in events:
		InputMap.action_add_event(action, event)
