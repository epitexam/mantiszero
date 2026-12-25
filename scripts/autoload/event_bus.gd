extends Node

# Bus central de signaux transverses entre systèmes.
# Déclarer ici les signaux partagés (HUD, audio, score, caméra...)
# plutôt que de coupler directement les nœuds entre eux.

# EventBus centralise des signaux consommés par d'autres scripts : le
# warning UNUSED_SIGNAL est un faux positif dans ce cas.
@warning_ignore("unused_signal")
signal perfect_dodge_performed(result: HitResult)
@warning_ignore("unused_signal")
signal hit_resolved(result: HitResult)
@warning_ignore("unused_signal")
signal player_died
@warning_ignore("unused_signal")
signal mission_completed(stats: Dictionary[StringName, int])
@warning_ignore("unused_signal")
signal controller_disconnected
@warning_ignore("unused_signal")
signal result_opened
@warning_ignore("unused_signal")
signal result_closed
@warning_ignore("unused_signal")
signal debug_layer_requested(visible: bool)
@warning_ignore("unused_signal")
signal travel_failed(message: String, fatal: bool)
@warning_ignore("unused_signal")
signal ui_blocking_changed(blocked: bool)
