@tool
extends EditorPlugin

# Les polices ne sont pas encore importées lors de l'activation des extensions.
# La première scène ouverte vient après l'import, y compris sur un clone vierge.
func _enter_tree() -> void:
	if EditorInterface.get_edited_scene_root():
		_apply_theme()
	else:
		scene_changed.connect(_apply_theme.unbind(1), CONNECT_ONE_SHOT)


func _apply_theme() -> void:
	var theme := load("res://theme/mantiszero_theme.tres") as Theme
	if theme:
		ThemeDB.get_project_theme().merge_with(theme)
