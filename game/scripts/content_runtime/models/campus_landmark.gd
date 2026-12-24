class_name CampusLandmark
extends RefCounted
## Format-independent data model for a campus building or recognizable landmark.

var id: String
var zone_id: String
var display_name: LocalizedText
var kind: String
var asset_ref: String


func _init(
	p_id: String,
	p_zone_id: String,
	p_display_name: LocalizedText,
	p_kind: String = "building",
	p_asset_ref: String = ""
) -> void:
	id = p_id.strip_edges()
	zone_id = p_zone_id.strip_edges()
	display_name = p_display_name
	kind = p_kind.strip_edges()
	asset_ref = p_asset_ref.strip_edges()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(id):
		result.add_error("LANDMARK_INVALID_ID", "id", "Invalid landmark ID '%s'." % id)
	if not zone_id.is_empty() and not DomainId.is_valid_entity_id(zone_id):
		result.add_error("LANDMARK_INVALID_ZONE", "zone_id", "Invalid zone ID '%s'." % zone_id)
	if display_name == null:
		result.add_error("LANDMARK_NAME_MISSING", "display_name", "Landmark display_name is required.")
	else:
		result.merge(display_name.validate(), "display_name")
	if kind.is_empty() or kind.length() > 48:
		result.add_error("LANDMARK_INVALID_KIND", "kind", "Landmark kind must be 1..48 characters.")
	if not asset_ref.is_empty():
		if not DomainId.is_safe_relative_path(asset_ref):
			result.add_error("LANDMARK_UNSAFE_ASSET_REF", "asset_ref", "Unsafe asset reference '%s'." % asset_ref)
		elif DomainId.has_forbidden_extension(asset_ref):
			result.add_error("LANDMARK_FORBIDDEN_ASSET_REF", "asset_ref", "Forbidden asset extension in '%s'." % asset_ref)
	return result
