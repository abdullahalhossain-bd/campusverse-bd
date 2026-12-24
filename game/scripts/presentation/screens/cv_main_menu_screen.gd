class_name CvMainMenuScreen
extends CvScreen
## Lightweight, mobile-first Main Menu foundation screen.
## Emits intent signals; contains zero persistence or gameplay logic.

signal enter_campus_requested
signal settings_requested
signal language_toggle_requested

var title_label: Label
var play_button: Button
var settings_button: Button
var language_button: Button
var loading_overlay: CvLoadingOverlay
var error_banner: CvErrorBanner


func _init(p_localization: LocalizationService = null) -> void:
	setup("main_menu", p_localization)
	_build_ui()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(layout)

	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(title_label)

	play_button = _make_button(func() -> void: enter_campus_requested.emit())
	layout.add_child(play_button)

	settings_button = _make_button(func() -> void: settings_requested.emit())
	layout.add_child(settings_button)

	language_button = _make_button(func() -> void:
		if localization != null:
			localization.toggle_language()
		language_toggle_requested.emit()
	)
	layout.add_child(language_button)

	loading_overlay = CvLoadingOverlay.new(localization)
	layout.add_child(loading_overlay)

	error_banner = CvErrorBanner.new(localization)
	layout.add_child(error_banner)

	refresh_translations()


func apply_state(state: UiState) -> void:
	super.apply_state(state)
	if loading_overlay != null:
		if current_state.is_loading():
			loading_overlay.show_loading(current_state.message_key)
		else:
			loading_overlay.hide_loading()
	if error_banner != null:
		if current_state.is_error():
			error_banner.show_error(current_state.message_key, current_state.detail_text)
		else:
			error_banner.clear_error()


func refresh_translations() -> void:
	if localization == null:
		return
	title_label.text = localization.translate("app.title")
	play_button.text = localization.translate("menu.play")
	settings_button.text = localization.translate("menu.settings")
	language_button.text = localization.translate("menu.language")
	if loading_overlay != null:
		loading_overlay.refresh()
	if error_banner != null:
		error_banner.refresh()


func _make_button(handler: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(UiThemeBuilder.MIN_TOUCH_TARGET_PX * 4.0, UiThemeBuilder.MIN_TOUCH_TARGET_PX)
	btn.pressed.connect(handler)
	return btn
