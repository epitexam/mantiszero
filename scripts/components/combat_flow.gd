class_name CombatFlow
extends RefCounted

# Une instance par joueur. Les ressources d’attaque sont partagées et immuables.
const HEAVY := preload("res://data/attacks/heavy.tres")
const LAUNCH := preload("res://data/attacks/launcher.tres")
const AIR := preload("res://data/attacks/air_1.tres")
const SLAM := preload("res://data/attacks/slam.tres")
const COUNTER := preload("res://data/attacks/counter.tres")
const FINISH := preload("res://data/attacks/finisher.tres")
const AIR_FINISH := preload("res://data/attacks/air_finish.tres")
const COST := 60
const RANKS := ["D", "C", "B", "A", "S", "SS", "SSS"]

var tension := 0
var style := 0.0
var guard := 100.0
var guarding := false
var parry_left := 0.0
var counter_left := 0.0
var confirm_left := 0.0
var air_left := 3
var finisher_target: Enemy
var finish_ready := false
var _scan_left := 0.0
var _guard_delay := 0.0
var _style_delay := 0.0
var _parry_lock := 0.0
var _recent: Array[AttackData] = []
var _move: AttackData
var _scored := false


func tick(player: Player, dt: float) -> void:
	# Information du HUD limitée à 10 Hz. heavy_move revalide à l'appui.
	_scan_left -= dt
	if tension < COST:
		finish_ready = false
		_scan_left = 0.0
	elif _scan_left <= 0.0:
		finish_ready = target_for_finish(player) != null
		_scan_left = 0.1
	parry_left = maxf(0, parry_left - dt)
	counter_left = maxf(0, counter_left - dt)
	confirm_left = maxf(0, confirm_left - dt)
	_parry_lock = maxf(0, _parry_lock - dt)
	_guard_delay = maxf(0, _guard_delay - dt)
	_style_delay = maxf(0, _style_delay - dt)
	if _style_delay <= 0.0:
		style = maxf(0, style - 22 * dt)
		if style == 0:
			_recent.clear()
	if not guarding and _guard_delay <= 0:
		guard = minf(100, guard + 35 * dt)
	if player.is_on_floor():
		air_left = 3


func rank() -> String:
	return RANKS[mini(int(style / 30), RANKS.size() - 1)]


func is_finisher(data: AttackData) -> bool:
	return data == FINISH or data == AIR_FINISH


func begin_move(data: AttackData) -> void:
	_move = data
	_scored = false
	confirm_left = 0
	if data == AIR or data == AIR.next_attack or data == SLAM or data == AIR_FINISH:
		air_left -= 1


func end_move() -> void:
	_move = null
	confirm_left = 0


func confirm(player: Player, hit: HitResult) -> void:
	if not _move or player.combo.attack != _move:
		return
	confirm_left = _move.confirm_window
	if _scored:
		return
	_scored = true
	var repeats := _recent.count(_move)
	_recent.push_front(_move)
	if _recent.size() > 4:
		_recent.pop_back()
	if repeats < 3:
		style = minf(210, style + 24.0 / (1 + repeats * 3))
		_style_delay = 1.8
	if is_finisher(_move):
		tension = maxi(0, tension - COST)
	elif hit.damage_dealt > 0:
		tension = mini(100, tension + (12 if repeats == 0 else 4))


func reward_defense() -> void:
	tension = mini(100, tension + 20)
	style = minf(210, style + 20)
	_style_delay = 1.8


func on_hurt() -> void:
	style *= 0.4
	tension = maxi(0, tension - 15)
	counter_left = 0
	confirm_left = 0


func start_guard(allow_parry := true) -> void:
	guarding = true
	if allow_parry and _parry_lock <= 0:
		parry_left = 0.1
		_parry_lock = 0.4


func defend(player: Player, hit: HitResult) -> String:
	if not guarding or hit.direction == player.facing.direction:
		return ""
	if parry_left > 0:
		parry_left = 0
		counter_left = 0.5
		reward_defense()
		player.invulnerability.start(0.12)
		TimeDirector.freeze_on_contact(0.055)
		return "PARRY"
	guard = maxf(0, guard - (hit.hit_frame.guard_damage if hit.hit_frame else 25))
	_guard_delay = 1.2
	if guard <= 0:
		return "BREAK"
	player.velocity.x = hit.direction * 100.0
	return "BLOCK"


func target_for_finish(player: Player) -> Enemy:
	if tension < COST or (not player.is_on_floor() and air_left <= 0):
		return null
	var best: Enemy
	var distance := 96.0
	for node in player.get_tree().get_nodes_in_group(GameGroups.ENEMY):
		var enemy := node as Enemy
		if not enemy or not enemy.is_node_ready() or not enemy.is_visible_in_tree() or enemy.is_queued_for_deletion():
			continue
		var offset := enemy.global_position - player.global_position
		if absf(offset.y) > (40 if player.is_on_floor() else 72) or absf(offset.x) > distance:
			continue
		if enemy.health.current > 0 and enemy.health.current <= mini(60, ceili(enemy.health.max_health * 0.35)):
			if not Combat.clear_path(player, player.global_position, enemy.global_position):
				continue
			best = enemy
			distance = absf(offset.x)
	return best


func heavy_move(player: Player, fallback: AttackData) -> AttackData:
	if player.input_buffer.heavy_axis > 0:
		finisher_target = target_for_finish(player)
		if finisher_target:
			return FINISH if player.is_on_floor() else AIR_FINISH
	if not player.is_on_floor():
		return SLAM
	return LAUNCH if player.input_buffer.heavy_axis < 0 else fallback


func try_action(player: Player, allow_guard := true, resume_combo := false) -> bool:
	var inputs := player.input_buffer
	var grounded := player.is_on_floor()
	if grounded and allow_guard and guard > 0 and inputs.consume("guard"):
		player.state_machine.transition_to("guard")
		return true
	if not grounded and air_left <= 0:
		return false
	var data: AttackData
	if inputs.consume("heavy"):
		var base := HEAVY
		if player.combo.offset_ready and player.combo.attack != AIR and player.combo.attack.heavy_followup:
			base = player.combo.attack.heavy_followup
		data = heavy_move(player, base)
	elif inputs.consume("attack"):
		if not grounded:
			data = AIR
			if player.combo.offset_ready and player.combo.attack == AIR:
				data = AIR.next_attack
			if player.riposte_left > 0:
				player.riposte_left = 0
		elif counter_left > 0:
			counter_left = 0
			data = COUNTER
		elif player.riposte_left <= 0 and (player.combo.offset_ready or resume_combo):
			data = player.first_attack if player.combo.attack == AIR else player.combo.resume(player.first_attack)
	else:
		return false
	player.state_machine.transition_to("attack", {"data": data})
	return true
