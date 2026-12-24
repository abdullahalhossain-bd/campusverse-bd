class_name Subject
extends RefCounted
## Domain entity representing an academic subject offered at a specific campus.

var id: String
var campus_id: CampusId
var code: String
var title: LocalizedText
var credit_hours: float


func _init(
	p_id: String,
	p_campus_id: CampusId,
	p_code: String,
	p_title: LocalizedText,
	p_credit_hours: float = 3.0
) -> void:
	id = p_id.strip_edges()
	campus_id = p_campus_id
	code = p_code.strip_edges()
	title = p_title
	credit_hours = p_credit_hours


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(id):
		result.add_error("SUBJECT_INVALID_ID", "id", "Invalid subject ID '%s'." % id)
	if campus_id == null:
		result.add_error("CAMPUS_ID_MISSING", "campus_id", "Campus ID is required for subject.")
	else:
		result.merge(campus_id.validate())
	if code.is_empty() or code.length() > 32:
		result.add_error("SUBJECT_INVALID_CODE", "code", "Subject code must be 1..32 characters.")
	if title == null:
		result.add_error("SUBJECT_TITLE_MISSING", "title", "Subject title is required.")
	else:
		result.merge(title.validate(), "title")
	if credit_hours <= 0.0:
		result.add_error("SUBJECT_INVALID_CREDITS", "credit_hours", "Credit hours must be positive.")
	return result
