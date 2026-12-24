class_name QuestRepository
extends RefCounted
## Repository contract for loading and persisting campus-scoped Quest state.


func find_by_id(_campus_id: CampusId, _quest_id: String) -> Quest:
	## Returns the Quest for campus_id and quest_id, or null if not found.
	return null


func get_completed_quest_ids(_player_id: String, _campus_id: CampusId) -> Array[String]:
	## Returns quest IDs already completed by player_id in campus_id.
	var empty: Array[String] = []
	return empty


func save(_quest: Quest) -> ValidationResult:
	## Persists quest state and returns a ValidationResult.
	return ValidationResult.fail("REPOSITORY_NOT_IMPLEMENTED", "save", "QuestRepository.save must be implemented by a subclass.")


func mark_completed(_player_id: String, _campus_id: CampusId, _quest_id: String) -> ValidationResult:
	## Records completion of quest_id for player_id so duplicate rewards are prevented.
	return ValidationResult.fail("REPOSITORY_NOT_IMPLEMENTED", "mark_completed", "QuestRepository.mark_completed must be implemented by a subclass.")


func unmark_completed(_player_id: String, _campus_id: CampusId, _quest_id: String) -> ValidationResult:
	## Rolls back a completion mark if a subsequent persistence step fails.
	return ValidationResult.fail("REPOSITORY_NOT_IMPLEMENTED", "unmark_completed", "QuestRepository.unmark_completed must be implemented by a subclass.")
