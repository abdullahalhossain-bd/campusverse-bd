class_name UseCaseResult
extends RefCounted
## Structured result returned by Application Layer use cases.

var success: bool
var errors: ValidationResult
var data: Dictionary


func _init(p_success: bool, p_errors: ValidationResult = null, p_data: Dictionary = {}) -> void:
	success = p_success
	errors = p_errors if p_errors != null else ValidationResult.new()
	data = p_data.duplicate(true)


static func ok(p_data: Dictionary = {}) -> UseCaseResult:
	return UseCaseResult.new(true, ValidationResult.ok(), p_data)


static func fail(code: String, field: String, message: String) -> UseCaseResult:
	return UseCaseResult.new(false, ValidationResult.fail(code, field, message), {})


static func from_validation(result: ValidationResult, p_data: Dictionary = {}) -> UseCaseResult:
	if result != null and result.is_valid():
		return UseCaseResult.ok(p_data)
	return UseCaseResult.new(false, result, {})


func has_error_code(code: String) -> bool:
	return errors != null and errors.has_code(code)
