extends RefCounted

# Table des raccourcis physiques du panneau debug (hors actions InputMap
# dédiées comme debug_toggle). Les touches 1-6 choisissent un profil caméra.

const ACTION_BY_KEY: Dictionary[int, StringName] = {
	KEY_F11: &"toggle_mode",
	KEY_F10: &"cycle_section",
	KEY_F1: &"toggle_boxes",
	KEY_F2: &"toggle_labels",
	KEY_F4: &"toggle_velocities",
	KEY_F12: &"toggle_ai",
	KEY_F6: &"toggle_pause",
	KEY_INSERT: &"step_once",
	KEY_PAGEUP: &"browse_newer",
	KEY_PAGEDOWN: &"browse_older",
	KEY_END: &"browse_oldest",
	KEY_F7: &"focus_filter",
	KEY_F8: &"reopen_all",
	KEY_F5: &"quick_save",
	KEY_F9: &"quick_load",
}


static func action_for(keycode: int) -> StringName:
	return ACTION_BY_KEY.get(keycode, &"")


static func camera_profile_for(keycode: int) -> int:
	var slot := keycode - KEY_1
	return slot if slot >= 0 and slot <= 6 else -1
