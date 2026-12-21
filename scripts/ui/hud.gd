extends CanvasLayer

# Notifications de combat et compteur FPS
# optionnel. Toujours visible, indépendant du panneau de debug N08.

const Display := preload("res://scripts/ui/combat_display.gd")
@export var world: Node2D
@export var player: Player
@onready var display: Display = $CombatDisplay
@onready var perfect_label: Label = $PerfectLabel
@onready var _fps: Label = %FpsLabel

var _tween: Tween
var _last_fps := -1


func _ready() -> void:
	display.bind_world(world, player)
	EventBus.player_died.connect(hide)
	EventBus.mission_completed.connect(hide.unbind(1))
	EventBus.perfect_dodge_performed.connect(_on_perfect_dodge)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_on_settings_changed(&"all")


func _process(_delta: float) -> void:
	var fps := int(Engine.get_frames_per_second())
	if fps != _last_fps:
		_last_fps = fps
		_fps.text = "%d FPS" % fps


func _on_settings_changed(section: StringName) -> void:
	if section == &"accessibility" or section == &"all":
		_fps.visible = SettingsManager.show_fps
		set_process(_fps.visible)


func _on_perfect_dodge(_result: HitResult) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	perfect_label.text = tr("PERFECT DODGE !")
	perfect_label.pivot_offset = perfect_label.size * 0.5
	perfect_label.scale = Vector2.ONE if SettingsManager.reduced_motion else Vector2(1.4, 1.4)
	perfect_label.modulate.a = 1.0
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.set_parallel(true)
	_tween.tween_property(perfect_label, "scale", Vector2.ONE, 0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(perfect_label, "modulate:a", 0.0, 0.6).set_delay(0.3)
