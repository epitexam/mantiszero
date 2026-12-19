extends CanvasLayer

# HUD du jeu : notifications de combat (perfect dodge...).
# Toujours visible, indépendant de l'overlay de debug.

@onready var perfect_label: Label = $PerfectLabel

var _tween: Tween


func _ready() -> void:
	EventBus.perfect_dodge_performed.connect(_on_perfect_dodge)


func _on_perfect_dodge(_result: HitResult) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	perfect_label.text = "PERFECT DODGE !"
	perfect_label.pivot_offset = perfect_label.size * 0.5
	perfect_label.scale = Vector2(1.4, 1.4)
	perfect_label.modulate.a = 1.0
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.set_parallel(true)
	_tween.tween_property(perfect_label, "scale", Vector2.ONE, 0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(perfect_label, "modulate:a", 0.0, 0.6).set_delay(0.3)
