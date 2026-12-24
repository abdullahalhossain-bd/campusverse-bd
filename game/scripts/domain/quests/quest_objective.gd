class_name QuestObjective
extends RefCounted
## Tracks progress toward a single objective within a quest.

const MAX_DESCRIPTION_LENGTH: int = 240

var objective_id: String
var description: LocalizedText
var target_count: int
var current_count: int


func _init(
	p_objective_id: String,
	p_description: LocalizedText,
	p_target_count: int = 1,
	p_current_count: int = 0
) -> void:
	objective_id = p_objective_id.strip_edges()
	description = p_description
	target_count = maxi(1, p_target_count)
	current_count = clampi(p_current_count, 0, target_count)


func is_completed() -> bool:
	return current_count >= target_count


func advance(delta: int = 1) -> ValidationResult:
	if delta <= 0:
		return ValidationResult.fail("OBJECTIVE_INVALID_DELTA", "delta", "Progress delta must be positive.")
	current_count = mini(target_count, current_count + delta)
	return ValidationResult.ok()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(objective_id):
		result.add_error("OBJECTIVE_INVALID_ID", "objective_id", "Invalid objective ID '%s'." % objective_id)
	if description == null:
		result.add_error("OBJECTIVE_DESCRIPTION_MISSING", "description", "Objective description is required.")
	else:
		result.merge(description.validate(MAX_DESCRIPTION_LENGTH), "description")
	if target_count < 1:
		result.add_error("OBJECTIVE_INVALID_TARGET", "target_count", "Target count must be at least 1.")
	if current_count < 0 or current_count > target_count:
		result.add_error("OBJECTIVE_INVALID_PROGRESS", "current_count", "Current count must be between 0 and target_count.")
	return result
