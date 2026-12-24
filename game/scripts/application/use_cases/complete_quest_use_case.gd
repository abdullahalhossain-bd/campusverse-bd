class_name CompleteQuestUseCase
extends RefCounted
## Completes an active quest, validates prerequisites and objectives, and grants RPG XP once.
## Uses QuestCompletionTransaction when provided for single-document recoverable commits.
## When falling back to separate repositories, checks and surfaces every rollback failure.

var _player_repo: PlayerRepository
var _quest_repo: QuestRepository
var _transaction: QuestCompletionTransaction


func _init(
	player_repo: PlayerRepository,
	quest_repo: QuestRepository,
	transaction: QuestCompletionTransaction = null
) -> void:
	_player_repo = player_repo
	_quest_repo = quest_repo
	_transaction = transaction


func execute(player_id: String, quest_id: String) -> UseCaseResult:
	if _player_repo == null or _quest_repo == null:
		return UseCaseResult.fail("REPOSITORY_MISSING", "", "Player and quest repositories are required.")
	if not DomainId.is_valid_entity_id(player_id):
		return UseCaseResult.fail("PLAYER_INVALID_ID", "player_id", "Invalid player ID '%s'." % player_id)
	if not DomainId.is_valid_entity_id(quest_id):
		return UseCaseResult.fail("QUEST_INVALID_ID", "quest_id", "Invalid quest ID '%s'." % quest_id)

	var player: Player = _player_repo.find_by_id(player_id)
	if player == null:
		return UseCaseResult.fail("PLAYER_NOT_FOUND", "player_id", "Player '%s' was not found." % player_id)
	if player.active_campus_id == null or not player.active_campus_id.is_valid():
		return UseCaseResult.fail("PLAYER_NO_ACTIVE_CAMPUS", "active_campus_id", "Player has no valid active campus.")

	var completed_ids: Array[String] = _quest_repo.get_completed_quest_ids(player_id, player.active_campus_id)
	if completed_ids.has(quest_id):
		return UseCaseResult.fail("QUEST_ALREADY_COMPLETED", "quest_id", "Quest '%s' has already been completed." % quest_id)

	var quest: Quest = _quest_repo.find_by_id(player.active_campus_id, quest_id)
	if quest == null:
		return UseCaseResult.fail("QUEST_NOT_FOUND", "quest_id", "Quest '%s' was not found in active campus." % quest_id)

	var quest_validation: ValidationResult = quest.validate()
	if not quest_validation.is_valid():
		return UseCaseResult.from_validation(quest_validation)

	if quest.state == DomainEnums.QuestState.COMPLETED:
		return UseCaseResult.fail("QUEST_ALREADY_COMPLETED", "state", "Quest '%s' is already in COMPLETED state." % quest_id)

	if not quest.prerequisites_met(completed_ids):
		return UseCaseResult.fail("QUEST_PREREQUISITES_UNMET", "prerequisite_quest_ids", "Quest prerequisites are not met.")

	var prev_state: DomainEnums.QuestState = quest.state
	var prev_xp: int = player.rpg_xp
	var complete_res: ValidationResult = quest.complete()
	if not complete_res.is_valid():
		return UseCaseResult.from_validation(complete_res)

	var awarded_xp: int = quest.rpg_xp_reward
	if awarded_xp > 0:
		var xp_res: ValidationResult = player.add_rpg_xp(awarded_xp)
		if not xp_res.is_valid():
			quest.state = prev_state
			return UseCaseResult.from_validation(xp_res)

	# Preferred path: single recoverable transaction across quest, completed IDs, and XP.
	if _transaction != null:
		var tx_res: ValidationResult = _transaction.commit_completion(player, quest, awarded_xp)
		if not tx_res.is_valid():
			quest.state = prev_state
			player.rpg_xp = prev_xp
			return UseCaseResult.from_validation(tx_res)
		return UseCaseResult.ok({
			"quest": quest,
			"player": player,
			"awarded_rpg_xp": awarded_xp,
		})

	# Fallback path (separate repositories): check and surface EVERY rollback error.
	var mark_res: ValidationResult = _quest_repo.mark_completed(player_id, player.active_campus_id, quest_id)
	if not mark_res.is_valid():
		quest.state = prev_state
		player.rpg_xp = prev_xp
		return UseCaseResult.from_validation(mark_res)

	var save_quest_res: ValidationResult = _quest_repo.save(quest)
	if not save_quest_res.is_valid():
		quest.state = prev_state
		player.rpg_xp = prev_xp
		var rollback_err: ValidationResult = save_quest_res
		var unmark_res: ValidationResult = _quest_repo.unmark_completed(player_id, player.active_campus_id, quest_id)
		if not unmark_res.is_valid():
			rollback_err.add_error("QUEST_ROLLBACK_FAILED", "unmark_completed", "Failed to roll back completion mark.")
			rollback_err.merge(unmark_res, "rollback")
		return UseCaseResult.from_validation(rollback_err)

	if awarded_xp > 0:
		var save_player_res: ValidationResult = _player_repo.save(player)
		if not save_player_res.is_valid():
			player.rpg_xp = prev_xp
			quest.state = prev_state
			var rollback_err: ValidationResult = save_player_res
			var unmark_res: ValidationResult = _quest_repo.unmark_completed(player_id, player.active_campus_id, quest_id)
			if not unmark_res.is_valid():
				rollback_err.add_error("QUEST_ROLLBACK_FAILED", "unmark_completed", "Failed to roll back completion mark after player save failure.")
				rollback_err.merge(unmark_res, "rollback_unmark")
			var restore_quest_res: ValidationResult = _quest_repo.save(quest)
			if not restore_quest_res.is_valid():
				rollback_err.add_error("QUEST_ROLLBACK_FAILED", "save_quest", "Failed to restore quest state after player save failure.")
				rollback_err.merge(restore_quest_res, "rollback_quest")
			return UseCaseResult.from_validation(rollback_err)

	return UseCaseResult.ok({
		"quest": quest,
		"player": player,
		"awarded_rpg_xp": awarded_xp,
	})
