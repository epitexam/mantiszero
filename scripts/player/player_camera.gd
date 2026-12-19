extends Camera2D

# Look-ahead : décale légèrement la vue dans la direction du regard du joueur.
# La caméra suit le joueur car elle est enfant de player.tscn ; les limites
# par salle sont appliquées par le LevelManager.

@export var look_ahead := 56.0
@export var smoothing := 4.0

@onready var player: Player = get_parent() as Player


func _process(delta: float) -> void:
	if player == null:
		return
	var target := player.facing * look_ahead
	offset.x = lerpf(offset.x, target, 1.0 - exp(-smoothing * delta))
