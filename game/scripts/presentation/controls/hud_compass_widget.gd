class_name HudCompassWidget
extends Control
## Sleek circular translucent compass HUD widget matching the user's top-right campus reference.

var heading_deg: float = 0.0
var _bg: Panel = null
var _label_n: Label = null
var _label_e: Label = null
var _label_s: Label = null
var _label_w: Label = null
var _arrow: Label = null


func _ready() -> void:
	custom_minimum_size = Vector2(96.0, 96.0)
	size = Vector2(96.0, 96.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func set_heading_deg(p_deg: float) -> void:
	heading_deg = wrapf(p_deg, 0.0, 360.0)
	if _arrow != null:
		_arrow.rotation_degrees = -heading_deg


func _build_ui() -> void:
	_bg = Panel.new()
	_bg.size = Vector2(96.0, 96.0)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.11, 0.58)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.95, 0.95, 0.95, 0.25)
	sb.corner_radius_top_left = 48
	sb.corner_radius_top_right = 48
	sb.corner_radius_bottom_left = 48
	sb.corner_radius_bottom_right = 48
	_bg.add_theme_stylebox_override("panel", sb)
	add_child(_bg)

	_label_n = _make_cardinal("N", Vector2(40.0, 4.0))
	_label_s = _make_cardinal("S", Vector2(42.0, 72.0))
	_label_w = _make_cardinal("W", Vector2(6.0, 38.0))
	_label_e = _make_cardinal("E", Vector2(76.0, 38.0))

	_arrow = Label.new()
	_arrow.text = "▲"
	_arrow.modulate = Color(0.96, 0.80, 0.22, 1.0) # Warm yellow player marker
	_arrow.position = Vector2(40.0, 36.0)
	_arrow.pivot_offset = Vector2(8.0, 10.0)
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arrow)


func _make_cardinal(letter: String, pos: Vector2) -> Label:
	var lbl := Label.new()
	lbl.text = letter
	lbl.position = pos
	lbl.modulate = Color(0.94, 0.96, 0.98, 0.92)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)
	return lbl
