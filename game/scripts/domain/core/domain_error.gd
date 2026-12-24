class_name DomainError
extends RefCounted
## Immutable value object representing a single domain validation or rule failure.

var code: String
var field: String
var message: String


func _init(p_code: String, p_field: String, p_message: String) -> void:
	code = p_code
	field = p_field
	message = p_message


func to_string_message() -> String:
	if field.is_empty():
		return "[%s] %s" % [code, message]
	return "[%s] %s: %s" % [code, field, message]
