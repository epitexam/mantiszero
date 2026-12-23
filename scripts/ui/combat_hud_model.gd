class_name CombatHudModel
extends RefCounted

# État affiché par le HUD de combat : duel courant, minuteurs de libellés,
# invites de commandes, retour immédiat et signature de redessin.
# Extrait de CombatDisplay pour laisser la vue au seul dessin.

const World := preload("res://scripts/levels/world_manager.gd")

const COMBO_WINDOW := 1.5
const NUMBER_LIFETIME := 0.65
const HINTS := [&"jump", &"dash", &"attack", &"heavy", &"guard", &"dodge"]

var world: Node2D
var player: Player
var rival: Enemy

var sector := ""
var help_time := 0.0
var sector_time := 0.0
var bindings := ""
var pause_hint := ""
var trail := 0.0
var hits := 0
var combo_left := 0.0
var impact_left := 0.0
var numbers: Array[Dictionary] = []
var arrows: Array[Vector2] = []

var _campaign: World
var _enemies: Array[Enemy] = []
var _scan_time := 0.0
var _room_id := 0
var _health: Vector2i
var _rival_health: Vector2i
var _phase := ""
var _mobility: Vector4i
var _defense: Vector3i
var _tension := -1
var _rank := ""
var _riposte := false
var _counter := false
var _finisher := false


func bind_world(source: Node2D, hero: Player) -> void:
	world = source
	_campaign = source as World
	player = hero


func has_player() -> bool:
	return is_instance_valid(player)


func scan() -> bool:
	var room: Node = _campaign.current_room if _campaign else world
	var room_id := room.get_instance_id() if is_instance_valid(room) else 0
	var changed := room_id != _room_id
	if changed:
		_room_id = room_id
		trail = 0.0
		hits = 0
		combo_left = 0.0
		impact_left = 0.0
		numbers.clear()
	_enemies.clear()
	for node in _tree().get_nodes_in_group(GameGroups.DUEL_TARGET):
		var target := node as Enemy
		if target and world.is_ancestor_of(target) and target.is_visible_in_tree() and not target.is_queued_for_deletion():
			_enemies.append(target)
	rival = _enemies.front() if _enemies.size() == 1 else null
	return changed


func scan_if_due(delta: float) -> bool:
	_scan_time -= delta
	if _scan_time > 0.0:
		return false
	_scan_time = 0.1
	return scan()


func advance(delta: float) -> bool:
	var redraw := false
	var next_sector := GameState.level_id if _campaign else "SANDBOX"
	if next_sector != sector:
		sector = next_sector
		sector_time = 4.0
		redraw = true
	if (help_time > 0 and help_time <= delta) or (sector_time > 0 and sector_time <= delta):
		redraw = true
	help_time -= delta
	sector_time -= delta
	return redraw


func refresh_signature(delta: float) -> bool:
	var health := player.health
	var ratio := float(health.current) / maxi(1, health.max_health)
	var next_trail := ratio if SettingsManager.reduced_motion else maxf(ratio, trail - delta * 0.55)
	var next_health := Vector2i(health.current, health.max_health)
	var next_rival_health := Vector2i(-1, -1)
	var next_phase := ""
	if is_instance_valid(rival):
		next_rival_health = Vector2i(rival.health.current, rival.health.max_health)
		next_phase = rival.debug_phase()
	var air := not player.is_on_floor()
	var next_mobility := Vector4i(ceili(player.dash_cooldown_timer * 10), ceili(player.dodge_cooldown_timer * 10),
			player.air_dashes_left if air else -1, player.air_dodges_left if air else -1)
	var flow := player.flow
	var next_defense := Vector3i(player.dodge_chain, int(flow.guarding), int(flow.guard))
	var next_rank := flow.rank() if flow.style > 0 or flow.tension > 0 else ""
	var next_riposte := player.riposte_left > 0
	var next_counter := flow.counter_left > 0
	if _health == next_health and trail == next_trail and _rival_health == next_rival_health \
			and _phase == next_phase and _mobility == next_mobility and _defense == next_defense \
			and _tension == flow.tension and _rank == next_rank and _riposte == next_riposte \
			and _counter == next_counter and _finisher == flow.finish_ready:
		return false
	_health = next_health
	trail = next_trail
	_rival_health = next_rival_health
	_phase = next_phase
	_mobility = next_mobility
	_defense = next_defense
	_tension = flow.tension
	_rank = next_rank
	_riposte = next_riposte
	_counter = next_counter
	_finisher = flow.finish_ready
	return true


func on_hit(hit: HitResult) -> bool:
	if not has_player() or hit.damage_dealt <= 0:
		return false
	if hit.defender == player:
		hits = 0
		combo_left = 0.0
		impact_left = 0.24
	elif hit.attacker == player and hit.defender is Enemy:
		hits += 1
		combo_left = COMBO_WINDOW
		if SettingsManager.show_damage:
			if numbers.size() >= 8:
				numbers.pop_front()
			numbers.append({"point": hit.defender.global_position,
					"amount": hit.damage_dealt, "life": NUMBER_LIFETIME})
	return true


func tick_feedback(delta: float, to_hud: Transform2D, bounds: Rect2) -> bool:
	var redraw := false
	if combo_left > 0 or impact_left > 0 or not numbers.is_empty():
		combo_left = maxf(0, combo_left - delta)
		impact_left = maxf(0, impact_left - delta)
		if combo_left == 0:
			hits = 0
		for number in numbers:
			number.life -= delta
		while not numbers.is_empty() and numbers[0].life <= 0:
			numbers.pop_front()
		redraw = true
	if _enemies.is_empty() and arrows.is_empty():
		return redraw
	var count := 0
	for enemy in _enemies:
		if not is_instance_valid(enemy) or enemy.health.current <= 0:
			continue
		var point := to_hud * (enemy.global_position + Vector2.UP * 32)
		if bounds.has_point(point):
			continue
		if count == arrows.size():
			arrows.append(point)
			redraw = true
		elif arrows[count] != point:
			arrows[count] = point
			redraw = true
		count += 1
	if count != arrows.size():
		if arrows.resize(count) != OK:
			arrows.clear()
		redraw = true
	return redraw


func refresh_prompts() -> bool:
	var items: Array[String] = []
	var left := InputPromptManager.action_key(&"move_left")
	var right := InputPromptManager.action_key(&"move_right")
	if left and right:
		var move := left if left == right else left + "/" + right
		items.append("[%s] %s" % [move, tr("MOVE")])
	for action: StringName in HINTS:
		var key := InputPromptManager.action_key(action)
		if key:
			items.append("[%s] %s" % [key, tr(String(action).to_upper())])
	var next_bindings := "   //   ".join(items)
	var pause_key := InputPromptManager.action_key(&"pause")
	var next_pause_hint := "[%s] %s" % [pause_key, tr("PAUSE")] if pause_key else ""
	if next_bindings == bindings and next_pause_hint == pause_hint:
		return false
	bindings = next_bindings
	pause_hint = next_pause_hint
	help_time = 7.0
	return true


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree
