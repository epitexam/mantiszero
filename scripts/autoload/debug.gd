extends DebugController

# Autoload "Debug" : adaptateur mince vers DebugController. Le nom et le
# chemin d'autoload restent stables ; toute la logique vit dans
# scripts/debug/ et reste inerte dans les builds release via OS.is_debug_build().
# Le snapshot UI est injecté ici pour que scripts/debug/ ne dépende pas de
# UIRouter.

func _ready() -> void:
	set_ui_snapshot_provider(Callable(UIRouter, "inspect_ui"))
	super._ready()
