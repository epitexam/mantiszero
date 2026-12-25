class_name PlayerVisualState
extends RefCounted

# Teinte du corps selon la garde, la fenêtre de parade et les i-frames.
# Aucun accès au nœud visuel : le joueur applique la couleur retournée.

const PARADE := Color(1.0, 0.85, 0.3)
const GUARD := Color(0.45, 0.7, 1.0)
const INVULNERABLE := Color(0.7, 0.9, 1.0, 0.8)
const NORMAL := Color.WHITE


func color(guarding: bool, parry_left: float, invulnerable: bool) -> Color:
	if guarding:
		return PARADE if parry_left > 0 else GUARD
	return INVULNERABLE if invulnerable else NORMAL
