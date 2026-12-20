extends Control

var samples := PackedFloat32Array()


func _ready() -> void:
	custom_minimum_size.y = 56
	tooltip_text = "Frame intervals (ms) / 10 s / line = 16.67 ms"


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTokens.SURFACE_LOWEST)
	if samples.is_empty():
		return
	var maximum := 33.34
	for ms in samples:
		maximum = maxf(maximum, ms)
	var x := size.x
	for i in range(samples.size() - 1, -1, -1):
		var ms := samples[i]
		var width := minf(x, size.x * ms / 10000.0)
		if x <= 0:
			break
		x -= width
		var height := size.y * ms / maximum
		draw_rect(Rect2(x, size.y - height, maxf(1, width), height),
				UiTokens.DEBUG_WARN if ms > 20 else UiTokens.DEBUG_PERCEPTION)
	var y := size.y * (1.0 - 16.67 / maximum)
	draw_line(Vector2(0, y), Vector2(size.x, y), UiTokens.PRIMARY)
