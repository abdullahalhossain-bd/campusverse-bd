class_name CvConfirmDialog
extends PanelContainer
## Reusable accessible confirmation dialog emitting confirmed/cancelled intents.

signal confirmed
signal cancelled

var _message_label: Label
var _confirm_button: Button
var _cancel_button: Button
var _localization: LocalizationService
var _message_key: String = ""


func _init(p_localization: LocalizationService = null) -> void:
	_localization = p_localization
	var box := VBoxContainer.new()
	add_child(box)

	_message_label = Label.new()
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_message_label)

	var actions := HBoxContainer.new()
	box.add_child(actions)

	_cancel_button = Button.new()
	_cancel_button.custom_minimum_size = Vector2(UiThemeBuilder.MIN_TOUCH_TARGET_PX * 2.0, UiThemeBuilder.MIN_TOUCH_TARGET_PX)
	_cancel_button.pressed.connect(func() -> void:
		visible = false
		cancelled.emit()
	)
	actions.add_child(_cancel_button)

	_confirm_button = Button.new()
	_confirm_button.custom_minimum_size = Vector2(UiThemeBuilder.MIN_TOUCH_TARGET_PX * 2.0, UiThemeBuilder.MIN_TOUCH_TARGET_PX)
	_confirm_button.pressed.connect(func() -> void:
		visible = false
		confirmed.emit()
	)
	actions.add_child(_confirm_button)

	visible = false
	refresh()


func prompt(message_key: String) -> void:
	_message_key = message_key
	visible = true
	refresh()


func refresh() -> void:
	if _localization != null:
		_message_label.text = _localization.translate(_message_key) if not _message_key.is_empty() else ""
		_cancel_button.text = _localization.translate("common.cancel")
		_confirm_button.text = _localization.translate("common.confirm")
	else:
		_message_label.text = "[%s]" % _message_key
		_cancel_button.text = "[common.cancel]"
		_confirm_button.text = "[common.confirm]"
