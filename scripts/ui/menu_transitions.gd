class_name MenuTransitions
extends RefCounted

# Animation d'entrée des écrans et déclenchement du masquage de la scène
# couverte une fois l'écran entièrement opaque.

const Signals := preload("res://scripts/components/signal_link.gd")


func enter(screen: MenuScreen, cover_controller: SceneCoverController,
		stack: Array[MenuScreen], tree: SceneTree) -> void:
	# La pause doit être opaque dès la première image, même en plein combat.
	if screen.screen_id == &"N02" or SettingsManager.reduced_motion:
		_cover_if_front(screen, cover_controller, stack, tree)
		return
	screen.modulate.a = 0.0
	var tween := screen.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT) \
		.set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var _fade := tween.tween_property(screen, "modulate:a", 1.0, UiTokens.MOTION_ENTER)
	Signals.attach(tween.finished,
		_cover_if_front.bind(screen, cover_controller, stack, tree))


func _cover_if_front(screen: MenuScreen, cover_controller: SceneCoverController,
		stack: Array[MenuScreen], tree: SceneTree) -> void:
	if stack.is_empty() or stack.front() != screen:
		return
	cover_controller.cover(screen, tree)
