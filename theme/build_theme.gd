extends SceneTree

# Génère les FontVariation et le Theme global MANTISZERO.
# Usage : godot --headless --script theme/build_theme.gd
# Les tokens viennent de scripts/ui/ui_tokens.gd (source de vérité).

const FONT_DIR := "res://assets/fonts/"
const THEME_PATH := "res://theme/mantiszero_theme.tres"

var _wght: int


func _initialize() -> void:
	_wght = TextServerManager.get_primary_interface().name_to_tag("wght")

	var unbounded: Font = _font_variation("unbounded_extra_bold", "Unbounded[wght].ttf", 800.0)
	var unbounded_black: Font = _font_variation("unbounded_black", "Unbounded[wght].ttf", 900.0)
	var grotesk: Font = _font_variation("space_grotesk_bold", "SpaceGrotesk[wght].ttf", 700.0)
	var mono: Font = load(FONT_DIR + "SpaceMono-Bold.ttf") as Font
	if unbounded == null or unbounded_black == null or grotesk == null or mono == null:
		push_error("build_theme : polices manquantes dans " + FONT_DIR)
		quit(1)
		return

	var theme := Theme.new()
	theme.default_font = grotesk
	theme.default_font_size = UiTokens.FONT_BODY

	# --- Boutons ---
	_button(theme, &"Button", grotesk, UiTokens.FONT_LABEL_LG,
			UiTokens.SURFACE_CONTAINER, UiTokens.OUTLINE, UiTokens.ON_SURFACE)
	_button(theme, &"MenuButtonPrimary", grotesk, UiTokens.FONT_LABEL_LG,
			UiTokens.PRIMARY, UiTokens.PRIMARY, UiTokens.ON_PRIMARY)
	_button(theme, &"MenuButtonSecondary", grotesk, UiTokens.FONT_LABEL_LG,
			UiTokens.SURFACE_CONTAINER, UiTokens.OUTLINE, UiTokens.ON_SURFACE)
	_button(theme, &"MenuButtonIcon", grotesk, UiTokens.FONT_LABEL_SM,
			UiTokens.SURFACE_CONTAINER, UiTokens.OUTLINE, UiTokens.ON_SURFACE)
	# Rangées de menu : filet bas unique (les maquettes utilisent divide-y,
	# pas un encadrement par bouton → pas de double bordure entre deux items).
	var primary_normal := _style(UiTokens.PRIMARY, UiTokens.OUTLINE_VARIANT, 0, 16, 12)
	primary_normal.border_width_bottom = 1
	theme.set_stylebox(&"normal", &"MenuButtonPrimary", primary_normal)
	var secondary_normal := _style(UiTokens.SURFACE_CONTAINER, UiTokens.OUTLINE_VARIANT, 0, 16, 12)
	secondary_normal.border_width_bottom = 1
	theme.set_stylebox(&"normal", &"MenuButtonSecondary", secondary_normal)
	_button(theme, &"ToggleCell", mono, UiTokens.FONT_LABEL_SM,
			UiTokens.SURFACE_LOWEST, UiTokens.OUTLINE, UiTokens.ON_SURFACE_VARIANT)
	_button(theme, &"ToggleCellActive", mono, UiTokens.FONT_LABEL_SM,
			UiTokens.PRIMARY, UiTokens.PRIMARY, UiTokens.ON_PRIMARY)
	_button(theme, &"SegmentCell", mono, UiTokens.FONT_LABEL_SM,
			UiTokens.SURFACE_LOWEST, UiTokens.OUTLINE, UiTokens.ON_SURFACE_VARIANT)
	_button(theme, &"SegmentCellActive", mono, UiTokens.FONT_LABEL_SM,
			UiTokens.PRIMARY, UiTokens.PRIMARY, UiTokens.ON_PRIMARY)
	_sector_variation(theme, &"SectorCard", false)
	_sector_variation(theme, &"SectorCardActive", true)

	# --- Panneaux utilitaires ---
	theme.set_type_variation(&"InsetPanel", &"PanelContainer")
	theme.set_stylebox(&"panel", &"InsetPanel",
			_style(UiTokens.SURFACE_LOWEST, UiTokens.OUTLINE, 1, 12, 8))
	theme.set_type_variation(&"Rule", &"Panel")
	theme.set_stylebox(&"panel", &"Rule",
			_style(UiTokens.OUTLINE_VARIANT, UiTokens.OUTLINE_VARIANT, 0, 0, 0))
	theme.set_type_variation(&"MeterSegment", &"Panel")
	theme.set_stylebox(&"panel", &"MeterSegment",
			_style(UiTokens.SURFACE_LOWEST, UiTokens.OUTLINE_VARIANT, 1, 0, 0))
	theme.set_type_variation(&"MeterSegmentActive", &"Panel")
	theme.set_stylebox(&"panel", &"MeterSegmentActive",
			_style(UiTokens.PRIMARY, UiTokens.ON_SURFACE, 1, 0, 0))

	# --- Panneaux ---
	var panel_bg := UiTokens.SURFACE
	panel_bg.a = 0.97
	theme.set_type_variation(&"MenuPanel", &"PanelContainer")
	var panel := _style(panel_bg, UiTokens.OUTLINE, 1, 1, 1)
	panel.shadow_color = Color(0, 0, 0, 0.55)
	panel.shadow_size = 12
	panel.shadow_offset = Vector2(0, 6)
	theme.set_stylebox(&"panel", &"MenuPanel", panel)
	theme.set_type_variation(&"Notice", &"PanelContainer")
	var notice := _style(UiTokens.SURFACE_LOWEST, UiTokens.PRIMARY, 1, 6, 4)
	notice.border_width_left = 6
	theme.set_stylebox(&"panel", &"Notice", notice)
	for state: StringName in [&"scroll", &"grabber", &"grabber_highlight", &"grabber_pressed"]:
		var color := UiTokens.SURFACE_HIGH if state == &"scroll" else UiTokens.OUTLINE
		if state in [&"grabber_highlight", &"grabber_pressed"]:
			color = UiTokens.PRIMARY
		theme.set_stylebox(state, &"VScrollBar", _style(color, color, 0, 4, 0))
	theme.set_stylebox(&"panel", &"PanelContainer",
			_style(UiTokens.SURFACE, UiTokens.OUTLINE, 1, 0, 0))
	theme.set_type_variation(&"DebugPanel", &"PanelContainer")
	theme.set_stylebox(&"panel", &"DebugPanel",
			_style(UiTokens.SURFACE, UiTokens.OUTLINE, 1, 8, 4))

	# --- Labels ---
	_label(theme, &"DisplayXL", unbounded_black, UiTokens.FONT_DISPLAY_XL, UiTokens.ON_SURFACE)
	_label(theme, &"DisplayLG", unbounded, UiTokens.FONT_DISPLAY_LG, UiTokens.ON_SURFACE)
	_label(theme, &"HeadlineLG", unbounded, UiTokens.FONT_HEADLINE_LG, UiTokens.ON_SURFACE)
	_label(theme, &"HeadlineMD", unbounded, UiTokens.FONT_HEADLINE_MD, UiTokens.ON_SURFACE)
	_label(theme, &"BodyMD", grotesk, UiTokens.FONT_BODY, UiTokens.ON_SURFACE)
	_label(theme, &"LabelLG", grotesk, UiTokens.FONT_LABEL_LG, UiTokens.ON_SURFACE)
	_label(theme, &"MonoTelemetry", mono, UiTokens.FONT_LABEL_SM, UiTokens.ON_SURFACE_VARIANT)
	_label(theme, &"LabelLGInverted", grotesk, UiTokens.FONT_LABEL_LG, UiTokens.ON_PRIMARY)
	_label(theme, &"MonoTelemetryInverted", mono, UiTokens.FONT_LABEL_SM, UiTokens.ON_PRIMARY)
	_label(theme, &"HeadlineMDInverted", unbounded, UiTokens.FONT_HEADLINE_MD, UiTokens.ON_PRIMARY)
	_label(theme, &"ErrorLabel", mono, UiTokens.FONT_LABEL_SM, UiTokens.ERROR)
	_label(theme, &"SectionTitle", mono, UiTokens.FONT_LABEL_SM, UiTokens.ON_SURFACE_VARIANT)
	_label(theme, &"DebugHeader", mono, UiTokens.FONT_LABEL_SM, UiTokens.ON_SURFACE)
	_label(theme, &"DebugValue", mono, UiTokens.FONT_LABEL_SM, UiTokens.ON_SURFACE_VARIANT)
	_label(theme, &"DebugValueMuted", mono, UiTokens.FONT_LABEL_SM, UiTokens.OUTLINE)
	_label(theme, &"DebugValueWarn", mono, UiTokens.FONT_LABEL_SM, UiTokens.DEBUG_WARN)
	_label(theme, &"DebugValueError", mono, UiTokens.FONT_LABEL_SM, UiTokens.ERROR)
	_label(theme, &"BadgeNumeric", mono, UiTokens.FONT_LABEL_SM, UiTokens.ON_PRIMARY)
	theme.set_stylebox(&"normal", &"BadgeNumeric",
			_style(UiTokens.PRIMARY, UiTokens.PRIMARY, 0, 8, 4))

	theme.set_color(&"font_color", &"Label", UiTokens.ON_SURFACE)
	theme.set_font(&"font", &"Label", grotesk)
	theme.set_constant(&"outline_size", &"Button", 0)
	theme.set_constant(&"h_separation", &"Button", 8)

	var err := ResourceSaver.save(theme, THEME_PATH)
	if err != OK:
		push_error("build_theme : impossible d'écrire %s (%d)" % [THEME_PATH, err])
		quit(1)
		return
	print("Theme généré : ", THEME_PATH)
	quit(0)


func _font_variation(resource_name: String, file: String, weight: float) -> Font:
	var base := load(FONT_DIR + file) as FontFile
	if base == null:
		return null
	var path := FONT_DIR + resource_name + ".tres"
	var variation := FontVariation.new()
	variation.base_font = base
	variation.variation_opentype = {_wght: weight}
	var err := ResourceSaver.save(variation, path)
	if err != OK:
		return variation
	return load(path) as Font


func _style(bg: Color, border: Color, width: int = 1,
		margin_h: int = 16, margin_v: int = 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(0)
	box.anti_aliasing = false
	box.shadow_size = 0
	box.content_margin_left = margin_h
	box.content_margin_right = margin_h
	box.content_margin_top = margin_v
	box.content_margin_bottom = margin_v
	return box


func _button(theme: Theme, type: StringName, font: Font, font_size: int,
		normal_bg: Color, normal_border: Color, normal_fg: Color) -> void:
	if type != &"Button":
		theme.set_type_variation(type, &"Button")
	theme.set_font(&"font", type, font)
	theme.set_font_size(&"font_size", type, font_size)
	theme.set_stylebox(&"normal", type,
			_style(normal_bg, normal_border, 1, 16, 12))
	theme.set_stylebox(&"hover", type,
			_style(UiTokens.ON_SURFACE, UiTokens.ON_SURFACE, 1, 16, 12))
	var focus := _style(UiTokens.PRIMARY, UiTokens.PRIMARY, 2, 16, 12)
	focus.border_color = UiTokens.SURFACE_LOWEST
	focus.border_width_left = 5
	focus.expand_margin_left = -3
	focus.expand_margin_right = -3
	focus.expand_margin_top = -3
	focus.expand_margin_bottom = -3
	theme.set_stylebox(&"focus", type, focus)
	theme.set_stylebox(&"pressed", type,
			_style(UiTokens.SECONDARY, UiTokens.PRIMARY, 2, 16, 12))
	theme.set_stylebox(&"disabled", type,
			_style(UiTokens.SURFACE_LOWEST, UiTokens.OUTLINE_VARIANT, 1, 16, 12))
	theme.set_color(&"font_color", type, normal_fg)
	theme.set_color(&"font_hover_color", type, UiTokens.SURFACE)
	theme.set_color(&"font_focus_color", type, UiTokens.ON_PRIMARY)
	theme.set_color(&"font_pressed_color", type, UiTokens.ON_PRIMARY)
	theme.set_color(&"font_disabled_color", type, UiTokens.ON_SURFACE_VARIANT)
	theme.set_color(&"font_outline_color", type, UiTokens.SURFACE)
	theme.set_constant(&"outline_size", type, 0)


func _label(theme: Theme, type: StringName, font: Font, font_size: int,
		color: Color) -> void:
	theme.set_type_variation(type, &"Label")
	theme.set_font(&"font", type, font)
	theme.set_font_size(&"font_size", type, font_size)
	theme.set_color(&"font_color", type, color)


func _sector_variation(theme: Theme, type: StringName, active: bool) -> void:
	theme.set_type_variation(type, &"Button")
	theme.set_font(&"font", type, theme.default_font)
	theme.set_font_size(&"font_size", type, UiTokens.FONT_BODY)
	var base_bg := UiTokens.PRIMARY if active else UiTokens.SURFACE_CONTAINER
	var base_fg := UiTokens.ON_PRIMARY if active else UiTokens.ON_SURFACE
	theme.set_stylebox(&"normal", type, _row_style(base_bg, UiTokens.OUTLINE_VARIANT, 0))
	theme.set_stylebox(&"hover", type, _row_style(UiTokens.ON_SURFACE, UiTokens.ON_SURFACE, 0))
	theme.set_stylebox(&"focus", type, _row_style(UiTokens.PRIMARY, UiTokens.PRIMARY, 2))
	theme.set_stylebox(&"pressed", type, _row_style(UiTokens.SECONDARY, UiTokens.PRIMARY, 2))
	theme.set_stylebox(&"disabled", type,
			_row_style(UiTokens.SURFACE_LOWEST, UiTokens.OUTLINE_VARIANT, 0))
	theme.set_color(&"font_color", type, base_fg)
	theme.set_color(&"font_hover_color", type, UiTokens.SURFACE)
	theme.set_color(&"font_focus_color", type, UiTokens.ON_PRIMARY)
	theme.set_color(&"font_pressed_color", type, UiTokens.ON_PRIMARY)
	theme.set_color(&"font_disabled_color", type, UiTokens.ON_SURFACE_VARIANT)


# Rangée de liste : filet bas uniquement en état normal, bordure pleine au focus.
func _row_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := _style(bg, border, width, 8, 4)
	if width == 0:
		box.border_width_bottom = 1
	return box
