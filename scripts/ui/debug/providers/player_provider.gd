class_name PlayerProvider
extends DebugProvider

# Télémétrie du joueur, lue via le groupe "player" (aucune dépendance de scène).

func get_id() -> StringName:
	return &"player"


func get_title() -> String:
	return "PLAYER STATE"


func collect() -> Array[DebugRow]:
	var rows: Array[DebugRow] = []
	var player := _get_player()
	if player == null:
		rows.append(DebugRow.make("PLAYER", "NOT FOUND", DebugRow.Tone.ERROR))
		return rows
	rows.append(DebugRow.make("STATE", _state_name(player)))
	rows.append(DebugRow.make("VELOCITY", "(%.0f, %.0f)" % [player.velocity.x, player.velocity.y]))
	rows.append(DebugRow.make("ON FLOOR", str(player.is_on_floor())))
	rows.append(DebugRow.make("BUFFER", player.input_buffer.debug_text()))
	rows.append(DebugRow.make("COYOTE / I-FRAMES",
		"%.2f / %.2f" % [player.coyote_timer, player.invulnerability.get_remaining()]))
	rows.append(DebugRow.make("WALL",
		"SIDE %d  COYOTE %.2f" % [player.wall_dir, player.wall_coyote_timer]))
	rows.append(DebugRow.make("FACING", str(player.facing.direction)))
	rows.append(DebugRow.make("AIR JUMPS / DASHES",
		"%d / %d" % [player.air_jumps_left, player.air_dashes_left]))
	rows.append(DebugRow.make("AIR DODGE / CHAIN", "%d / %d" % [player.air_dodges_left, player.dodge_chain]))
	rows.append(DebugRow.make("DASH / DODGE CD",
		"%.2f / %.2f" % [player.dash_cooldown_timer, player.dodge_cooldown_timer]))
	var health_ratio := (
		float(player.health.current) / float(player.health.max_health)
		if player.health.max_health > 0 else 1.0)
	rows.append(DebugRow.make("HEALTH",
		"%d / %d" % [player.health.current, player.health.max_health],
		DebugRow.Tone.ERROR if health_ratio < 0.3 else DebugRow.Tone.NORMAL))
	rows.append(DebugRow.make("RIPOSTE", "%d ms" % roundi(player.riposte_left * 1000)))
	var flow := player.flow
	rows.append(DebugRow.make("PARRY / CONFIRM", "%d / %d ms" % [
		roundi(flow.parry_left * 1000), roundi(flow.confirm_left * 1000)]))
	rows.append(DebugRow.make("GUARD / AIR", "%d / %d" % [flow.guard, flow.air_left]))
	rows.append(DebugRow.make("STYLE / TENSION", "%s / %d" % [flow.rank(), flow.tension]))
	rows.append(DebugRow.make("COMBO",
		player.combo.attack.display_name if player.combo.attack != null else "—"))
	return rows


func _get_player() -> Player:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.get_first_node_in_group(GameGroups.PLAYER) as Player


func _state_name(player: Player) -> String:
	if player.state_machine != null and player.state_machine.current_state != null:
		return String(player.state_machine.current_state.name)
	return "?"
