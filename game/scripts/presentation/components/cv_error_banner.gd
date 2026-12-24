class_name CvErrorBanner
extends PanelContainer
## Reusable error message banner with accessible retry action button.

signal retry_pressed

var _message_label: Label
var _retry_button: Button
var _localization: LocalizationService
var _message_key: String = "common.error_generic"
var _detail_text: String = ""


func _init(p_localization: LocalizationService = null) -> void:
	_localization = p_localization
	var row := VBoxContainer.new()
	add_child(row)

	_message_label = Label.new()
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_message_label)

	_retry_button = Button.new()
	_retry_button.custom_minimum_size = Vector2(UiThemeBuilder.MIN_TOUCH_TARGET_PX * 2.0, UiThemeBuilder.MIN_TOUCH_TARGET_PX)
	_retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	row.add_child(_retry_button)

	visible = false
	refresh()


func show_error(message_key: String, detail: String = "") -> void:
	_message_key = message_key
	_detail_text = detail
	visible = true
	refresh()


func clear_error() -> void:
	visible = false
	_detail_text = ""


func refresh() -> void:
	if _localization != null:
		var base: String = _localization.translate(_message_key)
		_message_label.text = "%s\n%s" % [base, _detail_text] if not _detail_text.is_empty() else base
		_retry_button.text = _localization.translate("common.retry")
	else:
		_message_label.text = "[%s]" % _message_key
		_retry_button.text = "[common.retry]"
