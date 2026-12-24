extends Control

const Signals := preload("res://scripts/components/signal_link.gd")

const MONO := preload("res://assets/fonts/SpaceMono-Bold.ttf")
const TITLE := preload("res://assets/fonts/unbounded_extra_bold.tres")
const INK := UiTokens.ON_SURFACE
const MUTED := UiTokens.ON_SURFACE_VARIANT
const PANEL_WIDTH := 304
const CRITICAL_RATIO := 0.25

var _model := CombatHudModel.new()


func _ready() -> void:
	Signals.attach(EventBus.hit_resolved, _on_hit)
	set_process(false)
	Signals.attach(InputPromptManager.input_device_changed, _refresh_prompts.unbind(2))
	Signals.attach(SettingsManager.settings_changed, _settings_changed)
	_refresh_prompts()


func model() -> CombatHudModel:
	return _model


func bind_world(source: Node2D, hero: Player) -> void:
	_model.bind_world(source, hero)
	set_process(source != null and hero != null)
	if is_processing():
		_scan()


func _scan() -> void:
	if _model.scan():
		queue_redraw()


func _refresh_prompts() -> void:
	if _model.refresh_prompts():
		queue_redraw()


func _process(delta: float) -> void:
	var redraw := _model.scan_if_due(delta)
	if not _model.has_player():
		set_process(false)
		queue_redraw()
		return
	_tick_feedback(delta)
	if _model.advance(delta):
		redraw = true
	if _model.refresh_signature(delta):
		redraw = true
	if redraw:
		queue_redraw()


func _tick_feedback(delta: float) -> void:
	if _model.tick_feedback(delta, hud_transform(), Rect2(Vector2.ZERO, size)):
		queue_redraw()


func hud_transform() -> Transform2D:
	return get_global_transform_with_canvas().affine_inverse() * _model.world.get_canvas_transform()


func _on_hit(hit: HitResult) -> void:
	if _model.on_hit(hit):
		queue_redraw()


func _dash_text() -> String:
	var player := _model.player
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
	var center := _model.pause_hint if _model.help_time > 0 else ""
	if _model.sector_time > 0 and size.x >= 1040:
		var sector := _model.sector.to_upper().replace("LEVEL_", "SEC. ")
		center = sector if center.is_empty() else sector + "   //   " + center
	return center


func _draw() -> void:
	var player := _model.player
	if not is_instance_valid(player):
		return
	var rival := _model.rival
	var critical := player.health.current > 0 and player.health.current <= player.health.max_health * CRITICAL_RATIO
	var flow := player.flow
	if flow.counter_left > 0.0:
		_card(24, "MANTISZERO", player.health, tr("COUNTER"), "[" + InputPromptManager.action_key(&"attack") + "]", _model.trail)
	elif flow.guarding:
		_card(24, "MANTISZERO", player.health, tr("GUARD"), "%d / 100" % flow.guard, _model.trail)
	elif player.riposte_left > 0.0:
		var key := InputPromptManager.action_key(&"attack")
		_card(24, "MANTISZERO", player.health, tr("RIPOSTE"), "[%s]" % key if key else tr("ATTACK"), _model.trail)
	else:
		_card(24, "MANTISZERO", player.health, tr("DASH"), _dash_text(), _model.trail)
	if player.dodge_chain >= 3 and player.dodge_cooldown_timer > 0:
		_chip(size.x * 0.5, 68, "%s  %.1f s" % [tr("DODGE"), ceilf(player.dodge_cooldown_timer * 10) / 10], true)
	elif not player.is_on_floor() and player.air_dodges_left == 0:
		_chip(size.x * 0.5, 68, "%s  —" % tr("DODGE"), true)
	if critical or _model.impact_left > 0:
		draw_rect(Rect2(24, 24, PANEL_WIDTH, 84), INK, false, 3)
	if critical:
		draw_rect(Rect2(24, 108, PANEL_WIDTH, 26), INK)
		draw_string(MONO, Vector2(36, 126), "!  " + tr("CRITICAL"), HORIZONTAL_ALIGNMENT_LEFT, 280, 14, UiTokens.SURFACE)
	if flow.style > 0 or flow.tension > 0:
		_chip(24, 198, "%s %s   //   %s %03d" % [tr("STYLE"), flow.rank(), tr("TENSION"), flow.tension])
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
	if _model.help_time > 0:
		_chip(24, size.y - 60, _model.bindings)


func _settings_changed(section: StringName) -> void:
	if not SettingsManager.show_damage:
		_model.numbers.clear()
		queue_redraw()
	if section in [&"input", &"game", &"all"]:
		_refresh_prompts()


func _draw_feedback() -> void:
	var hits := _model.hits
	var combo_left := _model.combo_left
	var numbers := _model.numbers
	var arrows := _model.arrows
	if hits >= 2:
		_chip(24, 150, "%02d  //  %s" % [hits, tr("HITS")])
		draw_rect(Rect2(24, 186, 120 * combo_left / CombatHudModel.COMBO_WINDOW, 3), INK)
	var to_hud := hud_transform()
	var occupied: Array[Vector2] = []
	for number in numbers:
		var point: Vector2 = to_hud * number.point
		if not Rect2(Vector2.ZERO, size).has_point(point):
			continue
		point.y -= 86
		if not SettingsManager.reduced_motion:
			point.y -= 44 * (CombatHudModel.NUMBER_LIFETIME - number.life)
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
	for target in arrows:
		var dir := center.direction_to(target)
		var distance := 1.0 / maxf(absf(dir.x) / bounds.x, absf(dir.y) / bounds.y)
		var edge := center + distance * dir
		edge.y = maxf(160, edge.y)
		var side := dir.orthogonal() * 7
		draw_circle(edge, 14, UiTokens.SURFACE_LOWEST)
		draw_colored_polygon(PackedVector2Array([edge + dir * 9, edge - dir * 5 + side, edge - dir * 5 - side]), INK)
