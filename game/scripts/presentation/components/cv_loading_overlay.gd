class_name CvLoadingOverlay
extends PanelContainer
## Reusable lightweight loading indicator overlay driven by LocalizationService keys.

var _label: Label
var _message_key: String = "common.loading"
var _localization: LocalizationService


func _init(p_localization: LocalizationService = null) -> void:
	_localization = p_localization
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	visible = false
	refresh()


func show_loading(message_key: String = "common.loading") -> void:
	_message_key = message_key
	visible = true
	refresh()


func hide_loading() -> void:
	visible = false


func refresh() -> void:
	if _label == null:
		return
	if _localization != null:
		_label.text = _localization.translate(_message_key)
	else:
		_label.text = "[%s]" % _message_key
