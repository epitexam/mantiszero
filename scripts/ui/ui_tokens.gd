class_name UiTokens
extends RefCounted

# Source de vérité des tokens du design system MANTISZERO.
# Les maquettes HTML/Tailwind de templates_menu servent de référence visuelle ;
# ce script traduit leurs tokens en constantes GDScript consommées par
# theme/build_theme.gd et par les composants d'interface.

# --- Couleurs (mode sombre, défaut du jeu) ---
const SURFACE := Color("#141313")
const SURFACE_LOWEST := Color("#0E0E0E")
const SURFACE_LOW := Color("#1C1B1B")
const SURFACE_CONTAINER := Color("#201F1F")
const SURFACE_HIGH := Color("#2B2A29")
const ON_SURFACE := Color("#E5E2E1")
const ON_SURFACE_VARIANT := Color("#C6C7C0")
const OUTLINE := Color("#90918B")
const OUTLINE_VARIANT := Color("#464742")
const PRIMARY := Color("#E5E2E1")
const ON_PRIMARY := Color("#141313")
const SECONDARY := Color("#C9C6C4")
const ON_SECONDARY := Color("#141313")
const ERROR := Color("#FFB4AB")
const ON_ERROR := Color("#690005")

# Couleurs sémantiques réservées au panneau de debug monde (N08).
const DEBUG_HURTBOX := Color("#22C55E")
const DEBUG_PUSHBOX := Color("#3B82F6")
const DEBUG_HITBOX := Color("#F97316")
const DEBUG_PERCEPTION := Color("#22D3EE")
const DEBUG_ANCHOR := Color("#FACC15")
const DEBUG_WARN := Color("#FACC15")

# --- Espacements (grille 8 px, 4 px pour les micro-espacements) ---
const SPACE_XS := 4
const SPACE_SM := 8
const SPACE_MD := 16
const SPACE_LG := 24
const SPACE_XL := 32
const SPACE_SECTION := 40
const PAGE_MARGIN := 24

# --- Typographie (tailles en px au viewport de référence) ---
const FONT_DISPLAY_XL := 64
const FONT_DISPLAY_LG := 40
const FONT_HEADLINE_LG := 24
const FONT_HEADLINE_MD := 18
const FONT_BODY := 15
const FONT_LABEL_LG := 16
const FONT_LABEL_SM := 12
const MIN_TARGET_HEIGHT := 44
const MENU_ROW_HEIGHT := 52

# --- Cinématique ---
const MOTION_STATE := 0.06
const MOTION_ENTER := 0.14

# --- Responsive ---
const BREAKPOINT_COMPACT_WIDTH := 960
const BREAKPOINT_COMPACT_HEIGHT := 680
const PANEL_MAX_WIDTH := 640
const PANEL_MAX_WIDTH_WIDE := 768


static func is_compact(viewport_size: Vector2i) -> bool:
	return viewport_size.x < BREAKPOINT_COMPACT_WIDTH or viewport_size.y < BREAKPOINT_COMPACT_HEIGHT
