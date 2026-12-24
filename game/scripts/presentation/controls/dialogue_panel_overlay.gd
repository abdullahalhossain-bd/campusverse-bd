class_name DialoguePanelOverlay
extends Control
## Lightweight mobile-first dialogue UI overlay (Presentation layer only).
## Displays speaker name, localized Bangla/English body, and touch-friendly options.

signal option_selected(option_id: String)
signal close_requested()

var _locale: String = "bn"
var _panel: PanelContainer = null
var _speaker_label: Label = null
var _body_label: Label = null
var _options_box: VBoxContainer = null
var _close_btn: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	visible = false


func set_locale(p_locale: String) -> void:
	_locale = "en" if p_locale == "en" else "bn"


func show_node(
	speaker_name: String,
	body: LocalizedText,
	options: Array[DialogueOption]
) -> void:
	if _speaker_label == null:
		return
	_speaker_label.text = speaker_name
	_body_label.text = body.get_text(_locale) if body != null else ""

	for child: Node in _options_box.get_children():
		_options_box.remove_child(child)
		child.free()

	for opt: DialogueOption in options:
		if opt == null:
			continue
		var btn := Button.new()
		btn.text = opt.label.get_text(_locale) if opt.label != null else opt.option_id
		btn.custom_minimum_size = Vector2(0.0, 52.0)
		var captured_id: String = opt.option_id
		btn.pressed.connect(func() -> void:
			option_selected.emit(captured_id)
		)
		_options_box.add_child(btn)

	_close_btn.text = "Close" if _locale == "en" else "বন্ধ করুন"
	visible = true


func hide_dialogue() -> void:
	visible = false


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "DialoguePanel"
	_panel.anchor_left = 0.06
	_panel.anchor_right = 0.94
	_panel.anchor_top = 0.56
	_panel.anchor_bottom = 0.96
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	_speaker_label = Label.new()
	_speaker_label.name = "SpeakerLabel"
	col.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.name = "BodyLabel"
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_body_label)

	_options_box = VBoxContainer.new()
	_options_box.name = "OptionsContainer"
	_options_box.add_theme_constant_override("separation", 8)
	col.add_child(_options_box)

	_close_btn = Button.new()
	_close_btn.name = "CloseButton"
	_close_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_close_btn.pressed.connect(func() -> void:
		close_requested.emit()
	)
	col.add_child(_close_btn)
