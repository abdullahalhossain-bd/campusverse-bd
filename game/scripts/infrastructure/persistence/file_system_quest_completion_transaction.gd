class_name FileSystemQuestCompletionTransaction
extends QuestCompletionTransaction
## Infrastructure implementation of QuestCompletionTransaction backed by LocalSaveStore.

var _store: LocalSaveStore


func _init(store: LocalSaveStore) -> void:
	_store = store


func commit_completion(player: Player, quest: Quest, awarded_xp: int) -> ValidationResult:
	if _store == null:
		return ValidationResult.fail("STORAGE_NOT_READY", "store", "LocalSaveStore is required.")
	return _store.commit_quest_completion(player, quest, awarded_xp)
