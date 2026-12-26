extends Control

const Signals := preload("res://scripts/components/signal_link.gd")

const MONO := preload("res://assets/fonts/SpaceMono-Bold.ttf")
const TITLE := preload("res://assets/fonts/unbounded_extra_bold.tres")
const INK := UiTokens.ON_SURFACE
const MUTED := UiTokens.ON_SURFACE_VARIANT
const CRITICAL_RATIO := 0.25

var _model := CombatHudModel.new()
var _layout_cache: CombatHudLayout
var _layout_size := Vector2(-1.0, -1.0)


func _ready() -> void:
	Signals.attach(EventBus.hit_resolved, _on_hit)
	set_process(false)
	Signals.attach(InputPromptManager.input_device_changed, _refresh_prompts.unbind(2))
	Signals.attach(SettingsManager.settings_changed, _settings_changed)
	_refresh_prompts()


func model() -> CombatHudModel:
	return _model


func layout() -> CombatHudLayout:
	if _layout_cache == null or not _layout_size.is_equal_approx(size):
		_layout_size = size
		_layout_cache = CombatHudLayout.new(size)
	return _layout_cache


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


func _card(rect: Rect2, title: String, health: Health, caption: String,
		status: String, trail := 0.0) -> void:
	var metrics := layout().card_metrics(rect)
	_box(rect)
	draw_string(TITLE, metrics.title_pos, title, HORIZONTAL_ALIGNMENT_LEFT,
		metrics.title_width, metrics.title_size, INK)
	var hp_align := HORIZONTAL_ALIGNMENT_RIGHT if metrics.hp_align_right \
		else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(MONO, metrics.hp_pos,
		"%s %d/%d" % [tr("HP"), health.current, health.max_health],
		hp_align, metrics.hp_width, metrics.hp_size, INK)
	draw_rect(Rect2(rect.position.x + 1.0, metrics.rule_y,
		metrics.rule_width, 1.0), UiTokens.OUTLINE_VARIANT)
	var ratio := float(health.current) / maxi(1, health.max_health)
	for i in 10:
		var bar := CombatHudLayout.segment_rect(metrics.segments,
			metrics.segment_gap, i)
		draw_rect(bar, UiTokens.OUTLINE_VARIANT)
		var trail_bar := bar
		trail_bar.size.x = bar.size.x * clampf(trail * 10.0 - float(i), 0.0, 1.0)
		draw_rect(trail_bar, UiTokens.OUTLINE)
		var health_bar := bar
		health_bar.size.x = bar.size.x * clampf(ratio * 10.0 - float(i), 0.0, 1.0)
		draw_rect(health_bar, INK)
	draw_string(MONO, metrics.caption_pos, caption, HORIZONTAL_ALIGNMENT_LEFT,
		metrics.caption_width, metrics.text_size, MUTED)
	draw_string(MONO, metrics.status_pos, status, HORIZONTAL_ALIGNMENT_RIGHT,
		metrics.status_width, metrics.text_size, INK)


func _chip_fits(rect: Rect2, message: String, font_size := 13) -> bool:
	if message.is_empty() or rect.size.x <= 0.0:
		return false
	var padding := 14.0 if font_size >= 13 else 10.0
	var text_width := MONO.get_string_size(message,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return text_width + padding * 2.0 <= rect.size.x + 0.5


func _draw_chip(rect: Rect2, message: String, centered := false,
		font_size := 13) -> void:
	if not _chip_fits(rect, message, font_size):
		return
	var padding := 14.0 if font_size >= 13 else 10.0
	var text_width := MONO.get_string_size(message,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var width := minf(rect.size.x, text_width + padding * 2.0)
	var x := rect.position.x
	if centered:
		x += (rect.size.x - width) * 0.5
	_box(Rect2(x, rect.position.y, width, rect.size.y))
	draw_string(MONO, Vector2(x + padding, rect.position.y + rect.size.y * 0.64),
		message, HORIZONTAL_ALIGNMENT_LEFT, width - padding * 2.0, font_size, INK)


func _center_hint() -> String:
	var center := _model.pause_hint if _model.help_time > 0 else ""
	if _model.sector_time > 0 and layout().show_sector:
		var sector := _model.sector.to_upper().replace("LEVEL_", "SEC. ")
		center = sector if center.is_empty() else sector + "   //   " + center
	return center


func _draw() -> void:
	var player := _model.player
	if not is_instance_valid(player):
		return
	var bounds := layout()
	var rival := _model.rival
	var critical := player.health.current > 0 \
		and player.health.current <= player.health.max_health * CRITICAL_RATIO
	var flow := player.flow
	if flow.counter_left > 0.0:
		_card(bounds.left_card, "MANTISZERO", player.health, tr("COUNTER"),
			"[" + InputPromptManager.action_key(&"attack") + "]", _model.trail)
	elif flow.guarding:
		_card(bounds.left_card, "MANTISZERO", player.health, tr("GUARD"),
			"%d / 100" % flow.guard, _model.trail)
	elif player.riposte_left > 0.0:
		var key := InputPromptManager.action_key(&"attack")
		_card(bounds.left_card, "MANTISZERO", player.health, tr("RIPOSTE"),
			"[%s]" % key if key else tr("ATTACK"), _model.trail)
	else:
		_card(bounds.left_card, "MANTISZERO", player.health, tr("DASH"),
			_dash_text(), _model.trail)
	if bounds.show_dodge:
		var dodge_text := ""
		if player.dodge_chain >= 3 and player.dodge_cooldown_timer > 0:
			dodge_text = "%s  %.1f s" % [tr("DODGE"),
				ceilf(player.dodge_cooldown_timer * 10) / 10]
		elif not player.is_on_floor() and player.air_dodges_left == 0:
			dodge_text = "%s  —" % tr("DODGE")
		if not dodge_text.is_empty():
			_draw_chip(bounds.dodge, dodge_text, true)
	if critical or _model.impact_left > 0:
		draw_rect(bounds.left_card, INK, false, 3)
	if critical:
		draw_rect(bounds.critical, INK)
		draw_string(MONO, bounds.critical.position + Vector2(12, 18),
			"!  " + tr("CRITICAL"), HORIZONTAL_ALIGNMENT_LEFT,
			maxf(0.0, bounds.critical.size.x - 24.0),
			11 if bounds.narrow_cards else 14, UiTokens.SURFACE)
	if flow.style > 0 or flow.tension > 0:
		if bounds.show_style:
			_draw_chip(bounds.style, "%s %s   //   %s %03d" % [
				tr("STYLE"), flow.rank(), tr("TENSION"), flow.tension])
			draw_rect(Rect2(bounds.tension_bar.position,
				Vector2(bounds.tension_bar.size.x * flow.tension / 100.0,
					bounds.tension_bar.size.y)), INK)
	if flow.finish_ready and bounds.show_finish:
		_draw_chip(bounds.finish, "%s  [%s + %s]" % [tr("FINISH"),
			InputPromptManager.action_key(&"move_down"),
			InputPromptManager.action_key(&"heavy")])
	_draw_feedback(bounds)
	if bounds.show_center_hint:
		_draw_chip(bounds.center_hint, _center_hint(), true)
	if is_instance_valid(rival):
		var warning := tr("! WINDUP") if rival.debug_phase() == "WINDUP" else ""
		if rival.debug_phase() == "GUARD":
			warning = tr("GUARD")
		elif rival.debug_phase() == "STAGGER":
			warning = tr("STAGGER")
		_card(bounds.right_card, tr("GRUNT"), rival.health, tr("MELEE"), warning)
	if _model.help_time > 0 and bounds.show_help:
		_draw_chip(bounds.help, _model.bindings)


func _settings_changed(section: StringName) -> void:
	if not SettingsManager.show_damage:
		_model.numbers.clear()
		queue_redraw()
	if section in [&"input", &"game", &"all"]:
		_refresh_prompts()


func _draw_feedback(bounds: CombatHudLayout) -> void:
	var hits := _model.hits
	var combo_left := _model.combo_left
	var numbers := _model.numbers
	var arrows := _model.arrows
	if hits >= 2 and bounds.show_combo:
		var combo_text := "%02d  //  %s" % [hits, tr("HITS")]
		if _chip_fits(bounds.combo, combo_text):
			_draw_chip(bounds.combo, combo_text)
			draw_rect(Rect2(bounds.combo_bar.position,
				Vector2(bounds.combo_bar.size.x * combo_left / CombatHudModel.COMBO_WINDOW,
					bounds.combo_bar.size.y)), INK)
	var to_hud := hud_transform()
	var occupied: Array[Vector2] = []
	for number in numbers:
		var point: Vector2 = to_hud * number.point
		if not Rect2(Vector2.ZERO, size).has_point(point):
			continue
		point.y -= 86.0
		if not SettingsManager.reduced_motion:
			point.y -= 44.0 * (CombatHudModel.NUMBER_LIFETIME - number.life)
		point = point.clamp(bounds.damage_min, bounds.damage_max)
		for previous in occupied:
			if absf(point.x - previous.x) < 60.0 and absf(point.y - previous.y) < 26.0:
				point.y = previous.y - 26.0
		if point.y < bounds.damage_min.y or point.y > bounds.damage_max.y:
			continue
		occupied.append(point)
		draw_rect(Rect2(point - Vector2(28, 12), Vector2(56, 24)), UiTokens.SURFACE_LOWEST)
		draw_string(MONO, point + Vector2(-28, 6), str(number.amount),
			HORIZONTAL_ALIGNMENT_CENTER, 56, 16, INK)
	var center := size * 0.5
	var ellipse := center - Vector2(bounds.margin + 24.0, 84.0)
	var arrow_min_y := bounds.damage_min.y + 10.0
	for target in arrows:
		var dir := center.direction_to(target)
		var distance := 1.0 / maxf(absf(dir.x) / ellipse.x, absf(dir.y) / ellipse.y)
		var edge := center + distance * dir
		edge.y = maxf(arrow_min_y, edge.y)
		var side := dir.orthogonal() * 7.0
		draw_circle(edge, 14, UiTokens.SURFACE_LOWEST)
		draw_colored_polygon(PackedVector2Array([edge + dir * 9,
			edge - dir * 5 + side, edge - dir * 5 - side]), INK)
