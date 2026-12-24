class_name NpcRepository
extends RefCounted
## Repository contract for loading campus-scoped NPC definitions and player relationship state.
## Justified by InteractWithNpc and ChooseDialogue use cases.


func find_by_id(_campus_id: CampusId, _npc_id: String) -> Npc:
	## Returns the Npc belonging to campus_id with npc_id, or null if not found.
	return null


func get_relationship(_player_id: String, _npc_id: String) -> Relationship:
	## Returns the player's Relationship with npc_id, or null if none exists yet.
	return null


func save_relationship(_player_id: String, _relationship: Relationship) -> ValidationResult:
	## Persists updated relationship state and returns a ValidationResult.
	return ValidationResult.fail("REPOSITORY_NOT_IMPLEMENTED", "save_relationship", "NpcRepository.save_relationship must be implemented by a subclass.")
