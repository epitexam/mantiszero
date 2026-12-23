class_name MenuRowInput
extends RefCounted


static func handle(control: Control, event: InputEvent,
		adjust: Callable, activate: Callable) -> void:
	if not control.has_focus() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_left"):
		adjust.call(-1)
	elif event.is_action_pressed(&"ui_right"):
		adjust.call(1)
	elif event.is_action_pressed(&"ui_accept"):
		activate.call()
	else:
		return
	control.accept_event()


static func draw_focus(control: Control, color: Color) -> void:
	if control.has_focus():
		control.draw_rect(Rect2(Vector2.ZERO, control.size), color, false, 2.0)
