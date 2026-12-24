class_name InstalledCampusInfo
extends RefCounted
## Discovery record describing the health and compatibility of an installed campus package.

enum Status {
	READY,
	INCOMPATIBLE_VERSION,
	CORRUPTED,
	MISSING,
	DUPLICATE_ID,
}

var campus_id: CampusId
var package_version: SemanticVersion
var display_name: LocalizedText
var active_dir: String
var status: Status
var validation: ValidationResult


func _init(
	p_campus_id: CampusId,
	p_active_dir: String,
	p_status: Status,
	p_validation: ValidationResult = null,
	p_package_version: SemanticVersion = null,
	p_display_name: LocalizedText = null
) -> void:
	campus_id = p_campus_id
	active_dir = p_active_dir
	status = p_status
	validation = p_validation if p_validation != null else ValidationResult.ok()
	package_version = p_package_version
	display_name = p_display_name


func is_ready() -> bool:
	return status == Status.READY and validation.is_valid()
