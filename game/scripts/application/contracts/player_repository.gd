class_name PlayerRepository
extends RefCounted
## Repository contract for loading and persisting Player domain state.


func find_by_id(_player_id: String) -> Player:
	## Returns the Player for player_id, or null if not found.
	return null


func save(_player: Player) -> ValidationResult:
	## Persists player state and returns a ValidationResult indicating success or storage failure.
	return ValidationResult.fail("REPOSITORY_NOT_IMPLEMENTED", "save", "PlayerRepository.save must be implemented by a subclass.")
