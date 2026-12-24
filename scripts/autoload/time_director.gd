extends Node

# Un seul décompte par effet, en secondes de simulation hors pause.
signal changed(active: bool)

const Signals := preload("res://scripts/components/signal_link.gd")

var bullet_factor := 1.0
var hitstop_active: bool:
	get:
		return _freeze_ticks > 0

var _freeze_ticks := 0
var _pending_freeze := 0.0
var _slow_left := 0.0
var _slow_started := -1
var _recovery_left := 0.0


func _ready() -> void:
	# Après les mouvements et les hitbox (100), avant la capture du debug.
	process_physics_priority = 1000
	Signals.attach(get_tree().scene_changed, reset_effects)


func _physics_process(_delta: float) -> void:
	# Un tick physique réel ne dépend ni du rendu ni de Engine.time_scale.
	var dt := 1.0 / Engine.physics_ticks_per_second
	if _pending_freeze > 0.0:
		freeze(_pending_freeze)
		_pending_freeze = 0.0
	if hitstop_active:
		_freeze_ticks -= 1
	if _slow_left > 0.0:
		if _slow_started == Engine.get_physics_frames():
			return
		_slow_left -= dt
		if _slow_left <= 0.000001:
			_slow_left = 0.0
			_set_factor(1.0)
	elif _recovery_left > 0.0:
		_recovery_left = maxf(0.0, _recovery_left - dt)


# Résoudre toutes les hitbox du tick avant de geler le combat.
func freeze_on_contact(duration: float) -> void:
	_pending_freeze = maxf(_pending_freeze, duration)


func freeze(duration: float) -> void:
	if duration <= 0.0:
		return
	# Le contact occupe le premier tick. Garder les ticks complets de gel
	# qui suivent, y compris aux bornes exactes de 50 et 100 ms.
	var ticks := 1 + floori(duration * Engine.physics_ticks_per_second)
	_freeze_ticks = maxi(_freeze_ticks, ticks)


func perfect_dodge() -> void:
	bullet_time(1.5, 0.25, 0.35)


func bullet_time(duration := 1.5, factor := 0.25, recovery := 0.0) -> void:
	if _recovery_left > 0.000001 or _slow_left > 0.0 or duration <= 0.0 or factor >= 1.0:
		return
	_slow_started = Engine.get_physics_frames()
	_slow_left = duration
	_recovery_left = recovery
	_set_factor(clampf(factor, 0.001, 1.0))


func slow_ticks_remaining() -> int:
	return maxi(0, ceili((_slow_left - 0.000001) * Engine.physics_ticks_per_second))


func real_delta(delta: float) -> float:
	if hitstop_active:
		return 0.0
	# À plusieurs ticks par rendu, delta peut encore porter l'ancien facteur.
	if Engine.is_in_physics_frame():
		return 1.0 / Engine.physics_ticks_per_second
	return delta / Engine.time_scale if Engine.time_scale > 0.0 and Engine.time_scale < 1.0 else delta


# Les hitbox d'un même tick partagent la vitesse du début de ce tick.
# Le changement de cadence s'applique dès le prochain tick physique,
# même si Godot traite les deux ticks dans la même image de rendu.
func world_delta() -> float:
	var scale_at_start := 1.0 if _slow_started == Engine.get_physics_frames() else bullet_factor
	return scale_at_start / Engine.physics_ticks_per_second


func _set_factor(value: float) -> void:
	bullet_factor = value
	Engine.time_scale = value
	changed.emit(value < 1.0)


func reset_effects() -> void:
	_pending_freeze = 0.0
	_freeze_ticks = 0
	_slow_started = -1
	_slow_left = 0.0
	_recovery_left = 0.0
	_set_factor(1.0)
