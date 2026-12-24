class_name Campus
extends RefCounted
## Root domain entity representing a campus that can evolve independently via versioned packages.

var id: CampusId
var display_name: LocalizedText
var package_version: SemanticVersion
var default_zone_id: String
var zone_ids: Array[String] = []


func _init(
	p_id: CampusId,
	p_display_name: LocalizedText,
	p_package_version: SemanticVersion,
	p_default_zone_id: String = "",
	p_zone_ids: Array[String] = []
) -> void:
	id = p_id
	display_name = p_display_name
	package_version = p_package_version
	default_zone_id = p_default_zone_id.strip_edges()
	zone_ids = p_zone_ids.duplicate()


func has_zone(zone_id: String) -> bool:
	return zone_ids.has(zone_id)


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if id == null:
		result.add_error("CAMPUS_ID_MISSING", "id", "Campus ID is required.")
	else:
		result.merge(id.validate())
	if display_name == null:
		result.add_error("CAMPUS_NAME_MISSING", "display_name", "Campus display name is required.")
	else:
		result.merge(display_name.validate(), "display_name")
	if package_version == null or not package_version.is_valid():
		result.add_error("CAMPUS_INVALID_VERSION", "package_version", "Valid package_version is required.")

	var seen_zones: Dictionary = {}
	for i: int in range(zone_ids.size()):
		var zone_id: String = zone_ids[i]
		if not DomainId.is_valid_entity_id(zone_id):
			result.add_error("CAMPUS_INVALID_ZONE_ID", "zone_ids[%d]" % i, "Invalid zone ID '%s'." % zone_id)
		if seen_zones.has(zone_id):
			result.add_error("CAMPUS_DUPLICATE_ZONE_ID", "zone_ids[%d]" % i, "Duplicate zone ID '%s'." % zone_id)
		seen_zones[zone_id] = true

	if not default_zone_id.is_empty():
		if not DomainId.is_valid_entity_id(default_zone_id):
			result.add_error("CAMPUS_INVALID_DEFAULT_ZONE", "default_zone_id", "Invalid default zone ID '%s'." % default_zone_id)
		elif not zone_ids.is_empty() and not has_zone(default_zone_id):
			result.add_error("CAMPUS_DEFAULT_ZONE_NOT_LISTED", "default_zone_id", "Default zone '%s' is not present in zone_ids." % default_zone_id)
	return result
