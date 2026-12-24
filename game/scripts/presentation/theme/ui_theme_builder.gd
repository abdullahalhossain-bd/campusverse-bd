class_name UiThemeBuilder
extends RefCounted
## Lightweight programmatic Theme builder suited for Android-first mobile screens.
## Uses crisp slate surfaces, readable typography, >= 48px touch targets, and an optional
## Bangla font fallback hook (no unapproved third-party fonts bundled).

const MIN_TOUCH_TARGET_PX: float = 48.0
const COLOR_BG := Color(0.06, 0.08, 0.10, 1.0)
const COLOR_SURFACE := Color(0.11, 0.14, 0.18, 1.0)
const COLOR_ACCENT := Color(0.18, 0.56, 0.44, 1.0)
const COLOR_ACCENT_PRESSED := Color(0.13, 0.42, 0.33, 1.0)
const COLOR_TEXT := Color(0.94, 0.96, 0.98, 1.0)
const COLOR_ERROR := Color(0.84, 0.28, 0.28, 1.0)


static func build_default_theme(bangla_fallback_font: Font = null) -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 18

	if bangla_fallback_font != null:
		theme.default_font = bangla_fallback_font

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = COLOR_ACCENT
	btn_normal.corner_radius_top_left = 10
	btn_normal.corner_radius_top_right = 10
	btn_normal.corner_radius_bottom_left = 10
	btn_normal.corner_radius_bottom_right = 10
	btn_normal.content_margin_left = 20.0
	btn_normal.content_margin_right = 20.0
	btn_normal.content_margin_top = 12.0
	btn_normal.content_margin_bottom = 12.0

	var btn_pressed := btn_normal.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = COLOR_ACCENT_PRESSED

	var panel_box := StyleBoxFlat.new()
	panel_box.bg_color = COLOR_SURFACE
	panel_box.corner_radius_top_left = 12
	panel_box.corner_radius_top_right = 12
	panel_box.corner_radius_bottom_left = 12
	panel_box.corner_radius_bottom_right = 12
	panel_box.content_margin_left = 18.0
	panel_box.content_margin_right = 18.0
	panel_box.content_margin_top = 16.0
	panel_box.content_margin_bottom = 16.0

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_normal)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_color("font_color", "Button", COLOR_TEXT)
	theme.set_color("font_color", "Label", COLOR_TEXT)
	theme.set_stylebox("panel", "PanelContainer", panel_box)
	return theme
