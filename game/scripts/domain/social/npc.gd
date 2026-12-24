class_name Npc
extends RefCounted
## Domain entity representing a fictional campus NPC scoped to a campus ID.

var id: String
var campus_id: CampusId
var display_name: LocalizedText
var role: DomainEnums.NpcRole
var default_zone_id: String


func _init(
	p_id: String,
	p_campus_id: CampusId,
	p_display_name: LocalizedText,
	p_role: DomainEnums.NpcRole = DomainEnums.NpcRole.STUDENT,
	p_default_zone_id: String = ""
) -> void:
	id = p_id.strip_edges()
	campus_id = p_campus_id
	display_name = p_display_name
	role = p_role
	default_zone_id = p_default_zone_id.strip_edges()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(id):
		result.add_error("NPC_INVALID_ID", "id", "Invalid NPC ID '%s'." % id)
	if campus_id == null:
		result.add_error("CAMPUS_ID_MISSING", "campus_id", "Campus ID is required for NPC.")
	else:
		result.merge(campus_id.validate())
	if display_name == null:
		result.add_error("NPC_NAME_MISSING", "display_name", "NPC display name is required.")
	else:
		result.merge(display_name.validate(), "display_name")
	if not default_zone_id.is_empty() and not DomainId.is_valid_entity_id(default_zone_id):
		result.add_error("NPC_INVALID_ZONE", "default_zone_id", "Invalid default zone ID '%s'." % default_zone_id)
	return result
