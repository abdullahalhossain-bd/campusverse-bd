class_name InteractWithNpcUseCase
extends RefCounted
## Validates NPC interaction eligibility within the player's active campus.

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


func execute(player_id: String, npc_id: String, entry_dialogue_node_id: String = "") -> UseCaseResult:
	if _player_repo == null or _npc_repo == null:
		return UseCaseResult.fail("REPOSITORY_MISSING", "", "Player and NPC repositories are required.")
	if not DomainId.is_valid_entity_id(player_id):
		return UseCaseResult.fail("PLAYER_INVALID_ID", "player_id", "Invalid player ID '%s'." % player_id)
	if not DomainId.is_valid_entity_id(npc_id):
		return UseCaseResult.fail("NPC_INVALID_ID", "npc_id", "Invalid NPC ID '%s'." % npc_id)

	var player: Player = _player_repo.find_by_id(player_id)
	if player == null:
		return UseCaseResult.fail("PLAYER_NOT_FOUND", "player_id", "Player '%s' was not found." % player_id)
	if player.active_campus_id == null or not player.active_campus_id.is_valid():
		return UseCaseResult.fail("PLAYER_NO_ACTIVE_CAMPUS", "active_campus_id", "Player has no valid active campus.")

	var npc: Npc = _npc_repo.find_by_id(player.active_campus_id, npc_id)
	if npc == null:
		return UseCaseResult.fail("NPC_NOT_FOUND", "npc_id", "NPC '%s' was not found in active campus." % npc_id)

	var npc_validation: ValidationResult = npc.validate()
	if not npc_validation.is_valid():
		return UseCaseResult.from_validation(npc_validation)

	if not npc.campus_id.equals(player.active_campus_id):
		return UseCaseResult.fail("NPC_WRONG_CAMPUS", "npc_id", "NPC '%s' does not belong to the player's active campus." % npc_id)

	var relationship: Relationship = _npc_repo.get_relationship(player_id, npc_id)
	if relationship == null:
		relationship = Relationship.new(npc_id, 0)

	var dialogue_node: DialogueNode = null
	var trimmed_node_id: String = entry_dialogue_node_id.strip_edges()
	if not trimmed_node_id.is_empty():
		if _dialogue_repo == null:
			return UseCaseResult.fail("REPOSITORY_MISSING", "dialogue_repo", "Dialogue repository is required to resolve an entry dialogue node.")
		if not DomainId.is_valid_entity_id(trimmed_node_id):
			return UseCaseResult.fail("DIALOGUE_INVALID_NODE_ID", "entry_dialogue_node_id", "Invalid dialogue node ID '%s'." % trimmed_node_id)
		dialogue_node = _dialogue_repo.find_node(player.active_campus_id, trimmed_node_id)
		if dialogue_node == null:
			return UseCaseResult.fail("DIALOGUE_NODE_NOT_FOUND", "entry_dialogue_node_id", "Dialogue node '%s' was not found." % trimmed_node_id)

	return UseCaseResult.ok({
		"npc": npc,
		"relationship": relationship,
		"dialogue_node": dialogue_node,
	})
