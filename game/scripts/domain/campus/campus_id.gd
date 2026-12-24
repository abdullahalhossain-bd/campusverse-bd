class_name CampusId
extends RefCounted
## Strongly typed reverse-domain identifier for a downloadable campus package.

const HATEM_ALI_COLLEGE_ID: String = "bd.barishal.govt_syed_hatem_ali_college"

var value: String


func _init(p_value: String) -> void:
	value = p_value.strip_edges()


func is_valid() -> bool:
	return DomainId.is_valid_campus_id(value)


func validate() -> ValidationResult:
	if not is_valid():
		return ValidationResult.fail(
			"CAMPUS_ID_INVALID",
			"campus_id",
			"Campus ID '%s' must match reverse-domain format (max %d chars)." % [value, DomainId.MAX_CAMPUS_ID_LENGTH]
		)
	return ValidationResult.ok()


func equals(other: CampusId) -> bool:
	return other != null and value == other.value


static func hatem_ali_college() -> CampusId:
	return CampusId.new(HATEM_ALI_COLLEGE_ID)
