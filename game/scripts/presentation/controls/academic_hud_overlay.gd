class_name AcademicHudOverlay
extends Control
## Mobile-first Presentation overlay for Timetable, Attendance, Exams, and GPA summary.
## Displays formatted data only; contains zero academic business logic.

var _locale: String = "bn"
var _title_label: Label = null
var _content_label: Label = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func set_locale(p_locale: String) -> void:
	_locale = "en" if p_locale == "en" else "bn"


func show_section(title_text: String, lines: Array[String]) -> void:
	if _title_label == null:
		return
	_title_label.text = title_text
	_content_label.text = "\n".join(lines)
	visible = true


func hide_panel() -> void:
	visible = false


func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.name = "AcademicPanel"
	panel.anchor_left = 0.56
	panel.anchor_right = 0.97
	panel.anchor_top = 0.03
	panel.anchor_bottom = 0.40
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)

	_title_label = Label.new()
	_title_label.name = "AcademicTitle"
	col.add_child(_title_label)

	_content_label = Label.new()
	_content_label.name = "AcademicContent"
	_content_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_content_label)
