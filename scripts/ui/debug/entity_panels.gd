extends Control

const Signals := preload("res://scripts/components/signal_link.gd")

const GruntScript := preload("res://scripts/enemies/grunt.gd")

# Dessin dans le repère du calque N08. Les textes gardent leur taille quand
# la caméra zoome. Les requêtes de portée restent dans le tick physique.
const Guide := preload("res://scripts/ui/debug/dodge_guide.gd")
const MONO := preload("res://assets/fonts/SpaceMono-Bold.ttf")
const BG := UiTokens.SURFACE_LOWEST
const TEXT := UiTokens.ON_SURFACE
const MUTED := UiTokens.ON_SURFACE_VARIANT
const WINDUP := UiTokens.DEBUG_WARN
const ACTIVE := UiTokens.DEBUG_HITBOX
const REST := Color("#939DB7")
const PERFECT := Color("#58F2C2")
const CYAN := UiTokens.DEBUG_PERCEPTION
const WIDTH := 228
const HEIGHT := 82
const TRACK := WIDTH - 20
const GAP := 10

var guides: Dictionary[int, Guide] = {}


func _ready() -> void:
	process_physics_priority = 1100
	Signals.attach(Debug.layer_changed, _layer_changed)
	Signals.attach(Debug.overlay_toggled, _refresh.unbind(1))
	Signals.attach(visibility_changed, _refresh)
	_refresh()


func _layer_changed(layer: StringName, _enabled: bool) -> void:
	if layer in [&"labels", &"ai", &"velocities"]:
		_refresh()


func _refresh() -> void:
	var enabled := is_visible_in_tree() and Debug.recording and (
			Debug.is_layer_enabled(&"labels") or Debug.is_layer_enabled(&"velocities"))
	set_physics_process(enabled)
	if not enabled or not Debug.is_layer_enabled(&"labels") or not Debug.is_layer_enabled(&"ai"):
		guides.clear()
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	var previous := guides
	guides = {}
	queue_redraw()
	if not Debug.is_layer_enabled(&"labels") or not Debug.is_layer_enabled(&"ai"):
		return
	var player := get_tree().get_first_node_in_group(GameGroups.PLAYER) as Player
	if player and _visible_actor(player):
		var canvas := get_global_transform_with_canvas().affine_inverse()
		var path: Guide.DodgeProjection = null
		var dodge: Guide.DodgeProjection = null
		for node in get_tree().get_nodes_in_group(GameGroups.ENEMY):
			var enemy := node as GruntScript
			if not enemy or not _visible_actor(enemy):
				continue
			if not enemy.is_attacking():
				continue
			if not Rect2(Vector2.ZERO, size).has_point(_head(canvas, enemy)):
				continue
			if not path:
				path = Guide.DodgeProjection.new(player)
				dodge = Guide.DodgeProjection.new(player, true)
			var id := enemy.get_instance_id()
			var guide: Guide = previous.get(id)
			if not guide:
				guide = Guide.new()
			guide.read(enemy, path, dodge)
			guides[id] = guide
		_prioritize()


# Une seule consigne par tick. En cas d'égalité, l'ordre de l'arbre
# départage les panneaux, sans imposer de cible au résolveur de combat.
func _prioritize() -> void:
	var primary: Guide = null
	for guide: Guide in guides.values():
		if guide.cue not in [Guide.Cue.NOW, Guide.Cue.WAIT]:
			continue
		if not primary or guide.impact_ticks < primary.impact_ticks:
			primary = guide
	if not primary:
		return
	for guide: Guide in guides.values():
		if guide == primary or guide.cue not in [Guide.Cue.NOW, Guide.Cue.WAIT]:
			continue
		if guide.impact_ticks == primary.impact_ticks:
			guide.cue = Guide.Cue.SAME_TICK
			primary.simultaneous += guide.simultaneous
		else:
			guide.cue = Guide.Cue.LATER


func _visible_actor(actor: Combatant) -> bool:
	return actor.is_node_ready() and actor.is_visible_in_tree() and not actor.is_queued_for_deletion() and actor.health.current > 0


func _head(canvas: Transform2D, actor: Combatant) -> Vector2:
	return canvas * actor.visual.get_global_transform_with_canvas() * Vector2(actor.visual.size.x / 2, 0)


func _draw_velocity(canvas: Transform2D, actor: Combatant) -> void:
	var start := canvas * actor.get_global_transform_with_canvas() * Vector2(0, -32)
	var delta := (canvas * actor.get_canvas_transform()).basis_xform(actor.velocity * 0.15).limit_length(120.0)
	if delta.length_squared() < 4.0:
		return
	var tip := start + delta
	var wing := delta.normalized() * minf(8.0, delta.length() * 0.5)
	var color := CYAN if actor is Player else ACTIVE
	draw_line(start, tip, color, 2.0, true)
	for angle: float in [-0.5, 0.5]:
		draw_line(tip, tip - wing.rotated(angle), color, 2.0, true)


class PanelEntry:
	var actor: Combatant
	var head: Vector2
	var card: Rect2

	func _init(target: Combatant, point: Vector2) -> void:
		actor = target
		head = point.round()


func _draw() -> void:
	if not is_physics_processing() or not Debug.recording or UIRouter.is_blocking():
		return
	var entries: Array[PanelEntry] = []
	var canvas := get_global_transform_with_canvas().affine_inverse()
	for node in get_tree().get_nodes_in_group(GameGroups.ENEMY) + get_tree().get_nodes_in_group(GameGroups.PLAYER):
		var actor := node as Combatant
		if not (actor is Player or actor is Enemy) or not _visible_actor(actor):
			continue
		var point := _head(canvas, actor)
		if not Rect2(Vector2.ZERO, size).has_point(point):
			continue
		if Debug.is_layer_enabled(&"velocities"):
			_draw_velocity(canvas, actor)
		if not Debug.is_layer_enabled(&"labels"):
			continue
		entries.append(PanelEntry.new(actor, point))
	entries.sort_custom(func(a: PanelEntry, b: PanelEntry) -> bool: return a.head.x < b.head.x)
	_layout(entries)
	for entry in entries:
		if not entry.card.has_area():
			continue
		var card: Rect2 = entry.card
		var head: Vector2 = entry.head - Vector2(0, 6)
		var pin := Vector2(clampf(head.x, card.position.x + 14, card.end.x - 14), clampf(head.y, card.position.y, card.end.y))
		var color := CYAN if entry.actor is Player else ACTIVE
		draw_line(pin, head, color, 1.5, true)
		draw_circle(head, 3, color)
	for entry in entries:
		if entry.card.has_area():
			_draw_card(entry.actor, entry.card)


# Les entrées sont triées de gauche à droite. Centrer chaque groupe
# en bloc évite de perdre les derniers panneaux contre le bord droit.
func _layout(entries: Array[PanelEntry]) -> void:
	var occupied: Array[Rect2] = []
	# Réserver la place des combattants, y compris sur une autre plateforme.
	for entry in entries:
		occupied.append(Rect2(entry.head - Vector2(22, 0), Vector2(44, 80)))
	var capacity := maxi(1, floori((size.x - GAP) / (WIDTH + GAP)))
	var i := 0
	while i < entries.size():
		var first: Vector2 = entries[i].head
		var last := first
		var count := 1
		while count < capacity and i + count < entries.size():
			var next: Vector2 = entries[i + count].head
			if next.x - last.x >= WIDTH + GAP or absf(next.y - first.y) >= HEIGHT + GAP:
				break
			last = next
			count += 1
		var span := count * (WIDTH + GAP) - GAP
		var x := roundf((first.x + last.x - span) * 0.5)
		var y := first.y
		for j in count:
			y = minf(y, entries[i + j].head.y)
		var block := Rect2(clampf(x, GAP, size.x - span - GAP), clampf(y - 136, 114, size.y - 164), span, HEIGHT)
		# Essayer au-dessus du groupe, puis en dessous si le haut est saturé.
		var rows := range(int(block.position.y), 109, -(HEIGHT + GAP))
		rows.append_array(range(int(block.position.y) + HEIGHT + GAP, int(size.y - 71 - HEIGHT), HEIGHT + GAP))
		for row: int in rows:
			var candidate := block
			candidate.position.y = row
			if occupied.any(func(other: Rect2) -> bool: return other.grow(GAP).intersects(candidate)):
				continue
			occupied.append(candidate)
			for j in count:
				var pos := candidate.position + Vector2(j * (WIDTH + GAP), 0)
				entries[i + j].card = Rect2(pos, Vector2(WIDTH, HEIGHT))
			break
		i += count


func _text(at: Vector2, value: String, color := TEXT, width := TRACK, right := false, pixels := 13) -> void:
	draw_string(MONO, at, value, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, width, pixels, color)


func _draw_card(actor: Combatant, box: Rect2) -> void:
	var pos := box.position
	var accent := CYAN if actor is Player else ACTIVE
	var title := "PLAYER" if actor is Player else String(actor.name).to_upper()
	var grunt := actor as GruntScript
	if grunt and grunt.attack_data and grunt.is_attacking():
		var guide: Guide = guides.get(actor.get_instance_id())
		title = "GRUNT / " + grunt.attack_data.display_name.to_upper()
		if guide and guide.simultaneous > 1:
			title = "%d IMPACTS" % guide.simultaneous
		elif guide and guide.impacts.size() > 1:
			title = "SÉRIE ×%d" % guide.impacts.size()
	draw_rect(box, BG)
	draw_rect(box, UiTokens.OUTLINE_VARIANT, false, 1)
	draw_rect(Rect2(pos, Vector2(3, box.size.y)), accent)
	_text(pos + Vector2(10, 17), title, accent, 120, false, 12)
	_text(pos + Vector2(10, 17), "%d / %d HP" % [actor.health.current, actor.health.max_health], MUTED, TRACK, true, 12)
	if grunt:
		_draw_grunt(pos, grunt)
	elif actor is Player:
		_draw_player(pos, actor as Player)
	else:
		_simple(pos, (actor as Enemy).debug_phase(), "HP", float(actor.health.current) / maxi(1, actor.health.max_health), accent)


func _simple(pos: Vector2, label: String, value: String, ratio: float, color: Color) -> void:
	_text(pos + Vector2(10, 39), label, TEXT, 118)
	_text(pos + Vector2(10, 39), value, color, TRACK, true)
	_track(pos, 0, 1, UiTokens.OUTLINE_VARIANT)
	_track(pos, 0, ratio, color)
	_text(pos + Vector2(10, 73), "HITSTOP" if TimeDirector.hitstop_active else "x%.2f" % TimeDirector.bullet_factor, MUTED, TRACK, false, 11)


func _draw_grunt(pos: Vector2, grunt: GruntScript) -> void:
	var timer := grunt.phase_time
	match grunt.current_phase:
		GruntScript.Phase.IDLE:
			var ratio := timer / maxf(0.001, grunt.attack_period)
			_simple(pos, "APPROCHE" if absf(grunt.velocity.x) > 1 else "ATTENTE", "PRÊT" if ratio >= 1 else "CHARGE", ratio, WINDUP)
			return
		GruntScript.Phase.GUARD, GruntScript.Phase.STAGGER:
			var guard := grunt.current_phase == GruntScript.Phase.GUARD
			var total := GruntScript.GUARD_DURATION if guard else grunt.stagger_duration
			_simple(pos, "GARDE" if guard else "ÉTOURDI", "%02d F" % ceili((total - timer) * 60), 1.0 - timer / maxf(0.001, total), CYAN if guard else ACTIVE)
			return
	var guide: Guide = guides.get(grunt.get_instance_id())
	var wind := guide.wind_time if guide else grunt.windup_time
	var end := wind + grunt.active_duration()
	var duration := maxf(0.001, end + grunt.recovery_time)
	var now := timer
	if grunt.current_phase == GruntScript.Phase.ACTIVE:
		now += wind
	elif grunt.current_phase == GruntScript.Phase.RECOVERY:
		now += end
	_track(pos, 0, wind / duration, WINDUP)
	_track(pos, wind / duration, end / duration, UiTokens.OUTLINE_VARIANT)
	if grunt.attack_data:
		for segment in grunt.attack_data.hitbox_frames:
			if segment and segment.rect.has_area() and segment.frame_end >= segment.frame_start:
				var start := wind + maxi(0, segment.frame_start) / 60.0
				var stop := minf(end, wind + (segment.frame_end + 1) / 60.0)
				_track(pos, start / duration, stop / duration, ACTIVE)
	if guide:
		for contact in guide.impacts:
			var point := (wind + contact.time) / duration
			_track(pos, point - 0.005, point + 0.005, TEXT, 48, 12)
	_track(pos, end / duration, 1, REST)
	_legend(pos, ["PRÉPA", "ACTIF", "RÉCUP"], [WINDUP, ACTIVE, REST])
	_cursor(pos, now / duration)
	if guide and guide.cue != Guide.Cue.NONE:
		_draw_guide(pos, guide, wind, duration)
	else:
		var phase := "PRÉPARATION" if grunt.is_winding_up() else "RÉCUPÉRATION"
		if grunt.current_phase == GruntScript.Phase.ACTIVE:
			phase = "ACTIF" if grunt.hitbox.is_active() else "ARMÉ"
		_text(pos + Vector2(10, 39), phase, TEXT, 120)
		_text(pos + Vector2(10, 39), "F%02d" % floori(timer * 60 + 0.00001), MUTED, TRACK, true)


func _world_seconds(ticks: int) -> float:
	var slow := mini(TimeDirector.slow_ticks_remaining(), ticks)
	return (ticks - slow + slow * TimeDirector.bullet_factor) / Engine.physics_ticks_per_second


func _draw_guide(pos: Vector2, guide: Guide, wind: float, duration: float) -> void:
	var cue := guide.cue
	var tint := MUTED
	var label := ""
	match cue:
		Guide.Cue.WAIT:
			label = "PERFECT DANS %02d F" % (guide.impact_ticks - guide.perfect_ticks)
			tint = WINDUP
		Guide.Cue.NOW:
			label = "[%s] DODGE !" % InputPromptManager.action_key(&"dodge")
			tint = PERFECT
		Guide.Cue.SAME_TICK:
			label = "SIMULTANÉ"
		Guide.Cue.LATER:
			label = "FRAPPE SUIVANTE"
		Guide.Cue.OUT_OF_RANGE:
			label = "HORS PORTÉE"
		Guide.Cue.APPROACH:
			label = "EN APPROCHE"
		Guide.Cue.BLOCKED:
			label = "DODGE BLOQUÉ"
		Guide.Cue.FROZEN:
			label = "HITSTOP"
		Guide.Cue.DODGING:
			label = "ESQUIVE EN COURS"
	var hot := cue == Guide.Cue.NOW
	draw_rect(Rect2(pos + Vector2(4, 21), Vector2(WIDTH - 5, 22)), tint if hot else UiTokens.SURFACE_HIGH)
	_text(pos + Vector2(10, 37), label, BG if hot else tint, 151)
	if not guide.impacts.is_empty():
		_text(pos + Vector2(10, 37), "T-%02d" % guide.impact_ticks, BG if hot else TEXT, TRACK, true)
	if cue not in [Guide.Cue.NOW, Guide.Cue.WAIT]:
		return
	var impact := wind + guide.impact_time
	var window := _window_seconds(guide)
	_track(pos, (impact - window) / duration, impact / duration, PERFECT, 45, 3)


func _window_seconds(guide: Guide) -> float:
	var ticks := guide.impact_ticks
	if ticks >= guide.perfect_ticks:
		return _world_seconds(ticks) - _world_seconds(ticks - guide.perfect_ticks)
	return _world_seconds(ticks) + (guide.perfect_ticks - ticks) * TimeDirector.bullet_factor / Engine.physics_ticks_per_second


func _draw_player(pos: Vector2, player: Player) -> void:
	var state := player.state_machine.current_state
	if not state:
		return
	if state is Guide.DodgeProjection.Attack:
		var attack := state as Guide.DodgeProjection.Attack
		var data := attack.attack_data
		var duration := maxf(1, data.duration * 60)
		var first := duration
		_track(pos, 0, 1, REST)
		for segment in data.hitbox_frames:
			if segment:
				first = minf(first, segment.frame_start)
				_track(pos, segment.frame_start / duration, (segment.frame_end + 1) / duration, ACTIVE)
		_track(pos, 0, first / duration, WINDUP)
		_legend(pos, ["PRÉPA", "ACTIF", "RÉCUP"], [WINDUP, ACTIVE, REST])
		# La hitbox commence sa lecture à F0 après l'entrée dans Attack.
		var frame := maxi(0, floori(attack.elapsed * 60.0 + 0.00001) - 1)
		if player.attack_hitbox.playing:
			frame = maxi(0, player.attack_hitbox.last_frame)
		_text(pos + Vector2(10, 39), data.display_name.to_upper(), TEXT, 164)
		_text(pos + Vector2(10, 39), "F%02d" % frame, MUTED, TRACK, true)
		_cursor(pos, frame / duration)
	elif state is Guide.DodgeProjection.Dodge:
		var dodge := state as Guide.DodgeProjection.Dodge
		var m := player.movement
		var duration := maxf(0.001, m.dodge_duration)
		var perfect := minf(m.perfect_window, m.dodge_iframes)
		_track(pos, 0, perfect / duration, PERFECT)
		_track(pos, perfect / duration, m.dodge_iframes / duration, CYAN)
		_track(pos, m.dodge_iframes / duration, 1, REST)
		_legend(pos, ["PERFECT", "INVUL.", "RÉCUP"], [PERFECT, CYAN, REST])
		_text(pos + Vector2(10, 39), "PERFECT !" if dodge.perfect else "DODGE", PERFECT if dodge.perfect else TEXT)
		_text(pos + Vector2(10, 39), "F%02d" % roundi(dodge.elapsed * 60), MUTED, TRACK, true)
		_cursor(pos, dodge.elapsed / duration)
	else:
		var cooldown := player.dodge_cooldown_timer
		var recharge := player.movement.dodge_cooldown
		if player.dodge_chain >= 3:
			recharge += player.movement.dodge_fatigue_delay
		var label := "DODGE PRÊT" if player.can_dodge() else "DODGE —"
		if cooldown > 0:
			label = "DODGE %02d F" % ceili(cooldown * Engine.physics_ticks_per_second)
		elif player.state_machine.is_state(&"hurt") or player.state_machine.is_state(&"wall_slide") \
				or player.state_machine.is_state(&"slide") or player.wall_lock_timer > 0.0:
			label = "DODGE —"
		_simple(pos, String(state.name).to_upper(), label, 1 - cooldown / maxf(0.001, recharge), CYAN)
		var protection := minf(player.movement.perfect_window, player.movement.dodge_iframes)
		var frames := ceili((protection - 0.000001) * Engine.physics_ticks_per_second)
		_text(pos + Vector2(10, 73), "PERFECT  %02d F" % frames, PERFECT, TRACK, true, 11)


func _track(pos: Vector2, start: float, end: float, color: Color, y := 50, height := 8) -> void:
	var left := roundf(clampf(start, 0, 1) * TRACK)
	var right := roundf(clampf(end, 0, 1) * TRACK)
	if right > left:
		draw_rect(Rect2(pos + Vector2(10 + left, y), Vector2(maxf(1, right - left - 1), height)), color)


func _cursor(pos: Vector2, progress: float) -> void:
	var at := pos + Vector2(10 + roundf(TRACK * clampf(progress, 0, 1)), 48)
	draw_rect(Rect2(at - Vector2(2, 0), Vector2(5, 13)), BG)
	draw_rect(Rect2(at, Vector2(2, 13)), Color.WHITE)


func _legend(pos: Vector2, names: Array[String], colors: Array[Color]) -> void:
	for i in 3:
		var at := pos + Vector2(10 + 74 * i, 73)
		draw_rect(Rect2(at - Vector2(0, 7), Vector2(6, 6)), colors[i])
		_text(at + Vector2(10, 0), names[i], MUTED, 60, false, 11)
