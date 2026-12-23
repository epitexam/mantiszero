extends Control

const Signals := preload("res://scripts/components/signal_link.gd")

const MONO := preload("res://assets/fonts/SpaceMono-Bold.ttf")
const TITLE := preload("res://assets/fonts/unbounded_extra_bold.tres")
const INK := UiTokens.ON_SURFACE
const MUTED := UiTokens.ON_SURFACE_VARIANT
const PANEL_WIDTH := 304
const COMBO_WINDOW := 1.5
const CRITICAL_RATIO := 0.25
const NUMBER_LIFETIME := 0.65
const HINTS := [&"jump", &"dash", &"attack", &"heavy", &"guard", &"dodge"]

const World := preload("res://scripts/levels/world_manager.gd")
var world: Node2D
var campaign: World
var player: Player
var rival: Enemy
var _sector := ""
var _help_time := 0.0
var _sector_time := 0.0
var _scan_time := 0.0
var _bindings := ""
var _pause_hint := ""
# Dernières valeurs visibles, sans générer les chaînes du HUD à chaque image.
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
var _trail := 0.0
var _hits := 0
var _combo_left := 0.0
var _impact_left := 0.0
var _numbers: Array[Dictionary] = []
var _enemies: Array[Enemy] = []
var _arrows: Array[Vector2] = []
var _room_id := 0


func _ready() -> void:
	Signals.attach(EventBus.hit_resolved, _on_hit)
	set_process(false)
	Signals.attach(InputPromptManager.input_device_changed, _refresh_prompts.unbind(2))
	Signals.attach(SettingsManager.settings_changed, _settings_changed)
	_refresh_prompts()


func bind_world(source: Node2D, hero: Player) -> void:
	world = source
	campaign = source as World
	player = hero
	set_process(source != null and hero != null)
	if is_processing():
		_scan()


func _refresh_prompts() -> void:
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
	var bindings := "   //   ".join(items)
	var pause_key := InputPromptManager.action_key(&"pause")
	var pause_hint := "[%s] %s" % [pause_key, tr("PAUSE")] if pause_key else ""
	if bindings == _bindings and pause_hint == _pause_hint:
		return
	_bindings = bindings
	_pause_hint = pause_hint
	_help_time = 7.0
	queue_redraw()


func _scan() -> void:
	var room: Node = campaign.current_room if campaign else world
	var room_id := room.get_instance_id() if is_instance_valid(room) else 0
	if room_id != _room_id:
		_room_id = room_id
		_trail = 0.0
		_hits = 0
		_combo_left = 0.0
		_impact_left = 0.0
		_numbers.clear()
		queue_redraw()
	_enemies.clear()
	for node in get_tree().get_nodes_in_group(GameGroups.DUEL_TARGET):
		var target := node as Enemy
		if target and world.is_ancestor_of(target) and target.is_visible_in_tree() and not target.is_queued_for_deletion():
			_enemies.append(target)
	rival = _enemies.front() if _enemies.size() == 1 else null


func _on_hit(hit: HitResult) -> void:
	if not is_instance_valid(player) or hit.damage_dealt <= 0:
		return
	if hit.defender == player:
		_hits = 0
		_combo_left = 0.0
		_impact_left = 0.24
	elif hit.attacker == player and hit.defender is Enemy:
		_hits += 1
		_combo_left = COMBO_WINDOW
		if SettingsManager.show_damage:
			if _numbers.size() >= 8:
				_numbers.pop_front()
			_numbers.append({"point": hit.defender.global_position, "amount": hit.damage_dealt, "life": NUMBER_LIFETIME})
	queue_redraw()


func _tick_feedback(delta: float) -> void:
	if _combo_left > 0 or _impact_left > 0 or not _numbers.is_empty():
		_combo_left = maxf(0, _combo_left - delta)
		_impact_left = maxf(0, _impact_left - delta)
		if _combo_left == 0:
			_hits = 0
		for number in _numbers:
			number.life -= delta
		while not _numbers.is_empty() and _numbers[0].life <= 0:
			_numbers.pop_front()
		queue_redraw()
	if _enemies.is_empty() and _arrows.is_empty():
		return
	var transform_to_hud := get_global_transform_with_canvas().affine_inverse() * world.get_canvas_transform()
	var count := 0
	for enemy in _enemies:
		if not is_instance_valid(enemy) or enemy.health.current <= 0:
			continue
		var point := transform_to_hud * (enemy.global_position + Vector2.UP * 32)
		if Rect2(Vector2.ZERO, size).has_point(point):
			continue
		if count == _arrows.size():
			_arrows.append(point)
			queue_redraw()
		elif _arrows[count] != point:
			_arrows[count] = point
			queue_redraw()
		count += 1
	if count != _arrows.size():
		if _arrows.resize(count) != OK:
			_arrows.clear()
		queue_redraw()


func _process(delta: float) -> void:
	_scan_time -= delta
	if _scan_time <= 0.0:
		_scan()
		_scan_time = 0.1
	if not is_instance_valid(player):
		set_process(false)
		queue_redraw()
		return
	_tick_feedback(delta)
	var sector := GameState.level_id if campaign else "SANDBOX"
	if sector != _sector:
		_sector = sector
		_sector_time = 4.0
		queue_redraw()
	if (_help_time > 0 and _help_time <= delta) or (_sector_time > 0 and _sector_time <= delta):
		queue_redraw()
	_help_time -= delta
	_sector_time -= delta
	var hp := player.health
	var ratio := float(hp.current) / maxi(1, hp.max_health)
	var trail := ratio if SettingsManager.reduced_motion else maxf(ratio, _trail - delta * 0.55)
	var health := Vector2i(hp.current, hp.max_health)
	var rival_health := Vector2i(-1, -1)
	var phase := ""
	if is_instance_valid(rival):
		rival_health = Vector2i(rival.health.current, rival.health.max_health)
		phase = rival.debug_phase()
	var air := not player.is_on_floor()
	var mobility := Vector4i(ceili(player.dash_cooldown_timer * 10), ceili(player.dodge_cooldown_timer * 10),
			player.air_dashes_left if air else -1, player.air_dodges_left if air else -1)
	var flow := player.flow
	var defense := Vector3i(player.dodge_chain, int(flow.guarding), int(flow.guard))
	var rank := flow.rank() if flow.style > 0 or flow.tension > 0 else ""
	var riposte := player.riposte_left > 0
	var counter := flow.counter_left > 0
	if _health == health and _trail == trail and _rival_health == rival_health and _phase == phase \
			and _mobility == mobility and _defense == defense and _tension == flow.tension and _rank == rank \
			and _riposte == riposte and _counter == counter and _finisher == flow.finish_ready:
		return
	_health = health
	_trail = trail
	_rival_health = rival_health
	_phase = phase
	_mobility = mobility
	_defense = defense
	_tension = flow.tension
	_rank = rank
	_riposte = riposte
	_counter = counter
	_finisher = flow.finish_ready
	queue_redraw()


func _dash_text() -> String:
	var air := not player.is_on_floor()
	if air and (not player.abilities or not player.abilities.air_dash):
		return "—"
	var charges := "%d/%d  " % [player.air_dashes_left, player.abilities.max_air_dashes] if air else ""
	if player.dash_cooldown_timer > 0.0:
		return charges + "%.1f s" % (ceilf(player.dash_cooldown_timer * 10) / 10)
	return charges + (tr("EMPTY") if air and player.air_dashes_left == 0 else tr("READY"))


func _box(rect: Rect2) -> void:
	draw_rect(rect, UiTokens.SURFACE_LOWEST)
	draw_rect(rect, UiTokens.OUTLINE, false, 1)


func _card(x: float, title: String, health: Health, caption: String, status: String, trail := 0.0) -> void:
	_box(Rect2(x, 24, PANEL_WIDTH, 84))
	var start := Vector2(x + 12, 45)
	draw_string(TITLE, start, title, HORIZONTAL_ALIGNMENT_LEFT, 166, 12, INK)
	draw_string(MONO, start, "%s %d/%d" % [tr("HP"), health.current, health.max_health],
			HORIZONTAL_ALIGNMENT_RIGHT, 280, 14, INK)
	draw_rect(Rect2(x + 1, 54, 302, 1), UiTokens.OUTLINE_VARIANT)
	var ratio := float(health.current) / maxi(1, health.max_health)
	for i in 10:
		var bar := Rect2(x + 13 + i * 28, 63, 26, 11)
		draw_rect(bar, UiTokens.OUTLINE_VARIANT)
		bar.size.x = 26 * clampf(trail * 10 - i, 0, 1)
		draw_rect(bar, UiTokens.OUTLINE)
		bar.size.x = 26 * clampf(ratio * 10 - i, 0, 1)
		draw_rect(bar, INK)
	draw_string(MONO, start + Vector2(0, 51), caption, HORIZONTAL_ALIGNMENT_LEFT, 120, 13, MUTED)
	draw_string(MONO, start + Vector2(0, 51), status, HORIZONTAL_ALIGNMENT_RIGHT, 280, 13, INK)


func _chip(x: float, y: float, message: String, centered := false) -> void:
	if message.is_empty():
		return
	var width := minf(size.x - 48, MONO.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28)
	if centered:
		x -= width / 2
	_box(Rect2(x, y, width, 36))
	draw_string(MONO, Vector2(x + 14, y + 23), message, HORIZONTAL_ALIGNMENT_LEFT, width - 28, 13, INK)


func _center_hint() -> String:
	var center := _pause_hint if _help_time > 0 else ""
	if _sector_time > 0 and size.x >= 1040:
		var sector := _sector.to_upper().replace("LEVEL_", "SEC. ")
		center = sector if center.is_empty() else sector + "   //   " + center
	return center


func _draw() -> void:
	if not is_instance_valid(player):
		return
	var critical := player.health.current > 0 and player.health.current <= player.health.max_health * CRITICAL_RATIO
	var flow := player.flow
	if flow.counter_left > 0.0:
		_card(24, "MANTISZERO", player.health, tr("COUNTER"), "[" + InputPromptManager.action_key(&"attack") + "]", _trail)
	elif flow.guarding:
		_card(24, "MANTISZERO", player.health, tr("GUARD"), "%d / 100" % flow.guard, _trail)
	elif player.riposte_left > 0.0:
		var key := InputPromptManager.action_key(&"attack")
		_card(24, "MANTISZERO", player.health, "RIPOSTE", "[%s]" % key if key else tr("ATTACK"), _trail)
	else:
		_card(24, "MANTISZERO", player.health, tr("DASH"), _dash_text(), _trail)
	if player.dodge_chain >= 3 and player.dodge_cooldown_timer > 0:
		_chip(size.x * 0.5, 68, "%s  %.1f s" % [tr("DODGE"), ceilf(player.dodge_cooldown_timer * 10) / 10], true)
	elif not player.is_on_floor() and player.air_dodges_left == 0:
		_chip(size.x * 0.5, 68, "%s  —" % tr("DODGE"), true)
	if critical or _impact_left > 0:
		draw_rect(Rect2(24, 24, PANEL_WIDTH, 84), INK, false, 3)
	if critical:
		draw_rect(Rect2(24, 108, PANEL_WIDTH, 26), INK)
		draw_string(MONO, Vector2(36, 126), "!  " + tr("CRITICAL"), HORIZONTAL_ALIGNMENT_LEFT, 280, 14, UiTokens.SURFACE)
	if flow.style > 0 or flow.tension > 0:
		_chip(24, 198, "STYLE %s   //   TENSION %03d" % [flow.rank(), flow.tension])
		draw_rect(Rect2(24, 234, 212 * flow.tension / 100.0, 3), INK)
	if flow.finish_ready:
		_chip(24, 246, "%s  [%s + %s]" % [tr("FINISH"), InputPromptManager.action_key(&"move_down"), InputPromptManager.action_key(&"heavy")])
	_draw_feedback()
	_chip(size.x / 2, 24, _center_hint(), true)
	if is_instance_valid(rival):
		var warning := tr("! WINDUP") if rival.debug_phase() == "WINDUP" else ""
		if rival.debug_phase() == "GUARD":
			warning = tr("GUARD")
		elif rival.debug_phase() == "STAGGER":
			warning = tr("STAGGER")
		_card(size.x - 24 - PANEL_WIDTH, tr("GRUNT"), rival.health, tr("MELEE"), warning)
	if _help_time > 0:
		_chip(24, size.y - 60, _bindings)


func _settings_changed(section: StringName) -> void:
	if not SettingsManager.show_damage:
		_numbers.clear()
		queue_redraw()
	if section in [&"input", &"game", &"all"]:
		_refresh_prompts()


func _draw_feedback() -> void:
	if _hits >= 2:
		_chip(24, 150, "%02d  //  %s" % [_hits, tr("HITS")])
		draw_rect(Rect2(24, 186, 120 * _combo_left / COMBO_WINDOW, 3), INK)
	var to_hud := get_global_transform_with_canvas().affine_inverse() * world.get_canvas_transform()
	var occupied: Array[Vector2] = []
	for number in _numbers:
		var point: Vector2 = to_hud * number.point
		if not Rect2(Vector2.ZERO, size).has_point(point):
			continue
		point.y -= 86
		if not SettingsManager.reduced_motion:
			point.y -= 44 * (NUMBER_LIFETIME - number.life)
		point = point.clamp(Vector2(32, 150), size - Vector2(32, 80))
		for previous in occupied:
			if absf(point.x - previous.x) < 60 and absf(point.y - previous.y) < 26:
				point.y = previous.y - 26
		if point.y < 150 or point.y > size.y - 72:
			continue
		occupied.append(point)
		draw_rect(Rect2(point - Vector2(28, 12), Vector2(56, 24)), UiTokens.SURFACE_LOWEST)
		draw_string(MONO, point + Vector2(-28, 6), str(number.amount), HORIZONTAL_ALIGNMENT_CENTER, 56, 16, INK)
	var center := size / 2
	var bounds := center - Vector2(24, 84)
	for target in _arrows:
		var dir := center.direction_to(target)
		var distance := 1.0 / maxf(absf(dir.x) / bounds.x, absf(dir.y) / bounds.y)
		var edge := center + distance * dir
		edge.y = maxf(160, edge.y)
		var side := dir.orthogonal() * 7
		draw_circle(edge, 14, UiTokens.SURFACE_LOWEST)
		draw_colored_polygon(PackedVector2Array([edge + dir * 9, edge - dir * 5 + side, edge - dir * 5 - side]), INK)
