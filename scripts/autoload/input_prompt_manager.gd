extends Node

# Autoload "InputPromptManager" : détecte le dernier périphérique actif
# (clavier/souris ou manette) et prévient les écrans pour basculer les glyphes.
# Sur déconnexion manette en jeu, EventBus relaie l'information à l'UIRouter.

signal input_device_changed(device: StringName, joy_name: String)

const Signals := preload("res://scripts/components/signal_link.gd")

const DEADZONE := 0.25
const DPAD_GLYPHS := {
	JOY_BUTTON_DPAD_UP: "▲",
	JOY_BUTTON_DPAD_DOWN: "▼",
	JOY_BUTTON_DPAD_LEFT: "◀",
	JOY_BUTTON_DPAD_RIGHT: "▶",
}

var current_device: StringName = &"keyboard"
var joy_name := ""
var joy_brand: StringName = &"xbox"


func _ready() -> void:
	Signals.attach(Input.joy_connection_changed, _on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		_set_device(&"keyboard", "", &"keyboard")
	elif event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).relative.length_squared() > 4.0:
			_set_device(&"keyboard", "", &"keyboard")
	elif event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		_set_device(&"gamepad", Input.get_joy_name(button.device), _brand(button.device))
	elif event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if absf(motion.axis_value) > DEADZONE:
			_set_device(&"gamepad", Input.get_joy_name(motion.device), _brand(motion.device))


func _brand(device_id: int) -> StringName:
	var joy_label := Input.get_joy_name(device_id).to_lower()
	if "playstation" in joy_label or "dualshock" in joy_label or "dualsense" in joy_label or "sony" in joy_label:
		return &"playstation"
	if "nintendo" in joy_label or "switch" in joy_label:
		return &"nintendo"
	return &"xbox"


func _set_device(device: StringName, display_name: String, brand: StringName) -> void:
	if device == current_device and display_name == joy_name and brand == joy_brand:
		return
	current_device = device
	joy_name = display_name
	joy_brand = brand
	input_device_changed.emit(current_device, joy_name)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected or current_device == &"keyboard":
		return
	_set_device(&"keyboard", "", &"keyboard")
	EventBus.controller_disconnected.emit()


func action_key(action: StringName) -> String:
	var pad := current_device == &"gamepad"
	for event in InputMap.action_get_events(action):
		if not pad and (event is InputEventKey or event is InputEventMouseButton):
			return InputBindingRegistry.event_label(event).to_upper()
		if pad and event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			if motion.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
				return "LS"
			return InputBindingRegistry.event_label(event)
		if pad and event is InputEventJoypadButton:
			var button := (event as InputEventJoypadButton).button_index
			if DPAD_GLYPHS.has(button):
				return DPAD_GLYPHS[button]
			var names := ["A", "B", "X", "Y", "BACK", "GUIDE", "START", "LS", "RS", "LB", "RB"]
			match joy_brand:
				&"playstation":
					names = ["CROSS", "CIRCLE", "SQUARE", "TRIANGLE", "SHARE", "PS", "OPTIONS", "L3", "R3", "L1", "R1"]
				&"nintendo":
					names = ["B", "A", "Y", "X", "-", "HOME", "+", "LS", "RS", "L", "R"]
			if button >= 0 and button < names.size():
				return names[button]
			return InputBindingRegistry.event_label(event)
	return ""


func menu_hint(source: String) -> String:
	var localized := tr(source)
	if current_device != &"gamepad":
		return localized
	var accept := "[" + action_key(&"ui_accept") + "]"
	var cancel := "[" + action_key(&"ui_cancel") + "]"
	var up := action_key(&"ui_up")
	var down := action_key(&"ui_down")
	var left := action_key(&"ui_left")
	var right := action_key(&"ui_right")
	var vertical := "[%s/%s]" % [up, down] if up and down else "[↑↓]"
	var horizontal := "[%s/%s]" % [left, right] if left and right else "[←→]"
	return localized.replace("[ENTER]", accept).replace("[ENTRÉE]", accept) \
			.replace("[ESC]", cancel).replace("[ÉCHAP]", cancel) \
			.replace("[SPACE]", accept).replace("[ESPACE]", accept) \
			.replace("[↑↓]", vertical).replace("[←→]", horizontal)
