class_name ChooseDialogueUseCase
extends RefCounted
## Resolves a player's choice on a branching dialogue node with inventory and affinity checks.
## Validates next_node before persisting any relationship mutation to avoid partial state.

var _player_repo: PlayerRepository
var _npc_repo: NpcRepository
var _dialogue_repo: DialogueRepository


func _init(
	player_repo: PlayerRepository,
	npc_repo: NpcRepository,
	dialogue_repo: DialogueRepository
) -> void:
	_player_repo = player_repo
	_npc_repo = npc_repo
	_dialogue_repo = dialogue_repo


func execute(player_id: String, node_id: String, option_id: String) -> UseCaseResult:
	if _player_repo == null or _dialogue_repo == null:
		return UseCaseResult.fail("REPOSITORY_MISSING", "", "Player and dialogue repositories are required.")
	if not DomainId.is_valid_entity_id(player_id):
		return UseCaseResult.fail("PLAYER_INVALID_ID", "player_id", "Invalid player ID '%s'." % player_id)
	if not DomainId.is_valid_entity_id(node_id):
		return UseCaseResult.fail("DIALOGUE_INVALID_NODE_ID", "node_id", "Invalid dialogue node ID '%s'." % node_id)
	if not DomainId.is_valid_entity_id(option_id):
		return UseCaseResult.fail("DIALOGUE_INVALID_OPTION_ID", "option_id", "Invalid dialogue option ID '%s'." % option_id)

	var player: Player = _player_repo.find_by_id(player_id)
	if player == null:
		return UseCaseResult.fail("PLAYER_NOT_FOUND", "player_id", "Player '%s' was not found." % player_id)
	if player.active_campus_id == null or not player.active_campus_id.is_valid():
		return UseCaseResult.fail("PLAYER_NO_ACTIVE_CAMPUS", "active_campus_id", "Player has no valid active campus.")

	var node: DialogueNode = _dialogue_repo.find_node(player.active_campus_id, node_id)
	if node == null:
		return UseCaseResult.fail("DIALOGUE_NODE_NOT_FOUND", "node_id", "Dialogue node '%s' was not found." % node_id)

	var node_validation: ValidationResult = node.validate()
	if not node_validation.is_valid():
		return UseCaseResult.from_validation(node_validation)

	var selected_option: DialogueOption = null
	for opt: DialogueOption in node.options:
		if opt != null and opt.option_id == option_id:
			selected_option = opt
			break
	if selected_option == null:
		return UseCaseResult.fail("DIALOGUE_OPTION_NOT_FOUND", "option_id", "Option '%s' does not exist on node '%s'." % [option_id, node_id])

	var relationship: Relationship = null
	if not node.speaker_npc_id.is_empty() and _npc_repo != null:
		relationship = _npc_repo.get_relationship(player_id, node.speaker_npc_id)
		if relationship == null:
			relationship = Relationship.new(node.speaker_npc_id, 0)

	if not selected_option.is_available_for(player.inventory, relationship):
		return UseCaseResult.fail("DIALOGUE_OPTION_UNAVAILABLE", "option_id", "Option '%s' requirements are not met." % option_id)

	# Resolve and validate next node BEFORE mutating or persisting relationship state.
	var next_node: DialogueNode = null
	if not selected_option.next_node_id.is_empty():
		next_node = _dialogue_repo.find_node(player.active_campus_id, selected_option.next_node_id)
		if next_node == null:
			return UseCaseResult.fail("DIALOGUE_NEXT_NODE_NOT_FOUND", "next_node_id", "Next dialogue node '%s' was not found." % selected_option.next_node_id)
		var next_validation: ValidationResult = next_node.validate()
		if not next_validation.is_valid():
			return UseCaseResult.from_validation(next_validation)

	if selected_option.affinity_delta != 0 and relationship != null and _npc_repo != null:
		var prev_affinity: int = relationship.affinity
		relationship.adjust_affinity(selected_option.affinity_delta)
		var save_rel: ValidationResult = _npc_repo.save_relationship(player_id, relationship)
		if not save_rel.is_valid():
			relationship.affinity = prev_affinity
			return UseCaseResult.from_validation(save_rel)

	return UseCaseResult.ok({
		"selected_option": selected_option,
		"next_node": next_node,
		"relationship": relationship,
		"conversation_ended": next_node == null,
	})
