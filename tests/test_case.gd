class_name TestCase
extends Node

@onready var tree := get_tree()

var failures := 0


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func ticks(count: int) -> void:
	for i in count:
		await tree.physics_frame


func wait_until(predicate: Callable, max_frames := 600) -> bool:
	for i in max_frames:
		if predicate.call():
			return true
		await tree.physics_frame
	return false


func tap(action: String, hold := 2, wait := 0) -> void:
	Input.action_press(action)
	await ticks(hold)
	Input.action_release(action)
	await ticks(wait)
