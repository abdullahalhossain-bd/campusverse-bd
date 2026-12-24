class_name QuestCompletionTransaction
extends RefCounted
## Application contract for committing quest completion, completed-ID record,
## and RPG XP reward as one recoverable logical transaction.
## Keeps Application independent from Infrastructure storage implementations.


func commit_completion(_player: Player, _quest: Quest, _awarded_xp: int) -> ValidationResult:
	## Persists quest completion, completed quest ID, and RPG XP reward together.
	return ValidationResult.fail(
		"REPOSITORY_NOT_IMPLEMENTED",
		"commit_completion",
		"QuestCompletionTransaction.commit_completion must be implemented by a subclass."
	)
