class_name ValidationResult
extends RefCounted
## Aggregate result returned by domain validation checks without throwing exceptions.

var _errors: Array[DomainError] = []


static func ok() -> ValidationResult:
	return ValidationResult.new()


static func fail(code: String, field: String, message: String) -> ValidationResult:
	var result := ValidationResult.new()
	result.add_error(code, field, message)
	return result


func is_valid() -> bool:
	return _errors.is_empty()


func errors() -> Array[DomainError]:
	return _errors.duplicate()


func error_count() -> int:
	return _errors.size()


func add_error(code: String, field: String, message: String) -> void:
	_errors.append(DomainError.new(code, field, message))


func merge(other: ValidationResult, field_prefix: String = "") -> void:
	for err: DomainError in other.errors():
		var prefixed_field: String = err.field
		if not field_prefix.is_empty():
			if err.field.is_empty():
				prefixed_field = field_prefix
			else:
				prefixed_field = "%s.%s" % [field_prefix, err.field]
		_errors.append(DomainError.new(err.code, prefixed_field, err.message))


func has_code(code: String) -> bool:
	for err: DomainError in _errors:
		if err.code == code:
			return true
	return false


func format_messages() -> PackedStringArray:
	var out := PackedStringArray()
	for err: DomainError in _errors:
		out.append(err.to_string_message())
	return out
