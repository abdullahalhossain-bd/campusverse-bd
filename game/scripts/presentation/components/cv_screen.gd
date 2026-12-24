class_name CvScreen
extends Control
## Base Control for all registered Presentation screens with explicit lifecycle hooks.

var screen_id: String = ""
var current_state: UiState = UiState.idle()
var localization: LocalizationService = null
var entered_count: int = 0
var exited_count: int = 0


func setup(p_screen_id: String, p_localization: LocalizationService = null) -> void:
	screen_id = p_screen_id
	localization = p_localization
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if localization != null and not localization.language_changed.is_connected(_on_language_changed):
		localization.language_changed.connect(_on_language_changed)


func on_enter() -> void:
	entered_count += 1
	refresh_translations()


func on_exit() -> void:
	exited_count += 1
	if localization != null and localization.language_changed.is_connected(_on_language_changed):
		localization.language_changed.disconnect(_on_language_changed)


func apply_state(state: UiState) -> void:
	current_state = state if state != null else UiState.idle()


func refresh_translations() -> void:
	pass


func _on_language_changed(_new_language: DomainEnums.LanguageCode) -> void:
	refresh_translations()
