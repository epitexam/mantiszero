extends Control

# Le curseur sélectionne une lecture. Il ne modifie jamais le monde.
func _ready() -> void:
	custom_minimum_size.y = 36
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Inputs / Active / Cancels / Contacts / Click to pause and inspect"


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var age: int = Debug.history.CAPACITY - 1 - floori(click.position.x * Debug.history.CAPACITY / size.x)
		if age >= 0 and age < Debug.history.count:
			Debug.browse(age)
		accept_event()


func _draw() -> void:
	var history := Debug.history
	if history == null:
		return
	var pitch: float = size.x / history.CAPACITY
	draw_rect(Rect2(Vector2.ZERO, size), UiTokens.SURFACE_LOWEST)
	for age in history.count:
		var frame: Dictionary = history.at(age)
		var x: float = size.x - (age + 1) * pitch
		var width := maxf(1, pitch - 1)
		draw_rect(Rect2(x, 16, width, 4), UiTokens.OUTLINE)
		if frame.edges or frame.used:
			draw_rect(Rect2(x, 2, width, 6), UiTokens.DEBUG_PERCEPTION)
		if frame.active:
			draw_rect(Rect2(x, 9, width, 6), UiTokens.PRIMARY)
		if frame.cancels:
			draw_rect(Rect2(x, 21, width, 6), UiTokens.DEBUG_PERCEPTION)
		var events: PackedStringArray = frame.events
		if not events.is_empty():
			var height := 4
			for event: String in events:
				if not event.ends_with("DUPLICATE"):
					height = 12
					break
			draw_rect(Rect2(x, 28, width, height * 0.5), UiTokens.DEBUG_WARN)
		if age == history.offset:
			draw_rect(Rect2(x, 0, width, size.y), UiTokens.PRIMARY, false, 1)
