extends Node

# Autoload "InputPromptManager" : détecte le dernier périphérique actif
# (clavier/souris ou manette) et prévient les écrans pour basculer les glyphes.
# Sur déconnexion manette en jeu, EventBus relaie l'information à l'UIRouter.

signal input_device_changed(device: StringName, joy_name: String)

const DEADZONE := 0.25

var current_device: StringName = &"keyboard"
var joy_name := ""
var joy_brand: StringName = &"xbox"


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _unhandled_input(event: InputEvent) -> void:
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
	var name := Input.get_joy_name(device_id).to_lower()
	if "playstation" in name or "dualshock" in name or "dualsense" in name or "sony" in name:
		return &"playstation"
	if "nintendo" in name or "switch" in name:
		return &"nintendo"
	return &"xbox"


func _set_device(device: StringName, name: String, brand: StringName) -> void:
	if device == current_device and name == joy_name and brand == joy_brand:
		return
	current_device = device
	joy_name = name
	joy_brand = brand
	input_device_changed.emit(current_device, joy_name)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected or current_device == &"keyboard":
		return
	current_device = &"keyboard"
	EventBus.controller_disconnected.emit()
