extends CanvasLayer

const Signals := preload("res://scripts/components/signal_link.gd")

# Notifications de combat et compteur FPS optionnel, indépendants du debug.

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
	perfect_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	Signals.attach(EventBus.player_died, hide)
	Signals.attach(EventBus.mission_completed, hide.unbind(1))
	Signals.attach(EventBus.perfect_dodge_performed, _on_perfect_dodge)
	Signals.attach(SettingsManager.settings_changed, _on_settings_changed)
	Signals.attach(get_tree().root.size_changed, _apply_ui_layout)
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
	_apply_ui_layout()


func _apply_ui_layout() -> void:
	if not is_inside_tree() or display == null:
		return
	var factor := UiLayout.scale_factor()
	scale = Vector2(factor, factor)
	var ui_size := UiLayout.logical_size(get_tree())
	display.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	display.position = Vector2.ZERO
	display.size = ui_size
	_layout_label(perfect_label, Vector2(440, 60),
			Vector2((ui_size.x - 440.0) * 0.5, 120.0))
	_layout_label(_fps, Vector2(104, 28),
			Vector2(ui_size.x - 16.0 - 104.0, 112.0))


func _layout_label(label: Control, dimensions: Vector2, position: Vector2) -> void:
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	label.size = dimensions
	label.position = position
	label.pivot_offset = dimensions * 0.5


func _on_perfect_dodge(_result: HitResult) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	perfect_label.text = tr("PERFECT DODGE !")
	perfect_label.pivot_offset = perfect_label.size * 0.5
	perfect_label.scale = Vector2.ONE if SettingsManager.reduced_motion else Vector2(1.4, 1.4)
	perfect_label.modulate.a = 1.0
	_tween = create_tween().set_ignore_time_scale(true).set_parallel(true)
	var _scale_animation := _tween.tween_property(perfect_label, "scale", Vector2.ONE, 0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var _fade := _tween.tween_property(perfect_label, "modulate:a", 0.0, 0.6).set_delay(0.3)
